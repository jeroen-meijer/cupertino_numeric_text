#!/usr/bin/env sh
set -eu

tag=${GITHUB_REF_NAME:?Expected a GitHub version tag}
version=${tag#v}

if [ "$tag" = "$version" ] || ! printf '%s\n' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'; then
  echo "error: expected a tag such as v1.2.3, got $tag" >&2
  exit 1
fi

if ! git merge-base --is-ancestor HEAD origin/main; then
  echo "error: $tag does not point to a commit on main" >&2
  exit 1
fi

if [ "$(awk '/^version: / { print $2; exit }' pubspec.yaml)" != "$version" ]; then
  echo "error: $tag does not match the pubspec version" >&2
  exit 1
fi

if ! grep -Fxq "## $version" CHANGELOG.md; then
  echo "error: CHANGELOG.md has no ## $version section" >&2
  exit 1
fi

status=$(curl --silent --show-error --retry 3 --connect-timeout 10 --max-time 30 \
  --output /dev/null --write-out '%{http_code}' \
  "https://pub.dev/api/packages/cupertino_numeric_text/versions/$version")
case "$status" in
  200) echo 'already_published=true' >> "${GITHUB_OUTPUT:?}" ;;
  404) echo 'already_published=false' >> "${GITHUB_OUTPUT:?}" ;;
  *)
    echo "error: pub.dev returned HTTP $status for $tag" >&2
    exit 1
    ;;
esac
