import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../domain/ledger.dart';
import '../domain/money.dart';
import 'schemes.dart';

/// One set of colors for the whole app. The app's own are the logo's: its
/// navy for the sidebar, its green for the filled buttons, its coins' gold
/// for the sidebar's marks (owner, 2026-10-08; ADR 0004 "The logo's
/// colors"); [Palette.of] makes a pair from any [Scheme].
class Palette {
  const Palette({
    required this.brightness,
    required this.ground,
    required this.panel,
    required this.card,
    required this.raised,
    required this.rule,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.blue,
    required this.gold,
    required this.green,
    required this.coral,
    required this.onAccent,
    required this.fill,
    required this.onFill,
    required this.wash,
    required this.side,
    required this.sideInk,
    required this.sideInk2,
    required this.sideInk3,
    required this.sideBlue,
    required this.sun,
  });

  final Brightness brightness;
  final Color ground, panel, card, raised, rule, ink, ink2, ink3;
  final Color blue, gold, green, coral;

  /// Text and icons on a filled blue, gold or coral button, and on a chosen
  /// day.
  final Color onAccent;

  /// The filled buttons that do the page's main thing (Add, Save, Continue),
  /// and their text. The logo's green with navy letters in the app's own
  /// colors (owner, 2026-10-08); [blue] and [onAccent] in every other scheme,
  /// where a green can't be told from money in.
  final Color fill, onFill;

  /// The base of the faint chip, hover and row tints: light on dark, dark on
  /// light.
  final Color wash;

  /// The sidebar is dark in both modes, so it has its own light text.
  final Color side, sideInk, sideInk2, sideInk3, sideBlue;

  /// The sidebar's marks (open section, chosen account's edge).
  final Color sun;

  /// Night: a blue-black page beside the navy sidebar, the navy lit to a sky
  /// blue for what you click, the logo's green on the filled buttons.
  static const dark = Palette(
    brightness: Brightness.dark,
    ground: Color(0xFF0D1522),
    panel: Color(0xFF141D2D),
    card: Color(0xFF1A2436),
    raised: Color(0xFF222E44),
    rule: Color(0x1AECEFF4),
    ink: Color(0xFFECEFF4),
    ink2: Color(0xFFAAB3C2),
    ink3: Color(0xFF96A0B3),
    blue: Color(0xFF6FA8F0),
    gold: Color(0xFFF2BD4B),
    // A mint and a soft red that stay apart for someone red-green
    // colorblind (the pair before, 5CCB8E and F08A8A, came out as one color).
    // As light as the pale mint it replaced (7EDDBB), with more color in it,
    // so a small mark of it isn't taken for gray (#759).
    green: Color(0xFF45E6A0),
    coral: Color(0xFFEE807B),
    onAccent: Color(0xFF0D1522),
    // Deeper than money in's mint, so Add can't be read as income.
    fill: Color(0xFF4DB594),
    onFill: _tile,
    wash: Color(0xFFECEFF4),
    // A little lighter than by day, so its edge shows against the page.
    side: Color(0xFF15335F),
    sideInk: _sideInk,
    sideInk2: _sideInk2,
    sideInk3: _sideInk3,
    sideBlue: _sideBlue,
    sun: _coin,
  );

  /// Day: white cards on a cool pale page, the logo's navy for the sidebar
  /// and the same hue, lifted, for what you click. Money in is a deeper
  /// green than the logo's, which is too faint for figures on white.
  static const light = Palette(
    brightness: Brightness.light,
    ground: Color(0xFFEEF2F7),
    panel: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    raised: Color(0xFFE4E9F1),
    rule: Color(0x1F14213A),
    ink: Color(0xFF14213A),
    ink2: Color(0xFF434F68),
    ink3: Color(0xFF5C6780),
    blue: Color(0xFF1B5BA8),
    gold: Color(0xFF866100),
    green: Color(0xFF007F56),
    // Warm, so a shortfall doesn't read as a stop sign, and deep enough to
    // stay apart from money in and from gold.
    coral: Color(0xFF9E3320),
    onAccent: Color(0xFFFFFFFF),
    fill: Color(0xFF4DB594),
    onFill: _tile,
    wash: Color(0xFF14213A),
    side: _navy,
    sideInk: _sideInk,
    sideInk2: _sideInk2,
    sideInk3: _sideInk3,
    sideBlue: _sideBlue,
    sun: _coin,
  );

