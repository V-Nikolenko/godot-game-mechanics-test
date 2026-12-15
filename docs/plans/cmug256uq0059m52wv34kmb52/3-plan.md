# Enemy rework, phase 15: Assault migration to spawn layouts and corridor-constrained AI

Plan stage, task `cmug256uy005hm52w6djlk4ut`, epic `cmug256uq0059m52wv34kmb52`. Revision 5 (2026-12-15) after the fourth plan review
(`4-review.md` Round 4, CHANGES_REQUESTED: 1 blocking, 9 minor) and the owner's CHANGES_REQUESTED; revision 4 answered round 3 (3 blocking, 2 minor),
revision 3 round 2 (3 blocking, 7 minor), revision 2 the first review's 19 findings. Every finding of all four rounds is answered in §9. Code read at
`ab06623`.
Builds on `1-context.md` (inventory, requirements R1–R16) and `2-research.md` (scope check, findings F1–F7, options) in this directory, and on
`docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` Phases 1–14. Tasks are `t1`–`t26` in `tasks.json`; **design section 2.(N+1) belongs to task tN** (except: t6 and t7 share 2.7, and 2.8 is the list of rows the deletion tasks remove)
(2.2 → t1 … 2.27 → t26).

## Summary for the owner

**What changes for the player.** Every Assault enemy already flies on its own AI, so most of this phase retires the old "path" movement that is left. What you will notice: a sniper no longer shoots from outside the screen; it waits a moment after it appears, and after a shot it breaks away out past the upper corner on its side. It comes back in from that corner for another shot only when its 9-second stay leaves time for one (in level 1, usually from the top spawns and rarely from the side ones); otherwise the player sees it leave and it is gone. When a sniper marks you, the fighter grouped with it swings low and attacks from the lower-left or lower-right, always on screen; in level 1 this plays out with the deep-space sniper pair at 11 seconds and the lone fighter that arrives from the left at 13.5 seconds (the last deep-space wave was the first choice, but its fighter's 6-second stay ends before it can answer a mark). The carrier no longer just drifts down the screen: it comes in from the top and parks at the top of whatever you can see, its stern and engines partly above the screen edge, high enough that you can fly underneath it from side to side without touching it, then leaves. Under it you are still inside its short-range pulse ring and its bow gun's arc, so passing underneath is safe from collision, not from fire (about four pulses per stay instead of two). It always starts leaving 17 seconds after it appears, however you move the camera, so it is gone before the level's next laser columns. The fortress and the dreadnought also stay on screen when the camera pans down. Snipers, ram ships, razor drones, bombers, missile corvettes, heavy gunships and support ships spawned as a group work as a team: they split sides, and a survivor takes over when the leader dies. Asteroids, allies and the bonus drone move exactly as before.

**What gets built.** The existing "drift" component that moves turrets with the scroll is extended to carry asteroids, allies and the bonus drone; the old path mover and its leftovers are deleted; enemy spawn positions, bullet ownership and the "leave the battle" rule each go through one shared helper; checks that every enemy projectile expires and that no rail or camera-based despawn ever comes back; team roles for seven more families; a squad message channel in Assault for waves that opt in; the three Assault patterns asked for (sniper with fighters, carrier, ram corvette).

**Left out.** New hazards, minefields or structures in level 1; placing the Dreadnought; difficulty tiers and attack turn-taking (phase 16); the broken intro-cutscene level path (a follow-up). Nothing will be play-tested.

**Main risks.** Test time: the suite sits 3 s under its 237 s warning line and this phase adds about 16 s of checks, so the first task must free about 11 s just for the core work (about 14 s for everything). The last such task found under 6 s. If it falls short, four optional tasks are dropped in a fixed order (laser-column lever, level-1 squads, dreadnought follow, fortress follow); if that is still not enough, it stops and tells you the smallest further set to drop (question 9). Longer enemy lives (carrier hold, sniper's wait) could break the level's frozen pacing checks; the carrier's stay is capped by construction, and each change has a named fallback lever. The sniper-and-fighter scene in level 1 rests on timing estimates (the fighter must still be on its way in when the sniper marks you, about one second of margin); if the replay shows otherwise, that task stops and reports rather than changing the level.

**Your choices (default taken in brackets):**
1. Delete the old path mover completely, rather than keeping it for asteroids and allies? [delete]
2. Delete the enemies' "on a rail" fallback weapons now, rather than in the phase 17 cleanup? [now]
3. Delete the unreachable level 2, rather than migrating it? [delete]
4. Sniper fires only from inside the screen, at a range the screen can hold, and breaks away past an upper corner after each shot (changes a phase 4 rule)? [yes] And should it come back only when its 9-second stay leaves time for another shot, or should snipers stay longer in Assault so they always come back (this would need the level's pacing checks re-run and may fail them)? [only when it fits; stay unchanged]
5. Carrier enters, holds at the top of the view with room for you to pass underneath, then leaves (changes the phase 10 "crossing")? Its pulse ring keeps firing at a player underneath it (more often than during today's crossing)? Fortress and dreadnought follow the camera's vertical pan too? [yes, keep the ring, yes]
6. Squad messages in Assault only for spawn lines that opt in, and only the deep-space 11 s sniper pair with the 13.5 s fighter this phase? [yes]
7. Give level 1's sniper pairs and ram groups team roles wherever the level checks stay green? [yes]
8. Move the shared enemy base class into the shared code folder? [yes]
9. If the first task cannot free even the core 11 s, it stops and reports the smallest further set of tasks to drop, in this order: four-family team roles, sniper/ram/razor team roles, the ram prediction pins, then (only if still short) one of the three Assault patterns; or you may let the suite close up to 239 s instead (above the warning line, under the hard 240 s limit). Which? [drop in that order, stopping as soon as it fits]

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
  recomputes: §2.7 for t6, §2.9 for t8, the four level-1 replay files' path-mover flags included; for t19, §2.20: the carrier timeline helper's `worst_life()` and
  new `high_view_life()`, the lit carrier replay's CROSS-only recording and lived band, and the Assault CROSS rows of `test_carrier.gd` /
  `test_enemy_dual_mode.gd` (the panicking car's 110 px/s included); t18 edits no frozen file); a `_LEGACY_PEAK_*` value is never changed. A measured number is re-measured through its memoised probe
  (`tests/helpers/ph*_exit_keys.gd`, `specialist_exit_probe.gd`, `level1_carrier_timeline.gd`), never hand-typed. A task that turns a frozen gate red
  may use only the pre-approved lever its section names; otherwise it stops with `Result: ESCALATE`.
- **Bit-identity rule.** With no squad board of its family, no `.group()` channel and in Open Space, every enemy is today's machine. Each behaviour
  task adds a differential row proving it (the Ph13 / Ph14 pattern) and leaves every existing Open Space and hub row unedited.
- **One writer of motion** (`test_enemy_mover_single_writer.gd`, empty allowlist): brains only request on `EnemyMover`. `AssaultDrift`
  (`global/components/assault_drift.gd`) writes position, and only on hosts with no `EnemyMover` (structures, asteroids, allies, the Bonus Drone).
- **"Rail" means `EnemyPathMover`'s path.** The sniper's rail *shot* (`SniperConfig.rail_speed` 2200, `rail_damage` 28, `RailTrail`) is a weapon
  and stays. `BaseEnemy.suspend_ai()` / `EnemyBrain.on_suspended()` stay (the fortress death uses them).
- **Enums are append-only.** New values: `AssaultDrift.FreeRule { BELOW_RECT, LEFT_RECT, LIFE_ONLY }` (new enum, t4);
  `CarrierBrain.Phase.ENTER_VIEW`, `HOLD`, `LEAVE` (t19). The sniper gets **no** new phase (its leave is the Assault form of BREAK_CONTACT, t17). `SquadController.Role` and `SquadComms.Type` are unchanged.
- **Names introduced (owner task):** `AssaultDrift.drift` / `face_motion` / `free_rule` / `max_life` exports (t4); `WaveBuilder.SpawnConfig.drift(speed,
  angle := 0.0, life := 0.0)` (design u/s, angle from straight down, t4); `WaveManager.spawn_position(tree, design_offset, world_anchored_x := false)
  -> Vector2` (static, t9); `WaveManager.spawn_now(spawn: Dictionary, wave_index := -1) -> Node` (t5); `BulletPool.container` export +
  `BulletPool.CONTAINER_GROUP := &"projectile_container"` (t10); `EnemyWorld.exit_point()` / `is_past_exit()` (t11); `BaseEnemy.squad` (t13);
  `SquadController.set_station()` / `clear_station()` / `stations()` (t13); `WaveBuilder.SpawnConfig.group(id)` and spawn key `"comms_group"` (t16);
  `SniperBrain.assault_leaves` / `assault_returns` counters (t17); `FighterConfig.low_lane_view_margin` / `low_lane_min` (t18); `CarrierConfig.assault_leave_by` (17.0 s
  from spawn, the hard cap on HOLD), `assault_hold_band` 43.5 / `assault_hold_clearance` 48 px (the hold's gap above the player) `Carrier.assault_age()`, `CarrierBrain.begin_leave()` / `is_leaving()` (t19; an Assault PANIC keeps reporting `PANIC` and moves as LEAVE).
  Deleted: `EnemyPathMover`, the 8 movement resource classes, `.move()`, `.free_after()`, `.look_in_travel_direction()`, `.look_at_angle()`,
  `EXIT_SCREEN`, `SpawnEntryResource.movement` / `exit_mode` / `exit_time` / `look_*`, `ArenaCamera.enemy_cull_rect()`, `EnemyWorld.cull_rect()` / `has_cull_rect()`, every rail fallback weapon and `rail_*` path field.
- **Squads (t13+):** `BaseEnemy.squad: SquadController` is set by `WaveManager` / `EncounterDirector` before `add_child()`. A family's brain joins the
  board only once its role policy exists (t14 / t15); a policy reads `squad_role()` only when every member shares its `comms_kind()`, else it acts solo.
  **The Support Ship reads a board, never joins it.** Roles are preferences, never permission to attack (attack tokens are Phase 16).
- **Assault channel (t16+):** a spawn line with `.group(&"id")` gets the group's `SquadComms` (one per `"<section load count>:<id>"`, the key stamped
  when the line's wave **triggers**, as `squad_key` is, so lines of different waves of one section share it), owned and flushed by `WaveManager` once per physics
  tick, set on the `Brain` child before `add_child()`; every other Assault enemy keeps `comms == null`. No Assault sensors: brain posts only.
  **A channel lives while any of its members lives**: `load_section()` never drops it (a wave spawned late in a section keeps talking in the next);
  the flush loop prunes a channel once every member is freed; the key carries the section-load count, so a later section's same id is a new channel.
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

**The arithmetic.** GUT closed Phase 14 at 233.82 s (`tests/README.md` line ≈ 1300; a **single** `verify.sh` run, not a two-run mean, so t1's own
two-run mean B replaces it in every formula below; ceiling 240 s, escalation line 237 s). This phase's
allotments (§4.1, the one table every task reads) are **core 12.6 s** (t2–t19, t22, t24, t26), **droppable 3.2 s** (t20 0.7, t21 0.7, t23 0.8,
t25 1.0) and a **1.5 s overrun pool**. Deleted rows give a credit **C** back (t3, t6, t7, t8 delete `test_enemy_path_mover.gd`, the level-2 rows, the
rail-fallback rows and the rail recomputes listed in §2.8 and §2.9).

t1 measures, interleaved, two runs before (**B**, the two-run mean on a clean `git archive HEAD` copy) and two after (**A** = B − F, F = freed). It
reads **C** from the JUnit XML of its own before runs (`scripts/gate-time.sh` writes `-gjunit_xml_file`): the summed testcase time of every row the
deletion tasks name (whole of `test_enemy_path_mover.gd`; every test in `tests/` that loads `level_2`; the rail rows of §2.8's list; the rail-lifetime
and legacy-recompute rows of §2.9's list). `before_all()` time is not counted (conservative). Expected C < 1 s. The projected close is
**A − C + spend + pool** and must be ≤ 237 s:

| Drop level | Tasks worked | F needed (B = 233.82) | General form |
|---|---|---|---|
| 0 | all | ≥ 14.12 − C s | F ≥ B − 219.70 − C |
| 1 | drop t25 (laser-column lever) | ≥ 13.12 − C s | F ≥ B − 220.70 − C |
| 2 | also drop t23 (level-1 squads) | ≥ 12.32 − C s | F ≥ B − 221.50 − C |
| 3 | also drop t21 (dreadnought follow) | ≥ 11.62 − C s | F ≥ B − 222.20 − C |
| 4 (floor) | also drop t20 (fortress follow) | ≥ 10.92 − C s | F ≥ B − 222.90 − C |

t1 picks the lowest drop level its F satisfies, records it (B, A, F, C, level) in `tests/README.md` → *Gate time* and in `DECISIONS.md` under
`### Phase 15, built in t1`, and names the dropped tasks in its report (the owner closes them on the board). **Below the floor, t1 ends
`Result: ESCALATE`** with the measured figures (B, A, F, C) and owner question 9 answered **as numbers at the measured F**, so the owner picks from options
that are known to close:
- **(a) the smallest further drop set that closes ≤ 237 s with the pool drawn**: the shortest prefix of this order whose allotments sum to at least
  `(A − C + 12.6 + 1.5) − 237`: t15 (four-family roles, 1.5 s), t14 (sniper / ram / razor roles, 1.5 s; t17 then skips the §2.15 station filter),
  t22 (ram pins, 0.4 s), then one §20 pattern — t18 + its t16 channel (1.8 s), else t19 (2.5 s), else t17 (2.0 s; t18 falls with it). Name the prefix and
  the close it gives. If even the whole order does not close, say so.
- **(b) the drop set that closes ≤ 239 s with the pool drawn**: the same order, shortest prefix for `(A − C + 12.6 + 1.5) − 239`.
- Default (owner question 9): (a). Example at Ph14 t1's 5.64 s with C = 0.5 s: the close at drop level 4 is 233.82 − 5.64 − 0.5 + 14.1
  ≈ 241.78 s, so (a) needs ≥ 4.78 s: t15 + t14 + t22 = 3.4 s is short, so t15 + t14 + t22 + t18/t16 = 5.2 s; (b) needs ≥ 2.78 s: t15 + t14 = 3.0 s.
Every row of the table closes at ≤ 237 s even with the whole pool drawn; at no pool draw it closes ≤ 235.5 s.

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
  `assault/scenes/levels/edelia/1/level_1_director.gd` today (speeds 145–185 design u/s, angles PI ± ≤ 0.32, design y 400 or 500, screen-exit mode;
  the pin reads the real values, these are for orientation only).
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
1/60 s: positions within one tick of motion (`|v| / 60` px), rotations within 1e-4 rad after the first tick **compared with
`absf(angle_difference(a, b))`, never `a − b`** (the rail writes `vel.angle() − EnemyMover.sprite_forward_angle_of(actor)` = `vel.angle() − PI/2` for these hosts, the drift `atan2(−v.x, v.y)`: equal only modulo 2π, e.g. −π vs +π
for a ship flying straight up), `contact_hit_box.damage` equal, every tick.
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
Differential row: the 9 lines, rail vs drift, as §2.5's (positions within one tick of motion, rotation within 1e-4 rad after the first tick,
**measured as `absf(angle_difference(rail, drift))`**: an ally flying straight up gets −π from the rail and +π from the drift, the same facing).

**Bonus Drone.** It stays a no-brain `BaseEnemy` (Ph11 owner choice 7: it keeps the legacy process-disable EMP freeze, which also freezes its
`AssaultDrift` child, as it froze the rail). `BonusDroneConfig.movement_speed` (dead today, 280.0) becomes live and is set to **560.0** design u/s; new
fields `life_seconds` 4.0 and `spawn_offset` (340, 30) design units (= today's ±680, 60 px). `WaveBuilder.bonus_drone()` exists or is added;
`Level1Director._spawn_bonus_drone()` builds `b.bonus_drone().at(±340, 30).drift(560, ±PI/2, 4.0)` from the config, so the drift is **LIFE_ONLY with
`max_life` 4.0** — the rail's `FREE_ON_DURATION` 4.0 s exactly, never freed by position (it spawns at x −40 / 1320, inside the world rect, and leaves it
after ≈ 1.3 s, which `LEFT_RECT` would have turned into an early free). It spawns through `WaveManager.spawn_now(spawn, -1)` — the `_spawn_ship()` path
without the wave clock, emitting `enemy_spawned(entity, -1)` as today. No `EnemyPathMover` or camera read is left in the director's bonus code.
Differential row: the 4 spawns of a run, rail vs drift: position per tick within one tick of motion, rotation within 1e-4 rad by
`absf(angle_difference())`, and the free at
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
`_rail_lifetime()`; the four pin-file `.move()` boundaries: fighter ≈ :521, drone ≈ :272, heavy ≈ :341, specialist ≈ :340); the three level-1
replay boundaries `test_level1_fighter_exit.gd::test_a_rail_driven_fighter_wave_is_rejected` (≈ :320), `test_level1_specialist_exit.gd::
test_a_rail_driven_ram_wave_is_rejected` (≈ :295), `test_level1_drone_exit.gd::test_a_rail_driven_last_wave_is_rejected` (≈ :210) — each replays a
whole wave, so their credit is real. A row not on this list that a task deletes is named in its report and is not in C.

### 2.9 EnemyPathMover and the movement resources deleted (t8)

After t3–t7 nothing spawns a rail. Delete: `assault/scenes/enemies/enemy_path_mover.gd`, the classes in `global/resources/movement/` (`MovementResource`,
`StraightMovement`, `ArcMovement`, `SineMovement`, `HoldMovement`, `SequenceMovement`, `USweepMovement`, `CurveMovement`, `PlayerFocusMovement` — keep one
only if a non-test consumer remains, none expected), `WaveBuilder` `.move()`, `.free_after()`, `.look_in_travel_direction()` (≈ `wave_builder.gd:68`) and `.look_at_angle()` (≈ :74) (they write the
deleted `look_*` fields), the movement helpers (`straight` … `player_focus`, `sequence`, `hold`), `EXIT_SCREEN`, the `LEFT` / `RIGHT` `ArcDirection` aliases, `SpawnEntryResource.movement` / `exit_mode` / `exit_time` /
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
- **The four level-1 replay files** (frozen; they name the deleted classes in code, so they stop compiling without these edits and
  `test_suite_integrity.gd` fails). Each edit removes only the rail probe; every replay, timeout, count, phase and DISENGAGE assertion stays:
  - `test_level1_fighter_exit.gd`: the `rail_fighters` branch of the section copy (≈ :148–150, `entry.movement = StraightMovement.new()`) and its
    parameter; the `has_path_mover` scans in `_on_fighter_exiting()` / `_on_ram_exiting()` (≈ :229, :242) and the `"path_mover"` key they record; the
    `assert_false(exit["path_mover"], …)` lines (≈ :308, :398) are deleted with the key (the class no longer exists, and a name-string check would itself
    trip `test_no_rails.gd`'s sweep); the kept `exit["disengage"]` assert is what proves "left under AI"; delete `test_a_rail_driven_fighter_wave_is_rejected` (≈ :320–341).
  - `test_level1_specialist_exit.gd`: the same for `_on_ship_exiting()` (≈ :212), the assert at ≈ :284, and delete `test_a_rail_driven_ram_wave_is_rejected`
    (≈ :295–333, `entry.movement = StraightMovement.new()` ≈ :313).
  - `test_level1_drone_exit.gd`: the same for its exit scan (≈ :139) and assert (≈ :202); delete `test_a_rail_driven_last_wave_is_rejected` (≈ :210–237,
    `copy.movement = StraightMovement.new()` ≈ :220).
  - `test_level1_fighter_fire_density.gd`: the exit scan (≈ :201) and assert (≈ :302) the same way; its density rows and `_LEGACY_PEAK_SHOTS_PER_S` are
    untouched.
  Each file's header comment loses the "carries an `EnemyPathMover`" rationale and says the rail can no longer be built (`test_no_rails.gd` gates it).
**Seven `.move()` / rail-wave boundaries are deleted in all** (fighter pin ≈ :521, drone pin ≈ :272, heavy pin ≈ :341, specialist pin ≈ :340, and the
three replay boundaries above). Their intent — "a rail put back is rejected" — moves into `test_no_rails.gd` (below) as its synthetic boundary cases, one
per form: a `.move(` chain, a scene-authored `EnemyPathMover` node, a `.free_after(` call and a `.look_in_travel_direction(` call.
List every edit in the report.

**Two permanent sweeps** (new `tests/integration/test_no_rails.gd`, empty allowlists):
1. **No rail API**: in every `.gd` / `.tscn` / `.tres` outside `docs/`, `addons/` and `.godot/`, with `#` comments and `##` doc lines stripped first (the
   sweep-2 method of `test_enemy_mover_single_writer.gd`), no `EnemyPathMover`, `MovementResource`, any of the 8 movement class names, `.move(` on a
   `WaveBuilder` / `SpawnConfig` chain, `.free_after(` or `EXIT_SCREEN`. The sweep's own patterns are built by concatenation (`"Enemy" + "PathMover"`), so
   its file never matches itself; no file is allowlisted. Boundary cases (the seven deleted `.move()` / rail-wave boundaries, one per form; their
   literals built by concatenation too): the matcher fed a synthetic source line `b.fighter().at(0, -400).move(b.straight(100))`, a `.tscn` text with
   `[node name="EnemyPathMover"`, a `.free_after(4.0)` line and a `.look_in_travel_direction()` line each fail. The pattern list also holds
   `look_in_travel_direction(` and `look_at_angle(`.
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

`WaveBuilder.SpawnConfig.group(id: StringName)` writes `spawn["comms_group"] = id` (`SpawnEntryResource` gains `comms_group: StringName` beside
`squad_id`, written by `WaveBuilder._config_to_entry()` and mapped by `WaveManager._entry_to_dict()`). `WaveManager` keeps `_group_comms: Dictionary`
(`"<section load count>:<id>"` → `{ "comms": SquadComms, "members": Array[WeakRef] }`), created on first use.
**The key is stamped when the line's wave triggers** (`_trigger_wave()`, beside the existing `squad_key` stamp ≈ :131–139): the spawn dictionary gets
`"comms_key"` = the current section-load count + id there, and `_spawn_ship()` / `spawn_now()` only look it up. (A `.delay()`'d spawn waits on an idle-time
timer that `load_section()` does not cancel; at a 16× replay clock one idle frame is ≈ 0.3 game s, so a key read at spawn time could put a member
triggered before a reload into the next section's channel.) Lines of **different waves of one section** with the same id share one channel (level 1's
§20 pair: the 11.0 s snipers and the 13.5 s fighter). In `_spawn_ship()` (and `spawn_now()`), before `add_child()`, an entity's `Brain` child
(`get_node_or_null("Brain")`) gets `set(&"comms", channel)` — the `EncounterDirector` seam; the `comms` setter's read floor means a later joiner reads no
history — and the entity is appended to the channel's `members`. `WaveManager._physics_process(delta)` (enabled for the manager's whole life,
independent of the `set_process()` that `load_section()` toggles for wave triggers) calls `flush(delta)` on every channel once per tick (delivery is one
tick late whichever side of the enemies the manager ticks, because posts are double-buffered).
**Channel lifetime — a channel lives while any member lives.** `load_section()` does **not** touch `_group_comms`: a grouped line spawned late in a
section keeps talking in the next (`SquadComms` delivers and resolves claims only in `flush()`, `squad_comms.gd` ≈ :118–137, so a channel dropped at
the section load would leave its brains posting into a channel nobody flushes). The flush loop prunes an entry once none of its `members` is a valid,
not-queued-for-deletion node (checked after that tick's flush), and `_exit_tree()` clears the dictionary. The section-load count in the key means the
same id in a later section opens a new channel, never the old one. (Level 1's grouped lines, t18, live inside deep_space and do not need the rule; it is
kept because it is the correct lifetime and costs nothing.) **No sensors in Assault**: the channel carries brain
posts only (`TARGET_MARKED` — a sniper posts it at LOCK entry, i.e. its shot time minus `lock_seconds` 0.5 s —, `BEGIN_ATTACK`, `REPOSITION`,
`RETREAT`); `PLAYER_BOOSTING`, `ALLY_DAMAGED`, `ALLY_DESTROYED` and `FORMATION_BROKEN` are encounter sensors and stay Open Space only.
**Opt-in only:** a line without `.group()` has `comms == null` (Ph14's gate becomes "null unless grouped"; edit that row with the reason, logged). This
phase opts in exactly one group, three lines of two deep_space waves (t18). Every reaction a family already has runs in Assault on a grouped line; its Assault-only lane or limits are each
family's own task.
Tests: a grouped pair shares one channel, an ungrouped line has none; flush once per tick (a post read next tick, never the same tick); **a pair grouped
before a `load_section()` call: a post made after the reload is delivered on the next tick and a claim made after it resolves** (the channel survived);
**a channel whose members are all freed is pruned within one tick** (`_group_comms` empty) while one with a live member is kept; the same id grouped in the
next section gets a different `SquadComms` from a still-live old one; **two waves of one section with the same id share one channel**; **a delayed spawn
whose wave triggered before a `load_section()` call joins the old channel** (its key was stamped at trigger; the reload falls between trigger and spawn); a grouped run with no reader is bit-identical to ungrouped (a sniper alone in a
group); every level-1 gate green (no level line grouped by this task). Design budget: ≤ 0.3 s.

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
5. **The break-away is the leave (§20 "leaves the visible play area").** No new phase. In Assault, BREAK_CONTACT (entered after every shot or refusal,
   posting `REPOSITION` as today) requests `break_speed` (320 px/s) toward `O` instead of `Steering.break_contact()`: `O` is the view's upper corner on the
   sniper's side of the player (`sign(actor.x − player.x)`, 0 → right), pushed `hide_depth` (new `SniperConfig` field, 80 px *(judgement)*) out on both
   axes, then clamped to at most `hide_depth` outside `inner_rect()` on each axis (so it stays inside the constraint's 120 px soft band, far from the
   450 px hard band; no constraint change, F4). `O` is re-read every tick (the view moves). `_corridor_safe()` is not applied to this leg (its outward
   direction is the point); the mover's corridor constraint still applies. **Fallback:** if the straight segment from the sniper to `O` passes within
   `assault_min_fire_range` (360 px) of the player, this break is today's `Steering.break_contact()` (no leave this cycle).
   **End of the leg:** once `break_min` (1.0 s) has elapsed **and** the hull centre is outside `view_rect().grow(hull_radius)` — counted as a leave
   (`assault_leaves += 1`) — or at `break_cap` (2.0 s, today's cap) whichever comes first. So the leave never makes a break longer than today's
   longest one. Then the return decision (rule 6).
6. **The return only when a shot still fits.** At the end of the leg, in Assault, `choose_firing_point()` (rules 1–2) picks the next point P as today.
   If the sniper is outside the view and `budget.remaining() < t_back + return_reserve` with `t_back = |P − pos| / relocate_speed` and `return_reserve`
   (new, 0.5 s *(judgement: settle + one tick of slack)*), it enters DISENGAGE now: the player saw it leave and it does not come back. Otherwise it
   RELOCATEs to P, re-entering the view across the edge near its corner — "returns from the upper-left or upper-right" (§20) — and on the first tick its
   hull centre is back inside the view `assault_returns += 1` and the entry point is recorded (`last_return_point`). `view_grace` (rule 3) counts from that
   tick, so most of it overlaps the RELOCATE travel. Why `t_back + reserve` is enough: an expiry in AIM or LOCK already waits for the shot
   (`SniperBrain` doc, "at most `aim + lock` late"), so only AIM has to start before the budget ends; the frozen deadline formula for snipers (engage +
   aim + lock + measured exit) already covers that. An early DISENGAGE from outside the view only shortens a life. Budget expiry during the leg →
   DISENGAGE as today.
7. `TARGET_MARKED` is still posted at LOCK, `REPOSITION` at BREAK_CONTACT; the leave and return post nothing new.

**The budget arithmetic (shipped `SniperConfig`, `engage_seconds` 9.0, no `.tres` override; player at the view centre; view half-extents 640 × 360).**
- **Top spawn** (deep_space 29.0 s: design (±260, −400) → 520 px aside, 800 px above the view centre, i.e. 440 px above the view top). ENTER to the nearest
  legal point (≈ bearing 60° up-left, clamped range ≈ 624 px → ≈ (−540, −312) from the player): ≈ 488 px at 260 px/s ≈ 1.9 s + braking ≈ 2.3 s; the hull
  is visible from ≈ 1.8 s, so `view_grace` ends ≈ 2.8 s; SETTLE ≈ 2.7 s; AIM 1.3 + LOCK 0.5 → **first shot ≈ 4.6 s**. Leg to `O` ≈ (−720, −440): 221 px
  ≈ 0.7 s, so the leg ends at `break_min`: **leave at ≈ 5.6 s**, remaining ≈ 3.4 s. Next point ≥ 45° away (e.g. bearing 90° at ≈ (−592, 0)): 458 px
  → `t_back` ≈ 1.8 s, + reserve 0.5 = 2.3 s ≤ 3.4 s → **returns**, re-entering through the left edge ≈ 195 px below the view top (upper third), AIM at ≈
  7.9 s < 9.0 s, **second shot ≈ 9.7 s** (expiry during AIM waits), then DISENGAGE.
- The deep_space **11.0 s** pair (design (±185, −400): 370 px aside, the same height) gives the same figures within ≈ 0.2 s: marks (LOCK entry,
  shot − `lock_seconds` 0.5) ≈ 4.1 s after spawn; t18 builds its §20 scene on it.
- **Side spawn** (design (±500, 50): ≈ 460 px outside the view's side): first shot ≈ 5.5–6.0 s, leave ≈ 6.5–7.0 s, remaining 2.0–2.5 s against a need of
  ≈ 2.3 s → **returns in some seeds, leaves for good in the others**.
- So in level 1 every sniper whose leg is legal leaves after its first shot; top-spawned ones usually come back. The previous revision's separate
  `HIDE` wait (`hide_seconds` 0.8 s on top of the break) could never fit (it needed ≈ remaining ≥ 6.7 s ≥ 1 s after a shot; at most ≈ 5.2 s was left) and
  is dropped.

**Tests** (`test_sniper.gd`, Assault harness unless said):
- **Choice rate:** with the player at the view centre and in each deadzone corner, 4 seeds × 20 choices: `choose_firing_point()` returns a point (not INF)
  in ≥ 90 % of calls, every point inside `R`, and the chosen bearings cover at least 4 of the 7 seed sectors (control: the unclamped 680 ± 80 range with
  the view filter returns INF in > 50 % — the reason for rule 2).
- **Fire in view, non-vacuous:** a panning-camera run (the `ArenaCamera` offset driven at 360 px/s, the player's cruise speed, between 0 and +380 and back,
  hand-ticked) over the level-1 spawn classes (top, bottom, side) × 4 seeds, each sniper until it is freed: **every** round fired with the hull inside
  the view, **at least one round per life** in every life, and total rounds ≥ 0.75 × the same grid's total under the old rule (control run, printed both).
- AIM never starts before 1.0 s visible; a shot during which the view pans away is withheld (and the sniper breaks contact).
- **Leave:** with the shipped budget, from the top and side spawn classes × 4 seeds (camera at rest), every life whose first leg is legal ends that leg
  with the hull outside the view (`assault_leaves ≥ 1`), and at least 6 of the 8 lives have a legal leg (print the fallback count); control: Open Space
  (no budget) never leaves the view on purpose — today's break, bit-identical (differential).
- **Return:** with the shipped budget, from the top spawn class × 4 seeds, **at least one life returns** (`assault_returns ≥ 1`), its
  `last_return_point.y < view top + view height / 3`, and it fires a second round from inside the view; control: the same run with `engage_seconds`
  6.0 on the private config copy never returns and DISENGAGEs from outside the view.
- **Named frozen gates that must stay green** (re-run, never edited): `test_sniper.gd::test_every_level1_sniper_spawn_class_aims_inside_its_budget`
  (≈ :1083; AIM reached before the budget expires from every level-1 spawn class — the (±500, 50) side spawns start ≈ 460 px outside the view and now also
  pay the 1.0 s grace) and `test_the_attack_in_budget_row_can_fail` (≈ :1112); cloud_descent's sniper deadline rows in `test_engagement_deadline.gd`;
  the specialist 2.5× gate in `test_level1_specialist_spawns.gd` (measured exits re-run through the probes); Open Space rows bit-identical.
**Pre-approved levers**, in order, each tried only if the row it serves is red:
- a **named frozen gate** or the **≥ 1 round per life** row: `view_grace` 1.0 → 0.6 s; then `assault_min_fire_range` 360 → 300 px. If a life still fires
  nothing, the task stops with `Result: ESCALATE`, naming the spawn class and seed (a sniper that never shoots is the failure this row exists for; the
  row is not weakened);
- the **leave** row (fewer than 6 of 8 legal legs): the fallback distance `assault_min_fire_range` used by rule 5 is replaced by a separate
  `hide_clearance` (new, 300 px); then `hide_depth` 80 → 48 px;
- the **return** row (no top-spawn life returns): `return_reserve` 0.5 → 0.3 s; then `view_grace` 1.0 → 0.6 s. If none returns, the task does **not**
  change the budget (owner question 4): it reports, keeps the return as a mechanism (the row asserts it with `engage_seconds` 11.0 on the private copy),
  and logs in `DECISIONS.md` that level 1 shows the leave only.
A sniper budget change is never pre-approved. Design budget: ≤ 2.0 s.

### 2.19 Fighters hold the lower corridor, on screen; the §20 sniper-and-fighter group (t18)

Uses §2.17's channel: `.group(&"id")` → spawn key `"comms_group"`, the channel key `"<section load count>:<id>"` stamped when the line's wave
**triggers**, so lines of two waves of one section with the same id share one channel; a channel lives while any member lives (`load_section()` never
drops it); `WaveManager` flushes every channel once per physics tick, so a post is read one tick later. Uses §2.18's sniper rules: the in-view fire rect,
`view_grace` 1.0 s, the Assault BREAK_CONTACT leg out past the view's upper corner counted in `SniperBrain.assault_leaves`, the budget-gated return
counted in `assault_returns`. A sniper posts `TARGET_MARKED` at **LOCK entry** (`sniper_brain.gd` ≈ :770), i.e. its shot time minus `lock_seconds` 0.5 s;
the message's `position` is the lock point and its `direction` sniper → lock point.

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

**Near side in Assault (new).** A solo's claim side today is `_mark_line_side()` (≈ :1009): the side of the marker's line it is on. For a fighter left
of the player and a mark from either upper corner that is +1, **the far side**: for the 13.5 s fighter below at ≈ (−610, −110) from the player,
`along.cross(rel)` is ≈ +204 for a line from the upper-left (0.87, 0.5) and ≈ +396 from the upper-right (−0.87, 0.5), a ≈ 1 100 px lead-in that never
fits a 6 s budget (round-4 review). In Assault (`_corridor().has_area()`), a fighter that claims **without a role-required side** (a solo, or a squad LEAD
with no flank mate) asks for **its own side of the player** instead: −1 when `heading_ref(target).rotated(PI / 2).dot(pos − target.position) < 0`, else +1
— the side `_kind_for()` already gives a solo — so the granted pass starts lower-left for a fighter on the left and lower-right on the right. Role-required
claims (a squad FLANK, a LEAD opposite its one flank mate) and Open Space are unchanged (differential rows).

**Level 1 placement.** deep_space (a 30.0 s DURATION section): `.group(&"s20")` on the 11.0 s wave's two snipers (`.at(−185, −400)` and
`.at(185, −400).delay(0.3)`, `level_1_director.gd` ≈ :430–431) and on the 13.5 s wave's fighter (`.at(−500, 30)`, ≈ :443); not on the 11.0 s drone or
missile corvette. Trigger, offset and delay unchanged. **The 29.0 s wave is not grouped** (revision 4's default, round-4 review N1): its fighter spawns at
29.3 s with `engage_seconds` 6.0 counted from spawn (`fighter_brain.gd` ≈ :403, :543, DISENGAGE ≈ 35.3 s), latches its first pass ≈ 32.0 s, and the
snipers' first mark comes ≈ 33.1 s, so a grant could shape only pass 2, which needs EXTEND ≥ 0.6 s + TURN + a new lead-in + a run and is refused by
`run_budget_slack()`. (Both the 11.0 s and the 29.0 s pairs are top spawns; the difference is the fighter's timing.)

**The fighter-side timeline (estimates; the replay prints the measured ones).** Coordinates from the player. The replay's stub sits 250 px below the
camera centre (`level1_slice_replay.gd` `PLAYER_OFFSET`), so the camera settles with the player 30 px into the lower deadzone (view centre 30 px above
the player, view bottom 330 px below it).
- **Snipers:** spawn 11.0 s and 11.3 s, ≈ 370 px aside and ≈ 830 px above the player. ENTER ≈ 2.3 s, hull visible from ≈ 1.8 s, `view_grace` over ≈ 2.8 s,
  AIM 1.3 s → LOCK entry ≈ 4.1 s after spawn: **marks ≈ 15.1 s and ≈ 15.4 s** (first shots 0.5 s later).
- **Fighter:** spawns 13.5 s at ≈ (−1000, +30), 360 px outside the view's left edge, nose down (rotation 0, `sprite_forward_angle` PI/2), solo; budget 6.0 s
  → DISENGAGE ≈ 19.5 s. Unmarked, its first pass is FLANK_LEFT on the ahead lane: S0 ≈ (−480, −160), run heading +x; the Dubins lead-in from a nose-down
  start (turn radius 300 / 1.8 × 1.1 ≈ 183 px) is ≈ 800–900 px → **unmarked first latch ≈ 16.4–16.7 s**. The APPROACH deadline is set from that first
  plan (path time + `reposition_max` 3.0 s ≈ 19.4 s) and a re-plan does not reset it.
- **Grant:** the fighter reads the 15.1 s mark one tick later and claims; the claim resolves at that tick's flush and is read the next: **≈ 15.15 s**
  (≈ 15.45 s if the right sniper marks first), 1.0–1.5 s before the unmarked latch. The pass is not latched (`_derive_pass()` re-derives it every
  APPROACH tick), so the grant reshapes **pass 1**.
- **Granted lower pass** (near side −1 → FLANK_LEFT): `lane` = 160 + 2 × 100 = 360 (a solo's outer lane); `lane_low` = 330 − 48 − hull 28 = **254 px** →
  S1 ≈ (−480, +254), run heading +x. At the grant the fighter is ≈ 450–540 px along its lead-in, round (−800, +150) heading roughly east, ≈ 300–400 px
  from S1 → **latch ≈ 16.3–16.8 s**.
- **Budget at the latch:** `run_budget_slack()` needs `remaining ≥ 480 / 300 + BUDGET_RUN_MARGIN 0.25 = 1.85 s`, i.e. a latch by ≈ 17.65 s: **margin
  ≈ 0.85–1.35 s**. Closest approach ≈ 17.9–18.4 s. Fire: an aimed burst opens on RUN_IN once the player is within `fire_range` 520 (≈ 543 at S1, so
  ≈ 0.1 s in), telegraph 0.3 s, 3–5 rounds; the hull is then at view x ≈ 160–400, inside the view.
- The two comparisons that decide it: **grant before the unmarked latch** (≈ 15.15–15.45 s vs ≈ 16.4–16.7 s) and **lower latch by ≈ 17.65 s**.

**Tests.** Hand-ticked Assault rows: a mark grant gives a lower-lane pass on the granted side (S below the player, `pass_lane.y > 0`); **the near-side
claim**: a solo left of the player claims −1 for a mark line from either upper corner, one right of the player +1 (controls: Open Space and a role-required
squad FLANK keep today's side); a solo's outer lane with the player at the view centre and 30 px into the lower deadzone: the whole run segment inside the
view, **≥ 1 round fired and zero from outside it**; the fallback to the ahead lane near the corridor bottom; a comms-null control on today's lane.
**Replay row** `tests/integration/test_assault_sniper_fighters.gd` (`level1_slice_replay.gd` unedited, rule-1 clock 16×): `slice_waves(deep_space,
10.0, 21.5)` **filtered to the three grouped lines** (a stated simplification: the other ships of those waves share no channel, and with a hurtbox-less
stub nothing dies, so nothing else can reach the channel or leave a wreck in a line of sight), run until the three are freed (≈ 13 s of slice). It prints
the timeline (spawns, each mark post, the grant, the first latch with its kind and lane, the budget end, each round with the hull's in-view flag) and
asserts: **≥ 1 `TARGET_MARKED` posted before the fighter's first latch**; **the first latch is a mark-granted flank on the lower lane**
(`reactions_flown ≥ 1`, `reaction_flown_kind` FLANK_LEFT or FLANK_RIGHT, `pass_lane.y > 0` at the latch); **≥ 1 fighter round on that pass, every one
with the hull inside the view**; **every sniper round fired from inside the view and ≥ 1 fired**; **≥ 1 sniper leave** (`assault_leaves` summed over the
two snipers), returns printed (asserted only by §2.18's own return row). Control: the same slice with `comms_group` stripped from the copies — the
fighter's first latch is on today's ahead lane (`pass_lane.y < 0`). Every level-1 fighter density (shots ≤ 1.25×), deadline and pin row green (the pins
compare trigger / offset / delay / formation; `comms_group` is not a pinned column).
**No pre-approved lever.** If the replay misses one of the first two asserts (the latch comes before the grant, or the lower run is refused by the
budget), the task stops with `Result: ESCALATE` and the printed timeline; the owner then chooses a per-line `engage_seconds` override on the grouped
fighter (the fighter density gates re-run), another placement, or the mechanism with its hand-ticked rows only. No frozen number or level timing is
changed to make it pass. Design budget: ≤ 1.5 s.

### 2.20 Carrier: enter, hold at the top of the view with room underneath, leave (t19)

**Changes a recorded decision** (Ph10 t6: Assault CROSS, "no budget, no DISENGAGE"). Owner choice 5. Open Space unchanged. §20: "carrier enters
vertically, player can move laterally around it, carrier remains partially inside the corridor rather than simply crossing the screen".

**Phases** (appended to `CarrierBrain.Phase`; `CROSS` stays in the enum, unused in Assault). Every new tuning number is a `CarrierConfig` field (flat
`.tres`, `test_config_instance_isolation.gd`):
- **ENTER_VIEW** — today's descent: `assault_cross_speed` 90 px/s straight down with the sway, until the hull centre reaches `hold_y` from above (a hull
  spawned at or below `hold_y` enters HOLD on its first tick).
- **HOLD** — the hold is placed by **clearance above the player**, not by a fraction of the view:
  `hold_y = view.get_center().y − assault_hold_band − assault_hold_clearance − body_half_height` (hull 176 × 280, `body_half_height` 140), with
  `view = EnemyWorld.view_rect()` read every tick.
  - `assault_hold_band` 43.5 px: the player's reach above the view centre — `ArenaCamera.deadzone_half_size.y` 30 (the camera keeps the player within
    ±30 px of the view's vertical centre except at a `V_LIMIT`, `arena_camera.gd` ≈ :58–62, :131–145) + the player hurtbox radius 13.5
    (`player_fighter.tscn` `HurtBox` circle r 5 × scale 2.7; its +1 px offset lowers it, ignored on the safe side). An invariant row reads both from the
    real scenes and fails if either grows past the field.
  - `assault_hold_clearance` 48 px *(judgement)*: the gap between the hull's bottom edge (= its contact box's bottom) and the top of that band.
  - At the resting camera: view centre y 360 → `hold_y` = 360 − 43.5 − 48 − 140 = **128.5**; the hull spans view y −11.5 … 268.5, so its stern and engines sit
    11.5 px above the view top (the carrier is drawn nose-down, bow at +116, `carrier.tscn` ≈ :143; partly in view, partly in the corridor above it), and the highest the player's hurtbox reaches while the camera can follow is
    view y 316.5: a 48 px gap. The player can fly the whole width of the view **under** the carrier and round its sides without a contact hit
    (contact 15 damage + ARMOR shove, `carrier.gd` ≈ :34). Only with the camera pinned at its upper `V_LIMIT` can the player fly above the deadzone and
    into the hull — flying into a ship, as with any enemy. The 48 px gap holds **at rest**: a player climbing at 360 px/s sits ≈ 60 px above the view
    centre (deadzone 30 + follow lag 30) while the hold climbs at ≤ 110 px/s, so a player who climbs past the hull's side and stops above its bottom edge
    can be touched by the hull rising back to its hold. Documented, not guarded (the round-4 review's first option): it is a player flying into a ship's path.
  - **Collision-safe, not fire-safe.** A player under the hold is ≈ 231.5 px from the hull centre: inside `pulse_trigger_range` 340 (the anti-approach
    ring, 14 damage, every `pulse_cooldown` 5 s, ≈ 4 per stay against ≈ 2 in today's crossing) and the bow `HEAVY_CANNON`'s 70° arc, which points straight
    down for the whole hold. That is the intended pressure on a hull-hugger (§20: "the player can move laterally around it"); "pass underneath" means
    without a contact hit. The ring is not switched off in HOLD (owner question 5).
  - `vy = clamp((hold_y − y) × assault_hold_gain, −assault_max_speed, assault_max_speed)` (new `assault_hold_gain` 2.0 /s *(judgement)*;
    `assault_max_speed` 110 px/s, so a camera pan never drags the hull faster; the Assault mover's acceleration / braking stay 0 = immediate, as in CROSS
    today, so there is no overshoot); the x sway exactly as today (leash ±30 px round the spawn x, keep the player in a live battery's arc).
  - HOLD ends after `assault_hold_seconds` (new, 12.0 s *(judgement)*) **or** when the leave cap below fires, whichever is first.
- **LEAVE** — straight down at `assault_max_speed` 110 px/s until the root's existing free (hull top edge below the projectile world rect's bottom,
  y 1164). An EMP during LEAVE commits `mover.boost(DOWN, assault_max_speed, window)` (today's `_boost_through_emp()` with the phase's speed: 90 in
  ENTER_VIEW, 110 in LEAVE; during HOLD a zero-speed boost, the hull holds).
- PANIC in Assault (core exposed) applies its weapon factors as today and **moves as LEAVE at once while its phase stays `PANIC`** (`tick()` re-enters
  PANIC on every tick whose phase is not PANIC, `carrier_brain.gd` ≈ :116–117, so a separate LEAVE phase would flip with it every tick, and the
  pulse-factor check ≈ :528 with it). The Assault motion branch reads `is_leaving()` (= phase LEAVE, or phase PANIC in Assault); `begin_leave()` in PANIC
  only sets the leaving flag. A panicking carrier's life is no longer than a LEAVE from the same height, so the bound below holds. Hangars, weapons and "nothing fires with the hull centre
  outside the view" are unchanged (the hull centre at view y 128.5 is inside the view).

**The life is bounded by construction, not by the camera.** The hold height follows the camera, so an adversarial player can stretch ENTER_VIEW (spawn
at the highest view, then fly low) and the LEAVE distance (pan back up so the hull holds at the highest `hold_y`). So:
- `Carrier._physics_process` (the root, beside the free check; it runs through an EMP window because only the brain tick is skipped) advances
  `_assault_age += delta` from the first Assault tick (`Carrier.assault_age()` reads it), and once `_assault_age ≥ assault_leave_by` (new, **17.0 s**
  *(derived below)*) calls `CarrierBrain.begin_leave()` — idempotent, which enters LEAVE from any phase (or, inside an EMP window, commits the LEAVE boost
  so the hull already moves down at 110 px/s). An EMP chain therefore never lengthens the life.
- **Worst life**, every camera path: LEAVE starts no later than `assault_leave_by`, and at that moment the hull centre is no higher than the highest
  possible `hold_y` minus the 8 px hold tolerance. The highest view centre is at the camera's −380 limit with shake (`ArenaCamera.V_LIMIT` 380,
  `camera_shake.gd::_MAX_OFFSET` 8): 360 − 380 − 8 = −28, so `y_hold_min = −28 − 43.5 − 48 − 140 − 8 = −267.5`. (ENTER_VIEW only ever descends from
  the spawn and HOLD tracks `hold_y` without overshoot, so the hull is never higher than that once it has reached its hold; a hull still in ENTER_VIEW at
  17.0 s is far lower.) LEAVE then covers `1164 + 140 + 267.5 = 1571.5 px` at 110 px/s = 14.29 s. **Worst life = 17.0 + 14.29 + 2 ticks ≈ 31.32 s.**
  (The round-3 review's "it only shrinks" holds for ENTER, not for LEAVE: the hold is now 87.5 px higher than revision 3's 30 % rule, so the bound grows
  by 0.80 s from 30.53 s and is re-checked below.)
- `tests/helpers/level1_carrier_timeline.gd::worst_life(design_y, cfg)` (signature unchanged; a sanctioned edit of the helper's formula, not of a frozen
  number) becomes exactly that bound: `TICK_SLACK + cfg.assault_leave_by + (world.end.y + body_half_height() − y_hold_min) / cfg.assault_max_speed`, with
  `y_hold_min = world.get_center().y − ArenaCamera.V_LIMIT − _CAMERA_SHAKE._MAX_OFFSET − cfg.assault_hold_band − cfg.assault_hold_clearance −
  body_half_height() − HOLD_TOLERANCE` (8 px, a helper constant matching the test tolerance). Its doc comment is rewritten for the hold.
  `launch_windows()` and every other caller read it unchanged.
- New `level1_carrier_timeline.gd::high_view_life(design_y, cfg)`: the life of a carrier spawned with the camera resting at its −380 limit (no shake, no
  EMP, no PANIC, no pan): spawn y = `world.get_center().y − V_LIMIT + design_y × WORLD_SCALE`, `hold_hi = world.get_center().y − V_LIMIT − band −
  clearance − body_half_height()`, `ENTER = (hold_hi − spawn) / assault_cross_speed`, `HOLD = min(assault_hold_seconds, assault_leave_by − ENTER)`,
  `LEAVE = (world.end.y + body_half_height() − hold_hi) / assault_max_speed`. For level 1's design y −260: spawn −540, `hold_hi` −251.5, 3.21 + 12.0 +
  14.14 ≈ **29.35 s**. It is the floor of the lit replay's lived band (below).

**Level 1 against the laser columns.** planet_approach's carrier spawns at 65.0 s (`.at(55, -260)`, world x 750, parts sweeping x 620–880) in a 110 s
DURATION section. `test_level1_heavy_spawns.gd::_carrier_column_conflicts()` (frozen, unedited) opens each column's window at the column's **spawn** time
(`row["time"]`), not when it turns lethal. The 98.0 s set holds column x 850, inside the sweep, so the acceptance is:
**`65.0 + worst_life() < 98.0`**, i.e. worst life < 33.0 s. At 17.0 s the bound is 31.32 s → gone by ≈ 96.32 s, a 1.68 s margin; `assault_leave_by`
may be at most ≈ 18.68 s. The 78.0 s set (150, 550, 950) is crossed exactly as today (same x sweep) and passes as today. The carrier is also gone long
before planet_approach ends at 110 s (cloud_descent is `ENEMIES_CLEARED`; a live carrier would hold it). At the resting camera the hull spawns at
y ≈ −160, reaches `hold_y` 128.5 in ≈ 3.2 s, holds 12 s and leaves in ≈ 10.7 s (life ≈ 25.9 s), so the cap only bites on an adversarial camera.
`test_level1_drone_spawns.gd`'s C3 gate reads the carrier's swarm-drone windows through `launch_windows()`, whose `latest` grows from spawn + 20.61 s to
spawn + 31.32 s; the round-3 reviewer ran it green at 30.53 s (planet_approach all-drones peak 13 of 15, attack-capable 9 of 12). t19 re-runs it at the
shipped value; if red, the first lever below applies (15.0 s gives 29.32 s).

**Frozen-file edits sanctioned for this task (by name; nothing else in these files changes):**
1. `test_level1_heavy_spawns.gd::_carrier_run()` (≈ :1196–1201) records `rec["anchor"]` and `rec["max_sway"]` in **every** Assault phase
   (`ENTER_VIEW`, `HOLD`, `LEAVE`), not only `Phase.CROSS`; `test_no_carrier_part_dies_under_a_lit_laser` (≈ :1236–1239) replaces the lived band
   `[life − 0.5, life + TICK]` by `[CarrierTimeline.high_view_life() − 0.5, worst_life() + TICK]` with the message "it held from the highest view";
   `run["life"]` stays `worst_life()` wherever else it is read. The anchor, sway, clearance, death and ray-edge asserts are unedited. The replay now runs
   ≈ 29.4 s of game time instead of ≈ 22.6 s (≈ +0.9 s GUT, inside this task's allotment).
2. `test_enemy_dual_mode.gd::test_carrier_screens_in_open_space_and_crosses_in_assault` (≈ :1494–1497): the Assault branch expects
   `Phase.ENTER_VIEW` (message "assault: entering"); its 90 px in 1 s and 0 avoidance asserts stand (the spawn at y −140 is 268.5 px above its hold);
   the doc comment says ENTER_VIEW; the test name may stay.
3. `test_carrier.gd`, the rows whose subject is the CROSS motion: `test_the_config_the_builder_and_the_phase_order` (the new fields and the appended
   phases join its expected lists; nothing removed); `test_the_assault_crossing_holds_90_px_s_through_everything` (≈ :705–760: the carriers spawn high
   enough to stay in ENTER_VIEW for every tick of the row, and the expected phase `CROSS` becomes `ENTER_VIEW`; the panicking car, k = 3 "panic then no
   engine", keeps expecting phase `PANIC` and, from the tick its PANIC begins, `assault_max_speed` 110 ± 1 px/s instead of 90 ± 1: its PANIC moves as
   LEAVE); `test_the_sway_stays_on_its_leash_and_
   is_capped_by_the_engines` (≈ :762–812: the "whole crossing" loop's 1500-tick cap becomes `ceil(worst_life() × 60) + 60`, the resting life being
   ≈ 25.9 s); `test_it_frees_below_the_projectile_rect_even_inside_an_emp` (≈ :818–850: each carrier calls `begin_leave()` before its first tick and
   `y0` uses `assault_max_speed` instead of `assault_cross_speed`). Any other Assault row of `test_carrier.gd` that goes red only because the carrier now
   holds instead of crossing may be edited the same way and is listed in the report; no Open Space row is edited.
4. `tests/helpers/level1_carrier_timeline.gd`: `worst_life()` (formula and doc) and the new `high_view_life()`; header comment rewritten.

**Tests** (`test_carrier.gd`, Assault, hand-ticked unless stated):
- **invariant:** `assault_hold_band ≥ ArenaCamera deadzone_half_size.y + the player hurtbox radius × scale`, both read from the real
  `arena_camera.gd` default and `player_fighter.tscn` (`PackedScene.get_state()` or one instance), so a retune of either fails here first;
- **no contact under the held carrier** (real physics, 8× clock, the carrier spawned at `hold_y` so it enters HOLD on its first tick, ≈ 2 s of HOLD at
  the resting camera): two probes, each a bare `Area2D` on layer 128 with mask 256 and the player's circle (r 13.5), at x = the carrier's spawn x, one at
  the top of the band (view y 330) and one at the view centre (view y 360), held there for the whole window, record every `area_entered` area.
  **Attribution by identity:** a contact hit is an entered area that *is* the carrier's `ContactHitBox` (`area == carrier.contact_hit_box`), so battery
  rounds, the bow shell and the ring (a direct `EnergyHitScan` emit, no area) can never be miscounted as contact. Assert **zero** contact entries;
  **control:** the same with `assault_hold_clearance` −120 on the private config copy (the hull bottom then at view y 436.5, covering both probes) records
  ≥ 1 contact entry on each probe;
- a panning row — the `ArenaCamera` offset driven down 380 px at 360 px/s (the player's cruise speed, `assault/scenes/player/states/move_state.gd`)
  during HOLD, then held: **the hull's bottom edge never rises more than 16 px above the view top** (the hold sits high, so a full-speed 380 px pan
  can lift the hull out for a moment: ≈ 4 px with the gain-2.0 lag), the hull centre is back inside the view within `380 / assault_max_speed + 0.5` s
  (≈ 3.95 s; ≈ 2.3 s expected) of the pan's start and at `hold_y` ± 8 px within 5.0 s, then stays there;
- **life row A, the long entry:** spawn at the highest view (offset −380), then the offset driven to +380 at 360 px/s at once: ENTER_VIEW lasts until the
  hull reaches the lowest hold (`hold_y` 508.5, ≈ 1048.5 px at 90 px/s ≈ 11.65 s); assert LEAVE starts at `assault_leave_by` ± one tick (the cap, not
  `assault_hold_seconds`, ends this HOLD) and the life (spawn to free, ≈ 24.2 s) is ≤ `worst_life()`;
- **life row B, the top hold at the cap:** spawn at the resting view with `assault_hold_seconds` 1e6 on the private copy (so only the cap ends HOLD);
  at age `assault_leave_by − 7.5` s (9.5 s) the offset is driven to −380 at 360 px/s (the hull climbs 380 px at ≤ 110 px/s, ≈ 3.5 s, settled well
  before 17.0 s), and an EMP window spans `assault_leave_by`; assert LEAVE started at `assault_leave_by` ± one tick and
  **`worst_life() − 0.5 ≤ life ≤ worst_life()`** (≈ 31.15 s against 31.32 s, the bound approached, not just respected); **no-cap control:** the same with
  `assault_leave_by` 1e6 is still alive at `worst_life() + 1.0` s (the cap is what bounds it);
- an EMP chain during HOLD does not lengthen the life; a PANIC during HOLD moves the hull down at 110 px/s on the next tick while `phase` reads `PANIC`
  on every tick (no flip) and the pulse cooldown factor stays applied; it leaves after the hold and is freed below the rect; the sway keeps a moving
  player in a battery arc as today; Open Space rows bit-identical;
- level 1: `_carrier_column_conflicts()` re-run reading the new `worst_life()`; a new row asserting `65.0 + worst_life() < 98.0` with the 98.0 s set read
  from `Level1Director.laser_column_schedule()` (not typed); the lit replay as edited above; the spill-over row "never alive at planet_approach's end";
  the `EXPECTED_PH10_CARRIER` pin green; the C3 drone gate green.
**Pre-approved levers, in order** (only if one of the rows above or a frozen level-1 gate goes red): `assault_leave_by` 17.0 → 15.0 → 13.0 s; then
`assault_hold_clearance` 48 → 32 px (lowers the hold 16 px, shortening LEAVE; the no-contact row must stay green). Design budget:
≤ 2.5 s (§4.1; revision 4's 2.0 s undercounted: the round-4 reviewer measured ≈ 130–170 µs per carrier tick).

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
board). Trigger, offset and delay never change. The deep_space 11.0 s pair is also t18's `.group(&"s20")`: its squad roles shift the sniper stations,
 so `test_assault_sniper_fighters.gd` is one of the gates kept green. Run every level-1 gate; **drop the key from any wave that turns a frozen gate red** and list it in the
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
6. **t9** spawn placement through the provider (after t8: one `_spawn_ship()` edit at a time); **t10** pool container (after t8 and t9, which also edit
   `wave_manager.gd`); **t11** shared exit + camera-despawn sweep (after t8); **t12** lifetime sweep (after t1).
7. **t13** squads on `BaseEnemy` (after t1); **t14** roles (after t13, t7, t11, and t6, which edits the same sniper files); **t15** roles (after t13,
   t7, t11). t11 folds the exit code of the sniper, fighter, ram, razor, bomber, corvette and support brains, so every task that grows those brains
   (t14, t15, t17, t18) lands after the fold.
8. **t16** Assault channel (after t9 and t10: `wave_manager.gd`); **t17** sniper view rules, leave and return (after t6, t11, t14: same sniper files and
   firing-point filter); **t18** fighter lower lane + the §20 wave (after t6, t11, t16, t17).
9. **t19** carrier hold (after t9: both edit `carrier.gd`); **t20** fortress, **t21** dreadnought (after t9); **t22** ram pins (after t14 and t7, which edit `test_ram_corvette.gd` too).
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
| t17 | 2.0 s | core | panning grid 3 classes × 4 seeds × 2 (control) ≈ 24 lives; leave / return rows ≈ 16 resting-camera lives (≈ 9 600 ship-ticks); ≈ 30 000 ship-ticks in all |
| t18 | 1.5 s | core | one ≈ 11 s three-ship slice (the grouped lines only) twice at 16× + hand-ticked rows |
| t19 | 2.5 s | core | panning hold, two adversarial-camera lives + no-cap control (≈ 5 300 ship-ticks), the CROSS rows rewritten to run to the free (≈ 3 100), the no-contact row and its control (real physics, spawned at `hold_y`, ≈ 2 × 2 s at 8×), the frozen lit replay now ≈ 29.4 s of game time (≈ +0.9 s, measured by the round-3 reviewer), column conflicts; the round-4 reviewer measured the carrier at ≈ 130–170 µs per tick (≈ 2.9 s for revision 4's rows), so 2.5 s with the shorter no-contact rows |
| t20 | 0.7 s | droppable (level 4) | |
| t21 | 0.7 s | droppable (level 3) | |
| t22 | 0.4 s | core | |
| t23 | 0.8 s | droppable (level 2) | |
| t24 | 0 | core | |
| t25 | 1.0 s | droppable (level 1) | |
| t26 | 0 | core | |

**Core 12.6 s, droppable 3.2 s, pool 1.5 s.** Closing figure at drop level L: `A − C + 12.6 + (droppables kept) + pool drawn ≤ 237 s` by §2.2's
construction. A task over its allotment draws on the pool up to 1.5× its allotment; beyond that, or if the suite's two-run mean passes 237 s, it stops and
reports. Each task records its before / after pair and any pool draw in `tests/README.md` → *Gate time* (Ph15 table, the Ph14 layout).

### 4.2 Cross-cutting gates every task keeps green

`test_enemy_mover_single_writer.gd`, `test_config_instance_isolation.gd`, `test_enemy_contact_damage.gd`, `test_contact_hitbox_geometry.gd`,
`test_enemy_hurtbox_geometry.gd`, `test_entity_sprite_transparency.gd`, `test_signal_emit_arity.gd`, `test_resource_uid_integrity.gd`,
`test_project_load_integrity.gd`, `test_suite_integrity.gd`, every `test_level1_*` file (edited only as §2.7 / §2.9 / §2.20 sanction), `test_engagement_deadline.gd`,
`test_sector_hub_patrol.gd`, `test_emergent_strike_group.gd`, `test_enemy_dual_mode.gd`, `test_boss_reinforcements.gd`, and `scripts/check-test-leaks.sh`
clean. After t8: `test_no_rails.gd`; after t11: `test_assault_no_camera_despawn.gd`; after t12: `test_enemy_projectile_lifetime_sweep.gd`.

## 5. Risks

1. **Gate time** (largest): t1 must free ≈ 11 s for the core work and the last gate-room task found 5.64 s. Mitigation: the drop table (§2.2) closes at
   every level under 237 s with the pool drawn; below the floor t1 escalates with the smallest further drop set that closes at the
   measured F (question 9, §2.2); the baseline is re-measured as a two-run mean (233.82 s was one run); allotments are tied to ship-tick design
   budgets.
2. **Longer Assault lives move the level gates** (carrier hold, sniper grace / return, roles that wait). Mitigation: every new behaviour is budget-gated
   or bounded; measured exits through the memoised probes; named pre-approved levers per task; a red gate with no lever → ESCALATE. The carrier's life
   is capped by construction (`assault_leave_by` 17.0 s from spawn, worst life 31.32 s on any camera path) against the gate's real window
   (`65.0 + worst_life() < 98.0`, the 98.0 s column set's spawn); the sniper's leave never lengthens a break past today's `break_cap` and its return
   runs only when AIM can still start inside the 9 s budget.
3. **The Assault channel turns reactions on** for every family on a grouped line. Mitigation: opt-in per line, one group of three lines this phase. A
   channel lives while any member lives, across a section load; its key is stamped at wave trigger; t16 pins the reload, prune and delayed-spawn rows.
   **The §20 scene in level 1 rests on a timing estimate** (§2.19: the grant ≈ 1.0–1.5 s before the fighter's unmarked first latch, the lower latch
   ≈ 0.85–1.35 s inside its budget); the replay prints the measured timeline and a miss is an ESCALATE, never a quiet retune.
4. **Asteroid bit-identity** if unfrozen `AsteroidBase` physics changes a rock: the differential row decides; lever in §2.5 for both asteroid classes.
5. **Deleting rails deletes tests and edits frozen files**: every deletion and every frozen-file edit is listed by name (§2.7, §2.8, §2.9, §2.19's helper opt-in, §2.20's carrier rows)
   and in the task report; nothing that pins non-rail behaviour goes; `_LEGACY_PEAK_*` literals never change.
6. **Sniper firing points:** clamping the range to the view changes the Ph4 geometry; the choice-rate row (≥ 90 %) and the shots-per-life floor guard
   against a sniper that silently stops shooting.
7. **Two recorded decisions change** (Ph4 sniper rect / break, Ph10 carrier CROSS): logged in `DECISIONS.md` with the §20 reason.
8. **Fortress / dreadnought follow** could crowd a low-flying player: lever `assault_follow_max`.
9. **Nothing is play-tested**: whether the sniper's corner leave and return read, whether the held carrier feels like an arena (and whether 48 px under it reads as room to pass), whether low-lane fighters are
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
| R5 | §20 Sniper + Fighters | t16, t17, t18 (leave after every legal shot; return when the 9 s budget leaves room: usually top spawns, §2.18 arithmetic; the fighter's lower-corner pass shown in level 1 by the deep_space 11.0 s snipers + 13.5 s fighter, §2.19) |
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
4. Sniper fires only from inside the view at a view-bounded range and breaks away past the view's upper corner after a shot (changes Ph4)? **Default:
   yes** (t17). Returns only when AIM still fits the shipped 9 s budget, vs a longer Assault sniper budget so it always returns (needs the cloud_descent
   deadline rows re-run, may fail them)? **Default: only when it fits; budget unchanged.**
5. Carrier ENTER → HOLD → LEAVE (changes Ph10 CROSS); its anti-approach ring keeps firing at a player under the hold (≈ 4 pulses per stay, ≈ 2 today);
   Fortress / Dreadnought follow the vertical pan? **Default: yes, keep the ring, yes** (t19, t20, t21).
6. Assault channel opt-in per line, one group this phase (deep_space 11.0 s snipers + 13.5 s fighter)? **Default: yes** (t16, t18).
7. Level-1 sniper pairs and ram groups get squad keys where the gates stay green? **Default: yes** (t23).
8. Move `base_enemy.gd` to `global/entities/`? **Default: yes** (t24).
9. Below t1's floor: t1 escalates with (a) the smallest prefix of [t15, t14, t22, t18 + t16, t19, t17] that closes ≤ 237 s and (b) the one that closes
   ≤ 239 s, both computed at the measured F (§2.2). **Default: (a).**
10. New Assault placements and the Dreadnought placement? **Default: none this phase** (§6).

## 9. Response to feedback

**Round 1** — review of 2026-12-15 (`4-review.md`, CHANGES_REQUESTED). Each finding, and what changed:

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
| 12 | Carrier vs the 98.0 s laser set | Revision 2: acceptance "worst life ≤ 35.0 s". **Superseded in revision 3** (round 2, N3): life capped by `assault_leave_by`, acceptance `65.0 + worst_life() < 98.0`. |
| 13 | Lifetime sweep universe undefined; inherited scenes | §2.13: universe = three directories; every `class_name` under `projectiles/` classified into four sets (player-owned listed); instanced bases walked; non-vacuity counts. |
| 14 | No-rails sweep matches comments and itself | §2.9: comments stripped, patterns built by concatenation, scope stated, empty allowlist holds. |
| 15 | Small asteroids get unfrozen physics | §2.5: `SmallAsteroid` loses `drift_velocity` and the `move_and_slide()` fallback; the lever covers both asteroid classes; the differential also compares contact damage. |
| 16 | "Exactly" on float32 | §2.10: within 1e-3 px, a non-integer offset (37.3, −211.7), and a provider-method fallback. |
| 17 | t20 too big for medium | split: t20 Space Fortress (§2.21), t21 Dreadnought (§2.22), each medium and droppable. |
| 18 | Sniper REAR unspecified | §2.15: REAR acts as a FLANK (filters against every mate's station); a four-sniper row. Ram / Razor REAR: the side / direction with fewer mates. |
| 19 | Bonus-drone pin has no data | §2.3: literals frozen as constants; schedule read from `_build_schedules()` by method name; a read-back row spawns one per side. |

Task keys changed with the split: old t21 → t22 (ram pins), t22 → t23 (level-1 squads), t23 → t24 (`BaseEnemy` move), t24 → t25 (laser columns),
t25 → t26 (docs).

**Round 2** (`4-review.md` → Round 2, CHANGES_REQUESTED: 3 blocking, 7 minor; then the owner's CHANGES_REQUESTED with no further text, so the defaults
below were taken and are put to the owner as question 4's second half and question 9):

| # | Finding | Change |
|---|---|---|
| N1 | Sniper HIDE can never fit the 9 s Assault budget (needs `t_out + 6.72 s` ≥ 1 s after a shot; ≤ 5.2 s left) | Reviewer's option (a). §2.18 rules 5–6: no `HIDE` phase and no `hide_seconds` wait; the Assault BREAK_CONTACT leg itself goes out past the view's upper corner on the sniper's side (`hide_depth` 80 px), ending at `break_min` once outside the view or at today's `break_cap`, so a break is never longer than today; the return runs only when `budget.remaining() ≥ t_back + return_reserve` (AIM must merely start before expiry, which the existing expiry rule and the frozen deadline formula already cover), else DISENGAGE from outside the view. The budget arithmetic is written out (top spawn: leave ≈ 5.6 s, return, second shot; side spawn: return in some seeds). New rows: leave in every legal life (≥ 6 of 8), ≥ 1 top-spawn return with a second in-view round, controls. t18's replay now **asserts** ≥ 1 leave in the 29.0 s wave. Option (b), a longer budget, is owner question 4's alternative, not the default. |
| N2 | Four frozen level-1 replay files call the deleted classes; seven boundaries, not three | §2.9 sanctions the edits to `test_level1_fighter_exit.gd`, `test_level1_specialist_exit.gd`, `test_level1_drone_exit.gd`, `test_level1_fighter_fire_density.gd` by line: the rail branch of the section copy and the `path_mover` scan / key / assert go (the kept DISENGAGE assert proves "left under AI"; a name-string check would trip the no-rails sweep), and the three replay boundaries are deleted. §2.8 adds them to t1's credit list. All seven boundaries' intent lives in `test_no_rails.gd`'s synthetic cases. |
| N3 | Carrier life measured against the wrong window (98.0 s spawn, not 101.0 s) and stretched by camera pans to ≈ 40 s | §2.20: `CarrierConfig.assault_leave_by` 17.0 s, counted by the root from the first Assault tick (EMP-proof), forces LEAVE from any phase; the worst life on any camera path is derived (17.0 + 1484 / 110 + 2 ticks ≈ 30.53 s) and becomes `level1_carrier_timeline.gd::worst_life()`; acceptance `65.0 + worst_life() < 98.0` read against the 98.0 s set's spawn; an adversarial-camera row (top spawn, pan down, pan back up before the cap, EMP over the cap) and a no-cap control; levers re-derived (`assault_leave_by` 17 → 15 → 13 s, max ≈ 19.4 s); the drone C3 gate named. |
| M1 | Question 9's options may not close at a Ph14-sized F; baseline is one run | §2.2: t1's ESCALATE computes, at its measured F, the smallest prefix of [t15, t14, t22, t18 + t16, t19, t17] that closes ≤ 237 s and the one that closes ≤ 239 s, with a worked example at F = 5.64 s; B is re-measured as a two-run mean (the 233.82 s figure is one run). |
| M2 | t11 and t14 / t15 / t17 / t18 edit the same brains, unordered | t14, t15, t17, t18 depend on t11 (§3, `tasks.json`). |
| M3 | Rail vs drift facing wraps at ±π | §2.5 / §2.6 rows compare rotations with `absf(angle_difference())`. |
| M4 | "≥ 1 round per life" has no levers | §2.18 levers per row: `view_grace` 1.0 → 0.6, `assault_min_fire_range` 360 → 300; else ESCALATE naming the life (the row is not weakened). |
| M5 | Ally numbers wrong in §2.3 prose | Corrected: speeds 145–185, angles PI ± ≤ 0.32, design y 400 / 500. |
| M6 | `look_in_travel_direction()` / `look_at_angle()` missing from the deletion list | Added to §2.9, *For every task* and the no-rails sweep's patterns. |
| M7 | Carrier `HOLD_GAIN` literal | `CarrierConfig.assault_hold_gain` 2.0 /s; also `assault_hold_seconds` lowered to 12.0 s (the cap makes 14 s unreachable at the resting camera). |

**Round 3** (`4-review.md` → Round 3, CHANGES_REQUESTED: 3 blocking, 2 minor; then the owner's CHANGES_REQUESTED with no further text, so the
reviewer's suggested fixes were taken):

| # | Finding | Change |
|---|---|---|
| B1 | Level 1's only grouped wave (deep_space 29.0 s) loses its channel at the 30.0 s section load, before the sniper's first mark (≈ 33.6 s); t18's one-section replay cannot see it | Reviewer's main fix. §2.17: **a channel lives while any member lives**; `load_section()` no longer touches `_group_comms`; the flush loop prunes a channel once every member is freed; the key's section-load count keeps a later section's same id separate; `_physics_process` runs independent of `set_process()`. t16's rows: a post after a reload is delivered next tick and a claim after it resolves; an all-freed channel is pruned within a tick; a same-id group in the next section gets a new channel. §2.19 restates the rule and t18's replay crosses the boundary through a new opt-in on the replay helper, `reload_at` (calls `load_section([])` on its `WaveManager` at level 30.0 s, the director's own call), asserting the reload came before the first mark. *For every task*, summary and DECISIONS updated. The 11.0 s / 13.5 s waves stay the lever, not the default (the 29.0 s wave is the one with two top-spawn snipers whose leave §2.18 shows is legal). |
| B2 | The frozen lit carrier replay records anchor / sway only in CROSS and its lived band floor (≈ 30.03 s) exceeds the new high-view life; t19 had no sanction | §2.20 "Frozen-file edits sanctioned": `_carrier_run()` records in ENTER_VIEW / HOLD / LEAVE; the band becomes `[high_view_life() − 0.5, worst_life() + TICK]` with a new helper function `high_view_life()` computed from config (≈ 29.35 s for design y −260); the dual-mode CROSS row and the four `test_carrier.gd` CROSS rows are named with the edit each gets; *For every task* lists them. The replay's ≈ +0.9 s is counted: t19's allotment rises 1.5 → 2.0 s, core 11.6 → 12.1 s, every §2.2 threshold +0.5 s (floor `F ≥ B − 223.40 − C`, all `B − 220.20 − C`), the worked question-9 example re-done (same prefixes). |
| B3 | The 30 % hold parks the hull's bottom edge on the player's line; the player can never pass under it | §2.20 HOLD is placed by clearance: `hold_y = view centre − assault_hold_band (43.5 = deadzone 30 + hurtbox 13.5) − assault_hold_clearance (48) − 140`, i.e. view y 128.5, nose 11.5 px above the view top, 48 px over the highest the player reaches while the camera follows. `assault_hold_view_frac` is gone. New rows: an invariant reading the deadzone and hurtbox from the real scenes, and a real-physics no-contact row (two probes under the held hull, zero hits) with a control that is hit. Worst life re-derived: `y_hold_min` −267.5, LEAVE 1571.5 px, **≈ 31.32 s** (grows by 0.80 s, because the hold is higher; the reviewer's "only shrinks" holds for ENTER only); `65 + 31.32 = 96.32 < 98.0` (1.68 s margin, `assault_leave_by` max ≈ 18.68 s); C3 drone gate re-run with lever 15.0 s. The panning row's "rect intersects the view every tick" becomes "bottom edge never more than 16 px above the view top" (a full-speed pan lifts the high hold out by ≈ 4 px for a moment). Lever `assault_hold_view_frac` 0.30 → 0.20 replaced by `assault_hold_clearance` 48 → 32. |
| m1 | One adversarial row cannot reach both worst cases | Split (§2.20): row A, the long entry (≈ 11.65 s ENTER, LEAVE at the cap, life ≈ 24.2 s ≤ bound); row B, the top hold at the cap (`assault_hold_seconds` 1e6 on the copy, pan-up at 9.5 s, EMP over the cap) asserting `worst_life() − 0.5 ≤ life ≤ worst_life()`; the no-cap control on row B alive at `worst_life() + 1.0 s`. |
| m2 | t16's task text still says reloads drop channels; t18 sees only §2.17–§2.19 | `tasks.json` t16 description / acceptance rewritten for the lifetime rule; t18's acceptance names the boundary-crossing replay; the rule is restated in §2.19. |

**Round 4** (`4-review.md` → Round 4, CHANGES_REQUESTED: 1 blocking, 9 minor; then the owner's CHANGES_REQUESTED with no further text, so the
reviewer's suggested fixes were taken). Correction to Round 3's B1 row: its reason for keeping 29.0 s as the default ("the wave with two top-spawn
snipers") was wrong — the 11.0 s pair are top spawns too (`.at(±185, −400)`); what decides is the fighter's timing.

| # | Finding | Change |
|---|---|---|
| N1 | The 29.0 s fighter's 6.0 s budget ends before a mark-shaped lower pass can fly (latch ≈ 32.0 s, mark ≈ 33.1 s, budget end ≈ 35.3 s) | Reviewer's fix. §2.19: the group moves to the deep_space **11.0 s sniper pair + 13.5 s fighter** (one id across two waves of one section, which §2.17's trigger-time key allows); the fighter-side timeline is written out (marks ≈ 15.1 / 15.4 s, grant ≈ 15.15 s in APPROACH vs an unmarked first latch ≈ 16.4–16.7 s, lower latch ≈ 16.3–16.8 s against the budget's latest ≈ 17.65 s). New Assault rule: a claim without a role-required side asks for the fighter's **own** side of the player, because `_mark_line_side()` grants a left-side fighter the far side for a mark from either upper corner (a ≈ 1 100 px lead-in). The replay is a three-line filtered slice (no `reload_at`, helper unedited) asserting a mark before the first latch, a mark-granted lower first latch, ≥ 1 in-view fighter round on it, every sniper round in view and ≥ 1, ≥ 1 sniper leave; ungrouped control. No lever: a miss is ESCALATE with the printed timeline. Summary, *For every task*, §5, §7, §8 and DECISIONS corrected. |
| N2 | Group key read at spawn time; a delayed spawn can join a new channel after a reload | §2.17: the key is stamped in `_trigger_wave()` beside `squad_key`; a delayed-spawn-across-a-reload row and a two-waves-one-id row. |
| N3 | Mark time given as the shot | §2.17 / §2.19: the mark is posted at LOCK entry = shot − `lock_seconds` 0.5 s; the new timeline uses it. |
| N4 | Unordered tasks edit the same files | t10 → t9; t16 → t10; t22 → t14, t7 (§3, `tasks.json`). |
| m-A | The panicking carrier row (k = 3) is outside the sanction; a separate LEAVE phase would flip with PANIC each tick | §2.20: an Assault PANIC keeps reporting `PANIC` and moves as LEAVE (`is_leaving()`); `begin_leave()` in PANIC only sets the flag; the k = 3 car's expected speed becomes 110 ± 1 px/s from its PANIC tick (sanctioned by name); a no-flip row. |
| m-B | t19's 2.0 s allotment undercounts (≈ 2.4–2.9 s) | No-contact rows spawn at `hold_y` and run ≈ 2 s of HOLD; t19's allotment 2.0 → 2.5 s; core 12.1 → 12.6 s; every §2.2 threshold −0.5 s (floor `F ≥ B − 222.90 − C`, all `B − 219.70 − C`); question-9 example re-done (same prefixes). |
| m-C | The no-contact row cannot tell contact from gunfire | The probes are bare `Area2D`s recording entered areas; a contact hit is the carrier's own `ContactHitBox` by identity. |
| m-D | A player under the hold is inside the ring's trigger and the bow cannon's arc | Stated in the summary, §2.20 and owner question 5 ("collision-safe, not fire-safe"; ≈ 4 pulses per stay); the ring stays on by default. |
| m-E | The 48 px gap holds only at rest | Documented in §2.20 (a player who climbs past the hull's side and stops above it can be touched as the hull rises back); not guarded. |
| Nit | The part above the view top is the stern, not the nose | Corrected in the summary and §2.20. |

