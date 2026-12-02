part of 'phone_app.dart';

// The phone's Spending page (#704; ADR 0004 "The Spending page"): the
// computer's, at phone size. Every category that spent in the span, most
// first, each a name and amount over a bar; a tap opens the category on a
// page of its own, its weeks or months as columns and who its money went
// to. Opened from Accounts and from the line under Budget's sum. The
// figures are the computer's (`spendingOf` in `domain/spending.dart`).

/// [days]: open on these days, as Custom… (a pay period, from the line
/// under Budget's sum when the budget is by paycheck); null: this month.
Future<void> _openSpending(
  BuildContext context, {
  required PhoneStore store,
  required DateTime Function() now,
  ({DateTime start, DateTime end})? days,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => _SpendingPage(store: store, now: now, days: days),
  ),
);

/// The span a Spending page shows, handed on to a category's page so it
/// opens on the same one.
class _PhoneSpan {
  _PhoneSpan(this.anchor);
  SpendingSpanKind kind = SpendingSpanKind.month;
  DateTime anchor;
  DateTime? from, to;

  _PhoneSpan copy() => _PhoneSpan(anchor)
    ..kind = kind
    ..from = from
    ..to = to;

  ({DateTime start, DateTime end}) get span =>
      spendingSpan(kind, anchor, from: from, to: to);
}

/// The span's name with an arrow either side, and Month, 3 months, Year,
/// Custom… under it. Custom… asks for the two days in the phone's own
/// calendar.
class _SpanBar extends StatelessWidget {
  const _SpanBar({
    required this.span,
    required this.today,
    required this.onChanged,
  });
  final _PhoneSpan span;
  final DateTime today;
  final VoidCallback onChanged;

  void _move(int by) {
    final s = span.span;
    if (span.kind == SpendingSpanKind.custom) {
      final moved = spendingShift(s.start, s.end, by);
      span.from = moved.start;
      span.to = moved.end;
    } else {
      final months = switch (span.kind) {
        SpendingSpanKind.quarter => 3,
        SpendingSpanKind.year => 12,
        _ => 1,
      };
      span.anchor = DateTime(s.end.year, s.end.month + by * months, 1);
    }
    onChanged();
  }

  Future<void> _pick(BuildContext context, SpendingSpanKind kind) async {
    if (kind == SpendingSpanKind.custom) {
      final s = span.span;
      final last = dateOnly(today);
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(last.year - 10),
        lastDate: last,
        initialDateRange: DateTimeRange(
          start: s.start.isAfter(last) ? last : s.start,
          end: s.end.isAfter(last) ? last : s.end,
        ),
      );
      if (picked == null) return;
      span.from = picked.start;
      span.to = picked.end;
    } else if (span.kind == SpendingSpanKind.custom) {
      span.anchor = span.span.end;
    }
    span.kind = kind;
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final s = span.span;
    final later = s.end.isBefore(dateOnly(today));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              key: const ValueKey('spending-earlier'),
              tooltip: t.spendingEarlier,
              onPressed: () => _move(-1),
              icon: const Icon(Icons.chevron_left_rounded),
              color: Mid.ink2,
            ),
            Expanded(
              child: Text(
                spendingSpanWords(t, span.kind, s),
                key: const ValueKey('spending-span'),
                textAlign: TextAlign.center,
                style: onest(16, weight: 600),
              ),
            ),
            IconButton(
              key: const ValueKey('spending-later'),
              tooltip: t.spendingLater,
              onPressed: later ? () => _move(1) : null,
              icon: const Icon(Icons.chevron_right_rounded),
              color: Mid.ink2,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final (kind, label) in [
              (SpendingSpanKind.month, t.spendingMonth),
              (SpendingSpanKind.quarter, t.spendingQuarter),
              (SpendingSpanKind.year, t.spendingYear),
              (SpendingSpanKind.custom, t.spendingCustom),
            ])
              ChoiceChip(
                key: ValueKey('spending-kind-${kind.name}'),
                label: Text(label),
                selected: span.kind == kind,
                showCheckmark: false,
                onSelected: (_) => unawaited(_pick(context, kind)),
                labelStyle: onest(
                  14,
                  weight: span.kind == kind ? 600 : 400,
                  color: span.kind == kind ? Mid.onAccent : Mid.ink2,
                ),
                selectedColor: Mid.blue,
                backgroundColor: Mid.card,
                side: BorderSide(color: Mid.rule),
                materialTapTargetSize: MaterialTapTargetSize.padded,
              ),
          ],
        ),
      ],
    );
  }
}

