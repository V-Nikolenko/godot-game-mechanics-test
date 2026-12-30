# Decision log — Fast weapon and sub-weapon switching using loadouts

Shared across every phase of this idea. Append only; each phase owns its own section.

## Phase 1 - Weapon loadout: 3 Main + 3 Sub slots with Q/E cycling and persistence (2026-12-27)

Plan: `docs/plans/cmukamteg00e9p52xi2fuoxrx/3-plan.md` (revised after its first review; this section replaces the one of
2026-09-28). Spec: `EPIC_01_WEAPON_LOADOUT_UI.md`. Five choices are with the owner (plan summary); the defaults are below.

**Architecture**
- The document's "LoadoutManager" is the autoload **`LoadoutState`** (`global/autoloads/loadout_state.gd`), registered after
  `UpgradeState`. It stores ids only. `WeaponState` (main) and `RocketState` (sub) follow it; mechanics stay in them.
- `enum Kind { MAIN, SUB }`, `SLOT_COUNT = 3`, `&""` = empty. Signals `slot_changed(kind: int, slot: int, id: StringName)` and
  `active_changed(kind: int, id: StringName)`.
- API: `get_slot`, `get_slots`, `find_slot`, `get_active_index` (-1 = none), `get_active_id`, `is_available`,
  `check_assign -> Reject`, `assign`, `clear`, `cycle`, `set_active_slot`.
  `enum Reject { OK, BAD_SLOT, UNKNOWN, WRONG_KIND, LOCKED, DUPLICATE, LAST_MAIN }`. Id `&""` in `check_assign` / `assign` means
  "empty this slot".

**Sub-weapon ids**
- `SubWeaponResource` (`assault/scenes/player/weapons/sub_weapons/`): `id`, `display_name`, `icon` (menu, 67×67), `hud_icon`
  (32×32), `const ALL_IDS`, `static load_id(id)`. Today `&"missile_barrage"` and `&"homing_missile"`. `RocketState._type` is gone.
- **For the weapon epic:** a new sub-weapon is a `.tres`, an `ALL_IDS` entry and a launcher branch in `RocketState` (a test fails
  if the branch is missing). A new main weapon stays `UpgradeState.ALL_IDS` + `modes/<id>.tres`. Sub-weapons have no unlocks;
  `LoadoutState.is_available(Kind.SUB, id)` is the one place to change when they get them.

**Rules**
- Duplicates in a kind are refused, never swapped. The last occupied main slot cannot be emptied from the menu; all sub slots can.
- The active index points at an occupied slot, or is -1. Assigning to another slot does not change the weapon being flown.
- E = `cycle(MAIN)`, Q = `cycle(SUB)`: next occupied slot, wraps, instant, no signal when nothing changes.
- A newly unlocked weapon is never equipped by itself.
- `special_weapon` checks in this order: no sub-weapon (silent), cooldown, jammer lock, launch.

**Saving**
- `user://loadout.cfg`, `[loadout]`: `version` 1, `main_0..2`, `sub_0..2` (String), `main_active`, `sub_active` (int). Saved after
  every change, cycling included. The active slots are saved on purpose, beyond the document's §9.
- The first loadout (first three unlocked mains, first three subs) is chosen once per profile and **saved at once**. It is also
  used when the file is unreadable or has no `[loadout]` section. In every other case an invalid or missing entry is an **empty
  slot**, never another weapon, and loading does not rewrite the file. A different `version` alone changes nothing.
- All three main slots can load empty (lost `upgrades.cfg`); the ship then has no main weapon until the player picks one.

**Tests**
- The existing pre-run hook also fixes the live loadout for the whole suite (Main `[default, "", ""]`, both subs) and points
  `LoadoutState.save_path` at `user://loadout_test.cfg`. Tests change it through `tests/helpers/loadout_fixture.gd`.

**UI**
- The menu stays `Node2D` with its own cursor. New `LoadoutSlotsPanel` + `LoadoutSlot`, state colours in `LoadoutSlotStyle`.
  Frames 48×44 art px over their own column, lists below them at y 93-291, six rows visible, longer lists scroll with the cursor.
- State colours are applied to a **white** frame (`loadout_slot_frame.png`). Never tint the teal art to show a state: teal times
  pink is darker than teal. `icon_empty_slot.png` is redrawn and is the empty picture everywhere (menu, lists, HUD).
- Slot first, then weapon. Focus states `SLOTS` / `LISTS` / `ASSIGNING`. Confirming a list row while browsing equips nothing
  (until task t5 lands it equips and activates the weapon).
- With no main weapon, `WeaponState.weapon_changed(null)` is emitted and the chip shows `EMPTY`. Signal arities are unchanged.

**Deferred**
- New weapons, sub-weapon unlocks: the weapon epic. Renaming saved ids (the `version` key is there for it), gamepad bindings,
  duplicates or swapping: not planned.

**As built, t3 (2026-12-28), what later tasks must know**
- `tests/integration/test_rocket_state_launch.gd` now calls `LoadoutFixture.pin()` in `_player()` and `after_each`: a Q press
  outlives the ship, so it could not stay unedited. No assertion changed.
- Its `test_the_ship_menu_lists_the_catalogue_and_picks_by_row` relies on the interim confirm (equip and activate). The task
  that removes `_equip_and_activate()` (t5) has to rewrite that row; the plan does not name it.
- `PlayerMenu.connect_states()` keeps its signature but stores neither state: the menu reads and writes `LoadoutState` only.
