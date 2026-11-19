import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'numeric_text_direction.dart';
import 'numeric_text_transition.dart';
import 'render_numeric_text.dart';

/// {@template cupertino_numeric_text}
/// A line of text that animates each change the way iOS animates numeric text.
///
/// When the text changes, the characters it shares with the old text at its start and end stay
/// and slide to their new places. Every other character leaves while a new one arrives: blurred,
/// scaled down and sliding vertically, one after another from left to right.
///
/// Changes animate from wherever the previous change is, so the text can change on every frame.
/// Like on iOS, changes also animate when the platform asks to reduce motion.
///
/// ```dart
/// CupertinoNumericText.value(
///   count,
///   format: (value) => '$value items',
///   style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold),
/// )
/// ```
/// {@endtemplate}
class CupertinoNumericText extends StatefulWidget {
  /// {@macro cupertino_numeric_text}
  ///
  /// Changing glyphs travel in [direction].
  const new(
    this.text, {
    super.key,
    NumericTextDirection this.direction = .up,
    this.style,
    this.textAlign,
    this.semanticsLabel,
    this.transition = const NumericTextTransition(),
  }) : value = null;

  /// {@macro cupertino_numeric_text}
  ///
  /// Shows [value] as [format] writes it, or as [num.toString] does without [format]. Changing
  /// glyphs travel up when the value grows and down when it shrinks.
  new value(
    num this.value, {
    super.key,
    String Function(num value)? format,
    this.style,
    this.textAlign,
    this.semanticsLabel,
    this.transition = const NumericTextTransition(),
  }) : text = format?.call(value) ?? value.toString(),
       direction = null;

  /// The text to show.
  final String text;

  /// The number [text] shows, when the direction of a change follows it.
  final num? value;

  /// Which way changing glyphs travel, or null when the direction follows [value].
  final NumericTextDirection? direction;

  /// The style of the text, merged with the closest [DefaultTextStyle].
  ///
  /// A new style does not interrupt a running change. Glyphs that stay take the new style, departing
  /// glyphs keep the old one and arriving glyphs come in with the new one. The new style applies at
  /// once, so you can animate it yourself, for example with an [AnimatedDefaultTextStyle]. To blend
  /// it in the way iOS does, turn on [NumericTextTransition.animateStyle].
  final TextStyle? style;

  /// Where the text sits when the widget is wider or narrower than the text, or the closest
  /// [DefaultTextStyle]'s alignment when null.
  ///
  /// The widget is wider when its parent makes it so, and wider or narrower while it eases to a new
  /// size with [NumericTextTransition.animateSize].
  final TextAlign? textAlign;

  /// What accessibility reads instead of [text], for example "12 euros 99" for "€ 12,99".
  final String? semanticsLabel;

  /// How changes animate.
  final NumericTextTransition transition;

  @override
  State<CupertinoNumericText> createState() => _CupertinoNumericTextState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(StringProperty('text', text))
      ..add(DiagnosticsProperty<num>('value', value, defaultValue: null))
      ..add(EnumProperty<NumericTextDirection>('direction', direction, defaultValue: null))
      ..add(EnumProperty<TextAlign>('textAlign', textAlign, defaultValue: null))
      ..add(StringProperty('semanticsLabel', semanticsLabel, defaultValue: null))
      ..add(
        DiagnosticsProperty('transition', transition, defaultValue: const NumericTextTransition()),
      );
    style?.debugFillProperties(properties);
  }
}

class _CupertinoNumericTextState extends State<CupertinoNumericText>
    with SingleTickerProviderStateMixin {
  late NumericTextDirection _direction = widget.direction ?? .up;

  @override
  void didUpdateWidget(CupertinoNumericText oldWidget) {
    super.didUpdateWidget(oldWidget);
    final (value, previous) = (widget.value, oldWidget.value);
    _direction =
        widget.direction ?? (value != null && previous != null && value < previous ? .down : .up);
  }

  @override
  Widget build(BuildContext context) {
    var style = DefaultTextStyle.of(context).style.merge(widget.style);
    if (MediaQuery.boldTextOf(context)) style = style.merge(const TextStyle(fontWeight: .bold));
    return _NumericText(
      text: widget.text,
      style: style,
      textAlign: widget.textAlign ?? DefaultTextStyle.of(context).textAlign ?? .start,
      semanticsLabel: widget.semanticsLabel,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      direction: _direction,
      transition: widget.transition,
      vsync: this,
    );
  }
}

class const _NumericText({
  required final String text,
  required final TextStyle style,
  required final TextAlign textAlign,
  required final String? semanticsLabel,
  required final TextDirection textDirection,
  required final TextScaler textScaler,
  required final NumericTextDirection direction,
  required final NumericTextTransition transition,
  required final TickerProvider vsync,
}) extends LeafRenderObjectWidget {
  @override
  RenderNumericText createRenderObject(BuildContext context) {
    return RenderNumericText(
      text: text,
      style: style,
      textDirection: textDirection,
      textScaler: textScaler,
      textAlign: textAlign,
      semanticsLabel: semanticsLabel,
      direction: direction,
      transition: transition,
      vsync: vsync,
    );
  }

  @override
  void updateRenderObject(BuildContext context, RenderNumericText renderObject) {
    renderObject
      // A text change takes the direction and transition it arrives with. A style change comes
      // after it, so that it reaches only the glyphs that stay.
      ..direction = direction
      ..transition = transition
      ..vsync = vsync
      ..text = text
      ..style = style
      ..textDirection = textDirection
      ..textScaler = textScaler
      ..textAlign = textAlign
      ..semanticsLabel = semanticsLabel;
  }
}
