/// Records what is on the screen as layers for FigCraft (#831): the owner
/// redraws the app's screens there, starting from exact copies. Runs only
/// with `FIGCRAFT_OUT` set to a folder (see `tool/figcraft/README.md`);
/// a plain test run never comes here.
///
/// Each picture gets a `.json` of its layers and a `.png` of the whole
/// window, to check the drawing against. Only made-up ledgers are drawn:
/// the tests have no others.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:betterbudget/ui/headed_section.dart';
import 'package:betterbudget/ui/schemes.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart' show WidgetTester;

typedef _Layer = Map<String, Object?>;

/// The folder drawings go in, or null when none are asked for.
final String? drawingsFolder = Platform.environment['FIGCRAFT_OUT'];

/// Whether the computer's screens are being drawn as a Mac draws them
/// (`FIGCRAFT_AS=mac`): see `_MacDrawings` in `flutter_test_config.dart`.
final bool drawnAsMac =
    drawingsFolder != null && Platform.environment['FIGCRAFT_AS'] == 'mac';

/// The key a test holds for undo and redo: a Mac takes ⌘ where others take Ctrl.
final LogicalKeyboardKey commandKey = drawnAsMac
    ? LogicalKeyboardKey.metaLeft
    : LogicalKeyboardKey.controlLeft;

/// Every widget class the app itself declares: a layer is named after one,
/// so a change in a drawing leads back to the code.
final Set<String> _appWidgets = {
  for (final f in Directory('lib/ui').listSync(recursive: true))
    if (f is File && f.path.endsWith('.dart'))
      for (final m in RegExp(
        r'^class (\w+)(?:<[^>]*>)? extends \w*Widget',
        multiLine: true,
      ).allMatches(f.readAsStringSync()))
        m[1]!,
};

String _hex(Color c) {
  final v = c.toARGB32();
  String two(int x) => (x & 0xFF).toRadixString(16).padLeft(2, '0');
  return '#${two(v >> 16)}${two(v >> 8)}${two(v)}${two(v >> 24)}';
}

Map<String, String> _colors(Palette p) => {
  for (final (name, c) in [
    ('ground', p.ground),
    ('panel', p.panel),
    ('card', p.card),
    ('raised', p.raised),
    ('rule', p.rule),
    ('ink', p.ink),
    ('ink2', p.ink2),
    ('ink3', p.ink3),
    ('blue', p.blue),
    ('gold', p.gold),
    ('green', p.green),
    ('coral', p.coral),
    ('onAccent', p.onAccent),
    ('fill', p.fill),
    ('onFill', p.onFill),
    ('wash', p.wash),
    ('side', p.side),
    ('sideInk', p.sideInk),
    ('sideInk2', p.sideInk2),
    ('sideInk3', p.sideInk3),
    ('sideBlue', p.sideBlue),
    ('sun', p.sun),
  ])
    name: _hex(c),
};

/// Draws the window that is open now into [name].
Future<void> recordDrawing(String name) async {
  final out = Directory(drawingsFolder!)..createSync(recursive: true);
  final view = RendererBinding.instance.renderViews.first;
  final root = view.child!;
  final r = _Recorder(root);
  final layers = <_Layer>[];
  r.walk(root, layers, Offset.zero & root.size);
  final image = await (view.debugLayer! as OffsetLayer).toImage(
    Offset.zero & root.size,
  );
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  for (final later in r.later) {
    await later();
  }
  File('${out.path}/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  File('${out.path}/$name.json').writeAsStringSync(
    jsonEncode({
      'name': name,
      'w': root.size.width,
      'h': root.size.height,
      'layers': layers,
      'missed': r.missed,
      'colors': _colors(Mid.palette),
      'light': _colors(
        Palette.of(
          Mid.palette.ground ==
                  Palette.of(blueEclipseScheme, Brightness.dark).ground
              ? blueEclipseScheme
              : defaultScheme,
          Brightness.light,
        ),
      ),
    }),
  );
}

class _Recorder {
  _Recorder(this.root);
  final RenderBox root;

  /// Work that has to wait (pictures, gradients), done after the walk.
  final later = <Future<void> Function()>[];

  /// What was on screen and couldn't be drawn, by kind.
  final missed = <String, int>{};
  void miss(String what) => missed[what] = (missed[what] ?? 0) + 1;

