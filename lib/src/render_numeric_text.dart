import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'glyph_context.dart';
import 'glyph_effect.dart';
import 'glyph_ink.dart';
import 'numeric_text_direction.dart';
import 'numeric_text_transition.dart';
import 'style_mix.dart';
import 'text_layer.dart';
import 'transition_plan.dart';

/// Lays out one line of text and animates each change glyph by glyph.
///
/// Departing glyphs stay where they were drawn, also when the box itself moves. Glyphs that stay
/// slide from their old to their new place. A change that arrives while another is still running
/// adds to it: nothing that is in flight is cut short.
///
/// Departing glyphs keep the style they had and arriving glyphs take the current one. Glyphs that
/// stay take a new style at once, or blend into it when [NumericTextTransition.animateStyle] is on.
///
/// The box takes the size of the text at once, or eases into it when
/// [NumericTextTransition.animateSize] is on. Where the box is wider or narrower than the text,
/// [textAlign] places the text.
class RenderNumericText extends RenderBox {
  /// A box showing [text] in [style].
  new({
    required String text,
    required TextStyle style,
    required TextDirection textDirection,
    required TextScaler textScaler,
    required this._textAlign,
    required this.direction,
    required this._transition,
    required TickerProvider vsync,
    this._semanticsLabel,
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

  /// Running eases of the box from the sizes of earlier texts, with their offsets from the current
  /// text's size.
  final _resizes = <_Shift>[];

  /// Whether the next layout eases the box from the size of the text laid out before.
  var _resizeOnLayout = false;

  /// The size of the text as of the last layout.
  Size? _laidOutTextSize;

  /// Where the text starts in the box, as of the last layout.
  Offset _textOffset = .zero;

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
    _prefetchInk();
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
    markNeedsLayout();
    markNeedsSemanticsUpdate();
  }

  /// How the text sits in the box where the box is wider or narrower than the text.
  TextAlign get textAlign => _textAlign;
  TextAlign _textAlign;
  set textAlign(TextAlign value) {
    if (value == _textAlign) return;
    _textAlign = value;
    markNeedsLayout();
  }

  /// The label for accessibility, or null to read [text].
  String? get semanticsLabel => _semanticsLabel;
  String? _semanticsLabel;
  set semanticsLabel(String? value) {
    if (value == _semanticsLabel) return;
    _semanticsLabel = value;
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
      _stay(glyph, position);
    }
    for (final cue in plan.departures) {
      final glyph = _glyphs[cue.index];
      final departure = GlyphDeparture(start: _time + cue.delay, direction: direction);
      glyph.effects.add(departure);
      _unplacedGlyphs.remove(glyph);
      _departing.add((glyph: glyph, origin: position + glyph.origin, departure: departure));
    }
    for (final cue in plan.arrivals) {
      next[cue.index] = _Glyph(graphemes[cue.index])
        ..effects.add(GlyphArrival(start: _time + cue.delay, direction: direction));
    }
    _glyphs = next.cast();
    _resizeOnLayout = _transition.animateSize;
    if (!_ticker.isActive) _ticker.start();
  }

  /// Lets the glyphs that stay blend into the new style, when the transition animates styles.
  void _restyle() {
    if (_transition.animateStyle && attached && hasSize) {
      final position = _positionInLayerOwner();
      for (final glyph in _glyphs.where((glyph) => glyph.hasLayout)) {
        glyph.blend = _StyleBlend(glyph.styleAt(_time), _time, _transition);
        _stay(glyph, position);
      }
      _resizeOnLayout = _transition.animateSize;
      if (!_ticker.isActive) _ticker.start();
    }
    markNeedsLayout();
  }

