import 'dart:async';
import 'dart:convert' show jsonDecode;
import 'dart:io'
    show Directory, File, FileSystemEntityType, FileSystemException;
import 'dart:math' show max, min;
import 'dart:ui' show AppExitResponse;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/rendering.dart' show BoxHitTestResult;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../data/account_edit.dart';
import '../data/backup.dart';
import '../data/cloud_folder.dart';
import '../data/database.dart';
import '../data/demo_seed.dart';
import '../data/encryption.dart';
import '../data/folder_io.dart';
import '../data/import_figures.dart';
import '../data/keys.dart';
import '../data/payee_acts.dart';
import '../data/phone_inbox.dart';
import '../data/program_changes.dart';
import '../data/program_inbox.dart';
import '../data/problem_log.dart';
import '../data/report_problem.dart';
import '../data/setup_finish.dart';
import '../domain/row_ready.dart' as shared;
import '../domain/budget.dart';
import '../domain/account_move.dart';
import '../domain/budget_amounts.dart';
import '../domain/combine.dart' show Ask, AskKind, AskSide, Pick;
import '../domain/forecast.dart';
import '../domain/forecast_bars.dart';
import '../domain/income_ask.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import '../domain/pay.dart';
import '../domain/payee_offers.dart';
import '../domain/payee_rules.dart';
import '../domain/phone.dart'
    show
        PhoneInbox,
        computerMachinePrefix,
        computerNamePrefix,
        phoneNamePrefix,
        showSourceKey;
import '../domain/goals.dart';
import '../domain/readiness.dart';
import '../domain/setup.dart';
import '../domain/spending.dart';
import '../domain/sync.dart' show MadeHow, SyncKeys, sharedRowId;
import '../import/mapping.dart';
import '../import/sheet.dart';
import 'account_words.dart';
import 'amount_input.dart';
import 'balance_header.dart';
import 'category_types.dart';
import 'emoji_chooser.dart';
import 'entry_row.dart';
import 'reconcile.dart';
import 'count_panel.dart';
import 'delete_budget_window.dart';
import 'recovery_key_screen.dart';
import 'register.dart';
import 'appearance.dart';
import 'schemes.dart';
import 'spending_donut.dart';
import 'payee_words.dart';
import 'spending_words.dart';
import 'combined_label.dart';
import 'restore_words.dart';
import 'date_format.dart';
import 'language.dart';
import 'headed_section.dart';
import 'import_words.dart';
import 'brand.dart';
import 'savings_steps.dart';
import 'savings_words.dart';
import 'budget_figures.dart';
import 'budget_sum_words.dart';
import 'copy_details.dart';
import 'data_words.dart';
import 'forecast_words.dart';
import 'plan_form.dart';
import 'projected_balance.dart';
import 'theme.dart';

part 'accounts.dart';
part 'budget.dart';
part 'budgets.dart';
part 'how_often.dart';
part 'import_dialog.dart';
part 'pay_setup.dart';
part 'program_changes_in.dart';
part 'payees.dart';
part 'register_settings.dart';
part 'rows_dialog.dart';
part 'savings.dart';
part 'savings_goals.dart';
part 'savings_payoff.dart';
part 'setup.dart';
part 'spending.dart';
part 'take_back.dart';
part 'walk_band.dart';

bool get _isMac =>
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.iOS;

/// Top-level sections. Savings holds the steps to getting financially
/// prepared (rule 25). Settings opens from the gear
/// under Net worth, not from a section header.
enum AppSection { ledger, budget, savings, payees, spending, settings }

class LedgerScreen extends StatefulWidget {
  const LedgerScreen({
    super.key,
    required this.db,
    this.clock = DateTime.now,
    this.backups,
    this.encrypted = false,
    this.recoveryKeySaved = false,
    this.checkRecoveryKey,
    this.onRecoveryKeyChecked,
    this.startupNotice,
    this.offerRestore = false,
    this.startFrom,
    this.startPath,
    this.demo = false,
    this.folderAccess = const FolderAccess(),
    this.problems,
    this.programsFolder,
  });

  final AppDatabase db;

  /// Fills an empty ledger with the made-up demo data. The app never does:
  /// a new ledger opens on setup (ADR 0004). Most tests do.
  final bool demo;

  /// The app's backups, whose daily copy runs from main. Tests may leave it
  /// out; one is made for "Back up to…" and "Restore from…".
  final Backups? backups;
  final DateTime Function() clock;

  /// The ledger is encrypted (ADR 0001): Settings says so, and whether the
  /// recovery key was saved when it was shown. False in tests.
  final bool encrypted;

  /// The recovery key was saved, copied, typed or checked (kept beside the
  /// data key, not in the ledger).
  final bool recoveryKeySaved;

  /// Whether a typed key is this ledger's, for "Check my recovery key…".
  final Future<bool> Function(RecoveryKey key)? checkRecoveryKey;
  final VoidCallback? onRecoveryKeyChecked;

  /// Said once, as a toast, when the ledger opens: what encrypting its old
  /// copies did.
  final String? startupNotice;

  /// A key was just typed on a computer with no ledger: offer to open a
  /// backup before anything else.
  final bool offerRestore;

  /// With [offerRestore]: where the person said their ledger is, before
  /// the key was typed. Null asks.
  final StartFrom? startFrom;

  /// With [startFrom]: the folder or the backup file already picked on the
  /// first screen, and found to open with this ledger's key.
  final String? startPath;

  /// How a picked folder is remembered between launches; faked in tests.
  final FolderAccess folderAccess;

  /// Recent problems (#294): every failure with Details goes in it, and
  /// Settings shows it; null keeps none (tests).
  final ProblemLog? problems;

  /// Where programs put their changes (#801); null: the Programs folder
  /// beside the ledger. Set in tests, whose ledger has no file.
  final Directory? programsFolder;

  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen>
    with TickerProviderStateMixin {
  late final Stream<LedgerData> _ledger;
  var _section = AppSection.ledger;

  /// The Projected Balance bar whose sum is in place of the transactions
  /// (#405), by its account and its days; null while the list shows.
  ({int account, DateTime from, DateTime to})? _bar;

  /// The Budget page, for a key that reaches the screen while it has a
  /// category open in Edit.
  final _budgetKey = GlobalKey<_BudgetPageState>();
  final _budgetEdit = _EditKeep();

  /// The Savings field open and what's typed in it, kept across pages.
  final _savingsKeep = _SavingsKeep();

  /// The Payees page's open Edit, kept across pages.
  final _payeeKeep = _PayeeKeep();
  final _spendingKeep = _SpendingKeep();
  final _payeesKey = GlobalKey<_PayeesPageState>();
  final _setupKey = GlobalKey<_SetupPageState>();
  int? _accountId;

  /// The clicked row; its actions show in a bar under it.
  int? _selected;

  /// The rows the register drew last: keys act on the selected row only
  /// while it's one of them (a tab or a search can hide it).
  final _shown = <int>{};

  /// On the selected row, so it can be scrolled into view.
  final _selectedKey = GlobalKey();

  /// The row the "Already in this account" line led to, while its bill is
  /// still open.
  int? _pointed;
  final _pointedKey = GlobalKey();

  /// The row the person just added, edited or confirmed: it lands lit in
  /// gold and fades within about a second, so they see where it went and
  /// that it's in (owner, 2026-11-19, #546). Only what this person did:
  /// rows another computer or the phone sent in never light.
  int? _lit;
  final _litKey = GlobalKey();

  /// Where the lit row is among the register's children, and how many
  /// there are, as last built; and the register's list, to move to it.
  final _litPlace = <int>[];
  final _registerScroll = ScrollController();
  late final _litFade =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 900),
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) {
          setState(() => _lit = null);
        }
      });

  /// Gold for a moment, then fading quickly: under a second in all (owner,
  /// 2026-11-24: "one second or less").
  late final Animation<double> _litGlow = ReverseAnimation(
    CurvedAnimation(
      parent: _litFade,
      curve: const Interval(0.15, 1, curve: Curves.easeOutCubic),
    ),
  );
  var _filter = RegisterFilter.all;
  final _hoveredStatus = ValueNotifier<Cleared?>(null);
  final _search = TextEditingController();
  final _searchFocus = FocusNode(debugLabel: 'search');

  /// Holds keyboard focus for the register, so row shortcuts reach [_onKey].
  final _registerFocus = FocusNode(debugLabel: 'register');

  /// The page under the popup, which a mouse wheel over the popup scrolls.
  final _pageKey = GlobalKey();
  late final EntryRowController _entry;

  /// The new-transaction row is open. It opens from Add or ⌘N.
  bool _adding = false;

  /// The new-account form is showing instead of an account.
  bool _newAccount = false;

  /// Empty accounts started at ₮0 this session: they show the register, not
  /// the balance question.
  final _startedEmpty = <int>{};

  /// Just added, and maybe not in the latest snapshot yet: stays chosen until
  /// it arrives. Any other account missing from a snapshot (a restore) gives
  /// way to the first open one.
  int? _pendingAccountId;

  /// All accounts is open in the ledger, instead of one account.
  bool _all = false;

  /// All accounts, narrowed to the rows filed under this category.
  int? _categoryFilter;

  /// All accounts, narrowed to a budget period (month or pay period): a
  /// category's Spent opened from Budget shows the period it was in.
  BudgetSpan? _periodFilter;

  /// All accounts, narrowed to these rows: a payee's rows in another
  /// category, opened from its card on the Payees page (#135).
  ({String label, Set<int> ids})? _rowsFilter;

  /// Bumped by Rename in the sidebar's right-click menu: the account opens
  /// with its name ready to edit in the header.
  var _renameRequest = 0;
  ({
    String message,
    String? detail,
    VoidCallback? undo,
    ({String label, VoidCallback onTap})? more,
    ({String label, VoidCallback onTap})? also,
    bool failed,
    String? why,
  })?
  _toast;

  /// The failure popup's Details are showing: it stays until closed.
  var _whyOpen = false;

  /// What went wrong saving the entry row, for the popup's Details: the row
  /// reports only its message.
  Object? _entryError;

  /// Everything undoable done this session, oldest first. ⌘Z / Ctrl+Z undoes
  /// the newest; a toast's Undo works only while its action is the newest.
  final _history = <_Undoable>[];

  /// Undone actions, newest last. ⌘⇧Z (Ctrl+Y on Windows) redoes them; any
  /// new action clears it.
  final _redo = <_Undoable>[];

  /// A reconcile in progress, if any.
  ReconcileSession? _reconcile;

  /// A count of a cash account in progress (#119).
  CountSession? _count;

  /// Lock was pressed and the write hasn't returned; a second click waits.
  bool _locking = false;

  /// A restore (or its undo or redo) is replacing everything. Input is
  /// blocked: anything saved meanwhile would land in neither copy.
  bool _restoring = false;

  /// The transaction open in the inline editor, if any.
  RegisterEditing? _editing;

  /// Last row click, to recognise a double-click without delaying single ones.
  ({int id, DateTime at})? _lastTap;
  Timer? _toastTimer;

  /// The popup's own time is up; it leaves once the pointer is off it.
  bool _toastDue = false;

  /// Where the pointer last moved or clicked on the popup; null once off it.
  Offset? _toastPointer;

  /// The little longer the popup stays once the pointer leaves it.
  Timer? _toastGrace;
  final _toastKey = GlobalKey();
  String? _entryProblemShown;

  /// Rows of the current account, by transaction id, from the latest build.
  Map<int, RegisterRow> _rows = const {};

  AppDatabase get db => widget.db;
  late final Backups _backups = widget.backups ?? Backups(db);

  /// The ledger kept in a folder the user picked (ADR 0005).
  late final CloudFolder _cloud = CloudFolder(
    _backups,
    access: widget.folderAccess,
  );
  bool _ledgerSeen = false;
  AppLifecycleListener? _exit;

  /// Looks in the folder while the ledger is stored in one: at the ledger
  /// there, which another computer may have written, and for what the
  /// phones have written.
  Timer? _phones;

  /// Changes from programs (#801): the look every few seconds while
  /// Settings has it on, and one file at a time.
  Timer? _programsLook;
  bool _takingPrograms = false;

  /// Whether the folder was looked at for a request the app was taking in
  /// when it closed (#801).
  bool _programLeftoversSeen = false;
  bool _takingPhones = false;

  /// The phones' files as last read.
  final _phoneFiles = FolderFiles<PhoneInbox>();
  bool _lookingInFolder = false;

  /// The folder's ledger the question was last asked about, by its digest:
  /// asked once by itself, and after that from Settings.
  String? _askedAbout;

  /// A folder's ledger that couldn't be taken in, by its digest: not tried
  /// again until the file changes.
  String? _folderRefused;

  void _watchPhones() {
    if (_cloud.value.path == null) {
      _phones?.cancel();
      _phones = null;
    } else if (_phones == null) {
      _phones = Timer.periodic(
        const Duration(seconds: 15),
        (_) => _lookInFolder(),
      );
      unawaited(_lookInFolder());
    }
  }

  /// One look in the folder (ADR 0005, "Never write blind"): the ledger
  /// there first, written over only if it holds nothing this computer
  /// lacks, then the phones' entries.
  Future<void> _lookInFolder() async {
    if (_cloud.value.path == null || _lookingInFolder) return;
    _lookingInFolder = true;
    try {
      await _cloud.check(widget.clock());
      if (!mounted) return;
      await _folderNews();
      // Not while the folder's ledger is waiting to be taken in or chosen:
      // an entry taken in now would be a change here, and gone again if the
      // folder's ledger is the one kept.
      if (mounted && _cloud.value.standing == FolderStanding.ok) {
        await _takePhones();
      }
    } catch (e) {
      debugPrint('Looking in the folder failed: $e');
    } finally {
      _lookingInFolder = false;
    }
  }

  /// Something is open that a whole new ledger mustn't land in the middle
  /// of: the next look brings it.
  bool get _busyForFolder =>
      !mounted ||
      _restoring ||
      _reconcile != null ||
      _toast != null ||
      (_editing?.controller.isDirty() ?? false) ||
      (_adding && _entry.isDirty()) ||
      !(ModalRoute.of(context)?.isCurrent ?? true);

  /// Acts on what the last look found: a newer ledger is taken in, and one
  /// changed apart from this computer's is asked about, once.
  Future<void> _folderNews({bool justMoved = false}) async {
    switch (_cloud.value.standing) {
      case FolderStanding.newer:
        await _openFolderLedger();
      case FolderStanding.combine:
        await _bringInFolderChanges();
        // Found not to combine after all: asked about like any other.
        if (mounted && _cloud.value.standing == FolderStanding.apart) {
          await _folderNews(justMoved: justMoved);
        }
      case FolderStanding.rows:
        final digest = _cloud.theirs?.look.digest;
        if (digest == null || digest == _askedAbout || _busyForFolder) return;
        await _chooseRows();
      case FolderStanding.apart:
        final digest = _cloud.theirs?.look.digest;
        if (digest == null || digest == _askedAbout || _busyForFolder) return;
        await _chooseLedger(justMoved: justMoved);
      default:
    }
  }

  /// Takes in the ledger another computer saved to the folder, which has
  /// everything this one has and more. What was here is saved first, in
  /// Backups.
  Future<void> _openFolderLedger({bool atLaunch = false}) async {
    if (!atLaunch && _busyForFolder) return;
    final now = widget.clock();
    // Worked out afresh, trusting nothing remembered: this replaces
    // everything here.
    if (await _cloud.check(now, fresh: true) != FolderStanding.newer) return;
    final theirs = _cloud.theirs;
    if (theirs == null || theirs.look.digest == _folderRefused || !mounted) {
      return;
    }
    // What this computer held when it was found to have nothing the
    // folder's lacks: the take goes ahead only if it still holds that.
    final unchanged = _cloud.mineDigest;
    if (unchanged == null) return;
    final RestoreCandidate candidate;
    try {
      candidate = await _backups.inspect(theirs.copy.path, now);
    } catch (e) {
      debugPrint('The folder’s ledger couldn’t be opened: $e');
      _folderRefused = theirs.look.digest;
      _couldntOpenFolderLedger();
      return;
    }
    // The folder's file was read again meanwhile, or something was opened
    // here: not this one, not now. The next look brings it.
    if (!identical(_cloud.theirs, theirs) || (!atLaunch && _busyForFolder)) {
      await _backups.discard(candidate);
      return;
    }
    await _takeFolderLedger(candidate, theirs, onlyIfDigest: unchanged);
  }

  void _couldntOpenFolderLedger() {
    final path = _cloud.value.path;
    if (!mounted || path == null) return;
    _showFailure(context.t.ledgerFolderCouldntOpen(_folderName(path)));
  }

  /// Replaces what's here with [candidate], the folder's ledger, as it is.
  Future<void> _takeFolderLedger(
    RestoreCandidate candidate,
    FolderTheirs theirs, {
    String? onlyIfDigest,
  }) async {
    final path = _cloud.value.path;
    if (!mounted || path == null) {
      await _backups.discard(candidate);
      return;
    }
    _cancelEdit();
    _endReconcile();
    setState(() {
      _selected = null;
      _adding = false;
    });
    try {
      await _whileRestoring(
        () => _backups.restore(
          candidate,
          widget.clock(),
          fromFolder: true,
          onlyIfDigest: onlyIfDigest,
        ),
      );
    } on ChangedSinceException {
      // Something was changed here while the folder's was being read: it
      // stays, and the next look finds the two changed apart.
      return;
    } catch (e) {
      debugPrint('Taking in the folder’s ledger failed: $e');
      _folderRefused = theirs.look.digest;
      _couldntOpenFolderLedger();
      return;
    }
    // Its paydays and bills are scheduled after it is in, never before: a
    // row this computer scheduled first would be a change made here.
    try {
      await db.ensurePaydays(today);
      await db.ensurePlanBills(today);
    } catch (e) {
      debugPrint('Scheduling after the folder’s ledger failed: $e');
    }
    final fixed = await _correctHadBefore();
    // Earlier actions point at rows the folder's ledger replaced.
    _history.clear();
    _redo.clear();
    await _cloud.check(widget.clock(), fresh: true);
    if (!mounted) return;
    final t = context.t;
    final label = switch (theirs.look.savedByName) {
      final name? => t.ledgerFolderOpenedFrom(name),
      null => t.ledgerFolderOpened,
    };
    final detail = t.ledgerFolderCopied(
      _folderName(path),
      _sayWhen(t, theirs.look.savedAt ?? theirs.modified, widget.clock()),
    );
    // No Undo (owner, 2026-10-10: "Only undo what the user in front of
    // the computer did or decided. Nothing else"): this was the other
    // computer's doing. What was here is in Backups, for Restore from….
    _showToast(label, detail: fixed == null ? detail : '$detail\n$fixed');
  }

  /// This computer and another both changed the ledger, in ways that can
  /// both stand (ADR 0005, "Combine"): what the other changed is brought in
  /// here, and the two together are written to the folder. This computer's
  /// ledger as it was is saved first, in Backups. The popup says what came,
  /// and what the person would want to look at: a row that looks the same
  /// as one already here, more assigned than came in, and what both
  /// changed two ways that was settled over this computer's version (ADR
  /// 0004, "Two computers, step 4"), a whole sentence for one and a count
  /// for more, with Show; that popup stays until it is closed.
  Future<void> _bringInFolderChanges({Map<String, Pick>? picks}) async {
    final path = _cloud.value.path;
    if (path == null || _busyForFolder) return;
    _cancelEdit();
    setState(() {
      _selected = null;
      _adding = false;
    });
    // How far below zero each currency's result is, and what made it
    // (#461: than came in; #470).
    Map<Currency, ShortBy> over(LedgerData? data) {
      if (data == null) return const {};
      final p = budgetPeriod(today, data.periodSchedule);
      final budget = Budget.of(data, start: p.start, end: p.end, today: today);
      // Spending a paycheck's month still covers counts with Assigned, as
      // on the Budget page.
      final ahead = <Currency, int>{};
      for (final MapEntry(key: id, value: a) in spentAhead(
        data,
        budget,
        periodEnd: p.end,
        today: today,
      ).entries) {
        final c = data.accounts[id]?.currency;
        if (c != null) ahead[c] = (ahead[c] ?? 0) + a;
      }
      return {
        for (final pool in budget.pools)
          if (pool.notAssigned < 0)
            pool.currency: pool.shortBy(
              ahead: (ahead[pool.currency] ?? 0).clamp(0, pool.overspent),
            ),
      };
    }

    final overBefore = over(_data);
    final CombinedIn? done;
    try {
      done = await _whileRestoring(
        () => _cloud.bringIn(widget.clock(), picks: picks),
      );
    } catch (e) {
      debugPrint('Bringing in the folder’s changes failed: $e');
      return;
    }
    if (done == null) return;
    // What the two plans and pays ask for now, as after a ledger is taken
    // in.
    try {
      await db.ensurePaydays(today);
      await db.ensurePlanBills(today);
    } catch (e) {
      debugPrint('Scheduling after the folder’s changes failed: $e');
    }
    final fixed = await _correctHadBefore();
    if (!done.quiet) {
      // Earlier actions may point at rows the other computer changed.
      _history.clear();
      _redo.clear();
    }
    // The two together go to the folder.
    await _cloud.check(widget.clock(), fresh: true);
    // What the two had made alike, settled, and nothing else: nothing to
    // say.
    if (done.quiet) {
      _sayAfterFrame(fixed);
      return;
    }
    Map<Currency, ShortBy> overNow = const {};
    try {
      // The open budget's, as before (#675).
      overNow = over((await db.loadLedger())..viewing = (id: _openBudget));
    } catch (e) {
      debugPrint('The budget after the folder’s changes couldn’t be read: $e');
    }
    if (!mounted) return;
    final t = context.t;
    final n = done.transactions;
    final from = done.from.savedByName;
    final said = actLabel(t, done.act, from: from);
    final label =
        said ??
        combinedLabel(
          t,
          transactions: n,
          others: done.others,
          payee: done.payee,
          from: from,
        );
    // Below zero, where it wasn't or was less before, said by what made
    // it, as the Budget page names it (#470).
    final short = overNow.entries
        .where((e) => e.value.total > (overBefore[e.key]?.total ?? 0))
        .firstOrNull;
    final extra = [
      ?fixed,
      // An erase or a restore that came: this computer's ledger from before
      // it is in Backups, under a name of its own (#451).
      if (said != null && done.act?.undone == false) t.ledgerOthersBeforeKept,
      ?cameBackLine(t, done.cameBack, from: from),
      ?stayedLine(t, done.stayed),
      if (done.alike.isNotEmpty) t.ledgerCombinedAlike(done.alike.length),
      if (short != null)
        switch ((
          short.value,
          formatShort(short.value.total, currency: short.key),
        )) {
          (ShortBy(causes: 1, assigned: > 0), final a) =>
            t.ledgerCombinedOverAssigned(a),
          (ShortBy(causes: 1, spent: > 0), final a) =>
            t.ledgerCombinedOverSpent(a),
          (ShortBy(causes: 1, loose: > 0), final a) =>
            t.ledgerCombinedOverLoose(a),
          // Both kinds of spending and nothing else: Over budget on the
          // page, so over here too (code review).
          (ShortBy(carried: 0, assigned: 0, adjusted: 0), final a) =>
            t.ledgerCombinedOverSpent(a),
          (_, final a) => t.ledgerCombinedOverMixed(a),
        },
    ];
    // No Undo (owner, 2026-10-10: "Only undo what the user in front of the
    // computer did or decided. Nothing else"). ⌘Z undoes what is done here
    // from now on; this computer's ledger as it was is in Backups.
    _showToast(
      label,
      detail: extra.isEmpty
          ? t.ledgerFolderCopied(
              _folderName(path),
              _sayWhen(t, done.from.savedAt ?? done.modified, widget.clock()),
            )
          : extra.join('\n'),
      more: done.alike.isEmpty
          ? null
          : (
              label: t.ledgerShowMoved,
              onTap: () => _showIn(
                done!.alike.first.account,
                done.alike.first.transaction,
              ),
            ),
    );
  }

  /// What a build before this kept the popup that said something was
  /// replaced in (ADR 0005 step 4, no longer reached since 2026-10-20): a
  /// plain file beside the ledger (nothing of the ledger stays on the disk
  /// unencrypted), and later this computer's own setting in the ledger.
  void _dropOldTold() {
    // Read or not yet, it goes; where there is none, nothing changes.
    unawaited(
      db
          .setPreference(SyncKeys.told, null)
          .catchError(
            (Object e) => debugPrint('The old popup couldn’t be cleared: $e'),
          ),
    );
    final dir = _cloud.ledgerDir;
    if (dir == null) return;
    for (final name in const ['settled-told', 'settled-told.tmp']) {
      try {
        final f = File('$dir/$name');
        if (f.existsSync()) f.deleteSync();
      } catch (e) {
        debugPrint('An old popup file couldn’t be removed: $e');
      }
    }
  }

  /// Something changed two ways on two computers or more: asked, as step 3
  /// did (owner, 2026-10-20, ADR 0004 "Two computers: asked before, after
  /// all"). Nothing is written until then.
  Future<void> _chooseRows() async {
    final theirs = _cloud.theirs;
    final asks = _cloud.asks;
    if (theirs == null || asks.isEmpty || _restoring) return;
    _askedAbout = theirs.look.digest;
    final picks = await showDialog<Map<String, Pick>>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      builder: (_) => _RowsDialog(asks: asks, computer: null),
    );
    if (picks == null || !mounted) return;
    await _bringInFolderChanges(picks: picks);
  }

  /// Both this computer's ledger and the folder's were changed: shows what
  /// each holds and lets the person choose. Nothing is written until then.
  Future<void> _chooseLedger({bool justMoved = false}) async {
    if (_cloud.value.standing == FolderStanding.rows) return _chooseRows();
    final theirs = _cloud.theirs;
    final path = _cloud.value.path;
    if (theirs == null || path == null || _restoring) return;
    _askedAbout = theirs.look.digest;
    final now = widget.clock();
    final t = context.t;
    final RestoreCandidate candidate;
    try {
      candidate = await _backups.inspect(theirs.copy.path, now);
    } catch (e) {
      debugPrint('The folder’s ledger couldn’t be read: $e');
      _couldntOpenFolderLedger();
      return;
    }
    if (!mounted) {
      await _backups.discard(candidate);
      return;
    }
    final data = _data;
    final choice = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      builder: (_) => _TwoLedgersDialog(
        title: justMoved ? t.ledgerTwoTitleFolder : t.ledgerTwoTitle,
        folder: _folderName(path),
        theirs: candidate,
        savedBy: theirs.look.savedByName,
        savedWhen: _sayWhen(t, theirs.look.savedAt ?? theirs.modified, now),
        transactionsHere: data?.txns.length ?? 0,
        accountsHere: data?.balanceSheetAccounts.length ?? 0,
      ),
    );
    if (choice == null || !mounted) {
      await _backups.discard(candidate);
      return;
    }
    if (choice) {
      await _takeFolderLedger(candidate, theirs);
      return;
    }
    await _backups.discard(candidate);
    late KeptMine kept;
    try {
      kept = await _cloud.keepMine(widget.clock());
    } catch (e) {
      debugPrint('Writing this computer’s ledger to the folder failed: $e');
      _showFailure(t.ledgerFolderCouldnt, error: e);
      return;
    }
    if (!mounted) return;
    if (!kept.undoable) {
      // On change files the choice went out to the other computer the
      // moment it was made: nothing to take back.
      _showToast(t.ledgerFolderKeptMine(_folderName(path)));
      return;
    }
    _did(
      t.ledgerFolderKeptMine(_folderName(path)),
      undo: () => _cloud.undoKeepMine(kept, widget.clock()),
      redo: () async => kept = await _cloud.keepMine(widget.clock()),
    );
  }

  /// The Budget page with [id]'s Edit open under its row.
  void _editCategory(int id) {
    setState(() => _section = AppSection.budget);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _budgetKey.currentState?.openEdit(id),
    );
  }

  /// A goal's date moved from Savings: its plan, and a late choice
  /// cleared so it can't come back on its own when the new date passes;
  /// one undo.
  Future<void> _moveGoal(AccountInfo c, CategoryPlan plan, String label) async {
    final mark = _history.length;
    await _setCategoryPlan(c, plan, label: label);
    if (_data?.prefs[ReadyKeys.goalLate(c.id)] != null) {
      await _setPref(ReadyKeys.goalLate(c.id), null, label);
    }
    _joinHistory(mark, label);
  }

  /// A goal added on Savings (#101): its category and plan, as Add in
  /// the New category window makes them. True when it was made.
  /// A name another category has opens that one's Edit on Budget, where
  /// it can be made a goal.
  Future<bool> _addGoal(_CategoryEdit e) async {
    final data = _data;
    if (data == null) return false;
    final existing = _categoryNamed(data, e.name);
    if (existing != null && !existing.archived && !existing.isIncome) {
      _editCategory(existing.id);
      return true;
    }
    return await _addCategory(e) == _Added.made;
  }

  /// Adds the phones' entries to the ledger as uncleared rows (ADR 0005):
  /// straight in, with one undo for the lot.
  Future<void> _takePhones() async {
    final path = _cloud.value.path;
    if (path == null || _takingPhones || _takingPrograms) return;
    // Not into the middle of a restore, a reconcile or setup: the next
    // look brings them.
    if (_restoring || _reconcile != null) return;
    if (_data case final d? when inSetup(d)) return;
    // Nor over a popup still on screen, whose Undo would be lost.
    if (_toast != null) return;
    // Nor while the folder's ledger isn't this computer's.
    if (_cloud.value.standing != FolderStanding.ok) return;
    _takingPhones = true;
    try {
      final inboxes = await readPhoneInboxes(
        Directory(path),
        _backups.dataKey,
        scratch: Directory('${Directory.systemTemp.path}/betterbudget-phones'),
        seen: _phoneFiles,
      );
      if (inboxes.isEmpty) return;
      final take = await db.takePhoneEntries(inboxes, today: today);
      if (take == null || !mounted) return;
      // The phone's rows in a bill's category pay it (owner, 2026-10-21);
      // they go and come back with the rows.
      final settled = take.transactionIds.isEmpty
          ? (
              ties: const <_Tie>[],
              unsure: const <BillPayment>[],
              paid: const <int>{},
            )
          : await _settleIncoming(take.transactionIds.toSet());
      // The bills that came and the plans left out are said by the
      // ledger's names and currencies: wait for it to have the categories.
      final named = {
        ...take.plans.keys,
        for (final l in take.leftOut) l.categoryId,
        for (final c in take.counts) c.categoryId,
      };
      while (mounted && named.any((id) => _data?.accounts[id] == null)) {
        try {
          await (_nextData ??= Completer<void>()).future.timeout(
            const Duration(seconds: 2),
          );
        } on TimeoutException {
          break;
        }
      }
      if (!mounted) return;
      final t = context.t;
      // The categories it made, and one it had already that took the
      // phone's bill.
      final categories = {...take.categoryIds, ...take.plans.keys}.toList();
      final notes = [
        for (final c in take.counts) phoneCountNote(t, c, _data),
        if (_data != null)
          ...phonePlanNotes(t, take, _data!, today, paid: settled.paid),
      ];
      // Nothing came in but what a phone's plan couldn't be: that alone
      // is said.
      final onlyNotes =
          take.transactionIds.isEmpty &&
          categories.isEmpty &&
          take.unarchivedIds.isEmpty &&
          notes.isNotEmpty;
      // A count's rows (its difference, and an opening balance it made)
      // aren't entries typed: a count alone is said in its own words.
      final entriesIn =
          take.transactionIds.length -
          take.counts.length -
          take.counts.where((c) => c.opening).length;
      final countsFirst = entriesIn == 0 && take.counts.isNotEmpty;
      final label = onlyNotes || countsFirst
          ? notes.first
          : take.transactionIds.isEmpty
          ? t.ledgerCategoryFromPhone(categories.length)
          : t.ledgerFromPhone(entriesIn);
      final under = onlyNotes || countsFirst ? notes.skip(1).toList() : notes;
      // One category to see to: its Edit is where that's done.
      final toEdit = {
        // Not categorized made for a count's difference has nothing to edit.
        for (final c in categories)
          if (!take.counts.any((k) => k.categoryId == c)) c,
        for (final l in take.leftOut) l.categoryId,
      };
      // Not in ⌘Z's history (owner, 2026-10-08): ⌘Z pressed for something
      // just typed would take out rows the phone has already let go of.
      // Only this popup's Undo does, and ⌘⇧Z brings them back.
      final action = _Undoable(
        label,
        () async {
          for (final tie in settled.ties.reversed) {
            await tie.undo();
          }
          await db.undoPhoneTake(take);
        },
        () async {
          await db.redoPhoneTake(take);
          for (final tie in settled.ties) {
            await tie.redo();
          }
        },
      );
      _showToast(
        [
          label,
          if (settled.ties.isNotEmpty)
            t.ledgerBillsPaidCount(settled.ties.length),
          if (settled.unsure.isNotEmpty)
            t.ledgerBillsToCheck(settled.unsure.length),
        ].join(' · '),
        // A row that may pay a bill but isn't near it: the window asks
        // (ADR 0004, "A bill paid another way"). Else one new category,
        // with nothing assigned yet: its Edit is where that is done.
        more: settled.unsure.isNotEmpty
            ? (
                label: t.ledgerShowMoved,
                onTap: () => _askBill(settled.unsure.first),
              )
            : toEdit.length == 1
            ? (
                label: t.ledgerEditCategory(
                  _data?.accounts[toEdit.single]?.name ??
                      take.categoryNames.firstOrNull ??
                      '',
                ),
                onTap: () => _editCategory(toEdit.single),
              )
            : null,
        // Each bill that came, a line each; past two, how many more.
        detail: switch (under) {
          [] => null,
          [final one] => one,
          [final one, final two] => '$one\n$two',
          [final one, ...final rest] =>
            '$one\n${t.ledgerPhoneNotesMore(rest.length)}',
        },
        undo: onlyNotes
            ? null
            : () async {
                try {
                  await action.undo();
                } catch (e) {
                  if (mounted) {
                    _showFailure(
                      context.t.ledgerCouldntUndo(label),
                      error: _undoError(e),
                      kept: context.t.problemCouldntUndo,
                    );
                  }
                  return;
                }
                _redo.add(action);
                if (mounted) _showToast(context.t.ledgerUndone(label));
              },
      );
    } catch (e) {
      debugPrint('Taking in the phones’ entries failed: $e');
    } finally {
      _takingPhones = false;
    }
  }

  /// The latest ledger, for comparing a backup with what's here now.
  LedgerData? _data;

  /// Completes once the next snapshot of the ledger is in [_data].
  Completer<void>? _nextData;

  /// The ledger as the database gave it, and the word Income was named
  /// with: [_data] is made again only when one of them changes.
  LedgerData? _loaded;
  String? _incomeWord;
  DateTime get today => dateOnly(widget.clock());

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_keepKeys);
    // Each pay schedule's next payday is scheduled before the first look,
    // and after the folder has been looked at (ADR 0005): a row this
    // computer scheduled before taking in a newer ledger would be a change
    // made here, and the two would look changed apart.
    // The system's name for this computer, asked once and early: it names
    // the computer in Settings later ([_nameThisComputer]).
    final named = _cloud.access.computerName();
    _ledger =
        Stream.fromFuture(
          (widget.demo ? seedDemoIfEmpty(db, today) : Future<void>.value())
              .then((_) => named)
              .then((_) => _firstLookInFolder())
              .then((_) => _nameThisComputer())
              .then((_) => db.ensurePaydays(today))
              .then((_) => db.ensurePlanBills(today))
              // Never in the way of opening: what fails is left as it was.
              .then((_) => _splitOldMonths().catchError((Object _) {}))
              .then((_) => _correctHadBefore())
              .then(_sayAfterFrame),
        ).asyncExpand((_) => db.watchLedger()).map((data) {
          _ensureSafetyNet(data);
          _keepReached(data);
          // The first look isn't a change; [CloudFolder.load] copies at launch.
          if (_ledgerSeen) _cloud.ledgerChanged(widget.clock);
          _ledgerSeen = true;
          return data;
        });
    // A change made in the last few seconds is written before the app goes.
    _exit = AppLifecycleListener(
      // Back at the front: another computer or a phone may have written
      // since.
      onResume: _lookInFolder,
      onExitRequested: () async {
        await _cloud.flush().timeout(
          const Duration(seconds: 5),
          onTimeout: () {},
        );
        return AppExitResponse.exit;
      },
    );
    _entry =
        EntryRowController(
            onSubmit: _post,
            suggestCategory: (payee, memo) => db.suggestedCategory(
              payee,
              _entryAccountId ?? _accountId!,
              memo: memo,
            ),
          )
          ..onProblem = _entryProblem
          ..newCategory = _newCategoryForRow
          ..incomeChoices = _entryIncome
          ..clock = widget.clock
          ..payNamed = _payNamed
          ..remembered = (payee, category, pay) => _rememberedSo(
            _entryAccountId ?? _accountId,
            payee,
            category,
            pay,
          );
    _keySaved = widget.recoveryKeySaved;
    PackageInfo.fromPlatform().then(
      (p) {
        if (mounted) setState(() => _version = (p.version, p.buildNumber));
      },
      // No bundle to read (widget tests): Settings leaves the line out.
      onError: (_) {},
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.startupNotice case final n?) _showToast(n);
      if (widget.offerRestore) _offerRestore();
    });
  }

  /// The folder is looked at before anything is scheduled or shown: a
  /// newer ledger there is taken in first. A folder that doesn't answer
  /// doesn't hold the app up for long.
  Future<void> _firstLookInFolder() async {
    // Left before it began: nothing to look for, and no timer to leave.
    if (!mounted) return;
    try {
      // Not waited for past 20 seconds (a folder that won't answer); the
      // timer is ours to cancel, so a screen left early leaves none.
      final gaveUp = Completer<void>();
      _lookTimer = Timer(const Duration(seconds: 20), () {
        if (!gaveUp.isCompleted) gaveUp.complete();
      });
      await Future.any([_cloud.load(widget.clock()), gaveUp.future]);
      // What a build before this kept the popup in goes.
      _dropOldTold();
      _lookTimer?.cancel();
      if (mounted && _cloud.value.standing == FolderStanding.newer) {
        await _openFolderLedger(atLaunch: true);
      } else if (mounted && _cloud.value.standing == FolderStanding.combine) {
        // The other computer's changes, before anything is scheduled here.
        await _bringInFolderChanges();
      }
    } catch (e) {
      debugPrint('The first look in the folder failed: $e');
    }
    if (mounted) _cloud.addListener(_watchPhones);
    if (mounted) _watchPhones();
  }

  late bool _keySaved;
  Timer? _lookTimer;

  /// The app's version and build number from its bundle, for Settings.
  (String, String)? _version;

  /// On a new computer whose person already uses BetterBudget, the ledger
  /// is brought from where it is: the folder it is stored in, or a backup.
  /// [LedgerScreen.startFrom] is what they answered before the key was
  /// typed, and goes straight to its dialog. Asked again until a ledger is
  /// here or the answer is to start empty: Cancel in the dialog comes back
  /// here, and setup has no other way to either.
  Future<void> _offerRestore() async {
    var from = widget.startFrom;
    var picked = widget.startPath;
    while (mounted) {
      final where = switch (from) {
        StartFrom.folder => _Where.folder,
        StartFrom.backup => _Where.backup,
        null => await _askWhereLedger(),
      };
      final path = from == null ? null : picked;
      from = null;
      picked = null;
      // Closed without an answer: asked at the next launch.
      if (where == null || !mounted) return;
      switch (where) {
        case _Where.empty:
          try {
            await db.setPreference(
              SetupKeys.backupOffer,
              SetupKeys.backupOfferNo,
            );
          } catch (e) {
            debugPrint('Keeping "Start empty" failed: $e');
          }
          return;
        case _Where.backup:
          if (await _restoreFrom(picked: path)) return;
        case _Where.folder:
          if (await _openLedgerInFolder(picked: path)) return;
      }
    }
  }

  Future<_Where?> _askWhereLedger() => showDialog<_Where>(
    context: context,
    builder: (context) {
      final t = context.t;
      return Dialog(
        backgroundColor: Mid.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Mid.rule),
        ),
        child: SizedBox(
          width: 480,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.startWhereTitle,
                  style: onest(17, weight: 600, letterSpacing: -0.2),
                ),
                const SizedBox(height: 14),
                WhereRow(
                  key: const ValueKey('offer-restore-open'),
                  title: t.startWhereBackup,
                  note: t.startWhereBackupNote,
                  onTap: () => Navigator.of(context).pop(_Where.backup),
                ),
                const SizedBox(height: 10),
                WhereRow(
                  key: const ValueKey('offer-restore-folder'),
                  title: t.startWhereFolder,
                  note: t.startWhereFolderNote,
                  onTap: () => Navigator.of(context).pop(_Where.folder),
                ),
                const SizedBox(height: 18),
                Align(
                  alignment: Alignment.centerRight,
                  child: BarButton(
                    key: const ValueKey('offer-restore-empty'),
                    label: t.ledgerStartEmpty,
                    onTap: () => Navigator.of(context).pop(_Where.empty),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  /// Opens the ledger stored in a folder the person points to (Google
  /// Drive, OneDrive, Box, Dropbox), and keeps this computer on it: one
  /// pick. Offered while the ledger here is still empty, so nothing is
  /// asked about what it replaces. Resolves to whether a ledger was opened.
  Future<bool> _openLedgerInFolder({String? picked}) async {
    if (_restoring) return false;
    final t = context.t;
    var pointed = picked;
    if (pointed == null) {
      try {
        pointed = await getDirectoryPath(
          confirmButtonText: t.ledgerUseThisFolder,
        );
      } catch (e) {
        debugPrint('Folder dialog failed: $e');
        _showFailure(t.ledgerCouldntOpenFileDialog, error: e);
        return false;
      }
    }
    if (pointed == null || !mounted) return false;
    // Not there: the wrong folder, or one the sync service is still
    // filling. Nothing is written into it. Nor is the app's own folder one
    // a ledger can be shared from.
    final folder = CloudFolder.folderWithLedger(pointed);
    if (folder == null ||
        await _cloud.folderOfLedger('$folder/${CloudFolder.fileName}') ==
            null) {
      _showFailure(t.ledgerFolderNoLedger(_folderName(pointed)));
      return false;
    }
    if (!mounted) return false;
    final name = _folderName(folder);
    final file = File('$folder/${CloudFolder.fileName}');
    final RestoreCandidate candidate;
    try {
      candidate = await _backups.inspect(file.path, widget.clock());
    } on RestoreNeedsKeyException {
      _showFailure(t.ledgerFolderWrongKey(name));
      return false;
    } on RestoreException catch (e) {
      _showFailure(restoreProblem(t, e.problem));
      return false;
    } catch (e) {
      debugPrint('The folder’s ledger couldn’t be read: $e');
      _showFailure(t.ledgerFolderCouldntOpen(name), error: e);
      return false;
    }
    if (!mounted) {
      await _backups.discard(candidate);
      return false;
    }
    final data = _data;
    return _finishRestore(
      candidate,
      folder,
      nothingHere:
          data == null ||
          (data.txns.isEmpty && data.balanceSheetAccounts.isEmpty),
    );
  }

  Future<void> _checkRecoveryKey() async {
    final check = widget.checkRecoveryKey;
    if (check == null) return;
    final ok = await showCheckRecoveryKeyDialog(context, check);
    if (ok && mounted) {
      setState(() => _keySaved = true);
      widget.onRecoveryKeyChecked?.call();
    }
  }

  /// Where the new-transaction row posts: the open account, or in All
  /// accounts the one picked in the row.
  int? get _entryAccountId => _all ? _entry.account?.id : _accountId;

  @override
  void dispose() {
    FocusManager.instance.removeListener(_keepKeys);
    _lookTimer?.cancel();
    _search.dispose();
    _searchFocus.dispose();
    _registerFocus.dispose();
    _budgetEdit.draft?.dispose();
    _savingsKeep.dispose();
    _payeeKeep.draft?.dispose();
    _hoveredStatus.dispose();
    _litFade.dispose();
    _registerScroll.dispose();
    _entry.payeeFocus.dispose();
    _toastTimer?.cancel();
    _toastGrace?.cancel();
    _reconcile?.dispose();
    _exit?.dispose();
    _phones?.cancel();
    _programsLook?.cancel();
    _cloud.dispose();
    super.dispose();
  }

  /// A category typed that didn't exist yet is made in the same write as
  /// the row. Money coming into it is a refund: income is the app's own
  /// Income (rule 30).
  Future<int?> _makeCategory(EntryDraft d) async {
    final name = d.newCategory;
    if (name == null) return null;
    // Income's word in the other language is still Income.
    if (isIncomeName(name)) return db.incomeCategory();
    // A new spending category is in the currency of the account the row
    // is in (rule 28).
    final data = _data;
    final account = d.account ?? data?.accounts[_accountId];
    // Paid from the account the row is in (#180).
    return db.createCategory(
      name,
      currency:
          account?.currency ??
          (data == null ? Currency.mnt : Budget.currencyOf(data)),
      paidFrom: account?.id,
      // In the budget the row's account is in (#675).
      budget: account == null ? _openBudget : account.budgetId,
    );
  }

  /// A split's lines as written: a line that picked "+ New category" has
  /// its category made here, in the row's currency, in the same write as
  /// the row. Returns the lines by id and the categories made, for undo.
  Future<({List<SplitPart>? parts, List<({int id, String name})> made})>
  _splitParts(EntryDraft d) async {
    final splits = d.splits;
    if (splits == null) {
      return (parts: null, made: const <({int id, String name})>[]);
    }
    final made = <({int id, String name})>[];
    final byName = <String, int>{};
    final parts = <SplitPart>[];
    for (final p in splits) {
      var id = p.category.id;
      if (id < 0) {
        final name = p.category.name.trim();
        id =
            byName[name.toLowerCase()] ??
            await _makeCategory(
              EntryDraft(
                date: d.date,
                payee: d.payee,
                counter: null,
                amount: d.amount,
                account: d.account,
                newCategory: name,
              ),
            ) ??
            id;
        if (!byName.containsKey(name.toLowerCase()) && !isIncomeName(name)) {
          made.add((id: id, name: name));
        }
        byName[name.toLowerCase()] = id;
      }
      parts.add((categoryId: id, amount: p.amount));
    }
    return (parts: parts, made: made);
  }

  /// Whether [payee] is already remembered as [categoryId] (and [payId]) on
  /// [accountId], by its own words or wider ones: then a row's box isn't
  /// offered.
  bool _rememberedSo(int? accountId, String payee, int categoryId, int? payId) {
    final data = _data;
    if (data == null || accountId == null) return false;
    final covering = PayeeRuleInfo.pick(
      data.payeeRules,
      accountId,
      payee,
      null,
    );
    return covering != null &&
        covering.categoryId == categoryId &&
        covering.payId == payId;
  }

  /// Undoes [rememberPayee]: the line as it was, or none; a shared line
  /// gets this account back.
  Future<void> _forgetRemembered(Remembered r) async {
    if (r.was case final was?) {
      await db.putPayeeRule(was);
    } else {
      await db.removePayeeRule(r.now.id);
    }
    if (r.left case final left?) await db.putPayeeRule(left.was);
  }

  Future<void> _redoRemembered(Remembered r) async {
    if (r.left case final left?) await db.putPayeeRule(left.now);
    await db.putPayeeRule(r.now);
  }

  /// The box under a row was ticked and the row saved: the category is
  /// remembered for the payee in the same write. Undo and redo fold it in
  /// with the row's own.
  ({Future<void> Function() undo, Future<void> Function() redo}) _alsoRemember(
    Remembered? remembered,
    Future<void> Function() undo,
    Future<void> Function() redo,
  ) => remembered == null
      ? (undo: undo, redo: redo)
      : (
          undo: () => db.transaction(() async {
            // The rule first: it may name a category the row's undo takes.
            await _forgetRemembered(remembered);
            await undo();
          }),
          redo: () => db.transaction(() async {
            await redo();
            await _redoRemembered(remembered);
          }),
        );

  /// After a row was saved with its box ticked: the clause for the popup,
  /// and the offer to file the rows of that payee still in Not categorized.
  ({String said, ({String label, VoidCallback onTap})? more}) _rememberedWords(
    Remembered remembered,
  ) {
    final t = context.t;
    final data = _data;
    final rule = remembered.now;
    final label = data == null
        ? ''
        : _ruleLabel(t, data, rule, _payChoices(data));
    final waiting = data == null
        ? const <RegisterRow>[]
        : _waitingFor(data, rule, today);
    final moved = data == null ? null : _movedTo(data, rule);
    return (
      said: moved != null
          ? t.payeesTransferRemembered(moved.name)
          : t.ledgerAlwaysFiled(0, label),
      more: waiting.isEmpty
          ? null
          : (
              label: t.payeesFileWaiting(waiting.length),
              onTap: () => _fileWaiting(rule, waiting, label),
            ),
    );
  }

  /// Wraps an undo and redo so the categories made with the row (one typed
  /// in Category, or picked as new on a split's lines) go and come back
  /// with it: one ⌘Z for all.
  ({Future<void> Function() undo, Future<void> Function() redo}) _alsoCategory(
    List<int> made,
    Future<void> Function() undo,
    Future<void> Function() redo,
  ) => made.isEmpty
      ? (undo: undo, redo: redo)
      : (
          // Each in one write: a half-done undo would leave the row gone and
          // the category behind, or the reverse.
          undo: () => db.transaction(() async {
            await undo();
            for (final id in made) {
              _expect(await db.deleteEmptyAccount(id));
            }
          }),
          redo: () => db.transaction(() async {
            for (final id in made) {
              await db.undeleteAccount(DeletedAccount(id, const []));
            }
            await redo();
          }),
        );

  Future<String?> _post(EntryDraft d) async {
    final t = context.t;
    final over = _loaded;
    int? made;
    var lineMade = const <({int id, String name})>[];
    PayTaken? paycheck;
    var saidBefore = const <String, String?>{};
    var saidAfter = const <String, String?>{};
    Remembered? remembered;
    try {
      late final int id;
      // One write: a crash between them can't leave an empty category.
      await db.transaction(() async {
        made = await _makeCategory(d);
        final here = d.account?.id ?? _accountId!;
        final other = d.otherAmount;
        final amount = d.amount!;
        final split = await _splitParts(d);
        lineMade = split.made;
        final splits = split.parts;
        id = splits != null
            // One receipt over several categories.
            ? await db.postSplit(
                accountId: here,
                date: d.date,
                time: d.time,
                today: today,
                payee: d.payee,
                splits: splits,
                memo: (d.memo?.trim().isEmpty ?? true) ? null : d.memo!.trim(),
              )
            : other != null && d.counter != null
            // Between currencies: both sides, from the side money leaves.
            ? await db.postExchange(
                fromAccountId: amount < 0 ? here : d.counter!.id,
                toAccountId: amount < 0 ? d.counter!.id : here,
                sent: amount < 0 ? amount.abs() : other,
                received: amount < 0 ? other : amount.abs(),
                date: d.date,
                time: d.time,
                today: today,
                payee: d.payee,
                memo: d.memo,
              )
            : await db.postSimple(
                accountId: here,
                date: d.date,
                time: d.time,
                today: today,
                payee: d.payee,
                // The new-transaction row always supplies one or the other.
                counterAccountId: made ?? d.counter!.id,
                amount: amount,
                memo: (d.memo?.trim().isEmpty ?? true) ? null : d.memo!.trim(),
              );
        // Extra money keeps where it came from. One that couldn't be asked
        // about while typing is asked about on its row.
        final income =
            splits == null && amount > 0 && (d.counter?.isIncome ?? false);
        if (d.extra) {
          saidAfter = {incomeExtraKey(id): incomeSource(d.payId)};
        } else if (income &&
            d.payday == null &&
            _entryIncome(
              accountId: here,
              date: d.date,
              amount: amount,
              payId: d.payId,
            ).isNotEmpty) {
          saidAfter = {incomeAskKey(id): incomeSource(d.payId)};
        } else if (income &&
            d.payday == null &&
            d.payId != null &&
            d.date.isAfter(today)) {
          // No payday is left it could be: it only says who it is from.
          saidAfter = {incomeExtraKey(id): incomeSource(d.payId)};
        }
        if (saidAfter.isNotEmpty) {
          saidBefore = await db.sayPreferences(saidAfter);
        }
        // "Expected paycheck", typed for any day; or a pay picked in
        // Category with no payday left to ask about.
        if (d.payId case final pay? when saidAfter.isEmpty) {
          paycheck = await db.takeAsPay(
            transactionId: id,
            accountId: here,
            scheduleId: pay,
            today: today,
            payday: d.payday,
          );
        }
        // The box under the row: the category remembered for the payee.
        final category = made ?? d.counter?.id;
        if (d.remember && category != null && d.payee.trim().isNotEmpty) {
          remembered = await db.rememberPayee(
            accountId: here,
            payee: d.payee,
            categoryId: category,
            payId: d.payId,
          );
        }
      });
      _entry.payeeNames = await db.payeeNames();
      final taken = paycheck;
      final rowPair = _alsoCategory(
        [?made, for (final m in lineMade) m.id],
        () async {
          if (taken != null) await db.undoTakeAsPay(taken);
          await db.sayPreferences(saidBefore);
          _expect((await db.softDeleteMany([id])).length == 1);
        },
        () async {
          await db.restoreMany([id]);
          await db.sayPreferences(saidAfter);
          if (taken != null) await db.redoTakeAsPay(taken);
        },
      );
      final pair = _alsoRemember(remembered, rowPair.undo, rowPair.redo);
      final kept = remembered == null ? null : _rememberedWords(remembered!);
      // A row that won't show under the filter or search in force says where
      // it went, or it looks lost and gets typed again.
      final future = d.date.isAfter(today);
      final landed = made ?? d.counter?.id;
      final hidden =
          _search.text.trim().isNotEmpty ||
          // The tab: a new row is posted and uncleared, or scheduled when
          // dated ahead, and only Scheduled lists those.
          switch (_filter) {
            RegisterFilter.all => false,
            RegisterFilter.uncleared => future,
            RegisterFilter.cleared || RegisterFilter.reconciled => true,
            RegisterFilter.scheduled => !future,
            RegisterFilter.uncategorized =>
              future || d.splits != null || landed != _uncategorizedId(_data!),
          } ||
          (_all &&
              _categoryFilter != null &&
              (made ?? d.counter?.id) != _categoryFilter &&
              !(d.splits?.any((p) => p.category.id == _categoryFilter) ??
                  false));
      final added = d.account == null
          ? t.ledgerAdded(d.payee)
          : t.ledgerAddedTo(d.payee, d.account!.name);
      final madeAny = made != null || lineMade.isNotEmpty;
      // Dated on or before the account's opening balance, which already
      // counts it: offered to come out of it (owner, 2026-10-23). A
      // transfer's other account is asked about too.
      final account = d.account?.id ?? _accountId!;
      final holds = kept == null && !d.date.isAfter(today)
          ? _openingsHolding(d, account)
          : const <_OpeningHeld>[];
      final said =
          madeAny ||
          hidden ||
          kept != null ||
          holds.isNotEmpty ||
          d.payday != null;
      _did(
        t.ledgerAdded(d.payee),
        undo: pair.undo,
        redo: pair.redo,
        toast: said,
        detail: kept == null ? null : d.payee,
        more: holds.isNotEmpty
            ? (
                label: holds.length > 1
                    ? t.ledgerTakeOutOfBothOpenings
                    : t.ledgerTakeOutOfOpening,
                onTap: () => _takeOutOfOpening(d.date, holds, id),
              )
            : kept?.more,
        // Whole clauses joined by " · ", as every toast is.
        message: said
            ? [
                if (d.payday case final day?)
                  t.incomeIsPaycheck(sayDate(t, day))
                else
                  added,
                if (made != null) t.ledgerNewCategory(d.newCategory!),
                for (final m in lineMade) t.ledgerNewCategory(m.name),
                if (madeAny && d.date.isAfter(today))
                  t.ledgerScheduledFor(sayFullDate(t, d.date)),
                if (kept != null) kept.said,
                if (hidden) t.ledgerNotInThisView,
                for (final h in holds)
                  // The register's own account goes unnamed, as before.
                  h.accountId == account && d.account == null
                      ? t.ledgerOpeningCountsIt(
                          _accountMoney(h.accountId, h.opening.amount),
                          sayDate(t, h.opening.date),
                        )
                      : t.ledgerOpeningOfCountsIt(
                          _data?.accounts[h.accountId]?.name ?? '',
                          _accountMoney(h.accountId, h.opening.amount),
                          sayDate(t, h.opening.date),
                        ),
              ].join(' · ')
            : null,
      );
      if (!said && d.date.isAfter(today)) {
        _showToast(t.ledgerScheduledToast(sayFullDate(t, d.date)));
      }
      _light(id);
      // In a bill's category: it pays the bill (owner, 2026-10-21).
      if (!d.date.isAfter(today)) _settleTyped({id}, over);
      return null;
    } on DbException catch (e) {
      return t.ledgerCouldntSaveBecause(dbProblem(t, e));
    } catch (e) {
      _entryError = e;
      return t.ledgerCouldntSave;
    }
  }

  /// [minor] on [accountId]'s side, the way its page says it: on a card,
  /// "₮640,200 owed", so a balance going down isn't read as money lost.
  String _accountMoney(int accountId, int minor) {
    final a = _data?.accounts[accountId];
    final owed = a?.isOwed ?? false;
    final money = formatShort(
      owed ? -minor : minor,
      currency: a?.currency ?? Currency.mnt,
    );
    return owed ? context.t.ledgerOwed(money) : money;
  }

  /// The accounts whose opening balance already counts the row [d] just
  /// added to [account]: its own and, for a transfer, the other one, each
  /// with what the row did to it (#261).
  List<_OpeningHeld> _openingsHolding(EntryDraft d, int account) {
    final data = _data;
    final amount = d.amount;
    // From the ledger on screen: a read here would wait behind the write.
    if (data == null || amount == null) return const [];
    final other = d.counter;
    // The time it started with, untouched, is when it was typed: the lunch
    // bought before the balance was may be typed after it, so it's offered
    // as one with no time is.
    final time = d.timeOffered ? null : d.time;
    return [
      if (data.openingHolding(account, d.date, time: time) case final o?)
        (accountId: account, amount: amount, opening: o),
      if (other != null && other.isBalanceSheet && d.splits == null)
        if (data.openingHolding(other.id, d.date, time: time) case final o?)
          (
            accountId: other.id,
            // Between currencies the other side moved by its own amount.
            amount: d.otherAmount == null
                ? -amount
                : (amount < 0 ? d.otherAmount! : -d.otherAmount!),
            opening: o,
          ),
    ];
  }

  /// The popup's offer after a row its account's opening balance already
  /// counted: the balance moves before the row, less what it did. A
  /// transfer held by both accounts' balances moves both, in one undo.
  Future<void> _takeOutOfOpening(
    DateTime date,
    List<_OpeningHeld> holds,
    int rowId,
  ) => _moveOpenings(
    [for (final h in holds) h.accountId],
    (a) => db.takeOutOfOpening(
      accountId: a,
      date: date,
      amount: holds.firstWhere((h) => h.accountId == a).amount,
      rowId: rowId,
    ),
  );

  /// After row [rowId] was deleted ([after] null) or saved: each account
  /// whose opening balance it was taken out of, when what was taken out
  /// isn't what the row does there now, with where the balance comes to
  /// once put right (#260).
  List<_PutBack> _openingsToPutBack(
    int rowId,
    TxnSnapshot before,
    TxnSnapshot? after,
  ) {
    final data = _data;
    if (data == null) return const [];
    return [
      for (final account in {for (final e in before.entries) e.accountId})
        if (data.openingTook(account, rowId) case final o?)
          if (_stillTaken(before, after, account)
                  ? _onAccount(after, account)
                  : 0
              case final now when now != o.taken)
            (
              accountId: account,
              now: now,
              to: o.opening.amount + o.taken - now,
            ),
    ];
  }

  /// False when only a new time says the row came after [account]'s opening
  /// balance was typed (#909): it was never in it.
  bool _stillTaken(TxnSnapshot before, TxnSnapshot? after, int account) {
    final now = after?.header;
    if (now == null ||
        now.time == before.header.time ||
        now.date != before.header.date) {
      return true;
    }
    final day = parseDateKey(now.date);
    return _data?.openingHolding(account, day) == null ||
        _data?.openingHolding(account, day, time: now.time) != null;
  }

  /// What row [s] does to [account]; 0 when it's gone ([s] null).
  static int _onAccount(TxnSnapshot? s, int account) => (s?.entries ?? const [])
      .where((e) => e.accountId == account)
      .fold(0, (sum, e) => sum + e.amountMinor);

  /// The popup's clauses and offer for [backs] ([_openingsToPutBack]): the
  /// row was taken out of the opening balance, and the button saying where
  /// the balance comes to once put right.
  ({List<String> said, ({String label, VoidCallback onTap})? more})
  _putBackOffer(int rowId, List<_PutBack> backs) {
    final t = context.t;
    if (backs.isEmpty) return (said: const [], more: null);
    final named = backs.length > 1 || _all;
    final one = backs.first;
    return (
      said: [
        for (final b in backs)
          named || b.accountId != _accountId
              ? t.ledgerOpeningOfTookIt(
                  _data?.accounts[b.accountId]?.name ?? '',
                )
              : t.ledgerOpeningTookIt,
      ],
      more: (
        // The figure the balance comes to, not an amount to add or take
        // off, which reads the wrong way round on spending.
        label: backs.length > 1
            ? t.ledgerCorrectBothOpenings
            : one.now == 0
            ? t.ledgerOpeningBackTo(_accountMoney(one.accountId, one.to))
            : t.ledgerMakeOpening(_accountMoney(one.accountId, one.to)),
        onTap: () => _moveOpenings(
          [for (final b in backs) b.accountId],
          (a) => db.putBackInOpening(
            accountId: a,
            rowId: rowId,
            now: backs.firstWhere((b) => b.accountId == a).now,
          ),
        ),
      ),
    );
  }

  /// Moves each of [holds]' opening balances by [each], in one write and
  /// one undo, and says where each now stands.
  Future<void> _moveOpenings(
    List<int> accounts,
    Future<OpeningTake?> Function(int account) each,
  ) async {
    final t = context.t;
    try {
      final done = await db.transaction(() async {
        final moved = <(int, OpeningTake)>[];
        for (final a in accounts) {
          if (await each(a) case final m?) moved.add((a, m));
        }
        return moved;
      });
      if (done.isEmpty || !mounted) return;
      final said = [
        for (final (a, m) in done)
          done.length == 1
              ? t.ledgerOpeningNow(
                  _accountMoney(a, m.move.toAmount),
                  sayDate(t, m.move.toDate),
                )
              : t.ledgerOpeningOfNow(
                  _data?.accounts[a]?.name ?? '',
                  _accountMoney(a, m.move.toAmount),
                  sayDate(t, m.move.toDate),
                ),
      ].join(' · ');
      _did(
        said,
        undo: () => db.transaction(() async {
          for (final (a, m) in done.reversed) {
            await db.redoTakeOutOfOpening(a, m, back: true);
          }
        }),
        redo: () => db.transaction(() async {
          for (final (a, m) in done) {
            await db.redoTakeOutOfOpening(a, m);
          }
        }),
      );
    } on DbException catch (e) {
      if (mounted) _showFailure(t.ledgerCouldntSaveBecause(dbProblem(t, e)));
    }
  }

  /// The mouse wheel over the popup: it goes to what's under it on the
  /// page, so the list scrolls as if the popup weren't there (#148). Called
  /// while the wheel's own event is handed out, so the list under it takes
  /// the scroll as it would have.
  void _scrollUnderToast(PointerScrollEvent e) {
    final page = _pageKey.currentContext?.findRenderObject();
    if (page is! RenderBox || !page.attached) return;
    final hit = BoxHitTestResult();
    page.hitTest(hit, position: page.globalToLocal(e.position));
    for (final entry in hit.path) {
      entry.target.handleEvent(e.transformed(entry.transform), entry);
    }
  }

  /// Makes the actions recorded since [mark] one: one ⌘Z takes them all
  /// back, newest first, and one redo does them again in order.
  void _joinHistory(int mark, String label) {
    if (_history.length - mark < 2) return;
    final parts = _history.sublist(mark);
    _history.removeRange(mark, _history.length);
    _history.add(
      _Undoable(
        label,
        () async {
          for (final p in parts.reversed) {
            await p.undo();
          }
        },
        () async {
          for (final p in parts) {
            await p.redo();
          }
        },
      ),
    );
  }

  /// Where the Not categorized tab starts: the day the budget began, when
  /// that is before today's period, since every row waiting since then
  /// counts on the Budget page (owner, 2026-11-17, #461); else the
  /// period's first day (owner, 2026-10-06).
  DateTime _uncategorizedFrom(LedgerData data, DateTime today) {
    final start = budgetPeriod(today, data.periodSchedule).start;
    final began = Budget.beganOf(data);
    return began != null && began.isBefore(start) ? began : start;
  }

  /// Records an undoable action. Toasts are for saved changes and deletes;
  /// quick clicks like clearing a row stay quiet and rely on ⌘Z.
  void _did(
    String label, {
    required Future<void> Function() undo,
    required Future<void> Function() redo,
    bool toast = true,
    String? message,
    String? detail,
    ({String label, VoidCallback onTap})? more,
    // A second offer under the first (a payee saved: its rows to file,
    // and its rows to show by its name).
    ({String label, VoidCallback onTap})? also,
  }) {
    final action = _Undoable(label, undo, redo, detail: detail);
    // A program's change is kept apart, and joins the history whole when
    // the program's file is all in (#801).
    if (_programRun case final run?) {
      run.parts.add(action);
      run.said.add(toast ? message ?? label : label);
      return;
    }
    _history.add(action);
    _redo.clear();
    if (toast) {
      _showToast(
        message ?? label,
        detail: detail,
        more: more ?? also,
        also: more == null ? null : also,
        undo: () async {
          // Undo runs newest first, so an older toast can't jump the queue:
          // restoring its state would silently wipe the newer changes.
          if (!identical(_history.lastOrNull, action)) {
            _showFailure(
              context.t.ledgerUndoNewerFirst(_isMac ? '⌘Z' : 'Ctrl+Z'),
            );
            return;
          }
          await _undo();
        },
      );
    }
  }

  /// Throws when a database write changed less than undo or redo expected,
  /// usually because the row was locked or changed since.
  void _expect(bool ok) {
    if (!ok) throw const _ChangedSince();
  }

  /// What went wrong undoing or redoing, for Details: nothing when the
  /// message already says it ("it was changed afterwards").
  static Object? _undoError(Object e) => e is _ChangedSince ? null : e;

  /// Undoes the newest action.
  Future<void> _undo() async {
    // Not into a program's file going in: it joins the history whole.
    if (_restoring || _takingPrograms) return;
    final a = _history.lastOrNull;
    if (a == null) {
      _showFailure(context.t.ledgerNothingToUndo);
      return;
    }
    _history.removeLast();
    _unlight();
    try {
      await a.undo();
    } catch (e) {
      if (mounted) {
        _showFailure(
          context.t.ledgerCouldntUndo(a.label),
          detail: a.detail,
          error: _undoError(e),
          kept: context.t.problemCouldntUndo,
        );
      }
      return;
    }
    _redo.add(a);
    if (mounted) _showToast(context.t.ledgerUndone(a.label), detail: a.detail);
  }

  Future<void> _redoLast() async {
    if (_restoring || _takingPrograms) return;
    final a = _redo.lastOrNull;
    if (a == null) {
      _showFailure(context.t.ledgerNothingToRedo);
      return;
    }
    _redo.removeLast();
    _unlight();
    try {
      await a.redo();
    } catch (e) {
      if (mounted) {
        _showFailure(
          context.t.ledgerCouldntRedo(a.label),
          detail: a.detail,
          error: _undoError(e),
          kept: context.t.problemCouldntRedo,
        );
      }
      return;
    }
    _history.add(a);
    if (mounted) _showToast(context.t.ledgerRedone(a.label), detail: a.detail);
  }

  /// Why an entry row couldn't be saved, as a popup; gone once the row is
  /// edited, unless another popup has taken its place.
  void _entryProblem(String? message) {
    final error = _entryError;
    _entryError = null;
    if (!mounted) return;
    if (message != null) {
      _showFailure(message, error: error);
    } else if (_entryProblemShown != null &&
        _toast?.message == _entryProblemShown) {
      _closeToast();
    }
    _entryProblemShown = message;
  }

  /// Send feedback… (#92): the browser opens lls.mn's form, or the popup
  /// says where it is.
  Future<void> _reportProblem() async {
    final opened = await openReportProblem(
      language: Localizations.localeOf(context).languageCode,
    );
    if (!opened && mounted) _showFailure(context.t.reportProblemFailed);
  }

  /// Something didn't happen (a failure, a refusal, a nudge): the plain
  /// popup with coral's mark, not the gold one that reports a saved change. [message] says what in one line; [error], the technical
  /// reason, waits behind Details (owner, 2026-10-10).
  /// [kept] is what Recent problems keeps in place of [message], when the
  /// message names a payee or an amount: the record holds none (#294).
  void _showFailure(
    String message, {
    String? detail,
    Object? error,
    String? kept,
  }) =>
      _showToast(message, detail: detail, failed: true, why: error, kept: kept);

  void _showToast(
    String message, {
    String? detail,
    Future<void> Function()? undo,
    ({String label, VoidCallback onTap})? more,
    ({String label, VoidCallback onTap})? also,
    bool failed = false,
    Object? why,
    String? kept,
  }) {
    // Inside a program's change (#801): said once, when they're all in,
    // and the first failure stops them.
    if (_programRun case final run?) {
      if (failed) {
        run.failed ??= message;
        run.why ??= why;
      } else {
        run.said.add(message);
      }
      return;
    }
    _toastTimer?.cancel();
    _toastGrace?.cancel();
    _toastGrace = null;
    _toastDue = false;
    _whyOpen = false;
    final whyText = why?.toString().trim();
    // A failure with a technical reason is a problem worth keeping; one
    // without (a refusal, a nudge) is the person's own doing.
    if (failed && why != null && whyText!.isNotEmpty) {
      unawaited(widget.problems?.record(kept ?? message, why));
    }
    setState(
      () => _toast = (
        message: message,
        failed: failed,
        why: whyText == null || whyText.isEmpty ? null : whyText,
        // A row with no payee has no line of its own.
        detail: detail == null || detail.trim().isEmpty ? null : detail,
        more: more == null
            ? null
            : (
                label: more.label,
                onTap: () {
                  _toastClicked();
                  more.onTap();
                },
              ),
        also: also == null
            ? null
            : (
                label: also.label,
                onTap: () {
                  _toastClicked();
                  also.onTap();
                },
              ),
        undo: undo == null
            ? null
            : () async {
                _toastClicked();
                await undo();
              },
      ),
    );
    // An offer, or what went wrong, takes longer to read than a report.
    _toastTimer = Timer(
      Duration(seconds: more == null && !failed ? 6 : 12),
      () {
        _toastDue = true;
        _toastMayLeave();
      },
    );
    // It took the place of a popup the pointer was on (its Undo or its
    // offer was clicked, or ⌘Z pressed): it stays if the pointer is on it
    // too, so the next click can't land on the row beneath.
    if (_toastPointer case final at?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _toastPointer != at) return;
        final box = _toastKey.currentContext?.findRenderObject();
        if (box is! RenderBox || !box.size.contains(box.globalToLocal(at))) {
          _toastPointerAt(null);
        }
      });
    }
  }

  /// Details on the failure popup: open, it holds the popup; closed, the
  /// popup leaves in its own time again.
  void _toggleWhy() {
    setState(() => _whyOpen = !_whyOpen);
    _toastMayLeave();
  }

  /// The popup leaves when its time is up, the pointer is off it and has
  /// been for a little while.
  void _toastMayLeave() {
    if (!mounted || _toast == null || _whyOpen) return;
    if (_toastDue && _toastPointer == null && _toastGrace == null) {
      _closeToast();
    }
  }

  void _closeToast() {
    _toastTimer?.cancel();
    _toastGrace?.cancel();
    _toastGrace = null;
    _toastPointer = null;
    _toastDue = false;
    _whyOpen = false;
    if (_toast != null) setState(() => _toast = null);
  }

  /// A button on the popup was clicked: it goes, and the popup that
  /// reports the click is held to the pointer as this one was.
  void _toastClicked() {
    final at = _toastPointer;
    _closeToast();
    _toastPointer = at;
    // Only for the popup that follows at once.
    _toastGrace = Timer(const Duration(seconds: 2), () {
      _toastGrace = null;
      if (_toast == null) _toastPointer = null;
    });
  }

  /// The popup stays while the pointer is on it, so it can't go from under
  /// a click, and at least four seconds once the pointer leaves. Only a
  /// pointer that moved or clicked there holds it: one appearing under a
  /// pointer left in that corner leaves in its own time.
  void _toastPointerAt(Offset? at) {
    if (_toast == null) return;
    _toastPointer = at;
    _toastGrace?.cancel();
    _toastGrace = at != null
        ? null
        : Timer(const Duration(seconds: 4), () {
            _toastGrace = null;
            _toastMayLeave();
          });
  }

  /// True while a text field has focus. The focus node's own widget is the
  /// Focus inside EditableText, so look up the tree rather than at it.
  bool get _typing {
    final context = FocusManager.instance.primaryFocus?.context;
    return context != null &&
        (context.widget is EditableText ||
            context.findAncestorWidgetOfExactType<EditableText>() != null);
  }

  /// Single keys that act on selected rows. They must never be claimed while
  /// typing: returning `ignored` passes the key on to the text field.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final keys = HardwareKeyboard.instance;
    // ⌘Z / Ctrl+Z undoes the last action and ⌘⇧Z (Ctrl+Y or Ctrl+Shift+Z)
    // redoes it, except in a text field, where they act on typing.
    final command = _isMac ? keys.isMetaPressed : keys.isControlPressed;
    final z = event.logicalKey == LogicalKeyboardKey.keyZ;
    final undo = command && z && !keys.isShiftPressed;
    final redo =
        command &&
        ((z && keys.isShiftPressed) ||
            (!_isMac && event.logicalKey == LogicalKeyboardKey.keyY));
    if (_restoring) return KeyEventResult.handled;
    if (undo || redo) {
      // Right after Add the next row is empty: ⌘Z undoes the Add, not
      // typing that isn't there. Only on Ledger: on another page the
      // typing is in that page's field (#907).
      final emptyRow =
          _section == AppSection.ledger &&
          _adding &&
          !_entry.isDirty() &&
          !_searchFocus.hasFocus;
      if (_typing && !emptyRow) return KeyEventResult.ignored;
      if (event is KeyDownEvent) undo ? _undo() : _redoLast();
      return KeyEventResult.handled;
    }
    // Esc closes a category's Edit on the Budget page, wherever the last
    // click was.
    if (_section == AppSection.budget &&
        !_typing &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        (_budgetKey.currentState?.closeEdit() ?? false)) {
      return KeyEventResult.handled;
    }
    // And a Savings field, the month's or a rate's.
    if (_section == AppSection.savings &&
        !_typing &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        !_savingsKeep.isEmpty) {
      _savingsKeep.closeLast();
      return KeyEventResult.handled;
    }
    // And Add account, after a click on its Type, currency or switch took
    // focus out of its fields; only with an account to go back to.
    if (_section == AppSection.ledger &&
        _newAccount &&
        !_typing &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        _data?.openAccounts.isNotEmpty == true) {
      setState(() => _newAccount = false);
      return KeyEventResult.handled;
    }
    // And a payee's Edit on the Payees page.
    if (_section == AppSection.payees &&
        !_typing &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        (_payeesKey.currentState?.closeEdit() ?? false)) {
      return KeyEventResult.handled;
    }
    // And one category on the Spending page goes back to every category.
    if (_section == AppSection.spending &&
        !_typing &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        _spendingKeep.category != null) {
      setState(() => _spendingKeep.category = null);
      return KeyEventResult.handled;
    }
    // Esc closes setup's pay form, wherever the last click was.
    if (!_typing &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        (_setupKey.currentState?.closePayForm() ?? false)) {
      return KeyEventResult.handled;
    }
    // ↓ in search goes to the rows it found.
    if (_section == AppSection.ledger &&
        _searchFocus.hasFocus &&
        event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _step(1, fromTop: true);
      return KeyEventResult.handled;
    }
    final escape = event.logicalKey == LogicalKeyboardKey.escape;
    if (_section == AppSection.ledger && escape && event is KeyDownEvent) {
      // Esc in search clears it, and a second Esc leaves it.
      if (_searchFocus.hasFocus) {
        if (_search.text.isNotEmpty) {
          _search.clear();
          setState(() {});
        } else {
          _registerFocus.requestFocus();
        }
        return KeyEventResult.handled;
      }
      // Esc closes an open row wherever the last click was, as its Cancel
      // does; inside the row, the row takes it first. A row chosen since
      // is let go first, so typing isn't thrown away by an Esc meant for it.
      if (!_typing && _editing != null) {
        _cancelEdit();
        return KeyEventResult.handled;
      }
      // And a bar's sum: the transactions come back.
      if (!_typing && _bar != null && !_all && !_newAccount) {
        _closeBar();
        return KeyEventResult.handled;
      }
      if (!_typing && _shown.contains(_selected)) {
        _clearSelection();
        return KeyEventResult.handled;
      }
      if (!_typing && _adding) {
        _entry.cancel();
        return KeyEventResult.handled;
      }
      // And Reconcile, after a click on a row's cleared mark.
      if (!_typing && _reconcile != null && _selected == null) {
        _endReconcile();
        return KeyEventResult.handled;
      }
    }
    // Row keys act on the register; elsewhere its selection is out of sight.
    if (_section != AppSection.ledger ||
        // Setup is over the register: its rows are out of sight.
        (_data != null && inSetup(_data!)) ||
        // And so are they under a bar's sum.
        (_bar != null && !_all) ||
        _typing ||
        keys.isMetaPressed ||
        keys.isControlPressed ||
        keys.isAltPressed) {
      return KeyEventResult.ignored;
    }
    // An open Edit keeps the row keys: Delete or C would act on the row
    // under it. The new row keeps them while focus is in it, on one of
    // its buttons (a split's Category, Swap) as well as a field.
    if (_editing != null || (_adding && _entry.holdsFocus())) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown ||
        event.logicalKey == LogicalKeyboardKey.arrowUp) {
      _step(event.logicalKey == LogicalKeyboardKey.arrowDown ? 1 : -1);
      return KeyEventResult.handled;
    }
    final row = _shown.contains(_selected) ? _rows[_selected] : null;
    if (row == null) {
      // Esc with nothing selected unticks Bulk actions' rows first (#776).
      if (event.logicalKey == LogicalKeyboardKey.escape &&
          _checkedHere.isNotEmpty) {
        _uncheckAll();
        return KeyEventResult.handled;
      }
      // Esc with nothing selected takes the category filter off.
      if (event.logicalKey == LogicalKeyboardKey.escape &&
          (_categoryFilter != null ||
              _periodFilter != null ||
              _rowsFilter != null) &&
          _all) {
        setState(() {
          _categoryFilter = null;
          _periodFilter = null;
          _rowsFilter = null;
        });
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      // No key deletes a row (owner, 2026-12-13, #750: "backspace should not
      // delete a row. that's terrible"): Delete on its bar or its right-click
      // menu does.
      // C: cleared ⇄ uncleared, as clicking the row's symbol does.
      case LogicalKeyboardKey.keyC:
        if (event is KeyRepeatEvent || row.scheduled) {
          return KeyEventResult.ignored;
        }
        _toggleCleared(row);
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter:
        if (_editing != null) return KeyEventResult.ignored;
        _startEdit(row.txnId, EditField.payee);
      case LogicalKeyboardKey.escape:
        _clearSelection();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ---------- selection ----------

  void _tapRow(int id, EditField field) {
    if (_editing != null) {
      if (_editing!.controller.isDirty()) {
        _showFailure(context.t.ledgerSaveOrDiscard);
        return;
      }
      _cancelEdit();
    }

    final now = DateTime.now();
    final last = _lastTap;
    if (last != null &&
        last.id == id &&
        now.difference(last.at) < const Duration(milliseconds: 450)) {
      _lastTap = null;
      _startEdit(id, field);
      return;
    }
    _lastTap = (id: id, at: now);

    // Clicking a row leaves any text field, so Delete and C act on the row.
    _registerFocus.requestFocus();
    // Clicking the selected row again closes its actions.
    setState(() => _selected = _selected == id ? null : id);
  }

  void _clearSelection() => setState(() => _selected = null);

  /// From the forecast: show that scheduled transaction, selected. Not
  /// offered while reconciling — the register hides scheduled rows then, so
  /// the forecast's clicks are withheld rather than refused (#395).
  void _openScheduled(RegisterRow r) {
    // A savings goal's money in the forecast has no row (#418).
    if (r.txnId == 0) return;
    if (_editing != null) {
      if (_editing!.controller.isDirty()) {
        _showFailure(context.t.ledgerSaveOrDiscard);
        return;
      }
      _cancelEdit();
    }
    _search.clear();
    setState(() {
      _bar = null;
      _filter = RegisterFilter.scheduled;
      _selected = r.txnId;
    });
    _registerFocus.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _selectedKey.currentContext;
      if (row == null || !row.mounted) return;
      Scrollable.ensureVisible(
        row,
        alignment: 0.2,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _newEntry() {
    // Setup has no register to add a row to.
    if (_data case final d? when inSetup(d)) return;
    // On the Budget page, ⌘N adds a category (or pay on the Income tab),
    // not a ledger row somewhere else (interaction review, 2026-10-05).
    if (_section == AppSection.budget) {
      _budgetKey.currentState?.addNew();
      return;
    }
    // On the Payees page it adds a payee.
    if (_section == AppSection.payees) {
      // An Edit holding typing isn't thrown away for it.
      if (_payeesKey.currentState?.addNew() == false) {
        _showFailure(context.t.ledgerSaveOrDiscard);
      }
      return;
    }
    // One row open for typing at a time: an untouched Edit closes, one
    // with changes keeps the floor.
    if (_editing != null) {
      if (_editing!.controller.isDirty()) {
        _showFailure(context.t.ledgerSaveOrDiscard);
        return;
      }
      _cancelEdit();
    }
    setState(() {
      _section = AppSection.ledger;
      _bar = null;
      _adding = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _entry.focus());
  }

  /// The payday after [row] by its pay plan, so the forecast can run
  /// through the whole period. Null for income typed by hand: it belongs
  /// to no plan.
  /// [projectSpending] by account, end and day, for each ledger read.
  final _spending =
      Expando<
        Map<(int, DateTime?, DateTime), List<({DateTime date, int amount})>>
      >();

  /// What the worst-case switches would take today, by account, for each
  /// ledger read (#760).
  final _worstToday = Expando<Map<int, WorstToday>>();

  /// How far every forecast looks: the user's choice, kept in the ledger.
  ForecastSpan _span(LedgerData data) =>
      ForecastSpan.parse(data.prefs[ForecastSpan.prefKey]);

  /// The day Custom… runs to (#397), kept beside the choice: null until a
  /// day is picked, and again once that day has gone by.
  DateTime? _customEnd(LedgerData data) =>
      ForecastSpan.parseCustomEnd(data.prefs[ForecastSpan.customEndKey], today);

  /// An account's forecast, as its header shows it (`forecastOf`, which the
  /// phone calls too); what the budget expects spent is worked out once per
  /// ledger, not on every hover.
  Forecast _forecastFor(
    LedgerData data,
    AccountInfo account, {
    ForecastSpan? span,
  }) => forecastOf(
    data,
    account,
    today: today,
    span: span,
    spending: (until) => (_spending[data] ??= {}).putIfAbsent((
      account.id,
      until,
      dateOnly(today),
    ), () => forecastSpending(data, account, today: today, until: until)),
  );

  /// The Source column was turned on or off: a view, kept quietly.
  Future<void> _setShowSource(bool on) async {
    try {
      // On is the ordinary state, so only off is kept.
      await db.setPreference(showSourceKey, on ? null : '0');
    } catch (e) {
      if (mounted) _showFailure(context.t.ledgerCouldntSave, error: e);
    }
  }

  /// A computer or a phone was given a name (or had it cleared): [key] is
  /// the setting that holds it.
  Future<void> _nameSource(String key, String name) async {
    try {
      final v = name.trim();
      await db.setPreference(key, v.isEmpty ? null : v);
    } catch (e) {
      if (mounted) _showFailure(context.t.ledgerCouldntSave, error: e);
    }
  }

  /// A computer that has no name yet is called what the system calls it,
  /// once, after the first look at the folder (a write before it would be a
  /// change made here). The person can rename it in Settings.
  Future<void> _nameThisComputer() async {
    try {
      // What each row typed or imported here is stamped with (ADR 0005,
      // "Where a row came from"): this computer's id, so a rename shows on
      // every row. After the first look, which reads the saved settings.
      if (!_cloud.loaded.value) {
        // The settings aren't read yet (a slow folder): when they are.
        void again() {
          if (!_cloud.loaded.value) return;
          _cloud.loaded.removeListener(again);
          if (mounted) _nameThisComputer();
        }

        _cloud.loaded.addListener(again);
        return;
      }
      final id = await _cloud.computerId();
      db.thisComputer = id;
      // The Mac this is, so another account of it reads as "here".
      final machine = await _cloud.access.machineId();
      final machineKey = '$computerMachinePrefix$id';
      if (machine != null && await db.preference(machineKey) != machine) {
        await db.setPreference(machineKey, machine);
      }
      final key = '$computerNamePrefix$id';
      if (await db.preference(key) != null) return;
      await db.setPreference(key, await _cloud.access.computerName());
    } catch (e) {
      debugPrint('This computer couldn’t be named: $e');
    }
  }

  /// Each computer and each phone that has made a transaction here, by id,
  /// with the name the person (or the system) gave it, '' for none. This
  /// computer is always among the computers.
  ({
    Map<String, String> computers,
    Map<String, String> phones,
    Map<String, String> machines,
  })
  _sourcesOf(LedgerData data) {
    final computers = <String, String>{};
    final phones = <String, String>{};
    final here = db.thisComputer;
    if (here != null) {
      computers[here] = data.prefs['$computerNamePrefix$here'] ?? '';
    }
    final machines = <String, String>{
      for (final e in data.prefs.entries)
        if (e.key.startsWith(computerMachinePrefix))
          e.key.substring(computerMachinePrefix.length): e.value,
    };
    for (final t in data.txns) {
      final on = t.madeOn;
      if (on == null) continue;
      if (t.madeHow == MadeHow.phone) {
        phones[on] = data.prefs['$phoneNamePrefix$on'] ?? '';
      } else if (MadeHow.onComputer(t.madeHow ?? '')) {
        computers[on] = data.prefs['$computerNamePrefix$on'] ?? '';
      }
    }
    return (computers: computers, phones: phones, machines: machines);
  }

  Widget _withSources(LedgerData data, Widget child) {
    final s = _sourcesOf(data);
    return SourceColumn(
      // On, unless Settings turns it off; a window under 1440 wide leaves it
      // out, so the payee isn't cut to a few letters (ADR 0004, "Where a row
      // came from").
      shown:
          data.prefs[showSourceKey] != '0' &&
          MediaQuery.sizeOf(context).width >= 1440,
      here: db.thisComputer,
      machines: s.machines,
      computers: s.computers,
      phones: s.phones,
      child: child,
    );
  }

  /// The forecast's span was picked: one choice for every account, kept
  /// quietly like the Budget page's period (a view, not a change to the
  /// ledger's money).
  Future<void> _setSpan(ForecastSpan span) async {
    try {
      await db.setPreference(ForecastSpan.prefKey, span.name);
    } catch (e) {
      if (mounted) _showFailure(context.t.ledgerCouldntSave, error: e);
    }
    _keysBack();
  }

  /// A worst-case switch on the forecast was ticked (#760): one choice for
  /// every account, kept quietly like the span. A view, not a change to
  /// the ledger's money, so no undo step and no toast.
  Future<void> _setWorst({bool? atOnce, bool? funds}) async {
    try {
      await db.transaction(() async {
        if (atOnce != null) {
          await db.setPreference(
            ForecastWorst.atOnceKey,
            atOnce ? 'yes' : null,
          );
        }
        if (funds != null) {
          await db.setPreference(ForecastWorst.fundsKey, funds ? 'yes' : null);
        }
      });
    } catch (e) {
      if (mounted) _showFailure(context.t.ledgerCouldntSave, error: e);
    }
  }

  /// A day was picked in Custom…'s calendar: the day is kept and the span
  /// goes with it, so the forecast redraws to that day. A view, like the
  /// lengths: no undo step, no toast.
  Future<void> _setCustomEnd(DateTime end) async {
    try {
      await db.setPreference(
        ForecastSpan.customEndKey,
        dateOnly(end).toIso8601String(),
      );
      await db.setPreference(ForecastSpan.prefKey, ForecastSpan.custom.name);
    } catch (e) {
      if (mounted) _showFailure(context.t.ledgerCouldntSave, error: e);
    }
    _keysBack();
  }

  /// Accounts whose balance goes to zero or below within a year: the
  /// sidebar says so under the account's balance, in words, from anywhere
  /// in the app (owner's request, 2026-10-05; a dot with its words in a
  /// tooltip until 2026-11-14, when the owner asked for it again and
  /// picked the words, A of three). [line] is what it says, [more] its
  /// tooltip, with how much short. One already below zero shows its
  /// balance in coral there instead.
  Map<int, ({String line, String more})> _runsOut(LedgerData data) {
    // Worked out once per ledger snapshot (and language), not on every
    // hover or keystroke: it's months of projection per account.
    final t = context.t;
    if (identical(_runsOutFor, data) && _runsOutWords == t) {
      return _runsOutCache;
    }
    _runsOutFor = data;
    _runsOutWords = t;
    return _runsOutCache = {
      for (final a in _forecastAccounts(data))
        if (forecastBars(data, a, today: today) case final bars)
          if (bars.runsOut case final s?)
            // With late bills counted as due today, the day can be today:
            // "Runs out today", not today's date.
            a.id: (
              line: runsOutSays(t, s.date, dateOnly(today)),
              more: s.date == dateOnly(today)
                  ? s.low == 0
                        ? t.planRunsOutToday
                        : t.planRunsOutTodayBy(_short(a, s.low))
                  : s.low == 0
                  ? t.planRunsOutZero(sayDate(t, s.date))
                  : t.planRunsOutBy(sayDate(t, s.date), _short(a, s.low)),
            ),
    };
  }

  /// In the account's own currency, not the page's.
  static String _short(AccountInfo a, int amount) =>
      formatRounded(amount.abs(), currency: a.currency);

  /// The accounts with Projected Balance bars: banks. A card's forecast,
  /// what will be owed, and a wallet's are in their own headers.
  static List<AccountInfo> _forecastAccounts(LedgerData data) => [
    for (final a in data.openAccounts)
      if (hasForecastBars(a)) a,
  ];

  /// The bank account that runs out first, and the day.
  ({int id, DateTime date})? _firstOut(LedgerData data) {
    ({int id, DateTime date})? first;
    for (final a in _forecastAccounts(data)) {
      final s = forecastBars(data, a, today: today).runsOut;
      if (s != null && (first == null || s.date.isBefore(first.date))) {
        first = (id: a.id, date: s.date);
      }
    }
    return first;
  }

  BarsAhead _ahead(LedgerData data) =>
      BarsAhead.parse(data.prefs[BarsAhead.prefKey], dateOnly(today));

  /// How far the bars look: a view, one for every account, so no undo step
  /// and no toast.
  Future<void> _setAhead(BarsAhead ahead) async {
    setState(() => _bar = null);
    try {
      await db.setPreference(BarsAhead.prefKey, ahead.stored);
    } catch (e) {
      if (mounted) _showFailure(context.t.ledgerCouldntSave, error: e);
    }
    _keysBack();
  }

  /// A bar's sum in place of the transactions; the bar whose sum is shown
  /// already brings them back. The list keeps its filter, search and place
  /// meanwhile, but not a row half typed: that is saved or discarded first.
  void _showBar(AccountInfo account, ForecastBar bar) {
    final b = (account: account.id, from: bar.from, to: bar.to);
    if (_bar == b) return _closeBar();
    if (!_mayLeave()) return;
    setState(() {
      _adding = false;
      _selected = null;
      _bar = b;
    });
    _registerFocus.requestFocus();
  }

  /// ⌘F: the search is over the transactions, so a bar's sum makes way.
  void _find() {
    if (_bar == null) {
      _searchFocus.requestFocus();
      return;
    }
    // The search is back on screen after the next frame.
    setState(() => _bar = null);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _searchFocus.requestFocus(),
    );
  }

  void _closeBar() {
    setState(() => _bar = null);
    _registerFocus.requestFocus();
  }

  /// "Runs out on 09.03" under an account in the sidebar: the account, with
  /// the sum of the days it runs out in.
  void _openRunsOut(LedgerData data, int accountId) {
    final account = data.accounts[accountId];
    if (account == null) return;
    _openAccount(accountId);
    if (_accountId != accountId || _all) return;
    _endReconcile();
    final bars = forecastBars(data, account, today: today);
    final bar = bars.shortBar;
    if (bar == null) return;
    _bar = null;
    _showBar(account, bar);
  }

  LedgerData? _runsOutFor;
  Words? _runsOutWords;
  Map<int, ({String line, String more})> _runsOutCache = const {};

  /// Esc on the new-transaction row: it closes, and ⌘Z works again at
  /// once. The row drops focus on its way out, which left the screen's keys
  /// unreachable until a click.
  Widget _searchBox() => _SearchField(
    controller: _search,
    focusNode: _searchFocus,
    // Ticks belong to what was on screen when they were made (#776).
    onChanged: () => setState(_checked.clear),
    onSubmitted: () => _step(1, fromTop: true),
  );

  /// ↑ and ↓ (and Enter or ↓ in search): the row above or below the
  /// selected one, of those on screen, chosen and scrolled into sight.
  /// With none chosen, or [fromTop], the first (or the last going up).
  void _step(int by, {bool fromTop = false}) {
    final rows = _shown.toList();
    if (rows.isEmpty) return;
    final at = fromTop ? -1 : rows.indexOf(_selected ?? -1);
    final next = at < 0
        ? (by > 0 ? rows.first : rows.last)
        : rows[(at + by).clamp(0, rows.length - 1)];
    setState(() => _selected = next);
    _registerFocus.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _selectedKey.currentContext;
      if (row == null || !row.mounted) return;
      Scrollable.ensureVisible(
        row,
        alignmentPolicy: by > 0
            ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
            : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  void _closeEntry() {
    setState(() => _adding = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _keysBack();
    });
  }

  // ---------- editing ----------

  /// With [confirming], a scheduled row opens to be confirmed: dated today,
  /// the amount selected (bills vary), and Enter confirms.
  /// Split or an account picked in a row's quick Category list (#654): the
  /// row opens in its editor with it chosen there.
  void _editWith(
    RegisterRow r, {
    AccountInfo? transfer,
    bool split = false,
    bool remember = false,
  }) {
    // Another row's editor holding typing isn't thrown away (#654 review).
    if (_editing case final e?) {
      if (e.controller.isDirty()) {
        _showFailure(context.t.ledgerSaveOrDiscard);
        return;
      }
      _cancelEdit();
    }
    _startEdit(
      r.txnId,
      split ? EditField.category : EditField.amount,
      transfer: transfer,
      split: split,
      remember: remember,
    );
  }

  void _startEdit(
    int id,
    EditField field, {
    bool confirming = false,
    AccountInfo? transfer,
    bool split = false,
    bool remember = false,
  }) {
    final row = _rows[id];
    if (row == null) return;
    // The new-transaction row gives way the same way: closed when empty,
    // kept when it holds typing.
    if (_adding && _entry.isDirty()) {
      _showFailure(context.t.ledgerSaveOrDiscard);
      return;
    }
    // Reconciled rows open too: payee, memo and category can still change.
    final controller =
        EntryRowController(
            onSubmit: (draft) => _saveEdit(row, draft, confirming: confirming),
            suggestCategory: (payee, memo) =>
                db.suggestedCategory(payee, row.accountId, memo: memo),
          )
          ..payeeNames = _entry.payeeNames
          ..onProblem = _entryProblem
          ..newCategory = _newCategoryForRow
          ..remembered = ((payee, category, pay) =>
              _rememberedSo(row.accountId, payee, category, pay))
          ..changeLockedAmount = (() => _takesBack(row))
          ..startTransfer = transfer
          ..startSplit = split
          ..startRemember = remember;
    // The popup in the corner would lie over the Cancel and Save of a row
    // near the bottom; ⌘Z still undoes what it said.
    _closeToast();
    setState(() {
      _editing = (
        txnId: id,
        focus: field,
        controller: controller,
        confirming: confirming,
      );
      _selected = id;
      _adding = false;
    });
  }

  /// What changing [r]'s amount, which a reconcile locked, takes back,
  /// as the row says it: that reconcile and every later one of the account,
  /// newest first, so each lock left still matches its statement. Null when
  /// it can't be changed that way: an opening balance, a row locked by
  /// another account's statement, or a transfer reconciled in both.
  String? _takesBack(RegisterRow r) {
    final dates = _reconcilesTaken(r);
    if (dates == null) return null;
    final t = context.t;
    return t.rowsTakesBackReconciles(
      dates.length,
      dates.map((d) => sayDate(t, d)).join(', '),
    );
  }

  /// The statement dates a change to reconciled row [r] would take back,
  /// oldest first ([_takesBack]); null when it can't be changed that way.
  List<DateTime>? _reconcilesTaken(RegisterRow r) {
    final data = _data;
    final on = r.reconciledOn;
    if (data == null ||
        on == null ||
        r.cleared != Cleared.reconciled ||
        r.lockedIn != null ||
        r.kind == RowKind.opening) {
      return null;
    }
    // A transfer (or a split's line) also reconciled in another account
    // stays as it is: one Change… can't take back two accounts' statements
    // (#262).
    if (r.kind != RowKind.simple &&
        data.txns
            .where((x) => x.id == r.txnId)
            .expand((x) => x.entries)
            .any(
              (e) =>
                  e.accountId != r.accountId && e.cleared == Cleared.reconciled,
            )) {
      return null;
    }
    final dates = [
      for (final x in data.reconciliations)
        if (x.accountId == r.accountId && !x.statementDate.isBefore(on))
          x.statementDate,
    ]..sort();
    return dates.isEmpty ? null : dates;
  }

  /// Delete… on a reconciled row (owner, 2026-12-15, #778): says which
  /// reconciles go, then takes them back and deletes the row in one write
  /// and one undo, as Change the amount… does for its amount.
  Future<void> _deleteLocked(RegisterRow r) async {
    final dates = _reconcilesTaken(r);
    if (dates == null || !_bulkMayStart()) return;
    final t = context.t;
    final name = rowPayee(t, r);
    final said = dates.map((d) => sayDate(t, d)).join(', ');
    final go = await showDialog<bool>(
      context: context,
      builder: (_) => _AccountWarning(
        title: t.ledgerDeleteLockedTitle(name),
        lines: [
          (t) => t.ledgerDeleteTakesBack(
            dates.length,
            name,
            sayDate(t, dates.first),
            said,
          ),
        ],
        action: t.ledgerDeleteLockedAction(dates.length),
        danger: true,
      ),
    );
    if (go != true || !mounted) return;
    final TxnSnapshot before;
    var taken = const <ReconcileRecord>[];
    try {
      before = await db.snapshot(r.txnId);
      await db.transaction(() async {
        taken = await db.unreconcileThrough(r.accountId, r.entryId);
        if ((await db.softDeleteMany([r.txnId])).length != 1) {
          throw LockedException(DbProblem.reconciled);
        }
      });
    } catch (e) {
      debugPrint('Deleting a reconciled row failed: $e');
      if (mounted) _showFailure(_lockMessage(r), error: e);
      return;
    }
    if (!mounted) return;
    _clearSelection();
    final label = t.ledgerDeleted(name);
    final back = _putBackOffer(
      r.txnId,
      _openingsToPutBack(r.txnId, before, null),
    );
    final done = taken;
    // By statement, as the warning counts them: one record can hold several.
    final statements = done.fold(0, (n, x) => n + x.statements.length);
    _did(
      label,
      message: [
        label,
        t.ledgerReconcilesTakenBack(statements),
        ...back.said,
      ].join(' · '),
      more: back.more,
      // The row back, then its statements locked again, oldest first.
      undo: () async {
        await db.transaction(() async {
          await db.restoreMany([r.txnId]);
          for (final x in done.reversed) {
            await db.relock(x);
          }
        });
        if (mounted) setState(() => _selected = r.txnId);
      },
      redo: () => db.transaction(() async {
        for (final x in done) {
          await db.unreconcile(x);
        }
        _expect((await db.softDeleteMany([r.txnId])).length == 1);
      }),
    );
  }

  void _startConfirm(RegisterRow r) {
    if (_editing != null) {
      if (_editing!.controller.isDirty()) {
        _showFailure(context.t.ledgerSaveOrDiscard);
        return;
      }
      _cancelEdit();
    }
    _startEdit(r.txnId, EditField.amount, confirming: true);
  }

  void _cancelEdit() {
    final editing = _editing;
    if (editing == null) return;
    setState(() {
      _editing = null;
      _pointed = null;
    });
    _dropEditor(editing);
  }

  /// After an editor closes: the keys go back to the register, and the
  /// row's focus node goes once its widgets no longer hold it.
  void _dropEditor(RegisterEditing editing) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      editing.controller.payeeFocus.dispose();
      if (mounted) _registerFocus.requestFocus();
    });
  }

  Future<String?> _saveEdit(
    RegisterRow row,
    EntryDraft d, {
    bool confirming = false,
  }) async {
    final t = context.t;
    final over = _loaded;
    final before = await db.snapshot(row.txnId);
    final TxnSnapshot after;
    final int? owedId;
    int? made;
    var lineMade = const <({int id, String name})>[];
    Remembered? remembered;
    PayLeft? left;
    var saidBefore = const <String, String?>{};
    var saidAfter = const <String, String?>{};
    // Change the amount… on a reconciled row: the reconciles it takes back,
    // newest first, in the same write as the edit.
    var takenBack = const <ReconcileRecord>[];
    // Made a transfer: the other account's own copy of the money, if its
    // bank file brought it in, becomes the other side (#655).
    TransferJoin? joined;
    // Filed elsewhere, or a split's line is: the payment the row had made is
    // to pay again (#824).
    final BillsOwed owed;
    // A joined transfer moved off its other account: that account's bank
    // row stays there, a row of its own (#659).
    BankSideKept? keptBank;
    // Every Not categorized there is (an English and a Mongolian one).
    final holding = {
      for (final c in _data?.categories ?? const <AccountInfo>[])
        if (isUncategorized(c)) c.id,
    };
    final to = d.counter;
    final joins =
        !confirming &&
        row.kind == RowKind.simple &&
        d.splits == null &&
        d.otherAmount == null &&
        holding.isNotEmpty &&
        to != null &&
        to.isBalanceSheet &&
        to.id != row.accountId;
    try {
      (done: owedId, :owed) = await db.refiling(
        [row.txnId],
        today: today,
        () async {
          made = await _makeCategory(d);
          final split = await _splitParts(d);
          lineMade = split.made;
          if (d.amountUnlocked && d.amount != null && d.amount != row.amount) {
            takenBack = await db.unreconcileThrough(row.accountId, row.entryId);
          }
          final counterId = made ?? d.counter?.id;
          if (!confirming &&
              row.kind == RowKind.transfer &&
              d.splits == null &&
              counterId != null) {
            keptBank = await db.keepBankSide(
              transactionId: row.txnId,
              accountId: row.accountId,
              counterAccountId: counterId,
            );
          }
          final owed = await db.editTransaction(
            transactionId: row.txnId,
            accountId: row.accountId,
            date: d.date,
            time: (at: d.time),
            today: today,
            payee: d.payee,
            memo: d.memo,
            counterAccountId: made ?? d.counter?.id,
            amount: d.amount,
            counterAmount: d.otherAmount,
            confirm: confirming,
            keepOwed: d.keepOwed,
            splits: split.parts,
          );
          if (joins) {
            joined = await db.joinTransferSide(
              transactionId: row.txnId,
              toAccountId: to.id,
              holdingIds: holding,
            );
          }
          // Filed under something else, a paycheck stops being one.
          final category = made ?? d.counter?.id;
          if (row.payScheduleId case final pay?
              when !_isOwnPayday(row) &&
                  category != null &&
                  category != row.categoryId) {
            left = await db.leavePay(
              transactionId: row.txnId,
              accountId: row.accountId,
              scheduleId: pay,
              today: today,
            );
          }
          // Marked as income, or come before it was answered for: asked on
          // the row.
          final income = _data?.income;
          final asked = incomeAsked(_data!, row, today: today).isNotEmpty;
          if (income != null &&
              d.splits == null &&
              (category == income.id || asked && category == null)) {
            saidAfter = asked
                ? {
                    if (confirming || !d.date.isAfter(today))
                      incomeAskKey(row.txnId):
                          incomeSourceAsked(_data!.prefs, row.txnId) ??
                          incomeNoPay,
                  }
                : row.categoryId != category && row.payScheduleId == null ||
                      left != null
                ? _markedIncome(row, income, date: d.date, amount: d.amount)
                : const {};
            saidBefore = await db.sayPreferences(saidAfter);
          }
          // The box under the row: the category remembered for the payee.
          if (d.remember && category != null && d.payee.trim().isNotEmpty) {
            remembered = await db.rememberPayee(
              accountId: row.accountId,
              payee: d.payee,
              categoryId: category,
              payId: d.payId,
            );
          }
          return owed;
        },
      );
    } on LockedException catch (e) {
      return dbProblem(t, e);
    } on DbException catch (e) {
      return t.ledgerCouldntSaveBecause(dbProblem(t, e));
    } catch (e) {
      _entryError = e;
      return t.ledgerCouldntSave;
    }
    // Saved: from here a failure mustn't read as "couldn't save".
    after = await db.snapshot(row.txnId);
    _entry.payeeNames = await db.payeeNames();
    _cancelEdit();
    final name = d.payee.isEmpty ? rowPayee(t, row) : d.payee;
    if (confirming) {
      String money(int v) => formatShort(
        v.abs(),
        currency: _data?.accounts[row.accountId]?.currency ?? Currency.mnt,
      );
      final amount = d.amount ?? row.amount;
      final early = row.date.isAfter(today);
      // A payday confirmed: its schedule's next one, from the plan; a
      // plan's bill confirmed: the plan's next one. Only its own:
      // confirming a bill never touches pay.
      var next = const <int>[];
      var nextBills = const <int>[];
      final schedule = row.payScheduleId;
      final planned = row.planCategoryId;
      if (schedule != null) {
        try {
          next = await db.ensurePaydays(today, only: schedule);
        } catch (e) {
          debugPrint('Scheduling the next payday failed: $e');
        }
      }
      if (planned != null) {
        try {
          nextBills = await db.ensurePlanBills(today, only: planned);
        } catch (e) {
          debugPrint('Scheduling the next bill failed: $e');
        }
      }
      final pair = _alsoCategory(
        [?made, for (final m in lineMade) m.id],
        // One action: the confirm, any rest still owed and the next payday
        // or bill come and go together.
        () => db.transaction(() async {
          await db.dropPaydays(next);
          await db.dropPlanBills(nextBills);
          await owed.undo();
          await db.sayPreferences(saidBefore);
          await db.restoreSnapshot(before);
          if (owedId case final id?) {
            _expect((await db.softDeleteMany([id])).length == 1);
          }
        }),
        () => db.transaction(() async {
          await db.restoreSnapshot(after);
          await db.sayPreferences(saidAfter);
          if (owedId case final id?) await db.restoreMany([id]);
          await owed.redo();
          if (schedule != null) await db.bringBackPaydays(next, schedule);
          if (planned != null) {
            await db.bringBackPlanBills(nextBills, planned);
          }
        }),
      );
      // Under an estimate is the direction that hurts: said once, here.
      final under = row.estimate == null || amount >= row.estimate!
          ? null
          : row.estimate! - amount;
      final when = early ? 'early' : 'other';
      _did(
        t.ledgerConfirmed(name),
        undo: pair.undo,
        redo: pair.redo,
        message: [
          // What's still owed, or else the plan when it wasn't what happened.
          if (owedId == null && amount != row.amount)
            t.ledgerConfirmedAmountPlanned(
              when,
              name,
              money(amount),
              money(row.amount),
            )
          else
            t.ledgerConfirmedAmount(when, name, money(amount)),
          if (owedId != null)
            t.ledgerStillOwed(money(row.amount - amount), sayDate(t, row.date)),
          // The date, whenever it isn't the one planned.
          if (d.date != row.date)
            d.date == today
                ? t.ledgerPostedToday(sayDate(t, today))
                : t.ledgerPostedOn(sayDate(t, d.date)),
          if (under != null) t.ledgerUnderEstimate(money(under)),
        ].join(' · '),
      );
      _light(row.txnId);
      return null;
    }
    final nowScheduled = !row.scheduled && d.date.isAfter(today);
    final taken = takenBack;
    final gone = left;
    final join = joined;
    final bankKept = keptBank;
    final rowPair = _alsoCategory(
      [?made, for (final m in lineMade) m.id, ?bankKept?.madeCategory],
      // The row as it was, then its statements locked again, oldest first.
      () => db.transaction(() async {
        await owed.undo();
        if (join != null) await db.undoTransferJoin(join);
        if (bankKept != null) await db.undoKeepBankSide(bankKept);
        await db.restoreSnapshot(before);
        await db.sayPreferences(saidBefore);
        if (gone != null) await db.undoLeavePay(gone);
        for (final r in taken.reversed) {
          await db.relock(r);
        }
      }),
      () => db.transaction(() async {
        for (final r in taken) {
          await db.unreconcile(r);
        }
        await db.restoreSnapshot(after);
        await db.sayPreferences(saidAfter);
        if (join != null) await db.redoTransferJoin(join);
        if (bankKept != null) await db.redoKeepBankSide(bankKept);
        if (gone != null) await db.redoLeavePay(gone);
        await owed.redo();
      }),
    );
    final pair = _alsoRemember(remembered, rowPair.undo, rowPair.redo);
    final kept = remembered == null ? null : _rememberedWords(remembered!);
    // A new amount on a row taken out of an opening balance (#260). When
    // the remember offer has the button, the line still says it.
    final back = _putBackOffer(
      row.txnId,
      _openingsToPutBack(row.txnId, before, after),
    );
    // Made a transfer to an account whose opening balance already counts it:
    // offered as for one that's typed (#890, the owner's pick, 2026-12-26).
    // The row's own account was asked about when the row came in, and so was
    // a bank row there that this one joined.
    final held =
        joined == null &&
            !row.scheduled &&
            to != null &&
            to.isBalanceSheet &&
            to.id != row.accountId &&
            to.id != row.otherAccountId &&
            d.splits == null &&
            !d.date.isAfter(today) &&
            _data?.openingTook(to.id, row.txnId) == null
        ? _data?.openingHolding(to.id, d.date, time: d.time)
        : null;
    // Its time corrected to before the opening balance was typed (#909): it
    // is in that balance after all, and offered as a new row is.
    final heldHere =
        held == null &&
            !row.scheduled &&
            d.time != row.time &&
            dateOnly(d.date) == dateOnly(row.date) &&
            _data?.openingTook(row.accountId, row.txnId) == null &&
            _data?.openingHolding(row.accountId, row.date, time: row.time) ==
                null
        ? _data?.openingHolding(row.accountId, d.date, time: d.time)
        : null;
    final also = billsOwedWords(t, _data, owed);
    _did(
      t.ledgerEdited(name),
      undo: pair.undo,
      redo: pair.redo,
      detail: kept == null ? null : d.payee,
      // The opening balance first, since the popup says it: the payee's
      // other rows can still be filed from Payees.
      more: held != null
          ? (
              label: t.ledgerTakeOutOfOpening,
              onTap: () => _takeOutOfOpening(d.date, [
                (
                  accountId: to!.id,
                  amount: _onAccount(after, to.id),
                  opening: held,
                ),
              ], row.txnId),
            )
          : heldHere != null
          ? (
              label: t.ledgerTakeOutOfOpening,
              onTap: () => _takeOutOfOpening(d.date, [
                (
                  accountId: row.accountId,
                  amount: _onAccount(after, row.accountId),
                  opening: heldHere,
                ),
              ], row.txnId),
            )
          : kept?.more ?? back.more,
      // Whole clauses joined by " · ", as every toast is.
      message: [
        nowScheduled
            ? t.ledgerMovedToFuture(sayFullDate(t, d.date))
            : t.ledgerChangesSaved,
        if (made != null) t.ledgerNewCategory(d.newCategory!),
        for (final m in lineMade) t.ledgerNewCategory(m.name),
        if (kept != null) kept.said,
        if (taken.isNotEmpty)
          t.ledgerReconcilesTakenBack(
            taken.fold(0, (n, x) => n + x.statements.length),
          ),
        if (join != null) t.ledgerJoinedSide(to!.name),
        if (bankKept != null)
          t.ledgerKeptBankRow(
            _data?.accounts[row.otherAccountId]?.name ?? rowPayee(t, row),
          ),
        ...also,
        ...back.said,
        if (held != null)
          t.ledgerOpeningOfCountsIt(
            to!.name,
            _accountMoney(to.id, held.amount),
            sayDate(t, held.date),
          ),
        if (heldHere != null)
          t.ledgerOpeningOfCountsIt(
            _data?.accounts[row.accountId]?.name ?? '',
            _accountMoney(row.accountId, heldHere.amount),
            sayDate(t, heldHere.date),
          ),
      ].join(' · '),
    );
    _light(row.txnId);
    // Now in a bill's category, or for its amount: it may pay the bill.
    if (!row.scheduled && !nowScheduled) _settleTyped({row.txnId}, over, owed);
    return null;
  }

  /// Lights row [txnId] in gold ([_lit]) and brings it into sight, if the
  /// register lists it at all. The fade starts when the row is first drawn,
  /// so a slow reload never eats its bright moment.
  void _light(int txnId) {
    if (!mounted) return;
    _litFade.stop();
    _litFade.value = 0;
    _litLooks = 0;
    _litJumps = 0;
    setState(() => _lit = txnId);
  }

  /// Puts the gold out: Undo and Redo never light (#546).
  void _unlight() {
    if (!mounted || _lit == null) return;
    _litFade.stop();
    setState(() => _lit = null);
  }

  /// How often the lit row has been looked for and jumped toward: a row
  /// not drawn within 60 frames (a tab, chip or search hides it) is let go,
  /// and the list is jumped at most 8 times.
  var _litLooks = 0;
  var _litJumps = 0;
  var _litLooking = false;

  /// After a frame with a row lit and not yet fading: once the row is drawn,
  /// the fade starts and the row is brought into sight; a row listed but not
  /// built yet (far down) is jumped near, and looked for again after the
  /// next frame. Done with frames, not timers.
  void _lookForLit() {
    if (_lit == null || _litLooking || _litFade.value > 0) return;
    _litLooking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _litLooking = false;
      final txnId = _lit;
      if (!mounted || txnId == null || _litFade.value > 0) return;
      final row = _litKey.currentContext;
      if (row != null && row.mounted) {
        _litFade.forward(from: 0);
        unawaited(_bringLitIntoSight(txnId));
        return;
      }
      if (++_litLooks > 60) {
        _unlight();
        return;
      }
      // Listed but not built: jump near where it is among the rows, which
      // draws another frame.
      if (_litPlace case [final at, final of] when of > 0 && _litJumps < 8) {
        if (_registerList() case final list?) {
          _litJumps++;
          list.jumpTo(list.maxScrollExtent * at / of);
          // Look again after the next frame: a jump redraws only the list,
          // not this screen, and one that moved nothing draws no frame at
          // all, which left the row lit for good.
          _lookForLit();
          WidgetsBinding.instance.scheduleFrame();
        }
      }
    });
  }

  /// Below the window, the row's foot comes up to the bottom; above it, its
  /// top down to the top. Already in sight, nothing moves.
  Future<void> _bringLitIntoSight(int txnId) async {
    final glide = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 250);
    for (final policy in const [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      final at = _litKey.currentContext;
      if (!mounted || _lit != txnId || at == null || !at.mounted) return;
      await Scrollable.ensureVisible(
        at,
        alignmentPolicy: policy,
        duration: glide,
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// The register's list of rows, while one is on screen.
  ScrollPosition? _registerList() =>
      _registerScroll.hasClients ? _registerScroll.position : null;

  // ---------- reconcile ----------

  void _startReconcile(LedgerData data, AccountInfo account) {
    if (_adding && _entry.isDirty()) {
      _showFailure(context.t.ledgerSaveOrDiscard);
      return;
    }
    if (_editing != null) {
      if (_editing!.controller.isDirty()) {
        _showFailure(context.t.ledgerSaveOrDiscard);
        return;
      }
      _cancelEdit();
    }
    _reconcile?.dispose();
    final session = ReconcileSession(
      accountId: account.id,
      owed: account.isOwed,
      today: today,
      currency: account.currency,
    );
    // The register shows rows through the statement date as it's typed.
    session.date.addListener(() {
      if (mounted && _reconcile == session) setState(() {});
    });
    setState(() {
      _reconcile = session;
      _bar = null;
      _selected = null;
      _adding = false;
    });
    // The register holds focus, so the field's autofocus wouldn't take it.
    // The bank's number is what comes next.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_reconcile == session) session.balanceFocus.requestFocus();
    });
  }

  // ---------- counting cash (#119) ----------

  void _startCount(AccountInfo account) {
    if (_adding && _entry.isDirty()) {
      _showFailure(context.t.ledgerSaveOrDiscard);
      return;
    }
    if (_editing != null) {
      if (_editing!.controller.isDirty()) {
        _showFailure(context.t.ledgerSaveOrDiscard);
        return;
      }
      _cancelEdit();
    }
    _count?.dispose();
    final session = CountSession(
      accountId: account.id,
      today: today,
      currency: account.currency,
    );
    setState(() {
      _count = session;
      _selected = null;
      _adding = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_count == session) session.countedFocus.requestFocus();
    });
  }

  Set<int> _cashIds(LedgerData data) => {
    for (final a in data.balanceSheetAccounts)
      if (a.isCash) a.id,
  };

  void _endCount() {
    final s = _count;
    if (s == null) return;
    setState(() => _count = null);
    _registerFocus.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) => s.dispose());
  }

  /// What [accountId]'s rows hold through [day]: what a count that day is
  /// measured against.
  int _rowsThrough(LedgerData data, int accountId, DateTime day) => data
      .registerFor(accountId)
      .posted
      .where((r) => !r.date.isAfter(day))
      .fold(0, (sum, r) => sum + r.amount);

  /// The newest count of [accountId]: its day and what was counted.
  ({DateTime date, int counted})? _lastCount(LedgerData data, int accountId) =>
      data.lastCount(accountId);

  /// The categories a count's difference can go to: spending first, then
  /// Income (money found), in the account's currency.
  List<AccountInfo> _countCategories(LedgerData data, AccountInfo account) {
    final all = data.categories.where(
      (c) =>
          !c.archived &&
          !isUncategorized(c) &&
          categoryTakes(c, account.currency),
    );
    // Not categorized first, so a pick can be taken back.
    final holding = data.categories.where(isUncategorized).firstOrNull;
    return [
      ?holding,
      ...all.where((c) => !c.isIncome),
      ...all.where((c) => c.isIncome),
    ];
  }

  /// Enter pressed twice before the first save is written saves once.
  bool _savingCount = false;

  Future<void> _saveCount(LedgerData data, AccountInfo account) async {
    final s = _count;
    if (s == null || _savingCount) return;
    final t = context.t;
    final counted = s.countedAmount;
    final day = parseRowDate(s.date.text, today);
    if (counted == null) {
      _showFailure(t.countNeedsAmount);
      s.countedFocus.requestFocus();
      return;
    }
    if (day == null || day.isAfter(today)) {
      s.dateFocus.requestFocus();
      return;
    }
    final ({int id, int difference, int? openingId}) saved;
    int? madeHolding;
    _savingCount = true;
    try {
      final into =
          s.categoryId ??
          _uncategorizedId(data) ??
          (madeHolding = await db.createCategory(
            t.importUncategorized,
            // The counted account's budget, the one that's open (#675).
            budget: _openBudget,
          ));
      // The popup says what was saved, not what the panel last showed.
      saved = await db.postCount(
        accountId: account.id,
        date: day,
        counted: counted,
        categoryId: into,
      );
    } catch (e) {
      debugPrint('Saving a count failed: $e');
      if (mounted) _showFailure(t.ledgerCouldntSave, error: e);
      return;
    } finally {
      _savingCount = false;
    }
    if (!mounted) return;
    final diff = saved.difference;
    final categoryName =
        data.accounts[s.categoryId]?.name ?? t.importUncategorized;
    final label = saved.openingId != null
        ? t.countSavedOpening(account.name, _accountMoney(account.id, diff))
        : diff == 0
        ? t.countSavedMatch(account.name)
        : t.countSaved(
            account.name,
            diff > 0
                ? '+${_accountMoney(account.id, diff)}'
                : _accountMoney(account.id, diff),
            categoryName,
          );
    _endCount();
    _light(saved.id);
    final rows = [saved.id, ?saved.openingId];
    _did(
      label,
      undo: () => db.transaction(() async {
        _expect((await db.softDeleteMany(rows)).length == rows.length);
        if (madeHolding case final c?) await db.deleteEmptyAccount(c);
      }),
      redo: () => db.transaction(() async {
        if (madeHolding case final c?) {
          await db.undeleteAccount(DeletedAccount(c, const []));
        }
        await db.restoreMany(rows);
      }),
    );
  }

  void _endReconcile() {
    final s = _reconcile;
    if (s == null) return;
    setState(() => _reconcile = null);
    _registerFocus.requestFocus();
    // The panel's fields still hold the controllers until this frame ends.
    WidgetsBinding.instance.addPostFrameCallback((_) => s.dispose());
  }

  ReconcileCheck _reconcileCheck(LedgerData data, AccountSummary summary) {
    final t = context.t;
    final s = _reconcile!;
    final date = parseRowDate(s.date.text, today);
    final last = summary.reconciledOn;
    final problem = date == null
        // The form to type, so numeric in both languages.
        ? t.ledgerTypeADate(shortDate(today))
        : date.isAfter(today)
        ? t.ledgerStatementAfterToday
        : last != null && date.isBefore(last)
        ? t.ledgerAlreadyReconciled(sayDate(t, last))
        : null;
    final cleared = data.clearedThrough(s.accountId, date ?? today);
    final statement = s.statementBalance;
    return (
      date: date,
      dateProblem: problem,
      statement: statement,
      cleared: cleared.balance,
      toLock: cleared.toLock,
      hint: date == null || statement == null
          ? null
          : data.reconcileHint(s.accountId, date, statement - cleared.balance),
    );
  }

  /// With [adjust], a difference is posted as a "Reconcile adjustment" first.
  Future<void> _lockReconcile(
    AccountInfo account,
    ReconcileCheck c, {
    bool adjust = false,
  }) async {
    final t = context.t;
    final s = _reconcile;
    if (s == null || _locking || c.date == null || c.statement == null) return;
    final ReconcileRecord done;
    _locking = true;
    try {
      done = await db.reconcile(
        accountId: s.accountId,
        statementDate: c.date!,
        today: today,
        balance: c.statement!,
        adjust: adjust,
      );
    } on ReconcileMismatchException {
      _showFailure(t.ledgerClearedRowsChanged);
      return;
    } on ReconcileDateException catch (e) {
      _showFailure(dbProblem(t, e));
      return;
    } finally {
      _locking = false;
    }
    _endReconcile();
    final n = done.entryIds.length - (done.adjustmentTxnId == null ? 0 : 1);
    final off = c.statement! - c.cleared;
    final shownOff = account.isOwed ? -off : off;
    final label = t.ledgerReconciledThrough(account.name, sayDate(t, c.date!));
    _did(
      label,
      undo: () => db.unreconcile(done),
      redo: () => db.relock(done),
      message: [
        label,
        if (n != 0) t.ledgerLocked(n),
        if (done.adjustmentTxnId != null)
          t.ledgerAdjustmentAdded(
            formatShort(shownOff.abs(), currency: account.currency),
          ),
      ].join(' · '),
    );
  }

  // ---------- actions ----------

  Future<void> _toggleCleared(RegisterRow r) async {
    // A statement holds it: said, not silently ignored.
    if (r.cleared == Cleared.reconciled) {
      _showFailure(context.t.ledgerCantUnclearReconciled);
      return;
    }
    final next = r.cleared == Cleared.uncleared
        ? Cleared.cleared
        : Cleared.uncleared;
    final previous = await db.setClearedMany({r.entryId: next});
    if (previous.isEmpty) return;
    // The symbol changing is the confirmation; no toast.
    if (!mounted) return;
    _did(
      next == Cleared.cleared
          ? context.t.ledgerMarkedCleared(rowPayee(context.t, r))
          : context.t.ledgerMarkedUncleared(rowPayee(context.t, r)),
      undo: () async => _expect(
        (await db.setClearedMany(previous)).length == previous.length,
      ),
      redo: () async =>
          _expect((await db.setClearedMany({r.entryId: next})).length == 1),
      toast: false,
    );
  }

  String _lockMessage(RegisterRow r) => r.lockedIn != null
      ? context.t.ledgerCantDeleteTransfer(r.lockedIn!)
      : context.t.ledgerCantDeleteReconciled;

  /// Rows being deleted: a second fast click on Delete finds its row here
  /// and does nothing, so one delete is one undo (#141).
  final _deleting = <int>{};

  Future<void> _delete(RegisterRow r) async {
    if (!_deleting.add(r.txnId)) return;
    final TxnSnapshot before;
    final List<int> deleted;
    try {
      before = await db.snapshot(r.txnId);
      deleted = await db.softDeleteMany([r.txnId]);
    } finally {
      _deleting.remove(r.txnId);
    }
    if (!mounted) return;
    if (deleted.isEmpty) {
      _showFailure(_lockMessage(r));
      return;
    }
    _clearSelection();
    final label = context.t.ledgerDeleted(rowPayee(context.t, r));
    // Taken out of an opening balance: offered to go back in (#260).
    final back = _putBackOffer(
      r.txnId,
      _openingsToPutBack(r.txnId, before, null),
    );
    _did(
      label,
      message: back.said.isEmpty ? null : [label, ...back.said].join(' · '),
      more: back.more,
      undo: () async {
        await db.restoreMany(deleted);
        if (mounted) setState(() => _selected = r.txnId);
      },
      redo: () async =>
          _expect((await db.softDeleteMany(deleted)).length == deleted.length),
    );
  }

  // ---------- bulk actions (#776) ----------

  /// The rows ticked for Bulk actions, by transaction, in the view they
  /// were ticked in ([_checkedView]): another account or All accounts
  /// starts with none.
  final _checked = <int>{};
  int? _checkedView;
  int? _checkAnchor;

  int get _view => _all ? -1 : (_accountId ?? -2);

  /// The ticks, dropped once another view is on screen: coming back to an
  /// account starts with none too.
  Set<int> get _checkedHere {
    if (_checkedView != _view) {
      _checked.clear();
      _checkAnchor = null;
      _checkedView = _view;
    }
    return _checked;
  }

  /// An editor open on a ticked row would put back what a bulk action
  /// changed: it closes first, or with changes says how to save or cancel.
  bool _bulkMayStart() {
    final e = _editing;
    if (e == null) return true;
    if (e.controller.isDirty()) {
      _showFailure(context.t.ledgerSaveOrDiscard);
      return false;
    }
    _cancelEdit();
    return true;
  }

  void _check(List<int> ids, bool on, int? anchor) => setState(() {
    _checkedHere;
    on ? _checked.addAll(ids) : _checked.removeAll(ids);
    _checkAnchor = anchor ?? _checkAnchor;
  });

  void _uncheckAll() => setState(() {
    _checked.clear();
    _checkAnchor = null;
  });

  /// "3 transactions deleted · 1 reconciled transaction kept".
  String _bulkSaid(String done, List<String> also) =>
      [done, ...also].join(' · ');

  Future<void> _bulkCleared(List<RegisterRow> rows, Cleared to) async {
    if (!_bulkMayStart()) return;
    final t = context.t;
    final next = {
      for (final r in rows)
        if (r.cleared != Cleared.reconciled) r.entryId: to,
    };
    final previous = await db.setClearedMany(next);
    if (!mounted || previous.isEmpty) return;
    _uncheckAll();
    final label = to == Cleared.cleared
        ? t.ledgerBulkCleared(previous.length)
        : t.ledgerBulkUncleared(previous.length);
    _did(
      label,
      // All or none: a row changed since stops the whole undo or redo.
      undo: () => db.transaction(
        () async => _expect(
          (await db.setClearedMany(previous)).length == previous.length,
        ),
      ),
      redo: () => db.transaction(
        () async => _expect(
          (await db.setClearedMany({for (final id in previous.keys) id: to}))
                  .length ==
              previous.length,
        ),
      ),
    );
  }

  /// Whether row [r] was taken out of an opening balance, so a bulk Delete
  /// leaves it for its own Delete and the offer to put it back.
  bool _deletedAlone(RegisterRow r) {
    final data = _data;
    if (data == null) return false;
    return data.accounts.keys.any((a) => data.openingTook(a, r.txnId) != null);
  }

  Future<void> _bulkDelete(List<RegisterRow> rows, int left) async {
    if (!_bulkMayStart()) return;
    final t = context.t;
    // One row: as its own Delete, with its offers.
    if (rows.length == 1 && left == 0) {
      _uncheckAll();
      return _delete(rows.single);
    }
    // One taken out of an opening balance is deleted on its own, where the
    // popup offers to put it back (#260); here it would leave the balance
    // off without a word.
    final alone = rows.where(_deletedAlone).toList();
    if (alone.length == rows.length) {
      _showFailure(t.ledgerBulkKeptOpening(alone.length));
      return;
    }
    final ids = {
      for (final r in rows)
        if (!alone.contains(r)) r.txnId,
    };
    _deleting.addAll(ids);
    final List<int> deleted;
    try {
      deleted = await db.softDeleteMany(ids);
    } finally {
      _deleting.removeAll(ids);
    }
    if (!mounted) return;
    final kept = left + rows.length - alone.length - deleted.length;
    if (deleted.isEmpty) {
      _showFailure(t.ledgerCantDeleteReconciled);
      return;
    }
    _uncheckAll();
    _clearSelection();
    final label = t.ledgerBulkDeleted(deleted.length);
    _did(
      label,
      message: _bulkSaid(label, [
        if (kept > 0) t.ledgerBulkKeptReconciled(kept),
        if (alone.isNotEmpty) t.ledgerBulkKeptOpening(alone.length),
      ]),
      undo: () => db.restoreMany(deleted),
      // All or none: one reconciled since stops the whole redo.
      redo: () => db.transaction(
        () async => _expect(
          (await db.softDeleteMany(deleted)).length == deleted.length,
        ),
      ),
    );
  }

  Future<void> _bulkCategory(
    List<RegisterRow> rows,
    AccountInfo c,
    int left,
  ) async {
    if (!_bulkMayStart()) return;
    final t = context.t;
    final over = _loaded;
    // By account: a category is set on one account's side of each row.
    final byAccount = <int, List<int>>{};
    for (final r in rows) {
      (byAccount[r.accountId] ??= []).add(r.txnId);
    }
    final previous = <int, Map<int, int>>{};
    final leftPay = <PayLeft>[];
    final saidAfter = <String, String?>{};
    var saidBefore = const <String, String?>{};
    final BillsOwed owed;
    try {
      (done: _, :owed) = await db.refiling(
        [for (final r in rows) r.txnId],
        today: today,
        () async {
          for (final MapEntry(key: account, value: ids) in byAccount.entries) {
            previous[account] = await db.setCategoryMany(
              transactionIds: ids,
              accountId: account,
              categoryId: c.id,
            );
          }
          // A paycheck filed elsewhere is no longer that pay's, as for one row.
          for (final r in rows) {
            if (_isOwnPayday(r) ||
                r.payScheduleId == null ||
                !(previous[r.accountId]?.containsKey(r.txnId) ?? false)) {
              continue;
            }
            leftPay.add(
              await db.leavePay(
                transactionId: r.txnId,
                accountId: r.accountId,
                scheduleId: r.payScheduleId!,
                today: today,
              ),
            );
          }
          for (final r in rows) {
            if (_isOwnPayday(r) ||
                !(previous[r.accountId]?.containsKey(r.txnId) ?? false)) {
              continue;
            }
            saidAfter.addAll(_markedIncome(r, c));
          }
          saidBefore = await db.sayPreferences(saidAfter);
        },
      );
    } catch (e) {
      debugPrint('Filing rows failed: $e');
      if (mounted) _showFailure(t.ledgerCouldntChangeCategory, error: e);
      return;
    }
    if (!mounted) return;
    final changed = previous.values.fold(0, (n, m) => n + m.length);
    if (changed == 0) {
      _uncheckAll();
      return;
    }
    _uncheckAll();
    final label = t.ledgerBulkFiled(changed, c.name);
    final also = billsOwedWords(t, _data, owed);
    _did(
      label,
      message: _bulkSaid(label, [
        if (left > 0) t.ledgerBulkKeptSplits(left),
        ...also,
      ]),
      undo: () => db.transaction(() async {
        await owed.undo();
        for (final MapEntry(key: account, value: before) in previous.entries) {
          _expect(
            (await db.restoreCategories(before, account)).length ==
                before.length,
          );
        }
        for (final gone in leftPay.reversed) {
          await db.undoLeavePay(gone);
        }
        await db.sayPreferences(saidBefore);
      }),
      redo: () => db.transaction(() async {
        for (final MapEntry(key: account, value: before) in previous.entries) {
          _expect(
            (await db.setCategoryMany(
                  transactionIds: before.keys,
                  accountId: account,
                  categoryId: c.id,
                )).length ==
                before.length,
          );
        }
        for (final gone in leftPay) {
          await db.redoLeavePay(gone);
        }
        await db.sayPreferences(saidAfter);
        await owed.redo();
      }),
    );
    // Filed under a bill's category: they pay the bill.
    _settleTyped(
      {
        for (final r in rows)
          if (!r.scheduled) r.txnId,
      },
      over,
      owed,
    );
  }

  Future<void> _bulkMove(
    LedgerData data,
    List<RegisterRow> rows,
    AccountInfo to,
    int left,
  ) async {
    if (!_bulkMayStart()) return;
    final t = context.t;
    final done = <MoveRecord>[];
    var couldnt = 0;
    var wasCleared = false;
    Object? failed;
    for (final r in rows) {
      final from = data.accounts[r.accountId];
      // Already there (All accounts): nothing to move, nothing to say.
      if (from == null || from.id == to.id) continue;
      try {
        done.add(
          await db.moveToAccount(
            transactionId: r.txnId,
            fromAccountId: from.id,
            toAccountId: to.id,
          ),
        );
        if (r.cleared != Cleared.uncleared) wasCleared = true;
      } on LockedException {
        couldnt++;
      } on NotFoundException {
        couldnt++;
      } catch (e) {
        // A real failure stops the moves; what was done keeps its undo.
        debugPrint('Move failed: $e');
        failed = e;
        break;
      }
    }
    if (!mounted) return;
    if (done.isEmpty) {
      _showFailure(t.ledgerCouldntMove, error: failed);
      return;
    }
    _uncheckAll();
    _clearSelection();
    final label = t.ledgerBulkMoved(done.length, to.name);
    _did(
      label,
      message: _bulkSaid(label, [
        // As one row's move says: what was cleared here isn't there.
        if (wasCleared) t.ledgerUnclearedThere,
        // Reconciled, an opening balance, or already there.
        if (couldnt + left > 0) t.ledgerBulkCouldntMove(couldnt + left),
      ]),
      undo: () => db.transaction(() async {
        for (final m in done.reversed) {
          await db.undoMove(m);
        }
      }),
      redo: () => db.transaction(() async {
        for (final m in done) {
          await db.redoMove(m);
        }
      }),
      more: (
        label: t.ledgerShowMoved,
        onTap: () => _showIn(to.id, done.first.transactionId),
      ),
    );
    if (failed != null) _showFailure(t.ledgerCouldntMove, error: failed);
  }

  /// Outlines [found], the row a bill's "Already in this account" line names,
  /// and scrolls just far enough to see it: it can be a screen or more down
  /// the list, where rows aren't built until they're near.
  Future<void> _pointTo(RegisterRow found) async {
    setState(() => _pointed = found.txnId);
    final open = _selectedKey.currentContext;
    final position = open == null ? null : Scrollable.maybeOf(open)?.position;
    if (position == null) return;
    for (var i = 0; i < 60; i++) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || _pointed != found.txnId) return;
      final row = _pointedKey.currentContext;
      if (row != null && row.mounted) {
        await Scrollable.ensureVisible(
          row,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        );
        return;
      }
      if (position.pixels >= position.maxScrollExtent) return;
      final next = position.pixels + position.viewportDimension * 0.8;
      position.jumpTo(
        next > position.maxScrollExtent ? position.maxScrollExtent : next,
      );
    }
  }

  /// The bills rows already in may have paid ([billPayments]).
  Map<int, BillPayment> _payments(LedgerData data) =>
      billPayments(data, today, uncategorizedId: _uncategorizedId(data));

  /// Ties [p]'s row to its bill (ADR 0004, "A bill paid another way"):
  /// the row is that bill paid, and the bill goes, or with [keepRest]
  /// stays scheduled for what's still to pay; with [bills] over one, the
  /// bills after it are paid with it. The plan's next bill is scheduled
  /// as a confirm would. Returns the undo, the redo and what the popup
  /// says, or null when it couldn't be written (the failure is shown).
  Future<_Tie?> _tieBill(
    BillPayment p, {
    bool keepRest = false,
    int bills = 1,
  }) async {
    final t = context.t;
    final bill = p.bill, found = p.row;
    final planned = bill.planCategoryId;
    // A split is that bill only with a line in its category.
    final tie = planned != null && billTiesRow(found, planned);
    final paidPart = billPaidPart(p);
    final short = bill.amount.abs() - paidPart.abs();
    final rest = keepRest && short > 0 && bill.kind == RowKind.simple
        ? bill.amount + paidPart.abs()
        : null;
    // The bill's "No" answers: gone with the bill; with the rest kept, a
    // row not tied to a plan is kept off it there, so it can't pay the
    // rest too.
    final notItKey = billNotItKey(bill.txnId);
    final prefs = _data?.prefs ?? const <String, String>{};
    final notItBefore = prefs[notItKey];
    final notIt = rest == null
        ? null
        : tie
        ? notItBefore
        : {...billNotIt(prefs, bill.txnId), found.txnId}.join(',');
    final TxnSnapshot billBefore, billAfter;
    final int? tiedBefore = found.planCategoryId;
    final ({
      List<int> made,
      List<int> skipped,
      Map<String, String> wrote,
      Map<int, int> filed,
      DateTime? next,
      bool onRow,
    })
    done;
    try {
      billBefore = await db.snapshot(bill.txnId);
      done = await db.payBill(
        billId: bill.txnId,
        billAccountId: bill.accountId,
        foundId: found.txnId,
        today: today,
        planCategoryId: planned,
        tie: tie,
        rest: rest,
        notIt: notIt,
        bills: bills,
        file: billFoundByAmount(p)
            ? (accountId: found.accountId, from: found.categoryId!)
            : null,
      );
      billAfter = await db.snapshot(bill.txnId);
    } on DbException catch (e) {
      if (mounted) _showFailure(t.ledgerCouldntSaveBecause(dbProblem(t, e)));
      return null;
    } catch (e) {
      if (mounted) _showFailure(t.ledgerCouldntSave, error: e);
      return null;
    }
    final nextDue = done.next;
    final name = rowPayee(t, bill);
    final String message;
    if (rest != null) {
      message = t.ledgerBillRest(
        name,
        formatShort(rest.abs(), currency: bill.currency),
        sayDate(t, bill.date),
      );
    } else if (bills > 1 && nextDue != null) {
      message = t.ledgerBillsPaidNext(bills, name, sayDate(t, nextDue));
    } else if (nextDue != null) {
      message = t.ledgerBillPaidNext(name, sayDate(t, nextDue));
    } else {
      message = t.ledgerBillPaidOnly(name);
    }
    // Bills scheduled before and skipped with this one come back on undo.
    final hadSkipped = [
      for (final id in done.skipped)
        if (!done.made.contains(id)) id,
    ];
    return _Tie(
      message: message,
      undo: () => db.transaction(() async {
        await db.dropPlanBills(done.made);
        if (hadSkipped.isNotEmpty) await db.restoreMany(hadSkipped);
        // Only its tie: whatever was done to the row since stays.
        if (done.onRow) await db.setPlanBill(found.txnId, tiedBefore);
        if (done.filed.isNotEmpty) {
          await db.restoreCategories(done.filed, found.accountId);
        }
        await db.restoreSnapshot(billBefore);
        await db.setPreference(notItKey, notItBefore);
        for (final k in done.wrote.keys) {
          await db.setPreference(k, null);
        }
      }),
      redo: () => db.transaction(() async {
        await db.restoreSnapshot(billAfter);
        if (done.onRow) await db.setPlanBill(found.txnId, planned);
        if (done.filed.isNotEmpty && planned != null) {
          await db.setCategoryMany(
            transactionIds: done.filed.keys,
            accountId: found.accountId,
            categoryId: planned,
            onlyFrom: done.filed.values.first,
          );
        }
        if (planned != null) await db.bringBackPlanBills(done.made, planned);
        if (done.skipped.isNotEmpty) await db.softDeleteMany(done.skipped);
        await db.setPreference(notItKey, notIt);
        for (final e in done.wrote.entries) {
          await db.setPreference(e.key, e.value);
        }
      }),
    );
  }

  /// [p]'s row paid its bill, as the person said: one action, with undo.
  /// From the bill's own line ([close]), the bill open to confirm closes;
  /// from a save, whatever is open is left as it is.
  Future<void> _billPaid(
    BillPayment p, {
    bool keepRest = false,
    int bills = 1,
    bool close = true,
    List<String> also = const [],
  }) async {
    final tied = await _tieBill(p, keepRest: keepRest, bills: bills);
    if (tied == null || !mounted) return;
    if (close) {
      _cancelEdit();
      _clearSelection();
    }
    _did(
      tied.message,
      message: [tied.message, ...also].join(' · '),
      undo: tied.undo,
      redo: tied.redo,
    );
  }

  /// The bills one save paid without asking: one action, one undo.
  /// [also] is what the save itself said of payments due again.
  Future<void> _billsPaid(
    List<BillPayment> paid, {
    List<String> also = const [],
  }) async {
    if (paid.isEmpty) return;
    if (paid.length == 1) {
      return _billPaid(paid.single, close: false, also: also);
    }
    final t = context.t;
    final done = <_Tie>[];
    final names = <String>[];
    for (final p in paid) {
      if (!mounted) break;
      final tied = await _tieBill(p);
      if (tied == null) continue;
      done.add(tied);
      names.add(rowPayee(t, p.bill));
    }
    if (done.isEmpty || !mounted) return;
    final label = switch (names) {
      [_] => done.single.message,
      [final first, final second] => t.ledgerTwoBillsPaid(first, second),
      _ => t.ledgerBillsPaidCount(names.length),
    };
    _did(
      label,
      message: [label, ...also].join(' · '),
      undo: () => db.transaction(() async {
        for (final tie in done.reversed) {
          await tie.undo();
        }
      }),
      redo: () => db.transaction(() async {
        for (final tie in done) {
          await tie.redo();
        }
      }),
    );
  }

  /// Yes on "Paid on 10.13?": a row near its bill paid it; one that isn't
  /// is asked about first.
  Future<void> _answerPaid(BillPayment p) async {
    if (p.fit == BillFit.paid) return _billPaid(p);
    await _askBill(p);
  }

  /// The window for a row in a bill's category that isn't near the bill:
  /// far less, part of it, far more, or two or three bills' worth.
  /// Opened by a save ([keys] false), Enter doesn't answer it: the next
  /// row's Enter, typed straight on, mustn't.
  Future<void> _askBill(
    BillPayment p, {
    bool keys = true,
    bool close = true,
  }) async {
    final data = _data;
    if (data == null) return;
    final answer = await showDialog<_BillAnswer>(
      context: context,
      builder: (_) => _BillQuestion(
        keys: keys,
        payment: p,
        account: p.row.accountId == p.bill.accountId
            ? null
            : data.accounts[p.row.accountId]?.name,
        category: switch (p.bill.planCategoryId ?? p.bill.categoryId) {
          final id? => data.accounts[id]?.name,
          null => null,
        },
        dues: _billDates(data, p.bill, p.bills),
      ),
    );
    if (!mounted) return;
    switch (answer) {
      case _BillAnswer.paid:
        await _billPaid(p, close: close);
      case _BillAnswer.rest:
        await _billPaid(p, keepRest: true, close: close);
      case _BillAnswer.several:
        await _billPaid(p, bills: p.bills, close: close);
      case _BillAnswer.notIt:
        await _notIt(p.bill, p.row);
      case null:
        break;
    }
  }

  /// The dates of [bill] and the [count] - 1 bills of its plan after it.
  List<DateTime> _billDates(LedgerData data, RegisterRow bill, int count) {
    final plan = switch (bill.planCategoryId) {
      final id? => data.plans[id],
      null => null,
    };
    if (plan == null) return [bill.date];
    final pay = data.payScheduleById(plan.payScheduleId);
    final out = [bill.date];
    // Not one there won't be: those aren't paid (#357).
    final skipped = Budget.skippedBills(data, plan);
    for (var n = 0; n < 400 && out.length < count; n++) {
      final d = Budget.dueAfter(plan, n, pay: pay);
      if (d.isAfter(bill.date) && !skipped.contains(d)) out.add(d);
    }
    return out;
  }

  /// No on "Paid on 10.13?": [found] isn't [bill], so the bill stops
  /// asking about that row (kept as a setting, [billNotItKey]), with undo.
  Future<void> _notIt(RegisterRow bill, RegisterRow found) async {
    final t = context.t;
    final key = billNotItKey(bill.txnId);
    final prefs = _data?.prefs ?? const <String, String>{};
    final before = prefs[key];
    final after = {...billNotIt(prefs, bill.txnId), found.txnId}.join(',');
    try {
      await db.setPreference(key, after);
    } catch (e) {
      if (mounted) _showFailure(t.ledgerCouldntSave, error: e);
      return;
    }
    if (!mounted) return;
    _did(
      t.ledgerNotTheBill(rowPayee(t, bill), sayDate(t, bill.date)),
      undo: () => db.setPreference(key, before),
      redo: () => db.setPreference(key, after),
    );
  }

  /// "Not this bill" on a row taken as a bill paid: it wasn't, so what the
  /// tie did is put back ([AppDatabase.notTheBill]) and the bill won't ask
  /// about the row again.
  Future<void> _notThisBill(RegisterRow r, BillTie tie) async {
    final t = context.t;
    final data = _data;
    if (data == null) return;
    final planned = tie.category;
    final BillsOwed owed;
    try {
      owed = await db.notTheBill(
        rowId: r.txnId,
        planCategoryId: planned,
        today: today,
        part: tie.part,
      );
    } catch (e) {
      if (mounted) _showFailure(t.ledgerCouldntSave, error: e);
      return;
    }
    if (!mounted) return;
    _clearSelection();
    final name = switch (planned) {
      final id? => data.accounts[id]?.name,
      null => null,
    };
    _did(
      notTheBillWords(t, name ?? rowPayee(t, r), owed.bills.firstOrNull?.date),
      undo: owed.undo,
      redo: owed.redo,
    );
  }

  /// "No bill this time" on a category's scheduled bill: it won't come.
  /// Deleted by the person, it stays the plan's, so it isn't scheduled
  /// again and the budget asks nothing for it; what was put aside for it
  /// stays for the next (owner, 2026-10-21). The popup says only what the
  /// category has left ([held], from the Budget page; else worked out),
  /// and the setting keeps the bill's own date ([bill]), for a row whose
  /// date was moved.
  Future<void> _noBill(RegisterRow r, {int? held, DateTime? bill}) async {
    final t = context.t;
    final data = _data;
    final planned = r.planCategoryId;
    if (planned == null || data == null) return;
    final plan = data.plans[planned];
    final pay = data.payScheduleById(plan?.payScheduleId);
    final due =
        bill ??
        switch (plan) {
          final p? => Budget.billOf(
            data.prefs,
            r.txnId,
            p,
            r.date,
            pay: pay,
            skipped: Budget.skippedBills(data, p),
          ),
          null => null,
        } ??
        r.date;
    final has =
        held ??
        () {
          final p = budgetPeriod(due, data.periodSchedule);
          return Budget.of(
                data,
                start: p.start,
                end: p.end,
                today: today,
              ).lines[planned]?.left ??
              0;
        }();
    final List<int> deleted, made;
    final skipKey = billSkippedKey(r.txnId);
    final skipValue = billSkippedValue(planned, due);
    if (!_deleting.add(r.txnId)) return;
    try {
      deleted = await db.softDeleteMany([r.txnId]);
      if (deleted.isEmpty) {
        if (mounted) _showFailure(_lockMessage(r));
        return;
      }
      await db.setPreference(skipKey, skipValue);
      made = await db.ensurePlanBills(today, only: planned);
    } catch (e) {
      if (mounted) _showFailure(t.ledgerCouldntSave, error: e);
      return;
    } finally {
      _deleting.remove(r.txnId);
    }
    DateTime? next;
    for (final x in data.registerFor(r.accountId).scheduled) {
      if (x.planCategoryId == planned && x.date.isAfter(r.date)) {
        next = x.date;
        break;
      }
    }
    if (next == null && made.isNotEmpty) {
      try {
        next = parseDateKey((await db.snapshot(made.first)).header.date);
      } catch (_) {}
    }
    if (!mounted) return;
    _clearSelection();
    final name = rowPayee(t, r);
    final stays = has > r.amount.abs() ? r.amount.abs() : has;
    // A card's or loan's payment skipped leaves the balance owing, which
    // the popup says instead of what stays set aside (#363).
    final loan = Budget.loanOfCategory(data, planned) != null;
    _did(
      loan
          ? next == null
                ? t.ledgerNoPaymentLast(name, _billDay(t, due))
                : t.ledgerNoPaymentNext(
                    name,
                    _billDay(t, due),
                    _billDay(t, next),
                  )
          : next == null
          ? t.ledgerNoBillLast(name, _billDay(t, due))
          : stays <= 0
          ? t.ledgerNoBillNext(name, _billDay(t, due), _billDay(t, next))
          : t.ledgerNoBill(
              name,
              _billDay(t, due),
              formatShort(stays, currency: r.currency),
              _billDay(t, next),
            ),
      undo: () => db.transaction(() async {
        await db.dropPlanBills(made);
        await db.restoreMany(deleted);
        await db.setPreference(skipKey, null);
      }),
      redo: () => db.transaction(() async {
        _expect((await db.softDeleteMany(deleted)).length == deleted.length);
        await db.setPreference(skipKey, skipValue);
        await db.bringBackPlanBills(made, planned);
      }),
    );
  }

  /// A bill's date in a popup: with its year when that isn't this one.
  String _billDay(Words t, DateTime d) =>
      d.year == today.year ? sayDate(t, d) : sayFullDate(t, d);

  /// **Skip this bill** on the Budget page (#357): the bill on the line
  /// for the period on screen. Its row, the one scheduled for that date
  /// (moved or not), takes No bill this time; further ahead there's no
  /// row yet, so its date is kept and nothing schedules it.
  Future<void> _skipBill(AccountInfo category, DateTime due, int left) async {
    final t = context.t;
    final data = _data;
    final plan = data?.plans[category.id];
    if (data == null || plan == null) return;
    final pay = data.payScheduleById(plan.payScheduleId);
    final id = sharedRowId('bill', '${category.id}|${dateKey(due)}');
    for (final a in data.accounts.keys) {
      for (final r in data.registerFor(a).scheduled) {
        if (r.planCategoryId != category.id || r.amount >= 0) continue;
        if (r.txnId == id || r.date == due) {
          return _noBill(r, held: left, bill: due);
        }
      }
    }
    final key = billSkippedDayKey(category.id, due);
    final value = billSkippedValue(category.id, due);
    final List<int> made;
    try {
      made = await db.transaction(() async {
        await db.setPreference(key, value);
        return db.ensurePlanBills(today, only: category.id);
      });
    } catch (e) {
      if (mounted) _showFailure(t.ledgerCouldntSave, error: e);
      return;
    }
    if (!mounted) return;
    final next = Budget.nextBill(
      plan,
      due,
      skipped: Budget.skippedBills(data, plan),
      pay: pay,
    );
    final loan = Budget.loanOfCategory(data, category.id) != null;
    _did(
      loan
          ? next == null
                ? t.ledgerNoPaymentLast(category.name, _billDay(t, due))
                : t.ledgerNoPaymentNext(
                    category.name,
                    _billDay(t, due),
                    _billDay(t, next),
                  )
          : next == null
          ? t.ledgerNoBillLast(category.name, _billDay(t, due))
          : t.ledgerNoBillNext(
              category.name,
              _billDay(t, due),
              _billDay(t, next),
            ),
      undo: () => db.transaction(() async {
        await db.dropPlanBills(made);
        await db.setPreference(key, null);
      }),
      redo: () => db.transaction(() async {
        await db.setPreference(key, value);
        await db.bringBackPlanBills(made, category.id);
      }),
    );
  }

  /// **Bring it back** on a line that says there's no bill on [date]: long
  /// after Undo is gone, the bill is expected again.
  Future<void> _bringBackBill(AccountInfo category, DateTime date) async {
    final t = context.t;
    final ({Map<String, String> settings, List<int> made}) back;
    try {
      back = await db.bringBackBill(category.id, date, today);
    } catch (e) {
      if (mounted) _showFailure(t.ledgerCouldntSave, error: e);
      return;
    }
    if (!mounted) return;
    _did(
      t.ledgerBillBack(category.name, _billDay(t, date)),
      undo: () => db.transaction(() async {
        await db.dropPlanBills(back.made);
        for (final e in back.settings.entries) {
          await db.setPreference(e.key, e.value);
        }
      }),
      redo: () => db.transaction(() async {
        for (final k in back.settings.keys) {
          await db.setPreference(k, null);
        }
        await db.bringBackPlanBills(back.made, category.id);
      }),
    );
  }

  /// Rows typed, edited or filed here, waiting for the ledger to come
  /// back with them, and the snapshot they were saved over.
  final _toSettle = <int>{};
  LedgerData? _settleOver;

  /// The payments those saves left to pay again ([AppDatabase.refiling]).
  final _settleOwed = <BillsOwed>[];

  /// After rows typed, edited or filed here ([ids]): one in a bill's
  /// category pays it (owner, 2026-10-21). Looked at in the next snapshot
  /// of the ledger, which holds the save ([_settleNow]).
  /// [over] is the snapshot from before the save: if one holding it has
  /// come already, that one is looked at now.
  /// [owed] is what the save itself left to pay again: a payment made next
  /// has its toast in the save's place, so it says that too, and nobody is
  /// asked at once whether the row was a payment it was just taken off.
  void _settleTyped(Set<int> ids, LedgerData? over, [BillsOwed? owed]) {
    if (!identical(_loaded, over) && _data != null) {
      final data = _data!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_settleNow(data, ids, [?owed]));
      });
      return;
    }
    if (_toSettle.isEmpty) _settleOver = over;
    _toSettle.addAll(ids);
    if (owed != null) _settleOwed.add(owed);
  }

  /// The ledger came back after a save: near its bill, a row pays it,
  /// leaving whatever is open as it is; otherwise the window asks, unless
  /// a row is open being typed or edited, when the bill's own row asks.
  Future<void> _settleNow(
    LedgerData data,
    Set<int> ids, [
    List<BillsOwed> owed = const [],
  ]) async {
    // Only a category's bill (owner, 2026-10-21): one typed by hand asks
    // on its own row.
    final found = [
      for (final x in _payments(data).values)
        if (ids.contains(x.row.txnId) && x.bill.planCategoryId != null) x,
    ];
    if (found.isEmpty || !mounted) return;
    bool sure(BillPayment p) => p.fit == BillFit.paid && !billFoundByAmount(p);
    // A split can pay a bill in each of its categories (#714), named in
    // the order of its lines.
    int line(BillPayment p) => p.row.splitLines.indexWhere(
      (l) => l.accountId == p.bill.planCategoryId,
    );
    await _billsPaid(
      found.where(sure).toList()..sort((a, b) => line(a).compareTo(line(b))),
      also: [for (final o in owed) ...billsOwedWords(context.t, data, o)],
    );
    // Its line still asks.
    final left = {
      for (final o in owed)
        for (final b in o.bills) b.bill,
    };
    for (final p in found.where(
      (p) => !sure(p) && !left.contains(p.bill.txnId),
    )) {
      if (!mounted || (_editing?.controller.isDirty() ?? false)) return;
      await _askBill(p, keys: false, close: false);
    }
  }

  /// Rows that came in ([ids], from the phone or a bank file): those near
  /// their bill pay it, tied now and undone with the rows; the others are
  /// left for the person, who is told how many there are to check.
  Future<({List<_Tie> ties, List<BillPayment> unsure, Set<int> paid})>
  _settleIncoming(Set<int> ids) async {
    final ties = <_Tie>[];
    final unsure = <BillPayment>[];
    // The categories whose bill a row paid.
    final paid = <int>{};
    try {
      final data = await db.loadLedger();
      for (final p in _payments(data).values) {
        if (!ids.contains(p.row.txnId) || p.bill.planCategoryId == null) {
          continue;
        }
        if (p.fit != BillFit.paid || billFoundByAmount(p)) {
          unsure.add(p);
          continue;
        }
        if (!mounted) break;
        final tied = await _tieBill(p);
        if (tied != null) {
          ties.add(tied);
          paid.add(p.bill.planCategoryId!);
        }
      }
    } catch (e) {
      debugPrint('Looking for bills paid failed: $e');
    }
    return (ties: ties, unsure: unsure, paid: paid);
  }

  /// Moves a row entered in the wrong account. It leaves this register, so
  /// the toast names where it went.
  Future<void> _move(RegisterRow r, AccountInfo from, AccountInfo to) async {
    final t = context.t;
    final MoveRecord done;
    try {
      done = await db.moveToAccount(
        transactionId: r.txnId,
        fromAccountId: from.id,
        toAccountId: to.id,
      );
    } on LockedException catch (e) {
      _showFailure(t.ledgerCantMove(dbProblem(t, e)));
      return;
    } on NotFoundException catch (e) {
      _showFailure(t.ledgerCantMove(dbProblem(t, e)));
      return;
    } catch (e) {
      debugPrint('Move failed: $e');
      _showFailure(t.ledgerCouldntMove, error: e);
      return;
    }
    _clearSelection();
    final payee = rowPayee(t, r);
    final label = r.kind != RowKind.transfer
        ? t.ledgerMovedTo(payee, to.name)
        : r.amount < 0
        ? t.ledgerTransferToMovedTo(payee, to.name)
        : t.ledgerTransferFromMovedTo(payee, to.name);
    _did(
      label,
      undo: () => db.undoMove(done),
      redo: () => db.redoMove(done),
      message: r.cleared == Cleared.uncleared
          ? label
          : '$label · ${t.ledgerUnclearedThere}',
      // It left this register: one click to where it went.
      more: (
        label: t.ledgerShowMoved,
        onTap: () => _showIn(to.id, r.txnId, scheduled: r.scheduled),
      ),
    );
  }

  /// Leaving the view: an edit with changes stops it, as clicking another
  /// row does; otherwise the editor closes. False means stay.
  bool _mayLeave() {
    // A new row with typing in it stays where it was typed: it would be
    // saved in whichever account was open next, or lost.
    if (_adding && _entry.isDirty()) {
      _showFailure(context.t.ledgerSaveOrDiscard);
      return false;
    }
    final e = _editing;
    if (e == null) return true;
    if (e.controller.isDirty()) {
      _showFailure(context.t.ledgerSaveOrDiscard);
      return false;
    }
    _cancelEdit();
    return true;
  }

  /// One account's register, from anywhere: the sidebar, a rename, a new or
  /// unarchived account.
  void _openAccount(int id) {
    if (!_mayLeave()) return;
    setState(() {
      if (id != _accountId || _all) _endReconcile();
      _section = AppSection.ledger;
      _newAccount = false;
      _all = false;
      _accountId = id;
      _selected = null;
      _bar = null;
    });
  }

  /// [accountId]'s register with row [txnId] chosen and in sight.
  /// A [scheduled] one is shown in the Scheduled tab: All draws only the
  /// next of them.
  void _showIn(int accountId, int txnId, {bool scheduled = false}) {
    _openAccount(accountId);
    if (_accountId != accountId || _all) return;
    _search.clear();
    setState(() {
      _filter = scheduled ? RegisterFilter.scheduled : RegisterFilter.all;
      _selected = txnId;
    });
    _registerFocus.requestFocus();
    // Two frames: the new register is built on the first.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final row = _selectedKey.currentContext;
        if (row == null || !row.mounted) return;
        Scrollable.ensureVisible(row, alignment: 0.2);
      });
    });
  }

  // ---------- pay ----------

  /// Opens the pay setup: from the forecast's "Add your pay", or Settings.
  /// [existing] edits one.
  Future<void> _openPaySetup({
    AccountInfo? account,
    PaySchedule? existing,
  }) async {
    final t = context.t;
    final data = _data;
    if (data == null) return;
    final income = data.income;
    final into = data.openAccounts.where((a) => !a.isOwed).toList();
    // Income may not be there yet: a new ledger makes it with the first pay.
    if (into.isEmpty) {
      _showFailure(t.ledgerAddBankAccountFirst);
      return;
    }
    AccountInfo? byId(List<AccountInfo> from, int? id) =>
        from.where((a) => a.id == id).firstOrNull;
    final result = await showDialog<PaySetupResult>(
      context: context,
      builder: (_) => _PaySetupDialog(
        form: (onResult, onCancel) => _PayForm(
          accounts: into,
          category: income,
          account:
              byId(into, existing?.accountId ?? account?.id ?? _accountId) ??
              into.first,
          today: today,
          existing: existing,
          history: (a, payee) =>
              db.payHistory(a, scheduleId: existing?.id, payee: payee),
          data: data,
          perPay: _perPay(data, existing),
          offerNoPay:
              data.paySchedules.isEmpty && data.prefs[noRegularPayKey] == null,
          onResult: onResult,
          onCancel: onCancel,
        ),
      ),
    );
    if (result == null || !mounted) return;
    await _applyPay(result, existing: existing);
  }

  /// Delete in a regular income's right-click menu on Budget's Income tab
  /// (#339): what its form's Stop counting on this income does, with the
  /// same popup when categories are budgeted per it, and the same undo.
  Future<void> _deletePay(PaySchedule shown) async {
    final data = _data;
    // As it is now: another computer may have changed or stopped it since
    // the menu opened.
    final p = data?.payScheduleById(shown.id);
    if (data == null || p == null) return;
    final stop = await askStopPay(context, data, p, _perPay(data, p));
    if (stop == null || !mounted) return;
    await _applyPay(stop, existing: p);
  }

  /// Categories whose plan is per [existing]; stopping it asks where they go.
  static List<AccountInfo> _perPay(LedgerData data, PaySchedule? existing) => [
    if (existing != null)
      for (final c in data.categories)
        if (data.plans[c.id]?.payScheduleId == existing.id) c,
  ];

  /// What the pay form answered, written with its undo. Setup passes
  /// [toast] false: there the pay appearing on the page is the confirmation.
  /// False when the write failed, which a toast has said.
  Future<bool> _applyPay(
    PaySetupResult result, {
    PaySchedule? existing,
    bool toast = true,
  }) async {
    final t = context.t;
    final data = _data;
    if (data == null) return false;
    late PayChange change;
    switch (result) {
      case PayNone():
        await _setNoRegularPay(true, toast: toast);
      case PayStop(:final movePlans, :final moveTo):
        // The categories per this pay go where the dialog said: another
        // pay's periods, or the month; one undo with the stop.
        final moved = <int, CategoryPlan>{};
        if (movePlans) {
          // One that has ended has no next payday: from today.
          final after = existing!.nextAfter(today);
          final next = after == payNever ? today : after;
          for (final p in data.plans.values) {
            if (p.payScheduleId == existing.id) {
              moved[p.categoryId] = p.movedToPay(moveTo, nextPayday: next);
            }
          }
        }
        final planChanges = <int, PlanChange>{};
        if (!await _accountWrite(() async {
          change = await db.stopPaySchedule(existing!.id, today);
          for (final e in moved.entries) {
            planChanges[e.key] = await db.changeCategoryPlan(
              e.key,
              e.value,
              today,
            );
          }
        }, what: 'pay')) {
          return false;
        }
        final movedTo = moved.isEmpty
            ? null
            : moveTo == null
            ? t.planRepeatMonths(1)
            : t.planEveryPayPeriodOf(
                payTitle(t, data, data.payScheduleById(moveTo)!),
              );
        // Which income, and the money no longer expected, so a shortfall
        // the forecast now shows can be tied to it, or a wrong row undone
        // (budget review, #339); and when its pay periods were what the
        // Budget page ran by, that it goes by month now.
        final title = payTitle(t, data, existing!);
        final next = existing.nextAfter(today);
        final currency =
            data.accounts[existing.accountId]?.currency ?? Currency.mnt;
        final then = [
          if (movedTo != null)
            t.ledgerPayStoppedMovedNow(moved.length, movedTo),
          if (existing.definesPeriod) t.ledgerPayStoppedByMonth,
        ];
        _did(
          t.ledgerPayStopped,
          toast: toast,
          message: next == payNever
              ? t.ledgerPayStoppedNoNext(title)
              : t.ledgerPayStoppedNext(
                  title,
                  formatShort(existing.amountOn(next), currency: currency),
                  shortDate(next),
                ),
          detail: then.isEmpty ? null : then.join(' '),
          undo: () async {
            for (final e in planChanges.entries) {
              await db.undoPlanChange(e.key, e.value);
            }
            await db.undoPayChange(change);
          },
          redo: () async {
            await db.redoPayChange(change);
            for (final e in planChanges.entries) {
              await db.redoPlanChange(e.key, moved[e.key], e.value);
            }
          },
        );
      case PaySave(:final draft):
        if (!await _accountWrite(
          () async => change = await db.savePaySchedule(
            id: existing?.id,
            accountId: draft.accountId,
            name: draft.name,
            payee: draft.payee,
            amount: draft.amount,
            amount2: draft.amount2,
            varies: draft.varies,
            rule: draft.rule,
            day1: draft.day1,
            day2: draft.day2,
            weeks: draft.weeks,
            anchor: draft.anchor,
            repeat: draft.repeat,
            weekend: draft.weekend,
            // The Budget page's view is chosen there; editing a pay
            // leaves it as it is.
            definesPeriod: existing?.definesPeriod ?? false,
            today: today,
          ),
          what: 'pay',
        )) {
          return false;
        }
        // Pay added after "I don't have regular pay": the saying no longer
        // holds, so stopping this pay later asks again. Undone together.
        // The open budget's own saying (#675).
        final noneKey = _own(noRegularPayKey);
        final wasNone = existing == null
            ? data.budgetView().prefs[noRegularPayKey]
            : null;
        if (wasNone != null) await db.setPreference(noneKey, null);
        final next = await db.loadLedger();
        final payday = next.txns
            .where((t) => change.created.contains(t.id))
            .firstOrNull;
        _did(
          t.ledgerPaySaved,
          toast: toast,
          message: payday == null
              ? t.ledgerPaySaved
              : t.ledgerPaySavedNext(sayFullDate(t, payday.date)),
          undo: () async {
            await db.undoPayChange(change);
            if (wasNone != null) {
              await db.setPreference(noneKey, wasNone);
            }
          },
          redo: () async {
            await db.redoPayChange(change);
            if (wasNone != null) {
              await db.setPreference(noneKey, null);
            }
          },
        );
    }
    return true;
  }

  /// "I don't have regular pay" (from the pay setup), or asking again
  /// (Settings). Only the asking changes: "Add your pay" stays in Settings.
  Future<void> _setNoRegularPay(bool none, {bool toast = true}) async {
    final t = context.t;
    final key = _own(noRegularPayKey);
    final old = _data?.budgetView().prefs[noRegularPayKey];
    final value = none ? '1' : null;
    if (old == value) return;
    try {
      await db.setPreference(key, value);
    } catch (e) {
      _showFailure(t.ledgerCouldntSave, error: e);
      return;
    }
    _did(
      none ? t.ledgerNoRegularPay : t.ledgerAskingForPayAgain,
      toast: toast,
      message: none ? t.ledgerNoRegularPayToast : t.ledgerAskForPayAgainToast,
      undo: () => db.setPreference(key, old),
      redo: () => db.setPreference(key, value),
    );
  }

  /// Light, dark or the system's. Kept on this computer, not in the ledger;
  /// no toast, the whole window changing says it happened. ⌘Z switches back.
  void _setAppearance(AppearanceController c, Appearance a) {
    final before = c.value;
    if (a == before) return;
    c.set(a);
    final t = context.t;
    _did(
      t.ledgerAppearanceUndoLabel(switch (a) {
        Appearance.system =>
          _isMac ? t.languageSameAsMac : t.languageSameAsWindows,
        Appearance.light => t.ledgerAppearanceLight,
        Appearance.dark => t.ledgerAppearanceDark,
      }),
      toast: false,
      undo: () => c.set(before),
      redo: () => c.set(a),
    );
  }

  /// A color scheme, kept on this computer like the appearance; no toast,
  /// the whole window changing says it happened. ⌘Z goes back.
  void _setScheme(AppearanceController c, Scheme s) {
    final before = c.scheme;
    if (s.id == before.id) return;
    c.setScheme(s);
    _did(
      context.t.appearanceColorsUndoLabel(schemeName(context.t, s)),
      toast: false,
      undo: () => c.setScheme(before),
      redo: () => c.setScheme(s),
    );
  }

  /// English, Mongolian or the system's. Kept on this computer like the
  /// appearance; no toast, every word changing says it happened. ⌘Z switches
  /// back.
  void _setLanguage(LanguageController c, Language l) {
    final before = c.value;
    if (l == before) return;
    c.set(l);
    final t = context.t;
    _did(
      t.languageUndoLabel(switch (l) {
        Language.system =>
          _isMac ? t.languageSameAsMac : t.languageSameAsWindows,
        Language.english => t.languageEnglish,
        Language.mongolian => t.languageMongolian,
      }),
      toast: false,
      undo: () => c.set(before),
      redo: () => c.set(l),
    );
  }

  /// How dates are written: the region's way, or one picked. Kept on this
  /// computer like the language; no toast, every date changing says it
  /// happened. ⌘Z switches back.
  void _setDateFormat(DateFormatController c, DateStyle? s) {
    final before = c.value;
    if (s == before) return;
    c.set(s);
    final t = context.t;
    _did(
      t.dateFormatUndoLabel(
        s?.full(dateFormatExample(widget.clock())) ??
            (_isMac ? t.languageSameAsMac : t.languageSameAsWindows),
      ),
      toast: false,
      undo: () => c.set(before),
      redo: () => c.set(s),
    );
  }

  /// The Budget page viewed by month, or by [schedule]'s pay periods (the
  /// dropdown beside the period; owner, 2026-10-05). A view, so no toast;
  /// ⌘Z still puts the last one back.
  Future<void> _budgetBy(PaySchedule? schedule) async {
    final t = context.t;
    // Put back with the view on ⌘Z (code review).
    // The open budget's own (#675), fixed now for its undo.
    final budget = _openBudget;
    final splitKey = _own(BudgetKeys.splitBy);
    final splitWas = _data?.budgetView().prefs[BudgetKeys.splitBy];
    // The view it already is: nothing to write or undo.
    if (schedule?.id == _data?.periodSchedule?.id) return;
    late List<int> before;
    if (!await _accountWrite(() async {
      before = await db.setPeriodSchedule(schedule?.id, budget: budget);
      // Kept: a month's Assigned is split by the pay last viewed by.
      if (schedule != null) {
        await db.setPreference(splitKey, '${schedule.id}');
      }
    }, what: 'budget period')) {
      return;
    }
    _did(
      schedule == null
          ? t.ledgerBudgetByMonth
          : t.ledgerBudgetByPayPeriod(payTitle(t, _data!, schedule)),
      toast: false,
      undo: () async {
        await db.setPeriodSchedule(before.firstOrNull, budget: budget);
        await db.setPreference(splitKey, splitWas);
      },
      redo: () async {
        await db.setPeriodSchedule(schedule?.id, budget: budget);
        if (schedule != null) {
          await db.setPreference(splitKey, '${schedule.id}');
        }
      },
    );
  }

  // ---------- all accounts ----------

  /// All accounts, optionally narrowed to a category and a budget period
  /// (from the Budget screen).
  void _openAll({
    int? category,
    BudgetSpan? period,
    ({String label, Set<int> ids})? rows,
  }) {
    if (!_mayLeave()) return;
    setState(() {
      _endReconcile();
      _section = AppSection.ledger;
      _newAccount = false;
      _all = true;
      _categoryFilter = category;
      _periodFilter = period;
      _rowsFilter = rows;
      _selected = null;
      _adding = false;
      // Each visit starts new rows in the account last open, so a pick from
      // days ago doesn't quietly carry on; within a batch it stays.
      _entry.account = null;
    });
  }

  /// The "Not categorized" category, for the register's tab.
  int? _uncategorizedId(LedgerData data) =>
      data.categories.where(isUncategorized).firstOrNull?.id;

  /// How many rows wait for a category: the ones the Not categorized tab
  /// on All accounts lists, for the count beside Ledger in the sidebar
  /// (owner, 2026-12-24).
  int _waiting(LedgerData data) {
    final id = _uncategorizedId(data);
    final from = _uncategorizedFrom(data, today);
    final to = budgetPeriod(today, data.periodSchedule).end;
    return data
        .registerAll()
        .posted
        .where(
          (r) => waitsForCategory(r, uncategorizedId: id, from: from, to: to),
        )
        .length;
  }

  /// That count, clicked: those rows.
  void _openWaiting() {
    if (!_mayLeave()) return;
    _openAll();
    setState(() {
      _filter = RegisterFilter.uncategorized;
      _search.clear();
    });
  }

  Widget _allBody(LedgerData data) {
    final t = context.t;
    final filter = data.accounts[_categoryFilter];
    final all = data.registerAll(categoryId: filter?.id);
    // A budget period: a month, or a pay period.
    final period = _periodFilter;
    final only = _rowsFilter;
    bool inPeriod(RegisterRow r) =>
        (only == null || only.ids.contains(r.txnId)) &&
        (period == null ||
            (!r.date.isBefore(period.start) && !r.date.isAfter(period.end)));
    final register = (
      posted: all.posted.where(inPeriod).toList(),
      scheduled: all.scheduled.where(inPeriod).toList(),
    );
    _rows = {
      for (final r in [...register.posted, ...register.scheduled]) r.txnId: r,
    };
    if (!_rows.containsKey(_selected)) _selected = null;
    if (_editing case final e? when !_rows.containsKey(e.txnId)) {
      // Gone from under its editor (undone, or another computer's change):
      // it closes as Cancel would, after this build.
      _editing = null;
      _dropEditor(e);
    }
    final open = data.openAccounts;
    // A new row starts in the account last open, then stays on the last one
    // picked. By id: every snapshot has fresh AccountInfo objects.
    AccountInfo? openById(int? id) => open.where((a) => a.id == id).firstOrNull;
    _entry.account =
        openById(_entry.account?.id) ??
        openById(_accountId) ??
        open.firstOrNull;
    AccountInfo accountOf(RegisterRow r) => data.accounts[r.accountId]!;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 14, 28, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                t.ledgerAllAccounts,
                style: onest(22, weight: 600, letterSpacing: -0.3),
              ),
            ],
          ),
          if (filter != null || period != null || only != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                if (only != null) ...[
                  _FilterChip(
                    key: const ValueKey('rows-chip'),
                    label: only.label,
                    onClear: () => setState(() => _rowsFilter = null),
                  ),
                  const SizedBox(width: 8),
                ],
                if (filter != null) ...[
                  _FilterChip(
                    key: const ValueKey('filter-chip'),
                    label: t.ledgerCategoryChip(filter.name),
                    onClear: () => setState(() => _categoryFilter = null),
                  ),
                  const SizedBox(width: 8),
                ],
                if (period != null) ...[
                  _FilterChip(
                    key: const ValueKey('period-chip'),
                    // A month as the Budget page names it: "November
                    // 2026" (owner, 2026-11-16).
                    label: period.label == spendingSpanLabel
                        ? t.spendingDatesSpan(
                            fullDate(period.start),
                            fullDate(period.end),
                          )
                        : period.label == payPeriodLabel
                        ? t.ledgerPeriodChip(
                            _spanName(t, period, today),
                            shortDate(period.start),
                            shortDate(period.end),
                          )
                        : t.planMonthYear(
                            monthName(t, period.start.month),
                            '${period.start.year}',
                          ),
                    onClear: () => setState(() => _periodFilter = null),
                  ),
                  const SizedBox(width: 8),
                ],
                const SizedBox(width: 6),
                if (filter != null)
                  Text(
                    _filterTotal(t, data, filter, register, period),
                    key: const ValueKey('filter-total'),
                    style: onest(13, color: Mid.ink2, tabular: true),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Expanded(
            child: RegisterPanel(
              owed: false,
              accountName: null,
              cashIds: _cashIds(data),
              posted: register.posted,
              checked: _checkedHere,
              checkAnchor: _checkAnchor,
              everyPosted: () => data.registerAll().posted,
              scheduled: register.scheduled,
              reconcileThrough: null,
              filter:
                  _filter == RegisterFilter.cleared ||
                      _filter == RegisterFilter.reconciled
                  ? RegisterFilter.all
                  : _filter,
              uncategorizedId: _uncategorizedId(data),
              looksPaid: billPayments(
                data,
                today,
                uncategorizedId: _uncategorizedId(data),
              ),
              accountNamed: (id) => data.accounts[id]?.name,
              notItFor: (id) => billNotIt(data.prefs, id),
              billsPaidBy: (r) => billTies(data.prefs, r),
              uncategorizedFrom: _uncategorizedFrom(data, today),
              uncategorizedTo: budgetPeriod(today, data.periodSchedule).end,
              search: _search.text,
              selected: _selected,
              selectedKey: _selectedKey,
              editing: _editing,
              hoveredStatus: _hoveredStatus,
              categories: data.knownCategories,
              // Every budget's, as an account's register offers (#675).
              transferTargets: data.openAccountsInEveryBudget,
              allAccounts: data.accounts,
              ledgerAccounts: data.accounts,
              unclearedCheck: data.unclearedCheck,
              pointed: _pointed,
              pointedKey: _pointedKey,
              lit: _lit,
              litKey: _litKey,
              litGlow: _litGlow,
              litPlace: _litPlace,
              listController: _registerScroll,
              entryController: _entry,
              today: today,
              adding: _adding,
              shown: _shown,
              searchBox: _searchBox(),
              addButton: _PrimaryButton(
                label: t.ledgerAdd,
                icon: Icons.add_rounded,
                key: const ValueKey('add-transaction'),
                onTap: _newEntry,
              ),
              onCloseEntry: _closeEntry,
              actions: RegisterActions(
                onFilter: (f) => setState(() {
                  _filter = f;
                  _checked.clear();
                }),
                onRowTap: _tapRow,
                onToggleCleared: _toggleCleared,
                onConfirm: _startConfirm,
                onBillPaid: _answerPaid,
                onNotIt: _notIt,
                onNotThisBill: _notThisBill,
                onNoBill: _noBill,
                onPoint: _pointTo,
                onShowRow: (r) => _showIn(r.accountId, r.txnId),
                onSetCategory: (r, c) => _setCategory(r, c),
                onSetCategoryRemembering: (r, c) =>
                    _setCategory(r, c, remember: true),
                onSetPayRemembering: (r, id) => _setPay(r, id, remember: true),
                onNewCategory: _newCategoryOnRow,
                onDelete: _delete,
                onClearSelection: _clearSelection,
                onEdit: (r) => _startEdit(r.txnId, EditField.payee),
                onEditWith: _editWith,
                onSpentAs: _spentAs,
                onCancelEdit: _cancelEdit,
                onUnreconcile: (r) => _unreconcile(accountOf(r)),
                onDeleteLocked: _deleteLocked,
                deletesLocked: (r) => _reconcilesTaken(r) != null,
                onMove: (r, to) => _move(r, accountOf(r), to),
                onCheck: _check,
                onBulkCleared: _bulkCleared,
                onBulkCategory: _bulkCategory,
                onBulkMove: (rows, to, left) => _bulkMove(data, rows, to, left),
                onBulkDelete: _bulkDelete,
                pays: _payChoices(data),
                onSetPay: _setPay,
                income: (
                  asked: (r) => incomeAsked(data, r, today: today),
                  from: (r) => incomeFrom(data, r),
                  named: _payNamed,
                  onExpected: _expectedPaycheck,
                  onExtra: _extraMoney,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "2 rows · ₮276,650.50 spent since 2026.08.31 · 1 scheduled": the rows
  /// the total covers (posted), the span, and scheduled apart since they
  /// aren't in it. More back than spent reads as refunded.
  String _filterTotal(
    Words t,
    LedgerData data,
    AccountInfo c,
    ({List<RegisterRow> posted, List<RegisterRow> scheduled}) register,
    ({DateTime start, DateTime end, String label})? period,
  ) {
    final posted = register.posted.length;
    final totals = data.categoryTotals(
      c.id,
      from: period?.start,
      to: period?.end,
    );
    // Each currency on its own, each with its own words: a dollar refund
    // beside tugrik spending reads as a refund.
    String kindOf(int v) => c.isIncome
        ? (v >= 0 ? 'received' : 'paidBack')
        : (v >= 0 ? 'spent' : 'refunded');
    String money(MapEntry<Currency, int> e) =>
        formatShort(e.value.abs(), currency: e.key);
    final parts = totals.entries.toList();
    // With a period chip the span is on the chip; all time says since when,
    // once, after the last.
    final since = period != null || register.posted.isEmpty
        ? null
        : sayFullDate(t, register.posted.first.date);
    final what = [
      for (final (i, e) in parts.indexed)
        since != null && i == parts.length - 1
            ? t.ledgerFilterTotalSince(kindOf(e.value), money(e), since)
            : t.ledgerFilterTotal(kindOf(e.value), money(e)),
    ].join(' · ');
    final sched = register.scheduled.length;
    return [
      t.ledgerFilterRows(posted),
      what,
      if (sched != 0) t.ledgerFilterScheduled(sched),
    ].join(' · ');
  }

  /// Which row a popup is about, since a bank repeats payees: "09.15 ·
  /// −₮200 · IB-INTERBANK…".
  String _rowLine(Words t, RegisterRow r) {
    final date = sayDate(t, r.date);
    final amount = formatShort(r.amount, currency: r.currency);
    final payee = rowPayee(t, r);
    return payee.isEmpty
        ? t.ledgerRowLineNoPayee(date, amount)
        : t.ledgerRowLine(date, amount, payee);
  }

  /// A row's category from its inline menu, in whichever account it's in.
  /// A paycheck stops being one; a payday still scheduled stays its pay's.
  /// With [remember], the box at the foot of the list was ticked: the
  /// payee is remembered for [c] as well, in the same undo.
  /// What a transfer into another budget's account is spent under in the
  /// budget it leaves (#675, piece 4): a setting on the row, with Undo.
  /// Filed under a bill's category, it pays the bill, and one of another
  /// category it was taken as paying is to pay again (#725).
  Future<void> _spentAs(RegisterRow r, AccountInfo? c) async {
    final t = context.t;
    final over = _loaded, data = _data;
    if (data?.prefs[spentAsKey(r.txnId)] == (c == null ? null : '${c.id}')) {
      return;
    }
    final BillsOwed done;
    try {
      done = await db.fileMoved(
        transactionId: r.txnId,
        categoryId: c?.id,
        today: today,
      );
    } catch (e) {
      if (mounted) _showFailure(t.ledgerCouldntSave, error: e);
      return;
    }
    if (!mounted) return;
    final label = c == null
        ? t.ledgerExchangedNoCategory
        : t.ledgerFiledUnder(c.name);
    final also = billsOwedWords(t, data, done);
    _did(
      label,
      message: [label, ...also].join(' · '),
      undo: done.undo,
      redo: done.redo,
    );
    if (c != null && !r.scheduled) _settleTyped({r.txnId}, over, done);
  }

  Future<void> _setCategory(
    RegisterRow r,
    AccountInfo c, {
    bool remember = false,
    PaySchedule? from,
  }) async {
    final t = context.t;
    final over = _loaded;
    final which = _rowLine(t, r);
    final waiting = remember ? _alwaysWaiting(r, c, pay: from) : null;
    final pay = _isOwnPayday(r) ? null : r.payScheduleId;
    final name = from == null || _data == null
        ? c.name
        : _payLabel(t, _data!, from);
    final saidAfter = pay != r.payScheduleId
        ? const <String, String?>{}
        : _markedIncome(r, c, from: from?.id);
    var saidBefore = const <String, String?>{};
    final Map<int, int> previous;
    final BillsOwed owed;
    PayLeft? left;
    try {
      (done: previous, :owed) = await db.refiling(
        [r.txnId],
        today: today,
        () async {
          final previous = await db.setCategoryMany(
            transactionIds: [r.txnId],
            accountId: r.accountId,
            categoryId: c.id,
          );
          if (pay != null) {
            left = await db.leavePay(
              transactionId: r.txnId,
              accountId: r.accountId,
              scheduleId: pay,
              today: today,
            );
          }
          if (previous.isNotEmpty || left != null || from != null) {
            saidBefore = await db.sayPreferences(saidAfter);
          }
          return previous;
        },
      );
    } catch (e) {
      debugPrint('Filing a row failed: $e');
      if (mounted) _showFailure(t.ledgerCouldntChangeCategory, error: e);
      return;
    }
    final gone = left;
    if (!mounted) return;
    Future<void> undo() => db.transaction(() async {
      await owed.undo();
      await db.sayPreferences(saidBefore);
      _expect(
        (await db.restoreCategories(previous, r.accountId)).length ==
            previous.length,
      );
      if (gone != null) await db.undoLeavePay(gone);
    });
    Future<void> redo() => db.transaction(() async {
      _expect(
        (await db.setCategoryMany(
              transactionIds: [r.txnId],
              accountId: r.accountId,
              categoryId: c.id,
            )).length ==
            previous.length,
      );
      if (gone != null) await db.redoLeavePay(gone);
      if (saidBefore.isNotEmpty) await db.sayPreferences(saidAfter);
      await owed.redo();
    });
    final changed =
        previous.isNotEmpty ||
        gone != null ||
        saidBefore.entries.any((e) => saidAfter[e.key] != e.value);
    final also = billsOwedWords(t, _data, owed);
    if (waiting != null) {
      // Ticked, and something to remember: the row (if it changed) and
      // the payee in one undo.
      await _alwaysFile(
        accountId: r.accountId,
        payee: (r.txnPayee ?? '').trim(),
        category: c,
        pay: from,
        label: name,
        waiting: waiting,
        also: also,
        row: changed
            ? (said: t.ledgerFiledUnder(name), undo: undo, redo: redo)
            : null,
      );
    } else if (changed) {
      final label = t.ledgerFiledUnder(name);
      _did(
        label,
        message: [label, ...also].join(' · '),
        detail: which,
        more: _alwaysOffer(r, c, pay: from, label: name),
        undo: undo,
        redo: redo,
      );
    } else {
      return;
    }
    // Filed under a bill's category: it pays the bill.
    if (!r.scheduled) _settleTyped({r.txnId}, over, owed);
  }

  /// New category in a row's list: the window, as from the entry row, and
  /// the row filed in what it makes. Each has its own undo, as there.
  Future<void> _newCategoryOnRow(RegisterRow r) async {
    final c = await _newCategoryForRow('', r.currency, r.accountId);
    if (c != null && mounted) await _setCategory(r, c);
  }

  /// Each pay as the category dropdown names it.
  List<({int id, int accountId, String label})> _payChoices(
    LedgerData data, {
    int? into,
  }) {
    final t = context.t;
    return [
      for (final p in data.paySchedules)
        if (into == null || p.accountId == into)
          (id: p.id, accountId: p.accountId, label: _payLabel(t, data, p)),
    ];
  }

  String _payLabel(Words t, LedgerData data, PaySchedule p) {
    final title = payTitle(t, data, p);
    return title == t.ledgerIncome
        ? t.rowsIncomePaycheck
        : t.rowsIncomeFrom(title);
  }

  // ---------- expected paycheck, or extra money ----------

  /// What income typed in the new-transaction row could be a paycheck of.
  List<IncomeChoice> _entryIncome({
    int? accountId,
    required DateTime date,
    int? amount,
    int? payId,
  }) {
    final data = _data, account = accountId ?? _accountId;
    if (data == null || account == null) return const [];
    return incomeChoices(
      data,
      accountId: account,
      date: date,
      today: today,
      amount: amount,
      from: payId,
    );
  }

  String _payNamed(PaySchedule p) => switch (_data) {
    final data? => payTitle(context.t, data, p),
    null => '',
  };

  /// A payday the app scheduled itself, not a paycheck typed ahead.
  bool _isOwnPayday(RegisterRow r) =>
      r.scheduled &&
      r.payScheduleId != null &&
      saidPayday(_data?.prefs ?? const {}, r.txnId) == null;

  /// The settings of [r] as it is filed under [c]: under Income, with a
  /// paycheck it could be, it is still to be asked about.
  Map<String, String?> _markedIncome(
    RegisterRow r,
    AccountInfo c, {
    int? from,
    DateTime? date,
    int? amount,
  }) {
    final data = _data;
    if (data == null || !c.isIncome || r.kind != RowKind.simple) {
      return const {};
    }
    final on = date ?? r.date, money = amount ?? r.amount;
    final asks =
        money > 0 &&
        (!on.isAfter(today) || from != null) &&
        incomeChoices(
          data,
          accountId: r.accountId,
          date: on,
          today: today,
          amount: money,
          from: from,
          but: r.txnId,
        ).isNotEmpty;
    return {
      incomeExtraKey(r.txnId): !asks && from != null && r.scheduled
          ? incomeSource(from)
          : null,
      incomeAskKey(r.txnId): asks ? incomeSource(from) : null,
    };
  }

  /// "Expected paycheck, 09.25" on a row: it takes that payday's place.
  Future<void> _expectedPaycheck(RegisterRow r, IncomeChoice c) async {
    final t = context.t;
    final PayTaken taken;
    try {
      taken = await db.takeAsPay(
        transactionId: r.txnId,
        accountId: r.accountId,
        scheduleId: c.pay.id,
        today: today,
        payday: c.payday,
      );
    } catch (e) {
      debugPrint('Paycheck failed: $e');
      if (mounted) _showFailure(t.ledgerCouldntSave, error: e);
      return;
    }
    if (!mounted) return;
    _did(
      t.incomeIsPaycheck(sayDate(t, c.payday)),
      detail: _rowLine(t, r),
      undo: () => db.undoTakeAsPay(taken),
      redo: () => db.redoTakeAsPay(taken),
    );
  }

  /// "Extra money" on a row: it stays as it is, with where it came from,
  /// and the paycheck is still expected.
  Future<void> _extraMoney(RegisterRow r) async {
    final t = context.t;
    final after = {
      incomeExtraKey(r.txnId):
          incomeSourceAsked(_data?.prefs ?? const {}, r.txnId) ?? incomeNoPay,
      incomeAskKey(r.txnId): null,
    };
    final Map<String, String?> before;
    try {
      before = await db.sayPreferences(after);
    } catch (e) {
      debugPrint('Extra money failed: $e');
      if (mounted) _showFailure(t.ledgerCouldntSave, error: e);
      return;
    }
    if (!mounted) return;
    _did(
      t.incomeExtra,
      detail: _rowLine(t, r),
      undo: () => db.sayPreferences(before),
      redo: () => db.sayPreferences(after),
    );
  }

  /// A pay picked from a row's dropdown: the row is that pay's paycheck
  /// (owner, 2026-10-06). The Income tab counts it as received and the
  /// payday it stands for stops being expected.
  Future<void> _setPay(
    RegisterRow r,
    int payId, {
    bool remember = false,
  }) async {
    final t = context.t;
    final data = _data;
    final pay = data?.payScheduleById(payId);
    final income = data?.income;
    if (data == null || pay == null || income == null) return;
    if (r.payScheduleId == payId) {
      // Its paycheck already: only the box has something to do.
      final waiting = remember ? _alwaysWaiting(r, income, pay: pay) : null;
      if (waiting == null) return;
      return _alwaysFile(
        accountId: r.accountId,
        payee: (r.txnPayee ?? '').trim(),
        category: income,
        pay: pay,
        label: _payLabel(context.t, data, pay),
        waiting: waiting,
      );
    }
    // Is it the expected paycheck, or extra money? Asked on the row. The
    // app's own payday, still scheduled, is a paycheck whoever's it is.
    // One still scheduled that no payday is left for says who it's from.
    if ((r.payScheduleId == null || !_isOwnPayday(r)) &&
        (r.scheduled ||
            incomeChoices(
              data,
              accountId: r.accountId,
              date: r.date,
              today: today,
              amount: r.amount,
              from: payId,
              but: r.txnId,
            ).isNotEmpty)) {
      return _setCategory(r, income, remember: remember, from: pay);
    }
    final waiting = remember ? _alwaysWaiting(r, income, pay: pay) : null;
    final PayTaken taken;
    try {
      taken = await db.takeAsPay(
        transactionId: r.txnId,
        accountId: r.accountId,
        scheduleId: payId,
        today: today,
      );
    } catch (e) {
      debugPrint('Paycheck failed: $e');
      if (mounted) _showFailure(t.ledgerCouldntChangeCategory, error: e);
      return;
    }
    if (!mounted) return;
    final label = _payLabel(t, data, pay);
    if (waiting != null) {
      await _alwaysFile(
        accountId: r.accountId,
        payee: (r.txnPayee ?? '').trim(),
        category: income,
        pay: pay,
        label: label,
        waiting: waiting,
        row: (
          said: t.ledgerFiledUnder(label),
          undo: () => db.undoTakeAsPay(taken),
          redo: () => db.redoTakeAsPay(taken),
        ),
      );
      return;
    }
    _did(
      t.ledgerFiledUnder(label),
      detail: _rowLine(t, r),
      more: _alwaysOffer(r, income, pay: pay, label: label),
      undo: () => db.undoTakeAsPay(taken),
      redo: () => db.redoTakeAsPay(taken),
    );
  }

  /// After a row is given a category from the dropdown: the offer to
  /// remember it for the payee (owner, 2026-10-06: "the app should offer
  /// to remember that for the future"; income the same as any category),
  /// with how many rows of that payee are still waiting. Null when there's
  /// no payee to go by, the category is the holding one, or it's already so.
  ({String label, VoidCallback onTap})? _alwaysOffer(
    RegisterRow r,
    AccountInfo c, {
    PaySchedule? pay,
    String? label,
  }) {
    final waiting = _alwaysWaiting(r, c, pay: pay);
    if (waiting == null) return null;
    final t = context.t;
    return (
      label: t.ledgerAlwaysFile(waiting.length),
      onTap: () => _alwaysFile(
        accountId: r.accountId,
        payee: (r.txnPayee ?? '').trim(),
        category: c,
        pay: pay,
        label: label ?? c.name,
        waiting: waiting,
      ),
    );
  }

  /// The rows remembering [c] for [r]'s payee would file now, other than
  /// [r]: null when there's nothing to remember (no payee, the holding
  /// category, or remembered so already).
  List<int>? _alwaysWaiting(RegisterRow r, AccountInfo c, {PaySchedule? pay}) {
    final data = _data;
    final name = (r.txnPayee ?? '').trim();
    if (data == null || name.isEmpty || isUncategorized(c)) return null;
    if (r.kind != RowKind.simple) return null;
    // Already remembered so, by these words or by wider ones.
    final covering = PayeeRuleInfo.pick(
      data.payeeRules,
      r.accountId,
      name,
      r.memo,
      amount: r.amount,
    );
    if (covering != null &&
        covering.categoryId == c.id &&
        covering.payId == pay?.id) {
      return null;
    }
    final holding = _uncategorizedId(data);
    final period = budgetPeriod(today, data.periodSchedule);
    // As the new line would file them: this period's (owner, 2026-10-26),
    // not one a longer line wins.
    final probe = PayeeRuleInfo(
      id: -1,
      spellings: [PayeeSpelling(PayeeMatch.starts, name)],
      categoryId: c.id,
      payId: pay?.id,
      accountIds: {r.accountId},
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    final waiting = [
      for (final x in data.registerFor(r.accountId).posted)
        if (x.txnId != r.txnId &&
            holding != null &&
            x.categoryId == holding &&
            !x.date.isBefore(period.start) &&
            !x.date.isAfter(period.end) &&
            PayeeRuleInfo.pick(
                  [...data.payeeRules, probe],
                  r.accountId,
                  x.payeeWritten,
                  x.memo,
                  amount: x.amount,
                )?.id ==
                -1)
          x.txnId,
    ];
    return waiting;
  }

  /// The offer taken: the payee is remembered (a rule on this account, by
  /// the start of its name; one already going by these words on this
  /// account is changed, not doubled) and the rows of it still waiting move
  /// now. One undo. With [row], the row's own change (a pick in its
  /// Category list with the box at its foot ticked) is already written: it
  /// goes in the same undo.
  Future<void> _alwaysFile({
    required int accountId,
    required String payee,
    required AccountInfo category,
    required String label,
    PaySchedule? pay,
    required List<int> waiting,
    ({String said, Future<void> Function() undo, Future<void> Function() redo})?
    row,
    List<String> also = const [],
  }) async {
    final t = context.t;
    Remembered? remembered;
    var previous = <int, int>{};
    var paychecks = <PayTaken>[];
    Future<void> write() async {
      if (remembered case final r?) {
        await _redoRemembered(r);
      } else {
        remembered = await db.rememberPayee(
          accountId: accountId,
          payee: payee,
          categoryId: category.id,
          payId: pay?.id,
        );
      }
      if (pay == null) {
        previous = waiting.isEmpty
            ? {}
            : await db.setCategoryMany(
                transactionIds: waiting,
                accountId: accountId,
                categoryId: category.id,
                // Only rows still in Not categorized: one filed by hand
                // while the popup was up stays (code review, 2026-10-26).
                onlyFrom: _uncategorizedId(_data!),
              );
        return;
      }
      // Oldest first, so each paycheck takes its own payday's place.
      paychecks = [
        for (final id in waiting.reversed)
          await db.takeAsPay(
            transactionId: id,
            accountId: accountId,
            scheduleId: pay.id,
            today: today,
          ),
      ];
    }

    try {
      await write();
    } catch (e) {
      debugPrint('Remembering a payee failed: $e');
      // The row's own change was written: it keeps its undo.
      if (row != null) {
        _did(row.said, toast: false, undo: row.undo, redo: row.redo);
      }
      if (mounted) _showFailure(t.ledgerCouldntChangeCategory, error: e);
      return;
    }
    if (!mounted) return;
    final filed = pay == null ? previous.length : paychecks.length;
    // Remembered as something else before: said, not replaced quietly (#148).
    final data = _data;
    final was = remembered?.was;
    final before = was == null || data == null
        ? null
        : _ruleLabel(t, data, was, _payChoices(data));
    final said = before == null || before == label
        ? t.ledgerAlwaysFiled(filed, label)
        : [
            t.ledgerAlwaysFiled(0, label),
            t.ledgerRememberedBefore(before),
            if (filed > 0) t.ledgerMoreRowsFiled(filed),
          ].join(' · ');
    _did(
      // The undo's popup doesn't say rows were filed: they're back.
      row?.said ?? t.ledgerAlwaysFiled(0, label),
      // What it was before comes first: the rows filed were in Not
      // categorized, not in the old category.
      // With the row's own change, not "Filed under Groceries" first:
      // "Groceries remembered" already says where it went.
      message: [said, ...also].join(' · '),
      detail: payee,
      undo: () async {
        for (final p in paychecks.reversed) {
          await db.undoTakeAsPay(p);
        }
        await db.restoreCategories(previous, accountId);
        await _forgetRemembered(remembered!);
        if (row != null) await row.undo();
      },
      redo: () async {
        if (row != null) await row.redo();
        await write();
      },
    );
  }

  // ---------- payees ----------

  /// The account a payee's rows are money moved to or from (#117), or
  /// null for a category.
  AccountInfo? _movedTo(LedgerData data, PayeeRuleInfo rule) =>
      payeeMovedTo(data, rule);

  /// A payee saved from its Edit on the Payees page: new ([before] null)
  /// or changed. The popup offers to file the rows it fits that are still
  /// in Not categorized; rows already in a category are never moved
  /// (owner, 2026-10-12: "that would be really bad").
  Future<bool> _savePayeeRule(
    PayeeRuleInfo? before,
    PayeeRuleInfo after,
  ) async {
    final data = _data;
    if (data == null) return false;
    final t = context.t;
    // Two payees can't go by one set of words on one account: the Edit
    // stays open, and the popup names the one that is there. A twin this
    // line already had (the same payee remembered on two computers) is
    // taken into it instead: deleted with this Save, in its one undo.
    final (:twins, :clash) = payeeOverlaps(data, before, after);
    if (clash != null) {
      _showFailure(
        t.payeesAlreadyListed(
          // As the line already there writes it.
          clash.sharedWith(after)!.text,
          _ruleLabel(t, data, clash, _payChoices(data)),
        ),
      );
      return false;
    }
    final PayeeSaved written;
    try {
      written = await writePayee(db, before, after, twins);
    } catch (e) {
      debugPrint('Saving a payee failed: $e');
      if (mounted) _showFailure(t.ledgerCouldntSave, error: e);
      return false;
    }
    final saved = written.saved;
    if (!mounted) return true;
    final label = _ruleLabel(t, data, saved, _payChoices(data));
    final waiting = _waitingFor(data, saved, today);
    // Rows already in that it fits and that don't show its name: never
    // renamed by Save itself, offered (the owner's ledger is theirs).
    final unnamed = _unnamedFor(data, saved);
    _did(
      switch (_movedTo(data, saved)) {
        final a? => t.payeesTransferRemembered(a.name),
        null => t.ledgerAlwaysFiled(0, label),
      },
      detail: saved.title,
      more: waiting.isEmpty
          ? null
          : (
              label: t.payeesFileWaiting(waiting.length),
              onTap: () => _fileWaiting(saved, waiting, label),
            ),
      also: unnamed.isEmpty
          ? null
          : (
              label: t.payeesShowName(unnamed.length, saved.shownAs.trim()),
              onTap: () => _showNameOn(saved, unnamed),
            ),
      undo: () {
        // An Edit open on it would hold what was undone.
        _payeesKey.currentState?.changed(saved.id);
        return written.undo();
      },
      redo: () {
        _payeesKey.currentState?.changed(saved.id);
        return written.redo();
      },
    );
    return true;
  }

  /// Delete on the Payees page: the app stops putting that payee in the
  /// category by itself. Rows already filed stay where they are. The rule
  /// is kept as deleted, so an import doesn't put the payee back where it
  /// went last.
  Future<void> _deletePayeeRule(PayeeRuleInfo rule) async {
    final data = _data;
    if (data == null) return;
    final t = context.t;
    final gone = rule.copyWith(deleted: true);
    try {
      await db.putPayeeRule(gone);
    } catch (e) {
      debugPrint('Deleting a payee failed: $e');
      if (mounted) _showFailure(t.ledgerCouldntSave, error: e);
      return;
    }
    if (!mounted) return;
    _did(
      t.payeesDeleted,
      message: switch (_movedTo(data, rule)) {
        final a? => t.payeesDeletedTransfer(a.name),
        null => t.payeesDeletedMessage(
          _ruleLabel(t, data, rule, _payChoices(data)),
        ),
      },
      detail: rule.title,
      undo: () {
        _payeesKey.currentState?.changed(rule.id);
        return db.putPayeeRule(rule);
      },
      redo: () {
        _payeesKey.currentState?.changed(rule.id);
        return db.putPayeeRule(gone);
      },
    );
  }

  /// The rows a payee fits that are still in Not categorized, filed under
  /// its category now (as its pay's paychecks, for a pay). One undo; the
  /// payee itself is left as it is.
  Future<void> _fileWaiting(
    PayeeRuleInfo rule,
    List<RegisterRow> waiting,
    String label,
  ) async {
    final t = context.t;
    final fileData = _data;
    if (fileData == null) return;
    final filing = WaitingFiling(db, fileData, rule, waiting, today);
    Future<void> write() => filing.write();
    try {
      await write();
    } catch (e) {
      debugPrint('Filing a payee’s rows failed: $e');
      if (mounted) _showFailure(t.ledgerCouldntChangeCategory, error: e);
      return;
    }
    if (!mounted) return;
    // Filed, and still under the bank's words: the name is offered again.
    final data = _data;
    final unnamed = data == null
        ? const <RegisterRow>[]
        : _unnamedFor(data, rule);
    _did(
      switch (data == null ? null : _movedTo(data, rule)) {
        final a? => t.payeesFiledTransfer(waiting.length, a.name),
        null => t.payeesFiled(waiting.length, label),
      },
      detail: rule.title,
      more: unnamed.isEmpty
          ? null
          : (
              label: t.payeesShowName(unnamed.length, rule.shownAs.trim()),
              onTap: () => _showNameOn(rule, unnamed),
            ),
      undo: filing.undo,
      redo: write,
    );
  }

  /// The rows already in the ledger that would show [rule]'s name had
  /// they come in after it was given, and don't: brought in from a bank
  /// file (a row typed by hand, here or on a phone, says what the person
  /// wrote), and this payee's by the same test an import makes, so not one
  /// a longer line wins or money out of a pay's payee (budget review,
  /// 2026-11-18). None when it has no name.
  List<RegisterRow> _unnamedFor(LedgerData data, PayeeRuleInfo rule) =>
      payeeUnnamedFor(data, rule);

  /// The offer after a payee with a name is saved, taken: its rows already
  /// in show the name, each keeping the bank's words in its memo, as a row
  /// brought in from now on would. One undo; the payee is left as it is.
  Future<void> _showNameOn(PayeeRuleInfo rule, List<RegisterRow> rows) async {
    final t = context.t;
    final name = rule.shownAs.trim();
    final ids = {for (final r in rows) r.txnId};
    var previous = <int, PayeeBefore>{};
    Future<void> write() async {
      previous = await db.renamePayeeMany(transactionIds: ids, name: name);
    }

    try {
      await write();
    } catch (e) {
      debugPrint('Showing a payee’s name on its rows failed: $e');
      if (mounted) _showFailure(t.ledgerCouldntSave, error: e);
      return;
    }
    if (!mounted || previous.isEmpty) return;
    _did(
      t.payeesNameShown(previous.length, name),
      undo: () => db.restorePayees(previous),
      redo: write,
    );
  }

  // ---------- setup ----------

  /// The write that marks setup as begun is on its way.
  bool _beginningSetup = false;

  /// Setup is on screen and nothing says so yet: the day its balances are
  /// as of is kept, which also keeps setup open once an account exists, and
  /// the ledger is the person's own from here.
  /// [data] is the open budget's view: a budget made later has a setup of
  /// its own (#675), and the ledger was the person's already.
  void _beginSetup(LedgerData data) {
    if (_beginningSetup || data.prefs[SetupKeys.date] != null) return;
    _beginningSetup = true;
    final budget = data.viewing?.id;
    () async {
      try {
        await db.transaction(() async {
          if (budget == null) {
            await db.setPreference(AppDatabase.startedKey, dateKey(today));
          }
          await db.setPreference(
            BudgetListKeys.own(SetupKeys.date, budget),
            dateKey(today),
          );
        });
      } catch (e) {
        debugPrint('Starting setup failed: $e');
      } finally {
        _beginningSetup = false;
      }
    }();
  }

  /// An account and what's in it on setup's one date: one write, one undo.
  Future<void> _setupAddAccount(
    String name,
    AccountType type,
    bool cash,
    Currency currency,
    int? typed,
  ) async {
    final data = _data?.budgetView();
    if (data == null) return;
    final date = setupDate(data, today);
    late int id;
    int? balance;
    try {
      await db.transaction(() async {
        id = await db.createAccount(
          name: name,
          type: type,
          currency: currency,
          cash: cash,
          // Into the budget being set up (#675).
          budget: _openBudget,
        );
        if (typed != null && typed != 0) {
          // What's owed is typed positive, as the bank shows it.
          balance = await db.postOpeningBalance(
            accountId: id,
            date: date,
            balance: type == AccountType.liability ? -typed : typed,
          );
        }
      });
    } catch (e) {
      debugPrint('Add account failed: $e');
      if (mounted) _showFailure(context.t.ledgerCouldntAddAccount, error: e);
      return;
    }
    if (!mounted) return;
    final txn = balance;
    // The row appearing is the confirmation.
    _did(
      context.t.ledgerAdded(name),
      undo: () => db.transaction(() async {
        if (txn != null) {
          _expect((await db.softDeleteMany([txn])).length == 1);
        }
        _expect(await db.deleteEmptyAccount(id));
      }),
      redo: () => db.undeleteAccount(DeletedAccount(id, [?txn])),
      toast: false,
    );
  }

  Future<void> _setupRemoveAccount(AccountInfo account) async {
    final t = context.t;
    late DeletedAccount done;
    if (!await _accountWrite(
      () async => done = await db.deleteAccount(account.id),
    )) {
      return;
    }
    _did(
      t.ledgerDeleted(account.name),
      undo: () => db.undeleteAccount(done),
      redo: () async => done = await db.deleteAccount(account.id),
    );
  }

  /// The one date changed: every balance typed so far moves to it.
  Future<void> _setupSetDate(DateTime date) async {
    final old = _data?.budgetView().prefs[SetupKeys.date];
    final key = dateKey(date);
    if (old == key) return;
    final t = context.t;
    // The open budget's setup's (#675).
    final budget = _openBudget;
    final dateKeyOf = _own(SetupKeys.date);
    late Map<int, String> was;
    Future<void> write() => db.transaction(() async {
      was = await db.redateOpeningBalances(date, budget: budget);
      await db.setPreference(dateKeyOf, key);
    });
    if (!await _accountWrite(write)) return;
    _did(
      t.setupDateChanged,
      undo: () => db.transaction(() async {
        await db.setTransactionDates(was);
        await db.setPreference(dateKeyOf, old);
      }),
      redo: write,
      toast: false,
    );
  }

  /// Setup is left for the ledger, and doesn't open again. What the
  /// budget uses of the money already in the accounts is Had before the
  /// budget (#475), and the budget begins in today's period, all in one
  /// write and one undo, which opens setup again as it was.
  Future<void> _finishSetup(Currency? saveIn) async {
    final t = context.t;
    late SetupDone done;
    final ok = await _accountWrite(() async {
      done = await finishSetup(
        db,
        budget: _openBudget,
        today: today,
        safetyNetName: t.planFundCategoryName,
        saveIn: saveIn,
      );
    }, what: 'category');
    if (!ok) return;
    _did(t.setupFinished, toast: false, undo: done.undo, redo: done.redo);
    if (!mounted) return;
    // On to the Budget page, where the walkthrough's band says what's next.
    setState(() {
      _section = AppSection.budget;
      _all = false;
      _newAccount = false;
    });
  }

  // ---------- budgets (#675) ----------

  /// The budget this computer has open in [d]: the one its own setting
  /// names, while that budget still exists; else the first (null).
  int? _openBudgetIn(LedgerData d) => d.openHere;

  /// The budget the screen shows: null is the first.
  int? get _openBudget => _data?.viewing?.id;

  /// [key] as the open budget keeps it, when it's one each budget keeps for
  /// itself (#675).
  String _own(String key) => BudgetListKeys.own(key, _openBudget);

  /// Opens budget [id] (null: the first). Only this computer's setting
  /// changes; the next snapshot shows it, and an account of the budget
  /// left open takes the register.
  Future<void> _showBudget(int? id) async {
    if (id == _openBudget) return;
    if (!_mayLeave()) return;
    _endReconcile();
    _leaveSavings(id);
    await db.setPreference(SyncKeys.openBudget, id?.toString());
  }

  /// Savings is the first budget's only (#675): opening another from it
  /// goes to that budget's Budget page.
  void _leaveSavings(int? id) {
    if (id != null && _section == AppSection.savings) {
      setState(() {
        _section = AppSection.budget;
        _selected = null;
      });
    }
  }

  /// Asks a name, makes the budget and opens it. Undo takes it out again
  /// and opens the budget that was open.
  Future<void> _newBudget() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _NewBudgetWindow(),
    );
    if (name == null || !mounted) return;
    final was = _openBudget;
    final int id;
    try {
      id = await db.createBudget(name);
      _leaveSavings(id);
      await db.setPreference(SyncKeys.openBudget, '$id');
    } catch (e) {
      if (mounted) _showFailure(context.t.ledgerCouldntSave, error: e);
      return;
    }
    if (!mounted) return;
    _did(
      context.t.budgetsMade(name),
      // Opening it says it was made: no toast (as for a new account).
      toast: false,
      undo: () async {
        await db.setPreference(SyncKeys.openBudget, was?.toString());
        await db.removeBudget(id);
      },
      redo: () async {
        await db.createBudget(name, id: id);
        await db.setPreference(SyncKeys.openBudget, '$id');
      },
    );
  }

  /// Delete… on a budget (#675, piece 6): its window says what it holds and
  /// asks whether its accounts and categories move into the first budget
  /// or go too; then it goes, with Undo.
  Future<void> _deleteBudget(BudgetInfo b) async {
    final data = _data;
    if (data == null || b.isFirst) return;
    // The sidebar's trash icon is a click from the register (#788): a row
    // half typed stays put, as it does when switching budgets.
    if (!_mayLeave()) return;
    final keep = await showDialog<bool>(
      context: context,
      builder: (_) => DeleteBudgetWindow(data: data, budget: b),
    );
    if (keep == null || !mounted) return;
    // Leave the open account if it is the budget's, or the budget is open:
    // its reconcile, its row being edited, its new row.
    final open = _accountId == null ? null : data.accounts[_accountId];
    if (_openBudget == b.id || (open != null && open.budgetId == b.id)) {
      _endReconcile();
      setState(() {
        _selected = null;
        _editing = null;
        _adding = false;
      });
    }
    final t = context.t;
    final name = budgetNameOf(t, b);
    late DeletedBudget done;
    try {
      done = await db.deleteBudget(b.id!, keep: keep);
    } catch (e) {
      if (mounted) _showFailure(t.ledgerCouldntSave, error: e);
      return;
    }
    if (!mounted) return;
    _did(
      t.budgetsDeleted(name),
      undo: () => db.restoreBudget(done),
      redo: () async => done = await db.deleteBudget(b.id!, keep: keep),
    );
  }

  /// Names [b] [name], with undo.
  Future<void> _renameBudget(BudgetInfo b, String name) async {
    final t = context.t;
    final old = b.name;
    await db.renameBudget(b.id, name);
    if (!mounted) return;
    _did(
      t.ledgerRenamed(budgetNameOf(t, b), name),
      undo: () => db.renameBudget(b.id, old),
      redo: () => db.renameBudget(b.id, name),
    );
  }

  // ---------- accounts ----------

  void _openNewAccount() {
    if (!_mayLeave()) return;
    setState(() {
      _endReconcile();
      _section = AppSection.ledger;
      _newAccount = true;
      _selected = null;
      _adding = false;
    });
  }

  Future<void> _createAccount(
    String name,
    AccountType type,
    Currency currency,
    bool cash,
    String? rate,
  ) async {
    final int id;
    try {
      id = await db.createAccount(
        name: name,
        type: type,
        currency: currency,
        cash: cash,
        // Into the budget that's open (owner, 2026-11-29, #675).
        budget: _openBudget,
      );
    } catch (e) {
      debugPrint('Add account failed: $e');
      if (mounted) _showFailure(context.t.ledgerCouldntAddAccount, error: e);
      return;
    }
    // Kept for Savings, step 2, once the account is there: a rate that
    // can't be kept is said on its own, and the account still opens. Undo
    // leaves it, unread, beside the account; redo brings both back.
    if (rate != null) {
      try {
        await db.setPreference(ReadyKeys.rate(id), rate);
      } catch (e) {
        debugPrint('Interest rate not kept: $e');
        if (mounted) _showFailure(context.t.ledgerCouldntKeepRate, error: e);
      }
    }
    if (!mounted) return;
    setState(() {
      _newAccount = false;
      _all = false;
      _accountId = id;
      _pendingAccountId = id;
    });
    // The account appearing is the confirmation; ⌘Z takes it away again, but
    // only while it's still empty: undo never deletes rows unasked.
    _did(
      context.t.ledgerAdded(name),
      undo: () async => _expect(await db.deleteEmptyAccount(id)),
      redo: () => db.undeleteAccount(DeletedAccount(id, const [])),
      toast: false,
    );
  }

  /// The balance question answered. Empty posts nothing: the account starts
  /// at ₮0 with the entry row open.
  Future<void> _startAccount(
    AccountInfo account,
    int? typed,
    DateTime date,
  ) async {
    if (typed == null || typed == 0) {
      _startedEmpty.add(account.id);
      _newEntry();
      return;
    }
    final t = context.t;
    // A card's balance is typed as what's owed, positive, as the bank shows it.
    final balance = account.isOwed ? -typed : typed;
    final int id;
    try {
      id = await db.postOpeningBalance(
        accountId: account.id,
        date: date,
        balance: balance,
      );
    } catch (e) {
      debugPrint('Opening balance failed: $e');
      _showFailure(t.ledgerCouldntSaveBalance, error: e);
      return;
    }
    // The bank's number already holds everything cleared, so what's left to
    // type is what hasn't: the entry row opens. No toast (owner, 2026-09-30):
    // the account was just made on purpose; ⌘Z still takes the balance back.
    _newEntry();
    _did(
      t.startOpeningBalance,
      undo: () async => _expect((await db.softDeleteMany([id])).length == 1),
      redo: () => db.restoreMany([id]),
      toast: false,
    );
  }

  /// Runs an account write; a failure says so instead of vanishing.
  Future<bool> _accountWrite(
    Future<void> Function() write, {
    String what = 'account',
  }) async {
    try {
      await write();
      return mounted;
    } catch (e) {
      debugPrint('Change to $what failed: $e');
      if (mounted) {
        final t = context.t;
        _showFailure(error: e, switch (what) {
          'pay' => t.ledgerCouldntChangePay,
          'budget period' => t.ledgerCouldntChangeBudgetPeriod,
          'category' => t.ledgerCouldntChangeCategory,
          _ => t.ledgerCouldntChangeAccount,
        });
      }
      return false;
    }
  }

  /// The open row, editor and entry row belong to the account leaving view.
  void _leaveAccount(AccountInfo account) {
    if (_accountId != account.id) return;
    _endReconcile();
    setState(() {
      _selected = null;
      _editing = null;
      _adding = false;
    });
  }

  // ---------- categories ----------

  /// What [c] has assigned for [period]. Quiet, like clearing a row: on
  /// payday it's typed a dozen times in a row, and ⌘Z takes any of them
  /// back. The first amount ever also fixes the day the budget began and
  /// its currency, so neither moves on its own later.
  /// Once, at the first launch with #468 (owner, 2026-11-15: "Split
  /// November and later now"): every category's Assigned for this month
  /// and later, still all on its month's 1st, is kept by paycheck as a new
  /// one would be. Totals don't change, only the days they're kept on;
  /// earlier months, finished, stay. A copy of the ledger is kept first,
  /// and a popup says so. Not undoable: the app did it, not the person
  /// (owner-corrections); the copy is in Backups.
  Future<void> _splitOldMonths() async {
    final data = await db.loadLedger();
    if (data.prefs[BudgetKeys.splitOnce] != null) return;
    final split = splitScheduleOf(data);
    final from = budgetPeriod(today, null).start;
    // Each category's amounts by month, this month on.
    final byMonth = <DateTime, Map<int, List<BudgetAmount>>>{};
    if (split != null) {
      for (final b in data.budgetAmounts) {
        final d = dateOnly(b.date);
        if (d.isBefore(from)) continue;
        final m = DateTime(d.year, d.month);
        (byMonth[m] ??= {}).putIfAbsent(b.categoryId, () => []).add(b);
      }
    }
    final writes = <DateTime, Map<int, List<({DateTime date, int amount})>>>{};
    for (final MapEntry(key: m, value: cats) in byMonth.entries) {
      final month = budgetPeriod(m, null);
      for (final MapEntry(key: id, value: rows) in cats.entries) {
        final c = data.accounts[id];
        if (c == null) continue;
        if (!rows.every((b) => dateOnly(b.date) == m)) continue;
        final total = rows.fold(0, (s, b) => s + b.amount);
        if (total == 0) continue;
        final plan = data.plans[id];
        // A set amount per a pay is already kept by its own paychecks.
        if (plan?.kind == PlanKind.each && plan?.payScheduleId != null) {
          continue;
        }
        final split2 = byPaychecks(data, c, month, split!, total, today: today);
        if (split2.length < 2) continue;
        (writes[m] ??= {})[id] = split2;
      }
    }
    if (writes.isEmpty) {
      await db.setPreference(BudgetKeys.splitOnce, dateKey(today));
      return;
    }
    // No copy, no change: it's tried again at the next launch.
    try {
      await _backups.keepBeforeSplit(widget.clock());
    } catch (_) {
      return;
    }
    for (final MapEntry(key: m, value: byId) in writes.entries) {
      final month = budgetPeriod(m, null);
      await db.setBudgetAmounts(byId, month.start, month.end);
    }
    await db.setPreference(BudgetKeys.splitOnce, dateKey(today));
    final first = (writes.keys.toList()..sort()).first;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _showToast(context.t.planSplitOnce(monthName(context.t, first.month)));
    });
  }

  /// A budget from before it used all of the money in its accounts (#881):
  /// put right once per budget, without asking (owner, 2026-12-26). Returns
  /// what to say about it, null when Left to assign is as it was. Not
  /// undoable: the app did it, not the person (owner-corrections).
  Future<String?> _correctHadBefore() async {
    // The demo ledger is made up, and made as it should look.
    if (widget.demo) return null;
    try {
      final corrected = await correctHadBefore(db, today);
      return mounted ? hadCorrectedLabel(context.t, corrected) : null;
    } catch (e) {
      debugPrint('Correcting Had before the budget failed: $e');
      return null;
    }
  }

  void _sayAfterFrame(String? said) {
    if (said == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showToast(said);
    });
  }

  Future<void> _writeBegan(List<BudgetBegan> began, {bool back = false}) async {
    for (final b in began) {
      await db.setPreference(b.key, back ? b.was : b.now);
      if (b.currency != null) {
        await db.setPreference(b.currencyKey, back ? null : b.currency);
      }
    }
  }

  /// The popup's words when [b] moved the day the budget began back.
  String? _beganMoved(List<BudgetBegan> began) => began.any((b) => b.moved)
      ? context.t.planBeganMovedBack(
          sayDate(context.t, parseDateKey(began.first.now)),
        )
      : null;

  /// [label] names it for undo when "Assign [amount]" wouldn't say it;
  /// [done] is said in the popup when the amount finished something (it
  /// filled a Savings step). [passes] is the first step (`WalkKeys`) it
  /// answers, passed in the same change.
  Future<void> _setBudgetAmount(
    AccountInfo c,
    BudgetSpan period,
    int amount, {
    String? label,
    String? done,
    String? passes,
  }) async {
    final t = context.t;
    final data = _data!;
    final began = beganBy(data, period.start, [c.currency]);
    final start = period.start, end = period.end;
    final rows = budgetRows(
      data,
      Budget.of(data, start: start, end: end, today: today),
      c,
      period,
      amount,
      today: today,
    );
    Future<List<BudgetAmount>> write() => db.transaction(() async {
      final before = await db.setBudgetAmount(
        c.id,
        start,
        end,
        amount,
        rows: rows,
      );
      await _writeBegan(began);
      if (passes != null) await db.setPreference(passes, 'yes');
      return before;
    });

    late List<BudgetAmount> before;
    if (!await _accountWrite(
      () async => before = await write(),
      what: 'category',
    )) {
      return;
    }
    final moved = _beganMoved(began);
    _did(
      label ??
          t.planAssignUndo(formatMoney(amount, currency: c.currency), c.name),
      // Quiet, unless it filled a Savings step or moved the day the
      // budget began: those are said.
      toast: moved != null || done != null,
      // Two whole sentences when it did both; else what was assigned,
      // then where the budget begins now.
      message: moved == null
          ? done
          : done != null
          ? '$done $moved'
          : '${t.planAssignedTo(formatShort(amount, currency: c.currency), c.name)} · $moved',
      undo: () async {
        await db.restoreBudgetAmounts(c.id, start, end, before);
        await _writeBegan(began, back: true);
        if (passes != null) await db.setPreference(passes, null);
      },
      redo: () async => before = await write(),
    );
  }

  /// Budget's first step after setup (owner, 2026-12-26): [amount] more in
  /// the Safety net, and the step answered, in one undo.
  Future<void> _assignEmergency(Walk walk, BudgetSpan period, int amount) {
    final t = context.t;
    final net = walk.net!;
    final said = formatShort(amount, currency: net.currency);
    return _setBudgetAmount(
      net,
      period,
      walk.netAssigned + amount,
      label: t.planAssignUndo(said, net.name),
      done: t.planAssignedTo(said, net.name),
      passes: WalkKeys.passed(WalkStep.emergency),
    );
  }

  /// "Assign what's planned": each category in [amounts] gets its new
  /// Assigned for [period], in one write and one undo. The page stopped it
  /// where the money runs out ([assignWithin]).
  Future<void> _assignPlanned(
    BudgetSpan period,
    Map<AccountInfo, int> amounts,
  ) async {
    if (amounts.isEmpty) return;
    final t = context.t;
    final data = _data!;
    final began = beganBy(
      data,
      period.start,
      amounts.keys.map((c) => c.currency),
    );
    final start = period.start, end = period.end;
    final b = Budget.of(data, start: start, end: end, today: today);
    final total = amounts.entries.fold(
      0,
      (sum, e) => sum + e.value - (b.lines[e.key.id]?.assigned ?? 0),
    );
    final byId = {
      for (final e in amounts.entries)
        e.key.id: budgetRows(data, b, e.key, period, e.value, today: today),
    };
    late Map<int, List<BudgetAmount>> before;
    Future<void> write() async {
      before = await db.setBudgetAmounts(byId, start, end);
      await _writeBegan(began);
    }

    if (!await _accountWrite(write, what: 'category')) return;
    final moved = _beganMoved(began);
    final currencies = {for (final c in amounts.keys) c.currency};
    // Two currencies' amounts don't add up to one figure.
    final filled = currencies.length > 1
        ? t.planFilledCount(amounts.length)
        : t.planFilled(
            amounts.length,
            formatShort(total, currency: currencies.single),
          );
    _did(
      filled,
      message: moved == null ? null : '$filled · $moved',
      undo: () async {
        await db.restoreBudgetAmountsOf(before, start, end);
        await _writeBegan(began, back: true);
      },
      redo: write,
    );
  }

  /// "Clear October's Assigned" (#100): every amount [categories] have in
  /// [period] goes, back to Not assigned, in one write and one undo. Its
  /// window said what first.
  Future<void> _clearAssigned(
    BudgetSpan period,
    List<AccountInfo> categories,
    String done,
  ) async {
    if (categories.isEmpty) return;
    final start = period.start, end = period.end;
    late Map<int, List<BudgetAmount>> before;
    Future<void> write() async {
      before = await db.setBudgetAmounts(
        {for (final c in categories) c.id: const []},
        start,
        end,
      );
    }

    if (!await _accountWrite(write, what: 'category')) return;
    _did(
      done,
      undo: () => db.restoreBudgetAmountsOf(before, start, end),
      redo: write,
    );
  }

  /// "Fix over-allocation": what each category in [amounts] gives back in
  /// [period], in one write and one undo. Its window said what it does to
  /// the figure at the top.
  Future<void> _takeBack(
    BudgetSpan period,
    Map<AccountInfo, int> amounts,
  ) async {
    if (amounts.isEmpty) return;
    final t = context.t;
    final data = _data!;
    final began = beganBy(
      data,
      period.start,
      amounts.keys.map((c) => c.currency),
    );
    final start = period.start, end = period.end;
    final b = Budget.of(data, start: start, end: end, today: today);
    final byId = {
      for (final e in amounts.entries)
        ...moveRows(
          data,
          b,
          period,
          from: e.key,
          to: null,
          amount: e.value,
          today: today,
        ),
    };
    late Map<int, List<BudgetAmount>> before;
    Future<void> write() async {
      before = await db.setBudgetAmounts(byId, start, end);
      await _writeBegan(began);
    }

    if (!await _accountWrite(write, what: 'category')) return;
    final moved = _beganMoved(began);
    final took = t.planTook(
      amounts.length,
      formatShort(
        amounts.values.fold(0, (s, v) => s + v),
        // One currency's button: its categories are all in it.
        currency: amounts.keys.first.currency,
      ),
    );
    _did(
      took,
      message: moved == null ? null : '$took · $moved',
      undo: () async {
        await db.restoreBudgetAmountsOf(before, start, end);
        await _writeBegan(began, back: true);
      },
      redo: write,
    );
  }

  /// Moves [amount] from [from] to [to] in [period] (#99; ADR 0004 "Move
  /// money between categories"): one's Assigned goes down and the other's
  /// up, in one write and one undo. Null on a side is Not assigned, so only
  /// the other side changes. It's allowed past what [from] has; the box
  /// said by how much first.
  Future<void> _moveBudget(
    BudgetSpan period,
    AccountInfo? from,
    AccountInfo? to,
    int amount,
  ) async {
    if (amount <= 0 || (from == null && to == null)) return;
    final t = context.t;
    final data = _data!;
    final began = beganBy(data, period.start, [?from?.currency, ?to?.currency]);
    final start = period.start, end = period.end;
    final b = Budget.of(data, start: start, end: end, today: today);
    final byId = moveRows(
      data,
      b,
      period,
      from: from,
      to: to,
      amount: amount,
      today: today,
    );
    late Map<int, List<BudgetAmount>> before;
    Future<void> write() async {
      before = await db.setBudgetAmounts(byId, start, end);
      await _writeBegan(began);
    }

    if (!await _accountWrite(write, what: 'category')) return;
    final shown = formatMoney(amount, currency: (from ?? to)!.currency);
    final (label, message) = switch ((from, to)) {
      (final f?, final c?) => (
        t.planMoveUndo(shown, f.name, c.name),
        t.planMoved(shown, f.name, c.name),
      ),
      (null, final c?) => (
        t.planAssignUndo(shown, c.name),
        t.planMovedMore(shown, c.name),
      ),
      (final f?, null) => (
        t.planMoveBackUndo(shown, f.name),
        t.planMovedBack(shown, f.name),
      ),
      _ => throw StateError('a move needs a side'),
    };
    final moved = _beganMoved(began);
    _did(
      label,
      message: moved == null ? message : '$message · $moved',
      undo: () async {
        await db.restoreBudgetAmountsOf(before, start, end);
        await _writeBegan(began, back: true);
      },
      redo: write,
    );
  }

  /// Puts [c] in [currency], paid from [paidFrom] (#180). A new Paid from
  /// is quiet; a change of currency takes back what was assigned and
  /// removes the plan, and says so, with Undo.
  Future<void> _setCategoryMoney(
    AccountInfo c,
    Currency currency,
    int? paidFrom,
  ) async {
    final t = context.t;
    final data = _data!;
    final changed = currency != c.currency;
    if (!changed && data.paidFrom[c.id] == paidFrom) return;
    final assigned = data.budgetAmounts
        .where((b) => b.categoryId == c.id)
        .fold(0, (sum, b) => sum + b.amount);
    final loses = changed && (assigned != 0 || data.plans.containsKey(c.id));
    final label = changed
        ? t.planMoneyCurrencyUndo(c.name, currency.shown)
        : t.planMoneyUndo(c.name);
    // In its new currency it counts from this period on: what was paid
    // in that currency before was never counted against it.
    final fromKey = '${BudgetKeys.fromPrefix}${c.id}';
    final fromWas = data.prefs[fromKey];
    final from = dateKey(budgetPeriod(today, data.periodSchedule).start);
    late CategoryMoney before;
    Future<void> write() async {
      before = await db.setCategoryMoney(
        c.id,
        currency: currency,
        paidFrom: paidFrom,
      );
      if (changed) await db.setPreference(fromKey, from);
    }

    if (!await _accountWrite(write, what: 'category')) return;
    _did(
      label,
      toast: changed,
      message: loses
          ? '$label · ${_moneyChange(t, c, assigned, data.plans.containsKey(c.id))}'
          : null,
      undo: () async {
        await db.restoreCategoryMoney(c.id, before);
        if (changed) await db.setPreference(fromKey, fromWas);
      },
      redo: write,
    );
  }

  /// Saves [c]'s plan, or removes it with null. Saving is quiet (the plan
  /// shows under the name); removing says so, with Undo, and so does a
  /// change that moves money.
  Future<void> _setCategoryPlan(
    AccountInfo c,
    CategoryPlan? plan, {
    String? label,
  }) async {
    final t = context.t;
    // What earlier periods sent back returns to a category that carries
    // over again: the toast says how much.
    final data = _data!;
    final p = budgetPeriod(today, data.periodSchedule);
    int free(LedgerData d) =>
        Budget.of(d, start: p.start, end: p.end, today: today).pools
            .where((pool) => pool.currency == c.currency)
            .firstOrNull
            ?.notAssigned ??
        0;
    final back = free(data) - free(data.withPlan(c.id, plan));
    final named = label != null;
    label ??= plan == null ? t.planRemoveUndo(c.name) : t.planSetUndo(c.name);
    // A dated plan paid from an account keeps its next bill scheduled
    // there from the moment it's saved; undo brings back the very bill
    // the change took away.
    late PlanChange change;
    if (!await _accountWrite(
      () async => change = await db.changeCategoryPlan(c.id, plan, today),
      what: 'category',
    )) {
      return;
    }
    _did(
      label,
      toast: named || plan == null || back > 0,
      message: back > 0
          ? '$label · ${t.planReturns(formatMoney(back, currency: c.currency), c.name)}'
          : null,
      undo: () => db.undoPlanChange(c.id, change),
      redo: () => db.redoPlanChange(c.id, plan, change),
    );
  }

  /// The first-period offer, taken: what was assigned in [period] moves to
  /// the next period, and the budget begins there.
  Future<void> _startBudgetLater(BudgetSpan period, BudgetSpan next) async {
    final t = context.t;
    // The open budget's own amounts and first day (#675).
    final budget = _openBudget;
    final beganKey = _own(BudgetKeys.began);
    final began = _data!.budgetView().prefs[BudgetKeys.began];
    late List<BudgetAmount> moved;
    Future<void> write() async {
      moved = await db.moveBudgetAmounts(
        period.start,
        period.end,
        next.start,
        budget: budget,
      );
      await db.setPreference(beganKey, dateKey(next.start));
    }

    if (!await _accountWrite(write, what: 'category')) return;
    _did(
      t.planStartLaterUndo(sayDate(t, next.start)),
      undo: () async {
        await db.unmoveBudgetAmounts(moved);
        await db.setPreference(beganKey, began);
      },
      redo: write,
    );
  }

  /// The loan's payments come out of [category] (null: of the money not
  /// assigned).
  /// "₮150,000 assigned to Dining out goes back to not assigned", when [c]
  /// holds money in this period's budget; null when it holds none.
  String? _moneyBack(LedgerData data, AccountInfo c) {
    final p = budgetPeriod(today, data.periodSchedule);
    final b = Budget.of(data, start: p.start, end: p.end, today: today);
    final left = b.lines[c.id]?.left ?? 0;
    if (left == 0) return null;
    return context.t.planMoneyBack(
      formatMoney(left, currency: c.currency),
      c.name,
    );
  }

  /// Edit was saved (rule 29): [e] is the category as it should be now.
  /// One change goes the way it always has; several are written together
  /// and undone together.
  Future<void> _saveCategory(AccountInfo c, _CategoryEdit e) async {
    final t = context.t;
    final data = _data!;
    // Edit writes a name with an emoji as "🛒 Groceries"; one stored as
    // "🛒Groceries" that wasn't touched isn't renamed by a Save (#486).
    final asEdit = withEmoji(splitEmoji(c.name).emoji, splitEmoji(c.name).rest);
    final renamed = e.name != c.name && e.name != asEdit;
    // A name another category has is a merge: nothing else applies to one
    // that's gone. Only the emoji changed isn't another name.
    if (renamed &&
        nameKey(e.name) != nameKey(c.name) &&
        _categoryNamed(data, e.name, except: c.id) != null) {
      return _renameCategory(data, c, e.name);
    }
    final oldPlan = data.plans[c.id];
    final currency = e.currency != c.currency;
    final money = currency || data.paidFrom[c.id] != e.paidFrom;
    // A change of currency removes the plan itself.
    final plan = e.plan != (currency ? null : oldPlan);
    final monthKey = ReadyKeys.leftOut(c.id);
    final monthWas = data.prefs[monthKey];
    final month = e.inMonth != inMonthOfExpenses(data, c.id);
    final goalKey = ReadyKeys.goal(c.id);
    final goalWas = data.prefs[goalKey];
    final goal = e.goal != (goalWas == 'yes');
    // A late goal's choice goes with the mark, so it can't come back on
    // its own.
    final lateKey = ReadyKeys.goalLate(c.id);
    final lateWas = data.prefs[lateKey];
    // A fund with no amount (#429).
    final fundKey = BudgetKeys.fund(c.id);
    final fundWas = data.prefs[fundKey];
    final fund = e.fund != (fundWas == 'yes');
    // How important it is (#901).
    final importanceKey = BudgetKeys.importance(c.id);
    final importanceWas = data.prefs[importanceKey];
    final ranked = e.importance != importanceOf(data, c.id);
    // Its group and note (#100).
    final details = e.group != c.budgetGroup || e.note != c.note;
    final changes = [
      renamed,
      money,
      plan,
      month,
      goal,
      fund,
      ranked,
      details,
    ].where((x) => x);
    if (changes.isEmpty) return;
    if (changes.length == 1 &&
        !month &&
        !goal &&
        !fund &&
        !ranked &&
        !details) {
      if (renamed) return _renameCategory(data, c, e.name);
      if (money) return _setCategoryMoney(c, e.currency, e.paidFrom);
      return _setCategoryPlan(c, e.plan);
    }
    final assigned = data.budgetAmounts
        .where((b) => b.categoryId == c.id)
        .fold(0, (sum, b) => sum + b.amount);
    // A plan saved in the new currency takes the old one's place.
    final removesPlan = oldPlan != null && e.plan == null;
    final loses = currency && (assigned != 0 || removesPlan);
    // What earlier periods sent back returns to a category that carries
    // over again, or has no plan now: the toast says how much.
    String? returns;
    if (plan && !currency) {
      final p = budgetPeriod(today, data.periodSchedule);
      int free(LedgerData d) =>
          Budget.of(d, start: p.start, end: p.end, today: today).pools
              .where((pool) => pool.currency == c.currency)
              .firstOrNull
              ?.notAssigned ??
          0;
      final went = free(data) - free(data.withPlan(c.id, e.plan));
      if (went > 0) {
        returns = t.planReturns(
          formatMoney(went, currency: c.currency),
          e.name,
        );
      }
    }
    // In its new currency it counts from this period on.
    final fromKey = '${BudgetKeys.fromPrefix}${c.id}';
    final fromWas = data.prefs[fromKey];
    final from = dateKey(budgetPeriod(today, data.periodSchedule).start);
    late CategoryMoney moneyBefore;
    PlanChange? planChange;
    // The payment a goal's switch took away or scheduled, for undo.
    var goalBills = const <int>[], billsMade = const <int>[];
    Future<void> write() => db.transaction(() async {
      if (renamed) await db.renameAccount(c.id, e.name);
      if (money) {
        moneyBefore = await db.setCategoryMoney(
          c.id,
          currency: e.currency,
          paidFrom: e.paidFrom,
        );
        if (currency) await db.setPreference(fromKey, from);
      }
      // Said before the plan is written: a savings goal has no payment
      // scheduled on its date, and a recurring payment has (#418).
      if (goal) {
        await db.setPreference(goalKey, e.goal ? 'yes' : null);
        await db.setPreference(lateKey, null);
      }
      // The payment a new goal had goes first, so the plan's own change
      // never takes it unrecorded (code review).
      if (goal) goalBills = e.goal ? await db.dropGoalBills(c.id) : const [];
      if (plan) planChange = await db.changeCategoryPlan(c.id, e.plan, today);
      if (goal) {
        billsMade = e.goal || plan
            ? const []
            : await db.ensurePlanBills(today, only: c.id);
      }
      if (month) await db.setPreference(monthKey, e.inMonth ? null : 'yes');
      if (fund) await db.setPreference(fundKey, e.fund ? 'yes' : null);
      if (ranked) await db.setPreference(importanceKey, e.importance.stored);
      if (details) {
        await db.setCategoryDetails(c.id, group: e.group, note: e.note);
      }
    });

    if (!await _accountWrite(write, what: 'category')) return;
    final label = t.planEditedUndo(e.name);
    _did(
      label,
      message: [
        label,
        if (loses) _moneyChange(t, c, assigned, removesPlan),
        ?returns,
      ].join(' · '),
      undo: () => db.transaction(() async {
        if (details) {
          await db.setCategoryDetails(c.id, group: c.budgetGroup, note: c.note);
        }
        if (month) await db.setPreference(monthKey, monthWas);
        if (goal) {
          await db.setPreference(goalKey, goalWas);
          await db.setPreference(lateKey, lateWas);
          await db.dropPlanBills(billsMade);
          await db.bringBackPlanBills(goalBills, c.id);
        }
        if (ranked) await db.setPreference(importanceKey, importanceWas);
        if (fund) await db.setPreference(fundKey, fundWas);
        if (plan) await db.undoPlanChange(c.id, planChange!);
        if (money) {
          await db.restoreCategoryMoney(c.id, moneyBefore);
          if (currency) await db.setPreference(fromKey, fromWas);
          // A plan a currency change took away comes back with its bill.
          await db.ensurePlanBills(today, only: c.id);
        }
        if (renamed) await db.renameAccount(c.id, c.name);
      }),
      redo: write,
    );
  }

  /// A category already called [name], ignoring case, archived included.
  /// Income's name in any language is Income's.
  AccountInfo? _categoryNamed(LedgerData data, String name, {int? except}) =>
      isIncomeName(name) && data.income?.id != except
      ? data.income
      : data.knownCategories
            .where((c) => c.id != except && sameName(c.name, name))
            .firstOrNull;

  /// What the New category window says under a name that's taken, and
  /// what Add does then: a category opens in Edit, an archived one comes
  /// back with these settings. A bank account's name can't be a
  /// category's too (one list of names holds both), so that one stops Add.
  ({String text, bool blocks})? _categoryNameNote(
    String name, {
    bool inRow = false,
  }) {
    final t = context.t;
    final data = _data;
    if (data == null) return null;
    final category = _categoryNamed(data, name);
    if (category != null) {
      return (
        text: category.archived
            ? t.planNameArchived(category.name)
            : inRow
            ? t.planNameIsCategoryInRow(category.name)
            : t.planNameIsCategory(category.name),
        blocks: false,
      );
    }
    final account = data.accounts.values
        .where((a) => !a.isCategory && sameName(a.name, name))
        .firstOrNull;
    if (account != null) {
      return (text: t.planNameIsAccount(account.name), blocks: true);
    }
    return null;
  }

  /// "+ New category" in the entry row (owner, 2026-10-22, #237): the New
  /// category window, with what was typed, in the row's currency, without
  /// Add another. A name that's a category already puts that one in the
  /// row. What's made is in the data before the row is given it.
  Future<AccountInfo?> _newCategoryForRow(
    String name,
    Currency currency,
    int? account,
  ) async {
    final data = _data;
    if (data == null) return null;
    AccountInfo? picked;
    int? madeId;
    await showDialog<void>(
      context: context,
      builder: (_) => _NewCategoryWindow(
        data: () => _data ?? data,
        period: budgetPeriod(today, data.periodSchedule),
        today: today,
        currencies: [currency],
        currency: currency,
        name: name,
        offerAnother: false,
        // Paid from the row's account to begin with (#180).
        paidFrom: account ?? _accountId,
        nameNote: (n) => _categoryNameNote(n, inRow: true),
        onAdd: (e) async {
          final now = _data;
          if (now == null) return _Added.none;
          final existing = _categoryNamed(now, e.name);
          if (existing != null && !existing.archived) {
            picked = existing;
            return _Added.opened;
          }
          return _addCategory(e, made: (id) => madeId = id);
        },
      ),
    );
    if (picked != null || madeId == null) return picked;
    final id = madeId!;
    while (mounted && _data?.accounts[id] == null) {
      try {
        await (_nextData ??= Completer<void>()).future.timeout(
          const Duration(seconds: 2),
        );
      } on TimeoutException {
        break;
      }
    }
    return mounted ? _data?.accounts[id] : null;
  }

  /// Add in the New category window: the category, with its accounts and
  /// plan, in one write and one undo. A name that's taken makes nothing
  /// new, so there's never two of it: a category opens in Edit, and an
  /// archived one comes back with what the window set.
  Future<_Added> _addCategory(
    _CategoryEdit e, {
    ValueChanged<int>? made,
  }) async {
    final t = context.t;
    final data = _data;
    if (data == null) return _Added.none;
    final existing = _categoryNamed(data, e.name);
    if (existing != null) {
      if (!existing.archived) {
        _budgetKey.currentState?.openEdit(existing.id);
        _closeToast();
        return _Added.opened;
      }
      // Back, with the window's settings, as one Add and one undo; and its
      // own name, not the case it was typed in (#163).
      final mark = _history.length;
      await _archiveCategory(existing, false);
      final back = _data?.accounts[existing.id];
      if (back != null) {
        await _saveCategory(back, (
          name: existing.name,
          currency: e.currency,
          paidFrom: e.paidFrom,
          plan: e.plan,
          inMonth: e.inMonth,
          goal: e.goal,
          fund: e.fund,
          importance: e.importance,
          // What it had stays unless the window gave it something new.
          group: e.group ?? existing.budgetGroup,
          note: e.note ?? existing.note,
        ));
      }
      _joinHistory(mark, t.ledgerAdded(existing.name));
      made?.call(existing.id);
      return _Added.made;
    }
    late int id;
    PlanChange? planChange;
    Future<void> settings() async {
      // Said either way: a deleted category's id may come round again.
      await db.setPreference(ReadyKeys.leftOut(id), e.inMonth ? null : 'yes');
      await db.setPreference(ReadyKeys.goal(id), e.goal ? 'yes' : null);
      await db.setPreference(ReadyKeys.goalLate(id), null);
      await db.setPreference(BudgetKeys.fund(id), e.fund ? 'yes' : null);
      await db.setPreference(BudgetKeys.importance(id), e.importance.stored);
      if (e.group != null || e.note != null) {
        await db.setCategoryDetails(id, group: e.group, note: e.note);
      }
    }

    if (!await _accountWrite(
      () => db.transaction(() async {
        id = await db.createCategory(
          e.name,
          currency: e.currency,
          paidFrom: e.paidFrom,
          // A new category goes into the budget that's open (#675).
          budget: _openBudget,
        );
        await settings();
        if (e.plan != null) {
          planChange = await db.changeCategoryPlan(id, e.plan, today);
        }
      }),
      what: 'category',
    )) {
      return _Added.none;
    }
    _did(
      t.ledgerAdded(e.name),
      undo: () => db.transaction(() async {
        if (planChange case final change?) {
          await db.undoPlanChange(id, change);
        }
        await db.setPreference(ReadyKeys.leftOut(id), null);
        await db.setPreference(ReadyKeys.goal(id), null);
        await db.setPreference(BudgetKeys.fund(id), null);
        await db.setPreference(BudgetKeys.importance(id), null);
        _expect(await db.deleteEmptyAccount(id));
      }),
      redo: () => db.transaction(() async {
        await db.undeleteAccount(DeletedAccount(id, const []));
        await settings();
        if (planChange case final change?) {
          await db.redoPlanChange(id, e.plan, change);
        }
      }),
    );
    made?.call(id);
    return _Added.made;
  }

  /// The walkthrough's Add the bill that pays [loan] (#475): the category
  /// is made, and [loan]'s payments come out of it, as its Edit's
  /// Payments come out of says, in one undo. One already called that is
  /// opened, as Add does, and nothing is tied to it.
  Future<_Added> _addCategoryPaying(AccountInfo loan, _CategoryEdit e) async {
    final t = context.t;
    final mark = _history.length;
    int? made;
    final added = await _addCategory(e, made: (id) => made = id);
    final id = made;
    if (added != _Added.made || id == null) return added;
    final key = '${BudgetKeys.loanPrefix}${loan.id}';
    String? was;
    try {
      was = await db.preference(key);
      await db.setLoanCategory(loan.id, '$id');
    } catch (err) {
      _showFailure(t.ledgerCouldntSave, error: err);
      return added;
    }
    _did(
      e.name,
      toast: false,
      undo: () => db.setLoanCategory(loan.id, was),
      redo: () => db.setLoanCategory(loan.id, '$id'),
    );
    _joinHistory(mark, t.ledgerAdded(e.name));
    // The add's own popup undid only half: this one takes back both, and
    // only while it's the newest change, as every popup's Undo does.
    final joined = _history.last;
    _showToast(
      t.ledgerAdded(e.name),
      undo: () async {
        if (!identical(_history.lastOrNull, joined)) {
          _showFailure(t.ledgerUndoNewerFirst(_isMac ? '⌘Z' : 'Ctrl+Z'));
          return;
        }
        await _undo();
      },
    );
    return added;
  }

  /// Renaming onto another category's name is what merging looks like, so
  /// it offers that (the same as Delete with rows moving there).
  Future<void> _renameCategory(
    LedgerData data,
    AccountInfo c,
    String name,
  ) async {
    final t = context.t;
    if (name == c.name) return;
    // An emoji picked or taken off keeps the words: never a merge, even
    // with a dollar category of the same words (#486).
    final other = nameKey(name) == nameKey(c.name)
        ? null
        : _categoryNamed(data, name, except: c.id);
    if (other != null) return _deleteCategory(data, c, into: other);
    final old = c.name;
    if (!await _accountWrite(
      () => db.renameAccount(c.id, name),
      what: 'category',
    )) {
      return;
    }
    _did(
      t.ledgerRenamed(old, name),
      undo: () => db.renameAccount(c.id, old),
      redo: () => db.renameAccount(c.id, name),
    );
  }

  /// Nothing is lost by archiving a category, so no dialog: its rows keep
  /// its name, and it leaves the menus.
  Future<void> _archiveCategory(AccountInfo c, bool archived) async {
    final t = context.t;
    if (!await _accountWrite(
      () => db.setArchived(c.id, archived),
      what: 'category',
    )) {
      return;
    }
    _did(
      archived ? t.ledgerArchived(c.name) : t.ledgerBackInMenus(c.name),
      message: archived ? t.ledgerCategoryArchivedToast(c.name) : null,
      undo: () => db.setArchived(c.id, !archived),
      redo: () => db.setArchived(c.id, archived),
    );
  }

  /// With no rows at all it just goes. With rows, they need a new home: the dialog
  /// asks where, and the delete is a merge. [into] preselects it (a rename
  /// onto another name).
  Future<void> _deleteCategory(
    LedgerData data,
    AccountInfo c, {
    AccountInfo? into,
  }) async {
    final t = context.t;
    final u = data.categoryUsage[c.id];
    final merging = into != null;
    final int anyRows;
    try {
      anyRows = await db.categoryEntryCount(c.id);
    } catch (e) {
      debugPrint('Counting rows failed: $e');
      _showFailure(t.ledgerCouldntChangeCategory, error: e);
      return;
    }
    if (!mounted) return;
    if (anyRows > 0 || into != null) {
      into = await showDialog<AccountInfo>(
        context: context,
        builder: (_) => _DeleteCategoryDialog(
          category: c,
          usage: u,
          rows: anyRows,
          into: into,
          targets: data.categories.where((t) => t.id != c.id).toList(),
        ),
      );
      if (into == null || !mounted) return;
    }
    final target = into;
    late DeletedCategory done;
    if (!await _accountWrite(
      () async => done = await db.deleteCategory(c.id, into: target?.id),
      what: 'category',
    )) {
      return;
    }
    final shown = (u?.rows ?? 0) + (u?.scheduled ?? 0);
    // Rows the page hadn't drawn yet still moved.
    final moved = shown == 0 ? anyRows : shown;
    // Its money goes back unless it moves with the merge: Income holds
    // none, and in another currency it would be read as that one's.
    final back =
        target == null || target.isIncome || target.currency != c.currency
        ? _moneyBack(data, c)
        : null;
    final said = target == null || (!merging && moved == 0)
        ? t.ledgerDeleted(c.name)
        : merging
        ? [
            t.ledgerMergedInto(c.name, target.name),
            if (moved != 0) t.ledgerRowsMoved(moved),
          ].join(' · ')
        : t.ledgerDeletedRowsMovedTo(c.name, moved, target.name);
    _did(
      t.ledgerDeleted(c.name),
      message: [said, ?back].join(' · '),
      undo: () => db.undeleteCategory(done),
      redo: () async => done = await db.deleteCategory(c.id, into: target?.id),
    );
  }

  _AccountActions _actionsFor(LedgerData data, AccountInfo account) =>
      _AccountActions(
        rename: () {
          _openAccount(account.id);
          if (_accountId != account.id || _all) return;
          // A frame later: coming from All accounts or Budget, the title it
          // opens in is only built by then.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _renameRequest++);
          });
        },
        edit: () => _editAccount(data, account),
        archive: () => _archive(data, account),
        delete: () => _deleteAccount(data, account),
        move: data.budgets.length < 2
            ? null
            : () => _moveAccount(data, account),
      );

  /// Move to budget… (#685, the owner's pick: its whole history goes with
  /// it), said first in its window, with undo and redo.
  Future<void> _moveAccount(LedgerData data, AccountInfo account) async {
    final t = context.t;
    final choice = await showDialog<AccountMoveChoice>(
      context: context,
      builder: (_) => _MoveAccountWindow(data: data, account: account),
    );
    if (choice == null || !mounted) return;
    final today = widget.clock();
    late MovedAccount done;
    Future<MovedAccount> move({MovedAccount? redoOf}) => db.moveAccountToBudget(
      account.id,
      choice.to.id,
      today: today,
      redoOf: redoOf,
      plansWith: choice.plansWith,
      startOn: choice.startOn,
    );
    if (!await _accountWrite(() async => done = await move())) return;
    _did(
      t.accountMoved(account.name, budgetNameOf(t, choice.to)),
      undo: () => db.undoAccountMove(done),
      redo: () async => done = await move(redoOf: done),
    );
  }

  /// Stop showing how far [accountId] is from the balance it was given
  /// (#700), with undo.
  Future<void> _hideStated(LedgerData data, int accountId) async {
    final key = statedBalanceKey(accountId);
    final kept = data.prefs[key];
    final stated = statedBalance(kept);
    if (kept == null || stated == null) return;
    final t = context.t;
    final account = data.accounts[accountId];
    final amount = account != null && account.isOwed
        ? -stated.amount
        : stated.amount;
    await db.setPreference(key, null);
    if (!mounted) return;
    _did(
      t.ledgerStatedHidden(
        moneyIn(context, amount),
        sayFullDate(t, stated.day),
      ),
      undo: () => db.setPreference(key, kept),
      redo: () => db.setPreference(key, null),
    );
  }

  /// Import a bank file into [account] (ADR 0002): pick it, read it, show
  /// the columns and the rows, write what the user confirms as one undoable
  /// action. The file type used last on this account is offered first.
  Future<void> _startImport(
    LedgerData data,
    AccountInfo account,
    int cleared, {
    bool starting = false,
  }) async {
    final t = context.t;
    if (!_mayLeave()) return;
    _endReconcile();
    final saved = SavedMapping.decode(
      data.prefs[AppDatabase.importMappingKey(account.id)],
    );
    final excel = XTypeGroup(
      label: t.importExcelFiles,
      extensions: const ['xls', 'xlsx', 'XLS', 'XLSX'],
      uniformTypeIdentifiers: const [
        'com.microsoft.excel.xls',
        'org.openxmlformats.spreadsheetml.sheet',
      ],
    );
    final text = XTypeGroup(
      label: t.importTextFiles,
      extensions: const ['csv', 'txt', 'tsv', 'CSV', 'TXT'],
      uniformTypeIdentifiers: const [
        'public.comma-separated-values-text',
        'public.plain-text',
        'public.tab-separated-values-text',
      ],
    );
    // No uniform type: macOS has none of its own for these, and the
    // extension is enough for it to offer them.
    final ofx = XTypeGroup(
      label: t.importOfxFiles,
      extensions: const ['ofx', 'qfx', 'qbo', 'OFX', 'QFX', 'QBO'],
    );
    final XFile? picked;
    try {
      picked = await openFile(
        acceptedTypeGroups: switch (saved?.kind) {
          FileKind.csv => [text, excel, ofx],
          FileKind.ofx => [ofx, excel, text],
          _ => [excel, text, ofx],
        },
        confirmButtonText: t.ledgerChoose,
      );
    } catch (e) {
      debugPrint('Open dialog failed: $e');
      _showFailure(t.ledgerCouldntOpenFileDialog, error: e);
      return;
    }
    if (picked == null || !mounted) return;
    final OpenedBankFile opened;
    try {
      opened = openBankFile(await picked.readAsBytes(), picked.name, saved);
    } catch (e) {
      debugPrint('Import read failed: $e');
      if (mounted) _showFailure(couldntReadSays(t, e, picked.name), error: e);
      return;
    }
    final (:sheet, :kind, :fits, :mapping) = opened;
    if (!fits && !mapping.hasDate) {
      _showFailure(t.importNoDates(picked.name));
      return;
    }
    if (!mounted) return;
    final pick = await showDialog<ImportPick>(
      context: context,
      builder: (_) => CurrencyScope(
        currency: account.currency,
        child: _ImportDialog(
          accountName: account.name,
          fileName: picked!.name,
          sheet: sheet,
          mapping: mapping,
          fromSaved: fits,
          accountId: account.id,
          currency: account.currency,
          plan: (rows, keys) => db.planImport(account.id, rows, keys),
          cleared: cleared,
          owed: account.isOwed,
          starting: starting,
          today: today,
          periodStart: starting
              ? budgetPeriod(today, data.periodSchedule).start
              : null,
        ),
      ),
    );
    if (pick == null || !mounted) return;
    final uncategorized = t.importUncategorized;
    final ImportRecord record;
    try {
      record = await db.applyImport(
        accountId: account.id,
        plan: pick.plan,
        moveOpening: pick.moveOpening,
        keepStated: pick.keepStated,
        start: pick.start,
        today: today,
        uncategorizedNames: {uncategorized, ...uncategorizedNames}.toList(),
      );
    } catch (e) {
      debugPrint('Import failed: $e');
      if (mounted) {
        switch (e) {
          case final DbException d:
            _showFailure(t.importCouldntImport(dbProblem(t, d)));
          default:
            _showFailure(t.importCouldntImportRows, error: e);
        }
      }
      return;
    }
    if (!mounted) return;
    final label = importDoneLabel(t, record);
    // The file's rows in a bill's category pay it (owner, 2026-10-21),
    // in the same undo as the import.
    final settled = record.added.isEmpty && record.revived.isEmpty
        ? (
            ties: const <_Tie>[],
            unsure: const <BillPayment>[],
            paid: const <int>{},
          )
        // A row brought back may pay a bill too (#664).
        : await _settleIncoming({...record.added.keys, ...record.revived});
    if (!mounted) return;
    final doubt = record.doubts.firstOrNull;
    _did(
      label,
      more: settled.unsure.isNotEmpty
          ? (
              label: t.ledgerShowMoved,
              onTap: () => _askBill(settled.unsure.first),
            )
          : doubt != null
          // The row that may be the same money, where it is.
          ? (
              label: t.ledgerShowMoved,
              onTap: () => _showIn(doubt.accountId, doubt.transactionId),
            )
          : null,
      // One write each way: a tie undone and the import refused would
      // leave half of it.
      undo: () => db.transaction(() async {
        for (final tie in settled.ties.reversed) {
          await tie.undo();
        }
        await db.undoImport(record);
      }),
      redo: () => db.transaction(() async {
        await db.redoImport(record, account.id);
        for (final tie in settled.ties) {
          await tie.redo();
        }
      }),
      message: importSays(
        t,
        record: record,
        account: account,
        accounts: _data?.accounts ?? data.accounts,
        uncategorized: uncategorized,
        billsPaid: settled.ties.length,
        billsToCheck: settled.unsure.length,
      ),
    );
    // Remembered for the next file into this account. The rows are in
    // either way, so a failure here only costs guessing again next time.
    try {
      await db.setPreference(
        AppDatabase.importMappingKey(account.id),
        SavedMapping(
          shape: fileShape(sheet, pick.mapping),
          kind: kind,
          mapping: pick.mapping,
          proven: pick.proven,
        ).encode(),
      );
    } catch (e) {
      debugPrint('Saving the import columns failed: $e');
    }
    _keysBack();
  }

  /// Marks what an account is for on the Savings steps.
  Future<void> _setRole(
    AccountInfo account,
    AccountRole? role,
    String label,
  ) async {
    final old = account.role;
    if (old == role) return;
    if (!await _accountWrite(() => db.setAccountRole(account.id, role))) {
      return;
    }
    _did(
      label,
      undo: () => db.setAccountRole(account.id, old),
      redo: () => db.setAccountRole(account.id, role),
    );
    // Focus stays on what was pressed; if that's gone, [_keepKeys] gives it
    // to the screen's keys.
  }

  /// A click out of a text field drops focus onto the page itself, above
  /// the screen's keys, so ⌘F and ⌘Z went dead until a row was clicked.
  /// Whenever nothing on the page holds focus, the register takes it. A
  /// dialog has its own scope, so this leaves it alone.
  void _keepKeys() {
    if (_registerFocus.context == null) return;
    if (FocusManager.instance.primaryFocus == _registerFocus.enclosingScope) {
      _registerFocus.requestFocus();
    }
  }

  /// A menu closing leaves focus on the page, out of reach of ⌘Z; give it
  /// back to the screen's keys unless someone is typing.
  void _keysBack() {
    if (!_typing) _registerFocus.requestFocus();
  }

  /// The Safety net was looked for this launch.
  bool _safetyNetAsked = false;

  /// The marks a filled fund step leaves ([ReadyKeys.reached]), kept as
  /// the ledger changes: the app's own note of what it saw, so there's no
  /// undo for it and nothing is said. What fails is tried at the next
  /// change.
  var _reachedBusy = false;
  void _keepReached(LedgerData data) {
    // Savings is the first budget's (#675).
    if (_reachedBusy || inSetup(data.viewOfBudget(null))) return;
    final Map<String, String> keep;
    try {
      keep = Readiness.of(data, dateOnly(widget.clock())).reachedToKeep;
    } catch (_) {
      return;
    }
    if (keep.isEmpty) return;
    _reachedBusy = true;
    () async {
      try {
        for (final MapEntry(:key, :value) in keep.entries) {
          await db.setPreference(key, value);
        }
      } catch (_) {
        // Left as it was.
      } finally {
        _reachedBusy = false;
      }
    }();
  }

  /// Safety net is built in (ADR 0004 "Four Savings steps"): a ledger past
  /// setup that has none gets it, once.
  void _ensureSafetyNet(LedgerData data) {
    if (_safetyNetAsked || inSetup(data.viewOfBudget(null))) return;
    if (data.accounts.values.any(isSafetyNet)) return;
    _safetyNetAsked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final name = context.t.planFundCategoryName;
      try {
        await ensureSafetyNet(db, data, name);
      } catch (_) {
        // Tried again the next time the app opens.
      }
    });
  }

  /// A Savings answer or setting. Answers are quiet, like clearing a row;
  /// ⌘Z undoes them. [value] may be worked out from what's stored now:
  /// [from].
  Future<void> _setPref(
    String key,
    String? value,
    String label, {
    bool toast = false,
    String? Function(String? old)? from,
  }) async {
    final t = context.t;
    // A budget's own setting is the open budget's (#675), fixed now so an
    // Undo after switching budgets undoes this one.
    key = BudgetListKeys.own(key, _openBudget);
    late String? old;
    try {
      // Read from the file, not the last ledger shown: two quick clicks
      // mustn't both start from the same old answer (code review,
      // 2026-10-26).
      old = await db.preference(key);
      if (from != null) value = from(old);
      if (old == value) return;
      await db.setPreference(key, value);
    } catch (e) {
      _showFailure(t.ledgerCouldntSave, error: e);
      return;
    }
    _did(
      label,
      toast: toast,
      undo: () => db.setPreference(key, old),
      redo: () => db.setPreference(key, value),
    );
    // Focus stays on what was pressed (code review, 2026-10-26).
  }

  /// Several Savings settings changed by one click, undone together.
  Future<void> _setPrefs(
    Map<String, String?> values,
    String label, {
    bool toast = false,
  }) async {
    final t = context.t;
    values = {
      for (final e in values.entries)
        BudgetListKeys.own(e.key, _openBudget): e.value,
    };
    // In one go, so the page changes once.
    Future<void> write(Map<String, String?> v) => db.transaction(() async {
      for (final e in v.entries) {
        await db.setPreference(e.key, e.value);
      }
    });
    final old = <String, String?>{};
    try {
      for (final key in values.keys) {
        old[key] = await db.preference(key);
      }
      if (values.entries.every((e) => old[e.key] == e.value)) return;
      await write(values);
    } catch (e) {
      _showFailure(t.ledgerCouldntSave, error: e);
      return;
    }
    _did(
      label,
      toast: toast,
      undo: () => write(old),
      redo: () => write(values),
    );
  }

  Future<void> _rename(AccountInfo account, String name) async {
    final t = context.t;
    final old = account.name;
    if (!await _accountWrite(() => db.renameAccount(account.id, name))) return;
    _did(
      t.ledgerRenamed(old, name),
      undo: () => db.renameAccount(account.id, old),
      redo: () => db.renameAccount(account.id, name),
    );
  }

  /// Edit…: the account's name, type, rate and what its payments come out
  /// of, saved as one change with Undo (owner, 2026-11-21).
  Future<void> _editAccount(LedgerData data, AccountInfo account) async {
    final t = context.t;
    final edit = await showDialog<AccountEdit>(
      context: context,
      builder: (_) => _EditAccountDialog(data: data, account: account),
    );
    if (edit == null || !mounted) return;
    late AccountEdited done;
    if (!await _accountWrite(
      () async => done = await editAccount(db, account.id, edit),
    )) {
      return;
    }
    _did(t.accountEdited(edit.name), undo: done.undo, redo: done.redo);
  }

  Future<void> _archive(LedgerData data, AccountInfo account) async {
    final warnings = archiveWarnings(
      account,
      data.balanceOf(account.id),
      data.registerFor(account.id).scheduled,
    );
    // Nothing left behind, nothing to read first.
    if (warnings.isNotEmpty) {
      final t = context.t;
      final go = await showDialog<bool>(
        context: context,
        builder: (_) => _AccountWarning(
          title: t.ledgerArchiveTitle(account.name),
          lines: warnings,
          action: t.ledgerArchiveAction(account.name),
          danger: false,
        ),
      );
      if (go != true || !mounted) return;
    }
    await _setArchived(account, true);
  }

  Future<void> _setArchived(AccountInfo account, bool archived) async {
    final t = context.t;
    if (archived) _leaveAccount(account);
    if (!await _accountWrite(() => db.setArchived(account.id, archived))) {
      return;
    }
    if (!archived) _openAccount(account.id);
    _did(
      archived
          ? t.ledgerArchived(account.name)
          : t.ledgerBackInSidebar(account.name),
      message: archived ? t.ledgerAccountArchivedToast(account.name) : null,
      undo: () => db.setArchived(account.id, !archived),
      redo: () => db.setArchived(account.id, archived),
    );
  }

  Future<void> _deleteAccount(LedgerData data, AccountInfo account) async {
    final t = context.t;
    final preview = data.deletePreview(account.id);
    // Nothing in it and nothing kept elsewhere: nothing to read first.
    final empty = preview.rows == 0 && preview.keptOn.isEmpty;
    final go =
        empty ||
        await showDialog<bool>(
              context: context,
              builder: (_) => _AccountWarning(
                title: t.ledgerDeleteTitle(account.name),
                lines: deleteWarnings(
                  account,
                  data.balanceOf(account.id),
                  preview,
                ),
                action: t.ledgerDeleteAction(account.name),
                danger: true,
              ),
            ) ==
            true;
    if (!go || !mounted) return;
    _leaveAccount(account);
    late DeletedAccount done;
    if (!await _accountWrite(
      () async => done = await db.deleteAccount(account.id),
    )) {
      return;
    }
    // Undo on the toast, as for every change the person makes (owner,
    // 2026-11-21: "We should probably have an undo button on the computer
    // then"), as well as ⌘Z.
    _did(
      t.ledgerDeleted(account.name),
      undo: () => db.undeleteAccount(done),
      redo: () async => done = await db.deleteAccount(account.id),
    );
  }

  /// Saves a copy of everything where the user picks: another drive, a USB
  /// stick. The daily automatic copies stay on this disk.
  Future<void> _backUpTo() async {
    final t = context.t;
    final now = widget.clock();
    final FileSaveLocation? location;
    try {
      location = await getSaveLocation(
        suggestedName: 'BetterBudget ${fileDate(now)}.${Backups.extension}',
        confirmButtonText: t.ledgerBackUpButton,
      );
    } catch (e) {
      debugPrint('Save dialog failed: $e');
      _showFailure(t.ledgerCouldntOpenSaveDialog, error: e);
      return;
    }
    if (location == null) return;
    try {
      await _backups.saveTo(location.path, now);
    } catch (e) {
      debugPrint('Back up failed: $e');
      _showFailure(t.ledgerCouldntBackUp, error: e);
      return;
    }
    await _backups.copiedElsewhere(now);
    if (!mounted) return;
    final name = location.path.split(RegExp(r'[/\\]')).last;
    _showToast(t.ledgerBackedUp(name));
  }

  /// A folder as it's named on screen: its last two parts, which for a Drive
  /// folder reads "My Drive/BetterBudget".
  static String _folderName(String path) => CloudFolder.nameOf(path);

  /// Keeps the whole ledger in a folder the user picks, as an encrypted copy
  /// written again after each change: a folder Google Drive, OneDrive, Box or
  /// Dropbox keeps on this computer (ADR 0005).
  Future<void> _keepInFolder() async {
    final t = context.t;
    final String? picked;
    try {
      picked = await getDirectoryPath(
        confirmButtonText: t.ledgerFolderPickButton,
      );
    } catch (e) {
      debugPrint('Folder dialog failed: $e');
      _showFailure(t.ledgerCouldntOpenSaveDialog, error: e);
      return;
    }
    if (picked == null) return;
    final before = _cloud.value.path;
    final to = picked;
    // A ledger already there is never written over without a look: one
    // this computer can't read is asked about here, and a readable one is
    // taken in or asked about below, as at any other look.
    var replace = false;
    try {
      try {
        await _cloud.keepIn(to, widget.clock());
      } on FolderLedgerUnreadable {
        if (!mounted) return;
        final go = await showDialog<bool>(
          context: context,
          builder: (_) => _AccountWarning(
            title: t.ledgerFolderUnreadableTitle,
            lines: [
              (t) => t.ledgerFolderUnreadableBody(_folderName(to)),
              (t) => t.ledgerFolderUnreadableKept,
            ],
            action: t.ledgerFolderReplace,
            danger: true,
          ),
        );
        if (go != true || !mounted) return;
        replace = true;
        await _cloud.keepIn(to, widget.clock(), replaceUnreadable: true);
      }
    } on FolderLedgerNewer {
      _showFailure(t.ledgerFolderNewerApp);
      return;
    } catch (e) {
      debugPrint('Keeping the ledger in a folder failed: $e');
      _showFailure(t.ledgerFolderCouldnt, error: e);
      return;
    }
    if (!mounted) return;
    final found = _cloud.value.standing;
    _did(
      t.ledgerFolderKept(_folderName(to)),
      undo: () => before == null
          ? _cloud.stop()
          : _cloud.keepIn(before, widget.clock()),
      redo: () => _cloud.keepIn(to, widget.clock(), replaceUnreadable: replace),
      // The folder had a ledger of its own: what is said next is what
      // became of it.
      toast: found == FolderStanding.ok,
    );
    if (found != FolderStanding.ok) await _folderNews(justMoved: true);
  }

  /// Stops writing the copy. The one in the folder is left where it is.
  Future<void> _stopFolder() async {
    final before = _cloud.value.path;
    if (before == null) return;
    await _cloud.stop();
    if (!mounted) return;
    _did(
      context.t.ledgerFolderStopped(_folderName(before)),
      undo: () => _cloud.keepIn(before, widget.clock()),
      redo: _cloud.stop,
    );
  }

  /// Puts back a backup: the daily copies (the picker opens on their folder)
  /// or one saved elsewhere. Shows what it holds against what's here, saves
  /// what's here first, and can be undone. Resolves to whether a backup was
  /// put back.
  Future<bool> _restoreFrom({String? picked}) async {
    if (_restoring) return false;
    final t = context.t;
    // A restore replaces the rows an open edit or reconcile points at.
    if (_editing?.controller.isDirty() ?? false) {
      _showFailure(context.t.ledgerSaveOrDiscard);
      return false;
    }
    _cancelEdit();
    _endReconcile();
    setState(() {
      _selected = null;
      _adding = false;
    });
    final now = widget.clock();
    final String? chosen;
    if (picked != null) {
      chosen = picked;
    } else {
      try {
        chosen = (await openFile(
          acceptedTypeGroups: [
            XTypeGroup(
              label: t.ledgerBackupFileType,
              // A daily copy or a "Back up to…" file, or the ledger as it is
              // stored in a folder ([CloudFolder.fileName]).
              extensions: const ['sqlite', Backups.extension],
            ),
          ],
          initialDirectory: (await _backups.folder())?.path,
          confirmButtonText: t.ledgerChoose,
        ))?.path;
      } catch (e) {
        debugPrint('Open dialog failed: $e');
        _showFailure(t.ledgerCouldntOpenFileDialog, error: e);
        return false;
      }
    }
    if (chosen == null) return false;
    final path = chosen;
    RestoreCandidate? found;
    // Opened by this ledger's own key, as the ledger in a folder has to be
    // for this computer to be kept on it.
    var ownKey = true;
    try {
      found = await _backups.inspect(path, now, compare: true);
    } on RestoreNeedsKeyException {
      // Made under another ledger's key: its own recovery key opens it.
      if (!mounted) return false;
      ownKey = false;
      await showBackupKeyDialog(context, (key) async {
        try {
          found = await _backups.inspect(
            path,
            now,
            backupKey: deriveDataKey(key),
            compare: true,
          );
          return null;
        } on RestoreException catch (e) {
          return restoreProblem(t, e.problem);
        } catch (e) {
          debugPrint('Restore check failed: $e');
          return t.ledgerCouldntReadBackup;
        }
      });
      if (found == null) return false;
    } on RestoreException catch (e) {
      _showFailure(restoreProblem(t, e.problem));
      return false;
    } catch (e) {
      debugPrint('Restore check failed: $e');
      _showFailure(t.ledgerCouldntReadBackup, error: e);
      return false;
    }
    if (!mounted) return false;
    final candidate = found!;
    // The ledger another computer keeps in a folder: this computer can be
    // kept on it in the same step (a second computer set up). Offered only
    // while the ledger here is stored on this computer.
    String? folder;
    if (ownKey && _cloud.loaded.value && _cloud.value.path == null) {
      try {
        folder = await _cloud.folderOfLedger(path);
      } catch (e) {
        debugPrint('The picked file’s folder couldn’t be worked out: $e');
      }
      if (!mounted) {
        await _backups.discard(candidate);
        return false;
      }
    }
    final data = _data;
    // Shared in a folder, a backup of this ledger reaches the other
    // computers as ordinary changes (ADR 0005, step 5): said first.
    final here = data?.prefs[SyncKeys.ledger];
    final sharedPath = _cloud.value.path;
    final sharedIn =
        sharedPath != null &&
            (here == null ||
                candidate.ledger == null ||
                candidate.ledger == here)
        ? _folderName(sharedPath)
        : null;
    String? to;
    // The folder chosen in the Mac's dialog is the one the file was picked
    // in: by its path, or (where the sandbox won't resolve a path it wasn't
    // given) by holding that very file.
    bool holdsPicked(String chosen) {
      if (CloudFolder.sameFolder(chosen, folder!)) return true;
      try {
        final there = File('$chosen/${CloudFolder.fileName}').statSync();
        final was = File(path).statSync();
        return there.type == FileSystemEntityType.file &&
            there.size == was.size &&
            there.modified == was.modified;
      } on FileSystemException {
        return false;
      }
    }

    while (true) {
      final answer = await showDialog<_RestoreAnswer>(
        context: context,
        barrierColor: Colors.black.withValues(alpha: 0.55),
        builder: (_) => _RestoreDialog(
          candidate: candidate,
          transactionsNow: data?.txns.length ?? 0,
          accountsNow: data?.balanceSheetAccounts.length ?? 0,
          folder: folder == null ? null : _folderName(folder),
          macAsks: _cloud.access.folderMustBePicked,
          sharedIn: sharedIn,
          sharedWith: sharedIn == null
              ? const []
              : _cloud.members.values.toList(),
          year: widget.clock().year,
        ),
      );
      if (answer == null || !mounted) {
        await _backups.discard(candidate);
        return false;
      }
      if (folder == null || answer == _RestoreAnswer.restore) break;
      if (!_cloud.access.folderMustBePicked) {
        to = folder;
        break;
      }
      // The Mac gave the app the file and not its folder: its own dialog
      // opens on the folder, to be chosen there.
      String? chosen;
      try {
        chosen = await getDirectoryPath(
          initialDirectory: folder,
          confirmButtonText: t.ledgerUseThisFolder,
        );
      } catch (e) {
        debugPrint('Folder dialog failed: $e');
        _showFailure(t.ledgerCouldntOpenSaveDialog, error: e);
      }
      if (!mounted) {
        await _backups.discard(candidate);
        return false;
      }
      if (chosen != null && holdsPicked(chosen)) {
        to = chosen;
        break;
      }
      // Not chosen, or another folder: back to the question, nothing done.
    }
    return _finishRestore(candidate, to);
  }

  /// Puts [candidate] in place of what's here, and when [to] is the folder
  /// it came from, keeps this computer on that folder's ledger. One action,
  /// with its undo. [nothingHere]: the ledger here was empty, so the popup
  /// has nothing saved to speak of.
  Future<bool> _finishRestore(
    RestoreCandidate candidate,
    String? to, {
    bool nothingHere = false,
  }) async {
    final t = context.t;
    final now = widget.clock();
    var kept = false;
    // The folder's ledger is taken in as the folder's own, with its counts
    // and seal, and the folder kept before anything is scheduled here: the
    // look then finds the two the same and asks nothing.
    Future<RestoreRecord> bringFromFolder(RestoreCandidate from) async {
      var record = await _backups.restore(
        from,
        widget.clock(),
        fromFolder: true,
      );
      // Earlier actions point at rows the restore replaced.
      _history.clear();
      _redo.clear();
      kept = false;
      try {
        await _cloud.keepIn(to!, widget.clock());
        kept = true;
        // The folder's ledger moved on since the file was picked (the other
        // computer wrote, or the sync service delivered a later one): that
        // one is taken in now, before a row scheduled here would make the
        // two look changed apart.
        final theirs = _cloud.theirs;
        final unchanged = _cloud.mineDigest;
        if (_cloud.value.standing == FolderStanding.newer &&
            theirs != null &&
            unchanged != null) {
          final later = await _backups.restore(
            await _backups.inspect(theirs.copy.path, widget.clock()),
            widget.clock(),
            fromFolder: true,
            onlyIfDigest: unchanged,
          );
          record = (
            before: record.before,
            restored: later.restored,
            changes: null,
          );
          await _cloud.check(widget.clock(), fresh: true);
        } else if (_cloud.value.standing == FolderStanding.combine) {
          // On change files the later changes are in the other computer's
          // file: brought in now, the same way, before anything is
          // scheduled here.
          for (
            var i = 0;
            i < 5 && _cloud.value.standing == FolderStanding.combine;
            i++
          ) {
            if (await _cloud.bringIn(widget.clock()) == null) break;
            await _cloud.check(widget.clock(), fresh: true);
          }
        }
      } catch (e) {
        debugPrint('Keeping this computer on the folder failed: $e');
      }
      return record;
    }

    Future<void> schedule() async {
      // A restored file's pay schedules get their next paydays, and its
      // plans their next bills, as at launch.
      try {
        await db.ensurePaydays(today);
        await db.ensurePlanBills(today);
      } catch (e) {
        debugPrint('Scheduling paydays after restore failed: $e');
      }
    }

    late RestoreRecord done;
    try {
      done = await _whileRestoring(() async {
        if (to != null) return bringFromFolder(candidate);
        final record = await _backups.restore(candidate, now);
        _history.clear();
        _redo.clear();
        return record;
      });
    } catch (e) {
      debugPrint('Restore failed: $e');
      if (!mounted) return false;
      _showFailure(t.ledgerCouldntRestore, error: e);
      return false;
    }
    if (!mounted) return false;
    await schedule();
    if (!mounted) return false;
    final label = kept
        ? t.ledgerRestoredOnFolder(_folderName(to!))
        : t.ledgerRestoredFrom(sayFullDate(t, candidate.madeAt));
    // A restore of this ledger wrote its rows as changes: its undo takes
    // back those rows only, so what another computer changed since stays
    // (ADR 0005, step 5), and its redo takes back the undo's.
    var changes = done.changes;
    try {
      changes = await correctRestored(db, changes, today);
    } catch (e) {
      debugPrint('Correcting Had before the budget failed: $e');
    }
    if (!mounted) return false;
    _did(
      label,
      // Off the folder first: what was here before is this computer's own,
      // and isn't written over the ledger the other computers share.
      undo: () async {
        if (to != null) {
          await _cloud.stop();
          await _whileRestoring(
            () =>
                _backups.replaceWith(done.before, widget.clock(), whole: true),
          );
          return;
        }
        final ran = changes;
        if (ran != null) {
          changes = await _whileRestoring(() => db.revertChanges(ran));
          return;
        }
        await _whileRestoring(
          () => _backups.replaceWith(done.before, widget.clock()),
        );
      },
      // On the folder, the step is done again as it was the first time: the
      // ledger there now is the one brought here.
      redo: () async {
        final onFolder = to;
        if (onFolder == null) {
          final ran = changes;
          if (ran != null) {
            changes = await _whileRestoring(() => db.revertChanges(ran));
            return;
          }
          await _whileRestoring(
            () => _backups.replaceWith(done.restored, widget.clock()),
          );
          return;
        }
        final again = await _backups.inspect(
          '$onFolder/${CloudFolder.fileName}',
          widget.clock(),
        );
        done = await _whileRestoring(() => bringFromFolder(again));
        await schedule();
        await _correctHadBefore();
      },
      message: to != null && !kept
          ? t.ledgerRestoredNotOnFolder(_folderName(to))
          : nothingHere
          ? label
          : '$label · ${t.ledgerWhatYouHadIsSaved}',
    );
    return true;
  }

  /// Clears everything for a real start once trying things out is done.
  /// What's here is saved first, and Undo puts it back.
  Future<void> _startNewLedger() async {
    if (_restoring) return;
    final t = context.t;
    if (_editing?.controller.isDirty() ?? false) {
      _showFailure(context.t.ledgerSaveOrDiscard);
      return;
    }
    final data = _data;
    if (data == null) return;
    final keep = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      builder: (_) => _NewLedgerDialog(
        accounts: [
          for (final a in data.balanceSheetAccounts)
            (
              name: a.archived ? t.ledgerArchivedName(a.name) : a.name,
              balance: _balanceText(t, a, data.balanceOf(a.id)),
            ),
        ],
        transactions: data.txns.length,
        first: data.txns
            .map((t) => t.date)
            .fold<DateTime?>(
              null,
              (m, d) => m == null || d.isBefore(m) ? d : m,
            ),
        last: data.txns
            .map((t) => t.date)
            .fold<DateTime?>(null, (m, d) => m == null || d.isAfter(m) ? d : m),
        pay: data.paySchedules.length,
        reconciles: data.reconciliations.length,
        // Income isn't one of theirs: it stays either way.
        categories: data.categories.where((c) => !c.isIncome).length,
        sharedIn: _cloud.value.path == null
            ? null
            : _folderName(_cloud.value.path!),
      ),
    );
    if (keep == null || !mounted) return;
    _cancelEdit();
    _endReconcile();
    setState(() {
      _selected = null;
      _adding = false;
      _all = false;
      _newAccount = false;
    });
    final now = widget.clock();
    OwnChanges erased;
    try {
      erased = await _whileRestoring(() async {
        await _backups.saveBeforeNewLedger(now);
        return db.startNewLedger(now, keepCategories: keep);
      });
    } catch (e) {
      debugPrint('New ledger failed: $e');
      _showFailure(t.ledgerCouldntStartNewLedger, error: e);
      return;
    }
    if (!mounted) return;
    // Earlier actions point at rows that are gone.
    _history.clear();
    _redo.clear();
    // The erase is rows deleted as this computer's changes: its undo takes
    // back those rows only, so what another computer changed since stays,
    // and its redo takes back the undo's (ADR 0005, step 5).
    _did(
      t.ledgerNewLedgerStarted,
      undo: () async =>
          erased = await _whileRestoring(() => db.revertChanges(erased)),
      redo: () async =>
          erased = await _whileRestoring(() => db.revertChanges(erased)),
      message: t.ledgerEverythingErased,
    );
  }

  /// Runs a whole-ledger replace with input blocked, then refreshes what the
  /// entry row suggests, since the payees changed with everything else.
  Future<T> _whileRestoring<T>(Future<T> Function() replace) async {
    setState(() => _restoring = true);
    try {
      return await replace();
    } finally {
      if (mounted) setState(() => _restoring = false);
      _entry.payeeNames = await db.payeeNames();
    }
  }

  /// Takes back the account's latest reconcile, whenever it was done.
  Future<void> _unreconcile(AccountInfo account) async {
    final t = context.t;
    final ReconcileRecord done;
    try {
      done = await db.unreconcileLast(account.id);
    } on NotFoundException {
      return;
    }
    final n = done.entryIds.length;
    final label = t.ledgerReconcileUndone(sayDate(t, done.date));
    _did(
      label,
      undo: () => db.relock(done),
      redo: () => db.unreconcile(done),
      message: n == 0 ? label : '$label · ${t.ledgerBackToCleared(n)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    _lookForLit();
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyN, meta: true): _newEntry,
        const SingleActivator(LogicalKeyboardKey.keyN, control: true):
            _newEntry,
        const SingleActivator(LogicalKeyboardKey.keyF, meta: true): _find,
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): _find,
      },
      child: Focus(
        focusNode: _registerFocus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Scaffold(
          body: StreamBuilder<LedgerData>(
            stream: _ledger,
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(
                  child: Text(
                    context.t.ledgerCouldntOpenLedger(switch (snap.error) {
                      final CipherException e => cipherProblem(context.t, e),
                      NewerLedgerException _ => context.t.ledgerNewerLedger,
                      final e => '$e',
                    }),
                    style: onest(14, color: Mid.coral),
                  ),
                );
              }
              final loaded = snap.data;
              if (loaded == null) return const SizedBox.shrink();
              final incomeWord = context.t.ledgerIncome;
              if (!identical(loaded, _loaded) || incomeWord != _incomeWord) {
                _loaded = loaded;
                _incomeWord = incomeWord;
                _data = loaded.withIncomeNamed(incomeWord)
                  ..viewing = (id: _openBudgetIn(loaded));
                _keepProgramsLook();
                if (_nextData case final next?) {
                  _nextData = null;
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => next.complete(),
                  );
                }
                // A save waiting for this snapshot: its rows may pay bills.
                if (_toSettle.isNotEmpty && !identical(loaded, _settleOver)) {
                  final ids = {..._toSettle};
                  final owed = [..._settleOwed];
                  final settled = _data!;
                  _toSettle.clear();
                  _settleOwed.clear();
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) unawaited(_settleNow(settled, ids, owed));
                  });
                }
              }
              final data = _data!;
              // What the open budget's own pages count (#675).
              final budgetData = data.budgetView();
              final setup = inSetup(data);
              if (setup) _beginSetup(budgetData);
              final accounts = data.openAccounts;
              final current = data.accounts[_accountId];
              // Archived or deleted since: the first open one takes over.
              final account = accounts.contains(current)
                  ? current!
                  : accounts.firstOrNull;
              // A just-added account isn't in this snapshot yet; it will be
              // in the next, so keep it chosen.
              if (current != null && current.id == _pendingAccountId) {
                _pendingAccountId = null;
              }
              if (account != null &&
                  _accountId != account.id &&
                  (current != null ||
                      _pendingAccountId == null ||
                      _accountId != _pendingAccountId)) {
                _accountId = account.id;
                db.payeeNames().then((p) => _entry.payeeNames = p);
              }
              return Stack(
                children: [
                  Row(
                    key: _pageKey,
                    children: [
                      _Sidebar(
                        data: data,
                        runsOut: _runsOut(data),
                        onReportProblem: _reportProblem,
                        openBudget: _openBudget,
                        onOpenBudget: _showBudget,
                        onNewBudget: _newBudget,
                        onDeleteBudget: _deleteBudget,
                        section: _section,
                        firstOut: switch (setup ? null : _firstOut(data)) {
                          final s? when s.date == dateOnly(today) =>
                            context.t.planRunsOutToday,
                          final s? => context.t.forecastRunsOutTag(
                            sayDate(context.t, s.date),
                          ),
                          null => null,
                        },
                        onForecast: (id) => _openRunsOut(data, id),
                        onSection: (sec) {
                          if (!_mayLeave()) return;
                          setState(() {
                            if (sec != _section) _endReconcile();
                            _section = sec;
                            _bar = null;
                            _selected = null;
                          });
                        },
                        setup: setup,
                        selected: setup || _newAccount || _all
                            ? null
                            : account?.id,
                        backupHealth: _backups.health,
                        elsewhere: _backups.elsewhere,
                        folder: _cloud,
                        folderLoaded: _cloud.loaded,
                        now: widget.clock,
                        onSelect: _openAccount,
                        waiting: setup ? 0 : _waiting(data),
                        onWaiting: _openWaiting,
                        allActive: _all && !_newAccount,
                        onAll: () => _openAll(),
                        addingAccount: _newAccount,
                        onAddAccount: _openNewAccount,
                        actionsFor: (a) => _actionsFor(data, a),
                      ),
                      Expanded(
                        child: setup
                            ? _SetupPage(
                                data: budgetData,
                                today: today,
                                onDate: _setupSetDate,
                                onBudgetBy: _budgetBy,
                                onAdd: _setupAddAccount,
                                onRemove: _setupRemoveAccount,
                                onEveryday: (v) => _setPref(
                                  SetupKeys.everyday,
                                  v,
                                  context.t.setupEverydayQ,
                                ),
                                key: _setupKey,
                                onStep: (step) async {
                                  try {
                                    await db.setPreference(
                                      _own(SetupKeys.step),
                                      step,
                                    );
                                  } catch (e) {
                                    debugPrint('Keeping the step failed: $e');
                                  }
                                },
                                onPay: (result, existing) => _applyPay(
                                  result,
                                  existing: existing,
                                  toast: false,
                                ),
                                payHistory: (a, payee, existing) =>
                                    db.payHistory(
                                      a,
                                      scheduleId: existing?.id,
                                      payee: payee,
                                    ),
                                onDone: _finishSetup,
                                // An amount an older version kept in the
                                // other currency means nothing in this one.
                                onSaveIn: (c) => _setPrefs({
                                  SetupKeys.saveIn: c.code,
                                  SetupKeys.emergency: null,
                                }, context.t.setupSaveInQ),
                              )
                            : switch (_section) {
                                AppSection.ledger
                                    when _newAccount || account == null =>
                                  _NewAccountPage(
                                    onCreate: _createAccount,
                                    // The one most accounts are in, not whichever
                                    // is on screen: ₮ for a first account.
                                    currency: mainCurrency(data),
                                    onCancel: account == null
                                        ? null
                                        : () => setState(
                                            () => _newAccount = false,
                                          ),
                                  ),
                                AppSection.ledger when _all => _withSources(
                                  data,
                                  _allBody(data),
                                ),
                                AppSection.ledger => _withSources(
                                  data,
                                  CurrencyScope(
                                    currency: account!.currency,
                                    child: _body(data, account),
                                  ),
                                ),
                                AppSection.settings => _SettingsPage(
                                  health: _backups.health,
                                  backedUp: _backups.elsewhere,
                                  now: widget.clock,
                                  onBackUp: _backUpTo,
                                  onRestore: _restoreFrom,
                                  folder: _cloud,
                                  folderName: _folderName,
                                  onKeepInFolder: _keepInFolder,
                                  onStopFolder: _stopFolder,
                                  onChooseLedger: _chooseLedger,
                                  onNewLedger: _startNewLedger,
                                  version: _version,
                                  encrypted: widget.encrypted,
                                  programs: _ProgramsSettings(
                                    on: _programsOn,
                                    onChanged: _setProgramsOn,
                                  ),
                                  recoveryKeySaved: _keySaved,
                                  onCheckRecoveryKey:
                                      widget.checkRecoveryKey == null
                                      ? null
                                      : _checkRecoveryKey,
                                  appearance: switch (AppearanceScope.maybeOf(
                                    context,
                                  )) {
                                    null => null,
                                    final c => _AppearanceSettings(
                                      value: c.value,
                                      onChanged: (a) => _setAppearance(c, a),
                                      scheme: c.scheme,
                                      onScheme: (x) => _setScheme(c, x),
                                    ),
                                  },
                                  language: switch (LanguageScope.maybeOf(
                                    context,
                                  )) {
                                    null => null,
                                    final c => _LanguageSettings(
                                      value: c.value,
                                      onChanged: (l) => _setLanguage(c, l),
                                    ),
                                  },
                                  dateFormat: switch (DateFormatScope.maybeOf(
                                    context,
                                  )) {
                                    null => null,
                                    final c => _DateFormatSettings(
                                      controller: c,
                                      today: widget.clock(),
                                      onChanged: (s) => _setDateFormat(c, s),
                                    ),
                                  },
                                  problems: switch (widget.problems) {
                                    null => null,
                                    final log => _RecentProblems(
                                      log: log,
                                      now: widget.clock,
                                    ),
                                  },
                                  budget: budgetData.paySchedules.isEmpty
                                      ? null
                                      : _BudgetSettings(
                                          data: budgetData,
                                          onPick: _budgetBy,
                                        ),
                                  budgets: _BudgetsSettings(
                                    budgets: data.budgets,
                                    open: _openBudget,
                                    onOpen: _showBudget,
                                    onRename: _renameBudget,
                                    onNew: _newBudget,
                                    onDelete: _deleteBudget,
                                  ),
                                  register: _RegisterSettings(
                                    showSource:
                                        data.prefs[showSourceKey] != '0',
                                    onShowSource: _setShowSource,
                                    here: db.thisComputer,
                                    computers: _sourcesOf(data).computers,
                                    phones: _sourcesOf(data).phones,
                                    onName: _nameSource,
                                  ),
                                  archived: data.archivedAccounts.isEmpty
                                      ? null
                                      : _ArchivedAccounts(
                                          data: data,
                                          onUnarchive: (a) =>
                                              _setArchived(a, false),
                                        ),
                                ),
                                AppSection.budget => _BudgetPage(
                                  key: _budgetKey,
                                  keep: _budgetEdit,
                                  data: budgetData,
                                  today: today,
                                  onShowRows: (c, period) =>
                                      _openAll(category: c.id, period: period),
                                  onShowAllRows: (c) =>
                                      _openAll(category: c.id),
                                  onShowPeriodRows: (period) =>
                                      _openAll(period: period),
                                  onSetAmount: _setBudgetAmount,
                                  onGoalMoved: (key, value, label) =>
                                      _setPref(key, value, label, toast: true),
                                  onTakeBack: _takeBack,
                                  onAddPaying: _addCategoryPaying,
                                  onEmergency: _assignEmergency,
                                  onWalkPass: (key, label) =>
                                      _setPref(key, 'yes', label),
                                  onStartLater: _startBudgetLater,
                                  onAssignPlanned: _assignPlanned,
                                  onClearAssigned: _clearAssigned,
                                  onMove: _moveBudget,
                                  onSkipBill: _skipBill,
                                  onBringBackBill: _bringBackBill,
                                  onKeepStart: () => _setPref(
                                    BudgetKeys.keptStart,
                                    '1',
                                    context.t.planStartKeep,
                                  ),
                                  onKeysBack: _keysBack,
                                  onAskAgain: () => _setNoRegularPay(false),
                                  onSave: _saveCategory,
                                  onArchive: (c) => _archiveCategory(c, true),
                                  onDelete: (c) => _deleteCategory(data, c),
                                  onEmoji: (c, e) => _renameCategory(
                                    data,
                                    c,
                                    withEmoji(e, splitEmoji(c.name).rest),
                                  ),
                                  onPay: (p) => _openPaySetup(existing: p),
                                  onDeletePay: _deletePay,
                                  onAdd: _addCategory,
                                  nameNote: _categoryNameNote,
                                  onEditOpens: _closeToast,
                                  onUnarchive: (c) =>
                                      _archiveCategory(c, false),
                                ),
                                AppSection.spending => _SpendingPage(
                                  data: data,
                                  today: today,
                                  keep: _spendingKeep,
                                  // This computer's own, as its open
                                  // budget is: nothing to undo.
                                  onView: (view) => unawaited(
                                    db.setPreference(
                                      SyncKeys.reportsView,
                                      view,
                                    ),
                                  ),
                                  // The money with no category: the Not
                                  // categorized tab's rows in the span.
                                  onShowRows: (category, span) => _openAll(
                                    category:
                                        category ?? _uncategorizedId(data),
                                    period: span,
                                  ),
                                ),
                                AppSection.payees => _PayeesPage(
                                  key: _payeesKey,
                                  data: data,
                                  today: today,
                                  pays: _payChoices(data),
                                  keep: _payeeKeep,
                                  actions: _PayeesActions(
                                    save: _savePayeeRule,
                                    delete: _deletePayeeRule,
                                    unnamed: (rule) => _unnamedFor(data, rule),
                                    showName: _showNameOn,
                                    showRows: (label, ids) => _openAll(
                                      rows: (label: label, ids: ids),
                                    ),
                                    unsaved: () => _showFailure(
                                      context.t.ledgerSaveOrDiscard,
                                    ),
                                    // The popup would lie over Cancel and
                                    // Save; ⌘Z still undoes what it said.
                                    opened: _closeToast,
                                  ),
                                ),
                                AppSection.savings => _SavingsPage(
                                  data: data,
                                  today: dateOnly(widget.clock()),
                                  actions: _SavingsActions(
                                    keep: _savingsKeep,
                                    setRole: _setRole,
                                    setPref:
                                        (key, value, label, {toast = false}) =>
                                            _setPref(
                                              key,
                                              value,
                                              label,
                                              toast: toast,
                                            ),
                                    setPrefs: _setPrefs,
                                    assign: (category, total, label) {
                                      // In the period the Budget page is
                                      // on today, where Savings read Not
                                      // assigned from (#461).
                                      _setBudgetAmount(
                                        label: label,
                                        category,
                                        budgetPeriod(
                                          dateOnly(widget.clock()),
                                          data.periodSchedule,
                                        ),
                                        total,
                                      );
                                    },
                                    editCategory: _editCategory,
                                    addGoal: _addGoal,
                                    setPlan: _moveGoal,
                                    setAside: (step, aside, label) => _setPref(
                                      ReadyKeys.setAside,
                                      null,
                                      label,
                                      toast: true,
                                      from: (old) => Readiness.setAsideStored(
                                        old,
                                        step,
                                        aside,
                                      ),
                                    ),
                                  ),
                                ),
                              },
                      ),
                    ],
                  ),
                  if (_restoring)
                    const Positioned.fill(
                      child: ModalBarrier(
                        dismissible: false,
                        color: Color(0x66000000),
                      ),
                    ),
                  if (_toast != null)
                    _Toast(
                      key: _toastKey,
                      toast: _toast!,
                      onPointer: _toastPointerAt,
                      onScroll: _scrollUnderToast,
                      onClose: _closeToast,
                      whyOpen: _whyOpen,
                      onWhy: _toggleWhy,
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Bills of [account] a row already in may have paid: still counted, on
  /// its forecast, until the person says.
  List<RegisterRow> _maybePaid(LedgerData data, AccountInfo account) => [
    for (final p in _payments(data).values)
      if (p.bill.accountId == account.id) p.bill,
  ]..sort((a, b) => a.date.compareTo(b.date));

  Widget _body(LedgerData data, AccountInfo account) {
    final summary = data.summaryFor(account.id);
    final maybePaid = _maybePaid(data, account);
    final register = data.registerFor(account.id);
    // Nothing in it yet: ask what's in it first.
    final fresh =
        register.posted.isEmpty &&
        register.scheduled.isEmpty &&
        !_startedEmpty.contains(account.id);
    _rows = {
      for (final r in [...register.posted, ...register.scheduled]) r.txnId: r,
    };
    // Drop the selection when its row is gone (deleted, other account).
    if (!_rows.containsKey(_selected)) _selected = null;
    if (_editing case final e? when !_rows.containsKey(e.txnId)) {
      // Gone from under its editor (undone, or another computer's change):
      // it closes as Cancel would, after this build.
      _editing = null;
      _dropEditor(e);
    }
    // A bank account has the Projected Balance bars (#405); a card and a
    // wallet the forecast.
    final forecast = hasForecastBars(account)
        ? null
        : _forecastFor(data, account);
    // The pay-period choice is named by its date: the date that forecast
    // would run to, worked out when another span is on.
    final span = _span(data);
    final byPay = forecast == null || span == ForecastSpan.payPeriod
        ? forecast
        : _forecastFor(data, account, span: ForecastSpan.payPeriod);
    final payPeriodEnd = byPay?.payday != null ? byPay!.end : null;
    final ahead = _ahead(data);
    final bars = hasForecastBars(account)
        ? forecastBars(
            data,
            account,
            today: today,
            until: ahead.endFrom(dateOnly(today)),
          )
        : null;
    // The bar by its days: a change to the ledger redraws its sum, and one
    // that moves its days brings the transactions back.
    final bar =
        bars == null || _reconcile != null || _bar?.account != account.id
        ? null
        : [
            ...bars.view(ahead),
            ...bars.stretches,
          ].where((b) => b.from == _bar!.from && b.to == _bar!.to).firstOrNull;
    if (bar == null) _bar = null;
    void onStatusTap(Cleared s) => setState(() {
      final f = switch (s) {
        Cleared.uncleared => RegisterFilter.uncleared,
        Cleared.cleared => RegisterFilter.cleared,
        Cleared.reconciled => RegisterFilter.reconciled,
      };
      // Its rows are what a click on it asks for, not a bar's sum.
      _filter = _filter == f && bar == null ? RegisterFilter.all : f;
      _bar = null;
    });
    // Asked until there's pay anywhere; once there is, an account it
    // doesn't go into doesn't nag, and a click can't start a second Salary
    // by mistake. "I don't have regular pay" said once stops the asking.
    final onAddPay =
        account.isOwed ||
            data.paySchedules.isNotEmpty ||
            data.prefs[noRegularPayKey] == '1'
        ? null
        : () => _openPaySetup(account: account);
    final activeStatus = switch (_filter) {
      _ when bar != null => null,
      RegisterFilter.uncleared => Cleared.uncleared,
      RegisterFilter.cleared => Cleared.cleared,
      RegisterFilter.reconciled => Cleared.reconciled,
      _ => null,
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 14, 28, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Transform.translate(
                    // The name's own padding (it renames in place) stays out
                    // of the left edge the rest of the page lines up on.
                    offset: const Offset(-8, 0),
                    child: _AccountTitle(
                      account: account,
                      onRename: (name) => _rename(account, name),
                      actions: _actionsFor(data, account),
                      renameRequest: _renameRequest,
                    ),
                  ),
                ),
              ),
              if (bars != null && !fresh && _reconcile == null)
                Transform.translate(
                  // The button brings a gap at its right with it.
                  offset: const Offset(8, 0),
                  child: ReconcileBar(
                    reconciledOn: summary.reconciledOn,
                    hovered: _hoveredStatus,
                    active: activeStatus,
                    onStatusTap: onStatusTap,
                    onReconcile: () => _startReconcile(data, account),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (fresh)
            Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: _AccountStart(
                  key: ValueKey('start-${account.id}'),
                  account: account,
                  today: today,
                  onStart: (balance, date) =>
                      _startAccount(account, balance, date),
                  onImport: account.isCash
                      ? null
                      : () => _startImport(data, account, 0, starting: true),
                ),
              ),
            )
          else ...[
            BalanceHeader(
              // Its own per account: a zoom on the forecast (#805) is about
              // one account's days and doesn't carry over to the next.
              key: ValueKey('balance-header-${account.id}'),
              owed: account.isOwed,
              summary: summary,
              forecast: forecast,
              // A category in use with a plan or an amount assigned; one
              // archived or deleted isn't the budget any more.
              maybePaid: maybePaid.length,
              onShowMaybePaid: maybePaid.isEmpty || _reconcile != null
                  ? null
                  : () => _showIn(
                      maybePaid.first.accountId,
                      maybePaid.first.txnId,
                      scheduled: true,
                    ),
              budgeted: data.categories.any(
                (c) =>
                    data.plans.containsKey(c.id) ||
                    data.budgetAmounts.any(
                      (b) => b.categoryId == c.id && b.amount != 0,
                    ),
              ),
              span: span,
              payPeriodEnd: payPeriodEnd,
              customEnd: _customEnd(data),
              onSpan: _setSpan,
              onCustomEnd: _setCustomEnd,
              worstCase: _reconcile != null || forecast == null
                  ? null
                  : WorstCase(
                      today: (_worstToday[data] ??= {}).putIfAbsent(
                        account.id,
                        () => worstCaseToday(data, account, today: today),
                      ),
                      fundsOn: ForecastWorst.funds(data),
                      onChange: _setWorst,
                      band: (until) => forecastBand(
                        data,
                        account,
                        today: today,
                        until: until,
                      ),
                    ),
              putAside: (until, money) => switch (builtUpIn(
                data,
                account,
                today: today,
                until: until,
              )) {
                final b? => builtUpSays(
                  context.t,
                  b,
                  account: account.name,
                  holds: summary.working,
                  money: money,
                ),
                null => null,
              },
              hoveredStatus: _hoveredStatus,
              activeStatus: activeStatus,
              onOpenScheduled: _reconcile == null ? _openScheduled : null,
              // Cash: no statement to reconcile against; it is counted.
              onReconcile: account.isCash
                  ? null
                  : () => _startReconcile(data, account),
              onCount: account.isCash ? () => _startCount(account) : null,
              lastCount: account.isCash ? _lastCount(data, account.id) : null,
              onAddPay: onAddPay,
              reconcile: _count != null && _count!.accountId == account.id
                  ? CountPanel(
                      session: _count!,
                      today: today,
                      rowsSay: (day) => _rowsThrough(data, account.id, day),
                      // No opening balance: more cash than the rows is it.
                      opening: !data
                          .registerFor(account.id)
                          .posted
                          .any((r) => r.kind == RowKind.opening),
                      categories: _countCategories(data, account),
                      holdingName: context.t.importUncategorized,
                      onPick: () => setState(() {}),
                      onSave: () => _saveCount(data, account),
                      onCancel: _endCount,
                    )
                  : _reconcile == null
                  ? null
                  : ReconcilePanel(
                      session: _reconcile!,
                      today: today,
                      check: () => _reconcileCheck(data, summary),
                      onLock: () => _lockReconcile(
                        account,
                        _reconcileCheck(data, summary),
                      ),
                      onAdjust: () => _lockReconcile(
                        account,
                        _reconcileCheck(data, summary),
                        adjust: true,
                      ),
                      onCancel: _endReconcile,
                    ),
              onStatusTap: onStatusTap,
              projected: bars == null
                  ? null
                  : ProjectedBalance(
                      bars: bars,
                      ahead: ahead,
                      open: bar,
                      onAhead: _setAhead,
                      onBar: (b) => _showBar(account, b),
                      onAddPay: onAddPay,
                    ),
            ),
            // Rows still to come in after a file that ended early (#700).
            if (data.statedApart(account.id) case final apart?) ...[
              const SizedBox(height: 12),
              StatedApartLine(
                apart: apart,
                owed: account.isOwed,
                onImport: () => _startImport(data, account, summary.cleared),
                onHide: () => _hideStated(data, account.id),
              ),
            ],
            const SizedBox(height: 20),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (bar != null)
                    BarSum(
                      data: data,
                      account: account,
                      bars: bars!,
                      bar: bar,
                      onBack: _closeBar,
                      onOpenRow: _openScheduled,
                      maybePaid: maybePaid.length,
                      onShowMaybePaid: maybePaid.isEmpty
                          ? null
                          : () => _openScheduled(maybePaid.first),
                    ),
                  // Kept under the sum, so its place in the list is where it
                  // was when the sum goes.
                  Offstage(
                    offstage: bar != null,
                    child: ExcludeFocus(
                      excluding: bar != null,
                      child: RegisterPanel(
                        owed: account.isOwed,
                        accountName: account.name,
                        cash: account.isCash,
                        cashIds: _cashIds(data),
                        posted: register.posted,
                        checked: _checkedHere,
                        checkAnchor: _checkAnchor,
                        everyPosted: () => data.registerAll().posted,
                        scheduled: register.scheduled,
                        reconcileThrough: _reconcile == null
                            ? null
                            : parseRowDate(_reconcile!.date.text, today) ??
                                  today,
                        // A filter by cleared state chosen on a bank account
                        // means nothing on cash, which has no such tab.
                        filter:
                            account.isCash &&
                                const {
                                  RegisterFilter.uncleared,
                                  RegisterFilter.cleared,
                                  RegisterFilter.reconciled,
                                }.contains(_filter)
                            ? RegisterFilter.all
                            : _filter,
                        uncategorizedId: _uncategorizedId(data),
                        looksPaid: billPayments(
                          data,
                          today,
                          uncategorizedId: _uncategorizedId(data),
                        ),
                        accountNamed: (id) => data.accounts[id]?.name,
                        notItFor: (id) => billNotIt(data.prefs, id),
                        billsPaidBy: (r) => billTies(data.prefs, r),
                        uncategorizedFrom: _uncategorizedFrom(data, today),
                        uncategorizedTo: budgetPeriod(
                          today,
                          data.periodSchedule,
                        ).end,
                        search: _search.text,
                        selected: _selected,
                        selectedKey: _selectedKey,
                        editing: _editing,
                        hoveredStatus: _hoveredStatus,
                        // Archived too, so an old row keeps its category when
                        // edited; menus and lists leave them out.
                        categories: data.knownCategories,
                        ledgerAccounts: data.accounts,
                        // Every budget's: paying yourself moves money from one
                        // budget's account into another's (#675).
                        transferTargets: data.openAccountsInEveryBudget
                            .where((a) => a.id != account.id)
                            .toList(),
                        currency: account.currency,
                        unclearedCheck: data.unclearedCheck,
                        pointed: _pointed,
                        pointedKey: _pointedKey,
                        lit: _lit,
                        litKey: _litKey,
                        litGlow: _litGlow,
                        litPlace: _litPlace,
                        listController: _registerScroll,
                        entryController: _entry,
                        today: today,
                        adding: _adding,
                        shown: _shown,
                        searchBox: _searchBox(),
                        addButton: _PrimaryButton(
                          label: context.t.ledgerAdd,
                          icon: Icons.add_rounded,
                          key: const ValueKey('add-transaction'),
                          onTap: _newEntry,
                        ),
                        // Beside Add, where a transaction comes in either way
                        // (owner, 2026-11-07). Cash has no bank file to import.
                        importButton: account.isCash
                            ? null
                            : _PrimaryButton(
                                label: context.t.importButton,
                                icon: Icons.file_download_rounded,
                                key: const ValueKey('import'),
                                tooltip: '',
                                color: Mid.blue,
                                ink: Mid.onAccent,
                                onTap: () => _startImport(
                                  data,
                                  account,
                                  summary.cleared,
                                ),
                              ),
                        onCloseEntry: _closeEntry,
                        actions: RegisterActions(
                          onFilter: (f) => setState(() {
                            _filter = f;
                            _checked.clear();
                          }),
                          onRowTap: _tapRow,
                          onToggleCleared: _toggleCleared,
                          onConfirm: _startConfirm,
                          onBillPaid: _answerPaid,
                          onNotIt: _notIt,
                          onNotThisBill: _notThisBill,
                          onNoBill: _noBill,
                          onPoint: _pointTo,
                          onShowRow: (r) => _showIn(r.accountId, r.txnId),
                          onSetCategory: _setCategory,
                          onSetCategoryRemembering: (r, c) =>
                              _setCategory(r, c, remember: true),
                          onSetPayRemembering: (r, id) =>
                              _setPay(r, id, remember: true),
                          onNewCategory: _newCategoryOnRow,
                          onDelete: _delete,
                          onClearSelection: _clearSelection,
                          onEdit: (r) => _startEdit(r.txnId, EditField.payee),
                          onEditWith: _editWith,
                          onSpentAs: _spentAs,
                          onCancelEdit: _cancelEdit,
                          onUnreconcile: (_) => _unreconcile(account),
                          onDeleteLocked: _deleteLocked,
                          deletesLocked: (r) => _reconcilesTaken(r) != null,
                          onMove: (r, to) => _move(r, account, to),
                          onCheck: _check,
                          onBulkCleared: _bulkCleared,
                          onBulkCategory: _bulkCategory,
                          onBulkMove: (rows, to, left) =>
                              _bulkMove(data, rows, to, left),
                          onBulkDelete: _bulkDelete,
                          pays: _payChoices(data, into: account.id),
                          onSetPay: _setPay,
                          income: (
                            asked: (r) => incomeAsked(data, r, today: today),
                            from: (r) => incomeFrom(data, r),
                            named: _payNamed,
                            onExpected: _expectedPaycheck,
                            onExtra: _extraMoney,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A class, not a record: a toast checks its action is still the newest by
/// identity, which records don't have.
/// "Today 14:32", "Yesterday 21:40", or the date in full with the time.
String _sayWhen(Words t, DateTime at, DateTime now) {
  String two(int v) => v.toString().padLeft(2, '0');
  final today = dateOnly(now);
  final day = dateOnly(at) == today
      ? t.today
      : dateOnly(at) == today.subtract(const Duration(days: 1))
      ? t.yesterday
      : sayFullDate(t, at);
  return t.ledgerTimeAt(day, '${two(at.hour)}:${two(at.minute)}');
}

class _Undoable {
  _Undoable(this.label, this.undo, this.redo, {this.detail});
  final String label;

  /// The row it was done to, when [label] doesn't name it: the popup's
  /// second line, so an undo still says which row changed (rule 9).
  final String? detail;
  final Future<void> Function() undo;
  final Future<void> Function() redo;
}

/// One sidebar: the section you're in expands, the others collapse to a line.
class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.data,
    required this.section,
    required this.onSection,
    required this.selected,
    required this.onSelect,
    required this.backupHealth,
    required this.elsewhere,
    required this.folderLoaded,
    required this.folder,
    required this.now,
    required this.addingAccount,
    required this.onAddAccount,
    required this.actionsFor,
    required this.waiting,
    required this.onWaiting,
    required this.allActive,
    required this.onAll,
    required this.runsOut,
    required this.firstOut,
    required this.onForecast,
    required this.onReportProblem,
    required this.openBudget,
    required this.onOpenBudget,
    required this.onNewBudget,
    required this.onDeleteBudget,
    this.setup = false,
  });

  /// Opens lls.mn's form in the browser (#92).
  final VoidCallback onReportProblem;

  /// The budget open (null: the first), and the switcher's two acts
  /// (#675). The switcher shows while the ledger has more than one budget.
  final int? openBudget;
  final ValueChanged<int?> onOpenBudget;
  final VoidCallback onNewBudget;
  final ValueChanged<BudgetInfo> onDeleteBudget;

  /// Setup is on the page: the accounts and what they come to, and nothing
  /// to go to, since there is nothing behind the sections yet.
  final bool setup;

  /// Rows with no category yet, counted beside Ledger, and what a click on
  /// the count opens.
  final int waiting;
  final VoidCallback onWaiting;
  final bool allActive;
  final VoidCallback onAll;

  /// Accounts whose forecast goes below zero within a year, each with
  /// the warning's line and its tooltip.
  final Map<int, ({String line, String more})> runsOut;

  /// Beside Ledger while the accounts are folded away: the first day a
  /// bank account runs out; null while none does.
  final String? firstOut;

  /// One account and what makes it run out, from its warning.
  final ValueChanged<int> onForecast;

  /// For the right-click menu on each account.
  final _AccountActions Function(AccountInfo) actionsFor;
  final LedgerData data;
  final bool addingAccount;
  final VoidCallback onAddAccount;
  final ValueListenable<BackupHealth> backupHealth;

  /// When the ledger was last copied off this computer, for the reminder
  /// under Net worth.
  final ValueListenable<CopiedElsewhere?> elsewhere;

  /// Whether it is known yet where the ledger is stored.
  final ValueListenable<bool> folderLoaded;

  /// The folder the ledger was moved to: failing to write it lights the
  /// gear too.
  final ValueListenable<CloudFolderState> folder;
  final DateTime Function() now;
  final AppSection section;
  final ValueChanged<AppSection> onSection;
  final int? selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    // Grouped by what the ledger stores; the groups the app makes are named
    // in the language showing, any other as it's stored.
    final groups = <String?, List<AccountInfo>>{};
    for (final a in data.openAccounts) {
      groups.putIfAbsent(a.group, () => []).add(a);
    }
    String groupName(String? g) => switch (g) {
      null => t.ledgerGroupAccounts,
      LedgerGroups.cash => t.ledgerGroupCash,
      LedgerGroups.bank => t.ledgerGroupBank,
      LedgerGroups.credit => t.ledgerGroupCredit,
      // A ledger made before cash was its own Type, not yet reopened.
      'Cash & bank' => t.ledgerGroupCashBank,
      final other => other,
    };
    // Archived accounts still hold money, or debt. Each currency on its
    // own line: they're never added together (ROADMAP E).
    final net = data.balancesByCurrency(data.balanceSheetAccounts);
    // So net worth isn't a mystery sum of the accounts above it.
    final archived = data.balancesByCurrency(data.archivedAccounts)
      ..removeWhere((_, v) => v == 0);

    Widget header(AppSection sec, IconData icon, String label) =>
        _SectionHeader(
          key: ValueKey('section-${sec.name}'),
          icon: icon,
          label: label,
          expanded: section == sec,
          onTap: () => onSection(sec),
          count: sec == AppSection.ledger ? waiting : 0,
          // Under the account itself while its section is open.
          tag: sec == AppSection.ledger && section != sec ? firstOut : null,
          countTip: t.ledgerWaitingTip(waiting),
          onCount: onWaiting,
        );

    // Tab goes down the sidebar, then on to the page.
    return FocusTraversalGroup(
      child: Container(
        width: 240,
        decoration: BoxDecoration(
          color: Mid.side,
          border: Border(right: BorderSide(color: Mid.sideRule)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The dark-mode logo: the sidebar is dark in every scheme.
            // On its own layer: the mark is some 1,100 drawing steps, and
            // nothing about it changes while the page repaints.
            const RepaintBoundary(
              child: Padding(
                key: ValueKey('logo'),
                padding: EdgeInsets.fromLTRB(24, 30, 24, 6),
                child: Row(
                  children: [
                    Mark(height: 40),
                    SizedBox(width: 10),
                    Wordmark(height: 22),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 22, 12, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // The accounts scroll by themselves when they outgrow
                    // the window, so the pages under them are always in
                    // sight (#405). Only where
                    // that leaves the accounts next to nothing does the
                    // whole list scroll.
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) => SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: max(
                                box.maxHeight,
                                MediaQuery.textScalerOf(context).scale(460),
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Always, with New budget… in it (owner,
                                // 2026-12-01: they looked for it here); in a
                                // new budget's setup too, as the way back to
                                // the others, but not in a new ledger's.
                                if (data.budgets.length > 1 || !setup) ...[
                                  _BudgetSwitcher(
                                    budgets: data.budgets,
                                    open: openBudget,
                                    onOpen: onOpenBudget,
                                    onNew: onNewBudget,
                                    onDelete: onDeleteBudget,
                                  ),
                                  const SizedBox(height: 14),
                                ],
                                if (!setup)
                                  header(
                                    AppSection.ledger,
                                    Icons.format_list_bulleted_rounded,
                                    t.ledgerSectionLedger,
                                  ),
                                Flexible(
                                  child: _AccountsScroll(
                                    child: _Spill(
                                      open:
                                          setup || section == AppSection.ledger,
                                      children: [
                                        const SizedBox(height: 10),
                                        if (!setup)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              left: 26,
                                              bottom: 12,
                                            ),
                                            child: _AllAccountsTile(
                                              active: allActive,
                                              onTap: onAll,
                                            ),
                                          ),
                                        for (final g in groups.entries) ...[
                                          Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              38,
                                              0,
                                              12,
                                              6,
                                            ),
                                            child: Text(
                                              groupName(g.key),
                                              style: onest(
                                                12,
                                                color: Mid.sideInk3,
                                              ),
                                            ),
                                          ),
                                          for (final a in g.value)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                left: 26,
                                              ),
                                              // In setup the list on the page is
                                              // where an account is changed; here
                                              // it only shows what's been added.
                                              child: IgnorePointer(
                                                ignoring: setup,
                                                child: _AccountTile(
                                                  account: a,
                                                  runsOut: runsOut[a.id],
                                                  onRunsOut: () =>
                                                      onForecast(a.id),
                                                  balance: data.balanceOf(a.id),
                                                  active: a.id == selected,
                                                  onTap: () => onSelect(a.id),
                                                  actions: actionsFor(a),
                                                ),
                                              ),
                                            ),
                                          const SizedBox(height: 14),
                                        ],
                                        if (!setup)
                                          _AddAccountTile(
                                            active: addingAccount,
                                            onTap: onAddAccount,
                                          ),
                                        const SizedBox(height: 10),
                                      ],
                                    ),
                                  ),
                                ),
                                if (!setup) ...[
                                  const SizedBox(height: 2),
                                  header(
                                    AppSection.budget,
                                    Icons.pie_chart_outline_rounded,
                                    t.ledgerSectionBudget,
                                  ),
                                  // Savings is the first budget's only
                                  // (owner's pick, #675).
                                  if (openBudget == null) ...[
                                    const SizedBox(height: 2),
                                    header(
                                      AppSection.savings,
                                      Icons.savings_outlined,
                                      t.ledgerSectionSavings,
                                    ),
                                  ],
                                  const SizedBox(height: 2),
                                  header(
                                    AppSection.payees,
                                    Icons.storefront_outlined,
                                    t.ledgerSectionPayees,
                                  ),
                                  const SizedBox(height: 2),
                                  header(
                                    AppSection.spending,
                                    Icons.bar_chart_rounded,
                                    t.ledgerSectionSpending,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Settings, above Net worth, laid out like a section header so its
                    // icon and label line up with theirs.
                    if (!setup)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        // Full width, like the section headers, so hover fills the row.
                        child: ListenableBuilder(
                          listenable: Listenable.merge([backupHealth, folder]),
                          builder: (context, _) => _SettingsGear(
                            active: section == AppSection.settings,
                            alert:
                                folder.value.standing == FolderStanding.apart ||
                                    folder.value.standing == FolderStanding.rows
                                ? context.t.ledgerFolderApartAlert
                                : folder.value.held
                                ? context.t.ledgerFolderAlert
                                : backupHealth.value.alarmingAt(now())
                                ? context.t.ledgerDailyCopyFailing
                                : null,
                            onTap: () => onSection(AppSection.settings),
                          ),
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: Mid.sideRule)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // In setup with no account yet, ₮0.00 would be noise.
                          if (!setup ||
                              data.balanceSheetAccounts.isNotEmpty) ...[
                            Text(
                              t.ledgerNetWorth,
                              style: onest(12, color: Mid.sideInk3),
                            ),
                            const SizedBox(height: 4),
                            for (final e in net.entries)
                              Shrink(
                                Text(
                                  formatMoney(e.value, currency: e.key),
                                  key: ValueKey('net-worth-${e.key.code}'),
                                  maxLines: 1,
                                  style: onest(
                                    net.length > 1 ? 16 : 18,
                                    weight: 500,
                                    color: Mid.sideInk,
                                    tabular: true,
                                  ),
                                ),
                              ),
                            if (archived.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  t.ledgerInclArchived(
                                    archived.entries
                                        .map((e) => _money(e.value, e.key))
                                        .join(' · '),
                                  ),
                                  key: const ValueKey('net-worth-archived'),
                                  style: onest(
                                    11.5,
                                    color: Mid.sideInk3,
                                    tabular: true,
                                  ),
                                ),
                              ),
                            // The daily copies share a disk with the ledger:
                            // said here, on every page, once it has been a
                            // month, and never while the ledger is in a folder.
                            if (!setup)
                              ListenableBuilder(
                                listenable: Listenable.merge([
                                  elsewhere,
                                  folder,
                                  folderLoaded,
                                ]),
                                builder: (context, _) {
                                  final e = elsewhere.value;
                                  if (e == null ||
                                      !folderLoaded.value ||
                                      folder.value.path != null ||
                                      !e.dueAt(now())) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Hoverable(
                                      key: const ValueKey('backup-reminder'),
                                      onTap: () =>
                                          onSection(AppSection.settings),
                                      builder: (h) => Text(
                                        e.copied == null
                                            ? t.ledgerNeverCopiedElsewhere
                                            : t.ledgerLastCopiedElsewhere(
                                                e.daysAt(now()),
                                              ),
                                        // 11: the longest of the two fits the sidebar on one line.
                                        style: onest(11, color: Mid.sideInk2)
                                            .copyWith(
                                              decoration: h
                                                  ? TextDecoration.underline
                                                  : null,
                                              decorationColor: Mid.sideInk2,
                                            ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            const SizedBox(height: 8),
                          ],
                          // A quiet line, so the sidebar's sections stay in
                          // sight in the smallest window (owner, 2026-10-27);
                          // setup can go wrong too.
                          _ReportProblemLink(onTap: onReportProblem),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The sidebar's accounts, scrolled between Ledger and the pages under it.
/// While some are out of sight a bar at the edge says so without a scroll:
/// one of them may be the one that runs out.
class _AccountsScroll extends StatefulWidget {
  const _AccountsScroll({required this.child});
  final Widget child;

  @override
  State<_AccountsScroll> createState() => _AccountsScrollState();
}

class _AccountsScrollState extends State<_AccountsScroll> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawScrollbar(
    controller: _scroll,
    thumbVisibility: true,
    thickness: 3,
    radius: const Radius.circular(2),
    thumbColor: Mid.sideInk3.withValues(alpha: 0.6),
    child: ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: SingleChildScrollView(
        key: const ValueKey('sidebar-accounts'),
        controller: _scroll,
        child: widget.child,
      ),
    ),
  );
}

/// Send feedback…, the last line under Net worth: opens lls.mn's contact
/// form in the browser (#92). Quiet, like the backup reminder above it.
class _ReportProblemLink extends StatelessWidget {
  const _ReportProblemLink({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Hoverable(
    key: const ValueKey('report-problem'),
    onTap: onTap,
    builder: (h) => Text(
      context.t.reportProblem,
      style: onest(12, color: h ? Mid.sideInk2 : Mid.sideInk3).copyWith(
        decoration: h ? TextDecoration.underline : null,
        decorationColor: Mid.sideInk2,
      ),
    ),
  );
}

/// Opens Settings, above Net worth. A coral dot says something there needs attention (the
/// daily copy is failing), since the gear is all that shows of it.
class _SettingsGear extends StatelessWidget {
  const _SettingsGear({
    required this.active,
    required this.alert,
    required this.onTap,
  });
  final bool active;

  /// What needs attention in Settings, said as the dot's tooltip; null for
  /// no dot.
  final String? alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    // Only worth a tooltip when the dot needs explaining.
    message: alert ?? '',
    child: Hoverable(
      key: const ValueKey('settings'),
      onTap: onTap,
      builder: (h) => Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: h && !active ? Mid.sideHover : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  Icons.settings_outlined,
                  size: 16,
                  color: active ? Mid.sun : Mid.sideInk3,
                ),
                if (alert != null)
                  Positioned(
                    top: -2,
                    right: -3,
                    child: Container(
                      key: const ValueKey('settings-alert'),
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: Mid.sideCoral,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 10),
            Text(
              context.t.ledgerSettings,
              style: onest(
                14,
                weight: active ? 600 : 500,
                color: active ? Mid.sideInk : Mid.sideInk2,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Settings, one section per kind. Backups is the first.
class _SettingsPage extends StatelessWidget {
  const _SettingsPage({
    required this.health,
    required this.backedUp,
    required this.now,
    required this.onBackUp,
    required this.onRestore,
    required this.folder,
    required this.folderName,
    required this.onKeepInFolder,
    required this.onStopFolder,
    required this.onChooseLedger,
    required this.onNewLedger,
    required this.recoveryKeySaved,
    this.version,
    this.encrypted = false,
    this.onCheckRecoveryKey,
    this.archived,
    this.appearance,
    this.language,
    this.dateFormat,
    this.register,
    this.budget,
    this.budgets,
    this.problems,
    this.programs,
  });
  final ValueListenable<BackupHealth> health;

  /// Changes from programs on this computer (#801), in the Security
  /// section's company: shown only where there's a key to make them with.
  final Widget? programs;

  /// The ledger's budgets, their names and New budget… (#675).
  final Widget? budgets;

  /// Recent problems, a card of its own while there are any (#294).
  final Widget? problems;

  /// The register's own choices (the Source column, and naming phones).
  final Widget? register;

  /// Budget by month or by paycheck, while there's pay (#474).
  final Widget? budget;

  /// When "Back up to…" last worked, said beside it.
  final ValueListenable<CopiedElsewhere?> backedUp;

  /// Light, dark or the system's; null without an [AppearanceScope] (tests).
  final Widget? appearance;

  /// English, Mongolian or the system's; null without a [LanguageScope]
  /// (tests).
  final Widget? language;

  /// How dates are written; null without a [DateFormatScope] (tests).
  final Widget? dateFormat;

  /// Archived accounts, when there are any.
  final Widget? archived;
  final DateTime Function() now;
  final VoidCallback onBackUp;
  final VoidCallback onRestore;

  /// The folder the whole ledger is kept in, if one was picked.
  final ValueListenable<CloudFolderState> folder;
  final String Function(String path) folderName;
  final VoidCallback onKeepInFolder;
  final VoidCallback onStopFolder;

  /// Opens the question of which ledger to keep, while this computer's and
  /// the folder's were both changed.
  final VoidCallback onChooseLedger;
  final VoidCallback onNewLedger;

  /// Whether the recovery key was saved or copied when it was shown (ADR
  /// 0001): drives the coral warning below.
  final bool recoveryKeySaved;

  /// Version and build number, shown at the bottom so a bug report can say
  /// which build it came from; null when unknown (tests).
  final (String, String)? version;

  /// Shows the Security section; false in tests.
  final bool encrypted;

  /// "Check my recovery key…"; null hides the button.
  final VoidCallback? onCheckRecoveryKey;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    Widget line(String label, Widget value) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: onest(13.5, color: Mid.ink3)),
          ),
          Expanded(child: value),
        ],
      ),
    );
    String when(DateTime at) => _sayWhen(t, at, now());

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 28),
      child: Align(
        alignment: Alignment.topLeft,
        // Scrolls once archived accounts make it taller than the window.
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // As tall as an account's title row (it has search), so the
                // title doesn't jump when switching.
                SizedBox(
                  height: 36,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      t.ledgerSettings,
                      style: onest(22, weight: 600, letterSpacing: -0.3),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
                  decoration: BoxDecoration(
                    color: Mid.panel,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Mid.rule),
                  ),
                  child: ListenableBuilder(
                    listenable: Listenable.merge([health, folder, backedUp]),
                    builder: (context, _) {
                      final h = health.value;
                      final kept = folder.value;
                      final keptIn = kept.path;
                      final failing = h.alarmingAt(now());
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.ledgerBackupsTitle,
                            style: onest(16, weight: 600),
                          ),
                          const SizedBox(height: 16),
                          line(
                            t.ledgerDailyCopy,
                            failing
                                ? Text(
                                    h.newest == null
                                        ? t.ledgerDailyCopyFailingNone
                                        : t.ledgerDailyCopyFailingSince(
                                            when(h.newest!),
                                          ),
                                    key: const ValueKey('backup-failed'),
                                    style: onest(13.5, color: Mid.coral),
                                  )
                                : Text(
                                    h.newest == null
                                        ? t.ledgerDailyCopyNone
                                        : t.ledgerDailyCopyWhen(
                                            when(h.newest!),
                                          ),
                                    style: onest(13.5, color: Mid.ink),
                                  ),
                          ),
                          line(
                            t.ledgerKept,
                            Text(
                              t.ledgerKeptWhich,
                              style: onest(13.5, color: Mid.ink2),
                            ),
                          ),
                          // Always said, moved or not: where the ledger is now.
                          if (keptIn == null) ...[
                            line(
                              t.ledgerFolderLabel,
                              Text(
                                t.ledgerFolderHere,
                                key: const ValueKey('stored-in'),
                                style: onest(13.5, color: Mid.ink),
                              ),
                            ),
                            // What the sidebar's reminder counts from, beside
                            // the button that answers it.
                            if (backedUp.value case final e?)
                              line(
                                t.ledgerCopiedElsewhere,
                                Text(
                                  e.copied == null
                                      ? t.ledgerCopiedElsewhereNever
                                      : when(e.copied!),
                                  key: const ValueKey('copied-elsewhere'),
                                  style: onest(13.5, color: Mid.ink),
                                ),
                              ),
                          ] else
                            line(
                              t.ledgerFolderLabel,
                              Tooltip(
                                message: keptIn,
                                child: Text(
                                  switch (kept.standing) {
                                    FolderStanding.failing =>
                                      kept.copiedAt == null
                                          ? t.ledgerFolderFailingNone(
                                              folderName(keptIn),
                                            )
                                          : t.ledgerFolderFailing(
                                              folderName(keptIn),
                                              when(kept.copiedAt!),
                                            ),
                                    FolderStanding.rows ||
                                    FolderStanding.apart => t.ledgerFolderApart(
                                      folderName(keptIn),
                                    ),
                                    FolderStanding.newerApp =>
                                      t.ledgerFolderNewerAppLine(
                                        folderName(keptIn),
                                      ),
                                    FolderStanding.arriving =>
                                      t.ledgerFolderArriving(
                                        folderName(keptIn),
                                      ),
                                    FolderStanding.ok ||
                                    FolderStanding.newer ||
                                    FolderStanding.combine =>
                                      t.ledgerFolderCopied(
                                        folderName(keptIn),
                                        when(kept.copiedAt ?? now()),
                                      ),
                                  },
                                  key: const ValueKey('stored-in'),
                                  style: onest(
                                    13.5,
                                    color: kept.held ? Mid.coral : Mid.ink,
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          Wrap(
                            runSpacing: 8,
                            children: [
                              BarButton(
                                key: const ValueKey('back-up'),
                                label: t.ledgerBackUpTo,
                                leading: Icon(
                                  Icons.save_alt_rounded,
                                  size: 14,
                                  color: Mid.ink3,
                                ),
                                onTap: onBackUp,
                              ),
                              BarButton(
                                key: const ValueKey('restore'),
                                label: t.ledgerRestoreFrom,
                                leading: Icon(
                                  Icons.settings_backup_restore_rounded,
                                  size: 14,
                                  color: Mid.ink3,
                                ),
                                onTap: onRestore,
                              ),
                              BarButton(
                                key: const ValueKey('keep-in-folder'),
                                label: keptIn == null
                                    ? t.ledgerFolderChoose
                                    : t.ledgerFolderChange,
                                leading: Icon(
                                  Icons.folder_open_rounded,
                                  size: 14,
                                  color: Mid.ink3,
                                ),
                                onTap: onKeepInFolder,
                              ),
                              // Offered only while there are two to choose
                              // between.
                              if (kept.standing == FolderStanding.apart ||
                                  kept.standing == FolderStanding.rows)
                                BarButton(
                                  key: const ValueKey('choose-ledger'),
                                  label: t.ledgerFolderChooseWhich,
                                  onTap: onChooseLedger,
                                ),
                              // Offered only while there is a folder to stop.
                              if (keptIn != null)
                                BarButton(
                                  key: const ValueKey('stop-folder'),
                                  label: t.ledgerFolderStop,
                                  onTap: onStopFolder,
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            t.ledgerBackupsNote,
                            style: onest(13, color: Mid.ink3),
                          ),
                          if (keptIn == null) ...[
                            const SizedBox(height: 8),
                            Text(
                              t.ledgerFolderNote,
                              style: onest(13, color: Mid.ink3),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
                if (appearance != null) ...[
                  const SizedBox(height: 16),
                  appearance!,
                ],
                if (language != null) ...[
                  const SizedBox(height: 16),
                  language!,
                ],
                if (dateFormat != null) ...[
                  const SizedBox(height: 16),
                  dateFormat!,
                ],
                // The list of budgets before the open one's own settings
                // (#675): "Budgets" right under "Budget" read as a slip.
                if (budgets != null) ...[const SizedBox(height: 16), budgets!],
                if (budget != null) ...[const SizedBox(height: 16), budget!],
                if (register != null) ...[
                  const SizedBox(height: 16),
                  register!,
                ],
                if (archived != null) ...[
                  const SizedBox(height: 16),
                  archived!,
                ],
                if (encrypted) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
                    decoration: BoxDecoration(
                      color: Mid.panel,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Mid.rule),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.ledgerSecurityTitle,
                          style: onest(16, weight: 600),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          recoveryKeySaved
                              ? t.ledgerSecurityKeySaved
                              : t.ledgerSecurityKeyNotSaved,
                          key: const ValueKey('security-status'),
                          style: onest(
                            13,
                            color: recoveryKeySaved ? Mid.ink3 : Mid.coral,
                            height: 1.4,
                          ),
                        ),
                        if (onCheckRecoveryKey != null) ...[
                          const SizedBox(height: 12),
                          BarButton(
                            key: const ValueKey('check-recovery-key'),
                            label: t.ledgerCheckRecoveryKey,
                            leading: Icon(
                              Icons.key_rounded,
                              size: 14,
                              color: Mid.ink3,
                            ),
                            onTap: onCheckRecoveryKey!,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                if (encrypted && programs != null) ...[
                  const SizedBox(height: 16),
                  programs!,
                ],
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
                  decoration: BoxDecoration(
                    color: Mid.panel,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Mid.rule),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.ledgerStartOverTitle,
                        style: onest(16, weight: 600),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t.ledgerStartOverNote,
                        style: onest(13, color: Mid.ink3),
                      ),
                      const SizedBox(height: 12),
                      BarButton(
                        key: const ValueKey('new-ledger'),
                        label: t.ledgerEraseAndStartOverButton,
                        leading: Icon(
                          Icons.restart_alt_rounded,
                          size: 14,
                          color: Mid.ink3,
                        ),
                        onTap: onNewLedger,
                      ),
                    ],
                  ),
                ),
                ?problems,
                if (version case (final name, final build)) ...[
                  const SizedBox(height: 16),
                  SelectableText(
                    t.settingsVersion(name, build),
                    key: const ValueKey('app-version'),
                    style: onest(13, color: Mid.ink3),
                  ),
                ],
                SizedBox(height: version == null ? 16 : 6),
                SelectableText(
                  t.settingsCredit,
                  key: const ValueKey('app-credit'),
                  style: onest(13, color: Mid.ink3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Settings → Recent problems (#294), only while the record holds any: the
/// newest five, each with when, the line the person saw and the reason
/// behind it, and Copy all for Send feedback…'s form. Next to the
/// version it is sent with.
class _RecentProblems extends StatefulWidget {
  const _RecentProblems({required this.log, required this.now});
  final ProblemLog log;
  final DateTime Function() now;

  static const shown = 5;

  @override
  State<_RecentProblems> createState() => _RecentProblemsState();
}

class _RecentProblemsState extends State<_RecentProblems> {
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
    builder: (context, _) {
      final problems = widget.log.recent;
      if (problems.isEmpty) return const SizedBox.shrink();
      final t = context.t;
      final now = widget.now();
      // Copy all takes what fits in the form; past the five shown, say
      // how many more it holds.
      final copied = problemsToCopy(problems);
      final more = copied.length - _RecentProblems.shown;
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Container(
          key: const ValueKey('recent-problems'),
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
          decoration: BoxDecoration(
            color: Mid.panel,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Mid.rule),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.recentProblemsTitle, style: onest(16, weight: 600)),
              const SizedBox(height: 12),
              Text(
                t.recentProblemsNote,
                style: onest(13, color: Mid.ink3, height: 1.4),
              ),
              for (final p in problems.take(_RecentProblems.shown)) ...[
                const SizedBox(height: 14),
                Text(
                  p.version.isEmpty
                      ? _sayWhen(t, p.at, now)
                      : '${_sayWhen(t, p.at, now)} · ${p.version}',
                  style: onest(12.5, color: Mid.ink3),
                ),
                const SizedBox(height: 2),
                Text(p.message, style: onest(13.5, height: 1.35)),
                if (p.reason.isNotEmpty)
                  SelectableText(
                    p.reason,
                    style: onest(12, color: Mid.ink3, height: 1.4),
                  ),
              ],
              if (more > 0) ...[
                const SizedBox(height: 14),
                Text(
                  t.recentProblemsMore(more),
                  style: onest(13, color: Mid.ink3),
                ),
              ],
              const SizedBox(height: 16),
              BarButton(
                key: const ValueKey('copy-all-problems'),
                label: _copied ? t.detailsCopied : t.recentProblemsCopyAll,
                leading: Icon(
                  Icons.content_copy_rounded,
                  size: 14,
                  color: Mid.ink3,
                ),
                onTap: () => _copyAll(copied),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Asks before a restore replaces everything, with what the backup holds
/// beside what's here now.
/// Which ledger to go on with, when this computer's and the folder's were
/// both changed (ADR 0005, "Never write blind"): what each holds, in real
/// numbers. Pops true for the folder's, false for this computer's, and
/// null when it is put off.
class _TwoLedgersDialog extends StatelessWidget {
  const _TwoLedgersDialog({
    required this.title,
    required this.folder,
    required this.theirs,
    required this.savedBy,
    required this.savedWhen,
    required this.transactionsHere,
    required this.accountsHere,
  });
  final String title;
  final String folder;
  final RestoreCandidate theirs;

  /// What the computer that saved the folder's ledger is called, if known.
  final String? savedBy;
  final String savedWhen;
  final int transactionsHere;
  final int accountsHere;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    Widget line(String label, String value, [String? under]) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(label, style: onest(13, color: Mid.ink3)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: onest(13.5, color: Mid.ink, tabular: true)),
                if (under != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(under, style: onest(13, color: Mid.ink2)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    return Dialog(
      backgroundColor: Mid.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Mid.rule),
      ),
      child: SizedBox(
        width: 520,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: onest(17, weight: 600, letterSpacing: -0.2)),
              const SizedBox(height: 16),
              line(
                t.ledgerTwoInFolder,
                t.ledgerCounts(theirs.transactions, theirs.accounts),
                savedBy == null
                    ? t.ledgerTwoSavedWhen(savedWhen)
                    : t.ledgerTwoSavedOn(savedBy!, savedWhen),
              ),
              line(
                t.ledgerTwoHere,
                t.ledgerCounts(transactionsHere, accountsHere),
              ),
              const SizedBox(height: 4),
              Text(
                t.ledgerTwoBody(folder),
                style: onest(13, color: Mid.ink2, height: 1.4),
              ),
              const SizedBox(height: 20),
              // At the right, like every other dialog's buttons.
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    BarButton(
                      key: const ValueKey('two-not-now'),
                      label: t.ledgerTwoNotNow,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    BarButton(
                      key: const ValueKey('two-use-mine'),
                      label: t.ledgerTwoUseMine,
                      onTap: () => Navigator.of(context).pop(false),
                    ),
                    BarButton(
                      key: const ValueKey('two-use-folder'),
                      label: t.ledgerTwoUseFolder,
                      onTap: () => Navigator.of(context).pop(true),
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

/// What the restore dialog was answered with; closed any other way, nothing
/// is restored.
enum _RestoreAnswer {
  restore,

  /// And this computer stays on the folder the file was picked in.
  restoreAndKeep,
}

/// Where someone who already uses BetterBudget keeps their ledger.
enum StartFrom { folder, backup }

enum _Where { folder, backup, empty }

/// One answer to "Where is your ledger?": what it is, and a line on what
/// choosing it does.
class WhereRow extends StatelessWidget {
  const WhereRow({
    super.key,
    required this.title,
    required this.note,
    required this.onTap,
  });
  final String title;
  final String note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Hoverable(
    onTap: onTap,
    builder: (hover) => Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: hover ? Mid.raised : Mid.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: hover ? Mid.blueEdge : Mid.rule),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: onest(15, weight: 600)),
          const SizedBox(height: 3),
          Text(note, style: onest(13.5, color: Mid.ink2, height: 1.4)),
        ],
      ),
    ),
  );
}

class _RestoreDialog extends StatefulWidget {
  const _RestoreDialog({
    required this.candidate,
    required this.transactionsNow,
    required this.accountsNow,
    this.folder,
    this.macAsks = false,
    this.sharedIn,
    this.sharedWith = const [],
    required this.year,
  });
  final RestoreCandidate candidate;

  /// This year, which the card's dates leave out.
  final int year;
  final int transactionsNow;
  final int accountsNow;

  /// The other computers and phones that share [sharedIn], by what each
  /// calls itself (null for one that doesn't say): named in the line that
  /// says they get the backup too.
  final List<String?> sharedWith;

  /// The folder the file was picked in, as it's named on screen, when it is
  /// the ledger another computer keeps there: the dialog then offers to
  /// keep this computer on it, ticked.
  final String? folder;

  /// The Mac's own folder dialog follows Restore: the note says so.
  final bool macAsks;

  /// The folder this ledger is shared in, as it's named on screen, when the
  /// backup is of this ledger: the other computers get it too, and the
  /// dialog says so.
  final String? sharedIn;

  @override
  State<_RestoreDialog> createState() => _RestoreDialogState();
}

class _RestoreDialogState extends State<_RestoreDialog> {
  bool _keep = true;

  _RestoreAnswer get _answer => widget.folder != null && _keep
      ? _RestoreAnswer.restoreAndKeep
      : _RestoreAnswer.restore;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final candidate = widget.candidate;
    final transactionsNow = widget.transactionsNow;
    final accountsNow = widget.accountsNow;
    final made = candidate.madeAt;
    String two(int v) => v.toString().padLeft(2, '0');
    Widget line(String label, String value, {bool strong = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: onest(13, color: Mid.ink3)),
          ),
          Text(
            value,
            style: onest(
              13.5,
              color: strong ? Mid.ink : Mid.ink2,
              tabular: true,
            ),
          ),
        ],
      ),
    );
    return Dialog(
      backgroundColor: Mid.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Mid.rule),
      ),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.enter): () =>
              Navigator.of(context).pop(_answer),
        },
        child: Focus(
          autofocus: true,
          child: SizedBox(
            width: 460,
            // A long card (an old backup, several devices) scrolls on a
            // short window.
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.folder == null
                        ? t.ledgerRestoreTitle
                        : t.ledgerBringLedgerTitle,
                    style: onest(17, weight: 600, letterSpacing: -0.2),
                  ),
                  const SizedBox(height: 16),
                  line(
                    widget.folder == null
                        ? t.ledgerBackupFrom
                        : t.ledgerLastChanged,
                    '${fullDate(made)}  ${two(made.hour)}:${two(made.minute)}',
                    strong: true,
                  ),
                  line(
                    t.ledgerItHolds,
                    t.ledgerCounts(candidate.transactions, candidate.accounts),
                    strong: true,
                  ),
                  // A backup of this ledger says what it takes back, device
                  // by device (#451 part 3); another's file, what is here.
                  if (candidate.since case final since?
                      when widget.folder == null) ...[
                    const SizedBox(height: 6),
                    SinceBackupCard(
                      since: since,
                      watch: candidate.watchSince,
                      year: widget.year,
                      shared: widget.sharedIn != null,
                    ),
                    const SizedBox(height: 14),
                  ] else
                    line(
                      t.ledgerHereNow,
                      t.ledgerCounts(transactionsNow, accountsNow),
                    ),
                  if (widget.sharedIn case final shared?) ...[
                    Text(
                      sharedLine(t, shared, widget.sharedWith) ??
                          t.ledgerRestoreShared(shared),
                      key: const ValueKey('restore-shared'),
                      style: onest(13, color: Mid.ink2, height: 1.4),
                    ),
                    const SizedBox(height: 8),
                  ] else
                    const SizedBox(height: 6),
                  Text(
                    widget.folder == null
                        ? t.ledgerRestoreNote
                        : t.ledgerBringLedgerNote,
                    style: onest(13, color: Mid.ink2, height: 1.4),
                  ),
                  if (widget.folder case final folder?) ...[
                    const SizedBox(height: 16),
                    Hoverable(
                      key: const ValueKey('restore-keep-on-folder'),
                      onTap: () => setState(() => _keep = !_keep),
                      builder: (_) => Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            _keep
                                ? Icons.check_box_rounded
                                : Icons.check_box_outline_blank_rounded,
                            size: 18,
                            color: _keep ? Mid.blue : Mid.ink3,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t.ledgerRestoreKeepOnFolder(folder),
                                  style: onest(13.5, color: Mid.ink),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  !_keep
                                      ? t.ledgerRestoreNotKeptNote(folder)
                                      : widget.macAsks
                                      ? '${t.ledgerRestoreKeepOnFolderNote(folder)} ${t.ledgerRestoreMacAsks}'
                                      : t.ledgerRestoreKeepOnFolderNote(folder),
                                  style: onest(
                                    13,
                                    color: Mid.ink2,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      BarButton(
                        key: const ValueKey('restore-cancel'),
                        label: t.ledgerCancel,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      _PrimaryButton(
                        key: const ValueKey('restore-confirm'),
                        label: t.ledgerRestore,
                        icon: Icons.settings_backup_restore_rounded,
                        tooltip: 'Enter',
                        onTap: () => Navigator.of(context).pop(_answer),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A balance as the sidebar shows it: a card as what's owed, positive, as
/// the bank does.
String _balanceText(Words t, AccountInfo a, int balance) => a.isOwed
    ? balance > 0
          ? t.ledgerBankOwesYou(formatMoney(balance, currency: a.currency))
          : t.ledgerOwed(formatMoney(-balance, currency: a.currency))
    : formatMoney(balance, currency: a.currency);

/// Asks before everything is erased for a clean start, naming what goes:
/// each account and its balance, the transactions' dates, pay. Whether the
/// categories stay is a choice in plain sight; keeping them is the default.
class _NewLedgerDialog extends StatefulWidget {
  const _NewLedgerDialog({
    required this.accounts,
    required this.transactions,
    required this.first,
    required this.last,
    required this.pay,
    required this.reconciles,
    required this.categories,
    this.sharedIn,
  });
  final List<({String name, String balance})> accounts;
  final int transactions;
  final DateTime? first;
  final DateTime? last;
  final int pay;
  final int reconciles;
  final int categories;

  /// The folder this ledger is shared in, as it's named on screen: the
  /// erase reaches the other computers, and the dialog says so.
  final String? sharedIn;

  @override
  State<_NewLedgerDialog> createState() => _NewLedgerDialogState();
}

class _NewLedgerDialogState extends State<_NewLedgerDialog> {
  bool _keep = true;

  /// Accounts listed by name before "+ N more".
  static const _shown = 8;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final first = widget.first, last = widget.last;
    final also = [
      if (widget.pay > 0) t.ledgerYourPay,
      if (widget.reconciles > 0) t.ledgerReconciles(widget.reconciles),
      t.ledgerPayees,
      t.ledgerBudgetSavingsSettings,
    ];
    final alsoText = also.join(' · ');

    Widget item(String left, String right, {Key? key}) => Padding(
      key: key,
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(left, style: onest(13.5, color: Mid.ink)),
          ),
          Text(right, style: onest(13.5, color: Mid.ink, tabular: true)),
        ],
      ),
    );

    Widget choice(
      String label,
      bool on,
      VoidCallback onTap,
      String key,
    ) => Hoverable(
      key: ValueKey(key),
      onTap: onTap,
      builder: (hover) => Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: on ? Mid.blueWash : (hover ? Mid.raised : Colors.transparent),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: on ? Mid.blue : Mid.ink2.withValues(alpha: 0.3),
          ),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(label, style: onest(13, color: on ? Mid.ink : Mid.ink2)),
        ),
      ),
    );

    return Dialog(
      backgroundColor: Mid.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Mid.coral.withValues(alpha: 0.5)),
      ),
      child: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.ledgerEraseTitle,
                style: onest(
                  17,
                  weight: 600,
                  letterSpacing: -0.2,
                  color: Mid.coral,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                t.ledgerAllOfThisErased,
                style: onest(13.5, weight: 600, color: Mid.ink),
              ),
              const SizedBox(height: 10),
              Container(
                key: const ValueKey('new-ledger-goes'),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                decoration: BoxDecoration(
                  color: Mid.coral.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Mid.coral.withValues(alpha: 0.25)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final a in widget.accounts.take(_shown))
                      item(a.name, a.balance),
                    if (widget.accounts.length > _shown)
                      item(
                        t.ledgerMoreAccounts(widget.accounts.length - _shown),
                        '',
                      ),
                    item(
                      t.ledgerTransactionCount(widget.transactions),
                      first == null || last == null
                          ? ''
                          : first == last
                          ? fullDate(first)
                          : '${fullDate(first)} – ${fullDate(last)}',
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(alsoText, style: onest(13.5, color: Mid.ink)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                t.ledgerStartWithNothing,
                style: onest(13.5, color: Mid.ink),
              ),
              if (widget.sharedIn case final shared?) ...[
                const SizedBox(height: 8),
                Text(
                  t.ledgerEraseShared(shared),
                  key: const ValueKey('new-ledger-shared'),
                  style: onest(13.5, weight: 600, color: Mid.ink),
                ),
              ],
              if (widget.categories > 0) ...[
                const SizedBox(height: 18),
                Text(
                  t.ledgerYourCategories(widget.categories),
                  style: onest(13.5, weight: 600, color: Mid.ink),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    choice(
                      t.ledgerKeepThemEmpty,
                      _keep,
                      () => setState(() => _keep = true),
                      'new-ledger-keep',
                    ),
                    choice(
                      t.ledgerEraseThemToo,
                      !_keep,
                      () => setState(() => _keep = false),
                      'new-ledger-drop',
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _keep ? t.ledgerKeptNoRows : t.ledgerAddCategoriesAgain,
                  key: const ValueKey('new-ledger-categories'),
                  style: onest(12.5, color: Mid.ink3),
                ),
              ],
              const SizedBox(height: 18),
              Text(t.ledgerEraseNote, style: onest(13, color: Mid.ink2)),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  BarButton(
                    key: const ValueKey('new-ledger-cancel'),
                    label: t.ledgerCancel,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  Material(
                    key: const ValueKey('new-ledger-confirm'),
                    color: Mid.coral,
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      onTap: () =>
                          Navigator.of(context)
                              .pop(_keep && widget.categories > 0),
                      borderRadius: BorderRadius.circular(8),
                      hoverColor: Colors.white.withValues(alpha: 0.14),
                      child: Container(
                        height: 28,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        child: Text(
                          t.ledgerEraseEverything,
                          style: onest(13, weight: 600, color: Mid.onAccent),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatefulWidget {
  const _SectionHeader({
    super.key,
    required this.icon,
    required this.label,
    required this.expanded,
    required this.onTap,
    required this.count,
    required this.countTip,
    required this.onCount,
    this.tag,
  });

  /// A warning at the row's end, in words; null with none.
  final String? tag;
  final IconData icon;
  final String label;
  final bool expanded;
  final VoidCallback onTap;

  /// Things waiting there, in a badge at the row's end; none at 0.
  final int count;
  final String countTip;
  final VoidCallback onCount;

  @override
  State<_SectionHeader> createState() => _SectionHeaderState();
}

class _SectionHeaderState extends State<_SectionHeader> {
  @override
  Widget build(BuildContext context) {
    final on = widget.expanded;
    // Hoverable: Tab reaches it, and Enter opens it.
    return Hoverable(
      onTap: widget.onTap,
      builder: (hover) => Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: hover && !on ? Mid.sideHover : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(widget.icon, size: 16, color: on ? Mid.sun : Mid.sideInk3),
            const SizedBox(width: 10),
            Text(
              widget.label,
              style: onest(
                14,
                weight: on ? 600 : 500,
                color: on ? Mid.sideInk : Mid.sideInk2,
              ),
            ),
            if (widget.tag case final tag?) ...[
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Shrink(
                    Text(
                      tag,
                      key: const ValueKey('section-tag'),
                      maxLines: 1,
                      softWrap: false,
                      style: onest(12.5, color: Mid.sideCoral, tabular: true),
                    ),
                    end: true,
                  ),
                ),
              ),
            ],
            if (widget.count > 0) ...[
              if (widget.tag == null)
                const Spacer()
              else
                const SizedBox(width: 8),
              Tooltip(
                message: widget.countTip,
                waitDuration: const Duration(milliseconds: 400),
                child: Hoverable(
                  key: const ValueKey('waiting-count'),
                  onTap: widget.onCount,
                  // A circle for one digit, wider only for more (owner,
                  // 2026-12-24).
                  builder: (hover) => Container(
                    height: 20,
                    constraints: const BoxConstraints(minWidth: 20),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: hover
                          ? Color.alphaBlend(
                              Mid.onAccent.withValues(alpha: 0.15),
                              Mid.coral,
                            )
                          : Mid.coral,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${widget.count}',
                      style: onest(
                        12,
                        weight: 600,
                        color: Mid.onAccent,
                        tabular: true,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A section's contents: opening makes room smoothly while the children
/// spill down one after another; closing plays it back quicker.
class _Spill extends StatefulWidget {
  const _Spill({required this.open, required this.children});
  final bool open;
  final List<Widget> children;

  static const openTime = Duration(milliseconds: 360);
  static const closeTime = Duration(milliseconds: 200);

  @override
  State<_Spill> createState() => _SpillState();
}

class _SpillState extends State<_Spill> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: _Spill.openTime,
    reverseDuration: _Spill.closeTime,
    value: widget.open ? 1 : 0,
  );

  @override
  void didUpdateWidget(_Spill old) {
    super.didUpdateWidget(old);
    if (old.open == widget.open) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = widget.open ? 1 : 0;
    } else if (widget.open) {
      _c.forward();
    } else {
      _c.reverse();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        if (_c.isDismissed) return const SizedBox.shrink();
        final n = widget.children.length;
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: Curves.easeOutCubic.transform(_c.value),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < n; i++)
                  _item(widget.children[i], i / n * 0.55),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Each child fades in and drops a few pixels into place, starting a
  /// little after the one above it.
  Widget _item(Widget child, double start) {
    final t = Curves.easeOut.transform(
      ((_c.value - start) / 0.45).clamp(0.0, 1.0),
    );
    if (t == 1) return child;
    return Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, -8 * (1 - t)), child: child),
    );
  }
}

class _AccountTile extends StatefulWidget {
  const _AccountTile({
    required this.account,
    required this.balance,
    required this.active,
    required this.onTap,
    required this.actions,
    this.runsOut,
    this.onRunsOut,
  });
  final AccountInfo account;
  final int balance;

  final bool active;
  final VoidCallback onTap;
  final _AccountActions actions;

  /// Its forecast goes below zero within a year: what the line under its
  /// balance says, and that line's tooltip.
  final ({String line, String more})? runsOut;

  /// A click on that warning: the forecast it comes from.
  final VoidCallback? onRunsOut;

  @override
  State<_AccountTile> createState() => _AccountTileState();
}

class _AccountTileState extends State<_AccountTile> {
  final _menu = MenuController();

  @override
  Widget build(BuildContext context) => MenuAnchor(
    controller: _menu,
    style: _menuStyle,
    // Lit while its menu is open, so it's clear which account it's for.
    onOpen: () => setState(() {}),
    onClose: () {
      if (mounted) setState(() {});
    },
    menuChildren: focusFirstOnKeys(
      _accountMenu(widget.account, widget.actions),
    ),
    child: _tile(),
  );

  // Hoverable: Tab reaches it, and Enter opens the account.
  Widget _tile() => Hoverable(
    onTap: widget.onTap,
    builder: (hover) => GestureDetector(
      // Right-click: the same menu as ⋯ beside the name, where the click was.
      onSecondaryTapDown: (d) => _menu.open(position: d.localPosition),
      child: Container(
        margin: const EdgeInsets.only(bottom: 2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: widget.active
              ? Mid.sideSel
              : (hover || _menu.isOpen ? Mid.sideHover : Colors.transparent),
          borderRadius: BorderRadius.circular(8),
          border: widget.active
              ? Border(left: BorderSide(color: Mid.sun, width: 2))
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    widget.account.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: onest(
                      13.5,
                      color: widget.active ? Mid.sideInk : Mid.sideInk2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              // A card shows what's owed, positive, as the bank does; owing
              // isn't a warning.
              _balanceText(context.t, widget.account, widget.balance),
              style: onest(
                12.5,
                color: !widget.account.isOwed && widget.balance < 0
                    ? Mid.sideCoral
                    // The account being worked in reads clearly on its
                    // highlight; the others stay quiet.
                    : (widget.active || hover ? Mid.sideInk2 : Mid.sideInk3),
                tabular: true,
              ),
            ),
            // In words, where it can't be missed (owner, 2026-11-14, pick A
            // of three): "Runs out on 12.01". How much short is its tooltip.
            if (widget.runsOut case final why?) ...[
              const SizedBox(height: 2),
              Tooltip(
                message: why.more,
                waitDuration: const Duration(milliseconds: 400),
                child: Hoverable(
                  onTap: widget.onRunsOut,
                  builder: (over) => Text(
                    why.line,
                    key: ValueKey('runs-out-${widget.account.id}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: onest(12.5, color: Mid.sideCoral, tabular: true)
                        .copyWith(
                          decoration: over ? TextDecoration.underline : null,
                          decorationColor: Mid.sideCoral,
                        ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    this.onSubmitted,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onChanged;

  /// Enter: the first row found is chosen, and the keys go to the register.
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 280,
    height: 36,
    child: TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: (_) => onChanged(),
      onSubmitted: (_) => onSubmitted?.call(),
      style: onest(13),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: Mid.panel,
        hintText: context.t.ledgerSearchHint,
        hintStyle: onest(13, color: Mid.ink3),
        prefixIcon: Icon(Icons.search_rounded, size: 16, color: Mid.ink3),
        prefixIconConstraints: const BoxConstraints(minWidth: 36),
        suffixIcon: controller.text.isEmpty
            ? Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Center(
                  widthFactor: 1,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Mid.raised,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_isMac)
                          Icon(
                            Icons.keyboard_command_key_rounded,
                            size: 11,
                            color: Mid.ink3,
                          )
                        else
                          Text('Ctrl ', style: onest(11.5, color: Mid.ink3)),
                        Text('F', style: onest(11.5, color: Mid.ink3)),
                      ],
                    ),
                  ),
                ),
              )
            : IconButton(
                icon: Icon(Icons.close_rounded, size: 14, color: Mid.ink3),
                onPressed: () {
                  controller.clear();
                  onChanged();
                },
              ),
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: BorderSide(color: Mid.blue, width: 1.5),
        ),
      ),
    ),
  );
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    super.key,
    required this.label,
    this.icon,
    required this.onTap,
    this.tooltip,
    this.focusNode,
    this.color,
    this.ink,
  });
  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  final FocusNode? focusNode;

  /// Green ([Mid.fill] on [Mid.onFill]) unless given; Import transactions…
  /// is blue, the color of what's still to come in (owner, 2026-11-07).
  final Color? color;
  final Color? ink;

  /// Its shortcut; ⌘N (Ctrl+N) unless given, '' for a button with none.
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final message = tooltip ?? (_isMac ? '⌘N' : 'Ctrl+N');
    final fill = color ?? Mid.fill;
    final onFill = ink ?? Mid.onFill;
    final button = Material(
      color: fill,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        focusNode: focusNode,
        borderRadius: BorderRadius.circular(9),
        hoverColor: onFill.withValues(alpha: 0.12),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: onFill),
                const SizedBox(width: 8),
              ],
              Text(label, style: onest(13, weight: 600, color: onFill)),
            ],
          ),
        ),
      ),
    );
    if (message.isEmpty) return button;
    return Tooltip(message: message, child: button);
  }
}

/// The popup that reports a saved change: a card of one width in the page's
/// bottom-right corner, so it never lies over the sidebar and Undo and ×
/// are always in the same place (owner, 2026-10-06, option A of two). What
/// happened, then the row it happened to on a line of its own (a bank's
/// payee is data, not part of the sentence), then the one further thing on
/// offer as a button.
/// An undo or redo found its rows changed since; the popup says so.
class _ChangedSince implements Exception {
  const _ChangedSince();
}

/// A phone's cash count, as the computer's own Count says it (#119): the
/// account, the difference saved and where it went, or the opening balance
/// it made. [data] is the ledger once it has the account and category.
String phoneCountNote(Words t, PhoneCountTaken c, LedgerData? data) {
  final account = data?.accounts[c.accountId];
  final name = account?.name ?? '';
  final owed = account?.isOwed ?? false;
  final short = formatShort(
    owed ? -c.difference : c.difference,
    currency: account?.currency ?? Currency.mnt,
  );
  final money = owed ? t.ledgerOwed(short) : short;
  return c.opening
      ? t.countSavedOpening(name, money)
      : c.difference == 0
      ? t.countSavedMatch(name)
      : t.countSaved(
          name,
          c.difference > 0 ? '+$money' : money,
          data?.accounts[c.categoryId]?.name ?? t.importUncategorized,
        );
}

/// What a phone's categories brought (#244), the ones to act on first:
/// each plan the ledger left out, with why and the phone's figures, then
/// each bill that came, with its amount and the day it's due (or that the
/// day has passed, or that a row just taken in [paid] it). [data] is the
/// ledger once it has them.
List<String> phonePlanNotes(
  Words t,
  PhoneTake take,
  LedgerData data,
  DateTime today, {
  Set<int> paid = const {},
}) {
  final notes = <String>[];
  String due(CategoryPlan plan) => shortDate(
    Budget.nextDue(
      plan,
      today,
      pay: data.payScheduleById(plan.payScheduleId),
      skipped: Budget.skippedBills(data, plan),
    ).date,
  );
  for (final l in take.leftOut) {
    final plan = l.plan;
    final amount = plan == null
        ? ''
        : formatShort(plan.amount, currency: l.currency);
    final bill = plan?.kind == PlanKind.byDate;
    notes.add(switch (l.fate) {
      PhonePlanFate.payGone when bill => t.ledgerPhoneBillPayGone(
        l.name,
        amount,
      ),
      PhonePlanFate.payGone => t.ledgerPhoneAmountPayGone(l.name, amount),
      PhonePlanFate.kept when bill => t.ledgerPhoneBillKept(l.name, amount),
      PhonePlanFate.kept => t.ledgerPhoneAmountKept(l.name, amount),
      PhonePlanFate.changedAfter when plan == null => t.ledgerPhoneChanged(
        l.name,
      ),
      // A bill on a payday that's gone has no date to give.
      PhonePlanFate.changedAfter
          when bill &&
              (plan!.payScheduleId == null ||
                  data.payScheduleById(plan.payScheduleId) != null) =>
        t.ledgerPhoneChangedBill(l.name, amount, due(plan)),
      PhonePlanFate.changedAfter => t.ledgerPhoneChangedAmount(l.name, amount),
    });
  }
  for (final MapEntry(key: id, value: (:plan, change: _))
      in take.plans.entries) {
    final category = data.accounts[id];
    if (category == null || plan.kind != PlanKind.byDate) continue;
    final amount = formatShort(plan.amount, currency: category.currency);
    if (paid.contains(id)) {
      notes.add(t.ledgerPhoneBillPaid(category.name, amount));
      continue;
    }
    final next = Budget.nextDue(
      plan,
      today,
      pay: data.payScheduleById(plan.payScheduleId),
      skipped: Budget.skippedBills(data, plan),
    );
    // A monthly bill dated a day gone by is overdue there, not at its next.
    final first = Budget.dueAfter(
      plan,
      0,
      pay: data.payScheduleById(plan.payScheduleId),
    );
    notes.add(
      next.passed
          ? t.ledgerPhoneBillPassed(category.name, amount, shortDate(next.date))
          : t.ledgerPhoneBill(
              category.name,
              amount,
              shortDate(
                plan.due != null && first.isBefore(today) ? first : next.date,
              ),
            ),
    );
  }
  return notes;
}

class _Toast extends StatelessWidget {
  const _Toast({
    super.key,
    required this.toast,
    required this.onClose,
    required this.onPointer,
    required this.onScroll,
    required this.whyOpen,
    required this.onWhy,
  });

  final ({
    String message,
    String? detail,
    VoidCallback? undo,
    ({String label, VoidCallback onTap})? more,
    ({String label, VoidCallback onTap})? also,
    bool failed,
    String? why,
  })
  toast;
  final VoidCallback onClose;

  /// The technical reason is showing, under the failure's line.
  final bool whyOpen;
  final VoidCallback onWhy;

  /// Where the pointer moved or clicked on the card; null when it left.
  final ValueChanged<Offset?> onPointer;

  /// The mouse wheel over it, passed to the page under it.
  final ValueChanged<PointerScrollEvent> onScroll;

  static const width = 440.0;

  @override
  Widget build(BuildContext context) {
    // Gold only for a saved change: what didn't happen is ordinary ink on
    // the page's own card, marked in coral.
    final ink = toast.failed ? Mid.ink : Mid.onToast;
    final light = Mid.isLight;
    return Positioned(
      bottom: 36,
      right: 40,
      width: width,
      child: _card(ink, light, context),
    );
  }

  Widget _card(Color ink, bool light, BuildContext context) {
    return SizedBox(
      width: width,
      // A click on it isn't a click away from a row open for typing.
      child: TextFieldTapRegion(
        child: MouseRegion(
          onHover: (e) => onPointer(e.position),
          onExit: (_) => onPointer(null),
          child: Listener(
            onPointerDown: (e) => onPointer(e.position),
            onPointerSignal: (e) {
              if (e is PointerScrollEvent) onScroll(e);
            },
            child: Material(
              color: Colors.transparent,
              child: Container(
                decoration: BoxDecoration(
                  // Gold so it gets noticed: it reports something that changed.
                  color: toast.failed ? Mid.raised : Mid.toast,
                  borderRadius: BorderRadius.circular(12),
                  // Coral's job is errors (owner, 2026-10-21, option A of
                  // three): an edge and a mark, the words in ordinary ink.
                  border: toast.failed
                      ? Border.all(color: Mid.coral, width: 1.5)
                      : light
                      ? Border.all(color: Mid.gold)
                      : null,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: light ? 0.18 : 0.45,
                      ),
                      blurRadius: light ? 24 : 32,
                      offset: Offset(0, light ? 8 : 12),
                    ),
                  ],
                ),
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (toast.failed)
                          Padding(
                            padding: const EdgeInsets.only(top: 7, right: 10),
                            child: Icon(
                              Icons.error_outline_rounded,
                              size: 18,
                              color: Mid.coral,
                            ),
                          ),
                        Expanded(
                          child: Padding(
                            // Every line of it: the last clause is often the
                            // amount, so nothing is cut.
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              toast.message,
                              key: const ValueKey('toast-message'),
                              style: onest(14, weight: 600, color: ink),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (toast.why != null)
                          TextButton(
                            key: const ValueKey('toast-why'),
                            onPressed: onWhy,
                            style: TextButton.styleFrom(
                              foregroundColor: ink,
                              visualDensity: VisualDensity.standard,
                              minimumSize: const Size(0, 32),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              whyOpen
                                  ? context.t.ledgerHideDetails
                                  : context.t.ledgerShowDetails,
                              style: onest(13, weight: 600, color: ink),
                            ),
                          ),
                        if (toast.undo != null)
                          TextButton(
                            onPressed: toast.undo,
                            style: TextButton.styleFrom(
                              foregroundColor: ink,
                              // A Mac draws buttons 8 shorter, which left
                              // Undo above the sentence it sits beside.
                              visualDensity: VisualDensity.standard,
                              minimumSize: const Size(0, 32),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              context.t.ledgerUndo,
                              style: onest(13, weight: 700, color: ink),
                            ),
                          ),
                        IconButton(
                          onPressed: onClose,
                          constraints: const BoxConstraints.tightFor(
                            width: 32,
                            height: 32,
                          ),
                          padding: EdgeInsets.zero,
                          style: IconButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: ink.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                    if (toast.detail case final detail?)
                      Padding(
                        padding: const EdgeInsets.only(right: 8, bottom: 2),
                        child: Text(
                          detail,
                          key: const ValueKey('toast-detail'),
                          // Two things to say are a line each.
                          maxLines: detail.contains('\n') ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: onest(
                            12.5,
                            weight: 500,
                            color: ink.withValues(alpha: 0.72),
                          ),
                        ),
                      ),
                    if (toast.why case final why? when whyOpen)
                      Container(
                        key: const ValueKey('toast-why-text'),
                        margin: const EdgeInsets.only(top: 6, right: 8),
                        padding: const EdgeInsets.all(10),
                        constraints: const BoxConstraints(maxHeight: 180),
                        decoration: BoxDecoration(
                          color: Mid.chip,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        // The owner's was a screen of library paths: it
                        // scrolls, and can be selected to paste in a report.
                        child: SingleChildScrollView(
                          child: SelectableText(
                            why,
                            style: onest(12, color: Mid.ink2),
                          ),
                        ),
                      ),
                    if (toast.why case final why? when whyOpen)
                      Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: CopyDetails(
                            text: failureReport(toast.message, why),
                            color: ink,
                          ),
                        ),
                      ),
                    if (toast.more case final more?)
                      Padding(
                        padding: const EdgeInsets.only(
                          top: 10,
                          right: 8,
                          bottom: 4,
                        ),
                        child: OutlinedButton(
                          key: const ValueKey('toast-more'),
                          onPressed: more.onTap,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: ink,
                            visualDensity: VisualDensity.standard,
                            side: BorderSide(
                              color: ink.withValues(alpha: 0.55),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            minimumSize: const Size(0, 34),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          // Two lines when it needs them (Mongolian does).
                          child: Text(
                            more.label,
                            textAlign: TextAlign.center,
                            style: onest(13, weight: 600, color: ink),
                          ),
                        ),
                      ),
                    if (toast.also case final also?)
                      Padding(
                        padding: const EdgeInsets.only(
                          top: 4,
                          right: 8,
                          bottom: 4,
                        ),
                        child: OutlinedButton(
                          key: const ValueKey('toast-also'),
                          onPressed: also.onTap,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: ink,
                            visualDensity: VisualDensity.standard,
                            side: BorderSide(
                              color: ink.withValues(alpha: 0.55),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            minimumSize: const Size(0, 34),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          // Two lines when it needs them (Mongolian does).
                          child: Text(
                            also.label,
                            textAlign: TextAlign.center,
                            style: onest(13, weight: 600, color: ink),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Settings → Appearance: System, Light or Dark. Under System, says which one
/// the computer is showing now, so the choice never looks like it did nothing.
/// Below, the color scheme showing, and on request all of them: the app's
/// own, then Figma's 100 in their groups (owner, 2026-09-30), each as its four
/// colors over its name. Folded by default so the cards below it (Language,
/// the recovery key) stay in view.
class _AppearanceSettings extends StatefulWidget {
  const _AppearanceSettings({
    required this.value,
    required this.onChanged,
    required this.scheme,
    required this.onScheme,
  });
  final Appearance value;
  final ValueChanged<Appearance> onChanged;
  final Scheme scheme;
  final ValueChanged<Scheme> onScheme;

  @override
  State<_AppearanceSettings> createState() => _AppearanceSettingsState();
}

class _AppearanceSettingsState extends State<_AppearanceSettings> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final value = widget.value, scheme = widget.scheme;
    final onChanged = widget.onChanged, onScheme = widget.onScheme;
    Widget choice(Appearance a, String label) => _SettingChoice(
      key: ValueKey('appearance-${a.name}'),
      label: label,
      chosen: a == value,
      onTap: () => onChanged(a),
    );
    final system = _isMac ? t.languageSameAsMac : t.languageSameAsWindows;
    return Container(
      key: const ValueKey('settings-appearance'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
      decoration: BoxDecoration(
        color: Mid.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Mid.rule),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.ledgerAppearanceTitle, style: onest(16, weight: 600)),
          const SizedBox(height: 16),
          Row(
            children: [
              choice(Appearance.system, system),
              choice(Appearance.light, t.ledgerAppearanceLight),
              choice(Appearance.dark, t.ledgerAppearanceDark),
            ],
          ),
          if (value == Appearance.system) ...[
            const SizedBox(height: 10),
            Text(
              (Mid.isLight ? t.ledgerShowingLightNow : t.ledgerShowingDarkNow)(
                _isMac ? t.theMac : t.windowsName,
              ),
              style: onest(12.5, color: Mid.ink3),
            ),
          ],
          const SizedBox(height: 24),
          Text(t.appearanceColorsTitle, style: onest(14, weight: 600)),
          const SizedBox(height: 12),
          Row(
            children: [
              if (!_all) ...[
                _SchemeTile(
                  scheme: scheme,
                  chosen: true,
                  onTap: () => setState(() => _all = true),
                ),
                const SizedBox(width: 14),
              ],
              _SettingChoice(
                key: const ValueKey('colors-all'),
                label: _all
                    ? t.appearanceColorsHide
                    : t.appearanceColorsShowAll(schemes.length),
                chosen: false,
                onTap: () => setState(() => _all = !_all),
              ),
            ],
          ),
          if (_all) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _SchemeTile(
                  scheme: betterBudgetScheme,
                  chosen: scheme.id == betterBudgetScheme.id,
                  onTap: () => onScheme(betterBudgetScheme),
                ),
              ],
            ),
          ],
          if (_all)
            for (final g in SchemeGroup.values) ...[
              const SizedBox(height: 18),
              Text(
                schemeGroupName(t, g),
                style: onest(12.5, weight: 500, color: Mid.ink2),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final s in schemes.where((s) => s.group == g))
                    _SchemeTile(
                      scheme: s,
                      chosen: s.id == scheme.id,
                      onTap: () => onScheme(s),
                    ),
                ],
              ),
            ],
        ],
      ),
    );
  }
}

/// A color scheme to pick: its four colors over its name, outlined when it's
/// the one showing.
class _SchemeTile extends StatelessWidget {
  const _SchemeTile({
    required this.scheme,
    required this.chosen,
    required this.onTap,
  });
  final Scheme scheme;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Hoverable(
    key: ValueKey('scheme-${scheme.id}'),
    onTap: onTap,
    builder: (hover) => Container(
      width: 124,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: chosen
            ? Mid.blueWash
            : (hover ? Mid.raised : Colors.transparent),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: chosen ? Mid.blue : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 30,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final c in scheme.colors)
                    Expanded(child: ColoredBox(color: c)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            schemeName(context.t, scheme),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: onest(12, color: chosen ? Mid.ink : Mid.ink2),
          ),
        ],
      ),
    ),
  );
}

/// One choice in a row of them (Appearance, Language).
class _SettingChoice extends StatelessWidget {
  const _SettingChoice({
    super.key,
    required this.label,
    required this.chosen,
    required this.onTap,
  });
  final String label;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Hoverable(
      onTap: onTap,
      builder: (hover) => Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: chosen
              ? Mid.blueWash
              : (hover ? Mid.raised : Colors.transparent),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: chosen ? Mid.blue : Mid.ink2.withValues(alpha: 0.3),
          ),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(
            label,
            style: onest(13, color: chosen ? Mid.ink : Mid.ink2),
          ),
        ),
      ),
    ),
  );
}

/// Settings → Language: the system's, English or Монгол. Under the system's,
/// says which one is showing now, as Appearance does.
class _LanguageSettings extends StatelessWidget {
  const _LanguageSettings({required this.value, required this.onChanged});
  final Language value;
  final ValueChanged<Language> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    Widget choice(Language l, String label) => _SettingChoice(
      key: ValueKey('language-${l.name}'),
      label: label,
      chosen: l == value,
      onTap: () => onChanged(l),
    );
    final showing = Localizations.localeOf(context).languageCode == 'mn'
        ? t.languageMongolian
        : t.languageEnglish;
    return Container(
      key: const ValueKey('settings-language'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
      decoration: BoxDecoration(
        color: Mid.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Mid.rule),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.languageTitle, style: onest(16, weight: 600)),
          const SizedBox(height: 16),
          Row(
            children: [
              choice(
                Language.system,
                _isMac ? t.languageSameAsMac : t.languageSameAsWindows,
              ),
              choice(Language.english, t.languageEnglish),
              choice(Language.mongolian, t.languageMongolian),
            ],
          ),
          if (value == Language.system) ...[
            const SizedBox(height: 10),
            Text(
              t.languageShowingNow(showing, _isMac ? t.theMac : t.windowsName),
              style: onest(12.5, color: Mid.ink3),
            ),
          ],
        ],
      ),
    );
  }
}

/// Settings → Date format: the region's way, or one of the three, each shown
/// as it writes December 25, whose 25 can only be the day. Under the region's,
/// says which one that is now, as Language does.
class _DateFormatSettings extends StatelessWidget {
  const _DateFormatSettings({
    required this.controller,
    required this.today,
    required this.onChanged,
  });
  final DateFormatController controller;
  final DateTime today;
  final ValueChanged<DateStyle?> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final example = dateFormatExample(today);
    Widget choice(DateStyle? s, String label) => _SettingChoice(
      key: ValueKey('date-format-${s?.name ?? 'system'}'),
      label: label,
      chosen: s == controller.value,
      onTap: () => onChanged(s),
    );
    return Container(
      key: const ValueKey('settings-date-format'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
      decoration: BoxDecoration(
        color: Mid.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Mid.rule),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.dateFormatTitle, style: onest(16, weight: 600)),
          const SizedBox(height: 16),
          Row(
            children: [
              choice(
                null,
                _isMac ? t.languageSameAsMac : t.languageSameAsWindows,
              ),
              for (final s in DateStyle.values) choice(s, s.full(example)),
            ],
          ),
          if (controller.value == null) ...[
            const SizedBox(height: 10),
            Text(
              t.languageShowingNow(
                controller.style.full(example),
                _isMac ? t.theMac : t.windowsName,
              ),
              style: onest(12.5, color: Mid.ink3),
            ),
          ],
        ],
      ),
    );
  }
}

/// A bill tied to the row that paid it: what the popup says, and how it
/// comes undone and back.
class _Tie {
  const _Tie({required this.message, required this.undo, required this.redo});
  final String message;
  final Future<void> Function() undo;
  final Future<void> Function() redo;
}

/// What the person answered in [_BillQuestion].
enum _BillAnswer { paid, rest, several, notIt }

/// Asks whether a row in a bill's category paid it, when it isn't near the
/// bill (ADR 0004, "A bill paid another way"): far less, part, far more,
/// or two or three bills' worth. Enter answers with the likely answer, Esc
/// closes it with nothing decided, and the bill's row asks again.
class _BillQuestion extends StatelessWidget {
  const _BillQuestion({
    this.keys = true,
    required this.payment,
    required this.account,
    required this.category,
    required this.dues,
  });
  final BillPayment payment;

  /// Enter answers with the likely answer; not when opened by a save.
  final bool keys;

  /// The account the row is in, when it isn't the bill's.
  final String? account;

  /// The bill's category, for what a payment over it comes out of.
  final String? category;

  /// The bill's date and those after it a payment for several would pay.
  final List<DateTime> dues;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final p = payment, bill = p.bill, row = p.row;
    final currency = bill.currency;
    String money(int v) => formatShort(v.abs(), currency: currency);
    final name = rowPayee(t, bill);
    final payee = rowPayee(t, row);
    final when = sayDate(t, row.date);
    final amount = billPaidPart(p);
    final paidLine = account == null
        ? t.billAskPaid(payee, money(amount), when)
        : t.billAskPaidFrom(payee, money(amount), account!, when);
    final billLine = t.billAskBill(money(bill.amount), sayDate(t, bill.date));
    final short = bill.amount.abs() - amount.abs();
    final String title;
    final List<String> lines;
    final List<({String label, _BillAnswer answer, String key})> answers;
    final _BillAnswer likely;
    switch (p.fit) {
      case BillFit.part:
        title = t.billRestTitle(money(short));
        lines = [t.billRestPaid(money(amount), money(bill.amount), name)];
        answers = [
          (label: t.rowsNotThisBill, answer: _BillAnswer.notIt, key: 'no'),
          (label: t.billRestNo, answer: _BillAnswer.paid, key: 'paid'),
          (
            label: t.billRestYes(sayDate(t, bill.date)),
            answer: _BillAnswer.rest,
            key: 'rest',
          ),
        ];
        likely = _BillAnswer.rest;
      case BillFit.several when dues.length >= 2:
        final each = money(bill.amount);
        title = t.billSeveralTitle(dues.length, name);
        lines = [
          t.billSeveralPaid(money(amount), when),
          dues.length == 2
              ? t.billSeveralBills2(
                  sayDate(t, dues[0]),
                  sayDate(t, dues[1]),
                  each,
                )
              : t.billSeveralBills3(
                  sayDate(t, dues[0]),
                  sayDate(t, dues[1]),
                  sayDate(t, dues[2]),
                  each,
                ),
        ];
        answers = [
          (label: t.billSeveralOne, answer: _BillAnswer.paid, key: 'one'),
          (
            label: t.billSeveralYes(dues.length),
            answer: _BillAnswer.several,
            key: 'several',
          ),
        ];
        likely = _BillAnswer.several;
      default:
        title = t.billAskTitle(name);
        lines = [
          paidLine,
          billLine,
          if (short < 0 && category != null)
            t.billAskMore(money(-short), category!),
        ];
        answers = [
          (label: t.billAskNo, answer: _BillAnswer.notIt, key: 'no'),
          (label: t.billAskYes, answer: _BillAnswer.paid, key: 'paid'),
        ];
        // Far less than the bill is more likely something else.
        likely = p.fit == BillFit.small ? _BillAnswer.notIt : _BillAnswer.paid;
    }
    return Dialog(
      backgroundColor: Mid.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Mid.rule),
      ),
      child: CallbackShortcuts(
        bindings: {
          if (keys)
            const SingleActivator(LogicalKeyboardKey.enter): () =>
                Navigator.of(context).pop(likely),
        },
        child: Focus(
          autofocus: true,
          child: SizedBox(
            width: 620,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
              child: Column(
                key: const ValueKey('bill-question'),
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: onest(17, weight: 600, letterSpacing: -0.2),
                  ),
                  const SizedBox(height: 12),
                  for (final l in lines) ...[
                    Text(l, style: onest(13.5, tabular: true)),
                    const SizedBox(height: 6),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Spacer(),
                      for (final (i, a) in answers.indexed) ...[
                        if (i > 0) const SizedBox(width: 8),
                        a.answer == likely
                            ? _PrimaryButton(
                                key: ValueKey('bill-${a.key}'),
                                label: a.label,
                                icon: Icons.check_rounded,
                                tooltip: 'Enter',
                                onTap: () =>
                                    Navigator.of(context).pop(a.answer),
                              )
                            : BarButton(
                                key: ValueKey('bill-${a.key}'),
                                label: a.label,
                                onTap: () =>
                                    Navigator.of(context).pop(a.answer),
                              ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An account whose opening balance already counts a row just added:
/// what the row did to it, and the balance's row.
typedef _OpeningHeld = ({int accountId, int amount, RegisterRow opening});

/// An account whose opening balance a deleted or changed row was taken out
/// of: what the row does there [now], and the balance it comes [to] once
/// put right.
typedef _PutBack = ({int accountId, int now, int to});
