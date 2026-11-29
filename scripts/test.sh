#!/usr/bin/env bash
# Syntax-checks every Lua file the TOC loads, then runs the smoke test once with
# no saved settings and once per UI style. LUA defaults to luajit (Lua 5.1, as in WoW).
set -euo pipefail
cd "$(dirname "$0")/.."
LUA=${LUA:-luajit}
TOC=addon/HealiumForever.toc

while IFS= read -r file; do
  "$LUA" -e "assert(loadfile('addon/$file'))"
done < <(sed -n 's/\r$//; /^[^#].*\.lua$/p' "$TOC")
"$LUA" -e "assert(loadfile('tests/smoke.lua'))"

"$LUA" tests/smoke.lua "$TOC"
for style in forever eui classic blizzard; do
  "$LUA" tests/smoke.lua "$TOC" "$style"
done
echo "All tests passed."
