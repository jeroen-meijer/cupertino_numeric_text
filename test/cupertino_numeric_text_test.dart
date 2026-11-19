import 'dart:typed_data';

import 'package:checks/checks.dart';
import 'package:cupertino_numeric_text/cupertino_numeric_text.dart';
import 'package:cupertino_numeric_text/src/render_numeric_text.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _style = TextStyle(fontSize: 20, color: Color(0xFF000000));

final GlobalKey _boundary = GlobalKey();

Widget _scene(Widget text, {bool disableAnimations = false}) {
  return MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: Directionality(
      textDirection: .ltr,
      child: RepaintBoundary(
        key: _boundary,
        child: ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: Center(child: text),
        ),
      ),
    ),
  );
}

Future<Uint8List> _capture(WidgetTester tester) async {
  final boundary = _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!.buffer.asUint8List();
  }))!;
}

RenderNumericText _render(WidgetTester tester) =>
    tester.renderObject(find.byType(CupertinoNumericText));

void main() {
  testWidgets('sizes itself to its text', (tester) async {
    await tester.pumpWidget(_scene(const CupertinoNumericText('123', style: _style)));

    check(tester.getSize(find.byType(CupertinoNumericText))).equals(const Size(60, 20));
  });

  testWidgets('takes the size of a new text at once', (tester) async {
    await tester.pumpWidget(_scene(const CupertinoNumericText('9', style: _style)));
    await tester.pumpWidget(_scene(const CupertinoNumericText('10', style: _style)));

    check(tester.getSize(find.byType(CupertinoNumericText))).equals(const Size(40, 20));
  });

  testWidgets('exposes its text to accessibility', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_scene(CupertinoNumericText.value(42, style: _style)));

    check(tester.getSemantics(find.byType(CupertinoNumericText)).label).equals('42');
    semantics.dispose();
  });

  testWidgets('formats a value', (tester) async {
    await tester.pumpWidget(
      _scene(CupertinoNumericText.value(5, format: (value) => '$value items', style: _style)),
    );

    check(_render(tester).text).equals('5 items');
  });

  group('direction', () {
    testWidgets('follows a growing value up', (tester) async {
      await tester.pumpWidget(_scene(CupertinoNumericText.value(1, style: _style)));
      await tester.pumpWidget(_scene(CupertinoNumericText.value(2, style: _style)));

      check(_render(tester).direction).equals(NumericTextDirection.up);
    });

    testWidgets('follows a shrinking value down', (tester) async {
      await tester.pumpWidget(_scene(CupertinoNumericText.value(2, style: _style)));
      await tester.pumpWidget(_scene(CupertinoNumericText.value(1, style: _style)));

      check(_render(tester).direction).equals(NumericTextDirection.down);
    });

    testWidgets('is the given direction for text', (tester) async {
      await tester.pumpWidget(_scene(const CupertinoNumericText('b', style: _style)));
      await tester.pumpWidget(
        _scene(const CupertinoNumericText('a', direction: .down, style: _style)),
      );

      check(_render(tester).direction).equals(NumericTextDirection.down);
    });
  });

  group('a change', () {
    for (final (from, to) in [('19', '1059'), ('99', '100'), ('100', '9')]) {
      testWidgets('from $from to $to starts from the picture before it, though the text moves', (
        tester,
      ) async {
        await tester.pumpWidget(_scene(CupertinoNumericText(from, style: _style)));
        final before = await _capture(tester);

        await tester.pumpWidget(_scene(CupertinoNumericText(to, style: _style)));
        await tester.pump();

        check(await _capture(tester)).deepEquals(before);
        await tester.pump(const Duration(milliseconds: 100));
        check(await _capture(tester)).not((it) => it.deepEquals(before));
      });
    }

    testWidgets('ends on the picture of the new text', (tester) async {
      await tester.pumpWidget(_scene(const CupertinoNumericText('1059', style: _style)));
      final expected = await _capture(tester);
      await tester.pumpWidget(_scene(const CupertinoNumericText('19', style: _style)));

      await tester.pumpWidget(_scene(const CupertinoNumericText('1059', style: _style)));
      await tester.pumpAndSettle();

      check(await _capture(tester)).deepEquals(expected);
    });

    testWidgets('settles within the duration of one glyph after the last glyph starts', (
      tester,
    ) async {
      await tester.pumpWidget(_scene(const CupertinoNumericText('1234', style: _style)));
      await tester.pumpWidget(_scene(const CupertinoNumericText('5678', style: _style)));
      await tester.pump();

      await tester.pump(const Duration(milliseconds: 950));
      check(tester.binding.hasScheduledFrame).isTrue();
      await tester.pump(const Duration(milliseconds: 20));
      check(tester.binding.hasScheduledFrame).isFalse();
    });

    testWidgets('during another change keeps both running and ends on the last text', (
      tester,
    ) async {
      await tester.pumpWidget(_scene(const CupertinoNumericText('1059', style: _style)));
      final expected = await _capture(tester);
      await tester.pumpWidget(_scene(const CupertinoNumericText('99', style: _style)));

      for (final text in ['100', '101', '1059']) {
        await tester.pumpWidget(_scene(CupertinoNumericText(text, style: _style)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();

      check(await _capture(tester)).deepEquals(expected);
    });

    testWidgets('animates also when the platform asks to reduce motion, like iOS', (tester) async {
      await tester.pumpWidget(
        _scene(const CupertinoNumericText('1', style: _style), disableAnimations: true),
      );
      await tester.pumpWidget(
        _scene(const CupertinoNumericText('2', style: _style), disableAnimations: true),
      );

      check(tester.binding.hasScheduledFrame).isTrue();
    });
  });

  group('a new style', () {
    const red = TextStyle(fontSize: 20, color: Color(0xFFFF3B30));

    testWidgets('applies at once', (tester) async {
      await tester.pumpWidget(_scene(const CupertinoNumericText('1234', style: red)));
      final expected = await _capture(tester);
      await tester.pumpWidget(_scene(const CupertinoNumericText('1234', style: _style)));

      await tester.pumpWidget(_scene(const CupertinoNumericText('1234', style: red)));

      check(tester.binding.hasScheduledFrame).isFalse();
      check(await _capture(tester)).deepEquals(expected);
    });

    testWidgets('keeps a running change going and ends on the new style', (tester) async {
      await tester.pumpWidget(_scene(const CupertinoNumericText('5678', style: red)));
      final expected = await _capture(tester);
      await tester.pumpWidget(_scene(const CupertinoNumericText('1234', style: _style)));
      await tester.pumpWidget(_scene(const CupertinoNumericText('5678', style: _style)));
      await tester.pump(const Duration(milliseconds: 100));

      await tester.pumpWidget(_scene(const CupertinoNumericText('5678', style: red)));
      await tester.pump(const Duration(milliseconds: 100));

      check(tester.binding.hasScheduledFrame).isTrue();
      check(await _capture(tester)).not((it) => it.deepEquals(expected));
      await tester.pumpAndSettle();
      check(await _capture(tester)).deepEquals(expected);
    });

    testWidgets('blends in from the old style with animateStyle', (tester) async {
      const transition = NumericTextTransition(animateStyle: true);
      await tester.pumpWidget(_scene(const CupertinoNumericText('1234', style: red)));
      final expected = await _capture(tester);
      await tester.pumpWidget(
        _scene(const CupertinoNumericText('1234', style: _style, transition: transition)),
      );
      await tester.pumpAndSettle();
      final before = await _capture(tester);

      await tester.pumpWidget(
        _scene(const CupertinoNumericText('1234', style: red, transition: transition)),
      );
      await tester.pump();
      check(await _capture(tester)).deepEquals(before);
      await tester.pump(const Duration(milliseconds: 100));
      check(await _capture(tester))
        ..not((it) => it.deepEquals(before))
        ..not((it) => it.deepEquals(expected));
      await tester.pumpAndSettle();
      check(await _capture(tester)).deepEquals(expected);
    });
  });

  test('NumericTextTransition.copyWith replaces only the given fields', () {
    const transition = NumericTextTransition();

    check(transition.copyWith(reversed: true)).equals(
      const NumericTextTransition(reversed: true),
    );
    check(transition.copyWith()).equals(transition);
  });

  test('NumericTextBlur resolves relative and fixed blurs', () {
    check(const NumericTextBlur.relative(0.25).resolveSigma(40)).equals(10);
    check(const NumericTextBlur.radius(8).resolveSigma(40)).equals(8);
    check(NumericTextBlur.none.resolveSigma(40)).equals(0);
  });
}
