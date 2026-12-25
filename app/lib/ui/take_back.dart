part of 'ledger_screen.dart';

/// A category with money left: what Fix over-allocation can take from.
typedef _TakeFrom = ({
  AccountInfo category,
  int left,
  Importance importance,
  DateTime? due,
});

/// "Fix over-allocation", the button beside Add category on the Budget page
/// while it is short (owner, 2026-12-24): each category with money left,
/// and how much of it goes back. Moving money from one category to another
/// wouldn't make the budget less short, so this only takes. Clicking what a
/// category has left fills in what is still needed from it. Taking past
/// what's left is said, never stopped ("warn, don't block"). It opens with
/// the amounts filled in from what can wait, then from what's important,
/// as far as they go. A Must have's, and a payment's still due this period,
/// are left to the person (#901).
class _TakeBackWindow extends StatefulWidget {
  const _TakeBackWindow({
    required this.short,
    required this.currency,
    required this.from,
    required this.soon,
    required this.several,
  });

  /// How far below zero the top figure is.
  final int short;
  final Currency currency;

  /// The categories with money left: what can wait, then what's important,
  /// then the musts, each in the page's order, payments not made yet last;
  /// [due] is when one needs it.
  final List<_TakeFrom> from;

  /// The period's last day: a payment due by then has its date in ink.
  final DateTime soon;

  /// Another currency is over-allocated too: the title says which this is.
  final bool several;

  @override
  State<_TakeBackWindow> createState() => _TakeBackWindowState();
}

class _TakeBackWindowState extends State<_TakeBackWindow> {
  late final _typed = {
    for (final x in widget.from) x.category.id: TextEditingController(),
  };

  @override
  void initState() {
    super.initState();
    for (final x in widget.from) {
      final dueSoon = x.due != null && !x.due!.isAfter(widget.soon);
      if (x.importance != Importance.mustHave && !dueSoon) _put(x);
    }
  }

  @override
  void dispose() {
    for (final c in _typed.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// What is typed for [id]: 0 when empty, null when it isn't an amount.
  int? _amountOf(int id) {
    final text = _typed[id]!.text.trim();
    if (text.isEmpty) return 0;
    final v = parseAmount(text, widget.currency);
    return v == null || v < 0 ? null : v;
  }

  /// What taking it makes the budget less short by: money a category
  /// doesn't have was never there to give back.
  int _givesBack(_TakeFrom x) => min(_amountOf(x.category.id) ?? 0, x.left);

  int get _back => widget.from.fold(0, (s, x) => s + _givesBack(x));
  int get _total =>
      widget.from.fold(0, (s, x) => s + (_amountOf(x.category.id) ?? 0));
  bool get _ok =>
      _total > 0 && widget.from.every((x) => _amountOf(x.category.id) != null);

  void _fill(_TakeFrom x) => setState(() => _put(x));

  void _put(_TakeFrom x) {
    final needed = widget.short - (_back - _givesBack(x));
    final take = needed <= 0 ? 0 : min(needed, x.left);
    _typed[x.category.id]!.text = take == 0
        ? ''
        : typedAmount(take, widget.currency);
  }

  void _take() {
    if (!_ok) return;
    Navigator.of(context).pop({
      for (final x in widget.from)
        if (_amountOf(x.category.id) case final v? when v > 0) x.category: v,
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final currency = widget.currency;
    String money(int v) => formatShort(v, currency: currency);
    final after = _back - widget.short;
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.enter): _take},
      child: Dialog(
        backgroundColor: Mid.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Mid.rule),
        ),
        child: SizedBox(
          width: 560,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
            child: Focus(
              autofocus: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.several
                        ? t.planReduceIn(currency.prefix)
                        : t.planReduce,
                    style: onest(17, weight: 600, letterSpacing: -0.2),
                  ),
                  const SizedBox(height: 6),
                  Text(t.planFixHint, style: onest(13.5, color: Mid.ink2)),
                  const SizedBox(height: 10),
                  Text(
                    after < 0
                        ? t.planTakeShort(money(-after))
                        : after == 0
                        ? t.planTakeEven
                        : t.planTakeSpare(money(after)),
                    key: const ValueKey('take-back-after'),
                    style: onest(
                      14,
                      weight: 600,
                      color: after < 0 ? Mid.coral : Mid.green,
                      tabular: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, x) in widget.from.indexed) ...[
                            // Their headings, once any isn't a Must have.
                            if (widget.from.first.importance !=
                                    Importance.mustHave &&
                                (i == 0 ||
                                    widget.from[i - 1].importance !=
                                        x.importance))
                              Padding(
                                padding: EdgeInsets.only(
                                  top: i == 0 ? 0 : 12,
                                  bottom: 4,
                                ),
                                child: Text(
                                  importanceLabel(t, x.importance),
                                  key: ValueKey(
                                    'take-back-level-${x.importance.name}',
                                  ),
                                  style: onest(
                                    12.5,
                                    weight: 600,
                                    color: Mid.ink2,
                                  ),
                                ),
                              ),
                            _row(t, x),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      BarButton(
                        key: const ValueKey('take-back-cancel'),
                        label: t.planCancel,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      Opacity(
                        opacity: _ok ? 1 : 0.45,
                        child: _PrimaryButton(
                          key: const ValueKey('take-back-confirm'),
                          label: t.planTakeConfirm(money(_total)),
                          icon: Icons.check_rounded,
                          tooltip: _ok ? 'Enter' : '',
                          onTap: _take,
                        ),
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

  Widget _row(Words t, _TakeFrom x) {
    final c = x.category;
    final amount = _amountOf(c.id);
    final past = (amount ?? 0) - x.left;
    final due = x.due;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: onest(13.5),
                ),
                if (past > 0)
                  Text(
                    t.planTakePast(
                      formatShort(past, currency: widget.currency),
                    ),
                    key: ValueKey('take-back-past-${c.id}'),
                    style: onest(12, color: Mid.coral, tabular: true),
                  )
                else if (due != null)
                  Text(
                    t.phoneDue(sayDate(t, due)),
                    style: onest(
                      12,
                      color: due.isAfter(widget.soon) ? Mid.ink3 : Mid.ink,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Tooltip(
            message: t.planTakeFill,
            waitDuration: const Duration(milliseconds: 500),
            child: Hoverable(
              key: ValueKey('take-back-left-${c.id}'),
              onTap: () => _fill(x),
              builder: (hover) => Text(
                t.planTakeLeft(formatShort(x.left, currency: widget.currency)),
                style: onest(
                  13.5,
                  color: hover ? Mid.ink : Mid.blue,
                  tabular: true,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          SizedBox(
            width: _amountWidth,
            height: 32,
            child: TextField(
              key: ValueKey('take-back-${c.id}'),
              controller: _typed[c.id],
              inputFormatters: [GroupedAmount(widget.currency)],
              textAlign: TextAlign.right,
              style: onest(13.5, tabular: true),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _take(),
              decoration: _fieldDecoration(wrong: amount == null).copyWith(
                prefixText: widget.currency.prefix,
                prefixStyle: onest(13.5, color: Mid.ink3),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
