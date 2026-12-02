part of 'ledger_screen.dart';

// The Spending page (#704; ADR 0004 "The Spending page"): what went out over
// a month, three months, a year or a span the person picks, by category,
// most first, as bars; a click on a category shows it alone, cut in weeks
// or months, and who its money went to. The figures are the Budget page's
// own (`spendingOf` in `domain/spending.dart`), so a month here is the
// "Spent in November" line under Budget's sum.

/// What the Spending page shows, kept while the person goes to a category's
/// rows and comes back.
class _SpendingKeep {
  SpendingSpanKind kind = SpendingSpanKind.month;

  /// A day inside the span shown; null: today.
  DateTime? anchor;

  /// Custom…'s first and last days.
  DateTime? from, to;

  /// The category shown alone; null: every category.
  int? category;

  /// Its rows in this currency, not its own (a won purchase under the
  /// tugrik Groceries); null: its own currency's.
  Currency? categoryIn;
}

/// The label a span from the Spending page carries into the rows' filter,
/// so its chip says the dates rather than a month.
const spendingSpanLabel = 'spending';

class _SpendingPage extends StatefulWidget {
  const _SpendingPage({
    required this.data,
    required this.today,
    required this.keep,
    required this.onShowRows,
    required this.onView,
  });
  final LedgerData data;
  final DateTime today;
  final _SpendingKeep keep;

  /// Bars or Pie picked: this computer's own setting, kept for next time.
  final ValueChanged<String> onView;

  /// A category's rows in the span, or (null) the money with no category.
  final void Function(int? category, BudgetSpan span) onShowRows;

  @override
  State<_SpendingPage> createState() => _SpendingPageState();
}

class _SpendingPageState extends State<_SpendingPage> {
  _SpendingKeep get _k => widget.keep;
  final _fromText = TextEditingController(), _toText = TextEditingController();
  final _fromFocus = FocusNode(), _toFocus = FocusNode();

  @override
  void dispose() {
    _fromText.dispose();
    _toText.dispose();
    _fromFocus.dispose();
    _toFocus.dispose();
    super.dispose();
  }

  ({DateTime start, DateTime end}) get _span => spendingSpan(
    _k.kind,
    _k.anchor ?? widget.today,
    from: _k.from,
    to: _k.to,
  );

  void _pick(SpendingSpanKind kind) {
    if (kind == _k.kind) return;
    setState(() {
      if (kind == SpendingSpanKind.custom) {
        // Custom… starts from the span on screen, to be changed from there.
        final s = _span;
        _k.from = s.start;
        _k.to = s.end;
        _fromText.text = fullDate(s.start);
        _toText.text = fullDate(s.end);
      } else if (_k.kind == SpendingSpanKind.custom) {
        _k.anchor = _k.to;
      }
      _k.kind = kind;
    });
  }

  /// Back or forward by the span's own length. Custom… has no arrows.
  void _move(int by) {
    setState(() {
      final months = switch (_k.kind) {
        SpendingSpanKind.quarter => 3,
        SpendingSpanKind.year => 12,
        _ => 1,
      };
      final a = _span.end;
      _k.anchor = DateTime(a.year, a.month + by * months, 1);
    });
  }

  /// A day that can't be read is marked, and the span stays as it was.
  bool _fromBad = false, _toBad = false;

  void _typed() {
    final from = parseRowDate(_fromText.text, widget.today);
    final to = parseRowDate(_toText.text, widget.today);
    setState(() {
      _fromBad = from == null;
      _toBad = to == null;
      if (from != null) _k.from = from;
      if (to != null) _k.to = to;
    });
  }

  void _open(int? category, [Currency? currency]) => setState(() {
    _k.category = category;
    _k.categoryIn = currency;
  });