/// Under the span when it reaches back before the budget's first day,
/// where the figures start (#704 reviews).
Widget? _beganNote(BuildContext context, LedgerData? data, DateTime start) {
  final began = data == null ? null : spendingFrom(data);
  if (began == null || !start.isBefore(began)) return null;
  return Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Text(
      context.t.spendingBeganNote(fullDate(began)),
      key: const ValueKey('spending-began'),
      style: onest(14, color: Mid.ink2),
    ),
  );
}

Widget _phoneSpent(
  int amount,
  Currency currency, {
  double size = 15,
  int weight = 500,
  Color? color,
}) => Money(
  amount.abs(),
  sign: amount < 0 ? MoneySign.plusForPositive : MoneySign.none,
  currency: currency,
  size: size,
  weight: weight,
  color: color,
);

class _SpendingCard extends StatelessWidget {
  const _SpendingCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
    decoration: BoxDecoration(
      color: Mid.card,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Mid.rule),
    ),
    child: child,
  );
}

class _SpendingPage extends StatefulWidget {
  const _SpendingPage({required this.store, required this.now, this.days});
  final PhoneStore store;
  final DateTime Function() now;
  final ({DateTime start, DateTime end})? days;

  @override
  State<_SpendingPage> createState() => _SpendingPageState();
}

class _SpendingPageState extends State<_SpendingPage> {
  late final _span = switch (widget.days) {
    final d? =>
      _PhoneSpan(d.end)
        ..kind = SpendingSpanKind.custom
        ..from = d.start
        ..to = d.end,
    null => _PhoneSpan(widget.now()),
  };

  /// The view just picked, until the setting written comes back.
  String? _viewHere;

  /// Bars, Pie or Over time, the one this phone showed last (#704): the
  /// phone's own setting, as its open budget is.
  String get _shown => switch (_viewHere ??
      widget.store.snapshot.data?.prefs[SyncKeys.reportsView]) {
    'pie' => 'pie',
    'time' => 'time',
    _ => 'bars',
  };

  bool get _pie => _shown == 'pie';

