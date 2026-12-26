part of 'phone_app.dart';

// The phone's Ledger tab is the register (#527, owner's pick of sketch C,
// ADR 0004 "The register on the phone"): every account's rows, newest first,
// narrowed to one account by the chip at the top, with the computer's filter
// tabs and a search. A tapped row opens where it is. Add a transaction opens
// the amount pad.

/// Which rows the tabs show.
enum _Show { all, uncleared, scheduled, uncategorized }

class _RegisterScreen extends StatefulWidget {
  const _RegisterScreen({
    required this.store,
    required this.now,
    required this.onAdd,
  });
  final PhoneStore store;
  final DateTime Function() now;

  /// Opens the amount pad; done when it is closed again.
  final Future<void> Function() onAdd;

  @override
  State<_RegisterScreen> createState() => _RegisterState();
}

class _RegisterState extends State<_RegisterScreen>
    with SingleTickerProviderStateMixin {
  /// The account shown, or null for all of them.
  int? _account;
  var _show = _Show.all;
  var _searching = false;
  final _search = TextEditingController();

  /// The rows that may have paid a bill, by the row's transaction, and the
  /// bills they may have paid, by the bill's.
  final _paidBy = <int, List<BillPayment>>{};
  Map<int, BillPayment> _paymentOf = const {};

  /// The row opened in place, by its entry.
  ({int txn, int entry})? _open;

  /// The row asked for with its account (the import's Show), to be
  /// scrolled to while it stays open.
  ({int txn, int entry})? _revealed;
  final _revealKey = GlobalKey();
  final _scroll = ScrollController();

  /// Where the open row is among the list's children, and how many there
  /// are, as last built: a row far down isn't built until scrolled near.
  ({int at, int of})? _openPlace;

  /// The same for the first lit row, and its key once built.
  ({int at, int of})? _litPlace;
  final _litKey = GlobalKey();
  ({int txn, int entry})? _litFirst;

  /// A reconcile in progress (#530), if any.
  _Reconciling? _rec;

  /// Lock pressed twice before the first is written locks once.
  var _locking = false;

  /// The rows whose symbol was tapped and whose write isn't drawn yet: a
  /// second tap waits for the first, and so does Lock.
  final _ticking = <int>{};

  /// The rows the person just saved here or added on the pad: lit in gold,
  /// fading within about a second, as on the computer (#546). Never rows a
  /// computer sent in.
  var _lit = <int>{};
  late final _litFade =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 900),
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) {
          setState(() => _lit = {});
        }
      });
  late final Animation<double> _litGlow = ReverseAnimation(
    CurvedAnimation(
      parent: _litFade,
      curve: const Interval(0.15, 1, curve: Curves.easeOutCubic),
    ),
  );

  /// The fade starts when the first lit row is drawn, so a page still
  /// sliding away or a slow reload never eats its bright moment.
  void _light(Set<int> txns) {
    if (!mounted || txns.isEmpty) return;
    _litFade.stop();
    _litFade.value = 0;
    _litLooks = 0;
    _litJumps = 0;
    setState(() => _lit = txns);
  }

  /// Puts the gold out: an Undo never lights (#546).
  void _unlight() {
    if (!mounted || _lit.isEmpty) return;
    _litFade.stop();
    setState(() => _lit = {});
  }

  /// How often the lit row has been looked for and jumped toward: a row
  /// not drawn within 60 frames (a tab, chip or search hides it) is let go,
  /// and the list is jumped at most 8 times.
  var _litLooks = 0;
  var _litJumps = 0;
  var _litLooking = false;

  /// After a frame with rows lit and not yet fading: once the first is
  /// drawn, the fade starts and it is brought into sight; one listed but not
  /// built yet is jumped near, and looked for again after the next frame.
  void _lookForLit() {
    if (_lit.isEmpty || _litLooking || _litFade.value > 0) return;
    _litLooking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _litLooking = false;
      final txns = _lit;
      if (!mounted || txns.isEmpty || _litFade.value > 0) return;
      final built = _litKey.currentContext;
      if (built != null && built.mounted) {
        _litFade.forward(from: 0);
        unawaited(_bringLitIntoSight(txns));
        return;
      }
      if (++_litLooks > 60) {
        _unlight();
        return;
      }
      final place = _litPlace;
      if (place != null && _scroll.hasClients && _litJumps < 8) {
        _litJumps++;
        final at = _scroll.position;
        at.jumpTo(at.maxScrollExtent * place.at / place.of);
      }
    });
  }

  /// Out of sight, it comes just into view; in sight, nothing moves under
  /// the thumb.
  Future<void> _bringLitIntoSight(Set<int> txns) async {
    for (final policy in const [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      final at = _litKey.currentContext;
      if (!mounted || _lit != txns || at == null || !at.mounted) return;
      await Scrollable.ensureVisible(
        at,
        alignmentPolicy: policy,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// Opens the pad; once it closes, lights what this phone added there.
  Future<void> _add() async {
    final before = {for (final r in _everyRow) r.txnId};
    await widget.onAdd();
    // What the pad saved is taken into the phone's ledger a moment later.
    await widget.store.settle?.call();
    if (!mounted) return;
    final device = widget.store.device;
    _light({
      for (final r in _everyRow)
        if (!before.contains(r.txnId) &&
            r.madeHow == MadeHow.phone &&
            r.madeOn == device)
          r.txnId,
    });
  }

  List<RegisterRow> get _everyRow {
    final data = widget.store.snapshot.data;
    if (data == null) return const [];
    final all = data.registerAll();
    return [...all.posted, ...all.scheduled];
  }

  @override
  void initState() {
    super.initState();
    widget.store.registerRequest.addListener(_requested);
    // An account asked for before this tab was built.
    WidgetsBinding.instance.addPostFrameCallback((_) => _requested());
  }

  /// The Accounts page asked for one account (#529).
  void _requested() {
    final id = widget.store.registerRequest.value;
    if (id == null || !mounted) return;
    widget.store.registerRequest.value = null;
    final txn = widget.store.registerRow;
    widget.store.registerRow = null;
    _endReconcile();
    final data = widget.store.snapshot.data;
    final rows = data == null || !data.accounts.containsKey(id)
        ? null
        : data.registerFor(id);
    final row = txn == null || rows == null
        ? null
        : [
            ...rows.posted,
            ...rows.scheduled,
          ].where((r) => r.txnId == txn).firstOrNull;
    final key = row == null ? null : (txn: row.txnId, entry: row.entryId);
    setState(() {
      _account = id;
      _open = key;
      _revealed = key;
      if (row != null) {
        // Shown whatever tab or search was on.
        _show = row.scheduled ? _Show.scheduled : _Show.all;
        _searching = false;
        _search.clear();
      }
    });
    if (key != null) unawaited(_reveal(key));
  }

  /// Scrolls until the asked-for row is built, then brings it into view.
  Future<void> _reveal(({int txn, int entry}) key) async {
    for (var tries = 0; tries < 12; tries++) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || _revealed != key || _open != key) return;
      final built = _revealKey.currentContext;
      if (built != null && built.mounted) {
        await Scrollable.ensureVisible(
          built,
          alignment: 0.15,
          duration: const Duration(milliseconds: 250),
        );
        return;
      }
      final place = _openPlace;
      if (place == null || !_scroll.hasClients) return;
      final at = _scroll.position;
      at.jumpTo(at.maxScrollExtent * place.at / place.of);
    }
  }

  @override
  void dispose() {
    widget.store.registerRequest.removeListener(_requested);
    _litFade.dispose();
    _scroll.dispose();
    _search.dispose();
    _rec?.dispose();
    _rec = null;
    super.dispose();
  }

  LedgerData get _data => widget.store.snapshot.data!;

  ({List<RegisterRow> posted, List<RegisterRow> scheduled}) get _rows {
    final data = _data;
    final id = _account;
    // An account that is gone from the ledger shows all of them.
    return id != null && data.accounts.containsKey(id)
        ? data.registerFor(id)
        : data.registerAll();
  }

  int? get _uncategorizedId =>
      _data.categories.where(isUncategorized).firstOrNull?.id;

  bool _waiting(RegisterRow r) =>
      _uncategorizedId != null && r.categoryId == _uncategorizedId;

  /// "Income · Altan Gadas" when income is from a regular income that has a
  /// name, its paycheck or not (owner, 2026-12-26).
  String _categoryWords(Words t, RegisterRow r) {
    final pay = r.isIncome ? incomeFrom(_data, r) : null;
    final said = _payChoices(
      t,
      widget.store.snapshot,
    ).where((c) => pay != null && c.id == phonePayId(pay)).firstOrNull?.name;
    return said == null || said == t.rowsIncomePaycheck
        ? rowCategory(t, r)
        : said;
  }

  bool _matches(Words t, RegisterRow r, String typed) {
    final want = typed.trim().toLowerCase();
    if (want.isEmpty) return true;
    final amount = formatMoney(r.amount.abs(), currency: r.currency);
    return [
      rowPayee(t, r),
      r.memo,
      _categoryWords(t, r),
      amount,
    ].any((s) => s.toLowerCase().contains(want));
  }

  @override
  Widget build(BuildContext context) {
    _lookForLit();
    final t = context.t;
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final rows = _rows;
        final waiting = rows.posted.where(_waiting).length;
        final unclear = rows.posted
            .where((r) => r.cleared == Cleared.uncleared)
            .length;
        // A tab is offered only while there's something for it.
        final shows = [
          _Show.all,
          if (unclear > 0) _Show.uncleared,
          if (rows.scheduled.isNotEmpty) _Show.scheduled,
          if (waiting > 0) _Show.uncategorized,
        ];
        final show = shows.contains(_show) ? _show : _Show.all;
        final shown = switch (show) {
          _Show.all => rows.posted.reversed.toList(),
          _Show.uncleared =>
            rows.posted.reversed
                .where((r) => r.cleared == Cleared.uncleared)
                .toList(),
          _Show.scheduled => rows.scheduled,
          _Show.uncategorized => rows.posted.reversed.where(_waiting).toList(),
        }.where((r) => _matches(t, r, _search.text)).toList();
        // One account chosen: its header leads the rows, with the tabs
        // under it, so a long forecast scrolls away with them.
        final account = _account == null
            ? null
            : _data.accounts[_account]?.deleted == false
            ? _data.accounts[_account]
            : null;
        if (_rec case final rec?) {
          if (account != null &&
              account.id == rec.accountId &&
              !account.isCash) {
            return _reconcileView(t, rec, account, rows.posted);
          }
          // Its account went, or became cash (another computer's change):
          // nothing is left to reconcile.
          WidgetsBinding.instance.addPostFrameCallback((_) => _endReconcile());
        }
        final tabs = shows.length > 1 ? _tabs(t, shows, show, waiting) : null;
        final lead = account == null
            ? null
            : Column(
                children: [
                  _AccountHeader(
                    store: widget.store,
                    account: account,
                    today: widget.now(),
                    onReconcile: account.isCash
                        ? null
                        : () => _startReconcile(account),
                    onImport: account.isCash
                        ? null
                        : () => unawaited(
                            _openImport(
                              context,
                              store: widget.store,
                              account: account,
                              today: widget.now(),
                            ),
                          ),
                  ),
                  ?tabs,
                ],
              );
        return Stack(
          children: [
            Column(
              children: [
                _top(t),
                // Behind for more than a day (#765): said where the rows are,
                // above them, whichever account is open.
                if (!widget.store.snapshot.onItsOwn &&
                    (widget.store.snapshot.catchingUp ||
                        widget.store.snapshot.differs ||
                        _FromMac.behind(
                          widget.store.snapshot.madeAt,
                          widget.now(),
                        )))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _FromMac(
                        made: widget.store.snapshot.madeAt,
                        today: widget.now(),
                        catchingUp: widget.store.snapshot.catchingUp,
                        differs: widget.store.snapshot.differs,
                      ),
                    ),
                  ),
                if (lead == null) ?tabs,
                Expanded(child: _list(t, shown, lead: lead)),
              ],
            ),
            // Not over the row being edited (owner, 2026-12-26).
            if (!shown.any((r) => (txn: r.txnId, entry: r.entryId) == _open))
              Positioned(right: 16, bottom: 16, child: _addButton(t)),
          ],
        );
      },
    );
  }

  Widget _addButton(Words t) => FloatingActionButton.extended(
    key: const ValueKey('add-transaction'),
    backgroundColor: Mid.fill,
    foregroundColor: Mid.onFill,
    onPressed: _add,
    icon: const Icon(Icons.add_rounded),
    label: Text(t.ledgerAdd, style: onest(16, weight: 600)),
  );

  // ---------- reconcile (#530) ----------

  void _startReconcile(AccountInfo account) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final session = _Reconciling(
      accountId: account.id,
      date: dateOnly(widget.now()),
    );
    // Off by follows the number as it's typed.
    void again() {
      if (mounted && _rec == session) setState(() {});
    }

    session.balance.addListener(again);
    // The way out of a difference is offered once the number is typed.
    session.focus.addListener(again);
    setState(() {
      _rec?.dispose();
      _rec = session;
      _open = null;
      _searching = false;
      _search.clear();
    });
    widget.store.reconciling.value = true;
  }

  void _endReconcile() {
    final s = _rec;
    if (s == null) return;
    if (mounted) setState(() => _rec = null);
    widget.store.reconciling.value = false;
    // The card's field still holds the controller until this frame ends.
    WidgetsBinding.instance.addPostFrameCallback((_) => s.dispose());
  }

  /// The account's rows while it is reconciled: the card stays put and the
  /// rows not yet reconciled through the statement's date scroll under it.
  Widget _reconcileView(
    Words t,
    _Reconciling rec,
    AccountInfo account,
    List<RegisterRow> posted,
  ) {
    final data = _data;
    final today = dateOnly(widget.now());
    final cleared = data.clearedThrough(account.id, rec.date);
    final statement = rec.statement(account);
    final _ReconcileCheck check = (
      statement: statement,
      cleared: cleared.balance,
      toLock: cleared.toLock,
      uncleared: data.unclearedThrough(account.id, rec.date),
      hint: statement == null
          ? null
          : data.reconcileHint(
              account.id,
              rec.date,
              statement - cleared.balance,
            ),
    );
    final rows = posted.reversed
        .where(
          (r) => r.cleared != Cleared.reconciled && !r.date.isAfter(rec.date),
        )
        .toList();
    final last = data.summaryFor(account.id).reconciledOn;
    Future<void> pickDate() async {
      // Not before the last statement, not after today: the ledger takes
      // neither.
      final first = last != null && !last.isAfter(today)
          ? last
          : DateTime(2000);
      final picked = await showDatePicker(
        calendarDelegate: const StyledCalendar(),
        context: context,
        initialDate: rec.date.isBefore(first) ? first : rec.date,
        firstDate: first,
        lastDate: today,
      );
      if (picked == null || !mounted || _rec != rec) return;
      setState(() => rec.date = dateOnly(picked));
    }

    return PopScope(
      // Back leaves the reconcile, not the app.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _endReconcile();
      },
      child: Column(
        children: [
          _top(t, reconciling: account),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Column(
                children: [
                  // The card stays in view while rows are cleared; on a screen the
                  // keyboard has left too short for it, it scrolls in its own box.
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: box.maxHeight * 0.62,
                    ),
                    child: SingleChildScrollView(
                      child: _ReconcileCard(
                        session: rec,
                        account: account,
                        check: check,
                        onPickDate: () => unawaited(pickDate()),
                      ),
                    ),
                  ),
                  Expanded(
                    // A row the bank shows and the ledger lacks is added
                    // from here, the reconcile kept as it is, as on the
                    // computer.
                    child: Stack(
                      children: [
                        _list(
                          t,
                          rows,
                          reconciling: true,
                          lead: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 8, 30, 0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    t.rowsNotReconciledThrough(
                                      sayDate(t, rec.date),
                                    ),
                                    key: const ValueKey('reconcile-through'),
                                    style: onest(13, color: Mid.ink2),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  t.rowsColumnClearedBalance,
                                  style: onest(13, color: Mid.ink2),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Positioned(right: 16, bottom: 12, child: _addButton(t)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          _ReconcileBar(
            account: account,
            check: check,
            onCancel: _endReconcile,
            onLock: () => unawaited(_lock(account, rec, check)),
            onAdjust: () => unawaited(_adjust(account, rec, check, rows)),
            typing: rec.focus.hasFocus,
          ),
        ],
      ),
    );
  }

  /// A row's symbol tapped while reconciling: cleared, or back to uncleared.
  /// The symbol changing is the confirmation; a second tap takes it back.
  Future<void> _tick(RegisterRow r) async {
    if (_locking || !_ticking.add(r.entryId)) return;
    final t = context.t;
    // As the ledger has it now, not as the row was drawn.
    final now =
        _data
            .registerFor(r.accountId)
            .posted
            .where((x) => x.entryId == r.entryId)
            .firstOrNull
            ?.cleared ??
        r.cleared;
    final to = now == Cleared.uncleared ? Cleared.cleared : Cleared.uncleared;
    try {
      await widget.store.actRow(PhoneMarkCleared(r.entryId, to));
    } on DbException catch (e) {
      _say(dbProblem(t, e));
    } catch (e) {
      debugPrint('Clearing a row while reconciling failed: $e');
      _say(t.ledgerCouldntSave);
    } finally {
      _ticking.remove(r.entryId);
    }
  }

  /// The difference added as an adjustment, then locked. While rows through
  /// the statement's date are still uncleared, what that does is said first,
  /// with the numbers: on a phone most rows start uncleared, and an
  /// adjustment for all of them leaves the balance wrong by as much.
  Future<void> _adjust(
    AccountInfo account,
    _Reconciling rec,
    _ReconcileCheck c,
    List<RegisterRow> rows,
  ) async {
    final statement = c.statement;
    if (statement == null) return;
    final waiting = rows.where((r) => r.cleared == Cleared.uncleared).length;
    if (waiting > 0) {
      final t = context.t;
      final off = statement - c.cleared;
      final after = _data.summaryFor(account.id).working + off;
      String money(int v) => formatShort(v, currency: account.currency);
      final bankOff = account.isOwed ? -off : off;
      final go = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          key: const ValueKey('reconcile-adjust-ask'),
          backgroundColor: Mid.panel,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.reconcileStayUncleared(waiting, sayDate(t, rec.date)),
                style: onest(15),
              ),
              const SizedBox(height: 8),
              Text(
                account.isOwed
                    ? t.reconcileOwedWillBe(money(-after))
                    : t.reconcileWorkingWillBe(money(after)),
                style: onest(15),
              ),
            ],
          ),
          actions: [
            TextButton(
              key: const ValueKey('reconcile-adjust-ask-cancel'),
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(t.rowsCancel),
            ),
            TextButton(
              key: const ValueKey('reconcile-adjust-ask-go'),
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(foregroundColor: Mid.blue),
              child: Text(switch ((account.isOwed, bankOff > 0)) {
                (false, true) => t.rowsAdjustUpAndLock(money(bankOff)),
                (false, false) => t.rowsAdjustDownAndLock(money(-bankOff)),
                (true, true) => t.rowsAdjustOwedUpAndLock(money(bankOff)),
                (true, false) => t.rowsAdjustOwedDownAndLock(money(-bankOff)),
              }, textAlign: TextAlign.end),
            ),
          ],
        ),
      );
      if (go != true || !mounted || _rec != rec) return;
    }
    await _lock(account, rec, c, adjust: true);
  }

  /// Locks the statement; with [adjust], the difference goes in as a
  /// Reconcile adjustment first.
  Future<void> _lock(
    AccountInfo account,
    _Reconciling rec,
    _ReconcileCheck c, {
    bool adjust = false,
  }) async {
    final statement = c.statement;
    // A tick still being written would change the sum this was pressed on.
    if (statement == null || _locking || _ticking.isNotEmpty) return;
    final t = context.t;
    final store = widget.store;
    final act = PhoneReconcile(
      account.id,
      date: rec.date,
      balance: statement,
      // Only the difference that was on the button.
      adjustBy: adjust ? statement - c.cleared : null,
    );
    final PhoneActed done;
    _locking = true;
    try {
      done = await store.actRow(act);
    } on ReconcileMismatchException {
      _say(t.ledgerClearedRowsChanged);
      return;
    } on ReconcileDateException catch (e) {
      _say(dbProblem(t, e));
      return;
    } catch (e) {
      debugPrint('Locking a reconcile on the phone failed: $e');
      _say(t.ledgerCouldntSave);
      return;
    } finally {
      _locking = false;
    }
    if (!mounted) return;
    _endReconcile();
    final record = act.done;
    if (record == null) return;
    final n = record.entryIds.length - (record.adjustmentTxnId == null ? 0 : 1);
    final off = statement - c.cleared;
    final shownOff = account.isOwed ? -off : off;
    // The computer's toast, in its words.
    final said = [
      t.ledgerReconciledThrough(account.name, sayDate(t, rec.date)),
      if (n != 0) t.ledgerLocked(n),
      if (record.adjustmentTxnId != null)
        t.ledgerAdjustmentAdded(
          formatShort(shownOff.abs(), currency: account.currency),
        ),
    ].join(' · ');
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: phoneSnackTime,
          key: const ValueKey('reconcile-locked'),
          backgroundColor: Mid.raised,
          content: Text(said, style: onest(15, color: Mid.ink)),
          action: SnackBarAction(
            label: t.ledgerUndo,
            textColor: Mid.blue,
            onPressed: () {
              _unlight();
              unawaited(store.replay(done.undo));
            },
          ),
        ),
      );
  }

  /// Undo this reconcile, on a row its account's newest reconcile locked:
  /// that reconcile's rows go back to cleared, whenever it was done.
  Future<void> _unreconcile(RegisterRow r) {
    final t = context.t;
    final act = PhoneUndoReconcile(r.accountId);
    return _act(
      r,
      act,
      '',
      said: (e) => e is DbException ? dbProblem(t, e) : t.ledgerCouldntSave,
      then: (_) {
        final record = act.done;
        if (record == null) return t.rowsUndoThisReconcile;
        final label = t.ledgerReconcileUndone(sayDate(t, record.date));
        final n = record.entryIds.length;
        return n == 0 ? label : '$label · ${t.ledgerBackToCleared(n)}';
      },
    );
  }

  /// The ⋯ beside the account chosen: after an archive or a delete the
  /// account is gone from view, so the Ledger shows all of them.
  Future<void> _accountAct(AccountInfo a, _AccountAct act) async {
    final left = await _runAccountAct(
      context,
      store: widget.store,
      account: a,
      act: act,
      today: widget.now(),
    );
    if (left && mounted) setState(() => _account = null);
  }

  Widget _top(Words t, {AccountInfo? reconciling}) {
    // While reconciling the account can't be changed and nothing is searched:
    // its name alone.
    if (reconciling != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: SizedBox(
          height: 48,
          child: Row(
            children: [
              Flexible(
                child: Text(
                  reconciling.name,
                  key: const ValueKey('reconcile-account'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: onest(22, weight: 600, color: Mid.ink),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final accounts = widget.store.snapshot.accounts;
    final chosen = accounts
        .where((a) => a.id == '${_account ?? ''}')
        .firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
      child: SizedBox(
        height: 48,
        child: _searching
            ? Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('register-search'),
                      controller: _search,
                      autofocus: true,
                      onChanged: (_) => setState(() {}),
                      style: onest(16, color: Mid.ink),
                      cursorColor: Mid.blue,
                      decoration: InputDecoration(
                        hintText: t.ledgerSearchHint,
                        hintStyle: onest(16, color: Mid.ink3),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('register-search-close'),
                    icon: Icon(Icons.close_rounded, color: Mid.ink2),
                    onPressed: () => setState(() {
                      _searching = false;
                      _search.clear();
                    }),
                  ),
                ],
              )
            : Row(
                children: [
                  // The title whole, and the account's name in what's left:
                  // a Spacer took half the room and cut the title (#883).
                  // Very large text shrinks to leave the name some.
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 100),
                    child: Shrink(
                      Text(
                        t.ledgerSectionLedger,
                        maxLines: 1,
                        softWrap: false,
                        style: onest(22, weight: 600, color: Mid.ink),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: PopupMenuButton<int?>(
                        key: const ValueKey('register-account'),
                        color: Mid.raised,
                        onSelected: (id) => setState(() {
                          _account = id;
                          _open = null;
                        }),
                        itemBuilder: (_) => [
                          PopupMenuItem<int?>(
                            value: null,
                            child: Text(
                              t.ledgerAllAccounts,
                              style: onest(16, color: Mid.ink),
                            ),
                          ),
                          for (final a in accounts)
                            PopupMenuItem<int?>(
                              value: int.tryParse(a.id),
                              child: Text(
                                a.name,
                                style: onest(16, color: Mid.ink),
                              ),
                            ),
                        ],
                        child: Container(
                          height: 40,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: Mid.card,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 130,
                                  ),
                                  child: Text(
                                    chosen?.name ?? t.ledgerAllAccounts,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: onest(
                                      15,
                                      weight: 600,
                                      color: Mid.ink,
                                    ),
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.arrow_drop_down_rounded,
                                color: Mid.ink2,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_data.accounts[_account] case final a?
                      when !a.deleted && !a.archived)
                    _AccountMenu(
                      account: a,
                      onPick: (act) => _accountAct(a, act),
                    ),
                  IconButton(
                    key: const ValueKey('register-search-open'),
                    icon: Icon(Icons.search_rounded, color: Mid.ink2),
                    onPressed: () => setState(() => _searching = true),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _tabs(Words t, List<_Show> shows, _Show on, int waiting) {
    String name(_Show s) => switch (s) {
      _Show.all => t.rowsTabAll,
      _Show.uncleared => t.rowsTabUncleared,
      _Show.scheduled => t.rowsTabScheduled,
      _Show.uncategorized => '${t.rowsTabUncategorized} $waiting',
    };
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: [
          for (final s in shows)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                key: ValueKey('register-tab-${s.name}'),
                label: Text(name(s), style: onest(14)),
                selected: s == on,
                showCheckmark: false,
                selectedColor: Mid.blue,
                backgroundColor: Mid.raised,
                labelStyle: onest(14, color: s == on ? Mid.onAccent : Mid.ink2),
                side: BorderSide.none,
                onSelected: (_) => setState(() {
                  _show = s;
                  _open = null;
                }),
              ),
            ),
        ],
      ),
    );
  }

  Widget _list(
    Words t,
    List<RegisterRow> rows, {
    Widget? lead,
    bool reconciling = false,
  }) {
    if (rows.isEmpty) {
      return lead == null
          ? const SizedBox.shrink()
          : ListView(
              key: const ValueKey('register-list'),
              padding: const EdgeInsets.only(bottom: 88),
              children: [lead],
            );
    }
    final today = widget.now();
    final children = <Widget>[?lead];
    // The rows already in that may have paid a bill, by bill and by row.
    final payments = billPayments(
      _data,
      today,
      uncategorizedId: _uncategorizedId,
    );
    _paidBy.clear();
    for (final p in payments.values) {
      (_paidBy[p.row.txnId] ??= []).add(p);
    }
    _paymentOf = payments;
    DateTime? day;
    int? openAt;
    int? litAt;
    _litFirst = null;
    for (final r in rows) {
      final d = DateTime(r.date.year, r.date.month, r.date.day);
      if (day != d) {
        day = d;
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: Text(
              DateTime(today.year, today.month, today.day) == d
                  ? t.today
                  : shortDate(d),
              style: onest(13, weight: 500, color: Mid.ink2),
            ),
          ),
        );
      }
      if (_open == (txn: r.txnId, entry: r.entryId)) openAt = children.length;
      if (litAt == null && _lit.contains(r.txnId)) {
        litAt = children.length;
        _litFirst = (txn: r.txnId, entry: r.entryId);
      }
      children.add(_row(t, r, reconciling: reconciling));
    }
    _openPlace = openAt == null ? null : (at: openAt, of: children.length);
    _litPlace = litAt == null ? null : (at: litAt, of: children.length);
    return ListView(
      key: const ValueKey('register-list'),
      controller: _scroll,
      // Room for Add under the last row.
      padding: const EdgeInsets.only(bottom: 88),
      // While reconciling, a drag puts the keyboard away.
      keyboardDismissBehavior: reconciling
          ? ScrollViewKeyboardDismissBehavior.onDrag
          : ScrollViewKeyboardDismissBehavior.manual,
      children: children,
    );
  }

  Widget _row(Words t, RegisterRow r, {bool reconciling = false}) {
    final key = (txn: r.txnId, entry: r.entryId);
    final open = _open == key;
    final all = _account == null;
    final account = widget.store.snapshot.accounts
        .where((a) => a.id == '${r.accountId}')
        .firstOrNull;
    final category = _categoryWords(t, r);
    final line2 = all && account != null
        ? '$category · ${account.name}'
        : category;
    final lit = _lit.contains(r.txnId);
    final box = Container(
      key: ValueKey('register-row-${r.txnId}-${r.entryId}'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      decoration: BoxDecoration(
        // The card is drawn under it by [SavedGlow], with the gold when lit.
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: open ? Border.all(color: Mid.blue, width: 2) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _open = open ? null : key),
            child: Padding(
              padding: reconciling
                  ? const EdgeInsets.fromLTRB(4, 6, 14, 6)
                  : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(
                  children: [
                    if (reconciling) ...[
                      // The bank stays beside the tick while reconciling,
                      // when it says the most (#557).
                      SizedBox(
                        width: 14,
                        child: r.inBankFile
                            ? Tooltip(
                                message: bankTip(t, r),
                                child: const BankGlyph(),
                              )
                            : null,
                      ),
                      // The symbol is the button here: a tap clears the row
                      // or takes that back; the rest of the row still opens.
                      Semantics(
                        button: true,
                        label: r.cleared == Cleared.uncleared
                            ? t.rowsMarkCleared
                            : t.rowsMarkUncleared,
                        child: InkResponse(
                          key: ValueKey('reconcile-tick-${r.entryId}'),
                          onTap: () => unawaited(_tick(r)),
                          radius: 24,
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Center(
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: Mid.raised,
                                  shape: BoxShape.circle,
                                ),
                                child: Transform.scale(
                                  scale: 1.4,
                                  child: Center(
                                    child: StatusGlyph(
                                      r.cleared,
                                      color: r.cleared == Cleared.cleared
                                          ? Mid.ink
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ] else ...[
                      // The bank before the cleared mark, as on the
                      // computer (#557); its place kept so names line up.
                      SizedBox(
                        width: 14,
                        child: r.inBankFile
                            ? Tooltip(
                                message: bankTip(t, r),
                                child: const BankGlyph(),
                              )
                            : null,
                      ),
                      const SizedBox(width: 6),
                      StatusGlyph(
                        r.cleared,
                        color: r.cleared == Cleared.reconciled
                            ? Mid.gold
                            : null,
                      ),
                    ],
                    SizedBox(width: reconciling ? 6 : 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rowPayee(t, r),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: onest(16, weight: 500, color: Mid.ink),
                          ),
                          Text(
                            line2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: onest(13, color: Mid.ink2),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 140),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Money(
                            r.amount,
                            currency: r.currency,
                            size: 16,
                            weight: 600,
                            sign: MoneySign.plusForPositive,
                            color: r.amount > 0 ? Mid.green : Mid.ink,
                          ),
                          // The cleared balance after this row, to set
                          // against the statement's line by line; an
                          // uncleared row has none.
                          if (reconciling && r.cleared != Cleared.uncleared)
                            Shrink(
                              Text(
                                formatShort(
                                  _data.accounts[r.accountId]?.isOwed == true
                                      ? -r.clearedBalance
                                      : r.clearedBalance,
                                  currency: r.currency,
                                ),
                                key: ValueKey('reconcile-balance-${r.entryId}'),
                                maxLines: 1,
                                style: onest(
                                  13,
                                  tabular: true,
                                  color: Mid.ink2,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (open)
            _RowEdit(
              key: ValueKey('register-open-${r.txnId}-${r.entryId}'),
              row: r,
              store: widget.store,
              categories: [
                for (final c in _data.knownCategories)
                  if (c.currency == r.currency) c,
              ],
              onCancel: () => setState(() => _open = null),
              today: widget.now(),
              onSave: (edit) => _save(r, edit),
              onAskAgain: _answered(r)
                  ? () => unawaited(
                      _act(
                        r,
                        PhoneAskIncome(r.txnId, r.accountId),
                        t.ledgerFiledUnder(_categoryWords(t, r)),
                        said: (_) => t.ledgerCouldntChangeCategory,
                      ),
                    )
                  : null,
              onConfirm: (edit, keepOwed) => _confirm(r, edit, keepOwed),
              onUnreconcile: r.latestReconcile
                  ? () => unawaited(_unreconcile(r))
                  : null,
              more: _more(t, r),
            ),
          // A bill isn't asked about in the middle of a reconcile.
          if (!reconciling) ..._paidLines(t, r),
          if (!reconciling && !open) ..._incomeAsk(t, r),
        ],
      ),
    );
    // Every card is wrapped, lit or not, so none is rebuilt when the gold
    // comes and goes.
    final shown = SavedGlow(
      mark: lit && _litFirst == key ? _litKey : null,
      glow: lit ? _litGlow : null,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      radius: 12,
      base: Mid.card,
      child: box,
    );
    // The row the import's Show asked for, found to be scrolled to.
    return open && _revealed == key
        ? KeyedSubtree(key: _revealKey, child: shown)
        : shown;
  }

  /// Income already in that was answered for, as the paycheck or as extra
  /// money, with a payday it could be: picking Income again asks again
  /// (owner, 2026-12-26), as on the computer.
  bool _answered(RegisterRow r) =>
      !r.scheduled &&
      r.isIncome &&
      (r.payScheduleId != null || saidExtra(_data.prefs, r.txnId) != null) &&
      incomeChoices(
        _data,
        accountId: r.accountId,
        date: r.date,
        today: dateOnly(widget.now()),
        amount: r.amount,
        but: r.txnId,
      ).isNotEmpty;

  /// "Is this your expected paycheck, or extra money?" under income typed
  /// ahead, or marked on a row already in.
  List<Widget> _incomeAsk(Words t, RegisterRow r) {
    final asks = incomeAsked(_data, r, today: dateOnly(widget.now()));
    if (asks.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
        child: _IncomeAnswers(
          choices: asks,
          named: (p) => payTitle(t, _data, p),
          onExpected: (c) => unawaited(
            _act(
              r,
              PhoneExpectedPaycheck(r.txnId, r.accountId, c.pay.id, c.payday),
              t.incomeIsPaycheck(sayDate(t, c.payday)),
              said: (_) => t.ledgerCouldntSave,
            ),
          ),
          onExtra: () => unawaited(
            _act(
              r,
              PhoneSetPrefs({
                incomeExtraKey(r.txnId):
                    incomeSourceAsked(_data.prefs, r.txnId) ?? incomeNoPay,
                incomeAskKey(r.txnId): null,
              }),
              t.incomeExtra,
              said: (_) => t.ledgerCouldntSave,
            ),
          ),
        ),
      ),
    ];
  }

  /// Under a scheduled bill a row already in may have paid, or under that
  /// row: asked, Yes or No (#527).
  /// A split can have a line for each of the bills it may have paid.
  List<Widget> _paidLines(Words t, RegisterRow r) => r.scheduled
      ? [
          if (_paymentOf[r.txnId] case final p?)
            _paidLine(t, r, p, asBill: true),
        ]
      : [
          for (final p in _paidBy[r.txnId] ?? const <BillPayment>[])
            _paidLine(t, r, p, asBill: false),
        ];

  Widget _paidLine(
    Words t,
    RegisterRow r,
    BillPayment p, {
    required bool asBill,
  }) {
    final data = _data;
    final found = p.row;
    final String text;
    if (asBill) {
      final amount = formatMoney(billPaidPart(p), currency: found.currency);
      text = found.accountId == r.accountId
          ? t.rowsPaidOnAsk(sayDate(t, found.date), rowPayee(t, found), amount)
          : t.rowsPaidOnAskFrom(
              sayDate(t, found.date),
              rowPayee(t, found),
              amount,
              data.accounts[found.accountId]?.name ?? '',
            );
    } else {
      text = t.billAskTitle(rowPayee(t, p.bill));
    }
    return _PaidAsk(
      key: ValueKey('looks-paid-${p.bill.txnId}-${found.txnId}'),
      text: text,
      onYes: () => unawaited(_answerPaid(p)),
      onNo: () => unawaited(_notIt(p)),
    );
  }

  /// Yes: a row near its bill paid it; one that isn't is asked about first.
  Future<void> _answerPaid(BillPayment p) async {
    if (p.fit == BillFit.paid) return _tie(p);
    final data = _data;
    final answer = await Navigator.of(context).push<_BillAnswer>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _BillAskPage(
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
      ),
    );
    if (!mounted) return;
    switch (answer) {
      case _BillAnswer.paid:
        await _tie(p);
      case _BillAnswer.rest:
        await _tie(p, keepRest: true);
      case _BillAnswer.several:
        await _tie(p, bills: p.bills);
      case _BillAnswer.notIt:
        await _notIt(p);
      case null:
        break;
    }
  }

  Future<void> _tie(BillPayment p, {bool keepRest = false, int bills = 1}) {
    final t = context.t;
    final bill = p.bill;
    final name = rowPayee(t, bill);
    final rest = keepRest && bill.kind == RowKind.simple
        ? bill.amount.abs() - billPaidPart(p).abs()
        : null;
    return _act(
      p.row,
      PhoneBillPaid(bill, p.row, keepRest: keepRest, bills: bills),
      '',
      said: (e) => t.ledgerCouldntSaveBecause(dbProblem(t, e as DbException)),
      // The next bill's date is known once it is scheduled: said after.
      then: (after) {
        final next = _nextBill(after, bill.planCategoryId);
        if (rest != null) {
          return t.ledgerBillRest(
            name,
            formatShort(rest, currency: bill.currency),
            sayDate(t, bill.date),
          );
        }
        if (bills > 1 && next != null) {
          return t.ledgerBillsPaidNext(bills, name, sayDate(t, next));
        }
        return next != null
            ? t.ledgerBillPaidNext(name, sayDate(t, next))
            : t.ledgerBillPaidOnly(name);
      },
    );
  }

  /// The soonest bill of [category]'s plan still scheduled, or null.
  DateTime? _nextBill(PhoneSnapshot after, int? category) {
    final data = after.data;
    if (data == null || category == null) return null;
    DateTime? next;
    for (final r in data.registerAll().scheduled) {
      if (r.planCategoryId == category &&
          (next == null || r.date.isBefore(next))) {
        next = r.date;
      }
    }
    return next;
  }

  /// No: that row isn't this bill, which stops asking about it.
  Future<void> _notIt(BillPayment p) {
    final t = context.t;
    return _act(
      p.bill,
      PhoneNotIt(p.bill.txnId, p.row.txnId),
      t.ledgerNotTheBill(rowPayee(t, p.bill), sayDate(t, p.bill.date)),
      said: (_) => t.ledgerCouldntSave,
    );
  }

  /// "Not this bill" on a row that was taken as a bill paid.
  Future<void> _notThisBill(RegisterRow r, BillTie tie) {
    final t = context.t;
    final act = PhoneNotTheBill(r, tie);
    final name = switch (tie.category) {
      final id? => _data.accounts[id]?.name,
      null => null,
    };
    return _act(
      r,
      act,
      '',
      said: (_) => t.ledgerCouldntSave,
      // Whether it is to pay again is known once it's done.
      then: (_) => notTheBillWords(t, name ?? rowPayee(t, r), act.due),
    );
  }

  /// The ⋯ beside Save and Cancel: Mark cleared or uncleared, Move to,
  /// Delete (#527).
  Widget _more(Words t, RegisterRow r) {
    final cleared = r.cleared == Cleared.uncleared;
    return PopupMenuButton<String>(
      key: const ValueKey('row-more'),
      color: Mid.raised,
      icon: Icon(Icons.more_horiz_rounded, color: Mid.ink2),
      onSelected: (what) {
        switch (what) {
          case 'cleared':
            unawaited(_markCleared(r));
          case 'move':
            unawaited(_move(r));
          case 'nobill':
            unawaited(_noBill(r));
          case 'delete':
            unawaited(_delete(r));
          default:
            final ties = billTies(_data.prefs, r);
            for (final (i, tie) in ties.indexed) {
              if (what == 'notthis$i') unawaited(_notThisBill(r, tie));
            }
        }
      },
      itemBuilder: (_) => [
        if (!r.scheduled)
          PopupMenuItem<String>(
            value: 'cleared',
            child: Text(
              cleared ? t.rowsMarkCleared : t.rowsMarkUncleared,
              style: onest(16, color: Mid.ink),
            ),
          ),
        PopupMenuItem<String>(
          value: 'move',
          child: Text(t.rowsMoveTo, style: onest(16, color: Mid.ink)),
        ),
        // Taken as a bill paid: it may not have been.
        if (!r.scheduled)
          for (final (i, tie) in billTies(_data.prefs, r).indexed)
            PopupMenuItem<String>(
              value: 'notthis$i',
              child: Text(switch (r.splitLines
                  .where((l) => l.accountId == tie.category)
                  .firstOrNull) {
                final line? => t.rowsNotThePayment(line.name),
                null => t.rowsNotThisBill,
              }, style: onest(16, color: Mid.ink)),
            ),
        // A category's bill: deleting it was always skipping it, so the
        // item says so (as on the computer).
        if (r.scheduled && r.planCategoryId != null && r.amount < 0)
          PopupMenuItem<String>(
            value: 'nobill',
            child: Text(t.rowsNoBillThisTime, style: onest(16, color: Mid.ink)),
          )
        else
          PopupMenuItem<String>(
            value: 'delete',
            child: Text(t.rowsDelete, style: onest(16, color: Mid.ink)),
          ),
      ],
    );
  }

  /// Does [act]; says why when the ledger refuses. [name] and [label] word
  /// the snack bar that offers Undo, [lock] the refusal of a locked row.
  Future<void> _act(
    RegisterRow r,
    PhoneRowAct act,
    String label, {
    required String Function(Object e) said,
    String Function(PhoneSnapshot after)? then,
  }) async {
    final t = context.t;
    final store = widget.store;
    final PhoneActed done;
    try {
      done = await store.actRow(act);
    } on DbException catch (e) {
      _say(said(e));
      return;
    } catch (e) {
      debugPrint('A row action on the phone failed: $e');
      _say(t.ledgerCouldntSave);
      return;
    }
    if (!mounted) return;
    setState(() => _open = null);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: phoneSnackTime,

          key: const ValueKey('row-acted'),
          backgroundColor: Mid.raised,
          content: Text(
            then == null ? label : then(done.snapshot),
            style: onest(15, color: Mid.ink),
          ),
          action: SnackBarAction(
            label: t.ledgerUndo,
            textColor: Mid.blue,
            onPressed: () {
              _unlight();
              unawaited(store.replay(done.undo));
            },
          ),
        ),
      );
  }

  /// No bill this time on a category's scheduled bill (#527).
  Future<void> _noBill(RegisterRow r) {
    final t = context.t;
    final planned = r.planCategoryId!;
    return _act(
      r,
      PhoneNoBill(r.txnId, planned, r.date),
      t.ledgerNoBillLast(rowPayee(t, r), sayDate(t, r.date)),
      said: (_) => r.lockedIn != null
          ? t.ledgerCantDeleteTransfer(r.lockedIn!)
          : t.ledgerCantDeleteReconciled,
    );
  }

  /// Confirms a scheduled row. Null when it went in, else what to say.
  Future<String?> _confirm(
    RegisterRow r,
    PhoneRowEdit edit,
    bool keepOwed,
  ) async {
    final t = context.t;
    final store = widget.store;
    final PhoneActed done;
    try {
      done = await store.confirmRow((
        edit: edit,
        paySchedule: r.payScheduleId,
        planCategory: r.planCategoryId,
        keepOwed: keepOwed,
      ));
    } on LockedException catch (e) {
      return dbProblem(t, e);
    } on DbException catch (e) {
      return t.ledgerCouldntSaveBecause(dbProblem(t, e));
    } catch (e) {
      debugPrint('Confirming a row on the phone failed: $e');
      return t.ledgerCouldntSave;
    }
    if (!mounted) return null;
    setState(() => _open = null);
    _light({r.txnId});
    final name = (edit.payee ?? '').isEmpty ? rowPayee(t, r) : edit.payee!;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: phoneSnackTime,

          key: const ValueKey('row-confirmed'),
          backgroundColor: Mid.raised,
          content: Text(
            [
              t.ledgerConfirmed(name),
              if (keepOwed && (edit.amount ?? r.amount) < r.amount)
                t.ledgerStillOwed(
                  formatShort(
                    r.amount - (edit.amount ?? r.amount),
                    currency: r.currency,
                  ),
                  sayDate(t, r.date),
                ),
            ].join(' · '),
            style: onest(15, color: Mid.ink),
          ),
          action: SnackBarAction(
            label: t.ledgerUndo,
            textColor: Mid.blue,
            onPressed: () {
              _unlight();
              unawaited(store.replay(done.undo));
            },
          ),
        ),
      );
    return null;
  }

  void _say(String words) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: phoneSnackTime,

          key: const ValueKey('row-refused'),
          backgroundColor: Mid.raised,
          content: Text(words, style: onest(15, color: Mid.ink)),
        ),
      );
  }

  Future<void> _markCleared(RegisterRow r) {
    final t = context.t;
    final to = r.cleared == Cleared.uncleared
        ? Cleared.cleared
        : Cleared.uncleared;
    return _act(
      r,
      PhoneMarkCleared(r.entryId, to),
      to == Cleared.cleared
          ? t.ledgerMarkedCleared(rowPayee(t, r))
          : t.ledgerMarkedUncleared(rowPayee(t, r)),
      said: (_) => t.ledgerCantUnclearReconciled,
    );
  }

  Future<void> _delete(RegisterRow r) {
    final t = context.t;
    return _act(
      r,
      PhoneDeleteRow(r.txnId),
      t.ledgerDeleted(rowPayee(t, r)),
      said: (_) => r.lockedIn != null
          ? t.ledgerCantDeleteTransfer(r.lockedIn!)
          : t.ledgerCantDeleteReconciled,
    );
  }

  /// Move to: the accounts this row could be in, in its currency.
  Future<void> _move(RegisterRow r) async {
    final t = context.t;
    final to = await showModalBottomSheet<AccountInfo>(
      context: context,
      backgroundColor: Mid.raised,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final a in _data.accounts.values)
              if (a.id != r.accountId &&
                  !a.deleted &&
                  !a.archived &&
                  (a.type == AccountType.asset ||
                      a.type == AccountType.liability) &&
                  a.currency == r.currency)
                ListTile(
                  key: ValueKey('row-move-${a.id}'),
                  minTileHeight: 48,
                  title: Text(a.name, style: onest(16, color: Mid.ink)),
                  onTap: () => Navigator.pop(context, a),
                ),
          ],
        ),
      ),
    );
    if (to == null || !mounted) return;
    final payee = rowPayee(t, r);
    await _act(
      r,
      PhoneMoveRow(r.txnId, r.accountId, to.id),
      t.ledgerMovedTo(payee, to.name),
      said: (e) => e is LockedException || e is NotFoundException
          ? t.ledgerCantMove(dbProblem(t, e as DbException))
          : t.ledgerCouldntMove,
    );
  }

  /// Saves the edit into the phone's ledger. Null when it went in, else
  /// what to say: the ledger's own words when it refuses.
  Future<String?> _save(RegisterRow r, PhoneRowEdit edit) async {
    final t = context.t;
    final store = widget.store;
    final PhoneEdited done;
    try {
      done = await store.editRow(edit);
    } on LockedException catch (e) {
      return dbProblem(t, e);
    } on DbException catch (e) {
      return t.ledgerCouldntSaveBecause(dbProblem(t, e));
    } catch (e) {
      debugPrint('Saving a row on the phone failed: $e');
      return t.ledgerCouldntSave;
    }
    if (!mounted) return null;
    setState(() => _open = null);
    _light({r.txnId});
    final name = (edit.payee ?? '').isEmpty ? rowPayee(t, r) : edit.payee!;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: phoneSnackTime,

          key: const ValueKey('row-saved'),
          backgroundColor: Mid.raised,
          content: Text(
            [
              t.ledgerEdited(name),
              if (done.owed case final owed?) ...billsOwedWords(t, _data, owed),
            ].join(' · '),
            style: onest(15, color: Mid.ink),
          ),
          action: SnackBarAction(
            label: t.ledgerUndo,
            textColor: Mid.blue,
            onPressed: () {
              _unlight();
              unawaited(store.undoEdit(done));
            },
          ),
        ),
      );
    return null;
  }
}

