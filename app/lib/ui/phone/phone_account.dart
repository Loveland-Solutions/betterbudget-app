part of 'phone_app.dart';

// An account's header and forecast on the phone's Ledger tab (#529, owner's
// pick of sketch C, ADR 0004 "Accounts on the phone"): when one account is
// chosen, a card above its rows says what it holds (Working, Cleared and
// Uncleared, when it was last reconciled) and whether it runs out; the
// Forecast opens the chart and the bills before its end, with the
// computer's ranges. It is the computer's header, worked out by the same
// code (`forecastOf`, `forecastSays`). A bank account has Projected Balance
// instead (`phone_projected.dart`), and what is under the balance collapses.

/// What the budget expects spent from an account, kept for the ledger it was
/// worked out for: a year of it is the slow part of a forecast, and the
/// Accounts page's "Runs out" and the header both ask (as the computer does).
final _spendingKept =
    Expando<
      Map<(int, DateTime?, DateTime), List<({DateTime date, int amount})>>
    >();

List<({DateTime date, int amount})> Function(DateTime? until) _spendingOf(
  LedgerData data,
  AccountInfo account,
  DateTime today,
) =>
    (until) => (_spendingKept[data] ??= {}).putIfAbsent((
      account.id,
      until,
      dateOnly(today),
    ), () => forecastSpending(data, account, today: today, until: until));

/// The card above one account's rows.
class _AccountHeader extends StatefulWidget {
  const _AccountHeader({
    required this.store,
    required this.account,
    required this.today,
    this.onReconcile,
    this.onImport,
  });
  final PhoneStore store;
  final AccountInfo account;
  final DateTime today;

  /// Picks a bank file to import into this account (#531); null on a cash
  /// account, which has no bank file.
  final VoidCallback? onImport;

  /// Starts a reconcile of this account (#530); null on a cash account,
  /// which is counted.
  final VoidCallback? onReconcile;

  @override
  State<_AccountHeader> createState() => _AccountHeaderState();
}

