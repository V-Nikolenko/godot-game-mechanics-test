# Audit: everything in scope except the 25 enemy documents (2026-12-29, commit dcde76d7)

Enemies are in [enemies_a.md](enemies_a.md) and [enemies_b.md](enemies_b.md); sizes of every file are in [metrics.md](metrics.md).
Scripts used are throw-away (`/tmp/p4/`); the commands are given so the plan can repeat them.

## 1. Racers (6 `RACER.md`)

**Shape today.** All six share one shape: `**Role:**`, `**Fantasy:**`, `## Stats` (Property | Value, no setting), `## State Graph`
(ASCII diagram), `## States` (one H3 per state named after its script, each with *Behaviour* bullets full of method names and a
*Tuning exports* table Export | Default | Meaning), `## Tuning Notes`, `## Files`. No status line, no summary, no Concepts, no
history, no plan pointers. Design and implementation are mixed in every state section. 85–196 lines, 2–8 KB.

**Truth check, exports against the state scripts** (script compared every `| \`name\` | value |` row with every `@export` default
in `states/*.gd`; the scenes override no state export, so the script default is the value):

| Racer | Result |
|---|---|
| Pacer, Reacher, Bogomol | every documented export matches; nothing undocumented |
| Fang | `fire_cd` doc 0.7, code 1.4 (row exists); **undocumented:** `fang_lunge_state.gd` `initial_delay` 20, `lunge_cooldown` 10 (row exists), `lunge_cruise` 1.0 (new, harmless) |
| Booster Gold | `fire_cd` doc 0.5, code 1.0; `cooldown` doc 7, code 12; `initial_delay` 25 undocumented (all in the existing row) |
| Isac | `fire_interval` doc 0.12, code 0.25 (row exists); `isac_spray_state.gd` `aim_tol` 120 undocumented (row exists); Stats row "Bullet pool size 24 (… sustain 0.12 s fire rate)" and *Tuning Notes* "~33 DPS" are wrong with it |

**Stats tables against the scenes:** HP (60/60/60/70/90/65), max top speed (600 default for Pacer and Booster Gold, 560, 480 for Isac)
and Isac's `decay_per_sec` 14 / Booster Gold 16 match `*.tscn` and `race_participant.gd` defaults. Every scene has
`permanent_charges = 10`; the documents say 1, Bogomol 2 — an **Undecided** row (stays; pages mark it with `> **Undecided:**`).
Booster Gold's "16 is the lowest" decay is wrong (Isac 14; existing row).

**Bogomol:** the *MINE_DROP* section names `RaceWorld.track_y_for_screen_y` and "under Bogomol's parent" (existing row; code adds the mine
to `race_track` at `to_local(drop_at)`). It also holds the **track mine's** values (`mine.gd`: `damage` 30, `arm_delay` 0.4,
`trigger_radius` 46, `lifetime` 8; group `mines`), and the index row *Track mine* links to its anchor
`#mine_drop-bogomol_mine_stategd`. The writing rules put race track pieces on one shared page, so the mine's values belong in
`RACE_HAZARDS.md`, and Bogomol links there; the index row must be repointed (the anchor disappears either way).

**Isac:** "positions near ship clusters / drifts toward the densest part of the field" is wrong (existing row); the same claim is the
header comment of `isac_prowl_state.gd` line 1, and the row names it. The phase allows comment changes only where a row names them:
the plan must decide whether this row counts (it says "the script's header comment says the same").

**Repeated shared rules** (→ [race.md](../../../game/systems/race.md), 15 KB, has *Top speed*, *Boost pads*, *What hurts*, *What the
rivals do*, *States*, *Stats*): every `RACER.md` explains top-speed gain/decay/loss per hit, the pad lunge, the shared dodge reflex
(`race_ship.gd`) and `RacerStateMachine` in its own words in *Tuning Notes* and state bullets. These go to links. What stays: each
racer's states, its exports, its HP/top speed/decay, its weapon values.

**Inbound links:** one live anchored link (`game-reference.md:119` → Bogomol `#mine_drop-…`). Phase 2/3 records: no row homes in a
`RACER.md` (checked with the home extraction in section 7).

**Template need:** none exists. A racer is closest to the enemy template without the checklist: Design (*Behaviour* per state in
words, *Telegraphs*, *Counterplay*), Stats (ship values; per-state values with `<state>.<export>` as the setting; shield charges row
with the undecided marker), Implementation (*Scene*, *States* with the graph and transitions, *Tests*, *Files*). The ASCII state graph
fits Implementation.

