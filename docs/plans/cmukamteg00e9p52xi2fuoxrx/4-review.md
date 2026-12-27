VERDICT: CHANGES_REQUESTED

Round 1, 2026-12-27. Reviewed at HEAD `71ac2e7f`; the plan was written at `b2a551b` (2026-09-27).
The architecture (a `LoadoutState` autoload, sub-weapon ids, slot-first assignment) is right and should
stay. What fails: the plan's shape does not meet the current contract, three existing test files break
under t1, the test suite would start depending on the player's save file, the seeding rule gives the
player inconsistent results, and the t4 layout and empty-slot art do not work with the real assets.

## Findings

### 1. BLOCKING - The plan does not follow the plan contract, and no task has `planSections`
Tasks: t1, t2, t3, t4, t5

- **Checked:** `.claude/skills/feature-workflow/references/epic-prep.md`, "PLAN (type `plan`)";
  `3-plan.md` headings; `tasks.json`.
- **Evidence:** `3-plan.md` has no `## Summary for the owner` and no `## For every task`. Its top-level
  headings (`## Problem`, `## Design`, `## Test plan`, ...) are unnumbered, and the design parts are
  `### 1.` ... `### 6.`, not `### 2.1` .... All five tasks lack `planSections`. A building agent is given only
  *For every task* plus its listed sections, so as written it would be given no plan text at all. The
  descriptions say "the full API, rules and file format are specified there, so follow them" (t2) and
  "per the plan's Test plan" (t3, t4, t5). The test rows sit in one table for the whole epic.
- **Fix:**
  - Add the owner summary (at most 20 lines, no file names or task keys). Owner choices, each as a question
    with the default taken: is a newly collected weapon put into an empty slot automatically (finding 4);
    duplicates rejected or swapped; is clearing the last main weapon refused; is the active slot remembered
    across restarts; new frame art or not (finding 6).
  - Add `## For every task` (at most 60 lines): the `LoadoutState` API and enums, `&""` = empty, the sub ids,
    signal arities, the test loadout rule (finding 3), UID and docs rules, and the gate limits added since the
    plan (GUT at most 240 s, output well under 1 MiB, `tests/README.md` -> *Gate time*).
  - Number everything after those two. Put each task's test rows in their own numbered sub-section, and add
    `planSections` to every task. t5 needs the frame-state API of the t4 section as well as its own; t3
    needs the `LoadoutState` rules.

### 2. BLOCKING - Three existing test files break under t1, and the plan says none exist
Tasks: t1, t3

- **Checked:** `tools/codegraph/q callers` for `RocketState.get_type` / `select_sub_weapon`, and grep over `tests/`.
- **Evidence:** `1-context.md` R17 says "No test exercises `WeaponState` or `RocketState` today" and its blast
  radius names `player_menu.gd` as the only caller. True at `b2a551b`, false now:
  - `tests/integration/test_player_ability_lock.gd:627` `rs.select_sub_weapon(kind)` with an int; `:666-668`
    `var before: int = rs.get_type()` and `1 - before`.
  - `tests/integration/test_hijack_pulse.gd:281` and `tests/integration/test_seeking_ordnance.gd:223`:
    `rs._type = type` on a typed `RocketState`. When `_type` goes, these are parse errors and the whole file
    stops loading (`test_suite_integrity.gd` then fails).

  None of the three is mentioned in the plan or in `tasks.json`. t1's criterion "`test_rocket_state_launch.gd` passes unchanged
  before and after the refactor" is also impossible if the test selects the homing type through
  `select_sub_weapon(1)` or `_type = 1`.
- **Fix:** name the three files and their edits in t1 (both `_salvo()` helpers and the two ability-lock rows
  move to ids). Say that the characterization test chooses the type only by a `switch_weapon` press, and set
  the two-sub loadout explicitly once t3 lands. In t3, list `test_switch_weapon_still_switches_while_locked`,
  whose Q press then goes through the live `LoadoutState` and writes `user://loadout.cfg`.

