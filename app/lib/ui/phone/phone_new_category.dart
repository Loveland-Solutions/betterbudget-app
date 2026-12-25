part of 'phone_app.dart';

// The phone's New category (owner, 2026-10-22, #237: "+ New category" on the
// phone opens the computer's window too, phone-sized). One page with every
// question the computer's window asks, in its order and words (ADR 0004 "New
// category: one window with everything"; laid out as one page, the owner's
// pick of three), opening on the same four type cards, two to a row
// (owner, 2026-11-13, #429). [PlanAnswers] makes the plan as the computer's
// form does; the category waits with the phone's entries and comes in with
// its plan and its type.

/// Opens New category. [forEntry]: from an entry's Category list, in the
/// entry's [currency] with no other offered, and no Add another; the
/// category made, or the one already called that, comes back for the entry.
/// [editing]: a category made here and still waiting, opened filled in to
/// be changed, with Save in place of Add (#243). [type]: the card it opens
/// on, as Savings' Add a goal opens it on Goal (#533). [paying]: a credit
/// card or loan whose payments come out of what's made (#475), with no Add
/// another.
Future<PhoneCategory?> _openNewCategory(
  BuildContext context, {
  required PhoneStore store,
  required Currency currency,
  String name = '',
  bool forEntry = false,
  PhoneCategory? editing,
  CategoryType? type,
  bool outOfMonth = false,
  AccountInfo? paying,
}) {
  final now = store.now();
  final today = DateTime(now.year, now.month, now.day);
  return Navigator.of(context)
      .push(
        MaterialPageRoute<Object>(
          fullscreenDialog: true,
          builder: (_) => _NewCategoryPage(
            store: store,
            today: today,
            currency: currency,
            name: editing?.name ?? name,
            forEntry: forEntry,
            editing: editing,
            startType: type,
            outOfMonth: outOfMonth,
            paying: paying,
          ),
        ),
      )
      .then((made) => made is PhoneCategory ? made : null);
}

/// Opens Edit on [category] of the ledger (#528): the same page, filled in
/// from its plan and type, saved into the ledger as one change. Comes back
/// with the change, for the snack bar's Undo, or null when nothing was
/// saved.
Future<_EditDone?> _openEditCategory(
  BuildContext context, {
  required PhoneStore store,
  required PhoneCategory category,
}) {
  final now = store.now();
  final today = DateTime(now.year, now.month, now.day);
  final data = store.snapshot.data;
  final id = int.tryParse(category.id);
  // Its plan and type are the ledger's own, which the row doesn't carry.
  final editing = data == null || id == null
      ? category
      : PhoneCategory(
          id: category.id,
          name: category.name,
          leftMinor: category.leftMinor,
          currency: category.currency,
          paidFromId:
              (data.paidFrom[id] ?? int.tryParse(category.paidFromId ?? ''))
                  ?.toString(),
          plan: data.plans[id],
          type: typeOf(data, id),
          importance: importanceOf(data, id),
          group: data.accounts[id]?.budgetGroup,
          note: data.accounts[id]?.note,
        );
  final account = id == null ? null : data?.accounts[id];
  final usage = id == null ? null : data?.categoryUsage[id];
  return Navigator.of(context)
      .push(
        MaterialPageRoute<Object>(
          fullscreenDialog: true,
          builder: (_) => _NewCategoryPage(
            store: store,
            today: today,
            currency: editing.currency,
            name: editing.name,
            forEntry: false,
            editing: editing,
            bills: id == null || data == null
                ? const []
                : billSwitches(data, id, today),
            loan:
                id != null &&
                data != null &&
                Budget.loanOfCategory(data, id) != null,
            // Groups are inside As needed, and the Safety net has none
            // (#469); it is neither archived nor deleted.
            groupable:
                account != null &&
                !isSafetyNet(account) &&
                isAsNeeded(typeOf(data!, account.id)),
            guarded: account == null || isSafetyNet(account),
            groups: [
              if (data != null)
                for (final g in {
                  for (final a in data.categories)
                    if (a.budgetGroup != null) a.budgetGroup!,
                })
                  g,
            ]..sort(compareNames),
            rows: (usage?.rows ?? 0) + (usage?.scheduled ?? 0),
            scheduled: usage?.scheduled ?? 0,
            targets: [
              if (data != null)
                for (final a in data.categories)
                  if (a.id != id && !a.archived) a,
            ],
          ),
        ),
      )
      .then((done) => done is _EditDone ? done : null);
}

/// What Edit did, for Budget's snack bar: [said] when it was an archive or
/// a delete, else the plain "edited".
class _EditDone {
  const _EditDone(this.change, [this.said]);
  final PhoneActed change;
  final String? said;
}

class _NewCategoryPage extends StatefulWidget {
  const _NewCategoryPage({
    required this.store,
    required this.today,
    required this.currency,
    required this.name,
    required this.forEntry,
    this.editing,
    this.startType,
    this.outOfMonth = false,
    this.paying,
    this.bills = const [],
    this.loan = false,
    this.groupable = false,
    this.guarded = true,
    this.groups = const [],
    this.rows = 0,
    this.scheduled = 0,
    this.targets = const [],
  });

  /// The card a new one opens on; null opens on none lit, as Budget's does.
  final CategoryType? startType;

  /// A goal made from Savings: left out of a month of expenses.
  final bool outOfMonth;

  /// The credit card or loan the walkthrough's bill pays (#475).
  final AccountInfo? paying;

  /// Edit of a ledger category: a Group when it is As needed, the groups
  /// there are, how many rows are filed under it (and how many of those are
  /// scheduled) and where they can move. [guarded]: the Safety net, which
  /// is neither archived nor deleted.
  final bool groupable;
  final bool guarded;
  final List<String> groups;
  final int rows;
  final int scheduled;
  final List<AccountInfo> targets;

  /// The period's bills a switch each (#365), for a category of the
  /// ledger; [loan] words them as payments.
  final List<({DateTime date, bool skipped})> bills;
  final bool loan;
  final PhoneStore store;
  final DateTime today;
  final Currency currency;
  final String name;
  final bool forEntry;
  final PhoneCategory? editing;

  @override
  State<_NewCategoryPage> createState() => _NewCategoryPageState();
}

/// Stands for the category in the ledger it is worked out in until the
/// computer makes it.
const _pageCategoryId = -1;

class _NewCategoryPageState extends State<_NewCategoryPage> {
  /// The name's words; its emoji is [_emoji], in the Category Icon row
  /// (#486).
  late final _name = TextEditingController(text: splitEmoji(widget.name).rest);
  late String? _emoji = splitEmoji(widget.name).emoji;

  /// The name as it's saved: the emoji, then the words.
  String get _fullName => withEmoji(_emoji, _name.text.trim());

  /// An emoji typed at the start of the name, from the phone's keyboard,
  /// goes into the square: it's the one picked, never a second.
  void _takeTypedEmoji() {
    final s = splitEmoji(_name.text);
    final e = s.emoji;
    if (e == null) return;
    _name.value = TextEditingValue(
      text: s.rest,
      selection: TextSelection.collapsed(offset: s.rest.length),
    );
    setState(() => _emoji = e);
  }

  /// Its group heading and its note (#100), saved with the rest by Save.
  late String? _group = widget.editing?.group;
  late final _note = TextEditingController(text: widget.editing?.note ?? '');
  late final List<String> _groupNames = [...widget.groups];

  /// How important it is (#901): a waiting one's as made, a ledger one's
  /// as the ledger has it.
  late Importance _importance =
      widget.editing?.importance ?? Importance.mustHave;

  /// The switches turned in Edit, by date: only their flips (#365).
  final _flips = <DateTime>{};

  bool _expected(({DateTime date, bool skipped}) b) =>
      b.skipped == _flips.contains(b.date);

  late PlanAnswers _p = widget.editing == null
      ? _fresh(widget.currency)
      : (_fresh(widget.editing!.currency)..show(widget.editing!.plan));