  /// The view just picked, until the setting written comes back.
  String? _viewHere;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final data = widget.data, today = widget.today;
    final span = _span;
    // Bars, Pie or Over time, the one this computer showed last (#704).
    final view = switch (_viewHere ?? data.prefs[SyncKeys.reportsView]) {
      'pie' => 'pie',
      'time' => 'time',
      _ => 'bars',
    };
    final pie = view == 'pie', time = view == 'time';
    Widget viewChip(String v, String label) => _SpendingChip(
      key: ValueKey('spending-view-$v'),
      label: label,
      chosen: view == v,
      onTap: () {
        setState(() => _viewHere = v);
        widget.onView(v);
      },
    );
    final views = DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: Mid.rule),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            viewChip('bars', t.spendingViewBars),
            viewChip('pie', t.spendingViewPie),
            viewChip('time', t.spendingViewTime),
          ],
        ),
      ),
    );
    final words = spendingSpanWords(t, _k.kind, span);
    final rowsSpan = (
      start: span.start,
      end: span.end,
      label: _k.kind == SpendingSpanKind.month ? '' : spendingSpanLabel,
    );
    // A category since deleted, archived or moved to another budget shows
    // every category again.
    final shown = _k.category == null
        ? null
        : categorySpendingOf(
            data,
            _k.category!,
            currency: _k.categoryIn,
            start: span.start,
            end: span.end,
            today: today,
          );
    // Nothing after today is spent yet: Later stops at the span today is in.
    final later = span.end.isBefore(dateOnly(today));

    Widget arrow(IconData icon, String tip, int by, bool on, String key) =>
        Tooltip(
          message: tip,
          waitDuration: const Duration(milliseconds: 500),
          child: Hoverable(
            key: ValueKey(key),
            onTap: on ? () => _move(by) : null,
            builder: (hover) => Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(
                icon,
                size: 20,
                color: !on
                    ? Mid.ink3.withValues(alpha: 0.4)
                    : hover
                    ? Mid.blue
                    : Mid.ink2,
              ),
            ),
          ),
        );

    final chooser = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_k.kind != SpendingSpanKind.custom) ...[
          arrow(
            Icons.chevron_left_rounded,
            t.spendingEarlier,
            -1,
            true,
            'spending-earlier',
          ),
          Text(
            words,
            key: const ValueKey('spending-span'),
            style: onest(14, weight: 500),
          ),
          arrow(
            Icons.chevron_right_rounded,
            t.spendingLater,
            1,
            later,
            'spending-later',
          ),
          const SizedBox(width: 12),
        ],
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: Mid.rule),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (kind, label) in [
                  (SpendingSpanKind.month, t.spendingMonth),
                  (SpendingSpanKind.quarter, t.spendingQuarter),
                  (SpendingSpanKind.year, t.spendingYear),
                  (SpendingSpanKind.custom, t.spendingCustom),
                ])
                  _SpendingChip(
                    key: ValueKey('spending-kind-${kind.name}'),
                    label: label,
                    chosen: _k.kind == kind,
                    onTap: () => _pick(kind),
                  ),
              ],
            ),
          ),
        ),
      ],
    );

    final custom = _k.kind != SpendingSpanKind.custom
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(t.spendingFrom, style: onest(13, color: Mid.ink2)),
                const SizedBox(width: 8),
                SizedBox(
                  width: 140,
                  height: 32,
                  child: DateField(
                    key: const ValueKey('spending-from'),
                    controller: _fromText,
                    focusNode: _fromFocus,
                    today: today,
                    allowFuture: false,
                    small: true,
                    wanted: _fromBad,
                    onSubmitted: () {
                      _typed();
                      _toFocus.requestFocus();
                    },
                    onPicked: () {
                      _typed();
                      _toFocus.requestFocus();
                    },
                  ),
                ),
                const SizedBox(width: 14),
                Text(t.spendingTo, style: onest(13, color: Mid.ink2)),
                const SizedBox(width: 8),
                SizedBox(
                  width: 140,
                  height: 32,
                  child: DateField(
                    key: const ValueKey('spending-to'),
                    controller: _toText,
                    focusNode: _toFocus,
                    today: today,
                    allowFuture: false,
                    small: true,
                    wanted: _toBad,
                    onSubmitted: _typed,
                    onPicked: _typed,
                  ),
                ),
              ],
            ),
          );

    final head = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (shown != null) ...[
          Hoverable(
            key: const ValueKey('spending-all'),
            onTap: () => _open(null),
            builder: (hover) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.arrow_back_rounded,
                  size: 16,
                  color: hover ? Mid.blue : Mid.ink2,
                ),
                const SizedBox(width: 4),
                Text(
                  t.spendingAll,
                  style: onest(13.5, color: hover ? Mid.blue : Mid.ink2),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
        ],
        Flexible(
          child: Text(
            shown?.name ?? t.ledgerSectionSpending,
            key: const ValueKey('spending-title'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: onest(22, weight: 600, letterSpacing: -0.3),
          ),
        ),
        const SizedBox(width: 16),
        views,
        const Spacer(),
        chooser,
      ],
    );

    final List<Widget> body;
    if (shown != null) {
      body = [
        if (pie)
          _CategoryPiePanel(
            spending: shown,
            words: words,
            onShowRows: () => widget.onShowRows(shown.id, rowsSpan),
          )
        else
          _CategorySpendingPanel(
            spending: shown,
            words: words,
            onShowRows: () => widget.onShowRows(shown.id, rowsSpan),
          ),
      ];
    } else {
      final pools = spendingOf(
        data,
        start: span.start,
        end: span.end,
        today: today,
      );
      final overTime = time
          ? spendingOverTime(
              data,
              start: span.start,
              end: span.end,
              today: today,
            )
          : null;
      body = pools.isEmpty
          ? [
              _SpendingPanel(
                child: Text(
                  t.spendingNothing(words),
                  key: const ValueKey('spending-nothing'),
                  style: onest(13.5, color: Mid.ink2),
                ),
              ),
            ]
          : [
              for (final (i, p) in pools.indexed) ...[
                if (i > 0) const SizedBox(height: 14),
                if (pie)
                  _SpendingPiePanel(
                    pool: p,
                    words: words,
                    onOpen: _open,
                    onLoose: () => widget.onShowRows(null, rowsSpan),
                  )
                else
                  _SpendingBarsPanel(
                    pool: p,
                    words: words,
                    onOpen: _open,
                    onLoose: () => widget.onShowRows(null, rowsSpan),
                    time: overTime == null ? null : overTime[p.currency],
                  ),
              ],
            ];
    }

    // Before the budget's first day Budget counts money out unevenly, so
    // the figures start that day, and the page says so (#704 reviews).
    final began = spendingFrom(data);
    final note = began != null && span.start.isBefore(began)
        ? Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              t.spendingBeganNote(fullDate(began)),
              key: const ValueKey('spending-began'),
              style: onest(13, color: Mid.ink2),
            ),
          )
        : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 28),
      children: [
        SizedBox(height: 36, child: head),
        ?custom,
        ?note,
        const SizedBox(height: 16),
        ...body,
      ],
    );
  }
}

