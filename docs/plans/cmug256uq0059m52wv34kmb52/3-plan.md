# Enemy rework, phase 15: strict, editor-authored Assault levels (routes, cues and a timeline editor)

Plan stage, task `cmug256uy005hm52w6djlk4ut`, epic `cmug256uq0059m52wv34kmb52`. **Revision 6 (2026-12-17), a change of direction.** The owner's
latest review (CHANGES_REQUESTED) replaces the phase's goal: *"I want level to be strict and all enemies to move in strict paths … so players can replay
levels and improve their skills. Dynamic movement is great for open space … but for scrolling shooter we need predictability and strict movement
rules"*, with *"a bit different wave builder … with an ability to put everything on the godot ui, with paths to draw and timer setup"*. Revisions 1–5
planned the opposite (retire the path mover, Assault enemies fly their Open Space AI under a corridor constraint); that design is withdrawn, and §8
answers every earlier review finding against the new one. Code read at `fb58861`. Builds on `1-context.md` (inventory, requirements R1–R16) and
`2-research.md` in this directory, on `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` Phases 1–14, and on a small new web check (§2.1).
Tasks are `t1`–`t26` in `tasks.json`; **design section 2.(N+1) belongs to task tN** (2.2 → t1 … 2.27 → t26).

## Summary for the owner

**What changes for the player.** Assault levels become fixed and learnable. Every ship in a level flies a path you drew, at speeds and pauses you set, and fires when the timeline says. Aimed shots and the ram's charge still aim at where you are, as in classic shooters, and nothing else reacts to you. Play the same way and the level plays out the same way. Level 1 keeps its sections, its wave times and where each ship appears; the paths it gets at first are simple default shapes per ship type, meant for you to redraw. Bosses keep their own fixed patterns (the fortress descends, holds and bobs), and their escorts launch on drawn paths. Open Space is untouched: its enemies keep all the AI from phases 1–14.

**What gets built.** (1) A level file you edit in the Godot editor: sections, waves with trigger times, and one path per spawn, drawn with Godot's normal path tool, with pauses ("stops") and action markers ("fire a burst here", "take the sniper shot here", "launch the drones here") set in the Inspector. (2) A timeline panel at the bottom of the editor: scrub or play the level clock and see every ship's position, jump between waves, add a wave or a ship from a template, mirror a path, and see rule warnings as you edit. (3) Runtime pieces that fly the paths exactly and run the level clock on physics ticks, so a level cannot drift with frame rate. (4) An action set for every ship type level 1 uses. (5) Level 1 converted to the new format. (6) Automatic rule checks on every level: no ship appears or vanishes on screen, nothing fires from off screen, a "kill everything" section can actually be cleared in time, no path runs through a lit laser column, density stays inside a budget you can edit. Tests check these rules, not the level's content, so editing the level never breaks the test suite as long as the rules hold.

**Left out.** Dynamic squads, roles and squad messages in Assault (they stay in Open Space). Difficulty variants of a level (phase 16). Nobody here can open the editor, so the timeline panel and the drawn overlays are built and logic-tested but never seen; you are the first to use them. Nothing is play-tested.

**Main risks.** The default paths are guesses and will feel stiff until you redraw them. The editor panel may need a fix-up round once you try it. Retiring level 1's AI checks leaves level 1 unguarded on pacing until its conversion lands (about two-thirds of the way through). Converting about 300 spawns is mechanical, but big.

**Your choices (default taken in brackets):**
1. Bosses keep their own fixed movement and attack patterns, and everything else in a level flies a drawn path? [yes]
2. A path is fixed in the world once its ship appears, starting from wherever the screen is at that moment (today's rule). The alternative is "glued to the screen", but because the camera follows you, a glued enemy would move with you and you could barely dodge it. [fixed in the world]
3. Aimed shots and aimed charges (ram, drones) aim at you at the moment they fire, so they are fair and readable but differ with your position. The alternative is fixed directions only. [aimed allowed]
4. Retire level 1's AI timing checks at the start, to make room in the test-time budget (frees about 25–30 s)? [yes]
5. Tests check rules, never level content, so your edits never fail the suite unless they break a rule? Density limits live in a file you can edit. [yes]
6. Keep the Assault halves of the enemy AI in the code, unused by levels, for the phase 17 cleanup to decide? [keep]
7. Delete the unreachable level 2 rather than convert it? [delete]
8. An EMP freezes a path-flying ship in place for its stun, after which it resumes its path? [yes]
9. Coordinates in the new format are screen pixels (1280 × 720) instead of the old half-size design units? [pixels]

## For every task

- **The phase in one line:** an Assault level is data the owner draws in the Godot editor. Every non-boss ship in a level flies an authored
  **route** (a `Curve2D` in screen pixels, with stops and cues) on a physics-tick clock. Its brain is suspended for its whole life, it uses no RNG,
  and it fires only through cues. Open Space is unchanged.
- **Names (the owning task after each):** `EnemyRoute` (Resource: curve, `speed`, `stops`, `cues`, `face`, `ease_legs`, t2), `RouteStop` / `RouteCue`
  (Resources, t2), `RouteTimeline` (pure math, t2), `RouteSample` (t2), `RouteFollower` (Node, the only writer of a route ship's position and
  rotation, t3), `AssaultFrame` (static helper: the anchor origin, t3), `RouteActions` (RefCounted base, one subclass per family, t4),
  `RouteSpawnAnchor { VIEW_AT_SPAWN, WORLD_X_VIEW_Y, WORLD }` (append-only, t3), `LayoutMotion { ROUTE, OWN }` (append-only, t6), `AssaultLayout` /
  `LayoutSection` / `LayoutWave` / `LayoutSpawn extends Path2D` / `LayoutEvent` (`@tool`, t7), `LayoutCompiler` (t7), `LayoutLint` / `LintIssue`
  (t8), `LayoutBudget` (Resource, t8), `LayoutTimelineModel` (t9), plugin `addons/assault_layout/` (t9); `ArenaCamera.follow_offset()` (t3);
  `WaveManager.advance()` / `spawn_position()` / `level_seed` (t5), `WaveManager.spawn_now()` / `live_spawn()` (t6). Folders: runtime under
  `assault/scenes/systems/routes/`, layout under `assault/layout/`, per-family actions beside each enemy as `<family>_route_actions.gd`.
- **Coordinates.** A route's points are **view pixels**: (0, 0) is the top-left of the 1280 × 720 view frame the route is anchored to, +y down. No
  `WORLD_SCALE` in anything new. World = `AssaultFrame.origin(tree, anchor)` + point. `VIEW_AT_SPAWN` (default) = the camera's follow offset at the
  spawn tick (**shake excluded**: `ArenaCamera.follow_offset()`); `WORLD_X_VIEW_Y` = (0, follow_offset.y); `WORLD` = (0, 0). Once a ship spawns, its
  route is fixed in the world: the camera's later pans do not move it. The Assault world is the fixed 1480 × 1480 square x −100…1380,
  y −380…1100; `EnemyWorld.view_rect()` is what the camera shows; `EnemyWorld.projectile_world_rect()` is that square + 64 px.
- **Clock.** Level time advances in `_physics_process` only (t5): `WaveManager.advance(delta)`, delayed spawns counted in ticks (no
  `SceneTreeTimer`), `LevelDirector` durations and the ENEMIES_CLEARED timeout in physics time. A route's clock is its `RouteFollower`'s accumulated
  physics delta. A process-disabled ship (the player's EMP stun) pauses its route clock.
- **Route ships are never AI-driven.** `RouteFollower` runs today's suspension sequence (`set_physics_process(false)` on the actor, the
  `AIStateMachine` node disabled, `suspend_ai()`), then writes `global_position` / `rotation` every physics tick. `on_suspended()` must not start any
  self-timed fire: each family task deletes its own rail fallback weapon and its `rail_*` config fields.
- **Cues are the only way a route ship acts.** A cue = (time since spawn, or a stop index + offset) + action name + params. `RouteActions.describe()`
  returns each action's `duration`, `needs_stop`, `fires`, `ends_route` (a dash) and `ordnance_tail` (seconds a launched thing outlives the cue,
  INF = never). Actions run on the follower's tick (their only clock), aim at the player's position (plus an optional linear lead) **at the moment
  they fire**, fire only with the hull inside `EnemyWorld.view_rect()` (else the round is skipped, never queued), and draw no random numbers (fixed
  fans only).
- **Determinism rule.** Same level + same player trajectory ⇒ the same enemy positions, rotations, fire times and directions, on any frame rate.
  WaveManager stamps `rng_seed` on every spawned brain from `(level_seed, section index, wave index, entry index, slot)` (bosses and wreck rolls use
  their brain rng).
- **Tests check rules, not content.** No gate pins a level's waves, offsets or paths after t20; `LayoutLint` errors fail the gate; density ceilings
  live in the owner-editable `LayoutBudget` resource.
