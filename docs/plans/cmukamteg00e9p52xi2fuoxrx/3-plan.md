# Weapon loadout: 3 Main + 3 Sub slots with Q/E cycling and persistence

## Summary for the owner

**What changes for the player.** The ship menu gets six large frames at the top: three main weapons and three sub-weapons. This is the combat loadout. The full weapon lists stay below it. You pick a frame, then a weapon from the matching list. In flight, E steps through the three main weapons and Q through the three sub-weapons, skipping empty frames. The loadout is remembered after a restart. Weapons fire exactly as they do today.

**What gets built.** The loadout memory, the six frames, the pick-a-weapon flow, a clear "empty slot" picture for the menu and the in-flight display, and tests. Two pictures of the planned menu are saved with this plan.

**Left out.** New weapons (Harpoon, Drones and so on), unlocking sub-weapons, mouse wheel, direct hotkeys, gamepad.

**Main risks.** Nobody can see the real menu here, so it needs your eyes once it is built. Players who own four or five main weapons can only cycle three of them. If the save of unlocked weapons is ever lost, main slots can load empty and the ship cannot shoot until you pick a weapon in the menu.

**Choices for you** (the default is what gets built unless you say otherwise):
1. Should a newly collected weapon go into an empty slot by itself? *Default: no, you place it in the menu.*
2. If you pick a weapon that is already in another slot, refuse it or swap the two? *Default: refuse and say where it is.*
3. Should the game refuse to empty the last main weapon? *Default: yes.*
4. Should the game remember which slot was active after a restart? *Default: yes.*
5. Is a little new art fine? *Default: yes, one redrawn "empty slot" picture and a white copy of the existing module frame, so it can be coloured. Nothing else.*

## For every task

Spec: `docs/ideas/cmukal7cu008nmr2xvyvt5ein/EPIC_01_WEAPON_LOADOUT_UI.md`. Order: t1, art, t2, t3, t4, t5. Every task leaves the game playable and the gate green.

**Shared names**
- `&""` means "empty slot" / "no weapon" everywhere.
- Main ids are `UpgradeState.ALL_IDS`: `default`, `sniper_shot`, `spread`, `gatling`, `mining_laser` (`default` is displayed as "Standard"). Data: `WeaponModeResource`, `assault/scenes/player/weapons/modes/<id>.tres`.
- Sub ids are `SubWeaponResource.ALL_IDS`: `missile_barrage`, `homing_missile` (t1). Data: `assault/scenes/player/weapons/sub_weapons/<id>.tres`. Never hard-code "2 subs" or "5 mains": the next epic adds more of both.
- The store is the autoload `LoadoutState` (`global/autoloads/loadout_state.gd`, t2), the document's "LoadoutManager". It holds ids only and never touches a weapon node:

```gdscript
enum Kind { MAIN, SUB }
enum Reject { OK, BAD_SLOT, UNKNOWN, WRONG_KIND, LOCKED, DUPLICATE, LAST_MAIN }
const SLOT_COUNT := 3
signal slot_changed(kind: int, slot: int, id: StringName)   # after an assign or a clear
signal active_changed(kind: int, id: StringName)            # the active weapon of that kind changed
func get_slot(kind: int, slot: int) -> StringName
func get_slots(kind: int) -> Array[StringName]              # a copy, always 3 long
func find_slot(kind: int, id: StringName) -> int            # -1 when not equipped, and for &""
func get_active_index(kind: int) -> int                     # -1 when all three are empty
func get_active_id(kind: int) -> StringName                 # &"" when none
func is_available(kind: int, id: StringName) -> bool
func check_assign(kind: int, slot: int, id: StringName) -> int   # a Reject; id &"" asks "may this slot be emptied?"
func assign(kind: int, slot: int, id: StringName) -> bool        # id &"" empties the slot
func clear(kind: int, slot: int) -> bool                         # same as assign(kind, slot, &"")
func cycle(kind: int) -> StringName                              # next occupied slot, wraps
func set_active_slot(kind: int, slot: int) -> bool               # refuses an empty slot
```

- Slots are 0..2 in code and 1..3 on screen ("MAIN 1").
- `WeaponState` (main) and `RocketState` (sub, `warhead_missile_shooting_state.gd`) follow the loadout from t3 on. Weapon mechanics stay in them, and firing code is never edited in this epic.
- Signal arities that must not change: `WeaponState.weapon_changed(mode)`, `RocketState.weapon_changed(icon)`, `EventBus.player_weapon_changed(mode)`, `EventBus.player_rocket_changed(icon)`. `mode` may be `null` (no main weapon).

**Tests**
- Write the failing test first. Read `tests/README.md` (save sandbox, signal arity, orphans, gate time).
- From t2 on, the pre-run hook gives the whole suite one fixed loadout: Main `[default, "", ""]`, Sub `[missile_barrage, homing_missile, ""]`, both active index 0, saved to a test-only file. A test that changes the loadout uses `tests/helpers/loadout_fixture.gd`: `LoadoutFixture.set_loadout(main, sub, main_active := 0, sub_active := 0)` before spawning the ship or menu, and `LoadoutFixture.pin()` in `after_each`. A test that changes unlocks snapshots and restores `UpgradeState._unlocked`, as `test_weapon_unlock_sources.gd` does.
- A test that opens the ship menu sets `get_tree().paused = false` in `after_each`.
- GUT time stays at or under 240 s and the gate output well under 1 MiB (`scripts/gate-time.sh`). Nothing here needs real-time waits. Run `scripts/check-test-leaks.sh` after adding an `await` or a script that names its own `class_name`.

**Conventions**
- Never hand-type or copy a `uid://`. Leave new references UID-less or mint one (`tests/README.md`).
- Declare signals with exactly what they emit (`test_signal_emit_arity.gd`). Use `push_warning`, not `push_error`, for bad save data.
- Menu positions below are art pixels (640×360) inside `ShipLayout`, which has `scale = 2`. Do not pre-multiply. The project filters textures with "nearest", so keep positions whole numbers.
- Art only through the `pixel-art-generation` skill; look at every image before using it.
- Finish with the `updating-project-docs` skill and `bash /agent/verify.sh`. If you depart from the plan in a way later work depends on, append a line to `docs/ideas/cmukal7cu008nmr2xvyvt5ein/DECISIONS.md`.

