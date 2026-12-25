import 'package:flutter/material.dart';

import '../domain/income_ask.dart';
import '../domain/pay.dart';
import 'language.dart';
import 'theme.dart';

/// What a paycheck's button says: "Expected paycheck, 09.25", and with more
/// than one income to choose from, whose.
String expectedPaycheck(
  Words t,
  List<IncomeChoice> choices,
  IncomeChoice c,
  String Function(PaySchedule pay) named,
) => choices.length < 2
    ? t.incomeExpected(sayDate(t, c.payday))
    : t.incomeExpectedFrom(named(c.pay), sayDate(t, c.payday));

/// "Is this your expected paycheck, or extra money?" and its buttons (owner,
/// 2026-12-26). On a row being typed they take the place of Add; on a row
/// already there they answer for it.
class IncomeAskLine extends StatelessWidget {
  const IncomeAskLine({
    super.key,
    required this.choices,
    required this.named,
    required this.onExpected,
    required this.onExtra,
    this.ready = true,
    this.before,
    this.firstFocus,
  });

  final List<IncomeChoice> choices;

  /// What a pay is called, for two or more.
  final String Function(PaySchedule pay) named;
  final void Function(IncomeChoice choice) onExpected;
  final VoidCallback onExtra;

  /// Everything the row needs is typed. Not yet, a button says what's
  /// missing, as Add does.
  final bool ready;

  /// Cancel, on a row being typed.
  final Widget? before;

  /// The paycheck's button: Enter in the row's fields comes here, so a
  /// second Enter answers.
  final FocusNode? firstFocus;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    // On one line; with no room for that, the buttons under the question.
    return SizedBox(
      width: double.infinity,
      child: OverflowBar(
        alignment: MainAxisAlignment.spaceBetween,
        overflowAlignment: OverflowBarAlignment.end,
        spacing: 12,
        overflowSpacing: 8,
        children: [
          Text(
            t.incomeAsk,
            key: const ValueKey('income-ask'),
            style: onest(14, weight: 600, color: Mid.ink),
          ),
          Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: [
              // No wider than its word, whatever room there is.
              if (before case final b?)
                Row(mainAxisSize: MainAxisSize.min, children: [b]),
              _AnswerButton(
                key: const ValueKey('income-extra'),
                label: t.incomeExtra,
                onTap: onExtra,
              ),
              for (final (i, c) in choices.indexed)
                _AnswerButton(
                  key: ValueKey('income-expected-${c.pay.id}'),
                  label: expectedPaycheck(t, choices, c, named),
                  filled: ready,
                  focusNode: i == 0 ? firstFocus : null,
                  onTap: () => onExpected(c),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AnswerButton extends StatelessWidget {
  const _AnswerButton({
    super.key,
    required this.label,
    required this.onTap,
    this.filled = false,
    this.focusNode,
  });
  final String label;
  final VoidCallback onTap;
  final bool filled;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => Material(
    color: filled ? Mid.fill : Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: filled ? BorderSide.none : BorderSide(color: Mid.ink3),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      focusNode: focusNode,
      onTap: onTap,
      hoverColor: Mid.ink.withValues(alpha: 0.12),
      // The keys land here from the row's fields: seen, on the fill too.
      focusColor: Mid.ink.withValues(alpha: 0.22),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Text(
          label,
          style: onest(
            13,
            weight: 500,
            color: filled ? Mid.onFill : Mid.ink,
            tabular: true,
          ),
        ),
      ),
    ),
  );
}
