import 'dart:convert';
import 'dart:io';

import 'package:checks/checks.dart';
import 'package:cupertino_numeric_text/cupertino_numeric_text.dart';
import 'package:cupertino_numeric_text/src/transition_plan.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Recorded iOS plans: for each scenario, the per-glyph operations SwiftUI asked RenderBox for.
Iterable<Map<String, Object?>> _recordedPlans() sync* {
  final folder = Directory('test/fixtures/plans');
  for (final file
      in folder.listSync().whereType<File>().toList()..sort((a, b) => a.path.compareTo(b.path))) {
    yield jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  }
}

/// The transition each scenario configured, from its recorded knob bytes.
NumericTextTransition _transitionFor(String id) {
  return switch (id) {
    'knob_delay_0_1234' => const NumericTextTransition(delay: 0),
    'knob_delay_60_1234' => const NumericTextTransition(delay: 60 / 120),
    'knob_options_1_1234' || 'knob_options_3_1234' => const NumericTextTransition(reversed: true),
    _ => const NumericTextTransition(),
  };
}

void main() {
  group('TransitionPlan.between', () {
    for (final recorded in _recordedPlans()) {
      final id = recorded['id']! as String;
      // Later commits in a burst start from a text that is still animating. The recorded old list
      // then also holds the departing glyphs, which a plan between two strings does not describe.
      final transition = (recorded['transitions']! as List<Object?>).first! as Map<String, Object?>;
      if (transition['ops'] == null) continue;
      // A style change on the same text has no glyphs that arrive or depart.
      if (transition['from'] == transition['to']) continue;

      test('matches iOS for $id', () {
        final from = (transition['from']! as String).characters.toList();
        final to = (transition['to']! as String).characters.toList();
        final plan = TransitionPlan.between(from, to, _transitionFor(id));

        final ops = (transition['ops']! as List<Object?>).cast<Map<String, Object?>>();
        final moves = [
          for (final op in ops.where((op) => op['op'] == 'blend'))
            for (var i = 0; i < (op['count']! as int); i++)
              (from: (op['from']! as int) + i, to: (op['to']! as int) + i),
        ];
        List<(int, double)> cues(String kind, String key) => [
          for (final op in ops.where((op) => op['op'] == kind))
            (op[key]! as int, (op['begin'] as num?)?.toDouble() ?? 0),
        ];
        List<(int, double)> planned(List<GlyphCue> cues) => [
          for (final cue in cues) (cue.index, cue.delay.inMicroseconds / 1e6),
        ];

        check(plan.moves).deepEquals(moves);
        _checkCues(planned(plan.arrivals), cues('insert', 'to'));
        _checkCues(planned(plan.departures), cues('remove', 'from'));
      });
    }
  });

  test('a change without common graphemes moves nothing', () {
    final plan = TransitionPlan.between(const ['1'], const ['2'], const NumericTextTransition());

    check(plan.moves).isEmpty();
    check(plan.arrivals).deepEquals([(index: 0, delay: Duration.zero)]);
    check(plan.departures).deepEquals([(index: 0, delay: Duration.zero)]);
  });

  test('a repeated grapheme counts towards the prefix before the suffix', () {
    final plan = TransitionPlan.between(
      const ['1', '1'],
      const ['1', '1', '1'],
      const NumericTextTransition(),
    );

    check(plan.moves).deepEquals([(from: 0, to: 0), (from: 1, to: 1)]);
    check(plan.arrivals).deepEquals([(index: 2, delay: Duration.zero)]);
    check(plan.departures).isEmpty();
  });
}

void _checkCues(List<(int, double)> actual, List<(int, double)> expected) {
  check(actual.map((cue) => cue.$1)).deepEquals(expected.map((cue) => cue.$1));
  for (final (index, (_, delay)) in actual.indexed) {
    check(delay).isCloseTo(expected[index].$2, 1e-5);
  }
}
