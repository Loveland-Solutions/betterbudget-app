// The phone app (ADR 0005; the screens are ADR 0004 "Phone screens"): it opens
// on Ledger, everything a transaction needs, with the category picked or typed
// from a list that can also make one; Budget, what is left in each category,
// is the other screen. Entries and new categories wait in [PhoneStore] until
// the Mac takes them in.
import 'dart:async';
import 'dart:io' show Directory;
import 'dart:typed_data' show Uint8List;
import 'dart:math';

import 'package:file_selector/file_selector.dart' show XFile, openFile;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:path_provider/path_provider.dart' show getTemporaryDirectory;

import 'package:flutter/gestures.dart'
    show DragStartBehavior, kDoubleTapTimeout;
import 'package:package_info_plus/package_info_plus.dart' show PackageInfo;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, SystemUiOverlayStyle;

import '../../data/database.dart'
    show
        AppDatabase,
        DbException,
        DbProblem,
        ImportFate,
        ImportPlan,
        ImportRecord,
        LockedException,
        NotFoundException,
        PhoneTake,
        ReconcileDateException,
        ReconcileMismatchException,
        SplitPart;
import '../../data/backup.dart' show RestoreCandidate, RestoreException;
import '../../data/phone_inbox.dart' show PhoneNotKeptException, PhoneSaving;
import '../../data/phone_ledger.dart' show SavedTo;
import '../../data/phone_sync.dart'
    show
        LedgerMove,
        PhoneOpenBudget,
        PhoneNewBudget,
        PhoneRenameBudget,
        PhoneDeleteBudget,
        PhoneMoveAccountToBudget,
        PhoneActed,
        PhoneBackups,
        PhoneKeptCopy,
        PhoneAddAccount,
        PhoneArchiveAccount,
        PhoneArchiveCategory,
        PhoneAssign,
        PhoneAsking,
        PhoneBillPaid,
        PhoneFilePayees,
        PhoneSavePayee,
        PhoneShowPayeeNames,
        PhoneDeleteAccount,
        PhoneDeleteCategory,
        PhoneDeletePayee,
        PhoneDeleteRow,
        PhoneEditAccount,
        PhoneEditCategory,
        PhoneEdited,
        PhoneImport,
        PhoneMarkCleared,
        PhoneMove,
        PhoneMoveRow,
        PhoneNews,
        PhoneNoBill,
        PhoneNoPay,
        PhoneExpectedPaycheck,
        PhoneNotIt,
        PhoneNotTheBill,
        PhoneReconcile,
        PhoneRowAct,
        PhoneRowConfirm,
        PhoneRowEdit,
        PhoneSavePay,
        PhoneBudgetBy,
        PhoneFinishSetup,
        PhoneSetPrefs,
        PhoneSetSpan,
        PhoneSetupDate,
        PhoneStartOver,
        PhoneSavingsAnswer,
        PhoneStopPay,
        PhoneUndoReconcile;
import '../../data/account_edit.dart' show AccountEdit;
import '../../data/import_figures.dart';
import '../../data/keys.dart' show RecoveryKey;
import '../../data/incoming_file.dart';
import '../../data/picked_copy.dart';
import '../../import/mapping.dart';
import '../../import/sheet.dart';
import '../../data/problem_log.dart';
import '../../data/report_problem.dart';
import '../../domain/budget_amounts.dart' show RoomIs, billSwitches;
import '../../domain/account_move.dart';
import '../../domain/budget.dart';
import '../../domain/forecast.dart';
import '../../domain/forecast_bars.dart';
import '../../domain/goals.dart';
import '../../domain/income_ask.dart';
import '../../domain/ledger.dart';
import '../../domain/money.dart';
import '../../domain/pay.dart';
import '../../data/payee_acts.dart' show payeeOverlaps;
import '../../domain/payee_offers.dart';
import '../../domain/sync.dart' show MadeHow, SyncKeys;
import '../../domain/payee_rules.dart';
import '../../domain/phone.dart';
import '../../domain/readiness.dart';
import '../../domain/row_ready.dart'
    show asideOf, leftBarOf, LeftTone, restOf, RowTone;
import '../../domain/spending.dart';
import '../../domain/setup.dart'
    show
        SetupKeys,
        Walk,
        WalkKeys,
        WalkStep,
        inSetup,
        setupDate,
        setupCurrencies,
        setupHeld,
        setupSaveIn,
        walkOf;
import '../appearance.dart';
import '../date_format.dart';
import '../language.dart';
import '../plan_form.dart';
import '../schemes.dart';
import '../account_words.dart';
import '../amount_input.dart';
import '../combined_label.dart';
import '../restore_words.dart';
import '../../data/setup_finish.dart' show HadCorrected;
import '../data_words.dart';
import '../forecast_words.dart';
import '../import_words.dart';
import '../income_ask_line.dart';
import '../brand.dart';
import '../budget_figures.dart';
import '../budget_sum_words.dart';
import '../delete_budget_window.dart';
import '../category_types.dart';
import '../emoji_chooser.dart';
import '../savings_steps.dart';
import '../savings_words.dart';
import '../spending_donut.dart';
import '../payee_words.dart';
import '../spending_words.dart';
import '../money_way_switch.dart';
import '../theme.dart';
import 'phone_asking.dart';

part 'phone_account.dart';
part 'phone_account_edit.dart';
part 'phone_backups.dart';
part 'phone_bill_ask.dart';
part 'phone_count.dart';
part 'phone_form_rows.dart';
part 'phone_import.dart';
part 'phone_income.dart';
part 'phone_payees.dart';
part 'phone_move.dart';
part 'phone_new_category.dart';
part 'phone_pay.dart';
part 'phone_projected.dart';
part 'phone_reconcile.dart';
part 'phone_savings.dart';
part 'phone_settings.dart';
part 'phone_setup.dart';
part 'phone_share.dart';
part 'phone_spending.dart';
part 'phone_register.dart';
part 'phone_walk.dart';

/// How long a snack bar stays: a Flutter one with an action (Undo) stays
/// until it is swiped away unless told otherwise, and the owner's Undo bar
/// is meant to clear by itself (a computer's popup does).
const phoneSnackTime = Duration(seconds: 6);

/// The snapshot and this phone's waiting entries. Where they are kept and how
/// they reach the Mac is the store's business; the screens only read and add.
class PhoneStore extends ChangeNotifier {
  PhoneStore(
    this._snapshot, {
    this.device = 'preview',
    List<PhoneEntry> waiting = const [],
    List<PhoneCategory> made = const [],
    List<PhoneCount> counts = const [],
  }) : _waiting = [...waiting],
       _counts = [...counts] {
    _made.addAll(made);
    _dropTaken();
  }

  /// This phone's name for itself in the folder.
  final String device;

  /// An account the Ledger tab is asked to narrow to (#529): the Accounts
  /// page sets it and the register takes it, and the home shows the tab.
  final registerRequest = ValueNotifier<int?>(null);

  /// A bank file sent to the app from another app (#531), waiting until
  /// the home can ask which account it is for.
  final sent = ValueNotifier<SentFile?>(null);

  /// A row the register opens, and scrolls to, as it takes
  /// [registerRequest]'s account: set first, by the import's Show.
  int? registerRow;

  /// A reconcile is open on the Ledger tab (#530): its Cancel and Lock take
  /// the place of the Ledger and Budget tabs until it is locked or left.
  final reconciling = ValueNotifier<bool>(false);

  /// A bank file is being picked or its import page is open (#531): the
  /// folder isn't looked at meanwhile, and a second tap starts nothing.
  final importing = ValueNotifier<bool>(false);

  /// What this phone has for the computer.
  PhoneInbox get inbox => PhoneInbox(
    device: device,
    entries: List.unmodifiable(_waiting),
    categories: List.unmodifiable(_made),
    counts: List.unmodifiable(_counts),
  );

  /// Lets go of what the computer's ledger says it has taken in. An entry
  /// still waiting in a category that is now the ledger's follows it there.
  void _dropTaken() {
    final taken = _snapshot.taken[device];
    if (taken == null) return;
    _waiting.removeWhere((e) => taken.entries.contains(e.id));
    _counts.removeWhere((c) => taken.entries.contains(c.id));
    for (final c in [..._made]) {
      final real = taken.categories[c.id];
      if (real == null) continue;
      for (var i = 0; i < _waiting.length; i++) {
        final e = _waiting[i];
        if (!e.categoryIds.contains(c.id)) continue;
        _waiting[i] = e.withCategory(c.id, real);
      }
      for (var i = 0; i < _counts.length; i++) {
        _counts[i] = _counts[i].withCategory(c.id, real);
      }
      _made.remove(c);
    }
  }

  PhoneSnapshot _snapshot;
  final List<PhoneEntry> _waiting;

  /// What the last look brought in from the other computers, to be said
  /// once by the screen it is on.
  final news = ValueNotifier<List<PhoneNews>>(const []);

  /// The figures of Had before the budget the app put right as the ledger
  /// opened (#881), to be said once.
  final corrected = ValueNotifier<List<HadCorrected>>(const []);

  /// What waits for an answer, or null: things changed here and on a
  /// computer both, or two ledgers that can't be put together.
  final asking = ValueNotifier<PhoneAsking?>(null);

  /// Set by whoever keeps what waits here: writes it on the phone at once,
  /// and throws when it can't be (the phone's storage is full). Null where
  /// nothing is kept (the preview, the demo).
  void Function(PhoneInbox inbox)? keepIn;

  /// Told when [keepIn] couldn't, for the record of recent problems.
  void Function(PhoneNotKeptException e)? notKept;

  void _keepOnPhone(PhoneInbox inbox, PhoneSaving saving) {
    try {
      keepIn?.call(inbox);
    } catch (e) {
      final failed = PhoneNotKeptException(saving, e);
      notKept?.call(failed);
      throw failed;
    }
  }

  /// Makes [change] to what waits here and keeps it on the phone, before
  /// any screen hears of it. When it can't be kept nothing has changed, and
  /// [PhoneNotKeptException] is thrown: an entry only in memory would be
  /// gone once the app closes (#298).
  void _change(PhoneSaving saving, void Function() change) {
    final waiting = [..._waiting], made = [..._made], counts = [..._counts];
    change();
    try {
      _keepOnPhone(inbox, saving);
    } on PhoneNotKeptException {
      _waiting
        ..clear()
        ..addAll(waiting);
      _made
        ..clear()
        ..addAll(made);
      _counts
        ..clear()
        ..addAll(counts);
      rethrow;
    }
    _changes++;
    notifyListeners();
  }

  /// Counts what the person does here (an entry, a count, a category), not a
  /// new look at the ledger: the screens tell the two apart, so a take
  /// that finishes doesn't end the Undo the toast offers (#526 piece 4).
  int get changes => _changes;
  int _changes = 0;

  /// What the phone's own ledger took in, by the id of each entry, count or
  /// category made here, so Undo can take it back out of the ledger.
  final Map<String, PhoneTake> _tookBy = {};

  /// Set by whoever keeps the ledger: waits for a take still under way, and
  /// takes one back. Null where nothing is taken into a ledger (the preview,
  /// a stand-in): what waits is then simply let go of.
  Future<void> Function()? settle;
  Future<PhoneSnapshot> Function(PhoneTake take)? undoTake;

  /// Set by whoever keeps the ledger: whether what a take brought in is
  /// reconciled, so it can't be taken back.
  Future<bool> Function(PhoneTake take)? takeLocked;

  /// Set by whoever keeps the ledger: edits a row of the register, and puts
  /// one back (#527). Null where there is no ledger (the preview).
  Future<PhoneEdited> Function(PhoneRowEdit edit)? editRowIn;
  Future<PhoneSnapshot> Function(PhoneEdited done)? undoEditIn;

  /// Saves [edit] into the ledger. Returns what Undo and Redo put back, as
  /// [PhoneEdited]; throws what the ledger refuses.
  Future<PhoneEdited> editRow(PhoneRowEdit edit) async {
    final into = editRowIn;
    if (into == null) throw UnsupportedError('No ledger to edit');
    await settle?.call();
    final done = await into(edit);
    _snapshot = done.snapshot;
    _changes++;
    notifyListeners();
    return done;
  }

  /// Set by whoever keeps the ledger: confirms a scheduled row (#527).
  Future<PhoneActed> Function(PhoneRowConfirm confirm)? confirmRowIn;

  /// Confirms a scheduled row; throws what the ledger refuses.
  Future<PhoneActed> confirmRow(PhoneRowConfirm confirm) async {
    final into = confirmRowIn;
    if (into == null) throw UnsupportedError('No ledger to edit');
    await settle?.call();
    final done = await into(confirm);
    _snapshot = done.snapshot;
    _changes++;
    notifyListeners();
    return done;
  }

  /// Set by whoever keeps the ledger: does what a row's ⋯ menu asked.
  Future<PhoneActed> Function(PhoneRowAct act)? actRowIn;

  /// Backups, set by whoever keeps the ledger on a phone on its own (#534
  /// piece 3); null on a phone on a folder, whose computers keep copies.
  PhoneBackupActs? backupActs;

  /// Settings' Check my recovery key… (#534 piece 5): whether a typed key
  /// opens this ledger; null where nothing can tell (the demo, the preview).
  Future<bool> Function(RecoveryKey key)? checkKey;

  /// Another phone or computer (#534 piece 4), set by whoever keeps the
  /// ledger when it was made on this phone: null on a phone that joined a
  /// folder.
  PhoneShareActs? shareActs;

  /// Back up to… is open: its buttons wait, so a second tap can't open a
  /// second Save to.
  final backingUp = ValueNotifier(false);

  /// How the copies stand, for the line under Net worth and the Backups
  /// page; null until asked, or with no backups here.
  final backups = ValueNotifier<PhoneBackups?>(null);

  /// Asks again how the copies stand (making today's if it is due).
  Future<void> refreshBackups() async {
    final acts = backupActs;
    if (acts == null) {
      backups.value = null;
      return;
    }
    try {
      backups.value = await acts.state();
    } catch (e) {
      debugPrint('Asking how the backups stand failed: $e');
    }
  }

  /// Restore from…: [candidate] in place of the ledger, shown at once.
  Future<PhoneActed> restoreBackup(RestoreCandidate candidate) async {
    final acts = backupActs;
    if (acts == null) throw UnsupportedError('No backups on this phone');
    await settle?.call();
    final done = await acts.restore(candidate);
    // What was taken into the ledger before is in what was replaced: a
    // Remove now would take back rows the restore already settled.
    _tookBy.clear();
    _snapshot = done.snapshot;
    _changes++;
    notifyListeners();
    return done;
  }

  /// Counts the rows filed under a category in the ledger as it is now.
  Future<int> Function(int id)? categoryRowsIn;

  /// Set by whoever keeps the ledger: what each row of a bank file would do
  /// in an account (#531).
  Future<ImportPlan> Function(
    int account,
    List<ImportRow> rows,
    List<String> keys,
  )?
  planImportIn;

  /// What each of a bank file's [rows] would do in [account], as the ledger
  /// is now; throws when this phone has no ledger to import into.
  Future<ImportPlan> planImport(
    int account,
    List<ImportRow> rows,
    List<String> keys,
  ) async {
    final plan = planImportIn;
    if (plan == null) throw UnsupportedError('No ledger to import into');
    await settle?.call();
    return plan(account, rows, keys);
  }

  /// How many rows are filed under category [id] right now; null when this
  /// phone has no ledger to count in.
  Future<int?> categoryRows(int id) async {
    final count = categoryRowsIn;
    if (count == null) return null;
    return count(id);
  }

  /// Does [act] on the ledger; throws what the ledger refuses.
  Future<PhoneActed> actRow(PhoneRowAct act) async {
    final into = actRowIn;
    if (into == null) throw UnsupportedError('No ledger to edit');
    await settle?.call();
    final done = await into(act);
    if (act is PhoneStartOver) {
      // As a restore: what was taken in before is in what was erased, and
      // Undo brings it back as it was, so a Remove would act on rows the
      // erase already settled.
      _tookBy.clear();
      final undo = done.undo, redo = done.redo;
      _snapshot = done.snapshot;
      _changes++;
      notifyListeners();
      return (
        snapshot: done.snapshot,
        undo: () {
          _tookBy.clear();
          return undo();
        },
        redo: () {
          _tookBy.clear();
          return redo();
        },
      );
    }
    _snapshot = done.snapshot;
    _changes++;
    notifyListeners();
    return done;
  }

  /// Runs an [PhoneActed]'s undo or redo and shows the ledger after it.
  Future<void> replay(Future<PhoneSnapshot> Function() step) async {
    await settle?.call();
    _snapshot = await step();
    _changes++;
    notifyListeners();
  }

  /// Puts a row back as it was before [done] ([editRow]'s Undo).
  Future<void> undoEdit(PhoneEdited done) async {
    final back = undoEditIn;
    if (back == null) throw UnsupportedError('No ledger to edit');
    await settle?.call();
    _snapshot = await back(done);
    _changes++;
    notifyListeners();
  }

  /// Records that [take] brought [ids] (entries, counts, categories) into
  /// the ledger.
  void tookInto(Iterable<String> ids, PhoneTake? take) {
    if (take == null) return;
    // The first take that brought an id in keeps it: a second take over an
    // inbox still listing an entry already taken skips that entry.
    for (final id in ids) {
      _tookBy.putIfAbsent(id, () => take);
    }
  }

  /// Takes back what was made here as [ids]: lets go of it while it still
  /// waits, or takes it out of the ledger once it was taken in. The take is
  /// undone whole, which for a person saving one entry at a time is that
  /// entry. False when the ledger couldn't take it back; throws
  /// [PhoneNotKeptException] when what waits couldn't be written without
  /// them, and they still wait. [adding] goes in as they go, kept on the
  /// phone already ([swap]): they go for it, not because they were deleted.
  Future<bool> takeBack(
    Iterable<String> ids, {
    PhoneEntry? adding,
    PhoneSaving saving = PhoneSaving.undo,
  }) async {
    await settle?.call();
    final taken = _takesOf(ids, replaced: adding != null);
    final undo = undoTake;
    for (final take in {...taken}) {
      if (undo == null) break;
      try {
        final snapshot = await undo(take);
        _tookBy.removeWhere((_, t) => identical(t, take));
        _snapshot = snapshot;
      } catch (e) {
        // Said by the caller: nothing was taken back, and what is shown
        // stays as it was.
        debugPrint('Taking an entry back out of the ledger failed: $e');
        return false;
      }
    }
    void drop() {
      _waiting.removeWhere((e) => ids.contains(e.id));
      _counts.removeWhere((c) => ids.contains(c.id));
      if (adding != null) _waiting.add(adding);
    }

    // Written without them first, or they'd be back at the next launch.
    // What was only in the ledger has nothing here to write.
    if (adding == null &&
        (_waiting.any((e) => ids.contains(e.id)) ||
            _counts.any((c) => ids.contains(c.id)))) {
      _change(saving, drop);
      return true;
    }
    drop();
    swapping = false;
    _changes++;
    notifyListeners();
    return true;
  }

  /// What brought [ids] into the ledger, for those it has.
  List<PhoneTake> _takesOf(Iterable<String> ids, {bool replaced = false}) => [
    for (final id in ids)
      if (_tookBy[id] case final t?)
        t
      // A row from before this run: its take wasn't kept, its row is.
      else if (phoneRowOf(id) case final row?)
        PhoneTake(
          [row],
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
          replaced,
        ),
  ];

  /// Takes back [old], an entry the ledger has, and puts [entry] in its
  /// place. [entry] is kept on the phone first, so there is never a moment
  /// with neither (#298), saying it is in [old]'s place, so an app closed
  /// before the ledger lets go of [old] doesn't come back with both. Throws
  /// [PhoneNotKeptException] with [old] still there when it can't be kept,
  /// and is false when the ledger wouldn't let go of [old]. A reconciled
  /// [old] matches a bank statement and stays: [LockedException], and
  /// nothing has changed.
  Future<bool> swap(
    String old,
    PhoneEntry entry, {
    PhoneSaving saving = PhoneSaving.transaction,
  }) async {
    await settle?.call();
    for (final take in _takesOf([old])) {
      if (await takeLocked?.call(take) ?? false) {
        throw LockedException(DbProblem.reconciled);
      }
    }
    final now = inbox, fixed = entry.inPlaceOf(old);
    swapping = true;
    try {
      _keepOnPhone(
        PhoneInbox(
          device: now.device,
          entries: [
            for (final e in now.entries)
              if (e.id != old) e,
            fixed,
          ],
          categories: now.categories,
          counts: now.counts,
        ),
        saving,
      );
      if (await takeBack([old], adding: fixed)) return true;
      try {
        keepIn?.call(inbox);
      } catch (e) {
        debugPrint('An entry that didn’t go in is still on the phone: $e');
      }
      return false;
    } finally {
      swapping = false;
    }
  }

  /// [swap] has written an entry that isn't in [waiting] yet: what waits
  /// isn't written meanwhile, or the entry would be in neither place.
  bool swapping = false;

  /// Cash counted here (#119), waiting for the computer as entries do.
  final List<PhoneCount> _counts;
  List<PhoneCount> get counts => List.unmodifiable(_counts);

  /// Nothing here that the computers haven't got: nothing waiting, and
  /// nothing in the phone's ledger that no computer has applied yet.
  bool get nothingOnTheWay => nothingWaiting && _snapshot.mine.isEmpty;

  /// Nothing here for the computer.
  bool get nothingWaiting =>
      _waiting.isEmpty && _made.isEmpty && _counts.isEmpty;

  /// Throws [PhoneNotKeptException], as [add] does.
  void addCount(PhoneCount count) =>
      _change(PhoneSaving.count, () => _counts.add(count));

  /// Throws [PhoneNotKeptException] when it can't be written: it still waits.
  void removeCount(String id) => _change(
    PhoneSaving.removal,
    () => _counts.removeWhere((c) => c.id == id),
  );

  /// Whether the computer takes a count of [accountId] in: a cash account
  /// in its last copy.
  bool countable(String accountId) =>
      _snapshot.accounts.any((a) => a.id == accountId && a.cash);

  /// What goes to the folder now: entries typed after a count wait for it
  /// ([sendingOf]).
  PhoneInbox get sending => sendingOf(inbox, countable);

  /// [account]'s balance with what waits here: entries, and a count.
  int balanceOf(PhoneAccount account) => balanceNow(account, _waiting, _counts);

  /// What [account]'s rows hold through today, with what waits here: what
  /// a count today measures, as the computer's does.
  int heldToday(PhoneAccount account) {
    final n = now();
    return balanceNow(
      account,
      _waiting,
      _counts,
      DateTime(n.year, n.month, n.day),
    );
  }

  /// The phone's clock: the screens set it to theirs, so a page opened
  /// over them (New category) reads the same day.
  DateTime Function() now = DateTime.now;

  /// Categories made on this phone, waiting for the Mac as its entries do.
  final List<PhoneCategory> _made = [];

  PhoneSnapshot get snapshot => _snapshot;
  List<PhoneEntry> get waiting => List.unmodifiable(_waiting);
  List<PhoneCategory> get made => List.unmodifiable(_made);

  /// The ledger's categories, then the ones made here.
  List<PhoneCategory> get categories => [..._snapshot.categories, ..._made];

  /// The category called [name], made now unless there is one already
  /// (whatever its capitals), with the [plan] and the account it's paid
  /// from ([paidFromId]) its New category page set. Throws
  /// [PhoneNotKeptException], as [add] does.
  PhoneCategory categoryCalled(
    String name,
    Currency currency, {
    CategoryPlan? plan,
    String? paidFromId,
    CategoryType? type,
    bool outOfMonth = false,
    int? paysLoan,
    Importance importance = Importance.mustHave,
  }) {
    final already = categoryNamed(categories, name);
    if (already != null) return already;
    final random = Random.secure();
    final category = PhoneCategory(
      id: 'new-${[for (var i = 0; i < 8; i++) random.nextInt(256).toRadixString(16).padLeft(2, '0')].join()}',
      name: name.trim(),
      leftMinor: 0,
      currency: currency,
      madeHere: true,
      plan: plan,
      paidFromId: paidFromId,
      type: type,
      outOfMonth: outOfMonth,
      paysLoan: paysLoan,
      importance: importance,
      // A bill's date shows here as the computer's bills do.
      due: plan?.kind == PlanKind.byDate ? plan?.due : null,
    );
    _change(PhoneSaving.category, () => _made.add(category));
    return category;
  }

  /// Whether an entry waiting here is filed in [id], wholly or in part.
  bool hasEntriesIn(String id) =>
      _waiting.any((e) => e.categoryIds.contains(id));

  /// Puts what its page now says into the category [id] made here,
  /// keeping its id, so the entries filed in it stay there (#243). False
  /// when the computer has taken it in meanwhile. Throws
  /// [PhoneNotKeptException], as [add] does.
  bool changeCategory(
    String id,
    String name,
    Currency currency, {
    CategoryPlan? plan,
    String? paidFromId,
    CategoryType? type,
    Importance importance = Importance.mustHave,
  }) {
    final at = _made.indexWhere((c) => c.id == id);
    if (at < 0) return false;
    final was = _made[at];
    final changed = PhoneCategory(
      id: id,
      name: name.trim(),
      leftMinor: 0,
      currency: currency,
      madeHere: true,
      plan: plan,
      paidFromId: paidFromId,
      type: type,
      importance: importance,
      due: plan?.kind == PlanKind.byDate ? plan?.due : null,
      // What it was made for stays: a card it pays, a goal left out.
      paysLoan: was.paysLoan,
      outOfMonth: was.outOfMonth,
    );
    _change(PhoneSaving.category, () => _made[at] = changed);
    return true;
  }

  /// Takes back a category made here, and the entries filed in it. Throws
  /// [PhoneNotKeptException] when it can't be written: all still wait.
  void removeCategory(String id) => _change(PhoneSaving.removal, () {
    _made.removeWhere((c) => c.id == id);
    _waiting.removeWhere((e) => e.categoryIds.contains(id));
    // The cash was still counted: its difference goes to Not categorized.
    for (var i = 0; i < _counts.length; i++) {
      final c = _counts[i];
      if (c.categoryId == id) _counts[i] = c.uncategorized();
    }
  });