  /// The logo's navy, and the darker navy of its night tile.
  static const _navy = Color(0xFF13305A);
  static const _tile = Color(0xFF0F2045);
  static const _coin = Color(0xFFFEBD35);
  static const _sideInk = Color(0xFFF2F5FA);
  static const _sideInk2 = Color(0xFFC9D3E4);
  static const _sideInk3 = Color(0xFFA9B6CC);

  /// What a scheme falls back to when it has no color of its own for what
  /// you click or for the sidebar's marks.
  static const _sideBlue = Color(0xFF6FA8F0);
  static const _sun = Color(0xFFF5C518);

  static final _made = <(String, Brightness), Palette>{};

  /// [scheme]'s colors in light or dark. The same object each time, so a
  /// switch that changes nothing redraws nothing.
  static Palette of(Scheme scheme, Brightness brightness) {
    if (scheme.id == betterBudgetScheme.id) {
      return brightness == Brightness.light ? light : dark;
    }
    return _made.putIfAbsent((
      scheme.id,
      brightness,
    ), () => _from(scheme.colors, brightness));
  }

  /// How four colors become the app's. The darkest is the sidebar (made dark
  /// enough for its light text), the most colorful is what you click, and
  /// the page takes the darkest's hue in dark mode and the lightest's in
  /// light mode. Surfaces and text sit at the same brightness as the app's
  /// own palettes, and every color is moved until it reads, so money's
  /// green, gold and coral mean the same in every scheme.
  static Palette _from(List<Color> colors, Brightness brightness) {
    final byLight = [...colors]..sort((a, b) => _lum(a).compareTo(_lum(b)));
    final darkest = byLight.first, lightest = byLight.last;
    final byChroma = [...colors]
      ..sort((a, b) => _chroma(b).compareTo(_chroma(a)));
    // What you click never takes a money color's hue (red, gold, green), so a
    // scheme can't make a button look like a shortfall or money in; nor a
    // gray, which would read as text. With none left, a sky blue.
    final raw = byChroma.firstWhere(
      (c) => _chroma(c) >= 0.12 && !_moneyHue(c, gold: true),
      orElse: () => _sideBlue,
    );
    final picked = HSLColor.fromColor(raw);
    // Never as gray as the text: a muted blue is given some color.
    final accent = picked
        .withSaturation(math.max(picked.saturation, 0.4))
        .toColor();
    // The sidebar's marks may be gold (the app's own is the coins' gold),
    // never red or green.
    final mark = byChroma.firstWhere(
      (c) => c != raw && _chroma(c) >= 0.12 && !_moneyHue(c, gold: false),
      orElse: () => _sun,
    );

    final base = HSLColor.fromColor(darkest);
    Color tone(HSLColor c, double maxSat, double lum) =>
        _atLum(c.withSaturation(math.min(c.saturation, maxSat)), lum);
    final side = tone(base, 0.7, _lum(darkest).clamp(0.012, 0.04).toDouble());
    final sideHsl = HSLColor.fromColor(side);
    final sideInk3 = _until(tone(sideHsl, 0.18, 0.37), side, 4.5);

    final light = brightness == Brightness.light;
    final page = light ? HSLColor.fromColor(lightest) : base;
    final inkHue = base;
    Color surface(double lum) => tone(page, light ? 0.55 : 0.45, lum);
    final ground = surface(light ? 0.86 : 0.0075);
    final panel = light ? const Color(0xFFFFFFFF) : surface(0.011);
    final card = light ? const Color(0xFFFFFFFF) : surface(0.0165);
    final raised = surface(light ? 0.78 : 0.026);
    final inkBase = tone(inkHue, light ? 0.3 : 0.18, light ? 0.016 : 0.85);
    // Text is checked against the page, the darkest of the surfaces it sits
    // on in light mode and the lightest (raised) in dark mode.
    final behind = light ? ground : raised;
    final ink2 = _until(tone(inkHue, 0.2, light ? 0.09 : 0.44), behind, 6);
    final ink3 = _until(tone(inkHue, 0.2, light ? 0.16 : 0.30), behind, 4.5);
    final blue = _until(accent, light ? ground : card, 4.5);
    final onAccent = _contrast(light ? Colors.white : ground, blue) >= 4.5
        ? (light ? Colors.white : ground)
        : (_contrast(inkBase, blue) > _contrast(Colors.white, blue)
              ? inkBase
              : Colors.white);
    final fixed = light ? Palette.light : Palette.dark;
    return Palette(
      brightness: brightness,
      ground: ground,
      panel: panel,
      card: card,
      raised: raised,
      rule: inkBase.withValues(alpha: light ? 0.12 : 0.1),
      ink: inkBase,
      ink2: ink2,
      ink3: ink3,
      blue: blue,
      gold: fixed.gold,
      green: fixed.green,
      coral: fixed.coral,
      onAccent: onAccent,
      fill: blue,
      onFill: onAccent,
      wash: inkBase,
      side: side,
      sideInk: tone(sideHsl, 0.18, 0.85),
      sideInk2: _until(tone(sideHsl, 0.18, 0.6), side, 7),
      sideInk3: sideInk3,
      sideBlue: _until(accent, side, 4.5),
      sun: _until(mark, side, 3),
    );
  }
}

