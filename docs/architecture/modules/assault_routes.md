# Assault: enemy routes

How the code flies a ship along a drawn path in Assault: the route data, the follower, the cues that make a ship act, and how a
route ship is spawned. The rules of play are in [enemy routes](../../game/systems/enemy_routes.md); the layouts that draw routes are in
[assault_levels.md](assault_levels.md); the actions of one family are in its `ENEMY.md`, under *Assault: route actions*.

**On this page:** [Route data](#route-data) · [Flying a route](#flying-a-route) ·
[Cues and route actions](#cues-and-route-actions) · [Route spawning](#route-spawning) ·
[Asteroids, allies and the Bonus Drone](#asteroids-allies-and-the-bonus-drone)

## Route data

`assault/scenes/systems/routes/`. An Assault ship's path is authored as an `EnemyRoute` (`enemy_route.gd`, a `Resource`):
a `Curve2D` in **view pixels** ((0, 0) = top-left of the 1280 x 720 frame it is anchored to, +y down, no `WORLD_SCALE`),
`speed` (240 px/s, judgement), `stops: Array[RouteStop]` (`point` 1 … n-2, `hold`, `speed_after`; a stop on the first or
last point is rejected with `push_error` and ignored), `cues: Array[RouteCue]` (plain data: `time` or `stop` +
`offset`, `action`, flat `params`), `face` (`EnemyRoute.RouteFace { TRAVEL, FIXED, PLAYER }`),
`face_angle`, `ease_legs`, and the template metadata `entry_edge` (`EnemyRoute.RouteEdge { TOP, LEFT, BOTTOM, NONE }`) and
`slide_range`, never read at runtime. Both enums are append-only and nested in `EnemyRoute`.
`RouteTimeline` (`route_timeline.gd`, `RefCounted`, `RouteTimeline.new(route)` bakes once) is the pure math:
`total_time()`, `sample(t) -> RouteSample` (`position`, `heading`, `speed`, `leg`, `holding`, `done`; t clamped; during a
hold `leg` is the leg that follows), `time_at_stop(i)` (arrival, departure; (-1, -1) if invalid), `time_at_point(i)`,
`cue_time(cue)`, `length()`. **Point offsets along the baked length are the cumulative sum of segment lengths, never
`get_closest_offset`** (a looping or self-crossing path would put a later point on an earlier segment). `speed_after`
persists to every later leg; `ease_legs` is a smoothstep on arc length with the same leg time. `EnemyRoute.mirrored(axis_x := 640)`
mirrors points about the axis and **negates a handle's x** (handles are relative); `translated(offset)` moves points only;
`with_point(i, p)` replaces one. `exit_speed()` is the last leg's nominal speed (a trailing hold skipped, not the eased 0).
`face_angle` (FIXED) is measured from **nose down** (0 = down, PI/2 = left), so `mirrored()`'s negation is a true
reflection. Tests: `tests/unit/test_route_timeline.gd`.

## Flying a route

- **`AssaultFrame`** (`routes/assault_frame.gd`, static): `origin(tree, anchor)` is the world position of a route's view pixel (0, 0):
  `AssaultFrame.RouteSpawnAnchor { VIEW_AT_SPAWN, WORLD_X_VIEW_Y, WORLD }` (nested, append-only) = camera `global_position +
  follow_offset() - (640, 360)`, its y part only, or (0, 0). The camera is the `ArenaCamera` (`EnemyWorld.arena()`), else the root
  viewport's current plain `Camera2D` (its `offset`), else none (origin ZERO). `VIEW_SIZE` = 1280 x 720.
- **`RouteFollower`** (`routes/route_follower.gd`, a `Node` child of the ship) is the **only writer** of a route ship's position and
  rotation. Exports `route`, `anchor`, `origin_override` (INF = use the frame; a launcher's world origin), `min_exit_speed` 120 and
  `face_turn_rate` 3.0 rad/s (both judgement). Its `_ready()` awaits the actor's `ready` when needed, then runs the suspension sequence
  on a `CharacterBody2D` (own `_physics_process` off, `AIStateMachine` disabled, `suspend_ai()`: brain `on_suspended()` once, mover
  halted, contact armed), calls the duck-typed `set_route_driven(true)`, fixes the origin once (later pans never move the route) and
  places the ship on point 0. Each tick: EMP hold; clock (`_t += delta`); exit mode, an actions motion override (`_actions`, the
  `RouteActions`; the clock still runs) or the sampled point; facing (TRAVEL heading − `sprite_forward_angle_of`, FIXED `PI/2 +
  face_angle − sprite_forward`, PLAYER turns at `face_turn_rate` by `angle_difference`); due cues (`cue_fired(index)`, time order);
  the actions' `tick()`; the actor's duck-typed `route_tick(delta)`. Signals `route_finished()`, `cue_fired(index: int)`; read-only
  `route_time()`, `origin()`, `timeline()`, `is_exiting()`; `finish_route()` ends it early (an `ends_route` action), `actions()`, `set_face_player(on)`, the `launch_routes` dictionary.
- **The end rule** (replaces every camera cull for route ships): at the end (`total - t <= 1e-6`) the ship is freed at once if its hull
  rect (first `CollisionShape2D` child's shape rect × global scale) misses `EnemyWorld.view_rect()`; otherwise it keeps its last heading
  at `max(exit_speed(), min_exit_speed)` until the hull leaves the view or its centre leaves `projectile_world_rect()`. No cue fires
  and no action ticks in exit mode.
- **EMP on a route ship:** `BaseEnemy.answers_emp()` is `is_ai_driven() or is_route_driven()`, so the player's EMP Blast calls
  `apply_emp()` (never the process-disable stun): the overlay and window are set but a suspended brain is not told (`Carrier.apply_emp()`
  skips its refresh call the same way). The follower counts the window (`BaseEnemy.step_emp(delta)`), calls `cancel()` on
  its actions once per window, holds position, rotation and clock, and resumes on the tick the window ends; the hull stays shootable.
- Tests: `tests/integration/test_route_follower.gd` (hand-ticked at 1/64; the real-module EMP row on real physics at 16×).

## Cues and route actions

- **A cue is the only way a route ship acts.** `RouteFollower._fire_cues()` starts a cue's action (`RouteActions.start(action, params)`)
  on the first tick `route_time() >= RouteTimeline.cue_time(cue)` (time order, ties in array order), then emits `cue_fired(index)`.
  A refused start is skipped, never retried; an action whose `describe()` entry has `ends_route` closes the cue list once started
  (it calls `follower.finish_route()` itself when it is done). Route end (`finish_route()`), the actor's `tree_exiting` and the start
  of an EMP window each call `cancel()`; a cue after `total_time` never fires.
- **`RouteActions`** (`routes/route_actions.gd`, `RefCounted`): `setup(actor, follower)`, `describe()` (`{ action: { duration, needs_stop,
  fires, ends_route, ordnance_tail, params } }`, static data, `RouteActions.entry()` builds one), `start()`, `tick()`, `cancel()`,
  `busy()`, the motion-override trio, and the helpers `player()`, `aim_point(lead)`, `in_view()` (hull centre in the shake-free
  `EnemyWorld.view_rect()`), `fan(dir, count, spread_deg)` (symmetric, no RNG), `pool_fire(pool, from, dir, speed, damage)`
  (`BulletPool.acquire()` re-arms the round's own `ProjectileLifetime`) and `launch_route(name)` (reads `RouteFollower.launch_routes`,
  filled by `WaveManager`). Generic actions of the base class: `face_player(seconds)` (the follower turns the hull at
  `face_turn_rate`, then back to the route's face at the same rate), `light(state)` (name or `StateLight.State` value) and `wait`.
  An action draws no random numbers: counts, spreads and times are fixed.
- **Finding a ship's actions (editor-safe).** `<root script basename>_route_actions.gd` beside the root script (`fighter.gd` ->
  `fighter_route_actions.gd`); `RouteActions.script_for_script()` walks the root script and its bases for the first that exists, a chain
  reaching `base_enemy.gd` with none gets the base class, any other chain (allies, asteroids) gets null. `script_for_scene()` reads the
  root's `script` through `PackedScene.get_state()` (walking `get_base_scene_state()`), `describe_scene()` builds a fresh off-tree
  instance of the actions script. **Nothing editor-side ever calls `instantiate()` on an enemy scene** (a non-`@tool` root is a
  placeholder there); gated by a source sweep.
- **Three script cycles stay open.** `laser_tender.gd`, `carrier_hangars.gd` and `carrier.gd` name neither `RouteFollower` nor
  `WaveManager`. The route actions name these scripts, so a name in the other direction closes a script cycle that leaks at exit.
  The actions build the followers and hand them over (`launch_route_pair()`, `cue_launch()`). For the same reason `base_enemy.gd`
  finds a follower by its `finish_route` method, not by its class name.
- **`RouteBurst`** (`routes/route_burst.gd`) is the burst clock of the gun actions (the Fighter's and the Gatling's, for example), on the follower's
  route time: a telegraph light (CHARGING), then a fixed number of rounds at fixed times (ARMED), one direction fixed at the first round, a
  round due while `in_view()` is false skipped, one burst at a time.
- **`RouteDash`** (`routes/route_dash.gd`, extends `RouteActions`) is the shared `ends_route` action that takes over motion (the Swarm and Razor
  Drone `dash`, the Ram Corvette `charge`): telegraph (CHARGING, route kept, turn toward the aim), a **lock** of
  `dir = (aim_point(lead) - position).normalized()`, a straight flight at `speed` for `seconds`, then
  `RouteFollower.finish_route(dir, speed)` (the end rule keeps the dash's heading and speed). The lock turns the light COMMIT; a subclass
  sets how long it stays (`_commit_light_seconds()`, INF = the whole flight). While an `ends_route` action owns the motion the route's own end
  does not finish the route.
- **Ordnance tails and launch routes.** A `describe()` entry's `ordnance_tail` is how long what a cue released outlives the ship.
  **`RouteActions.cue_tail(action, params, launch_routes)`** returns it by default; an action that launches ships overrides it with the
  launch route's total (the Laser Tender's `launch_pair`, the Carrier's `launch`). `LayoutLint` L8 sums it per cue; L15 uses
  `children_die_with_ship(action)`, true only for the Carrier's `launch`, to fail a layout whose launcher's route ends before the tail does.
- **`RouteActions.live_spawn(name)`** finds a named live ship through the spawning `WaveManager` (`RouteFollower.wave_manager`, set by
  `WaveManager._spawn_ship()`); it is how a cue names a partner (a ward, a twin pair).
- **Every Bomber drop needs a `bay` cue 0.3-0.6 s before it**; `test_level1_layout_play.gd` checks level 1's.
- Tests: `tests/integration/test_route_cues.gd` with the fixture actions file `tests/helpers/fixture_enemy_route_actions.gd` (and the
  `fixture_enemy_sub`, `fixture_enemy_inherited`, `fixture_plain_enemy` scenes for the resolution rows); per family
  `test_route_actions_guns.gd`, `_dash.gd`, `_ordnance.gd`, `_heavy.gd`, `_twin.gd` and `_carrier.gd`.

## Route spawning

- **`SpawnEntryResource`** has `route` (`EnemyRoute`), `anchor` (`AssaultFrame.RouteSpawnAnchor`), `motion`
  (`SpawnEntryResource.LayoutMotion { ROUTE, OWN }`, append-only; an entry with no `route` is OWN whatever it says), `spawn_name`,
  `mirror`, `train_count` / `train_spacing`, `rng_seed` (0 = derived) and `launch_routes` (`StringName -> EnemyRoute`, points relative to
  the launch point). `is_route_entry()` is `route != null and motion == ROUTE`. Every default is the plain, non-route behaviour.
- **A route entry** spawns at `AssaultFrame.origin(anchor) + route point 0` (`base_offset` ignored) with a `RouteFollower` child added
  **before** the ship enters the tree (the follower awaits the ship's `ready`, so the route is fixed on the spawn tick) and **never an
  `EnemyPathMover`**. `enemy_spawned` fires per copy, so `ScoreTracker` is unchanged (a kill pays, an unkilled end is an escape, a
  `counts_as_escape` false ship costs no combo, each copy is one ship in the wave tally).
- **Copies.** `_expand_formation()` translates each slot's route by `slot.offset x ArenaCamera.WORLD_SCALE` (the one place a formation, in
  design units, meets the scale); `_expand_copies()` then fans a route entry into `train_count` members `train_spacing` s apart and a
  mirror (`route.mirrored()`, launch routes `mirrored(0.0)`) of each. Order: member 0, its mirror, member 1, its mirror... Names:
  `<name>`, `<name>_t<k>` (train member k > 0), `<name>_m` (a mirror, `<name>_t1_m`); an empty name registers nothing. Every copy is its own
  seed slot (`spawn_seed(level_seed, section, wave, entry, slot)`; a non-zero entry `rng_seed` gives `member_seed(entry_seed, slot)`).
  Copies not due on the trigger tick join the pending list, so `pending_count()` counts them and an ENEMIES_CLEARED section cannot
  end while a train is arriving. A non-route entry takes the plain path unchanged (same slots, same seeds).
- **`WaveManager.spawn_now(spawn, wave_index := -1) -> Node`** spawns one entry dict at once through the same path (no expansion; a
  dict with no `rng_seed` gets a derived one, distinct per call); null with no camera or scene. **`live_spawn(name) -> Node`** finds a
  live named ship (weak map, cleared by `load_section()`, pruned on `tree_exited`; null once it is queued for deletion). The ship also
  carries the name as meta `spawn_name`.
- **`RouteFollower.launch_routes`** is copied from the entry (`RouteActions.launch_route(name)` reads it), and **`RouteFollower.wave_manager`**
  is set to the spawning manager (`RouteActions.live_spawn(name)` reads it).
- **`WaveBuilder`**: `SpawnConfig.route(r, anchor)`, `.cue(action, time, params)`, `.cue_at_stop(action, stop, offset, params)`, `.named()`,
  `.mirrored()`, `.train(count, spacing)`. Cues are applied to a **copy** of the route when the entry is built (the shared resource is
  never written). Existing builders are unchanged.
- Tests: `tests/integration/test_route_spawning.gd`.

## Asteroids, allies and the Bonus Drone

- **`WaveBuilder.straight_route(speed_units, angle := 0.0, at_x := 0.0, at_y := 0.0) -> EnemyRoute`** is a straight line
  as a two-point route (design units in, view pixels out: point 0 = frame centre + offset x `WORLD_SCALE`, speed x `WORLD_SCALE`, face TRAVEL, the end
  where the line leaves the rest-pose projectile rect). Level 1's ally, big and small asteroid lines use `.route(b.straight_route(...))`.
- **`AllyFighter`** is route-driven like any ship (`set_route_driven()`), its `AttackController` is `driven_by_brain` and ticked from
  `route_tick(delta)` (the follower's physics tick) or its own `_physics_process` (standalone), so its shots land on the same physics tick at any frame
  rate. The camera cull is gone: the follower's end rule frees a route ally; a standalone ally is freed when its centre leaves
  `EnemyWorld.projectile_world_rect()`.
- **`BigAsteroid`** has `rng_seed` (stamped by `WaveManager`) and its own `RandomNumberGenerator` for splits (0 keeps the global calls); route-driven it
  samples its velocity in `route_tick()`. **`SmallAsteroid` fragments** (own `drift_velocity`, not route ships) are freed when their centre leaves the
  projectile world rect instead of a camera margin (with no Assault arena there is no rect and they keep flying).
- **The Bonus Drone** route is exactly 4.0 s long at 1120 px/s; `RouteFollower.overrun` (default true) false frees the ship at the route end even in view.
  The spawn dict key `"overrun"` sets it. In level 1 it is a `BONUS_DRONE` layout event, which the director spawns through `WaveManager.spawn_now()`.
- Tests: `tests/integration/test_rail_baselines.gd` (frozen rail positions and rotations as pasted constants, seeded splits, the physics-clock ally gun).
