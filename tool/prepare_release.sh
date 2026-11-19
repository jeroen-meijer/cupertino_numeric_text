#!/usr/bin/env sh
# Opens a release PR: moves ## Upcoming in CHANGELOG.md under a new version heading, bumps
# pubspec.yaml, commits on chore/release-<x.y.z>, pushes and opens a PR labeled "release".
#
# Usage: ./tool/prepare_release.sh <x.y.z>
# Requires: git, gh, flutter, awk, and a clean working tree.
#
# Squash-merging the PR to main runs .github/workflows/publish.yml, which publishes to pub.dev,
# creates a GitHub release and tags the merge commit.

set -eu

ROOT="$(CDPATH='' cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CHANGELOG_PATH="CHANGELOG.md"
PUBSPEC_PATH="pubspec.yaml"
RELEASE_LABEL="release"

if [ "$#" -ne 1 ]; then
  echo "usage: $0 <x.y.z>" >&2
  exit 2
fi
VERSION="$1"

echo "$VERSION" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' || {
  echo "error: version must be semver x.y.z (e.g. 1.3.0)" >&2
  exit 2
}

if [ -n "$(git status --porcelain)" ]; then
  echo "error: working tree is not clean." >&2
  exit 1
fi

git fetch origin main --tags

if git ls-remote --exit-code --tags origin "refs/tags/${VERSION}" >/dev/null 2>&1; then
  echo "error: tag ${VERSION} already exists on origin." >&2
  exit 1
fi

if gh release view "$VERSION" >/dev/null 2>&1; then
  echo "error: GitHub release ${VERSION} already exists." >&2
  exit 1
fi

if ! gh label list --json name --jq '.[].name' | grep -qx "$RELEASE_LABEL"; then
  echo "error: GitHub label \"${RELEASE_LABEL}\" not found. Create it in the repo first." >&2
  exit 1
fi

BRANCH="chore/release-${VERSION}"
if git show-ref --verify --quiet "refs/heads/${BRANCH}"; then
  echo "error: branch ${BRANCH} already exists." >&2
  exit 1
fi

git checkout -b "$BRANCH" origin/main

"$ROOT/tool/rewrite_changelog_for_release.sh" "$VERSION" \
  "$ROOT/$CHANGELOG_PATH" "$ROOT/$CHANGELOG_PATH"

sed "s/^version: .*/version: ${VERSION}/" "$PUBSPEC_PATH" > "${PUBSPEC_PATH}.tmp"
mv "${PUBSPEC_PATH}.tmp" "$PUBSPEC_PATH"

if ! flutter analyze --fatal-infos --fatal-warnings >/dev/null; then
  echo "error: flutter analyze failed; fix issues and retry." >&2
  exit 1
fi

if ! flutter pub publish --dry-run >/dev/null; then
  echo "error: flutter pub publish --dry-run failed; fix issues and retry." >&2
  exit 1
fi

git add "$CHANGELOG_PATH" "$PUBSPEC_PATH"
git commit -m "chore: prepare release ${VERSION}"

git push -u origin "$BRANCH"

gh pr create \
  --title "release: ${VERSION}" \
  --label "$RELEASE_LABEL" \
  --body "## Description

This PR prepares release ${VERSION}: the changelog section and the \`pubspec.yaml\` version.

### Notes

Squash-merge after CI passes. Merging this PR (with the \`${RELEASE_LABEL}\` label) publishes to pub.dev, creates a GitHub release and tags \`main\` with \`${VERSION}\`.
"

echo "Created branch ${BRANCH} and opened a release PR (label: ${RELEASE_LABEL})."