  _Layer _at(Rect b, String kind, RenderObject o) => {
    'k': kind,
    'x': b.left,
    'y': b.top,
    'w': b.width,
    'h': b.height,
    ..._from(o),
  };

  /// The key and the app's own widget a layer comes from.
  _Layer _from(RenderObject o) {
    final made = o.debugCreator;
    if (made is! DebugCreator) return const {};
    String? key, widget;
    var up = 0;
    bool look(Element e) {
      final k = e.widget.key;
      if (key == null && up < 14 && k is ValueKey<String>) key = k.value;
      final t = '${e.widget.runtimeType}'.split('<').first;
      if (widget == null && _appWidgets.contains(t)) widget = t;
      up++;
      return widget == null;
    }

    if (look(made.element)) made.element.visitAncestorElements(look);
    // The app's widgets around it, nearest first, each told from the next of
    // its kind: the Kit's pieces are cut out by these.
    final around = <String>[];
    made.element.visitAncestorElements((e) {
      final t = '${e.widget.runtimeType}'.split('<').first;
      if (_appWidgets.contains(t)) around.add('$t ${identityHashCode(e)}');
      return around.length < 6;
    });
    return {'key': ?key, 'widget': ?widget, 'in': around};
  }

  static double _scaleOf(Matrix4 m) =>
      math.sqrt(m.entry(0, 0) * m.entry(0, 0) + m.entry(1, 0) * m.entry(1, 0));