### 3. BLOCKING - Every test that spawns a player would depend on the loadout saved on that machine
Tasks: t2, t3

- **Checked:** `weapon_state.gd:18,23-29`; `tests/hooks/pre_run_difficulty.gd`, `.gutconfig.json`;
  `tests/README.md` -> *Difficulty in tests*; `test_hijack_pulse.gd:1615-1637`.
- **Evidence:** today every new `WeaponState` starts on `&"default"` and every `RocketState` on type 0,
  whatever is saved. From t3 they start on `LoadoutState`'s persisted active slot, which the live autoload
  read from the real `user://loadout.cfg` at boot. 62 files under `tests/` name a player scene, the hub or
  level 1. An example: `test_primary_fire_still_fires_during_the_disruptors_lock` never sets a weapon and counts `Bullet` nodes; with
  Mining Laser saved as the active slot it counts 0 and fails. `test_switch_weapon_still_switches...` fails if the
  saved loadout has one sub. The plan only snapshots and restores around its *own* tests, and `SaveSandbox`
  protects the file, not the autoload's memory. Phase 16 hit the same problem with difficulty and solved it with a
  GUT pre-run hook plus `test_difficulty_suite_guard.gd`; the plan predates that.
- **Fix:** in t2, extend the existing pre-run hook (`.gutconfig.json` holds one `pre_run_script`) to put the live
  `LoadoutState` into a fixed in-memory loadout (`[default,"",""]`, `[missile_barrage,homing_missile,""]`, both
  actives 0) without writing the file. Add a guard test like the difficulty one, and a `tests/README.md` paragraph.

### 4. BLOCKING - The seeding and load rules contradict each other, and the player sees it
Tasks: t2, t3

- **Checked:** plan Design 2 (*Persistence*, *Load invalidation*, *Seed only on a missing file*, *Live unlocks*);
  `upgrade_state.gd:39-45,77-90`; `warhead_missile_shooting_state.gd:38-42`.
- **Evidence:**
  - **A seed that is never saved.** The file is written only on a successful assign / clear / cycle /
    set_active, and load never writes it. A fresh player collects Spread: E does nothing and Spread stays out
    of the loadout, by design. If they restart without having pressed Q, the file is still missing, the seed
    runs again and Spread is now in Main 2. If they pressed Q once, the file exists and Spread never appears.
    Whether a pickup joins the loadout depends on an unrelated key press.
  - **Version mismatch** "is treated like a missing file's keys". That can mean "seed" (assigns weapons) or
    "all keys absent" (all slots empty, no gun). A missing *key* and an unreadable file (`ERR_PARSE_ERROR`,
    not `ERR_FILE_NOT_FOUND`) are undefined too.
  - **"All mains empty happens only with a hand-edited file" is wrong.** `[spread, gatling, sniper_shot]` is a
    legal loadout; if `upgrades.cfg` is then lost, `UpgradeState` reseeds only `default` and all three slots load
    empty. The behaviour (empty, never substituted) is right; the reasoning is not, so it needs a test.
  - `check_assign(kind, slot, &"")` is undefined (by the rules as written it is `UNKNOWN`), yet t5 tints the "Empty" row from
    `check_assign` and expects `LAST_MAIN`. `clear()` on an already empty slot is undefined as well.
- **Fix:** save the seed immediately (what `UpgradeState._ready()` does), so it runs once per profile. Keep "load never
  rewrites an *existing* file". Define in a table: missing file, unreadable file, other version, missing key,
  wrong type. Define `check_assign(kind, slot, &"")` as the clear check (`OK` / `LAST_MAIN`) and `clear()` on an
  empty slot as true with no signal. Add rows for each, including "seed, unlock a weapon, reload: slots
  unchanged" and "three locked mains load as three empties, active -1".

### 5. BLOCKING - The empty-slot picture is a plain dark square, so empty slots look like missing content
Tasks: t1, t3, t4, t5

- **Checked:** `assault/assets/gui/weaponselector/icon_empty_slot.png`, `menu_ship_modules_item_frame.png` and
  `menu_background.png`, decoded pixel by pixel; `ship_modules_panel.gd:10-13`; `weapon_option.gd:8-13`.