/// Relative luminance (WCAG).
double _lum(Color c) => c.computeLuminance();

double _contrast(Color a, Color b) {
  final x = _lum(a), y = _lum(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

/// Near coral's red or orange, money-in green, or (with [gold]) the gold of
/// reconciled.
bool _moneyHue(Color c, {required bool gold}) {
  final h = HSLColor.fromColor(c).hue;
  return h < 30 || h >= 335 || (h >= 85 && h < 165) || (gold && h < 65);
}

double _chroma(Color c) {
  final r = c.r, g = c.g, b = c.b;
  return math.max(r, math.max(g, b)) - math.min(r, math.min(g, b));
}

/// [c]'s hue and saturation at the lightness that gives luminance [lum].
Color _atLum(HSLColor c, double lum) {
  var lo = 0.0, hi = 1.0;
  for (var i = 0; i < 24; i++) {
    final mid = (lo + hi) / 2;
    if (_lum(c.withLightness(mid).toColor()) < lum) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return c.withLightness((lo + hi) / 2).toColor();
}

/// [c], lighter or darker (away from [against]) until the two differ by
/// [ratio]. Hue and saturation stay.
Color _until(Color c, Color against, double ratio) {
  if (_contrast(c, against) >= ratio) return c;
  final hsl = HSLColor.fromColor(c);
  final up = _lum(against) < 0.18;
  var l = hsl.lightness;
  while (_contrast(hsl.withLightness(l).toColor(), against) < ratio) {
    l += up ? 0.005 : -0.005;
    if (l <= 0 || l >= 1) return up ? Colors.white : Colors.black;
  }
  return hsl.withLightness(l).toColor();
}

/// The colors in use, read everywhere as `Mid.ink` and so on. [AppearanceScope]
/// switches them and rebuilds the app.
abstract final class Mid {
  static Palette palette = Palette.dark;
  static Palette get _p => palette;
  static bool get isLight => _p.brightness == Brightness.light;

  static Color get ground => _p.ground;
  static Color get panel => _p.panel;

  /// The balance header, a step above the register (white in light mode).
  static Color get card => _p.card;
  static Color get raised => _p.raised;
  static Color get rule => _p.rule;
  static Color get ink => _p.ink;
  static Color get ink2 => _p.ink2;
  static Color get ink3 => _p.ink3;
  static Color get blue => _p.blue;

  /// An accent, for what is done and safe: the reconciled diamond and the
  /// button that hands it out (owner, 2026-10-09: "Gold is an accent color.
  /// Don't overuse it"). Not for "not yet" or a heads-up: see [note].
  static Color get gold => _p.gold;

  /// A heads-up worth reading with nothing wrong: quiet ink, never gold.
  static Color get note => _p.ink2;
  static Color get green => _p.green;
  static Color get coral => _p.coral;
  static Color get onAccent => _p.onAccent;
  static Color get fill => _p.fill;
  static Color get onFill => _p.onFill;

  /// The popup that reports a saved change: the coins' gold with navy text in
  /// both modes (ADR 0004 rule 9; light mode's deeper [gold] under white
  /// text read as a brown warning).
  static const toast = Palette._coin;
  static const onToast = Palette._tile;

  /// A register row the person just added or saved, at its brightest: the
  /// toast's coin gold, since gold's job is what was saved (#546). It fades
  /// to nothing within about a second.
  static Color get savedGlow =>
      Palette._coin.withValues(alpha: isLight ? 0.42 : 0.40);

  static Color get blueWash => blue.withValues(alpha: isLight ? 0.10 : 0.12);
  static Color get blueEdge => blue.withValues(alpha: 0.35);
  static Color get chip => _p.wash.withValues(alpha: isLight ? 0.06 : 0.08);
  static Color get hover => _p.wash.withValues(alpha: isLight ? 0.04 : 0.05);

  /// Every other register row: a faint lift of the blue, so the eye
  /// can follow a transaction across the wide row.
  static Color get stripe => blue.withValues(alpha: isLight ? 0.04 : 0.05);

  /// A register row under the pointer: clearly lighter than [stripe], so
  /// hovering never looks like the row next door. Below the selected row's
  /// [blueWash] and outline.
  static Color get rowHover => _p.wash.withValues(alpha: isLight ? 0.06 : 0.08);

  // The sidebar is dark in both modes, so it has its own light text.
  static Color get side => _p.side;
  static Color get sideInk => _p.sideInk;
  static Color get sideInk2 => _p.sideInk2;
  static Color get sideInk3 => _p.sideInk3;
  static Color get sideBlue => _p.sideBlue;
  static const sideCoral = Color(0xFFF7A19B);
  static const sideRule = Color(0x17FFFFFF);
  static const sideHover = Color(0x0DFFFFFF);
  static const sideSel = Color(0x1AFFFFFF);

  /// The sidebar's marks (open section, chosen account's edge): the coins'
  /// gold in the app's own colors.
  static Color get sun => _p.sun;
}

const _weights = {
  400: FontWeight.w400,
  500: FontWeight.w500,
  600: FontWeight.w600,
};

/// Onest is bundled as a variable font; weight has to go through the axis.
TextStyle onest(
  double size, {
  int weight = 400,
  Color? color,
  bool tabular = false,
  double? letterSpacing,
  double? height,
}) => TextStyle(
  fontFamily: 'Onest',
  fontFamilyFallback: const ['Manrope', 'BetterBudget Symbols'],
  fontSize: size,
  fontWeight: _weights[weight],
  fontVariations: [FontVariation('wght', weight.toDouble())],
  fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
  color: color ?? Mid.ink,
  letterSpacing: letterSpacing,
  height: height,
);

ThemeData appTheme() => ThemeData(
  brightness: Mid.palette.brightness,
  scaffoldBackgroundColor: Mid.ground,
  fontFamily: 'Onest',
  // Not generated from a seed: any Material default stays in the palette.
  colorScheme:
      (Mid.isLight ? const ColorScheme.light() : const ColorScheme.dark())
          .copyWith(
            primary: Mid.blue,
            onPrimary: Mid.onAccent,
            surface: Mid.panel,
            onSurface: Mid.ink,
            error: Mid.coral,
          ),
  tooltipTheme: TooltipThemeData(
    decoration: BoxDecoration(
      color: Mid.raised,
      borderRadius: BorderRadius.circular(6),
    ),
    textStyle: onest(12, color: Mid.ink),
    waitDuration: const Duration(milliseconds: 400),
  ),
  textSelectionTheme: TextSelectionThemeData(
    cursorColor: Mid.blue,
    selectionColor: Mid.blue.withValues(alpha: 0.35),
  ),
  splashFactory: NoSplash.splashFactory,
  highlightColor: Colors.transparent,
);

/// `09.16`, for places where the year is obvious (header notes, chart).
String shortDate(DateTime d) =>
    '${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';

/// `2026.09.16` — the YYYY.MM.DD convention used on every transaction.
String fullDate(DateTime d) => '${d.year}.${shortDate(d)}';

/// How used up a budget category is, in three colors and no shade between
/// them (owner, 2026-11-14, #465: "there should really only be three
/// colors: Red, Amber, Green. Green is newly assigned, Red is over, yellow
/// is in progress"; ADR 0004 "Budget: no pane round the sum, bars all one
/// length, three colors"): green with nothing spent from it, gold once
/// some is, coral when more is spent than it had. [left] is how much of
/// what it had is still there, 0 to 1. It replaces the slide from green to
/// coral (2026-10-26).
Color usedColor({required double left, required bool over}) => over
    ? Mid.coral
    : left >= 1
    ? Mid.green
    : Mid.gold;

/// The bar after a category's name on the computer's Budget (owner's pick
/// 1 of three, 2026-11-16, #465; ADR 0004 "Budget: no pane round the sum,
/// bars all one length, three colors"). Every bar is the same length, and
/// each shows its own money: the colored part is how much of what the
/// category had is [left], 0 to 1. Whole and green with nothing spent,
/// gold and shorter as it's spent, the bare track at zero, whole and coral
/// when [over] ([usedColor]). It took the place of a bar as long as the
/// money, with hatched coral past it (#460: "Why are the red overspent
/// bars short or long? They should all be the same length, right?").
///
/// A capsule: an outlined tube in its own color, so an emptied bar still
/// says which of the three it is, and the colored part filled inside it
/// with a round end, gliding when the money changes (owner's pick D of
/// four, 2026-11-17, #491, of the slim pill before: "They're just too
/// flat"; of flat 14-point slabs before that: "The bars look terrible").
/// It does nothing when clicked ("the bars are just there"). [words] is
/// its tooltip.
class UsedBar extends StatelessWidget {
  const UsedBar({
    super.key,
    required this.left,
    required this.over,
    this.words,
  });
  final double left;
  final bool over;
  final String? words;

  /// How tall the capsule is, and the room it is drawn in.
  static const double thick = 14;
  static const double height = 16;

  @override
  Widget build(BuildContext context) {
    final color = usedColor(left: left, over: over);
    final bar = SizedBox(
      height: height,
      width: double.infinity,
      // Only the length glides; the color changes at once, so no shade
      // between the three is ever drawn.
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: over ? 1 : left.clamp(0.0, 1.0)),
        duration: MediaQuery.maybeDisableAnimationsOf(context) ?? false
            ? Duration.zero
            : const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        builder: (context, share, _) => CustomPaint(
          painter: _UsedBarPainter(
            share: share,
            fill: color,
            glow: !Mid.isLight,
          ),
        ),
      ),
    );
    return switch (words) {
      null => bar,
      final words => Tooltip(
        message: words,
        waitDuration: const Duration(milliseconds: 500),
        child: bar,
      ),
    };
  }
}

class _UsedBarPainter extends CustomPainter {
  const _UsedBarPainter({
    required this.share,
    required this.fill,
    required this.glow,
  });

  /// How much of the bar is colored, 0 to 1.
  final double share;
  final Color fill;

  /// On a dark page the colored part lights the tube a little.
  final bool glow;

  /// The tube's outline, and how far inside it the colored part sits.
  static const double edge = 1.5;
  static const double inset = 3;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0) return;
    const thick = UsedBar.thick;
    final top = (size.height - thick) / 2;
    final tube = RRect.fromRectAndRadius(
      Rect.fromLTWH(edge / 2, top + edge / 2, size.width - edge, thick - edge),
      const Radius.circular(thick / 2),
    );
    canvas.drawRRect(
      tube,
      Paint()..color = fill.withValues(alpha: glow ? 0.08 : 0.07),
    );
    canvas.drawRRect(
      tube,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = edge
        ..color = fill.withValues(alpha: glow ? 0.55 : 0.6),
    );
    final part = share.clamp(0.0, 1.0);
    if (part <= 0) return;
    const inner = thick - inset * 2;
    final room = size.width - inset * 2;
    // Never shorter than a dot, so a little money can still be seen.
    final width = room * part < inner ? inner : room * part;
    final shape = RRect.fromRectAndRadius(
      Rect.fromLTWH(inset, top + inset, width, inner),
      const Radius.circular(inner / 2),
    );
    if (glow) {
      canvas.drawRRect(
        shape,
        Paint()
          ..color = fill.withValues(alpha: 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      );
    }
    // A touch lighter along the top, so the fill reads as round.
    final lit = HSLColor.fromColor(fill);
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lit.withLightness((lit.lightness + 0.08).clamp(0.0, 1.0)).toColor(),
            fill,
          ],
        ).createShader(shape.outerRect),
    );
  }

  @override
  bool shouldRepaint(_UsedBarPainter old) =>
      old.share != share || old.fill != fill || old.glow != glow;
}