  void walk(RenderObject o, List<_Layer> into, Rect clip) {
    if (o is RenderOffstage && o.offstage) return;
    if (o is RenderOpacity && o.opacity == 0) return;
    if (o is RenderAnimatedOpacity && o.opacity.value == 0) return;
    if (o is RenderSliverOpacity && o.opacity == 0) return;
    final kind = '${o.runtimeType}';
    if (kind == '_RenderVisibility' && !((o as dynamic).visible as bool)) {
      return;
    }
    if (o is! RenderBox) return _children(o, into, clip);
    if (!o.hasSize) return;
    final m = o.getTransformTo(root);
    final b = MatrixUtils.transformRect(m, Offset.zero & o.size);
    var target = into;
    var inner = clip;

    void group(_Layer g) {
      final kids = <_Layer>[...?(g['children'] as List?)?.cast<_Layer>()];
      g['children'] = kids;
      target.add(g);
      target = kids;
    }

    void clipTo(Rect local, {Object radius = 0}) {
      final c = MatrixUtils.transformRect(m, local);
      inner = inner.intersect(c);
      // One that cuts nothing more than what is around it is no layer.
      if (radius == 0 && c.inflate(.5).expandToInclude(clip) == c.inflate(.5)) {
        return;
      }
      group({..._at(c, 'frame', o), 'clip': true, 'radius': radius});
    }

    if (o is RenderOpacity && o.opacity < 1) {
      group({..._at(b, 'frame', o), 'opacity': o.opacity});
    } else if (o is RenderAnimatedOpacity && o.opacity.value < 1) {
      group({..._at(b, 'frame', o), 'opacity': o.opacity.value});
    }

    // Still opening: what doesn't fit yet is cut off.
    final opening =
        '${o.runtimeType}' == '_RenderSmoothHeight' || o is RenderAnimatedSize;
    if (opening &&
        (((o as RenderObjectWithChildMixin<RenderBox>).child?.size.height ??
                0) >
            o.size.height + .5)) {
      clipTo(Offset.zero & o.size);
    } else if (o is RenderClipRect && o.clipBehavior != Clip.none) {
      clipTo(o.clipper?.getClip(o.size) ?? Offset.zero & o.size);
    } else if (o is RenderClipRRect && o.clipBehavior != Clip.none) {
      clipTo(
        Offset.zero & o.size,
        radius: _radii(o.borderRadius.resolve(TextDirection.ltr).toRRect(b)),
      );
    } else if (o is RenderClipOval) {
      clipTo(Offset.zero & o.size, radius: o.size.longestSide);
    } else if (o is RenderDecoratedBox) {
      if (o.position == DecorationPosition.background) {
        final d = _decoration(o, o.decoration, b, m);
        if (d != null) group(d);
      }
    } else if (o is RenderPhysicalModel) {
      if (o.color.a > 0) {
        group({
          ..._at(b, 'frame', o),
          'fill': _hex(o.color),
          'radius': o.borderRadius == null
              ? 0
              : _radii(o.borderRadius!.toRRect(b)),
          'clip': o.clipBehavior != Clip.none,
          'shadows': _lift(o.elevation, o.shadowColor),
        });
      }
    } else if (o is RenderPhysicalShape) {
      final shape = o.clipper is ShapeBorderClipper
          ? (o.clipper! as ShapeBorderClipper).shape
          : null;
      final clips = o.clipBehavior != Clip.none;
      if (o.color.a > 0 || clips) {
        group({
          ..._at(b, 'frame', o),
          'fill': o.color.a > 0 ? _hex(o.color) : null,
          'radius': _shapeRadius(shape, b),
          'clip': clips,
          'shadows': _lift(o.elevation, o.shadowColor),
        });
        if (clips) inner = inner.intersect(b);
      }
    } else if (kind == '_RenderColoredBox') {
      final c = (o as dynamic).color as Color;
      if (c.a > 0 && !b.isEmpty) {
        group({..._at(b, 'frame', o), 'fill': _hex(c), 'radius': 0});
      }
    } else if (kind == '_RenderSingleChildViewport' ||
        o is RenderViewportBase ||
        kind == '_RenderTheater') {
      if ((o as dynamic).clipBehavior != Clip.none) {
        clipTo(Offset.zero & o.size);
      }
    }

    if (kind == '_RenderInkFeatures') {
      final ink = (o as dynamic).debugInkFeatures as List<InkFeature>?;
      for (final f in ink ?? const <InkFeature>[]) {
        if (f is! InkDecoration || !f.isVisible || f.decoration == null) {
          continue;
        }
        final box = f.referenceBox;
        if (!box.attached) continue;
        final at = box.getTransformTo(root);
        final d = _decoration(
          box,
          f.decoration!,
          MatrixUtils.transformRect(at, Offset.zero & box.size),
          at,
        );
        if (d != null) target.add(d);
      }
    }
    if (o is RenderCustomPaint) _paint(o.painter, o, target, m);
    if (o is RenderParagraph) _paragraph(o, target, b, m);
    if (o is RenderEditable) _editable(o, target, b, m);
    if (o is RenderImage) {
      final img = o.image;
      if (img != null) {
        final g = {..._at(b, 'image', o), 'fit': o.fit?.name};
        target.add(g);
        final copy = img.clone();
        later.add(() async {
          final d = await copy.toByteData(format: ui.ImageByteFormat.png);
          copy.dispose();
          g['png'] = base64Encode(d!.buffer.asUint8List());
        });
      }
    } else if (kind.contains('VectorGraphic')) {
      _asPicture(o, target, b);
    } else if (o is RenderClipPath) {
      miss('RenderClipPath');
    }

    _children(o, target, inner);

    if (o is RenderDecoratedBox &&
        o.position == DecorationPosition.foreground) {
      final d = _decoration(o, o.decoration, b, m);
      if (d != null) target.add(d);
    }
    if (o is RenderCustomPaint) _paint(o.foregroundPainter, o, target, m);
  }

  void _children(RenderObject o, List<_Layer> into, Rect clip) {
    void each(RenderObject c) {
      if (c is RenderBox && c.hasSize && !c.size.isEmpty) {
        final data = c.parentData;
        // Kept alive off the end of a list, not laid out here.
        if (data is SliverMultiBoxAdaptorParentData &&
            (data.keptAlive || data.layoutOffset == null)) {
          return;
        }
      }
      walk(c, into, clip);
    }

    // These hold children they don't paint, and only the reader's order
    // says which they do.
    final kind = '${o.runtimeType}';
    if (kind == '_RenderTheater' || o is RenderIndexedStack) {
      o.visitChildrenForSemantics(each);
    } else if (kind == '_RenderDecoration') {
      // A field's box is painted first and listed last.
      final box = (o as dynamic).container as RenderObject?;
      if (box != null) each(box);
      o.visitChildren((c) {
        if (c != box) each(c);
      });
    } else if (o is RenderHeadedSection) {
      // The section's name is listed first and painted over its rows.
      final parts = <RenderObject>[];
      o.visitChildren(parts.add);
      parts.reversed.forEach(each);
    } else {
      o.visitChildren(each);
    }
  }

