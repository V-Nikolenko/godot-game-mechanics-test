# Migration record: bosses, destructible parts and capital wrecks (t5)

Source: `CLAUDE.md` at commit `1142efbe`. `CLAUDE.md` itself is not edited by this task. Phase numbers and task keys inside a
passage are history: the finished epics' dossiers in `docs/epics-done/` have them.

## Boss building blocks and the Dreadnought

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 47 | **Bosses are built from `global/boss/` | merged | global_combat.md → Boss phase ladder |
| 47 | the Space Fortress (`assault/scenes/enemies/space_fortress/` | already there | space_fortress/ENEMY.md → The armoured hull; space_fortress/ENEMY.md → Phase ladder; global_combat.md → Boss phase ladder; global_combat.md → Boss reinforcements |
| 47 | The Phase 12 **Dreadnought** | already there | assault/scenes/enemies/dreadnought/ENEMY.md → Dreadnought |
| 47 | shell built in t6, spawn and test through | merged | dreadnought/ENEMY.md → Spawn and test a Dreadnought |
| 47 | movement in t7, where the brain owns the heading | merged | dreadnought/ENEMY.md → Movement |
| 47 | weapons in t8, every WEAPON mount bound | already there | dreadnought/ENEMY.md → The per-part gate |
| 47 | a movement row spawns `opts.bare` | moved | dreadnought/ENEMY.md → Spawn and test a Dreadnought |
| 47 | its wake in t9 | already there | dreadnought/ENEMY.md → Engine wake; global_combat.md → Capital-ship exhaust trail |
| 47 | its critical ram in t10 | already there | dreadnought/ENEMY.md → The critical ram; global_combat.md → Capital-ship ram |
| 47 | its bays in t11 | already there | assault/scenes/enemies/dreadnought/ENEMY.md → Reinforcement bays |
| 47 | its Assault bullet density in t12 | already there | assault/scenes/enemies/dreadnought/ENEMY.md → Tests; assault/scenes/enemies/dreadnought/ENEMY.md → Scene |
| 47 | and its hub draw 22 in t14 | already there | assault/scenes/enemies/dreadnought/ENEMY.md → Placement; assault/scenes/enemies/dreadnought/ENEMY.md → Dreadnought; dreadnought/ENEMY.md → Design checklist |
| 47 | It is the second: all eight parts | already there | assault/scenes/enemies/dreadnought/ENEMY.md → Phase driver; global_combat.md → Boss phase ladder |
| 47 | Never call a boss a "station" | merged | global_combat.md → Boss phase ladder; assault/scenes/enemies/dreadnought/ENEMY.md → Dreadnought; space_fortress/ENEMY.md → Behaviour |

## Destructible parts and their guns

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 116-120 | **A large enemy is built from destructible parts | already there | global_combat.md → Destructible parts |
| 121 | weapons (`EnergyHitScan`) never search that group | already there | global_combat.md → Destructible parts; assault.md → EnergyHitScan |
| 122 | **A part carries guns (Phase 10 t3):** | merged | global_combat.md → Destructible parts; assault.md → TurretMount extends Node2D |
| 122 | and a mount's `traverse_deg` (360 = unlimited | merged | assault.md → TurretMount extends Node2D |
| 123-125 | **Each gun checks its own line (Phase 19 t2):** | merged | assault.md → TurretMount extends Node2D |
| 125-126 | Gate `tests/integration/test_gun_line_of_sight.gd` | merged | tests/README.md → Traps the boss tests had to work around; assault.md → TurretMount extends Node2D |

## The Space Fortress

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 137 | **The Space Fortress's geometry weapons (Phase 11 t16)** | already there | space_fortress/ENEMY.md → Geometry weapons |
| 137 | A hand-ticked movement row of `test_space_fortress.gd` | moved | space_fortress/ENEMY.md → A hand-ticked movement row spawns through |
| 137 | the measured Assault density row counts | already there | space_fortress/ENEMY.md → Measured Assault density |
| 138-140 | **Boss warnings (Phase 20 t4):** | already there | space_fortress/ENEMY.md → Core ring cue; space_fortress/ENEMY.md → Warning light; dreadnought/ENEMY.md → Warning light; dreadnought/ENEMY.md → The critical ram; dreadnought/ENEMY.md → Parts |
| 141 | **Its art (t9)** lives in | already there | space_fortress/ENEMY.md → Scene; space_fortress/ENEMY.md → Tests |

## Capital wrecks and the four heavy hulls

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 147-150 | **Capital wreck pieces (Phase 19 t10, t11):** | already there | wreck/HAZARD.md → Capital ship pieces and the ghost; wrecks_and_cover.md → Hull pieces of the heavy ships |
| 151-153 | **The four heavy hulls crush wrecks (Phase 19 t12):** | already there | global_hazards.md → Hull crushing; wrecks_and_cover.md → The heavy ships crush wrecks |
| 153-154 | A row that wants a wreck to stay inside | moved | tests/README.md → Traps the boss tests had to work around; global_hazards.md → Hull crushing |
| 154 | Gate: the crushing rows of | already there | wreck/HAZARD.md → A capital hull crushes it |
| 155-157 | **A big hull is reached at its hull (Phase 19 t6):** | already there | global_hazards.md → The hazard contract; space_fortress/ENEMY.md → Stats; heavy_gunship/ENEMY.md → Stats |
| 158-160 | **Enemy beams and rings hurt parts too (Phase 19 t17):** | merged | assault.md → EnergyHitScan; global_combat.md → Destructible parts; space_fortress/ENEMY.md → Stats |
| 161-164 | **The Carrier and the Fortress have mass (Phase 19 t7):** | already there | carrier/ENEMY.md → Hazards and wells; space_fortress/ENEMY.md → Brain; global_hazards.md → The hazard contract; global_enemy_ai.md → Enemy AI |
| 165-167 | **The Dreadnought steers by its heading (Phase 19 t8):** | already there | dreadnought/ENEMY.md → Steering round danger; global_hazards.md → The hazard contract |
| 168-170 | **Danger zones (Phase 19 t13):** | merged | space_fortress/ENEMY.md → Danger zones; dreadnought/ENEMY.md → Herding; global_hazards.md → The hazard contract |
| 171-173 | **Hazard tactics by difficulty (Phase 20 t11):** | merged | global_enemy_ai.md → Tactics that switch on by level |

## The rest of Phase 19

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 174-175 | **The rest of Phase 19:** a Support Ship | already there | support_ship/ENEMY.md → The shield needs a clear line |
| 175-176 | the nine capital piece textures | merged | wreck/HAZARD.md → Art |
| 176-177 | a plain ship with 40+ max HP smokes | already there | global.md → Plain ships smoke when nearly dead |
| 177-178 | Phase 19 is closed; its dossier is | history | docs/epics-done/cmug2tp2h00abm52wh93kw10d/REPORT.md |

## Names the `names` command still prints

| Name | Why |
|---|---|
| `DreadnoughtBrain._herd_side()` | line 169: `dreadnought/ENEMY.md` → *Herding* writes `_herd_side()` |
| `EnemyMover.avoid_by_heading` | line 165: written as `avoid_by_heading` in `global_hazards.md` → *How enemies feel and avoid hazards* and `dreadnought/ENEMY.md` |
| `FortressBrain._tick_core_ring()` | line 139: `space_fortress/ENEMY.md` → *Core ring cue* writes `_tick_core_ring()` |
| `FortressBrain.pick_station_point()` | line 168: `space_fortress/ENEMY.md` → *Brain* writes `pick_station_point()` |
| `Hazards.pulse_damage()` | line 155: written as `pulse_damage` in the `Hazards` rows of `global_hazards.md` → *The hazard contract* |
| `TurretMount.Variant.HEAVY_CANNON` | line 122: written as `HEAVY_CANNON`; "the first shooter of that round" is history, and the round's shooter is in `assault.md` (the Heavy Shell is the heavy cannon mounts') |
| `TurretMountSlot.traverse_deg_override` | line 122: written as a slot's `traverse_deg_override` |
| `begin_spin()` | line 137: written as `begin_spin(0)` |
| `brain.wire_mounts()` | line 47: written as `DreadnoughtBrain.wire_mounts()` / `wire_mounts()` |
| `docs/epics-done/cmug2tp2h00abm52wh93kw10d/` | line 177: history; the dossier itself |
| `mover.steer_clear(desired, config.avoid_lookahead)` | line 166: written as `EnemyMover.steer_clear()` looking `avoid_lookahead` s ahead |
