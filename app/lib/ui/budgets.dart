part of 'ledger_screen.dart';

// Several budgets in one ledger (#675; ADR 0004, "Several budgets in one
// ledger"): the switcher at the top of the sidebar, Settings' Budgets card,
// and the New budget window.

/// A budget's name as the screen says it: the first budget is "Household"
/// until the person names it.
String budgetNameOf(Words t, BudgetInfo b) => switch (b.name?.trim()) {
  final n? when n.isNotEmpty => n,
  _ => t.budgetsFirstName,
};

/// The open budget, at the top of the sidebar, a click away from the others
/// and from New budget…. Shown only while the ledger has more than one
/// budget: with one there's nothing to switch to, and New budget… is in
/// Settings.
class _BudgetSwitcher extends StatelessWidget {
  const _BudgetSwitcher({
    required this.budgets,
    required this.open,
    required this.onOpen,
    required this.onNew,
  });

  final List<BudgetInfo> budgets;
  final int? open;
  final ValueChanged<int?> onOpen;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final current = budgets.firstWhere(
      (b) => b.id == open,
      orElse: () => budgets.first,
    );
    // A null id is the first budget, so the menu's values are records: a
    // plain null would read as the menu closing with nothing picked.
    return PopupMenuButton<({int? id})?>(
      key: const ValueKey('budget-switcher'),
      tooltip: '',
      position: PopupMenuPosition.under,
      color: Mid.panel,
      onSelected: (pick) => pick == null ? onNew() : onOpen(pick.id),
      itemBuilder: (_) => [
        for (final b in budgets)
          PopupMenuItem<({int? id})?>(
            key: ValueKey('budget-pick-${b.id ?? 'first'}'),
            value: (id: b.id),
            child: Text(
              budgetNameOf(t, b),
              style: onest(
                14,
                weight: b.id == current.id ? 600 : 400,
                color: Mid.ink,
              ),
            ),
          ),
        const PopupMenuDivider(),
        PopupMenuItem<({int? id})?>(
          key: const ValueKey('budget-new'),
          value: null,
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
            Icon(
              Icons.expand_more_rounded,
              size: 20,
              color: Mid.sideInk2,
            ),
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
  });

  final List<BudgetInfo> budgets;
  final int? open;
  final ValueChanged<int?> onOpen;
  final void Function(BudgetInfo budget, String name) onRename;
  final VoidCallback onNew;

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
  });

  final String shown;
  final bool isOpen;
  final VoidCallback onOpen;
  final ValueChanged<String> onName;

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
