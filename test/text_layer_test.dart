import 'package:checks/checks.dart';
import 'package:cupertino_numeric_text/src/text_layer.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const plain = TextStyle(fontSize: 20, color: Color(0xFF000000), letterSpacing: 1.5);
  final full = plain.copyWith(
    backgroundColor: const Color(0xFF00FF00),
    shadows: const [Shadow(color: Color(0xFFFF0000), offset: Offset(1, 1))],
    decoration: TextDecoration.underline,
  );

  test('a plain style paints its glyphs only', () {
    check(TextLayer.of(plain)).deepEquals([TextLayer.glyphs]);
  });

  test('a style paints its layers in the order of a line', () {
    check(TextLayer.of(full)).deepEquals(TextLayer.values);
  });

  test('a layer keeps what decides shapes and positions', () {
    for (final layer in TextLayer.values) {
      final isolated = layer.isolate(full);
      check(isolated.fontSize).equals(20);
      check(isolated.letterSpacing).equals(1.5);
      check(isolated.decoration).equals(
        layer == .glyphs ? TextDecoration.none : TextDecoration.underline,
      );
    }
  });

  test('each layer paints only itself', () {
    const clear = Color(0x00000000);
    final background = TextLayer.background.isolate(full);
    final shadows = TextLayer.shadows.isolate(full);
    final glyphs = TextLayer.glyphs.isolate(full);
    final decorations = TextLayer.decorations.isolate(full);

    check(background.backgroundColor).equals(const Color(0xFF00FF00));
    check(background.color).equals(clear);
    check(background.shadows).isNotNull().isEmpty();
    check(shadows.shadows).isNotNull().length.equals(1);
    check(shadows.color).equals(clear);
    check(shadows.backgroundColor).equals(clear);
    check(glyphs.color).equals(const Color(0xFF000000));
    check(glyphs.shadows).isNotNull().isEmpty();
    check(glyphs.backgroundColor).equals(clear);
    check(decorations.decorationColor).equals(const Color(0xFF000000));
    check(decorations.color).equals(clear);
  });

  test('an invisible style paints nothing, also with a foreground paint', () {
    final invisible = TextLayer.invisible(
      TextStyle(
        fontSize: 20,
        foreground: Paint(),
        backgroundColor: const Color(0xFF00FF00),
        decoration: TextDecoration.underline,
        shadows: const [Shadow(color: Color(0xFFFF0000))],
      ),
    );

    check(invisible.foreground!.color.a).equals(0);
    check(invisible.backgroundColor!.a).equals(0);
    check(invisible.decorationColor!.a).equals(0);
    check(invisible.shadows).isNotNull().isEmpty();
  });
}
