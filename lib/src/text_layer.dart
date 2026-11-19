import 'package:flutter/painting.dart';

/// One of the things a [TextStyle] paints. A line of text paints every background first, then
/// every shadow, every glyph and every decoration, so a shadow never covers a glyph next to it.
enum TextLayer {
  /// The background color or paint behind each glyph.
  background,

  /// The shadows of the glyphs.
  shadows,

  /// The glyphs themselves.
  glyphs,

  /// Underlines, overlines and lines through the glyphs.
  decorations;

  /// The layers [style] paints, in the order a line paints them.
  static List<TextLayer> of(TextStyle style) {
    return [
      if (style.background != null || style.backgroundColor != null) background,
      if (style.shadows?.isNotEmpty ?? false) shadows,
      glyphs,
      if (style.decoration != null && style.decoration != TextDecoration.none) decorations,
    ];
  }

  /// [style] painting only this layer, with the same shapes, sizes and positions.
  TextStyle isolate(TextStyle style) {
    final hidden = invisible(style);
    return switch (this) {
      background => hidden.copyWith(
        backgroundColor: style.backgroundColor,
        background: style.background,
      ),
      shadows => hidden.copyWith(shadows: style.shadows),
      glyphs => style.copyWith(
        backgroundColor: style.backgroundColor == null ? null : _clear,
        background: style.background == null ? null : (Paint()..color = _clear),
        shadows: const [],
        decoration: TextDecoration.none,
      ),
      decorations => hidden.copyWith(
        decorationColor: style.decorationColor ?? style.foreground?.color ?? style.color,
      ),
    };
  }

  /// [style] painting nothing, with the same shapes, sizes and positions.
  static TextStyle invisible(TextStyle style) {
    return style.copyWith(
      color: style.foreground == null ? _clear : null,
      foreground: style.foreground == null ? null : (Paint()..color = _clear),
      backgroundColor: style.backgroundColor == null ? null : _clear,
      background: style.background == null ? null : (Paint()..color = _clear),
      decorationColor: _clear,
      shadows: const [],
    );
  }

  static const _clear = Color(0x00000000);
}
