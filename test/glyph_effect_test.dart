import 'package:checks/checks.dart';
import 'package:cupertino_numeric_text/cupertino_numeric_text.dart';
import 'package:cupertino_numeric_text/src/glyph_effect.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const transition = NumericTextTransition();
  const inkHeight = 100.0;

  GlyphAppearance arrivalAt(int milliseconds, {NumericTextDirection direction = .up}) {
    return GlyphArrival(
      start: const Duration(milliseconds: 100),
      direction: direction,
    ).appearanceAt(Duration(milliseconds: 100 + milliseconds), inkHeight, transition);
  }

  GlyphAppearance departureAt(int milliseconds) {
    return GlyphDeparture(
      start: const Duration(milliseconds: 100),
      direction: .up,
    ).appearanceAt(Duration(milliseconds: 100 + milliseconds), inkHeight, transition);
  }

  test('an arrival starts hidden, small, blurred and one offset below', () {
    for (final appearance in [arrivalAt(-50), arrivalAt(0)]) {
      check(appearance).equals((opacity: 0, scale: 51 / 128, sigma: 25, dy: 59.375));
    }
  });

  test('an arrival counting down starts one offset above', () {
    check(arrivalAt(0, direction: .down).dy).equals(-59.375);
  });

  test('a departure ends hidden, small, blurred and one offset above', () {
    check(departureAt(-50)).equals((opacity: 1, scale: 1, sigma: 0, dy: 0));
    check(departureAt(800)).equals((opacity: 0, scale: 51 / 128, sigma: 25, dy: -59.375));
  });

  test('an effect settles after the base duration', () {
    final arrival = GlyphArrival(start: const Duration(milliseconds: 100), direction: .up);

    check(arrival.isSettledAt(const Duration(milliseconds: 899), transition)).isFalse();
    check(arrival.isSettledAt(const Duration(milliseconds: 900), transition)).isTrue();
    check(arrivalAt(800)).equals((opacity: 1, scale: 1, sigma: 0, dy: 0));
  });

  test('a released effect eases to the plain look on the layout spring', () {
    final arrival = GlyphArrival(start: const Duration(milliseconds: 100), direction: .up)
      ..release(.zero);
    final letGo = SpringSimulation(transition.layoutSpring, 1, 0, 0);
    final shown = arrival.appearanceAt(const Duration(milliseconds: 50), 100, transition);

    // Not started yet, so the arrival alone would show nothing.
    check(shown.opacity).isCloseTo(1 - letGo.x(0.05), 1e-9);
    check(shown.dy).isCloseTo(59.375 * letGo.x(0.05), 1e-9);
    check(arrival.isSettledAt(const Duration(milliseconds: 600), transition)).isFalse();
    check(arrival.isSettledAt(const Duration(seconds: 2), transition)).isTrue();
  });

  // Fitted from iOS frames of an 8 turning into a 3 at 200 points, where the glyph ink is 145.8
  // points high: the vertical position of the arriving glyph over time.
  test('an arrival travels like iOS, overshooting its place slightly', () {
    const fitted = {75: 51.22, 150: 6.87, 225: -10.02, 300: -8.08, 375: -2.12, 450: 0.96};
    for (final MapEntry(key: milliseconds, value: dy) in fitted.entries) {
      final appearance = GlyphArrival(start: .zero, direction: .up).appearanceAt(
        Duration(milliseconds: milliseconds),
        145.8,
        transition,
      );
      check(appearance.dy).isCloseTo(dy, 0.3);
    }
  });
}
