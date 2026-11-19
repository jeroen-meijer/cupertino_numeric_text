import 'package:flutter/painting.dart';

/// A grapheme with the graphemes next to it in its line, which can decide its shape: a font can
/// draw a colon between two digits higher than on its own, for example.
///
/// `before` and `after` are empty at the ends of the line.
typedef GlyphContext = ({String before, String grapheme, String after});

/// The graphemes of [graphemes], each with its neighbours.
List<GlyphContext> glyphContextsOf(List<String> graphemes) {
  return [
    for (final (index, grapheme) in graphemes.indexed)
      (
        before: index == 0 ? '' : graphemes[index - 1],
        grapheme: grapheme,
        after: index == graphemes.length - 1 ? '' : graphemes[index + 1],
      ),
  ];
}

/// Laying out a grapheme between its neighbours.
extension GlyphContextLayout on GlyphContext {
  /// The text of `before`, `grapheme` and `after` in [style], with only `grapheme` visible.
  TextSpan spanIn(TextStyle style) {
    final hidden = _hidden(style);
    return TextSpan(
      style: style,
      children: [
        TextSpan(text: before, style: hidden),
        TextSpan(text: grapheme),
        TextSpan(text: after, style: hidden),
      ],
    );
  }

  /// Where `grapheme` is in the text of [spanIn].
  TextSelection get selection {
    return TextSelection(baseOffset: before.length, extentOffset: before.length + grapheme.length);
  }

  /// [style] with everything it paints transparent and nothing it shapes changed.
  static TextStyle _hidden(TextStyle style) {
    const clear = Color(0x00000000);
    return style.copyWith(
      color: style.foreground == null ? clear : null,
      foreground: style.foreground == null ? null : (Paint()..color = clear),
      backgroundColor: style.backgroundColor == null ? null : clear,
      background: style.background == null ? null : (Paint()..color = clear),
      decorationColor: clear,
      shadows: const [],
    );
  }
}
