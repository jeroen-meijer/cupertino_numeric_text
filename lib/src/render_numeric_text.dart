import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'glyph_effect.dart';
import 'glyph_ink.dart';
import 'numeric_text_direction.dart';
import 'numeric_text_transition.dart';
import 'transition_plan.dart';

/// Lays out one line of text and animates each change glyph by glyph.
///
/// Departing glyphs stay where they were drawn, also when the box itself moves. Glyphs that stay
/// slide from their old to their new place. A change that arrives while another is still running
/// adds to it: nothing that is in flight is cut short.
class RenderNumericText extends RenderBox {
  /// A box showing [text] in [style].
  new({
    required String text,
    required TextStyle style,
    required TextDirection textDirection,
    required TextScaler textScaler,
    required this.direction,
    required this._transition,
    required TickerProvider vsync,
  }) : _text = text,
       _style = style,
       _vsync = vsync,
       _textPainter = TextPainter(
         text: TextSpan(text: text, style: style),
         textDirection: textDirection,
         textScaler: textScaler,
       ),
       _glyphs = [for (final grapheme in text.characters) _Glyph(grapheme)] {
    _ticker = vsync.createTicker(_tick);
  }

  final TextPainter _textPainter;
  late Ticker _ticker;

  /// The glyphs of [text], in reading order.
  List<_Glyph> _glyphs;

  /// Glyphs of earlier texts that are still departing.
  final _departing = <_DepartingGlyph>[];

  /// The clock of running effects: the time since the ticker started.
  Duration _time = .zero;

  /// Glyphs that stay through a change and have not been painted at their new place yet, with
  /// where they were before the change, in the space of [_layerOwner].
  final _unplacedGlyphs = <_Glyph, ({Offset from, Duration start})>{};

  /// The text to show. Setting a different text animates the change.
  String get text => _text;
  String _text;
  set text(String value) {
    if (value == _text) return;
    final graphemes = value.characters.toList();
    if (attached && hasSize) {
      _change(graphemes);
    } else {
      _settle();
      for (final glyph in _glyphs) {
        glyph.dispose();
      }
      _glyphs = [for (final grapheme in graphemes) _Glyph(grapheme)];
    }
    _text = value;
    _textPainter.text = TextSpan(text: value, style: _style);
    _measureInk();
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  /// The style of the text, with every inherited property resolved.
  TextStyle get style => _style;
  TextStyle _style;
  set style(TextStyle value) {
    if (value == _style) return;
    _style = value;
    _textPainter.text = TextSpan(text: _text, style: value);
    _restyle();
  }

  /// The direction of the text.
  TextDirection get textDirection => _textPainter.textDirection!;
  set textDirection(TextDirection value) {
    if (value == _textPainter.textDirection) return;
    _textPainter.textDirection = value;
    _restyle();
    markNeedsSemanticsUpdate();
  }

  /// How the font size scales.
  TextScaler get textScaler => _textPainter.textScaler;
  set textScaler(TextScaler value) {
    if (value == _textPainter.textScaler) return;
    _textPainter.textScaler = value;
    _restyle();
  }

  /// Which way the glyphs of the next change travel.
  NumericTextDirection direction;

  /// How changes animate.
  NumericTextTransition get transition => _transition;
  NumericTextTransition _transition;
  set transition(NumericTextTransition value) {
    if (value == _transition) return;
    _transition = value;
    if (_ticker.isActive) markNeedsPaint();
  }

  /// The source of the frame clock.
  TickerProvider get vsync => _vsync;
  TickerProvider _vsync;
  set vsync(TickerProvider value) {
    if (value == _vsync) return;
    _vsync = value;
    final ticker = value.createTicker(_tick)..absorbTicker(_ticker);
    _ticker.dispose();
    _ticker = ticker;
  }

  /// The style glyphs are drawn and measured in, with the font size scaled.
  TextStyle get _glyphStyle {
    return _style.copyWith(
      fontSize: _textPainter.textScaler.scale(_style.fontSize ?? kDefaultFontSize),
    );
  }

  void _change(List<String> graphemes) {
    final plan = TransitionPlan.between(
      [for (final glyph in _glyphs) glyph.grapheme],
      graphemes,
      _transition,
    );
    final position = _positionInLayerOwner();
    final next = List<_Glyph?>.filled(graphemes.length, null);
    for (final move in plan.moves) {
      final glyph = _glyphs[move.from];
      next[move.to] = glyph;
      _unplacedGlyphs.putIfAbsent(glyph, () => (from: position + glyph.origin, start: _time));
    }
    for (final cue in plan.departures) {
      final glyph = _glyphs[cue.index];
      glyph.effects.add(GlyphDeparture(start: _time + cue.delay, direction: direction));
      _unplacedGlyphs.remove(glyph);
      _departing.add((glyph: glyph, origin: position + glyph.origin));
    }
    for (final cue in plan.arrivals) {
      next[cue.index] = _Glyph(graphemes[cue.index])
        ..effects.add(GlyphArrival(start: _time + cue.delay, direction: direction));
    }
    _glyphs = next.cast();
    if (!_ticker.isActive) _ticker.start();
  }

  void _restyle() {
    _settle();
    _measureInk();
    markNeedsLayout();
  }

  /// Ends every running effect.
  void _settle() {
    _ticker.stop();
    _time = .zero;
    for (final departing in _departing) {
      departing.glyph.dispose();
    }
    _departing.clear();
    _unplacedGlyphs.clear();
    for (final glyph in _glyphs) {
      glyph.effects.clear();
      glyph.shifts.clear();
    }
  }

  void _tick(Duration elapsed) {
    _time = elapsed;
    _departing.removeWhere((departing) {
      departing.glyph.prune(elapsed);
      final gone = departing.glyph.effects.isEmpty;
      if (gone) departing.glyph.dispose();
      return gone;
    });
    var running = _departing.isNotEmpty || _unplacedGlyphs.isNotEmpty;
    for (final glyph in _glyphs) {
      glyph.prune(elapsed);
      running = running || glyph.isAnimating;
    }
    if (!running) _settle();
    markNeedsPaint();
  }

  /// Measures the ink of the current glyphs and of all digits, so that changes find them ready.
  void _measureInk() {
    final style = _glyphStyle;
    unawaited(
      GlyphInk.measure({..._text.characters, ..._digits}, style).then((_) {
        if (attached && _ticker.isActive && style == _glyphStyle) markNeedsPaint();
      }),
    );
  }

  static const _digits = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _measureInk();
  }