  /// Lets [glyph] stay through a change: it lets go of its running effects and slides from where
  /// it is, with the box at [position], to its new place.
  void _stay(_Glyph glyph, Offset position) {
    for (final effect in glyph.effects) {
      effect.release(_time);
    }
    _unplacedGlyphs.putIfAbsent(glyph, () => (from: position + glyph.origin, start: _time));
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
    _resizes.clear();
    _resizeOnLayout = false;
    for (final glyph in _glyphs) {
      glyph.effects.clear();
      glyph.shifts.clear();
      glyph.blend = null;
    }
  }

  void _tick(Duration elapsed) {
    _time = elapsed;
    _departing.removeWhere((departing) {
      final gone = departing.departure.isSettledAt(elapsed, _transition);
      if (gone) departing.glyph.dispose();
      return gone;
    });
    if (_resizes.isNotEmpty) {
      _resizes.removeWhere((resize) => resize.isSettledAt(elapsed));
      markNeedsLayout();
    }
    var running = _departing.isNotEmpty || _unplacedGlyphs.isNotEmpty || _resizes.isNotEmpty;
    for (final glyph in _glyphs) {
      glyph.prune(elapsed, _transition);
      running = running || glyph.isAnimating;
    }
    if (!running) _settle();
    markNeedsPaint();
  }

  /// Measures the ink of the current glyphs, so that they find it ready when they animate.
  void _prefetchInk() => _measureInk(glyphContextsOf(_text.characters.toList()), _glyphStyle);

  void _measureInk(Iterable<GlyphContext> glyphs, TextStyle style) {
    unawaited(
      GlyphInk.measure(glyphs, style).then((_) {
        if (attached && _ticker.isActive) markNeedsPaint();
      }),
    );
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _prefetchInk();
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
  double computeMinIntrinsicWidth(double height) => _shownSize.width;

  @override
  double computeMaxIntrinsicWidth(double height) => _shownSize.width;

  @override
  double computeMinIntrinsicHeight(double width) => _shownSize.height;

  @override
  double computeMaxIntrinsicHeight(double width) => _shownSize.height;

  @override
  double computeDistanceToActualBaseline(TextBaseline baseline) {
    return _textOffset.dy + _textPainter.computeDistanceToActualBaseline(baseline);
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    return constraints.constrain(_shownSize);
  }

  @override
  double computeDryBaseline(covariant BoxConstraints constraints, TextBaseline baseline) {
    final shown = _shownSize;
    final textOffset = _textOffsetIn(constraints.constrain(shown), shown);
    return textOffset.dy + _textPainter.computeDistanceToActualBaseline(baseline);
  }

  /// The size the box shows now: the text's size, eased from the sizes of earlier texts.
  Size get _shownSize {
    final textSize = (_textPainter..layout()).size;
    final shown = _resizes.fold(textSize, (size, resize) => size + resize.offsetAt(_time));
    final from = _laidOutTextSize;
    return _resizeOnLayout && from != null ? shown + _difference(from, textSize) : shown;
  }

  static Offset _difference(Size a, Size b) => Offset(a.width - b.width, a.height - b.height);

  /// Where the text starts in a box of [size] that shows [shown]: placed by [textAlign] across,
  /// and centered in the eased height.
  Offset _textOffsetIn(Size size, Size shown) {
    final textSize = _textPainter.size;
    final ltr = textDirection == .ltr;
    final across = switch (_textAlign) {
      .left => 0.0,
      .right => 1.0,
      .center => 0.5,
      .start || .justify => ltr ? 0.0 : 1.0,
      .end => ltr ? 1.0 : 0.0,
    };
    return Offset((size.width - textSize.width) * across, (shown.height - textSize.height) / 2);
  }

  @override
  void performLayout() {
    final shown = _shownSize;
    final textSize = _textPainter.size;
    if (_laidOutTextSize case final from? when _resizeOnLayout && from != textSize) {
      _resizes.add(_Shift(_difference(from, textSize), _time, _transition));
    }
    _resizeOnLayout = false;
    _laidOutTextSize = textSize;
    size = constraints.constrain(shown);
    _textOffset = _textOffsetIn(size, shown);
    final baseline = _textPainter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final glyphStyle = _glyphStyle;
    final contexts = glyphContextsOf([for (final glyph in _glyphs) glyph.grapheme]);
    var offset = 0;
    for (final (index, glyph) in _glyphs.indexed) {
      final end = offset + glyph.grapheme.length;
      final boxes = _textPainter.getBoxesForSelection(
        TextSelection(baseOffset: offset, extentOffset: end),
      );
      glyph.layout(contexts[index], glyphStyle, _textPainter.textDirection!);
      final left = boxes.isEmpty
          ? glyph.origin.dx
          : boxes.map((box) => box.left).reduce((a, b) => a < b ? a : b);
      glyph.origin = _textOffset + Offset(left, baseline);
      offset = end;
    }
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  bool hitTestSelf(Offset position) => true;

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
      _textPainter.paint(context.canvas, offset + _textOffset);
      return;
    }
    final position = _positionInLayerOwner();
    for (final MapEntry(key: glyph, value: move) in _unplacedGlyphs.entries) {
      glyph.shifts.add(_Shift(move.from - (position + glyph.origin), move.start, _transition));
    }
    _unplacedGlyphs.clear();
    final placed = [
      for (final (:glyph, :origin, departure: _) in _departing) (glyph, offset + origin - position),
      for (final glyph in _glyphs) (glyph, offset + glyph.origin),
    ];
    for (final (glyph, _) in placed) {
      glyph.prepare(_time);
      if (glyph.effects.isNotEmpty && !glyph.isInkMeasured) {
        _measureInk([glyph.context], glyph.style);
      }
    }
    final pixels = _verticalPixelScale();
    for (final layer in TextLayer.values) {
      for (final (glyph, origin) in placed) {
        if (glyph.paints(layer)) _paintGlyph(context.canvas, glyph, origin, layer, pixels);
      }
    }
  }

