# Healium Forever: Upgrade Plan

The source is `docs/upgrade_ideas.md`. The goal is to modernise Healium without removing or changing any existing feature.

## Context

### What we're upgrading
- Healium 3.7.8 lives in `original/Healium/`, which stays as an untouched reference copy.
- The Forever client loads `Healium_Camelot.toc` (interface 16001), which loads the **`retail/`** code. The `classic/` folder is for Vanilla, TBC and Mists only. All of the work below is in `retail/`.
- `retail/` is shared with the live retail TOC (`Healium.toc`, 120105). Any change there also reaches retail unless it's guarded with `Healium_IsForever`.

Key code locations:

| Area | Where |
|---|---|
| Defaults and saved settings (`Healium`, `HealiumGlobal`) | `retail/Healium.lua:56-93`, `InitVariables` at `:1235` |
| Health, mana and incoming-heal updates | `retail/Healium.lua:385-527` |
| Hardcoded bar geometry (120 / 111 / 116 / 5 / 24) | `retail/HealiumUnitFrames.xml:145-262`, `Healium_UpdateManaBarVisibility` at `retail/Healium.lua:513` |
| Vertical mana bar | `Healium_ManaStatusBar_OnLoad` at `retail/HealiumUnitFrames.lua:1352` |
| Buff and debuff display on Forever (Aura Containers) | `retail/HealiumUnitFrames.lua:32-400` |
| Old Weakened Soul handling (dead on Forever) | `Healium_UpdateSpecialBuffs` at `retail/Healium.lua:853`. It returns early whenever Aura Containers are in use, so the Weakened Soul cooldown on the PW:S button currently never shows on Forever. |
| Minimap button | `retail/HealiumMinimapButton.lua`: an 18x18 button named `HealiumMiniMap` |
| Options (Blizzard Settings canvas, about 1,570 lines) | `retail/HealiumConfigPanel.lua`. It holds the main panel, Button Profiles and Frame Layouts. |
| Right-click / minimap dropdown menu | `retail/HealiumMenu.lua` |

### What Forever allows addons to do
These findings come from community research. Blizzard hasn't published Forever-specific rules. Sources are listed at the end.

- **Midnight's "secret values" rules apply.** Addon code can pass a secret value to widgets (`StatusBar:SetValue`, `SetFormattedText`, `SetCooldownFromDurationObject`). It **cannot** compare a secret, do arithmetic on it, or concatenate it.
- **The player's own mana is secret even out of combat.** In-game testing showed `UnitPower("player", 0)` returning a secret. `UnitPowerMax("player")` is readable. `UnitPowerPercent` is reported as secret.
- **Auras are secret in combat.** Healium already works around this with `CustomAuraContainerTemplate` Aura Containers, which do the aura filtering and drawing in Blizzard code.
- **Chat is restricted.** Addons reportedly cannot send messages to other players **inside instances**. Outside instances, sending is allowed.
- **Secure frames:** size, anchor and show/hide changes on protected frames have to wait until combat ends. Healium already queues these through `Healium_FixNameplates` and `PLAYER_REGEN_ENABLED`.
- **Calling `Settings.OpenToCategory` from addon code is unverified for taint.** Having our own settings window avoids the question.
- **EllesmereUI's minimap drawer** (`EllesmereUIMinimap/EUI_Minimap_Buttons.lua`) collects a frame only if it is a named `Button` that is a child of `Minimap`, is not blacklisted, has no name ending in digits, and has `GetWidth() >= 20`. **Healium's button is 18 wide, which is the only reason it is skipped.** WhisperInfo's button is 31x31, so it gets collected.

## Feasibility verdict per idea