## 1. Problem

Today the ship menu (Tab) lists every unlocked main weapon and two fixed sub-weapons, and confirming a row switches to it at once. In flight, E steps through every unlocked main weapon and Q flips between the two missile types. Nothing is remembered: each scene starts on Standard and Missiles Barrage.

After this epic the player owns a combat loadout of three main and three sub slots, sees it at the top of the menu, fills it from the lists below, and cycles only those in flight. It survives scene changes and restarts. A saved weapon that is no longer available comes back as an empty slot, never as another weapon.

## 2. Design: data and flight

### 2.1 Sub-weapons get ids and one catalogue (t1)

Today a sub-weapon is an int, `RocketState._type` 0 or 1. Its names and menu icons are parallel arrays in `PlayerMenu` (`_SUB_WEAPON_NAMES`, `_SUB_WEAPON_ICONS`, `player_menu.gd:18-22`) and its HUD icons are `RocketState.warhead_icon` / `homing_icon`. A position cannot be saved safely or checked against a slot type.

- **New `SubWeaponResource`** (`class_name SubWeaponResource extends Resource`) at `assault/scenes/player/weapons/sub_weapons/sub_weapon.gd`, shaped like `WeaponModeResource`. Data only: `id: StringName`, `display_name: String`, `icon: Texture2D` (67×67 menu icon), `hud_icon: Texture2D` (32×32).
- **Two resources** beside it, with the names and textures used today:

| File | `display_name` | `icon` (`global/assets/sprites/player_menu_ui/ship_menu_ui/sub_weapon_icons/`) | `hud_icon` (`assault/assets/gui/weaponselector/`) | Launches |
|---|---|---|---|---|
| `missile_barrage.tres` | Missiles Barrage | `icon_ship_subweapon_missiles_barage.png` | `icon_warhead_missiles.png` | `_launch_warhead()` |
| `homing_missile.tres` | Homing Missile | `icon_ship_subweapon_homming_misile.png` | `icon_homing_missiles.png` | `_launch_homing()` |

- **Catalogue** on the class: `const ALL_IDS: Array[StringName] = [&"missile_barrage", &"homing_missile"]` and `static func load_id(id: StringName) -> SubWeaponResource`, which returns `null` for `&""` and unknown ids. It loads by path when called and preloads no `.tres` (that would be a cycle).
- **`RocketState`**: `_type` becomes `_active_id: StringName = &"missile_barrage"`. `get_type()` becomes `get_active_id()`. `select_sub_weapon(id: StringName)` does nothing when `id` is already active, accepts `&""`, and refuses an unknown id with `push_warning`. `_launch()` picks the launcher with a `match` on the id. The bodies of `_launch_warhead()` and `_launch_homing()` are not touched. `get_current_icon()` returns the resource's `hud_icon`, or `assault/assets/gui/weaponselector/icon_empty_slot.png` for `&""`.
- **Order of checks for `special_weapon`:** (1) `_active_id == &""`: return, silently; (2) cooldown running: return; (3) the jammer lock, `actor.allow_ability_press()`; (4) launch and start the cooldown. The empty check is first, so pressing the key with nothing equipped inside a jammer shows no "jammed" refusal and starts no cooldown.
- **Q** still flips between the catalogue's ids in t1 (next id in `ALL_IDS`, wrapping). t3 replaces that.
- **`PlayerMenu`**: the two arrays go. The sub list reads `SubWeaponResource.ALL_IDS`, confirming row `i` selects `ALL_IDS[i]`, and the highlighted row is `ALL_IDS.find(get_active_id())`. The list looks the same as before.

**Existing tests that use the numbers and must be edited in the same task** (they would not compile or would fail otherwise):

| File | Today | Becomes |
|---|---|---|
| `tests/integration/test_hijack_pulse.gd:281` (`_salvo()`) | `rs._type = type` | `rs.select_sub_weapon(SubWeaponResource.ALL_IDS[type])` |
| `tests/integration/test_seeking_ordnance.gd:223` (`_salvo()`) | `rs._type = type` | the same |
| `tests/integration/test_player_ability_lock.gd:621-627` | `for kind: int in [0, 1]` and `select_sub_weapon(kind)` | loops over `SubWeaponResource.ALL_IDS`; the `%d` in its messages becomes `%s` |
| `tests/integration/test_player_ability_lock.gd:666-668` | `var before: int = rs.get_type()` and `1 - before` | `var before: StringName = rs.get_active_id()`; after the press it is not equal to `before` and is in `ALL_IDS` |

Only the way the sub-weapon is chosen changes; no assertion about behaviour is loosened. `test_event_bus.gd` stays as it is.

### 2.2 `LoadoutState`: rules (t2)

A new autoload, `global/autoloads/loadout_state.gd`, registered in `project.godot` directly after `UpgradeState` because it validates against it in `_ready()`. Its interface is in *For every task*; its doc comment says it is EPIC_01's LoadoutManager. No other script uses it until t3, so the game plays as before.

**What `check_assign(kind, slot, id)` answers** (first match wins):

| Situation | Answer |
|---|---|
| `kind` is not MAIN or SUB, or `slot` is outside 0..2 | `BAD_SLOT` |
| `id` is `&""`, kind is MAIN, and this is the only occupied main slot | `LAST_MAIN` |
| `id` is `&""` otherwise (including a slot that is already empty) | `OK` |
| `id` belongs to the other kind | `WRONG_KIND` |
| `id` is in neither catalogue | `UNKNOWN` |
| `is_available(kind, id)` is false | `LOCKED` |
| `id` is in another slot of the same kind | `DUPLICATE` |
| anything else (including the id this slot already holds) | `OK` |

