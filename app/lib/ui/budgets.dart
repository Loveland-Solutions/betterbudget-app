part of 'ledger_screen.dart';

// Several budgets in one ledger (#675; ADR 0004, "Several budgets in one
// ledger"): the switcher at the top of the sidebar, Settings' Budgets card,
// and the New budget window.

/// The open budget, at the top of the sidebar, a click away from the others
/// and from New budget…. Shown with one budget too (owner, 2026-12-01: New
/// budget… was looked for here, not in Settings), outside a new ledger's
/// setup. Each budget but the first has a trash icon that opens the Delete
/// budget window (#788, owner 2026-12-15: they looked for Delete here).
/// A pick in the budget menu. A null id is the first budget, so the values
/// are records: a plain null reads as the menu closing with nothing picked,
/// and New budget… and the trash icons are values of their own for the same
/// reason (New budget… was null, and its click did nothing, owner
/// 2026-12-01).
typedef _BudgetPick = ({int? id, bool make, bool delete});

class _BudgetSwitcher extends StatelessWidget {
  const _BudgetSwitcher({
    required this.budgets,
    required this.open,
    required this.onOpen,
    required this.onNew,
    required this.onDelete,
  });

  final List<BudgetInfo> budgets;
  final int? open;
  final ValueChanged<int?> onOpen;
  final VoidCallback onNew;
  final ValueChanged<BudgetInfo> onDelete;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final current = budgets.firstWhere(
      (b) => b.id == open,
      orElse: () => budgets.first,
    );
    return PopupMenuButton<_BudgetPick>(
      key: const ValueKey('budget-switcher'),
      tooltip: '',
      position: PopupMenuPosition.under,
      color: Mid.panel,
      onSelected: (pick) {
        if (pick.make) {
          onNew();
        } else if (pick.delete) {
          onDelete(budgets.firstWhere((b) => b.id == pick.id));
        } else {
          onOpen(pick.id);
        }
      },
      itemBuilder: (_) => [
        for (final b in budgets)
          PopupMenuItem<_BudgetPick>(
            key: ValueKey('budget-pick-${b.id ?? 'first'}'),
            value: (id: b.id, make: false, delete: false),
            padding: EdgeInsets.fromLTRB(12, 0, b.isFirst ? 12 : 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    budgetNameOf(t, b),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: onest(
                      14,
                      weight: b.id == current.id ? 600 : 400,
                      color: Mid.ink,
                    ),
                  ),
                ),
                // The first budget holds Savings, so it has none (#675).
                if (!b.isFirst)
                  Builder(
                    builder: (menu) => IconButton(
                      key: ValueKey('budget-trash-${b.id}'),
                      tooltip: t.budgetsDeleteButton(budgetNameOf(t, b)),
                      icon: const Icon(Icons.delete_outline_rounded),
                      iconSize: 18,
                      color: Mid.ink3,
                      hoverColor: Mid.coral.withValues(alpha: 0.12),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(
                        menu,
                      ).pop<_BudgetPick>((id: b.id, make: false, delete: true)),
                    ),
                  ),
              ],
            ),
          ),
        const PopupMenuDivider(),
        PopupMenuItem<_BudgetPick>(
          key: const ValueKey('budget-new'),
          value: (id: null, make: true, delete: false),
          child: Text(t.budgetsNew, style: onest(14, color: Mid.blue)),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 9, 12, 9),
        decoration: BoxDecoration(
          color: Mid.sideSel,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.budgetsSwitcherLabel,
                    style: onest(11.5, color: Mid.sideInk3),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    budgetNameOf(t, current),
                    key: const ValueKey('budget-open-name'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: onest(15, weight: 600, color: Mid.sideInk),
                  ),
                ],
              ),
            ),
            Icon(Icons.expand_more_rounded, size: 20, color: Mid.sideInk2),
          ],
        ),
      ),
    );
  }
}

