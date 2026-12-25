import 'dart:math' show max, min;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/forecast.dart';
import '../domain/ledger.dart';
import '../domain/money.dart';
import 'amount_input.dart' show GroupedAmount;
import 'data_words.dart';
import 'forecast_words.dart';
import 'language.dart';
import 'entry_row.dart' show Calendar;
import 'register.dart' show BarButton, Hoverable;
import 'theme.dart';

class BalanceHeader extends StatelessWidget {
  const BalanceHeader({
    super.key,
    required this.summary,
    required this.forecast,
    this.floor = 0,
    required this.hoveredStatus,
    required this.activeStatus,
    required this.onStatusTap,
    required this.onOpenScheduled,
    required this.onReconcile,
    this.reconcile,
    this.owed = false,
    this.onAddPay,
    this.span = ForecastSpan.payPeriod,
    this.payPeriodEnd,
    this.customEnd,
    this.onSpan,
    this.onCustomEnd,
    this.budgeted = false,
    this.maybePaid = 0,
    this.onShowMaybePaid,
    this.onCount,
    this.lastCount,
    this.worstCase,
    this.putAside,
    this.projected,
  });

  /// A bank account's Projected Balance bars, in the card's right two
  /// thirds (owner, 2026-12-25: "The left side should take up 33.33%, the
  /// right should take up the rest"). [forecast] is null then.
  final Widget? projected;

  /// The money put aside for later that the forecast counts (#417): see
  /// [ForecastPanel].
  final PutAsideSays? putAside;

  /// The forecast's worst-case switches (#760); null while a reconcile is
  /// open.
  final WorstCase? worstCase;

  /// A cash account (#119): Count the cash… where Reconcile is on a bank
  /// account, and the sum says the last count and what came since, in
  /// place of Cleared and Uncleared, which nothing checks on cash.
  final VoidCallback? onCount;

  /// The newest count of a cash account: its day and what was counted.
  /// Null before the first.
  final ({DateTime date, int counted})? lastCount;

  /// No payday ahead: the forecast offers to put pay in.
  final VoidCallback? onAddPay;

  /// How far the forecast looks, the date a pay-period forecast would run
  /// to (null with no payday ahead here), and the choice being changed.
  final ForecastSpan span;
  final DateTime? payPeriodEnd;

  /// The day Custom… runs to, and a day being picked for it (#397).
  final DateTime? customEnd;
  final ValueChanged<ForecastSpan>? onSpan;
  final ValueChanged<DateTime>? onCustomEnd;

  /// A credit account: every amount here is what's owed, positive.
  final bool owed;

  /// Bills here a row already in may have paid, still counted until the
  /// person says (ADR 0004, "A bill paid another way"), and the click that
  /// shows the first.
  final int maybePaid;
  final VoidCallback? onShowMaybePaid;

  /// Some category has a plan or an amount assigned.
  final bool budgeted;

  /// Shown in place of the balance sum while reconciling.
  final Widget? reconcile;
  final VoidCallback? onReconcile;

  /// A forecast dot was clicked: show that scheduled transaction.
  /// Null while a reconcile is open: the register hides scheduled rows
  /// then, so the forecast offers no clicks into them (#395).
  final ValueChanged<RegisterRow>? onOpenScheduled;
  final AccountSummary summary;

  /// Null on a bank account, which has [projected] instead. A card's, what
  /// will be owed, and a wallet's are here.
  final Forecast? forecast;

  /// The amount to be warned under (#407): Working is amber below it.
  final int floor;

  /// Shared with the register: hovering a line here lights up matching rows,
  /// hovering a row's symbol lights up its line here.
  final ValueNotifier<Cleared?> hoveredStatus;
  final Cleared? activeStatus;
  final ValueChanged<Cleared> onStatusTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      // Lit from its top-left corner and lifted off the page: the header is
      // the page's one answer, so it is the one card that stands forward
      // (owner, 2026-11-10: "Can you make it pop?").
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: const Alignment(0.4, 1),
          colors: [Color.lerp(Mid.card, Mid.raised, 0.55)!, Mid.card],
          stops: const [0, 0.6],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Mid.rule),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: Mid.isLight ? 0.08 : 0.30),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: projected != null && reconcile == null
          ? _thirds(context, projected!)
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The balances take the width their own figures need; the chart
                  // takes everything left (owner, 2026-11-08). Pinned at 440 it
                  // sat against the right edge with dead space in the middle, and
                  // a wide window bought the chart nothing.
                  // A reconcile keeps its half; the balances are only as wide as
                  // their figures. As a `Flexible` the balances were offered half
                  // the card and the half they didn't use went to nobody.
                  if (reconcile case final r?)
                    Flexible(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(32, 22, 18, 20),
                        child: r,
                      ),
                    )
                  else ...[
                    _Balances(
                      s: summary,
                      owed: owed,
                      floor: floor,
                      hovered: hoveredStatus,
                      active: activeStatus,
                      onTap: onStatusTap,
                      onReconcile: onReconcile,
                      onCount: onCount,
                      lastCount: lastCount,
                    ),
                    // The balances are a pane of the card, not a box on it: its
                    // edge is this one rule and the card's own (owner, 2026-12-22).
                    if (forecast != null) Container(width: 1, color: Mid.rule),
                  ],
                  if (forecast case final forecast?)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(26, 22, 32, 20),
                        child: ForecastPanel(
                          forecast,
                          onOpen: onOpenScheduled,
                          onAddPay: onAddPay,
                          span: span,
                          payPeriodEnd: payPeriodEnd,
                          customEnd: customEnd,
                          onSpan: onSpan,
                          onCustomEnd: onCustomEnd,
                          budgeted: budgeted,
                          maybePaid: maybePaid,
                          onShowMaybePaid: onShowMaybePaid,
                          worstCase: worstCase,
                          putAside: putAside,
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  Widget _thirds(BuildContext context, Widget projected) => SizedBox(
    height: 204 * max(1, MediaQuery.textScalerOf(context).scale(10) / 10),
    child: LayoutBuilder(
      builder: (context, box) {
        // Never so narrow that a balance in the tens of millions can't be
        // read.
        final left = max(box.maxWidth / 3, 300.0);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              key: const ValueKey('sum-box'),
              width: left,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Center(
                  child: SizedBox(
                    height:
                        140 *
                        max(1, MediaQuery.textScalerOf(context).scale(10) / 10),
                    child: _Balances(
                      third: left - 32,
                      s: summary,
                      owed: owed,
                      floor: floor,
                      hovered: hoveredStatus,
                      active: activeStatus,
                      onTap: onStatusTap,
                      onReconcile: null,
                    ),
                  ),
                ),
              ),
            ),
            Container(
              width: 1,
              margin: const EdgeInsets.symmetric(vertical: 18),
              color: Mid.rule,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 24, 12),
                child: projected,
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// "Last reconciled on 12.10" and Reconcile at the end of a bank account's
/// title: its card has room for the balances and the bars alone (owner's
/// pick, 2026-12-25).
class ReconcileBar extends StatelessWidget {
  const ReconcileBar({
    super.key,
    required this.reconciledOn,
    required this.hovered,
    required this.active,
    required this.onStatusTap,
    required this.onReconcile,
  });

  final DateTime? reconciledOn;
  final ValueNotifier<Cleared?> hovered;
  final Cleared? active;
  final ValueChanged<Cleared> onStatusTap;
  final VoidCallback onReconcile;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: _ReconciledLine(
            on: reconciledOn,
            hovered: hovered,
            active: active,
            onTap: onStatusTap,
          ),
        ),
        const SizedBox(width: 6),
        BarButton(
          key: const ValueKey('reconcile'),
          label: t.planReconcile,
          onTap: onReconcile,
        ),
      ],
    );
  }
}

/// "Last reconciled on 12.10", which lists the reconciled rows when clicked,
/// or "Never reconciled": no lock and nothing to click, as nothing is locked.
class _ReconciledLine extends StatelessWidget {
  const _ReconciledLine({
    required this.on,
    required this.hovered,
    required this.active,
    required this.onTap,
  });

  final DateTime? on;
  final ValueNotifier<Cleared?> hovered;
  final Cleared? active;
  final ValueChanged<Cleared> onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final date = on;
    if (date == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: _Line.inset,
          vertical: 5,
        ),
        child: Shrink(
          Text(
            t.planNeverReconciled,
            maxLines: 1,
            softWrap: false,
            style: onest(13, color: Mid.ink2),
          ),
        ),
      );
    }
    return _StatusLine(
      status: Cleared.reconciled,
      // When matters here, not how much: no amount.
      label: t.planLastReconciled(sayDate(t, date)),
      hovered: hovered,
      active: active == Cleared.reconciled,
      onTap: () => onTap(Cleared.reconciled),
    );
  }
}

class _Balances extends StatelessWidget {
  const _Balances({
    this.floor = 0,
    this.third,
    required this.s,
    required this.hovered,
    required this.active,
    required this.onTap,
    required this.onReconcile,
    required this.owed,
    this.onCount,
    this.lastCount,
  });

  final VoidCallback? onCount;
  final ({DateTime date, int counted})? lastCount;
  final AccountSummary s;
  final bool owed;

  /// The width of the sum alone, in smaller type beside the bars; null for
  /// the pane beside a card's or a wallet's forecast.
  final double? third;

  /// The amount to be warned under (#407): Working is amber below it.
  final int floor;
  final VoidCallback? onReconcile;
  final ValueNotifier<Cleared?> hovered;
  final Cleared? active;
  final ValueChanged<Cleared> onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    // Paid past what was owed, the balance and the total both: every line is
    // then money the bank owes you, with no minus over "Bank owes you".
    final bankOwes = owed && s.cleared > 0 && s.working > 0;
    int shown(int v) => owed && !bankOwes ? -v : v;
    // Cash has no statement to be checked against, so neither the line nor
    // the button means anything on a wallet.
    Widget reconciled(VoidCallback reconcile) => Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: _ReconciledLine(
              on: s.reconciledOn,
              hovered: hovered,
              active: active,
              onTap: onTap,
            ),
          ),
        ),
        BarButton(
          key: const ValueKey('reconcile'),
          label: t.planReconcile,
          onTap: reconcile,
        ),
      ],
    );
    Widget pane({
      Key? key,
      required EdgeInsets padding,
      required Widget child,
    }) => Container(
      key: key,
      width: _Line.width(context) + 32,
      padding: padding,
      decoration: BoxDecoration(
        color: Mid.isLight ? Color.lerp(Mid.card, Mid.ground, 0.5) : Mid.panel,
        // Inside the card's own corners and border.
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(17)),
      ),
      child: child,
    );
    if (onCount case final count?) {
      // Cash: the balance, and the newest count's day and what was counted;
      // nothing before the first count.
      final c = lastCount;
      Widget part(String label, int amount) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 1.5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 140,
              child: Text(label, style: onest(13, color: Mid.ink3)),
            ),
            SizedBox(
              width: 150,
              child: Align(
                alignment: Alignment.centerRight,
                child: Money(
                  amount,
                  size: 13,
                  color: Mid.ink,
                  centsColor: Mid.ink,
                ),
              ),
            ),
          ],
        ),
      );
      return pane(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _TotalLine(amount: s.working),
                if (c != null) ...[
                  const SizedBox(height: 8),
                  KeyedSubtree(
                    key: const ValueKey('count-last'),
                    child: part(
                      t.countHeaderCounted(sayDate(t, c.date)),
                      c.counted,
                    ),
                  ),
                ],
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: BarButton(
                key: const ValueKey('count'),
                label: t.countButton,
                onTap: count,
              ),
            ),
          ],
        ),
      );
    }
    // A sum as it's written on paper: the account balance, the uncleared
    // transactions added or taken away, a line, and the working balance under
    // it, every digit under the one above (owner, 2026-12-22: "I want it show
    // like a regular math problem"). The two parts still double as the key to
    // the register's symbols.
    final look = _SumLook.of(
      context,
      [shown(s.cleared), shown(s.uncleared).abs()],
      total: shown(s.working),
      third: third,
    );
    final sum = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 4,
          child: _StatusLine(
            status: Cleared.cleared,
            label: t.planAccountBalance,
            amount: shown(s.cleared),
            look: look,
            hovered: hovered,
            active: active == Cleared.cleared,
            onTap: () => onTap(Cleared.cleared),
          ),
        ),
        // No "2 not cleared yet" beside it: the Uncleared (2)
        // button under the header holds the count.
        Expanded(
          flex: 4,
          child: _StatusLine(
            status: Cleared.uncleared,
            label: t.planUnclearedTransactions,
            amount: shown(s.uncleared),
            look: look,
            signed: true,
            hovered: hovered,
            active: active == Cleared.uncleared,
            onTap: () => onTap(Cleared.uncleared),
          ),
        ),
        // Under the sign and the figures only, as on paper.
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(right: _Line.inset),
            child: Container(
              key: const ValueKey('sum-line'),
              width: third == null
                  ? _Line._sign + _Line.amountWidth
                  : third! - _Line.inset * 2,
              height: 2,
              color: Mid.blue,
            ),
          ),
        ),
        Expanded(
          flex: 5,
          child: _SumTotal(
            amount: shown(s.working),
            owed: owed,
            bankOwes: owed && s.working > 0,
            floor: floor,
            look: look,
          ),
        ),
      ],
    );
    if (third != null) return sum;
    return pane(
      key: const ValueKey('sum-box'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The sum takes the height the forecast beside it gives the card,
          // up to where it would stop reading as a sum and look like a
          // table; what's left over goes evenly above and below it.
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 214),
                child: sum,
              ),
            ),
          ),
          if (onReconcile case final reconcile?) ...[
            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(horizontal: _Line.inset),
              color: Mid.rule,
            ),
            ConstrainedBox(
              key: const ValueKey('sum-foot'),
              constraints: const BoxConstraints(minHeight: 52),
              // The button brings the inset at its right with it.
              child: reconciled(reconcile),
            ),
          ],
        ],
      ),
    );
  }
}

/// How the amounts of the balance sum are drawn, so its digits stand one
/// under another: at one size, smaller for all three when one is too wide for
/// the column, never for one alone.
class _SumLook {
  const _SumLook(
    this.size, {
    required this.cents,
    this.label = 15,
    this.totalLabel = 17,
    double? total,
    this.third = false,
  }) : total = total ?? size;

  factory _SumLook.of(
    BuildContext context,
    List<int> parts, {
    required int total,
    double? third,
  }) {
    final scale = MediaQuery.textScalerOf(context).scale(_full) / _full;
    final amounts = [...parts, total];
    final currency = CurrencyScope.of(context);
    final cents = !currency.style.whole || amounts.any(currency.hasCents);
    final widest = [
      for (final a in amounts) _wide(_say(context, a, cents), 400),
    ].reduce(max);
    if (third != null) {
      // A third of the card: the names smaller, and the amounts as large as
      // the room beside the longest name lets all of them be.
      final label = third < 330 ? 12.5 : 13.5;
      final names = [
        context.t.planAccountBalance,
        context.t.planUnclearedTransactions,
      ].map((n) => _wide(n, 500) * label / _full).reduce(max);
      final room =
          third / scale -
          _Line.inset * 2 -
          _Line._mark -
          min(names, third * 0.5) -
          _Line._thirdSign -
          6;
      final size = min(third < 330 ? 16.5 : 18.0, _full * room / widest);
      return _SumLook(
        max(size, 9),
        cents: cents,
        label: label,
        totalLabel: label + 1,
        total: max(size, 9) * 7 / 6,
        third: true,
      );
    }
    // A pixel spare, or rounding leaves a shrunk amount a hair too wide.
    final room = (_Line.amountWidth - 1) / scale;
    return _SumLook(
      widest <= room ? _full : _full * room / widest,
      cents: cents,
    );
  }

  static const _full = 26.0;

  final double size;

  /// The answer's size: the parts' own in the pane, a little larger in the
  /// third.
  final double total;

  /// The sizes of the names.
  final double label, totalLabel;

  /// In a third of the card, where a name takes what the amount leaves.
  final bool third;

  /// Whether the amounts show cents. In a currency whose people leave out
  /// `,00` (rupiah), all three show them as soon as one has some, or its
  /// whole units would stand over another's cents.
  final bool cents;

  String say(BuildContext context, int minor) => _say(context, minor, cents);

  static String _say(BuildContext context, int minor, bool cents) =>
      moneyIn(context, minor, showCents: false) +
      (cents ? formatCents(minor, CurrencyScope.of(context)) : '');

  /// The width of [text] at [_full], measured ten times as large, since a
  /// painter rounds to whole pixels.
  static double _wide(String text, int weight) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: _style(_full * 10, weight)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = painter.width / 10;
    painter.dispose();
    return width;
  }

  /// No kerning, which would pull some digits out of their columns, and a
  /// spacing always given: a Text would take the theme's own, which the
  /// painter in [_wide] can't see.
  static TextStyle _style(double size, int weight, {double? spacing}) =>
      onest(size, weight: weight, letterSpacing: spacing ?? 0).copyWith(
        fontFeatures: const [
          FontFeature.tabularFigures(),
          FontFeature.disable('kern'),
        ],
      );

  TextStyle get style => _style(size, 400);

  /// [text] in bold, each character as wide as the plain one above it.
  TextSpan bold(String text, Color color) => TextSpan(
    children: [
      for (final c in text.characters)
        TextSpan(
          text: c,
          style: _style(
            total,
            700,
            spacing: (_wide(c, 400) - _wide(c, 700)) * total / _full,
          ).copyWith(color: color),
        ),
    ],
  );
}

/// One line of the balance sum: symbol, name, sign, amount.
class _Line extends StatelessWidget {
  const _Line({
    required this.status,
    required this.label,
    required this.amount,
    required this.look,
    required this.lit,
    this.signed = false,
  });

  /// The marks' column, so every name starts at one left edge.
  static const _mark = 26.0, _sign = 22.0, _thirdSign = 16.0;
  static const amountWidth = 211.0;

  /// From a line's edge, which shows when it's pointed at, to its words and
  /// figures.
  static const inset = 8.0;