  @override
  void detach() {
    _settle();
    super.detach();
  }

  @override
  void dispose() {
    _settle();
    _ticker.dispose();
    _textPainter.dispose();
    for (final glyph in _glyphs) {
      glyph.dispose();
    }
    super.dispose();
  }

  @override
  double computeMinIntrinsicWidth(double height) => _layoutText().width;

  @override
  double computeMaxIntrinsicWidth(double height) => _layoutText().width;

  @override
  double computeMinIntrinsicHeight(double width) => _layoutText().height;

  @override
  double computeMaxIntrinsicHeight(double width) => _layoutText().height;

  @override
  double computeDistanceToActualBaseline(TextBaseline baseline) {
    _layoutText();
    return _textPainter.computeDistanceToActualBaseline(baseline);
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    return constraints.constrain(_layoutText().size);
  }

  TextPainter _layoutText() => _textPainter..layout();

  @override
  void performLayout() {
    _layoutText();
    size = constraints.constrain(_textPainter.size);
    final baseline = _textPainter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final glyphStyle = _glyphStyle;
    var offset = 0;
    for (final glyph in _glyphs) {
      final end = offset + glyph.grapheme.length;
      final boxes = _textPainter.getBoxesForSelection(
        TextSelection(baseOffset: offset, extentOffset: end),
      );
      glyph.layout(glyphStyle, _textPainter.textDirection!);
      final left = boxes.isEmpty
          ? glyph.origin.dx
          : boxes.map((box) => box.left).reduce((a, b) => a < b ? a : b);
      glyph.origin = Offset(left, baseline - glyph.baseline);
      offset = end;
    }
  }

  @override
  bool get isRepaintBoundary => true;

  /// The closest ancestor that paints into its own layer. Departing glyphs stay put in its space.
  RenderObject? get _layerOwner {
    var ancestor = parent;
    while (ancestor != null && !ancestor.isRepaintBoundary) {
      ancestor = ancestor.parent;
    }
    return ancestor;
  }