/// Settings' Budgets card: each budget's name, typed in place and saved on
/// leaving it, the open one said and the others a click from open, and
/// New budget….
class _BudgetsSettings extends StatelessWidget {
  const _BudgetsSettings({
    required this.budgets,
    required this.open,
    required this.onOpen,
    required this.onRename,
    required this.onNew,
    required this.onDelete,
  });

  final List<BudgetInfo> budgets;
  final int? open;
  final ValueChanged<int?> onOpen;
  final void Function(BudgetInfo budget, String name) onRename;
  final VoidCallback onNew;

  /// Delete… on a budget's row; the first budget, whose Savings it is,
  /// has none (#675, piece 6).
  final ValueChanged<BudgetInfo> onDelete;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Container(
      key: const ValueKey('settings-budgets'),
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
          Text(t.settingsBudgetsTitle, style: onest(16, weight: 600)),
          const SizedBox(height: 6),
          Text(
            t.settingsBudgetsHint,
            style: onest(13, color: Mid.ink2, height: 1.4),
          ),
          const SizedBox(height: 14),
          for (final b in budgets)
            _BudgetNameRow(
              key: ValueKey('budget-row-${b.id ?? 'first'}'),
              shown: budgetNameOf(t, b),
              isOpen: b.id == open,
              onOpen: () => onOpen(b.id),
              onName: (name) => onRename(b, name),
              onDelete: b.isFirst ? null : () => onDelete(b),
            ),
          const SizedBox(height: 6),
          BarButton(
            key: const ValueKey('settings-budget-new'),
            label: t.budgetsNew,
            onTap: onNew,
          ),
        ],
      ),
    );
  }
}

/// One budget in Settings: its name in a box saved on leaving it or on
/// Enter, as a computer's name is; then Open, or that it's open.
class _BudgetNameRow extends StatefulWidget {
  const _BudgetNameRow({
    super.key,
    required this.shown,
    required this.isOpen,
    required this.onOpen,
    required this.onName,
    this.onDelete,
  });

  final String shown;
  final bool isOpen;
  final VoidCallback onOpen;
  final ValueChanged<String> onName;
  final VoidCallback? onDelete;

  @override
  State<_BudgetNameRow> createState() => _BudgetNameRowState();
}

class _BudgetNameRowState extends State<_BudgetNameRow> {
  late final _controller = TextEditingController(text: widget.shown);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _save();
    });
  }

  void _save() {
    final typed = _controller.text.trim();
    // Emptied: the name stays as it was, and the box shows it again.
    if (typed.isEmpty) {
      _controller.text = widget.shown;
      return;
    }
    if (typed != widget.shown) widget.onName(typed);
  }

  @override
  void didUpdateWidget(_BudgetNameRow old) {
    super.didUpdateWidget(old);
    // Renamed on another computer meanwhile; what is being typed stays.
    if (!_focus.hasFocus && widget.shown != old.shown) {
      _controller.text = widget.shown;
    }
  }

  @override
  void dispose() {
    _save();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 260,
            child: TextField(
              controller: _controller,
              focusNode: _focus,
              style: onest(13.5, color: Mid.ink),
              decoration: const InputDecoration(isDense: true),
              onSubmitted: (_) => _save(),
            ),
          ),
          const SizedBox(width: 14),
          if (widget.isOpen)
            Text(t.budgetsIsOpen, style: onest(13.5, color: Mid.ink2))
          else
            BarButton(
              key: const ValueKey('budget-open'),
              label: t.budgetsOpen,
              onTap: widget.onOpen,
            ),
          if (widget.onDelete case final delete?) ...[
            const SizedBox(width: 8),
            BarButton(
              key: const ValueKey('budget-delete'),
              label: t.budgetsDelete,
              onTap: delete,
            ),
          ],
        ],
      ),
    );
  }
}

/// The New budget window: a name, then Add (or Enter). Pops the name, or
/// nothing on Cancel, Esc or a click away.
class _NewBudgetWindow extends StatefulWidget {
  const _NewBudgetWindow();

