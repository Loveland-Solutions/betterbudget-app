import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../domain/budget.dart' show CategoryType;
import 'language.dart';
import 'register.dart' show Hoverable;
import 'theme.dart';

// The types of category, as cards at the top of the New category window and
// a category's Edit (#429; ADR 0004 "Three cards: As needed, Recurring
// payment, Savings goal"). Picking one asks only that type's questions. Each
// card's picture is two things that money is spent on.
//
// As needed is two types underneath: [CategoryType.dayToDay], spent each
// month, and [CategoryType.fund], built up for something later. The budget
// counts them alike and the forecast doesn't. The form no longer asks which
// (owner, 2026-12-24): a new one is spent each month, and one saved as
// built up stays so.

/// Whether [type] is on the As needed card and in its section on Budget.
bool isAsNeeded(CategoryType? type) =>
    type == CategoryType.dayToDay || type == CategoryType.fund;

/// "Choose a budget category type:" and the three cards under it.
class TypeCards extends StatelessWidget {
  const TypeCards({
    super.key,
    required this.type,
    required this.onPick,
    this.columns = 3,
  });

  /// The type the answers make now: its card is lit.
  final CategoryType type;

  final ValueChanged<CategoryType> onPick;

  /// Cards to a row: three on a computer, two on a phone.
  final int columns;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final cards = [
      (CategoryType.dayToDay, t.planTypeDay, t.planTypeDayMeans, null),
      (
        CategoryType.bill,
        t.planTypeBill,
        t.planTypeBillMeans,
        t.planTypeBillFor,
      ),
      (
        CategoryType.goal,
        t.planTypeGoal,
        t.planTypeGoalMeans,
        t.planTypeGoalFor,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(t.planTypeQ, style: onest(14, weight: 600)),
        const SizedBox(height: 10),
        for (var r = 0; r < cards.length; r += columns) ...[
          if (r > 0) const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, (kind, name, means, examples))
                    in cards.skip(r).take(columns).indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _TypeCard(
                      key: ValueKey('plan-type-${kind.name}'),
                      kind: kind,
                      name: name,
                      means: means,
                      examples: examples,
                      on:
                          kind == type ||
                          (isAsNeeded(kind) && isAsNeeded(type)),
                      pictureHeight: columns < 3 ? 66 : 84,
                      onTap: () => onPick(kind),
                    ),
                  ),
                ],
                // A card alone on its row is the others' size.
                for (var i = cards.length - r; i < columns; i++) ...[
                  const SizedBox(width: 10),
                  const Expanded(child: SizedBox()),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({
    super.key,
    required this.kind,
    required this.name,
    required this.means,
    required this.examples,
    required this.on,
    required this.pictureHeight,
    required this.onTap,
  });

  final CategoryType kind;
  final String name;
  final String means;

  /// Null when [means] names them.
  final String? examples;
  final bool on;
  final double pictureHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    label: name,
    child: Hoverable(
      onTap: onTap,
      builder: (hover) => Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        decoration: BoxDecoration(
          color: on ? Mid.blueWash : Mid.panel,
          borderRadius: BorderRadius.circular(12),
          // The same width lit or not, so nothing moves when it's picked.
          border: Border.all(
            width: 1.5,
            color: on
                ? Mid.blue
                : hover
                ? Mid.ink3
                : Mid.rule,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: pictureHeight,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Mid.ground,
                borderRadius: BorderRadius.circular(8),
              ),
              // The card's name says what it is; the picture is only seen.
              child: ExcludeSemantics(
                child: SvgPicture.string(_picture(kind), fit: BoxFit.contain),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              name,
              style: onest(15, weight: 700, color: on ? Mid.blue : Mid.ink),
            ),
            const SizedBox(height: 4),
            Text(means, style: onest(12.5, color: Mid.ink2, height: 1.35)),
            if (examples case final examples?) ...[
              const SizedBox(height: 4),
              Text(examples, style: onest(12, color: Mid.ink3, height: 1.35)),
            ],
          ],
        ),
      ),
    ),
  );
}

