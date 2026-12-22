# Healium Forever

An **unofficial** World of Warcraft: Forever fork of [Healium](https://www.curseforge.com/wow/addons/healium).

Healium is by **Engee** and is based on **FB Healbox** by **Dourd**. All rights to the original code belong to its authors. This fork is not affiliated with or endorsed by them.

Healium gives you up to 15 customisable heal buttons next to each party or raid member's name. This fork keeps every Healium feature and adds (see [docs/upgrade_plan.md](docs/upgrade_plan.md)):
- **Minimap button** that EllesmereUI's button drawer collects. Left-click: menu. Shift-left-click: show or hide frames. Right-click: settings. Drag: move it.
- **UI styles** matching EllesmereUI's: WoW Forever (default), EllesmereUI, Classic WoW UI and Blizzard (Retail). They apply to the settings window and the unit frames, after a reload.
- **Its own settings window**, with a button under Options > AddOns that opens it.
- **Bar sizes:** health bar width and height, and a mana bar that can be vertical (Healium's original) or horizontal, with its own size.
- **Bar colors** for the health bar, its background, incoming heals, shields, and the mana bar and its background, plus **row spacing**.
- **Shields on the health bar**, drawn like EllesmereUI's unit frames: over missing health first, then over current health from the right end.
- **Weakened Soul** for priests: shows as its own icon in the buff row next to your Power Word: Shield buff, until you can shield that player again.
- **Prayer of Mending** for priests: your Prayer of Mending buff shows in the buff row, on whoever it's on right now.
- **Mana banner:** LOW MANA under 20% and OOM under 10% while you're in a group. Click it, or press a key (Options > Keybindings > Healium Forever), to tell your party. WoW Forever doesn't let addons read your mana or post in chat on their own, so the click or key press sends the message.

## Install

1. Download `HealiumForever-<version>.zip` from [Releases](../../releases).
2. Extract it into the Forever client's `Interface/AddOns/` folder. You should end up with `Interface/AddOns/HealiumForever/`.
3. **Disable the original Healium.** Both use the same names, so they can't run together.

### Keeping your Healium settings
Healium Forever reads its settings from its own files. To carry over your Healium setup:

1. Close the game.
2. In the Forever client folder, go to `WTF/Account/<your account>/SavedVariables/` and copy `Healium.lua` to `HealiumForever.lua`.
3. For each character, do the same in `WTF/Account/<your account>/<realm>/<character>/SavedVariables/`.

## Commands

Everything from Healium (`/hlm` lists them), plus:

- `/hlm probe`: tests which game values Forever is hiding from addons right now (mana, widget read-back, curves, spell usability)
- `/hlm probe chat`: tests sending to party chat. Run it in a party, both inside and outside a dungeon.
- `/hlm probe aura`: shows a test display of Weakened Soul and Power Word: Shield on yourself
- `/hlm probe clear`: clears the saved probe log

Results print to chat and are saved in `HealiumGlobal.ProbeLog`, in `WTF/.../SavedVariables/HealiumForever.lua`, after a `/reload` or logout. Try each one out of combat, in combat (from a macro), and inside a dungeon.

## Development

Requires `luajit` (Lua 5.1, like the game), `zip`, and for releases `gh` and `jq`. Linting also needs `shellcheck`, `actionlint` and `luacheck`. luacheck fails on Lua 5.5, so install it against LuaJIT:

```sh
brew install shellcheck actionlint luarocks
luarocks --lua-version 5.1 --lua-dir "$(brew --prefix luajit)" install --local luacheck
```

| Command | What it does |
|---|---|
| `make lint` | Runs luacheck on the Lua code (`.luacheckrc`), shellcheck on `scripts/` and actionlint on the workflow |
| `make test` | Syntax-checks every file the TOC loads, then runs `tests/smoke.lua` once with no settings and once per UI style |
| `make build` | Tests, then builds `release/HealiumForever-<version>.zip` |
| `make release` | Builds, publishes a GitHub release, and uploads to CurseForge if `CF_API_TOKEN` is set (see `.env.example`). Asks first. |
| `make version` | Prints the version the next build gets |

The version comes from git tags. It is the latest `vX.Y.Z` tag, bumped by the commits since then:
- a breaking change (`type!:` or `BREAKING CHANGE`) bumps the major version
- `feat:` bumps the minor version
- anything else bumps the patch version

The first release is 1.0.0. `BUMP=major|minor|patch` forces a level. Files in `addon/` keep an `@version@` placeholder, and only the zip gets the real number.

On every pull request, `.github/workflows/ci.yml` runs `make lint` and `make test`, and a PR can't merge until that `test` check passes. Every merge to `main` that changes more than docs runs the same checks again, then `release.yml` publishes it.

| Folder | Contents |
|---|---|
| `addon/` | The addon, zipped as `HealiumForever/` |
| `original/` | Healium 3.7.8, unmodified, for reference |
| `scripts/` | Test, version, build and release scripts |
| `tests/` | The smoke test |
| `docs/` | The upgrade plan |