/// How much of what a category had this period is left, on the phone's
/// Budget (#241; the computer draws [usedColor] as a bar after the name,
/// #460): a ring whose colored part is what's [left], 0 to 1, clockwise
/// from the top. Whole and green with nothing spent, gold and shorter as
/// it's spent, bare at zero, whole and coral when [over] (owner,
/// 2026-11-16, of the computer's three colors: "the phone app should be
/// the same"). It emptied the other way before, filling as it was used.
/// [words] is its tooltip, when there are any.
class UsedRing extends StatelessWidget {
  const UsedRing({
    super.key,
    required this.left,
    required this.over,
    this.size = 14,
    this.words,
  });
  final double left;
  final bool over;
  final double size;
  final String? words;

  @override
  Widget build(BuildContext context) {
    final ring = CustomPaint(
      size: Size.square(size),
      painter: _UsedRingPainter(
        over ? 1 : left,
        usedColor(left: left, over: over),
        usedColor(left: left, over: over).withValues(alpha: 0.08),
      ),
    );
    return switch (words) {
      null => ring,
      final words => Tooltip(
        message: words,
        waitDuration: const Duration(milliseconds: 500),
        child: ring,
      ),
    };
  }
}

class _UsedRingPainter extends CustomPainter {
  const _UsedRingPainter(this.share, this.color, this.track);

