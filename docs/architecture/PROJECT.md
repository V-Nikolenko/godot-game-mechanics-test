# Project Knowledge Base

Authoritative map of the project's structure and game mechanics: how the code is built.
The per-module docs go deeper into one module each.

What the game contains: the [game reference](../game-reference.md). How a game document is written and where it goes: the
[writing rules](../standards/documentation.md).


> A space action game built in **Godot 4.6 (Forward+)**. The player cycles between three
> distinct gameplay modes — a fast autoscroller shmup (**Assault**), a free-flight hub
> with mission select (**Open Space**), and isometric ground combat (**Infiltration**) —
> connected through a persistent hub and a boot/cutscene shell. Gameplay systems are
> isolated **per game mode**; all shared, reusable logic lives in a dedicated **global**
> module.

---

## Game loop

```
First launch:  Boot → Intro Cutscene → Assault L1 → Level-Exit Cutscene → Infiltration
               (the step into L1 is broken today: the intro names a scene path that no longer exists)
Every launch:  Boot → Open Space Hub → (select mission) → play → return to Hub
```

`boot/boot.gd` routes the first frame: on first launch (checked via
`MissionState.has_cutscene_been_seen("intro_to_assault")`) it plays the intro cutscene,
otherwise it loads the Open Space hub. Full detail: [`docs/game-structure.md`](../game-structure.md).

---

## Module map

| Module | Path | Role | Doc |
|---|---|---|---|
| Assault Mission | `assault/` | Autoscroller shmup; hosts the race sub-mode | [assault.md](modules/assault.md) |
| Open Space | `open_space/` | Persistent hub world + mission select | [open_space.md](modules/open_space.md) |
| Infiltration | `infiltration/` | Isometric ground combat | [infiltration.md](modules/infiltration.md) |
| Global (shared) | `global/` | Components, entities, ship modules, state machine, pickups, interactables, resources, UI, autoloads | [global.md](modules/global.md) |
| Shell | `boot/`, `cutscenes/`, `dialog/` | Boot entry, cutscenes, dialog data | [shell.md](modules/shell.md) |
| Tests | `tests/` (+ `addons/gut/`) | GUT suite over every mode, `global/` and the project's files | [tests/README.md](../../tests/README.md) |

The codebase is organised **by game mode**: each module holds only its mode-specific
scripts, scenes, and assets. Anything reused across modes belongs in `global/`.
`tests/` is not a gameplay module — it mirrors `global/` and is never imported by game code.

---

## Autoloads

Registered in `project.godot` `[autoload]` (load order matters). Full detail in
[global.md](modules/global.md).

| Autoload | Script | Responsibility |
|---|---|---|
| `MissionState` | `global/autoloads/mission_state.gd` | Mission completion, scores, and "cutscene seen" flags — persisted progression |
| `DialogPlayer` | `global/autoload/dialog_player.gd` | Plays `DialogScriptResource` dialogue; `is_active` gates gameplay input |
| `UpgradeState` | `global/autoloads/upgrade_state.gd` | Which main-weapon modes are unlocked. `STARTING_IDS` seeds a fresh profile; a `WeaponModeUnlockerPickup` in the world is the only other way in |
| `LoadoutState` | `global/autoloads/loadout_state.gd` | The 3 Main + 3 Sub weapon loadout and the active slot of each, persisted; validates against `UpgradeState`, so it loads after it. `WeaponState`, `RocketState` and the ship menu follow it |
| `EventBus` | `global/systems/event_bus.gd` | Global typed signals (decoupled cross-system events) |
| `ShipModuleState` | `global/autoloads/ship_module_state.gd` | Which ship modules are equipped per slot, and which are unlocked — `equip()` refuses a locked module |
| `ShipProgressionState` | `global/autoloads/ship_progression_state.gd` | Ship progression / unlocks |
| `SessionState` | `global/autoloads/session_state.gd` | Per-run session data |
| `CameraShake` | `global/systems/camera_shake.gd` | Global camera-shake requests |
| `LogState` | `global/autoloads/log_state.gd` | Which lore-log entries are collected. Total is derived from a `LogEntryResource` `.tres` directory sweep, never hand-counted; `collect_next()` grants entries in catalogue order |
| `PickupState` | `global/autoloads/pickup_state.gd` | Which `persistent_id`-tagged `PickupBase` placements have ever been collected, independent of the physical node — so a one-time pickup placed in a replayable mission (assault restart reloads the scene) doesn't re-grant on reload. Opt-in: a pickup that leaves `persistent_id` empty (every pickup today) ignores this entirely |
| `SettingsState` | `global/autoloads/settings_state.gd` | Player-chosen settings. First key: `open_space_scheme` (`&"mouse"` / `&"keys"`), read by `OpenSpacePlayerShip` to seed and live-update its `ShipTurnController`; set by the ESC menu's Settings panel |