  /// Device pixels per logical pixel down the screen, or null when the box is rotated or skewed on
  /// the screen.
  double? _verticalPixelScale() {
    final transform = getTransformTo(null);
    if (transform.entry(0, 1) != 0 || transform.entry(1, 0) != 0) return null;
    return transform.entry(1, 1).abs();
  }

  /// Paints [layer] of [glyph], whose place is [origin], with [pixels] device pixels per logical
  /// pixel down the screen.
  void _paintGlyph(Canvas canvas, _Glyph glyph, Offset origin, TextLayer layer, double? pixels) {
    final ink = glyph.ink;
    final center = ink.center;
    final appearances = [
      for (final effect in glyph.effects.reversed)
        effect.appearanceAt(_time, ink.height, _transition),
    ];
    if (appearances.any((appearance) => appearance.opacity < _transparent)) return;
    final shifted = glyph.shifts.fold(origin, (origin, shift) => origin + shift.offsetAt(_time));
    final drop = shifted.dy - origin.dy + _originDrop(appearances, center);
    final saveCount = canvas.getSaveCount();
    canvas
      ..save()
      ..translate(shifted.dx, shifted.dy + _towardWholePixels(drop, pixels));
    for (final appearance in appearances) {
      canvas
        ..translate(center.dx, center.dy + appearance.dy)
        ..scale(appearance.scale)
        ..translate(-center.dx, -center.dy);
      final blurs = appearance.sigma * appearance.scale >= _minSigma;
      if (appearance.opacity < _opaque || blurs) {
        canvas.saveLayer(
          glyph.boundsOf(layer).inflate(3 * appearance.sigma + 1),
          Paint()
            ..color = Color.fromRGBO(0, 0, 0, appearance.opacity)
            ..imageFilter = blurs
                ? ui.ImageFilter.blur(sigmaX: appearance.sigma, sigmaY: appearance.sigma)
                : null,
        );
      }
    }
    glyph.paint(canvas, layer);
    canvas.restoreToCount(saveCount);
  }

