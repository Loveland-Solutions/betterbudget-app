// What becomes of a budget besides the first (#933; ADR 0004, "One budget"):
// asked when the app opens, on the computer and the phone alike. The app has
// one budget, so the question has no Cancel; Delete asks once more, with the
// budget's name typed (#788).

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/ledger.dart';
import '../domain/money.dart';
import 'data_words.dart';
import 'language.dart';
import 'theme.dart';

/// What deleting budget [b] of [data] with everything in it takes away.
/// A category that holds a row of the first budget's stays (it moves), and
/// so does the first budget's side of a transfer between the two.
({List<AccountInfo> accounts, int categories, int rows}) budgetReach(
  LedgerData data,
  BudgetInfo b,
) {
  final own = data.inBudget(b.id).where((a) => !a.deleted);
  final accounts = [
    for (final a in own)
      if (a.isBalanceSheet) a,
  ];
  final ids = {for (final a in accounts) a.id};
  final staying = <int>{};
  var rows = 0;
  for (final t in data.txns) {
    final sides = [
      for (final e in t.entries)
        if (data.accounts[e.accountId]?.isBalanceSheet ?? false) e.accountId,
    ];
    if (sides.isNotEmpty && sides.every(ids.contains)) {
      rows++;
    } else {
      staying.addAll(t.entries.map((e) => e.accountId));
    }
  }
  return (
    accounts: accounts,
    categories: own
        .where((a) => a.isCategory && !a.isIncome && !staying.contains(a.id))
        .length,
    rows: rows,
  );
}

/// Asks about budget [id] of the ledger in [ledger]. True moves it into the
/// first, false deletes it. Null when another device answered meanwhile:
/// the question closes by itself.
Future<bool?> askExtraBudget(
  BuildContext context, {
  required ValueListenable<LedgerData?> ledger,
  required int id,
  bool phone = false,
}) => showDialog<bool>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _ExtraBudgetAsk(ledger: ledger, id: id, phone: phone),
);

class _ExtraBudgetAsk extends StatefulWidget {
  const _ExtraBudgetAsk({
    required this.ledger,
    required this.id,
    required this.phone,
  });

  final ValueListenable<LedgerData?> ledger;
  final int id;

  /// The phone's: its buttons one under the other, across the card.
  final bool phone;

  @override
  State<_ExtraBudgetAsk> createState() => _ExtraBudgetAskState();
}

class _ExtraBudgetAskState extends State<_ExtraBudgetAsk> {
  final _typed = TextEditingController();

  /// Delete… was pressed: the name is asked for.
  var _deleting = false;

  @override
  void initState() {
    super.initState();
    widget.ledger.addListener(_changed);
  }

  @override
  void dispose() {
    widget.ledger.removeListener(_changed);
    _typed.dispose();
    super.dispose();
  }

