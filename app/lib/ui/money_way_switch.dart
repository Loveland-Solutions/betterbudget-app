import 'package:flutter/material.dart';

import 'language.dart';
import 'theme.dart';

/// Money out | Money in, in words, for a new entry: the computer's entry row
/// (under Amount) and the phone's Ledger (beside the amount). A refund is
/// money in to a spending category (owner, 2026-12-15, #781: the +/− button
/// and the typed `+` weren't found).
///
/// It never takes the keyboard's focus, so a click leaves the cursor where
/// it was; on the computer `+` typed before the amount still does the same.
class MoneyWaySwitch extends StatelessWidget {
  const MoneyWaySwitch({
    super.key,
    required this.moneyIn,
    required this.onChanged,
    this.height = 26,
    this.fontSize = 12,
    this.vertical = false,
  });

  final bool moneyIn;
  final ValueChanged<bool> onChanged;

  /// One side's height.
  final double height;
  final double fontSize;

  /// Money out over Money in, for the phone: it stands beside the amount,
  /// where a row of its own would push the card past a small screen (the
  /// rows above the pad never scroll, #386).
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final radius = BorderRadius.circular(vertical ? 10 : height / 2);
    Widget side(bool isIn, String label) {
      final on = isIn == moneyIn;
      return SizedBox(
        height: height,
        child: Semantics(
          button: true,
          selected: on,
          child: Material(
            color: on ? Mid.raised : Colors.transparent,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: ValueKey(isIn ? 'money-in' : 'money-out'),
              canRequestFocus: false,
              onTap: on ? null : () => onChanged(isIn),
              mouseCursor: on
                  ? SystemMouseCursors.basic
                  : SystemMouseCursors.click,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: onest(
                      fontSize,
                      weight: on ? 600 : 400,
                      color: !on
                          ? Mid.ink2
                          : isIn
                          ? Mid.green
                          : Mid.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final out = side(false, t.entryMoneyOut);
    final into = side(true, t.entryMoneyIn);
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Mid.panel,
        borderRadius: BorderRadius.circular(vertical ? 12 : height / 2 + 2),
        border: Border.all(color: Mid.rule),
      ),
      child: vertical
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [out, into],
            )
          : Row(
              children: [
                Expanded(child: out),
                Expanded(child: into),
              ],
            ),
    );
  }
}
