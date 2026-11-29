#!/usr/bin/env bash
# Tests the addon, then builds release/HealiumForever-<version>.zip.
# The version (from scripts/version.sh, or VERSION if set) is written into the
# staged copy only; files in addon/ keep the @version@ placeholder.
set -euo pipefail
cd "$(dirname "$0")/.."

ADDON=HealiumForever
TOC=addon/$ADDON.toc
version=${VERSION:-$(scripts/version.sh)}

scripts/test.sh

stage=release/stage/$ADDON
rm -rf release/stage
mkdir -p "$stage"

# The TOC, every file it lists, and Bindings.xml, which the game loads by name.
files=("$ADDON.toc")
while IFS= read -r file; do files+=("$file"); done < <(sed -n 's/\r$//; /^[^#]/p' "$TOC" | sed '/^[[:space:]]*$/d')
[ -f addon/Bindings.xml ] && files+=("Bindings.xml")

for file in "${files[@]}"; do
  mkdir -p "$stage/$(dirname "$file")"
  cp "addon/$file" "$stage/$file"
done
grep -rl '@version@' "$stage" | while IFS= read -r file; do
  sed -i.bak "s/@version@/$version/g" "$file" && rm "$file.bak"
done

zip_path=release/$ADDON-$version.zip
rm -f "$zip_path"
(cd release/stage && zip -rq "../$ADDON-$version.zip" "$ADDON")
rm -rf release/stage

echo "Built $zip_path"