  void _view(String view) {
    setState(() => _viewHere = view);
    unawaited(
      widget.store
          .actRow(PhoneSetPrefs({SyncKeys.reportsView: view}))
          .then(
            (_) {},
            onError: (Object e) {
              debugPrint('Keeping the Reports view on the phone failed: $e');
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) => _page(context),
  );

  Widget _page(BuildContext context) {
    final t = context.t;
    final today = widget.now();
    final data = widget.store.snapshot.data;
    final s = _span.span;
    final pie = _pie, time = _shown == 'time';
    final overTime = time && data != null
        ? spendingOverTime(data, start: s.start, end: s.end, today: today)
        : const <Currency, List<SpendingTime>>{};
    final words = spendingSpanWords(t, _span.kind, s);
    final pools = data == null
        ? const <SpendingPool>[]
        : spendingOf(data, start: s.start, end: s.end, today: today);
    return Scaffold(
      backgroundColor: Mid.ground,
      appBar: AppBar(
        backgroundColor: Mid.ground,
        foregroundColor: Mid.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(t.ledgerSectionSpending, style: onest(20, weight: 600)),
      ),
      body: ListView(
        key: const ValueKey('spending-page'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          _ViewSwitch(view: _shown, onPick: _view),
          const SizedBox(height: 4),
          _SpanBar(span: _span, today: today, onChanged: () => setState(() {})),
          ?_beganNote(context, data, s.start),
          const SizedBox(height: 14),
          if (pools.isEmpty)
            _SpendingCard(
              child: Text(
                t.spendingNothing(words),
                key: const ValueKey('spending-nothing'),
                style: onest(15, color: Mid.ink2),
              ),
            ),
          for (final (i, p) in pools.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            _SpendingCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    t.spendingSpentIn(words),
                    style: onest(14, color: Mid.ink2),
                  ),
                  _phoneSpent(p.total, p.currency, size: 26, weight: 600),
                  if (overTime[p.currency] case final cuts?
                      when cuts.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    SpendingColumns(
                      key: ValueKey('spending-time-${p.currency.code}'),
                      small: true,
                      gap: 6,
                      height: 140,
                      columns: [
                        for (final k in cuts)
                          TimeColumn(
                            label: spendingCutName(
                              t,
                              k.start,
                              k.end,
                              k.byMonth,
                            ),
                            everyday: k.everyday,
                            saved: k.saved,
                          ),
                      ],
                      figure: (n) => formatMoney(
                        n,
                        showCents: false,
                        currency: p.currency,
                      ),
                    ),
                    if (cuts.length > 1)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          (cuts.first.byMonth
                              ? t.spendingAverageMonth
                              : t.spendingAverageWeek)(
                            formatMoney(
                              cuts.fold(0, (n, k) => n + k.total) ~/
                                  cuts.length,
                              showCents: false,
                              currency: p.currency,
                            ),
                          ),
                          key: ValueKey('spending-average-${p.currency.code}'),
                          style: onest(14, color: Mid.ink2),
                        ),
                      ),
                  ],
                  const SizedBox(height: 8),
                  if (pie)
                    _PhonePie(pool: p, onOpen: (l) => _openLine(p, l))
                  else ...[
                    for (final l in p.lines) line(p, l, p.largest),
                    if (p.loose != 0)
                      _SpendingLineTile(
                        key: ValueKey('spending-loose-${p.currency.code}'),
                        name: t.spendingLoose,
                        amount: p.loose,
                        currency: p.currency,
                        share: p.largest <= 0 || p.loose <= 0
                            ? 0
                            : p.loose / p.largest,
                        quiet: true,
                      ),
                    // Out of savings, apart and on its own scale (owner,
                    // 2026-12-02).
                    if (p.saved.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        t.spendingFromSavings,
                        key: ValueKey('spending-saved-${p.currency.code}'),
                        style: onest(14, weight: 600, color: Mid.ink2),
                      ),
                      for (final l in p.saved)
                        line(
                          p,
                          l,
                          p.saved.fold(
                            0,
                            (m, x) => x.amount > m ? x.amount : m,
                          ),
                        ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// A category's tile, its bar as long as its share of [top]; a tap opens
  /// it on a page of its own, in this list's currency.
  Widget line(SpendingPool p, SpendingLine l, int top) => _SpendingLineTile(
    key: ValueKey(
      'spending-line-${l.id}${l.otherCurrency ? '-${p.currency.code}' : ''}',
    ),
    name: l.name,
    amount: l.amount,
    currency: p.currency,
    share: top <= 0 || l.amount <= 0 ? 0 : l.amount / top,
    onTap: () => _openLine(p, l),
  );

  /// Category [l] on a page of its own, in [p]'s currency, on this span
  /// and in this view.
  void _openLine(SpendingPool p, SpendingLine l) => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _CategorySpendingPage(
          store: widget.store,
          now: widget.now,
          category: l.id,
          currency: l.otherCurrency ? p.currency : null,
          span: _span.copy(),
          pie: _pie,
        ),
      ),
    ),
  );
}

/// A category's name and what it spent on one line, its bar under them.
class _SpendingLineTile extends StatelessWidget {
  const _SpendingLineTile({
    super.key,
    required this.name,
    required this.amount,
    required this.currency,
    required this.share,
    this.onTap,
    this.quiet = false,
  });
  final String name;
  final int amount;
  final Currency currency;
  final double share;
  final VoidCallback? onTap;
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final tile = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: onest(15, color: quiet ? Mid.ink2 : Mid.ink),
                ),
              ),
              const SizedBox(width: 8),
              _phoneSpent(amount, currency),
              if (onTap != null)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text('›', style: onest(20, color: Mid.ink3)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            height: 12,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: Mid.blue.withValues(alpha: 0.55),
                width: 1.2,
              ),
            ),
            padding: const EdgeInsets.all(2),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: share.clamp(0.0, 1.0),
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Mid.blue,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return onTap == null
        ? tile
        : InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: tile,
            ),
          );
  }
}

