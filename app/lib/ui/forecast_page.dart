import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/forecast.dart';
import '../domain/forecast_bars.dart';
import '../domain/ledger.dart';
import 'balance_header.dart' show WarnUnder, WarnUnderChip;
import 'data_words.dart';
import 'forecast_words.dart';
import 'language.dart';
import 'register.dart' show Hoverable;
import 'theme.dart';

// The Forecast page (owner, 2026-12-24, #405): one bank account's bars,
// each what is left just before money comes in, and under them the sum of
// the bar picked. Nothing here is green: none of it is money there is now.

class ForecastPage extends StatefulWidget {
  const ForecastPage({
    super.key,
    required this.data,
    required this.today,
    required this.accounts,
    required this.account,
    required this.runsOut,
    required this.onAccount,
    required this.onOpenRow,
    required this.onOpenAccount,
    required this.onAddPay,
    required this.onWarnUnder,
    required this.maybePaid,
    required this.onShowMaybePaid,
  });

  final LedgerData data;
  final DateTime today;

  /// The bank accounts to pick from, and the one shown; null with none.
  final List<AccountInfo> accounts;
  final AccountInfo? account;

  /// What the sidebar says of each account, beside its name in the list.
  final Map<int, String> runsOut;
  final ValueChanged<int> onAccount;

  /// Shows a line's scheduled row in the Ledger.
  final ValueChanged<RegisterRow> onOpenRow;

  /// Shows a card in the Ledger.
  final ValueChanged<int> onOpenAccount;

  /// Until there is regular income; null once there is.
  final VoidCallback? onAddPay;
  final ValueChanged<int> onWarnUnder;

  /// Bills counted here that a row already in may have paid.
  final int maybePaid;
  final VoidCallback? onShowMaybePaid;

  @override
  State<ForecastPage> createState() => _ForecastPageState();
}

class _ForecastPageState extends State<ForecastPage> {
  /// The first day of the bar picked; null for the one the page opens on.
  DateTime? _from;