- **Evidence:**
  - `1-context.md` calls it a "32x32 dark dotted empty slot". It is 1024 identical opaque pixels of `#0d2030`,
    with no frame, dots or mark. Under the grey tint (0.4) it becomes about (5, 12, 19) on a menu background of
    (0, 8, 8) / (1, 21, 20): invisible. It is also 32 px tall in a 30 px frame, and as an `Icon` child it draws
    over the frame's top and bottom outline. EPIC_01 section 3 asks for "intentional UI elements, not missing content".
    The planned tests ("shows `icon_empty_slot` and the grey tint") would pass on exactly this.
  - The planned state tints are multiplied onto a frame that is a single teal, `#04927a`. "Pink"
    `(2.0, 0.5, 1.2)` gives (8, 73, 146), a dark blue *dimmer* than the resting frame; "yellow" gives (5, 204, 122),
    a lighter green. So "selected for assignment" is the weakest state on screen, against EPIC_01 section 10.
- **Fix:** choose a real empty treatment: the frame outline in a readable dim teal plus a visible mark inside (a "+" or
  dash `Label`, or a small new sprite), the same mark in both HUD chips and in the "Empty" row. Draw the selected and
  cursor states as something that is not a multiply on teal (a coloured outline or `ColorRect` border, or a white
  frame variant that can be tinted). Test what is seen: state colours differ by a stated minimum, and the empty mark
  contrasts with the menu background (`scripts/lib/sprite_edge.gd` already has contrast maths).

### 6. BLOCKING - The t4 layout does not fit as described, and the module list opens on top of the frames
Tasks: t4, t5

- **Checked:** `player_menu.tscn`, `weapon_frame.gd:7-13`, `player_menu.gd:170-183`, `module_list.tscn` and the PNG
  sizes. Art px: weapon columns x 16.5-169.5 and 184.5-337.5; module panel x 353-623, y 13-283; the overlay's black
  plates start at y 296.
- **Evidence:**
  - **"Larger than list rows, pixel-integer scale" is impossible.** The frame is 40x30 and a row is 145x27. At x2 a
    frame is 80x60: three need 240 px, over a 153 px column, and six need 480 px where 321 are free. Stacking MAIN
    over SUB at x2 takes 120 px of a 70 px band. At x1 the frames are the size of the module frames and not prominent (R7).
  - **Rows overflow.** The band ends at y 90 and the plates start at y 296, so a list gets about 197 px. The list
    art uses 19 px at the top and 7 at the bottom, leaving about 171. t5 needs six main rows (five weapons plus
    "Empty"): 5 x 30 + 27 = 177. The collection captions and the caption line under the band have no space assigned.
  - **ModuleList collision.** `_open_module_list()` hides only `_main_frame` and `_sub_frame`. `ModuleList` is a
    321x270 frame centred at (177, 148): x 16.5-337.5, y 13-283, exactly over the new band. The plan says it "keeps its
    current behaviour" and never hides `LoadoutSlotsPanel`, so the frames would show through a transparent overlay.
  - The weapon epic adds main weapons next; `MAX_ITEMS` stays 8 while about six rows fit, with no scrolling and no
    note that this is deferred.
- **Fix:** put the numbers in the plan. One that fits: each group over its own column; frames 48x44 (three plus two
  3 px gaps = 150 of 153 px) as a `NinePatchRect` over the module frame, or new PixelLab art (CLAUDE.md at HEAD says to
  use it freely for important art, unlike when the plan was written); 12 px header and 12 px caption inside y 20-90;
  lists y 94-291 with a 28 px row pitch (6 rows = 167 px); collection captions inside the list art's 19 px teal header.
  Hide and restore `LoadoutSlotsPanel` with the two frames in t4, with a test (open the module list: hidden; close:
  visible). Decide what more than six mains does (scroll window, or listed for the weapon epic).

### 7. MINOR - Between t3 and t5 a newly collected weapon cannot be used at all
Tasks: t3, t4, t5