## 2. Race track pieces (`RACE_HAZARDS.md`, 198 lines, 9.8 KB)

**Shape today:** intro, *The hazard contract* (code: duck-typed `danger_rect()`/`is_lethal_now()`, `HazardSystem`), then one H2 per
piece (`RaceWall`, `RaceAsteroid`, `RaceLaser`, `DashPanel`) with Role/Threat lines, a Property | Value table and an *Exports* table,
then *Files*. No status, no summary, no history.

**Missing pieces** (index rows *not documented yet*):

| Piece | Code facts (read in the scripts) | Placed |
|---|---|---|
| Finish line (`finish_line.gd`, `FinishLine`, root `Area2D` with a 1,280 × 36 yellow `ColorRect` banner) | purely visual; joins group `finish_line`; `RaceLevelConfig._ready()` sets `RaceDirector.track_length = abs(finish.position.y)`, so the marker's Track-local Y *is* the race length; frees itself `cull_margin` 160 px below the screen; finishing is decided by `RaceDirector` comparing `track_y` with `track_length` | `race_level_1.tscn` `Track/FinishLine/Finish` at (640, −18000) |
| Track obstacle (`obstacle.gd`, `TrackObstacle`, `Node2D`) | joins group `asteroids` so racer sensors and `LateralMover` avoid it; polls ships of groups `player` and `racers` within `contact_radius` 42 and emits `HurtBox.received_damage(damage 18)` with a per-ship `hit_cooldown` 1 s; idle above the screen; frees `cull_margin` 160 px below | **no scene instances `obstacle.tscn`** (`RACE_HAZARDS.md` *Files* already says so) |
| Track mine (`mine.gd`, `Mine`) | see Bogomol above; `damage` 30, `arm_delay` 0.4, `trigger_radius` 46, `lifetime` 8, group `mines` | dropped by Bogomol only |

Whether the obstacle's hit also costs top speed: the script comment says so "via DamageReaction / the player's hurt handler" — **not
checked**; the converter must read `damage_reaction.gd` / `player_race_controller.gd` or leave it out.

**Repeated shared rules:** the intro and *The hazard contract* paragraph on what happens on overlap (player → `fail_race()`, AI →
`apply_lethal_hazard()`, bypasses shields) overlap [race.md → What destroys a ship at once](../../../game/systems/race.md); the code
half stays here or in `assault.md` → *Race sub-mode*, the rule half is a link.

**Inbound anchored links (6, all break when the headings lose their code names):** `game-reference.md:117,121,122,123`,
`race.md:253` (`#dashpanel--boost-pad`), `assault.md:564` (`#dashpanel--boost-pad`).

**Phase 3 check:** 51 sentences of the old `assault.md` race text survive *only* word for word in this page (owner task t22). Rewording
them makes `check_move.py all` fail unless a row is added to `t22.md` (see section 7).

**Template need:** a race track piece template (one shared page, one H2 per piece, each with role, who it affects, contact rule,
telegraph, how it ends, how it breaks; one Stats table per piece or one table with a *Piece* column).

## 3. Hazards (10 `HAZARD.md` besides `big_asteroid`)

| File | Lines | Shape today | History / pointers | Notes |
|---|---|---|---|---|
| `emp_zone` | 36 | link line, Role/threat, Stats (Property \| Value), Behaviour, Tests | plan path line 7; "t12", "Phase 9" | jamming rules already link [jamming_and_emp.md](../../../game/systems/jamming_and_emp.md); test traps (`_element_radius()` sweep) stay |
| `energy_anomaly` | 44 | Stats, Behaviour, Telegraph, Files | plan path line 5; "t5" art | → [hazards.md](../../../game/systems/hazards.md) |
| `engine_wake` | 41 | Stats, API, Behaviour, Tests | "IDEAS §9", "Phase 18" | Carrier puffs at 0.8 radius: element fact; → `destructible_parts`/`boss_phases` only for who leaves it |
| `gravity_field` | 32 | Stats, Behaviour, Tests | plan path; "t5"; "Phase 6 t17 section" | left by the Bomber's gravity bomb: link to the new ordnance page |
| `gravity_well` | 50 | Stats, Behaviour, Telegraph, Files | plan path; "t5" | the template names it a good example |
| `laser_ray` | 87 | Stats, Behaviour, two H2s named after exports, Files | 5 lines "Phase 8/15", heading "(Phase 8, t17)" | `laser_wall.tscn` variant; `hit_mask_override` 128 (allied fighters die too: phase 3 correction) |
| `minefield` | 63 | Nodes, Exports, Behaviour, measured enemy reactions, Tests, Placement | "Phase 6", "Phase 15" | mine values belong to `MINES.md`; the field's own exports stay |
| `reactor_field` | 32 | Stats, Behaviour, Tests | plan path | left by an explosive wreck → [wrecks_and_cover.md](../../../game/systems/wrecks_and_cover.md) |
| `small_asteroid` | 46 | Stats, Behaviour, Files | none | asteroid touch rule corrected in phase 3 (every enemy is hurt) — re-read against `big_asteroid` |
| `wreck` | 215 | Scenes, behaviour, lifetime, wrecks left by a death, capital pieces, explosive wreck, `DebrisFragment`, Files | none | 17 KB, largest; much overlaps [wrecks_and_cover.md](../../../game/systems/wrecks_and_cover.md) (22 KB); needs an `**On this page:**` line |