class _AccountHeaderState extends State<_AccountHeader>
    with AutomaticKeepAliveClientMixin {
  /// A bar's sum stays open while the rows under it are scrolled through.
  @override
  bool get wantKeepAlive => _bar != null;

  var _open = false;

  /// The days a drag across the chart picked to look closer at (#807),
  /// for the account and range it was made on: another of either drops it.
  ({int account, ForecastSpan span, DateTime from, DateTime to})? _zoom;

  /// A drag across the chart, where it started and where the finger is.
  (double, double)? _pick;

  void _pickEnd(Forecast f, double width) {
    final p = _pick;
    setState(() => _pick = null);
    if (p == null) return;
    final a = _PhoneForecastPainter.dayAt(f, width, min(p.$1, p.$2));
    final b = _PhoneForecastPainter.dayAt(f, width, max(p.$1, p.$2));
    // A single day can't be drawn as a stretch: it needs two to run
    // between.
    if (!b.isAfter(a)) return;
    final span = ForecastSpan.parse(_data.prefs[ForecastSpan.prefKey]);
    setState(() => _zoom = (account: _a.id, span: span, from: a, to: b));
  }

  /// The two parts of the header that collapse, each by itself, kept on this
  /// phone: what was tapped here, which the write only follows.
  final _shut = <String, bool>{};
  bool _isShut(String key) => _shut[key] ?? _data.prefs[key] == '1';
  void _toggle(String key) {
    final now = !_isShut(key);
    setState(() => _shut[key] = now);
    unawaited(_writePrefs({key: now ? '1' : null}));
  }

  Widget _chevron({required bool open}) => Icon(
    open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
    color: Mid.blue,
  );

  /// The bar whose sum is open, by its account and days.
  ({int account, DateTime from, DateTime to})? _bar;

  LedgerData get _data => widget.store.snapshot.data!;
  AccountInfo get _a => widget.account;

  /// The forecast for [span], kept while the ledger is the same one.
  LedgerData? _for;
  final _forecasts = <(int, ForecastSpan), Forecast>{};
  Forecast _forecast(ForecastSpan span) {
    final data = _data;
    if (!identical(_for, data)) {
      _for = data;
      _forecasts.clear();
      _plains.clear();
    }
    return _forecasts.putIfAbsent((
      _a.id,
      span,
    ), () => forecastOf(data, _a, today: widget.today, span: span));
  }

  /// The forecast without the worst-case switches, and what they'd take
  /// today, kept while the ledger is the same one (code review, #760).
  final _plains = <(int, ForecastSpan), Forecast>{};
  Forecast _plain(ForecastSpan span) {
    _forecast(span);
    return _plains.putIfAbsent((_a.id, span), () {
      return forecastOf(
        _data,
        _a,
        today: widget.today,
        span: span,
        atOnce: false,
        funds: false,
      );
    });
  }

  WorstToday? _worst;
  LedgerData? _worstFor;
  WorstToday _worstToday() {
    if (!identical(_worstFor, _data) || _worst == null) {
      _worstFor = _data;
      _worst = worstCaseToday(_data, _a, today: widget.today);
    }
    return _worst!;
  }

  Future<void> _pickSpan(ForecastSpan span) async {
    if (span == ForecastSpan.custom) {
      final first = ForecastSpan.firstCustom(widget.today);
      final picked = await showDatePicker(
        calendarDelegate: const StyledCalendar(),
        context: context,
        initialDate:
            ForecastSpan.parseCustomEnd(
              _data.prefs[ForecastSpan.customEndKey],
              widget.today,
            ) ??
            first,
        firstDate: first,
        lastDate: ForecastSpan.lastCustom(widget.today),
      );
      if (picked == null || !mounted) return;
      await _write(PhoneSetSpan(ForecastSpan.custom, customEnd: picked));
      return;
    }
    await _write(PhoneSetSpan(span));
  }

  Future<void> _write(PhoneSetSpan act) async {
    try {
      await widget.store.actRow(act);
    } catch (e) {
      debugPrint('Choosing a forecast range on the phone failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            persist: false,
            duration: phoneSnackTime,
            backgroundColor: Mid.raised,
            content: Text(
              context.t.ledgerCouldntSave,
              style: onest(15, color: Mid.ink),
            ),
          ),
        );
    }
  }

  String _spanLabel(Words t, ForecastSpan s) => switch (s) {
    ForecastSpan.nextPay => t.planSpanNextPay,
    ForecastSpan.payPeriod => t.planSpanTwoPays,
    ForecastSpan.days30 => t.planSpanDays(30),
    ForecastSpan.days60 => t.planSpanDays(60),
    ForecastSpan.days90 => t.planSpanDays(90),
    ForecastSpan.months6 => t.planSpanMonths(6),
    ForecastSpan.year => t.planSpanYear,
    ForecastSpan.custom => t.planSpanCustom,
  };

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = context.t;
    final data = _data;
    final summary = data.summaryFor(_a.id);
    // A card's amounts are what is owed, positive, as the computer's header
    // shows them; owing is normal there, so never coral.
    int shown(int v) => _a.isOwed ? -v : v;
    // Paid past what was owed.
    final bankOwes = _a.isOwed && summary.working > 0;
    final floor = ForecastFloor.of(data, _a);
    final shut = _isShut(SyncKeys.balanceShut);
    return Container(
      key: ValueKey('account-header-${_a.id}'),
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
      decoration: BoxDecoration(
        color: Mid.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Mid.rule),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // A tap collapses what is under the balance (owner, 2026-12-25:
          // "Real estate matters on the phone"); the balance stays.
          Semantics(
            button: true,
            expanded: !shut,
            child: InkWell(
              key: const ValueKey('account-balance-toggle'),
              onTap: () => _toggle(SyncKeys.balanceShut),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Shrink(
                      Text(
                        formatMoney(
                          // "Bank owes you" says which way (#837).
                          bankOwes ? summary.working : shown(summary.working),
                          currency: _a.currency,
                        ),
                        key: const ValueKey('account-working'),
                        maxLines: 1,
                        style: onest(
                          26,
                          weight: 700,
                          tabular: true,
                          color: !_a.isOwed && summary.working < 0
                              ? Mid.coral
                              : !_a.isOwed &&
                                    floor > 0 &&
                                    summary.working < floor
                              ? Mid.gold
                              : Mid.ink,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    !_a.isOwed
                        ? t.planWorking
                        : bankOwes
                        ? t.planBankOwesYou
                        : t.planOwed,
                    style: onest(13, color: Mid.ink2),
                  ),
                  _chevron(open: !shut),
                ],
              ),
            ),
          ),
          if (shut)
            const SizedBox.shrink()
          else if (!_a.isCash) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _figure(
                    t.startCleared,
                    formatShort(shown(summary.cleared), currency: _a.currency),
                    'account-cleared',
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _figure(
                    t.startUncleared,
                    formatShort(
                      shown(summary.uncleared),
                      currency: _a.currency,
                    ),
                    'account-uncleared',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              summary.reconciledOn == null
                  ? t.planNeverReconciled
                  : t.planLastReconciled(sayDate(t, summary.reconciledOn!)),
              key: const ValueKey('account-reconciled'),
              style: onest(13, color: Mid.ink2),
            ),
            // Rows still to come in after a file that ended early (#700):
            // the Import button is just below.
            if (_data.statedApart(_a.id) case final apart?) ...[
              const SizedBox(height: 8),
              _statedApart(apart),
            ],
            // Both are about matching the bank: its file brought in, and
            // its statement checked (#531, #530).
            if (widget.onImport != null || widget.onReconcile != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  if (widget.onImport != null)
                    Expanded(
                      flex: 3,
                      child: FilledButton.icon(
                        key: const ValueKey('account-import'),
                        onPressed: widget.onImport,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(44, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          backgroundColor: Mid.blue,
                          foregroundColor: Mid.onAccent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          textStyle: onest(14, weight: 600),
                        ),
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(t.importButton),
                        ),
                      ),
                    ),
                  if (widget.onImport != null && widget.onReconcile != null)
                    const SizedBox(width: 10),
                  if (widget.onReconcile != null)
                    Expanded(
                      flex: 2,
                      child: _headerButton(
                        'account-reconcile',
                        t.planReconcile,
                        widget.onReconcile!,
                      ),
                    ),
                ],
              ),
            ],
          ] else if (_phoneAccount case final cash?) ...[
            // Cash is counted, not reconciled (#119): the newest count and
            // Count the cash, where Reconcile is on a bank account.
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: switch (_data.lastCount(_a.id)) {
                    null => const SizedBox.shrink(),
                    final last => _figure(
                      t.countHeaderCounted(sayDate(t, last.date)),
                      formatShort(last.counted, currency: _a.currency),
                      'account-counted',
                    ),
                  },
                ),
                const SizedBox(width: 8),
                _headerButton(
                  'account-count',
                  t.countTitle,
                  () => _openCount(context, store: widget.store, account: cash),
                ),
              ],
            ),
          ],
          const Divider(height: 20, thickness: 1),
          if (hasForecastBars(_a)) ..._projected() else ..._line(),
        ],
      ),
    );
  }

  /// A card's or a wallet's forecast: the line, with its ranges, its zoom
  /// and the worst case. A bank account has [_projected] instead.
  List<Widget> _line() {
    final t = context.t;
    final data = _data;
    final summary = data.summaryFor(_a.id);
    final chosen = ForecastSpan.parse(data.prefs[ForecastSpan.prefKey]);
    // The pay period is offered only where there is pay to run to.
    final spans = [
      if (data.paySchedules.isNotEmpty) ...[
        ForecastSpan.nextPay,
        ForecastSpan.payPeriod,
      ],
      ForecastSpan.days30,
      ForecastSpan.days90,
      ForecastSpan.year,
      ForecastSpan.custom,
    ];
    final span = spans.contains(chosen) ? chosen : ForecastSpan.days30;
    final f = _forecast(span);
    String money(int v) => formatShort(v.abs(), currency: _a.currency);
    final says = forecastSays(t, f, money);
    final coral = !_a.isOwed && (f.isShort || f.shortNow);
    // A shortfall only the worst-case switches make is said as theirs
    // (#760), as on the computer.
    final atOnce = ForecastWorst.atOnce(data),
        fundsOn = ForecastWorst.funds(data);
    final plain = !_a.isOwed && (atOnce || fundsOn) && f.isShort && !f.shortNow
        ? _plain(span)
        : null;
    // Theirs when the switches alone make it, or make it come sooner.
    final onlyIfAllNow =
        plain != null &&
        (!plain.isShort || f.firstShort!.isBefore(plain.firstShort!));
    final headline = onlyIfAllNow
        ? worstShortSays(
            t,
            atOnce: atOnce,
            amount: money(f.firstShortBalance),
            date: sayDate(t, f.firstShort!),
          )
        : says.headline;
    final worst = _a.isOwed ? null : _worstToday();
    // The line that holds the switches is there for an account that pays
    // day-to-day spending (code review: never "Day-to-day −₮0").
    final offered = worst != null && worst.dayToDay.isNotEmpty;
    // The days zoomed in on (#807), while they still belong to this
    // account, this range and its days.
    final z = _zoom;
    final zoomed =
        z != null &&
        z.account == _a.id &&
        z.span == chosen &&
        !z.from.isBefore(f.start) &&
        !z.to.isAfter(f.end);
    // What the chart, its dates, the day-to-day line and the bills under it
    // show: the whole forecast, or the days zoomed in on, as on the
    // computer. The line above stays the whole forecast's.
    final g = zoomed ? f.zoomed(z.from, z.to) : f;
    return [
      InkWell(
        key: const ValueKey('account-forecast-toggle'),
        onTap: () => setState(() => _open = !_open),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  headline,
                  key: const ValueKey('account-says'),
                  style: onest(14, color: coral ? Mid.coral : Mid.ink2),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                t.planForecast,
                style: onest(14, weight: 600, color: Mid.blue),
              ),
              Icon(
                _open
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                color: Mid.blue,
              ),
            ],
          ),
        ),
      ),
      if (_open) ...[
        const SizedBox(height: 4),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final s in spans)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: ValueKey('forecast-span-${s.name}'),
                    label: Text(_spanLabel(t, s), style: onest(14)),
                    selected: s == span,
                    showCheckmark: false,
                    selectedColor: Mid.blue,
                    backgroundColor: Mid.raised,
                    labelStyle: onest(
                      14,
                      color: s == span ? Mid.onAccent : Mid.ink2,
                    ),
                    side: BorderSide.none,
                    onSelected: (_) => unawaited(_pickSpan(s)),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // A sideways drag picks days to look closer at (#807); the page
        // scrolls up and down, so the two don't meet.
        LayoutBuilder(
          builder: (context, box) => GestureDetector(
            key: const ValueKey('forecast-chart-drag'),
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onHorizontalDragStart: (d) => setState(
              () => _pick = (d.localPosition.dx, d.localPosition.dx),
            ),
            onHorizontalDragUpdate: (d) {
              final p = _pick;
              if (p != null) {
                setState(() => _pick = (p.$1, d.localPosition.dx));
              }
            },
            onHorizontalDragEnd: (_) => _pickEnd(g, box.maxWidth),
            onHorizontalDragCancel: () => setState(() => _pick = null),
            child: SizedBox(
              height: 120,
              child: CustomPaint(
                key: const ValueKey('forecast-chart'),
                painter: _PhoneForecastPainter(g, pick: _pick),
                size: Size.infinite,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, box) {
            // While a drag is under way, the first and last day it takes
            // in, in blue; otherwise where the chart starts and stops.
            final p = _pick;
            final (from, to) = p == null
                ? (g.start, g.end)
                : (
                    _PhoneForecastPainter.dayAt(
                      g,
                      box.maxWidth,
                      min(p.$1, p.$2),
                    ),
                    _PhoneForecastPainter.dayAt(
                      g,
                      box.maxWidth,
                      max(p.$1, p.$2),
                    ),
                  );
            final style = onest(
              12,
              color: p == null ? Mid.ink3 : Mid.blue,
              tabular: true,
            );
            return Row(
              children: [
                Text(shortDate(from), style: style),
                const Spacer(),
                if (zoomed && p == null)
                  TextButton.icon(
                    key: const ValueKey('forecast-zoom-out'),
                    onPressed: () => setState(() => _zoom = null),
                    icon: Icon(Icons.zoom_out, size: 18, color: Mid.blue),
                    label: Text(
                      t.forecastZoomOut,
                      style: onest(14, color: Mid.blue),
                    ),
                  ),
                const Spacer(),
                Text(
                  shortDate(to),
                  key: const ValueKey('forecast-chart-end'),
                  style: style,
                ),
              ],
            );
          },
        ),
        // What the chart's two colors and its gold dot are (#811), named
        // under it: the computer writes them on the chart, which this
        // one has no room for. Only the parts the chart shows.
        if (_PhoneForecastPainter.partsOf(g) case final parts when parts.mine)
          Padding(
            key: const ValueKey('forecast-parts'),
            padding: const EdgeInsets.only(top: 2, bottom: 6),
            child: Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                _part(Mid.ink.withValues(alpha: 0.32), t.planMineName, 'mine'),
                if (parts.toCome)
                  _part(
                    Mid.blue.withValues(alpha: 0.45),
                    t.planToComeName,
                    'to-come',
                  ),
                if (parts.spentBy case final day?)
                  _part(
                    Mid.gold,
                    t.planMineGoneOn(shortDate(day)),
                    'spent',
                    dot: true,
                  ),
              ],
            ),
          ),
        // The money put aside for later that the line counts as there
        // (#417), under the chart as on the computer.
        if (builtUpIn(data, _a, today: widget.today, until: g.end)
            case final b?)
          Padding(
            key: const ValueKey('forecast-put-aside'),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              builtUpSays(
                t,
                b,
                account: _a.name,
                holds: summary.working,
                money: money,
              ),
              style: onest(14, color: Mid.ink2),
            ),
          ),
        // The worst-case switches (#760), behind the day-to-day line as
        // on the computer they are behind its chip.
        if (offered)
          InkWell(
            key: const ValueKey('forecast-worst-chip'),
            onTap: () => _openWorst(worst, atOnce, fundsOn),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      [
                        atOnce
                            ? t.planRailSpendAtOnce(money(g.spendingTotal))
                            : t.planRailSpend(money(g.spendingTotal)),
                        if (g.fundsTotal > 0)
                          t.planRailFunds(money(g.fundsTotal)),
                      ].join('\n'),
                      style: onest(14, color: Mid.ink),
                    ),
                  ),
                  Icon(Icons.tune_rounded, size: 20, color: Mid.blue),
                ],
              ),
            ),
          ),
        // What the savings goals are expected to take out (#418), as
        // the computer's key has it.
        if (g.goalsTotal > 0)
          Padding(
            key: const ValueKey('forecast-goals'),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              t.planRailGoals(money(g.goalsTotal)),
              style: onest(14, color: Mid.ink),
            ),
          ),
        const SizedBox(height: 6),
        Text(
          zoomed ? forecastSays(t, g, money).detail : says.detail,
          style: onest(13, color: Mid.ink2),
        ),
        const SizedBox(height: 6),
        for (final s in g.rowSteps.take(8))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 52,
                  child: Text(
                    shortDate(s.date),
                    style: onest(13, color: Mid.ink2, tabular: true),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: onest(14),
                      ),
                      // A savings goal's money, not a row (#418).
                      if (g.isGoal(s.row))
                        Text(
                          s.row.date.isBefore(g.start)
                              ? t.planGoalStillCard
                              : t.planGoalToSpendCard(shortDate(s.row.date)),
                          style: onest(12.5, color: Mid.ink2),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatShort(s.row.amount, currency: _a.currency),
                  style: onest(
                    14,
                    tabular: true,
                    color: s.row.amount > 0 ? Mid.green : Mid.ink,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
      ],
    ];
  }

  /// A bank account's Projected Balance (owner, 2026-12-25).
  List<Widget> _projected() {
    final data = _data, today = dateOnly(widget.today);
    final ahead = BarsAhead.parse(data.prefs[BarsAhead.prefKey], today);
    final noPay =
        data.paySchedules.isEmpty && data.prefs[noRegularPayKey] != '1';
    return [
      _ProjectedBars(
        data: data,
        account: _a,
        bars: forecastBars(data, _a, today: today, until: ahead.endFrom(today)),
        ahead: ahead,
        floor: ForecastFloor.of(data, _a),
        shut: _isShut(SyncKeys.projectedShut),
        open: _bar?.account == _a.id ? _bar : null,
        onShut: () => _toggle(SyncKeys.projectedShut),
        onAhead: (a) {
          setState(() => _bar = null);
          updateKeepAlive();
          if (a.stored != ahead.stored) {
            unawaited(_writePrefs({BarsAhead.prefKey: a.stored}));
          }
        },
        onBar: (b) {
          final it = (account: _a.id, from: b.from, to: b.to);
          setState(() => _bar = _bar == it ? null : it);
          updateKeepAlive();
        },
        onRow: (r) {
          widget.store.registerRow = r.txnId;
          widget.store.registerRequest.value = _a.id;
        },
        maybePaid: [
          for (final p in billPayments(
            data,
            today,
            uncategorizedId: data.categories
                .where(isUncategorized)
                .firstOrNull
                ?.id,
          ).values)
            if (p.bill.accountId == _a.id) p.bill,
        ]..sort((a, b) => a.date.compareTo(b.date)),
        onWarnUnder: () => _openWarnUnder(ForecastFloor.of(data, _a)),
        onAddPay: noPay
            ? () => unawaited(
                _openPay(context, store: widget.store, today: widget.today),
              )
            : null,
      ),
    ];
  }

  /// The worst-case switches (#760) on a sheet: the computer's two
  /// checkboxes, the same words, each tick written at once; Done closes.
  Future<void> _openWorst(WorstToday worst, bool atOnce, bool fundsOn) async {
    final t = context.t;
    String money(int v) => formatShort(v, currency: _a.currency);
    String names(List<String> n) => namesSaid(t, n);
    var spend = atOnce, funds = fundsOn;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Mid.card,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) {
          Widget box(
            String key,
            bool on,
            String title,
            String? detail,
            ValueChanged<bool> onChanged,
          ) => CheckboxListTile(
            key: ValueKey(key),
            value: on,
            onChanged: (v) => onChanged(v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: Mid.blue,
            checkColor: Mid.onAccent,
            title: Text(title, style: onest(16, weight: 600)),
            subtitle: detail == null
                ? null
                : Text(detail, style: onest(14, color: Mid.ink2)),
          );
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (worst.dayToDay.isNotEmpty || spend)
                    box(
                      'forecast-worst-at-once',
                      spend,
                      t.planWorstAtOnce,
                      worst.dayToDay.isEmpty
                          ? null
                          : worst.byPay
                          ? t.planWorstAtOncePay(
                              names(worst.dayToDay),
                              money(worst.dayToDayToday),
                            )
                          : t.planWorstAtOnceMonth(
                              names(worst.dayToDay),
                              money(worst.dayToDayToday),
                            ),
                      (v) {
                        setSheet(() => spend = v);
                        unawaited(
                          _writePrefs({
                            ForecastWorst.atOnceKey: v ? 'yes' : null,
                          }),
                        );
                      },
                    ),
                  if (worst.funds.isNotEmpty || funds)
                    box(
                      'forecast-worst-funds',
                      funds,
                      t.planWorstFunds,
                      worst.funds.isEmpty
                          ? null
                          : t.planWorstFundsSay(
                              names(worst.funds),
                              money(worst.fundsToday),
                            ),
                      (v) {
                        setSheet(() => funds = v);
                        unawaited(
                          _writePrefs({
                            ForecastWorst.fundsKey: v ? 'yes' : null,
                          }),
                        );
                      },
                    ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      key: const ValueKey('forecast-worst-done'),
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(64, 44),
                      ),
                      child: Text(t.planWorstDone, style: onest(16)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// The amount the forecast warns under (#407) on a sheet: the
  /// computer's question and line, the amount, Turn off the warning while
  /// one is set, Cancel and Save. Saved with Undo, as the computer's is.
  Future<void> _openWarnUnder(int now) async {
    final t = context.t;
    final currency = _a.currency;
    final field = TextEditingController(
      text: now > 0
          ? '${formatWhole(now, currency)}'
                '${currency.hasCents(now) ? formatCents(now, currency) : ''}'
          : '',
    );
    var wrong = false;
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Mid.card,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) {
          void save() {
            final text = field.text.trim();
            final v = text.isEmpty ? 0 : parseAmount(text, currency);
            if (v == null || v < 0) return setSheet(() => wrong = true);
            Navigator.of(context).pop(v);
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      t.forecastWarnUnderAsk(_a.name),
                      style: onest(16, weight: 600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t.forecastWarnUnderHow,
                      style: onest(14, color: Mid.ink2),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const ValueKey('forecast-warn-under-field'),
                      controller: field,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: [GroupedAmount(currency)],
                      style: onest(18, tabular: true),
                      decoration: InputDecoration(
                        hintText: '0',
                        suffixText: currency.symbol,
                        errorText: wrong ? t.forecastWarnUnderWrong : null,
                      ),
                      onChanged: (_) {
                        if (wrong) setSheet(() => wrong = false);
                      },
                      onSubmitted: (_) => save(),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        if (now > 0)
                          TextButton(
                            key: const ValueKey('forecast-warn-under-off'),
                            onPressed: () => Navigator.of(context).pop(0),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(44, 44),
                            ),
                            child: Text(
                              t.forecastWarnUnderOff,
                              style: onest(15, color: Mid.blue),
                            ),
                          ),
                        const Spacer(),
                        TextButton(
                          key: const ValueKey('forecast-warn-under-cancel'),
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(64, 44),
                          ),
                          child: Text(
                            t.planCancel,
                            style: onest(15, color: Mid.ink2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          key: const ValueKey('forecast-warn-under-save'),
                          onPressed: save,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(80, 44),
                            backgroundColor: Mid.fill,
                            foregroundColor: Mid.onFill,
                          ),
                          child: Text(
                            t.planSave,
                            style: onest(15, weight: 600),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    // Not disposed here: the sheet's closing slide still draws the field.
    if (picked == null || picked == now || !mounted) return;
    final PhoneActed done;
    try {
      done = await widget.store.actRow(
        PhoneSetPrefs({
          ForecastFloor.keyOf(_a.id): picked > 0 ? '$picked' : null,
        }),
      );
    } catch (e) {
      debugPrint('The amount to warn under wasn’t saved on the phone: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            persist: false,
            duration: phoneSnackTime,
            backgroundColor: Mid.raised,
            content: Text(
              context.t.ledgerCouldntSave,
              style: onest(15, color: Mid.ink),
            ),
          ),
        );
      return;
    }
    if (!mounted) return;
    _saidWithUndo(
      context,
      widget.store,
      done,
      picked > 0
          ? t.forecastWarnUnderSet(
              _a.name,
              formatShort(picked, currency: currency),
            )
          : t.forecastWarnUnderCleared(_a.name),
      'warn-under',
    );
  }

  /// A choice of what this page shows (the worst case, #760; how far the
  /// bars look; what is collapsed), kept quietly, no Undo offered.
  Future<void> _writePrefs(Map<String, String?> prefs) async {
    try {
      await widget.store.actRow(PhoneSetPrefs(prefs));
    } catch (e) {
      debugPrint('Keeping what the header shows failed on the phone: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            persist: false,
            duration: phoneSnackTime,
            backgroundColor: Mid.raised,
            content: Text(
              context.t.ledgerCouldntSave,
              style: onest(15, color: Mid.ink),
            ),
          ),
        );
    }
  }

  /// The account as the count page takes it; null when it isn't a cash
  /// account the phone can count.
  PhoneAccount? get _phoneAccount => widget.store.snapshot.accounts
      .where((a) => a.id == '${_a.id}' && a.cash)
      .firstOrNull;

  /// What's still to come in after a file that ended early (#700).
  Widget _statedApart(
    ({DateTime day, int given, int here, DateTime? lastBankDay}) a,
  ) {
    final t = context.t;
    String money(int v) =>
        formatMoney(_a.isOwed ? -v : v, currency: _a.currency);
    final given = money(a.given), here = money(a.here);
    final day = sayFullDate(t, a.day);
    return Column(
      key: const ValueKey('stated-apart'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: Mid.note,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(switch (a.lastBankDay) {
                // The bank's rows reach the day: nothing's missing.
                final last? when !last.isBefore(a.day) =>
                  t.ledgerStatedApartReached(given, day, here),
                final last? => t.ledgerStatedApart(
                  given,
                  day,
                  here,
                  sayFullDate(t, last),
                ),
                null => t.ledgerStatedApartNoBank(given, day, here),
              }, style: onest(14, color: Mid.ink2)),
            ),
          ],
        ),
        TextButton(
          key: const ValueKey('stated-apart-hide'),
          onPressed: _hideStated,
          style: TextButton.styleFrom(
            minimumSize: const Size(44, 44),
            foregroundColor: Mid.blue,
            textStyle: onest(14, weight: 600),
          ),
          child: Text(t.ledgerStatedHide),
        ),
      ],
    );
  }

  /// Stop showing how far the account is from the balance it was given
  /// (#700), with undo.
  Future<void> _hideStated() async {
    final key = statedBalanceKey(_a.id);
    final stated = statedBalance(_data.prefs[key]);
    if (stated == null) return;
    final t = context.t;
    final said = t.ledgerStatedHidden(
      formatMoney(
        _a.isOwed ? -stated.amount : stated.amount,
        currency: _a.currency,
      ),
      sayFullDate(t, stated.day),
    );
    final PhoneActed done;
    try {
      done = await widget.store.actRow(PhoneSetPrefs({key: null}));
    } catch (e) {
      debugPrint('Stop showing this wasn’t saved on the phone: $e');
      return;
    }
    if (!mounted) return;
    _saidWithUndo(context, widget.store, done, said, 'stated-hidden');
  }

  /// Reconcile, or Count the cash: outlined, beside the line it is about.
  Widget _headerButton(String key, String label, VoidCallback onTap) =>
      OutlinedButton(
        key: ValueKey(key),
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          foregroundColor: Mid.blue,
          side: BorderSide(color: Mid.blue, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: onest(14, weight: 600),
        ),
        child: Text(label),
      );

  /// One entry of the chart's key (#811): the color as the chart has it,
  /// a square for a fill and a dot for the gold dot, then its name.
  Widget _part(Color color, String name, String key, {bool dot = false}) => Row(
    key: ValueKey('forecast-part-$key'),
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          shape: dot ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: dot ? null : BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(name, style: onest(13, color: Mid.ink2, tabular: true)),
      ),
    ],
  );

  Widget _figure(String label, String value, String key) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Shrink(
        Text(
          value,
          key: ValueKey(key),
          maxLines: 1,
          style: onest(15, weight: 600, tabular: true),
        ),
      ),
      Text(label, style: onest(12, color: Mid.ink2)),
    ],
  );
}

