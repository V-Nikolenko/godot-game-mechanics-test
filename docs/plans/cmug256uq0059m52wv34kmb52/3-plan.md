# Enemy rework, phase 15: Assault migration to spawn layouts and corridor-constrained AI

Plan stage, task `cmug256uy005hm52w6djlk4ut`, epic `cmug256uq0059m52wv34kmb52`, 2026-12-14, code at `6289d3b` (the Phase 14 close plus this epic's research).
Builds on `1-context.md` (inventory, requirements R1–R16) and `2-research.md` (scope check, findings F1–F7, options) in this directory, and on
`docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` Phases 1–14. Tasks are `t1`–`t25` in `tasks.json`.

## Summary for the owner

**What changes for the player.** Every Assault enemy already flies on its own AI, so most of this phase is retiring the old "path" movement that is left. What you will notice: a sniper no longer shoots from outside the screen; between shots it slips out past an upper corner and comes back from there; when it marks you, the fighter flying with it swings low and attacks from the lower-left or lower-right. The carrier no longer just drifts down the screen: it comes in from the top, parks in the upper third of whatever you can see (following the camera when you fly low), lets you circle it, then leaves. The fortress and the dreadnought also stay on screen when the camera pans down. Snipers, ram ships, razor drones, bombers, missile corvettes, heavy gunships and support ships spawned as a group now work as a team: they split sides, and a survivor takes over when the leader dies. Asteroids, allies and the bonus drone move exactly as before.

**What gets built.** A simple "drift" mover for asteroids, allies and the bonus drone; the old path mover and its leftovers deleted; enemy spawn positions, bullet ownership and the "leave the battle" rule each go through one shared helper; checks that every enemy projectile expires and that no rail or camera-based despawn ever comes back; team roles for seven more families; a squad message channel in Assault for waves that opt in; and the three Assault patterns asked for (sniper with fighters, carrier, ram corvette).

**Left out.** New hazards, minefields or structures in level 1; placing the Dreadnought; difficulty tiers and attack turn-taking (phase 16); the broken intro-cutscene level path (a follow-up, not enemy work). Nothing will be play-tested.

**Main risks.** Longer lives (carrier hold, sniper's hide) could break the level's frozen density and deadline gates; every change is budget-limited and must keep those gates green unedited. Test time is close to its 240 s limit, so the first task must free at least 12 s.

**Your choices (default taken in brackets):**
1. Delete the old path mover completely, rather than keeping it for asteroids and allies? [delete]
2. Delete the enemies' "on a rail" fallback weapons now, rather than in the phase 17 cleanup? [now]
3. Delete the unreachable level 2, rather than migrating it? [delete]
4. Sniper fires only from inside the screen and hides off-screen between shots (this changes a phase 4 rule)? [yes]
5. Carrier enters, holds in the upper third of the view, then leaves (changes the phase 10 "crossing")? Fortress and dreadnought follow the camera's vertical pan too? [yes, yes]
6. Squad messages in Assault only for waves that opt in, and only the deep-space 29 s wave this phase? [yes]
7. Give level 1's sniper pairs and ram groups team roles wherever the level gates stay green? [yes]
8. Move the shared enemy base class into the shared code folder? [yes]

## For every task

- **The phase in one line:** nothing in Assault rides a path any more; Assault enemies are the Open Space machines under the corridor
  constraint; the camera decides only what the player can see (fire gates, holds), never where an enemy is born from nothing or when it is freed.
- **The Assault world is a fixed 1480 × 1480 square** (`inner_rect()`, x −100…1380, y −380…1100); `ArenaCamera.global_position` is pinned at
  (640, 360) and the camera pans only through `offset` (±100 x, ±380 y). `EnemyWorld` (`global/enemy_ai/enemy_world.gd`) is the only lookup of the
  provider: `view_rect()` = what the camera shows now, `projectile_world_rect()` = the square + 64 px. Nothing under `global/` may name `ArenaCamera`.
- **`WORLD_SCALE` (2.0) lives only in the spawn-layout conversion** (`WaveManager`, design units → px). After t8 no movement code reads it.
- **Frozen gates stay green unedited.** Every level-1 pin (trigger, offset, delay), `_LEGACY_PEAK_*` density gate, `test_engagement_deadline.gd` row,
  attack-in-budget row and hub gate. A measured number is re-measured through its memoised probe (`tests/helpers/ph*_exit_keys.gd`,
  `specialist_exit_probe.gd`, `level1_carrier_timeline.gd`), never hand-typed. A task that turns one red may use only the pre-approved lever its
  section names; otherwise it stops with `Result: ESCALATE`.
- **Bit-identity rule.** With no squad board of its family, no `.group()` channel and in Open Space, every enemy is today's machine. Each behaviour
  task adds a differential row proving it (the Ph13 / Ph14 pattern) and leaves every existing Open Space and hub row unedited.
- **One writer of motion** (`test_enemy_mover_single_writer.gd`, empty allowlist): brains only request on `EnemyMover`. `LinearDrift` (t4) writes
  position, and only on hosts with no `EnemyMover` (asteroids, allies, the Bonus Drone).
- **"Rail" means `EnemyPathMover`'s path.** The sniper's rail *shot* (`SniperConfig.rail_speed` 2200, `rail_damage` 28, `RailTrail`) is a weapon
  and stays. `BaseEnemy.suspend_ai()` / `EnemyBrain.on_suspended()` stay (the fortress death uses them).
- **Enums are append-only.** New values this phase: `SniperBrain.Phase.HIDE` (t17); `CarrierBrain.Phase.ENTER_VIEW`, `HOLD`, `LEAVE` (t19).
  `SquadController.Role` and `SquadComms.Type` are unchanged.
- **Names introduced (owner task):** `LinearDrift` (`global/components/linear_drift.gd`, t4); `WaveBuilder.SpawnConfig.drift(speed, angle := 0.0,
  life := 0.0)` (design u/s, angle from straight down like the old `StraightMovement`, t4); `WaveManager.spawn_position(tree, design_offset,
  world_anchored_x := false) -> Vector2` (static, t9); `WaveManager.spawn_now(spawn: Dictionary, wave_index := -1) -> Node` (t5);
  `BulletPool.container` export + `BulletPool.CONTAINER_GROUP := &"projectile_container"` (t10); `EnemyWorld.exit_point()` /
  `EnemyWorld.is_past_exit()` (t11); `BaseEnemy.squad` (t13); `SquadController.set_station()` / `stations()` (t14);
  `WaveBuilder.SpawnConfig.group(id: StringName)` and the spawn-dict key `"comms_group"` (t16). Deleted: `EnemyPathMover`, the 8 movement
  resource classes, `.move()`, `.free_after()`, `EXIT_SCREEN`, `SpawnEntryResource.movement` / `exit_mode` / `exit_time` / `look_*`,
  `ArenaCamera.enemy_cull_rect()`, `EnemyWorld.cull_rect()` / `has_cull_rect()`, every rail fallback weapon and `rail_*` path field.
- **Squads (t13+):** `BaseEnemy.squad: SquadController` is set by `WaveManager` / `EncounterDirector` before `add_child()`. A family's brain joins the
  board only once its role policy exists (t14 / t15); a policy reads `role_of()` only when every member shares its `comms_kind()`, else it acts
  solo. **The Support Ship reads a board, never joins it.** Roles are preferences, never permission to attack (attack tokens are Phase 16).
- **Assault channel (t16+):** a spawn line with `.group(&"id")` gets the wave group's `SquadComms`, owned and flushed by `WaveManager` once per
  physics tick, set on the `Brain` child before `add_child()`; every other Assault enemy keeps `comms == null`. No Assault sensors (no
  `PLAYER_BOOSTING`, `ALLY_DAMAGED`, `FORMATION_BROKEN`): brain posts only.
- **Fairness rule (F2):** an Assault shooter changed in this phase fires only with its hull inside `EnemyWorld.view_rect()`.
- **Tests:** GUT under `tests/`; read `tests/README.md` first (save sandbox, signal arity, LevelDirector coroutine leaks). Behaviour rows run in both
  harnesses (`tests/helpers/enemy_ai_harness.gd` `open_space()` / `assault()`) where the behaviour exists in both; prefer hand-ticked rows; a
  hand-ticked rig zeroes every ship's `collision_mask`; a row with a boost starts with `await _fresh_idle_delta()`. Level replays use
  `tests/helpers/level1_slice_replay.gd`. Run `scripts/check-test-leaks.sh` after touching anything that awaits.
- **Gate time:** GUT `Time` ≤ 240 s, escalation line 237 s (two-run mean). Each task has an allotment (§4.1) and records an interleaved before /
  after pair in `tests/README.md` → *Gate time*. Gate output stays < 1 MiB. Rules 1–4 of *Gate time* are the only legal speed-ups.
- **Conventions:** signals declared with their arity; anything per-frame behind `OS.is_stdout_verbose()`; never hand-type or copy a `uid://`;
  flat `.tres` configs (`test_config_instance_isolation.gd`); config-driven numbers (a new tuning number is a config field, not a literal).
- **Logging:** a deviation a later phase depends on goes in `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` under
  `### Phase 15, built in tN`. A structural change runs the `updating-project-docs` skill (CLAUDE.md, module docs, per-entity `ENEMY.md`).
- **Nothing in this phase is play-tested.** Numbers marked *(judgement)* are untested starting values; say so in the docs you touch.

## 1. Problem

Assault was built as a scrolling shooter: enemies were told "move to this screen coordinate" by a path mover that switched their own AI off
and freed them when they left the camera. Phases 2–12 put every level-1 **enemy** on its own AI under a corridor constraint, so the player
already fights the Open Space machines. What is left is the scaffolding and three player-visible gaps:

- **Leftover rails.** Asteroids (40 spawns), allies (9) and the Bonus Drone (4 per run) still ride `EnemyPathMover`; level 2 (unreachable) has
  8 rail lines; 16 enemy brains still carry a "what to do on a rail" fallback, 6 of them a whole second weapon. The path mover is also one of the
  two runtime uses of `WORLD_SCALE` and one of three camera-edge culls left (`small_asteroid.gd`, `ally_fighter.gd`).
- **Camera knowledge in the wrong places.** Spawn placement reads the camera directly (`wave_manager.gd:194`); six entities subtract the camera
  pan themselves (`world_anchored_x`); `BulletPool` finds its container by scene depth (`get_parent().get_parent()`); 11 brains copy the same
  "leave the world" code (`EXIT_OVERSHOOT`).
- **Formations stop at three families.** Only Fighter, Swarm Drone and Gatling use the squad board; a sniper pair or a ram triple are independent ships.
- **§20's Assault patterns are missing or unpinned.** A sniper can fire from 380 px above the visible screen (it never leaves on purpose); fighters
  cannot know a sniper is there (`comms` is null in Assault); the Carrier "simply crosses the screen", the anti-pattern §20 names; the Ram
  Corvette's horizontal / diagonal prediction is built but no row pins it.

## 2. Design

### 2.1 Scope check: what earlier phases already did (context for every task)

Re-validated against the code at `6289d3b` (`2-research.md` §1). **Not re-done here:** every level-1 enemy line is off rails (Ph2–Ph11, pinned
"no `.move()`" per family); the station's rail reinforcements (retired with the station, Ph11); the sniper `FLY_IN_TIME` (Ph4); the gunship's
screen-top parking (Ph10); `EnemyBullet`'s literal arena box (Ph1, `ProjectileLifetime` on every enemy projectile since); the corridor constraint
on brain-driven ships (Ph1/Ph2; `constraint_mode` NONE only on Carrier and Space Fortress); budget → DISENGAGE → free outside the fixed world
rect for brain-driven ships (Ph2); the ram's Assault lead and diagonal charge (Ph4; only the pin is missing); the death `print` (verbose-gated).

**Scope adjustments (said to the owner):** the migration is mostly a retirement, not a per-family rewrite; §12 becomes a gate (the controller
exists); §20, §35 and §17 are the phase's real behaviour work; gate room comes first. `max_distance_from_owner` / `_from_player` stay unbuilt
(Ph13's reason: they would pop rounds in view, and nothing needs them). Corvette / Support in `ENEMIES_CLEARED` sections stays out (deadline risk,
no level change asks for it).

### 2.2 Gate room (t1)

GUT closed Phase 14 at 233.82 s (ceiling 240 s, escalation line 237 s). This phase spends ≈ 19 s (§4.1) and gives some back by deleting rail rows.
**t1 frees ≥ 12 s (target 18 s) before any other task lands**, by `tests/README.md` → *Gate time* rules 1–4 only: no tick count, duration, sample
grid, start set or bound lowered, no assertion touched; a rule-4 production speed-up is bit-identical and proven by a differential run. Method
(the Ph10 t1 / Ph12 t1 precedent): `scripts/gate-time.sh` ranks files, wall vs CPU time per file (`time godot ... -gselect=<file>`) separates
waiting files (rule 1, a faster clock) from computing ones (rule 3 strip unread work, rule 4 speed up the hot path). Record the two-run means
before / after and every file changed in `tests/README.md` → *Gate time*. **If < 12 s is found, t1 stops and reports**; the owner then decides
which of t20, t22, t24 to drop (their allotments are the slack).

### 2.3 Frozen baselines for the last rail consumers (t2)

Before any rail is replaced (Ph3 rule: "any later migration freezes its baselines the same way **before** deleting rails"), a new
`tests/integration/test_level1_rail_consumers.gd` pins, read from `Level1Director._build_sections()` and `_build_schedules()`:
- `EXPECTED_ALLIES`: the 9 `b.ally()` lines (section, trigger, design offset, delay, speed, angle): deep_space 399, 416, 512, 513 and
  cloud_descent 903–907 of `level_1_director.gd` today.
- `EXPECTED_ASTEROIDS`: the 40 `asteroid_belt` lines (25 big, 15 small) with the same fields.
- `EXPECTED_BONUS_DRONES`: the schedule times, side, pixel offset (±680, 60), 560 design u/s, 4.0 s life.
The rows read the movement through one local helper `_line_motion(spawn: Dictionary) -> Vector2` (speed, angle), which today reads the
`StraightMovement`; t4 / t5 switch that helper to the `.drift()` fields, never the expected data. A boundary row shows a changed speed fails.

### 2.4 Level 2 (t3)

`assault/scenes/levels/level_2.tscn` and `level_2_waves.gd` are referenced by no scene, menu, mission or `project.godot`, use a plain `Camera2D`
(no Assault arena: every brain there behaves as in Open Space) and hold 8 live `.move()` lines, one on a Heavy Gunship against
`wave_builder.gd`'s own rule. **Owner choice 3, default delete**: delete both files and their `.uid` sidecars, every test row that loads them
(grep `level_2`), and their mentions in `docs/`. `test_project_load_integrity.gd` and `test_resource_uid_integrity.gd` stay green. If the owner
picks "migrate", this task becomes: `ArenaCamera`, every `.move()` dropped, its own frozen pins — a separate medium task.

### 2.5 LinearDrift and the `.drift()` spawn field; the asteroid belt (t4)

**Why not a brain** (rejecting `2-research.md` §3.1 option A for these hosts): asteroids, allies and the Bonus Drone fly a constant world
velocity. A brain and an `EnemyMover` would flip `answers_emp()`, join the single-writer sweep and add an AI for a straight line. One small
component does it for all three.

**`LinearDrift`** — `global/components/linear_drift.gd`, `class_name LinearDrift extends Node`, a child of its host (a `Node2D` with no
`EnemyMover`). Never names `ArenaCamera`.
- `@export var velocity: Vector2` (px/s, world), `@export var face_motion: bool = true`, `@export var max_life: float = 0.0` (s, 0 = none).
- `step(delta)` (hand-tickable; `_physics_process` calls it): `host.global_position += velocity * delta` (a position write, exactly as the rail
  wrote it: no `move_and_slide`, so nothing can push it); with `face_motion`, `host.rotation = atan2(-velocity.x, velocity.y)` (the rail's
  `look_in_moving_direction` rule); age += delta.
- **Free rule (F3's two margins, the world rect, never the camera):** with an Assault provider, the host is freed once it has been inside
  `EnemyWorld.projectile_world_rect()` and is outside it again; or at `max_life` when > 0 (the never-seen backstop). Without a provider only
  `max_life` frees. Exactly one owner: the host is freed by this rule or its own death, never both (`is_queued_for_deletion()` guard).
- `velocity()` read accessor for hosts that must know their motion (`BigAsteroid` splitting).

**Spawn field.** `WaveBuilder.SpawnConfig.drift(speed: float, angle: float = 0.0, life: float = 0.0)` writes `spawn["drift"] =
Vector2(sin(angle), cos(angle)) * speed` (design u/s; angle 0 = straight down, `PI` = up, the `StraightMovement` convention) and
`spawn["drift_life"] = life`. `WaveManager._spawn_ship()` adds a `LinearDrift` child **before** `add_child(entity)` with
`velocity = spawn.drift * ArenaCamera.WORLD_SCALE` (scaled once, here) and `max_life = drift_life`. `SpawnEntryResource` gains
`drift: Vector2` / `drift_life: float` and `_entry_to_dict()` maps them (the rail fields go in t8).

**Asteroids.** The 40 `asteroid_belt` lines become `.drift(<same speed>, <same angle>)`. `big_asteroid.tscn` loses its scene-authored
movement-less `EnemyPathMover` (`.tscn`:54; it only froze the asteroid's physics); `BigAsteroid._last_velocity` reads the `LinearDrift`
child's `velocity()` when present, else keeps today's position-delta sampling (a scene-placed rock); split shards are spawned with a
`LinearDrift` instead of `SmallAsteroid.drift_velocity`'s direct write, and `SmallAsteroid._check_off_screen()` (the camera cull) is deleted —
the drift's world-rect rule replaces it. Check `AsteroidBase._physics_process` once the scene mover is gone: anything it does that the frozen
physics used to skip must not move or rotate the rock (the differential row decides).

**Differential row (written first, while the rail exists).** `test_level1_rail_consumers.gd::test_asteroid_drift_matches_rail`: every
`asteroid_belt` line spawned twice in one hand-ticked world (once with today's `.move(b.straight(...))` rail, once with `.drift(...)`), stepped
together for 6 s at 1/60 s: positions equal within one tick of motion (`|v| / 60` px) and rotations within 1e-4 rad at every tick. After t8 the
rail half is deleted and the row keeps the drift numbers as a pin. **Recorded characterization change:** a rock is now freed when it leaves the
world rect (y > 1164) instead of the resting screen + 80 (y > 800); `asteroid_belt` is a DURATION section, so no section end depends on it.
Pre-approved lever if the row fails because `AsteroidBase` moves the rock once unfrozen: keep its own physics off with
`set_physics_process(false)` in `BigAsteroid._ready()` (what the scene mover did), documented.

Tests: `tests/unit/test_linear_drift.gd` (position per tick, facing, seen-then-out free, never-seen backstop, no free in Open Space, no double free,
a host queued for deletion is left alone), the differential row, a big-asteroid split row (shards inherit `split_speed_factor` × the drift
velocity within the cone).

### 2.6 Allies and the Bonus Drone off rails (t5)

**Allies.** The 9 `b.ally()` lines become `.drift(<speed>, <angle>)`. `AllyFighter._physics_process`'s own motion (`velocity = (0, −speed)`,
`move_and_slide`) and its camera cull (`ally_fighter.gd:65–71`) are deleted; an ally with no `LinearDrift` child adds one in `_ready()` with
`velocity = (0, −speed)` (the standalone default). Recorded change: an ally is freed leaving the world rect (y < −444) instead of y < −80, so it
lives ≈ 1.1 s longer above the resting view; its forward fire is unchanged. Differential row as in t4 (9 lines, rail vs drift).

**Bonus Drone.** It stays a no-brain `BaseEnemy` (Ph11 owner choice 7: it keeps the legacy process-disable EMP freeze, which also freezes its
`LinearDrift` child, as it froze the rail). `BonusDroneConfig.movement_speed` (dead today, 280.0) becomes live and is set to **560.0** design u/s;
new fields `life_seconds` 4.0 and `spawn_offset` (340, 30) design units (= today's ±680, 60 px). `WaveBuilder.bonus_drone()` exists (or is added);
`Level1Director._spawn_bonus_drone()` builds `b.bonus_drone().at(±340, 30).drift(560, ±PI/2, 4.0)` from the config and spawns it through
`WaveManager.spawn_now(spawn, -1)` — the `_spawn_ship()` path without the wave clock, emitting `enemy_spawned(entity, -1)` as today. No
`EnemyPathMover` or camera read left in the director's bonus code. Differential row: 4 spawns, rail vs drift, positions per tick and the free
at 4.0 s ± one tick.

### 2.7 Rail fallbacks retired (t6, t7)

**Owner choice 2, default now.** Once no spawn line can attach a rail to an enemy (level 1 has none, level 2 is gone in t3), the Ph3 X1
fallbacks are dead code with live tests. Delete per family, keeping `BaseEnemy.suspend_ai()` / `EnemyBrain.on_suspended()` as the hook (the
fortress death path, `space_fortress.gd:23, 271`):
- **t6 — Fighter, Gatling Interceptor, Sniper:** the rail weapons in `FighterBrain.on_suspended()` / `GatlingInterceptorBrain.on_suspended()`
  (the self-timed `AttackController` hand-back), `aim_mode`, `WaveBuilder` `shoot_forward()` / `shoot_at_player()`, `RAIL_SPAWN_OFFSET`
  (`fighter_brain.gd` ≈ :96), `SniperTelegraph.start_rail_cycle()` and the sniper's path-rail fields (`rail_shot_count`, `rail_aim_seconds`,
  `rail_lock_seconds`, `rail_track_rate`, `rail_fallback_speed`, `rail_fallback_damage`) and the fighter / Gatling `rail_*` fields.
  **Keep** `SniperConfig.rail_speed` / `rail_damage` (the rail *shot*).
- **t7 — Bomber, Missile Corvette, Mine Layer and the other ten:** the root rail clocks (`bomber.gd` ≈ :58, `missile_corvette.gd` ≈ :86,
  `mine_layer.gd` ≈ :64), their `rail_*` fields, and the rail paragraphs / branches of the remaining `on_suspended()` overrides (swarm, razor,
  ram, support, hacker, tender, twin, heavy gunship, carrier, salvage), which keep whatever they do on a non-rail suspension (fold, release
  claims, stop weapons).
Each removed field disappears from its `.gd` and `.tres` (flat configs). **Pool sizes stay as shipped** (a pool size is behaviour: the rail
Gatling's 36-round pool stays 36); the pool-size pins drop only their rail-cadence term and still assert `pool_size ≥ pool_size_for(AI cadence)`.
The round-lifetime sweep (`test_enemy_bullet_lifetime.gd`) stops reading `rail_*` speeds; it still reads every live shooter speed from config.
Deleted rows: every row that railed an enemy (e.g. `test_missile_corvette.gd` ≈ :305, `test_mine_layer.gd` ≈ :260, `test_swarm_drone.gd` ≈ :612 /
:1142, `test_enemy_dual_mode.gd` ≈ :793, `tests/unit/test_attack_patterns_forward.gd` ≈ :294, `test_enemy_brain_contract.gd` ≈ :129) and the
rail-fallback rows in each family file; a row that pins a **non-rail** suspension (e.g. `suspend_ai()` folds the support projector) stays. List
every deleted row in the task report. A new row per family: `suspend_ai()` still stops the brain and fires nothing.

### 2.8 EnemyPathMover and the movement resources deleted (t8)

After t3–t7 nothing spawns a rail. Delete: `assault/scenes/enemies/enemy_path_mover.gd`, the 8 classes in `global/resources/movement/`
(`MovementResource`, `Straight`, `Arc`, `Sine`, `Hold`, `Sequence`, `USweep`, `Curve`, `PlayerFocus` — keep any one only if a non-test consumer
remains, none expected), `WaveBuilder` `.move()`, `.free_after()`, the movement helpers (`straight` … `player_focus`, `sequence`, `hold`),
`EXIT_SCREEN`, the `LEFT` / `RIGHT` `ArcDirection` aliases, `SpawnEntryResource.movement` / `exit_mode` / `exit_time` /
`look_in_moving_direction` / `look_angle`, `WaveManager`'s mover attach branch, `tests/integration/test_enemy_path_mover.gd`,
`tests/helpers/path_mover_actor.gd` and `ai_state_machine_*`, the rail-lifetime models in `test_level1_fighter_spawns.gd` (≈ :272–284),
`test_level1_specialist_spawns.gd` (≈ :217–229), `test_level1_heavy_spawns.gd` (≈ :165–175) and `level1_drone_concurrency.gd`, the rail halves
of t4 / t5's differential rows (they become pins). Formation resources (`global/resources/formation/`) and the formation helpers (v, wedge, line,
diagonal, cluster, w) **stay**: they are spawn layouts. `Level1Director`'s `var L / R: ArcMovement.ArcDirection` lines go.

**Two permanent sweeps** (new `tests/integration/test_no_rails.gd`, empty allowlists, each with a synthetic boundary case proving it fires):
1. No `EnemyPathMover`, `MovementResource`, `.move(` (on a `WaveBuilder` line) or movement-class name in any `.gd` / `.tscn` / `.tres` outside
   `docs/` and `addons/`.
2. `WORLD_SCALE` is referenced in production code only in `arena_camera.gd` (the constant) and `wave_manager.gd` (the conversion); comments
   excepted. The five existing "no `.move()`" source checks in `test_level1_*_spawns.gd` / `test_station_assault_section.gd` keep passing (or
   are rewritten to the absence they assert, without widening).

### 2.9 Spawn placement through the provider (t9)

`WaveManager.spawn_position(tree: SceneTree, design_offset: Vector2, world_anchored_x: bool = false) -> Vector2` (static):
- With an Assault provider: `EnemyWorld.view_rect(tree).get_center() + design_offset * ArenaCamera.WORLD_SCALE`, which equals today's
  `cam.global_position + cam.offset + offset * WORLD_SCALE` exactly (`enemy_view_rect()`'s centre is `global_position + offset`).
- With `world_anchored_x`: x = `EnemyWorld.projectile_world_rect(tree).get_center().x + design_offset.x * WORLD_SCALE` (= today's
  `640 + 2·x`), y as above.
- With no provider (a test scene with a plain `Camera2D`): the viewport camera's `global_position + offset` — the legacy formula, the only
  camera read left in `WaveManager`, documented; no camera at all → no spawn (today's early return).
`_spawn_ship()` reads `entity.get("world_anchored_x") == true` (duck-typed, before `add_child`) and passes it. **The six entities stop
subtracting the pan themselves** (`carrier.gd` :47/79, `space_fortress.gd` :38/112, `dreadnought.gd` :39/123, `jamming_structure.gd` :22/45,
`turret_group.gd` :44/67, `laser_fence.gd` :40/75): the export stays as the data flag. The 9 test copies of the formula
(`test_carrier.gd` ≈ :766, `test_jamming_structure.gd` ≈ :302, `test_laser_fence.gd` ≈ :495, `test_turret_group.gd` ≈ :220,
`test_heavy_gunship.gd` ≈ :1092, `test_engagement_deadline.gd` ≈ :691 / :1092, `test_spawn_camera_pan.gd` ≈ :53, `level1_carrier_timeline.gd`
≈ :74 / :81, `test_laser_tender.gd` ≈ :884, `test_twin_laser_drones.gd` ≈ :1049, `test_level1_specialist_spawns.gd` ≈ :1344) call the helper, and a
test that spawned a world-anchored entity directly and relied on its `_ready()` now places it through the helper.

**Two §31 literals go with it:** the bonus drone's placement (t5 already routes it through `spawn_now`), and the laser columns' origin
y −380 in `Level1Director._spawn_laser_columns()`, which becomes the corridor top read from the provider
(`EnemyWorld.movement_constraint(tree).inner_rect().position.y`, = −380).

Tests: a differential row over **every level-1 spawn line** × camera offsets {(0, 0), (100, 380), (−100, −380), (37, −211)}: helper ==
legacy formula exactly, anchored lines == `640 + 2x`; a row that each of the six entities spawned by `WaveManager` lands where it lands today
with the camera panned; `test_spawn_camera_pan.gd` green; all level-1 pins and replays green unedited.

### 2.10 BulletPool's container (t10)

`BulletPool` (`global/components/bullet_pool.gd`) resolves `_container` in `_ready()` in this order:
1. `@export var container: Node` (or `set_container(node)` before `_ready()`), when set;
2. else the nearest ancestor in group `BulletPool.CONTAINER_GROUP` (`&"projectile_container"`);
3. else today's `get_parent().get_parent()` (silent; a note under `--verbose`).
A container joins the group **only where a differential row proves it equals today's grandparent** for every pool under it:
`WaveManager.enemy_container` (joined in `WaveManager._ready()`) and Open Space's `EnemyContainer` (`sector_hub.gd`). Race and ally hosts are
checked by the row; a racer's pool, whose grandparent is not a container, keeps rule 3. Explicit injection is used by code-built host pools only if
their grandparent differs (`TurretMountBuilder` and the fortress `CoreRingPool` are host children, so rule 2 resolves the same node).
**Rejected:** a global projectile container (`2-research.md` §3.10 option B) — it would stop in-flight rounds holding an `ENEMIES_CLEARED` section
open, which the LevelDirector's clear poll (`level_director.gd` :169–185) and `RailTrail` rely on.
Tests (`tests/unit/test_bullet_pool.gd` or its integration twin): explicit wins; group ancestor found one level deeper than the grandparent;
fallback unchanged; a differential row per spawner kind (wave enemy with a scene pool, turret-mount host, fortress core ring, ally, racer, Open Space
encounter member) asserting the resolved container is today's grandparent; the clear poll still counts an in-flight round.

### 2.11 One DISENGAGE exit, no camera despawn (t11)

**Shared exit.** `EnemyWorld.exit_point(tree, from: Vector2, overshoot: float = 64.0) -> Vector2` (the nearest point outside
`projectile_world_rect()` pushed `overshoot` past the edge) and `EnemyWorld.is_past_exit(tree, position: Vector2, margin: float = 0.0) -> bool`.
Read each brain's copy (`EXIT_OVERSHOOT` + "free outside the rect": fighter ≈ :90/:2085, gatling ≈ :802, sniper ≈ :951, ram ≈ :627, swarm ≈ :567,
razor ≈ :604, bomber ≈ :905, corvette ≈ :483, support ≈ :618, hacker ≈ :598) and fold **only the bit-identical ones**; the variants
(heavy gunship `_exit_rect` ≈ :713, tender ≈ :451, twin ≈ :316, mine layer ≈ :979) are documented in the helper's comment and fold only if
identical. Proof: every existing exit / deadline / measured-probe row green unedited (the memoised probes re-run with the helper).

**Camera culls gone.** Delete `ArenaCamera.enemy_cull_rect()` and `EnemyWorld.cull_rect()` / `has_cull_rect()` (no production caller) and their
`test_enemy_world.gd` rows. New permanent sweep `tests/integration/test_assault_no_camera_despawn.gd` (sibling of
`test_open_space_no_camera_despawn.gd`): no `get_camera_2d(` or `get_visible_rect(` in any `.gd` under `assault/scenes/enemies`, `hazards`,
`allies`, `projectiles`, `structures` or `global/components`, `global/enemy_ai`, `global/boss`, `global/hazards`; empty allowlist; a synthetic
source string proves it fires. (`view_rect()` through `EnemyWorld` stays legal: it is "what the player can see", used by fire gates and holds.)

### 2.12 World-aware lifetime for every enemy projectile (t12)

The controller exists (`global/components/projectile_lifetime.gd`) and is on every enemy round, rocket, bomb, mine, torpedo, hijack dart and
debris fragment. New gate `tests/integration/test_enemy_projectile_lifetime_sweep.gd`: every `.tscn` under `assault/scenes/` whose root script
extends `EnemyBullet`, `EnemyRocket`, `EnemyOrdnance`, `EnemyMine`, `HijackPulse` or `DebrisFragment` (resolved through the project's global
class list, inheritance walked — never a hand list) has a `ProjectileLifetime` child with `max_time > 0` in the scene, read through
`PackedScene.get_state()` (no instancing). A *placed* mine turning its lifetime off at runtime is the documented exception and is not a scene
default. Owner-ticked emitters (`EnemyBeam`, `EnergyRing`, the mines' pulse / EMP rings) are listed in a `CLOCK_BOUNDED` constant with a
pointer to their gate (`test_enemy_beams.gd`, `test_energy_ring.gd`, `test_enemy_mines.gd`); a new projectile root class not in the known set
fails the sweep until classified. Boundary: a synthetic `PackedScene` of an `EnemyBullet` without a lifetime fails. `max_distance_from_owner`
and `max_distance_from_player` stay unbuilt (Ph13's recorded reason; DECISIONS).

### 2.13 Squads for every family (t13)

`BaseEnemy` gains `var squad: SquadController` with a setter that calls a virtual `_on_squad_set(value)`; `Fighter`, `SwarmDrone` and
`GatlingInterceptor` drop their own `squad` declarations and move their setter side effects into the hook (`Fighter`: `FighterBrain.roster_epoch`
and `squad_written()`), bit-identical. `WaveManager`'s duck-typed set (`"squad" in entity`) and `EncounterDirector._spawn_instance()` are
unchanged; in Open Space no non-swarm / fighter / Gatling catalog entry has a squad id, so nothing new gets a board there.
**Joining is a family decision:** a brain joins the board (`squad.join(actor)`) only when its role policy exists (t14 / t15); until then the
board is set and unused. Shared helpers on `EnemyBrain`: `squad_role() -> int` (`SquadController.Role.NONE` with no board, a board of one, or a
board whose members do not all share this brain's `comms_kind()`), `squad_mates() -> Array[Node2D]`. **The Support Ship reads a board, never
joins it** (so a ram board that also holds a support stays one family).
**`SquadController` additions** (append-only API, no change to `_reassign()`): `set_station(member, point: Vector2)` /
`clear_station(member)` / `stations(except: Node) -> Array[Vector2]` — a member's current station (a sniper's claimed firing point), cleared
on `leave()`.
Tests: the three families' squad rows green unedited (`test_fighter_squad.gd`, `test_gatling_convergence.gd`, swarm rows); a row per family that
`squad` is settable before `add_child()` on every `BaseEnemy`; `squad_role()` NONE for a mixed board; station API rows in
`tests/unit/test_squad_controller.gd`; every Open Space / hub row green unedited.

### 2.14 Roles: Sniper, Ram Corvette, Razor Drone (t14)

Each is a bounded bias of a choice the brain already makes; with `squad_role()` NONE the brain is bit-identical (differential row per family).
On a death `_reassign()` contracts the board (the survivor nearest the player becomes LEAD), and the brain re-reads its role at its next
decision point, never mid-commit (AIM / LOCK, LINE_UP / CHARGE, a dash).
- **Sniper (both modes):** LEAD picks its firing point as today; a FLANK's candidates are filtered to bearings (from the player) at least
  `squad_bearing_sep` 45° *(judgement; the Ph4 "different position" measure)* from every mate's `stations()`; if that leaves nothing legal the
  filter is dropped for this choice (today's fallback). Every sniper writes its chosen point with `set_station()` and clears it in DISENGAGE.
- **Ram Corvette (Assault):** FLANK_LEFT fixes `side` = −1, FLANK_RIGHT +1 (the `assault_side_offset` 240 px APPROACH point); a LEAD with one
  flank takes the opposite side, else `_choose_side()` as today. Open Space: no side offset exists, so the role has no effect (documented).
- **Razor Drone (both modes):** FLANK_LEFT orbits with `orbit_dir` −1, FLANK_RIGHT +1; a LEAD with one flank the opposite; else today's coin.
  Orbit reversals (REVERSE) still happen; the role sets only the starting direction and the direction after a regroup.
Tests (dual-mode where the behaviour exists in both): sniper pair stations ≥ 45° apart over 8 seeds with a solo control that is not; ram pair
on opposite sides; razor pair on opposite orbits; survivor takes LEAD after the other is killed and its next choice follows the new role; squad
of one == squad null (differential); every existing family row green unedited.

### 2.15 Roles: Bomber, Missile Corvette, Heavy Gunship, Support Ship (t15)

Same rules as §2.14 (bounded bias, NONE = today, re-read at decision points only, differential row per family).
- **Bomber:** a FLANK lays its run on the far side of the player's predicted path from the LEAD's last run line (its planner already has a side
  choice); LEAD as today.
- **Missile Corvette:** the role sets HOLD_ARC's orbit direction (FLANK_LEFT −1, FLANK_RIGHT +1, a LEAD with one flank the opposite) so a pair
  holds both sides of the player.
- **Heavy Gunship:** the role picks which side of the player its BROADSIDE station sits on (FLANK_LEFT the player's −x / left of its heading,
  FLANK_RIGHT the other); in Assault inside the existing ±70° arc above the player.
- **Support Ship:** never joins; with a board, a candidate that is that board's LEAD gets `lead_ward_bonus` (new config field, start 0.25 of the
  score *(judgement)*) in its ward score; the ward switch margins are unchanged.
Tests: per family, the pair's split (opposite sides / far side) over seeds with a solo control; the support's ward choice of a LEAD over an
equal FLANK and its control without a board; survivor rows; differential rows; existing rows green unedited.

### 2.16 The Assault wave-group channel (t16)

`WaveBuilder.SpawnConfig.group(id: StringName)` writes `spawn["comms_group"] = id`. `WaveManager` keeps `_group_comms: Dictionary`
(`"<section load count>:<id>"` → `SquadComms`), created on first use, cleared in `load_section()`. In `_spawn_ship()`, before `add_child()`,
an entity's `Brain` child (`get_node_or_null("Brain")`) gets `set(&"comms", channel)` — the `EncounterDirector` seam; the `comms` setter's read
floor means a later joiner reads no history. `WaveManager._physics_process(delta)` calls `flush(delta)` on every live channel once per tick
(delivery is one tick late whichever side of the enemies the manager ticks, because posts are double-buffered). **No sensors in Assault**: the
channel carries brain posts only (`TARGET_MARKED`, `BEGIN_ATTACK`, `REPOSITION`, `RETREAT`); `PLAYER_BOOSTING`, `ALLY_DAMAGED`,
`ALLY_DESTROYED` and `FORMATION_BROKEN` are encounter sensors and stay Open Space only.
**Opt-in only:** a line without `.group()` has `comms == null` (Ph14's gate becomes "null unless grouped"; edit that row with the reason, logged).
This phase opts in exactly one wave (t18). Every reaction a family already has runs in Assault on a grouped line; its Assault-only lane or
limits are each family's own task.
Tests: a grouped pair shares one channel, an ungrouped line has none; flush once per tick (a post read next tick, never the same tick); section
reload drops channels; a grouped run with no reader is bit-identical to ungrouped (a sniper alone in a group); every level-1 gate green unedited
(no level line grouped by this task).

### 2.17 Sniper: fire from inside the view, leave and return (t17)

**Changes a recorded decision** (Ph4: Assault firing points inside `inner_rect().grow(−fire_margin)`, BREAK_CONTACT stopping before the
corridor edge). Owner choice 4. Open Space is unchanged (differential).
In Assault only (`_assault()` true):
1. **Firing points inside the view.** `choose_firing_point()`'s rect filter becomes `inner_rect().grow(−fire_margin)` ∩
   `EnemyWorld.view_rect(tree).grow(−view_fire_margin)` (new `SniperConfig.view_fire_margin`, start 48 px *(judgement: hull + 16)*);
   `nearest_firing_point()` clamps into the same intersection.
2. **Entry grace (F2: "wait a second before firing").** `_visible_time` counts continuous ticks with the hull centre inside the view; SETTLE
   does not enter AIM before `view_grace` (new, 1.0 s) — the sniper is stationary meanwhile (the player's window lengthens, never shortens).
3. **Fire gate.** On the FIRE tick, as line of sight already is, the round is withheld when the hull is outside the view (the camera panned
   during LOCK); the sniper then breaks contact as after a refused shot. No round is ever fired from outside the view.
4. **HIDE (appended phase).** After BREAK_CONTACT's `break_min`, if `_hide_fits()`, the sniper heads for `O`, the view's upper corner on its own
   side (x left of the view centre → upper-left), `hide_depth` (new, 80 px *(judgement)*) outside the view on both axes, at `break_speed`; once
   the hull is fully outside the view it waits `hide_seconds` (new, 0.8 s *(judgement)*), then chooses the next firing point by today's tiers
   (rule 1's rect) and RELOCATEs from there — re-entering from the upper-left or upper-right (§20). `O` is at most 80 px past the inner rect
   (view top ≥ −380), inside the constraint's 120 px soft band, never near the 450 px hard band, so no constraint change is needed (F4: the brain
   plans the leg; the corridor stays the backstop). Re-chosen every tick while travelling, because the view moves.
5. **Only when it fits.** `_hide_fits()`: `budget.remaining() ≥ t_out + hide_seconds + t_back + view_grace + aim_seconds + lock_seconds +
   hide_reserve` (new, 0.5 s), with `t_out = |O − pos| / break_speed` and `t_back = assault_preferred_range / relocate_speed` (a conservative
   estimate, documented). Otherwise today's BREAK_CONTACT → RELOCATE (inside the view by rule 1), or DISENGAGE as today.
6. `TARGET_MARKED` is still posted at LOCK, `REPOSITION` at BREAK_CONTACT; HIDE posts nothing new.
Tests (`test_sniper.gd`, Assault harness unless said): every round of a 60 s run with a panning camera stub fired with the hull inside the view
(control: the old rect filter fires from outside it at least once over the same seeds); AIM never starts before 1.0 s visible; a shot during
which the view pans away is withheld; with budget room the sniper leaves the view after a shot, waits, and re-enters through an upper corner on
its side (y of the re-entry point < view top + 1/3 view height); with a short budget it does not hide (control); Open Space rows bit-identical;
cloud_descent's sniper deadline rows and the specialist 2.5× gate green unedited (measured exits re-run through the probes).
**Pre-approved lever** (only if a frozen gate goes red): `view_grace` 1.0 → 0.6 s, then `hide_seconds` 0.8 → 0.4 s. A sniper budget change is
not pre-approved.

### 2.18 Fighters hold the lower corridor; the §20 wave (t18)

In Assault only, a fighter's **granted `TARGET_MARKED` claim** (Ph14 t4's mark reaction, `fighter_brain.gd` `_answer_marks()` /
`_land_mark_grant()`) flies its flank pass on the **lower** lane: in `_derive_pass()`, when the pass is a reaction FLANK from a mark and
`_corridor().has_area()`, the lane is `l = −h × lane` (below the player, h = UP in the corridor) instead of `+h × lane`, so the start point S lies
lower-left or lower-right of the player — "fighters occupy the lower-left / lower-right corridor" (§20). Mirror of the existing rule: if the
lower lane does not fit above the corridor bottom (`anchor.y + |l| + hull > rect.end.y`), the ahead lane is used. Boost / bomber / corvette
reactions and Open Space are unchanged. The reaction is still spent at the RUN_IN latch it shaped (Ph14 rule).
**Level 1:** the deep_space 29.0 s wave (`level_1_director.gd` ≈ :549–553: snipers at (−260, −400) and (260, −400), a fighter at (0, −400) +0.3 s)
gets `.group(&"s20")` on its two snipers and its fighter (not the twin pair); trigger, offset and delay unchanged.
Tests: hand-ticked Assault rows — a mark grant gives a lower-lane pass on the granted side (pass_lane.y > 0, S below the player), the bottom-edge
mirror, a comms-null control on today's lane; a replay row `tests/integration/test_assault_sniper_fighters.gd` over deep_space 28–42 s
(`level1_slice_replay.gd`, rule-1 clock) asserting: every sniper round fired from inside the view, the fighter's first counted latch after a
mark is a lower flank (print it), and the same slice without the group flies today's lane; plus a printed count of sniper HIDE legs in the
slice (the §20 leave-and-return; asserted ≥ 1 only if t17's rows show the budget allows it in this wave, else the print says why).
Every level-1 fighter density (shots ≤ 1.25×), deadline and pin row green unedited. **Pre-approved lever:** group the 11.0 s / 13.5 s
sniper + fighter waves instead of 29.0 s, if 29.0 s turns a gate red.

### 2.19 Carrier: enter, hold partly in view, leave (t19)

**Changes a recorded decision** (Ph10 t6: Assault CROSS, "no budget, no DISENGAGE"). Owner choice 5. Open Space unchanged.
Assault phases (appended): **ENTER_VIEW** — today's descent, `assault_cross_speed` 90 px/s straight down with the sway, until the hull centre
reaches `hold_y`; **HOLD** — `hold_y = view.position.y + assault_hold_view_frac × view.size.y` (new, 0.30 *(judgement)*) read every tick from
`EnemyWorld.view_rect()`; `vy = clamp((hold_y − y) × HOLD_GAIN, −assault_max_speed, assault_max_speed)` (110 px/s cap, so a camera pan never
drags the hull faster); the x sway exactly as today (leash ±30 px round the spawn x, keep the player in a live battery's arc); for
`assault_hold_seconds` (new, 14.0 s *(judgement)*); **LEAVE** — straight down at `assault_max_speed` until the root's existing free below the
world rect. **The hold clock is advanced by `Carrier._physics_process`** (beside the free check), so an EMP window never lengthens the life.
PANIC in Assault (core exposed) applies its weapon factors as today and starts LEAVE at once. EMP: ENTER_VIEW / LEAVE keep today's boost down;
during HOLD the hull holds (no downward boost). Hangars, weapons and "nothing fires with the hull centre outside the view" are unchanged.
**Worst life** ≈ ENTER_VIEW ≤ 4.5 s + HOLD 14 s + LEAVE ≤ 13.5 s ≈ 32 s (against 20.61 s today), measured, not computed, through
`tests/helpers/level1_carrier_timeline.gd` (its numbers re-derived for the hold). planet_approach's carrier spawns at 65.0 s of a 110 s DURATION
section; it must be gone before the section ends (cloud_descent is `ENEMIES_CLEARED`, and a live carrier in the container would hold it).
Tests (`test_carrier.gd`, Assault): holds with the hull partly in view while a camera stub pans down 380 px (hull centre inside the view every
tick of HOLD); the sway keeps a moving player in a battery arc as today; leaves after the hold and is freed below the rect; an EMP chain during
HOLD does not lengthen the life; PANIC starts LEAVE; Open Space rows bit-identical; `_carrier_column_conflicts()` re-run with the new life (every
lit column at least the sweep + a beam's width away while it lives, now including the 98.0 s set if the life reaches it); the spill-over row
"never alive at planet_approach's end"; `EXPECTED_PH10_CARRIER` pin green unedited. **Pre-approved levers, in order:** `assault_hold_seconds`
14 → 10 s; then `assault_hold_view_frac` 0.30 → 0.20.

### 2.20 Fortress and Dreadnought follow the view's vertical pan (t20)

The Ph12 deferral ("the Assault stadium following … the camera's vertical pan"; the fortress hold shares it). Owner choice 5 (second half).
- **Space Fortress:** `assault_hold_y` 180 (world y) is read as an offset from the **view top**: `hold_y = view.position.y + assault_hold_y`
  (at the resting camera view top = 0, so it is bit-identical there); the descent and the `core_exposed` bob are measured from that line; the
  line is followed at most at `assault_enter_speed` 90 px/s.
- **Dreadnought:** `assault_leg_high_y` 160 / `assault_leg_low_y` 400 become offsets from the view top the same way; x stays world-anchored (the
  camera pans x only ±100 px).
Tests: at the resting camera both are bit-identical to today (differential rows over their existing movement rows); with a camera stub panned
down 380 px the hull follows and stays in the view; `test_level1_fortress_section.gd`, `test_dreadnought_density.gd` (frozen fortress bounds)
and every fortress / dreadnought row green unedited. **Pre-approved lever:** cap the follow at `assault_follow_max` (new) 200 px below the
resting line. Update the Dreadnought `ENEMY.md` *Known Assault limits*.

### 2.21 Ram Corvette prediction pins (t21)

Built in Ph4: LINE_UP aims at P̂ = the player `Steering.clamped_lead_time(d, charge_speed, 0.15, 0.6)` ahead, kept inside the corridor;
APPROACH offsets `assault_side_offset` 240 px to a side, so the charge is diagonal. New rows in `test_ram_corvette.gd` (Assault harness, with an
Open Space twin where meaningful): a player moving +x at 300 px/s → the frozen charge point lies ahead of the player along +x by
`lead × 300` (± 1 tick of motion) and the charge heading is diagonal (20°–60° off vertical); the same for −x and for a diagonal player
(212, 212); a stationary-player control has no lead; the charge point is inside `inner_rect()`. No production change unless a row fails (then
`Result: ESCALATE`, it is not a pin task any more).

### 2.22 Level 1 adopts squads for sniper pairs and ram groups (t22)

Owner choice 7. Add `.squad(&"<wave id>")` to level 1's sniper pairs (deep_space 0.5 / 11.0 / 29.0 s; planet_approach 44.0 / 65.0 / 75.0 /
92.0 s; cloud_descent 32.0 (the four) / 53.0 / 62.0 s) and ram pairs / triples (every wave with more than one `b.ram()`; a support in such a wave
gets the same key and reads the board). Trigger, offset and delay never change. Run every level-1 gate; **drop the key from any wave that turns
a frozen gate red** and list it in the report (no other lever). A replay row prints, per grouped wave, the roles assigned and whether the pair
split sides. The pins gain a `squad` column only if the pin files compare the whole spawn dict (else no pin edit).

### 2.23 `BaseEnemy` to `global/` (t23)

Owner choice 8 (Ph1 deferral). Move `assault/scenes/enemies/base_enemy.gd` (+ its `.uid`, unchanged) to `global/entities/base_enemy.gd`;
`class_name BaseEnemy` unchanged, so `extends BaseEnemy` needs nothing. Update the path references (`test_base_enemy_debt.gd` :12,
`test_enemy_mover_single_writer.gd` :192 and the comments in ≈ 8 files, `docs/`). The roster directories stay where they are (97 test files
sweep them). `test_resource_uid_integrity.gd`, `test_project_load_integrity.gd` and the roster sweeps (`test_enemy_hurtbox_geometry.gd`
≈ :409, `test_enemy_contact_damage.gd` ≈ :219: their "non-entity file in the enemies directory" exception lists lose `base_enemy.gd`) green.
Never run the MCP `update_project_uids`.

### 2.24 Laser columns against AI enemies (t24, optional)

Ph8 t17 left it: swarm drones and the missile corvette still die in lit level-1 columns (deep_space 22–23 kills, planet_approach 5). If gate room
remains after t1–t23: a measured row (`level1_slice_replay.gd` with `light_lasers`) printing kills per section, and **one lever**: the swarm's
Assault `laser_wall` avoidance weight (a config field) raised until deep_space kills halve, every level-1 gate green unedited. If no room or the
lever fails a gate: record the kills as accepted in `DECISIONS.md` and stop.

### 2.25 Documentation and phase close (t25)

Run the `updating-project-docs` skill over everything t1–t24 changed: `CLAUDE.md` (the rails paragraph, `WORLD_SCALE`, the new gates, the sniper
/ carrier / squad / channel rules), `docs/architecture/modules/assault.md` / `global.md` (`LinearDrift`, `BulletPool` container, `EnemyWorld` exit
helpers, squads, the Assault channel), `docs/enemy-roster.md` (`.drift()`, `.group()`, no `.move()`), each touched `ENEMY.md` / `HAZARD.md`.
Append `## Phase 15 - as built (<date>)` to `DECISIONS.md`, write the dossier `docs/epics-done/cmug256uq0059m52wv34kmb52/` (`PRD.md`,
`SOURCES.md`, `REPORT.md`), run the gate and record the closing GUT time.

## 3. Build sequence

1. **t1** gate room (nothing else lands before it).
2. **t2** freeze the rail consumers' baselines.
3. **t3** delete level 2; **t4** `LinearDrift` + `.drift()` + asteroids; **t5** allies + Bonus Drone (after t4).
4. **t6**, **t7** delete the rail fallbacks (after t3; independent of t4 / t5).
5. **t8** delete `EnemyPathMover`, the movement resources and the rail surface; the no-rails sweeps (after t3–t7).
6. **t9** spawn placement through the provider (after t8: one `_spawn_ship()` edit at a time); **t10** pool container; **t11** shared exit +
   camera-despawn sweep (after t8); **t12** lifetime sweep (independent).
7. **t13** squads on `BaseEnemy`; **t14**, **t15** roles (after t13 and t7, which edits the same brains' `on_suspended()`).
8. **t16** Assault channel; **t17** sniper view rules and HIDE (after t6 and t14: the same sniper files and firing-point filter);
   **t18** fighter lower lane + the §20 wave (after t6, t16, t17).
9. **t19** carrier hold (after t9: both edit `carrier.gd`); **t20** fortress / dreadnought (after t9); **t21** ram pins (independent).
10. **t22** level-1 squads (after t14, t15, t18); **t23** `BaseEnemy` move (after t13, t22, to avoid merge churn in the same file);
    **t24** laser-column lever (optional, last); **t25** docs and close (after all).

## 4. Test plan

Each design section above lists its rows; this section holds the shared budget and the cross-cutting gates.

### 4.1 Gate-time allotments (GUT `Time`, two-run interleaved means)

| Task | Allotment | Notes |
|---|---|---|
| t1 | −12 s required, −18 s target | rules 1–4 only |
| t2 | 0.2 s | data rows |
| t3 | ≤ 0 | deletes rows |
| t4 | 1.0 s | 40-line differential at 1/60 s for 6 s, hand-ticked |
| t5 | 0.5 s | 13-line differential |
| t6, t7 | ≤ 0 each | deletes rail rows; the new `suspend_ai()` rows ≤ 0.1 s |
| t8 | ≤ 0 | deletes `test_enemy_path_mover.gd`; two source sweeps ≤ 0.2 s |
| t9 | 0.5 s | differential over every level-1 line × 4 offsets, no physics |
| t10 | 0.3 s | |
| t11 | 0.2 s | bit-identical fold; the probes re-run unchanged |
| t12 | 0.3 s | `get_state()` reads only |
| t13 | 0.5 s | |
| t14 | 2.0 s | seeds × three families, dual mode |
| t15 | 2.0 s | |
| t16 | 0.5 s | |
| t17 | 2.5 s | 60 s panning runs; probes re-run once (memoised) |
| t18 | 2.0 s | one 14 s slice twice (grouped / control) at 16× |
| t19 | 2.0 s | timeline re-measure, panning hold, column conflicts |
| t20 | 1.5 s | |
| t21 | 0.5 s | |
| t22 | 1.0 s | |
| t23 | 0 | |
| t24 | 1.0 s | optional |
| t25 | 0 | |

Sum ≈ 21 s of spend against ≥ 12 s freed plus the deleted rail rows; a task over 1.5 × its allotment stops and reports. The phase closes under
237 s or it reports which optional task (t24, then t22, then t20) was dropped.

### 4.2 Cross-cutting gates every task keeps green

`test_enemy_mover_single_writer.gd`, `test_config_instance_isolation.gd`, `test_enemy_contact_damage.gd`, `test_contact_hitbox_geometry.gd`,
`test_enemy_hurtbox_geometry.gd`, `test_entity_sprite_transparency.gd`, `test_signal_emit_arity.gd`, `test_resource_uid_integrity.gd`,
`test_project_load_integrity.gd`, `test_suite_integrity.gd`, every `test_level1_*` file, `test_engagement_deadline.gd`,
`test_sector_hub_patrol.gd`, `test_emergent_strike_group.gd`, `test_enemy_dual_mode.gd`, and `scripts/check-test-leaks.sh` clean.

## 5. Risks

1. **Longer Assault lives move the level gates** (carrier hold, sniper grace / hide, roles that wait). Mitigation: every new behaviour is
   budget-gated or bounded; measured exits through the memoised probes; named pre-approved levers per task; a red gate with no lever → ESCALATE.
2. **The Assault channel turns reactions on** for every family on a grouped line. Mitigation: opt-in per line, one wave this phase.
3. **Asteroid bit-identity** if the unfrozen `AsteroidBase` physics moves a rock: the differential row decides; lever in §2.5.
4. **Deleting rails deletes tests**: each deletion task lists every removed row; nothing that pins non-rail behaviour goes.
5. **Two recorded decisions change** (Ph4 sniper rect / break, Ph10 carrier CROSS): logged in `DECISIONS.md` with the §20 reason.
6. **Fortress follow** could crowd a low-flying player in the boss fight: lever `assault_follow_max`.
7. **Gate time**: t1 must free ≥ 12 s; otherwise the owner drops optional tasks.
8. **Nothing is play-tested**: whether the sniper's corner return reads, whether the held carrier feels like an arena, whether low-lane
   fighters are visible — headless tests cannot settle these.

## 6. Out of scope

- Attack tokens / turn-taking between squads, morale (Phase 16); difficulty tiers (Phase 16).
- New level-1 content: placed gravity wells, anomalies, minefields, jammers, EMP zones or structures (the capability exists: each spawns through
  `WaveBuilder` with `world_anchored_x` in the spawn step); the Dreadnought's level placement (a third allowlisted persistent-ordnance
  `ENEMIES_CLEARED` exception would be needed). Owner may ask for any later.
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
| R3 | Formation helpers are spawn layouts only → roles for every remaining type (I §35) | t13, t14, t15, t22; structures / bosses / Mine Layer / Hacker / Tender / Twin pair join no role (documented: own coordination or solo by design) |
| R4 | Dynamic groups and regrouping project-wide (I §17) | t13–t15 (`_reassign()` contraction, survivor LEAD); Open Space REGROUPING exists (Ph14) |
| R5 | §20 Sniper + Fighters | t16, t17, t18 |
| R6 | §20 Carrier partly inside the corridor | t19 (and t20 for the other capital ships) |
| R7 | §20 Ram predicts horizontal / diagonal movement | t21 (built Ph4) |
| R8 | Same machine in both modes (I §20, §1.3) | Ph1–Ph14 + bit-identity rule; t14 / t15 roles in both modes where the choice exists |
| R9 | Assault compatibility layer for the whole roster (I §34) | Ph1 constraint; t17 plans inside its bands; Carrier / Fortress / Dreadnought / Bonus Drone documented exceptions (t19, t20, t5) |
| R10 | Scrap camera-edge despawn, Assault side (I §38) | t4, t5, t8, t11 (sweep) |
| R11 | World-aware lifetime for every enemy projectile (I §12) | t12 (gate; controller exists since Ph1); owner / player distance out of scope |
| R12 | Remove magic-number coupling (I §31) | t11 (`EXIT_OVERSHOOT`), t5 (bonus drone), t9 (laser column y), t6 (`RAIL_SPAWN_OFFSET`), t20 (fixed world-y holds) |
| R13 | E Part 1 §7: path mover, spawn placement, `WORLD_SCALE`, pool container | t8, t9, t10 |
| R14 | E §7 others (sprite flip, death print, gunship parking) | done earlier (Ph1, Ph10); nothing left |
| R15 | Every enemy tested in both modes (I §40) | existing dual-mode rows; Bonus Drone Assault-only by design (Salvage Drone is its Open Space form) |
| R16 | Level timing mostly intact | t2 pins + every frozen gate unedited; t3 deletes an unreachable level |
| — | Ph1 deferral: `BaseEnemy` to `global/` | t23 (owner choice) |
| — | Ph8 deferral: laser columns killing AI | t24 (optional) |
| — | Ph6–Ph9, Ph12 deferrals: Assault placements, Dreadnought placement | out of scope (§6), owner may ask |
| — | Ph14 deferral: Assault channels | t16 |

## 8. Owner choices (defaults taken)

1. Retire `EnemyPathMover` entirely (vs keep for asteroids / allies)? **Default: retire** (t4–t8).
2. Delete the rail fallbacks now (vs Phase 17)? **Default: now** (t6, t7).
3. Delete level 2 (vs migrate)? **Default: delete** (t3).
4. Sniper fires only from inside the view, hides off-view between shots (changes Ph4)? **Default: yes** (t17).
5. Carrier ENTER → HOLD → LEAVE (changes Ph10 CROSS); Fortress / Dreadnought follow the vertical pan? **Default: yes, yes** (t19, t20).
6. Assault channel opt-in per line, one wave this phase? **Default: yes** (t16, t18).
7. Level-1 sniper pairs and ram groups get squad keys where the gates stay green? **Default: yes** (t22).
8. Move `base_enemy.gd` to `global/entities/`? **Default: yes** (t23).
9. New Assault placements and the Dreadnought placement? **Default: none this phase** (§6).