None has a status line, summary or Concepts line; every Stats table lacks the *Setting* column (most rows already name the export in
the property cell, so the conversion is mechanical). No live inbound anchored links into any `HAZARD.md`. `big_asteroid` is the
converted example (phase 1): only its links are checked. Phase 2/3 records home 6 rows in `emp_zone → Behaviour` and 5 in
`wreck → Wrecks left by a death`, among others (section 7).

## 4. Structures (2 `STRUCTURE.md`)

- `laser_fence` (72 lines): *Build state* block lines 7–10 with a plan path; "Phase 15" in a rule line. Headings *What it is*, *Modes*,
  *Collapse and linger*, *Power and groups*, *Hazard*, *Assault*, *Exports*. The template names it a good example, but it has no
  status, summary or Stats-with-settings. 27 phase 2/3 rows home in *Modes* and *What it is*.
- `turret_group` (134 lines): *Build state* lines 9–12 with a plan path; 12 history lines ("R8.11", "Phase 20 t2/t3", "Phase 16 t10a",
  "plan §2.17", "(retired …)"); heading *Jammer link (Phase 20 t2)*; a *Difficulty* section (→ [difficulty.md](../../../game/systems/difficulty.md));
  jammer link rules (→ [jamming_and_emp.md](../../../game/systems/jamming_and_emp.md)); presets. 28 phase 2/3 rows home in
  *Behaviour* and *What it is*.

## 5. Enemy weapon families

| Page | State | Work |
|---|---|---|
| `BEAMS.md` (156 lines, 15 KB) | Title "the Phase 8 enemy energy-weapon family"; plan path line 5; 13 history lines; headings *Endpoint beams, cover, strain and the laser wall (t5)*, *Pulse Ring (`EnergyRing`, t3)*, *Exports (one scene per kind; …)*, *Fairness rules (gate rows …)*; no status/summary/Design/Stats split | full conversion. Two live inbound anchors: `.claude/rules/projectiles_hazards.md:28` `#the-owner-contract` (keep the heading or fix the rule), `game-reference.md:90` `#pulse-ring-energyring-t3` (breaks). 26 phase 2/3 rows home in *Rules every beam follows*, *The owner contract*, *Exports* |
| `MINES.md` (69 lines, 7.9 KB) | No history; headings *Files*, *Variants*, *Rules every mine follows*, *Tests*; no status/summary/Stats split | conversion; 55 phase 2/3 rows home in its four headings — re-home carefully |
| `ROUNDS.md`, `ROCKETS.md` | phase 3, on the shape; status, Concepts, Design/Stats/Implementation | links and the Stats/Design border only. `ROCKETS.md`'s title says "the Missile Corvette's ordnance", but the Heavy Gunship and the Carrier launch rockets too (enemy docs, roster *Quick Rules*) — check the title against the launchers |
| Bombs and torpedo | no page; index row links `assault.md#projectiles--bullet-pool`; scenes `enemy_ordnance/energy_torpedo.tscn`, `gravity_bomb.tscn`, `pursuit_bomb.tscn`, `mine.tscn`, scripts `enemy_ordnance.gd`, `enemy_ordnance_scenes.gd` | new family page; facts in bomber/dreadnought `ENEMY.md` and `assault.md` (see enemies_a.md) |
| Hijack pulse | no page; index row links `hacker_frigate/ENEMY.md` | decision in enemies_b.md |