  set snapshot(PhoneSnapshot value) {
    _snapshot = value;
    _dropTaken();
    notifyListeners();
  }

  /// Puts [entry] in and keeps it on the phone. Throws
  /// [PhoneNotKeptException] when it can't be kept, and it isn't in.
  void add(PhoneEntry entry) =>
      _change(PhoneSaving.transaction, () => _waiting.add(entry));

  /// Deletes an entry on its way to the computer: from what waits here, or
  /// its rows in the phone's ledger, as a change the computers see. Throws
  /// [PhoneNotKeptException] when it couldn't, and it is still there.
  Future<void> remove(String id) async {
    if (phoneRowOf(id) == null) {
      _change(
        PhoneSaving.removal,
        () => _waiting.removeWhere((e) => e.id == id),
      );
    } else if (!await takeBack([id], saving: PhoneSaving.removal)) {
      throw PhoneNotKeptException(
        PhoneSaving.removal,
        StateError('The ledger kept the row'),
      );
    }
  }

  /// Puts [entry] where the waiting one with its id is, so the computer
  /// never gets both. False when there is none: taken in, or deleted.
  /// Throws [PhoneNotKeptException], as [add] does.
  bool replace(
    PhoneEntry entry, {
    PhoneSaving saving = PhoneSaving.transaction,
  }) {
    final at = _waiting.indexWhere((e) => e.id == entry.id);
    if (at < 0) return false;
    // Still in the place of the one it was correcting (#298).
    final fixed = entry.inPlaceOf(_waiting[at].replaces);
    _change(saving, () => _waiting[at] = fixed);
    return true;
  }

  /// The computer's ledger says it has taken in the entry [id].
  bool wasTaken(String id) =>
      _snapshot.taken[device]?.entries.contains(id) ?? false;
}

/// The phone keeps dark Blue eclipse until its own turn at the new colors
/// (owner, 2026-10-09: "Let's start with just the computer"). Called before
/// the phone's screens are built, by the app, the preview and the tests.
void usePhoneColors() =>
    Mid.palette = Palette.of(blueEclipseScheme, Brightness.dark);

/// The phone app's frame: its look and its words, around [child].
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'BetterBudget',
    theme: appTheme(),
    locale: LanguageScope.maybeOf(context)?.locale,
    supportedLocales: supportedLocales,
    localizationsDelegates: Words.localizationsDelegates,
    localeListResolutionCallback: (preferred, _) => resolveLocale(preferred),
    // A line picked in a dropdown can hold off the taps that follow it. The
    // phone's own bars take the page's light or dark (#534 piece 5).
    builder: (context, screens) => AnnotatedRegion<SystemUiOverlayStyle>(
      value: Mid.isLight
          ? SystemUiOverlayStyle.dark.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Mid.ground,
              systemNavigationBarIconBrightness: Brightness.dark,
            )
          : SystemUiOverlayStyle.light.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Mid.ground,
              systemNavigationBarIconBrightness: Brightness.light,
            ),
      child: _TapHold(child: screens!),
    ),
    home: child,
  );
}

/// The phone's screens on a [store] that is already filled: tests, and the
/// preview on invented figures.
class PhoneApp extends StatelessWidget {
  const PhoneApp({
    super.key,
    required this.store,
    this.now,
    this.problems,
    this.onAnswer,
  });
  final PhoneStore store;
  final Future<bool> Function(PhoneAnswer answer)? onAnswer;

  /// The clock, so a test can hold it still.
  final DateTime Function()? now;
  final ProblemLog? problems;

  @override
  Widget build(BuildContext context) => PhoneFrame(
    child: PhoneHome(
      store: store,
      now: now ?? DateTime.now,
      problems: problems,
      onAnswer: onAnswer,
    ),
  );
}

String _clock(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// An entry's amount as the ledger shows it: money in with a plus, money
/// out with a minus.
String _signed(int minor, Currency currency) =>
    '${minor > 0 ? '+' : ''}${formatMoney(minor, currency: currency)}';

/// When the figures came from the computer. Gold once they aren't today's:
/// older figures look the same as fresh ones otherwise.
class _FromMac extends StatelessWidget {
  const _FromMac({required this.made, required this.today});
  final DateTime made;
  final DateTime today;

  /// Nothing has come in for more than a day (#765): the owner's phone took
  /// nothing in for two weeks while this line only showed an old date, in
  /// gold, on Budget. Said in a sentence, in ordinary ink, and on the
  /// Ledger page too while it lasts.
  static bool behind(DateTime made, DateTime today) =>
      today.difference(made) > const Duration(days: 1);

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    if (behind(made, today)) {
      return Text(
        t.phoneBehindSince(shortDate(made)),
        key: const ValueKey('from-mac'),
        style: onest(14, weight: 600),
      );
    }
    return Text(
      _sameDay(made, today)
          ? t.phoneFromMacToday(_clock(made))
          : t.phoneFromMacOn(fullDate(made), _clock(made)),
      key: const ValueKey('from-mac'),
      style: onest(13, color: Mid.ink2),
    );
  }
}

/// An amount with its cents while the line has room for them (owner,
/// 2026-10-07: "show the full tugrik amount if there is room").
class _RoomMoney extends StatelessWidget {
  const _RoomMoney(
    this.minor,
    this.currency, {
    required this.room,
    this.spokenFor = false,
    this.ahead = false,
    this.short = false,
  });
  final int minor;

  /// The budget is short in this currency: what a category has left isn't
  /// all there, so it isn't green, as on the computer.
  final bool short;

  /// Past this paycheck's part, which its month still covers: not red
  /// (#468).
  final bool ahead;
  final Currency currency;

  /// Money waiting for a bill: drawn lighter than money free to spend.
  final bool spokenFor;

  /// The width this amount may take.
  final double room;

  static const double size = 18;

  static double width(String text) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: onest(size, weight: 600, tabular: true),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final w = painter.width;
    painter.dispose();
    return w;
  }

  @override
  Widget build(BuildContext context) {
    final full = formatMoney(minor, currency: currency);
    final text = width(full) <= room
        ? full
        : formatMoney(minor, showCents: false, currency: currency);
    return Text(
      text,
      maxLines: 1,
      softWrap: false,
      // As on the computer (#326, #327): green has money, gray has none,
      // coral is short; a bill's money is the lighter weight.
      style: onest(
        size,
        weight: spokenFor ? 400 : 600,
        tabular: true,
        color: minor < 0 && !ahead
            ? Mid.coral
            : minor < 0
            ? Mid.ink
            : minor == 0
            ? Mid.ink3
            : short
            ? Mid.ink2
            : Mid.green,
      ),
    );
  }
}

/// One line of a split as it is typed: its category, its share, and
/// whether that share goes the other way from the receipt ([back]: a shirt
/// returned on a receipt for groceries).
typedef _Line = ({String categoryId, String typed, bool back});

/// A line's share, signed as the receipt is: the other way is below zero.
int _share(_Line l, Currency currency) =>
    (l.back ? -1 : 1) * typedAmountMinor(l.typed, currency);

/// A split line's share as it reads: a line the other way from the receipt
/// carries its sign ("+₮37,500" for a shirt returned), the rest none.
String _lineShown(_Line l, bool moneyIn, Currency currency) =>
    '${l.back ? (moneyIn ? '−' : '+') : ''}${typedAmountShown(l.typed, currency)}';

/// The entry being typed. Held above the two screens, so a look at Budget
/// doesn't lose it.
class _Draft extends ChangeNotifier {
  String typed = '';

  /// Money coming in, a refund or income, chosen with the +/− beside the
  /// amount. Money out until then.
  bool moneyIn = false;

  /// Nothing until it is typed: a payee filled in ahead is saved by mistake.
  String? payee;
  String? categoryId;

  /// The account chosen under Paid from; null until one is.
  String? accountId;

  /// Null is today.
  DateTime? date;

  /// The time of day (#909), once it was picked ([timePicked]) or came with
  /// the entry opened to change ([timeKept]). Until then it's the time now,
  /// today, and none on another day.
  String? time;
  bool timePicked = false;
  bool timeKept = false;

  /// The time and day [keepTime] was given, for a day changed and put back.
  (String?, DateTime?) _kept = (null, null);

  String? timeAt(DateTime now) =>
      timePicked || timeKept ? time : (date == null ? timeKey(now) : null);

  void pickTime(String picked) {
    time = picked;
    timePicked = true;
  }

  /// The time an entry was saved with, or none; [date] is set first.
  void keepTime(String? of) {
    _kept = (of, date);
    time = of;
    timePicked = false;
    timeKept = true;
  }

  /// Another day: a time nobody picked was the other day's.
  void moveTo(DateTime? day) {
    if (day != date && !timePicked) time = day == _kept.$2 ? _kept.$1 : null;
    date = day;
  }

  /// One receipt over several categories: each category and what is typed
  /// for it. [categoryId] is then [phoneSplitId]. Empty for one category.
  List<_Line> lines = [];

  /// The waiting entry being changed, opened from the waiting list: Save
  /// puts this in its place. Null for a new entry.
  String? editing;

  /// The box under the category: remember it for the payee (#403). Off
  /// until ticked.
  bool remember = false;

  /// What's written under Memo (#386); null while nothing is.
  String? memo;

  bool get isSplit => lines.isNotEmpty;

  void change(VoidCallback make) {
    make();
    notifyListeners();
  }

  /// Files the entry in [category]. An account among [accounts] that isn't
  /// in its currency can't be used with it: the row is empty again, not
  /// kept out of sight to come back when the category changes.
  void choose(PhoneCategory category, List<PhoneAccount> accounts) =>
      change(() {
        categoryId = category.id;
        lines = [];
        // Money moved is never money in, and never to the account it left.
        // Nor is anyone paid: a payee typed before isn't kept out of sight.
        if (category.transfer) {
          moneyIn = false;
          payee = null;
          if (accountId == category.id) accountId = null;
        }
        if (!category.isIncome &&
            !accounts.any(
              (a) => a.id == accountId && a.currency == category.currency,
            )) {
          accountId = null;
        }
        // A pay comes into the one account it goes into: no choice to
        // make, so it is shown filled.
        if (category.payInto case final into?) accountId = into;
        fit(category.currency);
      });

  /// Cents [currency] can't hold are cut from what is typed: read in the
  /// new currency they'd be another amount.
  void fit(Currency currency) {
    final point = typed.indexOf('.');
    if (point < 0) return;
    final decimals = currency.decimals;
    typed = decimals == 0
        ? typed.substring(0, point)
        : typed.substring(0, min(typed.length, point + 1 + decimals));
  }

  /// Money out to money in, and back. Income is only for money in, so it
  /// isn't left chosen on money out.
  void flipSign() => change(() {
    moneyIn = !moneyIn;
    if (!moneyIn &&
        (categoryId == phoneIncomeId || phonePayOf(categoryId ?? '') != null)) {
      categoryId = null;
    }
    // Income is only for money in, on a split's line too.
    if (!moneyIn) {
      lines = [
        for (final l in lines)
          if (l.categoryId != phoneIncomeId && phonePayOf(l.categoryId) == null)
            l,
      ];
      if (lines.isEmpty && categoryId == phoneSplitId) categoryId = null;
    }
  });

  /// Ready for the next entry, Paid from included: kept, a cash taxi would
  /// put every later entry on Cash.
  void clear() => change(() {
    typed = '';
    moneyIn = false;
    payee = null;
    categoryId = null;
    accountId = null;
    date = null;
    time = null;
    timePicked = false;
    timeKept = false;
    lines = [];
    editing = null;
    remember = false;
    memo = null;
  });
}

/// A section's heading on Budget: the type its categories are, or null for
/// **Saved**, the safety net.
class _SectionMark {
  const _SectionMark(this.type);
  final CategoryType? type;
}

/// Budget's categories in the computer's sections (owner, 2026-12-15, #426:
/// "phone should be the same"): As needed (those in no group, then each
/// group under its name, A to Z, #100), Recurring payments, Savings goals,
/// then Saved. A lone section has no heading, but
/// Recurring payments always does, as it carries what is still to assign.
/// A string is a group's heading.
List<Object> _inSections(List<PhoneCategory> categories) {
  List<PhoneCategory> of(CategoryType type) => [
    for (final c in categories)
      if (!c.saved && c.kind == type) c,
  ];
  final spend = [
    for (final c in categories)
      if (!c.saved && isAsNeeded(c.kind)) c,
  ];
  // One heading whatever the case, as first spelt.
  final groups = <String, String>{
    for (final g in [for (final c in spend.reversed) ?c.group])
      g.toLowerCase(): g,
  };
  final keys = groups.keys.toList()..sort();
  final sections = <(CategoryType?, List<Object>)>[
    (
      CategoryType.dayToDay,
      [
        ...spend.where((c) => c.group == null),
        for (final g in keys) ...[
          groups[g]!,
          ...spend.where((c) => c.group?.toLowerCase() == g),
        ],
      ],
    ),
    (CategoryType.bill, _byRepeat(of(CategoryType.bill))),
    (CategoryType.goal, _goalsByDate(of(CategoryType.goal))),
    (
      null,
      [
        for (final c in categories)
          if (c.saved) c,
      ],
    ),
  ].where((s) => s.$2.isNotEmpty).toList();
  return [
    for (final (type, rows) in sections) ...[
      // Named even alone: its line says what the amounts are (#856).
      _SectionMark(type),
      ...rows,
    ],
  ];
}

/// Savings goals as the computer lists them: one that's behind first, then
/// the soonest date, one with no date ahead last; ties by name.
List<PhoneCategory> _goalsByDate(List<PhoneCategory> goals) {
  int rank(PhoneCategory c) => c.behind
      ? 0
      : c.due == null
      ? 2
      : 1;
  return goals..sort((a, b) {
    final r = rank(a).compareTo(rank(b));
    if (r != 0) return r;
    final at = (a.due ?? DateTime(9999)).compareTo(b.due ?? DateTime(9999));
    return at != 0 ? at : compareNames(a.name, b.name);
  });
}

/// A how-often group's heading under Recurring payments.
class _RepeatMark {
  const _RepeatMark(this.key);
  final RepeatKey key;
}

/// The recurring payments grouped by how often they come, as on the
/// computer (owner, 2026-12-02, sketch A): every month first, a heading
/// over each group only with two or more, and inside a group by the day
/// of the month or the date it waits on, so nothing moves all month.
List<Object> _byRepeat(List<PhoneCategory> dated) {
  // A category made here carries its plan; the computer's carry their group.
  RepeatKey? keyOf(PhoneCategory c) =>
      c.repeat ?? (c.plan == null ? null : repeatOf(c.plan!));
  DateTime placeOf(PhoneCategory c) =>
      c.repeatAt ??
      (c.plan == null ? DateTime(9999) : repeatPlace(c.plan!, due: c.due));
  final payments = [
    for (final c in dated)
      if (keyOf(c) != null) c,
  ];
  payments.sort((a, b) {
    final g = compareRepeat(keyOf(a)!, keyOf(b)!);
    if (g != 0) return g;
    final at = placeOf(a).compareTo(placeOf(b));
    return at != 0 ? at : compareNames(a.name, b.name);
  });
  final keys = {for (final c in payments) keyOf(c)!};
  RepeatKey? last;
  return [
    // Dated with nothing to group by: first, before any heading.
    for (final c in dated)
      if (keyOf(c) == null) c,
    for (final c in payments) ...[
      if (keys.length > 1 && keyOf(c) != last) _RepeatMark(last = keyOf(c)!),
      c,
    ],
  ];
}

/// A group's name over its categories on Budget (#100).
class _GroupHeading extends StatelessWidget {
  const _GroupHeading(this.name);
  final String name;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
    child: Text(
      name,
      key: ValueKey('group-heading-$name'),
      style: onest(14, weight: 600, color: Mid.ink2),
    ),
  );
}

/// A section's name over its categories on Budget: larger and in full ink,
/// so a group's heading inside it reads as under it.
class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.type, {this.toSetAside});

  final CategoryType? type;

  /// What this period's recurring payments still ask to be assigned, as
  /// the computer says it beside its heading (owner, 2026-12-02).
  final String? toSetAside;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Semantics(
              header: true,
              child: Text(
                switch (type) {
                  CategoryType.dayToDay ||
                  CategoryType.fund => context.t.planTypeDay,
                  CategoryType.bill => context.t.phoneBills,
                  CategoryType.goal => context.t.goalsTitle,
                  null => context.t.planSaved,
                },
                key: ValueKey(
                  type == CategoryType.bill
                      ? 'bills-heading'
                      : 'section-heading-${type?.name ?? 'saved'}',
                ),
                style: onest(16, weight: 700),
              ),
            ),
            const SizedBox(width: 12),
            // What the amounts under it are (#856).
            Expanded(
              child: Text(
                switch (type) {
                  CategoryType.dayToDay ||
                  CategoryType.fund => context.t.budgetAvailable,
                  CategoryType.bill => context.t.budgetSetAsideSoFar,
                  CategoryType.goal || null => context.t.budgetSavedSoFar,
                },
                textAlign: TextAlign.end,
                style: onest(14, weight: 600),
              ),
            ),
          ],
        ),
        if (toSetAside case final s?)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              s,
              key: const ValueKey('recurring-to-set-aside'),
              style: onest(13.5, color: Mid.ink2, tabular: true),
            ),
          ),
      ],
    ),
  );
}

/// The phone's two screens (owner, 2026-10-08): **Ledger**, where the app
/// opens and a transaction is typed, and **Budget**, what is left in each
/// category, with the switch between them along the bottom.
class PhoneHome extends StatefulWidget {
  const PhoneHome({
    super.key,
    required this.store,
    required this.now,
    this.onRefresh,
    this.onAnswer,
    this.problems,
    this.note,
  });
  final PhoneStore store;
  final DateTime Function() now;

  /// Makes the answer to what [PhoneStore.asking] holds; null in the
  /// preview, which asks nothing.
  final Future<bool> Function(PhoneAnswer answer)? onAnswer;

  /// A line across the top: the demo says its figures are made up.
  final String? note;

  /// Reads the ledger from the folder again, on a pull down; null when
  /// there is no folder to read (the preview).
  final Future<void> Function()? onRefresh;

  /// Recent problems (#294), at the foot of Budget while there are any;
  /// null in the preview.
  final ProblemLog? problems;

  @override
  State<PhoneHome> createState() => _PhoneHomeState();
}

class _PhoneHomeState extends State<PhoneHome> {
  final _draft = _Draft();

  /// Ledger, Budget or Savings (#533), the tab shown.
  var _tab = 0;

  /// The Savings stop Budget's step band asked for.
  final _savingsAt = ValueNotifier<int?>(null);

  /// The Savings tab, from another: open on the step they're on, which a
  /// change elsewhere may have moved on (code review, #533). Tapped again
  /// while on it, it stays where it is.
  void _openSavings() {
    if (_tab != 2) {
      final r = _readinessFor(widget.store.snapshot, widget.now());
      if (r != null) _savingsAt.value = _savingsStopOf(r);
    }
    setState(() => _tab = 2);
  }

  void _toSavings(ReadyStep step) {
    _savingsAt.value = step.index;
    setState(() => _tab = 2);
  }