  /// The ledger changed under it. May be called while the page builds.
  void _changed() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final data = widget.ledger.value;
    if (data != null && !data.budgets.any((b) => b.id == widget.id)) {
      final route = ModalRoute.of(context);
      if (route != null && route.isActive) {
        Navigator.of(context).removeRoute(route);
      }
      return;
    }
    setState(() {});
  });

  void _back() => setState(() {
    _deleting = false;
    _typed.clear();
  });

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final data = widget.ledger.value;
    final budget = data?.budgets.where((b) => b.id == widget.id).firstOrNull;
    if (data == null || budget == null) return const SizedBox.shrink();
    final name = budgetNameOf(t, budget);
    final first = budgetNameOf(t, data.budgets.first);
    final reach = budgetReach(data, budget);
    final phone = widget.phone;
    final typed = _typed.text.trim() == name.trim();
    void delete() {
      if (_typed.text.trim() == name.trim()) Navigator.of(context).pop(false);
    }

    final title = onest(phone ? 19 : 17, weight: 600, letterSpacing: -0.2);
    final body = onest(phone ? 15 : 14, color: Mid.ink2, height: 1.4);
    final ask = [
      Text(t.oneBudgetMoveTitle(name, first), style: title),
      const SizedBox(height: 8),
      Text(t.oneBudgetNow, style: body),
      const SizedBox(height: 8),
      for (final a in reach.accounts)
        Container(
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: Mid.raised,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            children: [
              Expanded(child: Text(a.name, style: onest(phone ? 15 : 14))),
              const SizedBox(width: 12),
              Text(
                formatShort(data.balanceOf(a.id), currency: a.currency),
                style: onest(phone ? 15 : 14, weight: 600),
              ),
            ],
          ),
        ),
    ];
    final confirm = [
      Text(
        t.oneBudgetDeleteTitle(name),
        style: title.copyWith(color: Mid.coral),
      ),
      const SizedBox(height: 8),
      Text(
        t.oneBudgetDeleteLine(
          reach.accounts.length,
          reach.categories,
          reach.rows,
        ),
        key: const ValueKey('extra-budget-goes'),
        style: body,
      ),
      const SizedBox(height: 14),
      Text(
        t.oneBudgetTypeName(name),
        style: onest(phone ? 15 : 13.5, weight: 600),
      ),
      const SizedBox(height: 8),
      TextField(
        key: const ValueKey('extra-budget-name'),
        controller: _typed,
        autofocus: true,
        autocorrect: false,
        enableSuggestions: false,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => delete(),
        // Enter with a name not yet right keeps the box's focus.
        onEditingComplete: () {},
        style: onest(phone ? 16 : 14, color: Mid.ink),
        cursorColor: Mid.ink,
        decoration: InputDecoration(
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 11,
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
    ];
    // The one that does it, then the other: side by side on the computer
    // with the first at the right, one under the other on the phone.
    final buttons = _deleting
        ? [
            _AskButton(
              key: const ValueKey('extra-budget-delete-go'),
              label: t.oneBudgetDelete(name),
              phone: phone,
              fill: Mid.coral,
              ink: Mid.onAccent,
              onTap: typed ? delete : null,
            ),
            _AskButton(
              key: const ValueKey('extra-budget-cancel'),
              label: t.setupCancel,
              phone: phone,
              onTap: _back,
            ),
          ]
        : [
            _AskButton(
              key: const ValueKey('extra-budget-move'),
              label: t.oneBudgetMove(first),
              phone: phone,
              fill: Mid.fill,
              ink: Mid.onFill,
              onTap: () => Navigator.of(context).pop(true),
            ),
            _AskButton(
              key: const ValueKey('extra-budget-delete'),
              label: t.oneBudgetDeleteAsk(name),
              phone: phone,
              onTap: () => setState(() => _deleting = true),
            ),
          ];

    return PopScope(
      // The phone's Back goes from the second step to the question, which
      // has to be answered.
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _deleting) _back();
      },
      // Esc does the same: a window that a click outside doesn't close has no
      // Esc of its own.
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () {
            if (_deleting) _back();
          },
        },
        child: Dialog(
          key: const ValueKey('extra-budget-ask'),
          backgroundColor: Mid.panel,
          insetPadding: phone
              ? const EdgeInsets.symmetric(horizontal: 16, vertical: 24)
              : null,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(phone ? 20 : 14),
            side: BorderSide(
              color: _deleting ? Mid.coral.withValues(alpha: 0.5) : Mid.rule,
            ),
          ),
          child: SizedBox(
            width: 500,
            child: Padding(
              padding: phone
                  ? const EdgeInsets.all(20)
                  : const EdgeInsets.fromLTRB(24, 22, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // A long list of accounts scrolls, the buttons in sight.
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _deleting ? confirm : ask,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (phone)
                    for (final (i, b) in buttons.indexed) ...[
                      if (i > 0) const SizedBox(height: 10),
                      b,
                    ]
                  else
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 10,
                      runSpacing: 8,
                      children: buttons.reversed.toList(),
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

/// Filled with [fill], or outlined with none; dim with no [onTap].
class _AskButton extends StatelessWidget {
  const _AskButton({
    super.key,
    required this.label,
    required this.phone,
    required this.onTap,
    this.fill,
    this.ink,
  });

  final String label;
  final bool phone;
  final VoidCallback? onTap;
  final Color? fill, ink;

  @override
  Widget build(BuildContext context) {
    final color = ink ?? Mid.ink;
    final text = Text(
      label,
      textAlign: TextAlign.center,
      style: onest(phone ? 16 : 13, weight: 600, color: color),
    );
    return Material(
      color: switch (fill) {
        null => Colors.transparent,
        final f => onTap == null ? f.withValues(alpha: 0.35) : f,
      },
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(phone ? 12 : 9),
        side: fill == null ? BorderSide(color: Mid.ink3) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: color.withValues(alpha: 0.12),
        focusColor: color.withValues(alpha: 0.22),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 16,
            vertical: phone ? 14 : 9,
          ),
          child: text,
        ),
      ),
    );
  }
}
