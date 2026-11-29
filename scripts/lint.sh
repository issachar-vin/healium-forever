#!/usr/bin/env bash
# Lints the Lua code (luacheck, see .luacheckrc), the scripts (shellcheck) and the
# GitHub workflow (actionlint). LUACHECK overrides which luacheck runs; by default a
# Lua 5.1 build in ~/.luarocks wins over one on PATH, since luacheck fails on Lua 5.5.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ -z "${LUACHECK:-}" ]; then
  if [ -x "$HOME/.luarocks/bin/luacheck" ]; then
    LUACHECK=$HOME/.luarocks/bin/luacheck
  else
    LUACHECK=luacheck
  fi
fi

"$LUACHECK" .
shellcheck scripts/*.sh
actionlint
echo "Lint passed."