  @override
  void initState() {
    super.initState();
    // A home built again (the key or the folder asked for anew) has no
    // reconcile open, whatever the last one left: its tabs are there.
    widget.store.reconciling.value = false;
    widget.store.now = widget.now;
    _open = _openShown;
    widget.store.addListener(_settingChanged);
    widget.store.news.addListener(_brought);
    widget.store.corrected.addListener(_sayCorrected);
    widget.store.asking.addListener(_asked);
    widget.store.registerRequest.addListener(_showRegister);
    for (final l in _sentWaitsOn(widget.store)) {
      l.addListener(_takeSent);
    }
    // What the first look brought in was set before this screen was up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _brought();
      _sayCorrected();
      _asked();
      _takeSent();
    });
  }

  /// What a sent file waits on: itself, the ledger, and an import or
  /// reconcile already open, which it doesn't break into.
  List<Listenable> _sentWaitsOn(PhoneStore store) => [
    store.sent,
    store,
    store.importing,
    store.reconciling,
  ];

  /// A bank file sent from another app, taken once nothing is in its way.
  void _takeSent() {
    final store = widget.store;
    final file = store.sent.value;
    if (file == null ||
        !mounted ||
        store.snapshot.data == null ||
        store.importing.value ||
        store.reconciling.value) {
      return;
    }
    store.sent.value = null;
    // After this frame: a listener may be called while something builds.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        _openSentFile(context, store: store, file: file, today: widget.now()),
      );
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// The Accounts page asked the Ledger tab to narrow to an account (#529):
  /// the tab is shown; the register takes the account.
  void _showRegister() {
    if (widget.store.registerRequest.value != null && mounted && _tab != 0) {
      setState(() => _tab = 0);
    }
  }

  /// What was last opened by itself, so a question is put once and the line
  /// at the top is what opens it again.
  String? _openedFor;
  var _opening = false;

  void _asked() {
    final asking = widget.store.asking.value;
    if (asking == null || !mounted) return;
    if (asking.digest == _openedFor) return;
    _openedFor = asking.digest;
    _openAsking();
  }

  Future<void> _openAsking() async {
    final asking = widget.store.asking.value;
    final onAnswer = widget.onAnswer;
    if (asking == null || onAnswer == null || _opening || !mounted) return;
    _opening = true;
    try {
      final answer = await showPhoneAsking(context, asking);
      // An answer that wasn't made, for what was asked changed meanwhile, is
      // asked again: the next look puts the question up as new.
      if (answer != null && !await onAnswer(answer)) _openedFor = null;
    } finally {
      _opening = false;
    }
  }

  /// The amount pad, over the register, with Back to it.
  /// Done when the pad is closed again.
  Future<void> _openPad() {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: Mid.ground,
          body: SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    key: const ValueKey('pad-back'),
                    icon: Icon(Icons.arrow_back_rounded, color: Mid.ink),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                Expanded(
                  child: _EntryScreen(
                    store: widget.store,
                    draft: _draft,
                    now: widget.now,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void didUpdateWidget(PhoneHome old) {
    super.didUpdateWidget(old);
    widget.store.now = widget.now;
    if (old.store != widget.store) {
      old.store.removeListener(_settingChanged);
      widget.store.addListener(_settingChanged);
      _setting = _inSetup;
      _open = _openShown;
      for (final l in _sentWaitsOn(old.store)) {
        l.removeListener(_takeSent);
      }
      for (final l in _sentWaitsOn(widget.store)) {
        l.addListener(_takeSent);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _takeSent());
    }
  }

  @override
  void dispose() {
    widget.store.removeListener(_settingChanged);
    widget.store.news.removeListener(_brought);
    widget.store.corrected.removeListener(_sayCorrected);
    widget.store.asking.removeListener(_asked);
    widget.store.registerRequest.removeListener(_showRegister);
    for (final l in _sentWaitsOn(widget.store)) {
      l.removeListener(_takeSent);
    }
    _draft.dispose();
    _savingsAt.dispose();
    super.dispose();
  }

  /// What the app put right in Had before the budget (#881), said once: no
  /// Undo, for it isn't what this person did.
  void _sayCorrected() {
    final corrected = widget.store.corrected.value;
    if (corrected.isEmpty || !mounted) return;
    widget.store.corrected.value = const [];
    final said = hadCorrectedLabel(context.t, corrected);
    if (said == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: phoneSnackTime,
          key: const ValueKey('had-before-corrected'),
          backgroundColor: Mid.raised,
          content: Text(said, style: onest(15, color: Mid.ink)),
        ),
      );
  }

  /// What another computer's changes brought in, said as the computer's
  /// popup says it: no Undo, for it isn't what this person did.
  void _brought() {
    final news = widget.store.news.value;
    if (news.isEmpty || !mounted) return;
    final one = news.length == 1 ? news.single : null;
    // An erase or a restore among them is what is said (#451).
    final acted = news.lastWhere((n) => n.act != null, orElse: () => news.last);
    final label =
        actLabel(context.t, acted.act, from: acted.from) ??
        combinedLabel(
          context.t,
          transactions: news.fold(0, (s, n) => s + n.transactions),
          others: news.fold(0, (s, n) => s + n.others),
          payee: one?.payee,
          from: one?.from,
        );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: phoneSnackTime,

          key: const ValueKey('brought-in'),
          backgroundColor: Mid.raised,
          content: Text(label, style: onest(15, color: Mid.ink)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => _setting
      ? _PhoneBudgetSwitcher.shows(widget.store)
            // A budget made later opens on its own setup: the switcher
            // above it is the way back (#675).
            ? Scaffold(
                backgroundColor: Mid.ground,
                body: SafeArea(
                  bottom: false,
                  child: Column(
                    children: [
                      _PhoneBudgetSwitcher(store: widget.store),
                      Expanded(
                        child: MediaQuery.removePadding(
                          context: context,
                          removeTop: true,
                          child: _PhoneSetup(
                            store: widget.store,
                            now: widget.now,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : _PhoneSetup(store: widget.store, now: widget.now)
      : _home(context);

  /// A ledger that has never had an account, as one started on the phone
  /// has, opens on setup (#534).
  bool get _inSetup {
    final data = widget.store.snapshot.data;
    return data != null && inSetup(data);
  }

  late var _setting = _inSetup;

  /// Setup starts or ends: done, Budget opens, where the first steps are,
  /// as on the computer.
  void _settingChanged() {
    final now = _inSetup;
    final open = _openShown;
    if ((now == _setting && open == _open) || !mounted) return;
    setState(() {
      // Setup finished opens Budget; another budget opened keeps the tab,
      // unless it was Savings, the first budget's only (#675).
      if (!now && _setting && open == _open) _tab = 1;
      if (open.$1 != null && _tab == 2) _tab = 1;
      _setting = now;
      _open = open;
    });
  }

  /// The budget open here and how many there are: a change redraws the
  /// tabs (#675).
  (int?, int) get _openShown {
    final data = widget.store.snapshot.data;
    return (data?.viewing?.id, data?.budgets.length ?? 0);
  }

  late (int?, int) _open;

  Widget _home(BuildContext context) {
    final t = context.t;
    // The phone's Back on Budget or Savings goes to Ledger, not out of the
    // app.
    // Savings is the first budget's only (#675).
    final data = widget.store.snapshot.data;
    final savings = data != null && data.viewing?.id == null;
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _tab = 0);
      },
      child: Scaffold(
        backgroundColor: Mid.ground,
        body: SafeArea(
          child: Column(
            children: [
              if (widget.note case final note?)
                Container(
                  key: const ValueKey('phone-note'),
                  width: double.infinity,
                  color: Mid.card,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  child: Text(note, style: onest(13, color: Mid.ink2)),
                ),
              ValueListenableBuilder<PhoneAsking?>(
                valueListenable: widget.store.asking,
                builder: (context, asking, _) =>
                    asking == null || widget.onAnswer == null
                    ? const SizedBox.shrink()
                    : PhoneAskingLine(asking: asking, onTap: _openAsking),
              ),
              // Which budget the tabs show (#675, piece 5). Savings is the
              // first budget's: opening another from it goes to Budget.
              _PhoneBudgetSwitcher(
                store: widget.store,
                onOpened: (id) {
                  if (id != null && _tab == 2 && mounted) {
                    setState(() => _tab = 1);
                  }
                },
              ),
              Expanded(
                child: IndexedStack(
                  index: _tab == 2 && !savings ? 0 : _tab,
                  children: [
                    // With the ledger's rows to show, Ledger is the register
                    // and the amount pad opens from Add (#527); figures made
                    // up (the demo) have no rows, so it opens on the pad.
                    widget.store.snapshot.data == null
                        ? _EntryScreen(
                            store: widget.store,
                            draft: _draft,
                            now: widget.now,
                          )
                        : _RegisterScreen(
                            store: widget.store,
                            now: widget.now,
                            onAdd: _openPad,
                          ),
                    _BudgetScreen(
                      store: widget.store,
                      now: widget.now,
                      onRefresh: widget.onRefresh,
                      problems: widget.problems,
                      // A category here starts an entry in it; what is
                      // already typed stays.
                      onCategory: (category) {
                        if (_draft.isSplit) {
                          // A split being typed keeps its lines: the
                          // category joins them, once.
                          if (_draft.lines.every(
                            (l) => l.categoryId != category.id,
                          )) {
                            _draft.change(
                              () => _draft.lines = [
                                ..._draft.lines,
                                (
                                  categoryId: category.id,
                                  typed: '',
                                  back: false,
                                ),
                              ],
                            );
                          }
                        } else {
                          _draft.choose(
                            category,
                            widget.store.snapshot.accounts,
                          );
                        }
                        setState(() => _tab = 0);
                        if (widget.store.snapshot.data != null) _openPad();
                      },
                      onSavings: _toSavings,
                    ),
                    _SavingsScreen(
                      store: widget.store,
                      now: widget.now,
                      show: _savingsAt,
                    ),
                  ],
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: widget.store.reconciling,
                builder: (context, reconciling, _) => reconciling && _tab == 0
                    ? const SizedBox.shrink()
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(height: 1, color: Mid.rule),
                          Row(
                            children: [
                              _SwitchItem(
                                key: const ValueKey('to-ledger'),
                                label: t.ledgerSectionLedger,
                                chosen: _tab == 0,
                                onTap: () => setState(() => _tab = 0),
                              ),
                              _SwitchItem(
                                key: const ValueKey('to-budget'),
                                label: t.ledgerSectionBudget,
                                chosen: _tab == 1,
                                onTap: () => setState(() => _tab = 1),
                              ),
                              // Only with the ledger's own figures to count
                              // from: the demo and the preview have none.
                              if (savings)
                                _SwitchItem(
                                  key: const ValueKey('to-savings'),
                                  label: t.ledgerSectionSavings,
                                  chosen: _tab == 2,
                                  onTap: _openSavings,
                                ),
                            ],
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwitchItem extends StatelessWidget {
  const _SwitchItem({
    super.key,
    required this.label,
    required this.chosen,
    required this.onTap,
  });
  final String label;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
      selected: chosen,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 56,
          child: Center(
            child: Text(
              label,
              style: onest(
                16,
                weight: chosen ? 600 : 400,
                color: chosen ? Mid.blue : Mid.ink2,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// What is left in each category, from the computer's last copy.
class _BudgetScreen extends StatefulWidget {
  const _BudgetScreen({
    required this.store,
    required this.now,
    required this.onCategory,
    this.onSavings,
    this.onRefresh,
    this.problems,
  });
  final PhoneStore store;
  final DateTime Function() now;
  final ValueChanged<PhoneCategory> onCategory;

  /// The step band's tap: Savings, on that step (#533).
  final ValueChanged<ReadyStep>? onSavings;
  final Future<void> Function()? onRefresh;
  final ProblemLog? problems;

  @override
  State<_BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<_BudgetScreen> {
  PhoneStore get store => widget.store;

  DateTime Function() get now => widget.now;
  ProblemLog? get problems => widget.problems;
  Future<void> Function()? get onRefresh => widget.onRefresh;

  /// The category whose row is open where it is (#528), one at a time.
  String? _open;

  /// "I'm done spending on Christmas this year" (#425): a sheet says
  /// what moves and the new part, then Move or Cancel; a snack bar with
  /// Undo after, as the computer's toast.
  Future<void> _goalDone(PhoneCategory category) async {
    final t = context.t;
    final a = category.goalAfter;
    if (a == null || (a.left <= 0 && a.still <= 0)) return;
    final today = dateOnly(widget.now());
    final p = goalPair(t, a.plan, a.goneBy, a.next, today);
    final name = splitEmoji(category.name).rest.trim();
    if (a.left <= 0) {
      // Nothing of that date is left to move: the forecast stops expecting
      // the rest (#819), said in a snack bar with Undo.
      final PhoneActed done;
      try {
        done = await store.actRow(
          PhoneSavingsAnswer({
            ReadyKeys.goalMoved(int.parse(category.id)): goalMovedValue(
              a.goneBy,
              today,
              0,
            ),
          }),
        );
      } catch (e) {
        debugPrint('Ending a goal\'s spending on the phone failed: $e');
        return;
      }
      if (!mounted) return;
      _saidWithUndo(
        context,
        store,
        done,
        t.goalDoneSpendingUndo(
          p.form,
          a.account,
          formatShort(a.still, currency: category.currency),
          name,
          p.last,
        ),
        'goal-moved',
      );
      return;
    }
    String m(int v) => formatShort(v, currency: category.currency);
    final whole = category.ready?.whole ?? a.plan.amount;
    final part = a.ifMoved ?? a.each;
    final byPay = store.snapshot.periodEnd != null;
    final go = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Mid.ground,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.goalMoveTitle(p.form, name, p.last, p.next),
                key: const ValueKey('goal-move-title'),
                style: onest(19, weight: 600, height: 1.3),
              ),
              const SizedBox(height: 12),
              Text(
                t.goalMoveBody(
                  p.form,
                  m(a.left),
                  name,
                  p.last,
                  p.next,
                  m(min(a.toward + a.left, whole)),
                  m(whole),
                ),
                key: const ValueKey('goal-move-body'),
                style: onest(15, height: 1.45),
              ),
              if (part != a.each) ...[
                const SizedBox(height: 10),
                Text(
                  byPay
                      ? t.goalMoveNeedsPay(
                          p.form,
                          name,
                          p.next,
                          m(part),
                          m(a.each),
                        )
                      : t.goalMoveNeedsMonth(
                          p.form,
                          name,
                          p.next,
                          m(part),
                          m(a.each),
                        ),
                  key: const ValueKey('goal-move-needs'),
                  style: onest(15, height: 1.45),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                key: const ValueKey('goal-move-confirm'),
                onPressed: () => Navigator.of(context).pop(true),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: Mid.fill,
                  foregroundColor: Mid.onFill,
                  textStyle: onest(17, weight: 600),
                ),
                child: Text(
                  t.goalMoveButton(
                    p.form,
                    formatShort(a.left, currency: category.currency),
                    name,
                    p.next,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                key: const ValueKey('goal-move-cancel'),
                onPressed: () => Navigator.of(context).pop(false),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  foregroundColor: Mid.blue,
                  side: BorderSide(color: Mid.rule),
                  textStyle: onest(17),
                ),
                child: Text(t.ledgerCancel),
              ),
            ],
          ),
        ),
      ),
    );
    if (go != true || !mounted) return;
    final id = int.parse(category.id);
    final PhoneActed done;
    try {
      done = await store.actRow(
        PhoneSavingsAnswer({
          ReadyKeys.goalMoved(id): goalMovedValue(a.goneBy, today, a.left),
        }),
      );
    } catch (e) {
      debugPrint('Moving a goal\'s leftover on the phone failed: $e');
      return;
    }
    if (!mounted) return;
    _saidWithUndo(
      context,
      store,
      done,
      t.goalLeftMovedUndo(
        p.form,
        formatShort(a.left, currency: category.currency),
        name,
        p.next,
      ),
      'goal-moved',
    );
  }

  /// Sets [category]'s Assigned and offers Undo in a snack bar, as the
  /// register's actions do; says why when the ledger refuses.
  Future<void> _assign(
    PhoneCategory category,
    int amount, {
    bool cleared = false,
  }) async {
    final t = context.t;
    final messenger = ScaffoldMessenger.of(context);
    final PhoneActed done;
    try {
      done = await store.actRow(PhoneAssign(int.parse(category.id), amount));
    } catch (e) {
      debugPrint('Assigning on the phone failed: $e');
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            persist: false,
            duration: phoneSnackTime,

            key: const ValueKey('assign-refused'),
            backgroundColor: Mid.raised,
            content: Text(
              t.ledgerCouldntSave,
              style: onest(15, color: Mid.ink),
            ),
          ),
        );
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: phoneSnackTime,

          key: const ValueKey('assign-done'),
          backgroundColor: Mid.raised,
          content: Text(
            cleared
                ? t.phoneAssignedCleared(category.name)
                : t.planAssignedTo(
                    formatShort(amount, currency: category.currency),
                    category.name,
                  ),
            style: onest(15, color: Mid.ink),
          ),
          action: SnackBarAction(
            label: t.ledgerUndo,
            textColor: Mid.blue,
            onPressed: () => unawaited(store.replay(done.undo)),
          ),
        ),
      );
  }

  /// Opens [category]'s Edit; what it saved is said in a snack bar with
  /// Undo, as the other changes on Budget are.
  Future<void> _edit(PhoneCategory category) async {
    final messenger = ScaffoldMessenger.of(context);
    final t = context.t;
    final done = await _openEditCategory(
      context,
      store: store,
      category: category,
    );
    if (done == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: phoneSnackTime,

          key: const ValueKey('edit-done'),
          backgroundColor: Mid.raised,
          content: Text(
            done.said ?? t.planEditedUndo(category.name),
            style: onest(15, color: Mid.ink),
          ),
          action: SnackBarAction(
            label: t.ledgerUndo,
            textColor: Mid.blue,
            onPressed: () => unawaited(store.replay(done.change.undo)),
          ),
        ),
      );
  }

  Future<void> _newCategory(BuildContext context) => _openNewCategory(
    context,
    store: store,
    currency: store.snapshot.accounts.firstOrNull?.currency ?? Currency.mnt,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final t = context.t;
      final snapshot = store.snapshot;
      final today = now();
      // The first steps after setup (#475) take the Savings band's spot
      // until they're done, as on the computer.
      final Widget? band = switch (snapshot.walk) {
        final walk? => _PhoneWalkBand(store: store, walk: walk),
        null => _stepBandOf(
          snapshot,
          store.waiting,
          today,
          onTap: widget.onSavings,
        ),
      };
      // What this period's recurring payments still ask to be assigned,
      // in the budget's currency, beside their heading (owner,
      // 2026-12-02); nothing said when nothing is.
      final inBudget = snapshot.budgetCurrency ?? Currency.mnt;
      var stillAsked = 0;
      for (final c in store.categories) {
        if (c.saved || c.due == null || c.kind == CategoryType.goal) continue;
        if (c.currency != inBudget) continue;
        // Paid already this period: what it asks covers money gone.
        if (c.spentMinor > 0) continue;
        final ask = (c.plannedMinor ?? 0) - c.assignedMinor;
        if (ask > 0) stillAsked += ask;
      }
      final periodEnd = snapshot.periodEnd;
      final toSetAside = stillAsked <= 0
          ? null
          : periodEnd != null
          ? t.planRecurringToSetAsidePay(
              formatShort(stillAsked, currency: inBudget),
              shortDate(
                DateTime(periodEnd.year, periodEnd.month, periodEnd.day + 1),
              ),
            )
          : t.planRecurringToSetAsideMonth(
              formatShort(stillAsked, currency: inBudget),
              monthName(t, today.month),
            );
      final listed = <Object>[
        for (final sum in snapshot.sums)
          _PhoneSum(
            sum,
            snapshot,
            today,
            onIncome: () => _openIncome(context, store: store, today: today),
            // By paycheck the line says the pay period's, so Reports
            // opens on its days (#704 reviews).
            onSpent: () => unawaited(
              _openSpending(
                context,
                store: store,
                now: () => today,
                days: _payDaysOf(snapshot, today),
              ),
            ),
          ),
        ?band,
        ..._inSections(store.categories),
      ];
      // "+ New category" ends As needed, near the top of the list.
      final after = listed.indexWhere(
        (x) => x is _SectionMark && !isAsNeeded(x.type),
      );
      final newAt = after < 0 ? listed.length : after;
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.planBudget, style: onest(20, weight: 600)),
                      if (!snapshot.onItsOwn) ...[
                        const SizedBox(height: 4),
                        _FromMac(made: snapshot.madeAt, today: today),
                      ],
                    ],
                  ),
                ),
                // Send feedback… (#92), in sight whenever Budget is open
                // (owner, 2026-10-30: at the foot of the bills it went
                // unseen).
                IconButton(
                  key: const ValueKey('report-problem'),
                  onPressed: () => openFeedback(context),
                  tooltip: t.reportProblem,
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 22),
                  color: Mid.ink2,
                ),
                // Settings (#534 piece 5, sketch A): beside Accounts, where
                // the phone's other pages open from.
                IconButton(
                  key: const ValueKey('to-settings'),
                  onPressed: () => _openSettings(
                    context,
                    store: store,
                    now: now,
                    problems: problems,
                  ),
                  tooltip: t.ledgerSettings,
                  icon: const Icon(Icons.settings_outlined, size: 22),
                  color: Mid.ink2,
                ),
                TextButton(
                  key: const ValueKey('to-accounts'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => _AccountsScreen(store: store, now: now),
                    ),
                  ),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    foregroundColor: Mid.blue,
                    textStyle: onest(15),
                  ),
                  child: Text(t.ledgerGroupAccounts),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: RefreshIndicator(
                onRefresh: onRefresh ?? () async {},
                notificationPredicate: (_) => onRefresh != null,
                color: Mid.blue,
                backgroundColor: Mid.raised,
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 12),
                  // The last line is Show archived, after the bills; Recent
                  // problems is in Settings (#534 piece 5).
                  itemCount: listed.length + 2,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    if (i == listed.length + 1) {
                      return _ArchivedLine(store: store);
                    }
                    if (i == newAt) {
                      return Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          key: const ValueKey('budget-new-category'),
                          onPressed: () => _newCategory(context),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(44, 44),
                            foregroundColor: Mid.blue,
                            textStyle: onest(16),
                          ),
                          child: Text(t.phoneNewCategory),
                        ),
                      );
                    }
                    final item = listed[i > newAt ? i - 1 : i];
                    if (item is _SectionMark) {
                      return _SectionHeading(
                        item.type,
                        toSetAside: item.type == CategoryType.bill
                            ? toSetAside
                            : null,
                      );
                    }
                    if (item is _RepeatMark) {
                      return _GroupHeading(
                        repeatGroupLabel(t, snapshot.data, item.key),
                      );
                    }
                    if (item is _PhoneStepBand || item is _PhoneWalkBand) {
                      return item as Widget;
                    }
                    if (item is _PhoneSum) return item;
                    if (item is String) return _GroupHeading(item);
                    final category = item as PhoneCategory;
                    return _CategoryRow(
                      category: category,
                      short: snapshot.sums.any(
                        (s) => s.over && s.pool.currency == category.currency,
                      ),
                      byPay: snapshot.periodEnd != null,
                      month: monthName(t, today.month),
                      onBudget: true,
                      today: today,
                      onGoalDone:
                          (category.goalAfter?.left ?? 0) > 0 ||
                              (category.goalAfter?.still ?? 0) > 0
                          ? () => _goalDone(category)
                          : null,
                      left: leftNow(category, store.waiting),
                      onTap: () => setState(
                        () => _open = _open == category.id ? null : category.id,
                      ),
                      open: _open == category.id
                          ? _OpenBudgetRow(
                              category: category,
                              // The computer's From October column (#672).
                              fromHead: snapshot.periodEnd != null
                                  ? t.planSumFromPay
                                  : t.planSumFromMonth(
                                      monthName(
                                        t,
                                        snapshot.beforeMonth ?? today.month,
                                      ),
                                    ),
                              left: leftNow(category, store.waiting),
                              free:
                                  snapshot.sums
                                      .map((s) => s.pool)
                                      .where(
                                        (p) => p.currency == category.currency,
                                      )
                                      .firstOrNull
                                      ?.notAssigned ??
                                  0,
                              spent: spentNow(category, store.waiting),
                              onAdd: () => widget.onCategory(category),
                              onMove: () => _openMove(
                                context,
                                store: store,
                                category: category,
                              ),
                              onAssign: (amount, {cleared = false}) =>
                                  _assign(category, amount, cleared: cleared),
                              onEdit: () => _edit(category),
                            )
                          : null,
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// One currency's sum at the top of Budget (#528, owner's pick of sketch
/// A): the computer's terms, each on a line with its sign, so it adds up
/// the same way, and the result under them. A term at zero is left out,
/// but for Income and the result.
/// A sum line that opens something when it has [onTap]: a row at least 44
/// tall, spoken as [label]; a plain line when it has none.
/// The pay period today is in, when the budget is by paycheck: what the
/// line under the sum says was spent.
({DateTime start, DateTime end})? _payDaysOf(
  PhoneSnapshot snapshot,
  DateTime today,
) {
  final data = snapshot.data;
  if (data == null || snapshot.periodEnd == null) return null;
  final p = budgetPeriod(today, data.budgetView().periodSchedule);
  return (start: p.start, end: p.end);
}

class _SumLineTap extends StatelessWidget {
  const _SumLineTap({
    required this.onTap,
    required this.label,
    required this.child,
    this.tapKey = const ValueKey('sum-income-open'),
  });
  final Key tapKey;
  final VoidCallback? onTap;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => onTap == null
      ? child
      : Semantics(
          button: true,
          hint: label,
          child: InkWell(
            key: tapKey,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Align(alignment: Alignment.centerLeft, child: child),
            ),
          ),
        );
}

class _PhoneSum extends StatefulWidget {
  const _PhoneSum(
    this.sum,
    this.snapshot,
    this.today, {
    this.onIncome,
    this.onSpent,
  });

  /// The line under the sum opens the Spending page on this month (#704).
  final VoidCallback? onSpent;
  final BudgetSum sum;
  final PhoneSnapshot snapshot;
  final DateTime today;

  /// Opens the Income page: the sum's Income line is its way in (#528).
  final VoidCallback? onIncome;

  @override
  State<_PhoneSum> createState() => _PhoneSumState();
}

/// One line, Left to assign or Over-allocated, as the computer's top is; a
/// tap opens the sum behind it (#856).
class _PhoneSumState extends State<_PhoneSum> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final sum = widget.sum, over = sum.over, amount = sum.pool.notAssigned;
    final c = sum.pool.currency;
    final tag = c == widget.snapshot.budgetCurrency ? '' : '-${c.code}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _open,
          child: InkWell(
            key: ValueKey('sum-line$tag'),
            onTap: () => setState(() => _open = !_open),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              decoration: BoxDecoration(
                border: Border.symmetric(
                  horizontal: BorderSide(color: Mid.rule),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      over
                          ? context.t.planKeyOverMixed
                          : context.t.planKeyNotAssigned,
                      style: onest(15, color: Mid.ink2),
                    ),
                  ),
                  Text(
                    formatGlance(amount.abs(), up: over, currency: c),
                    key: ValueKey('sum-line-amount$tag'),
                    style: onest(
                      18,
                      weight: 700,
                      tabular: true,
                      color: over
                          ? Mid.coral
                          : amount > 0
                          ? Mid.green
                          : Mid.ink,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    _open
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 22,
                    color: Mid.ink3,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _SumLines(
              sum,
              widget.snapshot,
              widget.today,
              onIncome: widget.onIncome,
              onSpent: widget.onSpent,
            ),
          ),
      ],
    );
  }
}

/// The sum behind Left to assign: the computer's terms, each on a line with
/// its sign.
class _SumLines extends StatelessWidget {
  const _SumLines(
    this.sum,
    this.snapshot,
    this.today, {
    this.onIncome,
    this.onSpent,
  });
  final BudgetSum sum;
  final PhoneSnapshot snapshot;
  final DateTime today;
  final VoidCallback? onIncome;
  final VoidCallback? onSpent;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final p = sum.pool, c = p.currency;
    final tag = c == snapshot.budgetCurrency ? '' : '-${c.code}';
    String short(int v) => formatShort(v, currency: c);
    final byPay = snapshot.periodEnd != null;
    final before = monthName(t, snapshot.beforeMonth ?? today.month);
    final (:label, :parts) = overWords(
      t,
      sum.cause,
      byPay: byPay,
      beforeMonth: before,
      short: short,
    );
    Widget line(
      String sign,
      String words,
      int figure, {
      Color? hue,
      String? key,
      String? note,
      VoidCallback? onTap,
    }) => _SumLineTap(
      onTap: onTap,
      label: t.phoneOpenIncome,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            SizedBox(
              width: 20,
              child: Text(sign, style: onest(16, color: Mid.ink3)),
            ),
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: words,
                  style: onest(15, color: Mid.ink2),
                  children: [
                    if (note != null)
                      TextSpan(
                        text: ' · $note',
                        style: onest(13, color: Mid.ink3),
                      ),
                  ],
                ),
              ),
            ),
            Text(
              short(figure),
              key: key == null ? null : ValueKey('$key$tag'),
              style: onest(
                16,
                weight: 600,
                color: hue ?? Mid.ink,
                tabular: true,
              ),
            ),
            if (onTap != null)
              SizedBox(
                width: 18,
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text('›', style: onest(20, color: Mid.ink3)),
                ),
              )
            else if (onIncome != null)
              const SizedBox(width: 18),
          ],
        ),
      ),
    );
    final over = sum.over;
    return Container(
      key: ValueKey('budget-sum$tag'),
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.fromLTRB(14, 10, 16, 12),
      decoration: BoxDecoration(
        color: Mid.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Mid.rule),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          line(
            '',
            t.planFitIncome,
            p.income,
            hue: p.income > 0 ? Mid.green : null,
            key: 'sum-income',
            note: p.toCome > 0 ? t.planFitToCome(short(p.toCome)) : null,
            onTap: onIncome,
          ),
          if (p.fromBefore > 0)
            line(
              '+',
              byPay ? t.planSumFromPay : t.planSumFromMonth(before),
              p.fromBefore,
              hue: Mid.green,
              key: 'sum-from',
            ),
          if (p.fromBefore < 0)
            line(
              '−',
              byPay ? t.planSumShortFromPay : t.planSumShortFromMonth(before),
              -p.fromBefore,
              hue: Mid.coral,
              key: 'sum-from',
            ),
          if (p.hadBefore > 0)
            line(
              '+',
              t.planSumHadBefore,
              p.hadBefore,
              hue: Mid.green,
              key: 'sum-had',
            ),
          // Overdrawn when it began (#617): it starts that much short.
          if (p.hadBefore < 0)
            line(
              '−',
              t.planSumOverdrawn,
              -p.hadBefore,
              hue: Mid.coral,
              key: 'sum-had',
            ),
          // What accounts added in the period held (owner, 2026-12-26).
          if (p.added != 0)
            line(
              p.added > 0 ? '+' : '−',
              t.planSumAdded,
              p.added.abs(),
              hue: p.added > 0 ? Mid.green : Mid.coral,
              key: 'sum-added',
            ),
          if (p.exchanged != 0)
            line(
              p.exchanged > 0 ? '+' : '−',
              t.planSumExchanged,
              p.exchanged.abs(),
              hue: p.exchanged > 0 ? Mid.green : null,
              key: 'sum-exchanged',
            ),
          // What reconcile adjustments did to the accounts (#902).
          if (p.adjusted != 0)
            line(
              p.adjusted > 0 ? '+' : '−',
              t.startBalanceAdjustments,
              p.adjusted.abs(),
              hue: p.adjusted > 0 ? Mid.green : null,
              key: 'sum-adjusted',
            ),
          if (sum.given != 0)
            line(
              '−',
              t.planAssigned,
              sum.given,
              hue: Mid.gold,
              key: 'sum-assigned',
            ),
          if (sum.aside > 0)
            line('−', t.planFitAside, sum.aside, key: 'sum-saved'),
          if (sum.overspent > 0)
            line(
              '−',
              t.planKeyOverspent,
              sum.overspent,
              hue: Mid.coral,
              key: 'sum-overspent',
            ),
          if (p.loose > p.oldDebt)
            line(
              '−',
              t.rowsTabUncategorized,
              p.loose - p.oldDebt,
              hue: Mid.coral,
              key: 'sum-loose',
            ),
          if (p.oldDebt > 0)
            line('−', t.planSumOldDebt, p.oldDebt, key: 'sum-old-debt'),
          if (p.later > 0)
            line(
              '−',
              byPay ? t.planSumLaterPay : t.planSumLaterMonth,
              p.later,
              hue: Mid.gold,
              key: 'sum-later',
            ),
          Divider(height: 14, color: Mid.rule),
          line(
            '=',
            over ? label : t.planKeyNotAssigned,
            p.notAssigned.abs(),
            hue: over
                ? Mid.coral
                : p.notAssigned > 0
                ? Mid.green
                : null,
            key: over ? 'assigned-over' : 'not-assigned',
          ),
          if (over && parts != null)
            Padding(
              padding: const EdgeInsets.only(left: 20, top: 2),
              child: Text(
                parts,
                key: ValueKey('over-parts$tag'),
                style: onest(13, color: Mid.ink2),
              ),
            ),
          // Under the sum, not a term of it: what went out this period, the
          // computer's line (#668). The phone shows today's period only.
          if (sum.spent > 0)
            _SumLineTap(
              onTap: onSpent,
              label: t.ledgerSectionSpending,
              tapKey: ValueKey('sum-spent-open$tag'),
              child: Padding(
                padding: const EdgeInsets.only(left: 20, top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        spentWords(
                          t,
                          sum,
                          byPay: byPay,
                          isCurrent: true,
                          month: monthName(t, today.month),
                        ),
                        key: ValueKey('sum-spent$tag'),
                        style: onest(14, color: Mid.ink2),
                      ),
                    ),
                    if (onSpent != null)
                      SizedBox(
                        width: 18,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Text('›', style: onest(20, color: Mid.ink3)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The Savings steps of a ledger, worked out once per copy from the
/// computer rather than on every entry typed.
final _readinessOf = Expando<(DateTime, Readiness)>('readiness');

/// The Savings step the household is on, first in Budget's list, as the
/// computer's Budget page shows it under its sum (#487; owner, 2026-11-17:
/// "I want the budget screen to encourage them to feed money into these
/// categories and track their progress"). Null with no ledger behind the
/// figures (the preview) or every step done or set aside.
///
/// It reads the period the rows under it read, [now]'s, and counts what
/// this phone has recorded in the fund and not yet taken in, as the fund's
/// own row does ([leftNow]).
_PhoneStepBand? _stepBandOf(
  PhoneSnapshot snapshot,
  Iterable<PhoneEntry> waiting,
  DateTime now, {
  ValueChanged<ReadyStep>? onTap,
}) {
  final data = snapshot.data;
  final r = _readinessFor(snapshot, now);
  if (data == null || r == null) return null;
  final step = r.current;
  if (step == null) return null;
  final fund = {for (final c in r.fundCategories) '${c.id}'};
  var change = 0;
  for (final e in waiting) {
    if (fund.contains(e.categoryId)) change += e.amountMinor;
    for (final l in e.lines) {
      if (fund.contains(l.categoryId)) change += l.amountMinor;
    }
  }
  return _PhoneStepBand(
    r: r,
    step: step,
    currency: savingsCurrency(data),
    fundChange: change,
    onTap: onTap == null ? null : () => onTap(step),
  );
}

/// The step's picture, its four marks, its name, its bar and how far
/// along it is. No Assign: the phone records and checks (ADR 0005), and
/// money is assigned on the computer.
class _PhoneStepBand extends StatelessWidget {
  const _PhoneStepBand({
    required this.r,
    required this.step,
    required this.currency,
    this.fundChange = 0,
    this.onTap,
  });
  final Readiness r;
  final ReadyStep step;
  final Currency currency;

  /// Opens Savings on this step (#533).
  final VoidCallback? onTap;

  /// What this phone's waiting entries put into or took out of the fund.
  final int fundChange;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final (:words, :value) = stepProgress(
      t,
      r,
      step,
      currency,
      fundChange: fundChange,
    );
    final tap = onTap;
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: SavingsPicture(stepPicture(step), size: 44)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StepMarkers(r: r, step: step),
              const SizedBox(height: 6),
              Text(
                stepTitle(t, step),
                key: const ValueKey('step-band-title'),
                style: onest(16, weight: 600),
              ),
              if (value != null) ...[
                const SizedBox(height: 8),
                StepBar(value: value, done: false, muted: false, width: null),
              ],
              if (words != null) ...[
                const SizedBox(height: 6),
                Text(
                  words,
                  key: const ValueKey('step-band-progress'),
                  style: onest(14, color: Mid.ink2, tabular: true),
                ),
              ],
            ],
          ),
        ),
        // It opens Savings on this step: said by the chevron, as a row
        // that opens a page is.
        if (tap != null)
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 12),
            child: Icon(Icons.chevron_right_rounded, color: Mid.ink2),
          ),
      ],
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: Mid.rule),
    );
    return Padding(
      key: const ValueKey('step-band'),
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: Mid.card,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
            child: row,
          ),
        ),
      ),
    );
  }
}