/// One category over the span, a page of its own.
class _CategorySpendingPage extends StatefulWidget {
  const _CategorySpendingPage({
    required this.store,
    required this.now,
    required this.category,
    required this.span,
    this.currency,
    this.pie = false,
  });

  /// Its payees as a pie, as the page it was opened from shows Pie.
  final bool pie;
  final PhoneStore store;
  final DateTime Function() now;
  final int category;

  /// Its rows in this currency, not its own; null: its own currency's.
  final Currency? currency;
  final _PhoneSpan span;

  @override
  State<_CategorySpendingPage> createState() => _CategorySpendingPageState();
}

class _CategorySpendingPageState extends State<_CategorySpendingPage> {
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.store,
    builder: (context, _) => _page(context),
  );

  Widget _page(BuildContext context) {
    final t = context.t;
    final today = widget.now();
    final data = widget.store.snapshot.data;
    final span = widget.span;
    final s = span.span;
    final words = spendingSpanWords(t, span.kind, s);
    final c = data == null
        ? null
        : categorySpendingOf(
            data,
            widget.category,
            start: s.start,
            end: s.end,
            today: today,
            currency: widget.currency,
          );
    var top = 0;
    for (final p in c?.parts ?? const <SpendingPart>[]) {
      if (p.amount > top) top = p.amount;
    }
    const chart = 140.0;
    return Scaffold(
      backgroundColor: Mid.ground,
      appBar: AppBar(
        backgroundColor: Mid.ground,
        foregroundColor: Mid.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          c?.name ?? t.ledgerSectionSpending,
          key: const ValueKey('spending-title'),
          style: onest(20, weight: 600),
        ),
      ),
      body: ListView(
        key: const ValueKey('spending-category-page'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          _SpanBar(span: span, today: today, onChanged: () => setState(() {})),
          ?_beganNote(context, data, s.start),
          const SizedBox(height: 14),
          if (c != null) ...[
            _SpendingCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    t.spendingOnIn(c.name, words),
                    style: onest(14, color: Mid.ink2),
                  ),
                  _phoneSpent(c.amount, c.currency, size: 26, weight: 600),
                  if (c.assigned != 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        t.spendingAssigned(
                          formatMoney(c.assigned, currency: c.currency),
                          words,
                        ),
                        key: const ValueKey('spending-assigned'),
                        style: onest(14, color: Mid.ink2),
                      ),
                    ),
                  const SizedBox(height: 16),
                  if (widget.pie)
                    _PhonePayeePie(spending: c)
                  else ...[
                    SizedBox(
                      height: chart + 20,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final (i, p) in c.parts.indexed) ...[
                            if (i > 0) const SizedBox(width: 6),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  // Its figure over it, in whole tugrik: a
                                  // column is read by its height, then this.
                                  if (p.amount != 0)
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        '${p.amount < 0 ? '+' : ''}'
                                        '${formatMoney(p.amount.abs(), showCents: false, currency: c.currency)}',
                                        style: onest(
                                          11,
                                          color: Mid.ink2,
                                          tabular: true,
                                        ),
                                      ),
                                    ),
                                  const SizedBox(height: 3),
                                  Container(
                                    key: ValueKey('spending-part-$i'),
                                    height: top <= 0 || p.amount <= 0
                                        ? 0
                                        : (p.amount / top * chart).clamp(
                                            2.0,
                                            chart,
                                          ),
                                    decoration: BoxDecoration(
                                      color: Mid.blue,
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(3),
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
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        for (final (i, p) in c.parts.indexed) ...[
                          if (i > 0) const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              spendingPartName(t, p),
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.clip,
                              style: onest(11.5, color: Mid.ink3),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (!widget.pie) ...[
              const SizedBox(height: 12),
              _SpendingCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(t.spendingWhere, style: onest(15, weight: 600)),
                    const SizedBox(height: 4),
                    for (final p in c.payees)
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 36),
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
                                  15,
                                  color: p.name == null && !p.cards
                                      ? Mid.ink2
                                      : Mid.ink,
                                ),
                              ),
                            ),
                            _phoneSpent(p.amount, c.currency, weight: 400),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Bars, Pie or Over time, over the span (#704).
class _ViewSwitch extends StatelessWidget {
  const _ViewSwitch({required this.view, required this.onPick});
  final String view;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    Widget chip(String view, String label, bool on) => ChoiceChip(
      key: ValueKey('spending-view-$view'),
      label: Text(label),
      selected: on,
      showCheckmark: false,
      onSelected: (_) {
        if (!on) onPick(view);
      },
      labelStyle: onest(
        14,
        weight: on ? 600 : 400,
        color: on ? Mid.onAccent : Mid.ink2,
      ),
      selectedColor: Mid.blue,
      backgroundColor: Mid.card,
      side: BorderSide(color: Mid.rule),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        chip('bars', t.spendingViewBars, view == 'bars'),
        const SizedBox(width: 8),
        chip('pie', t.spendingViewPie, view == 'pie'),
        const SizedBox(width: 8),
        chip('time', t.spendingViewTime, view == 'time'),
      ],
    );
  }
}

/// A line under the phone's pie: its slice's color, name and amount.
class _PhonePieRow extends StatelessWidget {
  const _PhonePieRow({
    super.key,
    required this.name,
    required this.amount,
    required this.currency,
    this.color,
    this.onTap,
    this.open,
    this.quiet = false,
    this.indent = false,
  });
  final String name;
  final int amount;
  final Currency currency;
  final Color? color;
  final VoidCallback? onTap;
  final bool? open;
  final bool quiet, indent;

  @override
  Widget build(BuildContext context) {
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Padding(
        padding: EdgeInsets.only(left: indent ? 26 : 0),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              child: color == null
                  ? null
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: 14,
                        height: 14,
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
                style: onest(15, color: quiet ? Mid.ink2 : Mid.ink),
              ),
            ),
            const SizedBox(width: 8),
            _phoneSpent(amount, currency),
            if (open != null)
              Icon(
                open! ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                size: 20,
                color: Mid.ink3,
              )
            else if (onTap != null)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Text('›', style: onest(20, color: Mid.ink3)),
              ),
          ],
        ),
      ),
    );
    return onTap == null
        ? row
        : InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: row,
          );
  }
}