/// A row opened in place: its fields, then Save and Cancel (#527). A split,
/// a transfer or an opening balance has its date and memo here; the rest is
/// the computer's for now.
class _RowEdit extends StatefulWidget {
  const _RowEdit({
    super.key,
    required this.row,
    required this.store,
    required this.categories,
    required this.onCancel,
    required this.onSave,
    this.onAskAgain,
    required this.onConfirm,
    required this.today,
    required this.more,
    this.onUnreconcile,
  });
  final RegisterRow row;
  final PhoneStore store;

  /// Undo this reconcile, on a row the account's newest reconcile locked.
  final VoidCallback? onUnreconcile;

  /// The ⋯ button.
  final Widget more;
  final List<AccountInfo> categories;
  final VoidCallback onCancel;

  /// Saves; returns what to say when it didn't go in.
  final Future<String?> Function(PhoneRowEdit edit) onSave;

  /// Asks again whether the row is the paycheck or extra money; null when
  /// there is nothing to ask again.
  final VoidCallback? onAskAgain;

  /// Confirms a scheduled row; returns what to say when it didn't go in.
  final Future<String?> Function(PhoneRowEdit edit, bool keepOwed) onConfirm;
  final DateTime today;

  @override
  State<_RowEdit> createState() => _RowEditState();
}

