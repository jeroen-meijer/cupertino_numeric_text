## Upcoming

## 0.1.2

- feat(example): quickly search Google Fonts and apply them to the animated numbers
- fix: digits no longer hop a pixel as they settle at the end of a change
- chore: add `tool/readme_gifs.sh` to render the README GIFs
- chore: fix release preparation with current pub validation
- docs: update the release instructions for automated pub.dev publishing

## 0.1.1

- ci: validate the pub.dev archive on pull requests and publish from version tags
- docs: show the animated examples on pub.dev and simplify the AI notice

## 0.1.0

- feat: add CupertinoNumericText, a text widget that animates changes the way iOS animates numeric text
- feat: change the text style while a change runs, and blend it like iOS with `animateStyle`
- feat: ease the widget's size with `animateSize`, so widgets next to the number move out of the way like on iOS
- feat: set `textAlign` and `semanticsLabel` like on `Text`, and tap the number inside a `GestureDetector`