  /// The names column. Both languages' longest name fits it.
  static const _label = 172.0;

  static double width(BuildContext context) =>
      inset * 2 + _mark + _label + _sign + amountWidth;

  final Cleared status;
  final String label;
  final int amount;
  final _SumLook look;
  final bool lit;

  /// The amount is added or taken away: its + or − stands by itself in front
  /// (none at zero), as in a sum on paper.
  final bool signed;

  @override
  Widget build(BuildContext context) {
    final style = look.style;
    final name = Align(
      alignment: Alignment.centerLeft,
      child: Shrink(
        Text(
          label,
          maxLines: 1,
          softWrap: false,
          style: onest(
            look.label,
            weight: 500,
            color: lit ? Mid.ink : Mid.ink2,
          ),
        ),
      ),
    );
    return Row(
      mainAxisSize: look.third ? MainAxisSize.max : MainAxisSize.min,
      children: [
        // The mark the register's rows carry.
        SizedBox(
          width: _mark,
          child: Align(
            alignment: Alignment.centerLeft,
            child: SizedBox.square(
              dimension: 16,
              child: FittedBox(child: StatusGlyph(status)),
            ),
          ),
        ),
        if (look.third)
          Expanded(child: name)
        else
          SizedBox(width: _label, child: name),
        SizedBox(
          width: look.third ? null : _sign + amountWidth,
          child: Row(
            mainAxisSize: look.third ? MainAxisSize.min : MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (signed && amount != 0)
                SizedBox(
                  width: look.third ? _thirdSign : _sign,
                  child: Text(
                    amount < 0 ? '−' : '+',
                    textAlign: look.third ? TextAlign.center : null,
                    style: style,
                  ),
                ),
              Text(
                look.say(context, signed ? amount.abs() : amount),
                key: ValueKey(signed ? 'sum-uncleared' : 'sum-account'),
                maxLines: 1,
                softWrap: false,
                style: style,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The answer to the sum, in the blue of the forecast's line, which starts at
/// this figure.
class _SumTotal extends StatelessWidget {
  const _SumTotal({
    required this.amount,
    required this.owed,
    required this.bankOwes,
    required this.floor,
    required this.look,
  });

  final int amount;
  final bool owed;

  /// A card or loan paid past what was owed.
  final bool bankOwes;
  final int floor;
  final _SumLook look;

  /// Coral below zero, amber under the amount to be warned under (#407);
  /// what's owed on a card is neither, since owing on a card is normal.
  Color get _color => owed
      ? Mid.blue
      : amount < 0
      ? Mid.coral
      : amount < floor
      ? Mid.gold
      : Mid.blue;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _Line.inset),
    child: Row(
      children: [
        // The two lines above have a mark, so the answer has one (owner,
        // 2026-12-22): the wallet you have to spend from, or a bill for
        // what's owed.
        SizedBox(
          width: _Line._mark,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Icon(
              owed
                  ? Icons.receipt_long_outlined
                  : Icons.account_balance_wallet_outlined,
              key: const ValueKey('sum-mark'),
              size: 18,
              color: _color,
            ),
          ),
        ),
        Expanded(
          child: Text(
            !owed
                ? context.t.planWorkingBalance
                : bankOwes
                ? context.t.planBankOwesYou
                : context.t.planOwed,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: onest(look.totalLabel, weight: 600),
          ),
        ),
        Text.rich(
          // "Bank owes you" says which way, so its amount has no minus.
          look.bold(look.say(context, owed ? amount.abs() : amount), _color),
          key: const ValueKey('sum-total'),
          maxLines: 1,
          softWrap: false,
        ),
      ],
    ),
  );
}

/// A cash account's balance, the header's one big number: there's no sum,
/// since nothing on cash waits to clear.
class _TotalLine extends StatelessWidget {
  const _TotalLine({required this.amount});
  final int amount;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _Line.width(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.t.planWorkingBalance,
          style: onest(13, weight: 500, color: Mid.ink2),
        ),
        // A balance in the hundreds of millions gets smaller, not cut.
        Shrink(
          Money(
            amount,
            size: 42,
            weight: 600,
            letterSpacing: -1.2,
            centsScale: 0.5,
            color: amount < 0 ? Mid.coral : Mid.ink,
          ),
        ),
      ],
    ),
  );
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({
    required this.status,
    required this.label,
    this.amount,
    this.look,
    required this.hovered,
    required this.active,
    required this.onTap,
    this.signed = false,
  });

  final Cleared status;
  final bool signed;

  final String label;

  /// Null: a line of text, not a line of the sum.
  final int? amount;
  final _SumLook? look;
  final ValueNotifier<Cleared?> hovered;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Cleared?>(
      valueListenable: hovered,
      builder: (context, h, _) {
        final pointed = h == status;
        final lit = pointed || active;
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = status,
          onExit: (_) {
            if (hovered.value == status) hovered.value = null;
          },
          child: GestureDetector(
            onTap: onTap,
            child: Stack(
              // The fill takes the line's whole height.
              fit: StackFit.passthrough,
              children: [
                // Filled only while pointed at; the one chosen, whose rows
                // the list shows, has a bar at its edge. With one fill for
                // both, two lines were lit at once.
                AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  padding: const EdgeInsets.symmetric(
                    horizontal: _Line.inset,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: pointed ? Mid.raised : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: amount == null
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: _Line._mark,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: SizedBox.square(
                                  dimension: 16,
                                  child: FittedBox(child: StatusGlyph(status)),
                                ),
                              ),
                            ),
                            // Smaller, not cut, where text is set large.
                            Flexible(
                              child: Shrink(
                                Text(
                                  label,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: onest(
                                    13,
                                    color: lit ? Mid.ink : Mid.ink2,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      : _Line(
                          signed: signed,
                          status: status,
                          label: label,
                          amount: amount!,
                          look: look!,
                          lit: lit,
                        ),
                ),
                if (active)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: Container(
                        width: 3,
                        height: 20,
                        decoration: BoxDecoration(
                          color: Mid.blue,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// "· ₮2,500,000 2 days late · not counted": money in the forecast leaves
/// out until it's confirmed. The amount, not a name: it says whether the
/// warning would clear if the money came, and names can be any length.
/// Clicking it opens that row (the first, when several), like a dot, since
/// confirming it is how it gets counted.
class _LateNote extends StatelessWidget {
  const _LateNote({
    required this.late,
    required this.today,
    required this.onOpen,
  });
  final List<RegisterRow> late;
  final DateTime today;
  final ValueChanged<RegisterRow>? onOpen;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final total = roundedIn(
      context,
      late.fold(0, (s, r) => s + r.amount).abs(),
    );
    // "+… in" says which way it goes: late bills are written the same way.
    final String what;
    if (late.length > 1) {
      what = t.planLateSeveral(total, late.length);
    } else {
      final days = daysBefore(late.single.date, today);
      what = days == 0 ? t.planLateToday(total) : t.planLateDays(total, days);
    }
    final open = onOpen;
    return Hoverable(
      key: const ValueKey('forecast-late'),
      onTap: open == null ? null : () => open(late.first),
      builder: (h) {
        final style = onest(12, color: Mid.ink, tabular: true).copyWith(
          decoration: h && open != null ? TextDecoration.underline : null,
          decorationColor: Mid.ink,
        );
        // Only the amount part shrinks: "not counted" explains the warning.
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // No leading "·": the note trailed the span control on one row
            // before, and now stands on a line of its own.
            Flexible(
              child: Text(
                what,
                style: style,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(t.planLateNotCounted, style: style, maxLines: 1),
          ],
        );
      },
    );
  }
}

/// A bill's name in the list and on a dot: the payee, or for a transfer
/// which way it goes.
String _payeeText(Words t, RegisterRow r) => r.kind != RowKind.transfer
    ? rowPayee(t, r)
    : r.amount < 0
    ? t.planTransferTo(rowPayee(t, r))
    : t.planTransferFrom(rowPayee(t, r));

/// The header's one chart. It exists to warn: most days it is quiet.
class ForecastPanel extends StatelessWidget {
  const ForecastPanel(
    this.f, {
    super.key,
    required this.onOpen,
    this.onAddPay,
    this.span = ForecastSpan.payPeriod,
    this.payPeriodEnd,
    this.customEnd,
    this.onSpan,
    this.onCustomEnd,
    this.budgeted = false,
    this.maybePaid = 0,
    this.onShowMaybePaid,
    this.worstCase,
    this.putAside,
  });
  final Forecast f;

  /// The money put aside for later that the line counts as there, said in
  /// a sentence (#417, [builtUpSays]); null with none.
  final PutAsideSays? putAside;

  /// The worst-case switches behind the Spending chip (#760); null while
  /// a reconcile is open, or where nothing offers them.
  final WorstCase? worstCase;

  /// Null while a reconcile is open. The chart and the bill list still
  /// read; nothing offers a click that has nowhere to go (#395).
  final ValueChanged<RegisterRow>? onOpen;
  final VoidCallback? onAddPay;

  /// Some category has a plan or an amount assigned: with no bills here
  /// even so, "Nothing has been budgeted" would be wrong, and the line
  /// above already says there are none.
  final bool budgeted;

  /// Bills a row already in may have paid: counted until the person says,
  /// so a line says so, and a click shows the first.
  final int maybePaid;
  final VoidCallback? onShowMaybePaid;

  /// How far it looks (owner's request, 2026-10-05): the small title is
  /// the control. [payPeriodEnd] names the pay-period choice by its date;
  /// without one, that choice isn't offered here.
  final ForecastSpan span;
  final DateTime? payPeriodEnd;

  /// The day Custom… runs to; null until a day is picked, or once the day
  /// picked has gone by.
  final DateTime? customEnd;
  final ValueChanged<ForecastSpan>? onSpan;
  final ValueChanged<DateTime>? onCustomEnd;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final payday = f.payday;
    String money(int v) => roundedIn(context, v.abs());
    final says = forecastSays(t, f, money);
    final headline = says.headline;
    // The budget's spending used to be a tail glued onto this line, as did
    // "N of them expected". Both are gone: the tooltip's "if the budget is
    // followed" covers the first, and the bill list's own rows say which are
    // expected (ADR 0004, "The forecast's chart does the talking").

    // Late money in, named so a warning without it makes sense.
    final late = f.late;
    // Pay is known but no bills are: a chart would be a flat line with a
    // jump, meaning nothing to someone new. Say what's known in words, and
    // what to add for the forecast to be worth something.
    final knownOnly =
        !f.owed &&
        payday != null &&
        f.billCount == 0 &&
        f.goalsTotal == 0 &&
        f.bandTotal == 0 &&
        // The chip that holds the switches stays reachable (code review).
        !(worstCase?.offered ?? false) &&
        !f.shortNow &&
        (f.paydayCounted || f.heldBack.isNotEmpty);
    // Words only for what the chart cannot show (owner, 2026-11-08: "I don't
    // need you to use language so much. Use the chart to explain"). With a
    // chart to read, the figures sit at their own points: the dip carries
    // its own figure and the line goes coral where it crosses ₮0, so a
    // headline would only say them again. Four things no line can draw keep
    // theirs: nothing scheduled at all, a wallet that has to be filled from
    // the bank, what a card is owed (the chart's figure can't say "owed"),
    // and a shortfall that only happens if money due today never arrives.
    final sayIt =
        f.steps.isEmpty ||
        f.takeOutBy != null ||
        f.owed ||
        f.late.any((r) => !r.date.isBefore(f.start) && r.amount > 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // A bill counted that may be paid already: a shortfall may not be.
        if (maybePaid > 0) ...[
          Hoverable(
            key: const ValueKey('forecast-maybe-paid'),
            onTap: onShowMaybePaid,
            builder: (hover) => Text(
              t.forecastMaybePaid(maybePaid),
              style: onest(12.5, color: Mid.ink2).copyWith(
                decoration: hover && onShowMaybePaid != null
                    ? TextDecoration.underline
                    : null,
                decorationColor: Mid.ink2,
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
        // The card's name and how far it looks share one row: two titles
        // were one too many, and the control sat above the figures it only
        // qualifies. "Until your income on 12.01" is gone with the dropdown
        // — the filled button says which length, and the date under the
        // chart's end says where it stops.
        Row(
          key: const ValueKey('forecast-horizon'),
          children: [
            Text(
              t.planForecast,
              key: const ValueKey('forecast-title'),
              style: onest(12.5, color: Mid.ink3),
            ),
            const SizedBox(width: 6),
            _WhatIsIt(hasBand: f.bandTotal > 0, atOnce: f.spendingAtOnce),
            const SizedBox(width: 10),
            // Mongolian's words for these are longer, and the card narrows
            // with the window: the row of buttons shrinks rather than
            // overflow or drop one.
            Expanded(
              child: _SpanChoice(
                span: span,
                payPeriodEnd: payPeriodEnd,
                today: f.start,
                customEnd: customEnd,
                onSpan: onSpan,
                onCustomEnd: onCustomEnd,
              ),
            ),
          ],
        ),
        if (late.isNotEmpty) ...[
          const SizedBox(height: 4),
          _LateNote(late: late, today: f.start, onOpen: onOpen),
        ]
        // Nothing to run to: the forecast can't say "until payday", so it
        // asks for pay, every time, until it has some.
        else if (!f.owed && payday == null && onAddPay != null) ...[
          const SizedBox(height: 4),
          Hoverable(
            key: const ValueKey('add-pay'),
            onTap: onAddPay,
            builder: (hover) => Text(
              t.planAddPay,
              style: onest(12, color: Mid.blue).copyWith(
                decoration: hover ? TextDecoration.underline : null,
                decorationColor: Mid.blue,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
        if (knownOnly) ...[
          const SizedBox(height: 8),
          Expanded(
            child: _KnownList(f: f, onOpen: onOpen, budgeted: budgeted),
          ),
          _PutAside(putAside?.call(f.end, money)),
        ] else ...[
          if (sayIt) ...[
            const SizedBox(height: 4),
            // An amount and a date: smaller rather than cut.
            Shrink(
              Text(
                headline,
                style: onest(
                  18,
                  weight: 500,
                  color: f.isShort ? Mid.coral : Mid.ink,
                  tabular: true,
                ),
                maxLines: 1,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Expanded(
            child: _ForecastBody(
              f: f,
              onOpen: onOpen,
              detailOf: (g) => forecastSays(t, g, money).detail,
              // A credit account keeps its own words: there a bill is a
              // charge and money in is a payment, and the signs run the
              // other way, so the key's "Money out −₮…" would read backwards.
              partsOf: (g) {
                final rail = _railOf(context, g, worstCase);
                return g.owed || rail.isEmpty
                    ? [
                        (null, forecastSays(t, g, money).detail),
                        // A goal paid from the card is no charge
                        // scheduled: said beside the card's sentence.
                        if (g.owed && g.goalsTotal > 0)
                          (_Part.out, t.planRailGoals(money(g.goalsTotal))),
                      ]
                    : rail;
              },
              worstCase: f.owed ? null : worstCase,
              putAside: putAside,
            ),
          ),
        ],
      ],
    );
  }
}

/// The sentence about money put aside for later that the line counts up to
/// a day ([builtUpSays]); null with none.
typedef PutAsideSays = String? Function(
  DateTime until,
  String Function(int) money,
);

/// Under the chart, whose line counts this money as there (#417).
class _PutAside extends StatelessWidget {
  const _PutAside(this.says);
  final String? says;

  @override
  Widget build(BuildContext context) => says == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            says!,
            key: const ValueKey('forecast-put-aside'),
            style: onest(12.5, color: Mid.ink2, tabular: true),
          ),
        );
}

/// The key to the chart, for [f]: the whole forecast, or the days zoomed
/// in on (#805), so the chips always count what the line draws.
List<(_Part?, String)> _railOf(
  BuildContext context,
  Forecast f,
  WorstCase? worstCase,
) {
  final t = context.t;
  String money(int v) => roundedIn(context, v.abs());
  // The key to the rail: what each tick is, counted on its own side with
  // its own sign. "4 bills" alone was wrong once the income had a tick
  // (owner, 2026-11-08).
  // Money moved between the person's own accounts is its own kind, named
  // by the word the register already puts on that row (owner, 2026-11-09:
  // "Money In / Money Out / Transfer"). The sign says which way it went,
  // as it does everywhere else, and each part shows only while there is
  // something for it. No counts: "4 money out" is not English, and the
  // rail's ticks are countable where they stand.
  return <(_Part?, String)>[
    if (f.billTotal > 0) (_Part.out, t.planRailOut(money(f.billTotal))),
    // What the savings goals are expected to take out (#418): dated, so
    // each has a tick with the money out, but named apart from it. A goal
    // is spent in several purchases and has no row to confirm.
    if (f.goalsTotal > 0) (_Part.out, t.planRailGoals(money(f.goalsTotal))),
    // What the budget plans to spend. It has no tick, because it has no
    // date: it is the band between the line and the dashed one above it.
    // Without it the card's own arithmetic stopped tying — the line ended
    // below what the bills and the income came to, and nothing on the
    // card accounted for the difference (#398).
    // While the switches are on offer the chip stays, even at nothing
    // left, so the switch that took it to nothing can be untaken (#760).
    if (f.spendingTotal > 0 || (worstCase?.offered ?? false))
      (
        _Part.spend,
        f.spendingAtOnce
            ? t.planRailSpendAtOnce(money(f.spendingTotal))
            : t.planRailSpend(money(f.spendingTotal)),
      ),
    // What's in the Funds, spent today: the second switch (#760).
    if (f.fundsTotal > 0) (_Part.spend, t.planRailFunds(money(f.fundsTotal))),
    if (f.moveOut > 0) (_Part.out, t.planRailMoveOut(money(f.moveOut))),
    if (f.moveIn > 0) (_Part.income, t.planRailMoveIn(money(f.moveIn))),
    if (f.rowSteps.any(
      (s) => s.row.amount > 0 && s.row.kind != RowKind.transfer,
    ))
      (
        _Part.income,
        t.planRailIn(
          money(
            f.rowSteps
                .where(
                  (s) => s.row.amount > 0 && s.row.kind != RowKind.transfer,
                )
                .fold(0, (a, s) => a + s.row.amount),
          ),
        ),
      ),
  ];
}

/// The three things a forecast is made of, as the key names them and the
/// chart draws them: dated money out (ticks under the rail), the budget's
/// day-to-day spending (the band), and money in (green ticks).
enum _Part { out, spend, income }

/// The key and the chart it explains. They share which part the pointer is
/// on, so pointing at a word in the key lights up its marks on the chart
/// (owner, 2026-11-10, sketch D: "interactive").
class _ForecastBody extends StatefulWidget {
  const _ForecastBody({
    required this.f,
    required this.onOpen,
    required this.detailOf,
    required this.partsOf,
    this.worstCase,
    this.putAside,
  });
  final PutAsideSays? putAside;
  final Forecast f;
  final ValueChanged<RegisterRow>? onOpen;

  /// The words under the title when there are no chips, and the chips, for
  /// the forecast as drawn: the whole of it or the days zoomed in on.
  final String Function(Forecast) detailOf;
  final List<(_Part?, String)> Function(Forecast) partsOf;
  final WorstCase? worstCase;

  @override
  State<_ForecastBody> createState() => _ForecastBodyState();
}

class _ForecastBodyState extends State<_ForecastBody> {
  final _lit = ValueNotifier<_Part?>(null);

  /// The days the person dragged across to look closer at (#805); null
  /// while the chart shows the whole forecast. Held here, not in the chart,
  /// so the chips above it count the same days the line draws.
  ({DateTime from, DateTime to})? _zoom;

  @override
  void didUpdateWidget(_ForecastBody old) {
    super.didUpdateWidget(old);
    // Another range: the stretch picked from the old one may not be in it.
    final z = _zoom;
    if (z != null &&
        (widget.f.start != old.f.start ||
            widget.f.end != old.f.end ||
            z.to.isAfter(widget.f.end))) {
      _zoom = null;
    }
  }

  void _zoomTo(DateTime from, DateTime to) =>
      setState(() => _zoom = (from: from, to: to));

  void _zoomOut() {
    if (_zoom != null) setState(() => _zoom = null);
  }

  @override
  void dispose() {
    _lit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final z = _zoom;
    final f = z == null ? widget.f : widget.f.zoomed(z.from, z.to);
    final parts = widget.partsOf(f);
    // A chip that goes away under the pointer never hears it leave, and
    // its part would stay lit on the next chart.
    if (_lit.value != null && !parts.any((p) => p.$1 == _lit.value)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _lit.value = null;
      });
    }
    final Widget key;
    if (f.rowSteps.isEmpty) {
      key = z != null && f.bandTotal == 0
          ? const SizedBox.shrink()
          : Text(
              widget.detailOf(f),
              style: onest(13, color: Mid.ink3, tabular: true),
            );
    } else {
      key = _BillsLink(
        parts: parts,
        f: f,
        onOpen: widget.onOpen,
        lit: _lit,
        worstCase: widget.worstCase,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Align(alignment: Alignment.centerLeft, child: key),
            ),
            // Which days are drawn, and the way back, on the chips' row and
            // not over the plot, where the line's high end runs (code review).
            if (z != null) ...[
              const SizedBox(width: 8),
              Text(
                context.t.forecastZoomedDays(
                  shortDate(f.start),
                  shortDate(f.end),
                ),
                key: const ValueKey('forecast-zoomed-days'),
                style: onest(11, color: Mid.ink3, tabular: true),
              ),
              const SizedBox(width: 8),
              _ZoomOut(onTap: _zoomOut),
            ],
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: ConstrainedBox(
            // The chart is what the card says now, so it sets the header's
            // height rather than taking what the balances beside it leave.
            // Not higher than this: the header would take a row off the
            // register, which is the page's real work.
            constraints: const BoxConstraints(minHeight: 132),
            child: _ForecastChart(
              f: f,
              bandBefore: z == null ? 0 : widget.f.bandBefore(z.from),
              startsToday: f.start == widget.f.start,
              zoomed: z != null,
              onZoom: _zoomTo,
              onZoomOut: _zoomOut,
              onOpen: widget.onOpen,
              lit: _lit,
              band: widget.worstCase?.band,
            ),
          ),
        ),
        // By the end of the days drawn: a goal dated after a zoomed stretch
        // still has its money in that line.
        _PutAside(
          widget.putAside?.call(f.end, (v) => roundedIn(context, v.abs())),
        ),
      ],
    );
  }
}

/// One word of the key: a sample of its mark, then its name and figure.
/// The sample is what makes a key a key; without it the line read as a
/// sentence with a link under it.
class _KeyChip extends StatelessWidget {
  const _KeyChip({
    required this.kind,
    required this.text,
    required this.lit,
    this.opens = false,
  });
  final _Part? kind;
  final String text;
  final ValueNotifier<_Part?> lit;

  /// It opens something of its own (the worst-case switches, #760): a
  /// chevron says so, as the line's own does for the bill list.
  final bool opens;

  @override
  Widget build(BuildContext context) {
    final kind = this.kind;
    final chip = ValueListenableBuilder<_Part?>(
      valueListenable: lit,
      builder: (context, on, _) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: kind != null && on == kind
              ? Mid.rowHover.withValues(alpha: 0.16)
              : Mid.chip,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Mid.rule),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (kind == _Part.spend)
              Container(
                width: 11,
                height: 8,
                decoration: BoxDecoration(
                  color: Mid.ink3.withValues(alpha: 0.4),
                  border: Border(top: BorderSide(color: Mid.ink3, width: 1.2)),
                ),
              )
            else if (kind != null)
              Container(
                // The same two marks as on the chart's rail.
                width: kind == _Part.income ? 4 : 2.8,
                height: kind == _Part.income ? 12 : 10,
                decoration: BoxDecoration(
                  color: kind == _Part.income ? Mid.green : Mid.ink2,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            if (kind != null) const SizedBox(width: 7),
            Text(
              text,
              maxLines: 1,
              style: onest(12.5, weight: 500, color: Mid.ink, tabular: true),
            ),
            if (opens) ...[
              const SizedBox(width: 2),
              Icon(Icons.tune_rounded, size: 13, color: Mid.ink2),
            ],
          ],
        ),
      ),
    );
    if (kind == null) return chip;
    return MouseRegion(
      onEnter: (_) => lit.value = kind,
      onExit: (_) {
        if (lit.value == kind) lit.value = null;
      },
      child: chip,
    );
  }
}

/// The forecast's worst-case switches (#760), as the ledger hands them to
/// the card: what each would take today, whether the Funds one is on, how
/// to change them, and what the band holds.
class WorstCase {
  const WorstCase({
    required this.today,
    required this.fundsOn,
    required this.onChange,
    required this.band,
  });
  final WorstToday today;
  final bool fundsOn;
  final void Function({bool? atOnce, bool? funds}) onChange;

  /// What the band is made of through a day: pointing at it lists it.
  final List<({String name, int amount})> Function(DateTime until) band;

  /// The Spending chip is there to hold the switches: the account pays
  /// some day-to-day category, or fills a wallet or card that does. An
  /// account with Funds alone has no such chip, and "Spending −₮0" would
  /// be noise (code review); the choice is the ledger's, so any other
  /// account's chip reaches it.
  bool get offered => today.dayToDay.isNotEmpty;
}

/// The amount an account's forecast warns under (#407), as the ledger
/// hands it to the card: 0 for none, and how to change it (0 takes it away).
class WarnUnder {
  const WarnUnder({
    required this.amount,
    required this.currency,
    required this.accountName,
    required this.onChange,
  });
  final int amount;
  final Currency currency;
  final String accountName;
  final ValueChanged<int> onChange;
}

/// "Warn under ₮500,000" at the end of the chips' row (owner, 2026-12-19,
/// #407, sketch A): a click opens a box under it to type the amount; Save
/// or Enter keeps it, Cancel, Esc or a click away leaves it as it was.
class WarnUnderChip extends StatefulWidget {
  const WarnUnderChip({super.key, required this.warn});
  final WarnUnder warn;

  @override
  State<WarnUnderChip> createState() => _WarnUnderChipState();
}

class _WarnUnderChipState extends State<WarnUnderChip> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  FocusNode? _returnFocus;

  void _toggle() {
    if (_portal.isShowing) return _close();
    _returnFocus = FocusManager.instance.primaryFocus;
    setState(_portal.show);
  }

  void _close() {
    if (!_portal.isShowing) return;
    setState(_portal.hide);
    _returnFocus?.requestFocus();
  }

  void _save(int amount) {
    _close();
    if (amount != widget.warn.amount) widget.warn.onChange(amount);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final warn = widget.warn;
    final set = warn.amount > 0;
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
            offset: const Offset(0, 8),
            child: Align(
              alignment: Alignment.topRight,
              child: TapRegion(
                groupId: _link,
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.escape): _close,
                  },
                  child: _WarnUnderCard(
                    warn: warn,
                    onSave: _save,
                    onCancel: _close,
                  ),
                ),
              ),
            ),
          ),
          child: Hoverable(
            key: const ValueKey('forecast-warn-under'),
            onTap: _toggle,
            builder: (hover) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: hover ? Mid.hover : Mid.chip,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: set ? Mid.gold.withValues(alpha: 0.6) : Mid.rule,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (set) ...[
                    // The chart's own mark for it: a short dashed line.
                    for (var i = 0; i < 2; i++)
                      Container(
                        width: 4,
                        height: 1.5,
                        margin: const EdgeInsets.only(right: 2),
                        color: Mid.gold,
                      ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    set
                        ? t.forecastWarnUnder(
                            formatRounded(warn.amount, currency: warn.currency),
                          )
                        : t.forecastWarnUnderNone,
                    maxLines: 1,
                    style: onest(
                      12.5,
                      weight: 500,
                      color: set ? Mid.ink : Mid.ink2,
                      tabular: true,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    _portal.isShowing
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: hover ? Mid.ink : Mid.ink3,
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

/// The box under "Warn under": what it does, the amount, and its buttons.
class _WarnUnderCard extends StatefulWidget {
  const _WarnUnderCard({
    required this.warn,
    required this.onSave,
    required this.onCancel,
  });
  final WarnUnder warn;
  final ValueChanged<int> onSave;
  final VoidCallback onCancel;

  @override
  State<_WarnUnderCard> createState() => _WarnUnderCardState();
}

class _WarnUnderCardState extends State<_WarnUnderCard> {
  late final _controller = TextEditingController(
    text: widget.warn.amount > 0
        ? '${formatWhole(widget.warn.amount, widget.warn.currency)}'
              '${widget.warn.currency.hasCents(widget.warn.amount) ? formatCents(widget.warn.amount, widget.warn.currency) : ''}'
        : '',
  );
  final _focus = FocusNode(debugLabel: 'forecast-warn-under-field');
  var _wrong = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focus.requestFocus();
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    final v = text.isEmpty ? 0 : parseAmount(text, widget.warn.currency);
    if (v == null || v < 0) {
      setState(() => _wrong = true);
      return;
    }
    widget.onSave(v);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final warn = widget.warn;
    return Material(
      key: const ValueKey('forecast-warn-under-card'),
      color: Mid.raised,
      elevation: 12,
      shadowColor: Colors.black,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 360,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t.forecastWarnUnderAsk(warn.accountName),
                style: onest(13, color: Mid.ink, weight: 500),
              ),
              const SizedBox(height: 4),
              Text(
                t.barsWarnHow,
                style: onest(12, color: Mid.ink2, height: 1.4),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('forecast-warn-under-field'),
                controller: _controller,
                focusNode: _focus,
                inputFormatters: [GroupedAmount(warn.currency)],
                style: onest(13.5, color: Mid.ink, tabular: true),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: '0',
                  suffixText: warn.currency.symbol,
                  errorText: _wrong ? t.forecastWarnUnderWrong : null,
                ),
                onChanged: (_) {
                  if (_wrong) setState(() => _wrong = false);
                },
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (warn.amount > 0)
                    BarButton(
                      key: const ValueKey('forecast-warn-under-off'),
                      label: t.forecastWarnUnderOff,
                      onTap: () => widget.onSave(0),
                    ),
                  const Spacer(),
                  BarButton(
                    key: const ValueKey('forecast-warn-under-cancel'),
                    label: t.planCancel,
                    onTap: widget.onCancel,
                  ),
                  Hoverable(
                    key: const ValueKey('forecast-warn-under-save'),
                    onTap: _submit,
                    builder: (hover) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: hover
                            ? Color.lerp(Mid.fill, Mid.ink, 0.12)
                            : Mid.fill,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        t.planSave,
                        style: onest(13, weight: 600, color: Mid.onFill),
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

/// The Spending chip as the worst-case switch (owner, 2026-12-15, #760,
/// sketch A: "the switch sits on the thing it changes"): a click opens two
/// checkboxes under it, each saying what it takes, by name and amount.
/// A tick redraws the chart behind it at once; Esc or a click away closes.
class _WorstSwitch extends StatefulWidget {
  const _WorstSwitch({
    super.key,
    required this.worst,
    required this.atOnce,
    required this.chip,
  });
  final WorstCase worst;
  final bool atOnce;
  final Widget chip;

  @override
  State<_WorstSwitch> createState() => _WorstSwitchState();
}

class _WorstSwitchState extends State<_WorstSwitch> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  final _cardFocus = FocusNode(debugLabel: 'forecast-worst');
  FocusNode? _returnFocus;

  @override
  void dispose() {
    _cardFocus.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_portal.isShowing) return _close();
    _returnFocus = FocusManager.instance.primaryFocus;
    setState(_portal.show);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _cardFocus.requestFocus(),
    );
  }

  void _close() {
    if (!_portal.isShowing) return;
    setState(_portal.hide);
    _returnFocus?.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return TapRegion(
      groupId: _link,
      onTapOutside: (_) => _close(),
      child: CompositedTransformTarget(
        link: _link,
        child: OverlayPortal(
          controller: _portal,
          overlayChildBuilder: (context) => CompositedTransformFollower(
            link: _link,
            targetAnchor: Alignment.bottomLeft,
            offset: const Offset(0, 8),
            child: Align(
              alignment: Alignment.topLeft,
              child: TapRegion(
                groupId: _link,
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.escape): _close,
                  },
                  child: Focus(
                    focusNode: _cardFocus,
                    child: _WorstCard(
                      worst: widget.worst,
                      atOnce: widget.atOnce,
                    ),
                  ),
                ),
              ),
            ),
          ),
          child: Hoverable(
            key: const ValueKey('forecast-worst-chip'),
            onTap: _toggle,
            builder: (_) => widget.chip,
          ),
        ),
      ),
    );
  }
}

/// The two switches, each a whole sentence that is true while it's ticked,
/// with what it takes under it.
class _WorstCard extends StatelessWidget {
  const _WorstCard({required this.worst, required this.atOnce});
  final WorstCase worst;
  final bool atOnce;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final today = worst.today;
    String money(int v) => roundedIn(context, v);
    return Material(
      color: Mid.raised,
      elevation: 12,
      shadowColor: Colors.black,
      borderRadius: BorderRadius.circular(10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (today.dayToDay.isNotEmpty || atOnce)
                _WorstBox(
                  key: const ValueKey('forecast-worst-at-once'),
                  on: atOnce,
                  title: t.planWorstAtOnce,
                  detail: today.dayToDay.isEmpty
                      ? null
                      : today.byPay
                      ? t.planWorstAtOncePay(
                          namesSaid(t, today.dayToDay),
                          money(today.dayToDayToday),
                        )
                      : t.planWorstAtOnceMonth(
                          namesSaid(t, today.dayToDay),
                          money(today.dayToDayToday),
                        ),
                  onTap: () => worst.onChange(atOnce: !atOnce),
                ),
              // Offered only while a Fund has money in it, or to untick.
              if (today.funds.isNotEmpty || worst.fundsOn)
                _WorstBox(
                  key: const ValueKey('forecast-worst-funds'),
                  on: worst.fundsOn,
                  title: t.planWorstFunds,
                  detail: today.funds.isEmpty
                      ? null
                      : t.planWorstFundsSay(
                          namesSaid(t, today.funds),
                          money(today.fundsToday),
                        ),
                  onTap: () => worst.onChange(funds: !worst.fundsOn),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorstBox extends StatelessWidget {
  const _WorstBox({
    super.key,
    required this.on,
    required this.title,
    required this.detail,
    required this.onTap,
  });
  final bool on;
  final String title;
  final String? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: on,
      child: Hoverable(
        onTap: onTap,
        builder: (hover) => Container(
          color: hover ? Mid.chip : Colors.transparent,
          padding: const EdgeInsets.fromLTRB(14, 8, 16, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 16,
                height: 16,
                margin: const EdgeInsets.only(top: 1),
                decoration: BoxDecoration(
                  color: on ? Mid.blue : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Mid.blue, width: 1.6),
                ),
                child: on
                    ? Icon(Icons.check_rounded, size: 13, color: Mid.onAccent)
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: onest(13, weight: 600, color: Mid.ink)),
                    if (detail case final d?) ...[
                      const SizedBox(height: 2),
                      Text(d, style: onest(12, color: Mid.ink2, tabular: true)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the band holds, while the pointer is on it (#760): each category
/// with its amount, largest first.
class _BandCard extends StatelessWidget {
  const _BandCard({required this.parts, required this.end});
  static const width = 280.0;
  final List<({String name, int amount})> parts;
  final DateTime end;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Material(
      key: const ValueKey('forecast-band-card'),
      color: Mid.raised,
      elevation: 12,
      shadowColor: Colors.black,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t.planBandCardTitle(sayDate(t, end)),
                style: onest(12, color: Mid.ink3),
              ),
              const SizedBox(height: 6),
              for (final p in parts.take(8))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: onest(12.5, color: Mid.ink),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        roundedIn(context, -p.amount),
                        style: onest(12.5, color: Mid.ink, tabular: true),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How far ahead the forecast looks. A row of buttons, not a dropdown
/// (owner, 2026-11-08: "Let's also make the forecast time range a little
/// more standard. I don't think a dropdown makes sense here"), the one
/// you're on filled. No colors: these are lengths of time, not kinds of
/// thing, so a color each would be noise.
class _SpanChoice extends StatefulWidget {
  const _SpanChoice({
    required this.span,
    required this.payPeriodEnd,
    required this.today,
    required this.customEnd,
    required this.onSpan,
    required this.onCustomEnd,
  });
  final ForecastSpan span;
  final DateTime? payPeriodEnd;

  /// The day the forecast starts from, which the calendar opens on.
  final DateTime today;

  /// The day Custom… runs to, once one is picked (#397).
  final DateTime? customEnd;
  final ValueChanged<ForecastSpan>? onSpan;
  final ValueChanged<DateTime>? onCustomEnd;

  @override
  State<_SpanChoice> createState() => _SpanChoiceState();

  /// 60 days and 6 months went with the dropdown (owner, 2026-11-08). Their
  /// [ForecastSpan] values and words stay, so a ledger already set to one
  /// still reads and still draws.
  static const _offered = [
    ForecastSpan.nextPay,
    ForecastSpan.payPeriod,
    ForecastSpan.days30,
    ForecastSpan.days90,
    ForecastSpan.year,
    ForecastSpan.custom,
  ];

  static String nameOf(Words t, ForecastSpan s) => switch (s) {
    ForecastSpan.nextPay => t.planSpanNextPay,
    ForecastSpan.payPeriod => t.planSpanTwoPays,
    ForecastSpan.days30 => t.planSpanDays(30),
    ForecastSpan.days60 => t.planSpanDays(60),
    ForecastSpan.days90 => t.planSpanDays(90),
    ForecastSpan.months6 => t.planSpanMonths(6),
    ForecastSpan.year => t.planSpanYear,
    ForecastSpan.custom => t.planSpanCustom,
  };

  /// A day picked says the date itself, so the filled button still names
  /// the range that is drawn. `2027.03.14`, the convention every row's
  /// date already uses, and the same length in both languages: a month
  /// spelled out would push the row of buttons off the card.
  static String customName(Words t, DateTime? end) =>
      end == null ? t.planSpanCustom : fullDate(end);
}

class _SpanChoiceState extends State<_SpanChoice> {
  /// The calendar hangs off the whole row, not off the button inside it:
  /// Mongolian's longer words shrink this row, and a follower inside that
  /// shrink is drawn scaled down with it.
  final _link = LayerLink();

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final span = widget.span;
    final payPeriodEnd = widget.payPeriodEnd;
    final customEnd = widget.customEnd;
    final onSpan = widget.onSpan;
    if (onSpan == null) {
      return Text(
        span == ForecastSpan.custom
            ? _SpanChoice.customName(t, customEnd)
            : _SpanChoice.nameOf(t, span),
        style: onest(12, color: Mid.ink3),
      );
    }
    // The pay period needs a payday ahead in this account to run to; without
    // one, the fixed lengths are what's offered. A ledger left on a length
    // that is no longer offered keeps its own button until it's changed, so
    // nothing a person chose disappears under them.
    // With no payday ahead — every card, wallet and savings account, and a
    // new ledger — the pay-period button has nothing to run to, and the
    // forecast falls back to 30 days. Fill that one, so the row always says
    // which length is drawn instead of showing none chosen. A picked day
    // that has since gone by falls back the same way.
    final chosen =
        ((span == ForecastSpan.payPeriod || span == ForecastSpan.nextPay) &&
                payPeriodEnd == null) ||
            (span == ForecastSpan.custom && customEnd == null)
        ? ForecastSpan.days30
        : span;
    final shown = <ForecastSpan>{
      for (final s in _SpanChoice._offered)
        if ((s != ForecastSpan.payPeriod && s != ForecastSpan.nextPay) ||
            payPeriodEnd != null)
          s,
      chosen,
    }.toList()..sort((a, b) => a.index.compareTo(b.index));
    // An inset track with the chosen one raised out of it. By day the card
    // is white, so the track is the page's grey and the chosen chip white;
    // at night the card is lifted off a darker page, so they swap.
    return CompositedTransformTarget(
      link: _link,
      child: Shrink(end: true, _row(t, chosen, shown, onSpan)),
    );
  }

  Widget _row(
    Words t,
    ForecastSpan chosen,
    List<ForecastSpan> shown,
    ValueChanged<ForecastSpan> onSpan,
  ) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Mid.isLight ? Mid.raised : Mid.panel,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final s in shown)
              if (s == ForecastSpan.custom)
                _CustomSpan(
                  key: const ValueKey('forecast-span-custom-slot'),
                  link: _link,
                  chosen: chosen == ForecastSpan.custom,
                  today: widget.today,
                  end: widget.customEnd,
                  onPick: widget.onCustomEnd,
                  onBack: () => onSpan(ForecastSpan.custom),
                )
              else
                _SpanChip(
                  name: s.name,
                  label: _SpanChoice.nameOf(t, s),
                  chosen: s == chosen,
                  onTap: () => onSpan(s),
                ),
          ],
        ),
      ),
    );
  }
}

/// One length in the row. The chosen one is raised out of the track, in
/// the page's ink; the rest are quieter and light up under the mouse.
class _SpanChip extends StatelessWidget {
  const _SpanChip({
    required this.name,
    required this.label,
    required this.chosen,
    required this.onTap,
  });
  final String name, label;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Hoverable(
    key: ValueKey('forecast-span-$name'),
    onTap: onTap,
    builder: (hover) => DecoratedBox(
      decoration: BoxDecoration(
        // The one you're on is filled in the color of what you click, so
        // the range drawn is found at a glance (owner, 2026-11-10, sketch D).
        color: chosen
            ? Mid.blue
            : hover
            ? Mid.hover
            : null,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Text(
          label,
          style: onest(
            11,
            weight: chosen ? 600 : 400,
            color: chosen ? Mid.onAccent : Mid.ink3,
          ),
        ),
      ),
    ),
  );
}

/// Custom…, the last button in the row: it opens the app's calendar on
/// the day the forecast runs to, and a click on a day redraws the forecast
/// to it (owner, 2026-11-08, #397: "I want them to be able to choose a
/// date"). The presets answer a month or a year; this answers the four
/// months to Tsagaan Sar or the term's school fees, which is why there is
/// no sixth preset.
class _CustomSpan extends StatefulWidget {
  const _CustomSpan({
    super.key,
    required this.link,
    required this.chosen,
    required this.today,
    required this.end,
    required this.onPick,
    required this.onBack,
  });

  /// The row's own link: the calendar hangs off the whole row, which is
  /// outside the shrink that Mongolian's longer words can scale.
  final LayerLink link;
  final bool chosen;
  final DateTime today;
  final DateTime? end;
  final ValueChanged<DateTime>? onPick;

  /// The button already says a day, and another length is drawn: a click
  /// goes back to that day, in one click like every other button in the
  /// row, instead of making the person find it in the calendar again.
  final VoidCallback onBack;

  @override
  State<_CustomSpan> createState() => _CustomSpanState();
}

class _CustomSpanState extends State<_CustomSpan> {
  final _portal = OverlayPortalController();

  /// Where focus was before the calendar opened, so Esc and closing hand
  /// it back to the register.
  FocusNode? _returnFocus;
  final _focus = FocusNode(debugLabel: 'forecast-span-custom');

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_portal.isShowing) return _close();
    _returnFocus = FocusManager.instance.primaryFocus;
    setState(_portal.show);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  void _close() {
    if (!_portal.isShowing) return;
    setState(_portal.hide);
    _returnFocus?.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return TapRegion(
      groupId: widget.link,
      onTapOutside: (_) => _close(),
      child: OverlayPortal(
        controller: _portal,
        // Under the row and against its right end: the row sits at the
        // card's right edge, so a calendar hung from the left would
        // stand off the card.
        overlayChildBuilder: (context) => CompositedTransformFollower(
          link: widget.link,
          targetAnchor: Alignment.bottomRight,
          followerAnchor: Alignment.topRight,
          offset: const Offset(0, 8),
          // The follower is handed the whole overlay's constraints, so the
          // calendar is loosened here or it stretches across the window.
          child: Align(
            alignment: Alignment.topRight,
            child: TapRegion(
              groupId: widget.link,
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.escape): _close,
                },
                child: Focus(
                  focusNode: _focus,
                  child: Calendar(
                    key: const ValueKey('forecast-span-calendar'),
                    selected: widget.end,
                    today: widget.today,
                    // Today has nothing ahead left in it, and past two
                    // years the bills a forecast projects run out before
                    // the end does.
                    earliest: ForecastSpan.firstCustom(widget.today),
                    latest: ForecastSpan.lastCustom(widget.today),
                    // Every day here is a later one, and none of them
                    // schedules anything.
                    scheduleNote: false,
                    onPick: (d) {
                      _close();
                      widget.onPick?.call(d);
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        child: Tooltip(
          message: t.planSpanCustomTip,
          waitDuration: const Duration(milliseconds: 500),
          child: _SpanChip(
            name: 'custom',
            label: _SpanChoice.customName(t, widget.end),
            chosen: widget.chosen,
            onTap: widget.end != null && !widget.chosen
                ? widget.onBack
                : _toggle,
          ),
        ),
      ),
    );
  }
}

/// What the forecast is, on an ⓘ beside the card's name: the one place on
/// the card where language lives, which is what lets the rest stay quiet.
/// The owner's own words (2026-11-08).
class _WhatIsIt extends StatefulWidget {
  const _WhatIsIt({required this.hasBand, this.atOnce = false});

  /// The first worst-case switch is on: the band is the spending all at
  /// once, not spread over the days (#760).
  final bool atOnce;

  /// The chart has a band for what the budget plans to spend: the sentence
  /// about it is said only while it is there to see (#398).
  final bool hasBand;

  @override
  State<_WhatIsIt> createState() => _WhatIsItState();
}

class _WhatIsItState extends State<_WhatIsIt> {
  /// The icon is a focus stop that takes the click itself, so the tooltip is
  /// opened through this rather than by its own tap trigger.
  final _tip = GlobalKey<TooltipState>();

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final style = onest(11.5, color: Mid.ink, height: 1.45);
    return Tooltip(
      key: _tip,
      triggerMode: TooltipTriggerMode.tap,
      waitDuration: const Duration(milliseconds: 300),
      richMessage: WidgetSpan(
        child: SizedBox(
          width: 264,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Whole sentences, each its own message: Mongolian orders the
              // words inside one, never across two.
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: t.planForecastWhatOne),
                    const TextSpan(text: ' '),
                    TextSpan(text: t.planForecastWhatTwo),
                    if (widget.hasBand) ...[
                      const TextSpan(text: ' '),
                      TextSpan(
                        text: widget.atOnce
                            ? t.planForecastWhatBandAtOnce
                            : t.planForecastWhatBand,
                      ),
                    ],
                  ],
                ),
                style: style,
              ),
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: t.planForecastWhatThree),
                    const TextSpan(text: ' '),
                    TextSpan(text: t.planForecastWhatFour),
                  ],
                ),
                style: style.copyWith(color: Mid.ink2),
              ),
              const SizedBox(height: 8),
              Text(
                t.planForecastWhatZoom,
                style: style.copyWith(color: Mid.ink2),
              ),
            ],
          ),
        ),
      ),
      // A `WidgetSpan` message reaches a screen reader as one placeholder
      // character, so the sentences go on the label itself; and the icon is
      // a real focus stop, so Tab reaches the card's only prose, as ADR 0004
      // says it should ("on hover and on focus").
      child: Semantics(
        label:
            '${t.planForecastWhatLabel}. ${t.planForecastWhatOne} '
            '${t.planForecastWhatTwo} '
            '${widget.hasBand ? '${widget.atOnce ? t.planForecastWhatBandAtOnce : t.planForecastWhatBand} ' : ''}'
            '${t.planForecastWhatThree} ${t.planForecastWhatFour} '
            '${t.planForecastWhatZoom}',
        button: true,
        excludeSemantics: true,
        child: Hoverable(
          key: const ValueKey('forecast-what'),
          onTap: () => _tip.currentState?.ensureTooltipVisible(),
          builder: (hover) => Padding(
            // A 13px glyph is a small thing to hit with a mouse alone.
            padding: const EdgeInsets.all(5),
            child: Icon(
              Icons.info_outline_rounded,
              size: 13,
              color: hover ? Mid.ink2 : Mid.ink3,
            ),
          ),
        ),
      ),
    );
  }
}

class _KnownList extends StatelessWidget {
  const _KnownList({
    required this.f,
    required this.onOpen,
    required this.budgeted,
  });
  final Forecast f;
  final ValueChanged<RegisterRow>? onOpen;
  final bool budgeted;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final payday = f.payday!;
    Widget line(
      String date,
      String what,
      String? amount, {
      RegisterRow? row,
      Key? key,
    }) {
      final body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            SizedBox(
              width: 52,
              child: Text(
                date,
                style: onest(13, color: Mid.ink3, tabular: true),
              ),
            ),
            Expanded(
              child: Text(
                what,
                style: onest(13, color: Mid.ink2),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (amount != null)
              Text(
                amount,
                style: onest(
                  13,
                  color: amount.startsWith('+') ? Mid.green : Mid.ink,
                  tabular: true,
                ),
              ),
          ],
        ),
      );
      final open = onOpen;
      return row == null || open == null
          ? KeyedSubtree(key: key, child: body)
          : Hoverable(key: key, onTap: () => open(row), builder: (_) => body);
    }

    // Today, then each paycheck the plan expects with its amount (which
    // kind of income it is isn't known, owner 2026-09-30), and any other
    // money on the way by name.
    String plus(int v) => '+${roundedIn(context, v.abs())}';
    return Column(
      key: const ValueKey('forecast-known'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            key: const ValueKey('forecast-known-today'),
            children: [
              Expanded(
                child: Text(
                  t.planTodaysBalance,
                  style: onest(13, color: Mid.ink2),
                ),
              ),
              Text(
                roundedIn(context, f.startBalance.abs()),
                style: onest(13, color: Mid.ink, tabular: true),
              ),
            ],
          ),
        ),
        for (final s in f.rowSteps)
          line(
            shortDate(s.date),
            // A payday from the pay plan, scheduled or projected.
            identical(s.row, payday) || s.row.payScheduleId != null
                ? t.planExpectedIncome
                : _payeeText(t, s.row),
            plus(s.row.amount),
            row: s.row,
          ),
        if (f.throughPeriod && f.endPay == null)
          line(
            shortDate(f.end),
            t.planExpectedIncome,
            f.nextPayAmount == null ? null : plus(f.nextPayAmount!),
          )
        // The paycheck the forecast stops at, and anything else due on a
        // day picked with Custom… that it doesn't count as arrived (#410).
        else
          for (final held in f.heldBack)
            line(
              shortDate(f.end),
              identical(held, payday) || held.payScheduleId != null
                  ? t.planExpectedIncome
                  : _payeeText(t, held),
              plus(held.amount),
              row: held,
            ),
        if (!budgeted) ...[
          const SizedBox(height: 8),
          Text(t.planNothingBudgeted, style: onest(12.5, color: Mid.ink3)),
        ],
      ],
    );
  }
}