/// The forecast's balance, day by day: a step at each bill or money in,
/// the dashed zero line, coral where it is below it and its lowest day
/// marked. Drawn from the forecast's own steps (`Forecast.steps`). Under
/// the line, gray is what's left of the money in the account today and
/// blue what comes in after today, with a gold dot on the day today's
/// money is all spent (#811, as the computer's chart, #803).
class _PhoneForecastPainter extends CustomPainter {
  _PhoneForecastPainter(this.f, {this.pick});
  final Forecast f;

  /// A drag across the chart, where it started and where the finger is
  /// (#807): the days between are washed in blue.
  final (double, double)? pick;

  static const _pad = 8.0;

  /// What the fill under [f]'s line shows (#811), for the key under the
  /// chart: [mine] while some of today's money is in it, [toCome] once
  /// money that came in after today is, and [spentBy], the day of the gold
  /// dot. As on the computer, no dot where that day is at ₮0 or under
  /// (the coral says it) or on a wallet (its day to take cash out does).
  static ({bool mine, bool toCome, DateTime? spentBy}) partsOf(Forecast f) {
    final mine = f.mineLeft();
    if (mine.isEmpty) return (mine: false, toCome: false, spentBy: null);
    var toCome = false;
    for (var i = 0; i < f.steps.length && !toCome; i++) {
      toCome = f.steps[i].balance > 0 && f.steps[i].balance > mine[i];
    }
    final at = f.mineSpentAt;
    return (
      mine: true,
      toCome: toCome,
      spentBy: at != null && f.takeOut == 0 && f.steps[at].balance > 0
          ? f.steps[at].date
          : null,
    );
  }

