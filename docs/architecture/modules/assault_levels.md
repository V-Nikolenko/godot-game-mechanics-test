# Assault: levels and the level clock

How an Assault level is built and run: spawning, the level clock, the level director, drawn layouts with their lint and editor
dock, and Level 1. It was split off [the Assault module](assault.md); enemy routes are in [assault_routes.md](assault_routes.md).

**On this page:** [Spawning](#spawning) · [The level clock](#the-level-clock) · [The level director](#the-level-director) ·
[How to draw a level](#how-to-draw-a-level) · [Layouts and the compiler](#layouts-and-the-compiler) ·
[Difficulty variants](#difficulty-variants) · [Layout lint](#layout-lint) · [The timeline dock](#the-timeline-dock) ·
[Level 1](#level-1)

## Spawning

Rules of play (stretches, waves, events, where a ship appears): [waves and level layouts](../../game/systems/waves_and_layouts.md).
Source: `assault/scenes/systems/wave_manager/wave_manager.gd`, `assault/scenes/systems/wave_builder.gd`,
`assault/scenes/enemies/base_enemy.gd`. The spawn reference is the [enemy roster & WaveBuilder](../../enemy-roster.md).

Three nodes run a mission and are siblings in the level scene, with their `@export` references set in the Inspector;
every other connection is made at run time:

```
LevelDirector   advances sections, calls WaveManager.load_section()
WaveManager     times the spawns of a section, emits enemy_spawned(entity, wave_index)
ScoreTracker    wires die / escape onto each ship, does the scoring math (see the internals page)
```

- **A section** (`LevelSection`) owns an array of `WaveResource`s. `LevelDirector._advance()` calls
  `wave_manager.load_section(section.waves)`, which resets the section clock to zero, re-indexes the waves from 0 (**wave
  indices are section-local**: wave 0 of one section and wave 0 of the next are different waves), clears `_squads` and `_named`,
  emits `section_loaded` and **keeps** the pending list of delayed spawns. Level 1's sections are not written in code:
  `Level1Director` compiles them from `level_1_layout.tscn` (`LayoutCompiler`, see *How to draw a level*).
- **`WaveManager`** is a time-driven spawner. Each wave has a `trigger` time (section-relative) and a list of spawn descriptors.
  `advance(delta)`, called from `_physics_process` (see *The level clock*), fires waves **in list order**: it stops at the first
  wave whose time has not come, so a wave listed behind a later one waits for it. `_trigger_wave()` expands each formation into one
  descriptor per slot and a route entry into its train members and mirrored copy, then calls `_spawn_with_delay()` for each: a
  spawn with a delay joins the pending list (a V of five staggers by 0.0, 0.1 … 0.4 s), the rest spawn at once. It also emits
  `enemy_spawned(enemy, wave_index)` for `ScoreTracker`, and gives a ship with a `route` a `RouteFollower`.
- **One spawn, `_spawn_ship()`, in order.**
  1. The start position: `AssaultFrame.origin(anchor)` plus the route's point 0 for a route entry, otherwise
     `WaveManager.spawn_position(tree, offset)` (static): the offset scaled by `ArenaCamera.WORLD_SCALE` from the camera's
     **current view**, shake excluded, that is `cam.global_position + ArenaCamera.follow_offset()` (a plain `Camera2D`'s `offset` in
     tests). `ArenaCamera` pans entirely through `offset` and pins `global_position` at the level origin, so `global_position`
     alone would put a spawn on screen for a panned player. `world_anchored_x` drops the x pan.
  2. `instantiate()`, then **before `add_child()`**: the seed, the mission difficulty, the entry's initial properties
     (`on_spawned`) and the squad board.
  3. A route entry gets its `RouteFollower` child, also before `add_child()`. The follower is the only writer of that ship's
     position and rotation.
  4. `enemy_container.add_child(entity)`: `_ready()` runs.
  5. `enemy_spawned.emit(entity, wave_index)`: `ScoreTracker` connects to `died` and `tree_exited` **after** the ship is fully set up.
- **Seeds.** `WaveManager.spawn_seed(level_seed, section, wave, entry, slot)` (`hash(...) & 0x7FFFFFFF`, never 0; `level_seed`
  export, default `0x5EED15`; `entry` is `SpawnEntryResource.seed_index` when ≥ 0, see *Difficulty variants*) is stamped by
  `stamp_seed()` on a `Brain` child that has an `rng_seed` and on the node itself if it has one. A node that spawns brained members
  forwards `WaveManager.member_seed(its seed, member index)` (`TurretGroup.rng_seed` does; 0 writes nothing, the Open Space / hub
  behaviour). `AssaultLayout.level_seed` is read by nothing.
- **`WaveBuilder`** is a fluent authoring DSL (`b.fighter().route(b.straight_route(...)).delay(...)` …). It builds
  `SpawnEntryResource` / `WaveResource` objects and holds the enemy scene-path constants. `straight_route()` and the formation
  helpers (`v_`, `w_`, `wedge_`, `line_`, `diagonal_`, `cluster_`) live here: a formation is a *spawn layout* only; an AI enemy takes its
  squad role from `SquadController` once it is alive.
- **There is no path mover.** A `RouteFollower` is the only writer of a route ship's motion. `tests/integration/test_no_rails.gd`
  keeps the retired names and `WORLD_SCALE` out of movement code.
- **How a ship leaves.** A route ship is freed by its `RouteFollower`'s end rule: at the end of the route at once if its hull is out
  of the view, otherwise it keeps its last heading until it is. A ship with no route (brain-driven, or a boss with its own motion)
  leaves by its own logic: an engagement budget, or death. There is no camera-margin cull.
- **Squads from spawns.** `WaveBuilder.SpawnConfig.squad(id: StringName)` stamps a `SpawnEntryResource.squad_id`; a `formation()` is
  automatically one squad, and loose entries in one `b.wave()` that share a `squad()` id form one squad (squads stay per family, see
  the [enemy roster](../../enemy-roster.md)). This matters only to a brain-driven ship: Level 1 sets no squad ids, and its ships fly
  routes with their brains suspended. A loose entry with no id gets a squad of one. `WaveManager` never stores a `SquadController` in
  its spawn dicts, only a `"<wave index>:<id-or-slot-index>"` **key**; `_spawn_ship()` resolves it against `_squads` (key →
  `WeakRef(SquadController)`), reusing a live board or building a new one, and for an entity with a duck-typed `squad` property
  sets it **before** `add_child()`, so a squad is readable from the entity's `_ready()`. Because only weak references are kept, a
  squad whose members have all died is released even mid-section: a delayed spawn whose squad mates already died gets a fresh board.
  See [global_enemy_ai.md](global_enemy_ai.md) → *SquadController*.
- **Ships outside a wave (orphans).** Anything that is not spawned by `WaveManager` tells `ScoreTracker` itself with
  `EventBus.enemy_spawned_orphan`, which `ScoreTracker._on_orphan_spawned` forwards as `_on_enemy_spawned(enemy, -1)`. A
  `BigAsteroid`'s 2–4 `SmallAsteroid` shards are one case. `BigAsteroid._on_destroyed()` calls
  `parent.call_deferred("add_child", small)` and then `call_deferred("_announce_shard", small)`: both go into Godot's FIFO
  message queue, so the shard's `_ready()` has run when the announcement fires, and its exported values (`score_value`) are the scene's.
- **The Bonus Drone** is not in any wave. `Level1Director._spawn_bonus_drone()` spawns it with `WaveManager.spawn_now(spawn, -1)` on a
  straight route that frees it after 4.0 s, so `enemy_spawned` fires as for any ship. The drone's config has
  `counts_toward_wave_clear = false` (no wave tally) and `counts_as_escape = false` (no escape penalty): the two flags are independent.
- **Traps.**
  - A new script that spawns ships seeds them before `add_child()` and is listed in the determinism test (see *The level clock*).
  - A pickup or an interactable sent through `WaveManager` is treated as an enemy: `_spawn_ship` emits `enemy_spawned` for any
    `PackedScene`, and a node with neither `counts_toward_wave_clear` nor `counts_as_escape` defaults both to `true`, so collecting it
    would spoil the wave tally and cost the escape penalty. Place such a node statically (as `LogRecord` is, see *Level 1*).
  - `section_loaded` is emitted before any spawn of the new section, so the listener has reset its per-wave tally first.
  - Compiled formations are shared: the compiler passes the layout's own `formation` sub-resource through, so a director that hands
    sections to callers duplicates it (`Level1Director._build_sections()` does).

## The level clock

Level time advances **only on physics ticks**, so the same level spawns every ship, lights every laser and ends every section on
the same tick at any frame rate (the rule of play: [waves and level layouts](../../game/systems/waves_and_layouts.md#the-same-every-time)).
One rule everywhere: a clock edge is reached when what is left is `<= 1e-6` (wave triggers, DURATION ends, the director schedule,
delayed spawns, waits, the ray).
- **`WaveManager.advance(delta)`** from `_physics_process` (no `_process`: an idle frame advances nothing). First the pending list is
  counted down and the due spawns run in trigger order; then the section clock advances and every wave whose trigger it reached
  fires. A `.delay()` or a formation slot's stagger is an entry of the **pending list** (`{ time_left, spawn }`), not a
  `SceneTreeTimer`; its wait is the delay less the trigger tick's overshoot, so it lands on the first tick at which section time reaches
  trigger + delay. A spawn whose overshoot already covers its delay spawns at once, so a wave started late by an earlier, later-timed
  wave loses its stagger. **`load_section()` keeps the pending list**, so a spawn pending across a section boundary still appears on its
  tick; `pending_count()` reports it. Physics processing stays on after the last wave.
- **`LevelDirector`**: DURATION sections advance from `_physics_process`; every wait (`_wait_for_child_exit_or_timeout()`,
  `_wait_seconds()`, the ENEMIES_CLEARED timeout) counts summed physics delta and is driven by `_wait_tick`, which is emitted from a
  handler on **`get_tree().physics_frame`** (only while the director `can_process()`; `_cancelled` and `_exit_tree()` release a
  suspended wait). It is a tree signal, not the director's own `_physics_process`, which `_advance()` switches off for
  WAVES_COMPLETE / ENEMIES_CLEARED sections. A paused tree stops the waits as it stops the `WaveManager`.
- **`Level1Director`** drains its column / bonus-drone / skill-challenge / wall schedule from `_physics_process` and returns early
  while `get_tree().paused` (it stays `PROCESS_MODE_ALWAYS`). After a DURATION boundary its clock runs one tick ahead of the
  `WaveManager`'s (deterministic; the events themselves are the layout's `LayoutEvent`s).
- **`LaserRay.physics_clock`** (see [Hazards](assault.md#hazards)): level lasers count every phase on physics, and **level lasers hit
  only the player** (`hit_mask_override` = player hurtbox; a hit emits damage 9999).
- **A new script that spawns ships with brains must seed them and be listed in `SEEDED` in `test_assault_determinism.gd`, or in
  `EXEMPT` with a reason.** It seeds each ship before its `add_child()` (`WaveManager.stamp_seed()` with `member_seed()`, see
  *Spawning*). The sweep counts a script that instantiates a scene and adds it to an enemy or escort container.
- Gate: `tests/integration/test_level_clock.gd`.
- Gate: `tests/integration/test_assault_determinism.gd` hashes every live enemy (scene file, position to 0.01 px, rotation to
  1e-4 rad, turret mounts), asteroid and enemy round on each physics tick. These runs are equal: deep_space 0–12 s at 16× and 8×,
  `tests/fixtures/layout/determinism_boundary_layout.tscn` (a section boundary and a seeded asteroid split) at 4× and 16×, and 6 s
  with camera shake against the same 6 s without. A changed player track inside the camera deadzone gives a different hash. Two
  source sweeps: no random number in `*_route_actions.gd`, `routes/` or `assault/layout/`, and the `SEEDED` / `EXEMPT` lists above.

## The level director

Rules of play (how a stretch ends, what is left over, how a mission ends): [waves and level layouts](../../game/systems/waves_and_layouts.md).

The generic **`LevelDirector`** (`systems/level_director/level_director.gd`) sequences an ordered list of `LevelSection` resources.
On each section it transitions the background, calls `wave_manager.load_section()`, and advances on the section's `EndCondition`:
`DURATION` (from its own `_physics_process`), `WAVES_COMPLETE` (on `WaveManager.waves_complete`), or `ENEMIES_CLEARED` (on
`waves_complete`, then `_wait_enemies_cleared()`). It emits `section_started` / `level_complete`; after the last section it switches
its physics process off.

**A ship that leaves ordnance behind is never placed in an `ENEMIES_CLEARED` section.** A Bomber's mines and a Missile Corvette's rockets
persist in the enemy container and would hold the section open until the timeout (layout lint L8 `clears_in_time`, see *Layout lint*).

**`LevelSection.enemies_cleared_timeout`** is the safety net for `ENEMIES_CLEARED`: seconds to wait for `enemy_container` to empty
before giving up. It defaults to `10.0`, sized for "wait for the last stragglers to leave", which is what `cloud_descent` wants;
`station_assault` sets `240.0`, because there the fight *is* the section. The timeout runs from the moment `waves_complete` fires.
On expiry `LevelDirector` **frees whatever is left** in the container before advancing: a boss has no `RouteFollower`, so nothing else
would ever remove it, and `_wait_enemies_cleared()` polls that same container, so a leftover would block the next `ENEMIES_CLEARED`
section forever. The pending list of delayed spawns is kept. Each freed child takes `ScoreTracker`'s escape path (it emits
`tree_exited` without `died`), so timing out costs the combo penalty (x0.75) per leftover that counts as an escape. The container is
not enemies-only: `BulletPool` reparents in-flight bullets to its container (see [BULLET_POOL.md](../../BULLET_POOL.md)), which for an enemy ship is this
container, so mines, rockets and shards are polled and freed too.

**How the wait polls.** `_wait_enemies_cleared()` loops while the container has children **or `WaveManager.pending_count() > 0`**
(a delayed spawn pending while the container is momentarily empty must not end the section early), each poll bounded by what is left
of the timeout, so the timeout is tick-exact in physics time (a 0.3 s timeout expires on the tick 0.3 s is used up), plus a 0.2 s
settle in `_wait_seconds()` before `_advance()`. Both helpers count summed physics delta and create **no** `SceneTreeTimer`: a timer
raced against `child_exiting_tree` would keep ticking after every early return and leak if anything tore the tree down first. Physics
time is the level clock, so the waits agree with the `WaveManager` at any `Engine.time_scale`. Pinned by
`tests/integration/test_level_director_polling.gd` and `test_level_clock.gd`.

**A boss holds its section open without a `LevelDirector` change.** The wait polls the enemy container's child count, so a wreck that stays parented
holds the section, and so does the boss's escort container, which is a child of that container (`EscortContainer.ensure()`,
[global_combat.md](global_combat.md) → *Boss reinforcements*).

## How to draw a level

An Assault level is a scene the owner draws, as an `AssaultLayout`. The rules of play (sections, waves, what ends a stretch) are on
[waves_and_layouts](../../game/systems/waves_and_layouts.md); this page is the tool side. The sections after this one are the
reference: *Layouts and the compiler* (the parts), *Difficulty variants*, *Layout lint* (what each check wants) and *The timeline dock*.
Every enemy ship a layout spawns, bosses apart, flies its drawn route with its brain suspended ([*Flying a route*](assault_routes.md#flying-a-route))
and acts only through cues ([*Cues and route actions*](assault_routes.md#cues-and-route-actions)).

1. **Open** `assault/scenes/levels/edelia/1/level_1_layout.tscn` (or a new `AssaultLayout` scene) and enable the *Assault Timeline* dock (`addons/assault_layout/`).
2. **Sections and waves.** An `AssaultLayout` holds `LayoutSection`s (end condition DURATION / WAVES_COMPLETE / ENEMIES_CLEARED); a `LayoutWave` has a trigger time. Waves fire in child order, so keep them sorted by trigger.
3. **Spawns.** A `LayoutSpawn` (a `Path2D`) is one ship; its curve is the route in **view pixels** (1280 x 720 frame, +y down). Start from a ready-made `assault/layout/templates/<family>_<shape>_<edge>.tres` placed with `LayoutTimelineModel.place()`; do not hand-type a point 0 off its edge. Formation slot offsets are the exception: they are design units (640 x 360) and are scaled at runtime.
4. **Stops and cues.** `RouteStopMarker` pauses the ship; `RouteCueMarker` makes it act (`action` dropdown from `RouteActions.describe_scene()`). A launched route is a `RouteLaunchPath` child. A moving action hangs on a hold-0 stop, never on a time cue. A Bomber drop needs its `bay` cue first ([*Cues and route actions*](assault_routes.md#cues-and-route-actions)).
5. **Events.** `LayoutEvent` (laser columns, the opening `LASER_WALL`, bonus drones, skill challenges). Bosses and structures use `LayoutMotion.OWN`, and only those on lint L7's allowlist.
6. **Difficulty.** Set `difficulty_mask` on a spawn, cue or event that should exist at some difficulties only (*Difficulty variants*); a new difficulty-only spawn goes last in its wave.
7. **Check.** The dock shows the `LayoutLint` issues; the gate (`test_layout_lint.gd`) fails on any ERROR at every difficulty (L9 crossings and L12 only warn). Density and boss-tail ceilings live in the layout's `LayoutBudget`.
8. **Clock.** Everything runs on physics ticks and ships use no RNG, so the same level and player track give the same result at any frame rate (`test_assault_determinism.gd`).

**Traps.**

- **The lint does not see everything.** See *Known gaps of the lint*: a timed stretch still occupied when the next "all gone" stretch ends, an EMP hold, and own-motion spawns in the density.
- **One budget serves all four difficulties**, so an addition for Very Hard has to fit under the ceilings Normal uses.
- **Never instantiate an enemy scene in `@tool` code.** The compiler, lint and dock read scenes through `PackedScene.get_state()`.
- **A moving action hangs on a stop with no hold, never on a time cue**, so placing the template at another point (which changes only the first leg) keeps it at the same spot.
- **Waves fire in child order**, not in trigger order: a wave added out of order fires late.
- **Two coordinate systems.** Formation offsets are design units; routes, stops and cue points are view pixels and are never scaled.

**Never seen by a person:** the dock, the editor drawings and every default route were checked only headless; nobody has watched them in an editor or played them.

## Layouts and the compiler

A layout is a scene the owner edits in Godot. Every script under `assault/layout/` is `@tool`; nothing in it runs
or draws at runtime (`_draw()` returns unless `Engine.is_editor_hint()`).

```
AssaultLayout (Node2D)            level_name, level_seed, budget: LayoutBudget, preview_time / preview_section / show_all_paths
└── LayoutSection (Node2D)        section_name (empty = node name), end_condition, duration, enemies_cleared_timeout, background_phase,
    │                             transition_in_duration; draws the 1280 x 720 frame and the dashed camera pan range (x +-100, y +-380)
    ├── LayoutWave (Node2D)       trigger_time (section-relative)
    │   └── LayoutSpawn (Path2D)  the route = its curve (Godot's path tool); enemy, delay, speed, face, face_angle, ease_legs, anchor,
    │       │                     motion, mirror, train_count / train_spacing, formation, initial_props
    │       ├── RouteStopMarker (Node)   point, hold, speed_after (child order = route.stops index)
    │       ├── RouteCueMarker (Node)    time / stop / offset, action (dropdown), params
    │       └── RouteLaunchPath (Path2D) a launched ship's route, with its own stop / cue markers
    └── LayoutEvent (Node2D)      anywhere under the section: trigger_time, kind (LayoutEvent.LayoutEventKind { LASER_COLUMNS,
                                  SKILL_CHALLENGE, BONUS_DRONE, LASER_WALL }, append-only), columns, warn 3.0 / active 4.0, challenge, scene
```

- **`LayoutPath`** (`layout_path.gd`, extends `Path2D`) is the shared base of `LayoutSpawn` and `RouteLaunchPath`: speed / face /
  face_angle / ease_legs, the marker lists and the timing overlay (a dot every 0.5 s of travel, stop circles "hold 1.2 s", cue diamonds
  with the action name). `LayoutSpawn` adds the alive window label (section time), the mirrored copy and formation slots (faint), and
  a ghost of the ship at `preview_time` (texture via `LayoutSpawn.ghost_texture()`, read through `PackedScene.get_state()`, cached);
  spawns not alive within `preview_time +- 2 s` or outside `preview_section` are faint unless `show_all_paths`.
- **Frames.** A route point in view pixels = its coordinates in the `LayoutSection`'s space: `LayoutCompiler.frame_transform(node)`
  composes local transforms up to the section (off-tree too). Move a path's node to move the path; move a section to move nothing.
- **Cue dropdown.** `RouteCueMarker._validate_property()` gives `action` a `PROPERTY_HINT_ENUM` of
  `RouteActions.describe_scene(spawn.enemy)` (`action_names()`); under a `RouteLaunchPath` or with no enemy, the generic
  `face_player` / `light` / `wait`. No enemy scene is ever instantiated (checked headless and in a headless editor run).
- **`LayoutCompiler`** (static, pure, off-tree safe): `compile(layout, issues := []) -> Array[LevelSection]` (sections, waves and
  entries in child order; entry `spawn_name` `<section>/<wave node>/<spawn node>`, `route = route_from_path(spawn)`, `launch_routes`
  keyed by each `RouteLaunchPath`'s node name with point 0 at (0, 0), `base_offset = (point 0 - (640, 360)) / WORLD_SCALE` for old
  readers and OWN spawns; a spawn with no enemy is skipped and a path with no points kept, both reported in `issues` as
  `{ rule: &"no_enemy" / &"no_points", node_path (relative to the layout), message }`, never an engine error);
  `events(layout) -> { section: [ { time, kind, columns, warn, active, challenge, scene, position } ] }` sorted by time (the
  `laser_column_schedule()` shape; a LASER_WALL's `scene` defaults to `laser_wall.tscn`, `position` its frame point, anchor WORLD);
  `route_from_path(path, relative_to)`; `formation_offsets(formation)` (slot offset x WORLD_SCALE, as `WaveManager` translates
  them); `drawable_route(route)` (invalid stops dropped, for the drawing only).
- `FormationResource` and its six subclasses, `EnemyRoute`, `RouteStop`, `RouteCue`, `RouteTimeline` and
  `RouteSample` are `@tool` too (the editor calls their methods). Gate `tests/integration/test_layout_compiler.gd` (fixture
  `tests/helpers/fixture_layout.tscn`).

## Difficulty variants

Route ships always fly Normal numbers, so Assault difficulty is what a layout **contains**. A mission reads the difficulty once, at load.

- **`difficulty_mask`** (`@export_flags("Easy", "Normal", "Hard", "Very Hard")`, default 15 = all four; bit = `1 << EnemyDifficulty.Level`)
  is on `LayoutSpawn`, `RouteCueMarker` and `LayoutEvent`. `LayoutCompiler.compile(layout, issues, difficulty)`,
  `events(layout, difficulty)`, `compile_spawn(…, difficulty)` and `route_from_path(path, relative_to, difficulty)` leave out a node
  whose mask lacks the level (`in_mask()`); every difficulty argument defaults to NORMAL, and launch paths' cues follow the compile.
  Sections, waves and stops are never masked. Boss bay routes (`ReinforcementBay`) compile at Normal: no mask there.
- **Seeds stay put.** `compile()` writes `SpawnEntryResource.seed_index`, the spawn's position in its wave **as if nothing were
  masked** (a spawn with no enemy takes none); `WaveManager` seeds from it instead of the list position. So a spawn dropped at one
  difficulty moves no other seed. **Adding** a masked spawn takes a place in that count, so it moves the Normal seeds of the
  spawns after it: a new difficulty-only spawn goes **last** in an existing wave.
- **The mission's level.** `Level1Director` resolves `difficulty_override` (test seam, -1) or `EnemyDifficulty.current()` once in
  `_ready()`, compiles sections and events with it and sets `WaveManager.difficulty`. `WaveManager` (-1 = stamp nothing) writes
  `difficulty_override` on every spawned node that has it, before `add_child()` and before `on_spawned`; `TurretGroup` forwards it to
  its members. A route ship ignores it. Not covered: children an OWN spawn creates by another path (a laser fence's posts, a
  `TwinLaserPairSpawn`'s drones) read the live setting; level 1 has none. `Level1Director.layout_path` is the second test seam
  (which layout it plays).
- `LayoutLint` checks any level (→ *Layout lint*, **Per difficulty**), and the editor previews any level (→
  *The timeline dock*, **Previewing a difficulty**).
- Gates: the mask rows of `test_layout_compiler.gd`, `tests/integration/test_difficulty_layouts.gd` (seeds, stamp, turret group,
  director) and the Easy rows of `test_assault_determinism.gd`, on `tests/fixtures/layout/difficulty_variant_layout.tscn`.

Level 1's own variants: [Variants by difficulty](#variants-by-difficulty).

## Layout lint

`LayoutLint.check(layout, difficulty := NORMAL) -> Array[LintIssue]` (`assault/layout/layout_lint.gd`, static, pure, off-tree safe,
`@tool`) checks a layout by rules; the gate fails on an ERROR (`test_layout_lint.gd` sweeps every `*_layout.tscn` under `assault/` at
all four difficulties) and the editor dock shows both severities. `LintIssue` (`lint_issue.gd`): `severity` (`LintIssue.Severity { ERROR, WARNING }`, append-only), `rule`,
`node_path` (relative to the layout root), `message`; `str()` is one line, `ERROR L2 no_pop_in opening/W1/Lead: ...`;
`LayoutLint.format(issues, max_lines)` caps a print. **It never instantiates an enemy scene**: the hull is `hull_rect(scene)` (the
first root `CollisionShape2D` with a shape, read through `get_state()`, its rect x scale, rotation ignored: the `RouteFollower` end
rule's box), classes are `root_classes(scene)` (root script `get_global_name()` and its bases'), actions `RouteActions.describe_scene()`.

- **Copies.** Each spawn is linted per copy, expanded as `WaveManager` spawns it (formation slot x train member x mirror; names
  `<section>/<wave>/<spawn>[_t<k>][_m]`). A copy's **life** = route total + worst exit overrun, or an `ends_route` cue's time +
  the overrun from there, whichever is later. A route with < 2 points or no speed is reported by L1 and not expanded.
- **The pan box** (`LayoutSection.PAN`, x +-100, y +-380). L2 tests point 0 against `spawn_views(anchor)`, the union of every view
  over the box in the route's frame: (0, 0, 1280, 720) VIEW_AT_SPAWN, (-100, 0, 1480, 720) WORLD_X_VIEW_Y, (-100, -380, 1480, 1480)
  WORLD. `exit_overrun()` is the worst over the box's corners and centre of the time from the end point, along its heading at
  max(leg speed, `FOLLOWER_MIN_EXIT_SPEED` 120), until the centre leaves the projectile rect (0 when the hull misses every view).

| Rule | Severity | What it wants |
|---|---|---|
| L1 `route_shape` | ERROR | >= 2 points, speed > 0, stops on points 1 ... n-2, total <= `max_route_seconds` (60); also every `RouteLaunchPath` |
| L2 `no_pop_in` | ERROR | point 0's hull outside `spawn_views()` by >= `edge_margin` (16) (a rectangle uses its half-size: the Carrier needs 140 + 16 px) |
| L3 `no_pop_out` | ERROR | the last point likewise outside (0, 0, 1280, 720); final leg >= `min_exit_speed` (120 px/s) |
| L4 `cue_valid` | ERROR | the action exists, its params are known keys, every `ROUTE_PARAMS` param (`route`, `route_a`, `route_b`) names a `RouteLaunchPath` child, the cue resolves in [0, total) |
| L5 `stop_fits` | ERROR | a `needs_stop` action runs inside one stop's hold; an `ends_route` cue fires last |
| L6 `fire_in_frame` | ERROR | a `fires` action's ship stays inside the frame less `fire_margin` (24) for its duration, every copy |
| L7 `strict_only` | ERROR | `motion` OWN only for a class on `own_allowlist` |
| L8 `clears_in_time` | ERROR | ENEMIES_CLEARED: (a) start + life + max `ordnance_tail` <= last trigger + timeout, an INF tail fails; (b) an OWN spawn off `cleared_own_allowlist` (SpaceFortress) |
| L9 `laser_crossing` | WARNING | a copy's hull crosses a level laser (columns x +- 28, LASER_WALL rays from `wall_rays()`) between the event and `LaserRay.lethal_window(warn, active).y` (charge-up included), at the box centre. Harmless: level lasers hit only the player |
| L10 `density` | ERROR | per section the budget lists, peak alive copies per class group <= `peak[section][group]` (a listed section's missing group is 0) |
| L11 `names` | ERROR | copy names unique across the layout; a `NAME_PARAMS` param (`partner`, `target`) holds another copy's **full** compiled name (`<section>/<wave>/<spawn>[_t<k>][_m]`, the `WaveManager.live_spawn()` key), alive in the same section at the cue time |
| L12 `section_time` | WARNING | a DURATION section's last trigger and every copy's route end fit its duration |
| L13 `no_emp_in_assault` | ERROR | no EMP zone, sector jammer, EMP mine, EMP-laying minefield (`w_emp` > 0 or an EMP child mine) or `lay` cue with `variant` EMP |
| L14 `difficulty_mask` | ERROR | every `LayoutSpawn`, `RouteCueMarker` (launch paths' too) and `LayoutEvent` has a `difficulty_mask` naming at least one of the four difficulties and no bit above them; the same at every difficulty |
| L15 `launch_outlives_ship` | ERROR | for a cue whose action answers `RouteActions.children_die_with_ship()` true (only the Carrier's `launch`: its drones are removed with it), every copy: cue time + `cue_tail()` <= the copy's route total. The Laser Tender's drones outlive it and are not checked |

**Per difficulty.** L1-L13 and L15 judge what the compiler emits at `difficulty`: a masked-off spawn, cue or event does not
exist there (L11 fails a `partner` / `target` param whose spawn is masked out at that level; L13 skips a masked-off wall). L10 reads the
**same** `LayoutBudget` at every difficulty, so a Very Hard addition must fit under the level's ceilings. Waves are never dropped, so
L8's and L12's last trigger is unchanged.

**Speed.** L9 first rejects a copy by `route_reach(route)`, a box holding every position the timeline can sample (the box of the curve's
points and absolute handles, grown by max(1, s / 8 + 0.5) px, s = max(`bake_interval`, 3 x the longest control-polygon leg / 1024): the
Catmull-Rom overshoot of `sample_baked(offset, true)` over `Curve2D`'s at most 10-deep bisection); a strip that meets neither that box
swept by the hull nor the box itself is skipped. L6 and L9 sample through `RouteTimeline.position_at(t)` (`sample(t).position` by the same
arithmetic, no heading, no `RouteSample`; pinned bit for bit by `tests/unit/test_route_timeline_position_at.gd`). The `RouteTimeline` L1
builds for a spawn is reused by L4-L6 and by every copy flying that very route (it is immutable once built). Neither shortcut changes an
issue.

**Known gaps of the lint.**

- No ERROR checks that a ship of a `DURATION` section, its ordnance included, is gone before the next `ENEMIES_CLEARED` section's last
  trigger. L8 judges only the copies of the `ENEMIES_CLEARED` section itself, and L12 only warns that a ship is still on its route after
  its own section's duration.
- The player's EMP Blast holds a route ship up to 5 s, so L8 / L10 are exact only for a player who never fires it.
- L10 does not count OWN spawns (a turret group's members, a jammer) or ships a launcher sends out.
- Formation slots after the first share their name at runtime and are skipped by L11.
- One `LayoutBudget` serves all four difficulties (L10 reads the same ceilings at each).

**`LayoutBudget`** (`layout_budget.gd`, `@tool`, flat): `max_route_seconds`, `edge_margin`, `min_exit_speed`, `fire_margin`,
`sweep_step`, `own_allowlist` (SpaceFortress, Dreadnought, TurretGroup, LaserFence, JammingStructure (+ its variants),
DefenseTurret (+ `heavy_emplacement.tscn`), LaserRay), `cleared_own_allowlist`, `class_groups` (fighters, drones, specialists, heavies),
`peak`; `group_of(classes)`, `ceiling(section, group)`. Level 1's budget: [The layout budget](#the-layout-budget).

Gate `tests/integration/test_layout_lint.gd` (clean fixture
`tests/helpers/fixture_lint_clean_layout.tscn`; its sweep also fails if it does not find `level_1_layout.tscn`).

## The timeline dock

An editor bottom panel, **Assault Timeline** (`addons/assault_layout/`: `plugin.cfg`, `plugin.gd`, `timeline_dock.gd` (widgets built in code, the dock made with `.new()`: `test_layout_timeline_model.gd` keeps `.instantiate(` out of the model and the plugin), enabled in
`project.godot` `[editor_plugins]`), active when the edited scene's root is an `AssaultLayout`: a section picker (`preview_section`), a
clock slider bound to `preview_time` with play / pause at 0.25x / 1x / 4x, the waves sorted by trigger (click selects and jumps; a spin
box edits the trigger), "add wave at current time", "add spawn from template" (template picker over `assault/layout/templates/*.tres`
`EnemyRoute`s, plus an enemy-scene picker), "mirror selected spawn", "add stop at nearest point" (Godot's path editor
does not expose its selected point, so the interior curve point nearest the ship at the clock's time), "add cue at current time", the
ships alive now, and the `LayoutLint` list (click selects the node). Every edit is one undo action in the **scene's** history
(`create_action(name, UndoRedo.MERGE_DISABLE, layout)`; the plugin as first object without that context lands in the global history and
prints "UndoRedo history mismatch"); views rebuild once per frame after any undo / redo version change. The plugin scripts have no
`class_name` and no logic.

**Previewing a difficulty.** A dropdown in the dock (Easy / Normal / Hard / Very Hard, Normal when the dock opens)
sets `LayoutTimelineModel.preview_difficulty`. `alive_at()` then lists only what a level compiled at it has, each copy's `route`
carries only its cues, and the lint list is that difficulty's (its label names it). The editor drawing multiplies the alpha of a
masked spawn (path, ghosts and launch paths), cue or event by `AssaultLayout.MASKED_ALPHA` through the static
`AssaultLayout.preview_alpha(node, mask)`; `LayoutPath.timing_route()` keeps every cue so a masked one is drawn dimmed, not dropped.
This is view state: `AssaultLayout.preview_difficulty` is **not exported** (never saved), and changing it adds no undo action and
does not mark the scene modified. Masks themselves are set in the inspector. The slider's length counts every spawn, masked or not.

**All logic is `LayoutTimelineModel`** (`assault/layout/layout_timeline_model.gd`, `@tool`, GUT-tested): `sections()`, `waves(section)`
(sorted, ties in child order), `length(section)` (DURATION: `duration`; else the last trigger or route end), `alive_at(section, t)`
(`{ name, spawn, route, position, heading, rotation }` per ROUTE copy, from `RouteTimeline`; rotation is the follower's facing rule with the
scene's `sprite_forward_angle()`, read through `get_state()` / the root script default), `add_wave()`, `set_trigger()` /
`sorted_index()`, `add_spawn(wave, template, enemy, at)`, static `place(template, p)` (edge from p, RIGHT and a
right-half TOP / BOTTOM mirror first, slide clamped to `slide_range`, point 0 = p), `mirror(spawn)`, `add_stop(spawn, point)` (appended,
so every cue's `stop` index keeps its stop), `point_near()`, `add_cue(spawn, t, action)` (stop-relative inside a hold), static
`attach()` / `detach()` (the undo methods; owners re-set on the whole subtree), `lint()`, `node_for(issue)`, static `templates(dir)`.
**Route templates** are the ready-made paths the dock's "add spawn from template" starts from:
`assault/layout/templates/<family>_<shape>_<edge>.tres`, 23 `EnemyRoute`s (fighter dive / side pass / low sweep / rise, drone dive / weave, razor
orbit-dash, ram line charge TOP and LEFT, the corner sniper, gatling flank, bomber / mine layer cross, corvette arc, gunship broadside, support
escort, hacker arc, carrier hold, tender hold, twin pair wall, ally rise, asteroid fall). Each sets `entry_edge` and `slide_range`, puts point 0 on
level 1's canonical spawn line for its edge (TOP y -440, LEFT x -360, BOTTOM y 1160; TOP / BOTTOM drawn for the left half, x 400) and takes speeds and
holds from its family's config and `describe()` (the sniper's stop is aim + lock + 0.4 s). Every `slide_range` spans 0, and point 0
may be 0.5 px off its line. The shapes are judgement, not play-tested. A moving action (bomber, mine layer) hangs on a **hold-0 stop**,
never a time cue, so placing the template at another p (which only changes the first leg) keeps it at the same spot. The carrier, tender, twin and support templates carry no `launch` / `launch_pair` / `beam_on` / `ward` cue: those name a `RouteLaunchPath` or a partner spawn, which only
the layout has. An edge a family has no template for (a sniper from the bottom, a drone from the bottom) falls back to its TOP template. The placement
rule is the static `LayoutTimelineModel.place(template, p)`. Gate `tests/integration/test_route_templates.gd` (roster, contract fields, lint at both
slide extremes left and mirrored, placement beyond the range, cues and holds against `describe_scene()`).
It never instantiates an enemy scene. **Waves stay in child order = trigger order**: `WaveManager` fires them in list order and the
compiler keeps child order, so `add_wave()` / `set_trigger()` keep `LayoutWave` children sorted (a tie goes after the existing waves).
Copies come from `LayoutCompiler.copies(entry, base_time)` / `expand_copies()`, the one expansion the lint, the canvas drawing and the
model share. Gate `tests/integration/test_layout_timeline_model.gd` (fixtures `tests/fixtures/layout/`); the editor smoke is the manual
`scripts/check-editor-plugin.sh` (`ASSAULT_LAYOUT_SMOKE=1`: opens `editor_smoke_layout.tscn`, a real `fighter.tscn` spawn with a cue and a
formation spawn, runs `add_spawn()` + one lint pass, every dock action, then undo / redo / undo of all of them, prints
`ASSAULT_LAYOUT_SMOKE OK ...`; fails on `SCRIPT ERROR`, `ERROR:`, "placeholder", a missing OK line or a changed fixture). **Nobody has
seen the dock**: it has only run headless.

## Level 1

Rules of play and the table of its five stretches: [waves and level layouts → Level 1](../../game/systems/waves_and_layouts.md#level-1).
Source: `assault/scenes/levels/edelia/1/`.

**`level_1_director.gd`** is the level-specific orchestrator and plays the **drawn layout** `level_1_layout.tscn`. In `_ready()` it
reads the mission difficulty (*Difficulty variants*), instantiates the layout once, adds every section `LayoutCompiler.compile()`
makes of it at that difficulty, builds the per-section event schedule from `LayoutCompiler.events()`, boots `ScoreTracker` and spawns
the HUD. `_build_sections()`, `_build_schedules()` and the static `laser_column_schedule()` are the off-tree entry points tests call
(each instantiates and frees its own layout; `load()` is lazy, so preloading the script loads no enemy scene). `_build_sections()` hands
every caller resources no other call shares: the compiler passes the layout's own `formation` sub-resource through, so the director
duplicates it (a caller may write to what it gets). The event schedule is drained on the physics clock by `_physics_process` (a paused
tree skipped): `LASER_COLUMNS` → `_spawn_laser_columns(columns, warn, active)`, `SKILL_CHALLENGE` →
`_launch_skill_challenge(challenge.duplicate())`, `BONUS_DRONE` → `_spawn_bonus_drone_at(point)` (offset = point − (640, 360), flying
toward the far side), and `LASER_WALL` → `_spawn_laser_wall(scene, position)`: the opening wall is not a node of `level_1.tscn`; the
director instances the event's `laser_wall.tscn` into the level root at the event position (anchor WORLD), just after its own node, so
it draws under the player, on deep_space's first physics tick, the tick the `WaveManager` triggers the 0.0 s wave
(`test_level1_laser_columns.gd` asserts the rays start on that very tick).

The five sections, in order: `deep_space`, `asteroid_belt`, `station_assault` (the Space Fortress, `ENEMIES_CLEARED`, see
[*The level director*](#the-level-director)), `planet_approach` (a Carrier enters at 65.0 s, holds at view (750, 120) and leaves by
about 85 s, see *Level 1's patterns*) and `cloud_descent` (`ENEMIES_CLEARED`, the climax).

**How the layout is drawn.** `level_1_layout.tscn` (`AssaultLayout` `Level1Layout`, `level_seed` 0x5EED15 which nothing reads, budget
`level_1_budget.tres`, UID-less) holds one `LayoutSection` per section at canvas x 2600 × index (PascalCase node), one `LayoutWave` per
wave **in list order** (`W<index>_<time>s`; deep_space's 3.5 s wave stands before its 2.0 / 3.0 s waves, which is the order
`WaveManager` fires them), and per entry:

- a rail ship (ally, asteroids) its exact two-point `straight_route()`;
- the fortress, the `assault_pair` turret group and the local jammer are `LayoutMotion.OWN` at their point;
- the twin pair is two `twin_laser_drone.tscn` spawns `TwinLaserDroneA` / `B` (midpoint −/+ 210, one template body translated, a
  `beam_on(partner)` / `beam_off` cue pair on A);
- every other ship is its family template placed with `LayoutTimelineModel.add_spawn()` (a family's TOP template where it has none for
  that edge, e.g. a bottom drone or a side sniper), delays and formations carried, the Carrier `WORLD_X_VIEW_Y`;
- cues added by hand: the twin pair's beam, the tender's two symmetric `RouteLaunchPath`s `LaunchA` / `LaunchB` and its `launch_pair`,
  the two Support Ships' `ward` on their wave's ram (*judgement* values), and the Carrier's two `launch` cues onto its `Drones`
  `RouteLaunchPath`, one per hangar;
- events: a `LASER_WALL` at deep_space 0.0 s at (0, −380) (`laser_wall.tscn`), 12 column rows, 4 `BONUS_DRONE`s (position = the spawn
  point in view pixels, (−40, 420) flying +x or (1320, 420) flying −x) and 2 `SKILL_CHALLENGE`s.

Gate: the lint sweep of `test_layout_lint.gd` (zero errors; L9 and L12 only warn).

**Level 1's patterns.** deep_space 11.0 s: the sniper pair flies `sniper_corner_shot` (a `rail_shot` at each of its two stops; it leaves
past an upper corner after the first and comes back at the other, out of the view between them: first stop 1.9–4.1 s after spawn,
second 12.9–15.1 s); the 13.5 s fighter (from the left, `fighter_low_sweep_left` unslid) and the 14.0 s five (from the right, the same
shape mirrored about x 640; `DiagonalFormation` `step_x` 30 / `step_y` 10 so every slot stays in the corridor) stop at view y 560 / 580
with an `aimed_burst` and fire at y >= 480 while the sniper is away. planet_approach 65.0 s: the carrier holds at view (750, 120) for
13 s (hull 176 x 280, bottom edge 260: a player at y 330 clears it by 56.5 px), launches two swarm drones from each hangar (`launch`
cues at 1.5 s and 6.5 s onto the `Drones` `RouteLaunchPath`, mirrored for the starboard hangar), fires its batteries, bow cannon and
pulse ring, and has left by about 85 s (before the 98.0 s column set). **Its beams and missiles:** a starboard `side_beam` at 1.9 s into
the hold (the starboard `battery` at 5.9 s to make room), a port one at 8.7 s (not on Easy), both lying at view y 160 beside the hull,
and a `missiles` cue at 11.0 s that does nothing until the player has opened the core; no `stern_gun` cue (the stern points off the
top). No other level ship's compiled route meets a lit beam at any difficulty (with the camera's ±100 px horizontal pan; vertical pan is
not covered), so retiming a neighbouring wave can fail `test_level1_patterns.gd`. The 7.5 s and 15.5 s rams are
`ram_line_charge_top` (x 640 and x 400, both from the top) with the action's own lead rule. `carrier_hold_top.tres` holds at the same
y 120. Gate `tests/integration/test_level1_patterns.gd`.

**Level 1's corvettes and support ships.** Three Missile Corvettes (deep_space 12.0 s, planet_approach 40.0 s and 85.0 s), each with one
`salvo` cue, and two Support Ships (with deep_space's 26.0 s ram pair and planet_approach's 28.0 s ram triple), each with a `ward` cue on
the first ram. All are route spawns in DURATION sections, held to the specialist density ceiling by layout lint L10. Level 1's snipers,
rams and bombers are route spawns too, and act only on their cues; the cue names are in each ship's `ENEMY.md`.

**Level 1's Hacker Frigate and jamming tower.** planet_approach has one [Hacker Frigate](../../../assault/scenes/enemies/hacker_frigate/ENEMY.md),
in its 42.0 s wave (`PlanetApproach/W12_42_0s/HackerFrigate`, a `hijack_pulse` cue at its stop; its drawn route ends about 11 s after
it appears). After it has gone, the 62.0 s wave brings one local [jamming tower](../../../assault/scenes/enemies/jamming_structure/ENEMY.md)
(`…/W19_62_0s/JammingStructure`, an `OWN` spawn at world x 480 that drifts down), clear of every laser column lit while it is there; on
Hard and Very Hard the `JammedPair` turret preset stands there instead (*Variants by difficulty*). No level holds an EMP source or the
sector jammer (lint L13, *Layout lint*).

**What pins Level 1.** No gate pins Level 1's waves, offsets or paths as a whole. Parts of it are pinned: `test_level1_patterns.gd` the
patterns above, `test_difficulty_layouts.gd` each section's wave count, every seed position and the difficulty variants,
`test_level1_laser_columns.gd` the column times and column counts. The rest is lint, all gated by the `test_layout_lint.gd` sweep: L8
(an ENEMIES_CLEARED section's route copies clear by the last trigger + the timeout over the pan box; an OWN spawn there only for
`cleared_own_allowlist`), L10 (density ceilings in `level_1_budget.tres`), L13 (no EMP in Assault) and L7 (strict motion). Also
`tests/integration/test_layout_boss_tails.gd` (an allowlisted boss's death sequence + its longest persisting round < its section's
timeout, read off the built ship; a synthetic section 1 s short fails) and `tests/integration/test_level1_layout_play.gd` (two section
builds share no formation; the real `level_1.tscn` for 3 s of deep_space at 16x: every `BaseEnemy` route-driven and AI-suspended;
cloud_descent's tail replayed with the camera parked at pan y −380 and +380: empty before the timeout, every ship freed by its own
follower's end rule). Nothing checks that a ship of a DURATION section outlives the next ENEMIES_CLEARED section's last trigger (*Layout
lint*, **Known gaps of the lint**). `level1_slice_replay.gd` offers `section()` / `placed()` to tests.

**The climax is the `CloudDescent` section; there is no boss entity in it (the level's boss is in `station_assault`).** It is
`ENEMIES_CLEARED`: it opens with a 5-ship ally escort arrowhead, then escalates through fighter sweeps, sniper crossfire, ram surprises
and two **Heavy Gunship waves** (50.0 s, and a pair at 62.0 s; the heaviest ships of the section) interleaved with drone screens. The
gunships fly authored routes with their brains suspended and fire only on cues (Level 1 cues only `battery`, port then starboard;
`cannon` and `rear_missiles` exist but no Level 1 gunship uses them). The cues follow the hull's phase, so a gunship at 60 % hull fires
broadside walls wherever a healthy one fires bursts (`test_level1_patterns.gd`). The section does not wait until the container is
empty: `_wait_enemies_cleared()` waits at most `enemies_cleared_timeout` (the default 10 s) after the last wave and then frees what is
left, and lint L8 `clears_in_time` checks that every route copy has left by the section's last trigger plus its timeout.
`_on_level_complete()` then plays the debrief dialog, computes the final score/stars from `ScoreTracker`, shows
`gui/level_debrief.tscn`, persists to `MissionState`, and transitions to the exit cutscene (`LevelExitCutscene.go_to_hub` is set from
`MissionState.is_complete()` before the result is saved: the first clear goes to Infiltration, a replay to the hub).

**`level_1.tscn` also carries static, non-wave children:** `PlayerFighter` and one `InfoLogInteractable` instance (node name
`LogRecord`, see [global.md](global.md)), parented directly under the level root at a resolved-pixel `position`, never routed through
`WaveManager` (see the pickup trap under *Spawning*). `LogRecord`'s position is derived from the same design-space formula waves use,
at `t = 0` (`world_pos = Vector2(640, 360) + design_offset * ArenaCamera.WORLD_SCALE`), with the derivation written as a `;`-comment in
the `.tscn` file.

### Variants by difficulty

**Level 1's variants (judgement, not play-tested).** In `level_1_layout.tscn`; Normal flies what it flew before.

| Difficulty | Change | Where (`<section>/<wave>/<spawn>`) |
|---|---|---|
| Not on Easy (mask 14) | the pair's first volley is one rail shot, not two | `deep_space/W13_11_0s/Sniper2`, first `rail_shot` |
| Not on Easy | the diagonal five flies the corridor without firing | `deep_space/W16_14_0s/Fighter`, `aimed_burst` |
| Not on Easy | the third ram passes without charging | `planet_approach/W08_28_0s/RamCorvette3`, `charge` |
| Not on Easy | the second gunship holds its opening broadside | `cloud_descent/W19_62_0s/HeavyGunship2`, port `battery` |
| Not on Easy | the Carrier flies one side beam, not two | `planet_approach/W20_65_0s/Carrier`, port `side_beam` at 8.7 s |
| Hard and up (mask 12) | a third drone dives down the centre | `deep_space/W02_1_0s/SwarmDroneHard` |
| Hard and up | a fighter crosses against the left one | `planet_approach/W03_11_0s/FighterHard` |
| Very Hard (mask 8) | a second ram beside the 15.5 s one | `deep_space/W17_15_5s/RamCorvetteVeryHard` |
| Hard and up (mask 12; the lone tower mask 3) | the 62 s jamming tower comes with its two linked turrets | `planet_approach/W19_62_0s/JammedPair` in place of `…/JammingStructure` |
| Very Hard | the Carrier's port battery fires one burst while the starboard one is firing | `planet_approach/W20_65_0s/Carrier`, `battery` at 6.7 s |
| Very Hard | a gunship fires its nose cannon between its two broadsides | `cloud_descent/W19_62_0s/HeavyGunship`, `cannon` at 2.6 s |

The three added spawns are family templates placed with `LayoutTimelineModel.place()` and are the last child of their wave, so no
Normal seed moves. Rows in `test_difficulty_layouts.gd` compare the content of the four difficulties, pin the wave counts and
seed positions, and check each added spawn against its placed template (points, handles, speed, holds, cue actions). That row
lists the added spawns in `LEVEL_1_ADDED`, so adding, renaming or re-templating one needs that edit; moving a cue mask does not.

`JammedPair` is an OWN spawn (`turret_group/presets/jammed_pair.tscn`) with no template, the one Normal spawn Hard replaces
(`LEVEL_1_SWAPPED`); its own rows check that there is one tower at every difficulty, two linked turrets only at Hard and Very Hard,
the lone tower's point and the last place in the wave. The two Very Hard cues are flown in `test_level1_patterns.gd` (accepted, a
round at a player at view y 600, over inside the hold). Level 1 has no window for a third Carrier side beam (measured). The pair's
pulse ring (280 px, with a player within 300 px of that turret) can reach the Carrier's hull for about ten seconds and cost the
parts it crosses 12 HP: a play-check item, not a bug.

### The layout budget

**Level 1's** is `assault/scenes/levels/edelia/1/level_1_budget.tres`:

| Group | Source (frozen legacy peak, in a deleted test) | deep_space | planet_approach | cloud_descent | x |
|---|---|---|---|---|---|
| fighters | `test_level1_fighter_spawns.gd::_LEGACY_PEAK_FIGHTERS` | 10 | 10 | 8 | 2.0 |
| specialists | `test_level1_specialist_spawns.gd::_LEGACY_PEAK_SPECIALISTS` | 5 | 3 | 4 | 2.5 |
| drones | `test_level1_drone_spawns.gd::_EXPECTED_LEGACY_PEAKS` | 14 | 6 | 5 | 2.5 |
| heavies | `test_level1_heavy_spawns.gd::_LEGACY_PEAK_HEAVIES` (+ the planet_approach carrier) | 1 | 1 | 3 | 1.0 |

`asteroid_belt` and `station_assault` are listed empty (every group 0).
