import 'package:flutter/material.dart';

import '../domain/money.dart';
import '../domain/row_ready.dart';
import 'language.dart';
import 'theme.dart';

// How a Budget row's amounts are drawn, on the computer and the phone (#856;
// ADR 0004 "Budget rows: how much is left, without bars").

/// Green when the proper amount is in, gold when it's short. While the
/// budget is over-allocated ([over]) nothing is green, since some of it
/// isn't there. With nothing to say, [plain].
Color toneColor(RowTone tone, {required bool over, Color? plain}) =>
    switch (tone) {
      RowTone.short => Mid.gold,
      RowTone.enough when !over => Mid.green,
      _ => plain ?? Mid.ink2,
    };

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