  List<double> _radii(RRect r) => [
    r.tlRadiusX,
    r.trRadiusX,
    r.brRadiusX,
    r.blRadiusX,
  ];

  Object _shapeRadius(ShapeBorder? s, Rect b) => switch (s) {
    RoundedRectangleBorder(:final borderRadius) => _radii(
      borderRadius.resolve(TextDirection.ltr).toRRect(b),
    ),
    StadiumBorder() || CircleBorder() => b.shortestSide / 2,
    null => 0,
    _ => _measured(s.getOuterPath(b, textDirection: TextDirection.ltr), b),
  };

  /// The corners of a shape of the app's own: how far along the top or the
  /// bottom its outline starts.
  List<double> _measured(Path p, Rect b) {
    double from(double x, double y, double step) {
      for (var i = 0.0; i < b.width / 2; i += 0.5) {
        if (p.contains(Offset(x + step * i, y))) return i < 1 ? 0 : i;
      }
      return 0;
    }

    // A twentieth of a point in from the edge, where a corner of radius r
    // starts about r less a third of its root.
    double round(double got) => got == 0 ? 0 : got + math.sqrt(got * 0.1);
    final top = b.top + 0.05, bottom = b.bottom - 0.05;
    return [
      round(from(b.left + 0.05, top, 1)).roundToDouble(),
      round(from(b.right - 0.05, top, -1)).roundToDouble(),
      round(from(b.right - 0.05, bottom, -1)).roundToDouble(),
      round(from(b.left + 0.05, bottom, 1)).roundToDouble(),
    ];
  }

  List<_Layer> _shadows(List<BoxShadow>? s) => [
    for (final x in s ?? const <BoxShadow>[])
      {
        'c': _hex(x.color),
        'x': x.offset.dx,
        'y': x.offset.dy,
        'blur': x.blurRadius,
        'spread': x.spreadRadius,
      },
  ];

  List<_Layer> _lift(double elevation, Color c) {
    if (elevation == 0 || c.a == 0) return const [];
    final near = kElevationToShadow.keys.reduce(
      (a, b) => (a - elevation).abs() <= (b - elevation).abs() ? a : b,
    );
    return _shadows(kElevationToShadow[near]);
  }

  _Layer? _decoration(RenderObject o, Decoration d, Rect b, Matrix4 m) {
    final s = _scaleOf(m);
    if (d is ShapeDecoration) {
      final side = d.shape is OutlinedBorder
          ? (d.shape as OutlinedBorder).side
          : BorderSide.none;
      // A shape of the app's own paints its edge itself.
      final edge = <_Layer>[];
      if (d.shape is! OutlinedBorder) {
        d.shape.paint(
          _Canvas(this, edge, m.clone(), []),
          Offset.zero & (o as RenderBox).size,
          textDirection: TextDirection.ltr,
        );
      }
      if (d.color == null && side.style == BorderStyle.none && edge.isEmpty) {
        return null;
      }
      return {
        ..._at(b, 'frame', o),
        'fill': d.color == null ? null : _hex(d.color!),
        'radius': _shapeRadius(d.shape, b),
        if (side.style != BorderStyle.none)
          'border': {'c': _hex(side.color), 'w': side.width * s},
        'shadows': _shadows(d.shadows),
        if (edge.isNotEmpty) 'children': edge,
      };
    }
    if (d is! BoxDecoration) {
      miss('${d.runtimeType}');
      return null;
    }
    final border = d.border;
    final g = d.gradient;
    final seen =
        (d.color?.a ?? 0) > 0 ||
        g != null ||
        d.image != null ||
        (d.boxShadow?.isNotEmpty ?? false) ||
        (border != null && border.dimensions != EdgeInsets.zero);
    if (!seen) return null;
    if (d.image != null) miss('DecorationImage');
    final layer = {
      ..._at(b, 'frame', o),
      'fill': d.color == null ? null : _hex(d.color!),
      'radius': d.shape == BoxShape.circle
          ? b.shortestSide / 2
          : d.borderRadius == null
          ? 0
          : _radii(d.borderRadius!.resolve(TextDirection.ltr).toRRect(b)),
      'shadows': _shadows(d.boxShadow),
    };
    if (border is Border) {
      if (border.isUniform) {
        if (border.top.style != BorderStyle.none) {
          layer['border'] = {
            'c': _hex(border.top.color),
            'w': border.top.width * s,
            'align': border.top.strokeAlign,
          };
        }
      } else {
        layer['sides'] = [
          for (final x in [
            border.top,
            border.right,
            border.bottom,
            border.left,
          ])
            x.style == BorderStyle.none
                ? null
                : {'c': _hex(x.color), 'w': x.width * s},
        ];
      }
    }
    if (g is LinearGradient) {
      final from = g.begin.resolve(TextDirection.ltr);
      final to = g.end.resolve(TextDirection.ltr);
      layer['gradient'] = {
        'from': [(from.x + 1) / 2, (from.y + 1) / 2],
        'to': [(to.x + 1) / 2, (to.y + 1) / 2],
        'stops': [
          for (final (i, c) in g.colors.indexed)
            [
              g.stops?[i] ??
                  (g.colors.length == 1 ? 0 : i / (g.colors.length - 1)),
              _hex(c),
            ],
        ],
      };
    } else if (g != null) {
      miss('${g.runtimeType}');
    }
    return layer;
  }

