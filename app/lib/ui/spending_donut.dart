import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

// The Reports page's pie (#704; ADR 0004 "The Reports page: what was
// spent"), shared by the computer's page and the phone's: a ring cut into
// slices, each a share of what went out, and a tap on one opens it.

/// One slice: what it stands for, how much, its color, and what a tap does
/// (null: nothing behind it to open).
class DonutSlice {
  const DonutSlice({
    required this.amount,
    required this.color,
    this.onTap,
  });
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
