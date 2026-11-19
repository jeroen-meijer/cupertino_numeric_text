import 'dart:math' as math;

import 'package:checks/checks.dart';
import 'package:cupertino_numeric_text/cupertino_numeric_text.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'scene.dart';

/// One frame at 60 Hz.
const _frame = Duration(microseconds: 16667);

/// The width of one glyph of [contextStyle].
const _advance = 12.0;

/// The part of the text that the graphemes from [start] to [end] take, in [contextStyle].
Rect _cells(WidgetTester tester, int start, int end) {
  final text = textRect(tester);
  return Rect.fromLTWH(
    text.left + start * _advance,
    text.top,
    (end - start) * _advance,
    text.height,
  );
}

/// Pumps one frame at a time until the text settles, checking each one with [check].
Future<void> _eachFrameUntilSettled(
  WidgetTester tester,
  Future<void> Function(Frame frame, Duration time) check,
) async {
  var time = Duration.zero;
  while (tester.binding.hasScheduledFrame) {
    await tester.pump(_frame);
    time += _frame;
    await check(await capture(tester), time);
  }
}

/// Where [style] paints outside the ink of its glyph: the shadow beside it, or the background
/// above and below it.
Rect _outside(WidgetTester tester, TextStyle style) {
  final text = textRect(tester);
  return style.shadows == null
      ? Rect.fromLTRB(text.left, text.top, text.right, text.top + 2)
      : text.shift(const Offset(40, 0));
}

/// How many pixels of [pixels] are not white.
int _inked(List<int> pixels) {
  var inked = 0;
  for (var i = 0; i < pixels.length; i += 4) {
    if (pixels[i] < 250 || pixels[i + 1] < 250 || pixels[i + 2] < 250) inked++;
  }
  return inked;
}

Widget _text(String text, {TextStyle style = contextStyle, TextScaler textScaler = .noScaling}) {
  return scene(CupertinoNumericText(text, style: style), textScaler: textScaler);
}

