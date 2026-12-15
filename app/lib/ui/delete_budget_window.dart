// The Delete budget window (#675, piece 6; #788), shared by the computer's
// budget menu and Settings and the phone's budget picker.

import 'package:flutter/material.dart';

import '../domain/ledger.dart';
import '../domain/money.dart';
import 'data_words.dart';
import 'language.dart';
import 'register.dart' show BarButton;
import 'theme.dart';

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
class DeleteBudgetWindow extends StatefulWidget {
  const DeleteBudgetWindow({
    super.key,
    required this.data,
    required this.budget,
  });

  final LedgerData data;
  final BudgetInfo budget;

  @override
  State<DeleteBudgetWindow> createState() => DeleteBudgetWindowState();
}

class DeleteBudgetWindowState extends State<DeleteBudgetWindow> {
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
        child: SingleChildScrollView(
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
