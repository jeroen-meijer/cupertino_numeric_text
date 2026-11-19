// Renders the README showcases frame by frame, as PNGs in <OUT>/<showcase>/. Run it through
// tool/readme_gifs.sh, which turns the frames into the GIFs in doc/.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:cupertino_numeric_text/cupertino_numeric_text.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The SF font file to draw with.
const _font = String.fromEnvironment('FONT');

/// The directory to write the frames to.
const _out = String.fromEnvironment('OUT');

const _framesPerSecond = 50;

/// Pixels per point.
const _scale = 2.0;

const _label = Color(0xFF8E8E93);
const _fill = Color(0xFFF2F2F7);
const _green = Color(0xFF34C759);
const _red = Color(0xFFFF3B30);

const _tabular = [FontFeature.tabularFigures()];

/// A looping scene: the text changes to step `i` at `changes[i]`, and the loop is `length` long.
/// The last step looks like the first, so the loop has no seam.
class const _Showcase(
  final String name,
  final Size size,
  final List<double> changes,
  final double length,
  final Widget Function(int step) build,
);

final _showcases = [
  _Showcase('counter', const Size(360, 140), [0, 0.7, 1.4, 2.1, 3.0, 3.7, 4.4], 5.4, (step) {
    const values = [8, 9, 10, 11, 10, 9, 8];
    return CupertinoNumericText.value(
      values[step],
      style: _sf(80, weight: 700).copyWith(fontFeatures: _tabular),
    );
  }),
  _Showcase('price', const Size(360, 140), [0, 0.8, 1.8, 2.8, 3.8], 4.8, (step) {
    const values = [12.99, 19.99, 149.00, 1299.00, 12.99];
    return Column(
      mainAxisSize: .min,
      children: [
        Text('Total', style: _sf(17, color: _label)),
        CupertinoNumericText.value(
          values[step],
          format: _euros,
          style: _sf(48, weight: 600),
          transition: const NumericTextTransition(animateSize: true),
        ),
      ],
    );
  }),
  _Showcase(
    'stopwatch',
    const Size(360, 140),
    [for (var tenth = 0; tenth <= 34; tenth++) 0.5 + tenth / 10, 5],
    6,
    (step) {
      final tenths = step == 35 ? 0 : step;
      final text = '00:${(tenths ~/ 10).toString().padLeft(2, '0')}.${tenths % 10}';
      return CupertinoNumericText(
        text,
        direction: step == 35 ? .down : .up,
        style: _sf(64, weight: 300).copyWith(fontFeatures: _tabular),
      );
    },
  ),
  _Showcase('style', const Size(360, 140), [0, 1, 2, 3], 4, (step) {
    const values = [2.41, -1.07, 0.38, 2.41];
    final value = values[step];
    final sign = value < 0 ? '−' : '+';
    return CupertinoNumericText.value(
      value,
      format: (value) => '$sign${value.abs().toStringAsFixed(2)}%',
      style: _sf(56, weight: 600, color: value < 0 ? _red : _green),
      transition: const NumericTextTransition(animateStyle: true),
    );
  }),
  _Showcase('size', const Size(360, 200), [0, 0.9, 1.9, 2.9, 3.9], 4.9, (step) {
    const values = [9, 10, 100, 99, 9];
    Widget basket({required bool animateSize}) {
      return Column(
        mainAxisSize: .min,
        spacing: 6,
        children: [
          Text('animateSize: $animateSize', style: _sf(13, color: _label)),
          DecoratedBox(
            decoration: const ShapeDecoration(color: _fill, shape: StadiumBorder()),
            child: Padding(
              padding: const .symmetric(horizontal: 18, vertical: 8),
              child: Row(
                mainAxisSize: .min,
                children: [
                  CupertinoNumericText.value(
                    values[step],
                    style: _sf(28, weight: 600),
                    textAlign: .end,
                    transition: NumericTextTransition(animateSize: animateSize),
                  ),
                  Text(' items', style: _sf(28)),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: .min,
      spacing: 20,
      children: [basket(animateSize: false), basket(animateSize: true)],
    );
  }),
  _Showcase('knobs', const Size(360, 240), [0, 1.0, 2.2], 3.2, (step) {
    final text = step == 1 ? '5678' : '1234';
    final direction = step == 2 ? NumericTextDirection.down : NumericTextDirection.up;
    Widget variant(String name, NumericTextTransition transition) {
      return Column(
        mainAxisSize: .min,
        spacing: 2,
        children: [
          Text(name, style: _sf(13, color: _label)),
          CupertinoNumericText(
            text,
            direction: direction,
            style: _sf(40, weight: 600).copyWith(fontFeatures: _tabular),
            transition: transition,
          ),
        ],
      );
    }

    Widget row(List<Widget> children) => Row(
      children: [for (final child in children) Expanded(child: child)],
    );
    return Column(
      mainAxisSize: .min,
      spacing: 24,
      children: [
        row([
          variant('default', const NumericTextTransition()),
          variant('reversed: true', const NumericTextTransition(reversed: true)),
        ]),
        row([
          variant('blur: .none', const NumericTextTransition(blur: .none)),
          variant('delay: 0', const NumericTextTransition(delay: 0)),
        ]),
      ],
    );
  }),
];

String _euros(num value) {
  final cents = (value * 100).round();
  final euros = (cents ~/ 100).toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+$)'),
    (_) => '.',
  );
  return '€ $euros,${(cents % 100).toString().padLeft(2, '0')}';
}

void main() {
  for (final showcase in _showcases) {
    testWidgets(showcase.name, (tester) async {
      await _loadSf(tester);
      tester.view
        ..devicePixelRatio = _scale
        ..physicalSize = showcase.size * _scale;
      addTearDown(tester.view.reset);

      final boundary = GlobalKey();
      Widget scene(int step) {
        return Directionality(
          textDirection: .ltr,
          child: RepaintBoundary(
            key: boundary,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Padding(
                padding: const .symmetric(horizontal: 16),
                child: Center(child: showcase.build(step)),
              ),
            ),
          ),
        );
      }

      final out = Directory('$_out/${showcase.name}');
      if (out.existsSync()) out.deleteSync(recursive: true);
      out.createSync(recursive: true);

      final changes = [
        for (final seconds in showcase.changes) Duration(microseconds: (seconds * 1e6).round()),
      ];
      final frames = (showcase.length * _framesPerSecond).round();
      var step = 0;
      var now = Duration.zero;
      await tester.pumpWidget(scene(0));
      await _settleInk(tester);
      for (var frame = 0; frame < frames; frame++) {
        final time = Duration(microseconds: (frame * 1e6 / _framesPerSecond).round());
        while (step + 1 < changes.length && changes[step + 1] <= time) {
          step++;
          await tester.pump(changes[step] - now);
          now = changes[step];
          await tester.pumpWidget(scene(step));
          await _settleInk(tester);
          await tester.pump();
        }
        await tester.pump(time - now);
        now = time;
        final render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await render.toImage(pixelRatio: _scale);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          File('${out.path}/${frame.toString().padLeft(4, '0')}.png')
              .writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
    });
  }
}

/// Loads [_font] as the font family `SF`.
Future<void> _loadSf(WidgetTester tester) async {
  await tester.runAsync(() async {
    final loader = FontLoader('SF')
      ..addFont(Future.value(ByteData.sublistView(File(_font).readAsBytesSync())));
    await loader.load();
  });
}

/// SF at [size] and [weight], with the optical size and tracking CoreText gives it.
TextStyle _sf(double size, {double weight = 400, Color color = const Color(0xFF000000)}) {
  return TextStyle(
    fontFamily: 'SF',
    fontSize: size,
    color: color,
    letterSpacing: _tracking(size),
    fontVariations: [
      FontVariation('wght', weight),
      FontVariation('opsz', size.clamp(17, 96)),
    ],
  );
}

/// Lets the off-screen glyph measurements of the package finish.
Future<void> _settleInk(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
}

/// The tracking CoreText applies to SF at [size], from the font's `trak` table, in points.
double _tracking(double size) {
  const table = <(double, double)>[
    (6, 82),
    (9, 38),
    (10, 24),
    (11, 12),
    (12, 0),
    (13, -12),
    (14, -22),
    (15, -32),
    (16, -40),
    (17, -52),
    (20, -46),
    (22, -24),
    (24, 6),
    (28, 28),
    (32, 26),
    (36, 21),
    (50, 14),
    (64, 7),
    (80, 0),
    (100, 0),
    (138, 0),
  ];
  if (size <= table.first.$1) return table.first.$2 / 2048 * size;
  for (var i = 1; i < table.length; i++) {
    final (s1, v1) = table[i];
    if (size <= s1) {
      final (s0, v0) = table[i - 1];
      return ui.lerpDouble(v0, v1, (size - s0) / (s1 - s0))! / 2048 * size;
    }
  }
  return table.last.$2 / 2048 * size;
}