class _RowEditState extends State<_RowEdit> {
  late final TextEditingController _payee;
  late final TextEditingController _amount;
  late final TextEditingController _memo;
  late DateTime _date;

  /// The time of day (#909): the row's own, or one picked here. Another day
  /// has none until one is.
  late String? _time = _r.time;
  var _timePicked = false;
  late int? _category;
  late bool _moneyIn;
  String? _said;
  var _saving = false;

  /// The category the row is in, picked again.
  var _again = false;

  /// The box under the row: remember the category for the payee (#403).
  var _remember = false;

  /// Confirming money in that came short: the rest is still owed, or it was
  /// paid in full. Null until chosen.
  bool? _keepOwedChoice;

  /// A split's lines as the split page has them, or as changed there; null
  /// for a row of one category.
  List<_Line>? _lines;
  var _linesChanged = false;

  RegisterRow get _r => widget.row;
  bool get _simple => _r.kind == RowKind.simple;

  /// A reconciled row's date and amount stay as they are.
  bool get _locked => _r.locked;

  @override
  void initState() {
    super.initState();
    _payee = TextEditingController(text: _r.txnPayee ?? _r.payName ?? _r.payee);
    _amount = TextEditingController(text: fieldTextOf(_r.amount, _r.currency));
    _memo = TextEditingController(text: _r.memo);
    // The line about money that came short follows what is typed.
    _amount.addListener(() {
      if (mounted && _r.scheduled) setState(() {});
    });
    _payee.addListener(() {
      if (mounted) setState(() {});
    });
    // A scheduled row opens to be confirmed: it happened, so dated today.
    final day = _r.scheduled ? widget.today : _r.date;
    _date = DateTime(day.year, day.month, day.day);
    _category = _r.categoryId;
    _moneyIn = _r.amount > 0;
    if (_r.kind == RowKind.split) {
      final data = widget.store.snapshot.data!;
      _lines = [
        for (final l in _r.splitLines)
          (
            categoryId: data.accounts[l.accountId]?.type == AccountType.income
                ? phoneIncomeId
                : '${l.accountId}',
            typed: typedOfMinor(l.amount, _r.currency),
            back: (l.amount > 0) != (_r.amount > 0),
          ),
      ];
    }
  }