| Idea | Verdict |
|---|---|
| Health bar width option | Doable. Changes are applied out of combat only. |
| Independent health and mana heights, horizontal mana bar | Doable. Same out-of-combat rule. |
| UI styles (Forever / EllesmereUI / Classic / Blizzard) | Doable. Port the style kit from WhisperInfo's `Styles.lua`. |
| Own settings window, with a button under AddOns that opens it | Doable. Same pattern as WhisperInfo's `BuildOptionsStub`. |
| Minimap button in the EllesmereUI drawer, and opening settings from it | Doable. Make the button at least 20 wide and add a settings action. |
| Weakened Soul shown after PW:S falls off | Doable through Aura Containers, using a fixed slot plus a layering trick (see Phase 5). Needs an in-game check that aura *slots* accept `includeSpellIDs`. |
| Party mana warnings at 20% / 10% | **Blocked as specified.** Mana is secret, so Lua can't test "below 20%", and the warning text can't include numbers built from secret values. In dungeons, addons reportedly can't post to party chat at all, and dungeons are where this warning matters. Reading the value back off the bar is blocked by design too. **Phase 6 is a replacement:** an on-screen banner plus a one-key announce. Phase 0 confirms the restrictions. |

## Phase 0: Repo, tooling, API spike

1. `git init`, create the GitHub repo, and protect `main`. All work goes through branches and PRs.
2. Working layout: copy `original/Healium/` to `Healium/` at the repo root. All edits go there, and `original/` is never modified.
3. Tooling, adapted from WhisperInfo:
   - `tests/smoke.lua`: a fake WoW API. It needs extending for the secure templates, `StatusBar` and `AuraContainer`.
   - The build and release pipeline in Phase 7. Set it up now, so every later PR goes through `make test` in CI.
4. **Spike: a throwaway `/hlm probe` command, run in game.** It records each result in chat.
   - Mana:
     - Is `UnitPower("player", 0)` secret out of combat? Is it secret in combat?
     - Is `UnitPowerPercent("player", 0, false, CurveConstants.ScaleTo100)` secret in each case?
   - Reading mana back off widgets. We expect every one of these to be secret, but test them anyway:
     - `ManaBar:GetValue()`
     - `ManaBar:GetStatusBarTexture():GetWidth()` / `GetHeight()`, `GetRight()` / `GetTop()`
     - `GetAlpha()` on a texture whose alpha was set from a step `C_CurveUtil` curve
     - If one of these leaks, **don't build on it.** Blizzard will close it in a hotfix, and the feature would then start throwing errors mid-dungeon.
   - Can a step `C_CurveUtil` curve driven by mana percent set a texture's alpha (`SetAlpha` with a secret)? Phase 6 needs this.
   - Does `C_Spell.IsSpellUsable(spell)` return a non-secret `noMana`? Healium's range check already relies on it.
   - `SendChatMessage("test", "PARTY")`, tested in the open world, inside a dungeon, in combat, and each of those with and without a keybind or click (a hardware event).
   - Does `SendChatMessage` accept a string the engine formatted from secret values? If so, the Phase 6 announce can include numbers.
   - Does `AddAuraSlot(..., "HARMFUL", { candidateFilters = { includeSpellIDs = {6788} } })` show Weakened Soul? Does 6788 resolve to Forever's Weakened Soul?
5. Decide the open questions at the end of this document.

## Phase 1: Minimap button into the EllesmereUI drawer

