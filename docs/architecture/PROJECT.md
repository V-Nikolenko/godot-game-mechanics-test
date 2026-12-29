# Project Knowledge Base

A short map of the code: the modes, the shared module, the autoloads and where each document lives. The module files
go deeper into one module each; the rules of play are not here (see *Rules and where they live*).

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
| Assault Mission | `assault/` | Autoscroller shmup; hosts the race sub-mode | [assault.md](modules/assault.md); levels, spawning and the level clock: [assault_levels.md](modules/assault_levels.md); drawn enemy paths: [assault_routes.md](modules/assault_routes.md) |
| Open Space | `open_space/` | Persistent hub world + mission select | [open_space.md](modules/open_space.md) |
| Infiltration | `infiltration/` | Isometric ground combat | [infiltration.md](modules/infiltration.md) |
| Global (shared) | `global/` | Components, entities, ship modules, state machine, pickups, interactables, resources, UI, autoloads | [global.md](modules/global.md); health, armour, destructible parts and boss machinery: [global_combat.md](modules/global_combat.md); enemy brains, squads and difficulty: [global_enemy_ai.md](modules/global_enemy_ai.md); hazards, EMP and ability locks: [global_hazards.md](modules/global_hazards.md) |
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

## Rules and where they live

This page holds no rules. A code rule is in the [coding standards](../standards/gdscript.md); a rule of play is on its
page under [`docs/game/systems/`](../game/systems/), which the [game reference](../game-reference.md) lists; how a
shared part or a mode is built is in the module files of the table above; tests and gates are in
[tests/README.md](../../tests/README.md).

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
- [`docs/game/systems/`](../game/systems/) — one page per rule of play shared by several elements (armour, hazards, squads, difficulty, scoring, race …), each with a row in the game reference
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