The enemy weapon family has no template. `ROUNDS.md` and `ROCKETS.md` already show a shape the owner accepted: Design (with *Rules
of play* and a per-kind subsection), Stats (one row per kind with settings), Implementation (*Owner scripts*, *The contract with a
launcher* / *How a shooter uses one*, *Traps*, *Tests*). A template can be taken from them.

## 6. Ally Fighter (no page; index row *not documented yet*)

Code (`assault/scenes/allies/ally_fighter/`): `AllyFighter` (`CharacterBody2D`, not a `BaseEnemy`), group `allies`; `speed` export 100
(standalone flight straight up); own `BulletPool` of 8 `bullets/bullet.tscn`; a `ForwardAttackPattern` in an `AttackController` with
`driven_by_brain` true, ticked by `route_tick()` from `RouteFollower` or its own `_physics_process`; spawn offset (0, −10).
Config `ally_config.tres` (`AllyFighterConfig` extends `ShipConfig`): `max_health` 15, `collision_damage` 25, `fire_interval` 0.75,
`bullet_damage` **20** (the script default is 10, and `ally_fighter.gd` falls back to 10 when no config), `aim_mode` "FORWARD"
(`AUTO_AIM` is named only in a comment: **no script reads `aim_mode`**; grep finds it only in `ally_config.gd` and a list of names in `test_route_actions_guns.gd:314`).
Scene: body layer 4; `HurtBox` layer 128, mask 1281; `ContactHitBox` layer 64, damage 25, `damage_type` 2. Dies at 0 HP with an
explosion; a standalone ally frees itself when it leaves the projectile world rect. `ShipConfig.privatise()` in `_init`/`_enter_tree`.
Builder: `WaveBuilder.ally()`; template route `assault/layout/templates/ally_rise_bottom.tres`; level 1 *cloud descent* opens with five.

Facts about it stand today in: `enemy-roster.md` → *Non-Enemy Spawns* (builder, "ignored by player weapons"), `enemy_routes.md` (*Allies,
asteroids and the Bonus Drone*), `assault_routes.md` (same heading, code), `global_combat.md:49,66`, `global.md:446`, `assault.md:69,191,234,502`,
`projectiles.md` (what hits allies), `hazards.md`/`wrecks_and_cover.md` (allies spared), `waves_and_layouts.md:176`. The Undecided row
"allied fighters take no hull stress, wreck blast or placed mine" is about it. Test: `tests/integration/test_rail_baselines.gd`
(`_shots_at()`, `test_an_idle_frame_does_not_tick_the_ally_gun`).
Code comment `ally_fighter.gd` line 18 carries "(Phase 15 t10)": not in scope (no discrepancy row names it).

Template need: an ally template (Design: behaviour, who it hits and who hits it — by link, how it ends; Stats; Implementation: scene,
route use, weapon, tests, files). No checklist (the enemy gate sweeps only `BaseEnemy` directories).

## 7. The earlier phases' checks will see this phase

**Phase 2** `check_migration.py coverage` (ok today): 147 rows home in element documents as `page → heading`; a heading that is renamed
or removed breaks the row (a home must name an existing heading or bold opening).

**Phase 3** `check_move.py all` (ok today: 1,718 rows, 23 records). Measured by a copy of the script that treats the in-scope documents
and the roster as not living (`/tmp/p4/cm_sim.py`):
- **82 sentences** of the old module text survive *only* word for word in this phase's pages: 51 in `RACE_HAZARDS.md` (t22's area),
  31 in `enemy-roster.md` (t18 16, t9 15). Rewording or removing them needs rows in those tasks' records; an extra record file fails the
  script ("no task of this epic").
- **517 rows** of phase 3 records name a home in an element document or the roster (503 fail when those pages are absent). Top homes:
  `defense_turret → Mounts` 34, `→ Behaviour` 31, `MINES.md → Rules every mine follows` 29, `laser_tender → Behaviour` 27,
  `hacker_frigate → The Hijack Pulse` 27, `→ Behaviour` 23, `twin_laser_drone → The rig` 21, `BEAMS.md → Rules every beam follows` 19,
  `hacker_frigate → Tests/Assault/Test seams/Stats/Hub idle` 18–19 each, `jamming_structure → Variants` 16.
- The home check is a **prefix** match (phase 3: "the beginning of a heading … 5 characters or more"; phase 2: an existing heading or bold
  opening), so dropping a trailing history tag (`Encounter lifecycle (Phase 13)` → `Encounter lifecycle`) breaks nothing in phase 3; moving a
  fact under a new heading does.

