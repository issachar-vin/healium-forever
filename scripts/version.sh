#!/usr/bin/env bash
# Prints the version the next build gets: the latest vX.Y.Z tag, bumped by the
# commits since it (breaking -> major, feat -> minor, anything else -> patch).
# No tags yet -> 1.0.0. BUMP=major|minor|patch forces a level.
# With no commits since the latest tag, prints that tag's version unchanged.
set -euo pipefail
cd "$(dirname "$0")/.."

last=$(git tag --list 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname | head -n 1)
if [ -z "$last" ]; then
  echo "1.0.0"
  exit 0
fi

IFS=. read -r major minor patch <<<"${last#v}"

if [ -z "$(git rev-list "$last"..HEAD)" ] && [ -z "${BUMP:-}" ]; then
  echo "$major.$minor.$patch"
  exit 0
fi

bump=${BUMP:-}
if [ -z "$bump" ]; then
  messages=$(git log --format='%s%n%b' "$last"..HEAD)
  if grep -Eq '^[a-z]+(\([^)]*\))?!:|BREAKING CHANGE' <<<"$messages"; then
    bump="major"
  elif grep -Eq '^(\* )?feat(\([^)]*\))?:' <<<"$messages"; then
    bump="minor"
  else
    bump="patch"
  fi
fi

case "$bump" in
  major) echo "$((major + 1)).0.0" ;;
  minor) echo "$major.$((minor + 1)).0" ;;
  patch) echo "$major.$minor.$((patch + 1))" ;;
  *) echo "BUMP must be major, minor or patch (got '$bump')" >&2; exit 1 ;;
esac