/// Send feedback… (#92): lls.mn's form in the phone's browser, with the
/// app's version and Android's filled in, or a popup saying where the form
/// is when the browser won't open.
Future<void> openFeedback(BuildContext context) async {
  final t = context.t;
  final opened = await openReportProblem(
    language: Localizations.localeOf(context).languageCode,
  );
  if (opened || !context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(t.reportProblemFailed),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    ),
  );
}

/// Send feedback…, the last line of the start's problem screens (#292).
/// Budget has it as a button beside Accounts.
class ReportProblemLine extends StatelessWidget {
  const ReportProblemLine({super.key});

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.only(top: 16),
      child: TextButton.icon(
        key: const ValueKey('report-problem'),
        onPressed: () => openFeedback(context),
        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
        label: Text(context.t.reportProblem),
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 44),
          foregroundColor: Mid.ink3,
          textStyle: onest(15),
        ),
      ),
    ),
  );
}

/// Show archived (n), above Recent problems, while the ledger holds any
/// archived category (#528): opens the page that lists them, each with Show
/// in menus.
class _ArchivedLine extends StatelessWidget {
  const _ArchivedLine({required this.store});
  final PhoneStore store;

  @override
  Widget build(BuildContext context) {
    final n = store.snapshot.data?.archivedCategories.length ?? 0;
    if (n == 0) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        key: const ValueKey('budget-archived'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => _ArchivedPage(store: store)),
        ),
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 44),
          foregroundColor: Mid.blue,
          textStyle: onest(16),
        ),
        child: Text(context.t.planShowArchived(n)),
      ),
    );
  }
}

/// The archived categories, each with Show in menus (a change the
/// computers see, with a snack bar's Undo).
class _ArchivedPage extends StatelessWidget {
  const _ArchivedPage({required this.store});
  final PhoneStore store;

  Future<void> _bring(BuildContext context, AccountInfo c) async {
    final messenger = ScaffoldMessenger.of(context);
    final t = context.t;
    final PhoneActed done;
    try {
      done = await store.actRow(PhoneArchiveCategory(c.id, false));
    } catch (e) {
      debugPrint('Bringing a category back on the phone failed: $e');
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            persist: false,
            duration: phoneSnackTime,

            key: const ValueKey('edit-category-refused'),
            backgroundColor: Mid.raised,
            content: Text(
              t.ledgerCouldntSave,
              style: onest(15, color: Mid.ink),
            ),
          ),
        );
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: phoneSnackTime,

          key: const ValueKey('archived-back'),
          backgroundColor: Mid.raised,
          content: Text(
            t.ledgerBackInMenus(c.name),
            style: onest(15, color: Mid.ink),
          ),
          action: SnackBarAction(
            label: t.ledgerUndo,
            textColor: Mid.blue,
            onPressed: () => unawaited(store.replay(done.undo)),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final t = context.t;
      final archived = store.snapshot.data?.archivedCategories ?? const [];
      return Scaffold(
        backgroundColor: Mid.ground,
        appBar: AppBar(
          backgroundColor: Mid.ground,
          title: Text(
            t.planShowArchived(archived.length),
            style: onest(20, weight: 600),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          children: [
            for (final c in archived)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: Mid.card,
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.name,
                            style: onest(16, weight: 500),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        TextButton(
                          key: ValueKey('unarchive-category-${c.id}'),
                          onPressed: () => _bring(context, c),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(44, 48),
                            foregroundColor: Mid.blue,
                            textStyle: onest(15),
                          ),
                          child: Text(t.planShowInMenus),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// Recent problems, the last line of Budget (#294), only while the phone's
/// record holds any: opens the page that lists them.
class _RecentProblemsLine extends StatelessWidget {
  const _RecentProblemsLine({required this.log, required this.now});
  final ProblemLog log;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: log,
    builder: (context, _) {
      if (log.recent.isEmpty) return const SizedBox.shrink();
      return Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(top: 16),
          child: TextButton.icon(
            key: const ValueKey('recent-problems'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _RecentProblemsPage(log: log, now: now),
              ),
            ),
            icon: const Icon(Icons.history_rounded, size: 18),
            label: Text(context.t.recentProblemsTitle),
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 44),
              foregroundColor: Mid.ink3,
              textStyle: onest(15),
            ),
          ),
        ),
      );
    },
  );
}

/// The phone's Recent problems: each with when, the line it showed and the
/// reason behind it, newest first, and Copy all and Send feedback… to put
/// them in lls.mn's form.
class _RecentProblemsPage extends StatefulWidget {
  const _RecentProblemsPage({required this.log, required this.now});
  final ProblemLog log;
  final DateTime Function() now;

  @override
  State<_RecentProblemsPage> createState() => _RecentProblemsPageState();
}

class _RecentProblemsPageState extends State<_RecentProblemsPage> {
  bool _copied = false;
  Timer? _back;

  Future<void> _copyAll(List<Problem> problems) async {
    await Clipboard.setData(ClipboardData(text: problemsReport(problems)));
    if (!mounted) return;
    _back?.cancel();
    setState(() => _copied = true);
    _back = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  void dispose() {
    _back?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.log,
    builder: (context, _) => _page(context),
  );

  Widget _page(BuildContext context) {
    final t = context.t;
    final problems = widget.log.recent;
    final today = dateOnly(widget.now());
    String when(DateTime at) {
      String two(int v) => v.toString().padLeft(2, '0');
      final time = '${two(at.hour)}:${two(at.minute)}';
      return dateOnly(at) == today ? time : '${shortDate(at)} $time';
    }

    return Scaffold(
      backgroundColor: Mid.ground,
      appBar: AppBar(
        backgroundColor: Mid.ground,
        foregroundColor: Mid.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(t.recentProblemsTitle, style: onest(20, weight: 600)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          Text(
            t.phoneRecentProblemsNote,
            style: onest(15, color: Mid.ink2, height: 1.4),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                key: const ValueKey('copy-all-problems'),
                onPressed: () => _copyAll(problemsToCopy(problems)),
                icon: const Icon(Icons.content_copy_rounded, size: 18),
                label: Text(
                  _copied ? t.detailsCopied : t.recentProblemsCopyAll,
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  backgroundColor: Mid.card,
                  foregroundColor: Mid.blue,
                  textStyle: onest(15, weight: 600),
                ),
              ),
              TextButton.icon(
                key: const ValueKey('problems-send-feedback'),
                onPressed: () => openFeedback(context),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                label: Text(t.reportProblem),
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  foregroundColor: Mid.blue,
                  textStyle: onest(15),
                ),
              ),
            ],
          ),
          for (final p in problems) ...[
            const SizedBox(height: 16),
            Text(
              p.version.isEmpty ? when(p.at) : '${when(p.at)} · ${p.version}',
              style: onest(13, color: Mid.ink3),
            ),
            const SizedBox(height: 2),
            Text(p.message, style: onest(15, height: 1.35)),
            if (p.reason.isNotEmpty)
              SelectableText(
                p.reason,
                style: onest(13, color: Mid.ink3, height: 1.4),
              ),
          ],
        ],
      ),
    );
  }
}

/// A category and what is left in it: on Budget, and in the list a
/// category is chosen from.
class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.category,
    required this.left,
    required this.onTap,
    this.byPay = false,
    this.month = '',
    this.open,
    this.onBudget = false,
    this.short = false,
    this.onGoalDone,
    this.today,
  });

  /// Budget's today, for "this year" and "next year" (#425).
  final DateTime? today;

  /// The budget is short in this category's currency ([_RoomMoney.short]).
  final bool short;
  final PhoneCategory category;

  /// "I'm done spending on Christmas this year" (#425): opens the sheet
  /// that counts what's left toward the next date.
  final VoidCallback? onGoalDone;
  final int left;
  final VoidCallback onTap;

  /// On Budget: what is set aside and assigned (#774, #856). Not in the list a category is picked from.
  final bool onBudget;

  /// What shows under the row while it is open (Budget, #528).
  final Widget? open;

  /// Budget is by pay period, not month: the one-month line says so.
  final bool byPay;

  /// This month's name, for "₮80,000 in September only".
  final String month;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    // Its money is spoken for (the bill it is saving for), or it was made
    // on this phone and holds nothing until money is assigned.
    String money(int v) => formatShort(v, currency: category.currency);
    final once = category.onceMinor, usual = category.usualMinor;
    // The payment the row stands on: an earlier one not paid yet, else
    // the next; past its date with nothing in, it says so (#774, as the
    // computer's row does).
    final standsOn = category.ready?.unpaid ?? category.due;
    final under = onBudget && standsOn != null
        ? category.notPaid
              ? '${t.phoneDue(shortDate(standsOn))} · ${t.planNotPaidYet}'
              : null
        : onBudget && category.madeHere
        ? t.phoneNothingAssigned
        : standsOn != null
        ? t.phoneDue(shortDate(standsOn))
        : category.madeHere
        ? t.phoneNothingAssigned
        // This period has its own amount, as the computer's line says.
        : once != null && usual != null
        ? once == 0
              ? byPay
                    ? t.planSkippedPay(money(usual))
                    : t.planSkippedMonth(month, money(usual))
              : byPay
              ? t.planOncePayLine(money(once), money(usual))
              : t.planOnceMonthLine(money(once), month, money(usual))
        : null;
    return Material(
      color: Mid.card,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                // Room above and below once a line or a note is under the
                // name; a one-line row is the 64 either way.
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final nameStyle = onest(17, weight: 500);
                    final name = TextPainter(
                      text: TextSpan(text: category.name, style: nameStyle),
                      textDirection: TextDirection.ltr,
                      maxLines: 1,
                    )..layout();
                    // The row less the gap and the name: what the amount can
                    // have before the name would be cut short.
                    final room = box.maxWidth - 12 - name.width;
                    name.dispose();
                    // Too long to stand across from the name, in Mongolian on
                    // a small phone: on its own line under it.
                    final amount = onBudget && !category.isIncome
                        ? _amount(context)
                        : null;
                    final most = max(room, box.maxWidth * 0.62);
                    var below = false;
                    if (amount != null) {
                      final wide = TextPainter(
                        text: amount.textSpan,
                        textDirection: TextDirection.ltr,
                        textScaler: MediaQuery.textScalerOf(context),
                        maxLines: 1,
                      )..layout();
                      below = wide.width > most;
                      wide.dispose();
                    }
                    final says = [
                      if (below)
                        Align(
                          alignment: Alignment.centerRight,
                          child: Shrink(amount!),
                        ),
                      if (_bar case final bar? when amount != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6, bottom: 2),
                          child: LeftBar(
                            key: ValueKey('bar-${category.id}'),
                            tone: bar.tone,
                            share: bar.share,
                          ),
                        ),
                      if (onBudget) ..._says(context),
                    ];
                    final row = Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                category.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: nameStyle,
                              ),
                              if (under != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    under,
                                    style: onest(12, color: Mid.ink2),
                                  ),
                                ),
                              if (category.note case final note?)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    note,
                                    key: ValueKey('note-${category.id}'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: onest(12, color: Mid.ink3),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        // Income holds no budget: there is no figure for it.
                        if (!category.isIncome && !below) ...[
                          const SizedBox(width: 12),
                          if (onBudget)
                            ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: most),
                              child: Shrink(amount!),
                            )
                          else
                            _RoomMoney(
                              left,
                              category.currency,
                              room: room,
                              spokenFor: category.due != null,
                              ahead: !category.overAt(left),
                              short: short,
                            ),
                        ],
                      ],
                    );
                    if (says.isEmpty) return row;
                    // Under the name and its amount, the whole width.
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [row, ...says],
                    );
                  },
                ),
              ),
            ),
          ),
          ?open,
        ],
      ),
    );
  }
}

extension on _CategoryRow {
  /// Its money is for a payment or a goal, or kept: not to spend.
  bool get _spokenFor =>
      category.saved ||
      category.kind == CategoryType.bill ||
      category.kind == CategoryType.goal;

  /// How much is left to spend, for the bar; null on a row with none.
  ({LeftTone tone, double share})? get _bar => _spokenFor || category.madeHere
      ? null
      : leftBarOf(
          left: left,
          had: category.hadMinor,
          asked: category.askedMinor != null,
          ahead: !category.overAt(left),
        );

  /// The amount across from the name, the computer's (#856): left to spend,
  /// set aside for a payment out of the whole of it, or saved. Green has
  /// the proper amount, gold is short of it, coral is overspent.
  Text _amount(BuildContext context) {
    final t = context.t;
    final c = category;
    final bar = _bar;
    String money(int v, {bool up = false}) =>
        formatGlance(v, up: up, currency: c.currency);
    final overspent = category.overAt(left);
    final r = overspent ? null : c.ready;
    final spokenFor = _spokenFor;
    // Entries still waiting on this phone are in [left], so what they spent
    // is out of what's set aside too.
    final held = r == null
        ? null
        : asideOf(
            r,
            left: left,
            toward: c.towardMinor,
            payment: c.kind == CategoryType.bill,
            tone: c.tone,
          );
    final amount = overspent
        ? left + (c.goalAfter?.over ?? 0)
        : held?.amount ?? left;
    final tone = held?.tone ?? c.tone;
    final gold = spokenFor && tone == RowTone.short;
    final color = overspent
        ? Mid.coral
        : bar != null
        ? leftColor(bar.tone)
        : amount < 0
        ? Mid.ink
        : gold
        ? Mid.gold
        : amount == 0
        ? Mid.ink3
        : spokenFor && tone == RowTone.plain
        ? Mid.ink2
        : toneColor(RowTone.enough, over: short);
    final size = spokenFor || overspent ? 15.5 : 18.0;
    return Text.rich(
      r != null && c.kind == CategoryType.bill
          ? twoAmounts(
              t.planFundOf,
              first: money(amount),
              second: money(r.whole, up: true),
              size: size,
              color: color,
            )
          : TextSpan(
              text: leftWords(
                t,
                amount,
                overspent: overspent,
                currency: c.currency,
              ),
              style: onest(size, weight: 600, color: color, tabular: true),
            ),
      key: ValueKey('amount-${c.id}'),
      maxLines: 1,
      softWrap: false,
    );
  }

  /// "₮100,000 of ₮217,700 assigned", with a payment's or goal's date
  /// across from it.
  Widget? _assignedLine(Words t) {
    final c = category;
    String money(int v, {bool up = false}) =>
        formatGlance(v, up: up, currency: c.currency);
    final asked = c.askedMinor;
    // Its date, or that this period's payment is made or skipped.
    final day = c.skipped
        ? t.planBillSkipped
        : c.paidOn != null
        ? t.planPaidOn(shortDate(c.paidOn!))
        : c.notPaid || c.due == null
        // Began the period overspent, as the computer's row says it: here,
        // where a payment's date would stand, it takes no more height
        // (owner, 2026-12-25).
        ? c.fromBeforeMinor < 0 && left != c.fromBeforeMinor
              ? t.budgetStarted(money(c.fromBeforeMinor))
              : null
        : c.kind == CategoryType.goal
        ? t.phoneGoalBy(shortDate(c.due!))
        : t.phoneDue(shortDate(c.due!));
    if (c.madeHere || (asked == null && c.assignedMinor == 0 && day == null)) {
      return null;
    }
    final assigned = asked != null
        ? twoAmounts(
            t.phoneAssignedOf,
            first: money(c.assignedMinor),
            second: money(asked, up: c.assignedMinor < asked),
            size: 13,
            color: toneColor(c.tone, over: short),
          )
        : c.assignedMinor != 0
        ? TextSpan(
            text: t.phoneAssignedAmount(money(c.assignedMinor)),
            style: onest(13, color: Mid.ink2, tabular: true),
          )
        : null;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      // The date goes under the amounts where they're too long for both.
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: assigned == null
              ? WrapAlignment.end
              : WrapAlignment.spaceBetween,
          spacing: 10,
          runSpacing: 2,
          children: [
            if (assigned != null)
              Shrink(
                Text.rich(
                  assigned,
                  key: ValueKey('assigned-of-${c.id}'),
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
            if (day != null)
              Text(
                day,
                key: ValueKey('beside-assigned-${c.id}'),
                style: onest(13, color: Mid.ink2, tabular: true),
              ),
          ],
        ),
      ),
    );
  }

  /// Under the name on Budget (#774, #856): what's assigned of what this
  /// period asks, with its date; then a goal past its date.
  List<Widget> _says(BuildContext context) {
    final t = context.t;
    String money(int v) => formatShort(v, currency: category.currency);
    // A repeating goal after a date (#425): what's left of it.
    final after = category.goalAfter;
    final day = dateOnly(today ?? DateTime.now());
    final goalName = splitEmoji(category.name).rest.trim();
    final pair = after == null
        ? null
        : goalPair(t, after.plan, after.goneBy, after.next, day);
    return [
      ?_assignedLine(t),
      if ((after, pair) case (final a?, final p?)) ...[
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            a.left > 0
                ? t.goalLeftToSpend(p.form, money(a.left), goalName, p.last)
                : a.over > 0 || a.still <= 0
                ? t.goalRanOver(p.form, goalName, money(a.over), p.last, p.next)
                : t.goalStillExpected(
                    p.form,
                    a.account,
                    money(a.still),
                    goalName,
                    p.last,
                  ),
            key: ValueKey('goal-left-${category.id}'),
            style: onest(14, color: Mid.ink2, height: 1.4),
          ),
        ),
        if (a.left <= 0 && a.over > 0 && a.still > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              t.goalStillExpected(
                p.form,
                a.account,
                money(a.still),
                goalName,
                p.last,
              ),
              key: ValueKey('goal-still-${category.id}'),
              style: onest(14, color: Mid.ink2, height: 1.4),
            ),
          ),
        if (a.left <= 0)
          if (a.was case final was?)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                byPay
                    ? t.goalWasPay(money(a.each), money(was))
                    : t.goalWasMonth(money(a.each), money(was)),
                key: ValueKey('goal-was-${category.id}'),
                style: onest(13, color: Mid.ink3),
              ),
            ),
        if ((a.left > 0 || a.still > 0) && onGoalDone != null)
          TextButton(
            key: ValueKey('goal-done-spending-${category.id}'),
            onPressed: onGoalDone,
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 44),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              alignment: Alignment.centerLeft,
              foregroundColor: Mid.blue,
              textStyle: onest(15, weight: 500),
            ),
            child: Text(t.goalDoneSpending(p.form, goalName, p.last)),
          ),
      ],
    ];
  }
}

/// A Budget row opened where it is (#528, owner's pick of sketch A):
/// this period's Assigned, in a field that takes what is typed, Spent and
/// Left, then Assign what's planned and Clear Assigned while there is
/// something for each, and Add a transaction, which starts an entry in the
/// category. A category made on this phone and not in the ledger yet has
/// nothing to assign.
class _OpenBudgetRow extends StatefulWidget {
  const _OpenBudgetRow({
    required this.category,
    required this.fromHead,
    required this.left,
    required this.free,
    required this.spent,
    required this.onAdd,
    required this.onAssign,
    required this.onMove,
    required this.onEdit,
  });
  final PhoneCategory category;

  /// "From October", or "From the pay period before": the line over
  /// Assigned for what it brought in, shown when that isn't nothing.
  final String fromHead;
  final int left;

  /// What the sum at the top says is left to assign in its currency.
  final int free;
  final int spent;
  final VoidCallback onAdd;

  /// Opens Move money.
  final VoidCallback onMove;

  /// Opens Edit.
  final VoidCallback onEdit;

  /// Sets Assigned to this amount; [cleared] when it is Clear Assigned.
  final Future<void> Function(int amount, {bool cleared}) onAssign;

  @override
  State<_OpenBudgetRow> createState() => _OpenBudgetRowState();
}

class _OpenBudgetRowState extends State<_OpenBudgetRow> {
  late final TextEditingController _assigned;
  final _focus = FocusNode();

  /// The amount on its way to the ledger.
  int? _sent;

  PhoneCategory get _c => widget.category;
  bool get _inLedger => !_c.madeHere && int.tryParse(_c.id) != null;

  String get _assignedText => fieldTextOf(_c.assignedMinor, _c.currency);

  @override
  void initState() {
    super.initState();
    _assigned = TextEditingController(text: _assignedText);
    _focus.addListener(() {
      if (!_focus.hasFocus) unawaited(_commit());
    });
  }

  @override
  void didUpdateWidget(_OpenBudgetRow old) {
    super.didUpdateWidget(old);
    // What the ledger now holds, unless the person is in the middle of typing.
    if (old.category.assignedMinor != _c.assignedMinor && !_focus.hasFocus) {
      _assigned.text = _assignedText;
    }
  }

