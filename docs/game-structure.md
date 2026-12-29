# Game Structure

> Part of the project knowledge base — see [`architecture/PROJECT.md`](architecture/PROJECT.md). This page says how the game
> fits together; the module docs say how each part works. What is in the game, element by element:
> [game-reference.md](game-reference.md).

## Overview

A space action game with three gameplay modes (**Assault**, **Open Space**, **Infiltration**) joined by a boot and cutscene
shell. The player starts with a cinematic, then moves between missions from the Open Space hub. Missions unlock one after
another.

---

## Game Loop

```
First launch:
  Boot → Intro Cutscene → (Assault level 1) → Level Exit Cutscene → Infiltration

Every launch after:
  Boot → Open Space Hub → (select mission) → mission
```

`boot/boot.gd` runs on every launch and checks `MissionState.has_cutscene_been_seen("intro_to_assault")`: the first launch
plays `cutscenes/intro/intro_cutscene.tscn`, every later one opens `open_space/scenes/levels/sector_hub.tscn`. The first-launch
step into level 1 is broken today (see *Known problems*). Detail: [shell.md](architecture/modules/shell.md).

---

## Zones

### Open Space Hub

One persistent free-flight level, `sector_hub.tscn` ([open_space.md](architecture/modules/open_space.md)).

- **Player:** `OpenSpacePlayerShip`: inertia flight, mouse or keyboard steering (ESC → Settings), a charged Shift boost, the
  weapon modes and ship modules.
- **Missions:** three mission triggers (`MissionTrigger`): the planets Edelia and Voeter K05M and the Fortuna Space Station.
  Slow down near one and stay until its ring fills (about 2 s) to open the mission list. A locked mission shows as locked.
- **Enemies:** every roaming hub enemy belongs to an **encounter** run by the `EncounterDirector`: fixed patrols round the sector
  (from a Swarm Drone squad to the Space Fortress and the Dreadnought), dynamic encounters that arrive as you fly, and an
  optional Salvage Drone to chase. Encounters leash, search, give up and respawn; nothing is removed for leaving the screen.
  The turrets of the derelict site and the two jamming towers are placed in the scene and belong to no encounter. See
  [encounters](game/systems/encounters.md).
- **Places:** a tactical space with a gravity well, an energy anomaly, wrecked structures, a minefield and an EMP zone; a defended derelict
  site (turrets, a shield generator, a power source, a laser fence) and two jamming towers.
- **Bench:** pickups that unlock every ship module and weapon mode, and lore logs.

### Assault Mission

A top-down vertical shoot-em-up ([assault.md](architecture/modules/assault.md)). One level is built: Edelia's Orbit
(`assault/scenes/levels/edelia/1/level_1.tscn`).

- **Player:** `AssaultPlayer`: state-machine movement with a dash, weapon modes with heat, homing and warhead rockets, ship
  modules and abilities.
- **The level is drawn, not scripted.** `level_1_layout.tscn` is an `AssaultLayout` edited in the Godot editor (the *Assault
  Timeline* panel). `Level1Director` compiles it. Every ship except the bosses and structures flies a drawn route with its AI
  suspended and attacks only on the route's cues.
- **Sections:** deep space, an asteroid belt, the Space Fortress boss, a planet approach (with a Carrier) and a cloud descent.
- **Difficulty:** Easy, Normal, Hard or Very Hard (ESC → Settings), read once when the mission starts. It changes behaviour and
  adds or removes spawns, never enemy HP or damage.
- **End:** debrief, score and 1–3 stars, then the level exit cutscene → Infiltration on the first clear, the hub on a replay.
  Game over restarts the level.
- **Enemies:** the roster, one line each, is in [enemy-roster.md](enemy-roster.md) → *Roster at a glance*.

A **race** sub-mode (`assault/scenes/race/`, `assault/scenes/levels/race/`) is offered by Fortuna Space Station; its menu
entry is broken today (see *Known problems*).

### Infiltration Mission

An early prototype ([infiltration.md](architecture/modules/infiltration.md)): an on-foot isometric character in one test level.

- **Player:** `infiltration/scenes/entities/player/player.gd`: eight-direction movement, dash, jump with a double-jump or hover upgrade.
- **Exit:** none. It never completes a mission, so missions that require an infiltration clear stay locked.

---

## Scene Routing Map

