#!/usr/bin/env bash
# Builds the next version, publishes it as a GitHub release, and uploads it to
# CurseForge when CF_API_TOKEN is set. Reads .env when present. Outside CI it asks
# before publishing. Does nothing when HEAD is already released.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ -f .env ]; then
  set -a
  # shellcheck disable=SC1091
  . ./.env
  set +a
fi

ADDON=HealiumForever
# The version comes from tags; a local clone may not have the latest ones yet.
git fetch --tags --quiet
version=$(scripts/version.sh)
tag=v$version
sha=$(git rev-parse HEAD)

if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
  echo "$tag already exists; nothing to release."
  exit 0
fi
if [ -z "$(git branch -r --contains "$sha")" ]; then
  echo "HEAD ($sha) is not on the remote. Push it first." >&2
  exit 1
fi

if [ -z "${CI:-}" ]; then
  target="GitHub"
  [ -n "${CF_API_TOKEN:-}" ] && target="GitHub and CurseForge"
  read -r -p "Publish $ADDON $version to $target? [y/N] " answer
  [ "$answer" = "y" ] || { echo "Cancelled."; exit 1; }
fi

VERSION=$version scripts/build.sh
zip_path=release/$ADDON-$version.zip

# Release notes: commit subjects since the previous tag, features first.
previous=$(git tag --list 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname | head -n 1)
range=${previous:+$previous..}HEAD
notes=release/notes-$version.md
subjects=$(git log --format='%s' "$range")
bullets() { sed 's/^/- /'; }
{
  feats=$(grep -E '^feat(\([^)]*\))?!?:' <<<"$subjects" || true)
  fixes=$(grep -E '^fix(\([^)]*\))?!?:' <<<"$subjects" || true)
  other=$(grep -Ev '^(feat|fix)(\([^)]*\))?!?:' <<<"$subjects" || true)
  [ -n "$feats" ] && printf '### Features\n%s\n\n' "$(bullets <<<"$feats")"
  [ -n "$fixes" ] && printf '### Fixes\n%s\n\n' "$(bullets <<<"$fixes")"
  [ -n "$other" ] && printf '### Other\n%s\n\n' "$(bullets <<<"$other")"
  printf 'Unofficial WoW Forever fork of Healium by Engee, based on FB Healbox by Dourd.\n'
} >"$notes"

gh release create "$tag" "$zip_path" --target "$sha" --title "Healium Forever $version" --notes-file "$notes"
echo "Published GitHub release $tag."

if [ -z "${CF_API_TOKEN:-}" ]; then
  echo "CF_API_TOKEN is not set; skipping CurseForge."
  exit 0
fi
: "${CF_PROJECT_ID:?CF_PROJECT_ID must be set to upload to CurseForge}"
: "${CF_GAME_VERSION_ID:?CF_GAME_VERSION_ID must be set to upload to CurseForge}"

metadata=$(jq -n \
  --rawfile changelog "$notes" \
  --arg name "$ADDON $version" \
  --argjson gameVersion "$CF_GAME_VERSION_ID" \
  '{changelog: $changelog, changelogType: "markdown", displayName: $name, gameVersions: [$gameVersion], releaseType: "release"}')

curl --fail-with-body -sS \
  -H "X-Api-Token: $CF_API_TOKEN" \
  --form-string "metadata=$metadata" \
  -F "file=@$zip_path" \
  "https://wow.curseforge.com/api/projects/$CF_PROJECT_ID/upload-file"
echo
echo "Uploaded $ADDON $version to CurseForge."
