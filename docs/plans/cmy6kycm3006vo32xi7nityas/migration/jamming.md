# Migration record: jamming, EMP and the Hacker Frigate (t7)

Source: `CLAUDE.md` at commit `1142efbe`. `CLAUDE.md` itself is not edited by this task. Phase numbers and task keys inside a
passage are history: the finished epics' dossiers in `docs/epics-done/` have them.

## The ability lock and its signs

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 222-224 | **The ability lock (Phase 9 t1) locks H abilities | already there | global_hazards.md → Ability lock; jamming_and_emp.md → Three ways to lose your tools |
| 224-226 | Sources: a lit jammer | already there | global_hazards.md → Ability lock |
| 227 | **Its tells (t2):** | already there | global_hazards.md → Lock tells |

## Seeking ordnance and EMP

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 228 | **Seeking ordnance (t4):** a player seeker joins | already there | global_hazards.md → Seeking ordnance |
| 228 | **A player rocket never hits another player rocket** | already there | global_hazards.md → Seeking ordnance; jamming_and_emp.md → Three ways to lose your tools |
| 229 | **EMP (t5):** | already there | global_hazards.md → EMP |
| 229 | A beam brain of a mover-driven ship must override | merged | global_enemy_ai.md → Enemy AI |
| 229 | Steering `EnemyRocket`s are in | already there | global_hazards.md → EMP |

## A turret group linked to a jammer

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 230-232 | **A turret group may be linked to a jammer | already there | turret_group/STRUCTURE.md → Jammer link; jamming_structure/ENEMY.md → Turret link |
| 232-233 | Linked (t3): the hub's | merged | turret_group/STRUCTURE.md → Jammer link; turret_group/STRUCTURE.md → Spawn notes; jamming_structure/ENEMY.md → Turret link; jamming_structure/ENEMY.md → Spawn notes |

## Jamming structures

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 234 | **Jamming Structure (t7):** | merged | jamming_structure/ENEMY.md → Stats; jamming_structure/ENEMY.md → Behaviour |
| 234 | `WaveBuilder.jammer(variant)`, never in | already there | jamming_structure/ENEMY.md → Spawn notes |

## Hacker Frigate and its Hijack Pulse

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 235 | **Hacker Frigate (t8, t9):** | already there | hacker_frigate/ENEMY.md → Behaviour; hacker_frigate/ENEMY.md → Assault |
| 235 | **Build its probe calls only through | merged | hacker_frigate/ENEMY.md → Build the exit probe calls only through |
| 236 | **Its Hijack Pulse (t9):** | already there | hacker_frigate/ENEMY.md → The Hijack Pulse |
| 236 | **A long Hacker movement row must write | already there | hacker_frigate/ENEMY.md → A long movement row must switch the pulse off |

## Level 1

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 237 | **Level 1 (t14)** places one Hacker | moved | assault_levels.md → Level 1's Hacker Frigate and jamming tower |
| 237 | alive 42.00–58.30 s | wrong | The drawn route of `PlanetApproach/W12_42_0s/HackerFrigate` in `assault/scenes/levels/edelia/1/level_1_layout.tscn` ends at about 52.8 s of the section (measured with `LayoutTimelineModel.alive_at()`); 58.30 was measured on the brain-flown ship. `assault.md` says so |
| 238 | alive 62.00–89.23 s | history | docs/epics-done/cmug23onr001pm52w9swwophy/REPORT.md |
| 238-239 | ), both carried into `level_1_layout.tscn` | history | docs/epics-done/cmug256uq0059m52wv34kmb52/REPORT.md |
| 239 | `no_emp_in_assault` (over every layout) | already there | assault_levels.md → Layout lint |

## Gates, scenes and builders

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 240-241 | **Phase 9 gates not named above:** | merged | assault.md → Projectiles |
| 241-242 | `test_emp_blast_module.gd` (the player's EMP Blast | merged | SHIP_MODULES.md → EMPBlastModule |
| 242 | `test_emp_zone.gd` (`EmpZone` arm / pulse cycle | already there | emp_zone/HAZARD.md → Behaviour; emp_zone/HAZARD.md → Tests |
| 242-243 | `test_ph9_sprites.gd` | merged | jamming_structure/ENEMY.md → Build state; hacker_frigate/ENEMY.md → Build state; emp_zone/HAZARD.md → Behaviour |
| 243-244 | plus `test_jamming_structure.gd` | already there | jamming_structure/ENEMY.md → Files; hacker_frigate/ENEMY.md → Tests; global_hazards.md → Seeking ordnance |
| 244-245 | **Scenes:** `jamming_structure/` | already there | assault.md → Jamming Structure, Hacker Frigate and jammer variants |
| 246 | ([PROJECT.md](docs/architecture/PROJECT.md) | already there | jamming_and_emp.md → Three ways to lose your tools |

## Corrected on the way

`global/ship_modules/SHIP_MODULES.md` → *EMPBlastModule* said the blast stuns every enemy by `process_mode = DISABLED`. The code
(`emp_blast_module.gd`) asks `answers_emp()` first and only freezes an enemy that answers false. The section now says so.

## Names the `names` command still prints

| Name | Why |
|---|---|
| `.at(-80, -220)` | lines 237-238: the old builder's design point; the layout draws the tower at world x 480, which `assault.md` gives |
| `EmpPulse.emit(..., targets := TARGET_PLAYER)` | line 229: `global_hazards.md` writes the whole signature, `targets: int = TARGET_PLAYER` |
| `Hazards.jammer_at()` | line 225: written as `Hazards.jammer_at(global_position)` |
| `PlayerBase.allow_ability_press()` | lines 222-223: written as `allow_ability_press()` under `PlayerBase` |
| `WaveBuilder.jammer(variant)` | line 234: written as `jammer(variant)`, `WaveBuilder.jammer()`, `jammer(&"pulsed")` |
| `apply_ability_lock(seconds)` | line 229: written as `apply_ability_lock(seconds, source)`, the real signature |
