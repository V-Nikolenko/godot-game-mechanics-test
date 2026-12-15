# Enemy rework, phase 15: Assault migration to spawn layouts and corridor-constrained AI

Plan stage, task `cmug256uy005hm52w6djlk4ut`, epic `cmug256uq0059m52wv34kmb52`. Revision 2 (2026-12-15) after the plan review of 2026-12-15
(`4-review.md`, CHANGES_REQUESTED: 7 blocking, 12 minor findings; every one is answered in §9). Code read at `ffb6f62`.
Builds on `1-context.md` (inventory, requirements R1–R16) and `2-research.md` (scope check, findings F1–F7, options) in this directory, and on
`docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` Phases 1–14. Tasks are `t1`–`t26` in `tasks.json`; **design section 2.(N+1) belongs to task tN** (except: t6 and t7 share 2.7, and 2.8 is the list of rows the deletion tasks remove)
(2.2 → t1 … 2.27 → t26).

## Summary for the owner

**What changes for the player.** Every Assault enemy already flies on its own AI, so most of this phase retires the old "path" movement that is left. What you will notice: a sniper no longer shoots from outside the screen; it waits a moment after it appears, and between shots it slips out past an upper corner and comes back from there. When a sniper marks you, the fighter flying with it swings low and attacks from the lower-left or lower-right, always on screen. The carrier no longer just drifts down the screen: it comes in from the top, parks in the upper third of whatever you can see, lets you circle it, then leaves. The fortress and the dreadnought also stay on screen when the camera pans down. Snipers, ram ships, razor drones, bombers, missile corvettes, heavy gunships and support ships spawned as a group work as a team: they split sides, and a survivor takes over when the leader dies. Asteroids, allies and the bonus drone move exactly as before.

**What gets built.** The existing "drift" component that moves turrets with the scroll is extended to carry asteroids, allies and the bonus drone; the old path mover and its leftovers are deleted; enemy spawn positions, bullet ownership and the "leave the battle" rule each go through one shared helper; checks that every enemy projectile expires and that no rail or camera-based despawn ever comes back; team roles for seven more families; a squad message channel in Assault for waves that opt in; the three Assault patterns asked for (sniper with fighters, carrier, ram corvette).

**Left out.** New hazards, minefields or structures in level 1; placing the Dreadnought; difficulty tiers and attack turn-taking (phase 16); the broken intro-cutscene level path (a follow-up). Nothing will be play-tested.