---

## Shared systems (`global/systems/`)

- **`EventBus`** — global signal hub; emit/connect for cross-system events without hard refs.
- **`CameraShake`** — `CameraShake.add(amount)` to shake the active camera.
- **`CameraDirector`** — camera framing/targeting helper.
- **`BackgroundController`** — parallax/scroll background driver (used by Assault & the race mode).

Detail and APIs: [global.md](modules/global.md).

---

## Conventions

General code rules are in the [coding standards](../standards/gdscript.md); tests and gates are described in
[tests/README.md](../../tests/README.md). The bullets below describe single systems and
wait for their own pages; new text does not go here.

- **Every level is checked by rules, not pinned (Phase 15 t8).** `LayoutLint.check(layout, difficulty)` (L1-L15: route shape, no pop-in / pop-out
  over the camera pan box, valid cues, fire inside the frame, OWN only for allowlisted bosses and structures, ENEMIES_CLEARED
  sections that clear in time, density under the owner-editable `LayoutBudget`, names, section time, no EMP in Assault; L9
  `laser_crossing` and L12 are WARNINGs; well-formed difficulty masks) returns `LintIssue`s; the gate fails on an ERROR at any of the
  four difficulties. Level 1's ceilings live in
  `level_1_budget.tres`. [assault_levels.md](modules/assault_levels.md) → *Layout lint*.
- **Level 1 is a layout (Phase 15 t20a / t20b).** `assault/scenes/levels/edelia/1/level_1_layout.tscn` is level 1, drawn as an
  `AssaultLayout`: `Level1Director` instantiates it, compiles its sections through `LayoutCompiler` and plays them. Every non-boss
  ship flies an authored route with its brain suspended; the opening laser wall is a `LASER_WALL` event. The old code builder is
  deleted. [assault_levels.md](modules/assault_levels.md) → *Level 1*.
- **Levels have an editor clock (Phase 15 t9).** The `addons/assault_layout/` plugin's *Assault Timeline* bottom panel scrubs / plays
  a layout's section clock, lists waves (kept in child order = trigger order, the order `WaveManager` fires them), adds waves, spawns
  from route templates, mirrors, stops and cues as undoable scene edits, shows the lint, and previews the level at any difficulty
  (Phase 16 t11; view state, never saved). All logic is `LayoutTimelineModel`
  (`assault/layout/`, GUT-tested); the plugin holds none. [assault_levels.md](modules/assault_levels.md) → *The timeline dock*.
