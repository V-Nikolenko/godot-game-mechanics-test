# Assault: enemy routes

The drawn paths enemy ships fly in Assault: the route data, how a ship follows it, the cues that make it act, and how it is
spawned. It was split off [the Assault module](assault.md); the layouts that draw routes are in [assault_levels.md](assault_levels.md).

**On this page:** [Route data](#route-data) · [Flying a route](#flying-a-route) ·
[Cues and route actions](#cues-and-route-actions) · [Route spawning](#route-spawning) ·
[Asteroids, allies and the Bonus Drone](#asteroids-allies-and-the-bonus-drone)

## Route data

`assault/scenes/systems/routes/`. An Assault ship's path is authored as an `EnemyRoute` (`enemy_route.gd`, a `Resource`):
a `Curve2D` in **view pixels** ((0, 0) = top-left of the 1280 x 720 frame it is anchored to, +y down, no `WORLD_SCALE`),
`speed` (240 px/s, judgement), `stops: Array[RouteStop]` (`point` 1 … n-2, `hold`, `speed_after`; a stop on the first or
last point is rejected with `push_error` and ignored), `cues: Array[RouteCue]` (plain data in t2: `time` or `stop` +
`offset`, `action`, flat `params`; behaviour comes in t4), `face` (`EnemyRoute.RouteFace { TRAVEL, FIXED, PLAYER }`),
`face_angle`, `ease_legs`, and the template metadata `entry_edge` (`EnemyRoute.RouteEdge { TOP, LEFT, BOTTOM, NONE }`) and
`slide_range`, never read at runtime. Both enums are append-only and nested in `EnemyRoute`.
`RouteTimeline` (`route_timeline.gd`, `RefCounted`, `RouteTimeline.new(route)` bakes once) is the pure math:
`total_time()`, `sample(t) -> RouteSample` (`position`, `heading`, `speed`, `leg`, `holding`, `done`; t clamped; during a
hold `leg` is the leg that follows), `time_at_stop(i)` (arrival, departure; (-1, -1) if invalid), `time_at_point(i)`,
`cue_time(cue)`, `length()`. **Point offsets along the baked length are the cumulative sum of segment lengths, never
`get_closest_offset`** (a looping or self-crossing path would put a later point on an earlier segment). `speed_after`
persists to every later leg; `ease_legs` is a smoothstep on arc length with the same leg time. `EnemyRoute.mirrored(axis_x := 640)`
mirrors points about the axis and **negates a handle's x** (handles are relative); `translated(offset)` moves points only;
`with_point(i, p)` replaces one. `exit_speed()` (t3) is the last leg's nominal speed (a trailing hold skipped, not the eased 0).
`face_angle` (FIXED) is measured from **nose down** (0 = down, PI/2 = left, the old `look_angle`), so `mirrored()`'s negation is a true
reflection. Gate `tests/unit/test_route_timeline.gd`.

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
  places the ship on point 0. Each tick: EMP hold; clock (`_t += delta`); exit mode, an actions motion override (`_actions`, t4's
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
  skips its refresh call the same way). The follower counts the window (`BaseEnemy.step_emp(delta)`, now public), calls `cancel()` on
  its actions once per window, holds position, rotation and clock, and resumes on the tick the window ends; the hull stays shootable.
- Gate `tests/integration/test_route_follower.gd` (hand-ticked at 1/64; the real-module EMP row on real physics at 16×).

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
  filled by `WaveManager` in t6). Generic actions of the base class: `face_player(seconds)` (the follower turns the hull at
  `face_turn_rate`, then back to the route's face at the same rate), `light(state)` (name or `StateLight.State` value) and `wait`.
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
- **Gun actions (t11).** `FighterRouteActions` (`aimed_burst`, `forward_burst`) and `GatlingRouteActions` (`stream`): a telegraph light
  (CHARGING), then a fixed number of rounds at fixed times (ARMED), one direction fixed at the first round (aimed at the player then,
  or the nose), released only while the hull is inside `in_view()` (a round due outside is skipped), no RNG (the Gatling's jitter is a
  fixed alternating ±3°), one burst at a time. The burst clock is the shared `RouteBurst` (`routes/route_burst.gd`, on the follower's
  route time). Both ships' rail fallback weapons (`on_suspended()` self-timed fire) and the `rail_*` / `fire_interval` / `aim_mode`
  config fields are deleted: a route ship with no cue fires nothing. Gate `tests/integration/test_route_actions_guns.gd`.
- **Dashes and charges (t12).** `RouteDash` (`routes/route_dash.gd`, extends `RouteActions`) is the shared `ends_route` action that takes over motion: telegraph (CHARGING, route kept, turn toward the aim), a **lock** of `dir = (aim_point(lead) - position).normalized()`, a straight flight at `speed` for `seconds`, then `RouteFollower.finish_route(dir, speed)` (new optional arguments: the end rule keeps the dash's heading and speed). The lock turns the light COMMIT (white: the direction is frozen); Swarm and Razor drop to ARMED after `COMMIT_LIGHT_SECONDS` 0.15 s (or at once if the flight is cut inside it), the Ram stays white for its whole charge (`_commit_light_seconds()` INF). While an `ends_route` action owns the motion the route's own end does not finish the route. `SwarmDroneRouteActions.dash`, `RazorDroneRouteActions.dash` + `pulse`, `RamCorvetteRouteActions.charge` (lead = the brain's `Steering.clamped_lead_time` rule). These three families had no rail fallback weapon or `rail_*` field to delete (their `on_suspended()` only lights the ship). Gate `tests/integration/test_route_actions_dash.gd`.
- **Ordnance on cue (t14).** `BomberRouteActions` (`mines(count 4, spacing 0.25)` at the hull, speed 0, so each mine rests where
  dropped; `gravity_bomb(speed)` along the nose, a speed below the bomb's `max_distance / max_time` 112.5 px/s raised to it;
  `pursuit_bomb()` at `aim_point(pursuit_lead)`), `MineLayerRouteActions.lay(variant PROXIMITY | CHAIN | PULSE | HOMING, count,
  interval)` (hatch eased as the brain does; `drop_mine()`'s PROXIMITY pool fallback kept) and `MissileCorvetteRouteActions.salvo(kind,
  count, gap, telegraph, lead)` (telegraph, then every rocket at the point locked at its end, tubes alternating) go through the roots'
  seams `Bomber.drop()` / `MineLayer.drop_mine()` / `MissileCorvette.fire()`. `ordnance_tail`: a mine's `EnemyMineScenes.tail_of()`
  (life + max(fizzle, warning + the longest chain delay), capped by its backstop: 8.45 / 9.45 s), a bomb's or rocket's
  `ProjectileLifetime.max_time` (16 / 10 / 7 s). The three rail fallbacks and their `rail_*` fields are deleted. Gate
  `tests/integration/test_route_actions_ordnance.gd`. **The Bomber's warning (Phase 17 t5):** `bay(seconds 0.5)` opens the bay
  doors with a CHARGING light (ARMED stays if `mines` is running); `mines` holds them open while it runs, a bomb 0.4 s after it;
  `cancel()` closes them. **Every Bomber drop needs a `bay` cue 0.3–0.6 s before it**; `test_level1_layout_play.gd` checks level 1's.
- **Heavy hulls on cue (t15).** `HeavyGunshipRouteActions` **ticks every mount itself** on the follower's tick (the brain, which
  ticks them in the AI fight, is suspended): every mount every tick with the player as target, so every live mount tracks; `can_fire`
  only for the cued mount of a part with a running cue (`battery(side port | starboard, bursts 2)`, `cannon(bursts 1)`,
  `rear_missiles(kind DUMB | PURSUIT)`, one cue per part; a `battery` cue takes the mount the hull's band has armed when it starts,
  the aimed burst or the Ph18 broadside wall, and keeps it) and only while `in_view()`; the mounts' `telegraph_gate`s are cleared on a route; a wreck's mount is
  UNPOWERED. A cue ends after its bursts (counted on COOLDOWN) or its window `bursts × (burst + 0.1) + (bursts − 1) × cooldown`
  (described: battery 4.70 s, the broadside wall's window, the aimed burst's being 3.92; cannon 1.15; pod 0.95). The pod keeps the brain's rear-arc rule and draws no rng (`RocketBatteryMount.kind_override`, -1 = the old
  draw). No heat, VENT or EMERGENCY boost on a route. `HackerFrigateRouteActions.hijack_pulse()` replays the brain's TELEGRAPH 0.9 s
  (damage cancels it) and PULSE 1.6 s (darts via `HackerFrigate.fire_dart()` at up to `max_claims_per_pulse` eligible rockets in
  `hijack_range`, only in view; the Disruptor's lock at its end). `SupportShipRouteActions.ward(target, seconds)` / `unward()`: the
  partner by its full spawn name through **`RouteActions.live_spawn(name)`** (the spawning `WaveManager`, held by the new
  `RouteFollower.wave_manager`, which `WaveManager._spawn_ship()` sets), refused when missing, itself, a support, without a hurtbox or
  with `accepts_ward()` false; not through the brain's `is_ai_driven()` ward filters. Within `beam_range` the dish unfolds, the tether
  shows and the partner carries a sustained shield built by the root seam `SupportShip.project_shield(ward, arc)` (shared with the
  brain, bit-identical), never over another absorber; it lapses on its heartbeat when the ward ends, the partner dies or moves out of
  range. None of the three had a rail fallback to delete. Gate `tests/integration/test_route_actions_heavy.gd`.
- **Twin-Laser pairs and the Laser Tender on cue (t16).** `TwinLaserDroneRouteActions.beam_on(partner)` / `beam_off()` on drone A: the first
  `beam_on` binds `TwinLaserPair.bind(A, B)` (B by full spawn name through `live_spawn()`), the beam telegraphs 0.8 s then stays ACTIVE until
  `beam_off`; A's action tick is its only clock (`tick_beam()`; the rig's `tick()` never runs on a route). A drone's death collapses it (the rig's
  hooks), a drone leaving the view fades it, an EMP on either drone or A's route end turns it OFF at once. `LaserTenderRouteActions.launch_pair(route_a,
  route_b, beam_on, beam_off)` launches the docked pair onto two `RouteLaunchPath`s through `LaserTender.launch_route_pair(followers, seeds)`: each
  drone's `RouteFollower` has `origin_override` = its cradle at launch, seeds `member_seed(tender seed, 0 / 1)`, A's route a private copy carrying
  the beam cues. **`RouteActions.cue_tail(action, params, launch_routes)`** (new; default = the static `ordnance_tail`) is what `LayoutLint` L8
  sums per cue; the tender overrides it with the longer launch route's total (t17's carrier `launch` uses the same hook). Neither family had a
  rail fallback to delete. Gate `tests/integration/test_route_actions_twin.gd`.
- **The Carrier on cue (t17).** `carrier_route_actions.gd` ticks the hangars (schedule off: `CarrierHangars.tick(delta, false)`), the ring
  and every mount itself. `launch(hangar, count, route, spacing)` opens the hangar's doors on the cue tick and, exactly 0.8 s later, releases
  `count` swarm drones `spacing` s apart through **`CarrierHangars.cue_launch(id, count, spacing, make_child)`** (the shared `BossReinforcements.cue_launch()` since Phase 18 t2; the action's
  Callable builds each drone with a `RouteFollower` whose `origin_override` is the hangar `Mouth` at its own release tick; the starboard hangar
  flies the named `RouteLaunchPath` `mirrored(0.0)`; seeds `member_seed(carrier seed, k)` per released drone); a wrecked or busy hangar refuses,
  a hangar wrecked mid-cycle releases nothing more, and `seal_cue_bays()` (the action's `cancel()`) shuts a cue cycle at once. The drones are the carrier's escorts: they vanish when it leaves, and a gun lost on the route
  never launches by itself nor blocks a cue. `battery(side,
  bursts)` / `bow_cannon(bursts)` follow the gunship's rule; `pulse_ring(gap_deg)` takes its gap from the cue and ends with the route.
  `cue_tail(launch)` = 0.8 + (count − 1) × spacing + the launch route's total. Lint L15 fails a layout whose Carrier's route ends before that tail does (its drones would vanish with it). Carrier spawns use `WORLD_X_VIEW_Y`. No rail fallback existed.
  A phase of its ladder (Phase 18 t5) shortens the battery cooldown a cue runs on, drops the part bubbles and opens the core; it moves nothing and launches nothing.
  `side_beam(side)` (Phase 18 t6) burns that gun's `carrier_side_beam.tscn` in any phase, 3.85 s, never both sides, never together with that side's `battery` cue; `setup()` clears the
  mounts' attack gate and `cancel()` puts the beams out at once.
  `missiles(bursts)` (the dorsal bank, PURSUIT by `kind_override`, the brain's 450 px minimum range kept) and `stern_gun(bursts)` (`HullMounts/Stern`) are
  refused until `CarrierBrain.weapon_armed()` says the core is open (Phase 18 t7).
  Gate `tests/integration/test_route_actions_carrier.gd`, the ladder `test_carrier_phases.gd`, the beam `test_carrier_side_beam.gd`.
- Gate `tests/integration/test_route_cues.gd` with the fixture actions file `tests/helpers/fixture_enemy_route_actions.gd` (and the
  `fixture_enemy_sub`, `fixture_enemy_inherited`, `fixture_plain_enemy` scenes for the resolution rows).

## Route spawning

- **`SpawnEntryResource`** gained `route` (`EnemyRoute`), `anchor` (`AssaultFrame.RouteSpawnAnchor`), `motion`
  (`SpawnEntryResource.LayoutMotion { ROUTE, OWN }`, append-only; an entry with no `route` is OWN whatever it says), `spawn_name`,
  `mirror`, `train_count` / `train_spacing`, `rng_seed` (0 = derived) and `launch_routes` (`StringName -> EnemyRoute`, points relative to
  the launch point). `is_route_entry()` is `route != null and motion == ROUTE`. Every default keeps today's behaviour.
- **A route entry** spawns at `AssaultFrame.origin(anchor) + route point 0` (`base_offset` ignored) with a `RouteFollower` child added
  **before** the ship enters the tree (the follower awaits the ship's `ready`, so the route is fixed on the spawn tick) and **never an
  `EnemyPathMover`**. `enemy_spawned` fires per copy, so `ScoreTracker` is unchanged (a kill pays, an unkilled end is an escape, a
  `counts_as_escape` false ship costs no combo, each copy is one ship in the wave tally).
- **Copies.** `_expand_formation()` translates each slot's route by `slot.offset x ArenaCamera.WORLD_SCALE` (the one place a formation, in
  design units, meets the scale); `_expand_copies()` then fans a route entry into `train_count` members `train_spacing` s apart and a
  mirror (`route.mirrored()`, launch routes `mirrored(0.0)`) of each. Order: member 0, its mirror, member 1, its mirror... Names:
  `<name>`, `<name>_t<k>` (train member k > 0), `<name>_m` (a mirror, `<name>_t1_m`); an empty name registers nothing. Every copy is its own
  seed slot (`spawn_seed(level_seed, section, wave, entry, slot)`; a non-zero entry `rng_seed` gives `member_seed(entry_seed, slot)`).
  Copies not due on the trigger tick join t5's pending list, so `pending_count()` counts them and an ENEMIES_CLEARED section cannot
  end while a train is arriving. A non-route entry takes the old path unchanged (same slots, same seeds).
- **`WaveManager.spawn_now(spawn, wave_index := -1) -> Node`** spawns one entry dict at once through the same path (no expansion; a
  dict with no `rng_seed` gets a derived one, distinct per call); null with no camera or scene. **`live_spawn(name) -> Node`** finds a
  live named ship (weak map, cleared by `load_section()`, pruned on `tree_exited`; null once it is queued for deletion). The ship also
  carries the name as meta `spawn_name`.
- **`RouteFollower.launch_routes`** is copied from the entry (`RouteActions.launch_route(name)` reads it), and **`RouteFollower.wave_manager`**
  is set to the spawning manager (t15; `RouteActions.live_spawn(name)` reads it).
- **`WaveBuilder`**: `SpawnConfig.route(r, anchor)`, `.cue(action, time, params)`, `.cue_at_stop(action, stop, offset, params)`, `.named()`,
  `.mirrored()`, `.train(count, spacing)`. Cues are applied to a **copy** of the route when the entry is built (the shared resource is
  never written). Existing builders are unchanged.
- Gate `tests/integration/test_route_spawning.gd`.

## Asteroids, allies and the Bonus Drone

- **`WaveBuilder.straight_route(speed_units, angle := 0.0, at_x := 0.0, at_y := 0.0) -> EnemyRoute`** is the old `.at(x, y).move(straight(speed, angle))`
  as a two-point route (design units in, view pixels out: point 0 = frame centre + offset x `WORLD_SCALE`, speed x `WORLD_SCALE`, face TRAVEL, the end
  where the line leaves the rest-pose projectile rect). Level 1's ally, big and small asteroid lines use `.route(b.straight_route(...))`.
- **`AllyFighter`** is route-driven like any ship (`set_route_driven()`), its `AttackController` is `driven_by_brain` and ticked from
  `route_tick(delta)` (the follower's physics tick) or its own `_physics_process` (standalone), so its shots land on the same physics tick at any frame
  rate. The camera cull is gone: the follower's end rule frees a route ally; a standalone ally is freed when its centre leaves
  `EnemyWorld.projectile_world_rect()`.
- **`BigAsteroid`** gained `rng_seed` (stamped by `WaveManager`) and its own `RandomNumberGenerator` for splits (0 keeps the global calls); route-driven it
  samples its velocity in `route_tick()`. **`SmallAsteroid` fragments** (own `drift_velocity`, not route ships) are freed when their centre leaves the
  projectile world rect instead of a camera margin (with no Assault arena there is no rect and they keep flying).
- **The Bonus Drone** route is exactly 4.0 s long at 1120 px/s; `RouteFollower.overrun` (default true) false frees the ship at the route end even in view.
  The spawn dict key `"overrun"` sets it. In level 1 it is a `BONUS_DRONE` layout event, which the director spawns through `WaveManager.spawn_now()`.
- Gate `tests/integration/test_rail_baselines.gd` (frozen rail positions and rotations as pasted constants, seeded splits, the physics-clock ally gun).