/// Every category of one currency as a pie, at phone size: the five
/// biggest a slice each, the rest together and shown from their line, the
/// money with no category grey, savings listed apart with no slice.
class _PhonePie extends StatefulWidget {
  const _PhonePie({required this.pool, required this.onOpen});
  final SpendingPool pool;
  final ValueChanged<SpendingLine> onOpen;

  @override
  State<_PhonePie> createState() => _PhonePieState();
}

class _PhonePieState extends State<_PhonePie> {
  bool _more = false;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final p = widget.pool, c = p.currency;
    final (:top, :rest) = pieOf(p.lines, (l) => l.amount);
    final colors = donutColors();
    final restSum = rest.fold(0, (s, l) => s + l.amount);
    void toggle() => setState(() => _more = !_more);
    String key(SpendingLine l) =>
        'spending-line-${l.id}${l.otherCurrency ? '-${c.code}' : ''}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: SpendingDonut(
            key: ValueKey('spending-pie-${c.code}'),
            size: 200,
            ground: Mid.card,
            slices: [
              for (final (i, l) in top.indexed)
                DonutSlice(
                  amount: l.amount,
                  color: colors[i],
                  onTap: () => widget.onOpen(l),
                ),
              if (restSum > 0)
                DonutSlice(
                  amount: restSum,
                  color: donutRestColor(),
                  onTap: toggle,
                ),
              if (p.loose > 0)
                DonutSlice(amount: p.loose, color: donutLooseColor()),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final (i, l) in top.indexed)
          _PhonePieRow(
            key: ValueKey(key(l)),
            name: l.name,
            amount: l.amount,
            currency: c,
            color: colors[i],
            onTap: () => widget.onOpen(l),
          ),
        if (rest.isNotEmpty) ...[
          _PhonePieRow(
            key: ValueKey('spending-rest-${c.code}'),
            name: t.spendingEverythingElse(rest.length),
            amount: restSum,
            currency: c,
            color: donutRestColor(),
            open: _more,
            onTap: toggle,
          ),
          if (_more)
            for (final l in rest)
              _PhonePieRow(
                key: ValueKey(key(l)),
                name: l.name,
                amount: l.amount,
                currency: c,
                indent: true,
                onTap: () => widget.onOpen(l),
              ),
        ],
        if (p.loose != 0)
          _PhonePieRow(
            key: ValueKey('spending-loose-${c.code}'),
            name: t.spendingLoose,
            amount: p.loose,
            currency: c,
            color: donutLooseColor(),
            quiet: true,
          ),
        if (p.saved.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            t.spendingFromSavings,
            key: ValueKey('spending-saved-${c.code}'),
            style: onest(14, weight: 600, color: Mid.ink2),
          ),
          for (final l in p.saved)
            _PhonePieRow(
              key: ValueKey(key(l)),
              name: l.name,
              amount: l.amount,
              currency: c,
              onTap: () => widget.onOpen(l),
            ),
        ],
      ],
    );
  }
}

