import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'glyph_context.dart';

/// The ink bounds of graphemes between their neighbours: the box around the pixels a grapheme
/// actually covers.
///
/// Bounds are measured by drawing graphemes off screen, which completes asynchronously. Until a
/// grapheme in a context and a style is measured, [boundsOf] returns null.
abstract final class GlyphInk {
  static const _capacity = 1024;

  /// The largest side of the image drawn for one grapheme, in pixels.
  static const _maxCellExtent = 128.0;

  /// The finest resolution grapheme images are drawn at, in pixels per logical pixel.
  static const _maxResolution = 4.0;

  static final _bounds = <_InkKey, Rect>{};
  static final _pending = <_InkKey, Future<void>>{};

  /// The ink bounds of [glyph] drawn in [style], relative to the start of its advance on the
  /// alphabetic baseline, or null when it has not been measured yet.
  ///
  /// [style] must carry its final font size.
  static Rect? boundsOf(GlyphContext glyph, TextStyle style) => _bounds[(glyph, _inkStyle(style))];

  /// Measures the glyphs of [glyphs] that are not measured yet in [style], completing when all of
  /// them are.
  ///
  /// [style] must carry its final font size.
  static Future<void> measure(Iterable<GlyphContext> glyphs, TextStyle style) {
    final inkStyle = _inkStyle(style);
    final waiting = <Future<void>>{};
    final missing = <GlyphContext>{};
    for (final glyph in glyphs) {
      final key = (glyph, inkStyle);
      if (_bounds.containsKey(key)) continue;
      final pending = _pending[key];
      if (pending != null) {
        waiting.add(pending);
      } else {
        missing.add(glyph);
      }
    }
    if (missing.isNotEmpty) {
      final batch = _measureBatch(missing.toList(), inkStyle);
      for (final glyph in missing) {
        _pending[(glyph, inkStyle)] = batch;
      }
      waiting.add(batch);
    }
    return Future.wait(waiting);
  }

  /// The parts of [style] that decide glyph shapes, drawn in opaque black.
  static TextStyle _inkStyle(TextStyle style) {
    return TextStyle(
      inherit: false,
      color: const Color(0xFF000000),
      fontFamily: style.fontFamily,
      fontFamilyFallback: style.fontFamilyFallback,
      fontSize: style.fontSize,
      fontWeight: style.fontWeight,
      fontStyle: style.fontStyle,
      fontFeatures: style.fontFeatures,
      fontVariations: style.fontVariations,
      locale: style.locale,
    );
  }

  static Future<void> _measureBatch(List<GlyphContext> glyphs, TextStyle style) async {
    final painters = [
      for (final glyph in glyphs)
        TextPainter(text: glyph.spanIn(style), textDirection: TextDirection.ltr)..layout(),
    ];
    final boxes = [
      for (final (index, painter) in painters.indexed)
        painter
                .getBoxesForSelection(glyphs[index].selection)
                .map((box) => box.toRect())
                .fold<Rect?>(null, (all, box) => all?.expandToInclude(box) ?? box) ??
            Rect.zero,
    ];
    final margin = style.fontSize ?? kDefaultFontSize;
    final cell = Size(
      boxes.map((box) => box.width).reduce(math.max) + 2 * margin,
      painters.map((painter) => painter.height).reduce(math.max) + 2 * margin,
    );
    final columns = math.sqrt(glyphs.length).ceil();
    final rows = (glyphs.length / columns).ceil();
    final resolution = math.min(_maxResolution, _maxCellExtent / cell.longestSide);
    final cellWidth = (cell.width * resolution).ceil();
    final cellHeight = (cell.height * resolution).ceil();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(resolution);
    for (final (index, painter) in painters.indexed) {
      final origin = Offset(
        (index % columns) * cellWidth / resolution + margin - boxes[index].left,
        (index ~/ columns) * cellHeight / resolution + margin,
      );
      painter.paint(canvas, origin);
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(columns * cellWidth, rows * cellHeight);
    final pixels = await image.toByteData();
    picture.dispose();
    image.dispose();

    for (final (index, painter) in painters.indexed) {
      final key = (glyphs[index], style);
      final ink = pixels == null
          ? null
          : _scanCell(
              pixels.buffer.asUint8List(pixels.offsetInBytes, pixels.lengthInBytes),
              stride: columns * cellWidth,
              left: (index % columns) * cellWidth,
              top: (index ~/ columns) * cellHeight,
              width: cellWidth,
              height: cellHeight,
            );
      final baseline = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      _remember(
        key,
        ink == null
            ? Rect.zero
            : Rect.fromLTRB(
                ink.left / resolution - margin,
                ink.top / resolution - margin - baseline,
                ink.right / resolution - margin,
                ink.bottom / resolution - margin - baseline,
              ),
      );
      painter.dispose();
    }
    _pending.removeWhere((key, _) => key.$2 == style && glyphs.contains(key.$1));
  }

  static void _remember(_InkKey key, Rect bounds) {
    _bounds[key] = bounds;
    if (_bounds.length > _capacity) _bounds.remove(_bounds.keys.first);
  }

  /// The ink box of one cell of an RGBA image in cell pixels, with edges placed between pixels by
  /// the coverage of the outermost inked row or column, or null when the cell has no ink.
  static Rect? _scanCell(
    Uint8List pixels, {
    required int stride,
    required int left,
    required int top,
    required int width,
    required int height,
  }) {
    final rows = List<double>.filled(height, 0);
    final columns = List<double>.filled(width, 0);
    for (var y = 0; y < height; y++) {
      final row = (top + y) * stride + left;
      for (var x = 0; x < width; x++) {
        final alpha = pixels[(row + x) * 4 + 3] / 255;
        if (alpha == 0) continue;
        rows[y] = math.max(rows[y], alpha);
        columns[x] = math.max(columns[x], alpha);
      }
    }
    final firstRow = rows.indexWhere((alpha) => alpha > 0);
    if (firstRow < 0) return null;
    final lastRow = rows.lastIndexWhere((alpha) => alpha > 0);
    final firstColumn = columns.indexWhere((alpha) => alpha > 0);
    final lastColumn = columns.lastIndexWhere((alpha) => alpha > 0);
    return Rect.fromLTRB(
      firstColumn + 1 - columns[firstColumn],
      firstRow + 1 - rows[firstRow],
      lastColumn + columns[lastColumn],
      lastRow + rows[lastRow],
    );
  }
}

typedef _InkKey = (GlyphContext glyph, TextStyle style);
