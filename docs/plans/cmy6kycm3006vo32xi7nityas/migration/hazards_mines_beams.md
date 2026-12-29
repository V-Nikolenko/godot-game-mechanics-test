# Migration record: hazards, mines, beams and structures (t6)

Source: `CLAUDE.md` at commit `1142efbe`. `CLAUDE.md` itself is not edited by this task. Phase numbers and task keys inside a
passage are history: the finished epics' dossiers in `docs/epics-done/` have them.

## Hazards

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 179-180 | **Hazards are sampled by the body | already there | global_hazards.md → The hazard contract; PROJECT.md → Conventions |
| 180-182 | **A laser wall is a segment hazard | already there | global_hazards.md → A laser wall is a segment |
| 182-187 | Phase 6 gates: `tests/unit/test_hazards.gd` | merged | global_hazards.md → Hazard gates |
| 187 | (the old level-1 exit guard is replaced | already there | assault_levels.md → Layout lint |

## Mines, minefields and the Mine Layer

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 188-189 | **Mines are one family | merged | MINES.md → Variants; assault.md → The family |
| 189-190 | A mine **registers as a | merged | MINES.md → Rules every mine follows; global_hazards.md → The hazard contract |
| 190-192 | its `Hostility` is `PLAYER` | already there | MINES.md → Rules every mine follows |
| 192-193 | A pulse mine's `PlayerBase.apply_boost_disruption()` | already there | global_hazards.md → Boost disruption |
| 193-194 | an EMP mine goes through the one | already there | global_hazards.md → EMP, Phase 9; MINES.md → Variants |
| 193-194 | whose Ph7 player effect is a stand-in | history | docs/epics-done/cmug23omu000lm52wu7rak0q5/REPORT.md (t7) |
| 194 | **The Mine Layer's mines persist | already there | mine_layer/ENEMY.md → Gates |
| 194-196 | Never name | already there | MINES.md → Rules every mine follows; MINES.md → Trap |
| 196-198 | Phase 7 gates: `tests/integration/test_enemy_mines.gd` | already there | MINES.md → Tests; minefield/HAZARD.md → Tests; mine_layer/ENEMY.md → Gates |
| 199-200 | `test_player_boost_disruption.gd` (both ships | already there | global_hazards.md → Boost disruption; MINES.md → Tests; mine_layer/ENEMY.md → Gates |
| 200 | (its level-1 pin and deadline rows | history | docs/epics-done/cmug256uq0059m52wv34kmb52/REPORT.md (t20b) |
| 201 | (pre-approved levers on `mine.tscn` | merged | MINES.md → Rules every mine follows |

## Beams and the pulse ring

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 202-203 | **Enemy lasers are one owner-ticked family | merged | BEAMS.md → Files; BEAMS.md → The owner contract |
| 203-204 | The owner calls `setup(host, owner_group)` | already there | BEAMS.md → The owner contract |
| 205 | Tuning lives in `beam.tscn` | already there | BEAMS.md → Exports |
| 205-207 | A beam hurts every `player` | already there | BEAMS.md → Rules every beam follows |
| 207-208 | `rehit_interval` 0.55 > the player's | already there | BEAMS.md → Rules every beam follows; BEAMS.md → Fairness rules |
| 208-209 | Gate: `tests/integration/test_enemy_beams.gd` | merged | BEAMS.md → Tests |
| 210 | **Endpoint half (t5):** | already there | BEAMS.md → Endpoint beams, cover, strain and the laser wall |
| 211-213 | **The Pulse Ring is `EnergyRing`** | already there | BEAMS.md → Pulse Ring |

## Level 1's laser columns

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 214 | **Level 1's laser columns (Phase 8 t17):** | merged | laser_ray/HAZARD.md → registers_hazard; assault_levels.md → Level 1 |

## Turret groups, shield generators and laser fences

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 215 | **Turret groups (Phase 8 t9) are coordinators | already there | turret_group/STRUCTURE.md → What it is; turret_group/STRUCTURE.md → Behaviour; turret_group/STRUCTURE.md → Tests |
| 215 | **A `ShieldGenerator` (t9s) is a member | already there | shield_generator/ENEMY.md → Behaviour |
| 215 | **A `LaserFence` (t10) is two | already there | laser_fence/STRUCTURE.md → What it is; laser_fence/STRUCTURE.md → Modes; laser_emitter/ENEMY.md → Behaviour |
| 215 | `Mode { STATIC, CYCLE }`, ticked by | already there | laser_fence/STRUCTURE.md → Modes; laser_fence/STRUCTURE.md → Collapse and linger; laser_fence/STRUCTURE.md → Hazard; laser_fence/STRUCTURE.md → Assault |

## Twin-Laser Drones and the Laser Tender

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 216 | **Twin-Laser Drones (t12) are two drones | already there | twin_laser_drone/ENEMY.md → The rig; twin_laser_drone/ENEMY.md → Behaviour (Attack A); twin_laser_drone/ENEMY.md → Assault (R8.18); twin_laser_drone/ENEMY.md → Spawning |
| 216 | A hand-ticked drone test clears | moved | twin_laser_drone/ENEMY.md → Writing a row |
| 217 | **A Laser Tender (t13) launches its pair | already there | laser_tender/ENEMY.md → launch_pair(points; laser_tender/ENEMY.md → The launched wall; laser_tender/ENEMY.md → Behaviour; laser_tender/ENEMY.md → Spawning |
| 218 | **Hub idle and measured exits (t14):** | already there | twin_laser_drone/ENEMY.md → Hub idle; laser_tender/ENEMY.md → Hub idle |
| 218 | **build those probe calls only through | merged | laser_tender/ENEMY.md → The exit probes |

## Level 1's placement

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 219-221 | **Level 1 (t19)** places an `assault_pair` | already there | turret_group/STRUCTURE.md → Presets; twin_laser_drone/ENEMY.md → Spawning; laser_tender/ENEMY.md → Spawning |
| 221 | their pins, the density gate and the attack replays | history | docs/epics-done/cmug256uq0059m52wv34kmb52/REPORT.md (t1, t20b) |

## Names the `names` command still prints

| Name | Why |
|---|---|
| `EmpPulse.emit()` | line 193: written with its arguments, `EmpPulse.emit(tree, at, radius, …)`, in `global_hazards.md` → *EMP* |
| `Mode { STATIC, CYCLE }` | line 215: `laser_fence/STRUCTURE.md` → *Modes* lists `STATIC` and `CYCLE` and writes `Mode.STATIC` or `Mode.CYCLE` |
| `class_name PulseRing` | line 211: `BEAMS.md` writes that `PulseRing` is a different, visual-only ring |