/// One category's payees as a pie, at phone size.
class _PhonePayeePie extends StatefulWidget {
  const _PhonePayeePie({required this.spending});
  final CategorySpending spending;

  @override
  State<_PhonePayeePie> createState() => _PhonePayeePieState();
}

class _PhonePayeePieState extends State<_PhonePayeePie> {
  bool _more = false;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final s = widget.spending, c = s.currency;
    final (:top, :rest) = pieOf(s.payees, (p) => p.amount);
    final colors = donutColors();
    final restSum = rest.fold(0, (n, p) => n + p.amount);
    void toggle() => setState(() => _more = !_more);
    String nameOf(SpendingPayee p) =>
        p.name ?? (p.cards ? t.spendingCardPayments : t.spendingNoPayee);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: SpendingDonut(
            key: const ValueKey('spending-payee-pie'),
            size: 200,
            ground: Mid.card,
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
          ),
        ),
        const SizedBox(height: 12),
        Text(t.spendingWhere, style: onest(15, weight: 600)),
        for (final (i, p) in top.indexed)
          _PhonePieRow(
            name: nameOf(p),
            amount: p.amount,
            currency: c,
            color: colors[i],
            quiet: p.name == null && !p.cards,
          ),
        if (rest.isNotEmpty) ...[
          _PhonePieRow(
            key: const ValueKey('spending-payees-rest'),
            name: t.spendingEveryoneElse(rest.length),
            amount: restSum,
            currency: c,
            color: donutRestColor(),
            open: _more,
            onTap: toggle,
          ),
          if (_more)
            for (final p in rest)
              _PhonePieRow(
                name: nameOf(p),
                amount: p.amount,
                currency: c,
                indent: true,
                quiet: p.name == null && !p.cards,
              ),
        ],
      ],
    );
  }
}