  /// Where the box is in the space of [_layerOwner], as of the last layout.
  Offset _positionInLayerOwner() {
    final owner = _layerOwner;
    return owner == null ? Offset.zero : MatrixUtils.transformPoint(getTransformTo(owner), .zero);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_ticker.isActive) {
      _textPainter.paint(context.canvas, offset);
      return;
    }
    final position = _positionInLayerOwner();
    for (final MapEntry(key: glyph, value: move) in _unplacedGlyphs.entries) {
      glyph.shifts.add(_Shift(move.from - (position + glyph.origin), move.start, _transition));
    }
    _unplacedGlyphs.clear();
    for (final (:glyph, :origin) in _departing) {
      _paintGlyph(context.canvas, glyph, offset + origin - position);
    }
    for (final glyph in _glyphs) {
      _paintGlyph(context.canvas, glyph, offset + glyph.origin);
    }
  }

  void _paintGlyph(Canvas canvas, _Glyph glyph, Offset origin) {
    final shifted = glyph.shifts.fold(origin, (origin, shift) => origin + shift.offsetAt(_time));
    final ink = glyph.ink;
    final center = ink.center;
    final saveCount = canvas.getSaveCount();
    canvas
      ..save()
      ..translate(shifted.dx, shifted.dy);
    for (final effect in glyph.effects.reversed) {
      final appearance = effect.appearanceAt(_time, ink.height, _transition);
      if (appearance.opacity < _transparent) {
        canvas.restoreToCount(saveCount);
        return;
      }
      canvas
        ..translate(center.dx, center.dy + appearance.dy)
        ..scale(appearance.scale)
        ..translate(-center.dx, -center.dy);
      final blurs = appearance.sigma * appearance.scale >= _minSigma;
      if (appearance.opacity < _opaque || blurs) {
        canvas.saveLayer(
          ink.inflate(3 * appearance.sigma + 1),
          Paint()
            ..color = Color.fromRGBO(0, 0, 0, appearance.opacity)
            ..imageFilter = blurs
                ? ui.ImageFilter.blur(sigmaX: appearance.sigma, sigmaY: appearance.sigma)
                : null,
        );
      }
    }
    glyph.painter.paint(canvas, Offset.zero);
    canvas.restoreToCount(saveCount);
  }

  /// Opacities that round to fully transparent and fully opaque in eight bits.
  static const double _transparent = 0.5 / 255;
  static const double _opaque = 254.5 / 255;

  /// The smallest blur drawn, as a standard deviation in logical pixels.
  static const _minSigma = 0.1;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..label = _text
      ..textDirection = textDirection;
  }
}

/// One grapheme, drawn on its own so that it can animate on its own.
class _Glyph {
  new(this.grapheme);

  final String grapheme;

  /// Draws [grapheme] with its top left at the origin.
  final painter = TextPainter();

  /// Where [painter] draws in the box, as of the last layout.
  Offset origin = Offset.zero;

  /// The distance from the top of [painter] to its alphabetic baseline.
  double baseline = 0;

  /// The ink bounds in [painter]'s space, or its whole box until they are measured.
  Rect get ink {
    final bounds = _inkBounds ??= GlyphInk.boundsOf(grapheme, _style!);
    return bounds == null ? Offset.zero & painter.size : bounds.shift(Offset(0, baseline));
  }

  TextStyle? _style;
  Rect? _inkBounds;

  /// Running arrivals and departures, the earliest first.
  final effects = <GlyphEffect>[];

  /// Running slides towards the glyph's place.
  final shifts = <_Shift>[];

  bool get isAnimating => effects.isNotEmpty || shifts.isNotEmpty;

  /// Drops the effects and slides that have ended at [time].
  void prune(Duration time) {
    effects.removeWhere((effect) => effect.isSettledAt(time));
    shifts.removeWhere((shift) => shift.isSettledAt(time));
  }

  void layout(TextStyle style, TextDirection textDirection) {
    if (style != _style) _inkBounds = null;
    _style = style;
    painter
      ..text = TextSpan(text: grapheme, style: style)
      ..textDirection = textDirection
      ..layout();
    baseline = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  }

  void dispose() => painter.dispose();
}

/// A glyph of an earlier text, drawn from a fixed `origin` in the space of the closest ancestor
/// layer until its departure, always its latest effect, ends.
typedef _DepartingGlyph = ({_Glyph glyph, Offset origin});

/// A slide that starts at [delta] from a glyph's place and springs to zero.
class _Shift {
  new(this.delta, this.start, NumericTextTransition transition)
    : _simulation = SpringSimulation(transition.layoutSpring, 1, 0, 0);

  final Offset delta;
  final Duration start;
  final SpringSimulation _simulation;

  double _seconds(Duration time) => (time - start).inMicroseconds / Duration.microsecondsPerSecond;

  Offset offsetAt(Duration time) => delta * _simulation.x(_seconds(time));

  bool isSettledAt(Duration time) => _simulation.isDone(_seconds(time));
}