- `is_available(MAIN, id)` is `UpgradeState.is_unlocked(id)`. `is_available(SUB, id)` is "is in `SubWeaponResource.ALL_IDS`": sub-weapons have no unlocks today, and this is the one place the weapon epic changes when they do.
- `assign()` returns false and changes nothing when the answer is not `OK`. Assigning what the slot already holds, or emptying an empty slot, returns true with no signal and no save.
- **Active slot.** It always points at an occupied slot, or is -1 when all three are empty. Assigning into the active slot changes the active weapon. Assigning elsewhere does not. Emptying the active slot moves the active index to the next occupied slot, wrapping. Assigning into a kind whose index is -1 makes that slot active.
- **`cycle(kind)`** goes to the next occupied slot after the active one, wrapping 3 to 1, and returns the active id. With one or no occupied slot it does nothing and emits nothing. It is instant: no delay, no lockout.
- **Order inside one change:** update the arrays and index, save, emit `slot_changed`, then `active_changed` (only when the active id really changed). `set_active_slot()` and `cycle()` emit only `active_changed`.
- Duplicates are refused, not swapped: a swap would change a second slot the player did not touch, and the document asks for refusal.
- A newly unlocked weapon never enters a slot by itself.

### 2.3 `LoadoutState`: save file and first loadout (t2)

File `user://loadout.cfg` (a `ConfigFile`), section `[loadout]`: `version` (int, 1), `main_0`, `main_1`, `main_2`, `sub_0`, `sub_1`, `sub_2` (String, `""` = empty), `main_active`, `sub_active` (int). The path is held in `var save_path: String = SAVE_PATH`, so the test run can point it elsewhere. It is saved after every successful change, cycling included, as the other stores do.

**First loadout ("seed").** Main = the first three of `UpgradeState.unlocked_ids()`, Sub = the first three of `SubWeaponResource.ALL_IDS`, both active indices 0, missing entries empty. A fresh profile gets `[default, "", ""]` and `[missile_barrage, homing_missile, ""]`. **The seed is saved immediately**, so it happens once per profile. Without that, a weapon collected later would appear in the loadout after a restart only if the player had never pressed Q or E.

**What loading does, case by case:**

| Case | Result | Writes the file? |
|---|---|---|
| No file | Seed | Yes, once |
| `ConfigFile.load()` returns an error (for example a file cut off mid-write) | Seed + `push_warning` | Yes |
| File loads but has no `[loadout]` section (empty or garbage text loads "OK" with no sections) | Seed + `push_warning` | Yes |
| `version` missing, not an int, or not 1 | Read the slots with the rules below; the version alone never empties or fills a slot | No |
| A slot key is missing | That slot is empty, no warning | No |
| A slot value is not a String or StringName | Empty + warning | No |
| Unknown id, id of the other kind, or locked main weapon | Empty + warning | No |
| The same id twice in one kind | First stays, later one is empty + warning | No |
| Active index missing, not an int, out of range, or on an empty slot | First occupied slot, or -1 | No |
| All three main slots end up empty | Allowed: no main weapon, active -1 | No |

- An empty slot is never filled with another weapon. Do not copy `ShipModuleState._load()`, which keeps locked ids on purpose.
- "All main slots empty" can happen without anyone editing a file: `[spread, gatling, sniper_shot]` is a legal loadout, and if `upgrades.cfg` is lost, `UpgradeState` starts again with only `default`.
- A file with a bad entry is left as it is until the next change. If the weapon becomes available again before then, the player's own choice returns. That is accepted.
- `_ready()` calls `_load()`. No signals are emitted while loading.

### 2.4 The test suite never depends on the saved loadout (t2)

From t3 on, every new player ship starts on the saved active weapon. Dozens of test files build a player ship, the hub or level 1, so without a guard their results would depend on what was last saved on that machine. Difficulty had the same problem and is solved with a hook that runs before the suite. `.gutconfig.json` allows one such hook and `test_difficulty_suite_guard.gd` checks its path, so extend the existing `tests/hooks/pre_run_difficulty.gd`; do not rename it or add a key.

- **New `tests/helpers/loadout_fixture.gd`** (static functions, no `class_name`; use `const LoadoutFixture := preload(...)`):
  - `TEST_SAVE_PATH := "user://loadout_test.cfg"`.
  - `pin()`: sets the live `LoadoutState.save_path` to `TEST_SAVE_PATH` and writes the fixed loadout straight into its fields: Main `[default, "", ""]`, Sub `[missile_barrage, homing_missile, ""]`, both active 0. No signal, no file.
  - `set_loadout(main: Array[StringName], sub: Array[StringName], main_active := 0, sub_active := 0)`: the same with given values. Call it before spawning the ship or menu.
- **The hook** calls `pin()` after setting the difficulty. Presses in tests then save to the test file, never to the player's.
- **New guard test** `tests/integration/test_loadout_suite_guard.gd` (rows in the t2 test section).
- `tests/helpers/save_sandbox.gd` `PATHS` gains `user://loadout.cfg`, because tree-less instances in the unit test use the real path.
- A short *Loadout in tests* paragraph goes in `tests/README.md` beside *Difficulty in tests*.

### 2.5 In flight: E and Q cycle the loadout, and the HUD shows empties (t3)

**`WeaponState`** (`assault/scenes/player/states/weapon_state.gd`)
- `_ready()`: `_active_id = LoadoutState.get_active_id(LoadoutState.Kind.MAIN)`, connect `LoadoutState.active_changed`, then emit as today. `_first_unlocked_id()` goes: an empty loadout stays empty.
- `cycle_weapon` (E) calls `LoadoutState.cycle(Kind.MAIN)`. The `active_changed` handler ignores the other kind and calls `_switch_to(id)`.
- `_switch_to(id)` is the only way the weapon changes. It returns if `id == _active_id`; otherwise it sets the id, releases the beam, cancels the sniper charge, sets `_cooldown = 0.0` and emits: exactly the side effects of today's `select_weapon()`. It accepts `&""`. `_cycle()` and `select_weapon()` are deleted (their only callers are this file and the menu).
- The field `_active_id` keeps its name; several tests write it directly.
- With `&""`, `_modes.get(&"")` is null and every firing path already returns. `_emit_changed()` must now emit `null` instead of skipping it.