  /// The weight the words are drawn at: the font's own axis when the style
  /// sets it (`onest` does), whatever its plain weight says.
  int _weight(TextStyle s) {
    for (final v in s.fontVariations ?? const <FontVariation>[]) {
      if (v.axis == 'wght') return v.value.round();
    }
    return (s.fontWeight ?? FontWeight.w400).value;
  }

  /// A span's words with the style each stretch of them has.
  List<_Layer> _runs(InlineSpan root, double scale) {
    final runs = <_Layer>[];
    void go(InlineSpan s, TextStyle style) {
      final mine = s.style == null ? style : style.merge(s.style);
      if (s is TextSpan) {
        final text = s.text;
        if (text != null && text.isNotEmpty) {
          runs.add({
            't': text,
            'f': mine.fontFamily,
            's': (mine.fontSize ?? 14) * scale,
            'w': _weight(mine),
            'c': _hex(mine.foreground?.color ?? mine.color ?? Colors.white),
            'ls': (mine.letterSpacing ?? 0) * scale,
            'tab': mine.fontFeatures?.any((f) => f.feature == 'tnum') ?? false,
            if (mine.decoration == TextDecoration.underline) 'under': true,
            if (mine.decoration == TextDecoration.lineThrough) 'strike': true,
            if (mine.fontStyle == FontStyle.italic) 'italic': true,
          });
        }
        for (final c in s.children ?? const <InlineSpan>[]) {
          go(c, mine);
        }
      }
    }

    go(root, const TextStyle());
    return runs;
  }

  void _paragraph(RenderParagraph o, List<_Layer> into, Rect b, Matrix4 m) {
    final s = _scaleOf(m);
    final runs = _runs(o.text, s * o.textScaler.scale(100) / 100);
    if (runs.isEmpty) return;
    final width = o.size.width;
    final tp = TextPainter(
      text: o.text,
      textAlign: o.textAlign,
      textDirection: o.textDirection,
      textScaler: o.textScaler,
      maxLines: o.maxLines,
      ellipsis: o.overflow == TextOverflow.ellipsis ? '…' : null,
      strutStyle: o.strutStyle,
      textWidthBasis: o.textWidthBasis,
      textHeightBehavior: o.textHeightBehavior,
    );
    var lines = 1;
    var base = 0.0;
    var wide = width;
    var longest = width;
    var hasBoxes = false;
    o.text.visitChildren((x) {
      if (x is WidgetSpan) hasBoxes = true;
      return !hasBoxes;
    });
    if (!hasBoxes) {
      tp.layout(maxWidth: o.softWrap ? width : double.infinity);
      final lm = tp.computeLineMetrics();
      lines = math.max(1, lm.length);
      if (lm.isNotEmpty) base = lm.first.baseline;
      wide = tp.maxIntrinsicWidth;
      longest = lm.fold(0, (w, l) => math.max(w, l.width));
    }
    tp.dispose();
    into.add({
      ..._at(b, 'text', o),
      'runs': runs,
      'lines': lines,
      'wide': wide * s,
      'longest': longest * s,
      'base': base * s,
      'align': switch (o.textAlign) {
        TextAlign.center => 'center',
        TextAlign.right || TextAlign.end => 'right',
        _ => 'left',
      },
      'cut': !hasBoxes && o.didExceedMaxLines,
      'turn': math.atan2(m.entry(1, 0), m.entry(0, 0)) * 180 / math.pi,
      'cx': MatrixUtils.transformPoint(m, o.size.center(Offset.zero)).dx,
      'cy': MatrixUtils.transformPoint(m, o.size.center(Offset.zero)).dy,
      'uw': o.size.width * s,
      'uh': o.size.height * s,
    });
  }