/// One of Month, 3 months, Year, Custom…: the one shown is filled.
class _SpendingChip extends StatelessWidget {
  const _SpendingChip({
    super.key,
    required this.label,
    required this.chosen,
    required this.onTap,
  });
  final String label;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Hoverable(
    onTap: onTap,
    builder: (hover) => DecoratedBox(
      decoration: BoxDecoration(
        color: chosen
            ? Mid.blue
            : hover
            ? Mid.hover
            : null,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        child: Text(
          label,
          style: onest(
            12.5,
            weight: chosen ? 600 : 400,
            color: chosen ? Mid.onAccent : Mid.ink2,
          ),
        ),
      ),
    ),
  );
}

class _SpendingPanel extends StatelessWidget {
  const _SpendingPanel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(24, 20, 24, 18),
    decoration: BoxDecoration(
      color: Mid.panel,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Mid.rule),
    ),
    child: child,
  );
}

/// What was spent, a figure as Budget's Spent column shows it: no sign,
/// and a plus where more came back than went.
Widget _spentMoney(
  int amount,
  Currency currency, {
  double size = 13.5,
  int weight = 400,
  Color? color,
}) => Money(
  amount.abs(),
  sign: amount < 0 ? MoneySign.plusForPositive : MoneySign.none,
  currency: currency,
  size: size,
  weight: weight,
  color: color,
);

/// Every category that spent in one currency, most first, each a bar as
/// long as its share of the largest, then the money with no category yet.
class _SpendingBarsPanel extends StatelessWidget {
  const _SpendingBarsPanel({
    required this.pool,
    required this.words,
    required this.onOpen,
    required this.onLoose,
    this.time,
  });
  final SpendingPool pool;
  final String words;

  /// Over time: the span's weeks or months as columns over the list.
  final List<SpendingTime>? time;

  /// A category, and the currency when it isn't the category's own.
  final void Function(int id, Currency? currency) onOpen;
  final VoidCallback onLoose;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final c = pool.currency, total = pool.total;
    final largest = pool.largest;
    double share(int amount) =>
        largest <= 0 || amount <= 0 ? 0 : amount / largest;
    // A share too small to round to 1% isn't nothing: it says so.
    String percent(int amount) {
      if (total <= 0 || amount <= 0) return '';
      final p = (amount * 100 / total).round();
      return p == 0 ? '<1%' : '$p%';
    }