**Main risks.** Test time: the suite sits 3 s under its 237 s warning line and this phase adds about 15 s of checks, so the first task must free about 10 s just for the core work (13 s for everything). The last such task found under 6 s. If it falls short, four optional tasks are dropped in a fixed order (laser-column lever, level-1 squads, dreadnought follow, fortress follow); if that is still not enough, you decide (question 9). Longer enemy lives (carrier hold, sniper's wait) could break the level's frozen pacing checks; each change has a named fallback lever.

**Your choices (default taken in brackets):**
1. Delete the old path mover completely, rather than keeping it for asteroids and allies? [delete]
2. Delete the enemies' "on a rail" fallback weapons now, rather than in the phase 17 cleanup? [now]
3. Delete the unreachable level 2, rather than migrating it? [delete]
4. Sniper fires only from inside the screen, at a range the screen can hold, and hides off-screen between shots (changes a phase 4 rule)? [yes]
5. Carrier enters, holds in the upper third of the view, then leaves (changes the phase 10 "crossing")? Fortress and dreadnought follow the camera's vertical pan too? [yes, yes]
6. Squad messages in Assault only for waves that opt in, and only the deep-space 29 s wave this phase? [yes]
7. Give level 1's sniper pairs and ram groups team roles wherever the level checks stay green? [yes]
8. Move the shared enemy base class into the shared code folder? [yes]
9. If the first task cannot free even the core 10 s: drop the four-family team roles (bomber, corvette, gunship, support) to phase 17, or let the suite close up to 239 s (above the warning line, under the hard 240 s limit)? [drop the roles]

## For every task

- **The phase in one line:** nothing in Assault rides a path any more; Assault enemies are the Open Space machines under the corridor constraint; the
  camera decides only what the player can see (fire gates, holds), never where an enemy is born from nothing or when it is freed.
- **The Assault world is a fixed 1480 × 1480 square** (`inner_rect()`, x −100…1380, y −380…1100); `ArenaCamera.global_position` is pinned at
  (640, 360), the camera pans only through `offset` (±100 x, ±380 y), follow lerp 12/s on a 360 px/s player. The view is 1280 × 720 round
  `global_position + offset`. `EnemyWorld` (`global/enemy_ai/enemy_world.gd`) is the only lookup: `view_rect()` = what the camera shows now,
  `projectile_world_rect()` = the square + 64 px (x −164…1444, y −444…1164). Nothing under `global/` may name `ArenaCamera`.
- **`WORLD_SCALE` (2.0) lives only in the spawn-layout conversion** (`WaveManager`, design units → px). After t8 no movement code reads it.
- **Frozen gates stay green.** Every level-1 pin (trigger, offset, delay), `_LEGACY_PEAK_*` constant, `test_engagement_deadline.gd` row, attack-in-budget
  row and hub gate. Their files are edited **only** where a section of this plan sanctions it by name (rail columns, `.move()` boundaries and legacy
  recomputes: §2.7 for t6, §2.9 for t8); a `_LEGACY_PEAK_*` value is never changed. A measured number is re-measured through its memoised probe
  (`tests/helpers/ph*_exit_keys.gd`, `specialist_exit_probe.gd`, `level1_carrier_timeline.gd`), never hand-typed. A task that turns a frozen gate red
  may use only the pre-approved lever its section names; otherwise it stops with `Result: ESCALATE`.
- **Bit-identity rule.** With no squad board of its family, no `.group()` channel and in Open Space, every enemy is today's machine. Each behaviour
  task adds a differential row proving it (the Ph13 / Ph14 pattern) and leaves every existing Open Space and hub row unedited.
- **One writer of motion** (`test_enemy_mover_single_writer.gd`, empty allowlist): brains only request on `EnemyMover`. `AssaultDrift`
  (`global/components/assault_drift.gd`) writes position, and only on hosts with no `EnemyMover` (structures, asteroids, allies, the Bonus Drone).
- **"Rail" means `EnemyPathMover`'s path.** The sniper's rail *shot* (`SniperConfig.rail_speed` 2200, `rail_damage` 28, `RailTrail`) is a weapon
  and stays. `BaseEnemy.suspend_ai()` / `EnemyBrain.on_suspended()` stay (the fortress death uses them).
- **Enums are append-only.** New values: `AssaultDrift.FreeRule { BELOW_RECT, LEFT_RECT, LIFE_ONLY }` (new enum, t4); `SniperBrain.Phase.HIDE` (t17);
  `CarrierBrain.Phase.ENTER_VIEW`, `HOLD`, `LEAVE` (t19). `SquadController.Role` and `SquadComms.Type` are unchanged.
- **Names introduced (owner task):** `AssaultDrift.drift` / `face_motion` / `free_rule` / `max_life` exports (t4); `WaveBuilder.SpawnConfig.drift(speed,
  angle := 0.0, life := 0.0)` (design u/s, angle from straight down, t4); `WaveManager.spawn_position(tree, design_offset, world_anchored_x := false)
  -> Vector2` (static, t9); `WaveManager.spawn_now(spawn: Dictionary, wave_index := -1) -> Node` (t5); `BulletPool.container` export +
  `BulletPool.CONTAINER_GROUP := &"projectile_container"` (t10); `EnemyWorld.exit_point()` / `is_past_exit()` (t11); `BaseEnemy.squad` (t13);
  `SquadController.set_station()` / `clear_station()` / `stations()` (t13); `WaveBuilder.SpawnConfig.group(id)` and spawn key `"comms_group"` (t16).
  Deleted: `EnemyPathMover`, the 8 movement resource classes, `.move()`, `.free_after()`, `EXIT_SCREEN`, `SpawnEntryResource.movement` / `exit_mode` /
  `exit_time` / `look_*`, `ArenaCamera.enemy_cull_rect()`, `EnemyWorld.cull_rect()` / `has_cull_rect()`, every rail fallback weapon and `rail_*` path field.
- **Squads (t13+):** `BaseEnemy.squad: SquadController` is set by `WaveManager` / `EncounterDirector` before `add_child()`. A family's brain joins the
  board only once its role policy exists (t14 / t15); a policy reads `squad_role()` only when every member shares its `comms_kind()`, else it acts solo.
  **The Support Ship reads a board, never joins it.** Roles are preferences, never permission to attack (attack tokens are Phase 16).
- **Assault channel (t16+):** a spawn line with `.group(&"id")` gets the wave group's `SquadComms`, owned and flushed by `WaveManager` once per physics
  tick, set on the `Brain` child before `add_child()`; every other Assault enemy keeps `comms == null`. No Assault sensors: brain posts only.
- **Fairness rule (F2):** an Assault shooter changed in this phase fires only with its hull inside `EnemyWorld.view_rect()` (sniper: every round, t17;
  fighter: its mark-shaped lower pass, t18).
- **Tests:** GUT under `tests/`; read `tests/README.md` first (save sandbox, signal arity, LevelDirector coroutine leaks). Behaviour rows run in both
  harnesses (`tests/helpers/enemy_ai_harness.gd` `open_space()` / `assault()`) where the behaviour exists in both; prefer hand-ticked rows; a hand-ticked
  rig zeroes every ship's `collision_mask`; a row with a boost starts with `await _fresh_idle_delta()`. Level replays use `tests/helpers/
  level1_slice_replay.gd`. A row that asserts "every X" also asserts X happened at least N times (no vacuous pass). Run `scripts/check-test-leaks.sh`
  after touching anything that awaits.
- **Gate time:** GUT `Time` ≤ 240 s hard, 237 s escalation line (two-run interleaved means). t1 decides the phase's **drop level** (§2.2) and records it
  in `tests/README.md` → *Gate time*; a task whose task is dropped there is not worked. Each task has an allotment and a ship-tick design budget
  (§4.1, ≈ 60 µs per hand-ticked ship-tick, so 1 s ≈ 16 000 ship-ticks), records an interleaved before / after pair, and may overrun up to 1.5× by
  drawing on the 1.5 s pool; beyond that, or if the suite mean passes 237 s, it stops and reports. Gate output stays < 1 MiB. Rules 1–4 of
  *Gate time* are the only legal speed-ups.
- **Conventions:** signals declared with their arity; anything per-frame behind `OS.is_stdout_verbose()`; never hand-type or copy a `uid://`; flat
  `.tres` configs (`test_config_instance_isolation.gd`); a new tuning number is a config field, not a literal.
- **Logging:** a deviation a later phase depends on goes in `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` under `### Phase 15, built in tN`.
  A structural change runs the `updating-project-docs` skill (CLAUDE.md, module docs, per-entity `ENEMY.md` / `HAZARD.md`).
- **Nothing in this phase is play-tested.** Numbers marked *(judgement)* are untested starting values; say so in the docs you touch.

## 1. Problem

Assault was built as a scrolling shooter: enemies were told "move to this screen coordinate" by a path mover that switched their own AI off and freed
them when they left the camera. Phases 2–12 put every level-1 **enemy** on its own AI under a corridor constraint, so the player already fights the
Open Space machines. What is left is the scaffolding and three player-visible gaps:

- **Leftover rails.** Asteroids (40 spawns), allies (9) and the Bonus Drone (4 per run) still ride `EnemyPathMover`; level 2 (unreachable) has 8 rail
  lines; 16 enemy brains still carry a "what to do on a rail" fallback, 6 of them a whole second weapon. The path mover is one of the two runtime uses
  of `WORLD_SCALE`, and two camera-edge culls remain (`small_asteroid.gd`, `ally_fighter.gd`).
- **Camera knowledge in the wrong places.** Spawn placement reads the camera directly (`wave_manager.gd:194`); six entities subtract the camera pan
  themselves (`world_anchored_x`); `BulletPool` finds its container by scene depth (`get_parent().get_parent()`); 11 brains copy the same "leave the
  world" code (`EXIT_OVERSHOOT`).
- **Formations stop at three families.** Only Fighter, Swarm Drone and Gatling use the squad board; a sniper pair or a ram triple are independent ships.
- **§20's Assault patterns are missing or unpinned.** A sniper can fire from 380 px above the visible screen; fighters cannot know a sniper is there
  (`comms` is null in Assault); the Carrier "simply crosses the screen", the anti-pattern §20 names; the Ram Corvette's horizontal / diagonal
  prediction is built but no row pins it.

## 2. Design

### 2.1 Scope check: what earlier phases already did (context for every task)

Re-validated against the code at `ffb6f62` (`2-research.md` §1). **Not re-done here:** every level-1 enemy line is off rails (Ph2–Ph11, pinned "no
`.move()`" per family); the station's rail reinforcements (retired with the station, Ph11); the sniper `FLY_IN_TIME` (Ph4); the gunship's screen-top
parking (Ph10); `EnemyBullet`'s literal arena box (Ph1, `ProjectileLifetime` on every enemy projectile since); the corridor constraint on brain-driven
ships (Ph1/Ph2; `constraint_mode` NONE only on Carrier and Space Fortress); budget → DISENGAGE → free outside the fixed world rect for brain-driven
ships (Ph2); the ram's Assault lead and diagonal charge (Ph4; only the pin is missing); the death `print` (verbose-gated).

**Scope adjustments (said to the owner):** the migration is mostly a retirement, not a per-family rewrite; §12 becomes a gate (the controller exists);
§20, §35 and §17 are the phase's real behaviour work; gate room comes first. `max_distance_from_owner` / `_from_player` stay unbuilt (Ph13's reason:
they would pop rounds in view, and nothing needs them). Corvette / Support in `ENEMIES_CLEARED` sections stays out (deadline risk).

### 2.2 Gate room and the phase's drop level (t1)

**The arithmetic.** GUT closed Phase 14 at 233.82 s (two-run mean, `tests/README.md` line ≈ 1300; ceiling 240 s, escalation line 237 s). This phase's
allotments (§4.1, the one table every task reads) are **core 11.6 s** (t2–t19, t22, t24, t26), **droppable 3.2 s** (t20 0.7, t21 0.7, t23 0.8,
t25 1.0) and a **1.5 s overrun pool**. Deleted rows give a credit **C** back (t3, t6, t7, t8 delete `test_enemy_path_mover.gd`, the level-2 rows, the
rail-fallback rows and the rail recomputes listed in §2.8 and §2.9).

t1 measures, interleaved, two runs before (**B**, the two-run mean on a clean `git archive HEAD` copy) and two after (**A** = B − F, F = freed). It
reads **C** from the JUnit XML of its own before runs (`scripts/gate-time.sh` writes `-gjunit_xml_file`): the summed testcase time of every row the
deletion tasks name (whole of `test_enemy_path_mover.gd`; every test in `tests/` that loads `level_2`; the rail rows of §2.8's list; the rail-lifetime
and legacy-recompute rows of §2.9's list). `before_all()` time is not counted (conservative). Expected C < 1 s. The projected close is
**A − C + spend + pool** and must be ≤ 237 s:

| Drop level | Tasks worked | F needed (B = 233.82) | General form |
|---|---|---|---|
| 0 | all | ≥ 13.12 − C s | F ≥ B − 220.70 − C |
| 1 | drop t25 (laser-column lever) | ≥ 12.12 − C s | F ≥ B − 221.70 − C |
| 2 | also drop t23 (level-1 squads) | ≥ 11.32 − C s | F ≥ B − 222.50 − C |
| 3 | also drop t21 (dreadnought follow) | ≥ 10.62 − C s | F ≥ B − 223.20 − C |
| 4 (floor) | also drop t20 (fortress follow) | ≥ 9.92 − C s | F ≥ B − 223.90 − C |

t1 picks the lowest drop level its F satisfies, records it (B, A, F, C, level) in `tests/README.md` → *Gate time* and in `DECISIONS.md` under
`### Phase 15, built in t1`, and names the dropped tasks in its report (the owner closes them on the board). **Below the floor, t1 ends
`Result: ESCALATE`** with the measured figures and the owner's question 9: drop t15 too (floor −1.5 s → F ≥ B − 225.40 − C ≈ 8.42 − C s; default), or
accept a close up to 239 s. Every row of the table closes at ≤ 237 s even with the whole pool drawn; at no pool draw it closes ≤ 235.5 s.

**How t1 frees time**, by `tests/README.md` → *Gate time* rules 1–4 only: no tick count, duration, sample grid, start set or bound lowered, no assertion
touched; a rule-4 production speed-up is bit-identical and proven by the (a) printed-figures and (b) three-control differential proofs. Method (the
Ph10 t1 / Ph12 t1 / Ph14 t1 precedent): `scripts/gate-time.sh` ranks files; per file, `time godot ... -gselect=<file>` wall vs `user + sys` separates
waiting files (rule 1, a faster clock up to 16×) from computing ones (rule 2 memoise a replayed scenario, rule 3 strip unread bookkeeping, rule 4 a
cheaper hot path). Candidates not mined by Ph14 t1 (which used rule 4 only): the Ph14 files added after it (`test_fighter_reactions.gd` 4.8 s alone,
`test_emergent_strike_group.gd` 2.5 s, `test_idle_escort.gd`, `test_idle_tier.gd`, `test_encounter_reinforcement.gd`) for rules 1–2, and the slowest-15
list (`test_fighter_squad.gd` ≈ 35.4 s, `test_level1_fighter_fire_density.gd` ≈ 18.3 s, `test_level1_heavy_spawns.gd` ≈ 6.4 s,
`test_engagement_deadline.gd` ≈ 5.9 s, …). Every changed file and its before / after is recorded in *Gate time*.

### 2.3 Frozen baselines for the last rail consumers (t2)

Before any rail is replaced (Ph3 rule: "any later migration freezes its baselines the same way **before** deleting rails"), a new
`tests/integration/test_level1_rail_consumers.gd` pins:
- `EXPECTED_ALLIES`: the 9 `b.ally()` lines (section, trigger, design offset, delay, speed, angle, exit mode) read from
  `Level1Director._build_sections()`: deep_space lines ≈ 399, 416, 512, 513 and cloud_descent ≈ 903–907 of
  `assault/scenes/levels/edelia/1/level_1_director.gd` today (speeds 155–170 design u/s, angles PI ± ≤ 0.2, screen-exit mode).
- `EXPECTED_ASTEROIDS`: the 40 `asteroid_belt` lines (25 big, 15 small; speeds 205–350 design u/s, every angle 0 = straight down, screen-exit mode).
- `EXPECTED_BONUS_DRONES`: the bonus drone has no spawn dictionary today (`_spawn_bonus_drone()` holds literals). The pin **freezes the literals as
  constants** (offset (±680, 60) px from the view centre, `StraightMovement.speed` 560 design u/s, angle +PI/2 from the left / −PI/2 from the right,
  `FREE_ON_DURATION`, `exit_time` 4.0 s) and the **schedule** read from a `Level1Director` instance's `_build_schedules()` (not added to the tree): every
  `{time, callable}` row whose `Callable.get_method()` is `_spawn_bonus_drone_left_to_right` / `_right_to_left` (time and side). A second row reads the
  real spawn: it builds a world with an `ArenaCamera` (offset (0, 0)) and a `WaveManager`, calls the director's spawn method once per side, and asserts
  the entity's position and its motion (today through the attached `EnemyPathMover`'s `movement` / `exit_time`) equal the constants.
The line rows read motion through one local helper `_line_motion(entry) -> Dictionary` (`speed`, `angle`, `exit`), which today reads the
`StraightMovement` and exit mode; t4 / t5 switch that helper (and the bonus-drone read-back) to the `.drift()` fields, never the expected data. A
boundary row shows a changed speed fails.

### 2.4 Level 2 (t3)

`assault/scenes/levels/level_2.tscn` and `level_2_waves.gd` are referenced by no scene, menu, mission or `project.godot`, use a plain `Camera2D` (no
Assault arena: every brain there behaves as in Open Space) and hold 8 live `.move()` lines, one on a Heavy Gunship against `wave_builder.gd`'s own rule.
**Owner choice 3, default delete**: delete both files and their `.uid` sidecars, every test row that loads them (grep `level_2`), and their mentions in
`docs/`. `test_project_load_integrity.gd` and `test_resource_uid_integrity.gd` stay green. List every deleted row in the report (t1 counted them into C).
If the owner picks "migrate", this task becomes: `ArenaCamera`, every `.move()` dropped, its own frozen pins — a separate medium task.

### 2.5 `AssaultDrift` generalised, the `.drift()` spawn field, the asteroid belt (t4)

**Reuse, not a second component.** `global/components/assault_drift.gd` (`class_name AssaultDrift extends Node`, Phase 8 t6) is already the shared
"position write on a mover-less host" rule: a child of its host, hand-tickable `step(delta)`, a world-rect free with no camera read, a `velocity()`
accessor, used by the defense turret, heavy emplacement, shield generator, power source, laser emitter, jamming structures and laser fence. It is
extended in place; no `LinearDrift` is written (the first plan's proposal, rejected in review).

**New exports (appended; every default is today's behaviour):**
- `@export var drift: Vector2 = Vector2.ZERO` (px/s, world). **ZERO = today's rule**: `step()` runs today's two lines verbatim
  (`host.global_position.y += speed * delta`; free below `projectile_world_rect().end.y`). Non-zero: `host.global_position += drift * delta`.
- `@export var face_motion: bool = false`: with a non-zero `drift`, `host.rotation = atan2(-drift.x, drift.y)` each step (the rail's
  `look_in_moving_direction` rule: 0 = nose down).
- `enum FreeRule { BELOW_RECT, LEFT_RECT, LIFE_ONLY }` (append-only) and `@export var free_rule: FreeRule = FreeRule.BELOW_RECT`. BELOW_RECT is today's
  rule. LEFT_RECT: freed once the host has been inside `EnemyWorld.projectile_world_rect()` (a `_seen` latch) and is outside it again (the world-rect
  version of the rail's `FREE_ON_SCREEN_EXIT`). LIFE_ONLY: never freed by position (the rail's `FREE_ON_DURATION`).
- `@export var max_life: float = 0.0` (s; 0 = none): with any rule, freed once `age >= max_life - 1e-6` (age += delta each step).
- `velocity()` returns `drift` when non-zero, else `(0, speed)`, in Assault; ZERO otherwise (today's contract).
- In Open Space (no `EnemyWorld.arena()`) it still does nothing; asteroids, allies and the Bonus Drone are Assault-only hosts. Exactly one owner: the
  host is freed by this rule or by its own death, never both (the existing `is_queued_for_deletion()` guard).
**Bit-identity for structures** (the drift ZERO branch is today's code byte for byte): `test_defense_turret.gd`, `test_laser_fence.gd`,
`test_turret_group.gd`, `test_jamming_structure.gd` and every structure row green unedited, plus a unit row in `tests/unit/test_assault_drift.gd`
(create it if absent): a default-export drift's 120-tick trace equals the trace of the unmodified algorithm written into the test.

**Why not a brain** (`2-research.md` §3.1 option A, rejected for these hosts): asteroids, allies and the Bonus Drone fly a constant world velocity. A brain
and an `EnemyMover` would flip `answers_emp()`, join the single-writer sweep and add an AI for a straight line.

**Spawn field.** `WaveBuilder.SpawnConfig.drift(speed: float, angle: float = 0.0, life: float = 0.0)` writes `spawn["drift"] =
Vector2(sin(angle), cos(angle)) * speed` (design u/s; angle 0 = straight down, `PI` = up, the `StraightMovement` convention) and `spawn["drift_life"]
= life`. `WaveManager._spawn_ship()` adds an `AssaultDrift` child **before** `add_child(entity)` with `drift = spawn.drift * ArenaCamera.WORLD_SCALE`
(scaled once, here), `face_motion = true` (the rail default), and `free_rule = LIFE_ONLY` + `max_life = life` when `life > 0`, else `LEFT_RECT`.
`SpawnEntryResource` gains `drift: Vector2` / `drift_life: float`, mapped by `_entry_to_dict()` (the rail fields go in t8).

**Asteroids.** The 40 `asteroid_belt` lines become `.drift(<same speed>)` (every angle is 0). `big_asteroid.tscn` loses its scene-authored, movement-less
`EnemyPathMover` (`.tscn` line ≈ 54; it only froze the rock's physics). `BigAsteroid._last_velocity` reads the `AssaultDrift` child's `velocity()` when
one is present, else keeps today's position-delta sampling (a scene-placed rock). Split shards (`BigAsteroid._on_destroyed()`) get an `AssaultDrift`
(`drift = base_dir.rotated(spread) * shard_speed`, `face_motion = false`, `LEFT_RECT`) instead of `SmallAsteroid.drift_velocity`; `SmallAsteroid` loses
`drift_velocity`, its `move_and_slide()` fallback and `_check_off_screen()` (the camera cull); its `_physics_process` keeps only
`AsteroidBase._physics_process` (the contact-damage refresh).
**Pre-approved lever** (both `BigAsteroid` and `SmallAsteroid`): if the differential row shows that now-unfrozen `AsteroidBase` physics changes a rock
(position, rotation or `contact_hit_box.damage`), turn the host's own physics off in `_ready()` when it has an `AssaultDrift` child
(`set_physics_process(false)`, what the scene mover did), documented in the asteroid `HAZARD.md`.

**Differential row (written first, while the rail exists).** `test_level1_rail_consumers.gd::test_asteroid_drift_matches_rail`: every `asteroid_belt`
line spawned twice in one hand-ticked world (once with today's `.move(b.straight(...))` rail, once with `.drift(...)`), stepped together for 6 s at
1/60 s: positions within one tick of motion (`|v| / 60` px), rotations within 1e-4 rad after the first tick, `contact_hit_box.damage` equal, every tick.
After t8 the rail half is deleted and the row keeps the drift numbers as a pin. **Recorded characterization change:** a rock is now freed below the
world rect (y > 1164) instead of the resting screen + 80 (y > 800); `asteroid_belt` is a DURATION section, so no section end depends on it.

Tests: `tests/unit/test_assault_drift.gd` (default = today's trace; vector drift per tick; facing; LEFT_RECT seen-then-out; a never-seen host is not freed
by LEFT_RECT; LIFE_ONLY ignores position and frees at `max_life`; no-op in Open Space; no double free; a host queued for deletion is left alone), the
differential row, a big-asteroid split row (shards inherit `split_speed_factor` × the drift velocity within the cone and are freed leaving the rect).
Design budget: ≤ 0.6 s (40 lines × 2 × 360 ticks ≈ 29 000 cheap position steps, no brains).

### 2.6 Allies and the Bonus Drone off rails (t5)

Uses `AssaultDrift`'s new exports and `WaveBuilder.SpawnConfig.drift()` from §2.5 (`drift` px/s, `face_motion`, `free_rule` BELOW_RECT / LEFT_RECT /
LIFE_ONLY, `max_life`), and switches `test_level1_rail_consumers.gd`'s `_line_motion()` helper and bonus-drone read-back (§2.3) to the drift fields.

**Allies.** The 9 `b.ally()` lines become `.drift(<speed>, <angle>)` (→ `LEFT_RECT`). `AllyFighter._physics_process`'s own motion
(`velocity = (0, −speed)`, `move_and_slide`) and its camera cull (`ally_fighter.gd` ≈ :65–71) are deleted; an ally with no `AssaultDrift` child adds one
in `_ready()` with `drift = (0, −speed)`, `face_motion = true`, `LEFT_RECT` (the standalone default). Recorded change: an ally is freed leaving the world
rect (y < −444) instead of y < −80 above the resting view, so it lives ≈ 1.1 s longer off screen; its forward fire is unchanged.
Differential row: the 9 lines, rail vs drift, as §2.5's (positions within one tick of motion, rotation within 1e-4 rad after the first tick).

**Bonus Drone.** It stays a no-brain `BaseEnemy` (Ph11 owner choice 7: it keeps the legacy process-disable EMP freeze, which also freezes its
`AssaultDrift` child, as it froze the rail). `BonusDroneConfig.movement_speed` (dead today, 280.0) becomes live and is set to **560.0** design u/s; new
fields `life_seconds` 4.0 and `spawn_offset` (340, 30) design units (= today's ±680, 60 px). `WaveBuilder.bonus_drone()` exists or is added;
`Level1Director._spawn_bonus_drone()` builds `b.bonus_drone().at(±340, 30).drift(560, ±PI/2, 4.0)` from the config, so the drift is **LIFE_ONLY with
`max_life` 4.0** — the rail's `FREE_ON_DURATION` 4.0 s exactly, never freed by position (it spawns at x −40 / 1320, inside the world rect, and leaves it
after ≈ 1.3 s, which `LEFT_RECT` would have turned into an early free). It spawns through `WaveManager.spawn_now(spawn, -1)` — the `_spawn_ship()` path
without the wave clock, emitting `enemy_spawned(entity, -1)` as today. No `EnemyPathMover` or camera read is left in the director's bonus code.
Differential row: the 4 spawns of a run, rail vs drift: position per tick within one tick of motion, rotation within 1e-4 rad, and the free at
4.0 s ± one tick (both halves). The bonus-drone pin of §2.3 then reads the drift child (`drift`, `max_life`, `free_rule`) against the same constants.
Design budget: ≤ 0.3 s.

### 2.7 Rail fallbacks retired (t6, t7)

**Owner choice 2, default now.** Once no spawn line can attach a rail to an enemy (level 1 has none, level 2 is gone in t3), the Ph3 X1 fallbacks are
dead code with live tests. Delete per family, keeping `BaseEnemy.suspend_ai()` / `EnemyBrain.on_suspended()` as the hook (the fortress death path,
`space_fortress.gd` ≈ :23, :271):
- **t6 — Fighter, Gatling Interceptor, Sniper:** the rail weapons in `FighterBrain.on_suspended()` / `GatlingInterceptorBrain.on_suspended()` (the
  self-timed `AttackController` hand-back), `aim_mode` (fighter / Gatling root and config), `WaveBuilder` `shoot_forward()` / `shoot_at_player()`,
  `RAIL_SPAWN_OFFSET` (`fighter_brain.gd` ≈ :96), `SniperTelegraph.start_rail_cycle()` and the sniper's path-rail fields (`rail_shot_count`,
  `rail_aim_seconds`, `rail_lock_seconds`, `rail_track_rate`, `rail_fallback_speed`, `rail_fallback_damage`) and the fighter / Gatling `rail_*` fields.
  **Keep** `SniperConfig.rail_speed` / `rail_damage` (the rail *shot*).
- **t7 — Bomber, Missile Corvette, Mine Layer and the other ten:** the root rail clocks (`bomber.gd` ≈ :58, `missile_corvette.gd` ≈ :86, `mine_layer.gd`
  ≈ :64), their `rail_*` fields, and the rail paragraphs / branches of the remaining `on_suspended()` overrides (swarm, razor, ram, support, hacker,
  tender, twin, heavy gunship, carrier, salvage), which keep whatever they do on a non-rail suspension (fold, release claims, stop weapons).
Each removed field disappears from its `.gd` and `.tres` (flat configs). **Pool sizes stay as shipped** (a pool size is behaviour: the rail Gatling's
36-round pool stays 36); the pool-size pins drop only their rail-cadence term and still assert `pool_size ≥ pool_size_for(AI cadence)`. The round-lifetime
sweep (`test_enemy_bullet_lifetime.gd`) stops reading `rail_*` speeds; it still reads every live shooter speed from config.
**Deleted rows:** every row that railed an enemy (e.g. `test_missile_corvette.gd` ≈ :305, `test_mine_layer.gd` ≈ :260, `test_swarm_drone.gd` ≈ :612 /
:1142, `test_enemy_dual_mode.gd` ≈ :793, `tests/unit/test_attack_patterns_forward.gd` ≈ :294, `test_enemy_brain_contract.gd` ≈ :129) and the
rail-fallback rows in each family file; a row that pins a **non-rail** suspension (e.g. `suspend_ai()` folds the support projector) stays. List every
deleted row in the report. A new row per family: `suspend_ai()` still stops the brain and fires nothing.
**Sanctioned frozen-file edits (t6 only, `aim_mode`):** `test_level1_fighter_spawns.gd` drops its pin column `aim_mode` (the extraction ≈ :209, the
expected rows, the failure text ≈ :223) and its `_spawn_in(..., aim_mode)` / `_rate_for(..., aim_mode)` parameter (≈ :298–303, :394–400), keeping the
existing `assert_false(entry.initial_props.has("aim_mode"))` (≈ :490) as the absence check on every line; `test_level1_specialist_spawns.gd` drops its
`aim_mode` read the same way; `tests/helpers/level1_drone_concurrency.gd` stops reading `initial_props["aim_mode"]` (it passes `""`; t8 changes the
callback signature). Trigger / offset / delay / formation columns and every `_LEGACY_PEAK_*` literal are untouched. List each edit in the report.

### 2.8 Rows the deletion tasks remove (the credit list t1 measures)

For t1's credit C (§2.2) and the reports of t3 / t6 / t7 / t8: `tests/integration/test_enemy_path_mover.gd` (whole file, 11 tests); every test that loads
`level_2` (t3 greps); the rail rows named in §2.7 (`test_missile_corvette.gd` ≈ :305, `test_mine_layer.gd` ≈ :260, `test_swarm_drone.gd` ≈ :612 /
:1142, `test_enemy_dual_mode.gd` ≈ :793, `test_attack_patterns_forward.gd` ≈ :294, `test_enemy_brain_contract.gd` ≈ :129, and each family file's
rows whose name contains `rail` and that call `suspend_ai()` / attach a mover); the rail recompute rows of §2.9 (`test_level1_heavy_spawns.gd`'s
`_LEGACY_ROWS` recompute row ≈ :350–363 and boundary ≈ :341; `test_level1_fighter_spawns.gd` / `test_level1_specialist_spawns.gd` rows that call
`_rail_lifetime()`; the three `.move()` boundaries). A row not on this list that a task deletes is named in its report and is not in C.

### 2.9 EnemyPathMover and the movement resources deleted (t8)

After t3–t7 nothing spawns a rail. Delete: `assault/scenes/enemies/enemy_path_mover.gd`, the classes in `global/resources/movement/` (`MovementResource`,
`StraightMovement`, `ArcMovement`, `SineMovement`, `HoldMovement`, `SequenceMovement`, `USweepMovement`, `CurveMovement`, `PlayerFocusMovement` — keep one
only if a non-test consumer remains, none expected), `WaveBuilder` `.move()`, `.free_after()`, the movement helpers (`straight` … `player_focus`,
`sequence`, `hold`), `EXIT_SCREEN`, the `LEFT` / `RIGHT` `ArcDirection` aliases, `SpawnEntryResource.movement` / `exit_mode` / `exit_time` /
`look_in_moving_direction` / `look_angle`, `WaveManager`'s mover attach branch, `tests/integration/test_enemy_path_mover.gd`,
`tests/helpers/path_mover_actor.gd`, `ai_state_machine_actor.gd`, `ai_state_machine_fixture.gd`, and the rail halves of t4 / t5's differential rows
(they become pins). Formation resources (`global/resources/formation/`) and the formation helpers (v, wedge, line, diagonal, cluster, w) **stay**: they
are spawn layouts. `Level1Director`'s `var L / R: ArcMovement.ArcDirection` lines go.

**Sanctioned frozen-file edits (t8, the rail surface).** These files call the deleted API; each edit removes rail data only, never a trigger / offset /
delay / formation column, never a `_LEGACY_PEAK_*` literal, never a density ceiling:
- `test_level1_fighter_spawns.gd`: drop the `free_after` and `movement` pin columns (extraction ≈ :200–211, expected rows, failure text ≈ :223–224), the
  `_rail_lifetime()` model (≈ :270–284) and every row that recomputes a legacy figure through it (≈ :408–460; the frozen `_LEGACY_PEAK_FIGHTERS` /
  `_LEGACY_PEAK_SHOTS_PER_S` literals remain the divisors), and `test_a_fighter_line_given_move_again_fails_the_pin` (≈ :521). The "no rail left" row
  (≈ :487–490) becomes an absence check: `SpawnEntryResource` has no `movement` / `exit_mode` property (`not "movement" in entry`) and no line sets
  `drift`.
- `test_level1_drone_spawns.gd`: drop the `movement` pin column (≈ :219 and the `"movement": false` field of every expected row), rewrite the "no rail"
  row (≈ :252–265) as the same absence check, delete `test_a_drone_line_regiven_a_move_fails_the_pin` (≈ :272).
- `test_level1_heavy_spawns.gd`: delete `_LEGACY_ROWS` (≈ :158–161, built with `b.straight(42 / 36)`), `_rail_lifetime()` (≈ :165–175), the per-run
  recompute of the legacy peak (≈ :206, :350–363; `_LEGACY_PEAK_HEAVIES` (≈ :65) stays the frozen literal the ceiling divides by), the `.move()` boundary
  (≈ :341–348) and the `EnemyPathMover.ExitMode` asserts (≈ :330, :1040); `test_a_moved_carrier_line_fails_the_pin` (≈ :1045) keeps its intent as the
  absence check.
- `test_level1_specialist_spawns.gd`: `_rail_lifetime()` (≈ :217–229), its recompute rows, the "a `.move()` put back" boundary (≈ :340).
- `tests/helpers/level1_drone_concurrency.gd`: the callbacks become `lifetime_fn(path, offset) -> float` and `rate_fn(path, offset) -> float` (AI
  lifetimes only); every caller passes its existing AI lifetime / rate.
- `test_station_assault_section.gd` ≈ :217: the "no MovementResource" assert becomes the absence check.
The three deleted `.move()` boundaries move into `test_no_rails.gd` (below) as its synthetic boundary cases. List every edit in the report.

**Two permanent sweeps** (new `tests/integration/test_no_rails.gd`, empty allowlists):
1. **No rail API**: in every `.gd` / `.tscn` / `.tres` outside `docs/`, `addons/` and `.godot/`, with `#` comments and `##` doc lines stripped first (the
   sweep-2 method of `test_enemy_mover_single_writer.gd`), no `EnemyPathMover`, `MovementResource`, any of the 8 movement class names, `.move(` on a
   `WaveBuilder` / `SpawnConfig` chain, `.free_after(` or `EXIT_SCREEN`. The sweep's own patterns are built by concatenation (`"Enemy" + "PathMover"`), so
   its file never matches itself; no file is allowlisted. Boundary cases (the three moved from the pins): the matcher fed a synthetic source line
   `b.fighter().at(0, -400).move(b.straight(100))`, a `.tscn` text with `[node name="EnemyPathMover"`, and a `.free_after(4.0)` line each fail.
2. **`WORLD_SCALE`** is referenced in production code (comments stripped) only in `arena_camera.gd` (the constant) and `wave_manager.gd` (the
   conversion); boundary: a synthetic `global/…` source using it fails.
Design budget: ≤ 0.2 s (file reads only).

### 2.10 Spawn placement through the provider (t9)

`WaveManager.spawn_position(tree: SceneTree, design_offset: Vector2, world_anchored_x: bool = false) -> Vector2` (static):
- With an Assault provider: `EnemyWorld.view_rect(tree).get_center() + design_offset * ArenaCamera.WORLD_SCALE`, the same point as today's
  `cam.global_position + cam.offset + offset * WORLD_SCALE` (`enemy_view_rect()`'s centre is `global_position + offset`); float32 rounding may differ by an
  ulp, so rows compare within 1e-3 px. If a row shows a larger difference, the helper reads `global_position + offset` through a provider method instead.
- With `world_anchored_x`: x = `EnemyWorld.projectile_world_rect(tree).get_center().x + design_offset.x * WORLD_SCALE` (= today's `640 + 2·x`), y as above.
- With no provider (a test scene with a plain `Camera2D`): the viewport camera's `global_position + offset` — the legacy formula, the only camera read left in
  `WaveManager`, documented; no camera at all → no spawn (today's early return).
`_spawn_ship()` and `spawn_now()` read `entity.get("world_anchored_x") == true` (duck-typed, before `add_child`) and pass it. **The six entities stop
subtracting the pan themselves** (`carrier.gd` ≈ :47/79, `space_fortress.gd` ≈ :38/112, `dreadnought.gd` ≈ :39/123, `jamming_structure.gd` ≈ :22/45,
`turret_group.gd` ≈ :44/67, `laser_fence.gd` ≈ :40/75): the export stays as the data flag. The test copies of the formula (`test_carrier.gd` ≈ :766,
`test_jamming_structure.gd` ≈ :302, `test_laser_fence.gd` ≈ :495, `test_turret_group.gd` ≈ :220, `test_heavy_gunship.gd` ≈ :1092,
`test_engagement_deadline.gd` ≈ :691 / :1092, `test_spawn_camera_pan.gd` ≈ :53, `level1_carrier_timeline.gd` ≈ :74 / :81, `test_laser_tender.gd` ≈ :884,
`test_twin_laser_drones.gd` ≈ :1049, `test_level1_specialist_spawns.gd` ≈ :1344) call the helper (a sanctioned edit: the formula, not a number), and a
test that spawned a world-anchored entity directly and relied on its `_ready()` now places it through the helper.

**Two §31 literals go with it:** the bonus drone's placement (t5 routes it through `spawn_now`), and the laser columns' origin y −380 in
`Level1Director._spawn_laser_columns()`, which becomes the corridor top read from the provider (`EnemyWorld.movement_constraint(tree).inner_rect().position.y`,
= −380).

Tests: a differential row over **every level-1 spawn line** × camera offsets {(0, 0), (100, 380), (−100, −380), (37.3, −211.7)}: helper == legacy formula
within 1e-3 px, anchored lines == `640 + 2x` within 1e-3 px; a row that each of the six entities spawned by `WaveManager` lands where it lands today with
the camera panned; `test_spawn_camera_pan.gd` green; all level-1 pins and replays green. Design budget: ≤ 0.3 s (no physics).

### 2.11 BulletPool's container (t10)

`BulletPool` (`global/components/bullet_pool.gd`) resolves `_container` in `_ready()` in this order:
1. `@export var container: Node` (or `set_container(node)` before `_ready()`), when set;
2. else the nearest ancestor in group `BulletPool.CONTAINER_GROUP` (`&"projectile_container"`);
3. else today's `get_parent().get_parent()` (silent; a note under `--verbose`).
A container joins the group **only where a differential row proves it equals today's grandparent** for every pool under it:
- `WaveManager.enemy_container` (joined in `WaveManager._ready()`) and Open Space's `EnemyContainer` (`sector_hub.gd`);
- **every boss escort container**: `EscortContainer.ensure()` (`global/boss/escort_container.gd`) adds the new `<boss>Escorts` node to
  `BulletPool.CONTAINER_GROUP` as well as its own `GROUP`. An escort's pool sits under the escort under that node, so the nearest ancestor in the group is
  the escort container — today's grandparent — and never the enemy container above it. (Without this, joining the enemy container would have moved escort
  rounds out of the escort container that the class doc promises they live and die in.)
Race and ally hosts are checked by the row; a racer's pool, whose grandparent is not a container, keeps rule 3. Explicit injection is used by code-built
host pools only if their grandparent differs (`TurretMountBuilder` and the fortress `CoreRingPool` are host children, so rule 2 resolves the same node).
**Rejected:** a global projectile container (`2-research.md` §3.10 option B) — it would stop in-flight rounds holding an `ENEMIES_CLEARED` section open,
which the LevelDirector's clear poll (`level_director.gd` ≈ :169–185) and `RailTrail` rely on.
Tests (`tests/unit/test_bullet_pool.gd` or its integration twin): explicit wins; group ancestor found one level deeper than the grandparent; fallback
unchanged; a differential row per spawner kind asserting the resolved container is today's grandparent — wave enemy with a scene pool, turret-mount host,
fortress core ring, ally, racer, Open Space encounter member, **Space Fortress `BossReinforcements` escort** and **Dreadnought `ON_OWN_DESTROYED` bay
interceptor**; **killing the boss still frees its escorts' in-flight rounds with the escort container** (fortress row: an escort fires, the boss dies,
the rounds are gone after the container frees); the clear poll still counts an in-flight round. Design budget: ≤ 0.4 s.

### 2.12 One DISENGAGE exit, no camera despawn (t11)

**Shared exit.** `EnemyWorld.exit_point(tree, from: Vector2, overshoot: float = 64.0) -> Vector2` (the nearest point outside `projectile_world_rect()`
pushed `overshoot` past the edge) and `EnemyWorld.is_past_exit(tree, position: Vector2, margin: float = 0.0) -> bool`. Read each brain's copy
(`EXIT_OVERSHOOT` + "free outside the rect": fighter ≈ :90/:2085, gatling ≈ :802, sniper ≈ :951, ram ≈ :627, swarm ≈ :567, razor ≈ :604, bomber ≈ :905,
corvette ≈ :483, support ≈ :618, hacker ≈ :598) and fold **only the bit-identical ones**; the variants (heavy gunship `_exit_rect` ≈ :713, tender ≈ :451,
twin ≈ :316, mine layer ≈ :979) are documented in the helper's comment and fold only if identical. Proof: every existing exit / deadline / measured-probe
row green unedited (the memoised probes re-run with the helper).

**Camera culls gone.** Delete `ArenaCamera.enemy_cull_rect()` and `EnemyWorld.cull_rect()` / `has_cull_rect()` (no production caller after t8) and their
`test_enemy_world.gd` rows. New permanent sweep `tests/integration/test_assault_no_camera_despawn.gd` (sibling of `test_open_space_no_camera_despawn.gd`):
no `get_camera_2d(` or `get_visible_rect(` (comments stripped) in any `.gd` under `assault/scenes/enemies`, `hazards`, `allies`, `projectiles`,
`structures` or `global/components`, `global/enemy_ai`, `global/boss`, `global/hazards`; empty allowlist; a synthetic source string proves it fires.
(`view_rect()` through `EnemyWorld` stays legal: it is "what the player can see", used by fire gates and holds.) Design budget: ≤ 0.2 s.

### 2.13 World-aware lifetime for every enemy projectile (t12)

The controller exists (`global/components/projectile_lifetime.gd`) and is on every enemy round, rocket, bomb, mine, torpedo, hijack dart and debris
fragment. New gate `tests/integration/test_enemy_projectile_lifetime_sweep.gd`, read through `PackedScene.get_state()` (no instancing):
- **Universe:** every `.tscn` under `assault/scenes/projectiles/`, `assault/scenes/enemies/` and `assault/scenes/hazards/`. A scene's **effective root
  script and children** are resolved by walking instanced bases: when the root is an instance (`instance=ExtResource(...)`, e.g. every round under
  `enemy_bullet/rounds/` instances `enemy_bullet.tscn`), read the base scene's state recursively; a node or property the derived scene overrides wins.
- **Classification of every `class_name` declared in a `.gd` under `assault/scenes/projectiles/`** (from the project's global class list, never a hand
  list of files), each in exactly one constant set:
  `ENEMY_LIFETIME_BASES` = `EnemyBullet`, `EnemyRocket`, `EnemyOrdnance` (so `EnemyMine`), `HijackPulse`, plus `DebrisFragment`
  (`assault/scenes/hazards/wreck/debris_fragment.gd`); `PLAYER_OWNED` = `Bullet` (also the root of `bullets/sniper_bullet.tscn`), `homing_missile`,
  `WarheadMissile`, `PiercingBeam` (covered by `test_player_bullet_lifetime.gd` / `test_homing_missile_lifetime.gd`); `CLOCK_BOUNDED` = `EnemyBeam`,
  `EnergyRing`, `PulseRing`, `EmpRing`, `RailTrail` (owner-ticked or visual; their gates `test_enemy_beams.gd`, `test_energy_ring.gd`,
  `test_enemy_mines.gd`); `NOT_A_PROJECTILE` = `EnemyBeamScenes`, `EnemyMineScenes`, `EnemyRocketScenes`, `EnemyRounds`, `EnemyOrdnanceScenes`,
  `EnergyHitScan` (static helpers). **A class under that directory in no set fails the sweep until classified.**
- **Rule:** every scene in the universe whose effective root script extends an `ENEMY_LIFETIME_BASES` class has a `ProjectileLifetime` child (own or
  inherited) with `max_time > 0` in the scene. A *placed* mine turning its lifetime off at runtime is the documented exception and is not a scene
  default. Non-vacuity: the sweep asserts it matched ≥ 20 scenes (≈ 25 today) and resolved ≥ 5 inherited ones.
- Boundary: a synthetic `PackedScene` of an `EnemyBullet` without a lifetime fails; a synthetic unclassified class name fails the classification.
`max_distance_from_owner` and `max_distance_from_player` stay unbuilt (Ph13's recorded reason; DECISIONS). Design budget: ≤ 0.3 s.

### 2.14 Squads for every family (t13)

`BaseEnemy` gains `var squad: SquadController` with a setter that calls a virtual `_on_squad_set(value)`; `Fighter`, `SwarmDrone` and
`GatlingInterceptor` drop their own `squad` declarations and move their setter side effects into the hook (`Fighter`: `FighterBrain.roster_epoch` and
`squad_written()`, the Ph14 t1 contract), bit-identical. `WaveManager`'s duck-typed set (`"squad" in entity`) and `EncounterDirector._spawn_instance()`
are unchanged; in Open Space no non-swarm / fighter / Gatling catalog entry has a squad id, so nothing new gets a board there.
**Joining is a family decision:** a brain joins the board (`squad.join(actor)`) only when its role policy exists (t14 / t15); until then the board is set
and unused. Shared helpers on `EnemyBrain`: `squad_role() -> int` (`SquadController.Role.NONE` with no board, a board of one, or a board whose members do
not all share this brain's `comms_kind()`), `squad_mates() -> Array[Node2D]`. **The Support Ship reads a board, never joins it** (so a ram board that also
holds a support stays one family).
**`SquadController` additions** (append-only API, no change to `_reassign()`): `set_station(member, point: Vector2)` / `clear_station(member)` /
`stations(except: Node) -> Array[Vector2]` — a member's current station (a sniper's claimed firing point), cleared on `leave()`.
Tests: the three families' squad rows green unedited (`test_fighter_squad.gd`, `test_gatling_convergence.gd`, swarm rows); a row per family that `squad`
is settable before `add_child()` on every `BaseEnemy`; `squad_role()` NONE for a mixed board; station API rows in `tests/unit/test_squad_controller.gd`;
every Open Space / hub row green unedited. Design budget: ≤ 0.3 s.

### 2.15 Roles: Sniper, Ram Corvette, Razor Drone (t14)

**Shared rules (also used by t15):** each role is a bounded bias of a choice the brain already makes; with `squad_role()` NONE the brain is bit-identical
(a differential row per family: squad of one == squad null). `SquadController` roles are LEAD, FLANK_LEFT, FLANK_RIGHT, REAR (`_reassign()`: the member
nearest the player is LEAD, the next two flanks, the rest REAR). On a death `_reassign()` contracts the board (the survivor nearest the player becomes
LEAD), and the brain re-reads its role at its next decision point, never mid-commit (AIM / LOCK, LINE_UP / CHARGE, a dash). **REAR acts as a FLANK of
its family unless stated** (level 1's cloud_descent 32.0 s wave spawns four snipers, so one is REAR).
- **Sniper (both modes):** LEAD picks its firing point as today; FLANK_LEFT, FLANK_RIGHT and REAR filter their candidates to bearings (from the player) at
  least `squad_bearing_sep` 45° *(judgement; the Ph4 "different position" measure)* from every mate's `stations()`; if that leaves nothing legal the
  filter is dropped for this choice (today's fallback). Every sniper writes its chosen point with `set_station()` and clears it in DISENGAGE. The filter
  is applied after `choose_firing_point()`'s existing rect filter, so t17's view filter composes with it.
- **Ram Corvette (Assault):** FLANK_LEFT fixes `side` = −1, FLANK_RIGHT +1 (the `assault_side_offset` 240 px APPROACH point); REAR takes the side with fewer
  mates; a LEAD with one flank takes the opposite side, else `_choose_side()` as today. Open Space: no side offset exists, so the role has no effect
  (documented).
- **Razor Drone (both modes):** FLANK_LEFT orbits with `orbit_dir` −1, FLANK_RIGHT +1, REAR the direction with fewer mates; a LEAD with one flank the
  opposite; else today's coin. Orbit reversals (REVERSE) still happen; the role sets only the starting direction and the direction after a regroup.
Tests (dual-mode where the behaviour exists in both): sniper pair stations ≥ 45° apart over 4 seeds with a solo control that is not; a four-sniper
board's REAR keeps 45° from all three; ram pair on opposite sides; razor pair on opposite orbits; survivor takes LEAD after the other is killed and its
next choice follows the new role; squad of one == squad null (differential); every existing family row green unedited.
Design budget: ≤ 1.5 s (≈ 24 000 ship-ticks: short hand-ticked runs that stop at the first decision they test).

### 2.16 Roles: Bomber, Missile Corvette, Heavy Gunship, Support Ship (t15)

Same shared rules as §2.15: each role is a bounded bias of an existing choice; `squad_role()` NONE (no board, a board of one, a mixed board) = today,
proven by a differential row per family; roles LEAD / FLANK_LEFT / FLANK_RIGHT / REAR from `SquadController._reassign()`, re-read only at decision
points; REAR acts as a FLANK unless stated; a survivor becomes LEAD after a death.
- **Bomber:** a FLANK lays its run on the far side of the player's predicted path from the LEAD's last run line (its planner already has a side choice);
  LEAD as today.
- **Missile Corvette:** the role sets HOLD_ARC's orbit direction (FLANK_LEFT −1, FLANK_RIGHT +1, a LEAD with one flank the opposite) so a pair holds both
  sides of the player.
- **Heavy Gunship:** the role picks which side of the player its BROADSIDE station sits on (FLANK_LEFT the player's −x / left of its heading, FLANK_RIGHT
  the other); in Assault inside the existing ±70° arc above the player.
- **Support Ship:** never joins; with a board, a candidate that is that board's LEAD gets `lead_ward_bonus` (new config field, start 0.25 of the score
  *(judgement)*) in its ward score; the ward switch margins are unchanged.
Tests: per family, the pair's split (opposite sides / far side) over 4 seeds with a solo control; the support's ward choice of a LEAD over an equal FLANK
and its control without a board; survivor rows; differential rows; existing rows green unedited. Design budget: ≤ 1.5 s (≈ 24 000 ship-ticks).
If t1's drop level is "below the floor" and the owner took the default, this task is dropped to Phase 17 and §35's coverage table says so.

### 2.17 The Assault wave-group channel (t16)

`WaveBuilder.SpawnConfig.group(id: StringName)` writes `spawn["comms_group"] = id`. `WaveManager` keeps `_group_comms: Dictionary`
(`"<section load count>:<id>"` → `SquadComms`), created on first use, cleared in `load_section()`. In `_spawn_ship()` (and `spawn_now()`), before
`add_child()`, an entity's `Brain` child (`get_node_or_null("Brain")`) gets `set(&"comms", channel)` — the `EncounterDirector` seam; the `comms` setter's
read floor means a later joiner reads no history. `WaveManager._physics_process(delta)` calls `flush(delta)` on every live channel once per tick (delivery
is one tick late whichever side of the enemies the manager ticks, because posts are double-buffered). **No sensors in Assault**: the channel carries brain
posts only (`TARGET_MARKED`, `BEGIN_ATTACK`, `REPOSITION`, `RETREAT`); `PLAYER_BOOSTING`, `ALLY_DAMAGED`, `ALLY_DESTROYED` and `FORMATION_BROKEN` are
encounter sensors and stay Open Space only.
**Opt-in only:** a line without `.group()` has `comms == null` (Ph14's gate becomes "null unless grouped"; edit that row with the reason, logged). This
phase opts in exactly one wave (t18). Every reaction a family already has runs in Assault on a grouped line; its Assault-only lane or limits are each
family's own task.
Tests: a grouped pair shares one channel, an ungrouped line has none; flush once per tick (a post read next tick, never the same tick); section reload drops
channels; a grouped run with no reader is bit-identical to ungrouped (a sniper alone in a group); every level-1 gate green (no level line grouped by this
task). Design budget: ≤ 0.3 s.

### 2.18 Sniper: fire from inside the view, at a range the view holds, leave and return (t17)

**Changes a recorded decision** (Ph4: Assault firing points inside `inner_rect().grow(−fire_margin)` at `assault_preferred_range` 680 ± 80 px,
BREAK_CONTACT stopping before the corridor edge). Owner choice 4. Open Space is unchanged (differential).

**The geometry (why the range must change).** The camera keeps the player near the view centre (deadzone 40 × 30), so `view_rect().grow(−48)` has
half-extents ≈ 592 × 312 round the player and its farthest point is ≈ 669 px away. At 680 ± 80 px only candidates near the four corners (≈ 55–70° off the
player frame, 600–669 px) would survive; the 90°, ±135° and 180° seeds never would, and `min_bearing_change` 45° would have almost nothing to choose from.
So the Assault candidate range is **clamped to the view**, not filtered by it.

In Assault only (`_assault()` true):
1. **The fire rect.** `R = inner_rect().grow(−fire_margin) ∩ EnemyWorld.view_rect(tree).grow(−view_fire_margin)` (new `SniperConfig.view_fire_margin`, start
   48 px *(judgement: hull + 16)*), read once per `choose_firing_point()` call.
2. **View-bounded range.** For each candidate bearing, its range is `min(assault_preferred_range ± jitter, r_max(bearing))`, where `r_max` is the distance
   from the player along that bearing to the edge of `R` (a ray–rect exit; 0 when the player is outside `R`). A candidate with `r_max <
   assault_min_fire_range` (new, start 360 px *(judgement: the player at 360 px/s closes it in one AIM + LOCK of 1.8 s)*) is dropped. With the player at
   the view centre: 60° → ≈ 624 px, 90° → 592, 135° → ≈ 441, 180° → 312 (dropped). The path-clearance filter and the travel score use the candidate's own
   clamped range. `nearest_firing_point()` clamps into `R` the same way. Seed bearings, tiers, the 45° rule and the scoring are otherwise unchanged; squad
   stations (§2.15) filter after this.
3. **Entry grace (F2: "wait a second before firing").** `_visible_time` counts continuous time with the hull centre inside the view; SETTLE does not enter
   AIM before `view_grace` (new, 1.0 s) — the sniper is stationary meanwhile (the player's window lengthens, never shortens).
4. **Fire gate.** On the FIRE tick, as line of sight already is, the round is withheld when the hull is outside the view (the camera panned during LOCK); the
   sniper then breaks contact as after a refused shot. No round is ever fired from outside the view.
5. **HIDE (appended phase).** After BREAK_CONTACT's `break_min`, if `_hide_fits()`, the sniper heads for `O`, the view's upper corner on its own side (x
   left of the view centre → upper-left), `hide_depth` (new, 80 px *(judgement)*) outside the view on both axes, at `break_speed`; once the hull is fully
   outside the view it waits `hide_seconds` (new, 0.8 s *(judgement)*), then chooses the next firing point by rules 1–2 and RELOCATEs from there —
   re-entering from the upper-left or upper-right (§20). `O` is at most 80 px past the inner rect (view top ≥ −380), inside the constraint's 120 px soft
   band, never near the 450 px hard band, so no constraint change is needed (F4). `O` is re-chosen every tick while travelling, because the view moves.
6. **Only when it fits.** `_hide_fits()`: `budget.remaining() ≥ t_out + hide_seconds + t_back + view_grace + aim_seconds + lock_seconds + hide_reserve`
   (new, 0.5 s), with `t_out = |O − pos| / break_speed` and `t_back = assault_preferred_range / relocate_speed` (conservative, documented). Otherwise
   today's BREAK_CONTACT → RELOCATE (inside `R` by rules 1–2), or DISENGAGE as today.
7. `TARGET_MARKED` is still posted at LOCK, `REPOSITION` at BREAK_CONTACT; HIDE posts nothing new.

**Tests** (`test_sniper.gd`, Assault harness unless said):
- **Choice rate:** with the player at the view centre and in each deadzone corner, 4 seeds × 20 choices: `choose_firing_point()` returns a point (not INF)
  in ≥ 90 % of calls, every point inside `R`, and the chosen bearings cover at least 4 of the 7 seed sectors (control: the unclamped 680 ± 80 range with
  the view filter returns INF in > 50 % — the reason for rule 2).
- **Fire in view, non-vacuous:** a panning-camera run (the `ArenaCamera` offset driven at 360 px/s, the player's cruise speed, between 0 and +380 and back,
  hand-ticked) over the level-1 spawn classes (top, bottom, side) × 4 seeds, each sniper until it is freed: **every** round fired with the hull inside
  the view, **at least one round per life** in every life, and total rounds ≥ 0.75 × the same grid's total under the old rule (control run, printed both).
- AIM never starts before 1.0 s visible; a shot during which the view pans away is withheld (and the sniper breaks contact).
- With budget room the sniper leaves the view after a shot, waits, and re-enters through an upper corner on its side (re-entry point y < view top +
  1/3 view height); with a short budget it does not hide (control).
- **Named frozen gates that must stay green** (re-run, never edited): `test_sniper.gd::test_every_level1_sniper_spawn_class_aims_inside_its_budget`
  (≈ :1083; AIM reached before the budget expires from every level-1 spawn class — the (±500, 50) side spawns start ≈ 460 px outside the view and now also
  pay the 1.0 s grace) and `test_the_attack_in_budget_row_can_fail` (≈ :1112); cloud_descent's sniper deadline rows in `test_engagement_deadline.gd`;
  the specialist 2.5× gate in `test_level1_specialist_spawns.gd` (measured exits re-run through the probes); Open Space rows bit-identical.
**Pre-approved levers** (only if a named gate goes red), in order: `view_grace` 1.0 → 0.6 s; `hide_seconds` 0.8 → 0.4 s; `assault_min_fire_range`
360 → 300 px. A sniper budget change is not pre-approved. Design budget: ≤ 2.0 s.

### 2.19 Fighters hold the lower corridor, on screen; the §20 wave (t18)

Uses §2.17's channel (`.group()`, `"comms_group"`, `WaveManager` flush) and §2.18's sniper rules (in-view fire rect, `view_grace`, HIDE leg; the replay
below reads its rounds and HIDE legs).

**Lower lane, sized by the view.** In Assault only, a fighter's **granted `TARGET_MARKED` claim** (Ph14 t4's mark reaction, `fighter_brain.gd`
`_answer_marks()` ≈ :970 / `_land_mark_grant()` ≈ :1018) flies its flank pass on the **lower** lane. In `_derive_pass()` (≈ :673), when the pass is a
reaction FLANK from a mark and `_corridor().has_area()`:
- `lane` is computed as today (`pass_offset` 160, + `flank_lane_gap` 100 for a role-shaped flank, + 2 × 100 for a solo's outer lane: up to 360 px);
- `lane_low = min(lane, view.end.y − low_lane_view_margin − _hull_radius − anchor.y)` with `view = EnemyWorld.view_rect(tree)` and new
  `FighterConfig.low_lane_view_margin` 48 px *(judgement)*; also `≤ rect.end.y − _hull_radius − anchor.y` (the corridor bottom);
- if `lane_low ≥ low_lane_min` (new, 100 px *(judgement)*) the lane is `l = −h × lane_low` (below the anchor; `h` is UP in the corridor), so the start point
  S lies lower-left or lower-right of the player — "fighters occupy the lower-left / lower-right corridor" (§20); else the ahead lane (today's `+h × lane`).
With the player at the view centre a solo's lane becomes ≈ 360 − 48 − hull ≈ 280 px (not 360, which is the view's bottom edge); with the player 30 px
into the lower deadzone ≈ 250 px; near the corridor bottom with the camera at its +380 limit it falls back to the ahead lane.
**Fire gate for that pass (F2):** while a mark-shaped lower pass is active, a round is withheld on any tick the fighter's hull is outside `view_rect()`
(the pass is not cancelled). Other passes, boost / bomber / corvette reactions and Open Space are unchanged. The reaction is still spent at the RUN_IN
latch it shaped (Ph14 rule).

**Level 1:** the deep_space 29.0 s wave (`level_1_director.gd` ≈ :549–553: snipers at (−260, −400) and (260, −400), a fighter at (0, −400) +0.3 s) gets
`.group(&"s20")` on its two snipers and its fighter (not the twin pair); trigger, offset and delay unchanged.

**Tests:** hand-ticked Assault rows — a mark grant gives a lower-lane pass on the granted side (`pass_lane.y > 0`, S below the player); **a solo's outer
lane with the player at the view centre and 30 px into the lower deadzone: the whole run segment inside the view and zero rounds fired from outside it**;
the fallback to the ahead lane near the corridor bottom; a comms-null control on today's lane. A replay row `tests/integration/
test_assault_sniper_fighters.gd` over deep_space 28–42 s (`level1_slice_replay.gd`, rule-1 clock) asserting: every sniper round fired from inside the
view **and at least one fired**, every fighter round of the lower pass fired from inside the view, the fighter's first counted latch after a mark is a
lower flank (print it), and the same slice without the group flies today's lane; plus a printed count of sniper HIDE legs (asserted ≥ 1 only if §2.18's
rows show the budget allows it in this wave, else the print says why). Every level-1 fighter density (shots ≤ 1.25×), deadline and pin row green.
**Pre-approved lever:** group the 11.0 s / 13.5 s sniper + fighter waves instead of 29.0 s, if 29.0 s turns a gate red. Design budget: ≤ 1.5 s (one
14 s slice twice at 16×).

### 2.20 Carrier: enter, hold partly in view, leave (t19)

**Changes a recorded decision** (Ph10 t6: Assault CROSS, "no budget, no DISENGAGE"). Owner choice 5. Open Space unchanged.
Assault phases (appended to `CarrierBrain.Phase`): **ENTER_VIEW** — today's descent, `assault_cross_speed` 90 px/s straight down with the sway, until the
hull centre reaches `hold_y`; **HOLD** — `hold_y = view.position.y + assault_hold_view_frac × view.size.y` (new, 0.30 *(judgement)*) read every tick from
`EnemyWorld.view_rect()`; `vy = clamp((hold_y − y) × HOLD_GAIN, −assault_max_speed, assault_max_speed)` (110 px/s cap, so a camera pan never drags the hull
faster); the x sway exactly as today (leash ±30 px round the spawn x, keep the player in a live battery's arc); for `assault_hold_seconds` (new, 14.0 s
*(judgement)*); **LEAVE** — straight down at `assault_max_speed` until the root's existing free below the world rect. **The hold clock is advanced by
`Carrier._physics_process`** (beside the free check), so an EMP window never lengthens the life. PANIC in Assault (core exposed) applies its weapon factors
as today and starts LEAVE at once. EMP: ENTER_VIEW / LEAVE keep today's boost down; during HOLD the hull holds. Hangars, weapons and "nothing fires with the
hull centre outside the view" are unchanged.

**Worst life and the laser columns.** Estimate ENTER_VIEW ≤ 4.5 s + HOLD 14 s + LEAVE ≤ 13.5 s ≈ 32 s (20.61 s today), **measured, not computed**, through
`tests/helpers/level1_carrier_timeline.gd` (its numbers re-derived for the hold). planet_approach's carrier spawns at 65.0 s of a 110 s DURATION section
(world x 750, parts sweeping x 620–880). Two constraints, both stated as acceptance:
- **The 98.0 s laser set** (`Level1Director.laser_column_schedule()`: columns 450 and **850**, inside the sweep; lethal from 98.0 + `COLUMN_WARN_SECONDS`
  3.0 = 101.0 s): the measured worst life must end **before 101.0 s − 1.0 s margin**, i.e. worst life ≤ 35.0 s from 65.0 s. The estimate leaves ≈ 3 s; if
  the measurement does not, the first lever below (hold 14 → 10 s) is the **expected** outcome, not a surprise, and `_carrier_column_conflicts()` is then
  re-run. The 78.0 s set (150, 550, 950; lethal 81–85 s) is crossed exactly as today (same x sweep), so it still passes.
- It must be gone before planet_approach ends (cloud_descent is `ENEMIES_CLEARED`; a live carrier in the container would hold it).

**Tests** (`test_carrier.gd`, Assault): a panning row — the `ArenaCamera` offset driven down 380 px at 360 px/s (the player's cruise speed,
`assault/scenes/player/states/move_state.gd`) during HOLD, then held: **the hull's bounding rect intersects the view on every tick**, and the hull centre is
back inside the view within `380 / assault_max_speed + 0.5` s (≈ 3.95 s) of the pan's start, then stays at `hold_y` ± 8 px; the sway keeps a moving player
in a battery arc as today; it leaves after the hold and is freed below the rect; an EMP chain during HOLD does not lengthen the life; PANIC starts LEAVE;
Open Space rows bit-identical; `_carrier_column_conflicts()` re-run with the measured life; the spill-over row "never alive at planet_approach's end";
`EXPECTED_PH10_CARRIER` pin green. **Pre-approved levers, in order:** `assault_hold_seconds` 14 → 10 s; then `assault_hold_view_frac` 0.30 → 0.20.
Design budget: ≤ 1.5 s.

### 2.21 Space Fortress follows the view's vertical pan (t20)

The Ph12 deferral ("the Assault stadium following … the camera's vertical pan"). Owner choice 5 (second half). Droppable at t1's drop level 4.
`assault_hold_y` 180 (world y today) is read as an offset from the **view top**: `hold_y = view.position.y + assault_hold_y` (at the resting camera the view
top is 0, so it is bit-identical there); the descent and the `core_exposed` bob are measured from that line; the line is followed at most at
`assault_enter_speed` 90 px/s. x stays world-anchored (the camera pans x only ±100 px).
Tests: at the resting camera bit-identical to today (a differential row over the existing fortress movement rows' traces); a panning row — the offset
driven down 380 px at 360 px/s, then held: the hull's bounding rect (384 × 384) intersects the view on every tick and the hull centre is back at `hold_y`
± 8 px within `380 / 90 + 0.5` s (≈ 4.7 s) of the pan's start; `test_level1_fortress_section.gd`, `test_space_fortress.gd`, `test_fortress_weapons.gd` and
`test_dreadnought_density.gd`'s frozen fortress bounds green. **Pre-approved lever:** cap the follow at `assault_follow_max` (new) 200 px below the
resting line. Design budget: ≤ 0.7 s.

### 2.22 Dreadnought follows the view's vertical pan (t21)

The Ph12 deferral, Dreadnought half. Owner choice 5. Droppable at t1's drop level 3. The Dreadnought is not placed in a level (Ph15 keeps it so).
`assault_leg_high_y` 160 / `assault_leg_low_y` 400 become offsets from the view top the same way (`view.position.y + value`, bit-identical at the resting
camera); the leg targets are followed at the brain's existing Assault speed; x stays world-anchored. The brain still owns the heading (`brain.heading()`).
Tests (through `tests/helpers/dreadnought_fixture.gd`): resting camera bit-identical (differential over `test_dreadnought_movement.gd`'s Assault rows); a
panning row as §2.21's (offset down 380 px at 360 px/s, then held): the hull's bounding rect intersects the view on every tick and the current leg target
is reached within `380 / assault speed + 0.5` s; `test_dreadnought_density.gd` (six phase states, frozen fortress bounds), `test_dreadnought_ram.gd` and
every dreadnought row green. **Pre-approved lever:** the same `assault_follow_max` cap (200 px). Update the Dreadnought `ENEMY.md` *Known Assault limits*.
Design budget: ≤ 0.7 s.

### 2.23 Ram Corvette prediction pins (t22)

Built in Ph4 (`ram_corvette_brain.gd` ≈ :499–541): `_predicted_aim()` = the player `Steering.clamped_lead_time(d, charge_speed(), lead_min, lead_max)` ahead,
clamped into the corridor; WIND_UP tracks it with `aim_dir = Steering.turn_toward(aim_dir, p − pos, windup_track_rate 0.8 rad/s, delta)` and freezes at
`wind_up_seconds × windup_track_fraction` (`charge_dir = aim_dir`, `charge_point = pos + aim_dir × _aim_distance`, which is **not** P̂ when the aim lags).
APPROACH offsets `assault_side_offset` 240 px to a side, so the charge is diagonal.
New rows in `test_ram_corvette.gd` (Assault harness; an Open Space twin for the lead itself), hand-ticked, **the ram placed on a fixed side** (spawned 240 px
left of the player's path, `side` = −1):
- the player moving +x at 300 px/s: at the freeze tick, `aim_point` equals the player position + velocity × `clamped_lead_time(d, charge_speed(), lead_min,
  lead_max)` (recomputed from that tick's distance) within 1e-3 px unless corridor-clamped (then equals the clamp); its x lead is `lead × 300 > 0`;
- the angle between `charge_dir` and `aim_point − pos` at the freeze is ≤ `windup_track_rate × wind_up_seconds × windup_track_fraction` + 1e-3 rad (the
  turn-rate bound, read from config — not a fixed window);
- the charge is diagonal: `charge_dir`'s angle off vertical equals the angle `atan2(|Δx|, |Δy|)` of `aim_point − pos` at the freeze within the
  turn-rate bound above, and that angle is > 0 (the window is derived from the geometry and the config, not typed);
- the same for −x and for a diagonal player (212, 212); a stationary-player control has zero lead; the charge point is inside `inner_rect()`.
No production change. If a row fails, the task stops with `Result: ESCALATE` (it is no longer a pin task). Design budget: ≤ 0.4 s.

### 2.24 Level 1 adopts squads for sniper pairs and ram groups (t23)

Owner choice 7. Droppable at t1's drop level 2. Uses §2.14 (`BaseEnemy.squad`, `squad_role()`, Support reads never joins) and the §2.15 / §2.16 role
policies. Add `.squad(&"<wave id>")` to level 1's sniper pairs (deep_space 0.5 / 11.0 / 29.0 s; planet_approach 44.0 / 65.0 / 75.0 / 92.0 s; cloud_descent
32.0 (the four) / 53.0 / 62.0 s) and ram pairs / triples (every wave with more than one `b.ram()`; a support in such a wave gets the same key and reads the
board). Trigger, offset and delay never change. Run every level-1 gate; **drop the key from any wave that turns a frozen gate red** and list it in the
report (no other lever). A replay row prints, per grouped wave, the roles assigned and whether the pair split sides. The pins gain a `squad` column only if
the pin files compare the whole spawn dict (else no pin edit). Design budget: ≤ 0.8 s.

### 2.25 `BaseEnemy` to `global/` (t24)

Owner choice 8 (Ph1 deferral). Move `assault/scenes/enemies/base_enemy.gd` (+ its `.uid`, unchanged) to `global/entities/base_enemy.gd`;
`class_name BaseEnemy` unchanged, so `extends BaseEnemy` needs nothing. Update the path references (`test_base_enemy_debt.gd` ≈ :12,
`test_enemy_mover_single_writer.gd` ≈ :192 and the comments in ≈ 8 files, `docs/`). The roster directories stay where they are (97 test files sweep them).
`test_resource_uid_integrity.gd`, `test_project_load_integrity.gd` and the roster sweeps (`test_enemy_hurtbox_geometry.gd` ≈ :409,
`test_enemy_contact_damage.gd` ≈ :219: their "non-entity file in the enemies directory" exception lists lose `base_enemy.gd`) green. Never run the MCP
`update_project_uids`. Design budget: 0.

### 2.26 Laser columns against AI enemies (t25, optional)

Ph8 t17 left it: swarm drones and the missile corvette still die in lit level-1 columns (deep_space 22–23 kills, planet_approach 5). Droppable first (t1's
drop level 1). If worked: a measured row (`level1_slice_replay.gd` with `light_lasers`) printing kills per section, and **one lever**: the swarm's Assault
`laser_wall` avoidance weight (a config field) raised until deep_space kills halve, every level-1 gate green. If the lever fails a gate, or the remaining
room under 237 s is below its 1.0 s allotment when it starts: record the kills as accepted in `DECISIONS.md` and stop. Design budget: ≤ 1.0 s.

### 2.27 Documentation and phase close (t26)

Run the `updating-project-docs` skill over everything t1–t25 changed (skipping dropped tasks): `CLAUDE.md` (the rails paragraph, `WORLD_SCALE`,
`AssaultDrift`'s new role, the new gates, the sniper / fighter / carrier / squad / channel rules), `docs/architecture/modules/assault.md` / `global.md`
(`AssaultDrift`, `BulletPool` container and the escort-container group, `EnemyWorld` exit helpers, squads, the Assault channel), `docs/enemy-roster.md`
(`.drift()`, `.group()`, no `.move()`), each touched `ENEMY.md` / `HAZARD.md`. Append `## Phase 15 - as built (<date>)` to `DECISIONS.md` (with the drop
level t1 chose and every dropped task), write the dossier `docs/epics-done/cmug256uq0059m52wv34kmb52/` (`PRD.md`, `SOURCES.md`, `REPORT.md`), run the gate
and record the closing GUT time against §2.2's projection.

## 3. Build sequence

1. **t1** gate room and the drop level (nothing else lands before it).
2. **t2** freeze the rail consumers' baselines.
3. **t3** delete level 2; **t4** generalise `AssaultDrift` + `.drift()` + asteroids (after t2); **t5** allies + Bonus Drone (after t4).
4. **t6**, **t7** delete the rail fallbacks (after t3; independent of t4 / t5).
5. **t8** delete `EnemyPathMover`, the movement resources and the rail surface; the no-rails sweeps (after t3–t7).
6. **t9** spawn placement through the provider (after t8: one `_spawn_ship()` edit at a time); **t10** pool container (after t8, which also edits
   `wave_manager.gd`); **t11** shared exit + camera-despawn sweep (after t8); **t12** lifetime sweep (after t1).
7. **t13** squads on `BaseEnemy` (after t1); **t14** roles (after t13, t7, and t6, which edits the same sniper files); **t15** roles (after t13, t7).
8. **t16** Assault channel (after t9: `wave_manager.gd`); **t17** sniper view rules and HIDE (after t6, t14: same sniper files and firing-point filter);
   **t18** fighter lower lane + the §20 wave (after t6, t16, t17).
9. **t19** carrier hold (after t9: both edit `carrier.gd`); **t20** fortress, **t21** dreadnought (after t9); **t22** ram pins (after t1).
10. **t23** level-1 squads (after t14, t15, t18); **t24** `BaseEnemy` move (after t13, t23, to avoid churn in the same file); **t25** laser-column lever
    (optional, after every other implementation task); **t26** docs and close (after all).
Dropped tasks (t1's drop level) are skipped; a task that depends on a dropped one depends on nothing it needs from it (t24 needs only t13 if t23 is dropped;
t25 and t26 run after whatever remains).

## 4. Test plan

Each design section lists its own rows; this section holds the shared budget and the cross-cutting gates.

### 4.1 Gate-time allotments (GUT `Time`, two-run interleaved means)

Allotment = new GUT seconds; design budget in hand-ticked ship-ticks at ≈ 60 µs each (Ph14 t4 / t15 measured 53–77 µs).

| Task | Allotment | Class | Design budget / notes |
|---|---|---|---|
| t1 | frees F (§2.2 table) | — | rules 1–4 only; measures B, A, C; sets the drop level |
| t2 | 0.2 s | core | data rows + 2 bonus-drone spawns |
| t3 | ≤ 0 | core | deletes rows (in C) |
| t4 | 0.6 s | core | 40 lines × 2 × 360 ticks, position steps only |
| t5 | 0.3 s | core | 13 spawns × 2 |
| t6, t7 | 0.1 s together | core | deletes rail rows (in C); new `suspend_ai()` rows |
| t8 | 0.2 s | core | deletes `test_enemy_path_mover.gd` (in C); two source sweeps |
| t9 | 0.3 s | core | every level-1 line × 4 offsets, no physics |
| t10 | 0.4 s | core | 8 spawner kinds + escort-death row |
| t11 | 0.2 s | core | bit-identical fold; probes re-run memoised |
| t12 | 0.3 s | core | `get_state()` reads only |
| t13 | 0.3 s | core | |
| t14 | 1.5 s | core | ≤ 24 000 ship-ticks |
| t15 | 1.5 s | core (dropped only by owner question 9) | ≤ 24 000 ship-ticks |
| t16 | 0.3 s | core | |
| t17 | 2.0 s | core | panning grid 3 classes × 4 seeds × 2 (control) |
| t18 | 1.5 s | core | one 14 s slice twice at 16× + hand-ticked rows |
| t19 | 1.5 s | core | timeline re-measure, panning hold, column conflicts |
| t20 | 0.7 s | droppable (level 4) | |
| t21 | 0.7 s | droppable (level 3) | |
| t22 | 0.4 s | core | |
| t23 | 0.8 s | droppable (level 2) | |
| t24 | 0 | core | |
| t25 | 1.0 s | droppable (level 1) | |
| t26 | 0 | core | |

**Core 11.6 s, droppable 3.2 s, pool 1.5 s.** Closing figure at drop level L: `A − C + 11.6 + (droppables kept) + pool drawn ≤ 237 s` by §2.2's
construction. A task over its allotment draws on the pool up to 1.5× its allotment; beyond that, or if the suite's two-run mean passes 237 s, it stops and
reports. Each task records its before / after pair and any pool draw in `tests/README.md` → *Gate time* (Ph15 table, the Ph14 layout).

### 4.2 Cross-cutting gates every task keeps green

`test_enemy_mover_single_writer.gd`, `test_config_instance_isolation.gd`, `test_enemy_contact_damage.gd`, `test_contact_hitbox_geometry.gd`,
`test_enemy_hurtbox_geometry.gd`, `test_entity_sprite_transparency.gd`, `test_signal_emit_arity.gd`, `test_resource_uid_integrity.gd`,
`test_project_load_integrity.gd`, `test_suite_integrity.gd`, every `test_level1_*` file (edited only as §2.7 / §2.9 sanction), `test_engagement_deadline.gd`,
`test_sector_hub_patrol.gd`, `test_emergent_strike_group.gd`, `test_enemy_dual_mode.gd`, `test_boss_reinforcements.gd`, and `scripts/check-test-leaks.sh`
clean. After t8: `test_no_rails.gd`; after t11: `test_assault_no_camera_despawn.gd`; after t12: `test_enemy_projectile_lifetime_sweep.gd`.

## 5. Risks

1. **Gate time** (largest): t1 must free ≈ 10 s for the core work and the last gate-room task found 5.64 s. Mitigation: the drop table (§2.2) closes at
   every level under 237 s with the pool drawn; below the floor the owner decides (question 9, default drop t15); allotments are tied to ship-tick design
   budgets.
2. **Longer Assault lives move the level gates** (carrier hold, sniper grace / hide, roles that wait). Mitigation: every new behaviour is budget-gated or
   bounded; measured exits through the memoised probes; named pre-approved levers per task; a red gate with no lever → ESCALATE. The carrier's life against
   the 98.0 s laser set is an explicit acceptance (≤ 35.0 s), its lever expected if the measurement says so.
3. **The Assault channel turns reactions on** for every family on a grouped line. Mitigation: opt-in per line, one wave this phase.
4. **Asteroid bit-identity** if unfrozen `AsteroidBase` physics changes a rock: the differential row decides; lever in §2.5 for both asteroid classes.
5. **Deleting rails deletes tests and edits frozen files**: every deletion and every frozen-file edit is listed by name (§2.7, §2.8, §2.9) and in the task
   report; nothing that pins non-rail behaviour goes; `_LEGACY_PEAK_*` literals never change.
6. **Sniper firing points:** clamping the range to the view changes the Ph4 geometry; the choice-rate row (≥ 90 %) and the shots-per-life floor guard
   against a sniper that silently stops shooting.
7. **Two recorded decisions change** (Ph4 sniper rect / break, Ph10 carrier CROSS): logged in `DECISIONS.md` with the §20 reason.
8. **Fortress / dreadnought follow** could crowd a low-flying player: lever `assault_follow_max`.
9. **Nothing is play-tested**: whether the sniper's corner return reads, whether the held carrier feels like an arena, whether low-lane fighters are
   visible — headless tests cannot settle these.

## 6. Out of scope

- Attack tokens / turn-taking between squads, morale (Phase 16); difficulty tiers (Phase 16).
- New level-1 content: placed gravity wells, anomalies, minefields, jammers, EMP zones or structures (the capability exists: each spawns through
  `WaveBuilder` with `world_anchored_x` in the spawn step); the Dreadnought's level placement (a third allowlisted persistent-ordnance `ENEMIES_CLEARED`
  exception would be needed). Owner may ask for any later.
- Corvette / Support in `ENEMIES_CLEARED` sections (deadline risk).
- `ProjectileLifetime.max_distance_from_owner` / `_from_player` (Ph13's reason).
- Assault sensors (`PLAYER_BOOSTING` etc.) and the idle tier in Assault (Assault has no IDLE).
- Moving the enemy roster directories to `global/` (97 test files; churn).
- Follow-ups, not enemy work: `cutscenes/intro/intro_cutscene.tscn:13` and the Voeter mission resource point to a non-existent
  `res://assault/scenes/levels/level_1.tscn`; the Fortuna race mission holds an absolute Windows path.

## 7. Requirements coverage

| # | Requirement (doc §) | Delivered by |
|---|---|---|
| R1 | Old wave movement → spawn layouts + AI constraints, timing intact (I §41 Ph7) | t2, t4, t5, t8 (+ Ph2–Ph11 for every enemy line) |
| R2 | `EnemyPathMover` retired or a documented exception (I §3.1, §38) | t6, t7, t8 (retired) |
| R3 | Formation helpers are spawn layouts only → roles for every remaining type (I §35) | t13, t14, t15, t23; structures / bosses / Mine Layer / Hacker / Tender / Twin pair join no role (own coordination or solo by design); t15 → Phase 17 only if the owner takes question 9's default |
| R4 | Dynamic groups and regrouping project-wide (I §17) | t13–t15 (`_reassign()` contraction, survivor LEAD); Open Space REGROUPING exists (Ph14) |
| R5 | §20 Sniper + Fighters | t16, t17, t18 |
| R6 | §20 Carrier partly inside the corridor | t19 (and t20 / t21 for the other capital ships, droppable) |
| R7 | §20 Ram predicts horizontal / diagonal movement | t22 (built Ph4) |
| R8 | Same machine in both modes (I §20, §1.3) | Ph1–Ph14 + bit-identity rule; t14 / t15 roles in both modes where the choice exists |
| R9 | Assault compatibility layer for the whole roster (I §34) | Ph1 constraint; t17 plans inside its bands; Carrier / Fortress / Dreadnought / Bonus Drone documented exceptions (t19, t20, t21, t5) |
| R10 | Scrap camera-edge despawn, Assault side (I §38) | t4, t5, t8, t11 (sweep) |
| R11 | World-aware lifetime for every enemy projectile (I §12) | t12 (gate; controller exists since Ph1); owner / player distance out of scope |
| R12 | Remove magic-number coupling (I §31) | t11 (`EXIT_OVERSHOOT`), t5 (bonus drone), t9 (laser column y), t6 (`RAIL_SPAWN_OFFSET`), t20 / t21 (fixed world-y holds) |
| R13 | E Part 1 §7: path mover, spawn placement, `WORLD_SCALE`, pool container | t8, t9, t10 |
| R14 | E §7 others (sprite flip, death print, gunship parking) | done earlier (Ph1, Ph10); nothing left |
| R15 | Every enemy tested in both modes (I §40) | existing dual-mode rows; Bonus Drone Assault-only by design (Salvage Drone is its Open Space form) |
| R16 | Level timing mostly intact | t2 pins + every frozen gate; t3 deletes an unreachable level |
| — | Ph1 deferral: `BaseEnemy` to `global/` | t24 (owner choice) |
| — | Ph8 deferral: laser columns killing AI | t25 (optional, first to drop) |
| — | Ph6–Ph9, Ph12 deferrals: Assault placements, Dreadnought placement | out of scope (§6), owner may ask |
| — | Ph14 deferral: Assault channels | t16 |

## 8. Owner choices (defaults taken)

1. Retire `EnemyPathMover` entirely (vs keep for asteroids / allies)? **Default: retire** (t4–t8).
2. Delete the rail fallbacks now (vs Phase 17)? **Default: now** (t6, t7).
3. Delete level 2 (vs migrate)? **Default: delete** (t3).
4. Sniper fires only from inside the view at a view-bounded range, hides off-view between shots (changes Ph4)? **Default: yes** (t17).
5. Carrier ENTER → HOLD → LEAVE (changes Ph10 CROSS); Fortress / Dreadnought follow the vertical pan? **Default: yes, yes** (t19, t20, t21).
6. Assault channel opt-in per line, one wave this phase? **Default: yes** (t16, t18).
7. Level-1 sniper pairs and ram groups get squad keys where the gates stay green? **Default: yes** (t23).
8. Move `base_enemy.gd` to `global/entities/`? **Default: yes** (t24).
9. Below t1's floor: drop t15 to Phase 17, or close up to 239 s? **Default: drop t15.**
10. New Assault placements and the Dreadnought placement? **Default: none this phase** (§6).

## 9. Response to feedback

Review of 2026-12-15 (`4-review.md`, CHANGES_REQUESTED). Each finding, and what changed:

| # | Finding | Change |
|---|---|---|
| 1 | Gate-time arithmetic does not close; 19 vs 21 s; credit unmeasured | §2.2 rewritten: allotments re-derived and tied to ship-tick design budgets (§4.1: core 11.6, droppable 3.2, pool 1.5 = one figure everywhere); t1's threshold derived as `F ≥ B − 223.9 − C` (floor ≈ 9.9 s) up to `B − 220.7 − C` (all, ≈ 13.1 s); C measured by t1 from its own JUnit XML over the named deletion list (§2.8); a drop table (t25, t23, t21, t20) that closes ≤ 237 s at every level with the pool drawn; below the floor ESCALATE with owner question 9 (default drop t15, −1.5 s). |
| 2 | Rule 2 would move boss-escort bullets to the enemy container | §2.11: `EscortContainer.ensure()` joins `BulletPool.CONTAINER_GROUP`; differential rows for the fortress `BossReinforcements` escort and the Dreadnought `ON_OWN_DESTROYED` bay; a boss-death row that in-flight escort rounds still go with the container. |
| 3 | Bonus drone would be freed at ≈ 1.3 s by the drift's world-rect rule | §2.5 / §2.6: `AssaultDrift.FreeRule.LIFE_ONLY` + `max_life` 4.0 for the drone (the rail's `FREE_ON_DURATION` exactly); the 4.0 s ± one tick row now passes by construction. |
| 4 | Sniper in-view geometry: only corners survive; vacuous main row; attack-in-budget rows unnamed | §2.18: the geometry stated; candidate range clamped to the view (`r_max(bearing)`, `assault_min_fire_range` 360) instead of filtered; a ≥ 90 % choice-rate row with a control; ≥ 1 round per life and ≥ 0.75 × the old total; the two `test_sniper.gd` attack-in-budget rows named as gates, the side-spawn grace noted; a third lever. |
| 5 | Fighter lower lane at / below the view's bottom; no fighter fire gate | §2.19: `lane_low` bounded by the view (`low_lane_view_margin` 48, `low_lane_min` 100, else the ahead lane); a fire gate for the mark-shaped lower pass; rows with the player at the view centre and in the lower deadzone, zero rounds from outside the view. |
| 6 | `LinearDrift` duplicates `AssaultDrift` | §2.5: `AssaultDrift` generalised in place (`drift`, `face_motion`, `free_rule`, `max_life`; defaults = today, byte-identical branch); proven by the structure gates unedited and a trace row. `LinearDrift` dropped everywhere. |
| 7 | Deleted APIs break frozen pin files the plan called "unedited" | §2.7 (t6, `aim_mode`) and §2.9 (t8, rail surface) list every row and column by file and line, sanction those edits, keep every `_LEGACY_PEAK_*` literal, move the three `.move()` boundaries into `test_no_rails.gd`, and replace columns with absence checks. *For every task* now says "edited only where a section sanctions it". |
| 8 | planSections gaps | t4 + 2.3; t5 + 2.5, 2.3; t15 + 2.15; t17 + 2.15; t18 + 2.17, 2.18. Sections also restate what they use (§2.6, §2.16, §2.19). |
| 9 | Missing dependencies | t25 → every other implementation task; t14 → t6; t16 → t9; t10 → t8. |
| 10 | Ram tolerances ignore the 0.8 rad/s aim turn | §2.23: assert `aim_point` at the freeze (recomputed lead, 1e-3 px), the turn-rate bound from config for `charge_dir`, a fixed spawn side, the diagonal window derived from geometry. |
| 11 | Panning rows assume a slow camera | §2.20–§2.22: the pan is driven at 360 px/s (player cruise); assert the hull rect intersects the view every tick plus a bounded lag (`380 / speed + 0.5` s). |
| 12 | Carrier vs the 98.0 s laser set | §2.20: acceptance "worst life ≤ 35.0 s from 65.0 s" (ends before 101.0 s lethal − 1 s); the hold-time lever named as the expected outcome if the measurement says otherwise. |
| 13 | Lifetime sweep universe undefined; inherited scenes | §2.13: universe = three directories; every `class_name` under `projectiles/` classified into four sets (player-owned listed); instanced bases walked; non-vacuity counts. |
| 14 | No-rails sweep matches comments and itself | §2.9: comments stripped, patterns built by concatenation, scope stated, empty allowlist holds. |
| 15 | Small asteroids get unfrozen physics | §2.5: `SmallAsteroid` loses `drift_velocity` and the `move_and_slide()` fallback; the lever covers both asteroid classes; the differential also compares contact damage. |
| 16 | "Exactly" on float32 | §2.10: within 1e-3 px, a non-integer offset (37.3, −211.7), and a provider-method fallback. |
| 17 | t20 too big for medium | split: t20 Space Fortress (§2.21), t21 Dreadnought (§2.22), each medium and droppable. |
| 18 | Sniper REAR unspecified | §2.15: REAR acts as a FLANK (filters against every mate's station); a four-sniper row. Ram / Razor REAR: the side / direction with fewer mates. |
| 19 | Bonus-drone pin has no data | §2.3: literals frozen as constants; schedule read from `_build_schedules()` by method name; a read-back row spawns one per side. |

Task keys changed with the split: old t21 → t22 (ram pins), t22 → t23 (level-1 squads), t23 → t24 (`BaseEnemy` move), t24 → t25 (laser columns),
t25 → t26 (docs).