  void _editable(RenderEditable o, List<_Layer> into, Rect b, Matrix4 m) {
    final span = o.text;
    if (span == null || o.plainText.isEmpty) return;
    final s = _scaleOf(m);
    final runs = _runs(span, s * o.textScaler.scale(100) / 100);
    if (runs.isEmpty) return;
    final tp = TextPainter(
      text: span,
      textDirection: o.textDirection,
      textScaler: o.textScaler,
      strutStyle: o.strutStyle,
    )..layout(maxWidth: o.maxLines == 1 ? double.infinity : o.size.width);
    final lm = tp.computeLineMetrics();
    into.add({
      ..._at(b, 'text', o),
      'runs': runs,
      'lines': math.max(1, lm.length),
      'wide': tp.maxIntrinsicWidth * s,
      'base': (lm.isEmpty ? 0 : lm.first.baseline) * s,
      'align': switch (o.textAlign) {
        TextAlign.center => 'center',
        TextAlign.right || TextAlign.end => 'right',
        _ => 'left',
      },
      'cut': false,
      'typed': true,
    });
    tp.dispose();
  }

  void _paint(
    CustomPainter? p,
    RenderCustomPaint o,
    List<_Layer> into,
    Matrix4 m,
  ) {
    if (p == null) return;
    final kids = <_Layer>[];
    // A painter's words can't be read back from the canvas, but in a test
    // each TextPainter says when it is made.
    final words = <TextPainter>[];
    void made(ObjectEvent e) {
      if (e is ObjectCreated && e.object is TextPainter) {
        words.add(e.object as TextPainter);
      }
    }

    FlutterMemoryAllocations.instance.addListener(made);
    try {
      p.paint(_Canvas(this, kids, m.clone(), words), o.size);
    } finally {
      FlutterMemoryAllocations.instance.removeListener(made);
    }
    if (kids.isEmpty) return;
    if (kids.length == 1) {
      into.add({..._from(o), ...kids.single});
      return;
    }
    final b = MatrixUtils.transformRect(m, Offset.zero & o.size);
    into.add({..._at(b, 'frame', o), 'drawn': true, 'children': kids});
  }

  /// One render object drawn as a picture, four times its size.
  void _asPicture(RenderBox o, List<_Layer> into, Rect b) {
    if (o.size.isEmpty) return;
    final layer = OffsetLayer();
    final context = _Context(layer, Offset.zero & o.size);
    o.paint(context, Offset.zero);
    context.done();
    final g = _at(b, 'image', o);
    into.add(g);
    final size = o.size;
    later.add(() async {
      final img = await layer.toImage(Offset.zero & size, pixelRatio: 4);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      g['png'] = base64Encode(d!.buffer.asUint8List());
    });
  }
}

class _Context extends PaintingContext {
  _Context(super.containerLayer, super.estimatedBounds);
  void done() => stopRecordingIfNeeded();
}

/// Takes what a painter draws and keeps it as layers.
class _Canvas implements Canvas {
  _Canvas(this.r, List<_Layer> into, this.m, this.words) : _into = into;
  final _Recorder r;
  final List<TextPainter> words;
  List<_Layer> _into;
  Matrix4 m;
  final _saved = <(Matrix4, List<_Layer>)>[];

  double get _s => _Recorder._scaleOf(m);
  bool get _straight =>
      m.entry(1, 0).abs() < 1e-6 && m.entry(0, 1).abs() < 1e-6;

  @override
  void save() => _saved.add((m.clone(), _into));
  @override
  void saveLayer(Rect? bounds, Paint paint) => save();
  @override
  void restore() {
    if (_saved.isEmpty) return;
    final was = _saved.removeLast();
    m = was.$1;
    _into = was.$2;
  }

  @override
  int getSaveCount() => _saved.length + 1;
  @override
  void restoreToCount(int count) {
    while (_saved.length + 1 > count) {
      restore();
    }
  }