    var savedTop = 0;
    for (final l in pool.saved) {
      if (l.amount > savedTop) savedTop = l.amount;
    }
    Widget line(SpendingLine l, double share) => _SpendingBarRow(
      key: ValueKey(
        'spending-line-${l.id}${l.otherCurrency ? '-${c.code}' : ''}',
      ),
      name: l.name,
      amount: l.amount,
      currency: c,
      share: share,
      percent: percent(l.amount),
      onTap: () => onOpen(l.id, l.otherCurrency ? c : null),
    );

    return _SpendingPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.spendingSpentIn(words), style: onest(13.5, color: Mid.ink2)),
          const SizedBox(height: 2),
          _spentMoney(total, c, size: 28, weight: 600),
          if (time case final cuts? when cuts.isNotEmpty) ...[
            const SizedBox(height: 18),
            SpendingColumns(
              key: ValueKey('spending-time-${c.code}'),
              columns: [
                for (final k in cuts)
                  TimeColumn(
                    label: spendingCutName(t, k.start, k.end, k.byMonth),
                    everyday: k.everyday,
                    saved: k.saved,
                  ),
              ],
              figure: (n) => formatMoney(n, showCents: false, currency: c),
            ),
            if (cuts.length > 1) ...[
              const SizedBox(height: 8),
              Text(
                (cuts.first.byMonth
                    ? t.spendingAverageMonth
                    : t.spendingAverageWeek)(
                  formatMoney(
                    cuts.fold(0, (n, k) => n + k.total) ~/ cuts.length,
                    showCents: false,
                    currency: c,
                  ),
                ),
                key: ValueKey('spending-average-${c.code}'),
                style: onest(13, color: Mid.ink2),
              ),
            ],
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 14),
          for (final l in pool.lines) line(l, share(l.amount)),
          if (pool.loose != 0) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Divider(height: 1, color: Mid.rule),
            ),
            _SpendingBarRow(
              key: ValueKey('spending-loose-${c.code}'),
              name: t.spendingLoose,
              amount: pool.loose,
              currency: c,
              share: share(pool.loose),
              percent: percent(pool.loose),
              quiet: true,
              // Only while its figure is exactly the Not categorized tab's
              // money out: rows in a deleted category, or in a category's
              // other currency, aren't there to show.
              onTap: pool.looseIsUncategorized ? onLoose : null,
            ),
          ],
          // Out of savings, under a heading of its own and on its own
          // scale: a hospital bill doesn't shrink the groceries (owner,
          // 2026-12-02).
          if (pool.saved.isNotEmpty) ...[
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 4),
              child: Text(
                t.spendingFromSavings,
                key: ValueKey('spending-saved-${c.code}'),
                style: onest(13.5, weight: 600, color: Mid.ink2),
              ),
            ),
            for (final l in pool.saved)
              line(l, savedTop <= 0 || l.amount <= 0 ? 0 : l.amount / savedTop),
          ],
        ],
      ),
    );
  }
}

class _SpendingBarRow extends StatelessWidget {
  const _SpendingBarRow({
    super.key,
    required this.name,
    required this.amount,
    required this.currency,
    required this.share,
    required this.percent,
    required this.onTap,
    this.quiet = false,
  });
  final String name;
  final int amount;
  final Currency currency;
  final double share;
  final String percent;
  final VoidCallback? onTap;

  /// The money with no category: its name in the quieter ink.
  final bool quiet;

  @override
  Widget build(BuildContext context) => Hoverable(
    onTap: onTap,
    builder: (hover) => Container(
      height: 36,
      decoration: BoxDecoration(
        color: hover && onTap != null ? Mid.hover : null,
        borderRadius: BorderRadius.circular(6),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          SizedBox(
            width: 210,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: onest(
                14,
                color: hover && onTap != null
                    ? Mid.blue
                    : (quiet ? Mid.ink2 : Mid.ink),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: _SpendingBar(share: share)),
          const SizedBox(width: 16),
          SizedBox(
            width: 130,
            child: Align(
              alignment: Alignment.centerRight,
              child: _spentMoney(amount, currency, size: 14),
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(
              percent,
              textAlign: TextAlign.right,
              style: onest(13, color: Mid.ink3, tabular: true),
            ),
          ),
        ],
      ),
    ),
  );
}

/// An outlined capsule filled from the left to [share]: Budget's bar, in
/// one color, since here its length is all it says.
class _SpendingBar extends StatelessWidget {
  const _SpendingBar({required this.share});
  final double share;

