import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// [a] and [b] mixed at [t], with colors mixed the way iOS mixes them: in the Oklab color space.
TextStyle mixTextStyles(TextStyle a, TextStyle b, double t) {
  final mixed = TextStyle.lerp(a, b, t)!;
  if (a.foreground != null || b.foreground != null) return mixed;
  final (from, to) = (a.color, b.color);
  return from == null || to == null ? mixed : mixed.copyWith(color: mixColors(from, to, t));
}

/// [a] and [b] mixed at [t] in the Oklab color space, with opacity mixed linearly.
Color mixColors(Color a, Color b, double t) {
  final from = _lms(a);
  final to = _lms(b);
  final l = math.pow(from.l + (to.l - from.l) * t, 3).toDouble();
  final m = math.pow(from.m + (to.m - from.m) * t, 3).toDouble();
  final s = math.pow(from.s + (to.s - from.s) * t, 3).toDouble();
  return Color.from(
    alpha: a.a + (b.a - a.a) * t,
    red: _encode(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
    green: _encode(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
    blue: _encode(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s),
  );
}

/// The cube roots of the LMS cone responses of [color], in which Oklab is linear.
({double l, double m, double s}) _lms(Color color) {
  final srgb = color.withValues(colorSpace: .sRGB);
  final r = _decode(srgb.r);
  final g = _decode(srgb.g);
  final b = _decode(srgb.b);
  return (
    l: _cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b),
    m: _cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b),
    s: _cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b),
  );
}

double _cbrt(double value) => value.sign * math.pow(value.abs(), 1 / 3).toDouble();

/// sRGB to linear light.
double _decode(double value) {
  return value <= 0.04045 ? value / 12.92 : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
}

/// Linear light to sRGB.
double _encode(double value) {
  final clamped = value.clamp(0.0, 1.0);
  return clamped <= 0.0031308
      ? clamped * 12.92
      : 1.055 * math.pow(clamped, 1 / 2.4).toDouble() - 0.055;
}