  @override
  void translate(double dx, double dy) => m.translateByDouble(dx, dy, 0, 1);
  @override
  void scale(double sx, [double? sy]) => m.scaleByDouble(sx, sy ?? sx, 1, 1);
  @override
  void rotate(double radians) => m.rotateZ(radians);
  @override
  void transform(Float64List matrix4) =>
      m.multiply(Matrix4.fromFloat64List(matrix4));

  void _clip(Rect local, Object radius) {
    final b = MatrixUtils.transformRect(m, local);
    final kids = <_Layer>[];
    _into.add({
      'k': 'frame',
      'x': b.left,
      'y': b.top,
      'w': b.width,
      'h': b.height,
      'clip': true,
      'radius': radius,
      'children': kids,
    });
    _into = kids;
  }

  @override
  void clipRect(
    Rect rect, {
    ui.ClipOp clipOp = ui.ClipOp.intersect,
    bool doAntiAlias = true,
  }) {
    if (clipOp == ui.ClipOp.difference) return r.miss('clip difference');
    _clip(rect, 0);
  }

  @override
  void clipRRect(RRect rrect, {bool doAntiAlias = true}) =>
      _clip(rrect.outerRect, r._radii(rrect));
  @override
  void clipPath(Path path, {bool doAntiAlias = true}) {
    final b = path.getBounds();
    _clip(b, r._measured(path, b));
  }

  _Layer _look(Paint p) {
    final look = <String, Object?>{};
    final color = _hex(p.color);
    if (p.style == PaintingStyle.stroke) {
      look['stroke'] = color;
      look['sw'] = math.max(p.strokeWidth, .5) * _s;
      if (p.strokeCap != StrokeCap.butt) look['cap'] = p.strokeCap.name;
      if (p.strokeJoin != StrokeJoin.miter) look['join'] = p.strokeJoin.name;
    } else {
      look['fill'] = color;
    }
    final blur = p.maskFilter;
    if (blur != null) {
      final n = RegExp(r'([\d.]+)\)$').firstMatch('$blur');
      if (n != null) look['blur'] = double.parse(n[1]!) * _s;
    }
    return look;
  }

