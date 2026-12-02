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
                  const SizedBox(height: 8),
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
                        p.saved.fold(0, (m, x) => x.amount > m ? x.amount : m),
                      ),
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
    onTap: () => unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _CategorySpendingPage(
            store: widget.store,
            now: widget.now,
            category: l.id,
            currency: l.otherCurrency ? p.currency : null,
            span: _span.copy(),
          ),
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
  });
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
              ),
            ),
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
      ),
    );
  }
}
