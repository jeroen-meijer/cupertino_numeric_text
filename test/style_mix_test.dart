import 'dart:ui';

import 'package:checks/checks.dart';
import 'package:cupertino_numeric_text/src/style_mix.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Measured on iOS: system red turning into system blue, 0.1 s into SwiftUI's default spring,
  // which is then at 0.358 of the way.
  test('mixes colors like iOS', () {
    final mixed = mixColors(const Color(0xFFFF3B30), const Color(0xFF007AFF), 0.358);

    check(mixed.r * 255).isCloseTo(193, 2);
    check(mixed.g * 255).isCloseTo(108, 2);
    check(mixed.b * 255).isCloseTo(139, 2);
  });

  test('keeps the ends', () {
    const red = Color(0xFFFF3B30);

    check(mixColors(red, const Color(0xFF000000), 0).toARGB32()).equals(red.toARGB32());
    check(mixColors(const Color(0x00000000), red, 1).toARGB32()).equals(red.toARGB32());
  });
}