  /// The split page, on this row's lines. Its total is the row's.
  Future<void> _openLines() async {
    final t = context.t;
    final result = await Navigator.of(context).push(
      MaterialPageRoute<List<_Line>>(
        fullscreenDialog: true,
        builder: (_) => _SplitPage(
          store: widget.store,
          currency: _r.currency,
          moneyIn: _r.amount > 0,
          payee: _r.txnPayee,
          total: _r.amount.abs(),
          start: _lines!,
          income: _r.amount > 0
              ? PhoneCategory(
                  id: phoneIncomeId,
                  name: t.ledgerIncome,
                  leftMinor: 0,
                  currency: _r.currency,
                )
              : null,
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _lines = result;
      _linesChanged = true;
      _said = null;
    });
  }

  /// The lines as the ledger takes them, or what to say when they aren't
  /// ready: the sum, a category gone.
  ({List<SplitPart>? parts, String? said}) _linePartsOf() {
    final t = context.t;
    final data = widget.store.snapshot.data!;
    final lines = _lines!;
    final currency = _r.currency;
    final shares = [for (final l in lines) _share(l, currency)];
    final sum = shares.fold(0, (s, v) => s + v);
    final total = _r.amount.abs();
    String money(int v) => formatMoney(v.abs(), currency: currency);
    if (sum < total) {
      return (parts: null, said: t.rowsErrorSplitLeft(money(total - sum)));
    }
    if (sum > total) {
      return (parts: null, said: t.rowsErrorSplitTooMuch(money(sum - total)));
    }
    final income = data.accounts.values
        .where((a) => a.type == AccountType.income)
        .firstOrNull
        ?.id;
    final parts = <SplitPart>[];
    for (final (i, l) in lines.indexed) {
      final id = l.categoryId == phoneIncomeId
          ? income
          : int.tryParse(l.categoryId);
      if (id == null) return (parts: null, said: t.phoneChooseCategory);
      parts.add((
        categoryId: id,
        amount: _r.amount > 0 ? shares[i] : -shares[i],
      ));
    }
    return (parts: parts, said: null);
  }

  /// Confirming money in below plan: how much is missing. Null otherwise:
  /// never for a bill (one that came in lower owes nothing more), a paycheck
  /// that varies, or a transfer.
  int? get _shortBy {
    final typed = _typed;
    if (!_r.scheduled ||
        !_simple ||
        !_moneyIn ||
        _r.amount <= 0 ||
        _r.estimate != null ||
        typed == null ||
        typed == 0) {
      return null;
    }
    return typed < _r.amount ? _r.amount - typed : null;
  }

  /// Still owed when more than a tenth is missing (half a salary); paid in
  /// full for small differences, which would leave remainders nobody is
  /// owed (as on the computer).
  bool _keepOwedFor(int short) => _keepOwedChoice ?? short * 10 > _r.amount;

  /// Whether the row offers to remember its category for its payee: a
  /// payee and a category that isn't already remembered for it.
  bool get _canRemember {
    final category = _category;
    final payee = _payee.text.trim();
    if (!_simple || payee.isEmpty || category == null) return false;
    final info = widget.categories.where((c) => c.id == category).firstOrNull;
    if (info == null || isUncategorized(info)) return false;
    final covering = PayeeRuleInfo.pick(
      widget.store.snapshot.data!.payeeRules,
      _r.accountId,
      payee,
      null,
    );
    return !(covering != null &&
        covering.categoryId == category &&
        covering.payId == null);
  }

  @override
  void dispose() {
    _payee.dispose();
    _amount.dispose();
    _memo.dispose();
    super.dispose();
  }

  int? get _typed => parseAmount(_amount.text, _r.currency)?.abs();

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      calendarDelegate: const StyledCalendar(),
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      if (!_timePicked) {
        _time = dateOnly(picked) == dateOnly(_r.date) ? _r.time : null;
      }
    });
  }

  Future<void> _pickTime() async {
    final picked = await pickTimeOfDay(context, _time ?? '12:00');
    if (picked == null || !mounted) return;
    setState(() {
      _time = picked;
      _timePicked = true;
    });
  }

  Future<void> _save() async {
    final t = context.t;
    final typed = _typed;
    if (_simple && (typed == null || typed == 0)) {
      setState(() => _said = t.rowsColumnAmount);
      return;
    }
    List<SplitPart>? splits;
    if (_lines != null && _linesChanged) {
      final made = _linePartsOf();
      if (made.said != null) {
        setState(() => _said = made.said);
        return;
      }
      splits = made.parts;
    }
    setState(() {
      _saving = true;
      _said = null;
    });
    final amount = !_simple ? null : (_moneyIn ? typed! : -typed!);
    final short = _shortBy;
    final edit = (
      txn: _r.txnId,
      account: _r.accountId,
      date: _date,
      payee: _simple ? _payee.text.trim() : _r.txnPayee,
      memo: _memo.text,
      time: _time,
      counter: _simple && _category != _r.categoryId ? _category : null,
      amount: amount != null && amount != _r.amount ? amount : null,
      splits: splits,
      remember: _remember && _canRemember ? _category : null,
    );
    // Income picked again: asked again, once anything else typed is in.
    final ask = _again && !_r.scheduled ? widget.onAskAgain : null;
    if (ask != null &&
        edit.date == _r.date &&
        edit.payee == (_r.txnPayee ?? _r.payName ?? _r.payee) &&
        edit.memo == _r.memo &&
        edit.amount == null &&
        edit.remember == null) {
      return ask();
    }
    final said = await (_r.scheduled
        ? widget.onConfirm(edit, short != null && _keepOwedFor(short))
        : widget.onSave(edit));
    if (said == null) ask?.call();
    if (mounted && said != null) {
      setState(() {
        _saving = false;
        _said = said;
      });
    }
  }

  /// The category money moved to another budget is spent under here, or
  /// the one money exchanged into another currency is spent from, null
  /// for none (#497).
  Future<void> _spendAs(AccountInfo? c) async {
    final t = context.t;
    final PhoneActed done;
    try {
      done = await widget.store.actRow(
        PhoneSetPrefs({spentAsKey(_r.txnId): c == null ? null : '${c.id}'}),
      );
    } catch (e) {
      debugPrint('Filing money between budgets on the phone failed: $e');
      if (mounted) setState(() => _said = t.ledgerCouldntChangeCategory);
      return;
    }
    if (!mounted) return;
    _saidWithUndo(
      context,
      widget.store,
      done,
      c == null ? t.ledgerExchangedNoCategory : t.ledgerFiledUnder(c.name),
      'spent-as',
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    InputDecoration box(String label) => InputDecoration(
      labelText: label,
      labelStyle: onest(14, color: Mid.ink2),
      enabledBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: Mid.rule),
      ),
    );
    final category = widget.categories
        .where((c) => c.id == _category)
        .firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(height: 1, color: Mid.rule),
          // Money leaving this budget for another's account is spent here,
          // under the category picked (#675 piece 4, on the phone #691):
          // picked here, saved at once, with Undo, as the computer's chip.
          // Money exchanged into another currency, on the side it leaves,
          // can be spent from a category the same way, or none (#497).
          if ((_r.betweenBudgets || _r.exchangeOut) && _r.amount < 0)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              // By id: 0 is "Not from a category".
              child: PopupMenuButton<int>(
                key: const ValueKey('row-spent-as'),
                color: Mid.raised,
                onSelected: (id) => unawaited(
                  _spendAs(
                    widget.categories.where((c) => c.id == id).firstOrNull,
                  ),
                ),
                itemBuilder: (_) => [
                  if (_r.exchangeOut && _r.spentAs != null)
                    PopupMenuItem<int>(
                      value: 0,
                      child: Text(
                        t.rowsExchangeNoCategory,
                        style: onest(16, color: Mid.ink),
                      ),
                    ),
                  for (final c in widget.categories)
                    if (c.type == AccountType.expense &&
                        !isUncategorized(c) &&
                        (!_r.exchangeOut || c.currency == _r.currency))
                      PopupMenuItem<int>(
                        value: c.id,
                        child: Text(c.name, style: onest(16, color: Mid.ink)),
                      ),
                ],
                child: InputDecorator(
                  decoration: box(t.rowsColumnCategory),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.categories
                                  .where((c) => c.id == _r.spentAs)
                                  .firstOrNull
                                  ?.name ??
                              (_r.exchangeOut
                                  ? t.startTransfer
                                  : t.rowsBetweenBudgetsNotCategorized),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: onest(
                            16,
                            color: _r.spentAs == null && !_r.exchangeOut
                                ? Mid.coral
                                : Mid.ink,
                          ),
                        ),
                      ),
                      Icon(Icons.arrow_drop_down_rounded, color: Mid.ink2),
                    ],
                  ),
                ),
              ),
            ),
          if (_simple) ...[
            TextField(
              key: const ValueKey('row-payee'),
              controller: _payee,
              style: onest(16, color: Mid.ink),
              decoration: box(t.rowsHintPayee),
            ),
            TextField(
              key: const ValueKey('row-amount'),
              controller: _amount,
              enabled: !_locked,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [GroupedAmount(_r.currency)],
              style: onest(16, color: Mid.ink),
              decoration: box(t.rowsColumnAmount),
            ),
            if (!_locked)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: MoneyWaySwitch(
                  moneyIn: _moneyIn,
                  height: 36,
                  fontSize: 15,
                  onChanged: (v) => setState(() => _moneyIn = v),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: PopupMenuButton<int>(
                key: const ValueKey('row-category'),
                color: Mid.raised,
                onSelected: (id) => setState(() {
                  _category = id;
                  _again = id == _r.categoryId;
                }),
                itemBuilder: (_) => [
                  for (final c in widget.categories)
                    PopupMenuItem<int>(
                      value: c.id,
                      child: Text(c.name, style: onest(16, color: Mid.ink)),
                    ),
                ],
                child: InputDecorator(
                  decoration: box(t.rowsColumnCategory),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          category?.name ?? _r.categoryLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: onest(16, color: Mid.ink),
                        ),
                      ),
                      Icon(Icons.arrow_drop_down_rounded, color: Mid.ink2),
                    ],
                  ),
                ),
              ),
            ),
            if (_shortBy case final short?)
              _ChoiceLine(
                key: const ValueKey('owed-line'),
                lead: t.rowsLessThanPlanned(
                  formatShort(short, currency: _r.currency),
                ),
                choices: [
                  (
                    key: 'owed-keep',
                    label: t.rowsStillOwedDue(sayDate(t, _r.date)),
                    on: _keepOwedFor(short),
                    value: true,
                  ),
                  (
                    key: 'owed-paid',
                    label: t.rowsPaidInFull,
                    on: !_keepOwedFor(short),
                    value: false,
                  ),
                ],
                onPick: (v) => setState(() => _keepOwedChoice = v),
              ),
            if (_canRemember)
              _RememberTick(
                on: _remember,
                onTap: () => setState(() => _remember = !_remember),
              ),
          ],
          if (_lines != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: InkWell(
                key: const ValueKey('row-lines'),
                onTap: _openLines,
                child: InputDecorator(
                  decoration: box(t.rowsColumnCategory),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.rowsSplitSummary(_lines!.length),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: onest(16, color: Mid.ink),
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: Mid.ink2),
                    ],
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: InkWell(
                    key: const ValueKey('row-date'),
                    onTap: _locked ? null : _pickDate,
                    child: InputDecorator(
                      decoration: box(t.rowsColumnDate),
                      child: Text(
                        fullDate(_date),
                        style: onest(16, color: _locked ? Mid.ink3 : Mid.ink),
                      ),
                    ),
                  ),
                ),
                // An opening balance is no purchase: it has none.
                if (_r.kind != RowKind.opening) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: InkWell(
                      key: const ValueKey('row-time'),
                      onTap: _pickTime,
                      child: InputDecorator(
                        decoration: box(t.rowsHintTime),
                        isEmpty: _time == null,
                        child: Text(
                          _time ?? '',
                          style: onest(16, color: Mid.ink),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          TextField(
            key: const ValueKey('row-memo'),
            controller: _memo,
            style: onest(16, color: Mid.ink),
            decoration: box(t.rowsHintMemo),
          ),
          if (_locked)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                switch (_r.reconciledOn) {
                  final on? when _r.cleared == Cleared.reconciled =>
                    t.rowsReconciledOnLocked(sayDate(t, on)),
                  _ => t.rowsReconciledLocked,
                },
                key: const ValueKey('row-locked'),
                style: onest(13, color: Mid.ink2),
              ),
            ),
          if (_locked && widget.onUnreconcile != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: OutlinedButton(
                  key: const ValueKey('row-unreconcile'),
                  onPressed: widget.onUnreconcile,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    foregroundColor: Mid.ink,
                    side: BorderSide(color: Mid.ink2),
                    textStyle: onest(14, weight: 600),
                  ),
                  child: Text(t.rowsUndoThisReconcile),
                ),
              ),
            ),
          if (_said != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                _said!,
                key: const ValueKey('row-said'),
                style: onest(14, color: Mid.coral),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  key: const ValueKey('row-save'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Mid.fill,
                    foregroundColor: Mid.onFill,
                    minimumSize: const Size.fromHeight(44),
                  ),
                  onPressed: _saving ? null : _save,
                  child: Text(
                    _r.scheduled ? t.rowsConfirm : t.rowsSave,
                    style: onest(15, weight: 600),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                key: const ValueKey('row-cancel'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(88, 44),
                  foregroundColor: Mid.ink2,
                ),
                onPressed: widget.onCancel,
                child: Text(t.rowsCancel, style: onest(15)),
              ),
              widget.more,
            ],
          ),
        ],
      ),
    );
  }
}

/// A line of words and a choice of two or three, under a row's fields: what
/// to do about money that came in short (#527).
class _ChoiceLine extends StatelessWidget {
  const _ChoiceLine({
    super.key,
    required this.lead,
    required this.choices,
    required this.onPick,
  });
  final String lead;
  final List<({String key, String label, bool on, bool value})> choices;
  final ValueChanged<bool> onPick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(lead, style: onest(14, color: Mid.ink2)),
        for (final c in choices)
          InkWell(
            key: ValueKey(c.key),
            onTap: () => onPick(c.value),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  Icon(
                    c.on
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: c.on ? Mid.blue : Mid.ink3,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(c.label, style: onest(15, color: Mid.ink)),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

/// The box under the category: remember it for the payee (#403). Off until
/// ticked.
class _RememberTick extends StatelessWidget {
  const _RememberTick({required this.on, required this.onTap});
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    key: const ValueKey('remember-line'),
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            Icon(
              on
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              color: on ? Mid.blue : Mid.ink3,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                context.t.rowsRemember,
                style: onest(15, color: Mid.ink),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
