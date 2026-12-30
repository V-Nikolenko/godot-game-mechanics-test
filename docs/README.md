# Map of `docs/`

**Current** pages describe the game as it is, and are updated when it changes. **Records** are history; they may
not match the game.

## Current

| Page | What it answers |
|---|---|
| [standards/documentation.md](standards/documentation.md) | How is a game document written, named and placed? |
| [standards/gdscript.md](standards/gdscript.md) | How is game code written? |
| `standards/templates/`: [enemy](standards/templates/enemy.md), [boss](standards/templates/boss.md), [structure or hazard](standards/templates/structure_hazard.md), [racer](standards/templates/racer.md), [race track piece](standards/templates/race_track_piece.md), [ally](standards/templates/ally.md), [enemy weapon family](standards/templates/enemy_weapon_family.md), [weapon](standards/templates/weapon.md), [pickup](standards/templates/pickup.md), [upgrade](standards/templates/upgrade.md), [system](standards/templates/system.md) | What does a new document of each kind hold? |
| [game-reference.md](game-reference.md) | What is in the game, and where is each thing described? |
| [game-structure.md](game-structure.md) | How does the game fit together? |
| [discrepancies.md](discrepancies.md) | Where do the documents and the game disagree? |
| [enemy-roster.md](enemy-roster.md) | Which enemies exist, and how is each spawned? |
| [game/systems/](game/systems/) | What are the rules of play shared by several elements: armour, projectiles, hazards, squads, difficulty, scoring, the race? Each page has a row in the game reference. |
| [BULLET_POOL.md](BULLET_POOL.md) | How are bullets pooled? |
| [architecture/PROJECT.md](architecture/PROJECT.md) | How is the code built? |
| [architecture/modules/assault.md](architecture/modules/assault.md) | How does the Assault mode work? |
| [architecture/modules/assault_levels.md](architecture/modules/assault_levels.md) | How are Assault levels drawn, checked and run? |
| [architecture/modules/assault_routes.md](architecture/modules/assault_routes.md) | How do enemy ships fly drawn paths? |
| [architecture/modules/open_space.md](architecture/modules/open_space.md) | How does the Open Space mode work? |
| [architecture/modules/infiltration.md](architecture/modules/infiltration.md) | How does the Infiltration mode work? |
| [architecture/modules/global.md](architecture/modules/global.md) | How do the shared components and autoloads work? |
| [architecture/modules/global_combat.md](architecture/modules/global_combat.md) | How do hits, armour, destructible parts and boss machinery work? |
| [architecture/modules/global_enemy_ai.md](architecture/modules/global_enemy_ai.md) | How do enemy brains, squads and difficulty work? |
| [architecture/modules/global_hazards.md](architecture/modules/global_hazards.md) | How do hazards, EMP and ability locks work? |
| [architecture/modules/shell.md](architecture/modules/shell.md) | How do boot, cutscenes and dialog work? |
| [tests/README.md](../tests/README.md) | How are tests run and written? |

A document about one element lies beside its scene (`ENEMY.md`, `HAZARD.md`, `STRUCTURE.md`, `RACER.md`). The
[writing rules](standards/documentation.md) name the home of every kind of element.

## Records

History; may not match the game.

| Record | What it holds |
|---|---|
| `plans/` | research, plan and review of each task and epic |
| `epics-done/` | one dossier per finished epic |
| `ideas/` | notes shared by the phases of an idea |
| `superpowers/` | older specs, plans and research |
| [enemy-rework/current-enemies.md](enemy-rework/current-enemies.md) | the enemy roster as it was before the rework |
| [race-improvements](race-improvements/00-overview.md) | race combat changes: all built, one optional tolerance change was not |
| [sniper-enemy.md](sniper-enemy.md) | a pointer left from an earlier Sniper design |
| [discovered-bugs.md](discovered-bugs.md) | an old log of defects, closed to new entries |
| [ProjectStructure.md](../ProjectStructure.md) | an old structure page, now only a pointer to PROJECT.md |
| [assault/DEVELOPMENT_PLAN.md](../assault/DEVELOPMENT_PLAN.md) | the original Assault combat plan |