  /// The account it's paid from (#180), as picked or as it was saved;
  /// null until then, unless its currency has only the one.
  late int? _picked = int.tryParse(widget.editing?.paidFromId ?? '');

  int? get _paidFromId {
    final open = _accounts.map((a) => a.id);
    if (_picked case final a? when open.contains(a)) return a;
    return open.length == 1 ? open.single : null;
  }

  /// Save needs one, when its currency has an account to be paid from.
  bool get _wantsPaidFrom => _paidFromId == null && _accounts.isNotEmpty;

  /// The computer took in the category being changed while the page was
  /// open: there's nothing left here to change.
  bool get _takenMeanwhile =>
      widget.editing != null &&
      widget.editing!.madeHere &&
      !widget.store.made.any((c) => c.id == widget.editing!.id);

  /// A category of the ledger, opened by Budget's Edit (#528): saved into
  /// the ledger itself, in its own currency.
  bool get _inLedger => widget.editing != null && !widget.editing!.madeHere;

  /// The ledger's categories and the ones made here, but for the one
  /// being changed: its own name isn't taken.
  List<PhoneCategory> get _others => [
    for (final c in widget.store.categories)
      if (c.id != widget.editing?.id) c,
  ];

  /// What Add another has made so far: the only sign of it, since the
  /// page stays open.
  final _added = <String>[];

  /// Add was tried with something missing: say which.
  bool _tried = false;

  /// Add or Save was pressed and the phone couldn't write the category down
  /// (#298).
  PhoneNotKeptException? _notKept;

  /// Each Add another starts the name's field afresh, keyboard up.
  int _round = 0;

  /// The Goal card was picked over Bill: both are an amount by a date.
  late bool _goal = widget.editing?.type == CategoryType.goal;

  bool get _isGoal => _p.hasDate && _goal;

  /// The type the answers make, as on the computer: its card is lit.
  CategoryType get _type => _p.hasDate
      ? (_isGoal ? CategoryType.goal : CategoryType.bill)
      : _p.spentEach
      ? CategoryType.dayToDay
      : CategoryType.fund;

  /// How often as the page last set it for a type: while it's still that,
  /// How often wasn't picked, and another type can set its own.
  static const Object _repeatAtStart = (
    PlanRepeat.once,
    false,
    '1',
    PlanUnit.months,
  );
  Object? _repeatSet = _repeatAtStart;
  Object get _repeatNow => (_p.repeat, _p.custom, _p.everyN.text, _p.unit);