  @override
  Widget build(BuildContext context) => Container(
    height: 14,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(7),
      border: Border.all(color: Mid.blue.withValues(alpha: 0.55), width: 1.2),
    ),
    padding: const EdgeInsets.all(2),
    alignment: Alignment.centerLeft,
    child: FractionallySizedBox(
      widthFactor: share.clamp(0.0, 1.0),
      heightFactor: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Mid.blue,
          borderRadius: BorderRadius.circular(5),
        ),
      ),
    ),
  );
}

/// One category over the span: what it spent, what was assigned to it, a
/// column for each week or month, and who it went to.
class _CategorySpendingPanel extends StatelessWidget {
  const _CategorySpendingPanel({
    required this.spending,
    required this.words,
    required this.onShowRows,
  });
  final CategorySpending spending;
  final String words;
  final VoidCallback onShowRows;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final s = spending, c = s.currency;
    var top = 0;
    for (final p in s.parts) {
      if (p.amount > top) top = p.amount;
    }
    const chart = 170.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SpendingPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.spendingOnIn(s.name, words),
                style: onest(13.5, color: Mid.ink2),
              ),
              const SizedBox(height: 2),
              _spentMoney(s.amount, c, size: 28, weight: 600),
              if (s.assigned != 0) ...[
                const SizedBox(height: 4),
                Text(
                  t.spendingAssigned(
                    formatMoney(s.assigned, currency: c),
                    words,
                  ),
                  key: const ValueKey('spending-assigned'),
                  style: onest(13, color: Mid.ink2),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                height: chart + 22,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (i, p) in s.parts.indexed) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          key: ValueKey('spending-part-$i'),
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (p.amount != 0)
                              _spentMoney(
                                p.amount,
                                c,
                                size: 11.5,
                                color: Mid.ink2,
                              ),
                            const SizedBox(height: 4),
                            Container(
                              constraints: const BoxConstraints(maxWidth: 72),
                              height: top <= 0 || p.amount <= 0
                                  ? 0
                                  : (p.amount / top * chart).clamp(2.0, chart),
                              decoration: BoxDecoration(
                                color: Mid.blue,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Divider(height: 1, color: Mid.rule),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final (i, p) in s.parts.indexed) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        spendingPartName(t, p),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: onest(12, color: Mid.ink3),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _SpendingPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.spendingWhere, style: onest(14, weight: 600)),
              const SizedBox(height: 8),
              // A payee's amount close enough to its name to be read as
              // its own across the line.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final p in s.payees)
                      SizedBox(
                        height: 30,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                p.name ??
                                    (p.cards
                                        ? t.spendingCardPayments
                                        : t.spendingNoPayee),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: onest(
                                  13.5,
                                  color: p.name == null && !p.cards
                                      ? Mid.ink2
                                      : Mid.ink,
                                ),
                              ),
                            ),
                            _spentMoney(p.amount, c),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (s.rows > 0) ...[
                const SizedBox(height: 8),
                Hoverable(
                  key: const ValueKey('spending-rows'),
                  onTap: onShowRows,
                  builder: (hover) => Text(
                    t.spendingShowRows(s.rows),
                    style: onest(13.5, color: Mid.blue).copyWith(
                      decoration: hover ? TextDecoration.underline : null,
                      decorationColor: Mid.blue,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// A line of the pie's list: its slice's color, name, amount and share; a
/// line with no slice (a category inside Everything else, savings) has an
/// empty spot where the color is.
class _PieLegendRow extends StatelessWidget {
  const _PieLegendRow({
    super.key,
    required this.name,
    required this.amount,
    required this.currency,
    required this.percent,
    this.color,
    this.onTap,
    this.open,
    this.quiet = false,
    this.indent = false,
  });
  final String name;
  final int amount;
  final Currency currency;
  final String percent;
  final Color? color;
  final VoidCallback? onTap;

  /// Everything else: null for any other line; else whether it's open.
  final bool? open;
  final bool quiet;
  final bool indent;

  @override
  Widget build(BuildContext context) => Hoverable(
    onTap: onTap,
    builder: (hover) => Container(
      height: 34,
      decoration: BoxDecoration(
        color: hover && onTap != null ? Mid.hover : null,
        borderRadius: BorderRadius.circular(6),
      ),
      padding: EdgeInsets.only(left: indent ? 30 : 8, right: 8),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: color == null
                ? null
                : Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
          ),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: onest(
                14,
                color: hover && onTap != null
                    ? Mid.blue
                    : (quiet ? Mid.ink2 : Mid.ink),
              ),
            ),
          ),
          if (open != null)
            Icon(
              open! ? Icons.expand_less_rounded : Icons.expand_more_rounded,
              size: 18,
              color: Mid.ink3,
            ),
          const SizedBox(width: 12),
          _spentMoney(amount, currency, size: 14),
          SizedBox(
            width: 52,
            child: Text(
              percent,
              textAlign: TextAlign.right,
              style: onest(13, color: Mid.ink3, tabular: true),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A share of [total] as a person says it: "<1%" where it rounds to none.
String _shareOf(int amount, int total) {
  if (total <= 0 || amount <= 0) return '';
  final p = (amount * 100 / total).round();
  return p == 0 ? '<1%' : '$p%';
}

/// Every category that spent in one currency as a pie (#704): the five
/// biggest a slice each, the rest together (a click on their line shows
/// each), the money with no category grey, and what came out of savings
/// listed under it with no slice, set apart (owner, 2026-12-02).
class _SpendingPiePanel extends StatefulWidget {
  const _SpendingPiePanel({
    required this.pool,
    required this.words,
    required this.onOpen,
    required this.onLoose,
  });
  final SpendingPool pool;
  final String words;
  final void Function(int id, Currency? currency) onOpen;
  final VoidCallback onLoose;

  @override
  State<_SpendingPiePanel> createState() => _SpendingPiePanelState();
}

class _SpendingPiePanelState extends State<_SpendingPiePanel> {
  bool _more = false;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final pool = widget.pool, c = pool.currency, total = pool.total;
    final (:top, :rest) = pieOf(pool.lines, (l) => l.amount);
    final colors = donutColors();
    final restSum = rest.fold(0, (s, l) => s + l.amount);
    void open(SpendingLine l) =>
        widget.onOpen(l.id, l.otherCurrency ? c : null);
    String key(SpendingLine l) =>
        'spending-line-${l.id}${l.otherCurrency ? '-${c.code}' : ''}';
    void toggle() => setState(() => _more = !_more);
    final loose = pool.looseIsUncategorized ? widget.onLoose : null;
    final slices = [
      for (final (i, l) in top.indexed)
        DonutSlice(amount: l.amount, color: colors[i], onTap: () => open(l)),
      if (restSum > 0)
        DonutSlice(amount: restSum, color: donutRestColor(), onTap: toggle),
      if (pool.loose > 0)
        DonutSlice(amount: pool.loose, color: donutLooseColor(), onTap: loose),
    ];
    return _SpendingPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.spendingSpentIn(widget.words),
            style: onest(13.5, color: Mid.ink2),
          ),
          const SizedBox(height: 2),
          _spentMoney(total, c, size: 28, weight: 600),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SpendingDonut(
                key: ValueKey('spending-pie-${c.code}'),
                slices: slices,
                size: 230,
              ),
              const SizedBox(width: 36),
              // An amount close enough to its name to be read as its own.
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, l) in top.indexed)
                        _PieLegendRow(
                          key: ValueKey(key(l)),
                          name: l.name,
                          amount: l.amount,
                          currency: c,
                          percent: _shareOf(l.amount, total),
                          color: colors[i],
                          onTap: () => open(l),
                        ),
                      if (rest.isNotEmpty) ...[
                        _PieLegendRow(
                          key: ValueKey('spending-rest-${c.code}'),
                          name: t.spendingEverythingElse(rest.length),
                          amount: restSum,
                          currency: c,
                          percent: _shareOf(restSum, total),
                          color: donutRestColor(),
                          open: _more,
                          onTap: toggle,
                        ),
                        if (_more)
                          for (final l in rest)
                            _PieLegendRow(
                              key: ValueKey(key(l)),
                              name: l.name,
                              amount: l.amount,
                              currency: c,
                              percent: _shareOf(l.amount, total),
                              indent: true,
                              onTap: () => open(l),
                            ),
                      ],
                      if (pool.loose != 0)
                        _PieLegendRow(
                          key: ValueKey('spending-loose-${c.code}'),
                          name: t.spendingLoose,
                          amount: pool.loose,
                          currency: c,
                          percent: _shareOf(pool.loose, total),
                          color: donutLooseColor(),
                          quiet: true,
                          onTap: loose,
                        ),
                      if (pool.saved.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.only(left: 8, bottom: 4),
                          child: Text(
                            t.spendingFromSavings,
                            key: ValueKey('spending-saved-${c.code}'),
                            style: onest(13.5, weight: 600, color: Mid.ink2),
                          ),
                        ),
                        for (final l in pool.saved)
                          _PieLegendRow(
                            key: ValueKey(key(l)),
                            name: l.name,
                            amount: l.amount,
                            currency: c,
                            percent: _shareOf(l.amount, total),
                            onTap: () => open(l),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One category over the span as a pie of who its money went to (#704,
/// sketch B): the five biggest payees a slice each, the rest together.
class _CategoryPiePanel extends StatefulWidget {
  const _CategoryPiePanel({
    required this.spending,
    required this.words,
    required this.onShowRows,
  });
  final CategorySpending spending;
  final String words;
  final VoidCallback onShowRows;

  @override
  State<_CategoryPiePanel> createState() => _CategoryPiePanelState();
}

class _CategoryPiePanelState extends State<_CategoryPiePanel> {
  bool _more = false;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final s = widget.spending, c = s.currency;
    final (:top, :rest) = pieOf(s.payees, (p) => p.amount);
    final colors = donutColors();
    final restSum = rest.fold(0, (n, p) => n + p.amount);
    String nameOf(SpendingPayee p) =>
        p.name ?? (p.cards ? t.spendingCardPayments : t.spendingNoPayee);
    void toggle() => setState(() => _more = !_more);
    final total = s.amount;
    return _SpendingPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.spendingOnIn(s.name, widget.words),
            style: onest(13.5, color: Mid.ink2),
          ),
          const SizedBox(height: 2),
          _spentMoney(s.amount, c, size: 28, weight: 600),
          if (s.assigned != 0) ...[
            const SizedBox(height: 4),
            Text(
              t.spendingAssigned(
                formatMoney(s.assigned, currency: c),
                widget.words,
              ),
              key: const ValueKey('spending-assigned'),
              style: onest(13, color: Mid.ink2),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SpendingDonut(
                key: const ValueKey('spending-payee-pie'),
                slices: [
                  for (final (i, p) in top.indexed)
                    DonutSlice(amount: p.amount, color: colors[i]),
                  if (restSum > 0)
                    DonutSlice(
                      amount: restSum,
                      color: donutRestColor(),
                      onTap: toggle,
                    ),
                ],
                size: 230,
              ),
              const SizedBox(width: 36),
              // An amount close enough to its name to be read as its own.
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 8, bottom: 4),
                        child: Text(
                          t.spendingWhere,
                          style: onest(14, weight: 600),
                        ),
                      ),
                      for (final (i, p) in top.indexed)
                        _PieLegendRow(
                          name: nameOf(p),
                          amount: p.amount,
                          currency: c,
                          percent: _shareOf(p.amount, total),
                          color: colors[i],
                          quiet: p.name == null && !p.cards,
                        ),
                      if (rest.isNotEmpty) ...[
                        _PieLegendRow(
                          key: const ValueKey('spending-payees-rest'),
                          name: t.spendingEveryoneElse(rest.length),
                          amount: restSum,
                          currency: c,
                          percent: _shareOf(restSum, total),
                          color: donutRestColor(),
                          open: _more,
                          onTap: toggle,
                        ),
                        if (_more)
                          for (final p in rest)
                            _PieLegendRow(
                              name: nameOf(p),
                              amount: p.amount,
                              currency: c,
                              percent: _shareOf(p.amount, total),
                              indent: true,
                              quiet: p.name == null && !p.cards,
                            ),
                      ],
                      if (s.rows > 0) ...[
                        const SizedBox(height: 10),
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Hoverable(
                            key: const ValueKey('spending-rows'),
                            onTap: widget.onShowRows,
                            builder: (hover) => Text(
                              t.spendingShowRows(s.rows),
                              style: onest(13.5, color: Mid.blue).copyWith(
                                decoration: hover
                                    ? TextDecoration.underline
                                    : null,
                                decorationColor: Mid.blue,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