  /// A paint's shader can't be read, so its colors are looked at down and
  /// across the shape's box.
  void _shade(_Layer layer, Paint p, Rect local) {
    final shader = p.shader;
    if (shader == null || local.isEmpty) return;
    final recorder = ui.PictureRecorder();
    const n = 9;
    final canvas = Canvas(recorder);
    for (var i = 0; i < n; i++) {
      final at = i / (n - 1);
      for (final (row, from) in [
        Offset(local.center.dx, local.top + local.height * at),
        Offset(local.left + local.width * at, local.center.dy),
      ].indexed) {
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(i.toDouble(), row.toDouble(), 1, 1));
        canvas.translate(i + .5 - from.dx, row + .5 - from.dy);
        canvas.drawPaint(
          Paint()
            ..shader = shader
            ..color = Colors.black.withValues(alpha: p.color.a),
        );
        canvas.restore();
      }
    }
    final picture = recorder.endRecording();
    r.later.add(() async {
      final img = await picture.toImage(n, 2);
      final d = await img.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      img.dispose();
      final px = d!.buffer.asUint8List();
      List<String> row(int y) => [
        for (var i = 0; i < n; i++)
          '#${[for (var c = 0; c < 4; c++) px[(y * n + i) * 4 + c].toRadixString(16).padLeft(2, '0')].join()}',
      ];
      final down = row(0), across = row(1);
      final flat = across.toSet().length <= down.toSet().length;
      layer['gradient'] = {
        'from': [0, 0],
        'to': flat ? [0, 1] : [1, 0],
        'stops': [
          for (final (i, c) in (flat ? down : across).indexed) [i / (n - 1), c],
        ],
      };
    });
  }

  void _add(_Layer layer, Paint p, Rect local) {
    if (p.shader == null && p.color.a == 0) return;
    layer.addAll(_look(p));
    _shade(layer, p, local);
    _into.add(layer);
  }

  _Layer _box(String kind, Rect local) {
    final b = MatrixUtils.transformRect(m, local);
    return {'k': kind, 'x': b.left, 'y': b.top, 'w': b.width, 'h': b.height};
  }

  @override
  void drawPath(Path path, Paint paint) {
    final d = StringBuffer();
    for (final k in path.computeMetrics()) {
      final n = (k.length * _s * 2).ceil().clamp(2, 6000);
      for (var i = 0; i <= n; i++) {
        final t = k.getTangentForOffset(k.length * i / n);
        if (t == null) continue;
        final o = MatrixUtils.transformPoint(m, t.position);
        d.write(
          '${i == 0 ? 'M' : 'L'}${o.dx.toStringAsFixed(3)} '
          '${o.dy.toStringAsFixed(3)} ',
        );
      }
      if (k.isClosed) d.write('Z ');
    }
    if (d.isEmpty) return;
    final local = path.getBounds();
    _add(
      {
        ..._box('path', local),
        'd': '$d',
        if (path.fillType == PathFillType.evenOdd) 'evenOdd': true,
      },
      paint,
      local,
    );
  }

  @override
  void drawRect(Rect rect, Paint paint) => _straight
      ? _add({..._box('rect', rect), 'radius': 0}, paint, rect)
      : drawPath(Path()..addRect(rect), paint);
  @override
  void drawRRect(RRect rrect, Paint paint) => _straight
      ? _add(
          {
            ..._box('rect', rrect.outerRect),
            'radius': [for (final x in r._radii(rrect)) x * _s],
          },
          paint,
          rrect.outerRect,
        )
      : drawPath(Path()..addRRect(rrect), paint);
  @override
  void drawOval(Rect rect, Paint paint) =>
      _add(_box('ellipse', rect), paint, rect);
  @override
  void drawCircle(Offset c, double radius, Paint paint) =>
      drawOval(Rect.fromCircle(center: c, radius: radius), paint);
  @override
  void drawDRRect(RRect outer, RRect inner, Paint paint) {
    // How a shape's outline is painted: a box with its border inside.
    final b = MatrixUtils.transformRect(m, outer.outerRect);
    _into.add({
      'k': 'rect',
      'x': b.left,
      'y': b.top,
      'w': b.width,
      'h': b.height,
      'radius': [for (final x in r._radii(outer)) x * _s],
      'border': {'c': _hex(paint.color), 'w': (inner.left - outer.left) * _s},
    });
  }

  @override
  void drawArc(
    Rect rect,
    double start,
    double sweep,
    bool center,
    Paint paint,
  ) {
    final p = Path();
    if (center) {
      p
        ..moveTo(rect.center.dx, rect.center.dy)
        ..arcTo(rect, start, sweep, false)
        ..close();
    } else {
      p.addArc(rect, start, sweep);
    }
    drawPath(p, paint);
  }

  @override
  void drawLine(Offset a, Offset b, Paint paint) {
    final line = Paint()
      ..color = paint.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = paint.strokeWidth
      ..strokeCap = paint.strokeCap;
    drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy),
      line,
    );
  }

  @override
  void drawParagraph(ui.Paragraph paragraph, Offset offset) {
    TextPainter? found;
    for (final w in words.reversed) {
      try {
        if ((w.height - paragraph.height).abs() < .01 &&
            (w.maxIntrinsicWidth - paragraph.maxIntrinsicWidth.ceilToDouble())
                    .abs() <
                1.01) {
          found = w;
          break;
        }
      } catch (_) {
        // Made and never laid out, or done with.
      }
    }
    if (found == null) return r.miss('painted words');
    words.remove(found);
    final local = offset & Size(found.width, found.height);
    final lm = found.computeLineMetrics();
    _into.add({
      ..._box('text', local),
      'runs': r._runs(found.text!, _s * found.textScaler.scale(100) / 100),
      'lines': math.max(1, lm.length),
      'wide': found.maxIntrinsicWidth * _s,
      'base': (lm.isEmpty ? 0 : lm.first.baseline) * _s,
      'align': 'left',
      'cut': false,
    });
  }

  @override
  dynamic noSuchMethod(Invocation i) {
    r.miss('canvas ${i.memberName}');
    return null;
  }
}

/// Marks a screen a test has open for the drawings, where no golden is kept
/// of it. Does nothing in a plain test run.
///
/// [after] lets a panel finish opening first.
Future<void> drawing(
  WidgetTester tester,
  String name, {
  Duration? after,
}) async {
  if (drawingsFolder == null) return;
  await tester.pump();
  if (after != null) await tester.pump(after);
  await tester.runAsync(() => recordDrawing(name));
}
