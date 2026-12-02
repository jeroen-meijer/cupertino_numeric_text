import 'package:checks/checks.dart';
import 'package:cupertino_numeric_text/src/glyph_context.dart';
import 'package:cupertino_numeric_text/src/glyph_ink.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'scene.dart';

GlyphContext _alone(String grapheme) => (before: '', grapheme: grapheme, after: '');

void main() {
  setUpAll(loadContextFont);

  // The test font draws every glyph as about a full em square from 0.75 em above to 0.25 em below the
  // baseline.
  const style = TextStyle(fontSize: 20);

  // Ink is measured on a picture with about two pixels per logical pixel, and platforms rasterize
  // edges differently, so measurements agree to within one of those pixels.
  const precision = 0.5;

  testWidgets('measures ink relative to the advance origin on the baseline', (tester) async {
    check(GlyphInk.boundsOf(_alone('7'), style)).isNull();

    await tester.runAsync(() => GlyphInk.measure([_alone('7'), _alone('8')], style));

    for (final grapheme in ['7', '8']) {
      final bounds = GlyphInk.boundsOf(_alone(grapheme), style)!;
      check(bounds.left).isCloseTo(0, precision);
      check(bounds.top).isCloseTo(-15, precision);
      check(bounds.right).isCloseTo(20, precision);
      check(bounds.bottom).isCloseTo(5, precision);
    }
  });

  testWidgets('measures a grapheme from its own advance, not from its neighbours', (tester) async {
    const glyph = (before: '12', grapheme: '3', after: '45');

    await tester.runAsync(() => GlyphInk.measure([glyph], style));

    check(GlyphInk.boundsOf(glyph, style)!.left).isCloseTo(0, precision);
    check(GlyphInk.boundsOf(glyph, style)!.right).isCloseTo(20, precision);
  });

  testWidgets('measures a grapheme in the shape its neighbours give it', (tester) async {
    // The colon of the context font reaches 450 units above the baseline on its own, and 700
    // between two digits.
    const between = (before: '2', grapheme: ':', after: '0');
    const after = (before: '2', grapheme: ':', after: ' ');

    await tester.runAsync(() => GlyphInk.measure([_alone(':'), between, after], contextStyle));

    check(GlyphInk.boundsOf(_alone(':'), contextStyle)!.top).isCloseTo(-9, precision);
    check(GlyphInk.boundsOf(after, contextStyle)!.top).isCloseTo(-9, precision);
    check(GlyphInk.boundsOf(between, contextStyle)!.top).isCloseTo(-14, precision);
    check(GlyphInk.boundsOf(between, contextStyle)!.bottom).isCloseTo(-5, precision);
  });

  testWidgets('shares measurements between styles that draw the same shapes', (tester) async {
    await tester.runAsync(() => GlyphInk.measure([_alone('4')], style));

    check(GlyphInk.boundsOf(_alone('4'), style.copyWith(color: const Color(0xFFFF0000))))
        .isNotNull();
    check(GlyphInk.boundsOf(_alone('4'), style.copyWith(fontSize: 40))).isNull();
  });

  testWidgets('measures a grapheme without ink as empty', (tester) async {
    await tester.runAsync(() => GlyphInk.measure([_alone(' ')], style));

    check(GlyphInk.boundsOf(_alone(' '), style)).equals(Rect.zero);
  });

  test('glyphContextsOf gives each grapheme its neighbours, with none at the ends', () {
    check(glyphContextsOf(['1', ':', '2'])).deepEquals([
      (before: '', grapheme: '1', after: ':'),
      (before: '1', grapheme: ':', after: '2'),
      (before: ':', grapheme: '2', after: ''),
    ]);
    check(glyphContextsOf(['1'])).deepEquals([(before: '', grapheme: '1', after: '')]);
    check(glyphContextsOf([])).isEmpty();
  });
}
