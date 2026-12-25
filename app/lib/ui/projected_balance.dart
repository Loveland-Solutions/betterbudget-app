import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/forecast.dart';
import '../domain/forecast_bars.dart';
import '../domain/ledger.dart';
import 'balance_header.dart' show WarnUnder, WarnUnderChip;
import 'data_words.dart';
import 'entry_row.dart' show Calendar;
import 'forecast_words.dart';
import 'language.dart';
import 'register.dart' show BarButton, Hoverable;
import 'theme.dart';

// "Projected Balance*" beside a bank account's balances (owner, 2026-12-25,
// #405, #830): a bar for what is left before each payday, or at the lowest
// point of each month, and the sum of a bar in place of the transactions.
// Nothing here is green: none of it is money there is now.

/// A date in the bars' words, with its year once it could be this year's.
String _day(Words t, DateTime d, DateTime today) =>
    d.isBefore(DateTime(today.year + 1, today.month, today.day))
    ? sayDate(t, d)
    : sayFullDate(t, d);

/// "Runs out on 09.03", as the card and the sidebar say it.
String runsOutSays(Words t, DateTime on, DateTime today) =>
    on == today ? t.planRunsOutToday : t.planRunsOutZero(_day(t, on, today));

/// The card's right two thirds.
class ProjectedBalance extends StatelessWidget {
  const ProjectedBalance({
    super.key,
    required this.bars,
    required this.ahead,
    required this.floor,
    required this.open,
    required this.onAhead,
    required this.onBar,
    required this.onAddPay,
  });

  final ForecastBars bars;
  final BarsAhead ahead;

  /// The amount to be warned under (#407); 0 for none.
  final int floor;

  /// The bar whose sum is shown.
  final ForecastBar? open;
  final ValueChanged<BarsAhead> onAhead;
  final ValueChanged<ForecastBar> onBar;

  /// Until there is regular income; null once there is.
  final VoidCallback? onAddPay;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final today = bars.today;
    final (String, Color, VoidCallback)? says;
    if (bars.working < 0) {
      says = (t.planBelowZeroNow, Mid.coral, () => onBar(bars.stretches.first));
    } else if (bars.runsOut case final r?) {
      says = (
        runsOutSays(t, r.date, today),
        Mid.coral,
        () => onBar(bars.shortBar!),
      );
    } else if (bars.goesUnder(floor) case final u?) {
      final amount = roundedIn(context, floor);
      says = (
        u.date == today
            ? t.forecastUnderToday(amount)
            : t.forecastUnderOn(amount, _day(t, u.date, today)),
        Mid.gold,
        () => onBar(bars.stretches.firstWhere((b) => b.has(u.date))),
      );
    } else if (onAddPay case final add?) {
      says = (t.barsAddPay, Mid.blue, add);
    } else {
      says = null;
    }
    return Column(
      key: const ValueKey('projected-balance'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                t.barsTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: onest(16.5, weight: 600),
              ),
            ),
            _AheadChoice(ahead: ahead, today: today, onAhead: onAhead),
          ],
        ),
        const SizedBox(height: 4),
        Expanded(
          child: _Chart(
            bars: bars.view(ahead),
            today: today,
            floor: floor,
            open: open,
            onBar: onBar,
          ),
        ),
        const SizedBox(height: 5),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: says == null
                  ? const SizedBox()
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: Hoverable(
                        key: const ValueKey('projected-says'),
                        onTap: says.$3,
                        builder: (hover) => Text(
                          says!.$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              onest(
                                14.5,
                                weight: 600,
                                color: says.$2,
                                tabular: true,
                              ).copyWith(
                                decoration: hover
                                    ? TextDecoration.underline
                                    : null,
                                decorationColor: says.$2,
                              ),
                        ),
                      ),
                    ),
            ),
            const SizedBox(width: 12),
            Text(t.barsNote, style: onest(11.5, color: Mid.ink2)),
          ],
        ),
      ],
    );
  }
}

/// How far ahead: a dropdown (owner, 2026-12-25: "Don't you think this
/// should be a dropdown?") whose last line opens the calendar in its place.
class _AheadChoice extends StatefulWidget {
  const _AheadChoice({
    required this.ahead,
    required this.today,
    required this.onAhead,
  });
  final BarsAhead ahead;
  final DateTime today;
  final ValueChanged<BarsAhead> onAhead;