  /// A day-to-day category that had a cap when the page opened keeps the
  /// row while it's typed in.
  late bool _capWas = _p.upTo.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _name.addListener(_takeTypedEmoji);
    // A Fund with no amount yet has no plan to say it's built up.
    if (widget.editing case final c?
        when c.plan == null && c.type == CategoryType.fund) {
      _p.spentEach = false;
    }
    if (widget.startType case final type?) _setType(type);
  }

  /// A type card picked: the answers it stands for. An amount, a date and
  /// Paid from stay for another card.
  void _pickType(CategoryType type) => setState(() => _setType(type));

  void _setType(CategoryType type) {
    final dated = type == CategoryType.bill || type == CategoryType.goal;
    // As needed keeps its own answer to Rollover?.
    _p.hasDate = dated;
    if (dated) _goal = type == CategoryType.goal;
    // A new one's How often starts where its type usually is: a bill
    // every month, a goal once. Until How often is picked.
    if (widget.editing == null && _repeatNow == _repeatSet) {
      if (type == CategoryType.bill) _p.preset(1, PlanUnit.months);
      if (type == CategoryType.goal) {
        _p.repeat = PlanRepeat.once;
        _p.custom = false;
      }
      _repeatSet = _repeatNow;
    }
    _tried = false;
  }

  PlanAnswers _fresh(Currency currency) =>
      PlanAnswers(today: widget.today, currency: currency)
        ..askStart = true
        ..show(null);

  /// The ledger the computer last stored, or for made-up figures one
  /// with just the phone's accounts.
  late final LedgerData _data =
      widget.store.snapshot.data ??
      LedgerData(
        accounts: [
          for (final (i, a) in widget.store.snapshot.accounts.indexed)
            AccountInfo(
              id: int.tryParse(a.id) ?? -2 - i,
              name: a.name,
              type: a.owes ? AccountType.liability : AccountType.asset,
              group: a.owes ? LedgerGroups.credit : LedgerGroups.bank,
              currency: a.currency,
            ),
        ],
        txns: const [],
      );

  Currency get _currency => _p.currency;

  /// The currencies there are accounts in: the choice shows with two.
  List<Currency> get _currencies => [
    for (final c in Currency.values)
      if (widget.store.snapshot.accounts.any((a) => a.currency == c)) c,
  ];

  List<AccountInfo> get _accounts =>
      categoryAccounts(_data, _currency).toList();

  /// The account a dated plan's bill is scheduled in: the one it's paid
  /// from.
  int? get _paidFrom => _p.hasDate ? _paidFromId : null;

  CategoryPlan? get _draft => _p.draft(
    categoryId: _pageCategoryId,
    paidFrom: _paidFrom,
    old: widget.editing?.plan,
    // A goal counts from where it began (#101).
    keepOnceStart: _isGoal,
  );

  /// Each typed field's focus, by its key: a tap on its row puts the
  /// cursor there.
  final _focuses = <String, FocusNode>{};
  FocusNode _focus(String key) =>
      _focuses.putIfAbsent(key, () => FocusNode(debugLabel: key));

  /// The square in the Category Icon row (#486): its emoji, or a + to pick one;
  /// a tap opens the list from the bottom.
  Widget _emojiSquare() {
    final t = context.t;
    final e = _emoji;
    return Semantics(
      button: true,
      label: e == null ? t.emojiChoose : t.emojiChange,
      child: Material(
        color: e == null ? Mid.blueWash : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: e == null ? BorderSide(color: Mid.blueEdge) : BorderSide.none,
        ),
        child: InkWell(
          key: const ValueKey('new-category-emoji'),
          borderRadius: BorderRadius.circular(10),
          onTap: () async {
            final got = await showEmojiSheet(context, picked: _emoji);
            if (got != null && mounted) setState(() => _emoji = got.emoji);
          },
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: e == null
                  ? Icon(Icons.add, size: 24, color: Mid.blue)
                  : Text(e, style: const TextStyle(fontSize: 26, height: 1.1)),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _name.removeListener(_takeTypedEmoji);
    _name.dispose();
    _note.dispose();
    _p.dispose();
    for (final f in _focuses.values) {
      f.dispose();
    }
    super.dispose();
  }

  /// What's said under the name as it's typed: it's taken, and what Add
  /// does then. [blocks]: Add can't go ahead with it.
  ({String text, bool blocks})? _nameNote(Words t, String name) {
    if (name.isEmpty || _takenMeanwhile) return null;
    for (final a in widget.store.snapshot.accounts) {
      if (sameName(a.name, name)) {
        return (text: t.planNameIsAccount(a.name), blocks: true);
      }
    }
    // Income is the app's own category, whichever language names it.
    if (isIncomeName(name)) {
      return (text: t.ledgerAlreadyCategory(t.ledgerIncome), blocks: true);
    }
    final already = categoryNamed(_others, name);
    if (already == null) return null;
    // An entry takes the one there is; Budget has it already.
    return widget.forEntry
        ? (text: t.planNameIsCategoryInRow(already.name), blocks: false)
        : (text: t.ledgerAlreadyCategory(already.name), blocks: true);
  }

  void _add({bool another = false}) {
    if (_notKept != null) setState(() => _notKept = null);
    final t = context.t;
    final name = _fullName;
    // Its own name is the ledger's now: Save says it was taken in.
    if (widget.editing case final c? when _takenMeanwhile) {
      _save(c, name);
      return;
    }
    final note = _nameNote(t, name);
    final already = categoryNamed(_others, name);
    // A name that's a category already goes in the entry as it is: the
    // plan's answers don't count for it.
    final fromList = widget.forEntry && already != null;
    if (_name.text.trim().isEmpty ||
        (note?.blocks ?? false) ||
        (!fromList && (_p.missing != null || _wantsPaidFrom))) {
      setState(() => _tried = true);
      return;
    }
    if (already != null) {
      Navigator.of(context).pop(already);
      return;
    }
    if (widget.editing case final c?) {
      if (_inLedger) {
        unawaited(_saveLedger(c));
      } else {
        _save(c, name);
      }
      return;
    }
    final PhoneCategory made;
    try {
      made = widget.store.categoryCalled(
        name,
        _currency,
        plan: _draft,
        paidFromId: _paidFromId?.toString(),
        type: _type,
        outOfMonth: widget.outOfMonth,
        paysLoan: widget.paying?.id,
        importance: _importance,
      );
    } on PhoneNotKeptException catch (e) {
      setState(() => _notKept = e);
      return;
    }
    if (!another) {
      Navigator.of(context).pop(made);
      return;
    }
    final keep = _currency;
    final old = _p;
    setState(() {
      _notKept = null;
      _added.add(made.name);
      _name.clear();
      _emoji = null;
      // Only the currency and Paid from stay: a bill's Yes kept from Rent
      // would make Food a bill unseen.
      _p = _fresh(keep);
      _goal = false;
      _importance = Importance.mustHave;
      _repeatSet = _repeatAtStart;
      _capWas = false;
      _tried = false;
      _round++;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  /// Save, for a category of the ledger: one change the computers see,
  /// handed back to Budget for its snack bar and Undo.
  Future<void> _saveLedger(PhoneCategory c) async {
    final picked = _paidFromId;
    final PhoneActed done;
    try {
      done = await widget.store.actRow(
        PhoneEditCategory(
          int.parse(c.id),
          name: _fullName,
          plan: _draft,
          type: _type,
          paidFrom: picked != null && '$picked' != c.paidFromId ? picked : null,
          group: widget.groupable ? _group : c.group,
          note: _note.text,
          importance: _importance == c.importance ? null : _importance,
          skip: [
            for (final b in widget.bills)
              if (!b.skipped && _flips.contains(b.date)) b.date,
          ],
          back: [
            for (final b in widget.bills)
              if (b.skipped && _flips.contains(b.date)) b.date,
          ],
        ),
      );
    } catch (e) {
      debugPrint('Editing a category on the phone failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            persist: false,
            duration: phoneSnackTime,

            key: const ValueKey('edit-category-refused'),
            backgroundColor: Mid.raised,
            content: Text(
              context.t.ledgerCouldntSave,
              style: onest(15, color: Mid.ink),
            ),
          ),
        );
      return;
    }
    if (mounted) Navigator.of(context).pop(_EditDone(done));
  }

  /// Save, for a category still waiting: in place, or, when the computer
  /// took it in while the page was open, said so.
  Future<void> _save(PhoneCategory c, String name) async {
    final bool kept;
    try {
      kept = widget.store.changeCategory(
        c.id,
        name,
        _currency,
        plan: _draft,
        paidFromId: _paidFromId?.toString(),
        type: _type,
        importance: _importance,
      );
    } on PhoneNotKeptException catch (e) {
      setState(() => _notKept = e);
      return;
    }
    if (!kept) {
      final t = context.t;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: Mid.panel,
          content: Text(
            t.phoneCategoryTakenMeanwhile(c.name),
            style: onest(17, height: 1.35),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                t.startClose,
                style: onest(15, weight: 600, color: Mid.blue),
              ),
            ),
          ],
        ),
      );
      if (!mounted) return;
    }
    Navigator.of(context).pop();
  }

  // ---------- group, note, archive, delete ----------

  Future<void> _pickGroup(Words t) async {
    final picked = await _pick<String>(
      t.planGroup,
      [
        ('', t.planNoGroup),
        ('\n', t.planNewGroup),
        for (final g in _groupNames) (g, g),
      ],
      chosen: _group ?? '',
      keyPrefix: 'group',
    );
    if (picked == null || !mounted) return;
    if (picked == '\n') {
      final name = await showDialog<String>(
        context: context,
        builder: (_) => const _NewGroupAsk(),
      );
      if (name == null || name.isEmpty || !mounted) return;
      // A group there already is taken as spelled, as on the computer.
      final same = _groupNames
          .where((g) => g.toLowerCase() == name.toLowerCase())
          .firstOrNull;
      setState(() {
        if (same == null) _groupNames.add(name);
        _group = same ?? name;
      });
      return;
    }
    setState(() => _group = picked.isEmpty ? null : picked);
  }

  Widget _actionRow(String key, String label, Color color, VoidCallback tap) =>
      InkWell(
        key: ValueKey(key),
        onTap: tap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(label, style: onest(16, weight: 500, color: color)),
            ),
          ),
        ),
      );

  /// A row with a line of text to type in, its label before it.
  Widget _textRow(String key, String label, TextEditingController c) =>
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(label, style: onest(15, color: Mid.ink2)),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  key: ValueKey(key),
                  controller: c,
                  onChanged: (_) => setState(() {}),
                  textAlign: TextAlign.end,
                  textCapitalization: TextCapitalization.sentences,
                  style: onest(16, weight: 500),
                  cursorColor: Mid.blue,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  /// Changes typed or switched on this page that Save would keep, which
  /// Archive and Delete leave behind (said, not stopped).
  bool get _unsaved {
    final c = widget.editing;
    if (c == null || !_inLedger) return false;
    String? text(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
    final id = int.tryParse(c.id);
    return _fullName != c.name ||
        text(_note.text) != text(c.note) ||
        (widget.groupable && text(_group) != text(c.group)) ||
        _flips.isNotEmpty ||
        _importance != c.importance ||
        (id != null && _draft?.forCategory(id) != c.plan);
  }

  /// Archive: no question, its rows keep it, and Undo is in the snack bar.
  Future<void> _archive(PhoneCategory c) async {
    final t = context.t;
    final id = int.parse(c.id);
    if (await _actOn(PhoneArchiveCategory(id, true)) case final done?
        when mounted) {
      Navigator.of(context)
          .pop(_EditDone(done, t.ledgerCategoryArchivedToast(c.name)));
    }
  }

  /// Delete: with rows filed under it, asks where they move, with Not
  /// categorized as the default (owner, 2026-09-18: a default, not a
  /// required choice); with none it just goes. Undo is in the snack bar.
  Future<void> _delete(PhoneCategory c) async {
    final t = context.t;
    final id = int.parse(c.id);
    // Counted now, not as the page was drawn: a row another computer filed
    // since is asked about, never refused.
    int? live;
    try {
      live = await widget.store.categoryRows(id);
    } catch (e) {
      debugPrint('Counting a category\'s rows on the phone failed: $e');
    }
    if (!mounted) return;
    final n = live ?? widget.rows;
    // Its Assigned goes back unless it moves with the rows: Income holds
    // none, and in another currency it would be read as that one's.
    String? backFor(AccountInfo? into) =>
        (into == null || into.isIncome || into.currency != c.currency) &&
            c.leftMinor != 0
        ? t.planMoneyBack(
            formatMoney(c.leftMinor, currency: c.currency),
            c.name,
          )
        : null;
    AccountInfo? into;
    // Asked while there are rows to move or money to go back, said before
    // anything is done; with neither it just goes.
    if (n > 0 || c.leftMinor != 0) {
      final asked = await showDialog<({AccountInfo? into})>(
        context: context,
        builder: (_) => _DeleteCategoryAsk(
          category: c,
          rows: n,
          scheduled: widget.scheduled > n ? n : widget.scheduled,
          targets: widget.targets,
          pick: _pick,
          backFor: backFor,
        ),
      );
      if (asked == null || !mounted) return;
      into = asked.into;
    }
    final done = await _actOn(PhoneDeleteCategory(id, into?.id));
    if (done == null || !mounted) return;
    final said = into == null
        ? t.ledgerDeleted(c.name)
        : t.ledgerDeletedRowsMovedTo(c.name, n, into.name);
    Navigator.of(context)
        .pop(_EditDone(done, [said, ?backFor(into)].join(' · ')));
  }

  /// An archive or delete through the ledger; null, with the refusal said,
  /// when it didn't go.
  Future<PhoneActed?> _actOn(PhoneRowAct act) async {
    try {
      return await widget.store.actRow(act);
    } catch (e) {
      debugPrint('Changing a category on the phone failed: $e');
      if (!mounted) return null;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            persist: false,
            duration: phoneSnackTime,

            key: const ValueKey('edit-category-refused'),
            backgroundColor: Mid.raised,
            content: Text(
              context.t.ledgerCouldntSave,
              style: onest(15, color: Mid.ink),
            ),
          ),
        );
      return null;
    }
  }

  // ---------- pickers ----------

  /// A list to pick one of, from the bottom: the phone's way of a menu.
  Future<T?> _pick<T>(
    String title,
    List<(T, String)> items, {
    required T chosen,
    String keyPrefix = 'pick',
  }) => showModalBottomSheet<T>(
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
              child: Text(title, style: onest(14, color: Mid.ink2)),
            ),
            for (final (i, (value, label)) in items.indexed)
              ListTile(
                key: ValueKey('$keyPrefix-$i'),
                title: Text(label, style: onest(16, weight: 500)),
                trailing: value == chosen
                    ? Icon(Icons.check, color: Mid.blue)
                    : null,
                onTap: () => Navigator.of(context).pop(value),
              ),
          ],
        ),
      ),
    ),
  );

  /// A due date or an end: a day gone by can be picked, as one typed on
  /// the computer stays where it's typed.
  Future<DateTime?> _pickDay(DateTime? from) {
    final first = DateTime(widget.today.year - 1);
    return showDatePicker(
      calendarDelegate: const StyledCalendar(),
      context: context,
      initialDate: from == null || from.isBefore(first) ? widget.today : from,
      firstDate: first,
      lastDate: DateTime(widget.today.year + 30),
    );
  }

  Future<void> _pickCurrency(Words t) async {
    final picked = await _pick(t.planMoneyCurrency, [
      for (final c in _currencies) (c, '${c.code} ${c.symbol}'),
    ], chosen: _currency);
    if (picked == null || picked == _currency || !mounted) return;
    setState(() {
      _p.currency = picked;
      // The accounts are another currency's now, and so would the
      // amounts be: the rest stays, and the amounts are typed again.
      _picked = null;
      _p.amount.clear();
      _p.upTo.clear();
      _tried = false;
    });
  }

  /// Saved with an amount per one pay's periods. New ones are per month
  /// (owner, 2026-12-24); this one keeps its period until it's changed.
  bool get _savedPerPay =>
      widget.editing?.plan?.kind == PlanKind.each &&
      widget.editing?.plan?.payScheduleId != null;

  /// The label over how often a payment is due, or a goal's money needed.
  String _dateOften(Words t) => _goal ? t.planNeedOften : t.planDueOften;

  Future<void> _pickEachPeriod(Words t) async {
    final picked = await _pick<int>(t.planSetAsideOften, [
      (0, t.planRepeatMonths(1)),
      for (final pay in _data.paySchedules)
        (pay.id, planEachPayLabel(t, _data, pay)),
    ], chosen: _p.eachPayId ?? 0);
    if (picked == null || !mounted) return;
    setState(() => _p.eachPayId = picked == 0 ? null : picked);
  }

  Future<void> _pickRepeat(Words t) async {
    final a = _p;
    String on() => switch (a.repeat) {
      PlanRepeat.once => 'once',
      PlanRepeat.dates => 'dates',
      PlanRepeat.twice => 'twice',
      PlanRepeat.payday => 'pay-${a.payScheduleId}',
      PlanRepeat.every when a.custom => 'custom',
      PlanRepeat.every => '${a.unit.name}-${a.typedEveryN}',
    };
    final picked = await _pick<String>(
      _dateOften(t),
      [
        ('once', t.planOnce),
        ('weeks-1', t.planRepeatWeeks(1)),
        ('weeks-2', t.planRepeatWeeks(2)),
        ('twice', t.planTwiceAMonth),
        ('months-1', t.planRepeatMonths(1)),
        ('months-3', t.planRepeatMonths(3)),
        ('years-1', t.planRepeatYears(1)),
        // Payday by payday: only with pay set up.
        for (final pay in paydaysOffered(_data, widget.editing?.plan))
          ('pay-${pay.id}', planPaydayLabel(t, _data, pay)),
        ('custom', t.planEveryCustom),
        ('dates', t.planOnDates),
      ],
      chosen: on(),
      keyPrefix: 'plan-repeat',
    );
    if (picked == null || !mounted) return;
    setState(() {
      switch (picked.split('-')) {
        case ['once']:
          a.repeat = PlanRepeat.once;
        case ['dates']:
          a.repeat = PlanRepeat.dates;
        case ['twice']:
          a.toTwice();
        case ['custom']:
          a.repeat = PlanRepeat.every;
          a.custom = true;
        case ['pay', final id]:
          a.repeat = PlanRepeat.payday;
          a.payScheduleId = int.parse(id);
        case [final unit, final n]:
          a.preset(int.parse(n), PlanUnit.values.byName(unit));
      }
    });
    if (picked == 'custom') await _openCustom();
  }

  Future<void> _openCustom() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _CustomRepeatPage(answers: _p),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _pickWeekend(Words t) async {
    final picked = await _pick(
      t.setupOnWeekend,
      [for (final w in PayWeekend.values) (w, planWeekendLabel(t, w))],
      chosen: _p.weekend,
      keyPrefix: 'plan-weekend',
    );
    if (picked != null && mounted) setState(() => _p.weekend = picked);
  }

  /// For a new category made on Budget, the accounts of every currency:
  /// the one picked sets it. The currency's code tells them apart.
  Future<void> _pickAccounts(Words t) async {
    final accounts =
        widget.editing == null && !widget.forEntry && widget.paying == null
        ? [
            for (final a in _data.openAccounts)
              if (Budget.spendable(a, a.currency)) a,
          ]
        : _accounts;
    final several = accounts.map((a) => a.currency).toSet().length > 1;
    final picked = await _pick<int?>(
      t.planAccountPaidFrom,
      [
        for (final a in accounts)
          (a.id, several ? '${a.name} · ${a.currency.code}' : a.name),
      ],
      chosen: _paidFromId,
      keyPrefix: 'money-account',
    );
    if (picked == null || !mounted) return;
    final currency = accounts.firstWhere((a) => a.id == picked).currency;
    setState(() {
      if (currency != _currency) {
        _p.currency = currency;
        // The amounts were in the other currency: typed again.
        _p.amount.clear();
        _p.upTo.clear();
        _tried = false;
      }
      _picked = picked;
    });
  }

  // ---------- the page ----------

  /// A card of rows with lines between, as the phone's lists are.
  Widget _card(List<Widget> rows) => Material(
    color: Mid.card,
    borderRadius: BorderRadius.circular(14),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final (i, r) in rows.indexed) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: Mid.rule),
          r,
        ],
      ],
    ),
  );

  /// A row that opens a choice: its label, and what's chosen.
  Widget _choiceRow(
    String key,
    String label,
    String value,
    // Null when there's nothing to pick: the row only says it.
    VoidCallback? onTap, {
    bool wrong = false,
  }) => InkWell(
    key: ValueKey(key),
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            // Its own width up to a limit, then a second line: a label that
            // is a whole phrase leaves the value room on a small phone.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.42,
              ),
              child: Text(
                label,
                style: onest(15, color: wrong ? Mid.coral : Mid.ink2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                // Two: a long account name beside its label isn't cut.
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: onest(16, weight: 500, tabular: true),
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: Mid.ink3),
            ],
          ],
        ),
      ),
    ),
  );

  /// A row with a field to type in.
  Widget _fieldRow(
    String key,
    String label,
    TextEditingController controller, {
    bool money = false,
    bool number = false,
    bool wrong = false,
    String? hint,
    String? after,
  }) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => _focus(key).requestFocus(),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Flexible(
              child: Text(
                label,
                style: onest(15, color: wrong ? Mid.coral : Mid.ink2),
              ),
            ),
            const SizedBox(width: 12),
            // The field as wide as what's in it, the ₮ right beside it; the
            // row around it puts the cursor there.
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (money && controller.text.isNotEmpty)
                    Text(_currency.prefix, style: onest(16, color: Mid.ink3)),
                  Flexible(
                    child: IntrinsicWidth(
                      child: TextField(
                        key: ValueKey(key),
                        controller: controller,
                        inputFormatters: [if (money) GroupedAmount(_currency)],
                        focusNode: _focus(key),
                        textAlign: TextAlign.end,
                        keyboardType: money
                            ? TextInputType.numberWithOptions(
                                decimal: _currency.decimals > 0,
                              )
                            : number
                            ? TextInputType.number
                            : TextInputType.datetime,
                        style: onest(16, weight: 500, tabular: true),
                        cursorColor: Mid.blue,
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: hint,
                          hintStyle: onest(16, color: Mid.ink3),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (after != null) ...[
              const SizedBox(width: 8),
              Text(after, style: onest(15, color: Mid.ink2)),
            ],
          ],
        ),
      ),
    ),
  );

  /// Two or three answers side by side, the one picked lit.
  Widget _segments(List<(String, String, bool, VoidCallback)> items) => Padding(
    padding: const EdgeInsets.all(6),
    child: Row(
      children: [
        for (final (key, label, on, onTap) in items)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Material(
                color: on ? Mid.blueWash : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  key: ValueKey(key),
                  borderRadius: BorderRadius.circular(10),
                  onTap: onTap,
                  child: Semantics(
                    selected: on,
                    button: true,
                    // A long answer takes a second line and its height.
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: Center(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: onest(
                            15,
                            weight: on ? 600 : 400,
                            color: on ? Mid.blue : Mid.ink2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  /// A question's label over its answers.
  /// [tip] opens from an ⓘ after the label, at a tap.
  Widget _asked(String label, Widget answers, {String? tip}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Row(
          children: [
            Flexible(
              child: Text(label, style: onest(15, color: Mid.ink2)),
            ),
            if (tip != null)
              Tooltip(
                message: tip,
                triggerMode: TooltipTriggerMode.tap,
                showDuration: const Duration(seconds: 12),
                margin: const EdgeInsets.symmetric(horizontal: 16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: Mid.ink3,
                  ),
                ),
              ),
          ],
        ),
      ),
      answers,
    ],
  );

  /// A quiet line under a card: what an answer means, or what's missing.
  Widget _aside(String text, {String? key, Color? color}) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    child: Text(
      text,
      key: key == null ? null : ValueKey(key),
      style: onest(14, color: color ?? Mid.ink3),
    ),
  );

  List<Widget> _planRows(Words t, {required EnvelopeLine? line}) {
    final a = _p;
    final draft = _draft;
    final byPay = a.eachPayId != null;
    final hasAmount = a.amount.text.trim().isNotEmpty;
    final missing = _tried ? a.missing : null;
    String money(int v) => formatShort(v, currency: _currency);
    final goalName = _name.text.trim();
    final paidRow = _choiceRow(
      'money-accounts',
      t.planAccountPaidFrom,
      _data.accounts[_paidFromId]?.name ?? t.planPaidFromChoose,
      () => _pickAccounts(t),
      wrong: _tried && _wantsPaidFrom,
    );
    final dueRow = switch (a.repeat) {
      PlanRepeat.payday => _fieldRow(
        'plan-days-after',
        t.planLabelDueDate,
        a.daysAfter,
        number: true,
        hint: '0',
        after: t.planDaysAfterPay,
      ),
      PlanRepeat.dates => _fieldRow(
        'plan-dates',
        t.planDatesLabel,
        a.dates,
        wrong: missing == PlanMissing.dates,
        hint: datesExample,
      ),
      _ => _choiceRow(
        'plan-date',
        _isGoal ? t.planReadyBy : t.planLabelDueDate,
        switch (a.typedDate) {
          final d? =>
            d.year == widget.today.year ? sayDate(t, d) : sayFullDate(t, d),
          null => '',
        },
        () async {
          final d = await _pickDay(a.typedDate);
          if (d != null && mounted) setState(() => a.date.text = fullDate(d));
        },
        wrong: missing == PlanMissing.date,
      ),
    };
    final dayRows = [
      _fieldRow(
        'plan-day1',
        t.planFirstDay,
        a.day1,
        number: true,
        wrong: missing == PlanMissing.days,
      ),
      _fieldRow(
        'plan-day2',
        t.planSecondDay,
        a.day2,
        number: true,
        wrong: missing == PlanMissing.days,
      ),
      // When it starts: empty is this month (#356).
      _choiceRow(
        'plan-start',
        t.planStarts,
        switch (a.typedStart) {
          final d? =>
            d.year == widget.today.year ? sayDate(t, d) : sayFullDate(t, d),
          null => t.planStartsThisMonth,
        },
        () async {
          final d = await _pickDay(a.typedStart);
          if (d != null && mounted) setState(() => a.start.text = fullDate(d));
        },
        wrong: missing == PlanMissing.date,
      ),
    ];
    if (!a.hasDate) {
      final fund = !a.spentEach;
      final capRow = a.rollover && hasAmount && (fund || _capWas);
      return [
        _card([
          // Above the amount: the account says which currency it is in
          // (owner, 2026-12-24).
          paidRow,
          _fieldRow(
            'plan-amount',
            _savedPerPay ? t.planAmount : t.planAmountPerMonth,
            a.amount,
            money: true,
            wrong: missing == PlanMissing.amount,
            hint: t.planNothingSet,
          ),
          // Per month: the amount's label says so. Only a category saved per
          // one pay's periods still says which, and can change it.
          if (_savedPerPay)
            _choiceRow('plan-each-period', t.planSetAsideOften, switch (_data
                .payScheduleById(a.eachPayId)) {
              null => t.planRepeatMonths(1),
              final pay => planEachPayLabel(t, _data, pay),
            }, () => _pickEachPeriod(t)),
        ]),
        if (!hasAmount) _aside(t.planAmountVaries),
        // What the amount does to the account, as on the computer.
        if (hasAmount)
          switch (_data.accounts[_paidFrom]) {
            final acc? when a.spentEach => _aside(
              t.planPaidFromSpendHint(acc.name),
            ),
            final acc? when a.rollover => _aside(
              t.planPaidFromSaveHint(acc.name),
            ),
            null when a.spentEach => _aside(t.planPaidFromNoneSpend),
            _ => const SizedBox.shrink(),
          },
        const SizedBox(height: 14),
        _card([
          _asked(
            t.planRollover,
            tip: byPay ? t.planRolloverTipPay : t.planRolloverTip,
            _segments([
              (
                'plan-carry-on',
                t.planYes,
                a.rollover,
                () => setState(() => a.rollOver(true)),
              ),
              (
                'plan-carry-off',
                t.planNo,
                !a.rollover,
                () => setState(() => a.rollOver(false)),
              ),
            ]),
          ),
          if (capRow)
            _fieldRow(
              'plan-up-to',
              t.planStopAt,
              a.upTo,
              money: true,
              wrong: missing == PlanMissing.upTo,
              hint: t.planNoLimit,
            ),
        ]),
        if (capRow) _aside(t.planStopAtHint),
      ];
    }
    final paidAccount = _data.accounts[_paidFrom];
    final due = line?.plan?.due ?? draft?.due ?? a.typedDate;
    final dueText = due == null
        ? null
        : due.year == widget.today.year
        ? sayDate(t, due)
        : sayFullDate(t, due);
    return [
      _card([
        paidRow,
        _fieldRow(
          'plan-amount',
          t.planAmount,
          a.amount,
          money: true,
          wrong: missing == PlanMissing.amount,
        ),
        _choiceRow(
          'plan-repeat',
          _dateOften(t),
          planRepeatLabel(t, _data, a),
          () => _pickRepeat(t),
        ),
        if (a.customOn)
          _choiceRow(
            'plan-custom',
            t.planRepeatEvery,
            _customSays(t, a),
            _openCustom,
            wrong: missing == PlanMissing.everyN,
          ),
        if (a.repeat == PlanRepeat.twice) ...dayRows else dueRow,
        // A weekend rule, for dates that can land on one (not chosen
        // weekdays: those are the days).
        if (a.repeat != PlanRepeat.once &&
            a.repeat != PlanRepeat.payday &&
            a.weekdaysNow == null)
          _choiceRow(
            'plan-weekend',
            t.setupOnWeekend,
            planWeekendLabel(t, a.weekend),
            () => _pickWeekend(t),
          ),
      ]),
      // The forecast takes a goal's money out on its date (#418).
      if (_isGoal &&
          a.repeat != PlanRepeat.twice &&
          a.repeat != PlanRepeat.dates)
        _aside(
          goalName.isEmpty
              ? t.planReadyByNoteNoName
              : t.planReadyByNote(goalName),
          key: 'plan-ready-note',
        ),
      if (!_isGoal && !hasAmount) _aside(t.planAmountVaries),
      if (a.repeat == PlanRepeat.payday && a.daysAfterNow == 0)
        _aside(t.planOnPayday),
      if (a.startNote(t, draft, money, old: widget.editing?.plan)
          case final note?)
        _aside(note),
      if (a.endsOn) ...[
        const SizedBox(height: 14),
        _card([
          _asked(
            t.planEnds,
            _segments([
              for (final (e, label) in [
                (PlanEnds.never, t.planEndsNever),
                (PlanEnds.date, t.planEndsOn),
                (PlanEnds.count, t.planEndsAfter),
              ])
                (
                  'plan-ends-${e.name}',
                  label,
                  a.ends == e,
                  () => setState(() => a.ends = e),
                ),
            ]),
          ),
          if (a.ends == PlanEnds.date)
            _choiceRow(
              'plan-end-date',
              t.planEndsOn,
              switch (a.typedEndDate) {
                final d? => sayFullDate(t, d),
                null => '',
              },
              () async {
                final d = await _pickDay(a.typedEndDate ?? a.typedDate);
                if (d != null && mounted) {
                  setState(() => a.endDate.text = fullDate(d));
                }
              },
              wrong: missing == PlanMissing.endDate,
            ),
          if (a.ends == PlanEnds.date)
            if (a.endNote(
                  t,
                  draft,
                  old: widget.editing?.plan,
                  pay: _data.paySchedules
                      .where((s) => s.id == draft?.payScheduleId)
                      .firstOrNull,
                )
                case final note?)
              _aside(note),
          if (a.ends == PlanEnds.count)
            _fieldRow(
              'plan-end-count',
              t.planEndsAfter,
              a.endCount,
              number: true,
              wrong: missing == PlanMissing.endCount,
              after: t.planEndsTimes,
            ),
        ]),
      ],
      if (paidAccount != null)
        _aside(switch (dueText) {
          // A savings goal has no payment to confirm: the forecast expects
          // its money on the date (#418).
          final due? when _isGoal && draft != null => () {
            final amount = formatRounded(draft.amount, currency: _currency);
            final name = paidAccount.name;
            // A card's forecast is what is owed, which goes up.
            return switch ((paidAccount.isOwed, goalName.isEmpty)) {
              (true, true) => t.planGoalPaidFromHintOwedNoName(
                name,
                amount,
                due,
              ),
              (true, false) => t.planGoalPaidFromHintOwed(
                name,
                amount,
                due,
                goalName,
              ),
              (false, true) => t.planGoalPaidFromHintNoName(name, amount, due),
              (false, false) => t.planGoalPaidFromHint(
                name,
                amount,
                due,
                goalName,
              ),
            };
          }(),
          _ when _isGoal => t.planGoalPaidFromHintNone(paidAccount.name),
          final due? => t.planPaidFromHint(paidAccount.name, due),
          null => t.planPaidFromHintNone(paidAccount.name),
        }),
    ];
  }

  /// Custom…'s pattern, as its row says it: "Every 2 weeks", the weekdays
  /// or the nth weekday after it.
  String _customSays(Words t, PlanAnswers a) {
    final every = planEveryLabel(t, a.typedEveryN ?? 1, a.unit);
    if (a.weekdaysNow case final days?) {
      final initials = t.rowsWeekdayInitials.split('|');
      return '$every · ${[for (final d in days) initials[d - 1]].join(' ')}';
    }
    if (a.nthNow) {
      return '$every · ${planNthLabel(t, a.nth)} '
          '${planWeekdayName(t, a.nthWeekday)}';
    }
    return every;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return ListenableBuilder(
      listenable: Listenable.merge([_name, _p.typing, widget.store]),
      builder: (context, _) {
        final name = _fullName;
        final note = _nameNote(t, name);
        final draft = _draft;
        // The category as the answers so far make it, in the ledger: the
        // row as it will read on the computer's Budget page, and a dated
        // plan's part each period.
        final category = AccountInfo(
          id: _pageCategoryId,
          name: name,
          type: AccountType.expense,
          currency: _currency,
        );
        final period = budgetPeriod(widget.today, _data.periodSchedule);
        final data = _data
            .withCategory(category)
            .withPlan(_pageCategoryId, draft);
        final line = Budget.of(
          data,
          start: period.start,
          end: period.end,
          today: widget.today,
        ).lines[_pageCategoryId];
        final plan = line?.plan;
        final preview = plan == null
            ? null
            : () {
                final n = planNote(
                  t,
                  line!,
                  period,
                  widget.today,
                  _currency,
                  payName: ownPayName(t, data, plan.plan),
                  own: data.payScheduleById(plan.plan.payScheduleId),
                );
                return n.state == null ? n.text : '${n.text} · ${n.state}';
              }();
        final nameNote =
            note?.text ??
            (_tried && _name.text.trim().isEmpty ? t.planEnterName : null);
        // Not once an entry is filed in it: that entry's money is in its
        // account's currency. A new one's comes with the account picked
        // (owner, 2026-12-24).
        final offerCurrency =
            widget.editing != null &&
            !widget.forEntry &&
            widget.paying == null &&
            !_inLedger &&
            !(widget.editing != null &&
                widget.store.hasEntriesIn(widget.editing!.id)) &&
            (_currencies.length > 1 || !_currencies.contains(_currency));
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
                          widget.editing == null
                              ? t.phoneNewCategoryTitle
                              : t.ledgerEditCategory(widget.editing!.name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: onest(20, weight: 600),
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('new-category-cancel'),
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
                  if (_added.isNotEmpty)
                    Text(
                      t.planNewAdded(_added.join(' · ')),
                      key: const ValueKey('new-category-added'),
                      style: onest(14, color: Mid.ink2),
                    ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView(
                      key: ValueKey('new-category-$_round'),
                      children: [
                        _card([
                          // A row that says what the + is for, as on the
                          // computer (owner, 2026-12-24).
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        t.planEmoji,
                                        style: onest(15, color: Mid.ink2),
                                      ),
                                      if (_emoji == null)
                                        Text(
                                          t.planEmojiHint,
                                          style: onest(13, color: Mid.ink3),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                _emojiSquare(),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 4,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 8),
                                Text(
                                  t.planCategoryName,
                                  style: onest(15, color: Mid.ink2),
                                ),
                                TextField(
                                  key: const ValueKey('new-category-name'),
                                  controller: _name,
                                  // Changing a waiting one opens on what it
                                  // says, not under the keyboard.
                                  autofocus: widget.editing == null,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  style: onest(18, weight: 600),
                                  cursorColor: Mid.blue,
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (offerCurrency)
                            _choiceRow(
                              'money-currency',
                              t.planMoneyCurrency,
                              '${_currency.code} ${_currency.symbol}',
                              () => _pickCurrency(t),
                            ),
                        ]),
                        if (nameNote != null)
                          _aside(
                            nameNote,
                            key: 'new-category-note',
                            color: note == null || note.blocks
                                ? Mid.coral
                                : Mid.ink2,
                          ),
                        const SizedBox(height: 14),
                        TypeCards(type: _type, columns: 2, onPick: _pickType),
                        const SizedBox(height: 14),
                        ..._planRows(t, line: line),
                        const SizedBox(height: 14),
                        _card([
                          _asked(
                            t.planImportanceQ,
                            _segments([
                              for (final x in Importance.values)
                                (
                                  'plan-importance-${x.name}',
                                  importanceLabel(t, x),
                                  _importance == x,
                                  () => setState(() => _importance = x),
                                ),
                            ]),
                          ),
                        ]),
                        if (_importance == Importance.canWait)
                          _aside(t.planCanWaitMeans),
                        if (_inLedger && widget.bills.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          _aside(
                            widget.loan ? t.planPaymentsHere : t.planBillsHere,
                          ),
                          const SizedBox(height: 6),
                          _card([
                            for (final b in widget.bills)
                              SwitchListTile(
                                key: ValueKey('bill-switch-${dateKey(b.date)}'),
                                value: _expected(b),
                                onChanged: (_) => setState(() {
                                  if (!_flips.remove(b.date)) {
                                    _flips.add(b.date);
                                  }
                                }),
                                title: Text(
                                  (widget.loan
                                      ? t.planPaymentComes
                                      : t.planBillComes)(
                                    b.date.year == widget.today.year
                                        ? sayDate(t, b.date)
                                        : sayFullDate(t, b.date),
                                  ),
                                  style: onest(15, color: Mid.ink),
                                ),
                              ),
                          ]),
                        ],
                        if (_inLedger) ...[
                          const SizedBox(height: 14),
                          _card([
                            if (widget.groupable)
                              _choiceRow(
                                'category-group',
                                t.planGroup,
                                _group ?? t.planNoGroup,
                                () => _pickGroup(t),
                              ),
                            _textRow('category-note', t.planNote, _note),
                          ]),
                          if (!widget.guarded) ...[
                            const SizedBox(height: 14),
                            _card([
                              _actionRow(
                                'edit-archive',
                                t.planArchive,
                                Mid.blue,
                                () => _archive(widget.editing!),
                              ),
                              _actionRow(
                                'category-delete',
                                t.planDeleteMenu,
                                Mid.coral,
                                () => _delete(widget.editing!),
                              ),
                            ]),
                            if (_unsaved)
                              _aside(
                                t.phoneEditUnsaved,
                                key: 'edit-unsaved',
                                color: Mid.ink2,
                              ),
                          ],
                        ],
                        const SizedBox(height: 18),
                        // The row, as it will read on the computer's
                        // Budget page once the computer has it.
                        Padding(
                          padding: const EdgeInsets.only(left: 16, bottom: 6),
                          child: Text(
                            t.planRowWillRead,
                            style: onest(14, color: Mid.ink3),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: Mid.panel,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name.isEmpty ? t.planCategoryName : name,
                                style: onest(
                                  16,
                                  weight: 600,
                                  color: name.isEmpty ? Mid.ink3 : Mid.ink,
                                ),
                              ),
                              if (!_p.hasDate &&
                                  !_p.spentEach &&
                                  _p.rollover &&
                                  (widget.editing == null || !widget.guarded))
                                Text(
                                  t.planBuildingUp,
                                  key: const ValueKey('preview-building-up'),
                                  style: onest(12, color: Mid.green),
                                ),
                              if (preview != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    preview,
                                    key: const ValueKey('plan-preview'),
                                    style: onest(
                                      14,
                                      color: Mid.ink2,
                                      tabular: true,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_notKept case final failed?) _NotKept(failed),
                  Row(
                    children: [
                      if (!widget.forEntry &&
                          widget.editing == null &&
                          widget.paying == null) ...[
                        Expanded(
                          child: OutlinedButton(
                            key: const ValueKey('new-category-another'),
                            onPressed: () => _add(another: true),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                              foregroundColor: Mid.blue,
                              side: BorderSide(color: Mid.rule),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              textStyle: onest(16, weight: 600),
                            ),
                            child: Text(t.planAddAnother),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: FilledButton(
                          key: const ValueKey('new-category-add'),
                          onPressed: _add,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(52),
                            backgroundColor: Mid.fill,
                            foregroundColor: Mid.onFill,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            textStyle: onest(17, weight: 600),
                          ),
                          child: Text(
                            widget.editing == null ? t.planAdd : t.planSave,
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
      },
    );
  }
}

/// Custom…: how many of which unit, and the weekdays or the nth weekday
/// when the unit has them (owner, 2026-10-05, a calendar app's
/// recurrence). Its own page, as the owner picked; the answers are the
/// New category page's, so Done only goes back.
class _CustomRepeatPage extends StatefulWidget {
  const _CustomRepeatPage({required this.answers});
  final PlanAnswers answers;

  @override
  State<_CustomRepeatPage> createState() => _CustomRepeatPageState();
}

class _CustomRepeatPageState extends State<_CustomRepeatPage> {
  PlanAnswers get _a => widget.answers;

  Widget _chip(
    String label, {
    required String key,
    required bool on,
    required VoidCallback onTap,
  }) => Material(
    color: on ? Mid.blueWash : Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: on ? Mid.blue : Mid.rule),
    ),
    child: InkWell(
      key: ValueKey(key),
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Semantics(
        selected: on,
        button: true,
        child: SizedBox(
          height: 44,
          child: Center(
            child: Text(
              label,
              style: onest(15, color: on ? Mid.ink : Mid.ink2),
            ),
          ),
        ),
      ),
    ),
  );

  Future<T?> _pick<T>(String title, List<(T, String)> items, T chosen) =>
      showModalBottomSheet<T>(
        context: context,
        backgroundColor: Mid.panel,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(title, style: onest(14, color: Mid.ink2)),
              ),
              for (final (value, label) in items)
                ListTile(
                  title: Text(label, style: onest(16, weight: 500)),
                  trailing: value == chosen
                      ? Icon(Icons.check, color: Mid.blue)
                      : null,
                  onTap: () => Navigator.of(context).pop(value),
                ),
            ],
          ),
        ),
      );

  Widget _row(String label, Widget child) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 52),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: onest(15, color: Mid.ink2)),
          ),
          const SizedBox(width: 12),
          child,
        ],
      ),
    ),
  );

  Widget _picker(String key, String label, VoidCallback onTap) => InkWell(
    key: ValueKey(key),
    borderRadius: BorderRadius.circular(10),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: onest(16, weight: 500)),
          Icon(Icons.expand_more_rounded, color: Mid.ink3),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final a = _a;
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
                    child: Text(t.planCustomOn, style: onest(20, weight: 600)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  children: [
                    Material(
                      color: Mid.card,
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _row(
                            t.planRepeatEvery,
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 56,
                                  child: TextField(
                                    key: const ValueKey('plan-every-n'),
                                    controller: a.everyN,
                                    textAlign: TextAlign.center,
                                    keyboardType: TextInputType.number,
                                    style: onest(
                                      16,
                                      weight: 500,
                                      tabular: true,
                                    ),
                                    cursorColor: Mid.blue,
                                    onChanged: (_) => setState(() {}),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      enabledBorder: UnderlineInputBorder(
                                        borderSide: BorderSide(
                                          color: a.typedEveryN == null
                                              ? Mid.coral
                                              : Mid.rule,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                _picker(
                                  'plan-every-unit',
                                  planUnitLabel(t, a.unit),
                                  () async {
                                    final u = await _pick(t.planRepeatEvery, [
                                      for (final u in PlanUnit.values)
                                        (u, planUnitLabel(t, u)),
                                    ], a.unit);
                                    if (u != null && mounted) {
                                      setState(() => a.unit = u);
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                          if (a.unit == PlanUnit.weeks) ...[
                            Divider(height: 1, thickness: 1, color: Mid.rule),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                              child: Text(
                                t.planOnWeekdays,
                                style: onest(15, color: Mid.ink2),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  for (final (i, initial)
                                      in t.rowsWeekdayInitials
                                          .split('|')
                                          .indexed)
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 2,
                                        ),
                                        child: _chip(
                                          initial,
                                          key: 'plan-weekday-${i + 1}',
                                          on: a.weekdays.contains(i + 1),
                                          onTap: () => setState(
                                            () => a.weekdays.contains(i + 1)
                                                ? a.weekdays.remove(i + 1)
                                                : a.weekdays.add(i + 1),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                          if (a.unit == PlanUnit.months ||
                              a.unit == PlanUnit.years) ...[
                            Divider(height: 1, thickness: 1, color: Mid.rule),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                              child: Text(
                                t.planOnLabel,
                                style: onest(15, color: Mid.ink2),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(6),
                              child: Row(
                                children: [
                                  for (final (key, label, on, onTap)
                                      in <(String, String, bool, VoidCallback)>[
                                        (
                                          'plan-nth-off',
                                          t.planDayOfMonth,
                                          !a.nthOn,
                                          () => setState(() => a.nthOn = false),
                                        ),
                                        (
                                          'plan-nth-on',
                                          t.planAWeekday,
                                          a.nthOn,
                                          () => setState(a.startNth),
                                        ),
                                      ])
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: Material(
                                          color: on
                                              ? Mid.blueWash
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          child: InkWell(
                                            key: ValueKey(key),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            onTap: onTap,
                                            child: SizedBox(
                                              height: 44,
                                              child: Center(
                                                child: Text(
                                                  label,
                                                  style: onest(
                                                    15,
                                                    weight: on ? 600 : 400,
                                                    color: on
                                                        ? Mid.blue
                                                        : Mid.ink2,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (a.nthOn)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                                child: Row(
                                  children: [
                                    _picker(
                                      'plan-nth',
                                      planNthLabel(t, a.nth),
                                      () async {
                                        final n = await _pick(t.planOnLabel, [
                                          for (final n in const [
                                            1,
                                            2,
                                            3,
                                            4,
                                            -1,
                                          ])
                                            (n, planNthLabel(t, n)),
                                        ], a.nth);
                                        if (n != null && mounted) {
                                          setState(() => a.nth = n);
                                        }
                                      },
                                    ),
                                    _picker(
                                      'plan-nth-weekday',
                                      planWeekdayName(t, a.nthWeekday),
                                      () async {
                                        final wd = await _pick(t.planOnLabel, [
                                          for (var wd = 1; wd <= 7; wd++)
                                            (wd, planWeekdayName(t, wd)),
                                        ], a.nthWeekday);
                                        if (wd != null && mounted) {
                                          setState(() => a.nthWeekday = wd);
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                    if (a.unit == PlanUnit.weeks && a.weekdays.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: Text(
                          t.planWeekdaysHint,
                          style: onest(14, color: Mid.ink3),
                        ),
                      ),
                  ],
                ),
              ),
              FilledButton(
                key: const ValueKey('custom-done'),
                onPressed: () => Navigator.of(context).pop(),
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

/// Delete, asked while rows are filed under the category: where they move,
/// Not categorized unless another is picked.
class _DeleteCategoryAsk extends StatefulWidget {
  const _DeleteCategoryAsk({
    required this.category,
    required this.rows,
    required this.scheduled,
    required this.targets,
    required this.pick,
    required this.backFor,
  });

  /// What is said about its money going back, for where the rows go.
  final String? Function(AccountInfo? into) backFor;
  final PhoneCategory category;
  final int rows;
  final int scheduled;
  final List<AccountInfo> targets;
  final Future<T?> Function<T>(
    String title,
    List<(T, String)> items, {
    required T chosen,
    String keyPrefix,
  })
  pick;

  @override
  State<_DeleteCategoryAsk> createState() => _DeleteCategoryAskState();
}

class _DeleteCategoryAskState extends State<_DeleteCategoryAsk> {
  late AccountInfo? _into = widget.targets.where(isUncategorized).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final c = widget.category;
    final into = _into;
    final rows = widget.rows > 0;
    final line = widget.scheduled == 0
        ? t.planRowsFiled(widget.rows)
        : t.planRowsFiledScheduled(widget.rows, widget.scheduled);
    final note = !rows || into == null || !into.isIncome
        ? null
        : widget.scheduled == 0
        ? t.planIntoIncome(into.name)
        : t.planIntoIncomeScheduled(into.name);
    final back = widget.backFor(rows ? into : null);
    final ready = !rows || into != null;
    return AlertDialog(
      backgroundColor: Mid.panel,
      title: Text(
        t.planDeleteTitle(c.name),
        style: onest(18, weight: 600, color: Mid.coral),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (rows) ...[
            Text(line, style: onest(15)),
            const SizedBox(height: 12),
            if (widget.targets.isEmpty)
              Text(t.planNoOtherCategory, style: onest(15, color: Mid.coral))
            else
              OutlinedButton(
                key: const ValueKey('delete-category-into'),
                onPressed: () async {
                  final id = await widget.pick<int>(
                    t.planPickCategory,
                    [for (final a in widget.targets) (a.id, a.name)],
                    chosen: into?.id ?? -1,
                    keyPrefix: 'delete-into',
                  );
                  if (id == null || !mounted) return;
                  setState(
                    () => _into = widget.targets.firstWhere((a) => a.id == id),
                  );
                },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: Mid.ink,
                  side: BorderSide(color: Mid.rule),
                  textStyle: onest(16, weight: 500),
                ),
                child: Text(into?.name ?? t.planPickCategory),
              ),
          ],
          if (note != null) ...[
            const SizedBox(height: 10),
            Text(note, style: onest(14, color: Mid.ink2)),
          ],
          if (back != null) ...[
            const SizedBox(height: 10),
            Text(
              back,
              key: const ValueKey('delete-money-back'),
              style: onest(14, color: Mid.ink2),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey('warning-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.planCancel, style: onest(15, color: Mid.blue)),
        ),
        TextButton(
          key: const ValueKey('warning-confirm'),
          onPressed: !ready
              ? null
              : () => Navigator.of(context).pop((into: rows ? into : null)),
          child: Text(
            !rows || into == null
                ? t.planDeleteButton(c.name)
                : t.planMoveAndDelete(into.name),
            style: onest(15, weight: 600, color: Mid.coral),
          ),
        ),
      ],
    );
  }
}

/// New group…: its name, typed in a box of its own.
class _NewGroupAsk extends StatefulWidget {
  const _NewGroupAsk();

  @override
  State<_NewGroupAsk> createState() => _NewGroupAskState();
}

class _NewGroupAskState extends State<_NewGroupAsk> {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return AlertDialog(
      backgroundColor: Mid.panel,
      content: TextField(
        key: const ValueKey('category-new-group'),
        controller: _typed,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        style: onest(17),
        decoration: InputDecoration(hintText: t.planGroupName),
        onSubmitted: (v) => Navigator.of(context).pop(v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.planCancel, style: onest(15, color: Mid.blue)),
        ),
        TextButton(
          key: const ValueKey('category-new-group-ok'),
          onPressed: () => Navigator.of(context).pop(_typed.text.trim()),
          child: Text(
            t.planSave,
            style: onest(15, weight: 600, color: Mid.blue),
          ),
        ),
      ],
    );
  }
}
