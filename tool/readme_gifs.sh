#!/usr/bin/env sh
# Renders the README GIFs in doc/ from tool/readme_gifs/readme_gifs_test.dart, drawn with SF.
#
# Usage: ./tool/readme_gifs.sh [<showcase>]   (counter, price, stopwatch, style, size or knobs)
# Requires: macOS (for its SF font), flutter and ffmpeg.

set -eu

ROOT="$(CDPATH='' cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

FONT="${SF_FONT:-/System/Library/Fonts/SFNS.ttf}"
FPS=50

if [ ! -f "$FONT" ]; then
  echo "error: SF font not found at $FONT (set SF_FONT to its path)" >&2
  exit 1
fi

if ! command -v ffmpeg >/dev/null 2>&1; then
  echo "error: ffmpeg not found (brew install ffmpeg)" >&2
  exit 1
fi

FRAMES="$(mktemp -d)"
trap 'rm -rf "$FRAMES"' EXIT

set -- ${1:+--plain-name "$1"}
flutter test tool/readme_gifs/readme_gifs_test.dart \
  --dart-define=FONT="$FONT" \
  --dart-define=OUT="$FRAMES" \
  --dart-define=FPS="$FPS" \
  "$@"

for showcase in "$FRAMES"/*/; do
  name="$(basename "$showcase")"
  ffmpeg -loglevel error -y \
    -framerate "$FPS" -i "$showcase/%04d.png" \
    -filter_complex "[0]split[a][b];[a]palettegen=stats_mode=diff:max_colors=128[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" \
    -loop 0 "doc/$name.gif"
  echo "doc/$name.gif: $(($(wc -c < "doc/$name.gif") / 1024)) KB"
done
