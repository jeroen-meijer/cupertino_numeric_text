import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// The ink bounds of single graphemes: the box around the pixels a grapheme actually covers.
///
/// Bounds are measured by drawing graphemes off screen, which completes asynchronously. Until a
/// grapheme in a style is measured, [boundsOf] returns null.
abstract final class GlyphInk {
  static const _capacity = 1024;

  /// The largest side of the image drawn for one grapheme, in pixels.
  static const _maxCellExtent = 128.0;

  /// The finest resolution grapheme images are drawn at, in pixels per logical pixel.
  static const _maxResolution = 4.0;

  static final _bounds = <_InkKey, Rect>{};
  static final _pending = <_InkKey, Future<void>>{};

  /// The ink bounds of [grapheme] drawn in [style], relative to the start of its advance on the
  /// alphabetic baseline, or null when it has not been measured yet.
  ///
  /// [style] must carry its final font size.
  static Rect? boundsOf(String grapheme, TextStyle style) => _bounds[(grapheme, _inkStyle(style))];

  /// Measures the graphemes of [graphemes] that are not measured yet in [style], completing when
  /// all of them are.
  ///
  /// [style] must carry its final font size.
  static Future<void> measure(Iterable<String> graphemes, TextStyle style) {
    final inkStyle = _inkStyle(style);
    final waiting = <Future<void>>{};
    final missing = <String>{};
    for (final grapheme in graphemes) {
      final key = (grapheme, inkStyle);
      if (_bounds.containsKey(key)) continue;
      final pending = _pending[key];
      if (pending != null) {
        waiting.add(pending);
      } else {
        missing.add(grapheme);
      }
    }
    if (missing.isNotEmpty) {
      final batch = _measureBatch(missing.toList(), inkStyle);
      for (final grapheme in missing) {
        _pending[(grapheme, inkStyle)] = batch;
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

  static Future<void> _measureBatch(List<String> graphemes, TextStyle style) async {
    final painters = [
      for (final grapheme in graphemes)
        TextPainter(
          text: TextSpan(text: grapheme, style: style),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    final margin = style.fontSize ?? kDefaultFontSize;
    final cell = Size(
      painters.map((painter) => painter.width).reduce(math.max) + 2 * margin,
      painters.map((painter) => painter.height).reduce(math.max) + 2 * margin,
    );
    final columns = math.sqrt(graphemes.length).ceil();
    final rows = (graphemes.length / columns).ceil();
    final resolution = math.min(_maxResolution, _maxCellExtent / cell.longestSide);
    final cellWidth = (cell.width * resolution).ceil();
    final cellHeight = (cell.height * resolution).ceil();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(resolution);
    for (final (index, painter) in painters.indexed) {
      final origin = Offset(
        (index % columns) * cellWidth / resolution + margin,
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
      final key = (graphemes[index], style);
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
    _pending.removeWhere((key, _) => key.$2 == style && graphemes.contains(key.$1));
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

typedef _InkKey = (String grapheme, TextStyle style);