  @override
  void dispose() {
    _assigned.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// A button's amount. The field gives up what it holds first, or leaving
  /// it afterwards would write that back over the button's.
  void _assign(int amount, {bool cleared = false}) {
    _assigned.text = _assignedText;
    _focus.unfocus();
    unawaited(widget.onAssign(amount, cleared: cleared));
  }

  /// What was typed, when it is an amount that differs from Assigned; else
  /// the field goes back to what Assigned is.
  Future<void> _commit() async {
    final typed = parseAmount(_assigned.text, _c.currency);
    if (typed == null || typed < 0) {
      _assigned.text = _assignedText;
      return;
    }
    // Done and then leaving the field both ask; the amount goes once.
    if (typed == _c.assignedMinor || typed == _sent) {
      if (typed == _c.assignedMinor) _assigned.text = _assignedText;
      return;
    }
    _sent = typed;
    try {
      await widget.onAssign(typed);
    } finally {
      _sent = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final c = _c;
    Widget figure(String key, String label, int minor, {Color? color}) => Row(
      children: [
        Expanded(
          child: Text(label, style: onest(15, color: Mid.ink2)),
        ),
        Text(
          formatMoney(minor, currency: c.currency),
          key: ValueKey('open-$key-${c.id}'),
          style: onest(16, weight: 600, tabular: true, color: color),
        ),
      ],
    );
    ButtonStyle style() => TextButton.styleFrom(
      minimumSize: const Size(44, 44),
      foregroundColor: Mid.blue,
      textStyle: onest(16),
    );
    final planned = c.plannedMinor;
    // The rest of what its plan asks, on top of what's assigned.
    final rest = planned == null
        ? 0
        : restOf(
            part: planned - c.assignedMinor,
            over: c.overAt(widget.left)
                ? -widget.left - (c.goalAfter?.over ?? 0)
                : 0,
          );
    // No more than there is to assign (#858).
    final room = roomNow(c, left: widget.left, free: widget.free);
    final give = min(rest, room.most);
    final overspent = c.overAt(widget.left)
        ? -widget.left - (c.goalAfter?.over ?? 0)
        : 0;
    final covers =
        _inLedger &&
        planned != null &&
        c.tone == RowTone.short &&
        room.of == RoomIs.covers &&
        give > 0;
    final limit = assignLimitSays(
      t,
      rest: rest,
      room: room,
      currency: c.currency,
    );
    return Padding(
      key: ValueKey('open-row-${c.id}'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // What it brought in, so From + Assigned − Spent = Available (#672):
          // coral while it is still short, as on the computer.
          if (c.fromBeforeMinor != 0) ...[
            figure(
              'from',
              widget.fromHead,
              c.fromBeforeMinor,
              color: c.fromBeforeMinor < 0 && c.overAt(widget.left)
                  ? Mid.coral
                  : null,
            ),
            const SizedBox(height: 6),
          ],
          if (_inLedger)
            Row(
              children: [
                Expanded(
                  child: Text(
                    t.planAssigned,
                    style: onest(15, color: Mid.ink2),
                  ),
                ),
                SizedBox(
                  width: 168,
                  child: TextField(
                    key: ValueKey('open-assigned-field-${c.id}'),
                    controller: _assigned,
                    focusNode: _focus,
                    textAlign: TextAlign.end,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => unawaited(_commit()),
                    style: onest(16, weight: 600, tabular: true),
                    decoration: InputDecoration(
                      isDense: true,
                      prefixText: c.currency.prefix,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 8,
                      ),
                    ),
                  ),
                ),
              ],
            )
          else
            figure('assigned', t.planAssigned, c.assignedMinor),
          const SizedBox(height: 6),
          figure('spent', t.planSpent, widget.spent),
          const SizedBox(height: 6),
          figure('left', t.budgetAvailable, widget.left),
          // Overspent with nothing left to assign: the button that covers
          // it, and what it does (owner, 2026-12-26, #871).
          if (covers) ...[
            const SizedBox(height: 14),
            FilledButton(
              key: ValueKey('open-planned-${c.id}'),
              onPressed: () => _assign(c.assignedMinor + give),
              style: FilledButton.styleFrom(
                backgroundColor: Mid.blue,
                foregroundColor: Mid.onAccent,
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                textStyle: onest(16, weight: 600),
              ),
              child: Text(
                t.budgetAssignButton(
                  formatGlance(
                    give,
                    up: give >= overspent,
                    currency: c.currency,
                  ),
                ),
              ),
            ),
            if (coverSays(
                  t,
                  give: give,
                  overspent: overspent,
                  left: widget.free,
                  currency: c.currency,
                )
                case final says?)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  says,
                  key: ValueKey('open-cover-says-${c.id}'),
                  textAlign: TextAlign.center,
                  style: onest(13, height: 1.4, color: Mid.ink2),
                ),
              ),
          ],
          // What the gold says, and the button that does it (#856).
          if (_inLedger && c.tone == RowTone.short && rest > 0 && !covers)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                t.budgetAssignMore(
                  formatGlance(rest, up: true, currency: c.currency),
                ),
                key: ValueKey('open-assign-more-${c.id}'),
                style: onest(15, weight: 600, height: 1.4),
              ),
            ),
          if (_inLedger && c.tone == RowTone.short && limit != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                limit,
                key: ValueKey('open-assign-limit-${c.id}'),
                style: onest(15, weight: 600, height: 1.4, color: Mid.gold),
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            children: [
              if (_inLedger && planned != null && give > 0 && !covers)
                TextButton(
                  key: ValueKey('open-planned-${c.id}'),
                  onPressed: () => _assign(c.assignedMinor + give),
                  style: style(),
                  child: Text(
                    t.budgetAssignButton(
                      formatGlance(
                        give,
                        up: give == rest,
                        currency: c.currency,
                      ),
                    ),
                  ),
                ),
              if (_inLedger && c.assignedMinor != 0)
                TextButton(
                  key: ValueKey('open-clear-${c.id}'),
                  onPressed: () => _assign(0, cleared: true),
                  style: style(),
                  child: Text(t.phoneClearAssigned),
                ),
              if (_inLedger)
                TextButton(
                  key: ValueKey('open-move-${c.id}'),
                  onPressed: widget.onMove,
                  style: style(),
                  child: Text(t.planMoveMoney),
                ),
              if (_inLedger)
                TextButton(
                  key: ValueKey('open-edit-${c.id}'),
                  onPressed: widget.onEdit,
                  style: style(),
                  child: Text(t.planEdit),
                ),
              TextButton(
                key: ValueKey('open-add-${c.id}'),
                onPressed: widget.onAdd,
                style: style(),
                child: Text(t.phoneBudgetAddTransaction),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ledger, where the app opens: everything a transaction needs. The amount
/// on the pad, then Payee, Category, Paid from, Date and Save, in any order.
class _EntryScreen extends StatefulWidget {
  const _EntryScreen({
    required this.store,
    required this.draft,
    required this.now,
  });
  final PhoneStore store;
  final _Draft draft;
  final DateTime Function() now;

  @override
  State<_EntryScreen> createState() => _EntryState();
}

class _EntryState extends State<_EntryScreen> {
  /// What Save found missing, said above it until the next key or choice.
  String? _missing;

  /// Save, or Undo, that the phone couldn't write down (#298): said over
  /// Save, with what was typed still on the screen.
  PhoneNotKeptException? _notKept;

  /// Below this the entry is drawn lower (`low`): it fits a 360 × 780
  /// phone without scrolling.
  static const double _roomy = 700;

  /// The Money out | Money in switch beside the amount.
  static const double _moneyWayWidth = 104;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  PhoneStore get _store => widget.store;
  _Draft get _draft => widget.draft;

  /// The account money is being moved to, when that is what was picked in
  /// the Category list.
  PhoneAccount? get _to {
    for (final a in _store.snapshot.accounts) {
      if (a.id == _draft.categoryId) return a;
    }
    return null;
  }

  PhoneCategory _transferTo(PhoneAccount to) => PhoneCategory(
    id: to.id,
    name: context.t.phoneTransferTo(to.name),
    leftMinor: 0,
    currency: to.currency,
    transfer: true,
  );

  /// A category, Income or a pay by its id, as the phone knows them.
  PhoneCategory? _categoryOf(String id) {
    if (id == phoneIncomeId) return _income;
    for (final p in _payChoices(context.t, _store.snapshot)) {
      if (p.id == id) return p;
    }
    for (final c in _store.categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// A split's categories, in its lines' order.
  List<PhoneCategory> get _splitCategories => [
    for (final l in _draft.lines) ?_categoryOf(l.categoryId),
  ];

  PhoneCategory? get _category {
    // A split's first category stands for it where one is asked for (its
    // currency, the accounts it can be paid from); its lines say the rest.
    if (_draft.isSplit) {
      final all = _splitCategories;
      return all.where((c) => !c.isIncome).firstOrNull ?? all.firstOrNull;
    }
    if (_draft.categoryId == phoneIncomeId) return _income;
    if (phonePayOf(_draft.categoryId ?? '') != null) {
      return _categoryOf(_draft.categoryId!);
    }
    if (_to case final to?) return _transferTo(to);
    for (final c in _store.categories) {
      if (c.id == _draft.categoryId) return c;
    }
    return null;
  }

  /// The app's one Income, for money in that isn't a refund. It has no
  /// currency of its own: its rows are in the currency of the account the
  /// money came into.
  PhoneCategory get _income {
    final accounts = _store.snapshot.accounts;
    final into =
        accounts.where((a) => a.id == _draft.accountId).firstOrNull ??
        accounts.firstOrNull;
    return PhoneCategory(
      id: phoneIncomeId,
      name: context.t.ledgerIncome,
      leftMinor: 0,
      currency: into?.currency ?? Currency.mnt,
    );
  }

  List<PhoneAccount> get _accounts {
    final category = _category;
    // Moved from any other account in the same currency.
    if (_to case final to?) return _store.snapshot.transferTargets(to);
    // A pay, into the account it goes into.
    if (category?.payInto case final into?) {
      return [
        for (final a in _store.snapshot.accounts)
          if (a.id == into) a,
      ];
    }
    return category == null || category.isIncome
        ? _store.snapshot.accounts
        : _store.snapshot.accountsFor(category);
  }

  /// The account the person chose, while it fits the category's currency.
  /// Never filled in for them (owner, 2026-10-08: "Don't autofill. I don't
  /// want to set people up for bad data entry in the name of convenience"):
  /// a guessed card is saved by mistake, as a guessed payee was. Only when
  /// there is one account it could be is there nothing to choose.
  PhoneAccount? get _account {
    final accounts = _accounts;
    for (final a in accounts) {
      if (a.id == _draft.accountId) return a;
    }
    return accounts.length == 1 ? accounts.single : null;
  }

  /// The account the entry is paid from as the screen shows it: the one
  /// picked, whatever the category, or the only one there could be.
  PhoneAccount? get _from {
    for (final a in _store.snapshot.accounts) {
      if (a.id == _draft.accountId) return a;
    }
    return _account;
  }

  /// The currency the amount is typed in: the category's, else the chosen
  /// account's, else the ledger's first account's.
  Currency get _currency =>
      _category?.currency ??
      _account?.currency ??
      _store.snapshot.accounts.firstOrNull?.currency ??
      Currency.mnt;

  /// What was just saved ("Saved · Nomin −₮12,500.00") and how to take it
  /// back: the toast, up until its time runs out or the next key or choice.
  String? _saved;
  Timer? _toastTimer;
  VoidCallback? _undo;

  /// The toast's lines under it: what the entry left in each of its
  /// categories ("Groceries · ₮135,500.00 left"), a line red only when its
  /// category is overspent.
  var _savedLines = <({String text, bool over})>[];

  /// Save's own changes to the draft and the store, which don't take the
  /// line it is about to say away.
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _draft.addListener(_said);
    _store.addListener(_storeSaid);
    _seenChanges = _store.changes;
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _draft.removeListener(_said);
    _store.removeListener(_storeSaid);
    super.dispose();
  }

  /// What the store's changes had reached when the toast went up.
  var _seenChanges = 0;

  /// The store told: ends what was said only for something the person did,
  /// not for the ledger's figures being read again after a take.
  void _storeSaid() {
    if (_store.changes == _seenChanges) return;
    _said();
  }

  /// Any change to the entry or to what is waiting, from this screen or
  /// from Budget, ends what was said: an Undo left up would write over the
  /// entry begun since.
  void _said() {
    _seenChanges = _store.changes;
    if (_saving || (_missing == null && _saved == null && _notKept == null)) {
      return;
    }
    setState(() {
      _missing = null;
      _notKept = null;
      _saved = null;
      _undo = null;
    });
  }

  void _change(VoidCallback make) => _draft.change(make);

  void _press(String key) => _change(
    () => _draft.typed = pressAmountKey(_draft.typed, key, _currency),
  );

  /// The paychecks the entry could be, asked in place of Save ("Is this
  /// your expected paycheck, or extra money?"): money in under Income, into
  /// an account a regular income goes into.
  List<IncomeChoice> get _asks {
    final data = _store.snapshot.data;
    final account = int.tryParse(_account?.id ?? '');
    if (data == null ||
        account == null ||
        _draft.isSplit ||
        !_draft.moneyIn ||
        !(_category?.isIncome ?? false)) {
      return const [];
    }
    final today = _day(widget.now());
    final amount = typedAmountMinor(_draft.typed, _currency);
    return incomeChoices(
      data,
      accountId: account,
      date: _draft.date ?? today,
      today: today,
      amount: amount == 0 ? null : amount,
      from: phonePayOf(_draft.categoryId ?? ''),
      but: phoneRowOf(_draft.editing ?? ''),
      taken: {
        for (final e in _othersWaiting)
          if ((phonePayOf(e.categoryId), e.payday) case (
            final pay?,
            final day?,
          ))
            (pay, day),
      },
    );
  }

  /// What [_put] couldn't do: the phone had no room for it ([failed]), or
  /// the ledger wouldn't let the old entry go.
  /// With [locked], the entry is reconciled and stays as it was.
  void _didntSave([PhoneNotKeptException? failed, LockedException? locked]) {
    if (!mounted) return;
    _toastTimer?.cancel();
    setState(() {
      _notKept = failed;
      _missing = locked != null
          ? dbProblem(context.t, locked)
          : failed == null
          ? context.t.phoneCouldntChange
          : null;
      _saved = null;
      _undo = null;
    });
  }

  /// Undo of a saved entry; false, and said, when it couldn't be: the entry
  /// is still in, and the toast keeps its Undo.
  Future<bool> _takeBack(Future<bool> Function() takeBack) async {
    PhoneNotKeptException failed;
    try {
      if (await takeBack()) return mounted;
      failed = PhoneNotKeptException(
        PhoneSaving.undo,
        StateError('The ledger kept the row'),
      );
    } on PhoneNotKeptException catch (e) {
      failed = e;
    } on LockedException catch (e) {
      failed = PhoneNotKeptException(PhoneSaving.undo, e);
    }
    if (mounted) setState(() => _notKept = failed);
    return false;
  }

  /// Income that could be a paycheck is saved by an answer: [expected], or
  /// [extra].
  Future<void> _save({IncomeChoice? expected, bool extra = false}) async {
    // A second tap while an entry is on its way in.
    if (_saving) return;
    final t = context.t;
    final category = _category;
    final account = _account;
    final payee = _draft.payee;
    final amount = typedAmountMinor(_draft.typed, _currency);
    final to = _to;
    if (_draft.isSplit) return _saveSplit(amount);
    final missing = amount == 0
        // A sum that doesn't work out says why, not that none was typed.
        ? padProblemSays(context, _draft.typed, _currency) ?? t.phoneEnterAmount
        // Money moved between their own accounts has no one it was paid to.
        : payee == null && to == null
        ? t.phoneEnterPayee
        : category == null
        ? t.phoneChooseCategory
        : account == null
        ? t.phoneChooseAccount
        : null;
    if (missing != null) {
      setState(() {
        _missing = missing;
        _notKept = null;
        _saved = null;
        _undo = null;
      });
      return;
    }
    final typed = _draft.typed;
    final date = _draft.date;
    final moneyIn = _draft.moneyIn && to == null;
    final signed = moneyIn ? amount : -amount;
    final from = category!.id;
    final entry = PhoneEntry(
      id: _saveId,
      categoryId: expected != null
          ? phonePayId(expected.pay.id)
          : extra
          ? phoneIncomeId
          : from,
      payday: expected?.payday,
      extra: extra ? incomeSource(phonePayOf(from)) : null,
      accountId: account!.id,
      payee: to == null ? payee! : '',
      amountMinor: signed,
      date: date ?? _day(widget.now()),
      madeAt: widget.now(),
      remember: to == null && _draft.remember && _canRemember,
      memo: _draft.memo,
      time: _draft.timeAt(widget.now()),
    );
    final _Put? put;
    try {
      put = await _put(entry);
    } on PhoneNotKeptException catch (e) {
      return _didntSave(e);
    } on LockedException catch (e) {
      return _didntSave(null, e);
    }
    if (put == null) return _didntSave();
    if (!mounted) return;
    final (:takeBack, :asNew, :editing) = put;
    _missing = null;
    _notKept = null;
    // The form is empty again, so this line is what says it went in.
    // What the entry did to its category, the reason the phone is opened.
    final left = to == null ? leftNow(category, _store.waiting) : 0;
    final had = formatMoney(left.abs(), currency: category.currency);
    setState(() {
      if (to != null) {
        // A transfer changes no category: what the account it reached
        // holds now is what there is to say.
        final now = formatMoney(
          balanceNow(to, _store.waiting, _store.counts),
          currency: to.currency,
        );
        _saved = t.phoneSavedTransfer(
          account.name,
          to.name,
          formatMoney(amount, currency: to.currency),
        );
        _savedLines = [
          (
            text: to.owes
                ? t.phoneTransferOwedNow(to.name, now)
                : t.phoneTransferNow(to.name, now),
            over: false,
          ),
        ];
      } else {
        _saved = t.phoneSaved(payee!, _signed(signed, category.currency));
        // Income holds no budget: there is nothing left in it to say.
        _savedLines = [
          if (expected != null)
            (
              text: t.incomeIsPaycheck(sayDate(t, expected.payday)),
              over: false,
            ),
          if (!category.isIncome)
            (
              text: category.madeHere
                  ? t.phoneSavedNothingAssigned(category.name)
                  : left < 0 && !category.overAt(left)
                  ? t.phoneSavedAhead(
                      category.name,
                      had,
                      monthName(t, category.coverMonth!),
                    )
                  : left < 0
                  ? t.phoneSavedOver(category.name, had)
                  : t.phoneSavedLeft(category.name, had),
              over: category.overAt(left) && !category.madeHere,
            ),
        ];
      }
      if (asNew) _savedLines.add((text: t.phoneSavedAsNew, over: false));
      _undo = () async {
        if (!await _takeBack(takeBack)) return;
        _change(() {
          _draft
            ..typed = typed
            ..moneyIn = moneyIn
            ..payee = payee
            ..categoryId = category.id
            ..accountId = account.id
            ..date = date
            ..keepTime(entry.time)
            // What she wrote under Memo comes back with the rest (#386).
            ..memo = entry.memo
            ..editing = editing;
        });
      };
    });
    _toastGoes(long: asNew);
  }

  /// Whether Save offers to remember the category for the payee: a payee
  /// and a spending category that isn't already remembered for it.
  bool get _canRemember {
    final id = _draft.categoryId;
    final payee = _draft.payee?.trim() ?? '';
    final account = _account;
    if (_draft.isSplit || id == null || payee.isEmpty || account == null) {
      return false;
    }
    final category = _store.snapshot.categories
        .where((c) => c.id == id)
        .firstOrNull;
    if (category == null || category.isIncome || category.transfer) {
      return false;
    }
    return _store.snapshot.rememberedFor(payee, account.id)?.id != id;
  }

  /// Like any toast it goes by itself; later when it has more to say.
  void _toastGoes({bool long = false}) {
    _toastTimer?.cancel();
    _toastTimer = Timer(Duration(seconds: long ? 12 : 6), () {
      if (mounted) _hideToast();
    });
  }

  static String _newId() {
    final random = Random.secure();
    return [
      for (var i = 0; i < 16; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
  }

  /// The id Save gives the entry: the waiting one's it changes, while that
  /// is still waiting, so the computer never gets both; otherwise a new one.
  String get _saveId {
    final fixing = _draft.editing;
    return fixing != null && _store.waiting.any((e) => e.id == fixing)
        ? fixing
        : _newId();
  }

  /// Puts [entry] in, in the place of the waiting one it changes, and
  /// empties the form. Gives what takes it back out (bringing back the one
  /// it replaced), and whether the one being changed had been taken in by
  /// the computer meanwhile, so that this went in as a new entry.
  ///
  /// An entry in the phone's own ledger that no computer has yet (a row,
  /// [phoneRowOf]) is changed by taking its row back out and putting the
  /// fix in as a new entry, so a computer that hadn't seen it never does;
  /// Undo then brings the old one back as an entry of its own. Null when the
  /// ledger couldn't take the old row out: nothing was changed. Throws
  /// [PhoneNotKeptException] when the phone couldn't keep it: nothing was
  /// changed then either, and the form is as it was.
  Future<_Put?> _put(PhoneEntry entry) async {
    final fixing = _draft.editing;
    final old = fixing == null || phoneRowOf(fixing) == null
        ? null
        : _store.snapshot.mine.where((e) => e.id == fixing).firstOrNull;
    final was = _store.waiting.where((e) => e.id == entry.id).firstOrNull;
    final restored = old == null ? null : _newId();
    _saving = true;
    try {
      if (old != null) {
        if (!await _store.swap(old.id, entry)) return null;
      } else if (was != null) {
        _store.replace(entry);
      } else {
        _store.add(entry);
      }
      _draft.clear();
    } finally {
      _saving = false;
    }
    return (
      takeBack: () async {
        if (was != null && _store.replace(was, saving: PhoneSaving.undo)) {
          return true;
        }
        // Waiting still, or already in the phone's own ledger: either way
        // it goes (the ledger's rows as a change the computers will see).
        return old == null
            ? await _store.takeBack([entry.id])
            : await _store.swap(
                entry.id,
                old.withId(restored!),
                saving: PhoneSaving.undo,
              );
      },
      asNew: fixing != null && was == null && _store.wasTaken(fixing),
      // What the form goes on editing once this is taken back.
      editing: restored ?? fixing,
    );
  }

  /// Save for one receipt over several categories: waits until its lines
  /// add up to the amount (owner, 2026-10-17), as Add does on the computer.
  Future<void> _saveSplit(int amount) async {
    final t = context.t;
    final account = _account;
    final payee = _draft.payee;
    final currency = _currency;
    // Signed as the receipt is: a line the other way (a return) takes
    // its share off.
    final shares = [for (final l in _draft.lines) _share(l, currency)];
    final sum = shares.fold(0, (s, v) => s + v);
    String money(int v) => formatMoney(v.abs(), currency: currency);
    // A line whose category has gone (deleted from the waiting list, or
    // from the computer's ledger) or is in another currency would never
    // be taken in: chosen again first.
    final categories = _splitCategories;
    final lost =
        categories.length != _draft.lines.length ||
        categories.any(
          (c) =>
              !c.isIncome && account != null && c.currency != account.currency,
        );
    final missing = amount == 0
        ? t.phoneEnterAmount
        : payee == null
        ? t.phoneEnterPayee
        : account == null
        ? t.phoneChooseAccount
        : lost
        ? t.phoneChooseCategory
        : sum < amount
        ? t.rowsErrorSplitLeft(money(amount - sum))
        : sum > amount
        ? t.rowsErrorSplitTooMuch(money(sum - amount))
        : null;
    if (missing != null) {
      setState(() {
        _missing = missing;
        _notKept = null;
        _saved = null;
        _undo = null;
      });
      // Not adding up, or a line to choose again: the split page opens on
      // it, as the computer's card does.
      if (amount != 0 && payee != null && account != null) _openSplit();
      return;
    }
    final typed = _draft.typed;
    final date = _draft.date;
    final moneyIn = _draft.moneyIn;
    final lines = _draft.lines;
    final entry = PhoneEntry(
      id: _saveId,
      categoryId: phoneSplitId,
      accountId: account!.id,
      payee: payee!,
      amountMinor: moneyIn ? amount : -amount,
      date: date ?? _day(widget.now()),
      madeAt: widget.now(),
      memo: _draft.memo,
      time: _draft.timeAt(widget.now()),
      lines: [
        for (final (i, l) in lines.indexed)
          (
            categoryId: l.categoryId,
            amountMinor: moneyIn ? shares[i] : -shares[i],
          ),
      ],
    );
    final _Put? put;
    try {
      put = await _put(entry);
    } on PhoneNotKeptException catch (e) {
      return _didntSave(e);
    } on LockedException catch (e) {
      return _didntSave(null, e);
    }
    if (put == null) return _didntSave();
    if (!mounted) return;
    final (:takeBack, :asNew, :editing) = put;
    _missing = null;
    _notKept = null;
    // What it did to each of its categories, one line each, red only where
    // that category is overspent.
    final said = <({String text, bool over})>[];
    for (final c in categories) {
      if (c.isIncome) continue;
      final left = leftNow(c, _store.waiting);
      final had = formatMoney(left.abs(), currency: c.currency);
      said.add((
        text: c.madeHere
            ? t.phoneSavedNothingAssigned(c.name)
            : left < 0 && !c.overAt(left)
            ? t.phoneSavedAhead(c.name, had, monthName(t, c.coverMonth!))
            : left < 0
            ? t.phoneSavedOver(c.name, had)
            : t.phoneSavedLeft(c.name, had),
        over: c.overAt(left) && !c.madeHere,
      ));
    }
    if (asNew) said.add((text: t.phoneSavedAsNew, over: false));
    setState(() {
      _saved = t.phoneSaved(payee, _signed(entry.amountMinor, currency));
      _savedLines = said;
      _undo = () async {
        if (!await _takeBack(takeBack)) return;
        _change(() {
          _draft
            ..typed = typed
            ..moneyIn = moneyIn
            ..payee = payee
            ..categoryId = phoneSplitId
            ..lines = lines
            ..accountId = account.id
            ..date = date
            ..keepTime(entry.time)
            // What she wrote under Memo comes back with the rest (#386).
            ..memo = entry.memo
            ..editing = editing;
        });
      };
    });
    _toastGoes(long: asNew);
  }

  /// The split page: on the lines there are, or on the category chosen.
  Future<void> _openSplit() async {
    final currency = _currency;
    final start = _draft.isSplit
        ? _draft.lines
        : [
            // A pay's share of a split is plain Income: only a whole
            // paycheck stands in for its payday.
            if (_category case final c? when !c.transfer)
              (
                categoryId: c.payInto != null ? phoneIncomeId : c.id,
                typed: '',
                back: false,
              ),
          ];
    final total = typedAmountMinor(_draft.typed, currency);
    final result = await Navigator.of(context).push(
      MaterialPageRoute<List<_Line>>(
        fullscreenDialog: true,
        builder: (_) => _SplitPage(
          store: _store,
          currency: currency,
          moneyIn: _draft.moneyIn,
          payee: _draft.payee,
          total: total == 0 ? null : total,
          start: start,
          income: _draft.moneyIn ? _income : null,
        ),
      ),
    );
    if (result == null || !mounted) return;
    var lines = result;
    var sum = lines.fold(0, (s, l) => s + _share(l, currency));
    // Returns that come to more than was bought: the receipt is money the
    // other way, each line kept going the way it was marked.
    if (sum != 0 && (total == 0 ? sum < 0 : sum == -total)) {
      lines = [
        for (final l in lines)
          (categoryId: l.categoryId, typed: l.typed, back: !l.back),
      ];
      sum = -sum;
      _change(() => _draft.moneyIn = !_draft.moneyIn);
    }
    if (lines.isEmpty) {
      _change(() {
        _draft.lines = [];
        if (_draft.categoryId == phoneSplitId) _draft.categoryId = null;
      });
    } else if (lines.length == 1 &&
        (total == 0 ||
            typedAmountMinor(lines.single.typed, currency) == total)) {
      // One category with the whole amount: an ordinary entry.
      final only = _categoryOf(lines.single.categoryId);
      if (only != null) _draft.choose(only, _store.snapshot.accounts);
      if (total == 0) _change(() => _draft.typed = lines.single.typed);
    } else {
      _change(() {
        _draft.lines = lines;
        _draft.categoryId = phoneSplitId;
        // With no amount typed, the lines' sum is the amount.
        if (total == 0) _draft.typed = typedOfMinor(sum, currency);
        final accounts = _accounts;
        if (!accounts.any((a) => a.id == _draft.accountId)) {
          _draft.accountId = null;
        }
      });
    }
  }

  /// The waiting list. A waiting entry tapped there opens here, filled in
  /// as it was, to be fixed (ADR 0005: a phone can "fix or delete its own
  /// entries until the computer takes them in").
  Future<void> _openWaiting() async {
    final opened = await Navigator.of(context).push(
      MaterialPageRoute<PhoneEntry>(
        builder: (_) => _WaitingScreen(store: _store, typing: _typing),
      ),
    );
    if (opened == null || !mounted) return;
    _fix(opened);
  }

  /// What waits besides the entry being fixed: the one on the screen is
  /// counted as it is typed, not twice.
  Iterable<PhoneEntry> get _othersWaiting =>
      _store.waiting.where((e) => e.id != _draft.editing);

  /// Something is typed on the entry screen that opening another entry
  /// would clear.
  bool get _typing =>
      _draft.typed.isNotEmpty ||
      _draft.payee != null ||
      _draft.categoryId != null ||
      _draft.date != null ||
      _draft.timePicked ||
      _draft.memo != null;

  /// Fills the entry screen with waiting entry [e], a split with its lines.
  void _fix(PhoneEntry e) {
    final accounts = _store.snapshot.accounts;
    final currency =
        accounts.where((a) => a.id == e.accountId).firstOrNull?.currency ??
        _categoryOf(e.categoryId)?.currency ??
        Currency.mnt;
    final today = _day(widget.now());
    _change(() {
      _draft
        ..editing = e.id
        ..typed = typedOfMinor(e.amountMinor, currency)
        ..moneyIn = e.amountMinor > 0
        ..payee = e.payee.isEmpty ? null : e.payee
        ..memo = e.memo
        // A pay stopped on the computer since: Income, as the waiting
        // list says and the computer would take it.
        // Extra money says who it is from, as it was typed.
        ..categoryId = switch (int.tryParse(e.extra ?? '')) {
          final pay? when _categoryOf(phonePayId(pay)) != null => phonePayId(
            pay,
          ),
          _ =>
            phonePayOf(e.categoryId) != null &&
                    _categoryOf(e.categoryId) == null
                ? phoneIncomeId
                : e.categoryId,
        }
        ..accountId = e.accountId
        ..date = _sameDay(e.date, today) ? null : e.date
        ..keepTime(e.time)
        ..lines = [
          for (final l in e.lines)
            (
              categoryId: l.categoryId,
              typed: typedOfMinor(l.amountMinor, currency),
              back: (l.amountMinor > 0) != (e.amountMinor > 0),
            ),
        ];
    });
  }

  void _hideToast() {
    _toastTimer?.cancel();
    if (_saved == null) return;
    setState(() {
      _saved = null;
      _undo = null;
    });
  }

  /// Money out can instead be moved to another of their accounts: any but
  /// the one already chosen to pay from. Each has to have an account its
  /// money could come from; the one already paying, chosen or the only one
  /// there is, is not where its own money goes. None for money in.
  List<PhoneAccount> get _transferChoices => _draft.moneyIn
      ? const []
      : [
          for (final a in _store.snapshot.accounts)
            if (_store.snapshot.transferTargets(a).isNotEmpty &&
                a.id != _from?.id &&
                (_from == null || a.currency == _from!.currency))
              a,
        ];

  Future<void> _picked(PhoneCategory picked) async {
    if (picked.id == phoneSplitId) {
      await _openSplit();
    } else {
      _draft.choose(picked, _store.snapshot.accounts);
    }
  }

  Future<void> _typePayee() async {
    final snapshot = _store.snapshot;
    final category = _category;
    final typed = await showDialog<String>(
      context: context,
      builder: (context) => _PayeeDialog(
        start: _draft.payee ?? '',
        matching: (typed) => snapshot.payeesMatching(typed, category),
      ),
    );
    if (typed != null && typed.trim().isNotEmpty && mounted) {
      _change(() {
        _draft.payee = typed.trim();
        // A remembered payee fills the category while none is chosen; one
        // she chose stays.
        if (_category == null) {
          final remembered = snapshot.rememberedFor(
            typed.trim(),
            _account?.id,
            memo: _draft.memo,
          );
          if (remembered != null) {
            _draft.choose(remembered, snapshot.accounts);
          }
        }
      });
    }
  }

  /// Memo (#386): typed in a box as Payee is; left empty, the entry has
  /// none.
  Future<void> _typeMemo() async {
    final snapshot = _store.snapshot;
    final typed = await showDialog<String>(
      context: context,
      builder: (context) => _PayeeDialog(
        start: _draft.memo ?? '',
        matching: (_) => const [],
        memo: true,
      ),
    );
    if (typed != null && mounted) {
      _change(() {
        _draft.memo = typed.trim().isEmpty ? null : typed.trim();
        // No category yet: a payee that goes by a word in the memo fills
        // it, as the payee does.
        if (_category == null) {
          final remembered = snapshot.rememberedFor(
            _draft.payee ?? '',
            _account?.id,
            memo: _draft.memo,
          );
          if (remembered != null) {
            _draft.choose(remembered, snapshot.accounts);
          }
        }
      });
    }
  }

  Future<void> _pickAccount() async {
    final t = context.t;
    final accounts = _accounts;
    final chosen = _account;
    final picked = await showModalBottomSheet<PhoneAccount>(
      context: context,
      backgroundColor: Mid.panel,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final a in accounts)
              ListTile(
                key: ValueKey('paid-from-${a.id}'),
                title: Text(a.name, style: onest(16, weight: 500)),
                // What it holds now, entries waiting here counted: whether
                // the card will go through (owner, 2026-10-28, #184).
                subtitle: Text(
                  a.owes
                      ? t.phoneOwed(
                          formatMoney(
                            balanceNow(a, _othersWaiting, _store.counts),
                            currency: a.currency,
                          ),
                        )
                      : formatMoney(
                          balanceNow(a, _othersWaiting, _store.counts),
                          currency: a.currency,
                        ),
                  style: onest(14, color: Mid.ink2, tabular: true),
                ),
                trailing: a.id == chosen?.id
                    ? Icon(Icons.check, color: Mid.blue)
                    : null,
                onTap: () => Navigator.of(context).pop(a),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      // With no category, or Income, the amount is in the account's currency.
      _change(() {
        _draft.accountId = picked.id;
        _draft.fit(_currency);
      });
    }
  }

  Future<void> _pickDate() async {
    final today = _day(widget.now());
    final picked = await showDatePicker(
      calendarDelegate: const StyledCalendar(),
      context: context,
      initialDate: _draft.date ?? today,
      firstDate: DateTime(today.year - 1, today.month, today.day),
      // The phone records what was bought; what is still to come is the
      // computer's (a bill's due date, a scheduled row).
      lastDate: today,
    );
    if (picked != null && mounted) {
      _change(() => _draft.moveTo(picked == today ? null : picked));
    }
  }

  Future<void> _pickTime() async {
    final picked = await pickTimeOfDay(
      context,
      _draft.timeAt(widget.now()) ?? timeKey(widget.now()),
    );
    if (picked != null && mounted) _change(() => _draft.pickTime(picked));
  }

  /// What the category holds now and [after] this entry: less for money
  /// out, more for a refund. An overspent amount is said in words: a minus
  /// beside "left" reads as a sum to do.
  String _leftLine(Words t, PhoneCategory category, int left, int after) {
    // Made a moment ago on this phone: "overspent" would blame them for it.
    if (category.madeHere) return t.phoneNothingAssigned;
    String say(int minor) => formatMoney(minor.abs(), currency: _currency);
    // Past this paycheck's part, which its month still covers (#468).
    if (after < 0 && !category.overAt(after)) {
      return t.phoneAheadNow(say(after), monthName(t, category.coverMonth!));
    }
    if (left < 0 && !category.overAt(left)) return t.phoneLeftNow(say(after));
    if (after == left) {
      return left < 0 ? t.phoneOverNow(say(left)) : t.phoneLeftNow(say(left));
    }
    if (left < 0) {
      return after < 0
          ? t.phoneOverBoth(say(left), say(after))
          : t.phoneOverThenLeft(say(left), say(after));
    }
    return after < 0
        ? t.phoneOverAfter(say(left), say(after))
        : t.phoneLeftAfter(say(left), say(after));
  }

  String _waitingLine(Words t) {
    // A count waits as an entry does.
    final entries =
        _store.waiting.length +
        _store.counts.length +
        _store.snapshot.mine.length;
    final categories = _store.made.length;
    // A phone on its own has no computer to wait for (#534).
    final own = _store.snapshot.onItsOwn;
    if (categories == 0) {
      return own ? t.phoneWaitingOwn(entries) : t.phoneWaiting(entries);
    }
    if (entries == 0) {
      return own
          ? t.phoneWaitingCategoriesOwn(categories)
          : t.phoneWaitingCategories(categories);
    }
    return own
        ? t.phoneWaitingBothOwn(entries, categories)
        : t.phoneWaitingBoth(entries, categories);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_store, _draft]),
    builder: (context, _) {
      final t = context.t;
      final category = _category;
      final split = _draft.isSplit;
      final to = _to;
      final from = to == null ? null : _account;
      final left = category == null || to != null || split
          ? 0
          : leftNow(category, _othersWaiting);
      final amount = typedAmountMinor(_draft.typed, _currency);
      final moneyIn = _draft.moneyIn && to == null;
      // Moved out of [from]: what it holds once this has gone, or owes.
      final fromAfter = from == null
          ? 0
          : balanceNow(from, _othersWaiting, _store.counts) +
                (from.owes ? amount : -amount);
      final after = moneyIn ? left + amount : left - amount;
      final date = _draft.date;
      final over = to != null
          ? from != null && !from.owes && fromAfter < 0
          : category != null && !category.madeHere && category.overAt(after);
      // A category that has gone (deleted from the waiting list) isn't
      // something left to clear.
      final editing = _draft.editing;
      final nothing =
          editing == null &&
          _draft.typed.isEmpty &&
          !moneyIn &&
          _draft.payee == null &&
          category == null &&
          _draft.accountId == null &&
          _draft.date == null &&
          !_draft.timePicked &&
          _draft.memo == null;
      // The pad and Save sit at the foot, above Ledger and Budget, on every
      // phone. Where there isn't room, the pad's keys get lower first (down
      // to [_AmountPad.lowestKey]); only then does what's above them scroll.
      // On a short phone (below [_roomy]) the rows and gaps are lower and
      // the amount smaller, so the rows above the pad needn't scroll.
      return LayoutBuilder(
        builder: (context, box) {
          final low = box.maxHeight < _roomy;
          return Stack(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(20, low ? 0 : 4, 20, 4),
                child: CustomMultiChildLayout(
                  delegate: _EntryLayout(low: low),
                  children: [
                    LayoutId(
                      id: _EntryPart.top,
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Offered only while there is something to clear.
                            // While a waiting entry is being changed, it says
                            // so, and Cancel leaves that entry as it was.
                            SizedBox(
                              height: 44,
                              child: nothing
                                  ? null
                                  : Row(
                                      children: [
                                        Expanded(
                                          // A sum being typed, as pressed
                                          // (#547), else what's being fixed.
                                          child:
                                              isPadSum(_draft.typed) &&
                                                  editing == null
                                              ? _PadSum(
                                                  typed: _draft.typed,
                                                  currency: _currency,
                                                )
                                              : editing == null
                                              ? const SizedBox.shrink()
                                              : Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      _store.wasTaken(
                                                                editing,
                                                              ) &&
                                                              !_store.waiting
                                                                  .any(
                                                                    (e) =>
                                                                        e.id ==
                                                                        editing,
                                                                  )
                                                          ? t.phoneFixingTaken
                                                          : t.phoneFixing,
                                                      key: const ValueKey(
                                                        'fixing',
                                                      ),
                                                      // A sum being typed
                                                      // shares the place.
                                                      maxLines:
                                                          isPadSum(_draft.typed)
                                                          ? 1
                                                          : 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: onest(
                                                        13,
                                                        color: Mid.ink2,
                                                      ),
                                                    ),
                                                    if (isPadSum(_draft.typed))
                                                      _PadSum(
                                                        typed: _draft.typed,
                                                        currency: _currency,
                                                        problem: false,
                                                      ),
                                                  ],
                                                ),
                                        ),
                                        TextButton(
                                          key: const ValueKey('clear'),
                                          onPressed: () =>
                                              _change(_draft.clear),
                                          style: TextButton.styleFrom(
                                            minimumSize: const Size(44, 44),
                                            foregroundColor: Mid.blue,
                                            textStyle: onest(16),
                                          ),
                                          child: Text(
                                            editing == null
                                                ? t.phoneClear
                                                : t.ledgerCancel,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                            Row(
                              children: [
                                // Money out over Money in, in words (#781: the
                                // +/− button here wasn't found). Beside the
                                // amount, not a row of its own: the rows above
                                // the pad never scroll (#386), and the toast
                                // after Save covers the top of the page. Money
                                // moved is neither out nor in: no switch while
                                // an account is the "category".
                                SizedBox(
                                  width: _moneyWayWidth,
                                  child: to != null
                                      ? null
                                      : MoneyWaySwitch(
                                          moneyIn: moneyIn,
                                          vertical: true,
                                          height: low ? 26 : 30,
                                          fontSize: 14,
                                          onChanged: (v) {
                                            if (v != _draft.moneyIn) {
                                              _draft.flipSign();
                                            }
                                          },
                                        ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '${to != null
                                          ? ''
                                          : moneyIn
                                          ? '+'
                                          : '−'}${typedAmountShown(_draft.typed, _currency)}',
                                      maxLines: 1,
                                      style: onest(
                                        low ? 40 : 52,
                                        weight: 600,
                                        letterSpacing: -1,
                                        // Money out is ordinary ink with its
                                        // minus; red is for a shortfall.
                                        color: _draft.typed.isEmpty
                                            ? Mid.ink3
                                            : moneyIn
                                            ? Mid.green
                                            : Mid.ink,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: low ? 2 : 6),
                            // Its place is kept while no category is chosen, so the rows
                            // under it don't move when one is.
                            // A sentence with an amount wraps rather than cut
                            // the amount (ADR 0004 "No overflow stripe").
                            ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 22),
                              child: split
                                  // Each category's share, as the register
                                  // shows a split.
                                  ? Text(
                                      [
                                        for (final (i, l)
                                            in _draft.lines.indexed)
                                          '${_splitCategories.elementAtOrNull(i)?.name ?? ''} ${_lineShown(l, _draft.moneyIn, _currency)}',
                                      ].join(' · '),
                                      key: const ValueKey('split-line'),
                                      textAlign: TextAlign.center,
                                      style: onest(15, color: Mid.ink2),
                                    )
                                  : category == null ||
                                        category.isIncome ||
                                        (to != null && from == null)
                                  ? null
                                  : Text(
                                      from != null
                                          ? (from.owes
                                                ? t.phoneTransferOwedAfter(
                                                    from.name,
                                                    formatMoney(
                                                      fromAfter,
                                                      currency: from.currency,
                                                    ),
                                                  )
                                                : t.phoneTransferAfter(
                                                    from.name,
                                                    formatMoney(
                                                      fromAfter,
                                                      currency: from.currency,
                                                    ),
                                                  ))
                                          : _leftLine(t, category, left, after),
                                      key: const ValueKey('left-line'),
                                      textAlign: TextAlign.center,
                                      style: onest(
                                        15,
                                        color: over ? Mid.coral : Mid.ink2,
                                      ),
                                    ),
                            ),
                            SizedBox(height: low ? 6 : 12),
                            Material(
                              color: Mid.card,
                              borderRadius: BorderRadius.circular(14),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                children: [
                                  // Between their own accounts nobody was paid.
                                  if (to == null) ...[
                                    _FieldRow(
                                      low: low,
                                      key: const ValueKey('payee-row'),
                                      label: t.rowsColumnPayee,
                                      value: _draft.payee ?? '',
                                      onTap: _typePayee,
                                    ),
                                    Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: Mid.rule,
                                    ),
                                  ],
                                  _CategoryMenu(
                                    store: _store,
                                    // A category made here is in the currency
                                    // being paid in.
                                    currency: _currency,
                                    split: true,
                                    // Money in that isn't a refund is income;
                                    // money out never is.
                                    income: _draft.moneyIn ? _income : null,
                                    pays: _draft.moneyIn
                                        ? _payChoices(t, _store.snapshot)
                                        : const [],
                                    transfers: _transferChoices,
                                    onPicked: _picked,
                                    builder: (context, open) => _FieldRow(
                                      low: low,
                                      key: const ValueKey('category-row'),
                                      label: t.rowsColumnCategory,
                                      value: split
                                          ? t.startSplitCategories(
                                              _draft.lines.length,
                                            )
                                          : category?.name ?? '',
                                      // A split opens on its lines.
                                      onTap: split ? _openSplit : open,
                                    ),
                                  ),
                                  Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: Mid.rule,
                                  ),
                                  _FieldRow(
                                    low: low,
                                    key: const ValueKey('account-row'),
                                    label: to != null
                                        ? t.phoneFrom
                                        : moneyIn
                                        ? t.setupPaidInto
                                        : t.planLabelPaidFrom,
                                    value: _account?.name ?? '',
                                    onTap: _pickAccount,
                                  ),
                                  Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: Mid.rule,
                                  ),
                                  // Date and Memo share a row (owner,
                                  // 2026-12-05): one more full row would
                                  // make the rows above the pad scroll on
                                  // her phone. This year's date is short.
                                  IntrinsicHeight(
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Expanded(
                                          child: _WhenRow(
                                            low: low,
                                            date: date == null
                                                ? t.today
                                                : date.year == widget.now().year
                                                ? shortDate(date)
                                                : fullDate(date),
                                            time: _draft.timeAt(widget.now()),
                                            onDate: _pickDate,
                                            onTime: _pickTime,
                                          ),
                                        ),
                                        VerticalDivider(
                                          width: 1,
                                          thickness: 1,
                                          color: Mid.rule,
                                        ),
                                        Expanded(
                                          child: _FieldRow(
                                            low: low,
                                            key: const ValueKey('memo-row'),
                                            label: t.rowsHintMemo,
                                            value: _draft.memo ?? '',
                                            onTap: _typeMemo,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (_canRemember) ...[
                                    Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: Mid.rule,
                                    ),
                                    _RememberTick(
                                      on: _draft.remember,
                                      onTap: () => _change(
                                        () =>
                                            _draft.remember = !_draft.remember,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    LayoutId(
                      id: _EntryPart.pad,
                      child: _AmountPad(currency: _currency, onKey: _press),
                    ),
                    LayoutId(
                      id: _EntryPart.foot,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_notKept case final failed?) _NotKept(failed),
                          if (_missing != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                _missing!,
                                textAlign: TextAlign.center,
                                style: onest(15, color: Mid.gold),
                              ),
                            ),
                          if (_asks case final asks when asks.isNotEmpty)
                            _IncomeAnswers(
                              choices: asks,
                              named: (p) =>
                                  payTitle(t, _store.snapshot.data!, p),
                              onExpected: (c) => _save(expected: c),
                              onExtra: () => _save(extra: true),
                            )
                          else
                            FilledButton(
                              onPressed: _save,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(52),
                                backgroundColor: Mid.fill,
                                foregroundColor: Mid.onFill,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                textStyle: onest(17, weight: 600),
                              ),
                              child: Text(t.rowsSave),
                            ),
                          // Offered only while there is something waiting.
                          if (!_store.nothingOnTheWay)
                            TextButton(
                              key: const ValueKey('waiting-link'),
                              onPressed: _openWaiting,
                              style: TextButton.styleFrom(
                                minimumSize: const Size(44, 44),
                                foregroundColor: Mid.ink2,
                                textStyle: onest(14).copyWith(
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                              child: Text(
                                _waitingLine(t),
                                textAlign: TextAlign.center,
                              ),
                            )
                          else
                            const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // A toast (owner, 2026-10-08: "appeared and disappeared like a
              // regular toast notification"): what went in and what it did to
              // its category. At the top, where the emptied form has nothing; a
              // toast at the foot covered Save and the way to Budget.
              Positioned(
                top: 8,
                left: 20,
                right: 20,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, -0.4),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: _saved == null
                      ? const SizedBox.shrink()
                      : _SavedToast(
                          saved: _saved!,
                          lines: _savedLines,
                          onUndo: _undo,
                        ),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

/// What Save just put in, "Saved · Nomin −₮12,500.00", and what that left in
/// its category, with Undo.
class _SavedToast extends StatelessWidget {
  const _SavedToast({
    required this.saved,
    required this.lines,
    required this.onUndo,
  });
  final String saved;

  /// What it left in each category (none for income, which has nothing left
  /// in it to say); a line is red when its category is overspent now, and
  /// only that line.
  final List<({String text, bool over})> lines;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) => Material(
    key: const ValueKey('saved-toast'),
    color: Mid.raised,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: Mid.rule),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  saved,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: onest(15, weight: 500),
                ),
                // A split says each of its categories on its own line.
                for (final (i, l) in lines.indexed)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 2 : 0),
                    child: Text(
                      l.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: onest(14, color: l.over ? Mid.coral : Mid.ink2),
                    ),
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: onUndo,
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 44),
              foregroundColor: Mid.blue,
              textStyle: onest(15),
            ),
            child: Text(context.t.ledgerUndo),
          ),
        ],
      ),
    ),
  );
}

/// The categories, chosen from a dropdown on the screen they're for
/// (owner, 2026-10-17: "I don't like how you have to switch to the budgets
/// page to pick stuff. Let's have users just choose from a dropdown on the
/// same screen with Split (and a split icon next to it) at the top"). Split
/// first, while [split] offers it; Income for money in; the categories with
/// what's left in each, those waiting for a bill under Bills; the accounts
/// money can be moved to; "+ New category" last.
class _CategoryMenu extends StatefulWidget {
  const _CategoryMenu({
    required this.store,
    required this.currency,
    required this.onPicked,
    required this.builder,
    this.income,
    this.pays = const [],
    this.transfers = const [],
    this.split = false,
    this.exclude = const {},
    this.onlyCurrency = false,
    this.controller,
    this.first,
    this.newCategory = true,
  });
  final PhoneStore store;

  /// Offered before everything else: Not categorized, for a count.
  final PhoneCategory? first;

  /// "New category" ends the list; a count's difference has no need of it.
  final bool newCategory;

  /// A category made here is in this currency; with [onlyCurrency], the
  /// only one offered (Income has none of its own).
  final Currency currency;
  final bool onlyCurrency;
  final PhoneCategory? income;

  /// Each pay the forecast expects, offered by name under Income (#187):
  /// a paycheck saved under one stands in for its payday.
  final List<PhoneCategory> pays;
  final List<PhoneAccount> transfers;

  /// Split is offered first: picking it answers with [phoneSplitId].
  final bool split;

  /// Categories not offered: the ones a split's other lines have.
  final Set<String> exclude;
  final ValueChanged<PhoneCategory> onPicked;

  /// What opens it: given the way to open it.
  final Widget Function(BuildContext context, VoidCallback open) builder;

  /// To open it from outside (a split page with no lines yet).
  final MenuController? controller;

  @override
  State<_CategoryMenu> createState() => _CategoryMenuState();
}

class _CategoryMenuState extends State<_CategoryMenu> {
  late final _controller = widget.controller ?? MenuController();

  static PhoneCategory _toAccount(Words t, PhoneAccount to) => PhoneCategory(
    id: to.id,
    name: t.phoneTransferTo(to.name),
    leftMinor: 0,
    currency: to.currency,
    transfer: true,
  );

  Future<void> _newCategory() async {
    final made = await _openNewCategory(
      context,
      store: widget.store,
      currency: widget.currency,
      forEntry: true,
    );
    if (made == null || !mounted) return;
    widget.onPicked(made);
  }

  /// The list goes as soon as a line of it is tapped, so a second tap to
  /// be sure would land on what was under it: the Date row, a key of the
  /// pad, "+ Another category" opening the list again. For as long as a
  /// double tap takes, a tap there does nothing.
  void _holdTaps() => context.findAncestorStateOfType<_TapHoldState>()?.hold();

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Text(text, style: onest(13, weight: 600, color: Mid.ink2)),
  );

  /// The dropdown's width: what opens it, the screen less its 20-point
  /// sides. A menu is as wide as its widest item, so each item is this
  /// wide (a LayoutBuilder can't sit in the entry screen, which is measured
  /// by its height).
  double get _width => MediaQuery.sizeOf(context).width - 40;

  Widget _item({
    Key? key,
    Widget? leading,
    required String name,
    String? under,
    Widget? trailing,
    required VoidCallback onPressed,
  }) => MenuItemButton(
    key: key,
    onPressed: () {
      _holdTaps();
      onPressed();
    },
    style: MenuItemButton.styleFrom(
      minimumSize: const Size.fromHeight(52),
      padding: const EdgeInsets.symmetric(horizontal: 16),
    ),
    child: SizedBox(
      width: _width - 32,
      child: Row(
        children: [
          if (leading != null) ...[leading, const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: onest(16, weight: 500),
                ),
                if (under != null)
                  Text(under, style: onest(12, color: Mid.ink2)),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing],
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final store = widget.store;
    final categories = [
      for (final c in store.categories)
        if (!widget.exclude.contains(c.id) &&
            (!widget.onlyCurrency || c.currency == widget.currency))
          c,
    ];
    final income = widget.exclude.contains(phoneIncomeId)
        ? null
        : widget.income;
    final spend = [
      for (final c in categories)
        if (c.due == null) c,
    ];
    final bills = [
      for (final c in categories)
        if (c.due != null && c.kind != CategoryType.goal) c,
    ];
    final goals = [
      for (final c in categories)
        if (c.due != null && c.kind == CategoryType.goal) c,
    ];
    Widget category(PhoneCategory c) => _item(
      key: ValueKey('menu-${c.id}'),
      name: c.name,
      under: c.due != null
          ? t.phoneDue(shortDate(c.due!))
          : c.madeHere
          ? t.phoneNothingAssigned
          : null,
      trailing: c.isIncome
          ? null
          : _RoomMoney(
              leftNow(c, store.waiting),
              c.currency,
              room: 160,
              spokenFor: c.due != null,
              ahead: !c.overAt(leftNow(c, store.waiting)),
              short: store.snapshot.sums.any(
                (s) => s.over && s.pool.currency == c.currency,
              ),
            ),
      onPressed: () => widget.onPicked(c),
    );
    // No taller than most of a phone.
    final width = _width;
    return MenuAnchor(
      controller: _controller,
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(Mid.raised),
        minimumSize: WidgetStatePropertyAll(Size(width, 0)),
        maximumSize: WidgetStatePropertyAll(Size(width, 440)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      menuChildren: [
        if (widget.split)
          _item(
            key: const ValueKey('split-option'),
            leading: Icon(Icons.call_split_rounded, color: Mid.blue),
            name: t.phoneSplitTitle,
            onPressed: () => widget.onPicked(
              const PhoneCategory(id: phoneSplitId, name: '', leftMinor: 0),
            ),
          ),
        if (widget.split) Divider(height: 1, thickness: 1, color: Mid.rule),
        if (widget.first case final f?)
          _item(
            key: ValueKey('menu-${f.id}'),
            name: f.name,
            onPressed: () => widget.onPicked(f),
          ),
        if (income != null) category(income),
        if (income != null)
          for (final p in widget.pays) category(p),
        for (final c in spend) category(c),
        if (bills.isNotEmpty) ...[
          _heading(t.phoneBills),
          for (final c in bills) category(c),
        ],
        if (goals.isNotEmpty) ...[
          _heading(t.goalsTitle),
          for (final c in goals) category(c),
        ],
        if (widget.transfers.isNotEmpty) ...[
          _heading(t.phoneMoveToAccount),
          for (final a in widget.transfers)
            _item(
              key: ValueKey('menu-account-${a.id}'),
              name: t.phoneTransferTo(a.name),
              trailing: Text(
                a.owes
                    ? t.phoneOwed(
                        formatMoney(store.balanceOf(a), currency: a.currency),
                      )
                    : formatMoney(store.balanceOf(a), currency: a.currency),
                style: onest(14, color: Mid.ink2, tabular: true),
              ),
              onPressed: () => widget.onPicked(_toAccount(t, a)),
            ),
        ],
        if (widget.newCategory) ...[
          Divider(height: 1, thickness: 1, color: Mid.rule),
          _item(
            key: const ValueKey('new-category'),
            name: t.phoneNewCategory,
            onPressed: _newCategory,
          ),
        ],
      ],
      builder: (context, controller, _) => widget.builder(
        context,
        () => controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}

/// "Is this your expected paycheck, or extra money?" and its buttons, where
/// Save is (owner, 2026-12-26); and under a row still to be asked about.
class _IncomeAnswers extends StatelessWidget {
  const _IncomeAnswers({
    required this.choices,
    required this.named,
    required this.onExpected,
    required this.onExtra,
  });
  final List<IncomeChoice> choices;
  final String Function(PaySchedule pay) named;
  final void Function(IncomeChoice choice) onExpected;
  final VoidCallback onExtra;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Narrow enough to break at the comma, not before the last word.
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 264),
            child: Text(
              t.incomeAsk,
              key: const ValueKey('income-ask'),
              textAlign: TextAlign.center,
              style: onest(16, weight: 600, color: Mid.ink),
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (final c in choices) ...[
          FilledButton(
            key: ValueKey('income-expected-${c.pay.id}'),
            onPressed: () => onExpected(c),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              backgroundColor: Mid.fill,
              foregroundColor: Mid.onFill,
              shape: shape,
              textStyle: onest(16, weight: 600),
            ),
            child: Text(
              expectedPaycheck(t, choices, c, named),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton(
          key: const ValueKey('income-extra'),
          onPressed: onExtra,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            foregroundColor: Mid.ink,
            side: BorderSide(color: Mid.fill),
            shape: shape,
            textStyle: onest(16, weight: 600),
          ),
          child: Text(t.incomeExtra),
        ),
      ],
    );
  }
}

/// The pays the forecast expects, as the Category list offers them for
/// money in (#187): named as the computer's dropdown names them, each into
/// its own account.
List<PhoneCategory> _payChoices(Words t, PhoneSnapshot snapshot) {
  final accounts = {for (final a in snapshot.accounts) a.id: a};
  return [
    for (final p in snapshot.pays)
      if (accounts[p.accountId] case final a?)
        PhoneCategory(
          id: p.id,
          name: switch (p.name) {
            final n? => t.rowsIncomeFrom(n),
            null when snapshot.pays.length < 2 => t.rowsIncomePaycheck,
            null => t.rowsIncomeFrom(a.name),
          },
          leftMinor: 0,
          currency: a.currency,
          payInto: a.id,
        ),
  ];
}

/// Around every screen of the phone: told to [_TapHoldState.hold], it takes
/// every tap for as long as a double tap takes. Run by the frames, not a
/// timer, so a test's settle waits for it.
class _TapHold extends StatefulWidget {
  const _TapHold({required this.child});
  final Widget child;

  @override
  State<_TapHold> createState() => _TapHoldState();
}

class _TapHoldState extends State<_TapHold>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: kDoubleTapTimeout,
  )..addStatusListener((_) => setState(() {}));

  void hold() => _clock.forward(from: 0);

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AbsorbPointer(absorbing: _clock.isAnimating, child: widget.child);
}

/// One receipt over several categories (owner's pick, 2026-10-17, option
/// A): the total and what's left to place, a line for each category, and
/// the pad, which types into the line that's chosen. Done answers with the
/// lines that have an amount; Cancel with null.
class _SplitPage extends StatefulWidget {
  const _SplitPage({
    required this.store,
    required this.currency,
    required this.moneyIn,
    required this.payee,
    required this.total,
    required this.start,
    this.income,
  });
  final PhoneStore store;
  final Currency currency;
  final bool moneyIn;
  final String? payee;

  /// What was typed on the entry screen; null when nothing was.
  final int? total;
  final List<_Line> start;

  /// The app's Income, a line's category only for money in.
  final PhoneCategory? income;

  @override
  State<_SplitPage> createState() => _SplitPageState();
}

class _SplitPageState extends State<_SplitPage> {
  late final List<_Line> _lines = [...widget.start];

  /// The line the pad types into.
  late int _chosen = _lines.indexWhere((l) => l.typed.isEmpty) < 0
      ? 0
      : _lines.indexWhere((l) => l.typed.isEmpty);

  @override
  void initState() {
    super.initState();
    // Nothing to split yet: straight to the first category.
    if (_lines.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _another.open();
      });
    }
  }

  PhoneCategory? _categoryOf(String id) {
    if (id == phoneIncomeId) return widget.income;
    for (final c in widget.store.categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// What the lines come to, signed as the receipt is: a line the other
  /// way takes its share off.
  int get _sum => _lines.fold(0, (s, l) => s + _share(l, widget.currency));

  /// "+ Another category"'s dropdown, opened at once when there are no
  /// lines yet.
  final _another = MenuController();

  /// The dropdown for line [index], or for a new line when null. The other
  /// lines' categories aren't offered: a split names each once. Nor are
  /// other currencies': a dollar Groceries isn't on a tugrik receipt.
  Widget _menu(
    int? index,
    Widget Function(BuildContext context, VoidCallback open) builder,
  ) => _CategoryMenu(
    store: widget.store,
    currency: widget.currency,
    income: widget.income,
    onlyCurrency: true,
    controller: index == null ? _another : null,
    exclude: {
      for (final (i, l) in _lines.indexed)
        if (i != index) l.categoryId,
    },
    onPicked: (picked) => _picked(index, picked),
    builder: builder,
  );

  void _picked(int? index, PhoneCategory picked) {
    setState(() {
      if (index == null) {
        _lines.add((categoryId: picked.id, typed: '', back: false));
        _chosen = _lines.length - 1;
      } else {
        final l = _lines[index];
        _lines[index] = (categoryId: picked.id, typed: l.typed, back: l.back);
        _chosen = index;
      }
    });
  }

  void _press(String key) {
    if (_chosen >= _lines.length) return;
    setState(() {
      final l = _lines[_chosen];
      _lines[_chosen] = (
        categoryId: l.categoryId,
        typed: pressAmountKey(l.typed, key, widget.currency),
        back: l.back,
      );
    });
  }

  void _remove(int index) => setState(() {
    _lines.removeAt(index);
    // The pad stays on the line it was typing into.
    if (index < _chosen) _chosen--;
    if (_chosen >= _lines.length) _chosen = _lines.length - 1;
  });

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final currency = widget.currency;
    // As the lines and the total read: ₮37,500.
    String money(int v) => formatShort(v.abs(), currency: currency);
    final total = widget.total;
    final sum = _sum;
    // Returned more than was bought: the receipt is money the other way,
    // and the lines add up when they come to the amount that way.
    final flipped = total == null ? sum < 0 : sum != 0 && sum == -total;
    final left = total == null || flipped ? null : total - sum;
    final note = switch (left) {
      null when total == null && sum != 0 => t.rowsSplitInAll(money(sum)),
      null || 0 => null,
      // Not "left": on the phone that is what a budget has.
      > 0 => t.phoneSplitToPlace(money(left)),
      _ => t.rowsSplitTooMuch(money(left)),
    };
    final shown = total ?? sum.abs();
    final shownIn = widget.moneyIn != flipped;
    // What's left, offered to the line the pad is on while it's empty
    // (#543): one tap, not reading the figure and typing it.
    final chosen = _chosen < _lines.length ? _lines[_chosen] : null;
    final fill =
        left != null &&
            left > 0 &&
            chosen != null &&
            chosen.typed.isEmpty &&
            // A line marked returned goes the other way: filling it would
            // widen the gap.
            !chosen.back
        ? left
        : null;
    return Scaffold(
      backgroundColor: Mid.ground,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t.phoneSplitTitle,
                      style: onest(20, weight: 600),
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('split-cancel'),
                    onPressed: () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      foregroundColor: Mid.blue,
                      textStyle: onest(16),
                    ),
                    child: Text(t.ledgerCancel),
                  ),
                ],
              ),
              if (widget.payee case final payee?)
                Text(payee, style: onest(15, color: Mid.ink2)),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      '${shownIn ? '+' : '−'}${formatShort(shown, currency: currency)}',
                      key: const ValueKey('split-total'),
                      // Money out is ordinary ink with its minus.
                      style: onest(
                        30,
                        weight: 600,
                        color: shown == 0
                            ? Mid.ink3
                            : shownIn
                            ? Mid.green
                            : Mid.ink,
                      ),
                    ),
                  ),
                  if (note != null)
                    Text(
                      note,
                      key: const ValueKey('split-left'),
                      style: onest(15, tabular: true),
                    ),
                ],
              ),
              if (fill != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const ValueKey('split-fill'),
                    onPressed: () => setState(() {
                      _lines[_chosen] = (
                        categoryId: chosen.categoryId,
                        typed: typedOfMinor(fill, currency),
                        back: chosen.back,
                      );
                    }),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      foregroundColor: Mid.blue,
                      textStyle: onest(15, weight: 500),
                    ),
                    child: Text(
                      t.phoneSplitPutOn(
                        money(fill),
                        _categoryOf(chosen!.categoryId)?.name ?? '',
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView(
                  children: [
                    if (_lines.isNotEmpty)
                      Material(
                        color: Mid.card,
                        borderRadius: BorderRadius.circular(14),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            for (final (i, l) in _lines.indexed) ...[
                              if (i > 0)
                                Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: Mid.rule,
                                ),
                              _menu(
                                i,
                                (context, open) => _SplitLineRow(
                                  key: ValueKey('split-line-$i'),
                                  name: _categoryOf(l.categoryId)?.name ?? '',
                                  amount: l.typed.isEmpty
                                      ? ''
                                      : _lineShown(l, widget.moneyIn, currency),
                                  chosen: i == _chosen,
                                  // The other way from the receipt: a
                                  // return on a receipt for things bought.
                                  // Offered on the line being typed, and
                                  // kept in sight on one marked. Never on
                                  // Income, which is only money in.
                                  back:
                                      l.categoryId == phoneIncomeId ||
                                          !(i == _chosen || l.back)
                                      ? null
                                      : l.back,
                                  backLabel: widget.moneyIn
                                      ? t.phoneSplitSpent
                                      : t.phoneSplitReturned,
                                  onBack: () => setState(() {
                                    _lines[i] = (
                                      categoryId: l.categoryId,
                                      typed: l.typed,
                                      back: !l.back,
                                    );
                                    _chosen = i;
                                  }),
                                  // Chosen, a tap changes its category.
                                  onTap: () => i == _chosen
                                      ? open()
                                      : setState(() => _chosen = i),
                                  // Offered while there's another line to
                                  // keep.
                                  onRemove: _lines.length < 2
                                      ? null
                                      : () => _remove(i),
                                  removeLabel: t.rowsSplitRemove,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    _menu(
                      null,
                      (context, open) => Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          key: const ValueKey('split-another'),
                          onPressed: open,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(44, 48),
                            foregroundColor: Mid.blue,
                            textStyle: onest(15, weight: 500),
                          ),
                          child: Text(t.rowsSplitAnother),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_chosen < _lines.length && isPadSum(_lines[_chosen].typed))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _PadSum(
                    typed: _lines[_chosen].typed,
                    currency: currency,
                  ),
                ),
              _AmountPad(currency: currency, onKey: _press),
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('split-done'),
                onPressed: () {
                  // A line whose sum doesn't work out isn't dropped with its
                  // category: the pad goes to it, saying why (#547).
                  final wrong = _lines.indexWhere(
                    (l) => padProblem(l.typed, currency) != null,
                  );
                  if (wrong >= 0) {
                    setState(() => _chosen = wrong);
                    return;
                  }
                  Navigator.of(context).pop([
                    for (final l in _lines)
                      if (typedAmountMinor(l.typed, currency) != 0) l,
                  ]);
                },
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: Mid.fill,
                  foregroundColor: Mid.onFill,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: onest(17, weight: 600),
                ),
                child: Text(t.rowsSplitDone),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One line of the split page: its category and amount. Tapped, it is the
/// line the pad types into; tapped again, its category can be changed.
class _SplitLineRow extends StatelessWidget {
  const _SplitLineRow({
    super.key,
    required this.name,
    required this.amount,
    required this.chosen,
    required this.onTap,
    required this.onRemove,
    required this.removeLabel,
    required this.back,
    required this.backLabel,
    required this.onBack,
  });
  final String name;
  final String amount;
  final bool chosen;

  /// Whether the line goes the other way from the receipt; null when the
  /// toggle isn't offered on it.
  final bool? back;
  final String backLabel;
  final VoidCallback onBack;
  final VoidCallback onTap;
  final VoidCallback? onRemove;
  final String removeLabel;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: EdgeInsets.only(left: 16, right: onRemove == null ? 16 : 0),
      decoration: BoxDecoration(
        color: chosen ? Mid.raised : null,
        border: chosen ? Border.all(color: Mid.blue, width: 2) : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: onest(16, weight: 500),
            ),
          ),
          if (back case final on?) ...[
            _BackToggle(on: on, label: backLabel, onTap: onBack),
            const SizedBox(width: 8),
          ],
          Text(
            amount.isEmpty && chosen ? '|' : amount,
            style: onest(
              16,
              weight: 500,
              tabular: true,
              color: amount.isEmpty ? Mid.blue : Mid.ink,
            ),
          ),
          if (onRemove != null)
            IconButton(
              onPressed: onRemove,
              tooltip: removeLabel,
              icon: Icon(Icons.close_rounded, size: 18, color: Mid.ink3),
            ),
        ],
      ),
    ),
  );
}

/// A split line's "Returned" (or, on money in, "Spent"): its share counts
/// the other way from the receipt. Lit while on.
class _BackToggle extends StatelessWidget {
  const _BackToggle({
    required this.on,
    required this.label,
    required this.onTap,
  });
  final bool on;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    toggled: on,
    button: true,
    child: InkWell(
      key: const ValueKey('split-back'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: on ? Mid.blue.withValues(alpha: 0.18) : null,
              border: Border.all(color: on ? Mid.blue : Mid.rule),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (on) ...[
                  Icon(Icons.check_rounded, size: 14, color: Mid.blue),
                  const SizedBox(width: 4),
                ],
                Text(label, style: onest(13, color: on ? Mid.blue : Mid.ink2)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.low = false,
  });
  final String label;
  final String value;
  final VoidCallback onTap;

  /// 44 high rather than 50, on a short phone.
  final bool low;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: low ? 44 : 50),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Text(label, style: onest(15, color: Mid.ink2)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: onest(16, weight: 500),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Asks for a time of day, on the 24-hour clock the app writes times in;
/// null when it's closed without one.
Future<String?> pickTimeOfDay(BuildContext context, String from) async {
  final minutes = minutesOf(from);
  final picked = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
      // The app's own colors, where Flutter's would be purple.
      child: TimePickerTheme(
        data: TimePickerThemeData(
          backgroundColor: Mid.panel,
          dialBackgroundColor: Mid.ground,
          hourMinuteColor: WidgetStateColor.resolveWith(
            (s) => s.contains(WidgetState.selected) ? Mid.blue : Mid.ground,
          ),
          hourMinuteTextColor: WidgetStateColor.resolveWith(
            (s) => s.contains(WidgetState.selected) ? Mid.onAccent : Mid.ink,
          ),
          dialTextColor: WidgetStateColor.resolveWith(
            (s) => s.contains(WidgetState.selected) ? Mid.onAccent : Mid.ink,
          ),
        ),
        child: child!,
      ),
    ),
  );
  return picked == null
      ? null
      : timeKey(DateTime(2000, 1, 1, picked.hour, picked.minute));
}

/// The Date row of the entry screen: the day, and the time beside it
/// (#909), each opening its own picker. With no time, a clock stands where
/// it would be.
class _WhenRow extends StatelessWidget {
  const _WhenRow({
    required this.date,
    required this.time,
    required this.onDate,
    required this.onTime,
    required this.low,
  });
  final String date;
  final String? time;
  final VoidCallback onDate;
  final VoidCallback onTime;
  final bool low;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: InkWell(
          key: const ValueKey('date-row'),
          onTap: onDate,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: low ? 44 : 50),
            child: Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Row(
                children: [
                  Text(
                    context.t.rowsColumnDate,
                    style: onest(15, color: Mid.ink2),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        date,
                        // Never two lines: they'd make the row taller.
                        maxLines: 1,
                        softWrap: false,
                        style: onest(15, weight: 500),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      InkWell(
        key: const ValueKey('time-row'),
        onTap: onTime,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: low ? 44 : 50, minWidth: 44),
          child: Padding(
            padding: const EdgeInsets.only(left: 5, right: 12),
            child: Center(
              widthFactor: 1,
              child: time == null
                  ? Icon(
                      Icons.schedule_rounded,
                      size: 18,
                      color: Mid.ink3,
                      semanticLabel: context.t.rowsHintTime,
                    )
                  : Text(time!, style: onest(15, weight: 500)),
            ),
          ),
        ),
      ),
    ],
  );
}

enum _EntryPart { top, pad, foot }

/// The entry screen: what's typed and chosen at the top, Save at the foot,
/// the pad just above it. The pad takes the room left, between its lowest
/// and full height; what's above it scrolls only once the pad is at its
/// lowest.
class _EntryLayout extends MultiChildLayoutDelegate {
  _EntryLayout({required this.low});
  final bool low;
  double get _aboveSave => low ? 6 : 10;
  double get _abovePad => low ? 6 : 12;

  @override
  void performLayout(Size size) {
    final wide = BoxConstraints.tightFor(width: size.width);
    final foot = layoutChild(_EntryPart.foot, wide).height;
    final room = size.height - foot - _aboveSave - _abovePad;
    final lowest = _AmountPad.heightWith(_AmountPad.lowestKey);
    final top = layoutChild(
      _EntryPart.top,
      wide.copyWith(maxHeight: max(0, room - lowest)),
    ).height;
    final pad = (room - top).clamp(
      lowest,
      _AmountPad.heightWith(_AmountPad.fullKey),
    );
    layoutChild(_EntryPart.pad, wide.copyWith(minHeight: pad, maxHeight: pad));
    positionChild(_EntryPart.top, Offset.zero);
    positionChild(
      _EntryPart.pad,
      Offset(0, size.height - foot - _aboveSave - pad),
    );
    positionChild(_EntryPart.foot, Offset(0, size.height - foot));
  }

  @override
  bool shouldRelayout(_EntryLayout oldDelegate) => oldDelegate.low != low;
}

/// What an entry just put in can be taken back by, whether it went in as a
/// new one, and what the form goes on editing once it is taken back.
typedef _Put = ({
  Future<bool> Function() takeBack,
  bool asNew,
  String? editing,
});

/// Runs [act], a Delete or an Undo away from the entry screen; when the
/// phone couldn't write it down, a snack bar says so (#298).
Future<void> _orSayWhy(
  BuildContext context,
  FutureOr<void> Function() act,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final t = context.t;
  try {
    await act();
  } on PhoneNotKeptException catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: phoneSnackTime,
          key: const ValueKey('not-kept-said'),
          backgroundColor: Mid.raised,
          shape: RoundedRectangleBorder(side: BorderSide(color: Mid.coral)),
          content: Text(notKeptWords(t, e), style: onest(15, color: Mid.ink)),
        ),
      );
  }
}

/// Over Save, when the phone couldn't write down what was typed (#298): in
/// the failure color, so it isn't taken for a field still to fill in.
class _NotKept extends StatelessWidget {
  const _NotKept(this.failed);
  final PhoneNotKeptException failed;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      key: const ValueKey('not-kept'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Mid.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Mid.coral),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 20, color: Mid.coral),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              notKeptWords(context.t, failed),
              style: onest(15, color: Mid.ink, height: 1.3),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The sum typed on the pad as it was pressed, `22,000 + 2,000`, and why it
/// doesn't work out when it doesn't (#547). Nothing while one amount is
/// typed: the big figure above it shows what the sum comes to.
class _PadSum extends StatelessWidget {
  const _PadSum({
    required this.typed,
    required this.currency,
    this.problem = true,
  });
  final String typed;
  final Currency currency;

