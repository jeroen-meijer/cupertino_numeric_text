# cupertino_numeric_text

[![pub.dev](https://img.shields.io/pub/v/cupertino_numeric_text.svg)](https://pub.dev/packages/cupertino_numeric_text)

> **AI-generated:** This package was fully coded by AI.

A Flutter text widget that animates changes the way iOS animates numeric text (SwiftUI's `.contentTransition(.numericText())`). Characters that change blur, shrink and slide out while their replacements slide in, one after another. Characters that stay slide to their new place.

![A number counting from 8 to 11 and back, each new digit sliding in][counter-demo]

## Matches iOS

![iOS on the left, this package on the right][comparison-demo]

The left half is iOS 26.5, rendered frame by frame from SwiftUI's own renderer. The right half is this package, drawn with the same font.

## Installation

```bash
flutter pub add cupertino_numeric_text
```

## Usage

Show a number. Changing glyphs go up when the value grows and down when it shrinks:

```dart
CupertinoNumericText.value(
  count,
  style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold),
)
```

Format it however you like. The formatter gets the number:

![A price changing from 12,99 to 1.299,00 euros][price-demo]

```dart
CupertinoNumericText.value(
  price,
  format: NumberFormat.simpleCurrency(locale: 'nl_NL').format,
)
```

Or show any text and say which way changes travel:

```dart
CupertinoNumericText('12:05', direction: .down)
```

The text can change on every frame. A change that comes in while the previous one is still running starts from wherever that one is, the way iOS does it.

![A stopwatch counting tenths of a second, then resetting to zero][stopwatch-demo]

For a counter or a timer, use tabular figures so that every digit is equally wide and the text keeps its width (SwiftUI's `.monospacedDigit()`):

```dart
CupertinoNumericText.value(
  seconds,
  style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
)
```

Like `Text`, the widget takes a `textAlign` for when it is wider than its text, and a `semanticsLabel` for screen readers.

## Fonts

`CupertinoNumericText` inherits the surrounding `DefaultTextStyle`, including its font family. It does not choose a font itself. Pass a `TextStyle` to override the inherited style:

```dart
CupertinoNumericText.value(
  count,
  style: const TextStyle(fontFamily: 'MyFont', fontSize: 34),
)
```

Declare custom font files in your app's `pubspec.yaml`. When using `google_fonts`, pass its complete style, such as `GoogleFonts.spaceGrotesk(fontSize: 34, fontWeight: FontWeight.bold)`, so the package loads the matching font weight.

## Changing the size

By default the widget takes the size of a new text at once. The glyphs still move smoothly, but widgets next to it jump. Turn on `animateSize` to ease the widget's own size on the same spring as the glyphs, so its neighbours move out of the way like they do in a SwiftUI `withAnimation`:

![Two item counts in pills. The top pill jumps to its new width and the bottom one eases][size-demo]

```dart
Row(
  mainAxisAlignment: .center,
  children: [
    const Icon(CupertinoIcons.bag),
    CupertinoNumericText.value(
      count,
      textAlign: .center,
      transition: const NumericTextTransition(animateSize: true),
    ),
    const Text('items'),
  ],
)
```

Set `textAlign` to the edge of the widget that stays put: `.start` when the widget grows away from its start, `.center` in a centered row, `.end` when it grows towards its start. The glyphs then land exactly where they end up while the box eases.

## Changing the style

A new style (color, weight, size) applies at once and does not stop a running change. Glyphs that are leaving keep the old style, and glyphs that arrive use the new one. Animate the style yourself if you want it to ease, for example with `AnimatedDefaultTextStyle`:

```dart
AnimatedDefaultTextStyle(
  style: DefaultTextStyle.of(context).style.merge(TextStyle(color: rose ? green : red)),
  duration: const Duration(milliseconds: 300),
  child: CupertinoNumericText.value(price),
)
```

To match iOS exactly, where a style that changes inside `withAnimation` eases on the same spring as the glyphs that slide, turn on `animateStyle`. Colors then blend in Oklab, like iOS:

![A percentage changing from green +2.41% to red -1.07%, its color blending][style-demo]

```dart
CupertinoNumericText.value(
  price,
  style: TextStyle(color: rose ? green : red),
  transition: const NumericTextTransition(animateStyle: true),
)
```

## Tuning

`NumericTextTransition` holds the same parameters as SwiftUI's numeric text transition. Its defaults are the iOS 26 values.

![1234 changing to 5678 with the default transition, reversed, without blur and without delay][knobs-demo]

| Field | Default | What it does |
| --- | --- | --- |
| `scale` | 0.398 | Scale of a glyph when it starts arriving and when it finishes departing |
| `blur` | `.relative(0.25)` | Blur at that moment, as a fraction of the glyph's ink height, or a fixed radius with `.radius(r)` |
| `offset` | 0.594 | How far a glyph travels, as a fraction of its ink height |
| `delay` | 0.149 | Pause between consecutive changing glyphs, as a fraction of 0.8 s. The whole cascade never spans more than 0.16 s |
| `reversed` | false | Run the cascade right to left |
| `layoutSpring` | SwiftUI's default animation | How glyphs that stay slide to their new place |
| `animateStyle` | false | Blend a new style on `layoutSpring`, the way iOS does when the style changes in the same animation |
| `animateSize` | false | Ease the widget's size on `layoutSpring`, so neighbours move smoothly like in a SwiftUI `withAnimation` |

Turn on `animateStyle` and `animateSize` together to get everything a SwiftUI `withAnimation` around the change does.

```dart
CupertinoNumericText.value(
  count,
  transition: const NumericTextTransition(reversed: true, blur: NumericTextBlur.none),
)
```

## Notes

- One line of text.
- The look depends on the font. On iOS, Flutter's default Cupertino font is SF, which is what SwiftUI uses. With another font, the motion is the same but the glyphs are not.
- Like iOS 26, changes also animate when the platform asks to reduce motion.
- The widget paints into its own layer, so an animating number does not repaint its surroundings. Offscreen layers are used only while a glyph is visibly blurred or translucent, under half a second per changing glyph.
- `layoutSpring` takes springs, which covers SwiftUI's default animation and its spring presets. Linear or curve-based timing for glyphs that stay is not supported.

## Example

[`example/`](example/) has a counter, a price, a stopwatch, a number that changes color, a number between other widgets and a playground for the transition parameters. It runs on iOS, Android and macOS.

Use the searchable font selector at the top to try Google Fonts on the animated numbers. Choose `System` to restore the inherited Cupertino font. The labels and controls keep their default fonts. Google Fonts downloads the selected font on first use, so that selection needs an internet connection.

Run the example in release mode to see the animation at full frame rate:

```bash
cd example && flutter run --release -d macos
```

[counter-demo]: https://raw.githubusercontent.com/jeroen-meijer/cupertino_numeric_text/0a95d712f3f3efc72f658caa4edcf1d0da71f83f/doc/counter.gif
[comparison-demo]: https://raw.githubusercontent.com/jeroen-meijer/cupertino_numeric_text/0a95d712f3f3efc72f658caa4edcf1d0da71f83f/doc/ios_and_flutter.gif
[price-demo]: https://raw.githubusercontent.com/jeroen-meijer/cupertino_numeric_text/0a95d712f3f3efc72f658caa4edcf1d0da71f83f/doc/price.gif
[stopwatch-demo]: https://raw.githubusercontent.com/jeroen-meijer/cupertino_numeric_text/0a95d712f3f3efc72f658caa4edcf1d0da71f83f/doc/stopwatch.gif
[size-demo]: https://raw.githubusercontent.com/jeroen-meijer/cupertino_numeric_text/0a95d712f3f3efc72f658caa4edcf1d0da71f83f/doc/size.gif
[style-demo]: https://raw.githubusercontent.com/jeroen-meijer/cupertino_numeric_text/0a95d712f3f3efc72f658caa4edcf1d0da71f83f/doc/style.gif
[knobs-demo]: https://raw.githubusercontent.com/jeroen-meijer/cupertino_numeric_text/0a95d712f3f3efc72f658caa4edcf1d0da71f83f/doc/knobs.gif