/// The bill count under the headline. Clicking it lists every bill before
/// the end date, with the balance after each; clicking a bill opens it.
class _BillsLink extends StatefulWidget {
  const _BillsLink({
    required this.parts,
    required this.f,
    required this.onOpen,
    required this.lit,
    this.worstCase,
  });

  /// Which part of the key the pointer is on, shared with the chart.
  final ValueNotifier<_Part?> lit;

  /// The Spending chip opens the worst-case switches (#760); the rest of
  /// the line still opens the bill list.
  final WorstCase? worstCase;

  /// One label per side of the rail, each a whole message of its own: they
  /// are separate facts set beside each other, never one sentence built
  /// from pieces.
  final List<(_Part?, String)> parts;
  final Forecast f;
  final ValueChanged<RegisterRow>? onOpen;

  @override
  State<_BillsLink> createState() => _BillsLinkState();
}

class _BillsLinkState extends State<_BillsLink> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();

  /// Where focus was before the list opened, so Esc and closing hand it
  /// back: to the register when the mouse opened it, and to the line itself
  /// when Tab and Enter did (#394). The line is a focus stop now, so
  /// whatever held focus at that moment is already the right answer.
  FocusNode? _returnFocus;
  final _cardFocus = FocusNode(debugLabel: 'forecast-bills');

  /// The line's own stop, so half the card isn't mouse-only (#394).
  final _lineFocus = FocusNode(debugLabel: 'forecast-bills-line');

  @override
  void dispose() {
    _cardFocus.dispose();
    _lineFocus.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_portal.isShowing) return _close();
    _returnFocus = FocusManager.instance.primaryFocus;
    setState(_portal.show);
    // Autofocus won't take it from the register, so ask once it's built.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _cardFocus.requestFocus(),
    );
  }

  void _close() {
    if (!_portal.isShowing) return;
    setState(_portal.hide);
    _returnFocus?.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return TapRegion(
      groupId: _link,
      onTapOutside: (_) => _close(),
      child: CompositedTransformTarget(
        link: _link,
        child: OverlayPortal(
          controller: _portal,
          overlayChildBuilder: (context) => CompositedTransformFollower(
            link: _link,
            targetAnchor: Alignment.bottomLeft,
            offset: const Offset(0, 10),
            child: Align(
              alignment: Alignment.topLeft,
              child: TapRegion(
                groupId: _link,
                // Takes focus while open so Esc reaches it.
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.escape): _close,
                  },
                  child: Focus(
                    focusNode: _cardFocus,
                    child: _BillsCard(
                      f: widget.f,
                      onOpen: widget.onOpen == null
                          ? null
                          : (r) {
                              _close();
                              widget.onOpen!(r);
                            },
                    ),
                  ),
                ),
              ),
            ),
          ),
          child: Hoverable(
            key: const ValueKey('forecast-bills'),
            focusNode: _lineFocus,
            onTap: _toggle,
            builder: (hover) {
              final lit = hover || _portal.isShowing;
              final spendAt = widget.parts.indexWhere(
                (p) => p.$1 == _Part.spend,
              );
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Amounts and dates: smaller rather than cut.
                  Flexible(
                    child: Shrink(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final (i, (kind, text))
                              in widget.parts.indexed) ...[
                            if (i > 0) const SizedBox(width: 6),
                            if (kind == _Part.spend &&
                                i == spendAt &&
                                (widget.worstCase?.offered ?? false))
                              _WorstSwitch(
                                key: const ValueKey('forecast-worst'),
                                worst: widget.worstCase!,
                                atOnce: widget.f.spendingAtOnce,
                                chip: _KeyChip(
                                  kind: kind,
                                  text: text,
                                  lit: widget.lit,
                                  opens: true,
                                ),
                              )
                            else
                              _KeyChip(kind: kind, text: text, lit: widget.lit),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    _portal.isShowing
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: lit ? Mid.ink : Mid.ink3,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Every bill in the forecast, in order, and the income that ends it.
class _BillsCard extends StatelessWidget {
  const _BillsCard({required this.f, required this.onOpen});
  final Forecast f;

  /// Null while a reconcile is open: the list still reads, its lines just
  /// lead nowhere (#395).
  final ValueChanged<RegisterRow>? onOpen;

  static const width = 440.0;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final last = f.endBalance;
    // A list that runs into another year has two 02.16s in it, telling
    // apart only by the balance beside them, so every date here carries
    // its year (#397).
    final years = f.end.year != f.start.year;
    final open = onOpen;
    return Material(
      color: Mid.raised,
      elevation: 12,
      shadowColor: Colors.black,
      borderRadius: BorderRadius.circular(10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: width, maxHeight: 360),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Says what the two amount columns are.
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        t.planUntilDate(
                          years ? sayFullDate(t, f.end) : sayDate(t, f.end),
                        ),
                        style: onest(12, color: Mid.ink3),
                      ),
                    ),
                    Text(
                      f.owed ? t.planOwedAfter : t.planBalanceAfter,
                      style: onest(12, color: Mid.ink3),
                    ),
                  ],
                ),
              ),
              // The budget's spending falls between the bills a day at a
              // time; with it left out of the list, a balance fell by more
              // than the bill above it. Each stretch of it is a line of its
              // own, so every balance follows from the one before (#398).
              for (final (i, s) in f.steps.indexed)
                if (f.isFunds(s))
                  // What the Funds hold, spent today (#760): a line of its
                  // own, named as the key names it.
                  _SpendingLine(
                    date: s.date,
                    years: years,
                    spent: -s.row.amount,
                    balanceAfter: s.balance,
                    owed: f.owed,
                    funds: true,
                  )
                else if (!s.spending)
                  _BillLine(
                    row: s.row,
                    date: s.date,
                    years: years,
                    balanceAfter: s.balance,
                    owed: f.owed,
                    // A savings goal's money has no row to open (#418).
                    goalNote: !f.isGoal(s.row)
                        ? null
                        : s.row.date.isBefore(f.start)
                        ? t.planGoalStill
                        : t.planGoalToSpend(shortDate(s.row.date)),
                    onTap: open == null || f.isGoal(s.row)
                        ? null
                        : () => open(s.row),
                  )
                else if (i + 1 == f.steps.length ||
                    !f.steps[i + 1].spending ||
                    f.isFunds(f.steps[i + 1]))
                  _SpendingLine(
                    date: s.date,
                    years: years,
                    spent: -[
                      for (
                        var j = i;
                        j >= 0 && f.steps[j].spending && !f.isFunds(f.steps[j]);
                        j--
                      )
                        f.steps[j].row.amount,
                    ].fold(0, (a, b) => a + b),
                    balanceAfter: s.balance,
                    owed: f.owed,
                  ),
              // Money due on the last day that the forecast doesn't count
              // as arrived: the paycheck a pay period ends at, and on a day
              // picked with Custom… everything money in that falls there
              // (#410). Below a rule, with their own balances, because the
              // list's header names that day too and two balances for one
              // date read as a mistake without a word saying why.
              if (f.heldBack.isNotEmpty) ...[
                Container(
                  height: 1,
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  color: Mid.rule,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 2),
                  child: Text(
                    t.planNotCounted,
                    key: const ValueKey('forecast-not-counted'),
                    style: onest(12, color: Mid.ink3),
                  ),
                ),
                for (final (i, held) in f.heldBack.indexed)
                  _BillLine(
                    row: held,
                    date: f.end,
                    years: years,
                    balanceAfter:
                        last +
                        f.heldBack.take(i + 1).fold(0, (a, r) => a + r.amount),
                    onTap: open == null ? null : () => open(held),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The budget's spending between two bills, in the list, as one quiet line
/// with the balance it leaves. Nothing to open: it has no row.
class _SpendingLine extends StatelessWidget {
  const _SpendingLine({
    required this.date,
    required this.years,
    required this.spent,
    required this.balanceAfter,
    required this.owed,
    this.funds = false,
  });

  final DateTime date;
  final bool years, owed;

  /// The Funds' money spent today (#760), not the budget's day-to-day.
  final bool funds;

  /// How much it comes to, positive.
  final int spent, balanceAfter;

  @override
  Widget build(BuildContext context) {
    final b = balanceAfter;
    return Padding(
      key: const ValueKey('forecast-spending-line'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Text(
              years ? fullDate(date) : shortDate(date),
              style: onest(12.5, color: Mid.ink3, tabular: true),
            ),
          ),
          Expanded(
            child: Text(
              funds
                  ? context.t.planRailFunds(
                      moneyIn(context, spent, showCents: false),
                    )
                  : context.t.planRailSpend(
                      moneyIn(context, spent, showCents: false),
                    ),
              style: onest(12.5, color: Mid.ink3),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 12),
          // The amount is in the words; this column keeps the balances lined up.
          const SizedBox(width: 104),
          SizedBox(
            width: 110,
            child: Text(
              roundedIn(context, b),
              textAlign: TextAlign.right,
              style: onest(
                12.5,
                color: !owed && b < 0 ? Mid.coral : Mid.ink3,
                tabular: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BillLine extends StatefulWidget {
  const _BillLine({
    required this.row,
    required this.date,
    required this.balanceAfter,
    required this.onTap,
    this.owed = false,
    this.years = false,
    this.goalNote,
  });

  /// After the name of a savings goal's money (#418): what it is and the
  /// day it is expected to be spent from. Null for a row of the ledger.
  final String? goalNote;

  /// The list crosses into another year: the date carries its year.
  final bool years;
  final RegisterRow row;
  final DateTime date;
  final int balanceAfter;
  final bool owed;

  /// Null while a reconcile is open.
  final VoidCallback? onTap;

  @override
  State<_BillLine> createState() => _BillLineState();
}

class _BillLineState extends State<_BillLine> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.row;
    final b = widget.balanceAfter;
    final overdue = overdueNoteIn(context.t, r, widget.date);
    final tap = widget.onTap;
    return MouseRegion(
      cursor: tap == null ? MouseCursor.defer : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        key: const ValueKey('forecast-bill-line'),
        onTap: tap,
        child: Container(
          color: _hover && tap != null ? Mid.chip : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            children: [
              SizedBox(
                width: 44,
                child: Text(
                  widget.years ? fullDate(widget.date) : shortDate(widget.date),
                  style: onest(12.5, color: Mid.ink3, tabular: true),
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        _payeeText(context.t, r),
                        style: onest(13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    // Not a row yet: what the pay plan or the category's
                    // plan expects after the scheduled one.
                    if (widget.goalNote case final note?)
                      Flexible(
                        child: Text(
                          ' · $note',
                          style: onest(12.5, color: Mid.ink3),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      )
                    else if (r.projected)
                      Text(
                        ' · ${context.t.planExpected}',
                        style: onest(12.5, color: Mid.ink3),
                        maxLines: 1,
                      ),
                    // Past due and counted as today: a transfer not made yet,
                    // or a bill not confirmed.
                    if (overdue != null && widget.goalNote == null)
                      Text(
                        ' · $overdue',
                        style: onest(12.5, weight: 600, color: Mid.ink),
                        maxLines: 1,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 104,
                child: Text(
                  // Money out in ordinary ink with its minus, as in the
                  // register (owner, 2026-10-09; #148).
                  '${r.amount > 0 ? '+' : (r.amount < 0 ? '−' : '')}${moneyIn(context, r.amount.abs(), showCents: false)}',
                  textAlign: TextAlign.right,
                  style: onest(
                    13,
                    color: r.amount > 0 ? Mid.green : Mid.ink,
                    tabular: true,
                  ),
                ),
              ),
              SizedBox(
                width: 110,
                child: Text(
                  roundedIn(context, b),
                  textAlign: TextAlign.right,
                  style: onest(
                    12.5,
                    color: !widget.owed && b < 0 ? Mid.coral : Mid.ink3,
                    tabular: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Where things sit on the chart; shared by the painter and the dot targets.
class _ChartGeometry {
  _ChartGeometry(this.f, Size size, {this.bandBefore = 0}) : w = size.width {
    h = size.height - _labelBand - _railBand;
    // The same walk without the budget's own spending: where the line
    // would run if only the dated rows happened (#398). It is never below
    // the line itself, so it only ever asks for room above.
    bare = <int>[];
    var running = bareStart, prev = f.startBalance;
    for (final s in f.steps) {
      final delta = s.balance - prev;
      prev = s.balance;
      if (!s.spending) running += delta;
      bare.add(running);
    }
    final values = [
      f.startBalance,
      ...f.steps.map((s) => s.balance),
      if (f.bandTotal > 0) ...[bareStart, ...bare],
    ];
    var hi = values.reduce((a, b) => a > b ? a : b);
    var lo = values.reduce((a, b) => a < b ? a : b);
    // The chart is framed on the money that moves, not anchored at ₮0
    // (ADR 0004, "The forecast's chart does the talking"): a ₮1,500,000 dip
    // was drawn as a sixth of the height while the payday jump took the
    // rest. ₮0 is drawn only where it falls inside that frame, and never
    // pulls the frame to itself. A credit account keeps it: there it is the
    // paid-off mark, not a cliff.
    if (f.owed) {
      if (lo > 0) lo = 0;
      if (hi < 0) hi = 0;
    }
    // An account under water the whole time has no ₮0 inside its own range,
    // so it was framed on its negatives and drawn exactly like a healthy
    // one: no zero line, no coral fill, and the coral half of the stroke
    // skipped with it. When the account is short, ₮0 is on the chart.
    if (!f.owed && (f.isShort || f.shortNow)) {
      if (hi < 0) hi = 0;
      if (lo > 0) lo = 0;
    }
    // Under the amount the person asked to be warned under (#407): its
    // dashed line is drawn, so the amber stretch has something to be under.
    if (!f.owed && f.floor > 0 && lo < f.floor && hi < f.floor) {
      hi = f.floor;
    }
    // A month whose money barely moves is drawn as it is. Without this a 2%
    // wobble fills the box and the card shouts every month.
    final least = (hi.abs() / 4).round();
    if (hi - lo < least) lo = hi - least;
    if (hi <= lo) hi = lo + 1;
    _hi = hi;
    _lo = lo;
    // The last day's bills were drawn in the final pixel column, under the
    // chart's own border, and read as the edge of the box rather than money
    // leaving: the axis runs past the end so the step has room, and a short
    // flat run after it says the balance stays there.
    final days = f.end.difference(f.start).inDays;
    _span = days + (days * 0.08).round().clamp(1, 1 << 30);

    // Bills and the income that follows them the same day landed on one
    // pixel, so the dip was a zero-width spike. Spread them: it can be seen
    // and aimed at, and it is truer — they happened in some order that day.
    final perDay = <DateTime, int>{}, seen = <DateTime, int>{};
    for (final s in f.steps) {
      if (!s.spending) perDay[s.date] = (perDay[s.date] ?? 0) + 1;
    }
    xs = [
      for (final s in f.steps)
        if (s.spending)
          x(s.date)
        else
          () {
            final n = perDay[s.date]!;
            final i = seen[s.date] = (seen[s.date] ?? -1) + 1;
            // Never wider than the day itself: at a year a day is about a
            // pixel, and a fixed spread moved an event two days sideways,
            // so the line doubled back on itself and the wash folded over.
            final spread = (w / _span).clamp(0.0, _sameDay);
            return (x(s.date) + (i - (n - 1) / 2) * spread).clamp(0.0, w);
          }(),
    ];
  }

  static const _labelBand = 16.0, _railBand = 14.0, _sameDay = 5.0;

  /// On a zoomed chart (#805), what the band already held at its first day
  /// ([Forecast.bandBefore]); 0 on the whole forecast.
  final int bandBefore;

  /// Where the dashed line starts: the line's own start, less what the
  /// budget had already spent before the first day shown.
  int get bareStart => f.startBalance - bandBefore;

  /// The day at [dx] across the chart, by the calendar as the forecast
  /// builds its days (adding a Duration lands an hour short across a
  /// daylight-saving change), kept between the first day and the last.
  DateTime dayAt(double dx) {
    final days = f.end.difference(f.start).inDays;
    return DateTime(
      f.start.year,
      f.start.month,
      f.start.day + (dx / w * _span).round().clamp(0, days),
    );
  }

  /// The balance after each of [Forecast.steps] counting only the dated
  /// rows: the top of the band that shows what the budget plans to spend.
  late final List<int> bare;

  final Forecast f;
  final double w;
  late final double h;
  late final int _hi, _lo;

  /// Days across the chart, the run past the end included. Named apart from
  /// the top-level `_days(Forecast)`, which groups steps by day.
  late final int _span;

  /// Where each of [Forecast.steps] sits across the chart, same-day events
  /// spread apart.
  late final List<double> xs;

  /// ₮0 falls inside the frame, so the line and the fill under it are drawn.
  bool get showsZero => _lo <= 0 && _hi >= 0;

  /// The line goes under the amount the person set (#407) somewhere in
  /// view: its dashed line is drawn, and the stroke is amber below it.
  bool get showsFloor => f.firstUnder(f.floor) != null;

  /// The rail of what happens, under the plot, and the dates under that.
  double get railY => h + _railBand / 2;
  double get datesY => h + _railBand + 4;

  double x(DateTime d) =>
      (d.difference(f.start).inDays / _span.clamp(1, 4000)) * w;

  /// Air above the high point, and enough below the low one for the dip's
  /// own figure to sit under it. Above the dip is where the line itself
  /// runs, so a figure placed there lands on top of it.
  double y(int v) => 7 + (1 - (v - _lo) / (_hi - _lo)) * (h - 37);
}

/// [path] closed down to the foot of the plot, so two of them can be cut
/// from one another to leave the band between the lines.
Path _closedDown(Path path, double w, double h) => Path.from(path)
  ..lineTo(w, h + 8)
  ..lineTo(0, h + 8)
  ..close();

/// A path through [pts] with its corners rounded, so the staircase reads as
/// a path rather than a diagram (owner, 2026-11-08: the old one was "wimpy").
/// Each corner's radius shrinks to fit the shorter of its two legs.
Path _roundedThrough(List<Offset> pts, double radius) {
  final path = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (var i = 1; i < pts.length - 1; i++) {
    final (prev, here, next) = (pts[i - 1], pts[i], pts[i + 1]);
    final inLen = (here - prev).distance, outLen = (next - here).distance;
    final r = [radius, inLen / 2, outLen / 2].reduce((a, b) => a < b ? a : b);
    if (r < 0.5) {
      path.lineTo(here.dx, here.dy);
      continue;
    }
    final from = here + (prev - here) / inLen * r;
    final to = here + (next - here) / outLen * r;
    path.lineTo(from.dx, from.dy);
    path.quadraticBezierTo(here.dx, here.dy, to.dx, to.dy);
  }
  path.lineTo(pts.last.dx, pts.last.dy);
  return path;
}

/// A day's events on the chart: one stop each, as the rail's ticks and the
/// bill list group them. Where it sits across the chart is known only once
/// the chart has a size, so the layout delegate fills that in ([_Where]).
class _ChartEvent {
  _ChartEvent({required this.id, required this.steps, required this.lines});

  /// Tells one event from another, and names its marker on the rail.
  final String id;

  /// Which of [Forecast.steps] it stands for; empty for the payday past
  /// the end, which is no step.
  final List<int> steps;
  final List<({RegisterRow row, int balanceAfter})> lines;
}

/// Where the events ended up: written by the layout delegate, read by the
/// hover owner and by the card it places. Only the layout knows the size.
class _Where {
  List<double> xs = const [];
  double railY = 0, width = 0;
  Size size = Size.zero;
}

/// Every event on the chart, left to right, with the payday past the end
/// last: it sits in the right gutter, so the whole right strip belongs to
/// it (#393).
List<_ChartEvent> _eventsOf(Forecast f) {
  final byDay = <DateTime, List<int>>{};
  for (var i = 0; i < f.steps.length; i++) {
    // The budget's spending slopes a day at a time and has no row to open.
    if (f.steps[i].spending) continue;
    byDay.putIfAbsent(f.steps[i].date, () => []).add(i);
  }
  final days = byDay.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
  final out = [
    for (final day in days)
      _ChartEvent(
        id: fullDate(day.key),
        steps: day.value,
        lines: [
          for (final i in day.value)
            (row: f.steps[i].row, balanceAfter: f.steps[i].balance),
        ],
      ),
  ];
  if (f.heldBack.isNotEmpty) {
    // Every row held back lands on the same day, so they share one tick in
    // the gutter, each line carrying the balance as it would stand once
    // that row and the ones above it had arrived.
    var running = f.endBalance;
    out.add(
      _ChartEvent(
        // Not its date: a bill can fall on the same day, and two children
        // of one layout can't share a key.
        id: 'payday',
        steps: const [],
        lines: [
          for (final held in f.heldBack)
            (row: held, balanceAfter: running += held.amount),
        ],
      ),
    );
  }
  return out;
}

/// Keeps [v] between [lo] and [hi], and gives [lo] when there is no room
/// between them at all (a chart narrower than the card it shows).
double _within(double v, double lo, double hi) =>
    hi <= lo ? lo : v.clamp(lo, hi);

/// The chart plus what makes it useful: hover an event to see the bill,
/// click it to go to that transaction.
///
/// One hover owner over the plot and the rail, snapping to the nearest
/// event by x (#393). A target each meant that on a 90-day or year span
/// two bills a day or two apart overlapped and only the one laid out last
/// could be reached — the earlier ones weren't fiddly, they were
/// unhittable. Nearest wins rather than paint order, and the card is
/// placed once by the owner and clamped inside the chart instead of each
/// event guessing from its own anchor.
///
/// One focus stop for the whole chart, not one per event (#394): the
/// number of events changes with the range, so a stop each would move the
/// Tab order under the person. ← and → step event to event.
class _ForecastChart extends StatefulWidget {
  const _ForecastChart({
    required this.f,
    required this.onOpen,
    required this.lit,
    required this.onZoom,
    required this.onZoomOut,
    this.bandBefore = 0,
    this.startsToday = true,
    this.zoomed = false,
    this.band,
  });

  /// The forecast as drawn: the whole of it, or the days zoomed in on.
  final Forecast f;

  /// What the band already held at [f]'s first day (#805).
  final int bandBefore;

  /// [f] starts today, so its line starts beside the Working figure.
  final bool startsToday;

  /// The person dragged out days to look closer at (#805); Esc goes back.
  final bool zoomed;
  final void Function(DateTime from, DateTime to) onZoom;
  final VoidCallback onZoomOut;

  /// What the band holds through a day, for the card that lists it when
  /// the pointer is on the band (#760); null, no card.
  final List<({String name, int amount})> Function(DateTime until)? band;

  /// The part of the key the pointer is on: its marks are drawn stronger.
  final ValueNotifier<_Part?> lit;

  /// Null while a reconcile is open: no pointer cursor and no row opening,
  /// while the chart still reads and its cards still show. Nothing is taken
  /// away that there was anything for, so nothing needs reporting (#395).
  final ValueChanged<RegisterRow>? onOpen;

  @override
  State<_ForecastChart> createState() => _ForecastChartState();
}

class _ForecastChartState extends State<_ForecastChart> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  final _focus = FocusNode(debugLabel: 'forecast-chart');
  final _where = _Where();

  List<_ChartEvent> _events = const [];

  /// Where a drag across the chart started and where the pointer is now,
  /// once it has gone far enough to be a pick (#805).
  (double, double)? _pick;

  /// Where the button went down, while it is down.
  Offset? _press;

  /// Narrower than this, a drag is a click that wobbled: a trackpad's
  /// press drifts a few points, and the drag would take the click from the
  /// bill under it (code review).
  static const _leastPick = 8.0;

  /// Focus taken by a pick, so Esc reaches the chart, isn't the keyboard
  /// arriving: it doesn't open the first bill's card.
  bool _quietFocus = false;

  void _pickStart(DragStartDetails d) => _press = d.localPosition;

  void _pickMove(DragUpdateDetails d) {
    final press = _press;
    if (press == null) return;
    final dx = d.localPosition.dx;
    if (_pick == null) {
      if ((dx - press.dx).abs() < _leastPick) return;
      _goTo(null);
      _leaveBand();
      if (_portal.isShowing) _portal.hide();
    }
    setState(() {
      _scrub = null;
      _bandX = null;
      _pick = (press.dx, dx);
    });
  }

  void _pickEnd() {
    final p = _pick, press = _press;
    _press = null;
    if (p == null) {
      // It never went far enough: a click, as a tap would be.
      if (press != null && widget.onOpen != null) {
        _hover(press);
        _open();
      }
      return;
    }
    setState(() => _pick = null);
    if (_where.size.isEmpty) return;
    final g = _ChartGeometry(widget.f, _where.size);
    final a = g.dayAt(p.$1 < p.$2 ? p.$1 : p.$2);
    final b = g.dayAt(p.$1 < p.$2 ? p.$2 : p.$1);
    // A single day can't be drawn as a stretch: it needs two to run
    // between.
    if (!b.isAfter(a)) return;
    _at = null;
    widget.onZoom(a, b);
    // So Esc reaches the chart after a zoom made with the mouse alone.
    if (!_focus.hasFocus) {
      _quietFocus = true;
      _focus.requestFocus();
    }
  }

  void _pickCancel() {
    _press = null;
    if (_pick != null) setState(() => _pick = null);
  }

  @override
  void didUpdateWidget(_ForecastChart old) {
    super.didUpdateWidget(old);
    // Other days drawn: the event the card was on is another one now.
    if (old.f.start != widget.f.start || old.f.end != widget.f.end) {
      _at = null;
      if (_portal.isShowing) _portal.hide();
    }
  }

  /// The event the pointer or the keyboard is on.
  int? _at;

  /// Where the pointer is when it is on no event: the chart then says that
  /// day's balance, so any day can be read, not only the ones with a bill
  /// (owner, 2026-11-10, sketch D).
  double? _scrub;

  /// How near an event the pointer has to be for its card to show. Past
  /// that the pointer is reading a day, not a bill.
  static const _reach = 24.0;

  /// Where the pointer is on the band, when it is (#760): the card there
  /// lists what the band holds.
  double? _bandX;

  Forecast? _bandFor;
  List<({String name, int amount})> _bandParts = const [];

  void _hover(Offset at) {
    final dx = at.dx;
    final n = _nearest(dx);
    final onEvent = n != null && (_where.xs[n] - dx).abs() <= _reach;
    final onBand = !onEvent && _inBand(at);
    final scrub = onEvent || onBand ? null : dx;
    final bandX = onBand ? dx : null;
    if (scrub != _scrub || bandX != _bandX) {
      setState(() {
        _scrub = scrub;
        _bandX = bandX;
      });
    }
    // Pointing at the band lights it and its chip, as the chip does it.
    if (onBand) {
      widget.lit.value = _Part.spend;
    } else if (widget.lit.value == _Part.spend && _litByBand) {
      widget.lit.value = null;
    }
    _litByBand = onBand;
    _goTo(onEvent ? n : null);
    if (onBand && !_portal.isShowing) _portal.show();
  }

  bool _litByBand = false;

  /// The pointer is between the line and the dashed one, where the band is
  /// at least a few pixels deep.
  bool _inBand(Offset at) {
    final f = widget.f;
    if (widget.band == null || f.bandTotal == 0 || _where.size.isEmpty) {
      return false;
    }
    final g = _ChartGeometry(f, _where.size, bandBefore: widget.bandBefore);
    var i = -1;
    for (var k = 0; k < f.steps.length; k++) {
      if (g.xs[k] <= at.dx) i = k;
    }
    if (i < 0) return false;
    final a = g.y(g.bare[i]), b = g.y(f.steps[i].balance);
    final top = a < b ? a : b, bottom = a < b ? b : a;
    return bottom - top >= 4 && at.dy >= top - 2 && at.dy <= bottom + 2;
  }

  void _leaveBand() {
    if (_litByBand && widget.lit.value == _Part.spend) widget.lit.value = null;
    _litByBand = false;
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  /// The one in range, or null: a shorter range can leave [_at] past the
  /// end, and the chart may not have been laid out yet.
  int? get _on =>
      _at != null && _at! < _events.length && _at! < _where.xs.length
      ? _at
      : null;

  void _goTo(int? i) {
    if (i == _at) return;
    setState(() => _at = i);
    if (i == null) {
      if (_portal.isShowing) _portal.hide();
    } else if (!_portal.isShowing) {
      _portal.show();
    }
  }

  /// Nearest by x, with no cut-off: every point across the chart belongs to
  /// some event, and the strip past the last one belongs to it.
  int? _nearest(double dx) {
    final xs = _where.xs;
    if (xs.isEmpty) return null;
    var best = 0;
    for (var i = 1; i < xs.length; i++) {
      if ((xs[i] - dx).abs() < (xs[best] - dx).abs()) best = i;
    }
    return best;
  }

  void _step(int by) {
    if (_events.isEmpty) return;
    final from = _on ?? (by > 0 ? -1 : _events.length);
    _goTo((from + by).clamp(0, _events.length - 1));
  }

  void _open() {
    final at = _on;
    if (at == null) return;
    // A savings goal's money has no row to open (#418): the first that has.
    final row = _events[at].lines
        .map((l) => l.row)
        .where((r) => !widget.f.isGoal(r))
        .firstOrNull;
    if (row == null) return;
    _goTo(null);
    widget.onOpen?.call(row);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowRight:
        _step(1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowLeft:
        _step(-1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.escape:
        // The card first, then the zoom: Esc steps back one thing at a time.
        if (_on != null) {
          _goTo(null);
          return KeyEventResult.handled;
        }
        if (!widget.zoomed) return KeyEventResult.ignored;
        widget.onZoomOut();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.enter:
      case LogicalKeyboardKey.numpadEnter:
      case LogicalKeyboardKey.space:
        if (_on == null) return KeyEventResult.ignored;
        _open();
        return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.f;
    _events = _eventsOf(f);
    final at = _on;
    final canOpen = widget.onOpen != null && _events.isNotEmpty;
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) {
          if (at == null && _bandX != null && widget.band != null) {
            if (!identical(_bandFor, f)) {
              _bandFor = f;
              _bandParts = widget.band!(f.end);
            }
            if (_bandParts.isEmpty) return const SizedBox.shrink();
            return CompositedTransformFollower(
              link: _link,
              showWhenUnlinked: false,
              targetAnchor: Alignment.topLeft,
              offset: Offset(
                _within(
                  _bandX! - _BandCard.width / 2,
                  0,
                  _where.width - _BandCard.width,
                ),
                _where.railY + 8,
              ),
              child: Align(
                alignment: Alignment.topLeft,
                child: IgnorePointer(
                  child: _BandCard(parts: _bandParts, end: f.end),
                ),
              ),
            );
          }
          if (at == null) return const SizedBox.shrink();
          return CompositedTransformFollower(
            link: _link,
            showWhenUnlinked: false,
            targetAnchor: Alignment.topLeft,
            offset: Offset(
              _within(
                _where.xs[at] - _BillCard.width / 2,
                0,
                _where.width - _BillCard.width,
              ),
              _where.railY + 8,
            ),
            child: Align(
              alignment: Alignment.topLeft,
              child: IgnorePointer(
                child: _BillCard(
                  lines: _events[at].lines,
                  owed: f.owed,
                  goalNote: (r) => !f.isGoal(r)
                      ? null
                      : r.date.isBefore(f.start)
                      ? context.t.planGoalStillCard
                      : context.t.planGoalToSpendCard(shortDate(r.date)),
                ),
              ),
            ),
          );
        },
        child: Focus(
          focusNode: _focus,
          // Zoomed in, the chart can hold focus even with no bill in view,
          // so Esc can take it back out (code review).
          canRequestFocus: canOpen || widget.zoomed,
          skipTraversal: !canOpen,
          // Tab onto the chart lands on the first event, so the keyboard
          // alone shows where it is; leaving puts the card away.
          onFocusChange: (has) {
            if (has && _quietFocus) {
              _quietFocus = false;
            } else if (has) {
              _step(1);
            } else {
              _goTo(null);
            }
          },
          onKeyEvent: _onKey,
          child: CustomMultiChildLayout(
            delegate: _ChartLayout(f, _events, _where),
            children: [
              LayoutId(
                id: 'paint',
                child: CustomPaint(
                  painter: _ForecastPainter(
                    f,
                    CurrencyScope.of(context),
                    bandBefore: widget.bandBefore,
                    zoomed: !widget.startsToday,
                    pick: _pick,
                    highlightX: at == null ? null : _where.xs[at],
                    // Not on a card: a bare figure there doesn't say whether
                    // it is owed or in credit, and every other figure on a
                    // card's forecast does.
                    scrubX: at == null && !f.owed && _pick == null
                        ? _scrub
                        : null,
                    // Named on the chart, by the chip's own name (#760: a
                    // first reader couldn't tell what the band was); a card
                    // has no chip, so its name carries the figure.
                    bandLabel: f.bandTotal == 0
                        ? null
                        : f.owed
                        ? context.t.planBandLabel(
                            formatRounded(
                              f.bandTotal,
                              currency: CurrencyScope.of(context),
                            ),
                          )
                        : context.t.planBandName,
                    lowWord: context.t.planLowestWord,
                    words: context.t,
                    lit: widget.lit,
                  ),
                ),
              ),
              // Where each event sits, marked so a test can aim at one;
              // the owner below does all the hitting.
              for (var i = 0; i < _events.length; i++)
                LayoutId(
                  key: ValueKey('forecast-event-${_events[i].id}'),
                  id: 'event$i',
                  child: const IgnorePointer(child: SizedBox.shrink()),
                ),
              LayoutId(
                id: 'hit',
                child: MouseRegion(
                  cursor: canOpen && at != null
                      ? SystemMouseCursors.click
                      : MouseCursor.defer,
                  onHover: (e) {
                    if (_pick == null) _hover(e.localPosition);
                  },
                  onExit: (_) {
                    if (_scrub != null || _bandX != null) {
                      setState(() {
                        _scrub = null;
                        _bandX = null;
                      });
                    }
                    _leaveBand();
                    _goTo(null);
                    if (_portal.isShowing) _portal.hide();
                  },
                  child: GestureDetector(
                    key: const ValueKey('forecast-events'),
                    behavior: HitTestBehavior.opaque,
                    // Press and drag sideways to pick days to look closer
                    // at (#805). A click that hardly moves is still a click.
                    dragStartBehavior: DragStartBehavior.down,
                    onHorizontalDragStart: _pickStart,
                    onHorizontalDragUpdate: _pickMove,
                    onHorizontalDragEnd: (_) => _pickEnd(),
                    onHorizontalDragCancel: _pickCancel,
                    onTapUp: widget.onOpen == null
                        ? null
                        : (d) {
                            // Only the bill whose card is showing: a click
                            // while reading a plain day opened one that
                            // could be weeks away.
                            _hover(d.localPosition);
                            _open();
                          },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Puts the painter, the event markers and the one hover owner over the
/// plot, and tells the chart's state where each event landed.
class _ChartLayout extends MultiChildLayoutDelegate {
  _ChartLayout(this.f, this.events, this.where);
  final Forecast f;
  final List<_ChartEvent> events;
  final _Where where;

  @override
  void performLayout(Size size) {
    layoutChild('paint', BoxConstraints.tight(size));
    positionChild('paint', Offset.zero);
    final g = _ChartGeometry(f, size);
    where
      ..width = g.w
      ..size = size
      ..railY = g.railY
      ..xs = [
        for (final e in events)
          // The middle of that day's ticks, which the geometry spreads a
          // few pixels apart: aiming at the cluster lands on the day. The
          // payday past the end sits in the right gutter.
          if (e.steps.isEmpty)
            g.w
          else
            e.steps.fold(0.0, (sum, i) => sum + g.xs[i]) / e.steps.length,
      ];
    // The plot and the rail, not the dates under them: a pointer cursor
    // over the date row would offer nothing.
    layoutChild(
      'hit',
      BoxConstraints.tight(
        Size(
          size.width,
          (g.railY + _ChartGeometry._railBand / 2).clamp(0.0, size.height),
        ),
      ),
    );
    positionChild('hit', Offset.zero);
    for (var i = 0; i < events.length; i++) {
      layoutChild('event$i', BoxConstraints.tight(const Size.square(1)));
      positionChild('event$i', Offset(where.xs[i] - 0.5, g.railY - 0.5));
    }
  }

  @override
  bool shouldRelayout(_ChartLayout old) =>
      old.f != f || old.events.length != events.length;
}

/// Back to the whole forecast from a stretch the person dragged out
/// (#805). Shown only while zoomed in; Esc on the chart does the same.
class _ZoomOut extends StatelessWidget {
  const _ZoomOut({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Hoverable(
    key: const ValueKey('forecast-zoom-out'),
    onTap: onTap,
    builder: (hover) => DecoratedBox(
      decoration: BoxDecoration(
        color: hover ? Mid.hover : Mid.card,
        border: Border.all(color: Mid.rule),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.zoom_out, size: 14, color: Mid.ink2),
            const SizedBox(width: 4),
            Text(context.t.forecastZoomOut, style: onest(11, color: Mid.ink2)),
          ],
        ),
      ),
    ),
  );
}

/// What a forecast dot stands for.
class _BillCard extends StatelessWidget {
  const _BillCard({required this.lines, this.owed = false, this.goalNote});

  /// Under the name of a savings goal's money (#418), what it is; null
  /// for a row of the ledger.
  final String? Function(RegisterRow row)? goalNote;
  static const width = 300.0;
  final List<({RegisterRow row, int balanceAfter})> lines;
  final bool owed;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final last = lines.last;
    return Material(
      key: const ValueKey('forecast-bill-card'),
      color: Mid.raised,
      elevation: 12,
      shadowColor: Colors.black,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: width,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              shortDate(last.row.date),
              style: onest(12, color: Mid.ink3, tabular: true),
            ),
            const SizedBox(height: 4),
            for (final l in lines) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _payeeText(t, l.row),
                          style: onest(13.5, weight: 500),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          // Pay that varies: the forecast counts on the least.
                          goalNote?.call(l.row) ??
                              (l.row.estimate != null
                                  ? t.planAtLeastEstimate(rowCategory(t, l.row))
                                  : l.row.memo.isNotEmpty
                                  ? l.row.memo
                                  : rowCategory(t, l.row)),
                          style: onest(12, color: Mid.ink3),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    // Money out plain, in with +. The register's red minus
                    // isn't used here: coral in the forecast says it runs out.
                    '${l.row.amount > 0 ? '+' : ''}${moneyIn(context, l.row.amount.abs())}',
                    style: onest(
                      13.5,
                      color: l.row.amount > 0 ? Mid.green : Mid.ink,
                      tabular: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
            ],
            Container(height: 1, color: Mid.rule),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  owed ? t.planOwedAfter : t.planBalanceAfter,
                  style: onest(12, color: Mid.ink3),
                ),
                const Spacer(),
                Text(
                  roundedIn(context, last.balanceAfter),
                  style: onest(
                    12.5,
                    color: !owed && last.balanceAfter < 0
                        ? Mid.coral
                        : Mid.ink2,
                    tabular: true,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ForecastPainter extends CustomPainter {
  _ForecastPainter(
    this.f,
    this.currency, {
    this.highlightX,
    this.scrubX,
    this.bandLabel,
    required this.lowWord,
    required this.words,
    required this.lit,
    this.bandBefore = 0,
    this.zoomed = false,
    this.pick,
  }) : super(repaint: lit);
  final Currency currency;
  final Forecast f;

  /// What the band already held at the first day shown (#805).
  final int bandBefore;

  /// [f] is a stretch of the forecast the person dragged out (#805): it
  /// doesn't start today, so the dot that ties the line to the Working
  /// figure isn't drawn.
  final bool zoomed;

  /// The stretch being dragged across, left and right, while the button is
  /// still down (#805).
  final (double, double)? pick;

  /// "Lowest", set before the dip's figure: with three figures on the line
  /// a first reader could not tell which was which.
  final String lowWord;

  /// The names of the two parts under the line, and the lines under a
  /// day's balance that split it into them (#803).
  final Words words;

  /// The part of the key the pointer is on.
  final ValueNotifier<_Part?> lit;

  /// Names the band on a card, which has no chip to name it.
  final String? bandLabel;

  /// Where the pointer is while it is on no event: that day's balance is
  /// read off the line.
  final double? scrubX;

  /// Where the event the pointer or the keyboard is on sits. At a year the
  /// ticks are about a pixel apart, so the card alone doesn't say which one
  /// it speaks for.
  final double? highlightX;

  /// Drawn in these colors; a switch between light and dark repaints.
  final Palette palette = Mid.palette;

  @override
  void paint(Canvas canvas, Size size) {
    final g = _ChartGeometry(f, size, bandBefore: bandBefore);
    final w = g.w, h = g.h;
    final y = g.y;
    final zero = y(0);
    // Below zero is a shortfall, in coral; a wallet filled from the bank
    // isn't, and neither is a card (rule 2).
    final under = !f.owed && f.takeOut == 0;

    // Where the line goes: a flat run to each event, a step at it, and the
    // budget's spending sloping a day at a time between them.
    final pts = <Offset>[Offset(0, y(f.startBalance))];
    // Beside each point, the balance there and how much of it is money the
    // account has today (#803): what the fill under the line is split by.
    final mine = f.mineLeft();
    final mineFirst = mine.isEmpty ? 0 : (f.mineAtStart ?? f.startBalance);
    final at = <(int, int)>[(f.startBalance, mineFirst)];
    var prev = f.startBalance, prevMine = mineFirst;
    for (var i = 0; i < f.steps.length; i++) {
      final s = f.steps[i];
      final sx = g.xs[i];
      final m = mine.isEmpty ? 0 : mine[i];
      // All at once (#760), and what the Funds hold, is a drop on its day,
      // not a slope: it goes out that morning.
      if (!s.spending || f.spendingAtOnce || !s.date.isAfter(f.start)) {
        pts.add(Offset(sx, y(prev)));
        at.add((prev, prevMine));
      }
      pts.add(Offset(sx, y(s.balance)));
      at.add((s.balance, m));
      prev = s.balance;
      prevMine = m;
    }
    pts.add(Offset(w, y(prev)));
    at.add((prev, prevMine));
    final path = _roundedThrough(pts, 5);

    // What the budget plans to spend: the band between the line and where
    // it would run if only the dated rows happened (#398, owner 2026-11-09:
    // "a way to visualize things on the ledger's forecast that aren't bills
    // per se"). Groceries and the rest come out a day at a time, so there
    // is no one place on the line to point at; the gap between the two is
    // the whole of it, and it widens as the month goes on. Money out is
    // ordinary ink (rule 2): the band takes no colour of its own.
    if (f.bandTotal > 0) {
      final barePts = <Offset>[Offset(0, y(g.bareStart))];
      for (var i = 0; i < f.steps.length; i++) {
        if (f.steps[i].spending) continue;
        final sx = g.xs[i];
        barePts
          ..add(Offset(sx, y(i == 0 ? g.bareStart : g.bare[i - 1])))
          ..add(Offset(sx, y(g.bare[i])));
      }
      barePts.add(Offset(w, y(g.bare.isEmpty ? g.bareStart : g.bare.last)));
      final barePath = _roundedThrough(barePts, 5);
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, -4, w, h + 4));
      // Either of the two can be the upper one, so the band is what they
      // don't share, not one cut from the other: on a credit account the
      // steps are what's owed, so budgeted spending takes the line *up*
      // and the dated-rows-only line runs below it (code review).
      canvas.drawPath(
        Path.combine(
          PathOperation.xor,
          _closedDown(barePath, w, h),
          _closedDown(path, w, h),
        ),
        // Quiet until the key's chip is pointed at.
        Paint()
          ..color = Mid.ink3.withValues(
            alpha: lit.value == _Part.spend ? 0.5 : 0.26,
          ),
      );
      // Its top edge, dashed: nothing is scheduled up there, it is only
      // where the money would have stayed.
      final dash = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Mid.ink3.withValues(alpha: 0.75);
      for (final m in barePath.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 7) {
          canvas.drawPath(
            m.extractPath(d, (d + 3.5).clamp(0.0, m.length)),
            dash,
          );
        }
      }
      canvas.restore();
    }

    // Under the line, what the balance is made of (#803, the owner's
    // sketch C, 2026-12-19: "we need to put something on the forecast that
    // clearly shows when we're going into the future and when we're
    // spending money that we have right now"): gray for what's left of the
    // money in the account today, blue above it for money that comes in
    // after today. The gray's top is on the chart's own scale, like every
    // figure on it: where ₮0 is below the frame, the gray leaves the bottom
    // before it is all spent, and the gold dot says the day. (Split in
    // shares instead, it grew on a payday, as if pay added to it: code
    // review.) A card's line is what's owed and keeps its wash.
    final washTo = g.showsZero ? zero : h;
    final whole = Path.from(path)
      ..lineTo(w, washTo)
      ..lineTo(0, washTo)
      ..close();
    // The top of the gray at each point.
    double mineY(int k) {
      final (bal, m) = at[k];
      if (bal <= 0 || m <= 0) return washTo;
      if (m >= bal) return pts[k].dy;
      return y(m).clamp(pts[k].dy, washTo);
    }

    final split = !f.owed;
    final minePts = [
      for (var k = 0; k < pts.length; k++) Offset(pts[k].dx, mineY(k)),
    ];
    final mineArea = _roundedThrough(minePts, 5)
      ..lineTo(w, washTo)
      ..lineTo(0, washTo)
      ..close();
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(-4, -4, w + 4, washTo));
    canvas.drawPath(
      split ? Path.combine(PathOperation.difference, whole, mineArea) : whole,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 0),
          Offset(0, washTo),
          split
              ? [
                  Mid.blue.withValues(alpha: 0.30),
                  Mid.blue.withValues(alpha: 0.16),
                ]
              : [
                  Mid.blue.withValues(alpha: 0.24),
                  Mid.blue.withValues(alpha: 0.05),
                  Mid.blue.withValues(alpha: 0),
                ],
          split ? null : const [0, 0.7, 1],
        ),
    );
    if (split && mine.isNotEmpty) {
      canvas.drawPath(
        mineArea,
        Paint()..color = Mid.ink.withValues(alpha: 0.2),
      );
    }
    canvas.restore();

    // Where the ₮0 label sits, kept clear by the names placed later.
    Rect? zeroLabel;
    if (g.showsZero) {
      final dash = Paint()
        ..color = f.isShort ? Mid.coral.withValues(alpha: 0.45) : Mid.rule
        ..strokeWidth = 1;
      for (var dx = 0.0; dx < w; dx += 7) {
        canvas.drawLine(
          Offset(dx, zero),
          Offset((dx + 3).clamp(0, w), zero),
          dash,
        );
      }
      // Inside the plot, at the line's own left end: the right gutter it
      // used to sit in put it beside where the line ends, and it was read
      // as "you end with nothing".
      final zeroAt = Offset(0, (zero - 18).clamp(0.0, (h - 14).clamp(0.0, h)));
      _label(
        canvas,
        formatRounded(0, currency: currency),
        // Clamped: with the window's high at ₮0 the label sat above the
        // chart, on the bills line.
        zeroAt,
        Mid.ink3,
      );
      zeroLabel = zeroAt & _measure(formatRounded(0, currency: currency)).size;
      if (f.isShort) {
        canvas.save();
        canvas.clipRect(Rect.fromLTRB(-4, zero, w + 4, h));
        canvas.drawPath(
          Path.from(path)
            ..lineTo(w, zero)
            ..lineTo(0, zero)
            ..close(),
          Paint()..color = Mid.coral.withValues(alpha: 0.18),
        );
        canvas.restore();
      }
    }

    // The amount the person asked to be warned under (#407): a dashed line
    // in amber, its amount at the left end, clear of the ₮0 label.
    Rect? floorLabel;
    final floorY = y(f.floor);
    if (g.showsFloor) {
      final dash = Paint()
        ..color = Mid.gold.withValues(alpha: 0.55)
        ..strokeWidth = 1;
      for (var dx = 0.0; dx < w; dx += 7) {
        canvas.drawLine(
          Offset(dx, floorY),
          Offset((dx + 3).clamp(0, w), floorY),
          dash,
        );
      }
      final text = formatRounded(f.floor, currency: currency);
      final size = _measure(text).size;
      var at = Offset(0, (floorY - 18).clamp(0.0, (h - 14).clamp(0.0, h)));
      if (zeroLabel != null && (at & size).inflate(2).overlaps(zeroLabel)) {
        at = Offset(0, (floorY + 4).clamp(0.0, (h - 14).clamp(0.0, h)));
      }
      _label(canvas, text, at, Mid.gold);
      floorLabel = at & size;
    }

    // The event being read, from the top of the plot down to its tick on
    // the rail: the card is clamped inside the chart, so on a long span it
    // can sit well away from the event it speaks for. Drawn under the
    // line, the figures and the ticks, which all stay on top of it.
    if (highlightX case final hx?) {
      canvas.drawLine(
        Offset(hx, 0),
        Offset(hx, g.railY),
        Paint()
          ..color = Mid.ink2.withValues(alpha: 0.5)
          ..strokeWidth = 1,
      );
    }

    // A glow under the stroke, then the stroke itself: lighter at the top,
    // deeper at the bottom.
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final bottom = g.showsZero ? zero : h + 4;
    // A savings goal's money (#418): its step is dashed, since no row is
    // behind it, so the glow and the solid stroke leave that stretch out.
    // On a card what's owed goes up, so the step runs the other way.
    final goalSteps = <(double x, double top, double foot)>[
      for (var i = 0; i < f.steps.length; i++)
        if (f.isGoal(f.steps[i].row))
          () {
            final from = y(i == 0 ? f.startBalance : f.steps[i - 1].balance);
            final to = y(f.steps[i].balance);
            return (g.xs[i], from < to ? from : to, from < to ? to : from);
          }(),
    ];
    canvas.save();
    for (final (gx, top, foot) in goalSteps) {
      if (foot - top > 12) {
        canvas.clipRect(
          Rect.fromLTRB(gx - 6, top + 4, gx + 6, foot - 4),
          clipOp: ui.ClipOp.difference,
        );
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = Mid.blue.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.2),
    );
    // Amber below the amount the person set (#407), down to ₮0.
    final blueTo = g.showsFloor && floorY < bottom ? floorY : bottom;
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(-4, -4, w + 4, blueTo));
    canvas.drawPath(path, stroke..color = Mid.blue);
    canvas.restore();
    if (blueTo < bottom) {
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(-4, blueTo, w + 4, bottom));
      canvas.drawPath(path, stroke..color = Mid.gold);
      canvas.restore();
    }
    if (g.showsZero) {
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(-4, zero, w + 4, h + 4));
      canvas.drawPath(path, stroke..color = under ? Mid.coral : Mid.blue);
      canvas.restore();
    }
    canvas.restore();
    for (final (gx, top, foot) in goalSteps) {
      if (foot - top <= 12) continue;
      // Dashes of 4 with 3 between, centered in the stretch left out, so
      // a short step still reads as broken; each in the line's own color
      // at its height.
      final room = foot - top - 8;
      final count = ((room + 3) / 7).floor();
      var at = top + 4 + (room - (count * 7 - 3)) / 2;
      for (var n = 0; n < count; n++, at += 7) {
        final mid = at + 2;
        canvas.drawLine(
          Offset(gx, at),
          Offset(gx, at + 4),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = g.showsZero && mid > zero
                ? (under ? Mid.coral : Mid.blue)
                : mid > blueTo
                ? Mid.gold
                : Mid.blue,
        );
      }
    }

    // The rail: what happens, under the shape it causes. A tick for each
    // bill below the rail, money in above it in green. The line stops being
    // a wire with dots stuck to it.
    canvas.drawLine(
      Offset(0, g.railY),
      Offset(w, g.railY),
      Paint()
        ..color = Mid.rule
        ..strokeWidth = 1,
    );
    for (var i = 0; i < f.steps.length; i++) {
      final s = f.steps[i];
      if (s.spending) continue;
      final inward = s.row.amount > 0;
      // The part of the key under the pointer stands taller; the other
      // side steps back.
      final on = lit.value == (inward ? _Part.income : _Part.out);
      final dim = lit.value != null && lit.value != _Part.spend && !on;
      // Money in is the bigger mark: there are few of them, and they are
      // what the eye looks for (#759).
      final len = (inward ? 11.0 : 8.0) + (on ? 4 : 0);
      final wide = inward ? 4.0 : 2.8;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            g.xs[i] - wide / 2,
            g.railY - (inward ? len : 0),
            wide,
            len,
          ),
          Radius.circular(wide / 2),
        ),
        Paint()
          ..color = (inward ? Mid.green : Mid.ink2).withValues(
            alpha: dim ? 0.3 : 1,
          ),
      );
    }

    // Where the line begins: the Working balance beside it, marked so the
    // two are seen to be one number. A zoomed chart begins on another day.
    if (!zoomed) {
      final startAt = Offset(0, y(f.startBalance));
      canvas.drawCircle(
        startAt,
        9,
        Paint()..color = Mid.blue.withValues(alpha: 0.2),
      );
      canvas.drawCircle(startAt, 4.5, Paint()..color = Mid.ink);
      canvas.drawCircle(
        startAt,
        4.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Mid.blue,
      );
    }

    // The figures sit at their points, and only where nothing else on the
    // card says them: the dip, drawn large, and where you land.
    final bigLow = !f.owed && f.low < f.startBalance;
    final placed = <Rect>[?zeroLabel, ?floorLabel];
    void tag(
      String text,
      Offset at,
      Color color,
      double size,
      List<(bool right, bool above)> spots, {
      int weight = 400,
      bool mustShow = false,
      String? lead,
    }) {
      final tp = TextPainter(
        text: TextSpan(
          children: [
            if (lead != null)
              TextSpan(
                text: '$lead  ',
                style: onest(11, color: Mid.ink3),
              ),
            TextSpan(text: text),
          ],
          style: onest(size, color: color, weight: weight, tabular: true),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      for (final (right, above) in spots) {
        final r = Rect.fromLTWH(
          right ? at.dx + 7 : at.dx - 7 - tp.width,
          above ? at.dy - tp.height - 4 : at.dy + 4,
          tp.width,
          tp.height,
        );
        if (r.left < 0 || r.right > w || r.top < 0 || r.bottom > h) continue;
        if (placed.any((o) => o.inflate(3).overlaps(r))) continue;
        placed.add(r);
        tp.paint(canvas, r.topLeft);
        return;
      }
      // No spot fits. With no sentence to fall back on, the card's own
      // figure is the whole answer, so it is never dropped: put it where it
      // fits inside the plot rather than nowhere.
      if (!mustShow) return;
      final r = Rect.fromLTWH(
        (at.dx - tp.width / 2).clamp(0.0, (w - tp.width).clamp(0.0, w)),
        (at.dy + 4).clamp(0.0, (h - tp.height).clamp(0.0, h)),
        tp.width,
        tp.height,
      );
      placed.add(r);
      tp.paint(canvas, r.topLeft);
    }

    String amount(int v) => formatRounded(v, currency: currency);
    // The day comes first: the same balance can come round again later, and
    // since the budget's spending became steps (#179) the low is often one
    // of those, which are not spread. Matching on the amount alone put the
    // figure, its ring and its date in the wrong column.
    final lowX = () {
      for (var i = 0; i < f.steps.length; i++) {
        final s = f.steps[i];
        if (s.date == f.lowDate && s.balance == f.low && !s.spending) {
          return g.xs[i];
        }
      }
      return g.x(f.lowDate);
    }();
    // Zero counts as short (`buildForecast`, owner 2026-10-05), so a balance
    // that lands exactly on ₮0 is coral like any other shortfall.
    final lowShort = under && f.low <= 0;
    // Under the amount the person set (#407), and not short: amber.
    final lowUnder = !lowShort && g.showsFloor && f.low < f.floor;
    final lowInk = lowShort
        ? Mid.coral
        : lowUnder
        ? Mid.gold
        : Mid.ink;
    // The dip is the card's one big number now that no sentence says it.
    if (bigLow) {
      tag(
        amount(f.low),
        Offset(lowX, y(f.low)),
        lowInk,
        19,
        [(false, false), (false, true), (true, false), (true, true)],
        weight: 600,
        mustShow: true,
        lead: lowWord,
      );
      canvas.drawCircle(Offset(lowX, y(f.low)), 4, Paint()..color = Mid.card);
      canvas.drawCircle(
        Offset(lowX, y(f.low)),
        4,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.25
          ..color = lowShort
              ? Mid.coral
              : lowUnder
              ? Mid.gold
              : Mid.blue,
      );
    }
    // Where you land: the figure the card never said, and the one whose
    // absence made the end of the line read as the edge of the box. When
    // the month ends at its own lowest point the big figure has already
    // said it, so it isn't printed a second time.
    if (f.steps.isNotEmpty) {
      final endY = y(f.endBalance);
      // Not when the dip already carries it, and not when the ₮0 line's own
      // label says it: a card paid off to ₮0 printed ₮0 at both ends.
      if ((!bigLow || f.endBalance != f.low) &&
          !(g.showsZero && f.endBalance == 0)) {
        // A paycheck on the last day (Two paychecks, Next paycheck) moves
        // the line at its own day, short of the right edge (and all at once,
        // the new month's money after it): the figure goes left of the
        // first move that day, on the side the line before it isn't, or
        // the climb runs through it.
        final first = f.steps.indexWhere((s) => !s.date.isBefore(f.end));
        final moves = first >= 0 && g.xs[first] < w - 1;
        final before = first > 0 ? f.steps[first - 1].balance : f.startBalance;
        final higher = endY <= y(before);
        tag(
          amount(f.endBalance),
          Offset(moves ? g.xs[first] : w, endY),
          under && f.endBalance <= 0 ? Mid.coral : Mid.ink,
          15,
          // Under the last flat run first: above it is where the step down
          // to it comes through, and the line would cross the figure. Left
          // of a last day's move, on the side away from the run before it.
          moves && higher
              ? [(false, true), (false, false)]
              : [(false, false), (false, true)],
          weight: 600,
        );
      }
      canvas.drawCircle(
        Offset(pts.last.dx, endY),
        3.5,
        Paint()..color = Mid.card,
      );
      canvas.drawCircle(
        Offset(pts.last.dx, endY),
        3.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = under && f.endBalance <= 0 ? Mid.coral : Mid.blue,
      );
    }

    // A zoomed line starts on another day than today, with no Working
    // figure beside it: what that day starts with is half of what the
    // person zoomed in to see (budget app review). Not when the dip is
    // that same point.
    if (zoomed && (!bigLow || f.low != f.startBalance)) {
      final startY = y(f.startBalance);
      tag(
        amount(f.startBalance),
        Offset(0, startY),
        under && f.startBalance <= 0 ? Mid.coral : Mid.ink,
        15,
        [(true, true), (true, false)],
        weight: 600,
      );
      canvas.drawCircle(Offset(0, startY), 3.5, Paint()..color = Mid.card);
      canvas.drawCircle(
        Offset(0, startY),
        3.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Mid.blue,
      );
    }

    // The day the money the account has today is all spent (#803): a gold
    // dot on the line at the step that spends the last of it, and the date
    // beside it. Not where that step is already at ₮0 or under, which the
    // shortfall's coral says, and not on a wallet, whose day to take cash
    // out says it (both reviews).
    final spentAt = f.mineSpentAt;
    if (split &&
        spentAt != null &&
        f.takeOut == 0 &&
        f.steps[spentAt].balance > 0) {
      final dot = Offset(g.xs[spentAt], y(f.steps[spentAt].balance));
      tag(
        shortDate(f.steps[spentAt].date),
        dot,
        Mid.gold,
        13,
        [(false, true), (true, true), (true, false), (false, false)],
        weight: 600,
        mustShow: true,
        lead: words.planMineGone,
      );
      canvas.drawCircle(dot, 4.5, Paint()..color = Mid.gold);
      canvas.drawCircle(
        dot,
        4.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Mid.card,
      );
      placed.add(Rect.fromCircle(center: dot, radius: 6));
    }

    // A savings goal's money (#418): a hollow ring at the foot of its
    // dashed step (an amount expected, not a row), and beside a step tall
    // enough to hold them, the goal's name and the amount. A short one is
    // named by its card and the key's chip.
    for (final (i, s) in f.steps.indexed) {
      if (!f.isGoal(s.row)) continue;
      final from = y(i == 0 ? f.startBalance : f.steps[i - 1].balance);
      final foot = Offset(g.xs[i], y(s.balance));
      // The dip's own ring is already there.
      if (!(s.date == f.lowDate && s.balance == f.low)) {
        canvas.drawCircle(foot, 4.5, Paint()..color = Mid.card);
        canvas.drawCircle(
          foot,
          4.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = Mid.ink,
        );
        placed.add(Rect.fromCircle(center: foot, radius: 6));
      }
      if ((foot.dy - from).abs() > 26) {
        tag(
          '−${amount(-s.row.amount)}',
          Offset(g.xs[i], (from + foot.dy) / 2 - 12),
          Mid.ink,
          12,
          [(true, false), (false, false)],
          weight: 600,
          lead: s.row.payee,
        );
      }
    }

    // Each part named inside itself, where it has the most room, and only
    // where it fits clear of the figures already placed.
    if (split) {
      // The last point at or before [x]; the points run left to right.
      int stepAt(double x) {
        var lo = 0, hi = pts.length - 1;
        while (lo < hi) {
          final mid = (lo + hi + 1) ~/ 2;
          if (pts[mid].dx <= x) {
            lo = mid;
          } else {
            hi = mid - 1;
          }
        }
        return lo;
      }

      void name(
        String text,
        Color color,
        double Function(int k) top,
        double Function(int k) bottom,
      ) {
        final tp = TextPainter(
          text: TextSpan(
            text: text,
            style: onest(11, color: color, weight: 600),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        Rect? best;
        var bestRoom = 0.0;
        for (var x = 6.0; x + tp.width + 6 <= w; x += 6) {
          var lo = double.infinity, hi = -double.infinity;
          for (var dx = 0.0; dx <= tp.width; dx += 4) {
            final k = stepAt(x + dx);
            final t = top(k), b = bottom(k);
            if (t > hi) hi = t;
            if (b < lo) lo = b;
          }
          final room = lo - hi;
          if (room < tp.height + 6 || room <= bestRoom) continue;
          final r = Rect.fromLTWH(
            x,
            (hi + lo) / 2 - tp.height / 2,
            tp.width,
            tp.height,
          );
          if (r.bottom > h || placed.any((o) => o.inflate(3).overlaps(r))) {
            continue;
          }
          bestRoom = room;
          best = r;
        }
        if (best == null) return;
        placed.add(best);
        tp.paint(canvas, best.topLeft);
      }

      if (mine.any((m) => m > 0)) {
        name(words.planMineName, Mid.ink2, mineY, (_) => washTo);
      }
      if (at.any((v) => v.$1 > v.$2 && v.$1 > 0)) {
        name(words.planToComeName, Mid.blue, (k) => pts[k].dy, mineY);
      }
    }

    // The band's name, last, so it keeps clear of every figure: a word
    // beside "₮2,000,000" read as that much spent (budget app review).
    // With no clear place, an account's chart leaves it out, since the
    // key's chip names the band; a card has no chip, and its name carries
    // the band's own figure, so there it is always drawn.
    if (bandLabel case final text? when f.bandTotal > 0) {
      // The band's top and foot at [x]: the last step at or before it.
      (double, double)? edges(double x) {
        var i = -1;
        for (var k = 0; k < f.steps.length; k++) {
          if (g.xs[k] <= x) i = k;
        }
        if (i < 0) return null;
        final a = y(g.bare[i]), b = y(f.steps[i].balance);
        return a < b ? (a, b) : (b, a);
      }

      final size = _measure(text).size;
      final half = size.width / 2;

      // The name's top center, or null with no place for it.
      Offset? place({required bool clear}) {
        bool free(Offset top) {
          final r = Rect.fromLTWH(
            top.dx - half,
            top.dy,
            size.width,
            size.height,
          );
          return !clear ||
              !placed.any(
                (o) => Rect.fromLTRB(
                  o.left - 72,
                  o.top - 3,
                  o.right + 72,
                  o.bottom + 3,
                ).overlaps(r),
              );
        }

        // Inside the band, with the most room round the name across all
        // of it: never across a drop in the line (#760), and kept out of
        // the last stretch, where the final marker sits.
        Offset? best;
        var bestRoom = 10.0;
        for (var x = half + 4; x <= w * 0.72 && x <= w - half - 4; x += 6) {
          final at = edges(x);
          if (at == null) continue;
          final mid = (at.$1 + at.$2) / 2;
          var room = double.infinity;
          for (var dx = -half; dx <= half; dx += 4) {
            final e = edges(x + dx);
            if (e == null) {
              room = 0;
              break;
            }
            final r = [mid - e.$1, e.$2 - mid].reduce((p, q) => p < q ? p : q);
            if (r < room) room = r;
          }
          final top = Offset(x, mid - 7);
          if (room >= bestRoom && (best == null || room > bestRoom)) {
            if (!free(top)) continue;
            bestRoom = room;
            best = top;
          }
        }
        if (best != null) return best;
        // A band too thin for that has it just over its top edge, where
        // it is widest; under the line with no room above.
        var widest = 0.0;
        for (var x = half + 4; x <= w * 0.72 && x <= w - half - 4; x += 6) {
          final e = edges(x);
          if (e == null || e.$2 - e.$1 < 3 || e.$2 - e.$1 <= widest) continue;
          final top = Offset(x, e.$1 > 16 ? e.$1 - 16 : e.$2 + 4);
          if (top.dy + 14 > h || !free(top)) continue;
          widest = e.$2 - e.$1;
          best = top;
        }
        return best;
      }

      final at = place(clear: true) ?? (f.owed ? place(clear: false) : null);
      if (at != null) _label(canvas, text, at, Mid.ink3, center: true);
    }

    // Just dates: where it starts, the dip, and where it stops. The dip's
    // own date always shows — with no sentence left to say it, "down to
    // ₮91,000" with no day attached cannot be acted on, and in the
    // to-income range the dip is usually right before the end, which is
    // exactly where it used to be dropped. The ends give way to it instead.
    final endX = g.x(f.end);
    final showLow = !f.owed && f.low < f.startBalance;
    final (startText, lowText, endText) = (
      shortDate(f.start),
      shortDate(f.lowDate),
      shortDate(f.end),
    );
    final lowHalf = _widthOf(lowText) / 2 + 8;
    final lowAt = lowX.clamp(lowHalf, w - lowHalf);
    if (!showLow || lowAt - lowHalf > _widthOf(startText)) {
      _label(canvas, startText, Offset(0, g.datesY), Mid.ink3);
    }
    if (showLow) {
      _label(canvas, lowText, Offset(lowAt, g.datesY), lowInk, center: true);
    }
    if (!showLow || (endX - lowAt).abs() > lowHalf + _widthOf(endText) / 2) {
      _label(canvas, endText, Offset(endX, g.datesY), Mid.ink3, center: true);
    }

    // The day under the pointer: a hairline, a dot on the line, and that
    // day's date and balance. Last, so it sits over everything else.
    if (scrubX case final sx?) {
      final day = g.dayAt(sx);
      var balance = f.startBalance;
      var have = mine.isEmpty ? 0 : mineFirst;
      for (var i = 0; i < f.steps.length; i++) {
        final s = f.steps[i];
        if (s.date.isAfter(day)) break;
        balance = s.balance;
        if (mine.isNotEmpty) have = mine[i];
      }
      final at = Offset(g.x(day), y(balance));
      canvas.drawLine(
        Offset(at.dx, 0),
        Offset(at.dx, g.railY),
        Paint()
          ..color = Mid.ink2.withValues(alpha: 0.5)
          ..strokeWidth = 1,
      );
      canvas.drawCircle(at, 5, Paint()..color = Mid.blue);
      canvas.drawCircle(
        at,
        5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Mid.ink,
      );
      final date = TextPainter(
        text: TextSpan(
          text: shortDate(day),
          style: onest(11, color: Mid.ink3, tabular: true),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final figure = TextPainter(
        text: TextSpan(
          text: amount(balance),
          style: onest(
            14,
            weight: 600,
            color: under && balance <= 0 ? Mid.coral : Mid.ink,
            tabular: true,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      // What that balance is made of (#803): a line for each part, only
      // while it has both; one alone would repeat the balance.
      final both = split && balance > have && have > 0;
      final parts = <TextPainter>[
        if (both)
          TextPainter(
            text: TextSpan(
              text: words.planMineLeft(amount(have)),
              style: onest(11.5, color: Mid.ink2, tabular: true),
            ),
            textDirection: TextDirection.ltr,
          )..layout(),
        if (both)
          TextPainter(
            text: TextSpan(
              text: words.planToComeLeft(amount(balance - have)),
              style: onest(11.5, color: Mid.blue, tabular: true),
            ),
            textDirection: TextDirection.ltr,
          )..layout(),
      ];
      final boxW =
          [
            date.width,
            figure.width,
            for (final p in parts) p.width,
          ].reduce((a, b) => a > b ? a : b) +
          20;
      final boxH =
          date.height +
          figure.height +
          14 +
          parts.fold(0.0, (sum, p) => sum + p.height + 2);
      final left = at.dx + 12 + boxW > w ? at.dx - 12 - boxW : at.dx + 12;
      final top = (at.dy - boxH - 8).clamp(0.0, (h - boxH).clamp(0.0, h));
      final box = RRect.fromRectAndRadius(
        Rect.fromLTWH(left.clamp(0.0, w), top, boxW, boxH),
        const Radius.circular(8),
      );
      canvas.drawRRect(box, Paint()..color = Mid.ground);
      canvas.drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Mid.rule,
      );
      date.paint(canvas, Offset(box.left + 10, box.top + 6));
      figure.paint(canvas, Offset(box.left + 10, box.top + 8 + date.height));
      var lineY = box.top + 10 + date.height + figure.height;
      for (final p in parts) {
        p.paint(canvas, Offset(box.left + 10, lineY));
        lineY += p.height + 2;
      }
    }
    if (pick case final at?) _paintPick(canvas, g, at);
  }

  /// The stretch being dragged across (#805): a wash over the plot between
  /// the two edges, an edge line at each, and the first and last day it
  /// takes in under them, where the chart's own dates go.
  void _paintPick(Canvas canvas, _ChartGeometry g, (double, double) at) {
    final (a, b) = at;
    final left = a < b ? a : b, right = a < b ? b : a;
    final l = left.clamp(0.0, g.w), r = right.clamp(0.0, g.w);
    final bottom = g.railY + _ChartGeometry._railBand / 2;
    // The chart's own dates make way for the two being picked.
    canvas.drawRect(
      Rect.fromLTRB(-2, g.datesY - 1, g.w + 2, g.datesY + 16),
      Paint()..color = Mid.card,
    );
    canvas.drawRect(
      Rect.fromLTRB(l, 0, r, bottom),
      Paint()..color = Mid.blue.withValues(alpha: 0.16),
    );
    final edge = Paint()
      ..color = Mid.blue
      ..strokeWidth = 1.5;
    canvas.drawLine(Offset(l, 0), Offset(l, bottom), edge);
    canvas.drawLine(Offset(r, 0), Offset(r, bottom), edge);
    final from = shortDate(g.dayAt(l)), to = shortDate(g.dayAt(r));
    final fromW = _widthOf(from), toW = _widthOf(to);
    _label(
      canvas,
      from,
      Offset(_within(l - fromW / 2, 0, g.w - fromW), g.datesY),
      Mid.blue,
    );
    if (r - l > (fromW + toW) / 2 + 8) {
      _label(
        canvas,
        to,
        Offset(_within(r - toW / 2, 0, g.w - toW), g.datesY),
        Mid.blue,
      );
    }
  }

  double _widthOf(String text) => (TextPainter(
    text: TextSpan(text: text, style: onest(11, tabular: true)),
    textDirection: TextDirection.ltr,
  )..layout()).width;

  /// How wide a chart label comes out, so one can be kept inside the plot
  /// or left out when there is no room for it.
  TextPainter _measure(String text) => TextPainter(
    text: TextSpan(text: text, style: onest(11, tabular: true)),
    textDirection: TextDirection.ltr,
  )..layout();

  void _label(
    Canvas canvas,
    String text,
    Offset at,
    Color color, {
    bool alignRight = false,
    bool center = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: onest(11, color: color, tabular: true),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      alignRight
          ? at.translate(-tp.width, 0)
          : center
          ? at.translate(-tp.width / 2, 0)
          : at,
    );
  }

  @override
  bool shouldRepaint(_ForecastPainter old) =>
      old.f != f ||
      old.palette != palette ||
      old.currency != currency ||
      old.highlightX != highlightX ||
      old.scrubX != scrubX ||
      old.pick != pick ||
      old.zoomed != zoomed ||
      old.bandBefore != bandBefore ||
      old.lowWord != lowWord ||
      old.words != words;
}

/// Under the balance header, after an import started the account where a
/// bank file that ended early starts (#700, sketch A): how far the cleared
/// balance on the day of the balance given is from it, and the rows still
/// to come in. Gone once they agree.
class StatedApartLine extends StatelessWidget {
  const StatedApartLine({
    super.key,
    required this.apart,
    required this.owed,
    required this.onImport,
    required this.onHide,
  });

  final ({DateTime day, int given, int here, DateTime? lastBankDay}) apart;
  final bool owed;
  final VoidCallback onImport;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    String money(int v) => moneyIn(context, owed ? -v : v);
    final given = money(apart.given), here = money(apart.here);
    final day = sayFullDate(t, apart.day);
    return Container(
      key: const ValueKey('stated-apart'),
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      decoration: BoxDecoration(
        color: Mid.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Mid.rule),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 17, color: Mid.note),
          const SizedBox(width: 8),
          Expanded(
            child: Text(switch (apart.lastBankDay) {
              // The bank's rows reach the day: nothing's missing.
              final last? when !last.isBefore(apart.day) =>
                t.ledgerStatedApartReached(given, day, here),
              final last? => t.ledgerStatedApart(
                given,
                day,
                here,
                sayFullDate(t, last),
              ),
              null => t.ledgerStatedApartNoBank(given, day, here),
            }, style: onest(13.5, color: Mid.ink2)),
          ),
          const SizedBox(width: 12),
          BarButton(
            key: const ValueKey('stated-apart-import'),
            label: t.importButton,
            onTap: onImport,
          ),
          const SizedBox(width: 6),
          BarButton(
            key: const ValueKey('stated-apart-hide'),
            label: t.ledgerStatedHide,
            onTap: onHide,
          ),
        ],
      ),
    );
  }
}
