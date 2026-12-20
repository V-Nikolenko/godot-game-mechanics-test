# Enemy rework, phase 15: strict, editor-authored Assault levels (routes, cues and a timeline editor)

Plan stage, task `cmug256uy005hm52w6djlk4ut`, epic `cmug256uq0059m52wv34kmb52`. **Revision 8 (2026-12-20): revision 7 plus the answers to AI review round 6
(N1, m1–m13) and to the owner's CHANGES_REQUESTED after it (no text; read as "fix round 6, take the recommended laser default", owner choice 10), §8.**
Revision 7 answered AI review round 5 (B1–B5, m1–m15). Revision 6 was a change of direction. The owner's
latest review (CHANGES_REQUESTED) replaces the phase's goal: *"I want level to be strict and all enemies to move in strict paths … so players can replay
levels and improve their skills. Dynamic movement is great for open space … but for scrolling shooter we need predictability and strict movement
rules"*, with *"a bit different wave builder … with an ability to put everything on the godot ui, with paths to draw and timer setup"*. Revisions 1–5
planned the opposite (retire the path mover, Assault enemies fly their Open Space AI under a corridor constraint); that design is withdrawn, and §8
answers every earlier review finding against the new one. Code read at `fb58861`. Builds on `1-context.md` (inventory, requirements R1–R16) and
`2-research.md` in this directory, on `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` Phases 1–14, and on a small new web check (§2.1).
Tasks are `t1`–`t26` in `tasks.json`, with t20 split into `t20a` and `t20b`; **design section 2.(N+1) belongs to task tN** (2.2 → t1 … 2.27 → t26;
2.21.1 → t20a, 2.21.2 and 2.21.3 → t20b).

## Summary for the owner
**What changes for the player.** Assault levels become fixed and learnable. Every ship in a level flies a path you drew, at speeds and pauses you set, and fires when the timeline says. Aimed shots and the ram's charge still aim at where you are, as in classic shooters, and nothing else reacts to you. Play the same way and the level plays out the same way. Level 1 keeps its sections, its wave times and where each ship appears; the paths it gets at first are simple default shapes per ship type, meant for you to redraw. Bosses keep their own fixed patterns (the fortress descends, holds and bobs), and their escorts launch on drawn paths. Open Space is untouched: its enemies keep all the AI from phases 1–14.

**What gets built.** (1) A level file you edit in the Godot editor: sections, waves with trigger times, and one path per spawn, drawn with Godot's normal path tool, with pauses ("stops") and action markers ("fire a burst here", "take the sniper shot here", "launch the drones here") set in the Inspector. (2) A timeline panel at the bottom of the editor: scrub or play the level clock and see every ship's position, jump between waves, add a wave or a ship from a template, mirror a path, and see rule warnings as you edit. (3) Runtime pieces that fly the paths exactly and run the level clock on physics ticks, so a level cannot drift with frame rate. (4) An action set for every ship type level 1 uses. (5) Level 1 converted to the new format. (6) Automatic rule checks on every level: no ship appears or vanishes on screen, nothing fires from off screen, a "kill everything" section can actually be cleared in time, density stays inside a budget you can edit. Level lasers now hurt only you, so a path may cross a laser column; the editor flags that as a warning. Tests check these rules, not the level's content, so editing the level never breaks the test suite as long as the rules hold.

**Left out.** Dynamic squads, roles and squad messages in Assault (they stay in Open Space). Kill-everything sections may no longer hold structures (turret groups, fences, jammers), and no Assault level may use EMP sources: both are today's rules, now checked on the level file. Difficulty variants of a level (phase 16). Nobody here can open the editor, so the timeline panel and the drawn overlays are built and logic-tested but never seen; you are the first to use them. Nothing is play-tested.

**Main risks.** The default paths are guesses and will feel stiff until you redraw them. The editor panel may need a fix-up round once you try it. Retiring level 1's AI checks leaves level 1 unguarded on pacing until its conversion lands (about two-thirds of the way through). Converting about 300 spawns is mechanical, but big: it runs through a converter with a fixed rule per screen edge, and stops for your call if more than 10 spawns need fixing by hand.

**Your choices (default taken in brackets):**
1. Bosses keep their own fixed movement and attack patterns, and everything else in a level flies a drawn path? [yes]
2. A path is fixed in the world once its ship appears, starting from wherever the screen is at that moment (today's rule). The alternative is "glued to the screen", but because the camera follows you, a glued enemy would move with you and you could barely dodge it. [fixed in the world]
3. Aimed shots and aimed charges (ram, drones) aim at you at the moment they fire, so they are fair and readable but differ with your position. The alternative is fixed directions only. [aimed allowed]
4. Retire level 1's AI timing checks at the start, to make room in the test-time budget (frees about 25–30 s)? [yes]
5. Tests check rules, never level content, so your edits never fail the suite unless they break a rule? Density limits live in a file you can edit. [yes]
6. Keep the Assault halves of the enemy AI in the code, unused by levels, for the phase 17 cleanup to decide? [keep]
7. Delete the unreachable level 2 rather than convert it? [delete]
8. Your EMP freezes a path-flying ship in place for its 5 s stun (it stays shootable, and an attack it was making is cancelled), then it resumes its path where it stopped? The ram stays immune, as today. [yes]
9. Coordinates in the new format are screen pixels (1280 × 720) instead of the old half-size design units? [pixels]
10. Level 1's laser columns and its opening laser wall stop hurting enemies, asteroids and allies (they hurt only you), because ships on fixed paths cannot dodge them; the alternative is to keep the kill and redraw most early paths around the columns. [lasers hurt only you]

## For every task

- **The phase in one line:** an Assault level is data the owner draws in the Godot editor. Every non-boss ship in a level flies an authored
  **route** (a `Curve2D` in screen pixels, with stops and cues) on a physics-tick clock. Its brain is suspended for its whole life, it uses no RNG,
  and it acts only through cues. Open Space is unchanged.
- **Names (owning task):** `EnemyRoute` (Resource: curve, `speed`, `stops`, `cues`, `face`, `ease_legs`, `entry_edge`, t2), `RouteStop` / `RouteCue`
  (t2), `RouteTimeline` / `RouteSample` (pure math, t2), `RouteEdge { TOP, LEFT, BOTTOM, NONE }` (t2), `RouteFollower` (Node, the only writer of a
  route ship's position and rotation, t3), `AssaultFrame` (anchor origins, t3), `ArenaCamera.follow_offset()` and a shake-free
  `ArenaCamera.enemy_view_rect()`, so `EnemyWorld.view_rect()` never includes camera shake (t3), `RouteSpawnAnchor { VIEW_AT_SPAWN, WORLD_X_VIEW_Y, WORLD }` (t3), `RouteActions` (RefCounted
  base, one subclass per family; static `RouteActions.script_for_scene(scene)` / `script_for_script(script)`, t4), `LayoutMotion { ROUTE, OWN }` (t6),
  `WaveManager.advance()` / `spawn_position()` / `level_seed` / `pending_count()`, `LaserRay.lethal_window()` (t5), `WaveManager.spawn_now()` / `live_spawn()` (t6), `AssaultLayout` / `LayoutSection` /
  `LayoutWave` / `LayoutSpawn extends Path2D` / `RouteLaunchPath extends Path2D` / `LayoutEvent` + `LayoutEventKind` (`@tool`, t7), `LayoutCompiler` (t7), `LayoutLint` /
  `LintIssue` / `LayoutBudget` (t8), `LayoutTimelineModel` (t9), plugin `addons/assault_layout/` (t9). All enums are append-only. Folders: runtime
  `assault/scenes/systems/routes/`, layout `assault/layout/`.
- **A family's actions file** is named after its root script: `<root script basename>_route_actions.gd` beside it (`fighter.gd` →
  `fighter_route_actions.gd`). `RouteActions.script_for_script()` walks the root script and its base scripts and returns the first such file that exists;
  a chain reaching `BaseEnemy` with none returns the base `RouteActions`; anything else returns null (no actions). Runtime and editor use this one rule.
- **Editor-safe code.** Enemy scripts are not `@tool`, so in the editor an instantiated enemy root is a placeholder whose methods cannot be called.
  The compiler, the lint, the timeline model and every `describe()` therefore **never instantiate an enemy scene**: they read scenes through
  `PackedScene.get_state()` and configs through their exported fields only, and build actions with `script_for_scene(scene).new()`. A resource
  the editor calls a method on is `@tool` (formation scripts, route data, t7); any other resource is read by fields only.
- **Coordinates.** A route's points are **view pixels**: (0, 0) is the top-left of the 1280 × 720 frame it is anchored to, +y down. No `WORLD_SCALE` in
  anything new. World = `AssaultFrame.origin(tree, anchor)` + point. `VIEW_AT_SPAWN` (default) = the camera's follow offset at the spawn tick (shake
  excluded); `WORLD_X_VIEW_Y` = (0, follow_offset.y); `WORLD` = (0, 0). Once a ship spawns its route is fixed in the world. The Assault world is
  x −100…1380, y −380…1100; the camera pans x ±100, y ±380 from rest; `EnemyWorld.projectile_world_rect()` is the world + 64 px.
- **Clock.** Level time advances only on physics ticks (t5): `WaveManager.advance(delta)` from `_physics_process`, delayed spawns counted in ticks,
  `LevelDirector` durations, waits and the ENEMIES_CLEARED timeout on `physics_frame` / physics delta, level lasers on `LaserRay.physics_clock` (every
  phase, the charge-up included). **Level lasers (columns, the opening wall) hit only the player** (`hit_mask_override` 128, t5, owner choice 10).
  No `SceneTreeTimer`, `create_timer` or `_process` decides anything in a level. A route's clock is its `RouteFollower`'s accumulated physics delta.
- **Route ships.** `RouteFollower` waits for the actor's `ready` if needed, then runs the suspension sequence (actor `set_physics_process(false)`, the
  `AIStateMachine` node disabled, `suspend_ai()`, contact armed) and marks the actor route-driven. `on_suspended()` must start no self-timed fire: each
  family task deletes its own rail fallback weapon and its `rail_*` config fields, and the test rows that used them (sanctioned per family, below).