  /// How much of the ring is colored, 0 to 1.
  final double share;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn as the computer's capsule is: an outline in its own color
    // round a faint tint, the colored part filled inside it, here a slice
    // clockwise from the top (#491).
    const edge = 1.5;
    final center = size.center(Offset.zero);
    final outer = size.shortestSide / 2 - edge / 2;
    canvas.drawCircle(center, outer, Paint()..color = track);
    canvas.drawCircle(
      center,
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = edge
        ..color = color.withValues(alpha: 0.6),
    );
    final filled = share.clamp(0.0, 1.0);
    if (filled <= 0) return;
    final inner = size.shortestSide / 2 - edge - 1.5;
    if (filled >= 1) {
      canvas.drawCircle(center, inner, Paint()..color = color);
      return;
    }
    // Never thinner than a sliver, so a little money can still be seen.
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: inner),
      -math.pi / 2,
      2 * math.pi * (filled < 0.08 ? 0.08 : filled),
      true,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_UsedRingPainter old) =>
      old.share != share || old.color != color || old.track != track;
}

/// The currency the amounts below it are in: an account's page, one row of
/// All accounts, a dialog about one account. Tugrik when nothing says.
class CurrencyScope extends InheritedWidget {
  const CurrencyScope({
    super.key,
    required this.currency,
    required super.child,
  });
  final Currency currency;