  /// How far [appearances], drawn one inside the other, move a glyph's origin down, for a glyph
  /// whose ink is centered on [center].
  static double _originDrop(List<GlyphAppearance> appearances, Offset center) {
    return appearances.reversed.fold(
      0,
      (drop, appearance) => center.dy + appearance.dy + (drop - center.dy) * appearance.scale,
    );
  }

  /// How far to move a glyph that is [drop] logical pixels below its place, so that it is a whole
  /// number of device pixels from its place, rounding towards it. Text is drawn on whole device
  /// pixels vertically, so a glyph less than a pixel from its place would otherwise hop between
  /// two pixel rows while it settles.
  static double _towardWholePixels(double drop, double? pixels) {
    if (pixels == null || pixels == 0) return 0;
    final devicePixels = drop * pixels;
    return (devicePixels.truncateToDouble() - devicePixels) / pixels;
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
      ..label = _semanticsLabel ?? _text
      ..textDirection = textDirection;
  }
}

/// One grapheme, drawn on its own so that it can animate on its own, in the shape it has between
/// its neighbours. It paints each [TextLayer] of its style on its own, so that a line of glyphs can
/// paint every shadow before any glyph, like a line of text does.
class _Glyph {
  new(this.grapheme);

  final String grapheme;

  /// The grapheme with its neighbours, as of the last layout.
  GlyphContext get context => _context ?? (before: '', grapheme: grapheme, after: '');
  GlyphContext? _context;

  /// A painter for each layer the glyph paints, whose text also holds the hidden neighbours.
  final _painters = <TextLayer, TextPainter>{};
  TextDirection _textDirection = .ltr;
  TextStyle? _painterStyle;

  /// How much larger than [style] the glyph draws, while it blends into a style of another size.
  double _scale = 1;

  /// The box of the grapheme in its painters.
  Rect _painterBox = Rect.zero;

  /// Where the glyph's advance starts on the alphabetic baseline, in the box, as of the last
  /// layout.
  Offset origin = Offset.zero;

  /// The style of the last layout.
  TextStyle get style => _style!;
  TextStyle? _style;

  bool get hasLayout => _style != null;

  /// The ink bounds relative to the origin, or the glyph's whole box until they are measured.
  Rect get ink => _measuredInk ?? _box;

  /// The glyph's box on the line, relative to the origin.
  Rect get _box => _painterBox.shift(-_painterOrigin);

  /// What [layer] covers, relative to the origin, in the style of the last [prepare].
  Rect boundsOf(TextLayer layer) {
    final style = _painterStyle!;
    return switch (layer) {
      .glyphs => ink,
      .background => _box,
      .shadows => [
        for (final shadow in style.shadows ?? const <Shadow>[])
          ink.shift(shadow.offset).inflate(3 * shadow.blurSigma),
      ].fold(ink, (all, bounds) => all.expandToInclude(bounds)),
      // Room for decorations that reach a little past the line box, like an overline.
      .decorations => _box.inflate((style.fontSize ?? kDefaultFontSize) / 4),
    };
  }

  bool get isInkMeasured => _measuredInk != null;

  Rect? get _measuredInk => _inkBounds ??= GlyphInk.boundsOf(context, style);
  Rect? _inkBounds;

  /// Running arrivals and departures, the earliest first.
  final effects = <GlyphEffect>[];

  /// Running slides towards the glyph's place.
  final shifts = <_Shift>[];

  /// The running blend from an earlier style into [style].
  _StyleBlend? blend;

  bool get isAnimating => effects.isNotEmpty || shifts.isNotEmpty || blend != null;

  /// Drops the effects, slides and blend that have ended at [time].
  void prune(Duration time, NumericTextTransition transition) {
    effects.removeWhere((effect) => effect.isSettledAt(time, transition));
    shifts.removeWhere((shift) => shift.isSettledAt(time));
    if (blend?.isSettledAt(time) ?? false) blend = null;
  }

  /// The style the glyph shows at [time].
  TextStyle styleAt(Duration time) => blend?.styleAt(time, style) ?? style;

