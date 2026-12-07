# cupertino_numeric_text

A Flutter package with one widget, `CupertinoNumericText`, that animates text changes the way SwiftUI's `.contentTransition(.numericText())` does on iOS 26.

## Tech stack

- Flutter 3.47.8, Dart 3.13 (primary constructors, dot shorthands). `.fvmrc` pins the version.
- No runtime dependencies besides Flutter.
- `checks` for assertions in tests, `very_good_analysis` for lints.

## Key directories

```
lib/
├── cupertino_numeric_text.dart   # Public exports
└── src/
    ├── cupertino_numeric_text.dart     # The widget
    ├── render_numeric_text.dart        # RenderBox: layout, glyph motion, painting
    ├── transition_plan.dart            # Which glyphs stay, depart and arrive, and when
    ├── glyph_effect.dart               # Blur, scale, offset and opacity of one glyph over time
    ├── glyph_ink.dart                  # Measured ink bounds of glyphs, cached
    ├── glyph_context.dart              # A glyph with its neighbours, for contextual shapes
    ├── text_layer.dart                 # Background, shadows, glyphs, decorations
    ├── style_mix.dart                  # Style blending for animateStyle
    ├── numeric_text_transition.dart    # Public knobs
    └── numeric_text_direction.dart
test/
├── fixtures/plans/     # Glyph plans recorded from iOS, one per scenario
├── fixtures/fonts/     # context_test.ttf: boxes, with a colon that rises between digits
└── frames_test.dart    # Pixel tests on whole frames
example/                # Showcase app (iOS, Android, macOS) with widget tests
doc/                    # README GIFs (not published to pub.dev)
tool/                   # Release, changelog and README GIF scripts
```

## Common commands

```bash
flutter pub get
flutter test
cd example && flutter test
dart format .
flutter analyze --fatal-infos --fatal-warnings . example
dart pub global run pana . --exit-code-threshold 0
```

Pull requests run GitHub Actions: format, analyze, package and example tests with coverage (Codecov), pana at full score, semantic PR titles and the changelog check. See `.github/workflows/`.

## Code standards

- Comments describe contracts and constraints, not how the body works or how it got there.
- Tests assert behaviour on whole frames where possible (`test/scene.dart` has `capture` and `Frame`).
- Keep pana at 160/160.

## Git conventions

- Branches: `feat/<description>`, `fix/<description>`, `chore/<description>`.
- Commits and PR titles: conventional commits, `<type>(optional scope): <imperative summary>`. Types: `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `ci`, `chore`, `revert`, and `release` for release PR titles only.
- `main` only takes squash-merged PRs.

## Changelog workflow

`CHANGELOG.md` → `## Upcoming` is the draft for the next release.

- Write for someone who installs the next version. Conventional prefixes are fine; the rest of the line reads as a product note.
- Lead with what the developer can do or notice, not how it was built. No internal names unless the API exposes them.
- One distinct capability per bullet. Fix lines name the symptom the developer sees.
- Every PR updates `## Upcoming` (`tool/check_changelog_pr.sh` enforces it). CI, tooling and docs changes get a short honest bullet (`docs` / `chore` / `ci`).
- Unshipped work: edit or merge existing Upcoming bullets. Do not add `fix(X)` under a `feat(X)` that never shipped.
- Blank line after each `##` heading and between sections; no blank lines between bullets.
- Release headings are `## <version>` without a date (see `tool/rewrite_changelog_for_release.sh`).

## Release workflow

1. Keep `## Upcoming` as a short draft for the next release.
2. Run `./tool/prepare_release.sh X.Y.Z`. It opens `chore/release-X.Y.Z` with the `release` label, the changelog section and the `pubspec.yaml` version.
3. Squash-merge the PR after CI passes.
4. Tag the squash merge commit `vX.Y.Z` and push the tag. `Publish Release` verifies the version, publishes to pub.dev with OpenID Connect, then creates the GitHub release.
5. If publishing fails, rerun the workflow.

The package is published on [pub.dev](https://pub.dev/packages/cupertino_numeric_text). Automated publishing is configured for `jeroen-meijer/cupertino_numeric_text` with tag pattern `v{{version}}`. A `release` label alone does not publish: pushing the version tag starts `.github/workflows/publish.yml`. The workflow skips publishing a version that is already on pub.dev and can still create its GitHub release on a retry. Confirm both the pub.dev version and the GitHub release before considering a release complete.

## README GIFs

`./tool/readme_gifs.sh [<showcase>]` renders the GIFs in `doc/` from `tool/readme_gifs/readme_gifs_test.dart`, drawn with the SF font of macOS. It needs macOS, Flutter and ffmpeg. Change a showcase in that test, then rerun the script.
