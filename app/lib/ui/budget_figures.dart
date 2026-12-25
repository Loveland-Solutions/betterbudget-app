import 'dart:math' show max;

import 'package:flutter/material.dart';

import '../domain/budget_amounts.dart' show AssignRoom, RoomIs;
import '../domain/money.dart';
import '../domain/row_ready.dart';
import 'language.dart';
import 'theme.dart';

// How a Budget row's amounts are drawn, on the computer and the phone (#856;
// ADR 0004 "Budget rows: how much is left").

/// Green when the proper amount is in, gold when it's short. While the
/// budget is over-allocated ([over]) nothing is green, since some of it
/// isn't there. With nothing to say, [plain].
Color toneColor(RowTone tone, {required bool over, Color? plain}) =>
    switch (tone) {
      RowTone.short => Mid.gold,
      RowTone.enough when !over => Mid.green,
      _ => plain ?? Mid.ink2,
    };

/// Under the Assign button of an overspent row with nothing left to assign
/// (owner, 2026-12-26, #871): what [give] does there, with [left] to
/// assign. Null when it covers only some of what was [overspent], since a
/// later month's money already covers the rest.
String? coverSays(
  Words t, {
  required int give,
  required int overspent,
  required int left,
  required Currency currency,
}) => give < overspent
    ? null
    : left == 0
    ? t.budgetCoverSays(formatGlance(0, currency: currency))
    : t.budgetCoverSaysOver;

/// Under "Assign an additional ₮117,700 to be on track", when there isn't
/// that much to assign: how much there is, or that there's none (#858).
/// Null when [rest] fits in [room].
String? assignLimitSays(
  Words t, {
  required int rest,
  required AssignRoom room,
  required Currency currency,
}) {
  if (rest <= room.most) return null;
  if (room.most <= 0) {
    return room.of == RoomIs.afterSpent
        ? t.budgetAssignNoneAfterSpent
        : t.budgetAssignNone;
  }
  final amount = formatGlance(room.most, currency: currency);
  return switch (room.of) {
    RoomIs.left => t.budgetAssignOnly(amount),
    RoomIs.leftAndCovers => t.budgetAssignUpTo(amount),
    // Said under the button instead, by [coverSays].
    RoomIs.covers => null,
    RoomIs.afterSpent => t.budgetAssignAfterSpent(amount),
  };
}

/// "₮100,000 of ₮217,700": the first amount in [color], the rest quieter.
/// [words] is the whole message, given two stand-ins for its amounts, so a
/// language can put them in its own order.
TextSpan twoAmounts(
  String Function(String first, String second) words, {
  required String first,
  required String second,
  required double size,
  required Color color,
  Color? rest,
}) {
  const a = '\uE000', b = '\uE001';
  final quiet = onest(size, color: rest ?? Mid.ink2, tabular: true);
  final said = words(a, b).replaceAll(b, second);
  final at = said.indexOf(a);
  return TextSpan(
    style: quiet,
    children: [
      TextSpan(text: said.substring(0, at)),
      TextSpan(
        text: first,
        style: onest(size, weight: 600, color: color, tabular: true),
      ),
      TextSpan(text: said.substring(at + 1)),
    ],
  );
}

/// What a category has left to spend: "₮452,349", or "₮35,000 overspent".
/// Whole tugriks, never better than it is.
String leftWords(
  Words t,
  int left, {
  required bool overspent,
  required Currency currency,
}) => overspent
    ? t.budgetOverspentBy(formatGlance(-left, up: true, currency: currency))
    : formatGlance(left, currency: currency);

/// The color of what's left to spend and of its bar. A whole amount is green
/// while the budget is over-allocated too: the top says that, in red (owner,
/// 2026-12-25).
Color leftColor(LeftTone tone) => switch (tone) {
  LeftTone.all => Mid.green,
  LeftTone.some => Mid.gold,
  LeftTone.none => Mid.coral,
  LeftTone.ahead => Mid.ink,
};

/// How much is left to spend, as a bar that empties from left to right
/// (owner, 2026-12-25): what's left stands at the right end. With nothing
/// left it is empty, outlined in coral. The amount beside it says the same,
/// so a screen reader skips it.
class LeftBar extends StatelessWidget {
  const LeftBar({super.key, required this.tone, required this.share});
  final LeftTone tone;
  final double share;

  static const double height = 8;

  @override
  Widget build(BuildContext context) {
    final color = leftColor(tone);
    final round = BorderRadius.circular(height / 2);
    final empty = tone == LeftTone.none;
    return ExcludeSemantics(
      child: Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: empty
              ? color.withValues(alpha: 0.15)
              : Mid.ink.withValues(alpha: 0.12),
          borderRadius: round,
          border: empty ? Border.all(color: color, width: 1.5) : null,
        ),
        child: share <= 0
            ? null
            : LayoutBuilder(
                builder: (context, box) => Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    // Never shorter than a dot, so a little money is seen.
                    width: max(height, box.maxWidth * share),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: round,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