  @override
  State<_NewBudgetWindow> createState() => _NewBudgetWindowState();
}

class _NewBudgetWindowState extends State<_NewBudgetWindow> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _add() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Dialog(
      backgroundColor: Mid.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Mid.rule),
      ),
      child: SizedBox(
        width: 420,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.budgetsNewTitle,
                style: onest(17, weight: 600, letterSpacing: -0.2),
              ),
              const SizedBox(height: 16),
              Text(t.budgetsName, style: onest(13, color: Mid.ink2)),
              const SizedBox(height: 6),
              TextField(
                key: const ValueKey('new-budget-name'),
                controller: _name,
                autofocus: true,
                style: onest(14, color: Mid.ink),
                decoration: const InputDecoration(isDense: true),
                onSubmitted: (_) => _add(),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  BarButton(
                    key: const ValueKey('new-budget-cancel'),
                    label: t.budgetsCancel,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 8),
                  _PrimaryButton(
                    key: const ValueKey('new-budget-add'),
                    label: t.budgetsAdd,
                    icon: Icons.check_rounded,
                    tooltip: 'Enter',
                    // An empty name adds nothing (`_add`).
                    onTap: _add,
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

/// What deleting budget [b] of [data] would touch, for its window.
typedef BudgetReach = ({
  List<AccountInfo> accounts,
  int categories,
  int rows,
  int onlyTheirs,
  int transfers,
  List<String> twins,
});

BudgetReach budgetReach(LedgerData data, BudgetInfo b) {
  final own = data.inBudget(b.id).where((a) => !a.deleted).toList();
  final accounts = [
    for (final a in own)
      if (a.isBalanceSheet) a,
  ];
  final ids = {for (final a in accounts) a.id};
  final categories = [
    for (final a in own)
      if (a.isCategory && !a.isIncome) a,
  ];
  final firstNames = {
    for (final a in data.inBudget(null))
      if (a.isCategory && !a.isIncome && !a.deleted)
        (a.name.trim().toLowerCase(), a.currency),
  };
  var rows = 0, onlyTheirs = 0, transfers = 0;
  for (final t in data.txns) {
    final sides = [
      for (final e in t.entries)
        if (data.accounts[e.accountId] case final a? when a.isBalanceSheet) a,
    ];
    if (!sides.any((a) => ids.contains(a.id))) continue;
    rows++;
    if (sides.every((a) => ids.contains(a.id))) {
      onlyTheirs++;
    } else if (data.betweenBudgets(t)) {
      transfers++;
    }
  }
  return (
    accounts: accounts,
    categories: categories.length,
    rows: rows,
    onlyTheirs: onlyTheirs,
    transfers: transfers,
    twins: [
      for (final c in categories)
        if (firstNames.contains((c.name.trim().toLowerCase(), c.currency)))
          c.name,
    ],
  );
}

/// The Delete budget window (#675, piece 6, the owner's pick: ask each
/// time): what the budget holds, said with its figures, then Move its
/// accounts and categories into the first budget (the default) or Delete
/// them too. Its Delete button works once the budget's name is typed in
/// its box, as GitHub asks before a repository goes (#788, owner
/// 2026-12-15: "a strong verification message"). Pops true to keep them,
/// false to delete them, or nothing on Cancel, Esc or a click away.
class _DeleteBudgetWindow extends StatefulWidget {
  const _DeleteBudgetWindow({required this.data, required this.budget});

  final LedgerData data;
  final BudgetInfo budget;

  @override
  State<_DeleteBudgetWindow> createState() => _DeleteBudgetWindowState();
}

class _DeleteBudgetWindowState extends State<_DeleteBudgetWindow> {
  var _keep = true;
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  /// The name as typed, spaces at either end aside, letter for letter.
  bool _confirmed(String name) => _typed.text.trim() == name.trim();

  Widget _choice({
    required String key,
    required bool value,
    required String label,
    required List<String> lines,
  }) {
    final on = _keep == value;
    return InkWell(
      key: ValueKey(key),
      borderRadius: BorderRadius.circular(10),
      onTap: () => setState(() => _keep = value),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 10, 14, 12),
        decoration: BoxDecoration(
          color: on ? Mid.blueWash : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: on ? Mid.blueEdge : Mid.rule),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              on
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 18,
              color: on ? Mid.blue : Mid.ink3,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: onest(14, weight: 600)),
                  for (final l in lines) ...[
                    const SizedBox(height: 4),
                    Text(l, style: onest(13, color: Mid.ink2, height: 1.4)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final data = widget.data;
    final name = budgetNameOf(t, widget.budget);
    final first = budgetNameOf(t, data.budgets.first);
    final reach = budgetReach(data, widget.budget);
    final held = data.balancesByCurrency(reach.accounts);
    final ok = _confirmed(name);
    void go() {
      if (_confirmed(name)) Navigator.of(context).pop(_keep);
    }

    return Dialog(
      backgroundColor: Mid.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Mid.coral.withValues(alpha: 0.5)),
      ),
      child: SizedBox(
        width: 500,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.budgetsDeleteTitle(name),
                style: onest(
                  17,
                  weight: 600,
                  letterSpacing: -0.2,
                  color: Mid.coral,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                reach.accounts.isEmpty
                    ? t.budgetsDeleteNoAccounts(name)
                    : t.budgetsDeleteAccounts(
                        name,
                        reach.accounts.map((a) => a.name).join(', '),
                        [
                          for (final e in held.entries)
                            formatShort(e.value, currency: e.key),
                        ].join(', '),
                      ),
                key: const ValueKey('budget-delete-accounts'),
                style: onest(14, height: 1.4),
              ),
              const SizedBox(height: 4),
              Text(
                t.budgetsDeleteCounts(name, reach.categories, reach.rows),
                key: const ValueKey('budget-delete-counts'),
                style: onest(14, height: 1.4),
              ),
              const SizedBox(height: 16),
              _choice(
                key: 'budget-delete-move',
                value: true,
                label: t.budgetsDeleteMove(name, first),
                lines: [
                  t.budgetsDeleteMoveLine(first),
                  if (reach.twins.isNotEmpty)
                    t.budgetsDeleteTwins(first, reach.twins.join(', ')),
                ],
              ),
              _choice(
                key: 'budget-delete-all',
                value: false,
                label: t.budgetsDeleteAll(name),
                lines: [
                  t.budgetsDeleteAllLine(name, reach.onlyTheirs),
                  if (reach.transfers > 0)
                    t.budgetsDeleteTransfers(name, reach.transfers),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                t.budgetsDeleteUndo(name),
                style: onest(13, color: Mid.ink2),
              ),
              const SizedBox(height: 16),
              Text(
                t.budgetsDeleteTypeName(name),
                style: onest(13.5, weight: 600, color: Mid.ink),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('budget-delete-name'),
                controller: _typed,
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => go(),
                // Enter with a name not yet right keeps the box's focus.
                onEditingComplete: () {},
                style: onest(14, color: Mid.ink),
                cursorColor: Mid.ink,
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Mid.rule),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Mid.coral, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  BarButton(
                    key: const ValueKey('budget-delete-cancel'),
                    label: t.budgetsCancel,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 8),
                  // Coral, as the app's other deletes and Erase are; dim
                  // until the name is typed.
                  Material(
                    key: const ValueKey('budget-delete-go'),
                    color: ok ? Mid.coral : Mid.coral.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(9),
                    child: InkWell(
                      onTap: ok ? go : null,
                      borderRadius: BorderRadius.circular(9),
                      hoverColor: Colors.white.withValues(alpha: 0.14),
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.delete_outline_rounded,
                              size: 16,
                              color: Mid.onAccent,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              t.budgetsDeleteButton(name),
                              style: onest(
                                13,
                                weight: 600,
                                color: Mid.onAccent,
                              ),
                            ),
                          ],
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