  /// Why it doesn't work out goes under it; false where there's no room,
  /// and Save says it.
  final bool problem;

  @override
  Widget build(BuildContext context) {
    final shown = padSumShown(typed, currency);
    if (shown == null) return const SizedBox.shrink();
    final problem = this.problem
        ? padProblemSays(context, typed, currency)
        : null;
    return Column(
      key: const ValueKey('pad-sum'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // A long receipt keeps its newest numbers in sight: the start goes
        // off the left edge, not the end.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          physics: const NeverScrollableScrollPhysics(),
          child: Text(
            shown,
            maxLines: 1,
            softWrap: false,
            style: onest(15, tabular: true, color: Mid.ink2),
          ),
        ),
        if (problem != null)
          Text(
            problem,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: onest(13, color: Mid.gold),
          ),
      ],
    );
  }
}

/// Why the pad's sum doesn't work out, in words; null when it does.
String? padProblemSays(BuildContext context, String typed, Currency currency) {
  final t = context.t;
  return switch (padProblem(typed, currency)) {
    null => null,
    PadProblem.byZero => t.phonePadByZero,
    PadProblem.belowZero => t.phonePadBelowZero,
    PadProblem.tooBig => t.phonePadTooBig,
  };
}

/// Digits, a point for a currency with cents, delete, and the signs for a
/// sum down the right (#547).
class _AmountPad extends StatelessWidget {
  const _AmountPad({required this.currency, required this.onKey});
  final Currency currency;
  final ValueChanged<String> onKey;