  @override
  void didUpdateWidget(ForecastPage old) {
    super.didUpdateWidget(old);
    if (old.account?.id != widget.account?.id) _from = null;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final account = widget.account;
    final title = Text(
      t.planForecast,
      key: const ValueKey('forecast-title'),
      style: onest(22, weight: 600, letterSpacing: -0.3),
    );
    if (account == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            title,
            const SizedBox(height: 16),
            Text(t.barsNoBank, style: onest(14, color: Mid.ink2)),
          ],
        ),
      );
    }
    final bars = forecastBars(widget.data, account, today: widget.today);
    final picked = bars.ahead.indexWhere((b) => b.from == _from);
    final at = picked < 0 ? bars.telling : picked;
    final floor = ForecastFloor.of(widget.data, account);
    return CurrencyScope(
      currency: account.currency,
      child: Builder(
        builder: (context) => Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 10,
                  children: [
                    title,
                    _AccountPicker(
                      accounts: widget.accounts,
                      account: account,
                      runsOut: widget.runsOut,
                      onAccount: widget.onAccount,
                    ),
                    WarnUnderChip(
                      warn: WarnUnder(
                        amount: floor,
                        currency: account.currency,
                        accountName: account.name,
                        onChange: widget.onWarnUnder,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _Headline(bars: bars),
                ..._notes(context, bars, account, floor),
                const SizedBox(height: 18),
                _card(
                  child: _Chart(
                    bars: bars,
                    picked: at,
                    floor: floor,
                    onPick: (i) => setState(() => _from = bars.ahead[i].from),
                  ),
                ),
                const SizedBox(height: 16),
                _card(
                  padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
                  child: _Sum(
                    data: widget.data,
                    account: account,
                    today: widget.today,
                    bars: bars,
                    bar: bars.ahead[at],
                    onOpenRow: widget.onOpenRow,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _card({required Widget child, EdgeInsets? padding}) =>
      Container(
        padding: padding ?? const EdgeInsets.fromLTRB(24, 18, 24, 18),
        decoration: BoxDecoration(
          color: Mid.panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Mid.rule),
        ),
        child: child,
      );

  /// What the bars leave out or count twice until the person says, each a
  /// click from where it is put right.
  List<Widget> _notes(
    BuildContext context,
    ForecastBars bars,
    AccountInfo account,
    int floor,
  ) {
    final t = context.t;
    String day(DateTime d) => _day(t, d, widget.today);
    final end = day(bars.ahead.last.to);
    final kept = builtUpIn(
      widget.data,
      account,
      today: widget.today,
      until: bars.ahead[bars.telling].to,
      funds: false,
    );
    Widget note(String key, String text, VoidCallback? onTap, Color color) =>
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Hoverable(
              key: ValueKey(key),
              onTap: onTap,
              builder: (hover) => Text(
                text,
                style: onest(13.5, color: color, tabular: true).copyWith(
                  decoration: hover && onTap != null
                      ? TextDecoration.underline
                      : null,
                  decorationColor: color,
                ),
              ),
            ),
          ),
        );
    return [
      // Part of the figure above is spoken for: beside it, not under the
      // sum, so it isn't read as money to spare.
      if (kept != null)
        note(
          'forecast-put-aside',
          builtUpSays(
            t,
            kept,
            account: account.name,
            holds: bars.working,
            money: (v) => roundedIn(context, v.abs()),
          ),
          null,
          Mid.ink2,
        ),
      if (bars.shortBeyond case final b?)
        note(
          'forecast-short-beyond',
          b.left == 0
              ? t.planShortAheadZero(end, day(b.shortOn!))
              : t.planShortAhead(
                  end,
                  day(b.shortOn!),
                  roundedIn(context, b.left.abs()),
                ),
          null,
          Mid.coral,
        )
      else if (bars.underBeyond(floor) case final d?)
        note(
          'forecast-under-beyond',
          t.forecastUnderAhead(end, roundedIn(context, floor), day(d)),
          null,
          Mid.gold,
        ),
      if (bars.needsPay case final l?)
        note(
          'forecast-needs-pay',
          t.barsNeedsPay(_name(t, l.row!, l.isGoal), day(l.date)),
          l.isGoal || l.row!.txnId == 0 ? null : () => widget.onOpenRow(l.row!),
          Mid.ink,
        ),
      for (final c in cardsNotCounted(widget.data, account.id))
        note(
          'forecast-card-owed',
          t.barsCardOwed(c.card.name, roundedIn(context, c.amount)),
          () => widget.onOpenAccount(c.card.id),
          Mid.ink,
        ),
      for (final r in bars.late)
        note(
          'forecast-late',
          t.barsLate(
            rowPayee(t, r),
            roundedIn(context, r.amount),
            sayDate(t, r.date),
          ),
          () => widget.onOpenRow(r),
          Mid.ink,
        ),
      if (widget.maybePaid > 0)
        note(
          'forecast-maybe-paid',
          t.forecastMaybePaid(widget.maybePaid),
          widget.onShowMaybePaid,
          Mid.ink2,
        ),
      if (widget.onAddPay != null)
        note('add-pay', t.barsAddPay, widget.onAddPay, Mid.blue),
    ];
  }
}

/// The date with its year once the bars run into another.
String _day(Words t, DateTime d, DateTime today) =>
    d.year == today.year ? sayDate(t, d) : sayFullDate(t, d);

/// The one figure to see at a glance, on one line with what it is, as the
/// top of Budget has it: how short the account will be, or the least it
/// will hold.
class _Headline extends StatelessWidget {
  const _Headline({required this.bars});
  final ForecastBars bars;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final b = bars.ahead[bars.telling];
    final short = b.shortOn;
    String day(DateTime d) => _day(t, d, bars.today);
    // By the bar's end more may have gone out than on the day it runs out:
    // the figure is always the worse one, the bar's own.
    final says = short == null
        ? t.barsLeast(day(b.to))
        : b.left == 0
        ? t.barsNothingLeft(day(short))
        : b.left == b.shortAt
        ? t.barsShortOn(day(short))
        : t.barsShortBy(day(short), day(b.to));
    return Wrap(
      key: const ValueKey('forecast-headline'),
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 12,
      children: [
        Text(
          roundedIn(context, short == null ? b.left : b.left.abs()),
          key: const ValueKey('forecast-figure'),
          style: onest(
            32,
            height: 1.2,
            weight: 700,
            letterSpacing: -0.4,
            color: short == null ? Mid.ink : Mid.coral,
            tabular: true,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Text(says, style: onest(16, color: Mid.ink2, tabular: true)),
        ),
      ],
    );
  }
}

class _AccountPicker extends StatelessWidget {
  const _AccountPicker({
    required this.accounts,
    required this.account,
    required this.runsOut,
    required this.onAccount,
  });
  final List<AccountInfo> accounts;
  final AccountInfo account;
  final Map<int, String> runsOut;
  final ValueChanged<int> onAccount;

  @override
  Widget build(BuildContext context) {
    // Nothing to pick between: only whose forecast it is.
    final one = accounts.length < 2;
    final face = Container(
      padding: EdgeInsets.fromLTRB(12, 6, one ? 12 : 8, 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Mid.rule),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(
              account.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: onest(14, weight: 500),
            ),
          ),
          if (!one) ...[
            const SizedBox(width: 6),
            Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: Mid.ink2),
          ],
        ],
      ),
    );
    if (one) return face;
    return PopupMenuButton<int>(
      key: const ValueKey('forecast-account'),
      tooltip: '',
      position: PopupMenuPosition.under,
      color: Mid.raised,
      borderRadius: BorderRadius.circular(8),
      initialValue: account.id,
      onSelected: onAccount,
      itemBuilder: (_) => [
        for (final a in accounts)
          PopupMenuItem<int>(
            key: ValueKey('forecast-account-${a.id}'),
            value: a.id,
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    a.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: onest(14, weight: a.id == account.id ? 600 : 400),
                  ),
                ),
                if (runsOut[a.id] case final says?) ...[
                  const SizedBox(width: 12),
                  Text(
                    says,
                    style: onest(12.5, color: Mid.coral, tabular: true),
                  ),
                ],
              ],
            ),
          ),
      ],
      child: face,
    );
  }
}

