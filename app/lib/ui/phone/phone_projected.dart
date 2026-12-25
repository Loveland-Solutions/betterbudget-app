part of 'phone_app.dart';

// "Projected Balance*" on the phone's Ledger (owner, 2026-12-25; ADR 0004
// "Projected Balance on the phone"): the computer's bars (`forecastBars`,
// `forecast_words.dart`), each lying on a line of its own so its whole
// amount fits beside it. A tap on one opens its sum under it. The whole of
// it collapses to its title, which keeps the warning.

class _ProjectedBars extends StatelessWidget {
  const _ProjectedBars({
    required this.data,
    required this.account,
    required this.bars,
    required this.ahead,
    required this.floor,
    required this.shut,
    required this.open,
    required this.onShut,
    required this.onAhead,
    required this.onBar,
    required this.onRow,
    required this.onWarnUnder,
    required this.maybePaid,
    required this.onAddPay,
  });

  final LedgerData data;
  final AccountInfo account;
  final ForecastBars bars;
  final BarsAhead ahead;

  /// The amount to be warned under (#407); 0 for none.
  final int floor;
  final bool shut;

  /// The days of the bar whose sum is open.
  final ({int account, DateTime from, DateTime to})? open;
  final VoidCallback onShut;
  final ValueChanged<BarsAhead> onAhead;
  final ValueChanged<ForecastBar> onBar;

  /// Shows a line's scheduled row in the list.
  final ValueChanged<RegisterRow> onRow;
  final VoidCallback onWarnUnder;

  /// Payments counted here that a row already in may have paid.
  final List<RegisterRow> maybePaid;

  /// Until there is regular income; null once there is.
  final VoidCallback? onAddPay;

  bool _isOpen(ForecastBar b) => open?.from == b.from && open?.to == b.to;

  /// Whole units, as the computer's bars have them.
  String _money(int v) => formatRounded(v, currency: account.currency);