- **EMP on a route ship** (t3): `BaseEnemy.answers_emp()` is true for a route-driven ship, so the player's EMP Blast calls `apply_emp()` (never the
  process-disable stun). For the window the follower holds the route clock and position, cancels a running action, and counts the window down on its
  own physics tick (`x -= delta`, over at `x <= 1e-6`); the hull stays shootable. The Ram Corvette stays immune (the module's immune list).
- **Cues are the only way a route ship acts.** A cue = (time since spawn, or a stop index + offset) + action name + flat params (numbers, strings,
  StringNames, bools; a launched route is named by a `RouteLaunchPath` child, never embedded). `describe()` gives each action's `duration`,
  `needs_stop`, `fires`, `ends_route` and `ordnance_tail` (INF = never ends). Actions run on the follower's tick, aim at the player's position (plus an
  optional linear lead) **when they fire**, release rounds only with the hull inside `EnemyWorld.view_rect()` (shake-free; else the round is skipped), and
  draw no random numbers.
- **Determinism.** Same level + same player trajectory ⇒ the same enemy positions, rotations, fire times and directions, at any frame rate.
  `WaveManager` stamps `rng_seed` (`hash([level_seed, section, wave, entry, slot]) & 0x7FFFFFFF`, never 0) on every spawned node that has a `Brain`
  child or an `rng_seed` property; **a node that spawns brained members itself** (`TurretGroup`, `BigAsteroid` splits, boss bays, hangars, the tender)
  forwards `hash([its seed, member index])`. A new `randomize()` on a level path fails t22's sweep.
- **Tests check rules, not content.** No gate pins a level's waves, offsets or paths after t20b; `LayoutLint` errors fail the gate; density ceilings
  and the boss tail allowlist live in the owner-editable `LayoutBudget`.
- **Bosses and structures** spawn with `LayoutMotion.OWN` (placed at the spawn's first point, their own Assault logic), only from lint L7's allowlist.
- **Frozen gates.** A level-1 AI gate is retired only where §2.2 (t1) or §2.21.2 (t20b) lists it. Every other existing gate stays green; a task edits
  an existing test only where its own section sanctions that file. Open Space and hub rows are never edited.
- **Tests:** GUT under `tests/`; read `tests/README.md` first (save sandbox, signal arity, LevelDirector coroutine leaks). Prefer pure-math and
  hand-ticked rows (`dt = 1/64`). A row asserting "every X" also asserts X happened at least N times. Run `scripts/check-test-leaks.sh` after
  touching anything that awaits. Gate output < 1 MiB.
- **Gate time:** GUT `Time` ≤ 240 s hard, 237 s escalation line. Each task records an interleaved before / after pair in `tests/README.md` →
  *Gate time* and stays within its allotment (§4.1) × 1.5; beyond that it stops and reports.
- **Conventions:** signals declared with their arity; per-frame output behind `OS.is_stdout_verbose()`; never hand-type or copy a `uid://` (leave it
  out, or mint one per `tests/README.md`); flat `.tres` configs; a new tuning number is a config or resource field; every `@tool` script guards
  editor-only drawing with `Engine.is_editor_hint()` and also loads and runs headless (`test_project_load_integrity.gd`).
- **Logging:** a deviation a later phase depends on goes in `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` under `### Phase 15, built in tN`.
  A structural change runs `updating-project-docs`. Numbers marked *(judgement)* are untested starting values: say so where you write them.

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

**Why not reuse the old movement resources (rejected alternative).** `CurveMovement` (`global/resources/movement/curve_movement.gd`, an editor-drawn
`Curve2D` at constant baked speed), `HoldMovement` and `SequenceMovement` can already express "fly here, stop, leave". They are replaced, not extended,
because (a) they are in 640 × 360 design units multiplied by `WORLD_SCALE` at runtime, which is what ideas §31 and ENEMIES.md Part 1 §7 ask to remove;
(b) a sequence has no stop index for a cue to hang on, so "fire 0.3 s into the second stop" cannot be said; (c) `MovementResource.sample()` is
per-instance state (`PlayerFocusMovement` is duplicated per actor), whereas the lint and the editor need a pure timeline (`RouteTimeline`) that answers
"where is it at t" for any t without a node; (d) their consumer, `EnemyPathMover`, culls on the camera, which §38 retires; (e) the phase's mandate
retires that stack. `Curve2D` itself, and Godot's path tool for drawing it, are reused as they are.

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

GUT closed Phase 14 at 233.82 s (one `verify.sh` run; ceiling 240 s, escalation line 237 s). This phase adds ≈ 20.1 s of new rows (§4.1) and in
t20b retires the rest of level 1's AI gates. t1 makes room first by retiring the level-1 gates that **replay the AI** (owner choice 4). They become
meaningless the moment level 1 is strict, and they are the suite's slowest files.

**Target:** every test row that reads `Level1Director` (its `_build_sections()`, its section builders or its schedules) or
`tests/helpers/level1_slice_replay.gd` **and runs or replays the AI** (a brain ticks). Arithmetic rows that only read the spawn data stay for t20b.

**Retire in t1 (delete the file or the named rows):**
- `test_level1_fighter_fire_density.gd`: the three measured `WaveManager` runs. Keep its schedule row only if it reads no AI; else delete the file.
- `test_level1_fighter_exit.gd`, `test_level1_specialist_exit.gd`, `test_level1_drone_exit.gd`, `test_level1_ph8_attacks.gd`,
  `test_level1_ph9_attacks.gd` (whole files).
- The "attack-in-budget from every level-1 spawn class" rows: in `test_sniper.gd` (they read `Level1Director._build_sections()` directly, about
  `:965–1083`) and `test_ram_corvette.gd` (likewise, about `:1292–1429`), and the rows that replay through `level1_slice_replay.gd` in `test_bomber.gd`,
  `test_mine_layer.gd`, `test_missile_corvette.gd`, `test_support_ship.gd`, `test_heavy_gunship.gd`, `test_twin_laser_drones.gd` and
  `test_laser_tender.gd`. The family's other rows stay.
- **Every lit replay of `test_level1_heavy_spawns.gd`** (each row calling `level1_slice_replay.gd` with `light_lasers`, the carrier's and the
  gunships'): they emulate the director on an idle clock, which t5 moves to physics. Its arithmetic pins stay for t20b.

**Not in t1** (arithmetic rows, cheap; t20b retires them with the director switch): `test_engagement_deadline.gd`, the `test_level1_*_spawns.gd` pin and
density files, `test_level1_laser_columns.gd`, `tests/helpers/level1_drone_concurrency.gd`, `specialist_exit_probe.gd`, `ph*_exit_keys.gd`.

**Measure.** Two interleaved runs before (B, on a clean `git archive HEAD` copy) and two after (A), with `scripts/gate-time.sh`. Record B, A and the freed
F = B − A in `tests/README.md` → *Gate time*. **Required: F ≥ 13 s and F ≥ B + 13.5 − 237** (the tasks before t20b add 13.5 s, §4.1, so 233.82 − 13 + 13.5 = 234.3 s stays
under the 237 s line with 2.7 s of slack; expected 25–30 s: fire density ≈ 18 s, the exit replays ≈ 10 s, the attack replays ≈ 5 s). The 233.82 s
baseline is one run, so B is re-measured here and the second condition uses it. If either fails, stop with `Result: ESCALATE`, the measured
table, and **the smallest set of tasks whose allotments (§4.1) close the gap if scheduled after t20b**: only t9 (0.4 s), t24 (0.4 s) and t25
(0.3 s) can move (everything else feeds t20a), so a gap above 1.1 s means trimming rows, and the report says which. Delete `level1_slice_replay.gd` only if no caller remains; else
leave it for t20b. Update `CLAUDE.md`'s gate list for every retired file (one line each: "retired in Phase 15 t1, level 1 is strict"). Log the list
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
| `entry_edge` | enum `RouteEdge { TOP, LEFT, BOTTOM, NONE }` (append-only) | NONE | metadata for templates (§2.20): the screen edge point 0 sits on. RIGHT is LEFT mirrored. Never read at runtime |
| `slide_range` | `Vector2` | (0, 0) | metadata for templates (§2.20): how far (min, max, px) the body may slide along its entry edge and stay lint-clean. Never read at runtime |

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
- `mirrored(axis_x := 640.0) -> EnemyRoute`: every point x' = 2 × axis_x − x; **handles are relative, so each in / out handle becomes (−hx, hy)**;
  `face_angle` negated; stops and cues copied. A view route mirrors about 640 (x' = 1280 − x); a launch route (§2.18, relative to its launch point)
  mirrors about 0. `translated(offset) -> EnemyRoute` moves points only. `with_point(i, p) -> EnemyRoute` replaces one point (the converter, §2.21.1).
- Constant speed: arc length via `Curve2D.get_baked_length()` / `sample_baked()`. **The offset of each curve point along the baked length is the
  cumulative sum of its segments' lengths** (segment i = a two-point `Curve2D` of points i, i+1 with their handles, `get_baked_length()`), scaled so
  the sum equals the whole curve's baked length. Never `get_closest_offset(point)`: on a looping or self-crossing curve (razor loops, figure-eights)
  a later point lying on an earlier segment would get the earlier offset. Heading from `sample_baked_with_rotation()`.

**Tests (`tests/unit/test_route_timeline.gd`, pure, no tree):** a straight two-point route at 200 px/s: total time = length / 200, position at t/2 is
the midpoint within 0.5 px; a stop holds the position within 0.01 px for exactly `hold`; `speed_after` changes the second leg's time; `ease_legs` keeps
the total time and has speed 0 at a stop; heading follows the tangent and is kept while held; **a loop route** whose point 3 lies exactly on segment 0–1: its stop on point 3 holds at
point 3 and arrives after the stop on point 1 (fails with `get_closest_offset`); **mirror**: on a route with non-zero handles,
`mirrored().sample(t).position.x == 1280 − sample(t).position.x` (± 0.5 px) and y equal at t = 0.1, 0.37, 0.5, 0.83 × total (fails if handles are
mirrored like points), and `mirrored(0.0)` likewise about 0; translate moves every sample by the offset; boundary: t < 0 and t > total clamp; a stop on point 0 or the last point is rejected (`push_error`, ignored); a one-point curve gives total 0 and `done`.

### 2.4 The Assault frame and the RouteFollower (t3)

**`AssaultFrame`** (`assault/scenes/systems/routes/assault_frame.gd`, static): `origin(tree, anchor: RouteSpawnAnchor) -> Vector2` per the anchor rules
in *For every task*; `view_size()` = (1280, 720).

**Shake-free view (one rect for everything).** `ArenaCamera._process` writes `offset = _follow_offset + CameraShake.get_offset()`
(`arena_camera.gd` about `:146`), and `CameraShake.get_offset()` draws a fresh `randf_range` per call, so today `enemy_view_rect()` (and with it
`EnemyWorld.view_rect()`, which bosses, the world-anchored `TurretGroup` and every brain read) jitters randomly whenever the player is hit. In this
task: `ArenaCamera` stores the shake it applied (`_applied_shake: Vector2`, set on the line that writes `offset`, ZERO otherwise);
`follow_offset() -> Vector2` returns `offset - _applied_shake`; **`enemy_view_rect()` uses `offset - _applied_shake` instead of `offset`**. With no
shake the result is bit-identical to today (a test that sets `cam.offset` by hand still pans the rect, because `_applied_shake` stays ZERO), so every
existing gate keeps its meaning; if an existing row turns out to depend on shake inside `view_rect()`, stop with `Result: ESCALATE`. There is no
separate "steady" rect: the end rule and `RouteActions.in_view()` use `EnemyWorld.view_rect()`.

**Origin.** With an `ArenaCamera`: origin = `cam.global_position + follow_offset() - view_size() / 2` for VIEW_AT_SPAWN (the x / y parts for the other
anchors). With another active `Camera2D` (a few tests use a plain one): the same formula with `cam.offset`. With no camera, `Vector2.ZERO` and the
follower `push_error`s once (routes are Assault-only).

**`RouteFollower`** (`route_follower.gd`, `class_name RouteFollower extends Node`), added as a child of the ship. It may be added before the ship is in
the tree or before the ship's `_ready()` has run: `BaseEnemy` resolves its brain, mover and `contact_profile` in its own `_ready()`, which runs after
its children's, so the follower's `_ready()` starts with `if not actor.is_node_ready(): await actor.ready` and only then runs the setup below (a
follower that ran it early would leave contact unarmed, never call `on_suspended()`, and have its rotation overwritten by `_rotate_sprite()`).
- Exports: `route: EnemyRoute`, `anchor: RouteSpawnAnchor` (default VIEW_AT_SPAWN), `origin_override: Vector2 = Vector2.INF` (set by launchers such as
  a carrier hangar, §2.18: the world origin to use instead of `AssaultFrame`).
- Setup (after the actor is ready): resolve the actor (any `Node2D`; a `CharacterBody2D` gets the suspension sequence: actor
  `set_physics_process(false)`, an `AIStateMachine` child disabled, `suspend_ai()` when present); call the actor's duck-typed
  `set_route_driven(true)` (`BaseEnemy` stores it; read by `is_route_driven()`); fix `_origin` once; place the actor at `origin + sample(0).position`
  and face it; build its actions with `RouteActions.script_for_script(actor.get_script())` (t4; null = no actions), `.new()`, `setup()`. Until setup ran,
  `_physics_process` does nothing.
- `_physics_process(delta)`: first the EMP hold (below); then `_t += delta`; write `global_position = _origin + sample(_t).position`; write `rotation` per `face` (TRAVEL: heading −
  `EnemyMover.sprite_forward_angle_of(actor)`; FIXED: `face_angle`; PLAYER: turn toward the player at `RouteActions.face_turn_rate` 3.0 rad/s
  *(judgement)*); fire due cues (t4); tick the actions; last, call the actor's duck-typed `route_tick(delta)` when it has one (the actor's own
  `_physics_process` is off, so this is where a non-brain actor keeps a physics-clocked job: allies tick their gun there, t10).
- **The end rule** (replaces every camera cull for route ships): when `sample(_t).done`, the actor is freed at once if its hull rect (body shape AABB
  × global scale) does not intersect `EnemyWorld.view_rect()` (shake-free, above). Otherwise it keeps moving along its last heading at its last non-zero leg speed (min
  `min_exit_speed` 120 px/s) until the hull leaves the view or its centre leaves `EnemyWorld.projectile_world_rect()`, then it is freed. A dash
  (§2.13) uses the same rule from its own end.
- An action may take over motion (`RouteActions.motion_override() -> bool`, then `override_position(delta) -> Vector2` and `override_rotation()`); while
  it does, the route clock still advances but the route is not sampled; an `ends_route` action finishes the route (no later cue fires).
- **EMP (the Phase 9 rule kept: an EMP'd enemy stays tangible).** Today a railed ship answers `answers_emp()` false, so the player's
  `EMPBlastModule` falls back to `_stun_enemy()`: `PROCESS_MODE_DISABLED` for 5 s ended by a `SceneTreeTimer` (`emp_blast_module.gd` about `:43–70`).
  That removes the hull from physics (unshootable) and ends on an idle frame. Fix in t3: `BaseEnemy.answers_emp()` returns `is_ai_driven() or
  is_route_driven()`; `apply_emp()` on a route-driven ship does not call the suspended brain's `on_emp_started()` (guard `not _ai_suspended`), but
  shows `EmpStatic` and sets the window as today. **Every override of `apply_emp()` gets the same guard**: `Carrier.apply_emp()` calls
  `_carrier_brain.on_emp_refreshed()` on a repeat EMP (`carrier.gd` about `:149–154`) and must skip it while the brain is suspended; grep for any other
  override. Because the actor's own `_physics_process` is off, **the follower counts the window**: each tick, if
  `actor.is_emp_disrupted()`, it calls the new `BaseEnemy.step_emp(delta)` (the existing `_step_emp`, made public: `x -= delta`, over at
  `x <= EMP_CLOCK_EPSILON`), calls `cancel()` once at the window's start on its actions when it has any (t3 writes the call; actions arrive in t4, which
  tests it: a cancelled cue is not retried; a cancelled dash continues by the end rule along its locked direction after the window), writes the same
  position and rotation, and returns without advancing `_t`. The route resumes on the tick the window ends. The Ram Corvette is on the module's immune list, unchanged. A non-`BaseEnemy` route actor
  (ally, asteroid) is not in group `enemies` or is immune, so the EMP never reaches it.
- Signals: `route_finished` (no arguments), `cue_fired(index: int)`.
- Read-only: `route_time()`, `origin()`, `timeline()`.

**Single-writer note.** A route ship's `EnemyMover` is halted by `suspend_ai()` and not stepped (actor physics off), so the follower is its only motion
writer, exactly as `EnemyPathMover` was. `test_enemy_mover_single_writer.gd` sweeps brains and mover-driven roots, not this node; no allowlist change.

**Tests (`tests/integration/test_route_follower.gd`, hand-ticked, `dt = 1/64`, an `ArenaCamera` rig with a settable follow offset):** the fixture enemy
on a route sits at the sampled point every tick (≤ 0.01 px); anchors: VIEW_AT_SPAWN uses the offset at spawn and ignores later pans, WORLD_X_VIEW_Y
and WORLD; camera shake at spawn does not move the anchor; **shake-free view:** with `CameraShake` kicked, `enemy_view_rect()` equals the unshaken
rect, and with `cam.offset` set by hand and no shake it equals today's formula (bit-identical control); a plain `Camera2D` origin uses its `offset`; its brain never ticks (a counting fixture brain stays at 0) and `is_ai_suspended()`;
rotation per `face` (TRAVEL against the fixture's `sprite_forward_angle_of`, compared with `angle_difference()`); the end rule frees off-view at
`total_time` exactly, keeps going when the end is in view (camera panned) and frees on leaving the view, frees at the projectile rect when the view
follows, and ignores camera shake; **a follower added before the actor's `add_child()`** ends with contact armed, `is_ai_suspended()`, the brain's
`on_suspended()` called once and the route's rotation (not `_rotate_sprite()`'s); **EMP with the real module** (an `EMPBlastModule.try_activate()`
from a player stub on a route fixture enemy, real physics at 4×): the ship's `process_mode` stays INHERIT, a real player bullet hits it during the
window (health drops), its position is unchanged across the window, its route time resumes on the exact tick `_STUN_DURATION` of physics time
later (±1 tick) (action cancellation is t4's row); a second EMP on a route-driven `Carrier` does not call its suspended brain; control: an AI-driven
fixture still takes the brain path; boundary: a route of one
point frees on the first tick when off view.

### 2.5 Cues and route actions (t4)

`RouteCue` (`route_cue.gd`, Resource, data written in t2): `time: float = -1.0` (seconds since spawn; used when `stop` < 0), `stop: int = -1` (index
into `route.stops`; the cue fires at that stop's arrival + `offset`), `offset: float = 0.0`, `action: StringName`, `params: Dictionary` (flat values
only: numbers, strings, StringNames, bools; a launched route is named by the node name of a `RouteLaunchPath` child of the spawn, §2.8, never
embedded). Its firing time is `RouteTimeline.cue_time(cue)` (t2).

`RouteActions` (`route_actions.gd`, `class_name RouteActions extends RefCounted`):
- **Finding a ship's actions without instantiating it (editor-safe).** Enemy root scripts are not `@tool`; in the editor an instantiated enemy root is
  a placeholder whose methods cannot be called (reproduced by the round-5 review in Godot 4.6.3: "Attempt to call a method on a placeholder
  instance"). A `RefCounted` made with `.new()` from a script runs fine in the editor. So:
  - `static func script_for_script(root: Script) -> Script`: walk `root`, then `root.get_base_script()` …; for each, the candidate is
    `<dir of its resource_path>/<basename>_route_actions.gd` (`fighter.gd` → `fighter_route_actions.gd`); return the first that
    `ResourceLoader.exists()`. A chain that reaches `base_enemy.gd` with none returns the base `RouteActions` script; a chain that never reaches it
    (allies, asteroids, structures) returns null.
  - `static func script_for_scene(scene: PackedScene) -> Script`: the root node's `script` property read through `scene.get_state()` (walking an
    inherited base scene when the root has none), then `script_for_script()`. Never `instantiate()`.
  - `static func describe_scene(scene) -> Dictionary`: `script_for_scene(scene).new().describe()` (empty when null). The compiler (§2.8 cue enum), the
    lint (L4–L6, L8) and the timeline model use only this.
  - Runtime: the follower builds `script_for_script(actor.get_script()).new()` and calls `setup()`. No `make_route_actions()` method on the ship.
- `setup(actor: Node2D, follower: RouteFollower)`.
- `describe() -> Dictionary` — `{ action: { "duration": float, "needs_stop": bool, "fires": bool, "ends_route": bool, "ordnance_tail": float,
  "params": { name: default } } }`. **Static data only**: it reads no actor, no config instance and no tree (a family whose duration depends on its
  config reads the shipped `.tres` through `load()`, never writing to it), so it works on a fresh off-tree instance in the editor.
- `start(action: StringName, params: Dictionary) -> bool` (false = refused: unknown action, or a busy one-at-a-time action, logged when verbose),
  `tick(delta: float)`, `cancel()` (called on route end, on the actor's `tree_exiting` and at the start of an EMP window, §2.4), `busy() -> bool`.
- Helpers every family uses: `player() -> Node2D` (group `player`, null-safe), `aim_point(lead_seconds := 0.0) -> Vector2` (player position + its
  `velocity` × lead when the player exposes one), `in_view() -> bool` (hull centre inside `EnemyWorld.view_rect()`, shake-free since t3),
  `fan(dir, count, spread_deg) -> Array[Vector2]` (fixed, symmetric, no RNG), `pool_fire(pool: BulletPool, from, dir, speed, damage)` (acquire, set
  direction, speed and damage, and set the round's `ProjectileLifetime` from its scene), `launch_route(name: StringName) -> EnemyRoute` (the compiled
  launch route the spawn carries under that name, §2.8; null and a verbose log when missing).
- **Generic actions every `BaseEnemy` ship gets** (base class): `face_player(seconds)` (rotation turns toward the player at `face_turn_rate`, then
  returns to the route's `face`), `light(state)` (the ship's `StateLight` if present: OFF / CHARGING / ARMED …), `wait` (no-op, for preview labels).

**Cue firing.** The follower fires each cue on the first tick with `route_time() ≥ timeline.cue_time(cue)` (in time order; ties in array order),
calling `start()`. A refused start is skipped, never retried. A `fires` action's rounds are released only while `in_view()`.

**Tests (`tests/integration/test_route_cues.gd`, hand-ticked on the fixture enemy with a test `RouteActions` subclass that records starts and ticks):**
cue at a time fires on the first tick at or after it; cue on a stop fires at arrival + offset; ties keep array order; an `ends_route` action stops later
cues; refused starts are not retried; `cancel()` runs on route end and on the actor being freed mid-action; `fan()` is symmetric and identical across
calls; `aim_point()` with lead; `in_view()` ignores camera shake; `face_player` turns at the configured rate and returns; **EMP:** an EMP window
that opens while a test action runs cancels it exactly once, the cancelled cue is not retried after the window, and the next cue fires when the route
clock (frozen during the window) reaches it; boundary: a cue after `total_time` never fires. **Resolution rows:** `script_for_scene()` on the fixture enemy scene returns its `<basename>_route_actions.gd`; on a scene whose
root script extends a script with an actions file (a fixture subclass) returns the parent's; on a plain `BaseEnemy` fixture returns base
`RouteActions`; on `big_asteroid.tscn` / `ally_fighter.tscn` returns null; `describe_scene()` returns the same dictionary as a live ship's actions;
**non-instantiation guard:** a source sweep of `assault/layout/**/*.gd`, `addons/assault_layout/**/*.gd` and `route_actions.gd` finds no
`.instantiate(` except on an `AssaultLayout` scene (comments blanked; a synthetic line proves it fires).

### 2.6 The deterministic level clock (t5)

- `WaveManager`: `_process(delta)` becomes `advance(delta)`, called from `_physics_process`. Delayed spawns (`_spawn_with_delay`'s
  `create_timer`) become a pending list of `{ time_left, spawn }`, counted down in `advance()` (`time_left -= delta`, due at `<= 1e-6`; same order as
  today for equal times), independent of the section clock: **`load_section()` keeps the pending list** (today a delayed spawn's timer also outlives a
  section load), so a spawn pending across a DURATION boundary still appears on its tick. `pending_count() -> int` reports it (formation slots and, from
  t6, train members and mirrored copies go through the same list). `waves_complete` still fires when the last wave triggers. Tests that call
  `_wm._process(x)` switch to `_wm.advance(x)` (sanctioned edit: `test_wave_squads.gd`, `test_fighter_squad.gd`, `test_spawn_camera_pan.gd`, any other
  caller found by grep; in `test_spawn_camera_pan.gd` only that call changes, its "spawn includes the current pan" assertions stay).
- `LevelDirector` (`assault/scenes/systems/level_director/level_director.gd`): DURATION sections advance from `_physics_process`. **Every wait the
  director makes is driven by `physics_frame`**, not `process_frame`: `_wait_tick` is emitted from a handler connected to
  **`get_tree().physics_frame`**, exactly where it is connected to `process_frame` today (`level_director.gd` about `:31–51`), with the same disconnect
  and final emit in `_exit_tree()`. Not from the director's own `_physics_process`: `_advance()` switches the director's processing off for
  WAVES_COMPLETE and ENEMIES_CLEARED sections (about `:104–110`), which is exactly when the waits need the signal. (Today `_wait_tick` rides
  `process_frame`, so the section after an ENEMIES_CLEARED section started on an idle frame.) `_wait_enemies_cleared()`'s timeout and
  `_wait_for_child_exit_or_timeout()` count accumulated physics delta. **The clear-wait also waits for `WaveManager.pending_count() == 0`**: today a
  delayed spawn, a formation slot or (from t6) a train member still pending while the container is momentarily empty lets an ENEMIES_CLEARED section
  end early, and the pending ship then spawns into the next section (`level_1_director.gd` about `:301–303` documents the trap); the timeout still
  ends the wait. The `_cancelled` / `_exit_tree()` seam that ends the polls (the coroutine-leak fix, `test_level_director_polling.gd`) is kept exactly.
- `Level1Director`: its laser-column / skill-challenge / bonus-drone schedule runs from `_physics_process` (until t20b moves those events into the
  layout) and **returns early while `get_tree().paused`**: the director is `PROCESS_MODE_ALWAYS` (`level_1_director.gd:82`, kept for whatever needs it),
  and without the guard a pause would shift columns against the paused `WaveManager`.
- **Level lasers on the physics clock.** `LaserRay` gains `@export var physics_clock := false`. When true, **every phase** is counted in its own
  `_physics_process` (`x -= delta`, over at `x <= 1e-6`): the warn wait (today `get_tree().create_timer()`, `laser_ray.gd` about `:189, :225, :237`),
  INIT and INCREASE (today ended by the master segment's `animation_finished`, about `:203–225`, an idle-frame animation of ≈ 0.56 s), IDLE (the active
  span), DISSOLVE and the loop's OFF. The INIT / INCREASE / DISSOLVE lengths are read from the ray's own `SpriteFrames` (Σ frame durations ÷ animation
  speed, the formula of `tests/helpers/level1_slice_replay.gd::ray_timing()`); the animations still play for the look but no longer drive the phase.
  The 0.1 s re-hit `Timer` uses `TIMER_PROCESS_PHYSICS`. New `static func lethal_window(warn: float, active: float) -> Vector2`: (start, end) of the
  lethal span measured from `start()` (= (w + increase, w + increase + active), w = warn when warn > 0, else init: INIT plays inside the warn wait,
  `laser_ray.gd` about `:181–245`), read from `laser_ray.tscn`'s `SpriteFrames` without instantiating
  a placed level (lint L9 uses it, t8). The level director's columns and `laser_wall.tscn`'s rays set `physics_clock`; the race keeps the default
  (bit-identical).
- **Level lasers hit only the player (owner choice 10).** `LaserRay._HIT_MASK` is `128 | 256 | 512`, so today a column kills enemies, asteroids and
  route ships alike, and a route ship cannot dodge. The director's columns (`_spawn_laser_columns()`, beside `registers_hazard`) and all 12 rays of
  `laser_wall.tscn` set `hit_mask_override = CollisionLayers` player-hurtbox (128) before `add_child()`. `registers_hazard` stays as it is. The race's
  rays and `test_laser_ray_hit_mask.gd` are unchanged. A remaining row that asserts a level laser kills an enemy (none expected after t1) is a
  sanctioned deletion, logged in DECISIONS.
- **Seeds.** `WaveManager.level_seed: int = 0x5EED15` (export). Every spawned node that has a `Brain` child with `rng_seed`, or an `rng_seed`
  property itself, gets `hash([level_seed, section_index, wave_index, entry_index, slot]) & 0x7FFFFFFF` (0 → 1) before `add_child()`;
  `section_index` is counted by `load_section()`. **Seed forwarding:** a node that spawns brained members itself forwards `hash([its seed, member
  index]) & 0x7FFFFFFF` (0 → 1) to each member before the member's `add_child()`. In this task: `TurretGroup` gains `@export var rng_seed := 0` and
  forwards to every member (`turret_group.gd` about `:94–108`; today the members get none, so each `DefenseTurret` brain calls `rng.randomize()` and its
  mounts draw a random scan offset and direction, `turret_mount.gd` about `:92–97`). (`LaserFence` spawns nothing: its posts are scene children with no
  brain, so it needs no forwarding.) A group with `rng_seed` 0 (Open Space, the hub) keeps today's behaviour (bit-identical: no seed written). Boss bays and carrier hangars forward in t17 / t18;
  `BigAsteroid` splits in t10.
- **Spawn anchor.** `WaveManager.spawn_position(tree, design_offset, world_anchored_x := false) -> Vector2` (static) replaces the inline camera read
  at `wave_manager.gd:194` and the director's bonus-drone math, using `ArenaCamera.follow_offset()` (shake excluded, added by t3; this task depends on
  t3), and `Camera2D.offset` when the active camera is not an `ArenaCamera` (so `test_spawn_camera_pan.gd`'s plain camera keeps its meaning). The six entities that subtract
  the camera pan themselves keep doing so until their routes replace them; their `world_anchored_x` path calls this helper.
- **Wall-clock tests (sanctioned edits, budgets and comments only).** The ENEMIES_CLEARED timeout and the child-exit wait move from wall time to
  physics time. `test_station_assault_section.gd` (header about `:12–16`), `test_level_director_polling.gd` (about `:53–72`, and its comments naming
  `process_frame`) and `test_level1_fortress_section.gd` (about `:63, :129`) are sized to the old semantics: edit only their time budgets, the way they
  advance the clock (physics frames instead of process frames) and comments; every assertion keeps its meaning. If one needs more than that, stop with
  `Result: ESCALATE`.

**Tests (`tests/integration/test_level_clock.gd`):** a WaveManager driven only by physics ticks triggers waves at the tick where accumulated physics
time first reaches the trigger, and its delayed spawn at trigger + delay to the tick; a delayed spawn pending across `load_section()` still spawns on
its tick; **an ENEMIES_CLEARED section whose last wave has a 2.0 s delayed spawn and an empty container at the trigger does not end until that spawn
has appeared and been freed** (fails without the `pending_count()` wait), and still ends at its timeout if the ship lives; idle frames without physics ticks advance nothing (call
`_process` directly: no effect); the same section at a 4× and a 16× clock (time scale and physics ticks scaled together, step 1/60) gives the same
spawn tick list; seeds are stable across runs and differ per slot; a section's ENEMIES_CLEARED timeout fires after the physics-time timeout; **an
ENEMIES_CLEARED section followed by a DURATION section: the second section's first wave spawns on the same physics tick in a 4× and a 16× run**
(fails with `_wait_tick` on `process_frame`); the director's waits still end while its own processing is off (WAVES_COMPLETE / ENEMIES_CLEARED
sections); a `physics_clock` `LaserRay` turns lethal on the tick warn + increase is used up and starts dissolving on the tick that + active
is used up, at 4× and 16× alike, and equal to `lethal_window()`; **with the tree paused for 2 s mid-section, the director's next column spawns at the same
`WaveManager` section time as without the pause**; **a director column and a `laser_wall.tscn` ray hurt a player hurtbox and do not
hurt a fixture enemy hurtbox (layer 512) or a big asteroid standing in the beam** (control: a default ray still hurts the enemy); **two turret-group spawns from the same level seed give their members identical mount scan offsets and
directions**, a different `level_seed` gives different ones, and a group with `rng_seed` 0 writes no member seed (Open Space control);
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
| `launch_routes` | `Dictionary` (StringName → `EnemyRoute`) | routes a launcher action sends its launched ships on (carrier hangar drones, tender drones), compiled from the spawn's `RouteLaunchPath` children (§2.8); points relative to the launch point. Empty by default |

`WaveManager` copies `launch_routes` onto the spawned ship's `RouteFollower.launch_routes` (a new field of the follower, added in this task), where
`RouteActions.launch_route(name)` reads it. A mirrored copy gets each launch route `mirrored(0.0)` (mirrored about its launch point).

A route entry's spawn point is `AssaultFrame.origin(anchor) + route.curve` point 0. `base_offset` is ignored for route entries (the compiler sets it to
the same point in design units for any old reader). A `formation` on a route entry spawns one copy per slot with `route.translated(slot offset ×
WORLD_SCALE)` and the slot delay. This is the only place a formation and `WORLD_SCALE` meet, because `FormationResource` is in design units.

**Seeds.** Each copy (formation slot, mirror, train member) is its own `slot` in the seed hash (`hash([level_seed, section, wave, entry, slot])`), so
no two copies share a seed.

**Pending copies.** Every copy that is not spawned on the trigger tick (a train member, a delayed slot or mirror) goes on t5's pending list
(`{ time_left, spawn }`, counted down in `advance()`, kept across `load_section()`), so `WaveManager.pending_count()` includes it and an
ENEMIES_CLEARED section cannot end while a train is still arriving (t5's clear-wait waits for `pending_count() == 0`).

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
existing `test_wave_manager*` / `test_wave_squads.gd` rows stay green. **Scoring row** (a real `ScoreTracker` on the test's `WaveManager`): a route
ship killed by damage adds its `score_value` and counts as a kill; a route ship freed by the end rule unkilled counts as an escape (the combo × 0.75
path, as for rails today), and a `counts_as_escape` false ship (the bonus drone) does not; a mirrored pair and a train of 3 enter the wave tally as
separate ships (2 and 3), and killing all of them pays the wave-clear bonus once, killing all but one does not. **Pending row:** a train of 3 at 1.0 s
spacing in an ENEMIES_CLEARED section, its first member killed at once: `pending_count()` is 2, then 1, then 0, and the section does not end before
the third member has spawned.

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
| `RouteCueMarker` (child of a spawn) | `time` / `stop` / `offset`, `action` (an enum hint built in `_validate_property()` from `RouteActions.describe_scene(spawn.enemy)`, which never instantiates the enemy scene, so it works on the editor's placeholder-only enemy scripts), `params` |
| `RouteLaunchPath` (`Path2D`, child of a spawn) | its own `curve` (drawn with the path tool), `speed`, `face`, `stops` / cues as its own `RouteStopMarker` / `RouteCueMarker` children. Compiled to an `EnemyRoute` whose points are **relative to the launch point** (point 0 is moved to (0, 0)); stored in the entry's `launch_routes` under the node's name. A cue names it by that name in its `params` (e.g. `{ "hangar": "port", "route": "PortDrones" }`) |
| `LayoutEvent` | `trigger_time`, `kind: LayoutEventKind { LASER_COLUMNS, SKILL_CHALLENGE, BONUS_DRONE, LASER_WALL }` (append-only), `columns: PackedInt32Array`, `warn`, `active`, `challenge: SkillChallengeResource`, `scene: PackedScene` (LASER_WALL: the wall scene, default `assault/scenes/hazards/laser_ray/laser_wall.tscn`; placed at the event node's position in the section frame, anchor WORLD, i.e. world = that position) |

**Editor-callable resources are `@tool`.** In the editor a method call on a resource whose script is not `@tool` is a `SCRIPT ERROR` ("Attempt to call
a method on a placeholder instance", reproduced by review round 6 in Godot 4.6.3); reading its exported fields works. `FormationResource`
(`global/resources/formation/formation_resource.gd`) stores no slots: they exist only through `compute_slots()`, which each of its six subclasses
(`cluster_`, `diagonal_`, `line_`, `v_`, `w_`, `wedge_formation.gd`) overrides, and the lint, the timeline model and the drawing need them. So this
task adds `@tool` to `formation_resource.gd` and its six subclasses (pure math, no side effects), and to `EnemyRoute`, `RouteStop`, `RouteCue` and
`LayoutBudget` (in case they gain methods). Any other resource the editor-side code touches is read by fields only.

**Frames.** Every section is drawn at its own place on the 2D canvas (the section node's position, e.g. x = 0, 1600, 3200 …). A spawn's route points
in view pixels = `section.global_transform.affine_inverse() * spawn.global_transform * curve point`, so the owner can drag a whole path by moving its
node or a whole section by moving the section. Compiled names: `<section>/<wave node name>/<spawn node name>` (unique; the lint checks).

**`LayoutCompiler.route_from_path(path: Path2D, relative_to := Vector2.ZERO) -> EnemyRoute`** (static) turns one `Path2D` (a `LayoutSpawn`, a
`RouteLaunchPath`, or a boss bay's route path) and its `RouteStopMarker` / `RouteCueMarker` children into an `EnemyRoute`; `compile()` uses it for
every route, and t18 uses it for boss bays.

**`LayoutCompiler.compile(layout: AssaultLayout) -> Array[LevelSection]`** (static; works on a freshly instantiated, off-tree layout): builds
`LevelSection` → `WaveResource` → `SpawnEntryResource` (route, cues from the marker children, stops), plus `LayoutCompiler.events(layout) ->
Dictionary` (`{ section_name: [ { "time", "kind", … } ] }`, the shape of `Level1Director.laser_column_schedule()`). Pure data out, no node kept.

**Editor drawing** (`_draw()` only when `Engine.is_editor_hint()`; nothing drawn at runtime): the section's 1280 × 720 frame (solid), its camera pan
range (dashed, x ±100, y ±380), the path with a tick every 0.5 s of travel (spacing shows speed), stop circles with "hold 1.2 s", cue diamonds with
the action name, the spawn's alive window "11.0–17.4 s" (section time), and the ship's sprite as a ghost at `preview_time` (texture read from the
enemy scene's first `Sprite2D` / `AnimatedSprite2D` via `PackedScene.get_state()`, the transparency test's method). Spawns not alive within
`preview_time` ± 2 s are drawn faint unless `show_all_paths`. The mirror and the train are drawn too.

**Tests (`tests/integration/test_layout_compiler.gd`, building small layouts in code and from a fixture `.tscn`):** sections, waves, triggers, delays,
names, stops, cues compile exactly; a `RouteLaunchPath` child compiles into `launch_routes` under its node name with point 0 at (0, 0), and a cue
naming it resolves through `RouteActions.launch_route()` on the spawned ship; the cue enum of a `RouteCueMarker` under a fixture-enemy spawn lists the
fixture's actions, built with no enemy scene instantiated; moved spawn and moved section nodes compile to the same view points as unmoved ones with the offset applied;
mirror / train / formation fields pass through; events compile to the column-schedule shape; the compiled sections run through `WaveManager` and spawn
route ships; a LASER_WALL event compiles with its scene and position; every formation script and the route data scripts start with `@tool` (source
check); every `@tool` script loads headless with no error (the load-integrity test covers `assault/layout/`); boundary: an empty wave compiles to
an empty `WaveResource`; a spawn with no `enemy` is skipped with a lint error, not a crash.

### 2.9 Layout lint (t8)

`LayoutLint.check(layout: AssaultLayout) -> Array[LintIssue]` (`assault/layout/layout_lint.gd`; `LintIssue` = `{ severity: ERROR | WARNING, rule: StringName,
node_path: NodePath, message: String }`). Runs on compiled data, so the gate and the editor dock (§2.10) share it. **It never instantiates an enemy
scene** (enemy scripts are placeholders in the editor): the hull = the enemy scene's body `CollisionShape2D` read via `PackedScene.get_state()`,
as its AABB × scale (a circle's radius, a rectangle's half-size; the same box the runtime end rule uses), and `hull_half_extent(normal)` = that box's
half-size along an edge normal; actions via `RouteActions.describe_scene(scene)` (t4: resolves
`<root script basename>_route_actions.gd` and calls `.new().describe()`); a scene's class via its root script's `get_global_name()` walking base scripts.

**The camera is not at rest.** The `ArenaCamera` pans its follow offset within x ±100, y ±380 of rest, following the player. A `VIEW_AT_SPAWN` route
is anchored at the pan of its spawn tick and then stays fixed in the world while the camera keeps panning; a `WORLD` route is anchored at (0, 0)
and a `WORLD_X_VIEW_Y` route at (0, pan.y). So every rule below that depends on where the view is states which pan it assumes; "**over the pan
box**" means the rule is evaluated with the anchor and the view at every corner and the centre of the box x ∈ [−100, 100], y ∈ [−380, 380] (each
check is piecewise linear in the offset, so the corners bound it) and the worst result is taken.

| Rule | Severity | Check |
|---|---|---|
| L1 `route_shape` | ERROR | ≥ 2 points, `speed` > 0, every stop point in 1 … n−2, total time ≤ `budget.max_route_seconds` (60) |
| L2 `no_pop_in` | ERROR | point 0 lies outside the view by ≥ `hull_half_extent` along that edge's normal + `budget.edge_margin` (16 px) (a rectangle hull uses its half-size, not a circle around it: the 176 × 280 Carrier needs 140 + 16 px above the top edge, not its 165 px half-diagonal). `VIEW_AT_SPAWN`: in the anchor frame (the view and the route move together at spawn, exact). `WORLD` / `WORLD_X_VIEW_Y`: **over the pan box** at the spawn tick (the view can be anywhere in its range when the ship appears) |
| L3 `no_pop_out` | ERROR | the last point likewise outside the frame (by `hull_half_extent` + `edge_margin`) in the anchor frame; final leg speed ≥ `min_exit_speed` 120 px/s. (Runtime never pops a ship out anyway: the end rule keeps an in-view ship moving until it leaves, §2.4; L3 keeps routes from ending on screen by design) |
| L4 `cue_valid` | ERROR | the action exists in the enemy's `describe_scene()`; params are known keys; a `route` param names an existing `RouteLaunchPath` child; the cue resolves before `total_time` |
| L5 `stop_fits` | ERROR | a `needs_stop` action's [start, start + duration] lies inside one stop's hold; an `ends_route` cue is the last cue |
| L6 `fire_in_frame` | ERROR | for a `fires` action, the ship's position over the action's duration lies inside the frame shrunk by `budget.fire_margin` (24 px), in the anchor frame (rounds outside the shake-free view are skipped at runtime anyway, §2.5; L6 keeps the authored intent visible) |
| L7 `strict_only` | ERROR | `motion == OWN` only for scenes whose root class is on `budget.own_allowlist` (default: `SpaceFortress`, `Dreadnought`, `TurretGroup`, `LaserFence`, `JammingStructure` and its variants, `DefenseTurret`, `HeavyEmplacement`, `LaserRay`); any other scene with a `Brain` child must use ROUTE |
| L8 `clears_in_time` | ERROR | in an ENEMIES_CLEARED section: (a) each route ship's trigger + delay + slot / train offset + route total + **worst exit overrun over the pan box** (from the end point's world position along the last heading at the final speed until the centre leaves `projectile_world_rect()`, the bound when the view follows the ship; maximised over the anchor offset; an end point already off the view at every pan of the box counts 0) + the cues' max `ordnance_tail` ≤ last wave trigger + `enemies_cleared_timeout`; an INF tail is an error; (b) **an OWN spawn is an error** unless its root class is on `budget.cleared_own_allowlist` (default: `SpaceFortress` only), because an OWN structure (turret group, fence, jammer) has no route end and stalls the section to its timeout. The allowlisted bosses' tails (death sequence + persisting ordnance) are checked against the timeout by the GUT row `test_layout_boss_tails.gd` (t20b), from their configs |
| L9 `laser_crossing` | WARNING | **Readability only: level lasers hit only the player** (owner choice 10, t5), so a route ship crossing one is harmless and never an error. WARNING when a route ship's hull (swept per 1/60 s) overlaps a level laser's beam (its world x ± half the beam width) during the laser's warning or lethal span (from the event's time to time + `LaserRay.lethal_window(warn, active).y`, the charge-up included), in section time, at the pan box's centre. Lasers: `LASER_COLUMNS` events (the column x's), and `LASER_WALL` events (each ray of the event's `scene`, read through `PackedScene.get_state()`, at the event position) |
| L10 `density` | ERROR | per section, peak concurrent ships per class ≤ `budget.peak[section][class]`; classes: `fighters` (Fighter, Gatling), `drones` (Swarm, Razor), `specialists` (Sniper, Ram, Bomber, Missile Corvette, Support, Mine Layer, Hacker, Twin-Laser drones, Tender), `heavies` (Heavy Gunship, Carrier). Lifetimes include the worst exit overrun of L8 |
| L11 `names` | ERROR | spawn names unique; every name a cue references exists in the same section and is alive at the cue time |
| L12 `section_time` | WARNING | a DURATION section's last wave trigger ≤ duration; a ship alive past the section's end is reported |
| L13 `no_emp_in_assault` | ERROR | no spawn or event in any section places an `EmpZone` (`assault/scenes/hazards/emp_zone/`), a sector jammer (`sector_jammer/`), an `EnemyMine` of variant EMP (in `initial_props`), a `Minefield` whose pattern lays EMP mines, or a Mine Layer `lay` cue with `variant` EMP. The Phase 9 rule (the player's EMP and ability lock are Open Space threats) kept as a lint rule |

**The player's EMP stretches lifetimes, and that is accepted.** Each EMP Blast holds every route ship it reaches for up to 5 s (cooldown 15 s, §2.4),
so a route ship can outlive its lint lifetime and L8 / L10 are exact only for a player who never fires it. This is the same slack the AI budgets
had; nothing models it. An ENEMIES_CLEARED section still advances at its timeout, and a held ship then finishes its route in the next section (L12's
crossing warning does not count it).

`LayoutBudget` (`assault/layout/layout_budget.gd`, `.tres` beside each layout): every number above, `own_allowlist`, `cleared_own_allowlist`, and
`peak` per class. **Level 1's ceilings are the frozen legacy peaks × today's approved multipliers** (fighter class `_LEGACY_PEAK_FIGHTERS` × 2.0,
specialists `_LEGACY_PEAK_SPECIALISTS` × 2.5, drones the legacy per-section drone peak × 2.5, heavies `_LEGACY_PEAK_HEAVIES`; read once from the current
test files by t8 and written into `level_1_budget.tres` with a comment naming the source; the drones' legacy peak comes from running
`level1_drone_concurrency.gd`'s legacy computation once and pasting the numbers). t8 creates `level_1_budget.tres`; the t20a converter references it.
The owner may change them.

**Gate:** `tests/integration/test_layout_lint.gd`: one synthetic layout per rule that trips it (each rule proven able to fail), including: L2 with a
`WORLD` spawn whose point 0 is outside the at-rest view but inside the view panned 380 px up; L8 with an exit that fits at rest but not at the worst
pan; L8 with a `TurretGroup`, a `LaserFence` and a local jammer each in an ENEMIES_CLEARED section (three rows), and a `SpaceFortress` there passing
(b); L13 with each of an `EmpZone`, a sector jammer, an EMP-variant mine and an EMP `lay` cue (four rows); L2 with a 176 × 280 rectangle hull 150 px
above the top edge (error) and 160 px (clean); L9 with a route crossing a column during its charge-up and one crossing a `LASER_WALL` ray: each
gives a WARNING and **no ERROR**. A clean fixture passes all. The sweep
"every `*_layout.tscn` under `assault/` lints with zero errors" (vacuous-pass guard: at least one layout found after t20a; before t20a the fixture
only). Errors are printed one per line, ≤ 200 lines.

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

**Editor safety.** The dock, the model and every `RouteCueMarker` enum hint get a ship's actions only through `RouteActions.describe_scene()` (t4),
which never instantiates an enemy scene: in the editor an enemy root script is a placeholder and calling a method on it is a `SCRIPT ERROR`. The
model's ghosts and alive windows come from `RouteTimeline`, never from a live ship.

**Templates.** The template picker lists every `EnemyRoute` `.tres` under `assault/layout/templates/` (empty until t19 writes them). This task tests
the picker and `add_spawn()` on a **fixture template** it writes under `tests/fixtures/layout/` (a two-point route with a stop and a fixture-enemy
cue); it does not depend on t19.

**Verification.** GUT: `tests/integration/test_layout_timeline_model.gd` (alive_at matches the follower's positions for the same route; add / mirror /
stop / cue produce valid nodes that compile and lint clean; `add_spawn()` from the fixture template places point 0 on the template's entry edge;
wave ordering). A manual script `scripts/check-editor-plugin.sh` runs `godot --headless --editor --path . tests/fixtures/layout/fixture_layout.tscn
--quit-after 300` with the plugin enabled, **opening a fixture layout** that has a `LayoutSpawn` of a real enemy scene (`fighter.tscn`) with a
`RouteCueMarker` and **a second spawn carrying a `FormationResource`** (so the cue enum, the lint list, the formation slots and the drawing all run
against placeholder-scripted enemies and editor-loaded resources), and with the environment variable `ASSAULT_LAYOUT_SMOKE=1` set, under which the
plugin's `_ready()` also runs the model's `add_spawn()` from the fixture template and one lint pass on the open layout (no undo entry kept); it
fails on any `SCRIPT ERROR`, `ERROR:` or "placeholder" line; run it once and paste the output in the final report. **Nobody can see the dock here** (no display): the report says
so, and lists what the owner should try.

### 2.11 Asteroids, allies and the bonus drone on routes (t10)

These spawn on rails today (`.move(b.straight(…))`, the director's bonus drone). They become two-point routes that reproduce today's motion exactly.
`StraightMovement(speed u/s, angle from straight down)` gives the route start + `Vector2(0, 1).rotated(angle) × speed × 2 × T`, with speed `speed × 2`
px/s and `T` long enough that the end point is outside the projectile rect. Face TRAVEL, so `EnemyMover.sprite_forward_angle_of()` keeps today's facing;
compare angles with `angle_difference()`.

- Allies (`AllyFighter`, not a `BaseEnemy`): the follower drives them. Their camera cull (`ally_fighter.gd:65–71`) is deleted (the end rule frees
  them). **Their gun moves to the physics clock:** today it is an `AttackController` ticked on `_process` (`ally_fighter.gd:45`,
  `attack_controller.gd:30`), so an ally's kills land on frame-dependent ticks. The ally sets its controller's existing `driven_by_brain = true` and
  calls `controller.tick(delta)` from `AllyFighter.route_tick(delta)` (called by the follower every physics tick, §2.4) and from its own
  `_physics_process` when it is not route-driven. Row: the same ally route at 4× and 16× fires on the same physics ticks.
- Big asteroids: routes; spin unchanged. Small asteroids: route spawns likewise. **Split fragments** (their own `velocity`) are not route ships:
  their camera cull (`small_asteroid.gd:23–34`) becomes "free when the centre leaves `EnemyWorld.projectile_world_rect()`".
- **Seeded splits.** `BigAsteroid` splits with the global `randi_range` / `randf_range` (`big_asteroid.gd` about `:54–58`), so the fragment count and
  directions differ per run. It gains `@export var rng_seed := 0` and an own `RandomNumberGenerator`: with a non-zero seed (stamped by `WaveManager`,
  which treats an `rng_seed` property like a brain's, §2.6) the split draws from it; with 0 it keeps the global calls (Open Space and the race
  unchanged). Row: two big asteroids with the same seed split into identical fragment counts and velocities.
- Bonus drone: a two-point route at 1120 px/s whose length makes `total_time` exactly 4.0 s (today's `FREE_ON_DURATION` 4.0), with the end rule's
  overrun disabled for it (`RouteFollower.overrun = false` export: free at route end even in view; the drone has left the view after ≈ 1.3 s anyway).
  The director spawns it through `WaveManager.spawn_now()` (t6) with a route until t20b turns it into a layout event.
  **Sanctioned edit:** `tests/integration/test_spawn_camera_pan.gd` (a plain `Camera2D` panned by `cam.offset`; it checks the bonus drone lands at
  rest + pan + (−680, 60)) may change only how it triggers and advances the bonus-drone spawn; its "the spawn includes the current pan" assertions stay
  (`AssaultFrame.origin()` uses a plain camera's `offset`, t3).

**Before deleting a rail, freeze a baseline** (`tests/integration/test_rail_baselines.gd`): for one ally line, one big and one small asteroid line
and both bonus-drone directions, sample world position and rotation at 0, 0.5, 1, 2, 4 s on today's rails with a throw-away run and paste them as
constants (the committed test never names `EnemyPathMover`, which t23 deletes), then assert the route version matches within 0.5 px and 1e-3 rad
(`angle_difference`). No EMP row here: the player's EMP Blast skips asteroids (`emp_blast_module.gd` `_IMMUNE_CLASSES`) and allies are not in group
`enemies`, so it never reaches them; a route `BaseEnemy`'s EMP is t3's row. Level 1's asteroid and ally lines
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

**Sanctioned test edits (this task only):** delete the rows that exercise this family's rail fallback (self-timed fire started by `on_suspended()`, or a `rail_*` field) and update the shooter-speed rows that read its `rail_*` fields in `test_enemy_bullet_lifetime.gd` / `test_enemy_rounds.gd` to read the route action's speed (delete such a row when no route action fires the round at that speed), in `test_swarm_drone.gd`, `test_razor_drone.gd`, `test_ram_corvette.gd` and these families' rows of `test_enemy_dual_mode.gd`. A "rail
suspension" row that only checks `suspend_ai()` (no fallback fire) stays for t23. No other row changes; Open Space rows are never edited.

**Tests (`tests/integration/test_route_actions_dash.gd`):** a dash locks its direction at telegraph end and keeps it (a player stub that moves after
the lock does not bend it); with lead, a player moving sideways at 300 px/s and diagonally at (212, 212) px/s is aimed at its predicted point
(direction within 1° of `aim_point(lead)` at lock); the ship is freed by the end rule after the dash; cues after a dash never fire; ram contact damage
is the config's during the charge; determinism (two runs identical).

### 2.14 Sniper rail shot (t13)

`SniperRouteActions.rail_shot(aim = config.aim_time, lock = config.lock_time, lead = 0.0)`: `needs_stop` true. The `SniperTelegraph` line tracks
`aim_point(lead)` during `aim`, freezes for `lock`, then one rail round leaves the `Muzzle` from `RailPool` (`config.rail_speed`, `rail_damage`,
`RailTrail`). The barrel unfolds as the brain does it. The shot fires only if the hull is in view at the fire instant; the telegraph shows only in view.
`describe()`: duration = aim + lock, fires true, needs_stop true. Delete the rail fallback (`SniperTelegraph.start_rail_cycle()` / `stop_rail_cycle()` / its `_process` cycle, started by `SniperBrain.on_suspended()`)
and its fields (`rail_aim_seconds`, `rail_track_rate`, `rail_lock_seconds`, `rail_fallback_speed`, `rail_fallback_damage`, `rail_shot_count`); the
rail *shot's* own numbers (`rail_speed`, `rail_damage`, the `RailPool`) stay in `SniperConfig` (here "rail" is the weapon, not the old movement). **Sanctioned test edits (this task only):** delete the rows that exercise this family's rail fallback (self-timed fire started by `on_suspended()`, or a `rail_*` field) and update the shooter-speed rows that read its `rail_*` fields in `test_enemy_bullet_lifetime.gd` / `test_enemy_rounds.gd` to read the route action's speed (delete such a row when no route action fires the round at that speed), in `test_sniper.gd` and `test_enemy_bullet_lifetime.gd` (its sniper
`rail_fallback_speed` rows, about `:236, :312`). No other row changes. The sniper's §20 pattern (leave past an upper corner, come back from the other) is a route shape (template, §2.20, and level 1,
§2.22), not code.

**Tests (`tests/integration/test_route_actions_sniper.gd`):** the telegraph tracks a moving player during aim and is frozen during lock; exactly one
round per cue, aimed at the locked point; no round and no telegraph when out of view; `describe()["rail_shot"]` has `needs_stop` true and
`duration` = the shipped config's aim + lock (the numbers lint L5 reads; t8 owns the L5 rows); a rail shot started while the route is moving (no stop)
is refused; determinism.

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

**Sanctioned test edits (this task only):** delete the rows that exercise this family's rail fallback (self-timed fire started by `on_suspended()`, or a `rail_*` field) and update the shooter-speed rows that read its `rail_*` fields in `test_enemy_bullet_lifetime.gd` / `test_enemy_rounds.gd` to read the route action's speed (delete such a row when no route action fires the round at that speed), in `test_bomber.gd` (about `:122–150`), `test_missile_corvette.gd` (about `:159, :233–304, :1024`), `test_mine_layer.gd`,
`test_enemy_rockets.gd` (a row reading a corvette `rail_*` field), `test_enemy_bullet_lifetime.gd` (the bomber `rail_bomb_speed` rows, about
`:389, :589`) and `test_enemy_emp.gd` (rows that rely on `on_suspended()` starting fire). No other row changes; Open Space rows are never edited.

**Tests (`tests/integration/test_route_actions_ordnance.gd`):** each action launches exactly its count at the described times and positions; mines
rest where dropped; rockets aim at the locked point; out of view, nothing launches; `ordnance_tail` equals the scene numbers; determinism.

### 2.16 Heavy Gunship, Hacker Frigate, Support Ship (t15)

- `HeavyGunshipRouteActions`: `battery(side: port | starboard, bursts 2)`, `cannon()`, `rear_missiles()`. **The mounts are ticked by the brain today**
  (`HeavyGunshipBrain._tick_weapons()`, about `:640–660`: `mount.tick(delta, target, can_fire)` for each gun and missile mount), and the brain is
  suspended on a route, so nothing runs off the mounts by itself. The action therefore **ticks the mounts itself** on the follower's tick: every mount
  every tick (so traverse, charge and cooldown keep their clocks), with `can_fire` true only for the cued mount(s), for the cue's duration, and only
  while `in_view()`; it builds the `TargetInfo` from `player()`. A destroyed part's mount is UNPOWERED and stays silent. **No heat and no VENT on a
  route** (they are the brain's defensive-fight logic): a route gunship never vents, and its `HullPhase` is still read off `Health` so its
  `StateLight` shows the phase. Route ships do not boost (EMERGENCY's boost is AI). `describe()`: `battery` duration = bursts × the mount's burst time
  + gaps (read from the shipped config and the mount slot exports), `rear_missiles` `ordnance_tail` = the missile round's `max_time`.
- `HackerFrigateRouteActions.hijack_pulse()`: the brain's TELEGRAPH 0.9 s then PULSE 1.6 s, darts from `DartPool` via `fire_dart()` at up to 3
  eligible rockets in `hijack_range`; `needs_stop` false; cancelled by damage as today.
- `SupportShipRouteActions.ward(target: StringName, seconds)`: resolves the partner with `WaveManager.live_spawn(target)`, unfolds the projector,
  shows the tether, and **sustains the ward's `EnemyShield` directly** (the shield placed in the partner's `HurtBox` absorber slot, sustained every
  tick, lapsing when the action ends) while both live and within `ward_range`; `unward()`. It does **not** go through the brain's ward selection: the
  brain refuses and drops any ward that is not `is_ai_driven()` (`support_ship_brain.gd` about `:389, :477`), and every route ship answers false. If
  the projector / shield logic lives only in the brain, factor a callable seam on the root; the Open Space brain's behaviour and rows stay unchanged.
  The action never displaces a shield already in the partner's absorber slot (the `ShieldGenerator` rule). Lint L11 checks the name.
- Delete their rail fallbacks.

**Sanctioned test edits (this task only):** delete the rows that exercise this family's rail fallback (self-timed fire started by `on_suspended()`, or a `rail_*` field) and update the shooter-speed rows that read its `rail_*` fields in `test_enemy_bullet_lifetime.gd` / `test_enemy_rounds.gd` to read the route action's speed (delete such a row when no route action fires the round at that speed), in `test_heavy_gunship.gd`, `test_hacker_frigate.gd` and `test_support_ship.gd`. No other row changes.

**Tests (`tests/integration/test_route_actions_heavy.gd`):** a battery cue fires only its side's mount and nothing after that part is destroyed; the
hijack pulse retargets an eligible player rocket and is cancelled by damage; a ward cue shields the named **route-driven** partner (its shield
absorbs a real player bullet), lapses when the partner dies, and
a missing name is refused; determinism.

### 2.17 Twin-Laser pair and Laser Tender (t16)

- A twin pair in a layout = two `LayoutSpawn`s (A, and B usually its mirror) of `twin_laser_drone.tscn` plus cues on A: `beam_on(partner: B)` and
  `beam_off`. `TwinLaserDroneRouteActions` binds a `TwinLaserPair` rig to A and the partner (resolved by name) and drives its phases (TELEGRAPH →
  ACTIVE → FADE) from A's action tick (the rig's only clock), `set_endpoints(a, b)` every tick; a drone's death collapses the beam as today. The old
  `twin_laser_pair_spawn.tscn` is compiled from a layout spawn into the two named spawns by the converter (t20a); the scene stays for Open Space.
- `LaserTenderRouteActions.launch_pair(route_a: StringName, route_b: StringName, beam_on: float, beam_off: float)`: `route_a` / `route_b` name two
  `RouteLaunchPath` children of the tender's `LayoutSpawn` (drawn in place in the layout; compiled relative to their launch point and read with
  `RouteActions.launch_route(name)`, §2.5 / §2.7). Spawns the two drones synchronously (through `LaserTender.launch_pair()`'s seam) at the cradles, each
  with a `RouteFollower` whose `origin_override` = that cradle's world position at launch, binds them as a pair (A leads, `beam_on` / `beam_off` are
  seconds after launch), and forwards seeds `hash([tender seed, 0 / 1])`. One launch per cue; `ordnance_tail` = the longer drone route's total (lint
  L8 reads it). A missing name refuses the start (lint L4 catches it in the editor).

**Tests (`tests/integration/test_route_actions_twin.gd`):** beam_on lights the beam between the live endpoints (hurts a player stub crossing it,
`EnergyHitScan`), beam_off fades it; killing one drone collapses it; the tender's launched drones fly their routes relative to the launch point;
determinism.

### 2.18 Carrier (t17)

- `CarrierRouteActions`: `launch(hangar: port | starboard, count: int, route: StringName, spacing: float)` (doors open 0.8 s before,
  `CarrierHangarDoors` as today; each swarm drone spawns at the hangar `Mouth` as a sibling announced with `EventBus.enemy_spawned_orphan`, `spacing` s
  apart, with a `RouteFollower` whose route is the `RouteLaunchPath` child of the carrier's `LayoutSpawn` named `route` (read with
  `RouteActions.launch_route()`, relative to the launch point; `mirrored(0.0)` for the starboard hangar) and whose `origin_override` = the mouth's world
  position at launch; seeds `hash([carrier seed, launch index])`; a wrecked hangar refuses); `battery(side)`; `bow_cannon()`; `pulse_ring()` (through
  `Carrier.pulse_ring()`, the ring ticked by the action). `ordnance_tail` of `launch` = (count − 1) × spacing + the launch route's total.
- The Carrier is the one route ship whose x is world-anchored today (`world_anchored_x`): its layout spawns use anchor `WORLD_X_VIEW_Y`.
- The carrier's §20 shape is a route: enter from the top, a long stop with its stern above the view top and a gap of ≥ 48 px *(judgement)* above the
  player's highest resting line (view y ≥ 330 − 13.5 − 48) so the player can pass underneath, then leave. This is authored in level 1 (§2.22), and
  lint L5 and L6 keep its cues inside the hold and the frame.
- Delete the carrier's rail fallback. **Sanctioned test edits (this task only):** delete the rows that exercise this family's rail fallback (self-timed fire started by `on_suspended()`, or a `rail_*` field) and update the shooter-speed rows that read its `rail_*` fields in `test_enemy_bullet_lifetime.gd` / `test_enemy_rounds.gd` to read the route action's speed (delete such a row when no route action fires the round at that speed), in `test_carrier.gd` and `test_carrier_hangars.gd`. No other row changes.

**Tests (`tests/integration/test_route_actions_carrier.gd`):** a launch spawns `count` drones on their routes from the mouth (starboard mirrored), none
from a wrecked hangar; doors open 0.8 s before; the ring is owner-ticked by the action and ends on route end; determinism.

### 2.19 Boss escorts on routes, boss determinism (t18)

- `ReinforcementBay` gains `assault_routes: Array[EnemyRoute]` (routes relative to the bay `Mouth`, mirrored about 0 for a bay on the left of the
  host's centre). In Assault, when it is non-empty, each escort gets a `RouteFollower` (origin_override = mouth position at launch; escort i takes
  route i mod n) instead of `start_engaged`, and the seed `hash([boss seed, bay index, launch index])`. **Empty (the default) keeps today's
  `start_engaged` behaviour exactly.** Escorts still go to the `<boss>Escorts` container via `boss_escort_spawned` (never `enemy_spawned_orphan`).
- **Where the routes are drawn.** A boss is OWN (it has no `LayoutSpawn` route), and its bays belong to the boss scene, so these routes are drawn **in
  the boss scene** as `Path2D` children of each bay node (`Bays/<Bay>/AssaultRoute0`, `AssaultRoute1` …, the same path tool; points relative to the
  bay `Mouth`), with stops and cues as `RouteStopMarker` / `RouteCueMarker` children (the layout's marker nodes, §2.8), and
  `ReinforcementBay._ready()` compiles them into `assault_routes` with `LayoutCompiler.route_from_path(path, relative_to := Vector2.ZERO) ->
  EnemyRoute` (the compiler's per-path helper, t7; no `.tres` files). Each escort route carries a fighter `aimed_burst` / Gatling `stream` cue (t11's
  actions) so escorts fire through cues. Author them **for the Space Fortress's fighter / Gatling bays only** *(judgement shapes)*. The
  Dreadnought is in no level, so its bays keep empty `assault_routes` and every `test_dreadnought_*.gd` row stays untouched.
- Bosses keep their own Assault logic (`LayoutMotion.OWN`). Their brains get the derived seed (§2.6). Pin it: two fortress-section replays with the
  same player stub give identical boss positions, rotations and launched round counts per second.
- `test_fortress_reinforcements.gd::test_assault_escorts_fire_soon_after_launch` is rewritten (sanctioned): a launched escort on its route fires within
  N s through its cues.

**Tests (`tests/integration/test_boss_escort_routes.gd`):** escorts follow their routes from the mouth; the container rule holds; boss death scuttles
route escorts as before; a bay with empty `assault_routes` launches `start_engaged` escorts exactly as before (control); determinism of the fortress
section slice (12 s at 16×). Sanctioned edit: only `test_fortress_reinforcements.gd::test_assault_escorts_fire_soon_after_launch` (above).

### 2.20 Route templates (t19)

`assault/layout/templates/<family>_<shape>_<edge>.tres`, each an `EnemyRoute` with stops and cues. **The template-to-spawn contract** (the converter,
§2.21.1, and the dock's "add spawn from template", §2.10, both rely on it):

- **Entry edge.** Every template sets `entry_edge` (`RouteEdge { TOP, LEFT, BOTTOM, NONE }`, an `EnemyRoute` field from t2; RIGHT = LEFT mirrored
  about x 640 with `mirrored()`) and puts **point 0 on level 1's canonical spawn line for that edge**: TOP at view y −440 (design y −400), LEFT at view
  x −360 (design x −500), BOTTOM at view y 1160 (design y 400). Those lines are where most of level 1's spawns sit today (counted by review round 6:
  TOP about 200 lines, of which 19 sit off the −400 line, at view y −40 to −640; side `.at(±500, y)` 45; BOTTOM `.at(x, 400)` 32). The placement rule
  below replaces point 0 by the real spawn point, so an off-line spawn only changes the first leg.
- **Slide range.** Every template sets `slide_range: Vector2` (`EnemyRoute` field from t2, metadata like `entry_edge`, never read at runtime): how far
  (min, max, px) its whole body may move **along its edge** (x for TOP / BOTTOM, y for LEFT) and still lint clean (every stop and fire point inside
  the frame with the L6 margin, the exit still off-frame). t19's test proves it by linting the template at both extremes.
- **Placing a template on a spawn point p** (view px): pick the template's edge from p (LEFT if p.x < 0, RIGHT if p.x > 1280, else TOP if p.y < 0,
  BOTTOM if p.y > 720; a p inside the view has no edge and is a hand fix); slide the body along the edge by Δ = (p − point 0) on that axis, **clamped
  to `slide_range`**; never move it across the edge; then replace point 0 by p (`with_point(0, p)`), so the ship still appears exactly where it does
  today and its first leg runs to the template's point 1. For RIGHT, mirror first. Point 0 being off the canonical line (the carrier's design y −260,
  the 3.5 s gunship's −500) only changes that first leg.
- A TOP / BOTTOM template is drawn for a spawn in the **left half** (point 0 at view x 400) and mirrored about 640 for p.x > 640, so its body heads
  inward; its body stays within its slide range of point 0.

At least one per family and edge used in level 1 *(judgement shapes, all lint-clean in a fixture layout at both slide extremes)*:

| Template | Edge(s) | Shape |
|---|---|---|
| `fighter_dive` | TOP | dive to view y ≈ 220, stop 0.4 s with `aimed_burst`, curve out past the far upper corner |
| `fighter_side_pass` | LEFT | at view y ≈ 300, a shallow S across, `forward_burst` mid-screen, exit the far side |
| `fighter_low_sweep` | LEFT | down to view y ≈ 560 (the lower corridor), across, `aimed_burst`, exit low (§20) |
| `fighter_rise` | BOTTOM | up to view y ≈ 420, stop with `aimed_burst`, exit past a lower corner |
| `drone_dive` / `drone_weave` | TOP, LEFT | straight dive with an end `dash`; a weave down the screen |
| `razor_orbit_dash` | TOP | a half-loop round the upper screen, a stop, `dash` + `pulse` |
| `ram_line_charge` | TOP, LEFT | enter high, stop with `charge` (lead) |
| `sniper_corner_shot` | TOP | enter at an upper corner, stop 2.2 s with `rail_shot`, leave past the same corner, re-enter at the other upper corner, a second stop with `rail_shot`, leave (§20) |
| `gatling_flank` | LEFT, TOP | a pass at view y ≈ 260 with `stream` at its stop |
| `bomber_cross`, `mine_layer_cross`, `corvette_arc`, `gunship_broadside`, `support_escort`, `hacker_arc`, `carrier_hold`, `tender_hold`, `twin_pair_wall`, `ally_rise`, `asteroid_fall` | the edges level 1 uses for each | one each |

A family whose level-1 spawns use an edge with no template of its own falls back to its TOP template (the converter reports it). Each template's speeds
and holds come from the family's config where one exists (e.g. the sniper's stop ≥ aim + lock + 0.4 s). `LayoutTimelineModel` and the converter read
them by family and edge.

**Test:** `tests/integration/test_route_templates.gd`: for each template, inside a one-spawn fixture layout, lint with zero errors at slide Δ =
`slide_range.x` and `slide_range.y`, left and mirrored; point 0 lies on its edge's canonical line (± 0.5 px); every template has `entry_edge` ≠ NONE
and `slide_range.x ≤ 0 ≤ slide_range.y`; the placement rule puts point 0 exactly on p for a p beyond the slide range (and the body at the clamp).

### 2.21 Level 1 in the new format, and the retirement of its AI gates (t20a, t20b)

Level 1 moves in two tasks. **t20a** writes the layout next to the untouched director, so every old level-1 gate stays green; **t20b** switches the
director to the layout and, in the same change, retires the old gates (they go red the moment `_build_sections()` changes, so the two cannot be split).

#### 2.21.1 Converter, layout and equivalence check (t20a)

1. **Converter** (`tools/convert_level1_layout.gd`, run headless with `godot --headless -s`): reads `Level1Director._build_sections()` and the
   director's schedules and writes `assault/scenes/levels/edelia/1/level_1_layout.tscn` (built in code, `PackedScene.pack()` + `ResourceSaver.save()`,
   UID-less references), referencing the `level_1_budget.tres` that t8 wrote. Per entry: section, wave trigger, delay, scene, squad id and props carried
   over; the spawn point p = view (640 + 2x, 360 + 2y) for `.at(x, y)`. **The route is the family template placed on p by the template rule**
   (§2.20: edge from p, slide along the edge clamped to `slide_range`, point 0 replaced by p, mirrored for RIGHT / for x > 640 on TOP and BOTTOM).
   Formations keep their `FormationResource`. Rails (asteroids, allies) carry the exact two-point routes of t10 (`b.straight_route()`). Bonus drones,
   laser columns and skill challenges become `LayoutEvent`s at today's times. **The opening laser wall** (`LaserWallWave`, placed in `level_1.tscn`
   at world (0, −380), auto-starting, 12 rays at x 28–644, warn 3 s, active 4 s) becomes a `LayoutEvent` of kind `LASER_WALL` in deep_space at
   section time 0.0, with its node at view (0, −380) (anchor WORLD) and `scene` = `laser_wall.tscn`; `level_1.tscn` is not changed here (t20b
   removes the node). The Carrier uses anchor `WORLD_X_VIEW_Y` (it is world-anchored in x today). The fortress, turret group, jammers and laser fence
   are `LayoutMotion.OWN` at today's spawn point.
2. **Lint the layout: zero errors.** Level lasers hit only the player (owner choice 10, t5), so L9 crossings are warnings and are **not** hand-fixed;
   the report gives their count. Two kinds of change are allowed, each listed in the task report (spawn name, rule, what changed):
   - **L2 pushes** (not counted as hand fixes): a spawn point that fails `no_pop_in` is moved outward along its edge normal by the shortfall, and
     nothing else changes. Expected: the Laser Tender at `.at(-300, -200)` (view (40, −40), radius 40: 16 px short) and the Carrier at
     `.at(55, -260)` (view y −160, rectangle half-height 140: −156 needed, so no push once L2 uses the rectangle; listed if the check disagrees).
     The equivalence check (step 3) carries each push as a named exception.
   - **Hand fixes** where a placed template breaks L6 (fire outside the frame), L8 or L10 in one spawn: fix that spawn's route, cue time or
     template choice, never the rule. **Boundary: more than 10 spawns needing a hand fix means the templates or the placement rule are wrong; stop
     with `Result: ESCALATE`**, the list, and which template / edge causes them. (A formation's slot copies count as one spawn.)
3. **One-time equivalence check** `tests/integration/test_level1_layout_conversion.gd` (lives until t21, which deletes it): a constant table frozen
   from the old builder in this task (section, trigger, delay, scene path, spawn point p within 0.01 px, formation, squad id, per entry) equals the
   compiled layout's entries as a multiset, **except the named L2 pushes** (a constant list of spawn name → pushed point, each asserted moved only
   along its edge normal); section order, end conditions, durations and timeouts are equal; the events equal
   `Level1Director.laser_column_schedule()` and its other schedules, plus one `LASER_WALL` event at deep_space 0.0 whose node position equals the
   `LaserWallWave` position read from `level_1.tscn`.
4. **Delete the converter at the end of this task** (git keeps it): it names `Level1Director`'s builder bodies, which t20b deletes, and the movement
   classes, which t23 deletes, and `test_project_load_integrity.gd` compiles every `.gd` outside `addons/` (including `tools/`), so a kept converter
   would fail the gate later.

The director is **not** changed in t20a; no existing test is edited.

#### 2.21.2 Director switch and gate retirement (t20b)

1. **Director.** `Level1Director._build_sections()` returns `LayoutCompiler.compile(load(layout).instantiate())` (the layout instance freed after),
   and `laser_column_schedule()` returns `LayoutCompiler.events()`'s columns, so its callers keep working. `_build_schedules()` reads the events. The
   old `_build_section_*()` bodies are deleted. **The opening wall:** the `LaserWallWave` node is removed from `level_1.tscn` (sanctioned scene edit)
   and the director instantiates the `LASER_WALL` event's scene at its world position on the section's first physics tick (into the level root, as the
   node was, with `physics_clock` and `hit_mask_override` set by the scene, t5). `test_level1_laser_columns.gd`'s laser-wall rows read `laser_wall.tscn`
   and stay green unedited; a new row asserts the wall's rays start within one physics tick of deep_space's first tick.
2. **Retire the remaining level-1 AI gates** (sanctioned deletions, in this change): `test_level1_fighter_spawns.gd`, `test_level1_drone_spawns.gd`,
   `test_level1_specialist_spawns.gd`, `test_level1_heavy_spawns.gd` (content pins and AI-lifetime density; density is lint L10, content is no longer
   pinned, owner choice 5), the remaining `test_level1_fighter_fire_density.gd` row if any, the AI rows of `test_level1_laser_columns.gd` (its
   schedule, `registers_hazard` and laser-wall rows stay, reading the layout), and helpers `level1_carrier_timeline.gd`, `level1_drone_concurrency.gd`,
   `level1_column_replay*.gd`, `scripts/measure-level1-columns.sh` and `level1_slice_replay.gd` if nothing else uses them (`test_level1_fortress_section.gd`
   may still). `specialist_exit_probe.gd` and `ph*_exit_keys.gd` stay while a brain-level Assault row uses them.
3. **`test_engagement_deadline.gd` is retired row by row, each mapped to what replaces it** (nothing disappears by inference):

| Rows (line numbers about, at `fb58861`) | Replaced by |
|---|---|
| per-entry "clears the timeout" rows: drones `:117`, fighters `:290`, snipers and rams `:599`, heavy gunships `:1438` | L8 (a), exact for routes: trigger + delay + route total + worst exit over the pan box + ordnance tail |
| "X in the last wave would miss the timeout" boundaries: `:144, :323, :353, :399, :653, :729, :853, :906, :1053, :1059, :1070, :1477, :1498` | L8's synthetic failing layouts in `test_layout_lint.gd` (an over-long route, an INF tail, an OWN structure) |
| "no ENEMIES_CLEARED section spawns a" gatling `:421`, bomber `:754`, missile corvette `:793`, support `:805`, mine layer `:884`, twin pair `:941`, tender `:959`, carrier `:975`, hacker `:1138`, disruptor `:1174` | L8 (a). These bans existed because an AI ship's life and its ordnance were unbounded; a route ship's life is exact and an INF ordnance tail is an error, so such a ship may now sit in an ENEMIES_CLEARED section only if it provably clears. Deliberate |
| "no ENEMIES_CLEARED section spawns a" turret group `:819`, laser fence `:925`, jammer `:1106` | L8 (b): an OWN spawn in an ENEMIES_CLEARED section is an error unless on `cleared_own_allowlist` (the fortress only) |
| EMP bans: sector jammer `:1124`, EMP zone or EMP mine `:1189`, EMP-laying minefield `:1225`, the source scan `:1292` and its synthetic boundary `:1309` | L13 `no_emp_in_assault` over every layout, with its four synthetic failing layouts |
| persistent-ordnance allowlist `:1585`, its corvette boundary `:1640`, and the probe row `:1607` | L8's ordnance-tail term (per-cue `ordnance_tail` from `describe()`, asserted equal to the scene numbers by t14's and t15's rows) and L8 (b) |
| the fortress tail `:1620` | `tests/integration/test_layout_boss_tails.gd` (new, below) |
| AI-budget mechanics with no level meaning left: `:166` (the Phase 2 804 px figure; the end rule's own rows cover `projectile_world_rect()`), `:441`, `:634`, `:674`, `:842`, `:897`, `:1013`, `:1459` | none needed: no level ship runs an AI budget. Retired |

   After the mapping, the file is deleted if no row is left.
4. `test_level_1_sequence.gd`, `test_station_assault_section.gd`, `test_level1_fortress_section.gd` and `test_spawn_camera_pan.gd` stay, edited only
   where they read a removed builder body (sanctioned, those edits only).
5. `CLAUDE.md`: replace the long level-1 gate paragraphs with one paragraph on the layout, its lint and the retirement map above (the docs task
   finishes it).

#### 2.21.3 Tests for the switch (t20b)

- `test_layout_lint.gd`'s sweep now finds `level_1_layout.tscn`: zero errors.
- `test_level_1_sequence.gd` green.
- **Smoke:** load `level_1.tscn`, run 3 s of deep_space at 16× with a player stub, see route ships spawn and none AI-driven (`is_ai_suspended()` and
  `is_route_driven()` on every `BaseEnemy` in the container).
- **`test_layout_boss_tails.gd`:** for every ENEMIES_CLEARED section of every layout that places a boss on `cleared_own_allowlist`, the boss's tail
  (its config's death-sequence duration + the longest `max_time` of a pool its scene marks `persist_after_owner_death`, read from the scene) is
  < that section's `enemies_cleared_timeout`; a synthetic section with a timeout 1 s shorter than the fortress tail fails it.
- **The camera-pan clear rows (empirical check of L8's pan box):** cloud_descent (ENEMIES_CLEARED) replayed from its earliest spawn still alive at the
  section's last wave trigger to last trigger + `enemies_cleared_timeout`, at 16×, only the spawns whose lint lifetime overlaps that window, with
  the player stub parked (a) at the top of the corridor (camera pan y −380) and (b) at the bottom (+380): the enemy container is empty before the
  timeout in both, and every ship left through the end rule (none by a camera cull).

### 2.22 The §20 patterns, authored in level 1 (t21)

- **Sniper + fighters:** deep_space 11.0 s: the sniper pair uses `sniper_corner_shot` (leaves past its upper corner after the first shot, re-enters at
  the other corner for the second). The 13.5 s fighter and the 14.0 s diagonal five use `fighter_low_sweep` routes through the lower-left / lower-right
  corridor (view y 520–620), timed to cross while the snipers' second stop runs.
- **Carrier:** planet_approach 65.0 s carrier uses `carrier_hold`: enter from the top, hold with the hull's bottom edge ≥ 48 px above the player's
  highest resting line, two hangar launches and pulse-ring cues during the hold, then leave. Level lasers no longer hurt it (owner choice 10), so no
  column constrains its route; prefer a route that has left before the 98.0 s column set lights, so it does not visibly sit in a beam (a lint L9
  warning otherwise, not an error).
- **Ram:** the deep_space 7.5 s and 15.5 s rams use `ram_line_charge` with lead.

**Tests (`tests/integration/test_level1_patterns.gd`, layout data + one hand-ticked slice each, player stub):** both snipers fire ≥ 2 rail rounds,
every round released in view, each sniper is out of the view between its two stops; the fighters' fire cues lie in view y ≥ 480; the carrier's hull
intersects the view for its whole hold, its bottom edge is ≥ 48 px above the player stub parked at view y 330, and a parked stub under it takes no
contact hit (guns and ring cues disabled in that row, `params` override); a ram charge's locked direction leads a sideways (300 px/s) and a diagonal
player. Delete `test_level1_layout_conversion.gd` (the owner's edits must not fail the gate).

### 2.23 Determinism gate (t22)

`tests/integration/test_assault_determinism.gd`:
- One run of deep_space 0–12 s at 16× and one at 8× (player stub following a fixed input track: a figure-of-eight at 300 px/s): per physics tick, a
  hash of every live enemy's (name, position rounded to 0.01 px, rotation to 1e-4 rad) and every enemy round's position. The two sequences are equal
  (a second 16× run adds nothing: two different clock rates already prove run-to-run equality). This slice includes level 1's turret group (deep_space 3.0 s), whose members are seeded by t5's forwarding: the hash
  covers their rotations and rounds. (The fortress section's determinism is t18's row.)
- **Section boundary row.** A short fixture layout (`tests/fixtures/layout/determinism_boundary_layout.tscn`): an ENEMIES_CLEARED section of two
  route fighters with `aimed_burst` cues, then a DURATION section of three route ships and one big asteroid whose route ends in a split (a fixture
  bullet hits it). Run at 4× and 16×: the tick on which the second section starts, and the hash sequence across it (asteroid fragments included), are
  equal. It fails if `_wait_tick` is on `process_frame` or splits use the global RNG.
- **Shake row.** deep_space 0–6 s with `CameraShake` kicked at 1.0 s and 5.0 s: the hash sequence equals the first 6 s of the unshaken 16× run (the
  end rule, `in_view()`, bosses and the turret group all read the shake-free `EnemyWorld.view_rect()`, t3).
- **Source sweeps** (comments and strings blanked, each with a synthetic boundary line that fails it):
  - no `randf` / `randi` / `randomize` / `RandomNumberGenerator` / `rng.` in any `*_route_actions.gd`, `assault/scenes/systems/routes/*` or
    `assault/layout/*`;
  - **seeded spawners:** every script under `assault/` and `global/` that both calls `.instantiate()` on a scene and `add_child()`s the result into
    an enemy or escort container, and whose spawned scene can carry a brain, writes an `rng_seed` before that `add_child()` when its own seed is non-zero.
    Checked as a list: today `TurretGroup`, `BigAsteroid`, `ReinforcementBay`, `CarrierHangars`, `LaserTender` (each named in the test with the
    task that seeded it, t5 / t10 / t16 / t17 / t18; `LaserFence` instantiates nothing, its posts are scene children with no brain, so it is not on
    the list); a file found by the sweep and not in the list fails the row, so a new spawner must be
    seeded or explicitly exempted with a reason.
- Boundary: changing the player track changes the hash sequence (aimed actions really aim), so the equality is not vacuous; this row runs 0–6 s
  at 16× and stops at the first tick that differs; the hash list has ≥ 600
  ticks with ≥ 10 live enemies on at least one.

### 2.24 Deleting the old movement (t23)

Delete `EnemyPathMover`, `MovementResource` and its eight subclasses (`global/resources/movement/`), `SpawnEntryResource.movement` / `exit_mode` /
`exit_time` / `look_in_moving_direction` / `look_angle`, `WaveBuilder.move()` / `.free_after()` / `.look_in_travel_direction()` / `.look_at_angle()` /
`.shoot_forward()` / `.shoot_at_player()` and the movement builders (`straight`, `arc`, `sine`, `hold`, `sequence`, `u_sweep`, `curve`,
`player_focus`), `ArenaCamera.enemy_cull_rect()`, `EnemyWorld.cull_rect()` / `has_cull_rect()`, level 2 (`level_2.tscn`, `level_2_waves.gd`, owner
choice 7), `tests/integration/test_enemy_path_mover.gd`, `tests/helpers/path_mover_actor.gd`, and any `rail_*` field or `on_suspended()` fallback a
family task left. Remaining references in tests (the level-1 files retired in t1 / t20b are already gone; any other caller found by grep) are
sanctioned edits: replace with routes or delete the row.

**Gate `tests/integration/test_no_rails.gd`:** no `.gd` / `.tscn` / `.tres` outside `addons/` and `docs/` names `EnemyPathMover`,
`MovementResource`, the eight subclasses, `WaveBuilder`'s deleted builder calls on a builder receiver (the regex
`\b(b|builder|cfg|spawn|SpawnConfig)\s*\)?\s*\.\s*(move|free_after|look_in_travel_direction|look_at_angle|shoot_forward|shoot_at_player)\s*\(`
plus any of those names chained after `.at(`, i.e. `\.at\([^)]*\)[^\n]*\.(move|free_after)\(`), comments and string literals blanked; the file's own
pattern table excluded. **A bare `.move(` is not matched**: the player's `move_state.move(...)` (`test_player_hazards.gd` about `:297, :301`,
`test_player_boost_disruption.gd` about `:416`) is a different API and must not trip it (a row asserts those two files pass). Synthetic boundary
lines (`b.fighter().at(0, -400).move(x)` and `cfg.free_after(2.0)`) prove it fires. A second sweep keeps `WORLD_SCALE` out of movement: outside `tests/` it may appear only in an allowlist of exactly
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
2. t2 route math → t3 follower (EMP hold, shake-free view, `follow_offset()`) → t4 cues and actions (editor-safe resolution). t5 clock, seeds and
   level-laser immunity after t3 (it uses `follow_offset()`), in parallel with t4.
3. t6 route spawning (needs t2–t5) → t7 layout and compiler (needs t4, t6) → t8 lint (needs t3, t7) → t9 dock (needs t8).
4. Family actions t11–t15 (each needs t4; t15 also t6 for `live_spawn()`), t16 / t17 (t4, t6, t7 for `RouteLaunchPath`), t10 rails-to-routes (t3,
   t6), t18 boss escorts (t4, t7, t11).
5. t19 templates (needs t8 and the family actions t10–t17).
6. t20a converter + `level_1_layout.tscn` + equivalence check (needs t19; the director untouched, every old gate green) → t20b director switch and
   the mapped retirement of the remaining level-1 gates (one change) → t21 §20 patterns → t22 determinism gate.
7. t23 delete the old movement (after t20b). t24 and t25 are independent (any time). t26 last.

## 4. Test plan

Each design section above lists its rows. This section holds the time budget and the cross-cutting rules.

### 4.1 Gate-time allotments

Start: 233.82 s (Phase 14 close, one run; t1 re-measures it as B). Allotments (new rows, seconds of GUT `Time`):

| Task | Allot | Task | Allot | Task | Allot |
|---|---|---|---|---|---|
| t2 | 0.2 | t10 | 0.8 | t17 | 0.8 |
| t3 | 0.6 | t11 | 0.6 | t18 | 1.5 |
| t4 | 0.4 | t12 | 0.6 | t19 | 0.4 |
| t5 | 0.9 | t13 | 0.4 | t20a | 0.6 |
| t6 | 0.7 | t14 | 0.7 | t20b | 1.5 gross, **net ≤ −3.0** after its deletions |
| t7 | 0.8 | t15 | 0.8 | t21 | 1.2 |
| t8 | 0.8 | t16 | 0.8 | t22 | 3.5 |
| t9 | 0.4 | t23 / t24 / t25 | 0.4 / 0.4 / 0.3 | | |

Total ≈ 20.1 s gross. **Before t20b** (t2–t20a, t24, t25; t1's measurement assumes all of them may land first): 13.5 s, so 233.82 − F + 13.5 ≤ 237
needs F ≥ 10.3 s; t1 requires F ≥ 13 s and F ≥ B + 13.5 − 237 (with B re-measured), leaving ≥ 2.7 s of slack at the 233.82 baseline. Only t9, t24 and
t25 (1.1 s together) could be moved after t20b if t1 falls short; a larger gap means trimming rows, and t1's escalation report says which.
**t20b** deletes the remaining level-1 AI gates (expected ≥ 15 s: `test_engagement_deadline.gd` ≈ 6 s, `test_level1_specialist_spawns.gd` ≈ 13–20 s,
the other pins) and must be **net ≤ −3.0 s**, so that t21, t22 and t23 (5.1 s) still close under 237 s: 234.3 − 3.0 + 5.1 = 236.4 s at worst. A
t20b that cannot reach −3.0 s stops with `Result: ESCALATE` and its numbers. Every task records an interleaved before / after pair; a task that would
push the mean past 237 s, or exceeds its allotment × 1.5, stops with `Result: ESCALATE`. Expected close: 205–220 s.

### 4.2 Cross-cutting rules

- Every behaviour row has a "happened at least N times" assertion.
- Determinism rows compare whole tick sequences, never a final position only.
- Lint rules each have a synthetic layout that trips them (an ERROR; for the WARNING-only rules L9 and L12, a WARNING and no ERROR).
- No row pins level content after t21 (the conversion check is deleted there).

## 5. Risks

- **The editor UI is unseen.** Mitigation: logic in `LayoutTimelineModel` (tested), the plugin thin, a headless editor smoke script, and an explicit
  owner checklist in t9's report.
- **Default routes feel stiff or unfair.** Mitigation: lint (no off-screen fire, no pop-in) and templates designed from each family's config; the
  owner redraws.
- **Conversion size (~300 spawns).** Mechanical through the converter and the template placement rule (entry edge + slide range, §2.20); the
  one-time equivalence check proves times and places carried over; more than 10 hand-fixed spawns stops t20a with `Result: ESCALATE`.
- **Level lasers stop hurting enemies (owner choice 10).** Level 1's columns and opening wall used to thin out AI ships that strayed into them; now
  they hurt only the player. A player who used to lure enemies into a beam loses that trick, and a ship visibly flying through a lit beam reads oddly:
  lint L9 warns about every such crossing so the owner can redraw it. The alternative (keep the kill, route around every column) would put most early
  deep_space paths into two 200 px strips.
- **Shake-free enemy view.** `EnemyWorld.view_rect()` stops including camera shake (§2.4); with no shake it is bit-identical, so existing gates keep
  their meaning; a row that relied on shake would stop t3 with `Result: ESCALATE`.
- **Lint under-counts with a panning camera.** Every view-dependent rule is evaluated over the pan box (§2.9), and t20b replays cloud_descent with
  the player parked high and low as an empirical check.
- **EMP on route ships.** Route ships answer EMP and stay tangible (§2.4); a regression would make them unshootable for 5 s, so t3 pins it with the
  real EMP Blast module.
- **Physics-clock switch breaks tests that poke `_process`.** Sanctioned edits listed in §2.6; a grep finds the rest.
- **Family actions reuse brain-owned weapon code** (beams, rings, telegraphs, mounts). Where logic lives only in a brain, the family task factors a
  callable seam on the root or the weapon node, and must not change the Open Space behaviour (its existing rows stay green unedited).
- **Gate time.** t1 measures first; a shortfall stops the run.
- **Level 1 unguarded between t1 and t20b.** Accepted (owner choice 4): nothing in between retunes the Assault AI.

## 6. Out of scope

Dynamic squads / roles / messages in Assault (Open Space keeps them); difficulty variants of a layout (`RouteCue.min_difficulty` is a Phase 16 hook,
not built); deleting the brains' Assault branches (Phase 17, owner choice 6); new art; placing the Dreadnought in a level; a full player-input replay
system (the determinism gate uses a stub player); Infiltration; Open Space spawning.

## 7. Requirements coverage

| Requirement (1-context.md) | Delivered by |
|---|---|
| R1 replace old wave movement with spawn layouts, timing intact | t6, t7, t10, t20a, t20b (as authored routes, owner decision) |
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
| R12 magic-number coupling | t2 (timing from length/speed), t6 (spawn helper), t7 (pixels), t10 (bonus drone life as route data), t20a, t20b (laser columns as events) |
| R13 EnemyPathMover / spawn placement / WORLD_SCALE / BulletPool | t3, t5, t23, t24 |
| R14 E §7 other items | nothing left (as revision 5) |
| R15 a test per enemy in both modes | Open Space rows unchanged; Assault: each family's route-action rows (t11–t17) |
| R16 level timing intact | t20a (equivalence check of times and spawn points) |
| Owner: editor UI with paths and timers | t7, t9 |
| Phase 9 rule: no EMP sources or sector jammers in Assault; Phase 4–9 rule: no structure in a kill-everything section | t8 (lint L13, L8 (b)), t20b (retirement map) |
| Owner: strict, replayable | t3, t4, t5, t22 |
| Owner choice 10: level lasers hurt only the player | t5 (`hit_mask_override`), t7 / t20a / t20b (the opening wall as a `LASER_WALL` event), t8 (L9 a warning) |

## 8. Response to feedback

**Owner, latest (2026-12-17):** "a bit different wave builder … put everything on the godot ui, with paths to draw and timer setup … level to be
strict and all enemies to move in strict paths … predictability and strict movement rules" → the whole plan (routes §2.3–2.4, cues §2.5, clock §2.6,
layout and editor §2.8–2.10, level 1 §2.21). "Dynamic movement is great for open space" → Open Space untouched (§6).

**Owner CHANGES_REQUESTED after AI review round 6 (no text):** read as "fix round 6"; the one decision the round asked of the owner (lasers vs fixed
paths) takes the reviewer's recommended default, recorded as owner choice 10 so the owner can still reverse it.

**AI review round 6** (on revision 7; 1 blocking, 13 minor). Every point is answered in revision 8 (labels as in `4-review.md` Round 6; the numbers
in brackets are the review summary's table rows):

| # | Finding | Change |
|---|---|---|
| N1 [1] | level lasers kill route ships, routes cannot dodge, L9 made every crossing an error; the opening wall was unchecked | **owner choice 10 (default):** the director's columns and `laser_wall.tscn`'s rays set `hit_mask_override` = player hurtbox (t5, §2.6) with rows proving an enemy / asteroid in the beam is unhurt; L9 becomes the WARNING `laser_crossing` (§2.9); the wall becomes `LayoutEventKind.LASER_WALL` (t7, §2.8), converted in t20a and spawned by the director in t20b with the node removed from `level_1.tscn` (§2.21.1, §2.21.2); t20a no longer hand-fixes crossings (§2.21.1); t21's carrier sentence reworded (§2.22); summary, risks and §7 updated |
| m1 [2] | the editor calls methods on non-tool formation resources | `@tool` on `formation_resource.gd`, its six subclasses and the route data scripts (t7, §2.8); *For every task* states the resource rule; the t9 smoke fixture has a formation spawn and runs `add_spawn()` and a lint pass under `ASSAULT_LAYOUT_SMOKE=1` (§2.10) |
| m2 [3] | the beam turns lethal on an idle-frame animation and re-hits on an idle timer | `physics_clock` counts every phase (INIT / INCREASE / IDLE / DISSOLVE / OFF) with lengths from the `SpriteFrames`, the re-hit timer on physics, `LaserRay.lethal_window()`; t5's row reworded to "lethal on the tick warn + increase is used up"; L9's window uses `lethal_window()` (§2.6, §2.9) |
| m3 [4] | the tender and carrier spawn points fail L2 at pinned positions | L2 / L3 use the hull's AABB half-extent along the edge normal (§2.9, with a carrier-sized row); t20a may push a point 0 outward along its edge normal, listed and carried as named exceptions in the equivalence check, not counted as hand fixes (§2.21.1); §2.20's spawn counts corrected |
| m4 [5] | `test_spawn_camera_pan.gd` breaks with no sanction | `spawn_position()` and `AssaultFrame.origin()` fall back to a plain `Camera2D.offset`; the file is sanctioned in t5 (`_process` → `advance`) and t10 (how the bonus drone is spawned), its pan assertions kept (§2.4, §2.6, §2.11) |
| m5 [6] | t5 uses `follow_offset()` from t3 without depending on it | t5 depends on t3 (`tasks.json`, §3) |
| m6 [7] | `_wait_tick` from the director's `_physics_process` stalls while its processing is off | connected to `get_tree().physics_frame` like `process_frame` today, same disconnect and final emit; a row with processing off (§2.6) |
| m7 [8] | pending delayed / train / formation spawns can let an ENEMIES_CLEARED section end early | the pending list counts `time_left`, survives `load_section()`, `pending_count()`; the clear-wait waits for it to drain (t5, §2.6) with a delayed-spawn row; trains and mirrors use the same list with a train row (t6, §2.7) |
| m8 [9] | the event schedule runs while paused; allies fire on `_process`; bosses read the shaken view | `Level1Director`'s schedule returns early while paused, with a pause row (§2.6); the ally `AttackController` is `driven_by_brain` and ticked from `route_tick()` on physics, with a 4× / 16× row (§2.11); `enemy_view_rect()` itself is shake-free (`offset − _applied_shake`), so `steady_view_rect()` is dropped and every Assault reader is shake-free (§2.4) |
| m9 [10] | the Support Ship drops any ward that is not AI-driven | the ward action sustains the partner's `EnemyShield` directly, bypassing the brain's filters, with a route-driven partner row (§2.16) |
| m10 [11] | `Carrier.apply_emp()` calls its suspended brain; EMP holds make lint lifetimes inexact | every `apply_emp()` override gets the suspension guard, with a carrier row (§2.4); the EMP slack is recorded as accepted in §2.9 |
| m11 [12] | t3's EMP row asserted action cancellation before actions exist | moved to t4's rows (§2.4, §2.5) |
| m12 [13] | t22 lacked 2.8; `LaserFence` listed as a seeded spawner | t22 gets 2.8 (`tasks.json`); `LaserFence` dropped from t5 and §2.23 with the reason |
| m13 [14] | t22's 3.5 s allotment could not cover its replays | one 16× and one 8× run instead of two 16× and one 8×; the shake and track rows over 0–6 s, the track row stopping at the first differing tick (§2.23); the allotment stays 3.5 s |

**AI review round 5** (on revision 6; 5 blocking, 15 minor). Every point is answered in revision 7 (m1's shake-free view and m10's carrier note were
refined in revision 8, above):

| # | Finding | Change |
|---|---|---|
| B1 | the editor would call a method on a placeholder enemy script | actions are found from the scene's root script path (`<root script basename>_route_actions.gd`, walking base scripts) and built with `.new()`; no `make_route_actions()`; the compiler, lint, model and cue enum never instantiate an enemy scene (*For every task*, §2.5, §2.8, §2.9, §2.10); a non-instantiation source sweep (§2.5); the editor smoke script opens a fixture layout with a real `fighter.tscn` spawn and a cue and fails on `SCRIPT ERROR` / placeholder lines (§2.10) |
| B2 | templates had no entry edge, so the conversion could not land in one session | templates carry `entry_edge` and `slide_range` (§2.3), point 0 on level 1's canonical line per edge, placed by sliding along the edge only (§2.20); the converter escalates past 10 hand fixes; t20 split into t20a (converter, layout, equivalence; director untouched) and t20b (director switch + gate retirement together) (§2.21) |
| B3 | route ships would take the legacy, intangible, idle-timed EMP stun | `answers_emp()` is true for route-driven ships; the follower holds the route and counts the window on its physics tick; the hull stays tangible; a real `EMPBlastModule` row (§2.4); owner choice 8 reworded |
| B4 | retiring the deadline test dropped rows L8 did not replace | L8 (b) errors on any OWN spawn in an ENEMIES_CLEARED section except `cleared_own_allowlist` (fortress); L13 `no_emp_in_assault`; `test_layout_boss_tails.gd` for the fortress tail; a row-by-row retirement map (§2.9, §2.21.2, §2.21.3) |
| B5 | level 1's turret group is unseeded | seed forwarding by every spawner of brained members (`TurretGroup`, `LaserFence` in t5; splits t10; tender t16; hangars t17; bays t18) with a t5 row; t22's seeded-spawner sweep (§2.6, §2.23) |
| m1 | idle-frame and random holes | director waits on `physics_frame`; `LaserRay.physics_clock`; the steady (shake-free) view for `in_view()` and the end rule; seeded asteroid splits; t22's section-boundary and shake rows (§2.4, §2.6, §2.11, §2.23) |
| m2 | lint at rest under-counts | L2 / L8 / L9 over the pan box; t20b's cloud_descent replays parked high and low (§2.9, §2.21.3) |
| m3 | closest-offset and mirrored handles | cumulative segment lengths; handles (−hx, hy); loop-route and sampled-mirror rows that fail the wrong formulas (§2.3) |
| m4 | follower before the actor's `_ready()` | the follower awaits `actor.ready`; a row adds it first (§2.4) |
| m5 | family tasks lacked test sanctions; t1 named the wrong helper | each family section sanctions its own rail rows and shooter-speed rows by file; t1's target reads "reads `Level1Director` or the replay helper and runs AI", names the sniper / ram rows that read the director directly, and retires the lit heavy replays (§2.2, §2.12–§2.18) |
| m6 | the asteroid / ally EMP row was unreachable | dropped; the EMP row is t3's on a route `BaseEnemy` (§2.11) |
| m7 | launch routes not drawable, not flat | `RouteLaunchPath` (`Path2D` child of a spawn) named in cue params; boss bays draw `Path2D` children compiled by `LayoutCompiler.route_from_path()` (§2.8, §2.17–§2.19) |
| m8 | Dreadnought bays | fortress bays only; Dreadnought gates untouched (§2.19) |
| m9 | `planSections` gaps | t7 gets 2.5 and 2.9, t8 gets 2.4, t18 and t21 get 2.12, t9 tests on a fixture template (§2.10, `tasks.json`) |
| m10 | the converter would fail the load test | deleted at the end of t20a; the Carrier converts with `WORLD_X_VIEW_Y` (§2.21.1) |
| m11 | `.move(` matched `move_state.move()` | the no-rails pattern matches only builder receivers; a row asserts the two player tests pass (§2.24) |
| m12 | the old curve / hold / sequence movements were not discussed | rejected alternative with reasons (§2.1) |
| m13 | Heavy Gunship mounts are brain-ticked | the route action ticks every mount; no heat or VENT on a route (§2.16) |
| m14 | no scoring row | `ScoreTracker` row: kill, escape, mirror and train copies, wave-clear bonus (§2.7) |
| m15 | three wall-clock tests | named in t5 with edits limited to budgets, clock driving and comments, else ESCALATE (§2.6) |

Also changed while answering: the gate-time arithmetic (§2.2, §4.1) now counts t20a / t20b separately, before-t20b total 13.5 s, t20b net ≤ −3.0 s;
t13's sniper rows no longer need the lint (its L5 numbers come from `describe()`), so t13 does not wait for t8.

**Earlier owner CHANGES_REQUESTED (rounds 2–4, no text):** answered by this redesign. **Owner CHANGES_REQUESTED after AI round 5 (no text):** read as "fix the round-5 findings"; answered by revision 7 (table above).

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