/// A card's picture, on a 160 × 72 grid: flat shapes in the ink of the page
/// and the logo's green, as the Savings pictures are, with the page's ground
/// for the gaps between them. Written here and not in a file, so one drawing
/// takes the colors of either theme.
String _picture(CategoryType kind) {
  String hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
  final ink = hex(Mid.ink), gap = hex(Mid.ground);
  final green = hex(Mid.fill), quiet = hex(Mid.ink3);
  final cut = 'stroke="$gap" stroke-width="2" stroke-linejoin="round"';
  String bar(num x, num y, num w, num h, String c, [num? r]) =>
      '<rect x="$x" y="$y" width="$w" height="$h" rx="${r ?? h / 2}" '
      'fill="$c"/>';
  String dot(num x, num y, num r, String c) =>
      '<circle cx="$x" cy="$y" r="$r" fill="$c"/>';
  String at(num x, num y, String drawing) =>
      '<g transform="translate($x $y)">$drawing</g>';
  final drawing = switch (kind) {
    // A bag of groceries and a gas pump.
    CategoryType.dayToDay || CategoryType.fund =>
      at(
            32,
            7,
            '<rect x="23" y="0" width="11" height="36" rx="5.5" fill="$ink" '
            '$cut transform="rotate(14 28 18)"/>'
            '<path d="M10 31C0 21 0 10 7 4C15 10 17 21 13 31Z" '
            'fill="$green" $cut/>'
            '<path d="M16 31C12 21 14 13 21 8C26 15 25 24 20 31Z" '
            'fill="$green" $cut/>'
            '<path d="M26.5 11.5l6 1.5M24.7 18.5l6 1.5" stroke="$gap" '
            'stroke-width="1.6" stroke-linecap="round"/>'
            '<path d="M0 25H42L39 54.5Q38.7 57 36 57H6Q3.3 57 3 54.5Z" '
            'fill="$ink" $cut/>'
            '<path d="M13 33v2a8 8 0 0 0 16 0v-2" fill="none" stroke="$gap" '
            'stroke-width="2.2" stroke-linecap="round"/>',
          ) +
          at(
            90,
            9,
            '<path d="M26 26h3a4 4 0 0 1 4 4v11a3.5 3.5 0 0 0 7 0V19l-7-7" '
            'fill="none" stroke="$ink" stroke-width="3" '
            'stroke-linecap="round" stroke-linejoin="round"/>'
            '${bar(0, 4, 27, 46, ink, 4)}${bar(5, 9, 17, 11, gap, 2)}'
            '${bar(-3, 48, 33, 6, ink)}'
            '<path transform="translate(13.5 35)" fill="$green" '
            'd="M0 -7C4 -2 5.5 0 5.5 2.5a5.5 5.5 0 0 1 -11 0'
            'C-5.5 0 -4 -2 0 -7Z"/>',
          ),
    // A house, with no chimney: the home sign people know everywhere. And a
    // calendar with one day marked.
    CategoryType.bill =>
      at(
            24,
            7,
            '<path d="M26 4L51 27H45V53Q45 55 43 55H9Q7 55 7 53V27H1Z" '
            'fill="$ink" stroke="$ink" stroke-width="3" '
            'stroke-linejoin="round"/>'
            '<path d="M20 56.5V40a2 2 0 0 1 2-2H30a2 2 0 0 1 2 2V56.5Z" '
            'fill="$green"/>${dot(28.5, 48, 1.3, gap)}',
          ) +
          at(
            90,
            7,
            [
              '<path d="M0 20V14a5 5 0 0 1 5-5H43a5 5 0 0 1 5 5V20Z" '
                  'fill="$ink"/>',
              '<path d="M0 23H48V51a5 5 0 0 1-5 5H5a5 5 0 0 1-5-5Z" '
                  'fill="$ink" fill-opacity="0.12"/>',
              for (final x in const [10, 32])
                '<rect x="$x" y="4" width="6" height="10" rx="3" '
                    'fill="$ink" $cut/>',
              for (var n = 0; n < 15; n++)
                dot(
                  8 + n % 5 * 8,
                  30.5 + n ~/ 5 * 9,
                  n == 8 ? 4.4 : 1.5,
                  n == 8 ? green : quiet,
                ),
            ].join(),
          ),
    // A laptop and a present.
    CategoryType.goal =>
      at(
            22,
            6,
            bar(0, 12, 60, 38, ink, 5) +
                bar(4.5, 16.5, 51, 29, green, 2) +
                bar(-6, 51, 72, 6, ink) +
                bar(23, 51, 14, 2.5, gap),
          ) +
          at(
            100,
            6,
            '<path d="M20 17C8 17 5 5 11 4C16 3 20 10 20 17'
            'C20 10 24 3 29 4C35 5 32 17 20 17Z" fill="none" '
            'stroke="$green" stroke-width="3.5" stroke-linejoin="round"/>'
            '${bar(3, 30, 34, 27, ink, 3)}${bar(0, 17, 40, 11, ink, 2.5)}'
            '${bar(16, 17, 8, 11, green, 0)}'
            '${bar(16, 30, 8, 27, green, 0)}',
          ),
  };
  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 72">'
      '$drawing</svg>';
}