- **Open Space enemies belong to encounters, not to the camera (Phase 13).** `EncounterDirector` (`open_space/systems/encounters/`, a child of `SectorHub`, never of `EnemyContainer`) spawns the hub's ambient patrols, paced dynamic encounters and the Salvage Drone event; membership is a registry (ships stay flat in `EnemyContainer`, because a `BulletPool` finds its container by its export, then by group `projectile_container`, and only then as the ship's parent). An enemy leaves only by dying, by its launcher's warp-out, or through `EncounterDirector._tick_cleanup()`, the **only non-death removal path** (a cleared dynamic encounter the player left beyond its reach + 1200 px for 30 s); never by camera, screen or distance culling. The lifecycle (VISIBLE → FAR → SEARCHING → REENGAGE, RETURNING, LEASHED) is `AnchorIdle`'s, opt-in through an `EncounterTether`; a brain with no tether is bit-identical to before and Assault never builds one. The director writes no motion (single writer rule). Gates: `test_open_space_no_camera_despawn.gd`, `test_encounter_director.gd`, `test_encounter_dynamic.gd`, `test_encounter_cleanup.gd`, `test_encounter_children.gd`. See [open_space.md](modules/open_space.md) → *Encounters*.
- **A route ship's brain is suspended and it acts only through cues (Ph15).** A `RouteFollower` suspends the brain
  (`suspend_ai()`, `on_suspended()`), and the ship fires, dashes or drops ordnance only when a `RouteCue` runs one of its
  family's `RouteActions` (`<root script>_route_actions.gd`); it draws no random numbers. The rail fallbacks (a
  self-timed legacy weapon built from `rail_*` config fields, `SniperTelegraph`'s rail cycle, the Bomber's `_process`
  clock) were deleted in Phase 15 t11-t14, and the rails themselves (`EnemyPathMover`, `.move()`) in t23. The Ram
  Corvette keeps its ARMOR contact armed. Recipe: [global_enemy_ai.md](modules/global_enemy_ai.md) → *Enemy AI*.

---

## Per-entity behaviour docs

Each combat entity carries a behaviour document **beside its scene**:

- **Racers:** `assault/scenes/race/racers/<name>/RACER.md`
- **Assault enemies and bosses:** `assault/scenes/enemies/<name>/ENEMY.md`: [Heavy Gunship](../../assault/scenes/enemies/heavy_gunship/ENEMY.md), [Carrier](../../assault/scenes/enemies/carrier/ENEMY.md), [Space Fortress](../../assault/scenes/enemies/space_fortress/ENEMY.md), [Dreadnought](../../assault/scenes/enemies/dreadnought/ENEMY.md) and the rest
- **Assault hazards:** `assault/scenes/hazards/<name>/HAZARD.md`
- **Assault structures:** `assault/scenes/structures/<name>/STRUCTURE.md`
- **Race track hazards:** `assault/scenes/race/track/RACE_HAZARDS.md`
- **Shared rules of the bosses** (ladder, reinforcements, ram, wake, death): [boss phases](../game/systems/boss_phases.md); the code: [global_combat.md](modules/global_combat.md) → *Boss phase ladder*
- **The finale of Level 1:** [assault_levels.md](modules/assault_levels.md)
- **Spawning an enemy with `WaveBuilder`:** [`docs/enemy-roster.md`](../enemy-roster.md)

---

## Related docs

- [`docs/game-reference.md`](../game-reference.md) — the index of all game content
- [`docs/standards/gdscript.md`](../standards/gdscript.md) — the coding standards for scripts, scenes and resources
- [`docs/standards/documentation.md`](../standards/documentation.md) — the writing rules and templates for game documents
- [`docs/game-structure.md`](../game-structure.md) — game loop & mode transitions
- [`docs/enemy-roster.md`](../enemy-roster.md) — WaveBuilder spawn reference
- [`docs/game/systems/scoring.md`](../game/systems/scoring.md) & [`docs/assault-spawning-scoring-internals.md`](../assault-spawning-scoring-internals.md) — scoring
- [`docs/BULLET_POOL.md`](../BULLET_POOL.md) — bullet pooling
- [`tests/README.md`](../../tests/README.md) — how to run and write tests
- [`addons/gut/LOCAL_PATCHES.md`](../../addons/gut/LOCAL_PATCHES.md) — the three changes made
  to GUT for Godot 4.6.3; re-apply on any GUT upgrade, and
  `tests/integration/test_gut_local_patches.gd` fails if you forget
- [`docs/plans/`](../plans/) — one directory per feature: context, research, plan, the
  independent review verdict, and the implementation log. The audit trail for unattended work
- [`docs/epics-done/`](../epics-done/) — one dossier per finished epic (`PRD.md` / `SOURCES.md` /
  `REPORT.md`). **Start here** for why a shipped system is built the way it is, where its tuning
  numbers came from, and what is known to be unfinished about it

---

## Keeping this current

After any structural change to scenes or scripts, invoke the **`game-documentation`**
skill (`.claude/skills/game-documentation/`) to keep this hub, the per-entity docs and the game
reference in sync. `CLAUDE.md` changes only when an instruction that every session needs changes.
