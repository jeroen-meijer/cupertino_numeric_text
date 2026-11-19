# cupertino_numeric_text

A Flutter text widget that animates changes the way iOS animates numeric text (SwiftUI's `.contentTransition(.numericText())`). Characters that change blur, shrink and slide out while their replacements slide in, one after another. Characters that stay slide to their new place.

![iOS on the left, this package on the right](doc/ios_and_flutter.gif)

The left half of that GIF is iOS 26.5, rendered frame by frame from SwiftUI's own renderer. The right half is this package, drawn with the same font.

## Usage

Show a number. Changing glyphs go up when the value grows and down when it shrinks:

```dart
CupertinoNumericText.value(
  count,
  style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold),
)
```

Format it however you like. The formatter gets the number:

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

```dart
CupertinoNumericText.value(
  price,
  style: TextStyle(color: rose ? green : red),
  transition: const NumericTextTransition(animateStyle: true),
)
```

## Tuning

`NumericTextTransition` holds the same parameters as SwiftUI's numeric text transition. Its defaults are the iOS 26 values.

| Field | Default | What it does |
| --- | --- | --- |
| `scale` | 0.398 | Scale of a glyph when it starts arriving and when it finishes departing |
| `blur` | `.relative(0.25)` | Blur at that moment, as a fraction of the glyph's ink height, or a fixed radius with `.radius(r)` |
| `offset` | 0.594 | How far a glyph travels, as a fraction of its ink height |
| `delay` | 0.149 | Pause between consecutive changing glyphs, as a fraction of 0.8 s. The whole cascade never spans more than 0.16 s |
| `reversed` | false | Run the cascade right to left |
| `layoutSpring` | SwiftUI's default animation | How glyphs that stay slide to their new place |
| `animateStyle` | false | Blend a new style on `layoutSpring`, the way iOS does when the style changes in the same animation |

```dart
CupertinoNumericText.value(
  count,
  transition: const NumericTextTransition(reversed: true, blur: NumericTextBlur.none),
)
```

## Notes

- One line of text. The widget takes the size of the new text at once.
- The look depends on the font. On iOS, Flutter's default Cupertino font is SF, which is what SwiftUI uses. With another font, the motion is the same but the glyphs are not.
- Like iOS 26, changes also animate when the platform asks to reduce motion.
- The widget paints into its own layer, so an animating number does not repaint its surroundings. Offscreen layers are used only while a glyph is visibly blurred or translucent, under half a second per changing glyph.
- `layoutSpring` takes springs, which covers SwiftUI's default animation and its spring presets. Linear or curve-based timing for glyphs that stay is not supported.

## Example

[`example/`](example/) has a counter, a price, a stopwatch, a number that changes color and a playground for the transition parameters.
