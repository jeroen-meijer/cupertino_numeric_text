import 'package:checks/checks.dart';
import 'package:cupertino_numeric_text/cupertino_numeric_text.dart';
import 'package:cupertino_numeric_text/src/render_numeric_text.dart';
import 'package:cupertino_numeric_text_example/main.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' as material;
import 'package:flutter_test/flutter_test.dart';

/// The numeric texts of the showcase, in the order of its sections.
enum _Section { counter, price, stopwatch, style, size, knobs }

Finder _numeric(_Section section) => find.byType(CupertinoNumericText).at(section.index);

String _text(WidgetTester tester, _Section section) =>
    tester.renderObject<RenderNumericText>(_numeric(section)).text;

Future<void> _showAll(WidgetTester tester) async {
  tester.view
    ..physicalSize = const Size(480, 1800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ExampleApp());
}

void main() {
  testWidgets('the font menu builds visible rows and searches Google Fonts', (tester) async {
    await _showAll(tester);
    await tester.tap(find.byType(EditableText));
    await tester.pumpAndSettle();

    check(find.text('System').hitTestable().evaluate()).isNotEmpty();
    check(find.byType(material.InkWell).evaluate().length).isLessThan(30);

    await tester.enterText(find.byType(EditableText), 'Space Grotesk');
    await tester.pumpAndSettle();

    check(find.text('Space Grotesk').hitTestable().evaluate()).isNotEmpty();
    check(find.text('Roboto').hitTestable().evaluate()).isEmpty();
    await tester.enterText(find.byType(EditableText), 'System');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    check(find.byType(material.InkWell).evaluate()).isEmpty();
    await tester.tap(find.byIcon(CupertinoIcons.chevron_down));
    await tester.pumpAndSettle();
    check(find.text('System').hitTestable().evaluate()).isNotEmpty();
    check(tester.takeException()).isNull();
  });

  testWidgets('the counter counts up and down', (tester) async {
    await _showAll(tester);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byIcon(CupertinoIcons.plus).first);
      await tester.pump(const Duration(milliseconds: 50));
    }
    check(_text(tester, .counter)).equals('3');
    await tester.tap(find.byIcon(CupertinoIcons.minus).first);
    await tester.pumpAndSettle();

    check(_text(tester, .counter)).equals('2');
  });

  testWidgets('the price steps through its prices and back to the first', (tester) async {
    await _showAll(tester);
    final prices = <String>[];

    for (var i = 0; i < 5; i++) {
      prices.add(_text(tester, .price));
      await tester.tap(_numeric(.price));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();

    check(prices).deepEquals(['€ 1,99', '€ 12,99', '€ 129,00', '€ 9,50', '€ 1.299,00']);
    check(_text(tester, .price)).equals('€ 1,99');
  });

  testWidgets('the stopwatch counts tenths while it runs and holds when it stops', (tester) async {
    await _showAll(tester);
    check(_text(tester, .stopwatch)).equals('00:00.0');

    await tester.tap(_numeric(.stopwatch));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 350)));
    await tester.pump(const Duration(milliseconds: 100));
    final running = _text(tester, .stopwatch);
    check(running).not((it) => it.equals('00:00.0'));

    await tester.tap(_numeric(.stopwatch));
    await tester.pumpAndSettle();
    final stopped = _text(tester, .stopwatch);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 300));

    check(_text(tester, .stopwatch)).equals(stopped);
    check(stopped).matchesPattern(RegExp(r'^00:00\.\d$'));
  });

  testWidgets('the style section moves its value and blends its color when asked', (
    tester,
  ) async {
    await _showAll(tester);

    await tester.tap(find.byIcon(CupertinoIcons.minus).last);
    await tester.pump(const Duration(milliseconds: 100));
    check(_text(tester, .style)).equals('4173');
    await tester.tap(find.byType(CupertinoSwitch).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(CupertinoIcons.plus).last);
    await tester.pump(const Duration(milliseconds: 100));
    check(tester.renderObject<RenderNumericText>(_numeric(.style)).transition.animateStyle)
        .isTrue();
    await tester.pumpAndSettle();

    check(_text(tester, .style)).equals('4210');
  });

  testWidgets('the size section eases its width and makes room for its neighbours', (
    tester,
  ) async {
    await _showAll(tester);
    final label = find.text('items');
    final start = tester.getTopLeft(label).dx;

    await tester.tap(find.text('× 10'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final easing = tester.getTopLeft(label).dx;
    await tester.pumpAndSettle();
    final end = tester.getTopLeft(label).dx;

    check(_text(tester, .size)).equals('99');
    check(easing)
      ..isGreaterThan(start)
      ..isLessThan(end);

    await tester.tap(find.byType(CupertinoSwitch).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('÷ 10'));
    await tester.pump(const Duration(milliseconds: 100));

    check(_text(tester, .size)).equals('9');
    check(tester.getTopLeft(label).dx).equals(start);
    await tester.pumpAndSettle();
  });

  testWidgets('the knobs change the transition and reset to iOS', (tester) async {
    await _showAll(tester);
    RenderNumericText knobs() => tester.renderObject(_numeric(.knobs));

    for (final slider in find.byType(CupertinoSlider).evaluate().toList()) {
      await tester.drag(find.byWidget(slider.widget), const Offset(40, 0));
      await tester.pump();
    }
    await tester.tap(find.byType(CupertinoSwitch).last);
    await tester.pumpAndSettle();
    final tuned = knobs().transition;
    check(tuned).not((it) => it.equals(const NumericTextTransition()));
    check(tuned.reversed).isTrue();

    await tester.tap(_numeric(.knobs));
    await tester.pump(const Duration(milliseconds: 100));
    check(_text(tester, .knobs)).equals('5678');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reset to iOS'));
    await tester.pumpAndSettle();
    check(knobs().transition).equals(const NumericTextTransition());
  });
}