  static Currency of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CurrencyScope>()?.currency ??
      Currency.mnt;

  @override
  bool updateShouldNotify(CurrencyScope old) => old.currency != currency;
}

/// [minor] in the currency of where it's shown: `₮4,182,450.00`.
String moneyIn(BuildContext context, int minor, {bool showCents = true}) =>
    formatMoney(
      minor,
      showCents: showCents,
      currency: CurrencyScope.of(context),
    );

/// Whole units in the currency of where it's shown: `−₮4,182,450`.
String roundedIn(BuildContext context, int minor) =>
    formatRounded(minor, currency: CurrencyScope.of(context));

/// One line too wide for its space, drawn smaller until it fits, so an
/// amount or a date never runs past its box (owner, 2026-10-14: the
/// yellow-and-black overflow stripe is never to be seen). Where it fits it
/// is laid out exactly as it would be without this, baseline and all. It
/// shrinks only within a bounded width: in a Row, inside Flexible or
/// Expanded. Names don't shrink; they end in "…".
class Shrink extends SingleChildRenderObjectWidget {
  const Shrink(Widget child, {super.key, this.end = false})
    : super(child: child);

  /// Drawn against the box's end when the box is wider than it.
  final bool end;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderShrink(end);

  @override
  void updateRenderObject(BuildContext context, RenderShrink renderObject) =>
      renderObject.end = end;
}

/// [Shrink]'s render object.
class RenderShrink extends RenderProxyBox {
  RenderShrink(this._end);

  bool _end;
  set end(bool value) {
    if (value == _end) return;
    _end = value;
    markNeedsLayout();
  }

  double _scale = 1;
  Offset _shift = Offset.zero;

  /// How much smaller than its natural size it is drawn: 1 when it fits.
  double get scale => _scale;

  /// Its natural width, and as tall as it may be.
  static BoxConstraints _free(BoxConstraints c) =>
      BoxConstraints(maxHeight: c.maxHeight);

