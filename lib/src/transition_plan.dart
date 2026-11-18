import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'numeric_text_transition.dart';

/// A glyph that stays through a change: the glyph at `from` in the old text is the glyph at `to`
/// in the new text.
typedef GlyphMove = ({int from, int to});

/// A glyph that arrives or departs: the glyph at `index` starts its animation after `delay`.
typedef GlyphCue = ({int index, Duration delay});

/// {@template transition_plan}
/// What happens to each glyph when text changes from one sequence of graphemes to another.
///
/// The longest common prefix and suffix stay and move to their new positions. Every grapheme in
/// between departs and every new grapheme in between arrives. Departures and arrivals each cascade
/// in reading order, or in reverse order when the transition is reversed.
/// {@endtemplate}
@immutable
final class const TransitionPlan._({
  /// The glyphs that stay, in reading order.
  required final List<GlyphMove> moves,

  /// The glyphs of the new text that arrive, in reading order.
  required final List<GlyphCue> arrivals,

  /// The glyphs of the old text that depart, in reading order.
  required final List<GlyphCue> departures,
}) {
  /// {@macro transition_plan}
  this;

  /// The plan for changing [from] into [to] with the cascade of [transition].
  factory between(
    List<String> from,
    List<String> to,
    NumericTextTransition transition,
  ) {
    final shorter = math.min(from.length, to.length);
    var prefix = 0;
    while (prefix < shorter && from[prefix] == to[prefix]) {
      prefix++;
    }
    var suffix = 0;
    while (suffix < shorter - prefix &&
        from[from.length - 1 - suffix] == to[to.length - 1 - suffix]) {
      suffix++;
    }

    return TransitionPlan._(
      moves: [
        for (var i = 0; i < prefix; i++) (from: i, to: i),
        for (var i = suffix; i > 0; i--) (from: from.length - i, to: to.length - i),
      ],
      arrivals: _cascade(prefix, to.length - suffix, transition),
      departures: _cascade(prefix, from.length - suffix, transition),
    );
  }

  /// The largest time between the first and the last cue of a cascade, as a fraction of
  /// [NumericTextTransition.baseDuration].
  static const _maxSpread = 0.2;

  static List<GlyphCue> _cascade(int start, int end, NumericTextTransition transition) {
    final count = end - start;
    final step = count < 2
        ? Duration.zero
        : NumericTextTransition.baseDuration * math.min(transition.delay, _maxSpread / (count - 1));
    return [
      for (var i = 0; i < count; i++)
        (index: start + i, delay: step * (transition.reversed ? count - 1 - i : i)),
    ];
  }
}
