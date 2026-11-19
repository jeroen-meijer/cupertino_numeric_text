import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart' show AnimatedDefaultTextStyle;

import 'cupertino_numeric_text.dart';

/// {@template numeric_text_transition}
/// How a [CupertinoNumericText] animates a change.
///
/// The defaults reproduce iOS 26. Each field mirrors a parameter of SwiftUI's numeric text content
/// transition, so changing one has the effect the same change has on iOS.
/// {@endtemplate}
@immutable
class const NumericTextTransition({
  /// The scale of a glyph when it starts arriving and when it finishes departing.
  final double scale = defaultScale,

  /// How blurred a glyph is when it starts arriving and when it finishes departing.
  final NumericTextBlur blur = const .relative(defaultRelativeBlur),

  /// How far a glyph travels while arriving or departing, as a fraction of the glyph's own ink
  /// height.
  final double offset = defaultOffset,

  /// The pause between consecutive changing glyphs, as a fraction of [baseDuration].
  ///
  /// The cascade is capped so that the last glyph starts at most a fifth of [baseDuration] after
  /// the first, however many glyphs change.
  final double delay = defaultDelay,

  /// Whether the cascade runs right to left instead of left to right.
  final bool reversed = false,

  /// The motion of glyphs that stay but move because the text around them changed width.
  ///
  /// This is the part of the animation that SwiftUI takes from the surrounding `withAnimation`.
  /// The default matches SwiftUI's default animation.
  final SpringDescription layoutSpring = defaultLayoutSpring,

  /// Whether a new style blends in on [layoutSpring], the way iOS animates a style change made in
  /// the same `withAnimation` as the text.
  ///
  /// Glyphs that stay then change size, weight and color gradually, with colors mixed in the Oklab
  /// color space. Arriving glyphs come in with the new style and departing glyphs keep the old one,
  /// with or without this.
  ///
  /// Off by default: a new style applies at once, so that a style animated from outside, for
  /// example by an [AnimatedDefaultTextStyle], shows exactly as given.
  final bool animateStyle = false,

  /// Whether the widget's own size eases from the old text to the new one on [layoutSpring], the
  /// way a SwiftUI view resizes inside `withAnimation`.
  ///
  /// Widgets next to the text then move out of the way smoothly instead of jumping. The text keeps
  /// the place it ends up in while the box eases, as long as [CupertinoNumericText.textAlign]
  /// matches the edge of the widget that stays put: start in a row that starts with the text,
  /// center in a centered row, end when the widget grows towards its start.
  ///
  /// The size follows text changes, and style changes when [animateStyle] is on. Off by default:
  /// the widget takes the size of a new text at once.
  final bool animateSize = false,
}) with Diagnosticable {
  /// {@macro numeric_text_transition}
  this
    : assert(scale >= 0, 'scale must not be negative'),
      assert(offset >= 0, 'offset must not be negative'),
      assert(delay >= 0, 'delay must not be negative');

  /// The scale iOS uses for arriving and departing glyphs.
  static const double defaultScale = 51 / 128;

  /// The blur iOS uses, as a fraction of the glyph's ink height.
  static const double defaultRelativeBlur = 32 / 128;

  /// The travel iOS uses, as a fraction of the glyph's ink height.
  static const double defaultOffset = 19 / 32;

  /// The cascade delay iOS uses.
  static const double defaultDelay = 38 / 255;

  /// SwiftUI's default animation: a 0.5 second spring without bounce.
  static const defaultLayoutSpring = SpringDescription(
    mass: 1,
    stiffness: 157.91367041742973,
    damping: 25.132741228718345,
  );

  /// The time one glyph takes to arrive or depart. The cascade delay is measured in this unit.
  static const baseDuration = Duration(milliseconds: 800);

  /// A copy with the given fields replaced.
  NumericTextTransition copyWith({
    double? scale,
    NumericTextBlur? blur,
    double? offset,
    double? delay,
    bool? reversed,
    SpringDescription? layoutSpring,
    bool? animateStyle,
    bool? animateSize,
  }) {
    return NumericTextTransition(
      scale: scale ?? this.scale,
      blur: blur ?? this.blur,
      offset: offset ?? this.offset,
      delay: delay ?? this.delay,
      reversed: reversed ?? this.reversed,
      layoutSpring: layoutSpring ?? this.layoutSpring,
      animateStyle: animateStyle ?? this.animateStyle,
      animateSize: animateSize ?? this.animateSize,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('scale', scale, defaultValue: defaultScale))
      ..add(
        DiagnosticsProperty(
          'blur',
          blur,
          defaultValue: const NumericTextBlur.relative(defaultRelativeBlur),
        ),
      )
      ..add(DoubleProperty('offset', offset, defaultValue: defaultOffset))
      ..add(DoubleProperty('delay', delay, defaultValue: defaultDelay))
      ..add(FlagProperty('reversed', value: reversed, ifTrue: 'reversed'))
      ..add(
        DiagnosticsProperty('layoutSpring', layoutSpring, defaultValue: defaultLayoutSpring),
      )
      ..add(FlagProperty('animateStyle', value: animateStyle, ifTrue: 'animates style'))
      ..add(FlagProperty('animateSize', value: animateSize, ifTrue: 'animates size'));
  }

  @override
  bool operator ==(Object other) {
    return other is NumericTextTransition &&
        other.scale == scale &&
        other.blur == blur &&
        other.offset == offset &&
        other.delay == delay &&
        other.reversed == reversed &&
        other.layoutSpring.mass == layoutSpring.mass &&
        other.layoutSpring.stiffness == layoutSpring.stiffness &&
        other.layoutSpring.damping == layoutSpring.damping &&
        other.animateStyle == animateStyle &&
        other.animateSize == animateSize;
  }

  @override
  int get hashCode => Object.hash(
    scale,
    blur,
    offset,
    delay,
    reversed,
    layoutSpring.mass,
    layoutSpring.stiffness,
    layoutSpring.damping,
    animateStyle,
    animateSize,
  );
}

/// The blur of a glyph while it arrives or departs.
@immutable
sealed class NumericTextBlur {
  const new _();

  /// A blur that grows with the glyph: [fraction] of the glyph's ink height.
  const factory relative(double fraction) = _RelativeBlur;

  /// A blur with a fixed [radius] in logical pixels, whatever the glyph's size.
  ///
  /// As with SwiftUI's blur radius, [radius] is the standard deviation of the Gaussian.
  const factory radius(double radius) = _RadiusBlur;

  /// No blur.
  static const none = NumericTextBlur.radius(0);

  /// The Gaussian standard deviation at full blur, in the glyph's own unscaled space.
  double resolveSigma(double inkHeight);
}

final class const _RelativeBlur(final double fraction) extends NumericTextBlur {
  this : super._();

  @override
  double resolveSigma(double inkHeight) => fraction * inkHeight;

  @override
  String toString() => 'NumericTextBlur.relative($fraction)';

  @override
  bool operator ==(Object other) => other is _RelativeBlur && other.fraction == fraction;

  @override
  int get hashCode => fraction.hashCode;
}

final class const _RadiusBlur(final double radius) extends NumericTextBlur {
  this : super._();

  @override
  double resolveSigma(double inkHeight) => radius;

  @override
  String toString() => 'NumericTextBlur.radius($radius)';

  @override
  bool operator ==(Object other) => other is _RadiusBlur && other.radius == radius;

  @override
  int get hashCode => radius.hashCode;
}
