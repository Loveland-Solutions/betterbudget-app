part of 'ledger_screen.dart';

// Adding, renaming, archiving and deleting accounts (ADR 0004, rule 21).
// Nothing is refused for the user's own good: an archive or delete that
// leaves something behind says exactly what, and then does it.

/// Whole tugrik, with the fraction only when there is one: a ₮0.40 leftover
/// mustn't read as ₮0.
String _money(int v, [Currency currency = Currency.mnt]) =>
    formatShort(v, currency: currency);

/// A line said in the reader's language, for lists built where there's no
/// [BuildContext] to ask for the words.
typedef _Say = Say;

/// Quiet, under the accounts in the sidebar.
class _AddAccountTile extends StatelessWidget {
  const _AddAccountTile({required this.active, required this.onTap});
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 26),
    child: Hoverable(
      key: const ValueKey('add-account'),
      onTap: onTap,
      builder: (hover) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active
              ? Mid.sideSel
              : (hover ? Mid.sideHover : Colors.transparent),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(
              Icons.add_rounded,
              size: 15,
              color: hover || active ? Mid.sideInk2 : Mid.sideInk3,
            ),
            const SizedBox(width: 6),
            Text(
              context.t.setupAddAccount,
              style: onest(
                13,
                color: hover || active ? Mid.sideInk2 : Mid.sideInk3,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Name and kind. Its balance is asked for on the account's first screen.
class _NewAccountPage extends StatefulWidget {
  const _NewAccountPage({
    required this.onCreate,
    this.onCancel,
    this.currency = Currency.mnt,
  });

  /// [rate] is a card's or loan's interest rate as Savings keeps it
  /// ([DebtRateValue.value]); null when none was typed.
  final void Function(
    String name,
    AccountType type,
    Currency currency,
    bool cash,
    String? rate,
  )
  onCreate;

  /// Where the choice starts.
  final Currency currency;

  /// Null when there is no account to go back to.
  final VoidCallback? onCancel;

  @override
  State<_NewAccountPage> createState() => _NewAccountPageState();
}

class _NewAccountPageState extends State<_NewAccountPage> {
  String get _defaultName => context.t.setupNewAccount;
  final _name = TextEditingController();
  var _type = AccountType.asset;

  /// Cash in hand rather than a bank account. Both are [AccountType.asset]
  /// to the ledger; this is the Type the user picked (ADR 0004).
  var _cash = false;
  late var _currency = widget.currency;

  /// A card's or loan's rate, optional (owner, 2026-10-14: recorded "when
  /// they create the card" as well as in Savings).
  final _rate = TextEditingController();

  /// Whether the rate is a year's; until it's picked, it follows the
  /// currency ([ratePerYearFor]).
  bool? _perYear;
  var _rateWrong = false;

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    super.dispose();
  }

  void _create() {
    final n = _name.text.trim();
    String? rate;
    final typed = _rate.text.trim();
    if (_type == AccountType.liability && typed.isNotEmpty) {
      final percent = parseRatePercent(typed);
      if (percent == null) return setState(() => _rateWrong = true);
      final DebtRate r = (
        percent: percent,
        perYear: _perYear ?? ratePerYearFor(_currency),
      );
      rate = r.value;
    }
    widget.onCreate(
      n.isEmpty ? _defaultName : n,
      _type,
      _currency,
      _cash,
      rate,
    );
  }

  Widget _choice(
    String label,
    bool on,
    VoidCallback onTap,
    String key,
  ) => Hoverable(
    key: ValueKey(key),
    onTap: onTap,
    builder: (hover) => Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: on ? Mid.blueWash : (hover ? Mid.raised : Colors.transparent),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: on ? Mid.blue : Mid.ink2.withValues(alpha: 0.3),
        ),
      ),
      // As wide as its word, in a row or a Wrap.
      child: Center(
        widthFactor: 1,
        child: Text(label, style: onest(13, color: on ? Mid.ink : Mid.ink2)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    // Three Types, two of them assets: the ledger can't tell cash from a
    // bank account, and the person can.
    Widget kind(AccountType k, String label, {bool cash = false}) => _choice(
      label,
      _type == k && (k != AccountType.asset || _cash == cash),
      () => setState(() {
        _type = k;
        _cash = cash;
      }),
      cash ? 'kind-cash' : 'kind-${k.name}',
    );
    return CallbackShortcuts(
      bindings: {
        if (widget.onCancel != null)
          const SingleActivator(LogicalKeyboardKey.escape): widget.onCancel!,
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 22, 28, 28),
        child: Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            // Wide enough for the three Types in a row in Mongolian.
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 36,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      t.setupNewAccount,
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _FormLine(
                        label: t.setupName,
                        child: SizedBox(
                          width: 280,
                          height: 34,
                          child: TextField(
                            key: const ValueKey('new-account-name'),
                            controller: _name,
                            autofocus: true,
                            style: onest(13.5),
                            onSubmitted: (_) => _create(),
                            decoration: _fieldDecoration(hint: _defaultName),
                          ),
                        ),
                      ),
                      _FormLine(
                        label: t.setupKind,
                        // A line of their own rather than past the card.
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            kind(AccountType.asset, t.setupKindBank),
                            kind(
                              AccountType.asset,
                              t.setupKindCash,
                              cash: true,
                            ),
                            kind(AccountType.liability, t.setupKindOwed),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 100, bottom: 12),
                        child: Text(switch ((_type, _cash)) {
                          (AccountType.liability, _) => t.setupKindOwedHint,
                          (_, true) => t.setupKindCashHint,
                          _ => t.setupKindBankHint,
                        }, style: onest(12.5, color: Mid.ink3)),
                      ),
                      _FormLine(
                        label: t.setupCurrency,
                        // Every currency there is, with a search: too
                        // many for a button each.
                        child: _CurrencyMenu(
                          buttonKey: 'currency',
                          itemPrefix: 'currency-',
                          currencies: Currency.values,
                          currency: _currency,
                          onPick: (c) => setState(() => _currency = c),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 100, bottom: 6),
                        child: Text(
                          t.setupCurrencyHint,
                          style: onest(12.5, color: Mid.ink3),
                        ),
                      ),
                      if (_type == AccountType.liability) ...[
                        const SizedBox(height: 6),
                        _FormLine(
                          label: t.setupRate,
                          child: _RateInput(
                            fieldKey: const ValueKey('new-account-rate'),
                            currency: _currency,
                            controller: _rate,
                            perYear: _perYear ?? ratePerYearFor(_currency),
                            wrong: _rateWrong,
                            onPerYear: (v) => setState(() => _perYear = v),
                            onEdited: () {
                              if (_rateWrong) {
                                setState(() => _rateWrong = false);
                              }
                            },
                            onSubmitted: _create,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 100, bottom: 6),
                          child: Text(
                            t.setupRateHint,
                            style: onest(12.5, color: Mid.ink3),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.only(left: 100),
                        child: Row(
                          children: [
                            if (widget.onCancel != null)
                              BarButton(
                                key: const ValueKey('new-account-cancel'),
                                label: t.setupCancel,
                                onTap: widget.onCancel!,
                              ),
                            _PrimaryButton(
                              key: const ValueKey('new-account-create'),
                              label: t.setupAddAccount,
                              icon: Icons.add_rounded,
                              tooltip: 'Enter',
                              onTap: _create,
                            ),
                          ],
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
    );
  }
}

class _FormLine extends StatelessWidget {
  const _FormLine({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        SizedBox(
          width: 100,
          child: Text(label, style: onest(13.5, color: Mid.ink3)),
        ),
        Flexible(child: child),
      ],
    ),
  );
}

InputDecoration _fieldDecoration({String? hint, bool wrong = false}) =>
    InputDecoration(
      isDense: true,
      // A Mac draws a box 8 shorter, at the top of its place: higher than
      // the label and the buttons beside it.
      visualDensity: VisualDensity.standard,
      filled: true,
      fillColor: Mid.ground.withValues(alpha: 0.6),
      hintText: hint,
      hintStyle: onest(13.5, color: Mid.ink3),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: wrong
            ? BorderSide(color: Mid.coral.withValues(alpha: 0.6))
            : BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Mid.blue, width: 1.5),
      ),
    );

/// An account with no rows yet: what's in it, so the ledger starts from the
/// real balance and the first reconcile can match. Empty starts at ₮0.
class _AccountStart extends StatefulWidget {
  const _AccountStart({
    super.key,
    required this.account,
    required this.today,
    required this.onStart,
    this.onImport,
  });
  final AccountInfo account;
  final DateTime today;

  /// The bank's file can answer the question instead (owner, 2026-10-06).
  /// Null for cash: there's no file.
  final VoidCallback? onImport;

  /// [balance] as typed (what's owed, positive, on a card), or null if empty.
  final void Function(int? balance, DateTime date) onStart;

  @override
  State<_AccountStart> createState() => _AccountStartState();
}

class _AccountStartState extends State<_AccountStart> {
  final _balance = TextEditingController();
  late final _date = TextEditingController(text: fullDate(widget.today));
  final _balanceFocus = FocusNode(debugLabel: 'start-balance');
  final _dateFocus = FocusNode(debugLabel: 'start-date');

  @override
  void dispose() {
    _balance.dispose();
    _date.dispose();
    _balanceFocus.dispose();
    _dateFocus.dispose();
    super.dispose();
  }

  int? get _parsed => parseAmount(_balance.text, widget.account.currency);
  bool get _empty => _balance.text.trim().isEmpty;
  DateTime? get _day => parseRowDate(_date.text, widget.today);

  void _start() {
    final day = _day;
    if (day == null) {
      _dateFocus.requestFocus();
      return;
    }
    if (_empty) return widget.onStart(null, day);
    final v = _parsed;
    if (v == null) {
      _balanceFocus.requestFocus();
      return;
    }
    widget.onStart(v, day);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final owed = widget.account.isOwed;
    return ListenableBuilder(
      listenable: Listenable.merge([_balance, _date]),
      builder: (context, _) {
        final wrongAmount = !_empty && _parsed == null;
        final day = _day;
        final wrongDate = day == null;
        return Container(
          key: const ValueKey('account-start'),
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
              Text(switch ((owed, day == null || day == widget.today)) {
                (true, true) => t.setupStartOwedToday,
                (false, true) => t.setupStartInToday,
                (true, false) => t.setupStartOwedOn(sayDate(t, day!)),
                (false, false) => t.setupStartInOn(sayDate(t, day!)),
              }, style: onest(16, weight: 600)),
              const SizedBox(height: 16),
              _FormLine(
                label: owed ? t.setupYouOwe : t.setupBalance,
                child: SizedBox(
                  width: 180,
                  height: 34,
                  child: TextField(
                    key: const ValueKey('start-balance'),
                    controller: _balance,
                    inputFormatters: [GroupedAmount(widget.account.currency)],
                    focusNode: _balanceFocus,
                    autofocus: true,
                    textAlign: TextAlign.right,
                    style: onest(13.5, tabular: true),
                    onSubmitted: (_) => _start(),
                    decoration: _fieldDecoration(
                      hint: formatRounded(0, currency: widget.account.currency),
                      wrong: wrongAmount,
                    ),
                  ),
                ),
              ),
              _FormLine(
                label: t.setupOn,
                child: SizedBox(
                  width: 130,
                  height: 34,
                  child: DateField(
                    key: const ValueKey('start-date'),
                    controller: _date,
                    focusNode: _dateFocus,
                    today: widget.today,
                    allowFuture: false,
                    small: true,
                    wanted: wrongDate,
                    onSubmitted: _start,
                    onPicked: _balanceFocus.requestFocus,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 100, bottom: 14),
                child: Text(
                  wrongAmount
                      ? t.setupCantRead(_balance.text.trim())
                      : wrongDate
                      ? t.setupDateShouldLook(fullDate(widget.today))
                      // Shown before typing: the number is looked up first.
                      // It becomes a cleared row, so the first reconcile
                      // starts from it: the number the bank shows. Card apps
                      // show the available limit most prominently.
                      : owed
                      ? t.setupStartOwedHint(
                          formatRounded(0, currency: widget.account.currency),
                        )
                      : t.setupStartBankHint(
                          formatRounded(0, currency: widget.account.currency),
                        ),
                  style: onest(
                    12.5,
                    color: wrongAmount || wrongDate ? Mid.coral : Mid.ink3,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 100),
                child: Row(
                  children: [
                    _PrimaryButton(
                      key: const ValueKey('start-account'),
                      label: t.setupStartAccount,
                      icon: Icons.check_rounded,
                      tooltip: 'Enter',
                      onTap: _start,
                    ),
                    if (widget.onImport case final import?) ...[
                      const SizedBox(width: 12),
                      BarButton(
                        key: const ValueKey('start-import'),
                        label: t.setupStartImport,
                        onTap: import,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// What can be done to an account, from ⋯ beside its name or a right-click
/// on it in the sidebar: Edit…, Archive…, Delete… (owner, 2026-11-21:
/// "'Edit...' is what's expected in a program"). [rename] is the title's
/// rename in place, a click on the account's name.
class _AccountActions {
  _AccountActions({
    required this.rename,
    required this.edit,
    required this.archive,
    required this.delete,
    this.move,
  });
  final VoidCallback rename;
  final VoidCallback edit;
  final VoidCallback archive;
  final VoidCallback delete;

  /// Move to budget… (#685): null while there is one budget.
  final VoidCallback? move;
}

MenuStyle get _menuStyle => MenuStyle(
  backgroundColor: WidgetStatePropertyAll(Mid.raised),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
  ),
  padding: WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 6)),
);

List<Widget> _accountMenu(AccountInfo a, _AccountActions act) {
  Widget item(_Say label, String key, VoidCallback onTap, {Color? color}) =>
      MenuItemButton(
        key: ValueKey(key),
        onPressed: onTap,
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(220, 34)),
          overlayColor: WidgetStatePropertyAll(Mid.blueWash),
        ),
        child: Builder(
          builder: (context) => Text(
            label(context.t),
            style: onest(13, color: color ?? Mid.ink2),
          ),
        ),
      );
  return [
    item((t) => t.accountEditMenu, 'menu-edit', act.edit),
    if (act.move case final move?)
      item((t) => t.accountMoveMenu, 'menu-move-budget', move),
    Divider(height: 9, color: Mid.rule),
    item((t) => t.setupArchiveMenu, 'menu-archive', act.archive),
    item((t) => t.setupDeleteMenu, 'menu-delete', act.delete, color: Mid.coral),
  ];
}

/// The account's name, which renames in place when clicked, and a menu for
/// the rest.
class _AccountTitle extends StatefulWidget {
  const _AccountTitle({
    required this.account,
    required this.onRename,
    required this.actions,
    this.renameRequest = 0,
  });
  final AccountInfo account;
  final ValueChanged<String> onRename;

  /// Its rename is the field here, whatever [actions] says.
  final _AccountActions actions;

  /// Bumped to open the name for renaming (Rename from the sidebar).
  final int renameRequest;

  @override
  State<_AccountTitle> createState() => _AccountTitleState();
}

class _AccountTitleState extends State<_AccountTitle> {
  TextEditingController? _editing;
  final _focus = FocusNode(debugLabel: 'account-name');

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus && _editing != null) _save();
    });
  }

  @override
  void didUpdateWidget(_AccountTitle old) {
    super.didUpdateWidget(old);
    if (old.account.id != widget.account.id) _cancel();
    if (old.renameRequest != widget.renameRequest) _startRename();
  }

  @override
  void dispose() {
    _editing?.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _startRename() {
    final c = TextEditingController(text: widget.account.name)
      ..selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.account.name.length,
      );
    setState(() => _editing = c);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _save() {
    final name = _editing?.text.trim() ?? '';
    _cancel();
    // Emptied: nothing to call it, so it keeps its name.
    if (name.isNotEmpty && name != widget.account.name) widget.onRename(name);
  }

  void _cancel() {
    final c = _editing;
    if (c == null) return;
    setState(() => _editing = null);
    WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
  }

  @override
  Widget build(BuildContext context) {
    final style = onest(22, weight: 600, letterSpacing: -0.3);
    final a = widget.account;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_editing != null)
          SizedBox(
            width: 320,
            height: 36,
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.escape): _cancel,
              },
              child: TextField(
                key: const ValueKey('account-name-field'),
                controller: _editing,
                focusNode: _focus,
                style: style,
                onSubmitted: (_) => _save(),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: Mid.panel,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Mid.blue, width: 1.5),
                  ),
                ),
              ),
            ),
          )
        else
          Flexible(
            child: Tooltip(
              message: context.t.setupClickToRename,
              waitDuration: const Duration(milliseconds: 600),
              child: MouseRegion(
                cursor: SystemMouseCursors.text,
                child: GestureDetector(
                  key: const ValueKey('account-name'),
                  onTap: _startRename,
                  child: Padding(
                    // Lines up with the field's text when it opens.
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      a.name,
                      style: style,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (a.mask != null) ...[
          const SizedBox(width: 4),
          Text('··${a.mask}', style: onest(13, color: Mid.ink3, tabular: true)),
        ],
        const SizedBox(width: 6),
        MenuAnchor(
          style: _menuStyle,
          alignmentOffset: const Offset(0, 4),
          menuChildren: focusFirstOnKeys(
            _accountMenu(
              a,
              _AccountActions(
                rename: _startRename,
                edit: widget.actions.edit,
                archive: widget.actions.archive,
                delete: widget.actions.delete,
                move: widget.actions.move,
              ),
            ),
          ),
          builder: (context, menu, _) => Hoverable(
            key: const ValueKey('account-menu'),
            onTap: () => menu.isOpen ? menu.close() : menu.open(),
            builder: (hover) => Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: hover || menu.isOpen ? Mid.raised : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.more_horiz_rounded,
                size: 18,
                color: hover || menu.isOpen ? Mid.ink2 : Mid.ink3,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A dialog that says what an account action will do, and does it on the
/// button that names it. Enter doesn't press it: these are read first.
class _AccountWarning extends StatelessWidget {
  const _AccountWarning({
    required this.title,
    required this.lines,
    required this.action,
    required this.danger,
  });
  final String title;
  final List<_Say> lines;
  final String action;
  final bool danger;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Mid.panel,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(
        color: danger ? Mid.coral.withValues(alpha: 0.5) : Mid.rule,
      ),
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
              title,
              style: onest(
                17,
                weight: 600,
                letterSpacing: -0.2,
                color: danger ? Mid.coral : Mid.ink,
              ),
            ),
            const SizedBox(height: 14),
            for (final l in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(l(context.t), style: onest(13.5, color: Mid.ink)),
              ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                BarButton(
                  key: const ValueKey('warning-cancel'),
                  label: context.t.setupCancel,
                  onTap: () => Navigator.of(context).pop(false),
                ),
                Material(
                  key: const ValueKey('warning-confirm'),
                  color: danger ? Mid.coral : Mid.fill,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    onTap: () => Navigator.of(context).pop(true),
                    borderRadius: BorderRadius.circular(8),
                    hoverColor: Colors.white.withValues(alpha: 0.14),
                    child: Container(
                      height: 28,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      child: Text(
                        action,
                        style: onest(
                          13,
                          weight: 600,
                          color: danger ? Mid.onAccent : Mid.onFill,
                        ),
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

/// Move to budget…'s window (#685): which budget, when there are more than
/// one to go to (the next one picked), and what the move will do, said
/// before it does it ([accountMovePlan]). Pops the budget picked, or null.
class _MoveAccountWindow extends StatefulWidget {
  const _MoveAccountWindow({required this.data, required this.account});
  final LedgerData data;
  final AccountInfo account;

  @override
  State<_MoveAccountWindow> createState() => _MoveAccountWindowState();
}

class _MoveAccountWindowState extends State<_MoveAccountWindow> {
  late final List<BudgetInfo> _choices = [
    for (final b in widget.data.budgets)
      if (b.id != widget.account.budgetId) b,
  ];
  late BudgetInfo _to = _choices.first;

  /// The recurring payments ticked to go with it.
  final _plansWith = <int>{};

  /// Start the other budget on the oldest row's day instead.
  var _earlier = false;

  Widget _tick({
    required String key,
    required bool on,
    required String label,
    required VoidCallback onTap,
  }) => InkWell(
    key: ValueKey(key),
    borderRadius: BorderRadius.circular(8),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            on
                ? Icons.check_box_rounded
                : Icons.check_box_outline_blank_rounded,
            size: 18,
            color: on ? Mid.blue : Mid.ink3,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: onest(13.5))),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final data = widget.data;
    final a = widget.account;
    final to = budgetNameOf(t, _to);
    final plan = accountMovePlan(data, a.id, _to.id);
    final lines = accountMoveLines(
      t,
      data,
      a,
      _to,
      plansWith: _plansWith,
      plan: plan,
    );
    final before = plan.before;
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
              Text(
                t.accountMoveTitle(a.name, to),
                key: const ValueKey('move-budget-title'),
                style: onest(17, weight: 600, letterSpacing: -0.2),
              ),
              const SizedBox(height: 14),
              // Only with more than one to go to: with one there's nothing
              // to choose.
              if (_choices.length > 1) ...[
                for (final b in _choices)
                  InkWell(
                    key: ValueKey('move-budget-${b.id ?? 'first'}'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(() {
                      _to = b;
                      _earlier = false;
                    }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Icon(
                            b.id == _to.id
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 18,
                            color: b.id == _to.id ? Mid.blue : Mid.ink3,
                          ),
                          const SizedBox(width: 10),
                          Text(budgetNameOf(t, b), style: onest(14)),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
              ],
              // Scrolls when a long list won't fit, the buttons staying in
              // sight.
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final l in lines)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(l, style: onest(13.5, color: Mid.ink)),
                        ),
                      if (before != null)
                        _tick(
                          key: 'move-start-earlier',
                          on: _earlier,
                          label: t.accountMoveStartEarlier(
                            to,
                            sayDate(t, before.first),
                          ),
                          onTap: () => setState(() => _earlier = !_earlier),
                        ),
                      for (final r in plan.repaid)
                        if (r.recurring)
                          _tick(
                            key: 'move-plan-${r.category.id}',
                            on: _plansWith.contains(r.category.id),
                            label: t.accountMoveRecurringWith(
                              r.category.name,
                              to,
                              a.name,
                            ),
                            onTap: () => setState(() {
                              if (!_plansWith.remove(r.category.id)) {
                                _plansWith.add(r.category.id);
                              }
                            }),
                          ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  BarButton(
                    key: const ValueKey('warning-cancel'),
                    label: t.setupCancel,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  Material(
                    key: const ValueKey('warning-confirm'),
                    color: Mid.fill,
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop((
                        to: _to,
                        plansWith: {..._plansWith},
                        startOn: _earlier ? before?.first : null,
                      )),
                      borderRadius: BorderRadius.circular(8),
                      hoverColor: Colors.white.withValues(alpha: 0.14),
                      child: Container(
                        height: 28,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        child: Text(
                          t.accountMoveAction(to),
                          style: onest(13, weight: 600, color: Mid.onFill),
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

/// Settings: accounts taken out of the sidebar, to put back.
class _ArchivedAccounts extends StatelessWidget {
  const _ArchivedAccounts({required this.data, required this.onUnarchive});
  final LedgerData data;
  final ValueChanged<AccountInfo> onUnarchive;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
    decoration: BoxDecoration(
      color: Mid.panel,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Mid.rule),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.t.setupArchived, style: onest(16, weight: 600)),
        const SizedBox(height: 12),
        for (final a in data.archivedAccounts)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Expanded(child: Text(a.name, style: onest(13.5))),
                Text(
                  a.isOwed
                      ? context.t.setupAmountOwed(
                          _money(-data.balanceOf(a.id), a.currency),
                        )
                      : _money(data.balanceOf(a.id), a.currency),
                  style: onest(13, color: Mid.ink3, tabular: true),
                ),
                const SizedBox(width: 16),
                BarButton(
                  key: ValueKey('unarchive-${a.id}'),
                  label: context.t.setupShowInSidebar,
                  onTap: () => onUnarchive(a),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Every account's rows in one register, above the account groups.
class _AllAccountsTile extends StatelessWidget {
  const _AllAccountsTile({required this.active, required this.onTap});
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Hoverable(
    key: const ValueKey('all-accounts'),
    onTap: onTap,
    builder: (hover) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: active
            ? Mid.sideSel
            : (hover ? Mid.sideHover : Colors.transparent),
        borderRadius: BorderRadius.circular(8),
        border: active
            ? Border(left: BorderSide(color: Mid.sun, width: 2))
            : null,
      ),
      child: Text(
        context.t.setupAllAccounts,
        style: onest(13.5, color: active ? Mid.sideInk : Mid.sideInk2),
      ),
    ),
  );
}

/// A filter in force on All accounts, with ✕ to take it off (Esc does too).
class _FilterChip extends StatelessWidget {
  const _FilterChip({super.key, required this.label, required this.onClear});
  final String label;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Container(
    height: 30,
    padding: const EdgeInsets.only(left: 12, right: 4),
    decoration: BoxDecoration(
      color: Mid.blueWash,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Mid.blue.withValues(alpha: 0.5)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: onest(13, color: Mid.ink)),
        const SizedBox(width: 4),
        Tooltip(
          message: context.t.setupShowEveryRow,
          child: Hoverable(
            key: const ValueKey('filter-clear'),
            onTap: onClear,
            builder: (hover) => Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: hover ? Mid.raised : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(Icons.close_rounded, size: 14, color: Mid.ink2),
            ),
          ),
        ),
      ],
    ),
  );
}

/// An account's Edit…: its name, whether it is money held or a card or loan,
/// a card's interest rate and the category its payments come out of, saved
/// together (owner, 2026-11-21). A changed Type says what it does, with the
/// real numbers, before Save (warn, don't block). Hands back the edit, or
/// null on Cancel or Esc.
class _EditAccountDialog extends StatefulWidget {
  const _EditAccountDialog({required this.data, required this.account});
  final LedgerData data;
  final AccountInfo account;

  @override
  State<_EditAccountDialog> createState() => _EditAccountDialogState();
}

class _EditAccountDialogState extends State<_EditAccountDialog> {
  AccountInfo get _a => widget.account;
  late final _name = TextEditingController(text: _a.name);
  late var _owed = _a.isOwed;
  late final DebtRate? _rateWas = parseDebtRate(
    widget.data.prefs[ReadyKeys.rate(_a.id)],
  );
  late final _rate = TextEditingController(
    text: _rateWas == null ? '' : ratePercent(_rateWas.percent),
  );
  late bool _perYear = _rateWas?.perYear ?? ratePerYearFor(_a.currency);
  late int? _loan = Budget.loanCategory(widget.data, _a.id);
  var _rateWrong = false;

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    super.dispose();
  }

  /// The categories a card's payments can come out of: in its currency (and
  /// the one picked before, so it shows).
  List<AccountInfo> get _categories => [
    for (final c in widget.data.categories)
      if (!c.isIncome &&
          !isUncategorized(c) &&
          (c.currency == _a.currency || c.id == _loan))
        c,
  ];

  void _save() {
    String? rate;
    final typed = _rate.text.trim();
    if (_owed && typed.isNotEmpty) {
      final percent = parseRatePercent(typed);
      if (percent == null) return setState(() => _rateWrong = true);
      final DebtRate r = (percent: percent, perYear: _perYear);
      rate = r.value;
    }
    final AccountEdit edit = (
      name: _name.text.trim().isEmpty ? _a.name : _name.text.trim(),
      owed: _owed,
      rate: rate,
      loan: _loan,
    );
    Navigator.of(context).pop(edit);
  }

  Widget _choice(
    String label,
    bool on,
    VoidCallback onTap,
    String key,
  ) => Hoverable(
    key: ValueKey(key),
    onTap: onTap,
    builder: (hover) => Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 14),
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

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final says = accountKindSays(t, widget.data, _a, _owed);
    // What it is when it isn't a card: as it was made, cash or a bank.
    final held = _a.isCash ? t.setupKindCash : t.setupKindBank;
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
            key: const ValueKey('edit-account'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.accountEditTitle(_a.name),
                style: onest(17, weight: 600, letterSpacing: -0.2),
              ),
              const SizedBox(height: 16),
              _FormLine(
                label: t.setupName,
                child: SizedBox(
                  width: 280,
                  height: 34,
                  child: TextField(
                    key: const ValueKey('edit-account-name'),
                    controller: _name,
                    autofocus: true,
                    style: onest(13.5),
                    onSubmitted: (_) => _save(),
                    decoration: _fieldDecoration(),
                  ),
                ),
              ),
              _FormLine(
                label: t.setupKind,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _choice(
                      held,
                      !_owed,
                      () => setState(() => _owed = false),
                      'edit-kind-held',
                    ),
                    _choice(
                      t.setupKindOwed,
                      _owed,
                      () => setState(() => _owed = true),
                      'edit-kind-owed',
                    ),
                  ],
                ),
              ),
              if (_owed) ...[
                _FormLine(
                  label: t.setupRate,
                  child: _RateInput(
                    fieldKey: const ValueKey('edit-account-rate'),
                    currency: _a.currency,
                    controller: _rate,
                    perYear: _perYear,
                    wrong: _rateWrong,
                    onPerYear: (v) => setState(() => _perYear = v),
                    onEdited: () {
                      if (_rateWrong) setState(() => _rateWrong = false);
                    },
                    onSubmitted: _save,
                  ),
                ),
                _FormLine(
                  label: t.setupLoanPaidFrom,
                  child: DropdownButton<int>(
                    key: const ValueKey('edit-account-loan'),
                    value: _loan ?? 0,
                    isDense: true,
                    underline: const SizedBox.shrink(),
                    dropdownColor: Mid.raised,
                    style: onest(13.5, color: Mid.ink),
                    items: [
                      DropdownMenuItem(
                        value: 0,
                        child: Text(t.setupLoanNoCategory),
                      ),
                      for (final c in _categories)
                        DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ],
                    onChanged: (v) =>
                        setState(() => _loan = v == null || v == 0 ? null : v),
                  ),
                ),
              ],
              if (says != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 4),
                  child: Text(
                    says,
                    key: const ValueKey('edit-account-says'),
                    style: onest(13.5, weight: 600, height: 1.4),
                  ),
                ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Spacer(),
                  BarButton(
                    key: const ValueKey('edit-account-cancel'),
                    label: t.setupCancel,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 8),
                  _PrimaryButton(
                    key: const ValueKey('edit-account-save'),
                    label: t.rowsSave,
                    icon: Icons.check_rounded,
                    tooltip: 'Enter',
                    onTap: _save,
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