  /// A key's height where there is room, and the lowest it goes where there
  /// isn't: Apple's smallest touch target.
  static const double fullKey = 52;
  static const double lowestKey = 44;
  static const double _gap = 8;
  static double heightWith(double key) => key * 4 + _gap * 3;

  @override
  Widget build(BuildContext context) {
    final keys = [
      '1', '2', '3', '/', '4', '5', '6', '*', '7', '8', '9', '-', //
      currency.decimals == 0 ? '' : '.', '0', '<', '+',
    ];
    // Full height unless the entry's layout gives it less.
    return SizedBox(
      height: heightWith(fullKey),
      child: Column(
        children: [
          for (var row = 0; row < 4; row++) ...[
            if (row > 0) const SizedBox(height: _gap),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var col = 0; col < 4; col++) ...[
                    if (col > 0) const SizedBox(width: 8),
                    Expanded(child: _key(context, keys[row * 4 + col])),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _key(BuildContext context, String key) {
    if (key.isEmpty) return const SizedBox.shrink();
    return Material(
      color: Mid.panel,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('pad-$key'),
        onTap: () => onKey(key),
        child: Center(
          child: switch (key) {
            '<' => Icon(
              Icons.backspace_outlined,
              size: 24,
              color: Mid.ink,
              semanticLabel: context.t.phoneDeleteDigit,
            ),
            '+' || '-' || '*' || '/' => Text(
              const {'+': '+', '-': '−', '*': '×', '/': '÷'}[key]!,
              semanticsLabel: switch (key) {
                '+' => context.t.phonePadPlus,
                '-' => context.t.phonePadMinus,
                '*' => context.t.phonePadTimes,
                _ => context.t.phonePadDivide,
              },
              // Set apart from the digits, as signs between them.
              style: onest(28, color: Mid.ink2),
            ),
            // The point as the currency's people write it: `,` in rupiah.
            _ => Text(key == '.' ? currency.point : key, style: onest(22)),
          },
        ),
      ),
    );
  }
}

/// The payee, typed on the phone's own keyboard. As it is typed, payees
/// from the ledger's history that fit are offered under it; a tap takes one.
/// The box Payee opens, with the payees that start that way; or with
/// [memo], the one Memo opens, with nothing offered.
class _PayeeDialog extends StatefulWidget {
  const _PayeeDialog({
    required this.start,
    required this.matching,
    this.memo = false,
  });
  final String start;
  final List<String> Function(String typed) matching;
  final bool memo;

  @override
  State<_PayeeDialog> createState() => _PayeeDialogState();
}

class _PayeeDialogState extends State<_PayeeDialog> {
  late final _text = TextEditingController(text: widget.start);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final offered = widget.matching(_text.text);
    return AlertDialog(
      backgroundColor: Mid.panel,
      title: Text(
        widget.memo ? t.rowsHintMemo : t.rowsColumnPayee,
        style: onest(18, weight: 600),
      ),
      contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: ValueKey(widget.memo ? 'memo-field' : 'payee-field'),
              controller: _text,
              autofocus: true,
              textCapitalization: widget.memo
                  ? TextCapitalization.sentences
                  : TextCapitalization.words,
              style: onest(17),
              cursorColor: Mid.blue,
              onChanged: (_) => setState(() {}),
              onSubmitted: (value) => Navigator.of(context).pop(value),
            ),
            for (final p in offered)
              InkWell(
                onTap: () => Navigator.of(context).pop(p),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      p,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: onest(16, color: Mid.ink),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.ledgerCancel, style: onest(15, color: Mid.blue)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_text.text),
          child: Text(
            t.rowsSave,
            style: onest(15, weight: 600, color: Mid.blue),
          ),
        ),
      ],
    );
  }
}