**`RocketState`** (`assault/scenes/player/states/warhead_missile_shooting_state.gd`)
- `_ready()`: `_active_id = LoadoutState.get_active_id(Kind.SUB)`, connect `active_changed`.
- `switch_weapon` (Q) calls `LoadoutState.cycle(Kind.SUB)`. The handler calls the existing `select_sub_weapon(id)`, which emits `weapon_changed(icon)` once per real change. Q is still never refused by the jammer lock.
- With no sub-weapon, `special_weapon` returns before the cooldown and lock checks: no launch, no cooldown, no refusal.

**HUD**
- `WeaponChip` (`assault/scenes/gui/weapon_chip.gd`): on `null` it shows `res://assault/assets/gui/weaponselector/icon_empty_slot.png` and the text `EMPTY` (today it would crash on `null`).
- `mission_hud.gd` needs no change: it already shows `RocketState.get_current_icon()` and follows `weapon_changed(icon)`.

**Unchanged:** the input map, `MovementController`, the dash lock. No mouse wheel and no weapon hotkeys exist, and none are added. The menu pauses the game, so Q and E do nothing while it is open.

**Existing test to look at:** `test_player_ability_lock.gd::test_switch_weapon_still_switches_while_locked` now goes through the live `LoadoutState`. It passes on the fixed test loadout, but that file must call `LoadoutFixture.pin()` in `after_each`.

### 2.6 Menu behaviour until the new flow lands (t3 adds it, t5 removes it)

From t3 on, the menu may not switch the gun behind the loadout's back, but the slot-picking flow only arrives in t5. In between, a newly collected weapon must still be usable. So confirming a row in either list does this, in a helper `PlayerMenu._equip_and_activate(kind: int, id: StringName)`:

1. If the weapon is already in a slot, make that slot active.
2. Otherwise put it in the first empty slot of its kind, or in the active slot when there is no empty one, and make that slot active.

This keeps today's "confirm a weapon to fly it". The highlighted row follows `LoadoutState.get_active_id(kind)`, and the menu refreshes it on `active_changed`. `connect_states(weapon, rocket)` keeps its signature because `mission_hud.gd` and tests call it.

In t5 the helper and its test are deleted: confirming a row while no slot is being filled then only shows a hint.

## 3. Design: menu

### 3.1 Slot art and state colours (art, t4, t5)

**Why new art.** `assault/assets/gui/weaponselector/icon_empty_slot.png` is 32×32 pixels of one dark navy, `#0d2030`: its contrast against the menu is only 1.1 to 1.2, so it looks like missing content. The module frame `global/assets/sprites/player_menu_ui/ship_menu_ui/menu_ship_modules_item_frame.png` (40×30) is one flat teal, `#04927a`, so multiplying it by the pink the lists use gives a dim blue, darker than an unselected frame.

**Two textures:**
1. `icon_empty_slot.png`, redrawn in place (same path and size, UID and `.import` kept; its only other user is the unused `weapon_selector.tscn`). Fully opaque `#001111` background, four corner brackets and a centred plus in `#04927a`, 2 px lines. The background is the colour of the slot plate, so it blends into the menu and stays readable over bright clouds in the HUD.
2. `global/assets/sprites/player_menu_ui/ship_menu_ui/loadout_slot_frame.png`, 40×30: the module frame with its opaque pixels turned white and its alpha unchanged. Tinting white gives the exact state colour.

Make both with PixelLab's exact pixel tools under the `pixel-art-generation` skill. No image generation is needed for lines this simple.

**One place for the numbers:** `global/ui/player_menu/loadout_slot_style.gd` (`class_name LoadoutSlotStyle`, constants and one static function):

| Constant | Value | Meaning | Contrast on the plate |
|---|---|---|---|
| `PLATE` | `#001111` | fill behind the icon | - |
| `RESTING` | `#04927a` | frame of a filled slot | 5.0 |
| `EMPTY` | `#03705d` | frame of an empty slot (plus the empty picture) | 3.2 |
| `CURSOR` | `#f2d94c` | the cursor is on this slot | 13.6 |
| `ASSIGNING` | `#ff5fae` | a weapon is being chosen for this slot | 6.9 |
| `ACTIVE_MARK` | `#a8fff0` | bar under the weapon now flown | 16.8 |

Also `FRAME` and `EMPTY_ICON` (the two textures) and `static func frame_color(assigning: bool, cursor: bool, empty: bool) -> Color`; the first true argument wins, otherwise `RESTING`. Yellow for the cursor and pink for the selection match the meaning those colours already have in the lists.

### 3.2 Menu layout in numbers (t4)

All numbers are art pixels in `ShipLayout`, origin top left. Checked by drawing the menu from the real sprites and the real font: see `docs/plans/cmukamteg00e9p52xi2fuoxrx/mockup/browse.png` and `assign.png`, and the script that drew them, `mockup.gd.txt`, in the same folder. **Open both pictures first; they are the target look.**

| Element | x | y | Size |
|---|---|---|---|
| Header "MAIN LOADOUT", font 10, `RESTING`, centred | 17 | 13 | 152 × 12 |
| Header "SUB LOADOUT" | 185 | 13 | 152 × 12 |
| MAIN frames 1, 2, 3 | 17, 69, 121 | 27 | 48 × 44 each, 4 px gaps |
| SUB frames 1, 2, 3 | 185, 237, 289 | 27 | 48 × 44 each |
| Caption line, font 10, white, centred | 17 | 73 | 320 × 14 |
| Main list | 16.5 | 93 | 153 × 198 (ends at 291) |
| Sub list | 184.5 | 93 | 153 × 198 |
| Module panel | unchanged | unchanged | unchanged |

The background's own black plates start at y 296, so nothing touches them.

**Inside a slot frame** (relative to its top left):

| Part | Position and size |
|---|---|
| Plate | `ColorRect` (3, 3), 42 × 38, `PLATE` |
| Weapon icon (67×67) | not centred, scale 0.5, at (7, 5). With the layout's scale of 2 that is one texture pixel per screen pixel |
| Empty picture (32×32) | not centred, scale 1, at (8, 6) |
| Active bar | `ColorRect` (12, 39), 24 × 2, `ACTIVE_MARK` |
| Frame | `NinePatchRect` over `loadout_slot_frame.png`, 48 × 44, all patch margins 8 |
| Number 1-3 | `Label` top right at (34, 3), 10 × 10, font 8, white, 3 px outline in `PLATE` |