  /// Its size, scale and offset for a child of [natural] size whose
  /// alphabetic baseline is [baseline] (null: it has none).
  ({Size size, double scale, Offset shift}) _place(
    Size natural,
    double? baseline,
    BoxConstraints c,
  ) {
    final scale = natural.width > c.maxWidth && natural.width > 0
        ? c.maxWidth / natural.width
        : 1.0;
    final size = c.constrain(Size(natural.width * scale, natural.height));
    final b = baseline ?? natural.height;
    return (
      size: size,
      scale: scale,
      shift: Offset(
        _end ? size.width - natural.width * scale : 0,
        // A smaller line sits on the baseline the full one would.
        b * (1 - scale),
      ),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final c = child;
    if (c == null) return constraints.smallest;
    return _place(c.getDryLayout(_free(constraints)), null, constraints).size;
  }

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final c = child;
    if (c == null) return null;
    final free = _free(constraints);
    final b = c.getDryBaseline(free, baseline);
    if (b == null) return null;
    final p = _place(
      c.getDryLayout(free),
      c.getDryBaseline(free, TextBaseline.alphabetic),
      constraints,
    );
    return p.shift.dy + b * p.scale;
  }

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.smallest;
      return;
    }
    c.layout(_free(constraints), parentUsesSize: true);
    final p = _place(
      c.size,
      c.getDistanceToBaseline(TextBaseline.alphabetic, onlyReal: true),
      constraints,
    );
    size = p.size;
    _scale = p.scale;
    _shift = p.shift;
  }

  Matrix4 get _transform =>
      Matrix4.translationValues(_shift.dx, _shift.dy, 0)
        ..scaleByDouble(_scale, _scale, 1, 1);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final b = child?.getDistanceToActualBaseline(baseline);
    return b == null ? null : _shift.dy + b * _scale;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final c = child;
    if (c == null) return;
    if (_scale == 1 && _shift == Offset.zero) {
      layer = null;
      context.paintChild(c, offset);
    } else {
      layer = context.pushTransform(
        needsCompositing,
        offset,
        _transform,
        (context, offset) => context.paintChild(c, offset),
        oldLayer: layer is TransformLayer ? layer as TransformLayer : null,
      );
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_transform);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final c = child;
    if (c == null) return false;
    return result.addWithPaintTransform(
      transform: _transform,
      position: position,
      hitTest: (result, position) => c.hitTest(result, position: position),
    );
  }
}

/// Amount with the cents quieter than the whole part.
class Money extends StatelessWidget {
  const Money(
    this.minor, {
    super.key,
    this.size = 14.5,
    this.weight = 400,
    this.color,
    this.centsColor,
    this.centsScale = 1,
    this.sign = MoneySign.negativeOnly,
    this.letterSpacing,
    this.currency,
  });

  /// Null: the [CurrencyScope]'s.
  final Currency? currency;

  final int minor;
  final double size;
  final int weight;
  final Color? color;
  final Color? centsColor;
  final double centsScale;
  final MoneySign sign;
  final double? letterSpacing;

  @override
  Widget build(BuildContext context) {
    final currency = this.currency ?? CurrencyScope.of(context);
    final prefix = switch (sign) {
      MoneySign.none => '',
      MoneySign.negativeOnly => minor < 0 ? '−' : '',
      MoneySign.plusForPositive => minor > 0 ? '+' : (minor < 0 ? '−' : ''),
    };
    // Too wide for its box, it's drawn smaller rather than cut.
    return Shrink(
      Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$prefix${currency.prefix}${formatWhole(minor, currency)}',
              style: onest(
                size,
                weight: weight,
                color: color,
                tabular: true,
                letterSpacing: letterSpacing,
              ),
            ),
            TextSpan(
              text: shownCents(minor, currency),
              style: onest(
                size * centsScale,
                weight: 400,
                color: centsColor ?? Mid.ink3,
                tabular: true,
              ),
            ),
          ],
        ),
        maxLines: 1,
        softWrap: false,
      ),
    );
  }
}

enum MoneySign { none, negativeOnly, plusForPositive }

/// Cleared state: clock = uncleared (waiting to clear) · ✓ cleared ·
/// a lock = reconciled (gold, from the mark): its date and amount are locked
/// and it can't be deleted, which a diamond never said (owner, 2026-12-15). Not an empty circle, which reads as a
/// checkbox, and not a dash, which reads as a minus in the header's sum.
class StatusGlyph extends StatelessWidget {
  const StatusGlyph(this.status, {super.key, this.color});