  @override
  State<_AheadChoice> createState() => _AheadChoiceState();
}

class _AheadChoiceState extends State<_AheadChoice> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  final _focus = FocusNode(debugLabel: 'projected-ahead');
  FocusNode? _returnFocus;
  var _calendar = false;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_portal.isShowing) return _close();
    _returnFocus = FocusManager.instance.primaryFocus;
    setState(() {
      _calendar = false;
      _portal.show();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _close() {
    if (!_portal.isShowing) return;
    setState(_portal.hide);
    _returnFocus?.requestFocus();
  }

  void _pick(BarsAhead ahead) {
    _close();
    if (ahead.stored != widget.ahead.stored) widget.onAhead(ahead);
  }

  static String _name(Words t, int months) =>
      months == 12 ? t.barsAheadYear : t.barsAheadMonths(months);

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final until = widget.ahead.until;
    return TapRegion(
      groupId: _link,
      onTapOutside: (_) => _close(),
      child: CompositedTransformTarget(
        link: _link,
        child: OverlayPortal(
          controller: _portal,
          overlayChildBuilder: (context) => CompositedTransformFollower(
            link: _link,
            targetAnchor: Alignment.bottomRight,
            followerAnchor: Alignment.topRight,
            offset: const Offset(0, 6),
            child: Align(
              alignment: Alignment.topRight,
              child: TapRegion(
                groupId: _link,
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.escape): _close,
                  },
                  child: Focus(
                    focusNode: _focus,
                    child: _calendar ? _days() : _menu(t),
                  ),
                ),
              ),
            ),
          ),
          child: Hoverable(
            key: const ValueKey('projected-ahead'),
            onTap: _toggle,
            builder: (hover) => Container(
              padding: const EdgeInsets.fromLTRB(12, 4, 7, 4),
              decoration: BoxDecoration(
                color: hover ? Mid.hover : null,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Mid.ink2.withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    until == null
                        ? _name(t, widget.ahead.months!)
                        : t.barsAheadUntil(fullDate(until)),
                    style: onest(13, weight: 600, tabular: true),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: Mid.ink2,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _days() => Calendar(
    key: const ValueKey('projected-calendar'),
    selected: widget.ahead.until,
    today: widget.today,
    earliest: ForecastSpan.firstCustom(widget.today),
    latest: ForecastSpan.lastCustom(widget.today),
    scheduleNote: false,
    onPick: (d) => _pick(BarsAhead.until(d)),
  );

  Widget _menu(Words t) {
    Widget item(String key, String label, bool chosen, VoidCallback onTap) =>
        Hoverable(
          key: ValueKey('projected-ahead-$key'),
          onTap: onTap,
          builder: (hover) => Container(
            constraints: const BoxConstraints(minHeight: 34),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: chosen || hover ? Mid.hover : null,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: onest(14, weight: chosen ? 600 : 500),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 18,
                  child: chosen
                      ? Icon(Icons.check_rounded, size: 18, color: Mid.ink)
                      : null,
                ),
              ],
            ),
          ),
        );
    return Material(
      key: const ValueKey('projected-menu'),
      color: Mid.raised,
      elevation: 12,
      shadowColor: Colors.black,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Mid.rule),
      ),
      child: SizedBox(
        width: 200 * max(1, MediaQuery.textScalerOf(context).scale(10) / 10),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final n in BarsAhead.offered)
                item(
                  '$n',
                  _name(t, n),
                  widget.ahead.months == n,
                  () => _pick(BarsAhead.months(n)),
                ),
              item(
                'custom',
                t.barsAheadCustom,
                widget.ahead.until != null,
                () => setState(() => _calendar = true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chart extends StatelessWidget {
  const _Chart({
    required this.bars,
    required this.today,
    required this.floor,
    required this.open,
    required this.onBar,
  });
  final List<ForecastBar> bars;
  final DateTime today;
  final int floor;
  final ForecastBar? open;
  final ValueChanged<ForecastBar> onBar;

  static final _amountStyle = onest(13, weight: 600, tabular: true);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final t = context.t;
      final scaler = MediaQuery.textScalerOf(context);
      final scale = scaler.scale(10) / 10;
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

      final width = box.maxWidth, n = bars.length, each = width / n;
      final line = 18.0 * scale;
      final lefts = [for (final b in bars) b.left];
      final top = max(0, lefts.reduce(max)), low = min(0, lefts.reduce(min));
      // The dates' line, and one for amounts above the bars and, when any
      // goes below zero, under them.
      final tall = max(8.0, box.maxHeight - line * (low < 0 ? 3 : 2) - 3);
      double high(int v) => top == low ? 0 : v.abs() * tall / (top - low);
      final zero = line + high(top);
      final barWidth = min(n < 3 ? 64.0 : 42.0, max(5.0, each - 18));
      Rect rect(int i) {
        final h = max(high(lefts[i]), 2.0);
        return Rect.fromLTWH(
          i * each + (each - barWidth) / 2,
          lefts[i] < 0 ? zero : zero - h,
          barWidth,
          h,
        );
      }

      // Every amount when they fit; else the ones that matter first: the
      // first short bar, the lowest, the thinnest above zero, the ends.
      final says = [for (final v in lefts) roundedIn(context, v)];
      final first = [
        lefts.indexWhere((v) => v <= 0),
        lefts.indexOf(lefts.reduce(min)),
        if (lefts.where((v) => v > 0) case final above when above.isNotEmpty)
          lefts.indexOf(above.reduce(min)),
      ];
      final placed = <int, Rect>{};
      for (final i in {...first, 0, n - 1, for (var i = 0; i < n; i++) i}) {
        if (i < 0) continue;
        final w = wide(says[i], _amountStyle);
        final r = rect(i);
        final x = min(max(0.0, r.center.dx - w / 2), max(0.0, width - w));
        var at = Rect.fromLTWH(
          x,
          lefts[i] < 0 ? r.bottom : r.top - line,
          w,
          line,
        );
        // A taller bar beside it would run through the words: those that
        // must be said go over it, the others wait for the mouse.
        final beside = [
          for (var j = 0; j < n; j++)
            if (j != i && rect(j).deflate(1).overlaps(at)) rect(j),
        ];
        if (beside.isNotEmpty) {
          if (!first.contains(i)) continue;
          at = at.translate(
            0,
            lefts[i] < 0
                ? beside.map((b) => b.bottom).reduce(max) - at.top
                : beside.map((b) => b.top).reduce(min) - at.bottom,
          );
        }
        final apart = Rect.fromLTRB(
          at.left - 4,
          at.top,
          at.right + 4,
          at.bottom,
        );
        if (placed.values.any((p) => p.overlaps(apart))) continue;
        placed[i] = at;
      }

      final months = bars.first.month != null;
      String under(ForecastBar b) => months
          ? t.monthShortNames.split('|')[b.month!.month - 1]
          : shortDate(b.to);
      final dateStyle = onest(13, tabular: true);
      // Every second or third one where they'd run into each other.
      final widest = [for (final b in bars) wide(under(b), dateStyle)]
          .reduce(max);
      final every = max(1, ((widest + 6) / each).ceil());

      Widget column(int i) {
        final b = bars[i];
        final color = b.left <= 0
            ? Mid.coral
            : b.left < floor
            ? Mid.gold
            : Mid.blue;
        final chosen = open != null && open!.from == b.from && open!.to == b.to;
        final r = rect(i);
        return Positioned(
          left: i * each,
          width: each,
          top: 0,
          bottom: 0,
          child: Tooltip(
            message: months
                ? t.barsLowestIn(monthName(t, b.month!.month), says[i])
                : t.barsLeftOnAmount(_day(t, b.to, today), says[i]),
            child: Hoverable(
              key: ValueKey('forecast-pick-$i'),
              onTap: () => onBar(b),
              builder: (hover) => DecoratedBox(
                decoration: BoxDecoration(
                  color: chosen
                      ? Mid.raised
                      : hover
                      ? Mid.hover
                      : null,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      left: (each - barWidth) / 2,
                      top: r.top,
                      width: barWidth,
                      height: r.height,
                      child: DecoratedBox(
                        key: ValueKey('forecast-bar-$i'),
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(
                            min(4, r.height / 2),
                          ),
                        ),
                      ),
                    ),
                    if (i % every == 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: line,
                        child: OverflowBox(
                          minWidth: 0,
                          maxWidth: double.infinity,
                          child: Text(
                            under(b),
                            maxLines: 1,
                            softWrap: false,
                            style: dateStyle.copyWith(
                              color: b.left <= 0
                                  ? Mid.coral
                                  : chosen
                                  ? Mid.ink
                                  : Mid.ink2,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      return Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < n; i++) column(i),
          Positioned(
            left: 0,
            right: 0,
            top: zero,
            height: 1,
            child: ColoredBox(color: Mid.ink3),
          ),
          for (final MapEntry(key: i, value: at) in placed.entries)
            Positioned(
              left: at.left,
              top: at.top,
              child: IgnorePointer(
                child: Text(
                  says[i],
                  key: ValueKey('forecast-amount-$i'),
                  maxLines: 1,
                  softWrap: false,
                  style: _amountStyle.copyWith(
                    color: lefts[i] <= 0 ? Mid.coral : Mid.ink,
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// The sum of the bar clicked, in place of the transactions: what there
/// was, each thing that comes and goes, a line, and what is left.
class BarSum extends StatelessWidget {
  const BarSum({
    super.key,
    required this.data,
    required this.account,
    required this.bars,
    required this.bar,
    required this.floor,
    required this.onBack,
    required this.onOpenRow,
    required this.onWarnUnder,
    required this.maybePaid,
    required this.onShowMaybePaid,
  });

  final LedgerData data;
  final AccountInfo account;
  final ForecastBars bars;
  final ForecastBar bar;
  final int floor;
  final VoidCallback onBack;

  /// Shows a line's scheduled row in the list.
  final ValueChanged<RegisterRow> onOpenRow;
  final ValueChanged<int> onWarnUnder;

  /// Bills counted here that a row already in may have paid.
  final int maybePaid;
  final VoidCallback? onShowMaybePaid;

  bool get _first => bar.from == bars.today;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    String day(DateTime d) => _day(t, d, bars.today);
    var stripe = false;
    Widget line(
      String date,
      String name,
      int amount, {
      bool signed = true,
      bool total = false,
      VoidCallback? onTap,
      String? note,
      Key? key,
    }) {
      final shaded = !total && (stripe = !stripe);
      Widget draw(bool hover) => Container(
        constraints: const BoxConstraints(minHeight: 38),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: hover && onTap != null
              ? Mid.raised
              : shaded
              ? Mid.card
              : null,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 72,
              child: Text(
                date,
                style: onest(13.5, color: Mid.ink2, tabular: true),
              ),
            ),
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: name,
                  children: [
                    if (note != null)
                      TextSpan(
                        text: ' · $note',
                        style: onest(13, color: Mid.note),
                      ),
                  ],
                ),
                style: onest(total ? 16 : 14, weight: total ? 600 : 400),
              ),
            ),
            const SizedBox(width: 16),
            Text(
              '${signed && amount > 0 ? '+' : ''}${roundedIn(context, amount)}',
              style: onest(
                total ? 18 : 14,
                weight: total ? 700 : 500,
                color: total && amount < 0 ? Mid.coral : Mid.ink,
                tabular: true,
              ),
            ),
          ],
        ),
      );
      return onTap == null
          ? KeyedSubtree(key: key, child: draw(false))
          : Hoverable(key: key, onTap: onTap, builder: draw);
    }

    return Container(
      key: const ValueKey('forecast-sum'),
      decoration: BoxDecoration(
        color: Mid.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Mid.rule),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
            child: Row(
              children: [
                BarButton(
                  key: const ValueKey('forecast-back'),
                  label: t.barsBack,
                  leading: Icon(
                    Icons.arrow_back_rounded,
                    size: 15,
                    color: Mid.ink2,
                  ),
                  onTap: onBack,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${shortDate(bar.from)}–${shortDate(bar.to)}',
                    style: onest(15, weight: 600, tabular: true),
                  ),
                ),
                WarnUnderChip(
                  warn: WarnUnder(
                    amount: floor,
                    currency: account.currency,
                    accountName: account.name,
                    onChange: onWarnUnder,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  line(
                    '',
                    _first
                        ? t.barsToday
                        : t.barsLeftOn(
                            day(
                              DateTime(
                                bar.from.year,
                                bar.from.month,
                                bar.from.day - 1,
                              ),
                            ),
                          ),
                    bar.opening,
                    signed: false,
                  ),
                  for (final (i, l) in bar.lines.indexed)
                    if (l.row case final r?)
                      line(
                        shortDate(l.date),
                        _name(t, r, l.kind == BarLineKind.goal),
                        r.amount,
                        key: ValueKey('forecast-line-$i'),
                        note: l.kind == BarLineKind.goal
                            ? null
                            : overdueNoteIn(t, r, l.date),
                        onTap: r.txnId == 0 ? null : () => onOpenRow(r),
                      )
                    else
                      line(
                        '',
                        _whatFor(t, l),
                        l.amount,
                        key: ValueKey('forecast-line-$i'),
                      ),
                  Container(
                    height: 2,
                    margin: const EdgeInsets.fromLTRB(14, 6, 14, 4),
                    color: bar.left < 0 ? Mid.coral : Mid.blue,
                  ),
                  line(
                    '',
                    t.barsLeftOn(day(bar.to)),
                    bar.left,
                    key: const ValueKey('forecast-left'),
                    signed: false,
                    total: true,
                  ),
                  ..._notes(context),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// What the sum leaves out until the person says, each a click from where
  /// it is put right.
  List<Widget> _notes(BuildContext context) {
    final t = context.t;
    Widget note(String key, String text, VoidCallback? onTap) => Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Hoverable(
          key: ValueKey(key),
          onTap: onTap,
          builder: (hover) => Text(
            text,
            style: onest(13.5, color: Mid.ink2, tabular: true).copyWith(
              decoration: hover && onTap != null
                  ? TextDecoration.underline
                  : null,
              decorationColor: Mid.ink2,
            ),
          ),
        ),
      ),
    );
    // Only what the lines above can't say: more put aside than the account
    // holds, or a Safety net nothing says the account of.
    final kept = !_first
        ? null
        : builtUpIn(
            data,
            account,
            today: bars.today,
            until: bars.today,
            funds: false,
          );
    final aside = kept == null
        ? ''
        : builtUpSays(
            t,
            kept.amount > bars.working
                ? kept
                : (
                    amount: 0,
                    names: const [],
                    byCategory: const {},
                    noAccount: kept.noAccount,
                  ),
            account: account.name,
            holds: max(0, bars.working),
            money: (v) => roundedIn(context, v.abs()),
          );
    return [
      if (aside.isNotEmpty) note('forecast-put-aside', aside, null),
      if (bars.needsPay case final l? when bar.has(l.date))
        note(
          'forecast-needs-pay',
          t.barsNeedsPay(
            _name(t, l.row!, l.kind == BarLineKind.goal),
            _day(t, l.date, bars.today),
          ),
          l.row!.txnId == 0 ? null : () => onOpenRow(l.row!),
        ),
      if (_first)
        for (final r in bars.late)
          note(
            'forecast-late',
            t.barsLate(
              rowPayee(t, r),
              roundedIn(context, r.amount),
              sayDate(t, r.date),
            ),
            () => onOpenRow(r),
          ),
      if (_first && maybePaid > 0)
        note(
          'forecast-maybe-paid',
          t.forecastMaybePaid(maybePaid),
          onShowMaybePaid,
        ),
    ];
  }

  String _whatFor(Words t, BarLine l) {
    final names = [for (final id in l.of) data.accounts[id]?.name].nonNulls;
    switch (l.kind) {
      case BarLineKind.owed:
        return t.barsOwed(names.first);
      case BarLineKind.putAside:
        return t.barsPutAside(names.join(', '));
      case BarLineKind.fromPutAside:
        return t.barsFromPutAside(names.join(', '));
      case BarLineKind.row || BarLineKind.goal || BarLineKind.spending:
        final account = data.accounts[l.of.first];
        if (account != null && account.isBalanceSheet) {
          return account.isCash
              ? t.barsWallet(account.name)
              : t.barsCard(account.name);
        }
        return t.barsSpending(names.join(', '));
    }
  }
}

/// A payment by its category's name, as Budget has it; anything else by its
/// payee, or which way a transfer goes.
String _name(Words t, RegisterRow r, bool goal) =>
    (goal || r.planCategoryId != null) &&
        r.kind != RowKind.transfer &&
        r.categoryLabel.isNotEmpty
    ? r.categoryLabel
    : r.kind != RowKind.transfer
    ? rowPayee(t, r)
    : r.amount < 0
    ? t.planTransferTo(rowPayee(t, r))
    : t.planTransferFrom(rowPayee(t, r));