class _AccountsScreen extends StatefulWidget {
  const _AccountsScreen({required this.store, required this.now});
  final PhoneStore store;
  final DateTime Function() now;

  @override
  State<_AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<_AccountsScreen> {
  PhoneStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    // The line under Net worth: how the backups stand now.
    unawaited(store.refreshBackups());
  }

  /// Which wallets run out within sixty days, worked out once per ledger.
  LedgerData? _runsFor;
  Map<int, ({DateTime date, int low, bool ifAllNow})> _runs = const {};
  Map<int, ({DateTime date, int low, bool ifAllNow})> _runsOut(
    LedgerData data,
  ) {
    if (identical(_runsFor, data)) return _runs;
    _runsFor = data;
    final today = widget.now();
    return _runs = {
      for (final a in data.openAccounts)
        if (!hasForecastBars(a))
          a.id: ?shortSoon(
            data,
            a,
            today: today,
            spending: _spendingOf(data, a, today),
          ),
    };
  }

  /// What a bank account's Projected Balance warns about, as its Ledger
  /// says it; one already below zero shows its balance in coral.
  String? _warns(LedgerData? data, PhoneAccount account) {
    final a = data?.accounts[int.tryParse(account.id)];
    if (data == null || a == null || !hasForecastBars(a)) return null;
    final bars = forecastBars(data, a, today: widget.now());
    return bars.working < 0 ? null : barsWarn(context.t, bars)?.says;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) => _page(context),
  );

  /// An archived account is shown again, with an Undo.
  Future<void> _showAgain(AccountInfo a) async {
    final done = await _doAccount(
      context,
      store,
      PhoneArchiveAccount(a.id, false),
    );
    if (done == null || !mounted) return;
    _accountSaid(
      context,
      store,
      _AccountDone(done, context.t.phoneAccountShown(a.name)),
    );
  }

  /// Add account: after it, the Ledger shows the new account.
  Future<void> _add() async {
    final done = await _openNewAccount(
      context,
      store: store,
      today: widget.now(),
    );
    if (done == null || !mounted) return;
    _accountSaid(context, store, done);
    store.registerRequest.value = done.show;
    final nav = Navigator.of(context)..popUntil((r) => r.isFirst);
    // "Or import a file from your bank": the picker opens over the new
    // account's rows, from the navigator's own place, which stays when
    // this page goes.
    final made = store.snapshot.data?.accounts[done.show];
    if (done.import && made != null) {
      final place = nav.context;
      if (!place.mounted) return;
      final imported = await _openImport(
        place,
        store: store,
        account: made,
        today: widget.now(),
      );
      // Its bar was put away for the file: no file came in, so adding the
      // account is said again with its Undo.
      if (!imported && place.mounted) {
        _accountSaid(place, store, done);
      }
    }
  }

  /// Bank accounts, then cash, then credit, as the computer's sidebar has
  /// them.
  List<(String, List<PhoneAccount>)> _groups(Words t, PhoneSnapshot s) {
    final bank = [
      for (final a in s.accounts)
        if (!a.cash && !a.owes) a,
    ];
    final cash = [
      for (final a in s.accounts)
        if (a.cash) a,
    ];
    final credit = [
      for (final a in s.accounts)
        if (a.owes) a,
    ];
    return [
      if (bank.isNotEmpty) (t.ledgerGroupBank, bank),
      if (cash.isNotEmpty) (t.ledgerGroupCash, cash),
      if (credit.isNotEmpty) (t.ledgerGroupCredit, credit),
    ];
  }

  /// Net worth, each currency on its own line, with what archived accounts
  /// hold said under it so it isn't a mystery sum.
  Widget _netWorth(Words t, LedgerData data, {bool backups = false}) {
    final net = data.balancesByCurrency(data.balanceSheetAccounts);
    final archived = data.balancesByCurrency(data.archivedAccounts)
      ..removeWhere((_, v) => v == 0);
    return Container(
      key: const ValueKey('net-worth'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Mid.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Mid.rule),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.ledgerNetWorth, style: onest(13, color: Mid.ink2)),
          const SizedBox(height: 2),
          for (final e in net.entries)
            Shrink(
              Text(
                formatMoney(e.value, currency: e.key),
                key: ValueKey('net-worth-${e.key.code}'),
                maxLines: 1,
                style: onest(
                  net.length > 1 ? 18 : 26,
                  weight: 700,
                  tabular: true,
                  color: e.value < 0 ? Mid.coral : Mid.ink,
                ),
              ),
            ),
          if (archived.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                t.ledgerInclArchived(
                  [
                    for (final e in archived.entries)
                      formatMoney(e.value, currency: e.key),
                  ].join(' · '),
                ),
                key: const ValueKey('net-worth-archived'),
                style: onest(13, color: Mid.ink2, tabular: true),
              ),
            ),
          // A phone on its own: what this phone did about backups (#534).
          if (backups) _NetWorthBackup(store: store, now: widget.now),
        ],
      ),
    );
  }

  Widget _account(
    BuildContext context,
    PhoneAccount a,
    ({DateTime date, int low, bool ifAllNow})? runsOut, {
    String? warns,
  }) {
    final t = context.t;
    // This phone's waiting entries are counted, as they are in what each
    // category has left.
    final balance = store.balanceOf(a);
    final amount = formatMoney(balance.abs(), currency: a.currency);
    final line = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            a.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: onest(17, weight: 500),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          flex: 2,
          child: Shrink(
            end: true,
            Text(
              a.owes
                  ? (balance < 0
                        ? t.ledgerBankOwesYou(amount)
                        : t.phoneOwed(amount))
                  : formatMoney(balance, currency: a.currency),
              maxLines: 1,
              style: onest(
                17,
                weight: 600,
                tabular: true,
                color: !a.owes && balance < 0 ? Mid.coral : Mid.ink,
              ),
            ),
          ),
        ),
      ],
    );
    // One only the forecast's worst-case switches make says so (#760).
    final says = runsOut == null
        ? warns
        : runsOut.date == dateOnly(widget.now())
        ? (runsOut.ifAllNow ? t.planRunsOutTodayIfSpent : t.planRunsOutToday)
        : runsOut.ifAllNow
        ? t.planRunsOutIfSpent(sayDate(t, runsOut.date))
        : t.planRunsOutZero(sayDate(t, runsOut.date));
    return Container(
      key: ValueKey('account-${a.id}'),
      decoration: BoxDecoration(
        color: Mid.card,
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // A tap opens the Ledger on this account, its header over its rows.
          InkWell(
            key: ValueKey('open-account-${a.id}'),
            onTap: () {
              final id = int.tryParse(a.id);
              if (id == null || store.snapshot.data == null) return;
              store.registerRequest.value = id;
              Navigator.of(context).popUntil((r) => r.isFirst);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    line,
                    if (says != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          says,
                          key: ValueKey('runs-out-${a.id}'),
                          style: onest(13, color: Mid.coral),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          // Cash is counted here too (#119, owner: "Both").
          if (a.cash)
            Padding(
              padding: const EdgeInsets.only(left: 16, bottom: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: ValueKey('count-${a.id}'),
                  onPressed: () =>
                      _openCount(context, store: store, account: a),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: EdgeInsets.zero,
                    foregroundColor: Mid.blue,
                    textStyle: onest(15, weight: 500),
                  ),
                  child: Text(t.countTitle),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _page(BuildContext context) {
    final t = context.t;
    final snapshot = store.snapshot;
    final data = snapshot.data;
    final runs = data == null
        ? const <int, ({DateTime date, int low, bool ifAllNow})>{}
        : _runsOut(data);
    final groups = _groups(t, snapshot);
    return Scaffold(
      backgroundColor: Mid.ground,
      appBar: AppBar(
        backgroundColor: Mid.ground,
        foregroundColor: Mid.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(t.ledgerGroupAccounts, style: onest(20, weight: 600)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          // The open budget's accounts (#675).
          if (_PhoneBudgetSwitcher.shows(store))
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 0, 0, 12),
              child: _PhoneBudgetSwitcher(
                store: store,
                padding: EdgeInsets.zero,
              ),
            ),
          if (!snapshot.onItsOwn)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _FromMac(made: snapshot.madeAt, today: widget.now()),
            ),
          if (data != null && data.balanceSheetAccounts.isNotEmpty) ...[
            _netWorth(t, data, backups: store.backupActs != null),
            const SizedBox(height: 8),
          ],
          for (final (name, accounts) in groups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 12, 2, 6),
              child: Text(name, style: onest(13, weight: 700, color: Mid.ink2)),
            ),
            for (final a in accounts) ...[
              _account(
                context,
                a,
                runs[int.tryParse(a.id)],
                warns: _warns(data, a),
              ),
              const SizedBox(height: 8),
            ],
          ],
          // Put away, with what they hold still in Net worth: a way back.
          if (data != null && data.archivedAccounts.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 12, 2, 6),
              child: Text(
                t.setupArchived,
                style: onest(13, weight: 700, color: Mid.ink2),
              ),
            ),
            for (final a in data.archivedAccounts)
              Container(
                key: ValueKey('archived-${a.id}'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                constraints: const BoxConstraints(minHeight: 56),
                decoration: BoxDecoration(
                  color: Mid.card,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: onest(16, weight: 500),
                          ),
                          Text(
                            a.isOwed
                                ? t.setupAmountOwed(
                                    formatShort(
                                      -data.balanceOf(a.id),
                                      currency: a.currency,
                                    ),
                                  )
                                : formatShort(
                                    data.balanceOf(a.id),
                                    currency: a.currency,
                                  ),
                            style: onest(13, color: Mid.ink2, tabular: true),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      key: ValueKey('show-again-${a.id}'),
                      onPressed: () => unawaited(_showAgain(a)),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 44),
                        foregroundColor: Mid.blue,
                        textStyle: onest(15, weight: 600),
                      ),
                      child: Text(t.phoneShowAgain),
                    ),
                  ],
                ),
              ),
          ],
          if (data != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('to-payees'),
                onPressed: () => unawaited(
                  _openPayees(context, store: store, now: widget.now),
                ),
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  foregroundColor: Mid.blue,
                  textStyle: onest(15, weight: 500),
                ),
                child: Text(t.ledgerPayees),
              ),
            ),
            // What went out, by category, over a span picked (#704).
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('to-spending'),
                onPressed: () => unawaited(
                  _openSpending(context, store: store, now: widget.now),
                ),
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  foregroundColor: Mid.blue,
                  textStyle: onest(15, weight: 500),
                ),
                child: Text(t.ledgerSectionSpending),
              ),
            ),
            FilledButton.icon(
              key: const ValueKey('add-account'),
              onPressed: _add,
              icon: const Icon(Icons.add_rounded),
              label: Text(t.setupAddAccount),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: Mid.fill,
                foregroundColor: Mid.onFill,
                textStyle: onest(16, weight: 600),
              ),
            ),
            // A phone on its own keeps its backups here (#534 piece 3).
            if (store.backupActs != null) ...[
              const SizedBox(height: 24),
              _BackupsRow(store: store, now: widget.now),
            ],
            // And from here goes to a second phone or a computer (#534
            // piece 4).
            if (store.shareActs != null) ...[
              const SizedBox(height: 8),
              _ShareRow(store: store),
            ],
          ],
        ],
      ),
    );
  }
}

/// What this phone has made that the Mac hasn't taken in: its entries and
/// its new categories, still the phone's to delete.
class _WaitingScreen extends StatelessWidget {
  const _WaitingScreen({required this.store, this.typing = false});
  final PhoneStore store;

  /// Something is typed on the entry screen: opening an entry says it goes.
  final bool typing;

  /// Back to the entry screen with [e] on it, to be fixed.
  Future<void> _open(BuildContext context, PhoneEntry e) async {
    if (typing) {
      final t = context.t;
      final sure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: Mid.panel,
          content: Text(t.phoneOpenWaiting, style: onest(17, height: 1.35)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(t.ledgerCancel, style: onest(15, color: Mid.blue)),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(
                t.phoneOpen,
                style: onest(15, weight: 600, color: Mid.blue),
              ),
            ),
          ],
        ),
      );
      if (sure != true || !context.mounted) return;
    }
    Navigator.of(context).pop(e);
  }

  /// Deleting a category takes the entries filed in it too, so it says how
  /// many and how much first.
  Future<void> _deleteCategory(BuildContext context, PhoneCategory c) async {
    final t = context.t;
    final inIt = [
      for (final e in store.waiting)
        if (e.categoryIds.contains(c.id)) e,
    ];
    if (inIt.isNotEmpty) {
      // What was spent in it, less what came back; a split's share in it.
      final total = inIt
          .fold<int>(
            0,
            (sum, e) =>
                sum +
                (e.isSplit
                    ? e.lines
                          .where((l) => l.categoryId == c.id)
                          .fold(0, (s, l) => s + l.amountMinor)
                    : e.amountMinor),
          )
          .abs();
      final sure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: Mid.panel,
          content: Text(
            // A split goes whole, its other categories' shares too: said
            // with the whole amount.
            inIt.any((e) => e.isSplit)
                ? t.phoneDeleteCategoryWhole(
                    inIt.length,
                    c.name,
                    formatMoney(
                      inIt.fold<int>(0, (s, e) => s + e.amountMinor).abs(),
                      currency: c.currency,
                    ),
                  )
                : t.phoneDeleteCategory(
                    inIt.length,
                    c.name,
                    formatMoney(total, currency: c.currency),
                  ),
            style: onest(17, height: 1.35),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(t.ledgerCancel, style: onest(15, color: Mid.blue)),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(
                t.rowsDelete,
                style: onest(15, weight: 600, color: Mid.coral),
              ),
            ),
          ],
        ),
      );
      if (sure != true) return;
    }
    if (!context.mounted) return;
    await _orSayWhy(context, () => store.removeCategory(c.id));
  }

  Widget _row({
    Key? key,
    required String title,
    required String under,
    Widget? amount,
    VoidCallback? onTap,
    required VoidCallback onDelete,
    required String deleteLabel,
  }) => Material(
    key: key,
    color: Mid.card,
    borderRadius: BorderRadius.circular(14),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: onest(16, weight: 500),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    under,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: onest(12, color: Mid.ink2),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ?amount,
            TextButton(
              onPressed: onDelete,
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
                foregroundColor: Mid.blue,
                textStyle: onest(14),
              ),
              child: Text(deleteLabel),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final t = context.t;
      final names = {
        for (final c in store.categories) c.id: c,
        for (final p in _payChoices(t, store.snapshot)) p.id: p,
      };
      final accounts = {for (final a in store.snapshot.accounts) a.id: a};
      final made = store.made;
      // Waiting, then what is in the phone's ledger and not yet on a
      // computer: the same rows to open or delete.
      final entries = [
        ...store.waiting.reversed,
        ...store.snapshot.mine.reversed,
      ];
      final counts = store.counts.reversed.toList();
      return Scaffold(
        backgroundColor: Mid.ground,
        appBar: AppBar(
          backgroundColor: Mid.ground,
          foregroundColor: Mid.ink,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: Text(
            store.snapshot.onItsOwn
                ? t.phoneWaitingTitleOwn
                : t.phoneWaitingTitle,
            style: onest(20, weight: 600),
          ),
        ),
        body: ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          itemCount: made.length + counts.length + entries.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            if (i >= made.length && i < made.length + counts.length) {
              final c = counts[i - made.length];
              final account = accounts[c.accountId];
              final currency = account?.currency ?? Currency.mnt;
              return _row(
                key: ValueKey('waiting-${c.id}'),
                title: account == null
                    ? t.countTitle
                    : t.phoneCountedTitle(account.name),
                // One the computer won't take says why, not only that it
                // waits.
                under: store.countable(c.accountId)
                    ? fullDate(c.date)
                    : store.snapshot.onItsOwn
                    ? t.phoneCountCantGoInOwn
                    : t.phoneCountCantGoIn,
                amount: Text(
                  formatMoney(c.countedMinor, currency: currency),
                  style: onest(16, weight: 600, tabular: true),
                ),
                onDelete: () =>
                    _orSayWhy(context, () => store.removeCount(c.id)),
                deleteLabel: t.rowsDelete,
              );
            }
            if (i < made.length) {
              final c = made[i];
              return _row(
                key: ValueKey('waiting-category-${c.id}'),
                title: c.name,
                // What it will take to the computer, so a fix shows here.
                under: switch (c.plan) {
                  final p? when p.kind == PlanKind.byDate && c.due != null =>
                    t.phoneWaitingCategoryBill(
                      formatShort(p.amount, currency: c.currency),
                      shortDate(c.due!),
                    ),
                  final p? => t.phoneWaitingCategoryAmount(
                    formatShort(p.amount, currency: c.currency),
                  ),
                  null => t.rowsNewCategoryNote,
                },
                // Nothing has left the phone: it opens to be changed, its
                // entries staying in it (#243).
                onTap: () => _openNewCategory(
                  context,
                  store: store,
                  currency: c.currency,
                  editing: c,
                ),
                onDelete: () => _deleteCategory(context, c),
                deleteLabel: t.rowsDelete,
              );
            }
            final e = entries[i - made.length - counts.length];
            final category = names[e.categoryId];
            // Money moved: the two accounts are its name.
            final to = accounts[e.categoryId];
            // Only a transfer has no payee: one whose account has gone
            // from the ledger still says what it was.
            final moved = to != null || e.payee.isEmpty;
            final filed = e.isSplit
                ? t.startSplitCategories(e.lines.length)
                : e.categoryId == phoneIncomeId
                ? names[phonePayId(int.tryParse(e.extra ?? '') ?? 0)]?.name ??
                      t.ledgerIncome
                // A pay stopped on the computer meanwhile: it comes in
                // as Income.
                : category == null && phonePayOf(e.categoryId) != null
                ? t.ledgerIncome
                : moved
                ? t.startTransfer
                : category?.name ?? '';
            final memo = e.memo == null ? '' : ' · ${e.memo}';
            return _row(
              title: to != null
                  ? t.phoneTransferTitle(
                      accounts[e.accountId]?.name ?? '',
                      to.name,
                    )
                  : moved
                  ? (accounts[e.accountId]?.name ?? t.startTransfer)
                  : e.payee,
              under: switch (e.lines) {
                // A category of it is gone from the ledger: the computer
                // won't take it in, so it says what to do.
                final lines
                    when lines.any(
                      (l) =>
                          l.categoryId != phoneIncomeId &&
                          names[l.categoryId] == null,
                    ) =>
                  t.phoneWaitingCategoryGone,
                // A line the other way from the receipt (a return) says
                // its sign.
                final lines when lines.isNotEmpty =>
                  '${[for (final l in lines) '${l.categoryId == phoneIncomeId ? t.ledgerIncome : names[l.categoryId]!.name} ${(l.amountMinor > 0) == (e.amountMinor > 0) ? '' : (l.amountMinor > 0 ? '+' : '−')}${formatShort(l.amountMinor.abs(), currency: accounts[e.accountId]?.currency ?? Currency.mnt)}'].join(' · ')} · ${fullDate(e.date)}$memo',
                // Its memo last (#386): what tells two alike apart.
                _ => '$filed · ${fullDate(e.date)}$memo',
              },
              amount: Text(
                moved
                    ? formatMoney(
                        e.amountMinor.abs(),
                        currency:
                            to?.currency ??
                            accounts[e.accountId]?.currency ??
                            Currency.mnt,
                      )
                    : _signed(
                        e.amountMinor,
                        // An entry is in its account's currency; Income has
                        // none of its own.
                        accounts[e.accountId]?.currency ??
                            category?.currency ??
                            Currency.mnt,
                      ),
                style: onest(
                  16,
                  weight: 600,
                  tabular: true,
                  // Money out is ordinary ink with its minus.
                  color: moved || e.amountMinor < 0 ? Mid.ink : Mid.green,
                ),
              ),
              key: ValueKey('waiting-${e.id}'),
              onTap: () => _open(context, e),
              onDelete: () => _orSayWhy(context, () => store.remove(e.id)),
              deleteLabel: t.rowsDelete,
            );
          },
        ),
      );
    },
  );
}

/// The open budget, at the top of Ledger, Budget, Accounts and a budget's
/// setup while the ledger has more than one (#675, piece 5): a tap lists
/// them all, and the one picked opens on this phone only, as on a
/// computer. Each budget but the first has a trash icon that opens the
/// Delete budget window, as the computer's menu does (#788).
class _PhoneBudgetSwitcher extends StatelessWidget {
  const _PhoneBudgetSwitcher({
    required this.store,
    this.onOpened,
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 0),
  });

  final PhoneStore store;

  /// Around it: in line with the page's own edges.
  final EdgeInsets padding;

  /// After another budget opened, with its id (null: the first).
  final ValueChanged<int?>? onOpened;

  /// Whether there is another budget to switch to.
  static bool shows(PhoneStore store) =>
      (store.snapshot.data?.budgets.length ?? 0) > 1;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final data = store.snapshot.data;
      if (data == null || data.budgets.length < 2) {
        return const SizedBox.shrink();
      }
      final t = context.t;
      final open = data.viewing?.id;
      final current = data.budgets.firstWhere(
        (b) => b.id == open,
        orElse: () => data.budgets.first,
      );
      Future<void> delete(BudgetInfo b) async {
        final keep = await showDialog<bool>(
          context: context,
          builder: (_) => DeleteBudgetWindow(data: data, budget: b),
        );
        if (keep == null || !context.mounted) return;
        final name = budgetNameOf(t, b);
        try {
          final done = await store.actRow(PhoneDeleteBudget(b.id!, keep: keep));
          if (!context.mounted) return;
          _saidWithUndo(
            context,
            store,
            done,
            t.budgetsDeleted(name),
            'phone-budget-deleted',
          );
        } catch (e) {
          debugPrint('A budget couldn’t be deleted: $e');
          if (!context.mounted) return;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                persist: false,
                duration: phoneSnackTime,
                backgroundColor: Mid.raised,
                content: Text(
                  t.ledgerCouldntSave,
                  style: onest(15, color: Mid.ink),
                ),
              ),
            );
        }
      }

      Future<void> pick() async {
        final picked = await _pickBudget(context, data.budgets, current.id);
        if (picked == null) return;
        if (picked.delete) {
          await delete(data.budgets.firstWhere((b) => b.id == picked.id));
          return;
        }
        if (picked.id == current.id) return;
        try {
          await store.actRow(PhoneOpenBudget(picked.id));
          onOpened?.call(picked.id);
        } catch (e) {
          debugPrint('Another budget couldn’t be opened: $e');
        }
      }

      return Padding(
        padding: padding,
        child: Material(
          color: Mid.card,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: const ValueKey('phone-budget-switcher'),
            borderRadius: BorderRadius.circular(12),
            onTap: pick,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
              child: Row(
                children: [
                  Text(
                    t.budgetsSwitcherLabel,
                    style: onest(13, color: Mid.ink3),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      budgetNameOf(t, current),
                      key: const ValueKey('phone-budget-open-name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: onest(15, weight: 600),
                    ),
                  ),
                  Icon(Icons.expand_more_rounded, size: 22, color: Mid.ink2),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// The phone's budget picker (#675, piece 5; #788): each budget, the open
/// one ticked, and a trash icon beside each but the first, which holds
/// Savings. Pops the budget picked, or the one whose trash was tapped
/// with [delete] set, or null.
Future<({int? id, bool delete})?> _pickBudget(
  BuildContext context,
  List<BudgetInfo> budgets,
  int? open,
) {
  final t = context.t;
  return showModalBottomSheet<({int? id, bool delete})>(
    context: context,
    backgroundColor: Mid.panel,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                t.budgetsSwitcherLabel,
                style: onest(14, color: Mid.ink2),
              ),
            ),
            for (final (i, b) in budgets.indexed)
              ListTile(
                key: ValueKey('phone-budget-pick-$i'),
                title: Text(
                  budgetNameOf(t, b),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: onest(16, weight: 500),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (b.id == open) Icon(Icons.check, color: Mid.blue),
                    if (!b.isFirst)
                      IconButton(
                        key: ValueKey('phone-budget-trash-${b.id}'),
                        tooltip: t.budgetsDeleteButton(budgetNameOf(t, b)),
                        icon: const Icon(Icons.delete_outline_rounded),
                        color: Mid.ink3,
                        onPressed: () =>
                            Navigator.of(context).pop((id: b.id, delete: true)),
                      ),
                  ],
                ),
                onTap: () =>
                    Navigator.of(context).pop((id: b.id, delete: false)),
              ),
          ],
        ),
      ),
    ),
  );
}