class _Chart extends StatelessWidget {
  const _Chart({
    required this.bars,
    required this.picked,
    required this.floor,
    required this.onPick,
  });
  final ForecastBars bars;
  final int picked;
  final int floor;
  final ValueChanged<int> onPick;

  /// Under this a bar's amount and date no longer read.
  static const _least = 88.0;
  static const _barWidth = 46.0, _gap = 24.0;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final label = 22.0 * scale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(switch (bars.by) {
          BarsBy.payday => t.barsByPayday,
          BarsBy.moneyIn => t.barsByMoneyIn,
          BarsBy.month => t.barsByMonth,
          BarsBy.mixed => t.barsOnDates,
        }, style: onest(15, weight: 600)),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, box) {
            // A narrow window drops what was before what will be, then
            // scrolls sideways.
            final least = _least * scale;
            final room = ((box.maxWidth - _gap) / least).floor();
            final behind = bars.behind.sublist(
              max(0, bars.behind.length - max(0, room - bars.ahead.length)),
            );
            final n = behind.length + bars.ahead.length;
            final gap = behind.isEmpty ? 0.0 : _gap;
            // One bar or two don't stretch across the page.
            final each = ((box.maxWidth - gap) / n).clamp(least, 150.0);
            final all = [
              ...behind.map((b) => b.left),
              ...bars.ahead.map((b) => b.left),
            ];
            final top = max(0, all.reduce(max)), low = min(0, all.reduce(min));
            const tall = 200.0;
            double high(int v) => top == low ? 0 : v.abs() * tall / (top - low);

            Widget bar(int left, DateTime date, {int? i}) {
              final chosen = i == picked;
              final color = i == null
                  ? Mid.ink3
                  : left <= 0 || bars.ahead[i].shortOn != null
                  ? Mid.coral
                  : left < floor
                  ? Mid.gold
                  : Mid.blue;
              final h = max(high(left), 2.0);
              final amount = SizedBox(
                height: label,
                child: Center(
                  child: Shrink(
                    Text(
                      roundedIn(context, left),
                      style: onest(
                        13.5,
                        weight: 600,
                        color: i == null
                            ? Mid.ink2
                            : left < 0
                            ? Mid.coral
                            : Mid.ink,
                        tabular: true,
                      ),
                    ),
                  ),
                ),
              );
              final block = Center(
                child: Container(
                  key: i == null ? null : ValueKey('forecast-bar-$i'),
                  width: _barWidth,
                  height: h,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: left < 0
                        ? BorderRadius.vertical(
                            bottom: Radius.circular(min(5, h / 2)),
                          )
                        : BorderRadius.vertical(
                            top: Radius.circular(min(5, h / 2)),
                          ),
                  ),
                ),
              );
              Widget column(bool hover) => Container(
                width: each,
                decoration: BoxDecoration(
                  color: chosen
                      ? Mid.raised
                      : hover
                      ? Mid.hover
                      : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    SizedBox(
                      height: high(top) + label + 6,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (left >= 0) ...[amount, block],
                        ],
                      ),
                    ),
                    Container(height: 1, color: Mid.ink3),
                    if (low < 0)
                      SizedBox(
                        height: high(low) + label,
                        child: Column(
                          children: [
                            if (left < 0) ...[block, amount],
                          ],
                        ),
                      ),
                    SizedBox(
                      height: label + 10,
                      child: Center(
                        child: Shrink(
                          Text(
                            shortDate(date),
                            style: onest(
                              13,
                              weight: chosen ? 600 : 400,
                              color: chosen ? Mid.ink : Mid.ink2,
                              tabular: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
              return i == null
                  ? column(false)
                  : Hoverable(
                      key: ValueKey('forecast-pick-$i'),
                      onTap: () => onPick(i),
                      builder: column,
                    );
            }

            Widget half(String says, List<Widget> columns) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(says, style: onest(13, color: Mid.ink2)),
                ),
                Row(children: columns),
              ],
            );
            return CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                    onPick(max(0, picked - 1)),
                const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                    onPick(min(bars.ahead.length - 1, picked + 1)),
              },
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (behind.isNotEmpty) ...[
                        half(t.barsWas, [
                          for (final b in behind) bar(b.left, b.date),
                        ]),
                        Container(
                          width: 1,
                          margin: const EdgeInsets.symmetric(
                            horizontal: (_gap - 1) / 2,
                          ),
                          color: Mid.rule,
                        ),
                      ],
                      half(t.barsExpected, [
                        for (final (i, b) in bars.ahead.indexed)
                          bar(b.left, b.to, i: i),
                      ]),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// The picked bar as a sum on paper: what there was, each thing that comes
/// and goes, a line, and what is left.
class _Sum extends StatelessWidget {
  const _Sum({
    required this.data,
    required this.account,
    required this.today,
    required this.bars,
    required this.bar,
    required this.onOpenRow,
  });
  final LedgerData data;
  final AccountInfo account;
  final DateTime today;
  final ForecastBars bars;
  final ForecastBar bar;
  final ValueChanged<RegisterRow> onOpenRow;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final first = identical(bar, bars.ahead.first);
    String day(DateTime d) => _day(t, d, today);
    var stripe = false;
    Widget line(
      String date,
      String name,
      int amount, {
      bool signed = true,
      bool total = false,
      VoidCallback? onTap,
      String? note,
      int? i,
    }) {
      final shaded = !total && (stripe = !stripe);
      Widget draw(bool hover) => Container(
        constraints: const BoxConstraints(minHeight: 36),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                style: onest(total ? 15 : 14, weight: total ? 600 : 400),
              ),
            ),
            const SizedBox(width: 16),
            Text(
              '${signed && amount > 0 ? '+' : ''}${roundedIn(context, amount)}',
              style: onest(
                total ? 15 : 14,
                weight: total ? 600 : 400,
                color: total && amount < 0 ? Mid.coral : Mid.ink,
                tabular: true,
              ),
            ),
          ],
        ),
      );
      return onTap == null
          ? draw(false)
          : Hoverable(
              key: ValueKey('forecast-line-$i'),
              onTap: onTap,
              builder: draw,
            );
    }

    return Column(
      key: const ValueKey('forecast-sum'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Text(
            '${shortDate(bar.from)}–${shortDate(bar.to)}',
            style: onest(15, weight: 600, tabular: true),
          ),
        ),
        line(
          '',
          first
              ? t.barsToday
              : t.barsLeftOn(
                  day(
                    DateTime(bar.from.year, bar.from.month, bar.from.day - 1),
                  ),
                ),
          bar.opening,
          signed: false,
        ),
        for (final (i, l) in bar.lines.indexed)
          if (l.row case final r?)
            line(
              shortDate(l.date),
              _name(t, r, l.isGoal),
              r.amount,
              i: i,
              note: l.isGoal ? null : overdueNoteIn(t, r, l.date),
              onTap: l.isGoal || r.txnId == 0 ? null : () => onOpenRow(r),
            )
          else
            line('', _spentOn(t, l), l.amount),
        Container(
          height: 1,
          margin: const EdgeInsets.fromLTRB(12, 6, 12, 4),
          color: Mid.ink3,
        ),
        KeyedSubtree(
          key: const ValueKey('forecast-left'),
          child: line(
            '',
            t.barsLeftOn(day(bar.to)),
            bar.left,
            signed: false,
            total: true,
          ),
        ),
      ],
    );
  }

  /// What a line of planned spending is for: categories by name, or the
  /// wallet or card the bank pays out for.
  String _spentOn(Words t, BarLine l) {
    final account = data.accounts[l.spentOn.first];
    if (account != null && account.isBalanceSheet) {
      return account.isCash
          ? t.barsWallet(account.name)
          : t.barsCard(account.name);
    }
    return t.barsSpending(
      [for (final id in l.spentOn) data.accounts[id]?.name].nonNulls.join(', '),
    );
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