  /// The day at [dx] across a chart [width] wide, by the calendar as the
  /// forecast builds its days, kept between its first day and its last.
  static DateTime dayAt(Forecast f, double width, double dx) {
    final days = max(1, f.end.difference(f.start).inDays);
    final share = ((dx - _pad) / max(1.0, width - 2 * _pad)).clamp(0.0, 1.0);
    return DateTime(
      f.start.year,
      f.start.month,
      f.start.day + (share * days).round(),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final start = f.start, end = f.end;
    final days = max(1, end.difference(start).inDays);
    final points = <(DateTime, int)>[(start, f.startBalance)];
    for (final s in f.steps) {
      points.add((s.date, s.balance));
    }
    final values = [for (final (_, v) in points) v, 0];
    final hi = values.reduce(max), lo = values.reduce(min);
    final span = max(1, hi - lo);
    const pad = _pad;
    double x(DateTime d) =>
        pad +
        (size.width - 2 * pad) *
            (d.difference(start).inDays.clamp(0, days) / days);
    double y(int v) => pad + (size.height - 2 * pad) * (1 - (v - lo) / span);
    // The line: flat until a step, then the step.
    final path = Path()..moveTo(x(start), y(f.startBalance));
    var at = f.startBalance;
    for (final s in f.steps) {
      path
        ..lineTo(x(s.date), y(at))
        ..lineTo(x(s.date), y(s.balance));
      at = s.balance;
    }
    path.lineTo(x(end), y(at));
    final zero = y(0);
    // Under the line, what the balance is made of (#811): the top of the
    // gray at each corner of the line, on the chart's own scale.
    final mine = f.mineLeft();
    if (mine.isNotEmpty) {
      double top(int balance, int m) => balance <= 0 || m <= 0
          ? zero
          : m >= balance
          ? y(balance)
          : y(m).clamp(y(balance), zero);
      var bal = f.startBalance, m = f.mineAtStart ?? f.startBalance;
      final gray = Path()
        ..moveTo(x(start), zero)
        ..lineTo(x(start), top(bal, m));
      for (var i = 0; i < f.steps.length; i++) {
        final s = f.steps[i];
        gray.lineTo(x(s.date), top(bal, m));
        bal = s.balance;
        m = mine[i];
        gray.lineTo(x(s.date), top(bal, m));
      }
      gray
        ..lineTo(x(end), top(bal, m))
        ..lineTo(x(end), zero)
        ..close();
      final whole = Path.from(path)
        ..lineTo(x(end), zero)
        ..lineTo(x(start), zero)
        ..close();
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, 0, size.width, zero));
      canvas.drawPath(
        Path.combine(PathOperation.difference, whole, gray),
        Paint()..color = Mid.blue.withValues(alpha: 0.32),
      );
      canvas.drawPath(gray, Paint()..color = Mid.ink.withValues(alpha: 0.2));
      canvas.restore();
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round;
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, size.width, zero));
    canvas.drawPath(path, line..color = Mid.blue);
    canvas.restore();
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, zero, size.width, size.height));
    canvas.drawPath(path, line..color = f.owed ? Mid.blue : Mid.coral);
    canvas.restore();
    final dash = Paint()
      ..color = Mid.rule
      ..strokeWidth = 1;
    for (var dx = pad; dx < size.width - pad; dx += 8) {
      canvas.drawLine(Offset(dx, zero), Offset(dx + 4, zero), dash);
    }
    // Its lowest day.
    if (!f.owed && f.steps.isNotEmpty) {
      canvas.drawCircle(
        Offset(x(f.lowDate), y(f.low)),
        4,
        Paint()..color = f.low < 0 ? Mid.coral : Mid.ink2,
      );
    }
    // The day the money the account has today is all spent (#811): a gold
    // dot on the line, ringed so it stands off it.
    final spentAt = f.mineSpentAt;
    if (partsOf(f).spentBy != null && spentAt != null) {
      final dot = Offset(x(f.steps[spentAt].date), y(f.steps[spentAt].balance));
      canvas.drawCircle(dot, 4.5, Paint()..color = Mid.gold);
      canvas.drawCircle(
        dot,
        4.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Mid.card,
      );
    }
    if (pick case (final a, final b)) {
      final l = min(a, b).clamp(0.0, size.width);
      final r = max(a, b).clamp(0.0, size.width);
      canvas.drawRect(
        Rect.fromLTRB(l, 0, r, size.height),
        Paint()..color = Mid.blue.withValues(alpha: 0.16),
      );
      final edge = Paint()
        ..color = Mid.blue
        ..strokeWidth = 1.5;
      canvas.drawLine(Offset(l, 0), Offset(l, size.height), edge);
      canvas.drawLine(Offset(r, 0), Offset(r, size.height), edge);
    }
  }

  @override
  bool shouldRepaint(_PhoneForecastPainter old) =>
      !identical(old.f, f) || old.pick != pick;
}
