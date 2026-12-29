# CLAUDE.md

A space action game in **Godot 4.6 (Forward+)**. The player moves between three modes: **Assault** (autoscrolling shooter,
with a race mode inside it), **Open Space** (free flight, hub and mission select) and **Infiltration** (isometric ground
combat). Each mode has its own folder; shared code is in `global/`.

This file holds only what every session needs before it opens its first file. Everything else has a home below.
New knowledge goes there, not here.

## Where to look

| You need | Go to |
|---|---|
| Who calls, emits, listens to or instances something; what a change breaks | the code graph, next section |
| How the code is built: modules, autoloads, game loop | [PROJECT.md](docs/architecture/PROJECT.md): look things up in it, don't read it whole |
| How code is written here | [coding standards](docs/standards/gdscript.md) |
| A rule of play shared by several elements: armour, hazards, squads, difficulty, routes, race | a page in `docs/game/systems/`; find it in the [game reference](docs/game-reference.md) under *Gameplay systems* |
| How one mode works | [assault](docs/architecture/modules/assault.md) (levels: [assault_levels.md](docs/architecture/modules/assault_levels.md), routes: [assault_routes.md](docs/architecture/modules/assault_routes.md)), [open space](docs/architecture/modules/open_space.md), [infiltration](docs/architecture/modules/infiltration.md), [shell](docs/architecture/modules/shell.md) |
| A shared component and how to wire it | [global.md](docs/architecture/modules/global.md) and its integration recipes; combat in [global_combat.md](docs/architecture/modules/global_combat.md), enemy AI in [global_enemy_ai.md](docs/architecture/modules/global_enemy_ai.md), hazards in [global_hazards.md](docs/architecture/modules/global_hazards.md); edge cases in its test in `tests/unit/` |
| One enemy, hazard, structure or racer, and the traps of testing it | `ENEMY.md`, `HAZARD.md`, `STRUCTURE.md` or `RACER.md` beside its scene |
| Mines or enemy beams | [MINES.md](assault/scenes/projectiles/enemy_ordnance/mines/MINES.md), [BEAMS.md](assault/scenes/projectiles/enemy_beams/BEAMS.md) |
| What is in the game, and where it is described | [game reference](docs/game-reference.md) |
| How to spawn an enemy | [enemy roster](docs/enemy-roster.md) |
| How to run and write tests | [tests/README.md](tests/README.md) |
| Why something was built that way | `docs/epics-done/` |
| Every other document | [map of docs](docs/README.md) |

`tests/README.md` (230 KB) and `open_space.md` (80 KB) are very long; `assault.md`, `assault_levels.md`, `global.md`,
`global_combat.md` and `global_enemy_ai.md` are 50–60 KB. Find the heading first, then read that section.
Opening a file of one area loads a short reminder from `.claude/rules/`. It does not load when you only search or use a
script, so read the area's document before you change something there.

## Code graph: ask it before you grep

`tools/codegraph/q` knows every class, method, signal and scene and how they are connected. Use it before you search for a
symbol and before you change a shared class or signal.

```bash
tools/codegraph/q explain player_health_changed    # a class, signal or file and all its connections
tools/codegraph/q callers BaseEnemy.apply_emp      # who calls it
tools/codegraph/q affected ShipConfig --depth 1    # what a change there can break (--depth 2 for a leaf class)
```

It rebuilds itself. Check the line behind an `INFERRED` connection. Never run `graphify update`, `extract` or `watch`: they
would wipe the graph. More: [tools/codegraph/README.md](tools/codegraph/README.md).

## Skills you must use

- **`feature-workflow`** at the start of every work item. It decides how much process the item needs. A long process for a
  one-line fix is as wrong as none for a system change. A small item that turns out large ends with `Result: ESCALATE`.
- **`game-documentation`** before finishing any change that adds, reworks, renames, moves or deletes an element, component,
  module or mechanic, and for any work on documents.
- **`pixel-art-generation`** before generating any art. `assault/` and `open_space/` are strictly top-down, never isometric; a
  wrong angle cannot be fixed in code. `infiltration/` is the isometric mode, and that skill does not cover it. Use PixelLab
  freely: make candidates and regenerate what is only acceptable.

## Before you finish

- Tests are GUT, in `tests/`, and mostly pin today's behaviour, bugs included. **Before you write one, read [tests/README.md](tests/README.md)
  and the document of what you test**: save files, signal arguments and abandoned waits cause failures that have nothing to do with your code.
- The gate is `bash /agent/verify.sh`: import, start, all tests, no leaked objects. Without that script:
  `godot --headless --path . --import`, then
  `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`.
- Never delete or loosen a check to make it pass. No gate step looks at a picture or plays the game: say what you did not see.

## Git

- Work on **`agent/auto-dev`**. Check with `git branch --show-current` before the first change; if you are on another branch,
  switch first. No other branches or worktrees unless asked.
- **Never touch `main`**, never force-push, never rewrite history. The owner merges to `main` by hand.
- **In an AI-Kanban run you neither commit nor push.** The board runs the gate after you, then commits and pushes.
- In an interactive session, commit and push once the gate is green, without asking. Write a subject that names what changed.

## Traps that give no error

- **Never run the Godot MCP tool `update_project_uids`.** It does nothing, or it strips every UID and comment.
  [Why](tests/README.md#never-run-the-godot-mcp-update_project_uids-tool)
- **Never type a `uid://` and never copy one** from another file. Leave it out, or
  [mint one](tests/README.md#never-run-the-godot-mcp-update_project_uids-tool).
- **Never write to a resource you got from `load()` or `preload()`.** Everything that uses it shares it.
  [Standards 6](docs/standards/gdscript.md#6-data-in-resources)
- **Every projectile has exactly one owner**: a `BulletPool`, or it frees itself. Otherwise it stays forever.
  [Standards 11](docs/standards/gdscript.md#11-coupling-and-ownership)
- **One writer of motion.** An enemy's brain requests, its `EnemyMover` moves; only `ShipTurnController` turns the open-space
  ship. A second writer fights it without a message. [Standards 11](docs/standards/gdscript.md#11-coupling-and-ownership)
- **Offsets of waves, spawns and formation slots are design units** (640 × 360), scaled at runtime: never multiply them
  yourself. Routes and layouts are drawn in view pixels and are not scaled. [Standards 6](docs/standards/gdscript.md#6-data-in-resources)
- **Declare a signal with exactly what it emits.** Godot does not check it. [Standards 5](docs/standards/gdscript.md#5-signals)
- **A test script that does not compile is skipped, not failed**, by GUT itself. Read the output of a new test once.
- **The code is the truth.** Where a document disagrees and you do not fix it, add a row to
  [discrepancies.md](docs/discrepancies.md).

## Where new knowledge goes

A fact about one element goes to its document, about a shared part to the module page, about tests to `tests/README.md`, a code
rule to the [standards](docs/standards/gdscript.md). A trap that fails without a message also gets one line in the matching
file of `.claude/rules/`. This file changes only when an instruction changes that every session needs. The gate fails above
200 lines or 12,000 characters. [All homes](docs/standards/documentation.md#1-before-you-write)