So the conversion needs a mechanical **re-home step**: per document, a map old heading → new heading, applied to the *Home* cells of both
earlier record folders, then both checks re-run. Phase 3 did the same to phase 2's records (commits `ac4a2277`, `0bbcc06d`, `2c8fff52`
touch them).

`pointers.py all` (phase 3): 53 prose pointers `page.md → *Place*`, all lead somewhere; 9 of them point into element documents. Re-run after
renames.

## 8. Other places that name element headings

- `docs/enemy-roster.md` (67.6 KB): per-enemy sections lines 120–672 (builder, scene, movement, shoots, score, examples) and *Non-Enemy
  Spawns*; *First-pass roster (IDEAS §36)* (lines 62–82) is checked by `test_enemy_docs.gd` (`FIRST_PASS_HEADING`, `FIRST_PASS_ROWS` 13,
  table header `| §36 entry | Scene |` in its synthetic test). *Roster at a glance* is checked (verbs equal the `ENEMY.md` verbs).
  Section titles still carry "(Phase 8)", "(Phase 9)", "(Phase 11 boss)". *Enemy weapons* sends bombs and the torpedo to the Bomber and
  Dreadnought documents (repoint to the new page). *Assault route actions* says "`<family>_route_actions.gd`" (files exist, no class).
- Roster sizes: per-enemy sections (lines 120–671) 45 KB; *Roster at a glance* 9.7 KB; *Hazard profile and wrecks* + *Movement Types* +
  *Formation Types* 5.2 KB. A per-enemy section mixes the spawning guide (*Builder*, *Squads*, the GDScript examples, the level-author config
  fields) with copies of the element document (*Movement*, *Shoots*, *Assault exit*, *HP* and *Score* with values: HP and points have their
  homes in the `ENEMY.md` Stats and `scoring.md`). The *Hazard profile and wrecks* table is a comparison of 6 config fields across ships, the
  kind of table §8 of the writing rules allows when the comparison is the subject; it names the fields, so it can stay.
- `test_enemy_docs.gd`: `HEADING := "## Design checklist (IDEAS §43)"`, `FIRST_PASS_HEADING := "## First-pass roster (IDEAS §36)"`; the
  enemy template and `test_docs_integrity.gd` (`test_the_enemy_template_satisfies_the_enemy_gate`) follow `HEADING`. Renaming means
  changing the constant, 25 `ENEMY.md` files, the template, the skill text and `tests/README.md:1231,1288` in one task.
- `tests/README.md:342` points at `dreadnought/ENEMY.md → *Tests*`; `:1238` at "its own ENEMY.md lists every row".
- `.claude/rules/projectiles_hazards.md:28` (`BEAMS.md#the-owner-contract`), `enemies.md`, `tests.md`, `game-documentation/SKILL.md:71,146`,
  `docs/README.md:32` name the documents but no headings except the BEAMS one.
- `docs/standards/templates/structure_hazard.md` names `gravity_well`, `wreck` and `laser_fence` as good examples; `enemy.md` names
  `fighter` and `defense_turret`; `boss.md` names Space Fortress, Dreadnought and Carrier. After conversion they should be true examples.

## 9. Index rows (`docs/game-reference.md`) in scope

- 18 + 8 + 2 + 11 + 2 + 7 + 1 + 6 + 7 = **62 rows** in Enemy ships, Stationary enemies, Bosses, Hazards, Structures, Enemy weapons,
  Allies, Racers, Race track pieces.
- `not documented yet`: Ally Fighter, Finish line, Track obstacle.
- Rows whose link breaks with this phase: *Pulse ring* (`#pulse-ring-energyring-t3`), *Bombs and torpedo* (into `assault.md`), *Track
  mine* (Bogomol anchor), the four track pieces with code-named anchors, *Hijack pulse* (if it gets a page).
- `test_docs_integrity.gd` (`_row_messages`, lines 375–393) compares a row's label with the first `**Status:**` line of the page it links,
  only when the link has **no `#`** and the page has a status line; it compares the label before ` — `, not the note. Adding status lines
  to the documents turns the check on for every row that links a whole page (enemies, bosses, hazards, structures, racers, families).
  Rows that link an anchor (the three variants, the track pieces, the pulse ring) are never compared: a cheap new check could compare
  them with the page's status too.
