import 'package:checks/checks.dart';
import 'package:cupertino_numeric_text/src/glyph_ink.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The test font draws every glyph as about a full em square from 0.75 em above to 0.25 em below the
  // baseline.
  const style = TextStyle(fontSize: 20);

  testWidgets('measures ink relative to the advance origin on the baseline', (tester) async {
    check(GlyphInk.boundsOf('7', style)).isNull();

    await tester.runAsync(() => GlyphInk.measure(['7', '8'], style));

    for (final grapheme in ['7', '8']) {
      final bounds = GlyphInk.boundsOf(grapheme, style)!;
      check(bounds.left).isCloseTo(0, 0.2);
      check(bounds.top).isCloseTo(-15, 0.2);
      check(bounds.right).isCloseTo(20, 0.2);
      check(bounds.bottom).isCloseTo(5, 0.2);
    }
  });

  testWidgets('shares measurements between styles that draw the same shapes', (tester) async {
    await tester.runAsync(() => GlyphInk.measure(['4'], style));

    check(GlyphInk.boundsOf('4', style.copyWith(color: const Color(0xFFFF0000)))).isNotNull();
    check(GlyphInk.boundsOf('4', style.copyWith(fontSize: 40))).isNull();
  });

  testWidgets('measures a grapheme without ink as empty', (tester) async {
    await tester.runAsync(() => GlyphInk.measure([' '], style));

    check(GlyphInk.boundsOf(' ', style)).equals(Rect.zero);
  });
}