void main() {
  setUpAll(loadContextFont);

  group('a glyph between neighbours', () {
    testWidgets('that stays keeps the shape the neighbours give it in every frame', (tester) async {
      await tester.pumpWidget(_text('12:05'));
      // The last '0' stays too, but the blur of the digit next to it reaches into its cell.
      final staying = _cells(tester, 0, 3);
      final before = (await capture(tester)).region(staying);

      await tester.pumpWidget(_text('12:06'));

      await _eachFrameUntilSettled(tester, (frame, time) async {
        check(because: 'frame at $time', frame.region(staying)).deepEquals(before);
      });
    });

    for (final (from, to) in [
      ('12:59', '13:00'),
      ('9:59', '10:00'),
      ('1:05', '12:05'),
      ('00:09.9', '00:10.0'),
    ]) {
      testWidgets('from $from to $to starts from the picture before it', (tester) async {
        await tester.pumpWidget(_text(from));
        final before = await capture(tester);

        await tester.pumpWidget(_text(to));
        await tester.pump();

        check(await capture(tester)).equals(before);
      });

      testWidgets('from $from to $to ends on the picture of $to', (tester) async {
        await tester.pumpWidget(_text(to));
        final expected = await capture(tester);
        await tester.pumpWidget(_text(from));

        await tester.pumpWidget(_text(to));
        await tester.pumpAndSettle();

        check(await capture(tester)).equals(expected);
      });
    }

    testWidgets('that stays takes the shape of new neighbours at once', (tester) async {
      await tester.pumpWidget(_text('2: 0'));
      final colon = _cells(tester, 1, 2);
      final expected = (await capture(tester)).region(colon);
      await tester.pumpWidget(_text('2:00'));

      await tester.pumpWidget(_text('2: 0'));
      await tester.pump(_frame);

      check((await capture(tester)).region(colon)).deepEquals(expected);
    });

    testWidgets('keeps its shape with a scaled font size', (tester) async {
      await tester.pumpWidget(_text('12:05', textScaler: const .linear(2)));
      final before = await capture(tester);

      await tester.pumpWidget(_text('12:06', textScaler: const .linear(2)));
      await tester.pump();

      check(await capture(tester)).equals(before);
    });
  });

  group('a glyph that departs', () {
    // "9.9" to "10.0" brings in four glyphs, a little later each: the last one starts 160 ms after
    // the change. A change before then makes that glyph depart before it has arrived.
    for (final gap in const [16, 50, 100, 150, 159]) {
      testWidgets('$gap ms after a late arrival is gone when its departure ends', (tester) async {
        await tester.pumpWidget(_text('10.1'));
        final last = _cells(tester, 3, 4);
        final expected = (await capture(tester)).region(last);
        await tester.pumpWidget(_text('9.9'));
        await tester.pumpAndSettle();

        await tester.pumpWidget(_text('10.0'));
        await tester.pump(Duration(milliseconds: gap));
        await tester.pumpWidget(_text('10.1'));
        await tester.pump(NumericTextTransition.baseDuration);

        await _eachFrameUntilSettled(tester, (frame, time) async {
          check(because: 'frame at $time', frame.region(last)).deepEquals(expected);
        });
      });
    }

    testWidgets('does not come back when a stopwatch stops right after a new second', (
      tester,
    ) async {
      String format(int tenths) => '00:${(tenths ~/ 10).toString().padLeft(2, '0')}.${tenths % 10}';
      await tester.pumpWidget(_text(format(101)));
      final tenth = _cells(tester, 6, 7);
      final expected = (await capture(tester)).region(tenth);
      await tester.pumpWidget(_text(format(95)));
      await tester.pumpAndSettle();

      for (var tenths = 96; tenths <= 101; tenths++) {
        await tester.pumpWidget(_text(format(tenths)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(NumericTextTransition.baseDuration - const Duration(milliseconds: 100));

      await _eachFrameUntilSettled(tester, (frame, time) async {
        check(because: 'frame at $time', frame.region(tenth)).deepEquals(expected);
      });
    });
  });

  group('a glyph that arrives', () {
    // A glyph this tall swings back about 0.6 px after its overshoot, which is more than the half
    // pixel that moves a glyph to another pixel row.
    const tall = TextStyle(fontFamily: 'ContextTest', fontSize: 100, color: Color(0xFF000000));

    /// The height of the ink centroid in [pixels], weighted by how dark each pixel is.
    double centroidY(List<int> pixels, int width) {
      var ink = 0.0;
      var weighted = 0.0;
      for (var i = 0; i < pixels.length; i += 4) {
        final dark = 1 - pixels[i] / 255;
        ink += dark;
        weighted += dark * (i ~/ 4 ~/ width);
      }
      return weighted / ink;
    }

    for (var tenth = 0; tenth < 10; tenth++) {
      final top = tenth / 10;
      testWidgets('at a height of +$top px does not hop once it is in its place', (tester) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        Widget text(String text) => scene(
          Padding(
            padding: .only(top: top),
            child: CupertinoNumericText(text, style: tall),
          ),
        );
        await tester.pumpWidget(text('9'));
        final cell = textRect(tester).inflate(30);
        final width = cell.width.ceil();
        final settled = centroidY((await capture(tester)).region(cell), width);
        await tester.pumpWidget(text('1'));
        await tester.pumpAndSettle();

        await tester.pumpWidget(text('9'));
        final distances = <(Duration, double)>[];
        await _eachFrameUntilSettled(tester, (frame, time) async {
          distances.add((time, (centroidY(frame.region(cell), width) - settled).abs()));
        });

        // From when the glyph is last more than a pixel and a half away, it only comes closer.
        final close = distances.skip(distances.lastIndexWhere((entry) => entry.$2 > 1.5) + 1);
        var closest = double.infinity;
        for (final (time, distance) in close) {
          closest = math.min(closest, distance);
          check(because: 'frame at $time', distance - closest).isLessThan(0.5);
        }
      });
    }
  });

  group('letter spacing', () {
    for (final spacing in const [-1.5, 0.7, 4.0]) {
      for (final (from, to) in [('1', '2'), ('19', '1059'), ('12:05', '12:06')]) {
        testWidgets('of $spacing from $from to $to starts from the picture before it', (
          tester,
        ) async {
          final style = contextStyle.copyWith(letterSpacing: spacing);
          await tester.pumpWidget(_text(from, style: style));
          final before = await capture(tester);

          await tester.pumpWidget(_text(to, style: style));
          await tester.pump();

          check(await capture(tester)).equals(before);
        });
      }
    }
  });

  group('a style that paints around its glyphs', () {
    const shadow = Shadow(color: Color(0x80FF0000), offset: Offset(2, 2), blurRadius: 3);
    for (final (name, style) in [
      ('shadows', plainStyle.copyWith(shadows: const [shadow])),
      (
        'two shadows',
        plainStyle.copyWith(
          shadows: const [
            shadow,
            Shadow(color: Color(0x400000FF), offset: Offset(-3, 1)),
          ],
        ),
      ),
      ('a background', plainStyle.copyWith(backgroundColor: const Color(0x8000FF00))),
      (
        'an underline',
        plainStyle.copyWith(
          decoration: TextDecoration.underline,
          decorationColor: const Color(0x800000FF),
        ),
      ),
      (
        'an overline and a line through',
        plainStyle.copyWith(
          decoration: TextDecoration.combine([
            TextDecoration.overline,
            TextDecoration.lineThrough,
          ]),
          decorationThickness: 2,
        ),
      ),
      (
        'a wavy underline',
        plainStyle.copyWith(
          decoration: TextDecoration.underline,
          decorationStyle: TextDecorationStyle.wavy,
        ),
      ),
      (
        'a foreground paint',
        const TextStyle(fontSize: 20)
            .copyWith(foreground: Paint()..color = const Color(0x80000000)),
      ),
      (
        'everything at once',
        contextStyle.copyWith(
          shadows: const [shadow],
          backgroundColor: const Color(0x4000FF00),
          decoration: TextDecoration.underline,
        ),
      ),
    ]) {
      testWidgets('with $name starts a change from the picture before it', (tester) async {
        await tester.pumpWidget(_text('19', style: style));
        final before = await capture(tester);

        await tester.pumpWidget(_text('1059', style: style));
        await tester.pump();

        check(await capture(tester)).equals(before);
      });

      testWidgets('with $name ends a change on the picture of the new text', (tester) async {
        await tester.pumpWidget(_text('1059', style: style));
        final expected = await capture(tester);
        await tester.pumpWidget(_text('19', style: style));

        await tester.pumpWidget(_text('1059', style: style));
        await tester.pumpAndSettle();

        check(await capture(tester)).equals(expected);
      });
    }

    for (final (name, style) in [
      (
        'a shadow far from it',
        plainStyle.copyWith(
          shadows: const [Shadow(color: Color(0xFFFF0000), offset: Offset(40, 0))],
        ),
      ),
      ('a background', plainStyle.copyWith(backgroundColor: const Color(0xFF00FF00))),
    ]) {
      testWidgets('with $name keeps all of it while the glyph fades', (tester) async {
        // Glyphs that only fade, so that what they paint stays where it is.
        const fade = NumericTextTransition(scale: 1, blur: .none, offset: 0);
        Widget fading(String text) =>
            scene(CupertinoNumericText(text, style: style, transition: fade));
        await tester.pumpWidget(fading('1'));
        final whole = (await capture(tester)).region(_outside(tester, style));

        await tester.pumpWidget(fading('2'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final faded = (await capture(tester)).region(_outside(tester, style));
        check(_inked(faded)).equals(_inked(whole));
      });
    }
  });

  group('changes in quick succession', () {
    for (final gap in const [0, 16, 33, 100, 300, 799, 800, 801]) {
      testWidgets('$gap ms apart end on the last text', (tester) async {
        await tester.pumpWidget(_text('4'));
        final expected = await capture(tester);
        await tester.pumpWidget(_text('1'));

        for (final text in ['22', '1:00', '333', '4']) {
          await tester.pumpWidget(_text(text));
          await tester.pump(Duration(milliseconds: gap));
        }
        await tester.pumpAndSettle();

        check(await capture(tester)).equals(expected);
      });
    }

    testWidgets('back to the text before end on it', (tester) async {
      await tester.pumpWidget(_text('5'));
      final expected = await capture(tester);

      await tester.pumpWidget(_text('6'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(_text('5'));
      await tester.pumpAndSettle();

      check(await capture(tester)).equals(expected);
    });
  });

  group('text at the edges', () {
    testWidgets('from and to empty text settles on an empty box', (tester) async {
      await tester.pumpWidget(_text(''));
      final empty = await capture(tester);

      await tester.pumpWidget(_text('12'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(_text(''));
      await tester.pumpAndSettle();

      check(textRect(tester).width).equals(0);
      check(await capture(tester)).equals(empty);
    });

    testWidgets('with graphemes of several code points starts and ends on its pictures', (
      tester,
    ) async {
      await tester.pumpWidget(_text('👍🏽2', style: plainStyle));
      final expected = await capture(tester);
      await tester.pumpWidget(_text('👍🏽1', style: plainStyle));
      final before = await capture(tester);

      await tester.pumpWidget(_text('👍🏽2', style: plainStyle));
      await tester.pump();
      check(await capture(tester)).equals(before);
      await tester.pumpAndSettle();
      check(await capture(tester)).equals(expected);
    });

    testWidgets('right to left starts from the picture before it', (tester) async {
      Widget rtl(String text) => scene(
        CupertinoNumericText(text, style: contextStyle),
        textDirection: .rtl,
      );
      await tester.pumpWidget(rtl('12:05'));
      final before = await capture(tester);

      await tester.pumpWidget(rtl('12:06'));
      await tester.pump();

      check(await capture(tester)).equals(before);
    });
  });
}