**Lists.** `weapon_frame.tscn`: `FrameBackground` becomes a `NinePatchRect` over the same `weapong_list_frame.png` (patch margins: left 6, right 6, top 19, bottom 7), 153 × 198, centred on the node, so it gets shorter without smearing. The two list nodes move to y 192 (x 93 and 261 stay). The row pitch goes from 30 to 28 and `item_origin` becomes (0, -64.5). The list art's own 19 px teal header carries the caption "MAIN WEAPONS" / "SUB WEAPONS" (font 10, colour `PLATE`, set by a new `@export var title: String`). Inside it are 172 px, and six rows need 5 × 28 + 27 = 167.

**More than six rows.** Six rows are visible. `WeaponFrame` keeps all rows (the `MAX_ITEMS = 8` cut-off goes) and shows a window of six that follows the cursor. Rows outside the window are hidden. When a list has more rows than fit, the header also shows the cursor position, for example `7/8`, at its right edge. The next epic adds main weapons, so this is needed soon.

**Module list.** `ModuleList` opens over exactly this area (x 16-338, y 13-283) and is transparent. `_open_module_list()` must also hide the loadout panel and `_close_module_list()` show it again, beside the two lists it already hides.

### 3.3 The slots panel (t4 builds it, t5 drives it)

The menu stays `Node2D` with its own cursor. Moving it to Godot's focus system would mean redesigning it, which the document forbids.

- **`LoadoutSlot`** (`global/ui/player_menu/loadout_slot.gd` + `.tscn`, `Node2D`): one frame with the children `Plate`, `Icon`, `ActiveMark`, `Frame`, `Number`. `show_weapon(icon: Texture2D)` (`null` = empty picture) and `set_state(active: bool, cursor: bool, assigning: bool)`, which tints `Frame` with `LoadoutSlotStyle.frame_color(...)`.
- **`LoadoutSlotsPanel`** (`global/ui/player_menu/loadout_slots_panel.gd` + `.tscn`, `Node2D` at `ShipLayout/LoadoutSlotsPanel`, position (0, 0)): six slots named `Main0`, `Main1`, `Main2`, `Sub0`, `Sub1`, `Sub2`, the two headers and the `Caption` label. The caption cuts long text with an ellipsis.

```gdscript
func refresh() -> void                                       # reads LoadoutState for all six
func get_slot_node(kind: int, slot: int) -> LoadoutSlot
func set_cursor(kind: int, slot: int) -> void                # slot -1 = no cursor
func set_assigning(kind: int, slot: int) -> void             # slot -1 = none
func preview(kind: int, slot: int, id: StringName) -> void   # draw this weapon in the slot without equipping it
func clear_preview() -> void
func set_caption(text: String) -> void
```

- The panel calls `refresh()` in `_ready()` and on `LoadoutState.slot_changed` and `active_changed`. A refresh keeps the cursor, the assigning state and the preview.
- Icons: `WeaponModeResource.icon` for MAIN, `SubWeaponResource.icon` for SUB. Add `static func load_id(id: StringName) -> WeaponModeResource` to `WeaponModeResource` (null for `&""` or no file) and let `PlayerMenu` use it instead of its private `_load_mode()`.
- In t4 nothing calls `set_cursor`, `set_assigning` or `preview` yet. t4 tests them directly, and the caption shows the active main weapon, for example `MAIN 1: Standard`.

### 3.4 Picking a slot, then a weapon (t5)

It is the flow the module list already teaches: confirm on a slot, pick from a list, confirm or Esc. `PlayerMenu` gains `enum Focus { SLOTS, LISTS, ASSIGNING }` beside today's `_cursor_col` / `_cursor_row` and `_module_list_open`.

**Moving around**

| Focus | Key | Result |
|---|---|---|
| - | menu opens | `SLOTS`, on the active main slot (slot 1 when none) |
| SLOTS | left / right | across all six frames; right of SUB 3 goes to the module column, row 0 |
| SLOTS | down | `LISTS`, row 0 of the list under that group |
| SLOTS | confirm | `ASSIGNING` for that slot |
| LISTS, weapon list | up on row 0 | back to the slot last used in that group |
| LISTS | other moves | as today over main list, sub list, modules |
| LISTS, weapon list | confirm | nothing is equipped; caption `Pick a loadout slot above first` |
| LISTS, modules | confirm | opens the module list, as today |
| ASSIGNING | up / down | within the matching list only |
| ASSIGNING | left / right | nothing |
| ASSIGNING | confirm | see below |
| ASSIGNING | Esc or Tab | back to `SLOTS` on the same slot, nothing changed, event marked handled |
| SLOTS / LISTS | Tab | closes the menu |
| SLOTS / LISTS | Esc | not used by this menu, as today |

**While assigning**
- The slot's frame is pink. The matching list gets an extra first row, `Empty`, with the empty picture. The other list is dimmed as a whole. The cursor starts on the slot's current weapon, or on `Empty`.
- Every row asks `LoadoutState.check_assign(kind, slot, id)`, with `&""` for `Empty`. A row that is not `OK` is dimmed with the module list's locked tints, (0.30, 0.30, 0.32) and (0.50, 0.50, 0.52) under the cursor.
- The slot previews the weapon under the cursor when the row is `OK`. On a refused row it shows what is really equipped.
- **Confirm on an `OK` row:** `LoadoutState.assign(kind, slot, id)`, back to `SLOTS` on the same slot. **On a refused row:** nothing changes, focus stays, the reason stays in the caption.
- A main slot can only ever reach main weapons and a sub slot only sub-weapons, because only the matching list is reachable.
- Assigning does not change the weapon being flown unless the slot was the active one.

**Captions** (all fit in 320 px at font 10; the longest measures 224)