  final Cleared status;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 12,
    height: 12,
    child: switch (status) {
      Cleared.uncleared => CustomPaint(
        painter: _ClockPainter(color ?? Mid.ink3),
      ),
      Cleared.cleared => CustomPaint(painter: _CheckPainter(color ?? Mid.ink2)),
      Cleared.reconciled => CustomPaint(
        painter: _LockPainter(color ?? Mid.gold),
      ),
    },
  );
}

/// A row a bank's file has (#557, the owner's pick of sketch B): a small
/// bank in blue, the color of Import transactions…, before the cleared mark.
class BankGlyph extends StatelessWidget {
  const BankGlyph({super.key, this.size = 14});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(painter: _BankPainter(Mid.blue)),
  );
}

class _BankPainter extends CustomPainter {
  _BankPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 14;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3 * k
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..moveTo(1.5 * k, 5.2 * k)
        ..lineTo(7 * k, 1.8 * k)
        ..lineTo(12.5 * k, 5.2 * k)
        ..close(),
      paint,
    );
    for (final x in [3.5, 7.0, 10.5]) {
      canvas.drawLine(Offset(x * k, 6.8 * k), Offset(x * k, 10.4 * k), paint);
    }
    canvas.drawLine(
      Offset(1.8 * k, 12.2 * k),
      Offset(12.2 * k, 12.2 * k),
      paint,
    );
  }

  @override
  bool shouldRepaint(_BankPainter old) => old.color != color;
}

/// A padlock in a 12 px square: a filled body under a stroked shackle, the
/// clock's and the check's line weight.
class _LockPainter extends CustomPainter {
  _LockPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 12;
    canvas.drawPath(
      Path()
        ..moveTo(3.6 * k, 5.6 * k)
        ..lineTo(3.6 * k, 3.9 * k)
        ..arcToPoint(Offset(8.4 * k, 3.9 * k), radius: Radius.circular(2.4 * k))
        ..lineTo(8.4 * k, 5.6 * k),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4 * k
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(1.8 * k, 5.4 * k, 10.2 * k, 11.4 * k),
        Radius.circular(1.6 * k),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_LockPainter old) => old.color != color;
}

class _ClockPainter extends CustomPainter {
  _ClockPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    final c = size.center(Offset.zero);
    canvas.drawCircle(c, 5, paint);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy - 2.8)
        ..lineTo(c.dx, c.dy)
        ..lineTo(c.dx + 2.2, c.dy + 1.3),
      paint..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ClockPainter old) => old.color != color;
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(2.2, 6.4)
      ..lineTo(4.9, 9.1)
      ..lineTo(9.8, 3.2);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.color != color;
}

/// A register row, with [Mid.savedGlow] behind it while it is the one the
/// person just added or saved, as bright as [glow] says (#546), inside
/// [padding] and rounded as the row is. Behind, so the row's own stripe,
/// hover and words stay on top. Every row is wrapped, lit or not, so the
/// row isn't rebuilt when the gold comes and goes; [mark] goes on the gold's
/// own layer, so the screen can find the lit row and scroll it into view.
class SavedGlow extends StatelessWidget {
  const SavedGlow({
    super.key,
    this.glow,
    this.mark,
    this.padding = EdgeInsets.zero,
    this.radius = 10,
    this.base,
    required this.child,
  });

  /// Null: not lit.
  final Animation<double>? glow;
  final Key? mark;
  final EdgeInsets padding;
  final double radius;

  /// The row's own background, when it is opaque (a phone's card): drawn
  /// here, under the gold, and the row itself is drawn clear.
  final Color? base;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final glow = this.glow;
    Decoration paint(double g) => BoxDecoration(
      color: Color.alphaBlend(
        Mid.savedGlow.withValues(alpha: Mid.savedGlow.a * g.clamp(0, 1)),
        base ?? Colors.transparent,
      ),
      borderRadius: BorderRadius.circular(radius),
    );
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: Padding(
              padding: padding,
              child: glow == null
                  ? DecoratedBox(key: mark, decoration: paint(0))
                  : AnimatedBuilder(
                      key: mark,
                      animation: glow,
                      builder: (context, _) =>
                          DecoratedBox(decoration: paint(glow.value)),
                    ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