- **Checked:** `player_menu.gd:159-168,236-244`; plan Design 3 *Interim menu behaviour* and risk 6.
- **Evidence:** t3's interim confirm is "otherwise it is a no-op" for a weapon outside the loadout, and nothing can assign
  until t5. A fresh profile flies `default` only; collecting Gatling then gives nothing by E or by menu. Today confirm
  switches to it. t5 is `large` with its own plan and review, so this gap can last.
- **Fix:** the interim confirm on a weapon outside the loadout assigns it to the active slot of its kind (or the first
  empty one), which keeps today's "confirm = fly this". Add one test in t3; t5 removes it.

### 8. MINOR - Two input rules are unspecified, and one t5 test cannot fail
Tasks: t3, t5

- **Checked:** `warhead_missile_shooting_state.gd:43-49`; `pause_menu.gd:72-83,125-129`.
- **Evidence:**
  - Since Phase 9, `special_weapon` asks `allow_ability_press()` before launching, and a refusal flashes the
    JAMMED chip. The plan does not say whether an empty sub slot is checked before or after that. If after, pressing K
    with nothing equipped in a jammer reports a refusal.
  - "Esc does **not** open the pause menu" cannot fail: `PauseMenu._try_open()` returns while the tree is paused, which it
    always is with this menu open, and `player_menu.tscn` holds no `PauseMenu`.
- **Fix:** test for the empty slot before the lock, so it is a silent no-op with no refusal and no cooldown, with one row.
  For Esc assert that the event was marked handled, the menu is still visible, the tree is still paused, and the focus
  is back on the slot.

## Not verified
The Doom Eternal source returned 403 (direct and proxy) and the Game Developer page came back without its article body,
so those quotes were not confirmed. Neither carries a decision the attached spec does not already make.

## Checked and sound
- **Coverage:** every section of EPIC_01 maps to a task, or is out of scope with a reason (individual weapons). The
  manager-first order against section 13 is justified.
- **Architecture:** nothing existing already does this. The rejections of extending `UpgradeState` and `ShipModuleState`
  hold: the latter's load does grandfather locked ids. `assault/scenes/gui/weapon_selector.*` is an unused three-icon
  widget with no loadout logic (so `icon_empty_slot.png` is referenced there, not "unused").
- **Autoload order:** `UpgradeState` is third in `project.godot`; registering after it works.
- **`WeaponState`:** the line numbers and the duplicated switch block (`:137-151`, `:163-174`) are as described, and the file
  is unchanged since the plan. All fire paths return on a null mode, and `_emit_changed()` does skip null today, so the
  planned change is needed. The Phase 9 tests that write `ws._active_id` keep working because the field stays.
- **`WeaponChip`** would crash on a null mode today, and t3 covers it. `mission_hud.gd` gained the jammed chip and lock glyph,
  but still follows `RocketState.weapon_changed(icon)`; both HUD scenes hold `PlayerMenu` and `WeaponChip`.
- **EventBus:** `player_weapon_changed` and `player_rocket_changed` have no listeners outside `test_event_bus.gd`, and the
  arities stay.
- **Input:** Q and E come from `MovementController._process`, which stops with the paused tree. No mouse wheel or weapon
  hotkey exists to remove.
- **Files the plan says stay unchanged:** `test_weapon_unlock_sources.gd` (reads `ShipLayout/MainWeaponFrame` and its row count;
  fine while the "Empty" row appears only in assigning mode), `test_module_list_lock.gd` (drives `ModuleList` alone) and
  `test_event_bus.gd` can stay as they are.
- **Scenes:** both ship scenes have `AttackStateMachine/WeaponState` and `/WarheadMissileShootingState` with `CooldownTimer`.
  No display or Xvfb exists here, so the mock-up approach is reasonable.
- **Tasks:** the order t1 -> t5 has no cycles or collisions, and the sizes (four `medium`, t5 `large`) are right once the layout
  numbers of finding 6 are in the plan. The `LoadoutState` unit test cases are strong and can fail.
