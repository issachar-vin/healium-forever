# In-Game Testing: Healium Forever

Nothing in Healium Forever has been tested in the Forever client yet. Automated tests (`make lint`, `make test`) only catch Lua errors against a fake game API. They can't check secure frames in combat, secret values, Aura Containers, chat, EllesmereUI or how anything looks.

Work through the sections in order:
1. Setup
2. The probe, which answers the open API questions
3. The new features
4. A regression pass over existing Healium features
5. Send the results

Each check has an ID (for example **M3**). Report results by ID.

---

## 0. Setup

| Step | Do |
|---|---|
| S1 | Install the latest `HealiumForever-<version>.zip` from [Releases](https://github.com/issachar-vin/healium-forever/releases) into the Forever client's `Interface/AddOns/`. You should have `Interface/AddOns/HealiumForever/`. |
| S2 | Disable the original **Healium** in the AddOns list. |
| S3 | Optional: keep your Healium setup by copying the settings files (see README, "Keeping your Healium settings") before logging in. |
| S4 | Turn on Lua error display: type `/console scriptErrors 1`. If BugSack/BugGrabber run on Forever, use those instead. |
| S5 | Note your client build: `/run print(GetBuildInfo())`. You'll send it with the results. |
| S6 | Make two macros and put them on your action bar, so you can run commands in combat: `/hlm probe` and `/hlm probe chat`. |

**Best character for testing:** a **priest** with Power Word: Shield learned and some mana. Most checks work on any class. The Weakened Soul checks (section 3, W) need a priest.

**For the group tests:** someone willing to be in a party with you, ideally for one dungeon run. Warn them that `/hlm probe chat` posts three test lines in party chat.

---

## 1. Startup checks

| ID | Check | Expected |
|---|---|---|
| B1 | Log in. | Chat shows `Healium Forever <version> Loaded`, and no Lua errors. |
| B2 | Enable the original Healium too, then `/reload`. | A warning says the original Healium is enabled. Disable it again and `/reload`. |
| B3 | Type `/hlm`. | The command list prints, including the `probe` line. |
| B4 | If you did S3: check your old button setup. | Your Healium spells and frame setup are there. |

---

## 2. The probe: answers to the open API questions

These results decide whether the Weakened Soul display and the mana banner work as built, or need changes.

Each run prints to chat and is also saved to `HealiumGlobal.ProbeLog`. **Run every scenario before you `/reload` or log out.** The log keeps every run, so you don't need to clear it in between.

### Commands

| Command | Tests |
|---|---|
| `/hlm probe` | Mana values, reading mana back off a bar, curves, spell usability (button 1 needs a spell assigned) |
| `/hlm probe chat` | Party chat sending: typed, delayed 1 second, and formatted from a secret value. Needs a party. |
| `/hlm probe aura` | Shows a test box with six lettered columns, each asking the game for your auras a different way: A all debuffs, B debuffs you cast, C debuffs cast by any player, D Weakened Soul by spell ID (group), E Weakened Soul by spell ID (slot), F Power Word: Shield (a check that the box works). Running it again toggles it. |
| `/hlm probe debuffs` | Lists every debuff on you, and your own buffs, with their real spell IDs. Readable out of combat. |
| `/hlm probe clear` | Empties the saved log. Only use it if you want to start over. |

### Scenarios

Run the listed commands in each scenario. "Macro" means press the macro button, which is the only way to run a command during combat.

| ID | Scenario | Run |
|---|---|---|
| P1 | Solo, open world, out of combat | `/hlm probe` |
| P2 | Solo, open world, **in combat** (attack a mob) | macro `/hlm probe` |
| P3 | Solo, out of combat: run `/hlm probe aura` once (it also logs the Weakened Soul and PW:S spell names, on any class). As a priest, then cast **Power Word: Shield on yourself** and right-click the shield buff to cancel it. | With the shield up, column F shows it. After cancelling, note **which letters (A-E) show Weakened Soul**. Leave the box open for P4. |
| P4 | Same as P3, but **in combat** | Cast PW:S on yourself in combat and watch the test display (already open from P3). |
| P5 | **In a party**, open world, out of combat | `/hlm probe`, `/hlm probe chat` |
| P6 | In a party, open world, **in combat** | macro `/hlm probe`, macro `/hlm probe chat` |
| P7 | In a party, **inside a dungeon**, out of combat | `/hlm probe`, `/hlm probe chat` |
| P8 | In a party, inside a dungeon, **in combat** | macro `/hlm probe`, macro `/hlm probe chat` |

For P5 to P8, also note which test lines **your party member actually saw** in chat. The addon can't tell whether a message really arrived.

---

## 3. New features

### M: Minimap button

| ID | Scenario | Do | Expected |
|---|---|---|---|
| M1 | **Without** EllesmereUI | Look at the minimap. | A round Healium button (holy hand icon) sits on the minimap edge. |
| M2 | Without EllesmereUI | Left-click and drag it. | It slides around the minimap edge, and stays there after `/reload`. |
| M3 | Either | Left-click. | The Healium menu opens. |
| M4 | Either | Shift + left-click. | All Healium frames hide; again shows them. |
| M5 | Either | Right-click. | The settings window opens. |
| M6 | Either | Hover. | The tooltip lists left-click, shift-left-click, right-click and drag. |
| M7 | **With** EllesmereUI | Log in fresh, open EllesmereUI's minimap "Addon Buttons" drawer. | The Healium button is in the drawer, not on the minimap edge. |
| M8 | With EllesmereUI | `/reload`, open the drawer again. | Still in the drawer. |
| M9 | With EllesmereUI | From inside the drawer: left-click, shift-left-click, right-click. | The menu, toggle and settings all work. The menu stays visible and clickable. |
| M10 | With EllesmereUI | Try to drag the button inside the drawer. | It stays in its drawer slot. |
| M11 | With EllesmereUI | Settings > General > untick **Show Minimap button**, then tick it again. | Unticked: gone from the drawer. Ticked: back in the drawer. |
| M12 | With EllesmereUI, if it lets you keep a button on the minimap row ("ungrouped") | Ungroup Healium's button. | It stays on the row and EllesmereUI's shift-drag moves it. |

### SW: Settings window

| ID | Do | Expected |
|---|---|---|
| SW1 | `/hlm config` | The settings window opens. |
| SW2 | Game Menu > Options > AddOns > Healium Forever | A page with an **Open Settings** button that opens the window and closes the options. |
| SW3 | Open the menu (left-click the minimap button) > **Open Settings**. | The window opens. |
| SW4 | Visit every sidebar page: General, Bars, Buttons, Buffs & Debuffs, Frames, Alerts, Button Profiles, Frame Layouts, About. | Each page shows its controls, nothing overlaps, and long pages scroll. |
| SW5 | Hover over several checkboxes and sliders. | A tooltip explains each one. |
| SW6 | Flip every checkbox on General, Bars, Buffs & Debuffs and Frames, one at a time. | Each takes effect straight away on the frames (see section 4 for what each does). |
| SW7 | Buffs & Debuffs: untick **Enable Debuff Warnings**. | Its four sub-options grey out and can't be clicked. |
| SW8 | Buttons: open each "Button N" dropdown, scroll the list with the mouse wheel, and pick a spell. Also pick **No Spell**. | The list shows your class spells with icons, and the button on the frames changes to match. |
| SW9 | Buttons: move the **Buttons** slider. | The number of heal buttons on the frames changes. |
| SW10 | Enter combat with the window open. | The window closes. |
| SW11 | In combat, `/hlm config` or right-click the minimap button. | It refuses: "Settings can't be opened during combat." |
| SW12 | Drag the window by its title, press Esc. | It moves; Esc closes it. |
| SW13 | Close and reopen. | It reopens on the page you last had open. |

### ST: UI styles

Do this once for **each** style: WoW Forever, EllesmereUI, Classic WoW UI, Blizzard (Retail).

| ID | Do | Expected |
|---|---|---|
| ST1 | Settings > General > **UI style**: pick the style. | A prompt asks to reload. Accept it. If nothing happens, type `/reload`. |
| ST2 | After the reload, open settings. | The window, buttons, checkboxes (switches in EllesmereUI), sliders, dropdowns and tabs all use that style. |
| ST3 | Look at the unit frames (show the Party and Me frames). | WoW Forever: unchanged Healium look. Classic: gold-trimmed caption bars. Blizzard: dark caption bars with a thin grey border. EllesmereUI: flat dark captions, flat bars, hairline borders, cropped button icons. |
| ST4 | EllesmereUI style, with EllesmereUI installed | The text uses EllesmereUI's font. |
| ST5 | Each style | Take one screenshot of the settings window and one of the unit frames. |

### BR: Bar sizes (Settings > Bars)

| ID | Do | Expected |
|---|---|---|
| BR1 | With default settings, compare to the original Healium. | It looks the same: thin vertical mana bar on the left, health bar beside it. |
| BR2 | Move **Health bar width** across its range. | The rows get wider or narrower, the buttons stay beside the bar, and the caption bar matches the width. |
| BR3 | Move **Health bar height**. | The bars get taller or shorter. Rows never get shorter than the heal buttons, and short bars sit centred. |
| BR4 | Set **Mana bar** to Horizontal. | The mana bar moves under the health bar, at the same width. |
| BR5 | Move **Mana bar size** in both orientations. | It changes the mana bar's width when vertical, and its height when horizontal. The label changes to match. |
| BR6 | Untick **Show Mana** (Bars page), in both orientations. | The health bar takes the mana bar's space. |
| BR7 | Check the incoming-heal bar, the threat border and a cure-debuff highlight at a non-default size. | They fit the resized health bar and row. |
| BR8 | In combat, have someone join the party, or show a new frame. | The new row may look the default size until combat ends, then it matches your settings. No errors. |
| BR9 | Frame Layouts: save a layout, change the bar sizes, load the layout. | The bar sizes go back to the saved ones. |

### W: Weakened Soul (priest)

Prerequisite: Power Word: Shield on one of your heal buttons, and Show Buffs on. PW:S is a normal Healium button and a normal buff: nothing about it is special.

| ID | Do | Expected |
|---|---|---|
| W1 | Shield a party member (or yourself on the Me frame). | The shield icon shows in the buff row to the left of their row, like any other buff you cast. Weakened Soul also shows there as its own icon. |
| W2 | On yourself: right-click your shield buff to cancel it. On others: let the shield absorb damage until it breaks. | The shield icon goes; Weakened Soul stays, with its timer, until it expires. |
| W3 | Do W1 and W2 **in combat**. | Same result. |
| W4 | Another priest shields your party member. | Their Weakened Soul also shows. |
| W5 | Untick Settings > Buffs & Debuffs > **Show Weakened Soul**. | Weakened Soul no longer shows; the shield buff still does. |
| W6 | On a non-priest | The Show Weakened Soul option is greyed out. |
| W7 | If Weakened Soul never shows | Send the `/hlm probe aura` results (P3, P4). |

### SH: Shields on the health bar (Settings > Bars)

| ID | Do | Expected |
|---|---|---|
| SH1 | Shield a player who is **missing health**. | A shield bar fills the missing part of their health bar, starting at the edge of their current health. |
| SH2 | Shield a player at **full health** (or with less missing health than the shield). | The part that doesn't fit shows over their current health, from the right end of the bar. |
| SH3 | Look at the name and health % while shielded. | Still readable on top of the shield. |
| SH4 | With EllesmereUI's unit frames installed | The shield uses EllesmereUI's striped shield texture. Without them, a plain bar. |
| SH5 | Do SH1 and SH2 **in combat**. | Same result, no errors. |
| SH6 | Untick **Show Shields**. | No shield bars. |

### C: Colors (Settings > Bars > Colors)

| ID | Do | Expected |
|---|---|---|
| C1 | Click each swatch and pick a color: Health bar, Health bar background, Incoming heals, Shields, Mana bar, Mana bar background. | The game's color picker opens; the frames change as you pick. Opacity works for the ones that have it. |
| C2 | Cancel the color picker. | The color goes back. |
| C3 | Tick **Use Class Colors**. | Class colors override the health bar color; untick to get yours back. |
| C4 | **Reset colors**. | Everything goes back to Healium's original colors. |
| C5 | `/reload`. | Your picked colors are kept. |

### L: Layout and look

| ID | Do | Expected |
|---|---|---|
| L1 | Settings > Bars > **Row spacing** | The gap between player rows grows and shrinks in every frame. |
| L2 | New character, or `/hlm reset profiles`: check Settings > Frames > **Party Frame Order**. | It defaults to **Tank-Healer-DPS**. In a dungeon-finder group the tank is first and the healer second. (Manually formed groups have no assigned roles, so they don't sort.) |
| L3 | EllesmereUI style: look at the settings switches. | Rounded pill switches like EllesmereUI's own settings: grey when off, accent-colored when on, with a knob that slides. Other styles use checkboxes. |
| L4 | EllesmereUI style: look at the X on each frame's caption bar. | A dim flat "×" that brightens on hover, matching the settings window. |

### MB: Mana banner (Settings > Alerts)

Lower your mana by casting spells.

| ID | Scenario | Do | Expected |
|---|---|---|---|
| MB1 | Solo | Drop below 20% mana. | No banner. It only shows in a group. |
| MB2 | In a party | Above 20% mana | No banner. |
| MB3 | In a party | Drop below 20%. | **LOW MANA** banner, with your mana percentage. |
| MB4 | In a party | Drop below 10%. | The banner switches to **OOM**. |
| MB5 | In a party | Left-click the banner. | Party chat: "Mana getting low", plus numbers if the game allows them. Note exactly what was sent. |
| MB6 | In a party | Right-click the banner. | Party chat: "OOM - Don't pull, I need to drink!", plus numbers if allowed. |
| MB7 | Options > Keybindings > Healium Forever | Bind both announces, then press the keys. | Same messages as MB5 and MB6. |
| MB8 | **Inside a dungeon**, in and out of combat | Repeat MB3 to MB7. | Note whether the messages reach your party (they'd go to instance chat in a dungeon-finder group). |
| MB9 | Alerts page | Tick **Unlock banner to move it**, drag it, untick. Then **Reset banner position**. | It shows while unlocked, stays where you put it, and goes back to the top of the screen after a reset. |
| MB10 | Alerts page | Untick **Show mana percentage**, then **Show mana banner**. | The percentage hides; then the whole banner stops showing. |

### PL: Button Profiles and Frame Layouts

| ID | Do | Expected |
|---|---|---|
| PL1 | Button Profiles: **Add New Button Profile...**, name it. | It appears in the list with a green status line. |
| PL2 | Change a button, select the profile, **Load Button Profile**, confirm. | Your buttons go back to the saved setup. |
| PL3 | Overwrite, Rename and Delete the profile. | Each asks to confirm, and the list updates. |
| PL4 | Log in on another character of the same class. | The profile is there. |
| PL5 | Frame Layouts: repeat PL1 to PL3, moving and showing or hiding frames in between. | Loading restores positions, visibility, scale and bar sizes. |
| PL6 | Try loading either one in combat. | It refuses with a warning. |

---

## 4. Regression: existing Healium features

These come from upstream Healium and should behave exactly as they did before. A quick pass is enough; note anything that differs.

| ID | Check | Expected |
|---|---|---|
| R1 | Left-click a heal button on a row. | Casts that spell on that row's player. |
| R2 | Right-click a heal button. | Casts that spell on your current target. |
| R3 | Left-click a player's name bar. | Targets them. |
| R4 | Drag a spell, macro or item from your spellbook or bags onto a heal button. | The button takes it. A lower spell rank dragged from the spellbook stays at that rank. |
| R5 | Shift-drag a heal button off. | Picks up its spell. |
| R6 | A player out of range / you lack mana | The button icon tints red / blue. |
| R7 | Cast a spell with a cooldown. | The button shows the cooldown sweep. |
| R8 | Hover a heal button. | The spell tooltip plus "Target: name". |
| R9 | Health bar: take damage, die. | Health and percentage update; "dead" shows. |
| R10 | Cast a heal with a cast time on someone. | The dark green incoming-heal bar shows. |
| R11 | Someone gets aggro on a mob. | Threat border around their row. |
| R12 | Dungeon-finder roles, raid target marks | Role icons and raid icons show. |
| R13 | A party member gets a debuff you can cure. | Their row and the matching cure button highlight, with the debuff icon on the button. |
| R14 | Cast a buff or HoT from your buttons. | It shows to the left of the row. |
| R15 | Frames: show Party, Pets, Me, Friends, Target, Focus, Group 1-8, Damagers, Healers, Tanks (Settings > Frames, or `/hlm show party` etc.). | Each frame shows the right players. |
| R16 | `/hlm friends add <name>`, `/hlm friends show`, `/hlm friends remove <name>` | The Friends frame and list update. |
| R17 | Settings > Frames > **Party Frame Order**: Tank-Healer-DPS | The party frame sorts by role (applies after combat if changed in combat). |
| R18 | Drag a frame by its caption, right-drag a row. Then tick **Lock Frame Positions**. | Frames move; once locked, they don't. |
| R19 | **Hide Captions**, **Hide Close Buttons**, **Use Class Colors**, **Opaque Healthbar Background**, **UPPERCASE names** | Each does what its name says. |
| R20 | Settings > General > **Scale** | All frames scale. |
| R21 | `/hlm toggle`, `/hlm reset frames` | Frames hide/show; frames move back to the screen centre. |
| R22 | `/hlm reset profiles`, then `/hlm reset all` | Buttons reset; then all settings reset without a `/reload`. |
| R23 | Respec or switch talent group (if you have two). | Each spec keeps its own buttons. |
| R24 | With Clique installed: tick **Enable Clique Support**. | Clique bindings work on the health bars. |

---

## 5. What to send back

1. **The results.** For each ID: pass, fail or skipped. For each failure, say what you did and what happened instead. The template below works.
2. **The probe log and saved settings.** Log out first, so the game writes the files, then send:
   - `WTF/Account/<account>/SavedVariables/HealiumForever.lua`, which holds `HealiumGlobal.ProbeLog`
   - `WTF/Account/<account>/<realm>/<character>/SavedVariables/HealiumForever.lua`, for the character you tested on
3. **Party chat** for P5 to P8 and MB5 to MB8: which test lines your party member actually received. A screenshot of their chat or yours is fine.
4. **Lua errors:** the full text of any error, copied from the error window or BugSack, with the ID you were on.
5. **Screenshots** from ST5 (4 styles × settings window and unit frames), plus anything that looks wrong.
6. **Environment:** the client build from S5, whether EllesmereUI was installed (and its version), and your class and level.

### Results template

```
Build: 1.60.1 70xxx        EllesmereUI: yes/no (version)        Class/level:

ID    Result   Notes
B1    pass
M7    fail     button stayed on the minimap edge after login; fine after /reload
W2    pass
...
```
