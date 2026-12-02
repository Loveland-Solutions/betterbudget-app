import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

// The Reports page's charts (#704; ADR 0004 "The Reports page: what was
// spent"), shared by the computer's page and the phone's: the pie, a ring
// cut into slices, each a share of what went out, a tap on one opening it;
// and Over time's columns.

/// One slice: what it stands for, how much, its color, and what a tap does
/// (null: nothing behind it to open).
class DonutSlice {
  const DonutSlice({required this.amount, required this.color, this.onTap});
  final int amount;
  final Color color;
  final VoidCallback? onTap;
}

/// The slices' colors, biggest first: six hues that are easy to tell
/// apart. The owner (2026-12-02): "You can break the rules in the chart
/// screen. We need colors." So the logo's gold and coral are here too,
/// though elsewhere gold says done and safe and coral a shortfall, and a
/// violet and a teal that are the charts' alone, each in a day and a night
/// shade.
List<Color> donutColors() => [
  Mid.blue,
  Mid.green,
  Mid.gold,
  Mid.coral,
  Mid.isLight ? const Color(0xFF6B4FBF) : const Color(0xFFB79CF5),
  // A sixth, when the one past the five is a slice of its own (`pieOf`).
  Mid.isLight ? const Color(0xFF0E7C8A) : const Color(0xFF5FC6D3),
];

/// The slice for the categories (or payees) together past the first five.
Color donutRestColor() => Mid.ink3.withValues(alpha: 0.55);

/// The slice for money with no category yet.
Color donutLooseColor() => Mid.ink3.withValues(alpha: 0.22);

class SpendingDonut extends StatelessWidget {
  const SpendingDonut({
    super.key,
    required this.slices,
    this.size = 220,
    this.ground,
  });
  final List<DonutSlice> slices;
  final double size;

  /// What it's drawn on, the line between slices; null: [Mid.panel].
  final Color? ground;

  /// The slice under [p], a point in the donut's own box; null off the
  /// ring.
  int? _sliceAt(Offset p) {
    final c = Offset(size / 2, size / 2);
    final v = p - c;
    final r = v.distance;
    if (r > size / 2 || r < size / 2 * _hole) return null;
    // Clockwise from the top, as drawn.
    var a = math.atan2(v.dy, v.dx) + math.pi / 2;
    if (a < 0) a += 2 * math.pi;
    final total = slices.fold(0, (s, x) => s + math.max(x.amount, 0));
    if (total <= 0) return null;
    var at = 0.0;
    for (final (i, s) in slices.indexed) {
      at += math.max(s.amount, 0) / total * 2 * math.pi;
      if (a <= at) return i;
    }
    return slices.length - 1;
  }

  static const _hole = 0.58;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: slices.any((s) => s.onTap != null)
        ? SystemMouseCursors.click
        : MouseCursor.defer,
    child: GestureDetector(
      onTapUp: (d) {
        final i = _sliceAt(d.localPosition);
        if (i != null) slices[i].onTap?.call();
      },
      child: CustomPaint(
        size: Size.square(size),
        painter: _DonutPainter(slices, ground ?? Mid.panel),
      ),
    ),
  );
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.slices, this.gap);
  final List<DonutSlice> slices;

  /// The page's own color, drawn between slices so each reads as its own.
  final Color gap;

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold(0, (s, x) => s + math.max(x.amount, 0));
    if (total <= 0) return;
    final stroke = size.width / 2 * (1 - SpendingDonut._hole);
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.width / 2 - stroke / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    var at = -math.pi / 2;
    final shown = slices.where((s) => s.amount > 0).length;
    for (final s in slices) {
      if (s.amount <= 0) continue;
      final sweep = s.amount / total * 2 * math.pi;
      canvas.drawArc(rect, at, sweep, false, paint..color = s.color);
      if (shown > 1) {
        // A thin line of the page between slices.
        final edge = Offset(math.cos(at), math.sin(at));
        final c = size.center(Offset.zero);
        canvas.drawLine(
          c + edge * (size.width / 2 - stroke - 1),
          c + edge * (size.width / 2 + 1),
          Paint()
            ..color = gap
            ..strokeWidth = 2,
        );
      }
      at += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.gap != gap ||
      old.slices.length != slices.length ||
      [
        for (final (i, s) in slices.indexed)
          s.amount != old.slices[i].amount || s.color != old.slices[i].color,
      ].any((x) => x);
}

/// One column of Over time: its name under it, everyday spending, and what
/// came straight out of savings on top of it, lighter.
class TimeColumn {
  const TimeColumn({
    required this.label,
    required this.everyday,
    required this.saved,
  });
  final String label;
  final int everyday, saved;
}

/// What went out each week or month as columns, each with its figure over
/// it in whole units and its name under it.
class SpendingColumns extends StatelessWidget {
  const SpendingColumns({
    super.key,
    required this.columns,
    required this.figure,
    this.height = 170,
    this.gap = 12,
    this.small = false,
  });
  final List<TimeColumn> columns;

  /// A column's figure as it's written over it.
  final String Function(int) figure;
  final double height, gap;

  /// The phone's: figures and names a size smaller.
  final bool small;

  @override
  Widget build(BuildContext context) {
    var top = 0;
    for (final c in columns) {
      final n = (c.everyday > 0 ? c.everyday : 0) + (c.saved > 0 ? c.saved : 0);
      if (n > top) top = n;
    }
    double h(int amount) => top <= 0 || amount <= 0 ? 0 : amount / top * height;
    final label = small ? 11.0 : 11.5;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height + 22,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, c) in columns.indexed) ...[
                if (i > 0) SizedBox(width: gap),
                Expanded(
                  child: Column(
                    key: ValueKey('time-column-$i'),
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (c.everyday + c.saved != 0)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            figure(c.everyday + c.saved),
                            style: onest(label, color: Mid.ink2, tabular: true),
                          ),
                        ),
                      const SizedBox(height: 4),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 72),
                        child: Column(
                          children: [
                            if (c.saved > 0)
                              Container(
                                height: h(c.saved),
                                decoration: BoxDecoration(
                                  color: Mid.blue.withValues(alpha: 0.4),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                ),
                              ),
                            Container(
                              height: h(c.everyday),
                              decoration: BoxDecoration(
                                color: Mid.blue,
                                borderRadius: c.saved > 0
                                    ? null
                                    : const BorderRadius.vertical(
                                        top: Radius.circular(4),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        Container(height: 1, color: Mid.rule),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final (i, c) in columns.indexed) ...[
              if (i > 0) SizedBox(width: gap),
              Expanded(
                child: Text(
                  c.label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: onest(small ? 11.5 : 12, color: Mid.ink3),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