### How EllesmereUI's drawer treats buttons
This comes from `EUI_Minimap_Buttons.lua` and `EUI_Minimap_Flyout.lua`.
- **Collecting:** it collects a button once at a scan. To be collected, a button must be a named child of `Minimap` and at least 20 wide (see Context).
- **Layout:** when it lays out the grid, it moves each button onto its own panel (`SetParent(flyoutPanel)`) and pins it to a cell (`ClearAllPoints` + `SetPoint`). It also calls `RegisterForDrag()` with no arguments, which switches dragging off on that button.
- **No snap-back:** if an addon moves a collected button, EllesmereUI doesn't put it back until the button is next shown. **An addon's own drag code can therefore pull its button out of the grid.**
- **Hide hook:** EllesmereUI hooks each collected button's `Hide`. Calling `Hide()` while the drawer is closed removes the button from the drawer. While the drawer is open, EllesmereUI shows it again.
- **Moving on the row:** buttons left on the minimap row (EllesmereUI's per-button "ungrouped" setting) are moved with EllesmereUI's own Shift-drag. EllesmereUI wraps each button's `OnClick` so that a drag isn't also counted as a click.
- **Nothing removes a button from the drawer because it was dragged.**
- **LibDBIcon:** EllesmereUI recognises LibDBIcon buttons by their `LibDBIcon10_` name prefix. They are its main, tested path, and recent bug fixes target them (issue #2008 / PR #2279).

### Implementation: use LibDBIcon instead of a hand-rolled button
- Embed `LibStub`, `CallbackHandler-1.0`, `LibDataBroker-1.1` and `LibDBIcon-1.0` under `libs/`.
- Register a LibDataBroker launcher named `HealiumForever`. LibDBIcon creates `LibDBIcon10_HealiumForever`, which is a standard 31x31 minimap button.
- That gives the same handling as every other LibDBIcon addon:
  - Left-drag moves the button around the minimap edge, which is LibDBIcon's built-in drag.
  - The position is saved per character in `Healium.MinimapIcon` (LibDBIcon's `{ hide, minimapPos }` table), next to the existing per-character `ShowMinimapButton` setting.
  - Showing and hiding go through `LibDBIcon:Show/Hide`.
- When EllesmereUI collects the button, it switches off LibDBIcon's drag on it (`RegisterForDrag()`), so dragging can't pull it out of the grid. It keeps its cell in the grid, and EllesmereUI's Shift-drag applies if the button is left on the row.
- Rules, so we never fight EllesmereUI:
  - **Don't call `RegisterForDrag`, `SetScript("OnClick")`, `SetPoint`, `SetParent` or `Hide()` on the button ourselves.** Every change goes through LibDBIcon's API. This keeps EllesmereUI's `OnClick` wrap and its grid position intact.
  - Register the button at `ADDON_LOADED`, before EllesmereUI's scan. Check this in game, and make sure the button appears in the drawer after `/reload` as well as on first login.
  - Hiding happens only when the player turns off `ShowMinimapButton`. Removing the button from the drawer then is intended, and it's what other LibDBIcon addons do.
- Click behaviour, from the launcher's `OnClick(frame, button)`:
  - Left-click: the existing Healium menu (unchanged). It opens anchored to the button, so it also works from inside the drawer.
  - Shift-left-click: toggle frames (unchanged).
  - Left-click and hold, then drag: move the button around the minimap edge. This replaces right-drag, which moved it freely anywhere on screen. Inside EllesmereUI's drawer, EllesmereUI handles positioning instead.
  - Right-click: **open the settings window** (new). Right-click no longer moves the button.
  - Also add an **Open Settings** entry at the top of `HealiumMenu`.
- Tooltip: the launcher's `OnTooltipShow` lists all four actions. EllesmereUI repositions tooltips for collected buttons.
- Keep the existing `ShowMinimapButton` toggle, mapped to LibDBIcon's `hide`.
- Add `## OptionalDeps: EllesmereUI` to the TOC.
- Remove `retail/HealiumMinimapButton.lua`.
- Test in game:
  - with EllesmereUI, the button in the drawer
  - with EllesmereUI, the button ungrouped on the row
  - without EllesmereUI
  - opening the menu and settings from inside the drawer, and toggling `ShowMinimapButton` while the drawer is closed

## Phase 2: Style kit and standalone settings window

### Style kit
New file `retail/HealiumStyles.lua`, ported from WhisperInfo's `Styles.lua`:
- The same four kits: `forever`, `eui`, `classic` and `blizzard`. Each provides `Window`, `Button`, `Check`, `Dropdown`, `Panel`, `Scroll`, `SectionHeader` and `Text`.
- **Additions Healium needs:**
  - `Slider`, for scale, button count, range-check rate and the new bar sizes.
  - Unit-frame pieces for Phase 4: `UnitFrameBackdrop`, `CaptionBar`, `StatusBarTexture` and fonts.
- Saved setting: `HealiumGlobal.UIStyle`, default `"forever"`, account-wide so every character matches EllesmereUI.
- Changing the style shows a reload prompt, as in WhisperInfo. WhisperInfo's research suggests `ReloadUI()` may be blocked from addon buttons, so the prompt should also tell the player to type `/reload`.

### Settings window
New file `retail/HealiumSettings.lua`, which replaces the *UI* of `HealiumConfigPanel.lua` but keeps every setting and behaviour:
- A movable window (`HealiumSettingsWindow`) built from the kit, with a sidebar or tabs:
  - **General**: tooltips, class colours, names in uppercase, percentage, opaque background, minimap button, lock frames, hide close button, hide captions, Clique, UI style.
  - **Bars** (new, Phase 3): health width and height, mana orientation and thickness, show mana, incoming heals, threat, role icon, raid icons.
  - **Buttons**: button count, the 15 spell dropdowns (same catalogue as today, `Healium_Spell.*`), range check on/off and rate, cooldowns, party frame order.
  - **Buffs & Debuffs**: show buffs, the debuff warning group, Weakened Soul (Phase 5).
  - **Frames**: the visibility checks for Party, Pets, Me, Friends, Damagers, Healers, Tanks, Target, Focus and Groups 1-8, plus scale.
  - **Button Profiles** and **Frame Layouts**: move the existing panels' lists and buttons in. Their logic (`GetClassProfiles`, `Healium_CaptureFrameLayout` and so on) is unchanged.
  - **Alerts** (Phase 6, if it proves feasible).
- Controls call the same `Healium_Update*` and `Healium_ShowHide*` functions they call today, so no setting logic moves.
- `Healium_Update_ConfigPanel()` keeps its name and refreshes the new window's controls. It has about 10 callers.
- Code that currently does `Healium_ShowPartyCheck:SetChecked(...)` and the like (`HealiumUnitFrames.lua:699-777`) changes to a refresh call. The named globals stop existing.
- Under Game Menu → Options → AddOns → Healium, a stub page with an **Open Healium Settings** button, as in WhisperInfo.
- `/hlm config` and `Healium_ShowConfigPanel()` open the new window. Opening it is blocked in combat, as it is today, because the spell dropdowns change secure attributes.
- After this phase, delete the old canvas UI code. The bundled `UIDropDownMenu.lua` stays, because `HealiumMenu` still uses it.

## Phase 3: Bar geometry options

New per-character settings, added to `HealiumDefaults`. The defaults match today's look exactly:

| Key | Default | Range |
|---|---|---|
| `HealthBarWidth` | 111 | 60-300 |
| `HealthBarHeight` | 24 | 10-60 |
| `ManaBarOrientation` | `"VERTICAL"` | `"VERTICAL"` / `"HORIZONTAL"` |
| `ManaBarThickness` | 5 (width when vertical, height when horizontal) | 2-20 |

Implementation:
- Replace the hardcoded sizes in `Healium_UpdateManaBarVisibility` with a single `Healium_ApplyBarLayout(frame)`:
  - **Vertical:** mana sits to the left of health, as now. Frame width is `2 + thickness + 2 + healthWidth + 2`, and frame height is `max(healthHeight, 24) + 4`.
  - **Horizontal:** mana sits under health, at the same width as health. `SetOrientation("HORIZONTAL")` and `SetRotatesTexture(false)`. Frame height is `healthHeight + thickness + 5`.
  - Apply the result to the unit button, `HealthBar`, `PredictionClipFrame` and `PredictBar` (the incoming-heal bar), `ManaBar`, `CurseBar`, `AggroBar`, the opaque backgrounds, the frame's `CaptionBar` width, and the debuff health aura slot (`DebuffHealthAuraButton`). That slot is currently sized once at creation (`HealiumUnitFrames.lua:225`).
  - Heal buttons stay 28x28, anchored to the frame's RIGHT and centred vertically.
- **Combat:** the unit button is secure. If a setting changes in combat, set `frame.fixLayout` and queue the frame in `Healium_FixNameplates`, in the same way `fixShowMana` works today. Header-spawned frames apply the layout in `HealiumUnitFrames_Button_OnLoad`.
- `Healium_UpdateShowMana` keeps working. Hiding mana gives the bar's space back to health, as it does today.
- Add the four keys to `Healium_CaptureFrameLayout` and `Healium_ApplyFrameLayout` so Frame Layouts store them, and treat a missing key as the default. This makes old saved layouts keep loading.

## Phase 4: Theme the unit frames

Each kit's unit-frame pieces are applied in `CreateUnitFrame` and `HealiumUnitFrames_Button_OnLoad`. These are visual-only calls, which are safe in combat:

| Kit | Frame and caption | Status bar texture | Font |
|---|---|---|---|
| forever | Current backdrop (TutorialFrameBackground, DialogBox border) | `UI-StatusBar` | Game fonts |
| classic | Dialog backdrop with a gold border | `UI-StatusBar` | Game fonts |
| blizzard | Retail-like thin border | Retail health-bar atlas, falling back to `UI-StatusBar` | Game fonts |
| eui | Flat dark panel with a 1px hairline (`LOOK` colours) and no tooltip border | `WHITE8X8` (flat) | EllesmereUI's Expressway when it's installed |

Notes:
- The threat glow (`AggroBar`) and the debuff borders keep their meaning in every kit. In the flat kit they become 1px coloured outlines.
- The Forever kit must look exactly like Healium does today, because the default must not change anyone's UI.

## Phase 5: Weakened Soul after Power Word: Shield

**Requirement:** keep showing the PW:S buff as now. If PW:S falls off but Weakened Soul remains, show Weakened Soul until it ends.

On Forever, auras are secret in combat, so Lua can't ask whether PW:S is present. The layering trick below does it inside Aura Containers:
1. Pull PW:S out of the flowing buff group: exclude its spell IDs, all learned ranks, in `BuildPlayerBuffSpellFilter`.
2. Add two **fixed slots** to the buff container, both anchored at the head of the buff row (the slot nearest the health bar), with the flowing group starting one slot further out:
   - **Bottom layer:** `HealiumWeakenedSoul`, filter `"HARMFUL"` (no `PLAYER`, because another priest's Weakened Soul also blocks PW:S), `includeSpellIDs = { 6788 }`, plus a desaturated icon and a duration swipe.
   - **Top layer (higher frame level):** `HealiumPWS`, filter `"HELPFUL|PLAYER"`, `includeSpellIDs` set to the PW:S rank IDs.
   - While PW:S is up, it covers Weakened Soul. When PW:S drops, Weakened Soul shows through. When both are gone, the slot is empty.
3. Bonus: also anchor a Weakened Soul slot over the **PW:S heal button**, with a duration swipe only. This brings back what `Healium_UpdateSpecialBuffs` used to do before Aura Containers.
4. This only applies when the class is Priest and PW:S is assigned to a button. Add a setting, `ShowWeakenedSoul`, default on.
5. **Risk:** if Phase 0 shows that slots don't support `includeSpellIDs`, fall back to a one-slot aura group with `maxFrameCount = 1` for each of the two layers.

## Phase 6: Mana banner and one-key announce

This replaces the original spec, which was an automatic party message with numbers. Forever blocks that spec: see the feasibility table and Phase 0.

**1. Banner.**
- A small movable banner, drawn in the UI style.
- It shows **LOW MANA** at 20% or below and **OOM** at 10% or below.
- Visibility comes from step `C_CurveUtil` curves on `UnitPowerPercent("player", ...)`. Each curve returns 0 or 1 at its threshold and is fed straight into each text's `SetAlpha`. The engine does the comparison, so the banner works in combat and in dungeons, and Lua never reads the value.
- Optionally, show the percentage with `SetFormattedText`.
- Only shown while you're in a group. Settings: on/off, lock/move.

**2. One-key announce.**
- A keybind (via `Bindings.xml`, under Game Menu → Key Bindings → Healium) and a click on the banner both send a fixed message to party chat:
  - `OOM - Don't pull, I need to drink!` when the OOM text is showing
  - `Mana getting low` otherwise
- The addon can't tell which text is visible, because the alpha is secret. So there are **two bindings**, "Announce low mana" and "Announce OOM". The banner gets a left-click / right-click pair for the same two messages.
- Pressing the key or clicking is a hardware event, which gives the best chance that chat is allowed.
- If the spike shows the engine can format secret values into a sendable string, add `{pct}% | {cur} / {max}` to the message. Otherwise the message has no numbers.
- If the spike shows party chat is blocked inside instances even with a hardware event, the announce only works outside instances. Inside an instance, the banner says so in its tooltip.

**3. Optional, only if the spike shows `noMana` is readable: an automatic message outside instances.**
- `UnitPowerMax` is readable, and Forever's ranked spells have fixed costs. When a spell you can't afford costs at least 20% (or 10%) of your max mana, mana must be below that point. Spells exactly at those percentages are unlikely, so this is a coarse signal.
- Each threshold fires once and re-arms after a successful cast of that spell.
- Defaults to **off**, so nobody's party gets spammed without opting in.

## Phase 7: Build and release pipeline

The pipeline itself is built in Phase 0. This phase is the first public release.

### Versioning
- Starts at **1.0.0**. The upstream 3.7.8 numbering is dropped.
- **The version lives in git tags, not in committed files.** `main` is protected, and CI never pushes to it, so CI can't commit a version bump back. Instead:
  - The committed TOC and `HealiumVersion.lua` carry a placeholder, `@version@`.
  - The build script works out the next version and writes it into the **staged copy** only. The repo files are never modified.
- Next version = latest `vX.Y.Z` tag, bumped according to the commits since that tag, using the Conventional Commits types already used in WhisperInfo:
  - Any `BREAKING CHANGE` or `type!:` → major
  - Any `feat:` → minor
  - Otherwise → patch
  - No tags yet → `1.0.0`
- To force a level, set `BUMP=major|minor|patch`.

### `scripts/build.sh`
The one script used both locally and by CI. A `Makefile` wraps it (`make test`, `make build`, `make release`).

1. `luac -p` over every file the TOC lists, then `lua tests/smoke.lua` for each UI style.
2. Compute the version, as above.
3. Stage `Healium/` (or `HealiumForever/`, see open question 1) into `dist/stage/<AddonName>/`. Replace `@version@` with the computed version, and copy only the files the TOC lists plus the TOC itself.
4. Zip to `dist/<AddonName>-<version>.zip`. The zip extracts to `Interface/AddOns/<AddonName>/`.
5. Print the version, for CI to read.

Running `make build` locally produces the zip without tagging or publishing anything.

### `scripts/release.sh`
Used by CI. It can also run locally (`make release`), but locally it asks for confirmation before publishing.

1. Run `build.sh`.
2. Generate release notes from the commit subjects since the last tag, grouped into features and fixes.
3. Create and push tag `v<version>`, then run `gh release create v<version> dist/*.zip --notes-file ...`.
4. Upload to CurseForge with the upload API:
   ```
   POST https://wow.curseforge.com/api/projects/$CF_PROJECT_ID/upload-file
   Header: X-Api-Token: $CF_API_TOKEN
   multipart: metadata={"changelog":..., "changelogType":"markdown",
                        "displayName":"<AddonName> <version>",
                        "gameVersions":[<id>], "releaseType":"release"}
              file=@dist/<AddonName>-<version>.zip
   ```
   The Forever game-version ID comes from `GET https://wow.curseforge.com/api/game/versions`. Look it up once and store it as `CF_GAME_VERSION_ID`. **We still need to check that CurseForge has a WoW Forever game version at all.** If it doesn't, CurseForge publishing waits until it does, and GitHub releases continue on their own.
5. Skip the CurseForge step, with a warning, when `CF_API_TOKEN` isn't set. Local test builds then never publish by accident.

### Secrets
- **Locally:** `.env` at the repo root, which is in `.gitignore`. `release.sh` loads it if it's present. Commit a `.env.example` with these keys and empty values:
  ```
  CF_API_TOKEN=
  CF_PROJECT_ID=
  CF_GAME_VERSION_ID=
  ```
- **CI:** GitHub secret `CF_API_TOKEN`, plus repository variables `CF_PROJECT_ID` and `CF_GAME_VERSION_ID`. These two aren't secret.
- The token is created at CurseForge → Account → API Tokens. The project has to exist and be approved on CurseForge before the first upload, which is a manual one-time step.

### `.github/workflows/release.yml`
- **On a pull request:** install Lua 5.1 and run `make test`. This is the required status check for merging.
- **On push to `main`** (a merged PR): run `make test`, then `scripts/release.sh`.
  - Permissions: `contents: write` (for the tag and the release).
  - Environment: `CF_API_TOKEN` from secrets, the other two from vars.
  - Checkout uses `fetch-depth: 0`, so the version calculation can see the tags.
- A docs-only merge would still bump the patch version. To avoid that, the workflow skips when the only paths changed are `docs/**` or `*.md`.

### Also in this phase
- Write a README in the WhisperInfo style.
- `changelog.txt` comes from the release notes instead of being kept by hand.

## Open questions (decide in Phase 0)

0. **Permission to publish.**
   - Healium includes no license file, so by default all rights are reserved by its maintainer, Engee (it's based on FB Healbox by Dourd).
   - A public GitHub release or a CurseForge project of a fork needs **Engee's written permission**, or a license from them. CurseForge's moderators also check this.
   - Renaming the addon doesn't change this, because the code is still derived from theirs. A **public** GitHub repo counts as distribution too.
   - **Decision (accepted risk):** a **public** GitHub repo with public releases, without asking for permission first. Engee will be asked for approval once there is a working prototype. Mitigations:
     - The README credits Engee (Healium) and Dourd (FB Healbox) at the top and links to the original Healium. It states that this is an unofficial fork and that the rights belong to the original authors.
     - The repo adds **no license file**. We can't grant a license to code we don't own.
     - The CurseForge step stays off until Engee approves (leave `CF_API_TOKEN` unset). Publishing a fork on CurseForge without approval would also break CurseForge's rules.
     - If Engee or GitHub asks for removal, make the repo private straight away.
1. **Addon identity.**
   - Options:
     - Keep the folder and SavedVariables name `Healium`: existing settings carry over. CurseForge or WowUp may overwrite it with upstream Healium. It also can't be a separate CurseForge project, because the "Healium" name is taken.
     - Rename it to `HealiumForever`: it's safe from updaters, but settings start fresh, and running both together must be prevented.
   - **Decided:** rename to **Healium Forever** (folder `HealiumForever`), keeping the SavedVariables names `Healium` / `HealiumGlobal`. An automatic import isn't possible: the game loads saved settings from a file named after the addon folder (`HealiumForever.lua`), so the fork never sees `Healium.lua`. The README tells players to copy the file once instead, as WhisperInfo's does.
2. **Scope.**
   - **Decided: Forever only.**
     - The fork ships one TOC, built from `Healium_Camelot.toc`.
     - Drop `classic/` and the other TOCs.
     - Retail isn't tested.
     - The `Healium_IsForever` branches can later be simplified to their Forever paths, but only where that removes dead code.
3. **The minimap settings gesture.** **Decided: right-click**, plus the "Open Settings" menu entry. Moving the button is left-drag only.

## Suggested PR order
1. Phase 0 tooling and repo setup.
2. Phase 1 (small, independent).
3. Phase 2 (largest).
4. Phase 3.
5. Phase 4.
6. Phase 5.
7. Phase 6.

Each PR is playtested in the Forever client before the next one starts. The smoke test only catches Lua errors, not secure-frame or secret-value problems.

## Sources
- [ForeverPlusPlus Forever API notes](https://github.com/xIGBClutchIx/ForeverPlusPlus/blob/main/docs/forever-api.md)
- [forever-addon-kit](https://github.com/Thunderz96/forever-addon-kit)
- [WoW Forever addon restrictions (fan site)](https://wowforevertierlist.com/addons/restrictions)
- [EllesmereUI minimap buttons code](https://github.com/EllesmereGaming/EllesmereUI/blob/main/EllesmereUIMinimap/EUI_Minimap_Buttons.lua) and [PR #2279](https://github.com/EllesmereGaming/EllesmereUI/pull/2279)
- WhisperInfo, local reference: `Styles.lua`, `Settings.lua`, `Minimap.lua`, `Makefile`, `tests/smoke.lua`