- **Bosses and structures** spawn with `LayoutMotion.OWN` (placed at the route's first point, their own Assault logic). Lint allows OWN only for the
  allowlist in §2.9 (rule L7).
- **Frozen gates.** Level-1 AI gates are retired only where §2.2 (t1) or §2.21 (t20) lists them by file and row. Every other existing gate stays green.
  Open Space and hub rows are never edited. Brain-level Assault-harness rows stay (the code stays, owner choice 6).
- **Tests:** GUT under `tests/`; read `tests/README.md` first (save sandbox, signal arity, LevelDirector coroutine leaks). Prefer pure-math and
  hand-ticked rows (`dt = 1/64` is exact in binary). A row that asserts "every X" also asserts X happened at least N times. Run
  `scripts/check-test-leaks.sh` after touching anything that awaits. Gate output < 1 MiB.
- **Gate time:** GUT `Time` ≤ 240 s hard, 237 s escalation line. Each task records an interleaved before / after pair in `tests/README.md` → *Gate
  time* and stays within its allotment (§4.1) × 1.5; beyond that, it stops and reports.
- **Conventions:** signals declared with their arity; per-frame output behind `OS.is_stdout_verbose()`; never hand-type or copy a `uid://` (leave
  references UID-less or mint one, `tests/README.md`); flat `.tres` configs; a new tuning number is a config or resource field, not a literal; every
  `@tool` script guards editor-only drawing with `Engine.is_editor_hint()` and must also load and run headless (GUT loads it,
  `test_project_load_integrity.gd`).
- **Logging:** a deviation a later phase depends on goes in `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` under `### Phase 15, built in tN`.
  A structural change runs the `updating-project-docs` skill. Numbers marked *(judgement)* are untested starting values: say so where you write them.

## 1. Problem

Assault is a scrolling shooter, and its fun is learning a level. Phases 2–12 moved every level-1 enemy onto its own AI under a corridor constraint, so
a sniper picks a new spot each run, a fighter's pass depends on where the player was, and squads re-plan around the player. That suits Open Space; in
Assault it makes a level unlearnable. Brain rngs are randomised (`rng_seed` 0), spawn delays run on `SceneTreeTimer`s and the wave clock on
`_process`, so even the spawn times drift with frame rate. On top of that, level 1 is 1126 lines of `WaveBuilder` calls: no one can see a wave without
reading code, and the old path tool (`EnemyPathMover` with code-built `MovementResource`s, 640 × 360 units × `WORLD_SCALE`) cannot express "fly here,
stop, shoot, leave". The owner asks for strict, drawn paths, timers set in the editor UI, and predictable enemies.

What stays: every machine (hulls, parts, armour, shields, weapons, art, the three bosses' phase ladders), Open Space and its AI, the section structure
of level 1 and its trigger times.

## 2. Design

### 2.1 Scope check, the change of direction, and research (context for every task)

**Changed by the owner (2026-12-17).** The phase's original scope assumed Assault runs the Open Space AI under a corridor (ideas §34, §35, §17, §20 as AI
patterns). The owner reverses that for Assault. What survives, re-expressed for strict levels:

- §41 Phase 7 "replace old wave movement with spawn layouts": now *with authored routes*, not AI.
- §38 "scrap camera-edge despawning": a route ship is freed at its route's end (rule in §2.4), never by a camera cull.
- §12 world-aware projectile lifetime for every enemy projectile: kept (t25).
- §31 magic-number coupling: route timing is data (length / speed + holds), coordinates are pixels, no `WORLD_SCALE` in movement.
- ENEMIES.md Part 1 §7: `EnemyPathMover` replaced, spawn placement through one helper, `BulletPool`'s grandparent lookup (t24).
- §20 patterns: authored as routes and cues in level 1 (t21).

Dropped for Assault (Open Space keeps them): §34 corridor AI for the whole roster, §35 / §17 dynamic roles and regrouping, Assault squad messages.

**Already true and reused.** The rail suspension sequence (`EnemyPathMover._ready()`: actor physics off, `AIStateMachine` disabled, `suspend_ai()`,
contact armed); `SpawnEntryResource` / `WaveResource` / `LevelSection` / `LevelDirector` / `WaveManager` / `ScoreTracker` plumbing; `FormationResource`
slot offsets and delays; each family's fire seams on the root (`Bomber.drop()`, `MineLayer.drop_mine()`, `MissileCorvette.fire()`,
`HackerFrigate.fire_dart()`, `Carrier.pulse_ring()`, `LaserTender.launch_pair()`, `TwinLaserPair.launch()`, the sniper's `SniperTelegraph`, the
fighter's `AimedPool` / `ForwardPool`, the Gatling's `StreamPool`, the razor's `BulletPool`); `AssaultDrift` for structures; `EnemyWorld`.

**Research (new, 2026-12-17; plus `2-research.md`).**

| Finding | Tradeoff | Typical values | Source |
|---|---|---|---|
| Coroutine or timer-based stage events broke a shmup's replay system; the developer moved stage events onto a deterministic clock and made them editable in the editor | ticks, not timers, everywhere a level decides anything | one fixed tick | 124sangaming devlog "Stage Code Revamped (While Making the Replay System Work)" (itch.io; 403 even through `scripts/fetch-page.sh`, read from the search summary only) |
| Practitioners store stage data as "wait N s, place enemy E on path P with speed curve S"; paths are reusable and referenced | a path library reused by many spawns; per-spawn speed | constant speed or a slow-down curve | shmups.system11.org "How do *you* organize level data and shot patterns?" |
| A timeline spawn-schedule editor (scroll the level, place spawns on a time axis) was the level-design tool of a Pico-8 shmup, with a separate behaviour tool | build the timeline view, not only per-path editing | — | lexaloffle.com BBS post (pid 148827) |
| Godot: a `Path2D` child of the moving enemy moves with it, a common pathing bug | routes live in the level, never under the ship | — | forum.godotengine.org "Technical discussion (tips) on designing a bullet hell" |
| Constant speed along a Bézier needs `Curve2D.sample_baked(t × get_baked_length())`, not the raw t | bake once per route; `bake_interval` 5 px default | 5 px | docs.godotengine.org/en/4.6/classes/class_curve2d.html |
| No Godot plugin found that previews Path2D waves on a timeline | build our own thin `EditorPlugin` | — | Godot asset library search (Spawner Plugin, Path & Wave Designer, BulletUpHell) |

*(judgement)* Aimed shots against fixed paths are the genre norm (fixed patterns, aimed bullets); a fully fixed-direction level is the alternative (owner
choice 3).

### 2.2 Gate room: retire level 1's AI replay gates (t1)

GUT closed Phase 14 at 233.82 s (one `verify.sh` run; ceiling 240 s, escalation line 237 s). This phase adds ≈ 15.6 s of new rows (§4.1) and in
t20 retires the rest of level 1's AI gates. t1 makes room first by retiring the level-1 gates that **replay the AI** (owner choice 4). They become
meaningless the moment level 1 is strict, and they are the suite's slowest files.

**Retire in t1 (delete the file or the named rows):**
- `test_level1_fighter_fire_density.gd`: the three measured `WaveManager` runs. Keep its schedule row only if it reads no AI; else delete the file.
- `test_level1_fighter_exit.gd`, `test_level1_specialist_exit.gd`, `test_level1_drone_exit.gd`, `test_level1_ph8_attacks.gd`,
  `test_level1_ph9_attacks.gd` (whole files).
- Every row that replays a level-1 slice through `tests/helpers/level1_slice_replay.gd` in `test_sniper.gd`, `test_ram_corvette.gd`, `test_bomber.gd`,
  `test_mine_layer.gd`, `test_missile_corvette.gd`, `test_support_ship.gd`, `test_heavy_gunship.gd` and `test_twin_laser_drones.gd` /
  `test_laser_tender.gd` if present (the "attack-in-budget from every level-1 spawn class" rows). The family's other rows stay.
- The lit carrier replay row of `test_level1_heavy_spawns.gd` (the one calling `level1_slice_replay.gd` with `light_lasers`).

**Not in t1** (arithmetic rows, cheap; t20 retires them with the conversion): `test_engagement_deadline.gd`, the `test_level1_*_spawns.gd` pin and
density files, `test_level1_laser_columns.gd`, `tests/helpers/level1_drone_concurrency.gd`, `specialist_exit_probe.gd`, `ph*_exit_keys.gd`.

**Measure.** Two interleaved runs before (B, on a clean `git archive HEAD` copy) and two after (A), with `scripts/gate-time.sh`. Record B, A and the freed
F = B − A in `tests/README.md` → *Gate time*. **Required: F ≥ 12 s** (the tasks before t20 add 12.8 s, so 233.82 − 12 + 12.8 = 234.6 s stays
under the 237 s line; expected 25–30 s: fire density ≈ 18 s, the exit replays ≈ 10 s, the attack
replays ≈ 5 s). If F < 12 s, stop with `Result: ESCALATE` and the measured table. Delete `level1_slice_replay.gd` only if no caller remains; else
leave it for t20. Update `CLAUDE.md`'s gate list for every retired file (one line each: "retired in Phase 15 t1, level 1 is strict"). Log the list
in DECISIONS.

### 2.3 Route data and timeline math (t2)

`assault/scenes/systems/routes/enemy_route.gd` — `class_name EnemyRoute extends Resource` (flat apart from the curve and two typed arrays; it is never
privatised, so `test_config_instance_isolation.gd` does not apply):

| Field | Type | Default | Meaning |
|---|---|---|---|
| `curve` | `Curve2D` | — | points in view pixels, (0,0) = anchor frame top-left; point 0 is the spawn point |
| `speed` | float | 240.0 | px/s along the curve on the first leg *(judgement)* |
| `stops` | `Array[RouteStop]` | [] | pauses at curve points |
| `cues` | `Array[RouteCue]` | [] | actions. `RouteCue` is plain data defined here in t2 (`time`, `stop`, `offset`, `action`, `params`, see the next paragraph); t4 gives cues their behaviour |
| `face` | enum `RouteFace { TRAVEL, FIXED, PLAYER }` (append-only) | TRAVEL | rotation rule |
| `face_angle` | float | 0.0 | radians, for FIXED (the sprite convention of `EnemyMover.sprite_forward_angle_of()` is applied by the follower) |
| `ease_legs` | bool | false | each leg eases in and out (smoothstep on arc length), same leg time |

`RouteStop` (Resource): `point: int` (curve point index, 1 … n−2; the first and last points cannot be stops), `hold: float` (s, ≥ 0),
`speed_after: float` (0 = keep the current speed).

`RouteCue` (Resource, data only in t2): `time: float = -1.0` (seconds since spawn; used when `stop` < 0), `stop: int = -1` (index into
`route.stops`; fires at that stop's arrival + `offset`), `offset: float = 0.0`, `action: StringName`, `params: Dictionary` (flat values only).
`RouteTimeline.cue_time(cue) -> float` resolves it (−1 when the stop index is invalid).

`RouteTimeline` (`route_timeline.gd`, `RefCounted`, built once per route: `RouteTimeline.new(route)`; bakes the curve once):
- `total_time() -> float` = Σ leg length / leg speed + Σ holds.
- `sample(t: float) -> RouteSample` with `position` (view px), `heading` (radians of travel, the last non-zero heading while held), `speed` (px/s, 0 while
  held), `leg: int`, `holding: bool`, `done: bool` (t ≥ total_time). t is clamped to [0, total_time()].
- `time_at_stop(i) -> Vector2` (arrival, departure), `time_at_point(i) -> float`, `length() -> float`.
- `mirrored() -> EnemyRoute` (x' = 1280 − x on every point and handle, `face_angle` negated, cues copied) and `translated(offset) -> EnemyRoute`.
- Constant speed: arc length via `Curve2D.get_baked_length()` / `sample_baked()`, with the offset of each curve point along the baked length via
  `get_closest_offset(point)`. Heading from `sample_baked_with_rotation()`.

**Tests (`tests/unit/test_route_timeline.gd`, pure, no tree):** a straight two-point route at 200 px/s: total time = length / 200, position at t/2 is
the midpoint within 0.5 px; a stop holds the position within 0.01 px for exactly `hold`; `speed_after` changes the second leg's time; `ease_legs` keeps
the total time and has speed 0 at a stop; heading follows the tangent and is kept while held; mirror and translate round-trip; boundary: t < 0 and
t > total clamp; a stop on point 0 or the last point is rejected (`push_error`, ignored); a one-point curve gives total 0 and `done`.

### 2.4 The Assault frame and the RouteFollower (t3)

**`AssaultFrame`** (`assault/scenes/systems/routes/assault_frame.gd`, static): `origin(tree, anchor: RouteSpawnAnchor) -> Vector2` per the anchor rules
in *For every task*; `view_size()` = (1280, 720). Add `ArenaCamera.follow_offset() -> Vector2` (returns `_follow_offset`, shake excluded). Outside
Assault (no arena), `origin()` returns `Vector2.ZERO` and the follower `push_error`s once (routes are Assault-only).

**`RouteFollower`** (`route_follower.gd`, `class_name RouteFollower extends Node`), added as a child of the ship before or after `add_child()`:
- Exports: `route: EnemyRoute`, `anchor: RouteSpawnAnchor` (default VIEW_AT_SPAWN), `origin_override: Vector2 = Vector2.INF` (set by launchers such as
  a carrier hangar, §2.18: the world origin to use instead of `AssaultFrame`).
- `_ready()`: resolve the actor (any `Node2D`; a `CharacterBody2D` gets the suspension sequence: actor `set_physics_process(false)`, an
  `AIStateMachine` child disabled, `suspend_ai()` when present); fix `_origin` once; place the actor at `origin + sample(0).position` and face it;
  build its actions via the actor's duck-typed `make_route_actions() -> RouteActions` (t4; null = no actions).
- `_physics_process(delta)`: `_t += delta`; write `global_position = _origin + sample(_t).position`; write `rotation` per `face` (TRAVEL: heading −
  `EnemyMover.sprite_forward_angle_of(actor)`; FIXED: `face_angle`; PLAYER: turn toward the player at `RouteActions.face_turn_rate` 3.0 rad/s
  *(judgement)*); fire due cues (t4); tick the actions.
- **The end rule** (replaces every camera cull for route ships): when `sample(_t).done`, the actor is freed at once if its hull rect (body shape AABB
  × global scale) does not intersect `EnemyWorld.view_rect()`. Otherwise it keeps moving along its last heading at its last non-zero leg speed (min
  `min_exit_speed` 120 px/s) until the hull leaves the view or its centre leaves `EnemyWorld.projectile_world_rect()`, then it is freed. A dash
  (§2.13) uses the same rule from its own end.
- An action may take over motion (`RouteActions.motion_override() -> bool`, then `override_position(delta) -> Vector2` and `override_rotation()`); while
  it does, the route clock still advances but the route is not sampled; an `ends_route` action finishes the route (no later cue fires).
- Process-disabled actor (EMP stun) ⇒ the follower does not run ⇒ the route clock pauses (inherited process mode). Nothing extra to build; a row
  pins it.
- Signals: `route_finished` (no arguments), `cue_fired(index: int)`.
- Read-only: `route_time()`, `origin()`, `timeline()`.

**Single-writer note.** A route ship's `EnemyMover` is halted by `suspend_ai()` and not stepped (actor physics off), so the follower is its only motion
writer, exactly as `EnemyPathMover` was. `test_enemy_mover_single_writer.gd` sweeps brains and mover-driven roots, not this node; no allowlist change.

**Tests (`tests/integration/test_route_follower.gd`, hand-ticked, `dt = 1/64`, an `ArenaCamera` rig with a settable follow offset):** the fixture enemy
on a route sits at the sampled point every tick (≤ 0.01 px); anchors: VIEW_AT_SPAWN uses the offset at spawn and ignores later pans, WORLD_X_VIEW_Y
and WORLD; camera shake at spawn does not move the anchor; its brain never ticks (a counting fixture brain stays at 0) and `is_ai_suspended()`;
rotation per `face` (TRAVEL against the fixture's `sprite_forward_angle_of`, compared with `angle_difference()`); the end rule frees off-view at
`total_time` exactly, keeps going when the end is in view (camera panned) and frees on leaving the view, frees at the projectile rect when the view
follows; a process-disabled actor's route time does not advance and resumes; boundary: a route of one point frees on the first tick when off view.

### 2.5 Cues and route actions (t4)

`RouteCue` (`route_cue.gd`, Resource, data written in t2): `time: float = -1.0` (seconds since spawn; used when `stop` < 0), `stop: int = -1` (index
into `route.stops`; the cue fires at that stop's arrival + `offset`), `offset: float = 0.0`, `action: StringName`, `params: Dictionary` (flat values
only: numbers, strings, StringNames, bools). Its firing time is `RouteTimeline.cue_time(cue)` (t2).

`RouteActions` (`route_actions.gd`, `class_name RouteActions extends RefCounted`), built by the ship's duck-typed `make_route_actions()`:
- `setup(actor: Node2D, follower: RouteFollower)`.
- `describe() -> Dictionary` — `{ action: { "duration": float, "needs_stop": bool, "fires": bool, "ends_route": bool, "ordnance_tail": float,
  "params": { name: default } } }`. Static data, also callable on a fresh instance off-tree (the lint and the editor call it without a live ship).
- `start(action: StringName, params: Dictionary) -> bool` (false = refused: unknown action, or a busy one-at-a-time action, logged when verbose),
  `tick(delta: float)`, `cancel()` (called on route end and on the actor's `tree_exiting`), `busy() -> bool`.
- Helpers every family uses: `player() -> Node2D` (group `player`, null-safe), `aim_point(lead_seconds := 0.0) -> Vector2` (player position + its
  `velocity` × lead when the player exposes one), `in_view() -> bool` (hull centre inside `EnemyWorld.view_rect()`), `fan(dir, count, spread_deg) ->
  Array[Vector2]` (fixed, symmetric, no RNG), `pool_fire(pool: BulletPool, from, dir, speed, damage)` (acquire, set direction, speed and damage, and
  set the round's `ProjectileLifetime` from its scene).
- **Generic actions every ship gets** (base class): `face_player(seconds)` (rotation turns toward the player at `face_turn_rate`, then returns to the
  route's `face`), `light(state)` (the ship's `StateLight` if present: OFF / CHARGING / ARMED …), `wait` (no-op, for preview labels).
- Default `BaseEnemy.make_route_actions()` returns a base `RouteActions` (generic actions only); allies and hazards return null.

**Cue firing.** The follower fires each cue on the first tick with `route_time() ≥ timeline.cue_time(cue)` (in time order; ties in array order),
calling `start()`. A refused start is skipped, never retried. A `fires` action's rounds are released only while `in_view()`.

**Tests (`tests/integration/test_route_cues.gd`, hand-ticked on the fixture enemy with a test `RouteActions` subclass that records starts and ticks):**
cue at a time fires on the first tick at or after it; cue on a stop fires at arrival + offset; ties keep array order; an `ends_route` action stops later
cues; refused starts are not retried; `cancel()` runs on route end and on the actor being freed mid-action; `fan()` is symmetric and identical across
calls; `aim_point()` with lead; `face_player` turns at the configured rate and returns; boundary: a cue after `total_time` never fires.

### 2.6 The deterministic level clock (t5)

- `WaveManager`: `_process(delta)` becomes `advance(delta)`, called from `_physics_process`. Delayed spawns (`_spawn_with_delay`'s
  `create_timer`) become a pending list of `{ due_time, spawn }` checked in `advance()` (same order as today for equal times). `waves_complete` still
  fires when the last wave triggers. Tests that call `_wm._process(x)` switch to `_wm.advance(x)` (sanctioned edit:
  `test_wave_squads.gd`, `test_fighter_squad.gd`, any other caller found by grep).
- `LevelDirector`: DURATION sections advance from `_physics_process`; `_wait_enemies_cleared()`'s timeout counts physics time (accumulated physics
  delta, still awaited per `_wait_tick`, the coroutine-leak seam unchanged); `_wait_for_child_exit_or_timeout()` likewise.
- `Level1Director`: its laser-column / skill-challenge / bonus-drone schedule runs from `_physics_process` (until t20 moves those events into the layout).
- **Seeds.** `WaveManager.level_seed: int = 0x5EED15` (export). Every spawned node whose `Brain` child has `rng_seed` gets
  `hash([level_seed, section_index, wave_index, entry_index, slot]) & 0x7FFFFFFF` (never 0) before `add_child()`; `section_index` is counted by
  `load_section()`.
- **Spawn anchor.** `WaveManager.spawn_position(tree, design_offset, world_anchored_x := false) -> Vector2` (static) replaces the inline camera read
  at `wave_manager.gd:194` and the director's bonus-drone math, using `ArenaCamera.follow_offset()` (shake excluded). The six entities that subtract
  the camera pan themselves keep doing so until their routes replace them; their `world_anchored_x` path calls this helper.

**Tests (`tests/integration/test_level_clock.gd`):** a WaveManager driven only by physics ticks triggers waves at the tick where accumulated physics
time first reaches the trigger, and its delayed spawn at trigger + delay to the tick; idle frames without physics ticks advance nothing (call
`_process` directly: no effect); the same section at a 4× and a 16× clock (time scale and physics ticks scaled together, step 1/60) gives the same
spawn tick list; seeds are stable across runs and differ per slot; a section's ENEMIES_CLEARED timeout fires after the physics-time timeout;
`spawn_position()` ignores `CameraShake`. `check-test-leaks.sh` clean.

### 2.7 Route spawning in WaveManager and WaveBuilder (t6)

`SpawnEntryResource` gains (all optional, defaults keep today's behaviour):

| Field | Type | Meaning |
|---|---|---|
| `route` | `EnemyRoute` | when set and `motion == ROUTE`, the spawn gets a `RouteFollower` |
| `anchor` | `RouteSpawnAnchor` | default VIEW_AT_SPAWN |
| `motion` | `LayoutMotion { ROUTE, OWN }` | ROUTE when `route` is set, else OWN |
| `spawn_name` | StringName | unique within the section; the compiler writes it (§2.8); cues reference spawns by it |
| `mirror` | bool | also spawn a mirrored copy (`route.mirrored()`), named `<name>_m` |
| `train_count` / `train_spacing` | int / float | N ships on the same route, `train_spacing` s apart |
| `rng_seed` | int | 0 = derived (§2.6) |

A route entry's spawn point is `AssaultFrame.origin(anchor) + route.curve` point 0. `base_offset` is ignored for route entries (the compiler sets it to
the same point in design units for any old reader). A `formation` on a route entry spawns one copy per slot with `route.translated(slot offset ×
WORLD_SCALE)` and the slot delay. This is the only place a formation and `WORLD_SCALE` meet, because `FormationResource` is in design units.

**Spawning one entry now.** `WaveManager.spawn_now(spawn: Dictionary, wave_index := -1) -> Node` spawns one entry dict at once through the same path
(container, seed, follower, `enemy_spawned`); the director's bonus drone and the launchers use it.

**Name registry.** `WaveManager.live_spawn(name: StringName) -> Node` (weak map, per section load, pruned on `tree_exited`) lets an action find its
partner (support ward target, twin pair, §2.16 / §2.17). `WaveManager` emits `enemy_spawned` for every route ship as today (ScoreTracker unchanged; a
route end without a kill is an escape, as for rails).

**WaveBuilder.** `SpawnConfig.route(r: EnemyRoute, anchor := VIEW_AT_SPAWN)`, `.cue(...)` convenience, `.named(name)`, `.mirrored()`, `.train(count,
spacing)`. Existing builders are unchanged, so every test that spawns through `WaveBuilder` keeps working.

**Tests (`tests/integration/test_route_spawning.gd`):** a route entry spawns at origin + point 0 with a follower; mirror and train produce the right
names, times and mirrored points; a formation on a route translates each slot's route by the slot offset × 2 and delays it; `live_spawn()` resolves a
live partner and returns null after it dies; seeds stamped; an OWN entry spawns exactly as today (differential row: position, no follower); the
existing `test_wave_manager*` / `test_wave_squads.gd` rows stay green.

### 2.8 Layout scenes and the compiler (t7)

A level's waves live in a scene the owner edits: `AssaultLayout` (root, `Node2D`, `@tool`) → `LayoutSection` (`Node2D`) → `LayoutWave` (`Node2D`) →
`LayoutSpawn extends Path2D` (+ `RouteStopMarker` / `RouteCueMarker` child nodes) and `LayoutEvent` (`Node2D`). All under `assault/layout/`.

| Node | Exports |
|---|---|
| `AssaultLayout` | `level_name`, `level_seed`, `budget: LayoutBudget`, `preview_time: float` (editor only), `preview_section: int`, `show_all_paths: bool` |
| `LayoutSection` | `section_name`, `end_condition` (LevelSection enum), `duration`, `enemies_cleared_timeout`, `background_phase`, `transition_in_duration` |
| `LayoutWave` | `trigger_time` (section-relative) |
| `LayoutSpawn` (`Path2D`; its `curve` is the route, drawn with Godot's own path tool) | `enemy: PackedScene`, `delay`, `speed`, `face`, `face_angle`, `ease_legs`, `anchor`, `motion`, `mirror`, `train_count`, `train_spacing`, `formation`, `initial_props` |
| `RouteStopMarker` (child of a spawn) | `point`, `hold`, `speed_after` |
| `RouteCueMarker` (child of a spawn) | `time` / `stop` / `offset`, `action` (an enum hint built in `_validate_property()` from the spawn's `describe()`), `params` |
| `LayoutEvent` | `trigger_time`, `kind: LayoutEventKind { LASER_COLUMNS, SKILL_CHALLENGE, BONUS_DRONE }` (append-only), `columns: PackedInt32Array`, `warn`, `active`, `challenge: SkillChallengeResource` |

**Frames.** Every section is drawn at its own place on the 2D canvas (the section node's position, e.g. x = 0, 1600, 3200 …). A spawn's route points
in view pixels = `section.global_transform.affine_inverse() * spawn.global_transform * curve point`, so the owner can drag a whole path by moving its
node or a whole section by moving the section. Compiled names: `<section>/<wave node name>/<spawn node name>` (unique; the lint checks).

**`LayoutCompiler.compile(layout: AssaultLayout) -> Array[LevelSection]`** (static; works on a freshly instantiated, off-tree layout): builds
`LevelSection` → `WaveResource` → `SpawnEntryResource` (route, cues from the marker children, stops), plus `LayoutCompiler.events(layout) ->
Dictionary` (`{ section_name: [ { "time", "kind", … } ] }`, the shape of `Level1Director.laser_column_schedule()`). Pure data out, no node kept.

**Editor drawing** (`_draw()` only when `Engine.is_editor_hint()`; nothing drawn at runtime): the section's 1280 × 720 frame (solid), its camera pan
range (dashed, x ±100, y ±380), the path with a tick every 0.5 s of travel (spacing shows speed), stop circles with "hold 1.2 s", cue diamonds with
the action name, the spawn's alive window "11.0–17.4 s" (section time), and the ship's sprite as a ghost at `preview_time` (texture read from the
enemy scene's first `Sprite2D` / `AnimatedSprite2D` via `PackedScene.get_state()`, the transparency test's method). Spawns not alive within
`preview_time` ± 2 s are drawn faint unless `show_all_paths`. The mirror and the train are drawn too.

**Tests (`tests/integration/test_layout_compiler.gd`, building small layouts in code and from a fixture `.tscn`):** sections, waves, triggers, delays,
names, stops, cues compile exactly; moved spawn and moved section nodes compile to the same view points as unmoved ones with the offset applied;
mirror / train / formation fields pass through; events compile to the column-schedule shape; the compiled sections run through `WaveManager` and spawn
route ships; every `@tool` script loads headless with no error (the load-integrity test covers `assault/layout/`); boundary: an empty wave compiles to
an empty `WaveResource`; a spawn with no `enemy` is skipped with a lint error, not a crash.

### 2.9 Layout lint (t8)

`LayoutLint.check(layout: AssaultLayout) -> Array[LintIssue]` (`assault/layout/layout_lint.gd`; `LintIssue` = `{ severity: ERROR | WARNING, rule: StringName,
node_path: NodePath, message: String }`). Runs on compiled data, so the gate and the editor dock (§2.10) share it. Hull radius = the enemy scene's body
`CollisionShape2D` (circle radius, or half the rectangle's diagonal) × scale, read via `PackedScene.get_state()`.

| Rule | Severity | Check (in the anchor frame, camera assumed at rest) |
|---|---|---|
| L1 `route_shape` | ERROR | ≥ 2 points, `speed` > 0, every stop point in 1 … n−2, total time ≤ `budget.max_route_seconds` (60) |
| L2 `no_pop_in` | ERROR | point 0 lies outside the 1280 × 720 frame by ≥ hull radius + `budget.edge_margin` (16 px) |
| L3 `no_pop_out` | ERROR | the last point likewise outside; final leg speed ≥ 120 px/s |
| L4 `cue_valid` | ERROR | the action exists in the enemy's `describe()`; params are known keys; the cue resolves before `total_time` |
| L5 `stop_fits` | ERROR | a `needs_stop` action's [start, start + duration] lies inside one stop's hold; an `ends_route` cue is the last cue |
| L6 `fire_in_frame` | ERROR | for a `fires` action, the ship's position over the action's duration lies inside the frame shrunk by `budget.fire_margin` (24 px) |
| L7 `strict_only` | ERROR | `motion == OWN` only for scenes whose root script is on `budget.own_allowlist` (default: `SpaceFortress`, `Dreadnought`, `TurretGroup` presets, `LaserFence`, `JammingStructure` and its variants, `DefenseTurret`, `HeavyEmplacement`, `LaserRay`); any other scene with a `Brain` child must use ROUTE |
| L8 `clears_in_time` | ERROR | ENEMIES_CLEARED: for each route ship, trigger + delay + train offset + route total + worst exit overrun (end point to the projectile rect along the last heading at the final speed) + the cues' max `ordnance_tail` ≤ last wave trigger + `enemies_cleared_timeout`; an INF tail is an error there |
| L9 `laser_columns` | ERROR / WARNING | ERROR: no route ship's hull (swept per 1/60 s) overlaps a column's beam (its world x ± half the beam width) while that column is warning or lit (the event's time .. time + warn + active), in section time with the camera at rest. WARNING: the same with the beam widened by the camera's horizontal pan limit (100 px) for a VIEW_AT_SPAWN route, since a panned spawn shifts its whole route |
| L10 `density` | ERROR | per section, peak concurrent ships per class ≤ `budget.peak[section][class]`; classes: `fighters` (Fighter, Gatling), `drones` (Swarm, Razor), `specialists` (Sniper, Ram, Bomber, Missile Corvette, Support, Mine Layer, Hacker, Twin-Laser drones, Tender), `heavies` (Heavy Gunship, Carrier) |
| L11 `names` | ERROR | spawn names unique; every name a cue references exists in the same section and is alive at the cue time |
| L12 `section_time` | WARNING | a DURATION section's last wave trigger ≤ duration; a ship alive past the section's end is reported |

`LayoutBudget` (`assault/layout/layout_budget.gd`, `.tres` beside each layout): every number above plus `peak` per class. **Level 1's ceilings are the
frozen legacy peaks × today's approved multipliers** (fighter class `_LEGACY_PEAK_FIGHTERS` × 2.0, specialists `_LEGACY_PEAK_SPECIALISTS` × 2.5, drones
the legacy per-section drone peak × 2.5, heavies `_LEGACY_PEAK_HEAVIES`; read once from the current test files by t8 and written into
`level_1_budget.tres` with a comment naming the source; the drones' legacy peak comes from running `level1_drone_concurrency.gd`'s legacy computation
once and pasting the numbers). t8 creates `level_1_budget.tres`; the t20 converter references it. The owner may change them.

**Gate:** `tests/integration/test_layout_lint.gd`: one synthetic layout per rule that trips it (each rule proven able to fail) and a clean fixture that
passes all; the sweep "every `*_layout.tscn` under `assault/` lints with zero errors" (vacuous-pass guard: at least one layout found after t20; before
t20 the fixture only). Errors are printed one per line, ≤ 200 lines.

### 2.10 The editor timeline dock (t9)

`addons/assault_layout/` (`plugin.cfg`, `plugin.gd` extends `EditorPlugin`, `timeline_dock.tscn` + `.gd`), enabled in `project.godot`
`[editor_plugins]`. The dock is a bottom panel, active when the edited scene's root is an `AssaultLayout`.

**What it does:** a section picker; a time slider (0 … section length; length = DURATION or the last spawn's end) bound to the layout's
`preview_time`; play / pause at 1× (and 0.25× / 4×); a wave list sorted by time (click selects the node and moves the slider to its trigger; a time
spin box edits `trigger_time` through `EditorUndoRedoManager`); buttons "add wave at current time", "add spawn from template" (template picker,
§2.20), "mirror selected spawn", "add stop at selected point", "add cue at current time"; a lint list (`LayoutLint`, refreshed on scene change,
click selects the node).

**All logic in `assault/layout/layout_timeline_model.gd`** (`LayoutTimelineModel`, runtime class, testable in GUT): `sections()`, `waves(section)`,
`length(section)`, `alive_at(section, t) -> Array[{name, position, rotation}]` (through `RouteTimeline`), `add_wave(section, t) -> LayoutWave`,
`add_spawn(wave, template) -> LayoutSpawn`, `mirror(spawn) -> LayoutSpawn`, `add_stop(spawn, point)`, `add_cue(spawn, t)`. The plugin only wires
widgets to it (and wraps edits in undo actions). `EditorPlugin` classes do not exist in a GUT run, so plugin scripts live under `addons/` (outside the
load-integrity sweep) and hold no logic.

**Verification.** GUT: `tests/integration/test_layout_timeline_model.gd` (alive_at matches the follower's positions for the same route; add / mirror /
stop / cue produce valid nodes that compile and lint clean; wave ordering). A manual script `scripts/check-editor-plugin.sh` runs `godot --headless
--editor --path . --quit-after 120` with the plugin enabled and fails on any `SCRIPT ERROR` / `ERROR:` mentioning `addons/assault_layout`; run it once
and paste the output in the final report. **Nobody can see the dock here** (no display): the report says so, and lists what the owner should try.

### 2.11 Asteroids, allies and the bonus drone on routes (t10)

These spawn on rails today (`.move(b.straight(…))`, the director's bonus drone). They become two-point routes that reproduce today's motion exactly.
`StraightMovement(speed u/s, angle from straight down)` gives the route start + `Vector2(0, 1).rotated(angle) × speed × 2 × T`, with speed `speed × 2`
px/s and `T` long enough that the end point is outside the projectile rect. Face TRAVEL, so `EnemyMover.sprite_forward_angle_of()` keeps today's facing;
compare angles with `angle_difference()`.

- Allies (`AllyFighter`, not a `BaseEnemy`): the follower drives them; their own fire timers stay. Their camera cull (`ally_fighter.gd:65–71`) is
  deleted (the end rule frees them).
- Big asteroids: routes; spin unchanged. Small asteroids: route spawns likewise. **Split fragments** (their own `velocity`) are not route ships:
  their camera cull (`small_asteroid.gd:23–34`) becomes "free when the centre leaves `EnemyWorld.projectile_world_rect()`".
- Bonus drone: a two-point route at 1120 px/s whose length makes `total_time` exactly 4.0 s (today's `FREE_ON_DURATION` 4.0), with the end rule's
  overrun disabled for it (`RouteFollower.overrun = false` export: free at route end even in view; the drone has left the view after ≈ 1.3 s anyway).
  The director spawns it through `WaveManager.spawn_now()` (t6) with a route until t20 turns it into a layout event.

**Before deleting a rail, freeze a baseline** (`tests/integration/test_rail_baselines.gd`): for one ally line, one big and one small asteroid line
and both bonus-drone directions, sample world position and rotation at 0, 0.5, 1, 2, 4 s on today's rails with a throw-away run and paste them as
constants (the committed test never names `EnemyPathMover`, which t23 deletes), then assert the route version matches within 0.5 px and 1e-3 rad
(`angle_difference`). The EMP stun pauses a route asteroid / ally row. Level 1's asteroid and ally lines
switch from `.move()` to `.route()` in this task (WaveBuilder helper `b.straight_route(speed_units, angle, …)` builds the route from the old
arguments).

### 2.12 Fighter and Gatling actions (t11)

`FighterRouteActions` (`assault/scenes/enemies/fighter/fighter_route_actions.gd`) — `aimed_burst(count 4, gap 0.12, speed = config.aimed_speed, lead
0.0, telegraph 0.25)` and `forward_burst(count 6, gap 0.08, speed = config.forward_speed, telegraph 0.2)` *(judgement counts)*. Rounds come from
`AimedPool` / `ForwardPool`, damage `config.bullet_damage`. The telegraph shows `StateLight` CHARGING, then ARMED while firing. The aimed direction is
fixed at the burst's first round (all rounds of a burst share it); forward = the hull's nose. `describe()`: duration = telegraph + (count − 1) × gap,
fires true.

`GatlingRouteActions` — `stream(rounds 10, gap 0.06, spin_up 0.25, speed = config.round_speed, aimed true)`; the direction is fixed at the first round,
with a fixed ±3° alternating jitter (deterministic).

Both: delete the rail fallback weapons in `on_suspended()` (the fighter's `rail_aim_mode` / `RAIL_SPAWN_OFFSET` / rail pattern, the Gatling's
counterpart) and their `rail_*` config fields; update `test_enemy_bullet_lifetime.gd` / `test_enemy_rounds.gd` to read the route-action speeds
(sanctioned edit: the shooter-speed rows that read `rail_*`); delete the rail rows of `test_fighter.gd` / `test_gatling_interceptor.gd` and the
escort-fire row's rail assumption if it reads them (`test_fortress_reinforcements.gd::test_assault_escorts_fire_soon_after_launch` stays green
through t18).

**Tests (`tests/integration/test_route_actions_guns.gd`, hand-ticked, an `ArenaCamera` rig, a player stub):** a burst releases exactly `count` rounds
at the described times, all in the aim direction fixed at the first round; a burst whose ship is outside the view releases 0 rounds (and one in view
releases all); two identical runs give identical round positions; the `describe()` numbers match the run; `on_suspended()` starts no fire (a fighter
on a route with no cue fires 0 rounds in 5 s).

### 2.13 Dashes and charges: Swarm Drone, Razor Drone, Ram Corvette (t12)

A dash is an `ends_route` action that takes over motion (§2.4): `telegraph` s (`StateLight` CHARGING, the ship turns to the aim at
`face_turn_rate`), then it **locks** `dir = (aim_point(lead) − position).normalized()` and flies straight at `speed` for `seconds`. Then it hands back
to the follower's end rule along `dir`. Contact is armed (it already is on a route).

- `SwarmDroneRouteActions.dash(telegraph 0.3, speed 520, seconds 1.6, lead 0.4)` *(judgement)*.
- `RazorDroneRouteActions.dash(…)` plus `pulse(count 3, spread 12°)` fired from its `BulletPool` right after the dash, if in view.
- `RamCorvetteRouteActions.charge(telegraph = config.wind_up, speed = config.charge_speed, seconds = config.charge_max_time, lead =
  Steering.clamped_lead_time(d, config.charge_speed, 0.15, 0.6))`: the same lead rule as the brain's LINE_UP. Plates glow during the telegraph
  (`PlateFront` etc. glow hook used by the brain). **This is §20's "ram predicts horizontal / diagonal movement"**: the lead uses the player's velocity.
- Delete each family's rail fallback (`on_suspended()` self-timed behaviour) and its `rail_*` fields.

**Tests (`tests/integration/test_route_actions_dash.gd`):** a dash locks its direction at telegraph end and keeps it (a player stub that moves after
the lock does not bend it); with lead, a player moving sideways at 300 px/s and diagonally at (212, 212) px/s is aimed at its predicted point
(direction within 1° of `aim_point(lead)` at lock); the ship is freed by the end rule after the dash; cues after a dash never fire; ram contact damage
is the config's during the charge; determinism (two runs identical).

### 2.14 Sniper rail shot (t13)

`SniperRouteActions.rail_shot(aim = config.aim_time, lock = config.lock_time, lead = 0.0)`: `needs_stop` true. The `SniperTelegraph` line tracks
`aim_point(lead)` during `aim`, freezes for `lock`, then one rail round leaves the `Muzzle` from `RailPool` (`config.rail_speed`, `rail_damage`,
`RailTrail`). The barrel unfolds as the brain does it. The shot fires only if the hull is in view at the fire instant; the telegraph shows only in view.
`describe()`: duration = aim + lock, fires true, needs_stop true. Delete `start_rail_cycle()` (the rail fallback) and its rows; the shot's numbers stay
in `SniperConfig`. The sniper's §20 pattern (leave past an upper corner, come back from the other) is a route shape (template, §2.20, and level 1,
§2.22), not code.

**Tests (`tests/integration/test_route_actions_sniper.gd`):** the telegraph tracks a moving player during aim and is frozen during lock; exactly one
round per cue, aimed at the locked point; no round and no telegraph when out of view; the lint rule L5 rejects a rail-shot cue not inside a stop of
≥ aim + lock (synthetic layout); determinism.

### 2.15 Bomber, Mine Layer, Missile Corvette (t14)

- `BomberRouteActions`: `mines(count 4, spacing 0.25)` (drops at the current position through `Bomber.drop(MINE, …)`, rest point = position,
  `ordnance_tail` = the mine's `mine_life`); `gravity_bomb(speed)` (dropped along the hull's nose); `pursuit_bomb()` (target point =
  `aim_point(0.6)`).
- `MineLayerRouteActions.lay(variant: PROXIMITY | CHAIN | PULSE | HOMING, count, interval)` through `MineLayer.drop_mine(variant, position)`; the hatch
  opens as the brain does it. `ordnance_tail` = that variant's `mine_life` (INF for a placed-forever mine: lint L8 forbids it in ENEMIES_CLEARED).
- `MissileCorvetteRouteActions.salvo(kind: DUMB | PURSUIT | CLUSTER | WARHEAD, count = brain's `salvo_size(kind)`, gap = config.salvo_gap,
  telegraph = config.salvo_telegraph)` through `MissileCorvette.fire(kind, aim_point)`, alternating tubes, tube lights as the brain does it.
  `ordnance_tail` = the rocket's `max_time`.
- Delete their rail fallbacks and `rail_*` fields.

**Tests (`tests/integration/test_route_actions_ordnance.gd`):** each action launches exactly its count at the described times and positions; mines
rest where dropped; rockets aim at the locked point; out of view, nothing launches; `ordnance_tail` equals the scene numbers; determinism.

### 2.16 Heavy Gunship, Hacker Frigate, Support Ship (t15)

- `HeavyGunshipRouteActions`: `battery(side: port | starboard, bursts 2)`, `cannon()`, `rear_missiles()`; mounts fire through their `TurretMount`s
  (`can_fire` forced by the action for the cue's duration, traverse limits kept, so a dead battery stays silent); overheat and the HullPhase vents
  keep working off the mounts. Route ships do not boost (EMERGENCY's boost is AI); its phase light still shows.
- `HackerFrigateRouteActions.hijack_pulse()`: the brain's TELEGRAPH 0.9 s then PULSE 1.6 s, darts from `DartPool` via `fire_dart()` at up to 3
  eligible rockets in `hijack_range`; `needs_stop` false; cancelled by damage as today.
- `SupportShipRouteActions.ward(target: StringName, seconds)`: resolves the partner with `WaveManager.live_spawn(target)`, unfolds the projector and
  sustains the ward on it (the brain's ward API) while both live and within `ward_range`; `unward()`. Lint L11 checks the name.
- Delete their rail fallbacks.

**Tests (`tests/integration/test_route_actions_heavy.gd`):** a battery cue fires only its side's mount and nothing after that part is destroyed; the
hijack pulse retargets an eligible player rocket and is cancelled by damage; a ward cue shields the named partner, lapses when the partner dies, and
a missing name is refused; determinism.

### 2.17 Twin-Laser pair and Laser Tender (t16)

- A twin pair in a layout = two `LayoutSpawn`s (A, and B usually its mirror) of `twin_laser_drone.tscn` plus cues on A: `beam_on(partner: B)` and
  `beam_off`. `TwinLaserDroneRouteActions` binds a `TwinLaserPair` rig to A and the partner (resolved by name) and drives its phases (TELEGRAPH →
  ACTIVE → FADE) from A's action tick (the rig's only clock), `set_endpoints(a, b)` every tick; a drone's death collapses the beam as today. The old
  `twin_laser_pair_spawn.tscn` is compiled from a layout spawn into the two named spawns by the converter (t20); the scene stays for Open Space.
- `LaserTenderRouteActions.launch_pair(route_a: EnemyRoute, route_b: EnemyRoute, beam_on, beam_off)`: spawns the two drones synchronously at the
  cradles with `RouteFollower.origin_override` = the tender's position at launch (routes relative to it), `params` carry the two routes' resource
  paths (saved under the layout's folder). One launch per cue; `ordnance_tail` = the longer drone route's total.

**Tests (`tests/integration/test_route_actions_twin.gd`):** beam_on lights the beam between the live endpoints (hurts a player stub crossing it,
`EnergyHitScan`), beam_off fades it; killing one drone collapses it; the tender's launched drones fly their routes relative to the launch point;
determinism.

### 2.18 Carrier (t17)

- `CarrierRouteActions`: `launch(hangar: port | starboard, count, route: EnemyRoute)` (doors open 0.8 s before, `CarrierHangarDoors` as today; each swarm
  drone spawns at the hangar `Mouth` as a sibling announced with `EventBus.enemy_spawned_orphan`, with a `RouteFollower` using `origin_override` = the
  mouth's world position and the route, mirrored for the starboard hangar; a wrecked hangar refuses); `battery(side)`; `bow_cannon()`;
  `pulse_ring()` (through `Carrier.pulse_ring()`, the ring ticked by the action).
- The carrier's §20 shape is a route: enter from the top, a long stop with its stern above the view top and a gap of ≥ 48 px *(judgement)* above the
  player's highest resting line (view y ≥ 330 − 13.5 − 48) so the player can pass underneath, then leave. This is authored in level 1 (§2.22), and
  lint L5 and L6 keep its cues inside the hold and the frame.
- Delete the carrier's rail fallback.

**Tests (`tests/integration/test_route_actions_carrier.gd`):** a launch spawns `count` drones on their routes from the mouth (starboard mirrored), none
from a wrecked hangar; doors open 0.8 s before; the ring is owner-ticked by the action and ends on route end; determinism.

### 2.19 Boss escorts on routes, boss determinism (t18)

- `ReinforcementBay` gains `assault_routes: Array[EnemyRoute]` (routes relative to the bay `Mouth`, mirrored for a bay on the left of the host's
  centre). In Assault, when it is non-empty, each escort gets a `RouteFollower` (origin_override = mouth position at launch; escort i takes route
  i mod n) instead of `start_engaged`. Escorts still go to the `<boss>Escorts` container via `boss_escort_spawned` (never `enemy_spawned_orphan`).
  Author routes for the fortress's fighter / Gatling bays and the Dreadnought's ON_OWN_DESTROYED bays *(judgement shapes)*.
- Bosses keep their own Assault logic (`LayoutMotion.OWN`). Their brains get the derived seed (§2.6). Pin it: two fortress-section replays with the
  same player stub give identical boss positions, rotations and launched round counts per second.
- `test_fortress_reinforcements.gd::test_assault_escorts_fire_soon_after_launch` is rewritten (sanctioned): a launched escort on its route fires within
  N s through its cues.

**Tests (`tests/integration/test_boss_escort_routes.gd`):** escorts follow their routes from the mouth; the container rule holds; boss death scuttles
route escorts as before; determinism of the fortress section slice (12 s at 16×).

### 2.20 Route templates (t19)

`assault/layout/templates/<family>_<shape>.tres` (each an `EnemyRoute` with stops and cues, drawn for a **left-side** spawn; the right side mirrors).
At least one per family used in level 1 *(judgement shapes, all lint-clean in a fixture layout)*:

| Template | Shape |
|---|---|
| `fighter_dive` | from above, dive to view y ≈ 220, stop 0.4 s with `aimed_burst`, curve out past the far upper corner |
| `fighter_side_pass` | from a side at view y ≈ 300, a shallow S across, `forward_burst` mid-screen, exit the far side |
| `fighter_low_sweep` | from a side, down to view y ≈ 560 (the lower corridor), across, `aimed_burst`, exit low (§20) |
| `drone_dive` / `drone_weave` | straight dive with an end `dash`; a weave down the screen |
| `razor_orbit_dash` | a half-loop round the upper screen, a stop, `dash` + `pulse` |
| `ram_line_charge` | enter high, stop with `charge` (lead) |
| `sniper_corner_shot` | enter at an upper corner, stop 2.2 s with `rail_shot`, leave past the same corner, re-enter at the other upper corner, a second stop with `rail_shot`, leave (§20) |
| `gatling_flank` | from a side, a pass at view y ≈ 260 with `stream` at its stop |
| `bomber_cross`, `mine_layer_cross`, `corvette_arc`, `gunship_broadside`, `support_escort`, `hacker_arc`, `carrier_hold`, `tender_hold`, `twin_pair_wall`, `ally_rise`, `asteroid_fall` | one each |

Each template's speeds and holds come from the family's config where one exists (e.g. the sniper's stop ≥ aim + lock + 0.4 s). `LayoutTimelineModel` and
the converter read them by family. **Test:** `tests/integration/test_route_templates.gd` lints each template inside a one-spawn fixture layout (left
and mirrored) with zero errors.

### 2.21 Level 1 in the new format, and the retirement of its AI gates (t20)

1. **Converter** (`tools/convert_level1_layout.gd`, run once headless with `godot --headless -s`; kept in the repo for reference, not in the gate):
   reads `Level1Director._build_sections()` and the director's schedules, and writes `assault/scenes/levels/edelia/1/level_1_layout.tscn` (built in
   code, `PackedScene.pack()` + `ResourceSaver.save()`, UID-less references), referencing the `level_1_budget.tres` that t8 wrote. Per entry: section, wave trigger, delay,
   scene, squad id and props carried over; the route = the family template (§2.20), translated so point 0 = today's spawn point (`at(x, y)` → view
   (640 + 2x, 360 + 2y)) and mirrored for x > 640. Formations keep their `FormationResource`. Rails (asteroids, allies) carry the exact two-point routes
   of t10. Bonus drones, laser columns and skill challenges become `LayoutEvent`s at today's times. The fortress, turret group, jammers and laser
   fence are OWN.
2. **Director.** `Level1Director._build_sections()` returns `LayoutCompiler.compile(load(layout).instantiate())` (freed after), and
   `laser_column_schedule()` returns `LayoutCompiler.events()`'s columns, so its callers keep working. `_build_schedules()` reads the events. The old
   `_build_section_*()` bodies are deleted.
3. **One-time equivalence check** (in the task's own run, kept as `tests/integration/test_level1_layout_conversion.gd` **only until t21 merges, then
   deleted by t21**): the multiset of (section, trigger, delay, scene, spawn point within 0.01 px) equals the old builder's output frozen to a constant
   table before the edit; section order, end conditions, durations and timeouts are equal.
4. **Lint the level** (`test_layout_lint.gd`'s sweep now finds it): zero errors. Where a default template breaks a rule in a specific spawn (L6 fire
   outside the frame, L8, L9 a column crossing, L10), fix that spawn's route or cue time, never the rule. Record the fixes.
5. **Retire the remaining level-1 AI gates** (sanctioned deletions): `test_engagement_deadline.gd` (every row that reads a level-1 section or an AI
   budget; its "no ENEMIES_CLEARED section contains X" rows are replaced by lint L8), `test_level1_fighter_spawns.gd`, `test_level1_drone_spawns.gd`,
   `test_level1_specialist_spawns.gd`, `test_level1_heavy_spawns.gd`, the remaining `test_level1_fighter_fire_density.gd` row if any, the AI rows of
   `test_level1_laser_columns.gd` (its schedule and `registers_hazard` rows stay, reading the layout), helpers `level1_slice_replay.gd`,
   `level1_carrier_timeline.gd`, `level1_drone_concurrency.gd`, `level1_column_replay*.gd` and `scripts/measure-level1-columns.sh` if nothing else uses
   them. `specialist_exit_probe.gd` and `ph*_exit_keys.gd` stay while a brain-level Assault row uses them. `test_level_1_sequence.gd`,
   `test_station_assault_section.gd`, `test_level1_fortress_section.gd` and `test_spawn_camera_pan.gd` stay, edited only where they read a removed
   builder body.
6. `CLAUDE.md`: replace the long level-1 gate paragraphs with one paragraph on the layout and its lint (the docs task finishes it).

**Tests:** `test_level1_layout_conversion.gd` (temporary, above); `test_layout_lint.gd` over level 1; `test_level_1_sequence.gd` green; a smoke row that
loads `level_1.tscn`, runs 3 s of deep_space at 16× with a player stub and sees route ships spawn and none AI-driven
(`is_ai_suspended()` on every `BaseEnemy` in the container).

### 2.22 The §20 patterns, authored in level 1 (t21)

- **Sniper + fighters:** deep_space 11.0 s: the sniper pair uses `sniper_corner_shot` (leaves past its upper corner after the first shot, re-enters at
  the other corner for the second). The 13.5 s fighter and the 14.0 s diagonal five use `fighter_low_sweep` routes through the lower-left / lower-right
  corridor (view y 520–620), timed to cross while the snipers' second stop runs.
- **Carrier:** planet_approach 65.0 s carrier uses `carrier_hold`: enter from the top, hold with the hull's bottom edge ≥ 48 px above the player's
  highest resting line, two hangar launches and pulse-ring cues during the hold, then leave; route total ≤ the time to the next lit column set crossing
  its sweep (lint L9 proves it).
- **Ram:** the deep_space 7.5 s and 15.5 s rams use `ram_line_charge` with lead.

**Tests (`tests/integration/test_level1_patterns.gd`, layout data + one hand-ticked slice each, player stub):** both snipers fire ≥ 2 rail rounds,
every round released in view, each sniper is out of the view between its two stops; the fighters' fire cues lie in view y ≥ 480; the carrier's hull
intersects the view for its whole hold, its bottom edge is ≥ 48 px above the player stub parked at view y 330, and a parked stub under it takes no
contact hit (guns and ring cues disabled in that row, `params` override); a ram charge's locked direction leads a sideways (300 px/s) and a diagonal
player. Delete `test_level1_layout_conversion.gd` (the owner's edits must not fail the gate).

### 2.23 Determinism gate (t22)

`tests/integration/test_assault_determinism.gd`:
- Two runs of deep_space 0–12 s at 16× (player stub following a fixed input track: a figure-of-eight at 300 px/s), and one run of the same slice at
  8×: per physics tick, a hash of every live enemy's (name, position rounded to 0.01 px, rotation to 1e-4 rad) and every enemy round's position. All
  three sequences are equal. (The fortress section's determinism is t18's row.)
- Source sweep: no `randf` / `randi` / `randomize` / `RandomNumberGenerator` / `rng.` in any `*_route_actions.gd`, `assault/scenes/systems/routes/*`
  or `assault/layout/*` (comments and strings blanked), with a synthetic boundary case that fails it.
- Boundary: changing the player track changes the hash sequence (aimed actions really aim), so the equality is not vacuous.

### 2.24 Deleting the old movement (t23)

Delete `EnemyPathMover`, `MovementResource` and its eight subclasses (`global/resources/movement/`), `SpawnEntryResource.movement` / `exit_mode` /
`exit_time` / `look_in_moving_direction` / `look_angle`, `WaveBuilder.move()` / `.free_after()` / `.look_in_travel_direction()` / `.look_at_angle()` /
`.shoot_forward()` / `.shoot_at_player()` and the movement builders (`straight`, `arc`, `sine`, `hold`, `sequence`, `u_sweep`, `curve`,
`player_focus`), `ArenaCamera.enemy_cull_rect()`, `EnemyWorld.cull_rect()` / `has_cull_rect()`, level 2 (`level_2.tscn`, `level_2_waves.gd`, owner
choice 7), `tests/integration/test_enemy_path_mover.gd`, `tests/helpers/path_mover_actor.gd`, and any `rail_*` field or `on_suspended()` fallback a
family task left. Remaining references in tests (the level-1 files retired in t1 / t20 are already gone; any other caller found by grep) are
sanctioned edits: replace with routes or delete the row.

**Gate `tests/integration/test_no_rails.gd`:** no `.gd` / `.tscn` / `.tres` outside `addons/` and `docs/` names `EnemyPathMover`,
`MovementResource`, the eight subclasses or `.move(`; comments and string literals blanked; the file's own pattern table excluded; a synthetic
boundary case proves it fires. A second sweep keeps `WORLD_SCALE` out of movement: outside `tests/` it may appear only in an allowlist of exactly
`arena_camera.gd`, `wave_builder.gd`, `wave_manager.gd` (design units and formations), `layout_compiler.gd` (the `base_offset` back-conversion),
`radial_attack_pattern.gd` and `boss_death_sequence.gd` (pre-existing, not movement; named in the test with that reason).

### 2.25 BulletPool's container (t24)

`BulletPool` gains `@export var container: Node` and `const CONTAINER_GROUP := &"projectile_container"`. Resolution order: the export; else the nearest
ancestor in `CONTAINER_GROUP`; else today's `get_parent().get_parent()` (kept as the last fallback, logged when verbose). `WaveManager.enemy_container`,
the hub's `EnemyContainer` and **every `EscortContainer` (`EscortContainer.ensure()` joins the group)** are in the group, so a boss escort's pool still
resolves to its `<boss>Escorts` node (nearest ancestor wins). **Differential rows (`tests/integration/test_bullet_pool_container.gd`):** for a level
enemy, a hub enemy, a fortress `BossReinforcements` escort, a Dreadnought `ON_OWN_DESTROYED` bay escort and an orphan launched by a carrier hangar, the
resolved container equals today's; a boss's death still frees its escorts' in-flight rounds; boundary: a pool under a node with no group ancestor
falls back to the grandparent.

### 2.26 Projectile lifetime sweep (t25)

`tests/integration/test_enemy_projectile_lifetime_sweep.gd`: the universe is every `.tscn` under `assault/scenes/projectiles/enemy_*`,
`enemy_ordnance/`, `enemy_rockets/`, `hijack_pulse/` and every scene a `BulletPool` / pool export of an enemy scene instantiates (read through
`PackedScene.get_state()`, walking inherited base scenes). Each must either carry a `ProjectileLifetime` with a finite `max_time` and a world-rect rule,
or be owner-ticked (`EnemyBeam`, `EnergyRing`, `LaserRay`: listed explicitly with their reason), or be a mine (finite `mine_life`, or `placed` with
`placed_life` 0, listed). Player-owned projectiles (`bullets/`, `missiles/`, `piercing_beam/`) are excluded by an explicit list. Boundary: a synthetic
scene with no lifetime fails it.

### 2.27 Docs and close (t26)

Run `updating-project-docs`. Rewrite `CLAUDE.md`'s Assault paragraphs (the layout, routes, cues, lint, the clock; remove the retired level-1 gate text);
`docs/architecture/modules/assault.md` (a "Levels are layouts" section: how to draw a route, stops, cues, events, the dock, the lint);
`docs/enemy-roster.md` (each family's route actions); each `ENEMY.md` (*Assault: route actions*); `tests/README.md` (*Gate time* close line, the
new gates). Write `docs/epics-done/cmug256uq0059m52wv34kmb52/` (PRD, SOURCES, REPORT) and `## Phase 15 - as built` in DECISIONS. Final `bash
/agent/verify.sh` green. Be explicit in *Known gaps*: the dock and the drawings were never seen, the default routes were never played.

## 3. Build sequence

1. t1 gate room (retire level-1 AI replays) — first, frees time.
2. t2 route math → t3 follower → t4 cues and actions. t5 clock in parallel with t2–t4.
3. t6 route spawning (needs t3, t4, t5) → t7 layout and compiler → t8 lint → t9 dock.
4. Family actions t11–t17 (each needs t4; t15–t17 also t6 for names and launches), t10 rails-to-routes (needs t6), t18 boss escorts (t4, t6).
5. t19 templates (needs t7 and the family actions).
6. t20 level 1 conversion (needs t7, t8, t10, t11–t19) → t21 §20 patterns → t22 determinism gate.
7. t23 delete the old movement (after t10, t20, and the family tasks). t24 and t25 are independent (any time). t26 last.

## 4. Test plan

Each design section above lists its rows. This section holds the time budget and the cross-cutting rules.

### 4.1 Gate-time allotments

Start: 233.82 s (Phase 14 close). t1 must free ≥ 12 s (expected 25–30 s). Allotments (new rows, seconds of GUT `Time`):

| Task | Allot | Task | Allot | Task | Allot |
|---|---|---|---|---|---|
| t2 | 0.2 | t10 | 0.8 | t17 | 0.8 |
| t3 | 0.5 | t11 | 0.6 | t18 | 1.5 |
| t4 | 0.4 | t12 | 0.6 | t19 | 0.4 |
| t5 | 0.8 | t13 | 0.4 | t20 | 1.5 (net of its deletions: expected negative) |
| t6 | 0.6 | t14 | 0.7 | t21 | 1.2 |
| t7 | 0.8 | t15 | 0.8 | t22 | 3.0 |
| t8 | 0.6 | t16 | 0.8 | t23–t25 | 0.4 / 0.4 / 0.3 |
| t9 | 0.4 | | | | |

Total ≈ 18.5 s, of which 12.8 s land before t20 (everything except t20, t21, t22). **Before t20:** 233.82 − F + 12.8 ≤ 237 needs F ≥ 9.6 s,
so t1's floor of 12 s leaves 2.4 s of slack. **After t20:** t20 deletes the remaining level-1 AI gates (expected ≥ 15 s: `test_engagement_deadline.gd`
≈ 6 s, `test_level1_specialist_spawns.gd` ≈ 13–20 s, the other pins) and must be net negative; t21 and t22 (4.2 s) come after it. Every task measures
the suite mean before and after; a task that would push it past 237 s stops with `Result: ESCALATE` and its numbers. Expected close: 205–220 s.

### 4.2 Cross-cutting rules

- Every behaviour row has a "happened at least N times" assertion.
- Determinism rows compare whole tick sequences, never a final position only.
- Lint rules each have a synthetic failing layout.
- No row pins level content after t21 (the conversion check is deleted there).

## 5. Risks

- **The editor UI is unseen.** Mitigation: logic in `LayoutTimelineModel` (tested), the plugin thin, a headless editor smoke script, and an explicit
  owner checklist in t9's report.
- **Default routes feel stiff or unfair.** Mitigation: lint (no off-screen fire, no pop-in) and templates designed from each family's config; the
  owner redraws.
- **Conversion size (~300 spawns).** Mechanical through the converter; the one-time equivalence check proves times and places carried over.
- **Physics-clock switch breaks tests that poke `_process`.** Sanctioned edits listed in §2.6; a grep finds the rest.
- **Family actions reuse brain-owned weapon code** (beams, rings, telegraphs, mounts). Where logic lives only in a brain, the family task factors a
  callable seam on the root or the weapon node, and must not change the Open Space behaviour (its existing rows stay green unedited).
- **Gate time.** t1 measures first; a shortfall stops the run.
- **Level 1 unguarded between t1 and t20.** Accepted (owner choice 4): nothing in between retunes the Assault AI.

## 6. Out of scope

Dynamic squads / roles / messages in Assault (Open Space keeps them); difficulty variants of a layout (`RouteCue.min_difficulty` is a Phase 16 hook,
not built); deleting the brains' Assault branches (Phase 17, owner choice 6); new art; placing the Dreadnought in a level; a full player-input replay
system (the determinism gate uses a stub player); Infiltration; Open Space spawning.

## 7. Requirements coverage

| Requirement (1-context.md) | Delivered by |
|---|---|
| R1 replace old wave movement with spawn layouts, timing intact | t6, t7, t10, t20 (as authored routes, owner decision) |
| R2 retire `EnemyPathMover` | t3 (replacement), t23 (deletion) |
| R3 formation helpers only as spawn layouts | t6 (a formation on a route = translated copies); dynamic roles: **dropped for Assault by owner decision**, Open Space keeps them |
| R4 dynamic regrouping project-wide | **dropped for Assault by owner decision** (Open Space has it since Ph14) |
| R5 §20 sniper + fighters | t13, t19, t21 (authored) |
| R6 §20 carrier | t17, t19, t21 (authored) |
| R7 §20 ram prediction | t12 (charge lead), t21 |
| R8 same machine in both modes | every family task (same hull, weapons, art; the pilot differs) |
| R9 corridor constraint for the whole roster | **superseded**: Assault level ships fly routes; the constraint stays for brains in code (owner choice 6) |
| R10 scrap camera-edge despawning | t3 (route end rule), t10 (allies, asteroid fragments), t23 |
| R11 world-aware lifetime for every enemy projectile | t25 |
| R12 magic-number coupling | t2 (timing from length/speed), t6 (spawn helper), t7 (pixels), t10 (bonus drone life as route data), t20 (laser columns as events) |
| R13 EnemyPathMover / spawn placement / WORLD_SCALE / BulletPool | t3, t5, t23, t24 |
| R14 E §7 other items | nothing left (as revision 5) |
| R15 a test per enemy in both modes | Open Space rows unchanged; Assault: each family's route-action rows (t11–t17) |
| R16 level timing intact | t20 (equivalence check of times and spawn points) |
| Owner: editor UI with paths and timers | t7, t9 |
| Owner: strict, replayable | t3, t4, t5, t22 |

## 8. Response to feedback

**Owner, latest (2026-12-17):** "a bit different wave builder … put everything on the godot ui, with paths to draw and timer setup … level to be
strict and all enemies to move in strict paths … predictability and strict movement rules" → the whole plan (routes §2.3–2.4, cues §2.5, clock §2.6,
layout and editor §2.8–2.10, level 1 §2.21). "Dynamic movement is great for open space" → Open Space untouched (§6).

**Earlier owner CHANGES_REQUESTED (rounds 2–4, no text):** answered by this redesign.

**AI review round 4** (1 blocking, 9 minor) — the fighter's budget vs the sniper's mark, the comms group key, mark timing, file ordering, the carrier's
PANIC / LEAVE, allotments, the no-contact row, the ring under the hold, the climbing player, the "nose / stern" wording: all concern the AI design and
are **superseded**. Carried over where still meaningful: the carrier hold keeps a 48 px gap above the player's highest resting line and a no-contact row
(§2.18, §2.22), with the guns and ring disabled in that row (finding 7); the stern, not the nose, is above the view (finding 10).

**AI review round 3** (channel across a section load; frozen carrier replay; carrier on the player's line; split adversarial rows; stale task text):
superseded except the carrier gap (above).

**AI review round 2** (sniper hide vs its 9 s budget; frozen replay files t8 would break; carrier life vs the 98 s lasers; t1's escalation; ordering;
angle comparison; corrected ally numbers; two builder helpers): the sniper's leave / return is now a drawn route, so no budget applies (§2.20, §2.22).
The replay files are retired by name (§2.2, §2.21). Carrier vs lasers becomes lint L9. The escalation rule is §2.2. Angles use `angle_difference()`
(§2.11). The real ally values are read by the baseline row, never typed (§2.11). `look_in_travel_direction()` / `look_at_angle()` are in the deletion
list (§2.24).

**AI review round 1** (19 findings): time budget (§2.2, §4.1); escort containers (§2.25, kept verbatim); bonus drone life (§2.11, `overrun = false`,
exactly 4.0 s); sniper geometry (now lint L6, fire only in the frame); fighter lane (lint L6); `AssaultDrift` reuse (structures keep it; route ships
use the follower because they need curves, stops and cues, which `AssaultDrift`'s straight drift cannot express); frozen pin files (retired by name,
§2.21); minor items: plan sections per task listed in `tasks.json`; ordering by dependency; tolerances derived (§2.13 1° at lock); bounded-lag
camera rows dropped with the AI follow; the projectile sweep's universe defined (§2.26); the no-rails sweep blanks comments and its own table
(§2.24); small asteroids (§2.11); a float tolerance in spawn rows (§2.7, 0.01 px); REAR role (dropped with roles).