  Color _color(ForecastBar b) => b.left <= 0
      ? Mid.coral
      : b.left < floor
      ? Mid.gold
      : Mid.blue;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final warns = barsWarns(t, bars, floor, _money);
    TextStyle warnStyle(bool short) => onest(
      14.5,
      weight: 600,
      tabular: true,
      color: short ? Mid.coral : Mid.gold,
    );
    Key warnKey(bool short) =>
        ValueKey(short ? 'projected-says' : 'projected-under');
    final title = Text(t.barsTitle, style: onest(16.5, weight: 600));
    // The title's line, collapsed by a tap anywhere on it but the dropdown;
    // its chevron is under the balance's, at the end.
    Widget toggle(Widget child) => Semantics(
      button: true,
      expanded: !shut,
      child: InkWell(
        onTap: onShut,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Expanded(child: child),
              const SizedBox(width: 4),
              Icon(
                shut
                    ? Icons.keyboard_arrow_down_rounded
                    : Icons.keyboard_arrow_up_rounded,
                key: const ValueKey('projected-toggle'),
                color: Mid.blue,
              ),
            ],
          ),
        ),
      ),
    );
    // The two ends of a line, one under the other where they don't fit.
    Widget ends(Widget a, Widget? b) => Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [a, ?b],
    );
    if (shut) {
      return toggle(
        ends(
          title,
          warns.isEmpty
              ? null
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final w in warns)
                      Text(
                        w.says,
                        key: warnKey(w.short),
                        style: warnStyle(w.short),
                      ),
                  ],
                ),
        ),
      );
    }
    final view = bars.view(ahead);
    // The bar a warning is about can be past the last one drawn: its sum
    // opens under the warning then.
    final past = view.any(_isOpen)
        ? null
        : bars.stretches.where(_isOpen).firstOrNull;
    return Column(
      key: const ValueKey('projected-balance'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        toggle(
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            children: [title, _aheadChoice(context)],
          ),
        ),
        _lines(context, view),
        const SizedBox(height: 4),
        ends(
          warns.isNotEmpty
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final w in warns)
                      _link(
                        warnKey(w.short),
                        w.says,
                        warnStyle(w.short),
                        () => onBar(w.bar),
                      ),
                  ],
                )
              : onAddPay != null
              ? _link(
                  const ValueKey('projected-says'),
                  t.barsAddPay,
                  onest(14.5, weight: 600, color: Mid.blue),
                  onAddPay!,
                )
              // The note takes a phone's whole width, so nothing beside it.
              : const SizedBox(height: 8),
          Text(t.barsNote, style: onest(12, color: Mid.ink2)),
        ),
        if (past != null) _opened(context, past, _sum(context, past)),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _link(Key key, String says, TextStyle style, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(says, key: key, style: style),
        ),
      );

  /// How far ahead, the computer's dropdown and its choices.
  Widget _aheadChoice(BuildContext context) {
    final t = context.t;
    String name(int months) =>
        months == 12 ? t.barsAheadYear : t.barsAheadMonths(months);
    final until = ahead.until;
    PopupMenuItem<int> item(int value, String label, bool chosen) =>
        PopupMenuItem<int>(
          key: ValueKey('projected-ahead-$value'),
          value: value,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: onest(16, weight: chosen ? 600 : 500, color: Mid.ink),
                ),
              ),
              const SizedBox(width: 12),
              if (chosen) Icon(Icons.check_rounded, size: 20, color: Mid.ink),
            ],
          ),
        );
    return PopupMenuButton<int>(
      key: const ValueKey('projected-ahead'),
      color: Mid.raised,
      tooltip: '',
      onSelected: (months) => months == 0
          ? unawaited(_pickDay(context))
          : onAhead(BarsAhead.months(months)),
      itemBuilder: (_) => [
        for (final n in BarsAhead.offered) item(n, name(n), ahead.months == n),
        item(0, t.barsAheadCustom, until != null),
      ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 5, 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Mid.ink2.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                until == null
                    ? name(ahead.months!)
                    : t.barsAheadUntil(fullDate(until)),
                style: onest(13, weight: 600, tabular: true),
              ),
            ),
            const SizedBox(width: 3),
            Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: Mid.ink2),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDay(BuildContext context) async {
    final first = ForecastSpan.firstCustom(bars.today);
    final picked = await showDatePicker(
      calendarDelegate: const StyledCalendar(),
      context: context,
      initialDate: ahead.until ?? first,
      firstDate: first,
      lastDate: ForecastSpan.lastCustom(bars.today),
    );
    if (picked != null) onAhead(BarsAhead.until(picked));
  }

  Widget _lines(BuildContext context, List<ForecastBar> view) {
    final t = context.t;
    final scaler = MediaQuery.textScalerOf(context);
    double wide(String text, TextStyle style) {
      final p = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final w = p.width;
      p.dispose();
      return w;
    }

    final months = view.first.month != null;
    String name(ForecastBar b) => months
        ? t.monthShortNames.split('|')[b.month!.month - 1]
        : shortDate(b.to);
    final nameStyle = onest(14, color: Mid.ink2, tabular: true);
    final amountStyle = onest(14.5, weight: 600, tabular: true);
    final lefts = [for (final b in view) b.left];
    final top = max(0, lefts.reduce(max)), low = min(0, lefts.reduce(min));
    return LayoutBuilder(
      builder: (context, box) {
        final names = min(
          box.maxWidth * 0.3,
          [for (final b in view) wide(name(b), nameStyle)].reduce(max) + 1,
        );
        final amounts = min(
          box.maxWidth * 0.5,
          [for (final v in lefts) wide(_money(v), amountStyle)].reduce(max) + 1,
        );
        final room = max(8.0, box.maxWidth - names - amounts - 20);
        double long(int v) =>
            top == low ? 0 : max(2.0, v.abs() * room / (top - low));
        final zero = top == low ? 0.0 : -low * room / (top - low);
        final height = max(months ? 28.0 : 32.0, scaler.scale(14.5) * 1.3 + 4);
        Widget line(ForecastBar b) => Semantics(
          button: true,
          expanded: _isOpen(b),
          label: months
              ? t.barsLowestIn(monthName(t, b.month!.month), _money(b.left))
              : t.barsLeftOnAmount(barDay(t, b.to, bars.today), _money(b.left)),
          excludeSemantics: true,
          onTap: () => onBar(b),
          child: InkWell(
            key: ValueKey('projected-bar-${view.indexOf(b)}'),
            onTap: () => onBar(b),
            child: SizedBox(
              height: height,
              child: Row(
                children: [
                  SizedBox(
                    width: names,
                    child: Shrink(
                      Text(
                        name(b),
                        maxLines: 1,
                        style: b.left <= 0
                            ? nameStyle.copyWith(color: Mid.coral)
                            : nameStyle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: room,
                    child: Stack(
                      children: [
                        Positioned(
                          left: b.left < 0
                              ? max(0, zero - long(b.left))
                              : min(zero, room - 2),
                          width: b.left == 0 ? 2 : long(b.left),
                          top: (height - 14) / 2,
                          height: 14,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: _color(b),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                        Positioned(
                          left: min(zero, room - 1),
                          top: 0,
                          bottom: 0,
                          width: 1,
                          child: ColoredBox(color: Mid.ink3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Shrink(
                      end: true,
                      Text(
                        _money(b.left),
                        key: ValueKey('projected-amount-${view.indexOf(b)}'),
                        maxLines: 1,
                        style: b.left <= 0
                            ? amountStyle.copyWith(color: Mid.coral)
                            : amountStyle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final b in view)
              if (_isOpen(b))
                _opened(
                  context,
                  b,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      line(b),
                      Container(height: 1, color: Mid.rule),
                      const SizedBox(height: 4),
                      _sum(context, b),
                    ],
                  ),
                )
              else
                line(b),
          ],
        );
      },
    );
  }

  /// An open bar stands on its own ground. Its content keeps the width it
  /// had, so its bar doesn't change length when it opens.
  Widget _opened(BuildContext context, ForecastBar b, Widget child) => Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned(
        left: -8,
        right: -8,
        top: 0,
        bottom: 6,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Mid.raised,
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      Padding(padding: const EdgeInsets.only(bottom: 10), child: child),
    ],
  );

  /// The computer's sum of a bar: what there was, each thing that comes and
  /// goes, a line, and what is left; then what it can't count, and the
  /// amount to be warned under.
  Widget _sum(BuildContext context, ForecastBar b) {
    final t = context.t;
    String day(DateTime d) => barDay(t, d, bars.today);
    Widget line(
      String name,
      int amount, {
      Key? key,
      DateTime? date,
      String? note,
      bool signed = true,
      bool total = false,
      VoidCallback? onTap,
    }) => InkWell(
      key: key,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    if (date != null)
                      TextSpan(
                        text: '${shortDate(date)}  ',
                        style: onest(14, color: Mid.ink2, tabular: true),
                      ),
                    TextSpan(text: name),
                    if (note != null)
                      TextSpan(
                        text: ' · $note',
                        style: onest(13, color: Mid.note),
                      ),
                  ],
                ),
                style: onest(total ? 15.5 : 14, weight: total ? 600 : 500),
              ),
            ),
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 170),
              child: Shrink(
                end: true,
                Text(
                  '${signed && amount > 0 ? '+' : ''}${_money(amount)}',
                  maxLines: 1,
                  style: onest(
                    total ? 15.5 : 14,
                    weight: 600,
                    tabular: true,
                    color: total && amount < 0 ? Mid.coral : Mid.ink,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    VoidCallback? opens(RegisterRow? r) =>
        r == null || r.txnId == 0 ? null : () => onRow(r);
    return Column(
      key: const ValueKey('projected-sum'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        line(
          b.from == bars.today
              ? t.barsToday
              : t.barsLeftOn(
                  day(DateTime(b.from.year, b.from.month, b.from.day - 1)),
                ),
          b.opening,
          signed: false,
        ),
        for (final (i, l) in b.lines.indexed)
          if (l.row case final r?)
            line(
              barRowName(t, r, goal: l.kind == BarLineKind.goal),
              r.amount,
              key: ValueKey('projected-line-$i'),
              date: l.date,
              note: l.kind == BarLineKind.goal
                  ? null
                  : overdueNoteIn(t, r, l.date),
              onTap: opens(r),
            )
          else
            line(
              barLineFor(t, data, l),
              l.amount,
              key: ValueKey('projected-line-$i'),
            ),
        Container(
          height: 2,
          margin: const EdgeInsets.symmetric(vertical: 4),
          color: b.left < 0 ? Mid.coral : Mid.blue,
        ),
        line(
          t.barsLeftOn(day(b.to)),
          b.left,
          key: const ValueKey('projected-left'),
          signed: false,
          total: true,
        ),
        for (final n in barNotes(t, data, account, bars, b, _money))
          InkWell(
            key: ValueKey(n.key),
            onTap: opens(n.row),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(n.says, style: onest(13.5, color: Mid.ink2)),
            ),
          ),
        if (b.from == bars.today && maybePaid.isNotEmpty)
          InkWell(
            key: const ValueKey('forecast-maybe-paid'),
            onTap: opens(maybePaid.first),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                t.forecastMaybePaid(maybePaid.length),
                style: onest(13.5, color: Mid.ink2),
              ),
            ),
          ),
        InkWell(
          key: const ValueKey('forecast-warn-under'),
          onTap: onWarnUnder,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    floor > 0
                        ? t.forecastWarnUnder(_money(floor))
                        : t.forecastWarnUnderNone,
                    style: onest(14, color: floor > 0 ? Mid.ink : Mid.ink2),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 22, color: Mid.blue),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
