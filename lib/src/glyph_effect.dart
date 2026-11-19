import 'dart:ui';

import 'package:flutter/physics.dart';

import 'numeric_text_direction.dart';
import 'numeric_text_transition.dart';

/// One glyph arriving or departing.
///
/// A glyph can carry several effects at once: a glyph that departs before it has finished arriving
/// keeps its arrival and gains a departure on top. A glyph that stays through a later change lets
/// go of its effects: from then on it eases from what they show to its plain look on the
/// transition's layout spring.
sealed class GlyphEffect {
  /// An effect that starts at [start] and travels in [direction].
  new({required this.start, required this.direction});

  /// When the effect starts, on the clock of the text that owns the glyph.
  final Duration start;

  /// Which way the glyph travels.
  final NumericTextDirection direction;

  /// The progress of opacity, scale and blur.
  static final _fade = SpringSimulation(
    const SpringDescription(mass: 1, stiffness: 344, damping: 37),
    0,
    1,
    0,
  );

  /// The progress of the vertical travel.
  static final _travel = SpringSimulation(
    const SpringDescription(mass: 2, stiffness: 470, damping: 34),
    0,
    1,
    0,
  );

  /// When the glyph stayed through later changes.
  final _releases = <Duration>[];

  /// Lets go of the effect from [time] on.
  void release(Duration time) => _releases.add(time);

  /// Whether the effect has no visible influence any more at [time].
  bool isSettledAt(Duration time, NumericTextTransition transition) {
    return time - start >= NumericTextTransition.baseDuration ||
        _releases.any((release) => _letGo(transition).isDone(_seconds(time - release)));
  }

  static double _seconds(Duration elapsed) {
    return elapsed.isNegative ? 0 : elapsed.inMicroseconds / Duration.microsecondsPerSecond;
  }

  static SpringSimulation _letGo(NumericTextTransition transition) {
    return SpringSimulation(transition.layoutSpring, 1, 0, 0);
  }

  /// The appearance of a glyph with ink height [inkHeight] at [time].
  GlyphAppearance appearanceAt(
    Duration time,
    double inkHeight,
    NumericTextTransition transition,
  ) {
    final elapsed = time - start;
    final seconds = _seconds(elapsed);
    final settled = elapsed >= NumericTextTransition.baseDuration;
    final appearance = _appearance(
      fade: settled ? 1 : _fade.x(seconds).clamp(0, 1),
      travel: settled ? 1 : _travel.x(seconds),
      travelDistance: transition.offset * inkHeight * (direction == .up ? 1 : -1),
      sigma: transition.blur.resolveSigma(inkHeight),
      scale: transition.scale,
    );
    if (_releases.isEmpty) return appearance;
    final letGo = _letGo(transition);
    final held = _releases.fold<double>(
      1,
      (held, release) => held * letGo.x(_seconds(time - release)),
    );
    return (
      opacity: 1 - (1 - appearance.opacity) * held,
      scale: 1 - (1 - appearance.scale) * held,
      sigma: appearance.sigma * held,
      dy: appearance.dy * held,
    );
  }

  GlyphAppearance _appearance({
    required double fade,
    required double travel,
    required double travelDistance,
    required double sigma,
    required double scale,
  });
}

/// A glyph of the new text coming in.
final class GlyphArrival extends GlyphEffect {
  /// An arrival that starts at [start] and travels in [direction].
  new({required super.start, required super.direction});

  @override
  GlyphAppearance _appearance({
    required double fade,
    required double travel,
    required double travelDistance,
    required double sigma,
    required double scale,
  }) {
    return (
      opacity: fade,
      scale: lerpDouble(scale, 1, fade)!,
      sigma: sigma * (1 - fade),
      dy: travelDistance * (1 - travel),
    );
  }
}

/// A glyph of the old text going out.
final class GlyphDeparture extends GlyphEffect {
  /// A departure that starts at [start] and travels in [direction].
  new({required super.start, required super.direction});

  @override
  GlyphAppearance _appearance({
    required double fade,
    required double travel,
    required double travelDistance,
    required double sigma,
    required double scale,
  }) {
    return (
      opacity: 1 - fade,
      scale: lerpDouble(1, scale, fade)!,
      sigma: sigma * fade,
      dy: -travelDistance * travel,
    );
  }
}

/// How one effect draws its glyph: `opacity` and a Gaussian blur of `sigma` in the glyph's own
/// space, then a uniform `scale` about the glyph's ink center, then a vertical shift of `dy`.
typedef GlyphAppearance = ({double opacity, double scale, double sigma, double dy});