  /// Lays the glyph out in the style it shows at [time], ready for [paint].
  ///
  /// A size in between two styles is drawn scaled from the size of [style], because laying out
  /// in between sizes moves the baseline in whole pixels.
  void prepare(Duration time) {
    final shown = styleAt(time);
    final size = style.fontSize ?? kDefaultFontSize;
    _layoutPainters(shown.copyWith(fontSize: size));
    _scale = (shown.fontSize ?? kDefaultFontSize) / size;
  }

  /// Whether the style of the last [prepare] paints [layer].
  bool paints(TextLayer layer) => _painters.containsKey(layer);

  /// Paints [layer] of [grapheme], with its origin at the canvas origin.
  void paint(Canvas canvas, TextLayer layer) {
    canvas.scale(_scale);
    _painters[layer]!.paint(canvas, -_painterOrigin);
  }

  void layout(GlyphContext context, TextStyle style, TextDirection textDirection) {
    if (style != _style || context != _context) _inkBounds = null;
    _context = context;
    _style = style;
    _textDirection = textDirection;
    _layoutPainters(style, force: true);
  }

  /// Where the glyph's advance starts on the alphabetic baseline in its painters.
  Offset get _painterOrigin => Offset(
    _painterBox.left,
    _painters[TextLayer.glyphs]!.computeDistanceToActualBaseline(TextBaseline.alphabetic),
  );

  void _layoutPainters(TextStyle style, {bool force = false}) {
    if (!force && style == _painterStyle) return;
    _painterStyle = style;
    final layers = TextLayer.of(style);
    _painters.removeWhere((layer, painter) {
      final unused = !layers.contains(layer);
      if (unused) painter.dispose();
      return unused;
    });
    for (final layer in layers) {
      _painters.putIfAbsent(layer, TextPainter.new)
        ..textDirection = _textDirection
        ..text = context.spanIn(layer.isolate(style))
        ..layout();
    }
    final glyphs = _painters[TextLayer.glyphs]!;
    _painterBox =
        glyphs
            .getBoxesForSelection(context.selection)
            .map((box) => box.toRect())
            .fold<Rect?>(null, (all, box) => all?.expandToInclude(box) ?? box) ??
        Offset.zero & glyphs.size;
  }

  void dispose() {
    for (final painter in _painters.values) {
      painter.dispose();
    }
  }
}

/// A glyph of an earlier text, drawn from a fixed `origin` in the space of the closest ancestor
/// layer until its `departure` ends. Effects it still had from before, such as an arrival that
/// started late, end with it.
typedef _DepartingGlyph = ({_Glyph glyph, Offset origin, GlyphDeparture departure});

/// A layout change of a glyph that stays, springing on the transition's layout spring from all of
/// the change left to do at [start] to none.
sealed class _LayoutMotion {
  new(this.start, NumericTextTransition transition)
    : _simulation = SpringSimulation(transition.layoutSpring, 1, 0, 0);

  final Duration start;
  final SpringSimulation _simulation;

  double _seconds(Duration time) => (time - start).inMicroseconds / Duration.microsecondsPerSecond;

  /// The part of the change left to do at [time], from 1 at [start] to 0.
  double remainingAt(Duration time) => _simulation.x(_seconds(time));

  bool isSettledAt(Duration time) => _simulation.isDone(_seconds(time));
}

/// A move that starts [delta] away from where it ends: a glyph sliding to its place, or the box
/// easing to the size of its text.
final class _Shift extends _LayoutMotion {
  new(this.delta, super.start, super.transition);

  final Offset delta;

  Offset offsetAt(Duration time) => delta * remainingAt(time);
}

/// A blend that starts in style [from].
final class _StyleBlend extends _LayoutMotion {
  new(this.from, super.start, super.transition);

  final TextStyle from;

  TextStyle styleAt(Duration time, TextStyle to) => mixTextStyles(to, from, remainingAt(time));
}