```
boot.tscn
  ↓ first launch              ↓ every later launch
intro_cutscene.tscn         sector_hub.tscn  →  (mission list)  →  level_1.tscn
  ⇢ level 1 (broken)          ↑                                 →  TestIsometricScene.tscn
                              │                                        ↓
level_1.tscn ──→ level_exit_cutscene.tscn ──→ first clear: TestIsometricScene.tscn
                              └──────────────  replay
```

---

## Persistence

Each store is one `ConfigFile` under `user://`, owned by one autoload.

| File | Autoload | Holds |
|---|---|---|
| `mission_state.cfg` | `MissionState` | per mission number: completed, stars, high score; which cutscenes were seen |
| `upgrades.cfg` | `UpgradeState` | unlocked weapon modes |
| `loadout.cfg` | `LoadoutState` | equipped main and sub-weapons and the active slot of each |
| `ship_modules.cfg` | `ShipModuleState` | unlocked and equipped ship modules |
| `ship_progression.cfg` | `ShipProgressionState` | permanent ship upgrades (boost charges) |
| `session.cfg` | `SessionState` | temporary buffs carried between scenes |
| `log_state.cfg` | `LogState` | collected lore logs |
| `pickup_state.cfg` | `PickupState` | one-time pickups already taken |
| `settings.cfg` | `SettingsState` | steering scheme and difficulty |

---

## Global Systems

The autoload list is in [PROJECT.md](architecture/PROJECT.md) → *Autoloads*. Everything shared is in
[global.md](architecture/modules/global.md), [global_combat.md](architecture/modules/global_combat.md),
[global_enemy_ai.md](architecture/modules/global_enemy_ai.md) and [global_hazards.md](architecture/modules/global_hazards.md);
the rules of play that use it are the pages in [`game/systems/`](game/systems/). The pieces that cross modes:

| System | Location | What it does |
|---|---|---|
| Components | `global/components/` | health, hit and hurt boxes, shields, armour, destructible parts, projectile pools and lifetimes, lights and effects: [health and armour](game/systems/health_and_armour.md), [destructible parts](game/systems/destructible_parts.md) |
| Enemy AI | `global/enemy_ai/` | one brain and one mover per enemy, squads and messages, idle motion, difficulty: [enemy behaviour](game/systems/enemy_behaviour.md), [squads](game/systems/squads.md), [difficulty](game/systems/difficulty.md) |
| Boss machinery | `global/boss/` | phase ladders, reinforcement bays, death sequence: [boss phases](game/systems/boss_phases.md) |
| Hazards | `global/hazards/` | gravity, slows, jammers and beams as one hazard registry that AI avoids: [hazards](game/systems/hazards.md), [jamming and EMP](game/systems/jamming_and_emp.md) |
| Ship modules | `global/ship_modules/` | the player's installable abilities |
| Wave and level data | `global/resources/` | `LevelSection`, `WaveResource`, `SpawnEntryResource`, formations |
| Player base | `global/entities/` | `PlayerBase`, shared by the two ships |
| HUD and menus | `global/ui/` | mission HUD, pause menu, ship menu, dialog |

---

## Directory Structure

```
boot/                      boot router
cutscenes/                 base/, intro/, level_exit/
dialog/                    dialog scripts
global/                    everything shared between modes (table above), autoloads, pickups, interactables
assault/
├── layout/                AssaultLayout scene types, compiler, lint, route templates
├── assets/                sprites (by kind), shaders, gui
└── scenes/
    ├── levels/            edelia/1 (level 1), race/
    ├── enemies/           one folder per enemy, each with its ENEMY.md
    ├── allies/  hazards/  projectiles/  structures/
    ├── player/  gui/  race/
    └── systems/           wave manager, level director, routes, score, skill challenges
open_space/
├── systems/encounters/    encounter director, catalog, placement
├── scenes/                levels/ (the hub), entities/player, mission data and mission-select UI, gui
└── assets/
infiltration/
├── scenes/                entities/player, levels, systems/stairs
├── scripts/player/        config, runtime, upgrades
└── assets/
addons/                    assault_layout (the editor timeline), gut (tests)
tests/                     GUT suite (tests/README.md)
scripts/                   gate timing, leak check, sprite tools
tools/codegraph/           the code graph
```

---

## Known problems

- **The intro cutscene cannot start level 1.** `intro_cutscene.tscn`'s `next_scene_path` still names level 1's old location,
  which no longer exists. The Voeter K05M assault mission's `scene_path` names the same location.
- **The race mission cannot start from the hub.** Its `scene_path` is an absolute path on one developer's computer.
- **Infiltration has no exit**, so Edelia's third mission and every Voeter K05M mission stay locked.
- **The game has no audio.**