| Situation | Text |
|---|---|
| Slot with a weapon / empty slot | `MAIN 1: Standard` / `MAIN 3: empty` |
| Assigning, row is fine | `MAIN 3: Gatling  -  Space: equip   Esc: back` |
| Assigning, `Empty` row allowed | `MAIN 3: leave empty  -  Space: equip   Esc: back` |
| Refused, `DUPLICATE` | `Gatling is already equipped in MAIN 2` |
| Refused, `LAST_MAIN` | `At least one main weapon must stay equipped` |
| Browsing a list row | `Gatling: equipped in MAIN 2` or `Gatling: not equipped` |

**Row support.** `WeaponOption` gains `set_dimmed(value: bool)` and shows its name in `LoadoutSlotStyle.CURSOR` yellow when the cursor is on a row that is not dimmed (today's cursor tint barely shows on white text). `WeaponFrame` gains `set_row_dimmed(idx: int, value: bool)`. An icon's scale in a row becomes 27 px divided by its width for 67 px icons (0.4, as today) and 0.5 for the 32 px empty picture.

**Upkeep.** `populate()` throws the rows away, so after every rebuild (open, close, start or end of assigning, `UpgradeState.unlocked_changed`) re-apply cursor, highlight, dimming and preview. If the list changes while assigning, keep the cursor on the same weapon id. Closing the menu always ends assigning.

Delete the interim `_equip_and_activate()` helper and its test, which t3 added so that confirming a list row equipped the weapon at once.

## 4. Alternatives rejected

| Alternative | Why not |
|---|---|
| Extend `UpgradeState` | Mixes "what I own" with "what I equipped", and it knows nothing about sub-weapons |
| Extend `ShipModuleState` | One list per slot, no rule across slots, and its loading keeps locked ids: the opposite of the document's §9 |
| A loadout node on the player | Two ship scenes, and saving still needs an autoload |
| Swap on duplicate | Changes a slot the player did not touch; the document prefers refusal |
| Save the active slot only on exit | A crash would lose it. One small file write per key press is what the other stores do |
| Multiply the teal frame by a tint | Cannot make yellow or pink from teal |
| Frames at 2× the module frame (80 × 60) | Six need 480 px and 320 are free |

## 5. Build sequence

1. **t1** Sub-weapon ids and catalogue. Firing test first, green on today's code.
2. **art** Empty-slot picture, white frame, state colours, contrast test. Independent of t1.
3. **t2** `LoadoutState`, its save rules, and the fixed test loadout. Needs t1's catalogue.
4. **t3** E and Q follow the loadout; HUD empty state; interim menu confirm. Needs t2 and art.
5. **t4** Six frames above the shortened lists. Needs t3.
6. **t5** Pick a slot, then a weapon. Needs t4.

The document's §13 suggests building the menu first. The store comes first here because every other step reads it and it can be tested on its own. All of §13's steps still happen.

## 6. Tests

### 6.1 Tests for t1: sub-weapons

`tests/integration/test_rocket_state_launch.gd`, written first and green on today's code. **It chooses the homing missile only by a `switch_weapon` press** (`rs._on_action("switch_weapon")` on a fresh ship) and reads no type or id, so the same rows stay valid after t1 and t3. Real `player_fighter.tscn` and `player_ship.tscn`, physics off.
- Fresh ship: `special_weapon` adds 3 `WarheadMissile` at (-16, 26), (0, 36), (16, 26) from the ship, rotated with it (check at 0 and at 90 degrees), and starts `CooldownTimer`.
- After one Q press: `homing_count` `homing_missile` nodes, 7 px apart and centred, 15 px ahead; with two enemies the targets alternate, nearest first; with none `locked_target` is null.
- A second press during the cooldown adds nothing.
- Two Q presses are back on warheads.

Added after the refactor, same file:
- `select_sub_weapon(&"")`, then `special_weapon`: nothing launched, timer stopped. The same **with the ability lock on**: also no `ability_press_refused` signal. Control: with a sub equipped, the locked press does emit it.
- Every id in `SubWeaponResource.ALL_IDS` launches at least one node, so a new catalogue entry without a launcher fails.
- `select_sub_weapon(&"nonsense")` leaves the active id unchanged.

`tests/integration/test_sub_weapon_catalogue.gd`: every `ALL_IDS` entry has `<id>.tres` with the same `id`, a non-empty `display_name`, an `icon` and a `hud_icon`; every `.tres` in the folder is in `ALL_IDS`; `load_id(&"")` and `load_id(&"nonsense")` are null; boundary: the checking helper rejects an in-memory resource with a wrong id.

### 6.2 Tests for art: slot pictures and colours

`tests/unit/test_loadout_slot_art.gd`, using `contrast()` from `scripts/lib/sprite_edge.gd`. "Menu background" means `#000808`, `#011514` and the plate `#001111`; the worst of the three counts.
- `RESTING`, `CURSOR`, `ASSIGNING` and `ACTIVE_MARK` have contrast ≥ 4.5; `EMPTY` ≥ 3.0.
- `CURSOR` and `ASSIGNING` each have a higher contrast than `RESTING`: a selected frame is never the dimmest.
- `RESTING`, `CURSOR` and `ASSIGNING` are at least 0.5 apart from each other (distance of their r, g, b as a vector).
- `frame_color()`: all eight input combinations follow the order assigning, cursor, empty, resting.
- `icon_empty_slot.png` is 32×32; the pixels that differ from `PLATE` are 5-40 % of it, and each has contrast ≥ 3.0 against `PLATE`.
- `loadout_slot_frame.png` is 40×30, every opaque pixel is white, and its alpha equals the module frame's pixel by pixel.
- Boundary, must be rejected by the same helpers: a 32×32 image of plain `#0d2030` (the old picture), and the old pink, `#04927a` multiplied by (2.0, 0.5, 1.2).

### 6.3 Tests for t2: the loadout store

`tests/unit/test_loadout_state.gd`, on a tree-less `Script.new()` with `SaveSandbox`, like `test_ship_module_state.gd`. Unlocks come from the live `UpgradeState._unlocked`, snapshotted and restored.

*Rules*
- `get_slots()` is 3 long for both kinds and is a copy. Slots -1 and 3 give `BAD_SLOT`, and `get_slot()` there gives `&""`.
- A main id into SUB and a sub id into MAIN: `WRONG_KIND`, slot unchanged, no signal. Unknown id: `UNKNOWN`. Locked main: `LOCKED`.
- Duplicate: `DUPLICATE`, both slots unchanged, no signal. Same id into its own slot: true, no signal.
- `check_assign(MAIN, only occupied slot, &"")` is `LAST_MAIN`, and `clear()` there returns false. With two mains it is `OK`. Clearing an already empty slot: `OK`, true, no signal. Clearing the last sub: allowed, active -1.
- Clearing the active slot moves to the next occupied one, wrapping, with one `active_changed`. Assigning into the active slot emits `slot_changed`, then `active_changed`. Assigning elsewhere emits only `slot_changed`. Assigning into an all-empty kind makes that slot active.
- Cycle: `[a, "", c]` goes a, c, a. `[a, b, c]` wraps 3 to 1. One occupied or none: no signal, and none returns `&""`. `set_active_slot()` on an empty slot: false.
- `find_slot()`: the right index, -1 for an id that is not equipped and for `&""`.

*Saving and loading* (one row per line of the load table)
- Round trip of six slots and both active indices.
- No file: seed `[default, "", ""]` and `[missile_barrage, homing_missile, ""]`, and the file now exists. Four mains unlocked: the first three in catalogue order.
- **Seed once:** seed, unlock `spread`, load again in a new instance: slots unchanged.
- File cut off mid-value (`main_0="def` with no closing quote): seeds and saves. The engine logs a parse error here; claim it the way `tests/README.md` describes, or the row fails.
- Empty file and garbage text: seed and save.
- `version = 99` and no `version`: slots read normally.
- Missing key: that slot is empty, the others intact. An int value, an unknown id, a locked main, `homing_missile` in `main_1`: empty, the others intact.
- The same id in `main_0` and `main_2`: `main_2` is empty.
- `main_active` 7, `"x"`, missing, and pointing at a slot that was just emptied: first occupied slot, and that emptied slot is still empty.
- `[spread, gatling, sniper_shot]` with only `default` unlocked: three empty slots, active -1, and `default` nowhere in the loadout.
- Loading an existing valid file leaves its bytes unchanged, also when an entry was refused.

`tests/integration/test_loadout_suite_guard.gd`: the live loadout equals the fixed one and `save_path` is the test path, so the hook ran and no earlier test leaked; an `assign` on the live store writes the test file and leaves `user://loadout.cfg` unchanged, byte for byte or still absent; boundary: a fresh instance reading a saved file with `mining_laser` active reports `mining_laser`, which is what the hook protects the suite from.

### 6.4 Tests for t3: flight, HUD and interim menu

`tests/integration/test_loadout_cycling.gd`, on real `player_fighter.tscn` and `player_ship.tscn`. Set the loadout with `LoadoutFixture.set_loadout()` before spawning. Press by emitting `action_single_press("cycle_weapon")` or `("switch_weapon")` on the ship's real `MovementController`.
- A new ship starts on the loadout's active weapons, also when the active index is 2.
- E steps `WeaponState` through three mains and wraps; `weapon_changed` fires once per press. An empty middle slot is skipped. With one main: no `weapon_changed`.
- The same for Q and `RocketState` with `[homing_missile, "", missile_barrage]`.
- E never reaches an unlocked weapon that is not in the loadout (all five unlocked, two equipped).
- `WeaponChip` shows the new name and icon after E. The HUD's sub icon equals the active `hud_icon` after Q.
- All subs empty: the HUD shows the empty picture; `special_weapon` launches nothing, starts no cooldown and, inside a jammer lock, emits no refusal.
- All mains empty: the chip shows `EMPTY` and the empty picture; holding `shoot` for 30 ticks makes no bullet and no heat.
- Two ships spawned and freed one after the other, then a cycle: no engine error.

`tests/integration/test_loadout_weapon_behaviour.gd`: for each of the five mains, 60 hand-ticked physics steps with `shoot` held give the same log (tick, damage, rotation of each bullet, or damage dealt for the laser; and the final heat) on a ship whose loadout holds that weapon in slot 1 and on one that reached it by E from slot 3. Follow the lockstep pattern of `test_player_ability_lock.gd::test_primary_fire_is_identical_inside_a_lit_field`. Switching away from the firing laser removes its beams, switching away from a charging sniper cancels the charge, and `_cooldown` is 0 after a switch.

`tests/integration/test_player_menu_loadout.gd` (new; t4 and t5 extend it), on a real `player_menu.tscn` after `connect_states(null, null)`:
- **Interim confirm** (t5 deletes these rows): with `default` equipped and `gatling` just unlocked, confirming the Gatling row puts it in MAIN 2 and makes it active. With three mains equipped and a fourth confirmed, it replaces the active slot only. Confirming an equipped weapon only makes its slot active.
- The highlighted row follows `active_changed`.

`test_rocket_state_launch.gd` stays green without edits.

### 6.5 Tests for t4: frames and lists

Added to `tests/integration/test_player_menu_loadout.gd`:
- The panel has exactly three MAIN and three SUB slots, at x 17, 69, 121, 185, 237, 289 and y 27, each 48 × 44. The six rectangles do not overlap each other, the caption, the lists or the module panel's frame (x 353-623), and end above the lists' top at y 93.
- A filled slot shows that weapon's menu icon and the frame is `RESTING`. An empty one shows `icon_empty_slot.png`, visible, and the frame is `EMPTY`.
- Only the active slot of each kind shows the active bar. After `cycle()` the bar moves without reopening the menu. After `assign()` the icon changes.
- `set_cursor` and `set_assigning` give exactly `CURSOR` and `ASSIGNING` on that one frame, and -1 clears them. `preview()` changes the picture and not the loadout; `clear_preview()` restores it. A refresh keeps all three.
- **Module list:** opening it hides the panel and both lists; closing it, by Esc and by confirming a module, shows all three again.
- Six rows fit: with five mains plus one synthetic row, every row's rectangle is inside the list's inner area (from 19 px below its top to 7 px above its bottom).
- Eight rows: with the cursor on row 7, row 7 is visible and inside, row 0 is hidden, exactly six are visible, and the header reads `8/8`. Back on row 0 the first six are visible.
- `ShipLayout/MainWeaponFrame` still lists every unlocked main.

`test_weapon_unlock_sources.gd` and `test_module_list_lock.gd` stay unedited and green.

### 6.6 Tests for t5: picking a slot, then a weapon

Added to `tests/integration/test_player_menu_loadout.gd`. Drive the menu with `InputEventAction` through `get_viewport().push_input()`; open it with the `toggle_player_menu` action.
- Opens on the active main slot (also when that is slot 3), with the yellow frame there. Right five times reaches SUB 3, once more reaches the modules. Down goes to the list under the group, and up from row 0 returns to the same slot.
- Confirm on MAIN 2: pink frame, `Empty` is the first row of the main list, the sub list is dimmed, the cursor is on the slot's weapon. On an empty slot the cursor is on `Empty`.
- Confirm on an allowed row: `LoadoutState` has it in MAIN 2, focus is back on MAIN 2, the frame shows the new icon, and the active weapon is unchanged. Repeated for a sub slot. When the slot is the active one, the active weapon changes too.
- Moving to an allowed row previews its icon and leaves `LoadoutState` unchanged. A refused row shows the equipped icon.
- A weapon equipped in MAIN 1 is dimmed while filling MAIN 2; confirming changes nothing, focus stays, and the caption is `Standard is already equipped in MAIN 1`.
- `Empty` clears a slot. On the only main weapon it is refused with its caption. The last sub can be cleared.
- **Wrong type:** while filling a MAIN slot, 20 presses in every direction never leave the main list, and vice versa.
- **Esc while assigning:** the loadout is unchanged, the menu is still visible, the tree is still paused, the focus is on the same slot, and a probe node with `_unhandled_input` never sees `ui_cancel`. Control: Esc pressed while on a slot does reach the probe.
- **Tab while assigning** returns to the slot with the menu still open; a second Tab closes and unpauses. Reopening is not in the assigning state.
- Confirm on a list row while browsing equips nothing and shows the hint.
- `unlocked_changed` while assigning keeps the cursor on the same weapon and the dimmed rows right.
- With no main weapon at all, the menu opens on MAIN 1 and the player can equip one, which becomes active.
- The module column still opens, confirms and closes its list from the new focus model.

Delete t3's interim-confirm rows.

## 7. Requirements coverage

| Document § | Requirement | Delivered by |
|---|---|---|
| Goal, 6 | 3 main + 3 sub slots; one owner of slots, indices, checks, saving, cycling, but not of weapon behaviour | t2 |
| 1, 14 | Six frames on top, both collections kept and moved lower | t4 |
| 2 | Pick a slot, then a weapon; only the right type | t2 (rule), t5 (flow) |
| 3 | Empty slots look intentional | art, t3 (HUD), t4 (menu) |
| 4 | Loadout stands out over the lists | t4: bigger icons, headers, colours, position |
| 5 | E and Q cycle, no wheel, no hotkeys | t2, t3 |
| 7 | Duplicates refused | t2, t5 (reason shown) |
| 8 | Lists stay complete and browseable, no duplicate definitions | t1 (one sub catalogue), t4 (scrolling) |
| 9 | Six slots saved; an invalid one loads empty, never replaced | t2 |
| 10 | Selected slot, type, weapon, list item and empties all visible; existing treatment reused | t4, t5 |
| 11 | Reuse art, PixelLab only for what is missing | art |
| 12 | All listed tests | every task, section 6 |
| 13 | Implementation order | section 5 (store first, with the reason) |
| Goal | Individual weapon mechanics | Out of scope: the weapon epic |

## 8. Risks

1. **Nobody sees the real menu here.** There is no display. The layout was drawn from the real sprites and font and looked at, and positions are tested, but the owner should open the menu once after t4 and once after t5.
2. **Weapon behaviour changes by accident** when switching moves to the loadout. One switch function, and a test that compares firing for every weapon.
3. **Three menu states plus the module list.** Every Esc and Tab path has a test row; t5 is sized large and gets its own plan and review.
4. **Existing players with four or five mains** reach three by E. That is the point of the epic; the first three are chosen in catalogue order and the menu shows the rest.
5. **A ship with no main weapon** is possible after a lost unlock save. The HUD says `EMPTY` and the menu opens on MAIN 1.
6. **One file write per Q or E press.** A few hundred bytes. If it ever shows in play, delay the save; nothing else depends on it.

## 9. Out of scope

- New weapons (Harpoon, Null Burst, Drones, Capacitor Gun, Minecaster and others): the weapon epic. It adds a `.tres` and an id to a catalogue, plus a launcher for a sub-weapon.
- Unlocking sub-weapons; `LoadoutState.is_available(SUB, id)` is the single place to change.
- Mouse wheel, hotkeys, weapon wheel, switch delay, gamepad.
- Duplicates and swapping. Automatic equipping of new weapons.
- Renaming saved ids (`version` is written so that can be added).
- Infiltration, which has no such weapons.

## 10. Response to the plan review

| # | Finding | Answer |
|---|---|---|
| 1 | Wrong plan shape | Owner summary with the five questions, *For every task*, numbered headings, test rows split per task, `planSections` on every task |
| 2 | Three existing tests break | 2.1 lists the four edits. The firing test in 6.1 picks the rocket only by pressing Q |
| 3 | Tests depend on the saved loadout | 2.4: the existing pre-run hook fixes the loadout in memory and redirects saves to a test file; guard test in 6.3 |
| 4 | First loadout and damaged saves | 2.3: the seed is saved at once, and a table defines every case, each with a test row. Emptying a slot is defined in 2.2 |
| 5 | Invisible empty and selected states | 3.1: redrawn picture, white frame, measured colours, and 6.2 tests contrast and rejects the old picture and tint |
| 6 | Layout does not fit | 3.2: exact numbers, checked by drawing them; six rows fit, longer lists scroll; the module list hides the frames |
| 7 | New weapons unusable between tasks | 2.6: until t5, confirming a list row equips and activates the weapon |
| 8 | Input details | 2.1 fixes the order of checks (empty slot first); 6.6 tests what Esc really does, with a control |

One task was added to the five: `art`, small, so the pictures exist before the HUD and menu use them.
