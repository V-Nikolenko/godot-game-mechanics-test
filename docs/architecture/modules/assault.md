# Assault Module

The `assault/` module is the action-mission gameplay layer of the game: a vertical
**autoscroller shoot-'em-up** ("shmup"). The camera scrolls the world upward at a
fixed rate, timed enemy waves stream down from the top, and the player flies a fighter
that dodges and shoots while a scoring/combo system rewards aggressive, damage-free play.

The module also **hosts a self-contained race sub-mode** (`assault/scenes/race/`) — a
top-down racing game built on the same scene infrastructure but with its own director,
track-space scroll model, and per-racer AI. The race mode is summarized at a high level
below and documented in depth in the per-racer `RACER.md` files.

Most shared, reusable machinery (health/shield, overheat, bullet pool, hit/explosion
effects, the `EventBus` autoload, `UpgradeState`/`ShipModuleState`, and `ArenaCamera`) lives in `global/` and is documented in
[the global module doc](./global.md). This doc covers what is specific to the assault
mission and links out where a mechanic crosses into `global/`.

---

## Directory map

Annotated tree of `assault/scenes/` (plus `assault/layout/`, the Phase 15 level-layout nodes, compiler, lint and timeline model, see *Level layouts*
and *Layout lint* below):

```
assault/scenes/
├── player/                      Player fighter (assault mission)
│   ├── player_fighter.gd        AssaultPlayer — extends PlayerBase; ship-module integration, death → GameOver
│   ├── movement_controller.gd   Input → single/double-press signals + movement lock
│   ├── overheat.gd / overheat_bar.gd   Weapon heat component + its HUD bar
│   ├── states/                  State-machine states: idle, move, dash, shooting, warhead/rocket
│   └── weapons/                 Weapon modes, fire behaviors, and aim visualizers
│       ├── weapon_mode.gd       WeaponModeResource — per-weapon data (behavior, fire_interval, heat)
│       ├── behaviors/           STRAIGHT / LONG / SPREAD / BEAM / SNIPER fire behaviors
│       └── visualizers/         e.g. sniper aim line
├── projectiles/                 Player + enemy ordnance
│   ├── bullets/bullet.gd        Player bullet — UNPOOLED, frees itself off-screen (pierce, sniper)
│   ├── enemy_bullet/            EnemyBullet
│   │   └── rounds/              The pooled enemy round family: pulse_round / scatter_round / gatling_stream_round / heavy_shell / rail_round .tscn + EnemyRounds + RailTrail (the sniper shot's fading trail)
│   ├── enemy_ordnance/         EnemyOrdnance: gravity_bomb / mine / pursuit_bomb .tscn + EnemyOrdnanceScenes (persistent, shoot-down-able, not in `enemies`); mines/ = the Ph7 EnemyMine family (6 variant scenes, EnemyMineScenes, PulseRing, EmpRing)
│   ├── enemy_rockets/           EnemyRocket: dumb / pursuit / cluster / submunition / delayed_warhead .tscn + EnemyRocketScenes (Ph5; impact hurts enemies, blast hurts the player)
│   ├── enemy_beams/             EnemyBeam: beam / sweep_beam / lance / twin_beam .tscn + EnergyRing (energy_ring.tscn, the Pulse Ring) + EnergyHitScan + EnemyBeamScenes (Ph8; owner-ticked lasers that hurt everything on the line but their owner set)
│   ├── missiles/                homing/ + warhead/ missiles
│   └── piercing_beam/           Sustained BEAM weapon projectile
├── systems/                     Mission orchestration (non-visual)
│   ├── scroll_controller/       Drives the autoscroll: moves the camera + emits distance
│   ├── arena_camera.gd          Pinned camera; WORLD_SCALE for design-unit → world conversion
│   ├── wave_manager/            WaveManager — time-triggered enemy spawning
│   ├── wave_builder.gd          WaveBuilder — fluent DSL for authoring waves/formations/movement
│   ├── level_director/          LevelDirector — sequences LevelSection resources
│   ├── score_tracker/           ScoreTracker — all scoring/combo math
│   └── skill_challenge/         SkillChallengeRunner — timed dodge bonuses
├── levels/
│   ├── edelia/1/                Level 1: background + level_1_director.gd (5 sections: the Space Fortress boss and a climax section)
│   │                            + level_1_layout.tscn (level 1 drawn as an AssaultLayout; the director plays it)
│   └── race/                    Race-level scenes/config
├── enemies/                     base_enemy.gd + one folder per enemy type
├── hazards/                     asteroid_base.gd + big/small asteroids, laser_ray, gravity_well, energy_anomaly, gravity_field, reactor_field, engine_wake (Ph12 Dreadnought exhaust puff), emp_zone (Ph9 neutral EMP pulse area), wreck (wrecks, structures, debris), minefield (Ph7 placed mines + beacon)
├── structures/                  Ph8 coordinators that are not enemies: turret_group/ (TurretGroup, TurretGroupSlot, presets/assault_pair.tscn, presets/jammed_pair.tscn, presets/hub_defense_site.tscn)
├── allies/ally_fighter/         AI escort fighters (group "allies")
├── gui/                         HUD, score widgets/popups, weapon selector, game-over, debrief
└── race/                        Race sub-mode (core/, racers/, track/, ui/)
```

---

## Mechanics

### Player ship

Source: `assault/scenes/player/`.

`assault/scenes/player/player_fighter.gd` defines `AssaultPlayer`, which **extends
`PlayerBase`** (in `global/`, see [global.md](./global.md)) for shared health, shield,
overheat, the score-multiplier fields, and `EventBus` emission. It adds:

- **Ship-module integration.** Equipped modules from `ShipModuleState` (e.g. Warp,
  Overclock, Engine Boost) are instantiated lazily into `_module_pool` and `tick()`-ed
  every physics frame. Live equip/unequip is handled via the `module_equipped` /
  `module_unequipped` signals. Module flags such as `warp_module_active`,
  `overclock_module_active`, and `engine_boost_active` are read by the states and the
  weapon system. The `use_ability` action is offered to modules first via `_input`.
- **Death handling.** `_on_health_changed(0)` plays the explosion, shakes the camera,
  spawns `gui/game_over.tscn`, and pauses the tree (left paused until "Continue").
- **Overheat gating.** `_on_overheat_updated` implements the can-attack lock with 80%
  hysteresis, plus Overclock (never locks, self-damages) and Overdrive overrides.

**State machine** (`assault/scenes/player/states/`): each state is a `State` node wired
to the player via exported `actor` / `movement_controller` references.
- `idle_state.gd`, `move_state.gd` — resting / steered flight.
- `dash_state.gd` — double-tap barrel-roll (i-frames on side rolls); when the Warp module
  is active it teleports + deals contact damage instead. A boost disruption
  (`PlayerBase.apply_boost_disruption()`, see [global.md](./global.md)) slows the roll to
  `move_speed + (dash_speed − move_speed) × efficiency` and shortens the blink to
  `120 px × efficiency`; below `MIN_BOOST_EFFICIENCY` both are refused like the cooldown.
- `weapon_state.gd` — primary weapon, both ships. Loads `WeaponModeResource`s from `weapons/modes/`, dispatches to a
  `WeaponBehavior` (STRAIGHT/SPREAD/BEAM/SNIPER), accrues heat per shot, and emits `weapon_changed(mode)` and
  `EventBus.player_weapon_changed(mode)`. Which weapon it holds is the active Main slot of `LoadoutState`
  ([global.md](./global.md)): it starts on it and follows `active_changed`. E (`cycle_weapon`) calls
  `LoadoutState.cycle(MAIN)`: the next occupied slot, wrapping, never a weapon that is not equipped, nothing at all with
  one weapon. `_switch_to(id)` is the only way the weapon changes: it releases the beam, cancels a sniper charge and
  clears the cooldown. With no main weapon (`&""`) nothing fires and `mode` is `null`. Gates
  `tests/integration/test_loadout_cycling.gd` and `test_loadout_weapon_behaviour.gd`.
- `warhead_missile_shooting_state.gd` (`RocketState`) — the sub-weapon, both ships. The active one is an id,
  `get_active_id()` / `select_sub_weapon(id)` (`&""` = none, an unknown id is refused with a warning; a change emits
  `weapon_changed(icon)` and `EventBus.player_rocket_changed(icon)`). It starts on the active Sub slot of
  `LoadoutState` and follows `active_changed`. Q (`switch_weapon`) calls `LoadoutState.cycle(SUB)`, the same rules as
  E above. K (`special_weapon`) checks, in order: nothing equipped
  (silent: no launch, no cooldown, no jammed refusal), the cooldown, the ability lock, then launches. `_launch()` picks
  the launcher by id. `get_current_icon()` is the resource's `hud_icon`, or `icon_empty_slot.png` for none.

**Sub-weapon catalogue** (`assault/scenes/player/weapons/sub_weapons/`): `SubWeaponResource` (`sub_weapon.gd`) is data
only (`id`, `display_name`, `icon` 67×67 for the ship menu, `hud_icon` 32×32), one `<id>.tres` each.
`SubWeaponResource.ALL_IDS` is the list, `load_id(id)` the lookup (null for `&""` and unknown ids).

| id | Name | Launches |
|---|---|---|
| `missile_barrage` | Missiles Barrage | 3 `WarheadMissile`s, `_launch_warhead()` |
| `homing_missile` | Homing Missile | `homing_count` `homing_missile`s, nearest enemies first, `_launch_homing()` |

A new sub-weapon needs its id in `ALL_IDS`, its `.tres` and a launcher arm in `RocketState._launch()`. Gates
`tests/integration/test_sub_weapon_catalogue.gd` (ids and files agree) and `test_rocket_state_launch.gd` (what each
launches on both ships; every catalogued id launches something).

`movement_controller.gd` converts raw input into `action_single_press` /
`action_double_press` signals and owns a movement lock used during dashes.

### Wave / spawn system

Source: `assault/scenes/systems/wave_manager/wave_manager.gd`,
`assault/scenes/systems/wave_builder.gd`,
`assault/scenes/enemies/base_enemy.gd`.
See the full spawn reference: [enemy roster & WaveBuilder](../../enemy-roster.md).

- **`WaveManager`** is a time-driven spawner. Each wave has a `trigger` time (relative to
  section start) and a list of spawn descriptors. `load_section()` resets the clock and
  loads a new section's waves; `advance(delta)`, called from `_physics_process` (Phase 15 t5,
  see *The level clock* below), fires each wave on the tick its trigger is reached. On spawn it
  instantiates the ship scene at `WaveManager.spawn_position(tree, offset)` (static): the offset
  scaled by `ArenaCamera.WORLD_SCALE` from the camera's **current view**, shake excluded —
  `cam.global_position + ArenaCamera.follow_offset()` (a plain `Camera2D`'s `offset` in tests),
  not just `global_position`, since `ArenaCamera` pans entirely through `offset` while pinning
  `global_position` at the level origin — so a spawn meant to land off the visible edge stays off
  the visible edge regardless of how far the player has panned (`world_anchored_x` drops the x
  pan). Before `add_child()` (and before any `on_spawned` props) it stamps the spawn's seed:
  `WaveManager.spawn_seed(level_seed, section, wave, entry, slot)` (`hash(...) & 0x7FFFFFFF`, never
  0; `level_seed` export, default `0x5EED15`; `entry` is `SpawnEntryResource.seed_index` when ≥ 0, see *Difficulty variants*) on a `Brain` child that has an `rng_seed` and on the
  node itself if it has one (`stamp_seed()`); a node that spawns brained members forwards
  `WaveManager.member_seed(its seed, member index)` (`TurretGroup.rng_seed` does since t5; 0 =
  writes nothing, the Open Space / hub behaviour). Emits `enemy_spawned(enemy, wave_index)` for `ScoreTracker`, and — when the
  descriptor carries a `route` — gives the ship a `RouteFollower`. It also expands
  `FormationResource`s into per-slot spawns.
- **`WaveBuilder`** is a fluent authoring DSL (`b.fighter().route(b.straight_route(...))
  .delay(...)` …). It builds `SpawnEntryResource` / `WaveResource`
  objects and centralizes the enemy scene-path constants. `straight_route()` and
  formation helpers (`v_`, `w_`, `wedge_`, `line_`, `diagonal_`, `cluster_`) live here — a formation is a *spawn layout* only; an AI enemy takes its squad role from `SquadController` once it is alive (the `w_` shape is Ph3's `WFormation`).
- **The old path mover is gone (Phase 15 t23).** `EnemyPathMover`, `MovementResource` and its eight subclasses, `SpawnEntryResource.movement` / `exit_mode` / `exit_time` / `look_*`, `WaveBuilder.move()` / `free_after()` / `look_*()` / `shoot_*()` and the movement builders, `ArenaCamera.enemy_cull_rect()` / `EnemyWorld.cull_rect()` and level 2 were deleted; a `RouteFollower` is the only writer of a route ship's motion. Gate `tests/integration/test_no_rails.gd` keeps the names out and `WORLD_SCALE` out of movement code.
- **Squads from spawns.** `WaveBuilder.SpawnConfig.squad(id: StringName)` stamps a
  `SpawnEntryResource.squad_id`; a `formation()` is automatically one squad, and loose entries in
  one `b.wave()` that share a `squad()` id form one squad (squads stay per family — see [enemy roster](../../enemy-roster.md)). This
  only matters to a brain-driven ship: level 1 sets no squad ids, and its ships fly routes with their brains suspended. A loose
  entry with no id gets a squad of one. `WaveManager` never stores a `SquadController` object in
  its own spawn dicts, only a `"<wave index>:<id-or-slot-index>"` **key** string; `_spawn_ship()`
  resolves that key against its own `_squads: Dictionary` of key → `WeakRef(SquadController)` —
  reusing a live board or building a new one — and, for an entity with a duck-typed `squad`
  property, sets it **before** `add_child()` (the same window `on_spawned` uses), so a squad is
  readable from the entity's own `_ready()`. `_squads` is cleared in `load_section()`. Because
  `WaveManager` keeps only weak references, a squad whose members have all died is released even
  mid-section — a delayed spawn whose squad mates already died gets a fresh board rather than an
  empty one. See [global.md](global.md) → *SquadController*.
- **`BaseEnemy`** is the shared enemy root: it owns `Health` + `HurtBox`, a contact hitbox,
  hit-flash/explosion effects, and emits `died` on death (setting `was_killed`). The death
  branch runs once (`_death_run`): `Health` re-emits on a second lethal hit in the same frame, and
  that call returns at once, so one death, one wreck roll, one payout. A subclass that works at
  0 HP ahead of `super` asks the latch first (`SalvageDrone`). Scoring
  fields (`score_value`, `counts_toward_wave_clear`, `counts_as_escape`) are pulled from
  the subclass's `ShipConfig` resource. Each concrete enemy lives in its own folder under
  `assault/scenes/enemies/<type>/` with a `*_config.tres` and (often) bespoke AI states.
  **Contact damage is the one stat the base scene does not wire up for you:** every ramming `BaseEnemy`
  subclass's `.tscn` authors a `ContactHitBox` node with `damage = 20` (structures and the Salvage and Bonus drones have none), which knows nothing about
  the subclass's own `.tres`, so a subclass wanting its configured `collision_damage` must
  re-apply it in `_ready()` off `contact_hit_box` (`heavy_gunship.gd`, `bomber.gd`,
  `fighter.gd`, `ram_corvette.gd` (which also swaps to `exposed_collision_damage` once its plates are gone), `space_fortress.gd`) or author a different default
  directly on its own scene node (`razor_drone.tscn`, `swarm_drone.tscn` — 30, still
  re-applied from config where one exists). Forgetting leaves the `.tres` value dead with no
  symptom; `tests/integration/test_enemy_contact_damage.gd` asserts it for the whole roster.
  *When* that hitbox is live is the enemy's `contact_profile` (`ContactProfile`, resolved like
  `defense_profile`): every legacy enemy gets the default COLLISION (always live, hitbox untouched);
  RAMMING and EXPLOSIVE arm it only in a committed state, and `suspend_ai()` arms it for a route ship — see
  [global.md](global.md) → ContactProfile.
  The hitbox's *geometry* is handled for you: every `ContactHitBox` node's `CollisionShape2D`
  references the same `SubResource` shape id as the body's and copies its `scale`, so a scaled
  body gets a correctly sized ram box for free — see `global.md`'s Hurtbox/Hitbox section for the
  authoring pattern. `tests/integration/test_contact_hitbox_geometry.gd` asserts that for every
  entity that has one.

  The *incoming* side has its own invariant: an enemy's `HurtBox` must **cover** the body
  `CollisionShape2D` the player collides with, swept over the whole roster by
  `tests/integration/test_enemy_hurtbox_geometry.gd`. Armour is a damage *rule* on a full-size
  hurtbox (deflect, flash, report 0), never a missing hurtbox — a shrunken one leaves visible hull
  that swallows shots and reports nothing, which reads as a broken gun rather than as armour. The
  space station (retired in Phase 11 t11) was the worked example and the reason the file exists; its boss today is the Space
  Fortress, whose hull hurtbox covers the body and every part (see [ENEMY.md](../../../assault/scenes/enemies/space_fortress/ENEMY.md)),
  and the file still fails the rejected "narrow the boss hurtbox to its core" proposal, re-expressed on the fortress.

  A third sweep polices the **art** rather than the collision shapes:
  `tests/integration/test_entity_sprite_transparency.gd` fails any texture an entity draws over
  the game world that is 90%+ fully opaque, because a painted-in background renders as a card that
  cuts a hard rectangle out of the starfield. The retired space station's `station_core.png` shipped that way at 100% and
  survived two cycles, since nothing in the gate renders a scene. Recovery for art that is already
  correct in angle and palette is `./scripts/strip-sprite-bg.sh` (border flood fill) rather than a
  regeneration.

  A fourth polices **readability and size** (Phase 17): `tests/integration/test_sprite_readability.gd`.
  Enemy hulls, rockets and mines must keep ≥ 60 % of their outline readable against the hub's background
  and against the clouds, and each hull's longest drawn side must lie in its class (player 64 px; swarm
  24–36 up to boss 320–512). There is no list of exceptions. A too-dark sprite is fixed in place with `./scripts/rim-sprite.sh` (recolours dark outline
  pixels only, alpha untouched; `--ordnance` for rockets), with the numbers in `scripts/lib/sprite_edge.gd`.

### The level clock (Phase 15 t5)

Level time advances **only on physics ticks**, so the same level spawns every ship, lights every laser and ends every section
on the same tick at any frame rate (task plan `docs/plans/cmxw5vw3h002bpk2xtgdc2ddr/3-plan.md`, epic plan §2.6). One rule
everywhere: a clock edge is reached when what is left is `<= 1e-6` (wave triggers, DURATION ends, the director schedule,
delayed spawns, waits, the ray).
- **`WaveManager.advance(delta)`** from `_physics_process` (no `_process`: an idle frame advances nothing). A `.delay()` or a
  formation slot's stagger is a **pending list** (`{ time_left, spawn }`, counted down first each tick, due ones spawn in
  trigger order), not a `SceneTreeTimer`; its wait is the delay less the trigger tick's overshoot, so it lands on the first
  tick at which section time reaches trigger + delay. **`load_section()` keeps the pending list**, so a spawn pending across a
  section boundary still appears on its tick; `pending_count()` reports it. Physics processing stays on after the last wave.
- **`LevelDirector`**: DURATION sections advance from `_physics_process`; every wait (`_wait_for_child_exit_or_timeout()`,
  `_wait_seconds()`, the ENEMIES_CLEARED timeout) counts summed physics delta and is driven by `_wait_tick`, which is emitted
  from a handler on **`get_tree().physics_frame`** (only while the director `can_process()`; the `_cancelled` / `_exit_tree()`
  seam is unchanged) — a tree signal, not the director's own `_physics_process`, which `_advance()` switches off for
  WAVES_COMPLETE / ENEMIES_CLEARED sections. **The ENEMIES_CLEARED wait also waits for `pending_count() == 0`**, so a delayed
  spawn still pending while the container is momentarily empty no longer ends the section early; on the timeout the container is
  freed and the pending list is kept (a still-pending spawn appears on its tick, in the next section).
- **`Level1Director`** drains its column / bonus-drone / skill-challenge schedule from `_physics_process` and returns early while
  `get_tree().paused` (it stays `PROCESS_MODE_ALWAYS`). After a DURATION boundary its clock runs one tick ahead of the
  `WaveManager`'s (deterministic; the events themselves are the layout's `LayoutEvent`s).
- **`LaserRay.physics_clock`** (see Hazards): level lasers count every phase on physics; **level lasers hit only the player**.
- **A new script that spawns ships with brains must seed them and be listed in `SEEDED` in `test_assault_determinism.gd`, or in
  `EXEMPT` with a reason.** It seeds each ship before its `add_child()` (`WaveManager.stamp_seed()` with `member_seed()`, see *Wave /
  spawn system*). The sweep counts a script that instantiates a scene and adds it to an enemy or escort container.
- Gate: `tests/integration/test_level_clock.gd`.
- Gate: `tests/integration/test_assault_determinism.gd` hashes every live enemy (scene file, position to 0.01 px, rotation to
  1e-4 rad, turret mounts), asteroid and enemy round on each physics tick. These runs are equal: deep_space 0–12 s at 16× and 8×,
  `tests/fixtures/layout/determinism_boundary_layout.tscn` (a section boundary and a seeded asteroid split) at 4× and 16×, and 6 s
  with camera shake against the same 6 s without. A changed player track inside the camera deadzone gives a different hash. Two
  source sweeps: no random number in `*_route_actions.gd`, `routes/` or `assault/layout/`, and the `SEEDED` / `EXEMPT` lists above.

### Enemy routes — the drawn-path data and its math (Phase 15 t2)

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

### Flying a route — `AssaultFrame` and `RouteFollower` (Phase 15 t3)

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

### Cues and route actions — `RouteActions` (Phase 15 t4)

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

### Route spawning — `WaveManager`, `SpawnEntryResource`, `WaveBuilder` (Phase 15 t6)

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

### Asteroids, allies and the Bonus Drone on routes (Phase 15 t10)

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

### Levels are layouts — how to draw one (Phase 15 close)

An Assault level is a scene the owner draws; the sub-sections below (*Level layouts*, *Layout lint*, *The timeline dock*) are the reference.
Every enemy ship a layout spawns, bosses apart, flies its drawn route with its brain suspended (*Flying a route*) and acts only
through cues (*Cues and route actions*).

1. **Open** `assault/scenes/levels/edelia/1/level_1_layout.tscn` (or a new `AssaultLayout` scene) and enable the *Assault Timeline* dock (`addons/assault_layout/`).
2. **Sections and waves:** an `AssaultLayout` holds `LayoutSection`s (end condition DURATION / WAVES_COMPLETE / ENEMIES_CLEARED); a `LayoutWave` has a trigger time; waves fire in child order.
3. **Spawns:** a `LayoutSpawn` (a `Path2D`) is one ship; its curve is the route in view pixels (1280 x 720 frame, +y down). Start from a ready-made `assault/layout/templates/<family>_<shape>_<edge>.tres` placed with `LayoutTimelineModel.place()`; do not hand-type a point 0 off its edge.
4. **Stops and cues:** `RouteStopMarker` pauses the ship; `RouteCueMarker` makes it act (`action` dropdown from `RouteActions.describe_scene()`). A launched route is a `RouteLaunchPath` child. Moving actions hang on a hold-0 stop, never on a time cue. A Bomber drop needs its `bay` cue first (*Cues and route actions*).
5. **Events:** `LayoutEvent` (laser columns, the opening `LASER_WALL`, bonus drones, skill challenges). Bosses and structures use `LayoutMotion.OWN` and only those on lint L7's allowlist.
6. **Check:** the dock shows `LayoutLint` issues; the gate (`test_layout_lint.gd`) fails on any ERROR (L9 crossings and L12 only warn). Density and boss-tail ceilings live in the layout's `LayoutBudget`.
7. **Clock:** everything runs on physics ticks, ships use no RNG, so the same level and player track give the same result at any frame rate (`test_assault_determinism.gd`).

**Never seen by a person:** the dock, the editor drawings and every default route were checked only headless; nobody has watched them in an editor or played them.

### Level layouts — `assault/layout/` and `LayoutCompiler` (Phase 15 t7)

A level's waves are a scene the owner edits in Godot (plan §2.8). Every script under `assault/layout/` is `@tool`; nothing in it runs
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
- `@tool` was added to `FormationResource` and its six subclasses and to `EnemyRoute`, `RouteStop`, `RouteCue`, `RouteTimeline`,
  `RouteSample` (the editor calls their methods). Gate `tests/integration/test_layout_compiler.gd` (fixture
  `tests/helpers/fixture_layout.tscn`).

### Difficulty variants of a layout and the mission difficulty (Phase 16 t10a)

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
- `LayoutLint` checks any level (t10b, → *Layout lint*, **Per difficulty**), and the editor previews any level (t11, →
  *The timeline dock*, **Previewing a difficulty**).
- Gates: the mask rows of `test_layout_compiler.gd`, `tests/integration/test_difficulty_layouts.gd` (seeds, stamp, turret group,
  director) and the Easy rows of `test_assault_determinism.gd`, on `tests/fixtures/layout/difficulty_variant_layout.tscn`.

**Level 1's variants (Phase 16 t12, Phase 20 t13; judgement, not play-tested).** In `level_1_layout.tscn`; Normal flies what it flew before.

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

### Layout lint — `LayoutLint`, `LintIssue`, `LayoutBudget` (Phase 15 t8)

`LayoutLint.check(layout, difficulty := NORMAL) -> Array[LintIssue]` (`assault/layout/layout_lint.gd`, static, pure, off-tree safe,
`@tool`) checks a layout by rules; the gate fails on an ERROR (`test_layout_lint.gd` sweeps every `*_layout.tscn` under `assault/` at
all four difficulties) and the editor dock (t9) shows both severities. `LintIssue` (`lint_issue.gd`): `severity` (`LintIssue.Severity { ERROR, WARNING }`, append-only), `rule`,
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

| Rule | Severity | Check |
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

**Per difficulty (Phase 16 t10b).** L1-L13 and L15 judge what the compiler emits at `difficulty`: a masked-off spawn, cue or event does not
exist there (L11 fails a `partner` / `target` param whose spawn is masked out at that level; L13 skips a masked-off wall). L10 reads the
**same** `LayoutBudget` at every difficulty, so a Very Hard addition must fit under the level's ceilings. Waves are never dropped, so
L8's and L12's last trigger is unchanged.

**L9's pre-reject (Phase 15 t20a, bit-identical):** per copy, `route_reach(route)` is a box holding every position the timeline can
sample (the box of the curve's points and absolute handles, grown by max(1, s / 8 + 0.5) px, s = max(`bake_interval`, 3 x the longest
control-polygon leg / 1024): the Catmull-Rom overshoot of `sample_baked(offset, true)` over `Curve2D`'s at most 10-deep bisection);
a strip that meets neither that box swept by the hull nor the box itself is skipped; L6 and L9 sample through
`RouteTimeline.position_at(t)` (`sample(t).position` by the same arithmetic, no heading, no `RouteSample`; pinned bit for bit by
`tests/unit/test_route_timeline_position_at.gd`). A differential run (old / new lint over level 1 and every fixture layout) gave
identical issues; level 1's lint fell from about 1.07 s to 0.40 s.

**One timeline per route (Phase 16 t10b, bit-identical):** the `RouteTimeline` L1 builds for a spawn is reused by L4-L6 and by every
copy flying that very route (it is immutable once built). A differential run over level 1 and three fixtures at all four
difficulties gave identical issues; level 1's lint fell from about 0.40 s to 0.30 s.

**Known gap:** no ERROR checks that a ship of a `DURATION` section, its ordnance included, is gone before the next
`ENEMIES_CLEARED` section's last trigger. L8 judges only the copies of the `ENEMIES_CLEARED` section itself, and L12 only warns
that a ship is still on its route after its own section's duration.

**Not modelled:** the player's EMP Blast holds a route ship up to 5 s, so L8 / L10 are exact only for a player who never fires it;
L10 does not count OWN spawns (a turret group's members, a jammer) or ships a launcher sends out; formation slots after the first
share their name at runtime and are skipped by L11.

**`LayoutBudget`** (`layout_budget.gd`, `@tool`, flat): `max_route_seconds`, `edge_margin`, `min_exit_speed`, `fire_margin`,
`sweep_step`, `own_allowlist` (SpaceFortress, Dreadnought, TurretGroup, LaserFence, JammingStructure (+ its variants),
DefenseTurret (+ `heavy_emplacement.tscn`), LaserRay), `cleared_own_allowlist`, `class_groups` (fighters, drones, specialists, heavies),
`peak`; `group_of(classes)`, `ceiling(section, group)`. **Level 1's** is `assault/scenes/levels/edelia/1/level_1_budget.tres`:

| Group | Source (frozen legacy peak) | deep_space | planet_approach | cloud_descent | x |
|---|---|---|---|---|---|
| fighters | `test_level1_fighter_spawns.gd::_LEGACY_PEAK_FIGHTERS` *(retired in Phase 15 t20b)* | 10 | 10 | 8 | 2.0 |
| specialists | `test_level1_specialist_spawns.gd::_LEGACY_PEAK_SPECIALISTS` *(retired in Phase 15 t20b)* | 5 | 3 | 4 | 2.5 |
| drones | `test_level1_drone_spawns.gd::_EXPECTED_LEGACY_PEAKS` *(retired in Phase 15 t20b)* | 14 | 6 | 5 | 2.5 |
| heavies | `test_level1_heavy_spawns.gd::_LEGACY_PEAK_HEAVIES` *(retired in Phase 15 t20b)* (+ the planet_approach carrier, `EXPECTED_PH10_CARRIER`) | 1 | 1 | 3 | 1.0 |

`asteroid_belt` and `station_assault` are listed empty (every group 0). Gate `tests/integration/test_layout_lint.gd` (clean fixture
`tests/helpers/fixture_lint_clean_layout.tscn`; its sweep also fails if it does not find `level_1_layout.tscn`).


### The timeline dock — `LayoutTimelineModel` and `addons/assault_layout/` (Phase 15 t9)

An editor bottom panel, **Assault Timeline** (`addons/assault_layout/`: `plugin.cfg`, `plugin.gd`, `timeline_dock.gd` (widgets built in code, the dock made with `.new()`: t4's sweep keeps `.instantiate(` out of editor-side code), enabled in
`project.godot` `[editor_plugins]`), active when the edited scene's root is an `AssaultLayout`: a section picker (`preview_section`), a
clock slider bound to `preview_time` with play / pause at 0.25x / 1x / 4x, the waves sorted by trigger (click selects and jumps; a spin
box edits the trigger), "add wave at current time", "add spawn from template" (template picker over `assault/layout/templates/*.tres`
`EnemyRoute`s, plus an enemy-scene picker), "mirror selected spawn", "add stop at nearest point" (Godot's path editor
does not expose its selected point, so the interior curve point nearest the ship at the clock's time), "add cue at current time", the
ships alive now, and the `LayoutLint` list (click selects the node). Every edit is one undo action in the **scene's** history
(`create_action(name, UndoRedo.MERGE_DISABLE, layout)`; the plugin as first object without that context lands in the global history and
prints "UndoRedo history mismatch"); views rebuild once per frame after any undo / redo version change. The plugin scripts have no
`class_name` and no logic.

**Previewing a difficulty (Phase 16 t11).** A dropdown in the dock (Easy / Normal / Hard / Very Hard, Normal when the dock opens)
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
`sorted_index()`, `add_spawn(wave, template, enemy, at)`, static `place(template, p)` (§2.20's placement rule: edge from p, RIGHT and a
right-half TOP / BOTTOM mirror first, slide clamped to `slide_range`, point 0 = p), `mirror(spawn)`, `add_stop(spawn, point)` (appended,
so every cue's `stop` index keeps its stop), `point_near()`, `add_cue(spawn, t, action)` (stop-relative inside a hold), static
`attach()` / `detach()` (the undo methods; owners re-set on the whole subtree), `lint()`, `node_for(issue)`, static `templates(dir)`.
**Route templates (Phase 15 t19, plan §2.20)** are the ready-made paths the dock's "add spawn from template" and the level-1 converter start from:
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

### Enemy AI in Assault — the `ArenaCamera` provider and the corridor constraint

Level 1's ships fly authored routes with their brains suspended and act only on cues (*Flying a route* above). Everything
this section says a **brain** does in Assault (corridor, lanes, engagement budget, exit) applies only to a brain-driven
ship: the Space Fortress's hangar drones, and any ship spawned without a route.

The mode-neutral enemy AI stack (`global/enemy_ai/`, see [global.md](global.md) → *Enemy AI*)
knows nothing about Assault by name. It finds the mode by duck type, through one group:
`ArenaCamera` (`systems/arena_camera.gd`) joins `&"assault_arena"` in `_ready()`, **before** its
early return for a missing `Level1Background` sibling — a bare `ArenaCamera` (e.g. in a test) is
still a provider. It answers three methods, each with an `EnemyWorld.has_*` companion so "no
provider" and "a legitimately empty `Rect2()`" are never confused:

- **`projectile_world_rect()`** — the corridor's visible rect grown by 64 px: x −164…1444, y
  −444…1164. Consumed by `ProjectileLifetime` (above).
- **`enemy_movement_constraint()`** — a fresh `AssaultCorridorConstraint` instance per call (a
  constraint holds a per-enemy "entered" latch, so `EnemyMover.AUTO` must get its own).
- **`enemy_view_rect()`** (Phase 5, t4) — what the camera shows *right now*, **shake excluded since Phase 15 t3**: centre
  `global_position + follow_offset()` (`offset` minus the `_applied_shake` the camera added on its last follow tick; bit-identical to
  `offset` with no shake, so a hand-set `offset` still pans it), size
  `viewport size / zoom` (never `get_screen_center_position()`, which the pan limits distort). Read through
  `EnemyWorld.has_view_rect(tree)` / `EnemyWorld.view_rect(tree)` (see [global.md](./global.md)). The corridor rect is the whole
  1480 × 1480 pan range and does not stop a support from hiding above the screen; the Support Ship clamps into this one.

**`AssaultCorridorConstraint`** (`systems/assault_corridor_constraint.gd`, extends
`global/enemy_ai/movement_constraint.gd`'s identity `MovementConstraint`) is the velocity filter
between an `EnemyMover`'s desired velocity and its one `move_and_slide()`. It works **per axis**
against the corridor's `visible` rect (the same 1480×1480 square `ArenaCamera` frames, derived
from its own `SCREEN_W`/`SCREEN_H`/`H_LIMIT`/`V_LIMIT` constants — never duplicated):

| Band | Rule |
|---|---|
| Not yet entered (an axis outside `visible`) | Outward velocity discarded; inward speed floored at `entry_speed` (60 px/s). Every Assault spawn starts above the screen, so a fresh enemy is governed by this rule alone until both axes are inside. |
| Soft band (0–120 px past `visible`) | Outward component kept, reduced by `edge_pressure · d / soft_band` (200 px/s at the outer edge). |
| Outer band (120–450 px) | Full `edge_pressure`; the outward component itself scales linearly to 0 at `hard_band` (450 px). |
| Past `hard_band` | Outward component removed entirely, full `edge_pressure` applied — "forced to re-enter" (IDEAS §34). |

The `entered` latch is permanent once set: an enemy that has been inside `visible` at least once
never re-triggers the not-yet-entered rule. The tangential axis (already inside `visible`) is
always passed through untouched, so a corridor-constrained orbit or strafe is not damped on its
free axis.

**The Razor Drone was Phase 1's proof consumer for the stack (as the Drone Interceptor, with
`constraint_mode = NONE`), and since Phase 2 t10 it runs with the corridor on (`constraint_mode =
AUTO`)** — see [razor_drone/ENEMY.md](../../../assault/scenes/enemies/razor_drone/ENEMY.md). Its
`RazorDroneBrain` orbits, reverses, feints and dashes under an `EngagementBudget` (9 s). In Assault it
clamps its orbit centre into `inner_rect()` and attacks only from a 30°–75° side lane. It has a RAMMING
`ContactProfile` (armed only in DASH), a `StateLight` (white only for a real dash, never a feint), and a post-miss
pulse through a brain-driven `AttackController.fire_now()`. Its behaviour spec is
`tests/integration/test_razor_drone.gd`, mostly dual-mode. The fixture's and the Razor's cross-mode
cases are in `tests/integration/test_enemy_dual_mode.gd`, built on `tests/helpers/enemy_ai_harness.gd`;
the corridor's contract tests are `tests/unit/test_assault_corridor_constraint.gd`. In Assault the
`EngagementBudget` being active also skips the Open Space hub idle below — the level has already
decided the fight is on, so the brain starts straight in ENTER.

**The same brain patrols its own `patrol_anchor` in Open Space until it notices the player** —
`AnchorIdle` (`global/enemy_ai/anchor_idle.gd`) decides IDLE / NOTICING / (orbit-and-dash) /
RETURNING; the idle ring itself drifts, brakes, reverses and takes short boosts (`IDLE_ORBIT` /
`IDLE_BRAKE` / `IDLE_REVERSE` / `IDLE_BOOST`), and NOTICING hands over to combat from the drone's
current velocity, with no `halt()` or `boost()`. See razor_drone/ENEMY.md's "Hub idle" section for
the exact radii and timings.

**The Swarm Drone is the first Phase 2 enemy on the stack with the corridor on (`constraint_mode =
AUTO`)** — see [swarm_drone/ENEMY.md](../../../assault/scenes/enemies/swarm_drone/ENEMY.md). Its
`SwarmDroneBrain` runs the solo ram cycle (corkscrew → spiral → wind-up → burst → curved overshoot →
one more pass) under an `EngagementBudget`, with an EXPLOSIVE `ContactProfile` and a `StateLight`;
its behaviour spec runs in both harnesses in `tests/integration/test_swarm_drone.gd`. In Assault the
`EngagementBudget` being active is also what skips the Open Space hub idle below — the level has
already decided the fight is on, so the brain starts straight in APPROACH.

**A Carrier's drones screen it first (Phase 19 §2.15, Open Space only).** `CarrierHangars._on_launched()` calls `SwarmDroneBrain.guard(host,
CarrierConfig.guard_seconds)` (6 s; 3 / 6 / 7 / 8 by difficulty) on each launched drone while `Carrier.guard_wanted()` (SCREEN, alive, not on a route, missile bank not armed); in
`Phase.GUARD` it holds the line between the Carrier and the player, its place from `Carrier.guard_index(child)`. See swarm_drone/ENEMY.md → *Screening
its Carrier*.

**The same brain patrols its `patrol_anchor` in Open Space when nobody has engaged it** — `AnchorIdle`
(`global/enemy_ai/anchor_idle.gd`) decides IDLE / NOTICING / (attack-cycle) / RETURNING; a whole
`SquadController` squad wakes together the tick after any one member perceives the player
(`squad.set_engaged` / `is_engaged` / `hold_combat`) and returns together once none of them are
engaged. See swarm_drone/ENEMY.md's "Hub idle" section for the exact radii and timings.

**The Sniper, Bomber and Ram Corvette patrol the same way (Phase 4, t19)** — same `AnchorIdle`, same `start_engaged`
test seam, radii 700/1300, 650/1700 and 600/1300, each `lose_radius` above the distance its own cycle opens
(asserted from config fields). `RETURNING` never interrupts the sniper's DECOY/AIM/LOCK, the bomber's RUN or the
ram's WIND_UP/CHARGE. See each enemy's ENEMY.md "Hub idle" section.

**The Sniper, Bomber and Ram Corvette are the Phase 4 specialists** — see
[sniper/ENEMY.md](../../../assault/scenes/enemies/sniper/ENEMY.md),
[bomber/ENEMY.md](../../../assault/scenes/enemies/bomber/ENEMY.md) and
[ram_corvette/ENEMY.md](../../../assault/scenes/enemies/ram_corvette/ENEMY.md). Each is a brain + flat config like the
Phase 3 shooters, and each adds one battlefield mechanic: the Sniper relocates to a fresh firing angle, holds dead still
through its aim and lock, fires a rail round and breaks away (it holds fire when `LineOfSight` finds a rock in the way);
the Bomber lays persistent `EnemyOrdnance` across the player's predicted track; the Ram Corvette wears three
`ArmorPlate`s that only rockets (or a Sniper Shot) break, then charges at the predicted point. A **brain-driven** specialist
in Assault gets **one attack per life** (`engage_seconds`: sniper 9.0, ram 4.0, bomber 8.0). **Level 1's snipers, rams and
bombers are route spawns** in `level_1_layout.tscn`: they act only on their cues (`rail_shot`, `charge`, `bay` / `mines` /
`gravity_bomb`) and leave by the route's end rule. **A Bomber must never spawn in an `ENEMIES_CLEARED` section** — its
persisted ordnance would hold the section open (layout lint L8 `clears_in_time`).

**Level 1's Missile Corvettes and Support Ships.** Three corvettes (deep_space 12.0 s, planet_approach 40.0 s and 85.0 s),
each with one `salvo` cue, and two Support Ships (with deep_space's 26.0 s ram pair and planet_approach's 28.0 s ram
triple), each with a `ward` cue on the first ram. All are route spawns in DURATION sections, held to the specialist
density ceiling by layout lint L10. **Neither may spawn in an `ENEMIES_CLEARED` section**: a corvette's persistent rockets
would hold it open (L8).

**The Missile Corvette (Phase 5, t7 shell, t8 fight, t9 art)** — see [missile_corvette/ENEMY.md](../../../assault/scenes/enemies/missile_corvette/ENEMY.md).
A brain + flat-config enemy (`MissileCorvetteBrain`, `MissileCorvetteConfig`) that closes to its held range (460 px in Assault), circles the
player on a broad reversing arc, and, only with the player inside its 45° nose cone, telegraphs (0.7 s) and fires a predicted salvo of
`EnemyRocket`s from four persistent pools (`MissileCorvette.fire(kind, aim_point)`). A started telegraph or salvo is never cut off by the
Assault budget (it defers, bounded by `attack_window()`), and `accepts_tow()` is false in both. Rockets are documented under
*Projectiles & bullet pool* below and in [enemy-roster.md](../../enemy-roster.md).

**The Support Ship (Phase 5, t10 shell, t11 ward, t12 repair and shield, t13 escort)** — see [support_ship/ENEMY.md](../../../assault/scenes/enemies/support_ship/ENEMY.md). An
unarmed brain + flat-config enemy (`SupportShipBrain`, `SupportShipConfig`, contact profile NONE, `can_be_repaired()` false) with a
folded `Projector` and a hidden world-space `Tether`. It picks a ward (the highest-threat AI-driven combatant worth >= 20, claimed
so two supports never share one), re-picks the next tick when the ward dies or stops being AI-driven, shadows it on a soft anchor behind it with
jink and break-contact evasion, and in Assault is clamped into `EnemyWorld.view_rect()` and supports only while on screen
(`is_supporting()`); it leaves on its Assault budget, or after `no_ward_grace` in view with no ward. It repairs its ward in pulses, projects a cyan `ProjectedShield` arc (only along a clear line: a rock or wreck stops the pulses at once and, past `shield_sight_grace` 0.5 s, the shield), and when the ward falls to 35 % HP escorts it (ESCORT: a tow away from the player that a telegraphing ward refuses, interposing, a 360° bubble).


**The Fighter and the Gatling Interceptor are the Phase 3 AI shooters** — see
[fighter/ENEMY.md](../../../assault/scenes/enemies/fighter/ENEMY.md) and
[gatling_interceptor/ENEMY.md](../../../assault/scenes/enemies/gatling_interceptor/ENEMY.md). The Fighter
(`FighterBrain`, formerly the Light Assault Ship) flies Dubins-planned attack runs — lead-in, pass at a set lane,
wide turn, reposition, second pass — and picks an aimed Pulse burst or a forward Scatter burst by distance; the Gatling
(`GatlingInterceptorBrain`, formerly the Interceptor) holds a side-on flank and fires one pressure window at a time
(spin-up, an 8–12 round Gatling Stream aimed at the player's predicted point, a pause, a swing to the other flank),
two of them converging their streams from one side. Both run in both harnesses (`test_fighter.gd`,
`test_gatling_interceptor.gd`, `test_enemy_dual_mode.gd`) and both fight as `SquadController` squads when brain-driven.
**Level 1's fighters and Gatlings fly drawn routes** with their brains suspended: they fire only on cues
(`aimed_burst` / `forward_burst` / `stream`, `FighterRouteActions` / `GatlingRouteActions`) and leave by the route's end
rule. The Space Fortress's shield-bay fighter and Gatling escorts fly the bays' authored routes too. Corridor and
`EngagementBudget` behaviour applies only to a brain-driven one (Open Space has no corridor or budget): in Assault a
Fighter's flank lanes then flip behind the player near the corridor top, and a Gatling's first side is the half opposite
the player.
Since Phase 6 t14 a solo Fighter or a squad LEAD can open with a **`COVER` phase**. On APPROACH's first tick it claims
a wreck on its way in and waits on the wreck's far side from the player, out of sight. It then swoops straight into its
pass: a solo breaches, a LEAD slides onto its station. It only hides where it can do that (the swoop rule), so Assault
cover is rare and mostly a hub behaviour. See [fighter/ENEMY.md](../../../assault/scenes/enemies/fighter/ENEMY.md)
§Cover.

### Projectiles & bullet pool

Source: `assault/scenes/projectiles/`. Pooling: `global/components/bullet_pool.gd`
(see [BULLET_POOL.md](../../BULLET_POOL.md)).

- `bullets/bullet.gd` — the player bullet (`Area2D`). Moves forward, optionally
  inherits the shooter's forward velocity, supports **pierce** (limited, with per-hit
  damage decay) and **sniper unlimited-pierce** (passes through regular enemies, stops on
  asteroids/ram-ships). Uses `HitBox`/`HurtBox` from `global/`.

  **The player's bullets are not pooled.** `WeaponBehavior._launch()` spawns them and calls
  `Bullet.free_when_offscreen()`, so each one owns its own lifetime and frees itself at the
  viewport edge. The same scene *is* pooled by `AllyFighter`, which is why that free is opt-in
  rather than built into `bullet.gd` — see `free_when_offscreen()`'s comment and
  [BULLET_POOL.md](../../BULLET_POOL.md) ("the pool is smart, bullets are dumb").

  **A default bullet stops on the first hit that deals damage.** `expired` is emitted on that hit, at the range cap and
  when the bullet leaves the screen. A pool recycles the bullet on it; `_launch()` connects it to `queue_free`. A
  **deflected** hit does not emit it: `bullet.gd::_hit_is_deflected()` asks `ArmorQuery.deflects()`, and the bullet
  flies on at full damage with no pierce charge spent ([global.md](global.md) → *Armour that deflects bullets*). That is
  what lets a shot cross an armoured hull to a part behind it. A hit an enemy shield absorbs does use up the bullet
  ([global.md](global.md) → *Enemy shields*). `PierceModule` raises the number of damaging hits a bullet survives
  (`Bullet.MAX_PIERCE`).

  **Player and enemy projectiles despawn on different boundaries, deliberately.** Player bullets
  use `VisibleOnScreenNotifier2D` (the *viewport* edge); `EnemyBullet` carries a
  `ProjectileLifetime` child (`global/components/projectile_lifetime.gd` — see
  [global.md](global.md)) with world-space rules instead: `max_time = 18 s`, `max_distance = 2400
  px` from where it armed, and — when an `ArenaCamera` provider is in the tree — the corridor's
  `projectile_world_rect()` (x −164…1444, y −444…1164, reproducing the old hardcoded arena-bounds
  check exactly). The player's weapons are also mounted in Open Space (`player_ship.tscn`), which
  has no `ArenaCamera` and a different world extent, so hardcoding the assault arena's bounds into
  them would be wrong in one of the two modes; `ProjectileLifetime`'s `max_time`/`max_distance`
  rules are what govern an enemy bullet fired in Open Space, with no rect at all. The cost is that
  a shot fired at an enemy that is in the arena but above the visible top now despawns; that band
  is off-screen and unaimable, so it is accepted. The Sniper's rail round
  (`enemy_bullet/rounds/rail_round.tscn`, pooled in the sniper's `RailPool`) carries its own
  `ProjectileLifetime` (4 s / 2400 px) and joins the per-round sweep through `SniperConfig.rail_speed`
  (the AI shot and the route's `rail_shot` fire at the same speed; the rail fallback was deleted in Phase 15 t13). Each AI rail shot also leaves a `RailTrail` (`enemy_bullet/rounds/rail_trail.gd`, a
  code-built `Line2D` in the round's container): it follows the round until the round's `expired` (connected
  one-shot, because the pool recycles rather than frees it) or until the round is freed without one (owner death),
  then fades over `trail_fade` on its own clock and frees itself — it owns itself, never the round.

  All of the above is pinned by `tests/integration/test_player_bullet_lifetime.gd` and
  `tests/integration/test_enemy_bullet_lifetime.gd`.
- `enemy_bullet/enemy_bullet.gd` — `EnemyBullet`, the base enemy round.
- `enemy_bullet/rounds/` — **the enemy round family** (Ph3): `pulse_round.tscn`, `scatter_round.tscn`,
  `gatling_stream_round.tscn`, `rail_round.tscn`, `heavy_shell.tscn` and `ring_round.tscn`, each an *inherited scene* of `enemy_bullet.tscn` with no new
  script (so each is a pooled `EnemyBullet` with its own `ProjectileLifetime`), plus `EnemyRounds`
  (`enemy_rounds.gd`: the six `PackedScene` constants and `pool_size_for(max_burst, round_lifetime,
  min_burst_period)`). A shooter picks a round by pointing its `BulletPool.bullet_scene` at one — **one pool per round
  per shooter, a direct child of the enemy root**. `EnemyBullet.reset()` restores the *scene's authored* speed and
  damage (captured in `_ready()`), so a pooled Scatter pellet never comes back with a Pulse's numbers. Stats, looks and
  users are tabled in the [enemy roster](../../enemy-roster.md) → *Enemy Rounds*. The Fighter fires Pulse and Scatter,
  the Gatling fires Gatling Stream, the Heavy Shell is the heavy cannon mounts', the Razor Drone fires Pulse and the Space
  Fortress's core fires Ring. No enemy fires the legacy orange `enemy_bullet.tscn` (Ph17); the racers still do. `test_enemy_bullet_lifetime.gd` sweeps every round: `max_distance` over the
  slowest speed any shooter fires it at (read from config fields, never typed) must fit `max_time`.
- `enemy_ordnance/` — **enemy ordnance** (Ph4): `enemy_ordnance.gd` (`EnemyOrdnance`, an `Area2D` with a `Kind` enum), `gravity_bomb.tscn`, `mine.tscn`, `pursuit_bomb.tscn`, `energy_torpedo.tscn` (Ph12 t4, a second PURSUIT_BOMB scene with 120 damage-unit Health; the named const `ENERGY_TORPEDO`, not in `scene_for()`), and `enemy_ordnance_scenes.gd` (`EnemyOrdnanceScenes`: the scene constants, `scene_for(kind)`, `pool_size_for(kind, cfg)`). Not an `EnemyBullet` and not a `BaseEnemy` (never in `enemies`, no score). `HurtBox` 512/96 + `Health` 1: any player bullet or rocket **defuses** it (a pop, no blast). A `ProximityArea` (mask 128) is polled each tick once armed; set off, it blinks for `warning_time` then detonates via `ContactBlast.spawn` into its parent. Gravity bomb: straight at `launch` speed, 16 s / 1800 px. Mine: ejected for 0.3 s, then stationary, fizzles (no blast) at `mine_life`, 10 s backstop. Pursuit bomb: steers at `turn_rate` for `steer_window`, then freezes its heading and accelerates, 10 s / 2400 px. One accumulated clock, no `Timer`. Pools should set `persist_after_owner_death`. Its speeds are NOT in `_every_shipped_enemy_bullet_speed()`; `test_enemy_bullet_lifetime.gd` has per-kind rows. Behaviour: `tests/integration/test_enemy_ordnance.gd`. The Bomber (`bomber/bomber.gd`, `Bomber.drop()`) takes it from three `persist_after_owner_death` pools; on an Assault route it drops only on a cue (`BomberRouteActions`); otherwise `BomberBrain` flies bombing runs (t10: mine walls placed by distance on an undamped lead, gravity / pursuit bombs on a damped one — `bomber/ENEMY.md`).
- `enemy_rockets/` — **enemy rockets** (Ph5, t5 + t6): `enemy_rocket.gd` (`EnemyRocket`, an `Area2D`, `enum Kind { DUMB, PURSUIT, CLUSTER, WARHEAD, SUBMUNITION }`), `dumb_rocket.tscn`, `pursuit_rocket.tscn`, `cluster_rocket.tscn`, `submunition.tscn`, `delayed_warhead.tscn`, `enemy_rocket_scenes.gd` (`EnemyRocketScenes.scene_for(kind)`, `pool_size_for(kind, cfg)` = `count × ceil(max_time / cfg.salvo_period_min)`). A sibling of `EnemyOrdnance`; never in `enemies`, never scored. **Tuning lives in each scene's exports** (DUMB 140 → 520 px/s, no steering, 16 / 16, blast r 36, 4.0 s / 1800 px; PURSUIT 120 → 440 px/s, 1.6 rad/s for 3.0 s after a 0.35 s boost, `lead_max` 0.8, 18 / 18, blast r 40, 6.0 s / 2400 px). `launch(dir, aim_point, launcher)`: the launcher's `launch_velocity()` component along `dir` is inherited; the impact `HitBox` (layer 32 only, mask 640, `ROCKET`) opens only once the rocket is `rocket_clear_radius() + body_radius + arm_clearance` from the launcher's **current** position. A launcher answering `rockets_pass_through()` true (Heavy Gunship, Carrier; Ph18) is spared for that life through `HitBox.exempt_host`: neither it nor anything under it is hurt or detonates the rocket. The impact hurts enemies, ordnance, Ram plates (an armoured hull lets it through via `ArmorQuery`) and asteroids; the player and allies take only the `ContactBlast` (256). Shoot-down `HurtBox` 512 / mask 96, resolved by the rocket's own `area_entered`: a player bullet or missile and the rocket destroy each other with no blast (another rocket's HitBox and a `CONTACT` HitBox are ignored). PURSUIT steers by lead pursuit (`TargetInfo.intercept`, else `predicted_position(lead_max)`) capped by `Steering.turn_toward`; no player → no turn; after the window the heading freezes. **Round cover (Ph19 §2.5):** the turn (not `aim_point()`) is at `CoverDetour.steer_point()`, one `CoverDetour` per life, so a steering rocket goes round a wreck or asteroid between it and its aim point unless the player is within 90 px of the blocker's edge; launched too close to a big one it still hits, a rocket that has stopped steering (EMP, jammer, window over) flies straight, and DUMB rockets and submunitions still die on cover ([global.md](global.md) → *Enemy AI*). The launchers that mix kinds then send a guided rocket down a blocked line: `RocketBatteryMount.pick_kind()` (only with `pursuit_chance > 0`, so the Dreadnought's fan stays plain) and `MissileCorvetteBrain._roll_kind()`, both through `CoverDetour.shot_is_blocked()`, after the draws; the jammer rule and an ordered kind win. **EMP (Ph9 t5):** a steering rocket (`turn_rate > 0`) is in `SeekingOrdnance.ENEMY_GROUP` from `launch()` to `_mark_done()` / `reset()`; `jam_guidance(source)` (`EmpPulse.TARGET_SEEKERS`) ends its guidance window for that life (it flies straight and keeps its blast). **CLUSTER** (120 → 380 px/s, 0.7 rad/s, 16 / 16, 4.0 s / 1200 px) splits when the player is within `split_distance` 260 px or on the tick that reaches `split_time` 2.0 s: it emits `expired` with no blast and spawns `cluster_count` 4 unpooled, self-freeing **SUBMUNITION**s (520 px/s, 8 / 8, blast r 22, 1.2 s / 600 px) into its own container, fanned over `cluster_fan_deg` 36° about the predicted point, launched with `launcher = null`; shot first, it leaves nothing. **WARHEAD** (100 → 240 px/s, 0.6 rad/s, 12 impact / 30 blast, blast r 110, 7.0 s / 1300 px): after `prox_arm_seconds` 0.6 it polls its `ProximityArea` (r 70, mask 128), stops dead on the first hit, blinks 12 Hz for `warning_time` 0.4 and blasts; (trigger + blast) / warning = 450 ≥ 420. Nose-up (`rotation = heading.angle() + PI / 2`) with a `RocketTrail` and a `Sprite2D` body (t9: `enemy_rocket.png` for DUMB and PURSUIT - the latter tinted violet -, `enemy_cluster_rocket.png`, `enemy_submunition.png`, `enemy_warhead.png` with a code-glow `BlinkLight` sprite that glows dim in flight and blinks 12 Hz while the warhead counts down, all in `assault/assets/sprites/projectiles/`; the only `_draw()` left is the warhead's blast-radius ring); `RocketTrail.offset_behind` is per scene, at the tail of its art. Lifetime expiry is a fizzle (pop, no blast); after a detonation or shoot-down `expired` goes out two physics ticks later (see `_end_after_overlaps()`: an immediate pool recycle re-hit the enemy). Behaviour: `tests/integration/test_enemy_rockets.gd` (fixture launcher `tests/helpers/rocket_launcher_fixture.gd`); lifetime rows in `test_enemy_bullet_lifetime.gd`. The **Missile Corvette** (`enemies/missile_corvette/`, Ph5 t7) fires them from four `persist_after_owner_death` pools (3 / 6 / 3 / 4) via `MissileCorvette.fire(kind, aim_point)`, which sets no rocket field and answers `launch_velocity()` / `rocket_clear_radius()` (40); shell and fight (t8: HOLD_ARC broad arc, 45° launch cone, TELEGRAPH / SALVO with predicted aim points per kind) in `tests/integration/test_missile_corvette.gd` — `missile_corvette/ENEMY.md`. `EnemyRocketScenes.export_of(kind, property, fallback)` reads any rocket scene export without instantiating it (the corvette reads `cruise_speed` for its intercepts). **Difficulty (Ph16 t7):** the launcher tunes `turn_rate` (ceiling 1.76) and `lead_max` to its ship's level between `acquire()` and `launch()` ([global.md](global.md) → *Enemy difficulty*).
- `missiles/` — `homing/` and `warhead/` secondary munitions fired by `RocketState`. The homing rocket (Ph9 t3/t4) expires through a `ProjectileLifetime` (6 s / 2400 px / the Assault world rect, so it flies anywhere in Open Space and still expires in Assault; `tests/integration/test_homing_missile_lifetime.gd`) and implements the seeking-ordnance retarget contract (`SeekingOrdnance`, [global.md](global.md) → *Seeking ordnance*): a hijacked rocket turns slowly back at its target, blasts the player for 18 (never 100), can be shot down or lured into an enemy, and fizzles after 2.5 s. Neither rocket hits another player rocket.
- `hijack_pulse/` — **the Hacker Frigate's control dart** (Ph9 t9): `hijack_pulse.gd` (`HijackPulse`, a `Node2D` with **no collision areas**: it claims by distance) and `hijack_pulse.tscn` (`speed` 900, `claim_radius` 16, a `ProjectileLifetime` 1.6 s / 1400 px / the world rect). `launch(rocket, source)` places it at the source's hull centre; it homes exactly on the rocket and, within 16 px, calls `retarget(player, -1.0, source)` and expires on the same tick (the rocket draws the tether). Pooled by the Hacker's `DartPool`; never self-freed. Its row in `test_enemy_bullet_lifetime.gd` (1400 / 900 = 1.56 s ≤ 1.6 s).
- `piercing_beam/` — the sustained beam projectile for the BEAM weapon behavior.

`BulletPool` (in `global/`) is instantiated by shooters (allies and many enemies — **not** the
player, whose bullets are unpooled) to
recycle bullet instances rather than allocate per shot — see the linked doc for the
pool/`AttackController`/`AttackPattern` flow.

#### Mines and the Mine Layer (Phase 7)

Source: `assault/scenes/projectiles/enemy_ordnance/mines/`, `assault/scenes/enemies/mine_layer/`, `assault/scenes/hazards/minefield/`.
Conventions: [PROJECT.md](../PROJECT.md) → *Mines, minefields and the Mine Layer*.

- **The family.** `EnemyMine extends EnemyOrdnance` (`mines/enemy_mine.gd`), `enum Variant { PROXIMITY, DRIFTING, HOMING, CHAIN, PULSE, EMP }`
  (append-only), `enum Hostility { PLAYER, ALL }`. Scenes `mines/<variant>_mine.tscn`; PROXIMITY is the Bomber's `enemy_ordnance/mine.tscn`
  (its script is `EnemyMine`, `warning_time` 0.25). `EnemyMineScenes` (`mines/enemy_mine_scenes.gd`): `scene_for(variant)` (null for an unbuilt
  variant), `pool_size_for(variant, cfg)` (reads `w_proximity` ... `w_emp` duck-typed) and `export_of(variant, property, fallback, node_path)` (scene
  exports through `PackedScene.get_state()`, no instance). `EnemyOrdnance` keeps the bomb paths and exposes `_reset_props()`, `_move_mine()`,
  `_trigger_seen()` and `_on_detonated()` for the subclass. Shared numbers: trigger 80, arm 0.5 s, warning 0.25 s, blast 48 / damage 30.
- **Variants.**

  | Variant | Scene | What it does | Own numbers |
  |---|---|---|---|
  | PROXIMITY | `enemy_ordnance/mine.tscn` | arms, warns, blasts | the shared ones |
  | DRIFTING | `mines/drifting_mine.tscn` | creeps along a direction; a leash makes a placed one ping-pong | `drift_speed` 35, `drift_max_distance` 1400, `drift_leash` |
  | HOMING | `mines/homing_mine.tscn` | notices the player within `notice_radius`, creeps toward them, lost beyond `home_lose_radius`; an `Eye` sprite shows while noticing | `home_speed` 60, 260 / 380, `home_max_distance` 900 |
  | CHAIN | `mines/chain_mine.tscn` | sets off every live mine within `chain_radius` after `chain_delay`; a shot detonates it (`shot_detonates`); dashed fuse links to neighbours | 150 / 0.2 s |
  | PULSE | `mines/pulse_mine.tscn` | small blast (8) + `apply_boost_disruption` on players within `pulse_radius`; violet `PulseRing` | 170, strength 0.6, 2.5 s |
  | EMP | `mines/emp_mine.tscn` | no blast; `EmpPulse.emit` within `emp_radius` (Ph9 t5: `TARGET_PLAYER \| TARGET_SEEKERS` enemy-laid, `TARGET_ALL` placed); blue-white `EmpRing` | 190, 2.0 s |

  Warning rule for every scene (asserted from exports): `(trigger_radius + effect_radius) / warning_time >= 440 + own_speed`.
- **Registration and footprint.** A mine is a `HazardInfo` (`kind = &"mine"`, `radius = trigger_radius + hazard_pad` 60, `avoid_weight` 1.0) that
  registers on `launch()`, unregisters in `_mark_done()` / `_exit_tree()` / `retire()` / the tick a natural fizzle starts, and re-registers after a
  `reparent()`. `carry_velocity` (set by a moving `Minefield`) is added to the reported velocity only. `is_live()`, `is_fizzling()`.
- **Placed mines** (`placed = true`): self-owned, no backstop (`use_world_rect` off too, so a mine authored above the Assault corridor does not
  expire on its first tick), `mine_life = placed_life` (0). A deferred `_start_if_placed()` runs it after the parent's `_ready()`.
- **`Minefield`** (`hazards/minefield/`, [HAZARD.md](../../../assault/scenes/hazards/minefield/HAZARD.md)): AUTHORED / RING / GRID / SCATTER patterns, seeded
  weights, `hostility` ALL, a beacon sprite, drifts down at 60 px/s in Assault. Placed in the hub (`sector_hub.tscn`), not in an Assault level.
- **Mine Layer** (`enemies/mine_layer/`, [ENEMY.md](../../../assault/scenes/enemies/mine_layer/ENEMY.md)): `MineLayer extends BaseEnemy` (r 40 body, 96 px hull,
  contact COLLISION, HP 140), `MineLayerBrain` (`Phase { APPROACH, LAY, BREAK_OFF, REPOSITION, DISENGAGE, IDLE, NOTICING, RETURNING }`), flat
  `MineLayerConfig`. `drop_mine(variant, rest_point)` is the only call that configures a mine (arm delay, eject time and life only); per-variant root pools
  (`ProximityPool` 20 / `ChainPool` 6 / `PulsePool` 5 / `HomingPool` 5) use `persist_after_owner_death`. `WaveBuilder.MINE_LAYER` / `mine_layer()`.
  - **A pass** (brain-driven). APPROACH flies to a run-in point 150 px before the line start, follows it at `lay_speed`, and LAY starts as it crosses the start;
    6 mines on a ZIGZAG (vertices, +-35 px) or ARC (depth 110) line, 600 px long, laid across the player's path. Open Space plans the line as a *lead*
    (a moving player the layer can get ahead of, by the Bomber's earliest-feasible scan) or a *fence* (a standing or fast player), freezes it within
    `commit_distance` 200 of the run-in point, and spreads successive lines >= 380 px apart; passes are 5-7 s apart plus a 1.2 s break-off (one line
    per ~10-14 s). A brain-driven layer in Assault flies horizontally, clamps into `view_rect().grow(-174)`, lays one pass per life, defers its budget to the end of LAY and
    leaves with `release_constraint()`. Live-mine cap 18 / 8 (the oldest is `retire()`d). A tail drop punishes a chaser in the rear 60° cone.
  - **Hub idle.** In Open Space it idles on `AnchorIdle` at its patrol point, notices a player within 650 px, waits a fresh pass period, and goes home
    beyond 1500 px. Laid mines never fizzle (240 s backstop) and survive the layer's return and death: the area stays dangerous.
  - **Art.** `mine_layer.png` hull, a `Hatch` that opens during LAY (`set_hatch_open()`), a `MineWake` `Line2D` in the enemy container that follows the
    dispenser and fades over 2.5 s.
  - **Level 1.** Two route spawns of `level_1_layout.tscn` (deep_space's 16.0 s wave and planet_approach's 47.0 s wave), each
    with one `lay` cue (`MineLayerRouteActions`): the brain is suspended and the mines rest where they are dropped, with the
    Assault life of 9 s. Lint L8 counts that life through the cue's `ordnance_tail`; never in an `ENEMIES_CLEARED` section.
- **Tests.** `test_enemy_mines.gd` (every variant: trigger, warning rule, art, chain ripple, pulse / EMP application, real-physics rows, both harnesses),
  `test_minefield.gd`, `test_mine_layer.gd` (passes, trail placement, hub idle, persistence, art), `test_route_actions_ordnance.gd` (the `lay` cue), `test_emp_pulse.gd`,
  `test_player_boost_disruption.gd`, `test_sector_hub_patrol.gd`.

#### Enemy energy weapons (Phase 8)

Source: `assault/scenes/projectiles/enemy_beams/` (notes: `BEAMS.md` there). Phase 8 built the emitter beams, the Pulse Ring, the
endpoint beam (`twin_beam.tscn`, cover, strain, laser-wall registration) and their owners (turret mounts, fences, twin drones).

- **`EnemyBeam`** (`enemy_beam.gd`, `extends Node2D`): `enum Kind { BEAM, SWEEP, LANCE, TWIN }`, `enum Phase { OFF, TELEGRAPH, ACTIVE, FADE }` (append-only);
  signals `phase_changed(phase: int)`, `target_hit(target: Node2D, damage: int)`. The owner calls `setup(host, owner_group)`, `start(telegraph_override,
  active_override)` (only from OFF / FADE; negative = the export, active 0 = held), `tick(delta)` on its physics tick (the beam's only clock) and
  `cancel()` (TELEGRAPH → OFF, ACTIVE → FADE). Lethal only in ACTIVE after `ignite_grace` and while not strained. Emitter kinds run `length` px along
  the node's local +X from its `global_position`; the hit segment stops `tip_grace_px` short of the free tip. Three code-built `top_level` `Line2D`
  children: `Telegraph` (`telegraph_width` px, yellow, white while `is_committed()`), `Glow` (red, `2 * draw_half_width`), `Core` (`hit_half_width`).
  **Endpoint beam (t5):** `twin_beam.tscn` (TWIN) takes `set_endpoints(a, b)` every tick, held ACTIVE (`active_seconds` 0). **Cover:** with `blocked_by_cover`, on the physics step only, a ray through `LineOfSight.first_blocker()` clips the beam at asteroids / wrecks (an endpoint beam leaves a safe shadow between its two lit parts; a second `Telegraph2`/`Glow2`/`Core2` set draws the far part). **Strain:** `set_strained(true)` = non-lethal 15 Hz flicker. **Laser wall:** a `registers_hazard` beam is a `&"laser_wall"` segment `HazardInfo` (`exempt_group` = its owner group, `velocity` = midpoint motion) from TELEGRAPH start to FADE start; `hazard_info()` answers null otherwise.
- **`EnergyHitScan`** (static): victims = groups `player`, `allies`, `enemies`, `asteroids` minus the owner set (`is_exempt`); never group `enemy_parts`; an armoured capital ship (Carrier, Space Fortress, Dreadnought) instead answers `beam_hurt_boxes()` (its open parts, none while dying) and takes the hit on the crossed part nearest the emitter, or only flashes (`flash_armour()`, which spends no hit; Ph19 t17). The owner set is checked on the ship, so a ship's own weapons never hurt its parts. The rows for these hits on parts are in `tests/integration/test_enemy_beams.gd` and `test_energy_ring.gd`. `hits_band()` is
  `Shape2D.collide` against every enabled hurtbox `CollisionShape2D` at its global transform; `bounding_radius()` feeds the broad phase;
  `deliver(target, damage, bands, xforms, origin, reach)` is a direct `received_damage.emit` through `Hazards.hurt_box_of` or the chosen part. Each lethal tick tests the band and the triangles swept since the
  previous lethal tick; one hit per target per `rehit_interval` (instance id, cleared by `start()`).
- **`EnemyBeamScenes`**: `scene_for(kind)` (null for a kind with no scene), `export_of(kind, property, fallback)`, `export_of_scene(scene, …)` (the
  same read on any beam scene, used by the gates' synthetic boundary copies).
- **`EnergyRing`** (`energy_ring.gd`, `extends Node2D`; not `PulseRing`, Ph7's visual ring): `enum Phase { OFF, TELEGRAPH, EXPANDING, FADE }`, same owner-ticked clock and
  signals as a beam, `start(gap_start_deg)` (the owner draws it from its `rng`). A 24 px band grows at 360 px/s, its outer edge capped at `max_radius` 280, with 2 gaps of 45 degrees
  turning at 30 degrees/s; a target is hit once per ring when its centre distance falls in the swept interval and its bearing is outside a gap (12 damage, `EnergyHitScan`'s owner set,
  victims and direct emit). Centre fixed at `start()`. Scene via `EnemyBeamScenes.ring_scene()` / `ring_export()`. Gate: `tests/integration/test_energy_ring.gd`.
- **Scenes** (every value authored): `beam.tscn` 0.9 s telegraph / 1.2 s active / 700 px / hit 12 / 10 dmg every 0.55 s; `sweep_beam.tscn` 0.9 / 2.0 / 400
  px / hit 10, `sweep_arc_deg` 100 at `sweep_rate` 0.8727 rad/s (read by the mount); `lance.tscn` 1.0 s telegraph with a 0.5 s commit / 0.2 s active /
  1100 px / hit 8 / 24 dmg once (`rehit_interval = inf`). All: `telegraph_width` 4, `tip_grace_px` 24.
- **Tests.** `tests/integration/test_enemy_beams.gd` (hand-ticked in both harnesses: timeline, cancel, exact re-hit cadence, telegraph width, swept
  hit, tips, ±1 px width, the Bomber-rectangle row, victims, owner set, plated Ram, shield bypass, ordnance, scoring; static `rehit_interval` and
  fairness rows with synthetic boundaries; the real-player cadence rows on real physics at a 4× clock).

#### Stationary Defense Turret and the turret mount (Phase 8)

Source: `assault/scenes/enemies/defense_turret/` ([ENEMY.md](../../../assault/scenes/enemies/defense_turret/ENEMY.md)), `global/components/assault_drift.gd`.
Built in Phase 8: the shell, the mounts, `TurretGroup` with its power source, the shield generator and the heavy emplacement.

- **`DefenseTurret extends BaseEnemy`**: no `EnemyMover` (never AI-driven, refuses tows), the root never rotates, `ContactProfile` NONE with no `ContactHitBox`,
  `is_laser_blocking()` false, HP 90, `counts_as_escape` false. `MountSlots` holds `TurretMountSlot` markers (`variant`, `rest_bearing_deg`, `turn_rate_override`:
  −1 keeps the mount's `turn_rate`); `_ready()` instantiates `TurretMountScenes.scene_for(variant)` under each slot, builds its `pool_specs()` as **root-child**
  `BulletPool`s (`<name>_<slot index>`, so rounds land in the enemy container) and calls `mount.setup(self, pools, owner_group)`. `set_powered(false)` powers every
  mount down for good; `set_turret_group(group)` (before `add_child`) joins the group's `owner_group`, else the turret's own `&"turret_<id>"`.
- **`DefenseTurretBrain`** (`Phase { SCAN, NOTICING, ENGAGED, UNPOWERED }`): Open Space perceives within `perceive_radius` 900 (kept to `lose_radius` 1100),
  Assault only while the turret's centre is inside `EnemyWorld.view_rect()`; ENGAGED gives each mount `can_fire = mount.line_clear(target)`; owns the
  `StateLight`.
- **`TurretMount extends Node2D`** (`mounts/turret_mount.gd`; the Ph10 seam, never reads its host's type): `enum Variant { BURST_CANNON, SWEEP_BEAM, ROCKET_BATTERY,
  PULSE_RING, LANCE, BEAM_CANNON, HEAVY_CANNON, SPREAD_CANNON, RAPID_PULSE, MISSILE_FAN, TORPEDO_TUBE, BROADSIDE_WALL }`, `enum Phase { SCAN, TRACK, TELEGRAPH, FIRE, COOLDOWN, UNPOWERED }` (both append-only), signals `phase_changed(phase: int)` and
  `round_fired(projectile: Node2D)`. Writes only its own `rotation` (turn-rate limited, local to its parent). **`line_clear(target) -> bool`** (Phase 19 t2) is the per-gun line of sight: a cached `LineOfSight` ray from the muzzle (cast when a shot could start or go on, else every `LINE_REFRESH_TICKS` 12; none with no hazard and no asteroid; true outside a physics frame and for `fires_past_cover()`). The Carrier, Heavy Gunship, Space Fortress, Dreadnought and Defense Turret brains pass it in `can_fire`, **never into `tick()`**: `tick()` never calls it, so route cues fire. A new turret brain does the same. Gate `tests/integration/test_gun_line_of_sight.gd`. `traverse_deg` (default 360; a slot's `traverse_deg_override` replaces it) limits the arc it aims, scans and fires in, turning along the arc and never through the blocked sector (gate `tests/integration/test_turret_mount_traverse.gd`). `TurretMountBuilder.build()` is the one place a `TurretMount` and its pools are built, for `DefenseTurret` and `ModularHull.build_mounts()` alike. A slot's own `TurretMountSlot.rng`, when set, replaces the host's generator for that mount. The builder also tunes a gun mount (not a beam or ring mount) to the host's difficulty before sizing its pools (Ph16 t7). Partial lead `P.lerp(intercept, lead_blend)`, fires only
  inside `fire_cone_deg / 2`, a cooldown clock that survives perception flicker, and an optional `telegraph_gate: Callable` (a group's stagger). A variant is a
  subclass overriding hooks (`_aim_point_for`, `_shot_speed`, `_tracks`, `_wants_telegraph`, `_telegraph_seconds`, `_telegraph_done`, `_on_telegraph_start`,
  `_fire_tick`, `_pre_tick`, `_weapon_tick`, `_stop_weapon`, `pool_specs`); tuning lives in its scene's exports, read by gates through `TurretMountScenes.export_of()`.
- **Art (t15):** each mount scene carries a `Head` `Sprite2D` (`assault/assets/sprites/enemies/turret_head_<variant>.png`, rotated -90° so nose-down art points along the mount's +X, behind-parent); the host draws `Base` (`defense_turret_base.png` 64 px, `heavy_emplacement_base.png` 144 px). Unpowered = the mount's `modulate` darkens (head only) and it droops; no hull is ever tinted. The generator, power source (`Glow` child hidden when its group goes dark) and laser emitter wear `shield_generator.png` / `power_source.png` / `laser_emitter.png`. Gate: `tests/integration/test_ph8_sprites.gd`.
- **`BurstCannonMount`** (`mounts/burst_cannon_mount.tscn`): 0.4 s charge, 4 Pulse rounds 0.12 s apart at 300 px/s, 2.2 s cooldown, `PulsePool` of 12.
- **`BroadsideWallMount`** (Ph18 t13, `mounts/broadside_wall_mount.gd` / `.tscn`, extends `BurstCannonMount`): every shot is `wall_count` 5 Pulse rounds at once, `wall_spacing` 28 px apart across the aim; 0.6 s charge, `burst_count` 2 (the Gunship writes 1 until `emergency`), 0.35 s gap, 2.6 s cooldown; no `Head`. Second slot of each Heavy Gunship battery ([ENEMY.md](../../../assault/scenes/enemies/heavy_gunship/ENEMY.md) → *The broadside wall*).
- **Beam mounts (t7)** (`BeamTurretMount` in `mounts/beam_turret_mount.gd`, scenes `lance_mount` / `beam_cannon_mount`; `SweepBeamMount` on `sweep_beam_mount`): each owns one `EnemyBeam` as a mount child at the muzzle (host = the turret, owner group = the turret's), ticked from `_pre_tick` before the phase step. The aim freezes when TELEGRAPH starts (the lance: at its last `commit_seconds`), so the shown line is the line that fires; the sweep aims at the start bearing `aim - s * 50` degrees and turns `s * sweep_rate` through ACTIVE with no turn-rate cap. Ranges 400 / 1100 / 700; `power_down()` cancels a telegraph or fades a lit beam.
- **Rocket battery and pulse ring (t8)** (`RocketBatteryMount` / `PulseRingMount`, scenes `rocket_battery_mount` / `pulse_ring_mount`): the battery fires a salvo of 2 Phase 5 rockets (Pursuit with probability 1/3 from the brain's rng, else Dumb) from two root `BulletPool`s with `persist_after_owner_death`, **past cover** (`fires_past_cover()`); the turret answers `launch_velocity()` ZERO and `rocket_clear_radius()` body radius + 4. The ring mount owns one `EnergyRing` child (owner-ticked from `_pre_tick`) and starts it with the player within `trigger_range` 300; it does not aim. Both `power_down()` cleanly (no further rocket; ring cancelled / faded). **Missile fan (Ph12 t3):** `RocketBatteryMount.fan_count` / `fan_spread_deg` (1 / 0 = the original one rocket along the barrel, bit-identical) fire `fan_count` rockets per salvo step on one tick, spread evenly about the barrel, each drawing its own kind; `pool_specs()` sizes pools for `salvo_count` x `fan_count`. `TurretMount.Variant.MISSILE_FAN` = 9 is the standalone `missile_fan_mount.tscn` (fan 5 over 40 degrees, salvo 1, all DUMB, cooldown 6.0, its own head `turret_head_missile_fan.png`, Muzzle x 21 because the rack is shallow). **Torpedo tube (Ph12 t4):** `TurretMount.Variant.TORPEDO_TUBE` = 10 is `TorpedoTubeMount` (`torpedo_tube_mount.gd` + standalone `torpedo_tube_mount.tscn`): glow `charge_seconds` 1.0 (muzzle lamp white), then ONE `EnemyOrdnanceScenes.ENERGY_TORPEDO` along the barrel at `launch_speed` 160, `cooldown_seconds` 7.0, `fire_range` 1100, **fires past cover**; one persistent `TorpedoPool` of `ceil(max_time / (period x pool_period_factor)) + 1` (4 at 0.45), a dry pool counts `torpedoes_refused`; its head `turret_head_torpedo_tube.png` (40 x 40, Muzzle x 32). **The torpedo** (`projectiles/enemy_ordnance/energy_torpedo.tscn`, a PURSUIT_BOMB `EnemyOrdnance`, not in `scene_for()`): `Health` 120 in damage units (3 Standard / 3 Sniper / 5 Spread / 9 Gatling hits to shoot down, no blast), steers 3 s at 0.6 rad/s then flies straight 160 -> 320 px/s, trigger 70, blast 72 / 25, life 10 s / 2400 px (3.0 + (2400 - 480) / 320 = 9.0 s). Gates: `tests/integration/test_turret_mount_variants.gd`, `test_enemy_ordnance.gd`, `test_enemy_bullet_lifetime.gd`.
- **Turret groups and the power source (t9)** (`assault/scenes/structures/turret_group/` [STRUCTURE.md](../../../assault/scenes/structures/turret_group/STRUCTURE.md), `assault/scenes/enemies/power_source/` [ENEMY.md](../../../assault/scenes/enemies/power_source/ENEMY.md)): `TurretGroup` is a **coordinator, not a parent** (never in `enemies`, never scored): a deferred `spawn_members()` instantiates each `TurretGroupSlot`'s member (`variant`, `rest_bearing_deg` -> the turret's `rest_bearing_override`, `set_turret_group()`, all before `add_child`) as a **sibling in the enemy container**, joins it to `owner_group` and announces it with `EventBus.enemy_spawned_orphan`; it frees itself after its last member. In Assault a wave-spawned group subtracts the camera's horizontal pan from x in `_ready()` (`world_anchored_x`, through `EnemyWorld` only), so `.at(x, y)` lands at world `640 + 2·x`. `PowerSource` (HP 150, r 34, no brain, `provides_power()`, amber `Line2D`s to its powered turrets) is a provider; on the last provider's `died` the group calls `set_powered(false)` on every member **in the same call** and emits `power_changed(false)`; never reversed. **Jammer link (Phase 20 t2):** `link_jammer(node)` (a `JammingStructure`; a jammer slot, or `jammer_path` to a tower beside the group) is not a power provider: while the tower is lit every member turret's `TurretMount.cooldown_factor` is its `link_cooldown_factor` (the smallest of several; `jammer_link_changed(active)`), a turret expecting a link sizes its pools for `LINK_POOL_FACTOR` 0.65, and the tower's `died` stuns every member that `answers_emp()` (towers excepted) for `link_shock_seconds` 2.0; gate `test_jammer_link.gd`. `request_telegraph()` (each mount's `telegraph_gate`) staggers TELEGRAPH starts by 0.3 s; `coverage_holes()` checks the coverage rule (`TurretMountScenes.reach_of()`: `fire_range`, or a ring's `trigger_range`). Presets `assault_pair.tscn` (level 1) and `hub_defense_site.tscn` (t18: the Open Space hub's defended derelict site, with `laser_fence/hub_barrier.tscn`, an inherited CYCLE fence; [open_space.md](open_space.md) §3.3); `WaveBuilder.turret_group(TURRET_GROUP_ASSAULT_PAIR)`.
- **Shield generator (t9s)** (`assault/scenes/enemies/shield_generator/` [ENEMY.md](../../../assault/scenes/enemies/shield_generator/ENEMY.md)): `ShieldGenerator` (no mover, `ShieldGeneratorBrain`, flat `ShieldGeneratorConfig`, `AssaultDrift`, `counts_as_escape` false) sustains a 360° `EnemyShield` (`GeneratorShield`, capacity 50, radius = body + 8) on every other live `BaseEnemy` member of its `TurretGroup`, skipping itself, a member answering `is_fence_post()`, and any hurtbox whose absorber slot is held (a Support Ship ward is never displaced). It stops `sustain()` when it dies or `set_powered(false)` reaches it, so every bubble lapses within heartbeat + fade (0.6 s). Beams bypass bubbles. Cyan tethers (`tethers()`). Test preset `tests/helpers/shielded_site.tscn`; gate `test_turret_group.gd` §13.
- **Heavy emplacement (t11)** (`assault/scenes/enemies/heavy_emplacement/` [ENEMY.md](../../../assault/scenes/enemies/heavy_emplacement/ENEMY.md)): the `DefenseTurret` root and brain on a second scene with its own `DefenseTurretConfig` (HP 260, score 150, `counts_as_escape` false), body r 64 and two `TurretMountSlot`s - a `BEAM_CANNON` at (0, -30) and a `BURST_CANNON` at (0, 34), each with `turn_rate_override` 1.2 - so the two heads aim independently and share one owner group (the beam never burns its own hull). `WaveBuilder.HEAVY_EMPLACEMENT` / `heavy_emplacement()`
- **Laser fence (t10)** (`assault/scenes/structures/laser_fence/` [STRUCTURE.md](../../../assault/scenes/structures/laser_fence/STRUCTURE.md), `assault/scenes/enemies/laser_emitter/` [ENEMY.md](../../../assault/scenes/enemies/laser_emitter/ENEMY.md)): `LaserFence` (a `Node2D`, not an enemy) holds `PostA` / `PostB` (`LaserEmitter`, HP 140, score 40, r 18, no mover, `counts_as_escape` false, `is_fence_post()`), a `twin_beam.tscn` beam with fence overrides (damage 12, `avoid_weight` 1.0, registers a `&"laser_wall"` hazard) it ticks from `step(delta)`, and an `AssaultDrift`. `STATIC` / `CYCLE` modes (`off_seconds` 2.5, `on_seconds` 3.0, `phase_offset`), `set_powered()`, `set_turret_group()`, a post's death collapses the beam for good and the fence frees itself `linger_seconds` 1.0 after the last post. Gate `tests/integration/test_laser_fence.gd`, the post's case in `test_enemy_dual_mode.gd`, and the fence slot of `tests/helpers/shielded_site.tscn`.
- **Twin-Laser Drones (t12)** (`assault/scenes/enemies/twin_laser_drone/` [ENEMY.md](../../../assault/scenes/enemies/twin_laser_drone/ENEMY.md)): `TwinLaserDrone` (a small `BaseEnemy`, r 13 shared by body / hurtbox / contact box, `EnemyMover`, COLLISION contact, lens `StateLight`), `TwinLaserDroneBrain` (`Phase { FORM, TELEGRAPH, ADVANCE, BREAK, WAIT, SOLO, DISENGAGE, LAUNCHED, IDLE, NOTICING, RETURNING }`, append-only; LAUNCHED is t13's, IDLE / NOTICING / RETURNING t14's hub idle), flat `TwinLaserDroneConfig`. The rig `TwinLaserPair` (a `RefCounted` both brains hold) binds two drones (and a controller) into `owner_group` `&"twin_pair_<id>"`, owns one `twin_beam.tscn` as a child of drone A (`setup(A, owner_group)`), and runs the one phase clock in the leader's tick (`tick(delta, caller)`: A while it lives, else B); `tick_beam()` (A only) feeds the endpoints and strain. Attack A: FORM on slots `centre ∓ u·L/2` round the player, TELEGRAPH on a latched frame, ADVANCE as identical per-drone `mover.boost(−n, …)`, BREAK, WAIT (Open Space); a separation error past `length_tolerance` for `strain_seconds` collapses the beam, and a drone's death breaks the pair in the same call. Assault: `TwinLaserPair.assault_frame()` plans inside `inner_rect()` inset by `slot_tolerance`, one attack per life with the TELEGRAPH / ADVANCE deferral, then DISENGAGE. `TwinLaserPairSpawn` (deferred, idempotent `spawn_pair()`, `EventBus.enemy_spawned_orphan`) and `WaveBuilder.TWIN_LASER_PAIR` / `twin_laser_pair()`. **Hub idle (t14):** a standalone Open Space pair (not `start_engaged`) idles through an `AnchorIdle` updated only by its leader: rig `TwinLaserPair.Phase.IDLE` (appended; `stand_down(anchor)` / `engage()`, never in a busy phase, `idle_slot_angle()` puts the drones opposite on the `idle_radius` 140 ring), NOTICING (lens blink) -> FORM, RETURNING past `lose_radius` 1500; a launched pair reads its controller's duck-typed `recalls_drones()` and flies back to dock. Measured Assault exit 5.37 s + 0.463 s reversal (`tests/helpers/ph8_exit_keys.gd`). **EMP (Ph9 t5):** `on_emp_started()` releases the drone from the rig as a suspension does (an EMP-disrupted drone A frees the beam). Gate `tests/integration/test_twin_laser_drones.gd`, the twin row of `test_enemy_beams.gd`, the dual-mode case.
- **Laser Tender (t13)** (`assault/scenes/enemies/laser_tender/` [ENEMY.md](../../../assault/scenes/enemies/laser_tender/ENEMY.md)): `LaserTender` (a `BaseEnemy`, r 40 shared by body / hurtbox / contact box, `EnemyMover`, COLLISION contact, no gun, `CradleL` / `CradleR` `Marker2D`s with `DockedDrone` visuals, the cradle `StateLight`), `LaserTenderBrain` (`Phase { APPROACH, HOLD, LAUNCH, WAIT, REARM, DISENGAGE, IDLE, NOTICING, RETURNING }`, append-only; IDLE / NOTICING / RETURNING are t14's hub idle), flat `LaserTenderConfig`. `launch_pair(points) -> TwinLaserPair` (the Ph10 / Ph11 seam: two drones at the cradles, synchronous, mutual collision exceptions, `TwinLaserPair.bind(a, b, self)`, `rig.launch(...)`, `EventBus.enemy_spawned_orphan`), `dock(drone)`, `rearm_cradles()`. Attack B points: `LaserTenderBrain.open_space_points()` / `assault_points()` / `order_for_cradles()` (pure statics). The rig gained `TwinLaserPair.Phase.LAUNCHED` (appended), `launch()`, `frame_fixed` and `LAUNCH_SETTLE_TICKS`; the drone brain plays LAUNCHED. One live pair, 7 s rearm, docking of a lone SOLO drone (Open Space); Assault: the upper hold band, one launch per life with the cradle-telegraph deferral, then DISENGAGE. **Hub idle (t14):** an `AnchorIdle` round `patrol_anchor` (700 / 1600 / 0.35 s, `idle_radius` 160) with its pair docked; NOTICING -> APPROACH; RETURNING; `LaserTender.recalls_drones()` (true in the idle phases) recalls a launched pair to dock; one rearm clock across idle and REARM. Measured Assault exit 3.82 s (`tests/helpers/ph8_exit_keys.gd`). **EMP (Ph9 t5):** `on_emp_started()` drops a launch telegraph (LAUNCH → HOLD, or DISENGAGE when the budget had promised that launch as the last act). `WaveBuilder.LASER_TENDER` / `laser_tender()`. Gate `tests/integration/test_laser_tender.gd`, the dual-mode case.
- **Jamming Structure (Phase 9 t7)** (`assault/scenes/enemies/jamming_structure/` [ENEMY.md](../../../assault/scenes/enemies/jamming_structure/ENEMY.md), plus `sector_jammer/` and `pulsed_jammer/`, each a scene + config sharing the scripts): `JammingStructure` (a static `BaseEnemy`: no brain, no mover, `ContactProfile` NONE, no `ContactHitBox`, `AssaultDrift` 60 px/s, `world_anchored_x`, `is_laser_blocking()` false, joins `enemies`), flat `JammingStructureConfig` (`field_radius`, `stabilise_seconds`, `cycle_telegraph` / `cycle_active` / `cycle_quiet`, `assault_drift_speed`), a child `Field` `HazardField` (kind `&"jammer"`, `avoid_weight` 0, `disables_abilities`; the config is written onto it in `_ready()` then `restart_cycle()`), a code-drawn `JammerFieldArt` (48 crawling amber-white dashes; TELEGRAPH flicker; QUIET / suppressed a faint outline) and a `StateLight`. Local 140 HP / r 240 / 0.75 s; sector 260 / 640 / 1.25 s (Open Space only); pulsed 160 / 300 / 0.75 s, cycle 0.8 / 3.0 / 2.5. **EMP:** `answers_emp()` true; `apply_emp()` = BaseEnemy's window + `Field.suppress(seconds)` (the field quiet, the tower shootable, the cycle running underneath), so the EMP Blast (pressable only from outside a lit field), the EMP zone and a placed EMP mine switch it off. **Turret link (Phase 20):** `set_turret_group()` / `provides_jammer_link()` / `is_link_lit()`, amber-white `link_lines()` to the group's turrets, config `link_cooldown_factor` (0.75; difficulty 0.9 / 0.75 / 0.7 / 0.65) and `link_shock_seconds`. **Around it:** an `EnemyRocket` skips `_steer()` inside a lit field (`_in_lit_jammer()`, behind `Hazards.count() > 0`); `MissileCorvetteBrain._roll_kind()` turns PURSUIT / CLUSTER into DUMB while the player stands in one (after the 1-in-4 swap; `force_next_kind` wins); the Sniper's and Fighter's spot selectors skip `&"jammer"` infos (`JAMMER_KIND`). `WaveBuilder.JAMMER` / `SECTOR_JAMMER` / `PULSED_JAMMER`, `jammer(variant)`; never in an `ENEMIES_CLEARED` section, sector never in Assault. Gate `tests/integration/test_jamming_structure.gd` (both harnesses, real player scenes), the jammer rows of `test_emp_blast_module.gd` / `test_emp_zone.gd` / `test_missile_corvette.gd` / `tests/unit/test_hazard_field.gd`, `tests/integration/test_jammer_link.gd` (the turret link), and the roster gates.
- **Hacker Frigate (Phase 9 t8)** (`assault/scenes/enemies/hacker_frigate/` [ENEMY.md](../../../assault/scenes/enemies/hacker_frigate/ENEMY.md)): `HackerFrigate` (a `BaseEnemy`, r 40 shared by body / hurtbox / contact box, `EnemyMover`, COLLISION contact 15, `Hull` `Sprite2D` (t12 art), a `Dish` part with an `Antenna` sprite carrying the `StateLight`), `HackerFrigateBrain` (`Phase { HOLD_ARC, TELEGRAPH, PULSE, BREAK_OFF, DISENGAGE, IDLE, NOTICING, RETURNING }`, append-only), flat `HackerFrigateConfig` (a `Pulse` group since t9). **HOLD_ARC** is the corvette's target-angle orbit at 720 (Open Space) / 520 (Assault) ± 90 drift, lopsided (`orbit_dir` +1 = clockwise at 0.18 rad/s, -1 at 0.30) with 3–6 s random reversals, and a **bearing penalty**: inside the player's nose cone (± 30° of its facing) or route cone (± 25° of its velocity above 80 px/s) the arc is forced toward the nearer edge at 0.30 rad/s and reversals wait (cone sizes read from config every tick). `acceleration` 700 (the Support Ship's) makes the wrong-way stop take 0.31 s. **BREAK_OFF** inside `min_range` 420 (1.0 s rearm): Open Space committed `mover.boost` bursts at 360 px/s along `break_contact(..., 0.25)` (radial ≈ 322 px/s: beats a 300 px/s rusher, loses to the 420 cruise); Assault a clamped `max_speed` request; ends beyond 540 px or after 3.0 s. **Assault:** every target point clamped into `view_rect().grow(-(60 + 8))` (`VIEW_CLAMP_PAD`), `EngagementBudget` 9.0 s, the corvette's DISENGAGE at 300 px/s (measured worst 5.67 s over `corridor_starts()`, `tests/helpers/ph9_exit_keys.gd`). **Hub idle:** `AnchorIdle` (760 / 1600 / 0.35 s, ring 160 at 0.45 / 0.27 rad/s), NOTICING -> HOLD_ARC. Test seam `force_orbit_direction(dir)`. `WaveBuilder.HACKER_FRIGATE` / `hacker_frigate()`; never in an `ENEMIES_CLEARED` section. **The Hijack Pulse (t9):** from HOLD_ARC with the cooldown out (`first_pulse_delay` 2.0, then 6–8 s), the player within `pulse_trigger_range` 870 and in sight (Ph6 LOS: asteroids and wrecks only, never an enemy body; cast on the physics step only), Assault at most `assault_pulses_per_life` 1: **TELEGRAPH** 0.9 s (yellow light, the `Dish` unfolding 0.6 -> 1.0, 6 dashes closing r 60 -> 40; any damage, an EMP, a lost player or the budget expiry cancels it) then **PULSE** 1.6 s (white light, ripples every 0.4 s): every tick a `HijackPulse` dart from the hull centre (`DartPool`, `BulletPool` 4, no `persist_after_owner_death`) at each `SeekingOrdnance.eligible(tree, hull, hijack_range 650)` rocket in sight not already darted, at most `max_claims_per_pulse` 3 darts a pulse (a missed dart counts). At PULSE end the Disruptor hook: `pulse_lock_seconds` (0 here, t10: 1.5) > 0 with the player in range and sight -> `HackerFrigate.lock_player_abilities()`. The arc runs on through both phases; BREAK_OFF waits for the next HOLD_ARC tick. Killing it frees its darts and fizzles its claimed rockets. Gates `tests/integration/test_hacker_frigate.gd` (movement rows switch the pulse off with `first_pulse_delay` 1000) and `test_hijack_pulse.gd` (both harnesses), the dual-mode case and the roster gates.
- **Jammer variants, the Disruptor and the EMP zone (Phase 9 t7 / t10 / t11):** `sector_jammer/` and `pulsed_jammer/` are scene + config pairs on the `jamming_structure/` scripts (HP 260 / r 640 / 1.25 s, and HP 160 / r 300 / 0.8 / 3.0 / 2.5 s cycle); `hacker_disruptor/` is the Hacker's scene with `hacker_disruptor_config.tres` (HP 130, score 110, `pulse_lock_seconds` 1.5; built and tested, **not placed**); `JammerFieldArt` (`jamming_structure/jammer_field_art.gd`) draws the field ring. The EMP zone lives under `hazards/emp_zone/` (see the hazards section). Gates: `test_jamming_structure.gd`, `test_hacker_frigate.gd`, `test_emp_zone.gd`, `test_ph9_sprites.gd`.
- **`AssaultDrift`** (global component): in Assault moves its parent down `speed` px/s and frees it below the projectile world rect; nothing in Open Space.
- **Tests.** `tests/integration/test_defense_turret.gd` (both harnesses; the cover / mining-beam row on real physics at 8×), the turret case of
  `test_enemy_dual_mode.gd`, `test_base_enemy.gd::test_a_mover_less_structure_brain_refuses_a_tow_in_every_phase`, the burst speed in
  `test_enemy_bullet_lifetime.gd`, and the roster gates. Groups: `tests/integration/test_turret_group.gd` (both harnesses; R8.24 power-source shutdown) and the power
  source's case in `test_enemy_dual_mode.gd`.

### Scoring

Source: `assault/scenes/systems/score_tracker/score_tracker.gd`.
Player-facing rules: [scoring](../../game/systems/scoring.md).
Implementation details: [assault spawning & scoring internals](../../assault-spawning-scoring-internals.md).

`ScoreTracker` lives next to `LevelDirector`/`WaveManager` and owns **all** scoring math;
UI nodes only subscribe to `EventBus`. It listens to `WaveManager.enemy_spawned`,
`BaseEnemy.died` / `AsteroidBase.died`, `Node.tree_exited` (escape vs kill),
`EventBus.player_health_changed`, and `EventBus.skill_challenge_completed`. It computes:

- **Kill points** scaled by a live **combo multiplier** (grows per kill, decays over time).
- **Wave-clear bonuses** via per-wave `WaveTally` bookkeeping (only enemies with
  `counts_toward_wave_clear` count; bonus drones don't). `section_loaded` clears tallies so
  wave indices don't collide across sections.
- **Survival** ticks, **skill-challenge** bonuses, and combo penalties on player damage or
  enemy escape — the escape penalty (`escape_combo_multiplier`, 0.75×) applies to every
  spawn source (waves, asteroid shards) **except** one whose
  `ShipConfig.counts_as_escape` is `false` (currently only the bonus drone — see
  `tests/integration/test_score_tracker_escape_penalty.gd`). Independent of
  `counts_toward_wave_clear`. (History: the retired station's reinforcements were exempt from wave-clear but paid the escape penalty; boss escorts now pay neither, see below.)
- **Boss escorts** (`EventBus.boss_escort_spawned(escort, boss)`, Phase 11 t2) pay their kill (`score_value` × combo, combo step) and
  nothing else: no wave tally, no escape penalty, and nothing once the boss `is_dying()` — [global.md](global.md) → *Boss reinforcements*.

Results publish via `EventBus.score_changed` / `combo_changed` / `score_event`, consumed
by `gui/hud_score_widget.gd` and `gui/score_popup*.gd`. A categorized `_breakdown` feeds
the end-of-level debrief.

### Levels & director

Source: `assault/scenes/levels/edelia/1/`.

The generic **`LevelDirector`** (`systems/level_director/level_director.gd`) sequences an
ordered list of `LevelSection` resources. On each section it transitions the background,
calls `wave_manager.load_section()`, and advances on the section's `EndCondition`
(`DURATION`, `WAVES_COMPLETE`, or `ENEMIES_CLEARED`). It emits `section_started` /
`level_complete`.

**`level_1_director.gd`** is the level-specific orchestrator, and since Phase 15 t20b it plays the **drawn layout**
`level_1_layout.tscn` (below). In `_ready()` it reads the mission difficulty (Phase 16 t10a, *Difficulty variants*), instantiates the layout once, adds every section
`LayoutCompiler.compile()` makes of it at that difficulty, builds the per-section event schedule from `LayoutCompiler.events()`, boots `ScoreTracker` and spawns the HUD. `_build_sections()`,
`_build_schedules()` and the static `laser_column_schedule()` are the off-tree entry points tests call (each instantiates and frees its own
layout; `load()` is lazy, so preloading the script loads no enemy scene). `_build_sections()` hands every caller resources no other call
shares: the compiler passes the layout's own `formation` sub-resource through, so the director duplicates it (a caller may write to what
it gets). The event schedule, drained on the physics clock by `_physics_process` (a paused tree skipped): `LASER_COLUMNS` →
`_spawn_laser_columns(columns, warn, active)`, `SKILL_CHALLENGE` → `_launch_skill_challenge(challenge.duplicate())`, `BONUS_DRONE` →
`_spawn_bonus_drone_at(point)` (offset = point − (640, 360), flying toward the far side), and `LASER_WALL` → `_spawn_laser_wall(scene,
position)`: **the opening wall is no longer a node of `level_1.tscn`**; the director instances the event's `laser_wall.tscn` into the level
root at the event position (anchor WORLD), just after its own node (the index the scene node had, so it draws under the player), on
deep_space's first physics tick, the tick the `WaveManager` triggers the 0.0 s wave (`test_level1_laser_columns.gd` asserts the rays start
on that very tick). The old `_build_section_*()` bodies are deleted. The five sections are:

1. `deep_space` — 30 s timed, fighters/drones.
2. `asteroid_belt` — 30 s timed asteroid gauntlet (no enemies).
3. `station_assault` — the **Space Fortress boss** (Phase 11 t10; the legacy station was retired in t11), `ENEMIES_CLEARED` (see below).
4. `planet_approach` — 110 s, the long middle section; a Carrier enters at 65.0 s, holds at view (750, 120) and leaves by about 85 s
   (*Level 1's §20 patterns* below).
5. `cloud_descent` — the **boss-phase / climax** section.

**Level 1 as a layout (Phase 15 t20a; played since t20b).** `assault/scenes/levels/edelia/1/level_1_layout.tscn` (`AssaultLayout` `Level1Layout`,
`level_seed` 0x5EED15, budget `level_1_budget.tres`, UID-less) is the level the director plays (t20a drew it beside the old builder, t20b
switched the director to it and deleted the builder). Written once by a converter (archived as
text in `docs/plans/cmxw5vw4t003zpk2xbly13hr3/convert_level1_layout.gd.txt`, with its report `convert_report.txt`): one
`LayoutSection` per old section at canvas x 2600 x index (PascalCase node, old `section_name`), one `LayoutWave` per old wave **in the
old list order** (`W<index>_<time>s`; deep_space's 3.5 s wave stays before its 2.0 / 3.0 s waves, which is the order `WaveManager`
fires them), and per old entry: a rail (ally, asteroids) its exact two-point `straight_route()`; the fortress, the `assault_pair`
turret group and the local jammer `LayoutMotion.OWN` at the old point; the twin pair two `twin_laser_drone.tscn` spawns
`TwinLaserDroneA` / `B` at the old drones' own points (midpoint -/+ 210, one template body translated, a `beam_on(partner)` /
`beam_off` cue pair on A); every other ship its family template placed on the old point p = (640, 360) + 2 x `.at()` by
`LayoutTimelineModel.add_spawn()` (30 fallbacks to a family's TOP template where it has none for that edge, e.g. a bottom drone or a
side sniper), delays and formations carried, the Carrier `WORLD_X_VIEW_Y`. Converter-added cues: the twin pair's beam, the tender's
two symmetric `RouteLaunchPath`s `LaunchA` / `LaunchB` and its `launch_pair`, the two Support Ships' `ward` on their wave's ram
(*judgement* values). The Carrier has the template's battery / bow / ring cues and (t21) two `launch` cues onto its `Drones`
`RouteLaunchPath`, one per hangar. Events: a `LASER_WALL` at deep_space 0.0 s at (0, -380) (`laser_wall.tscn`, the `LaserWallWave` position of
`level_1.tscn` before t20b removed that node), the 12 column rows, 4 `BONUS_DRONE`s (position = the old spawn point in view
pixels, (-40, 420) flying +x or (1320, 420) flying -x) and 2 `SKILL_CHALLENGE`s. Lint: 0 errors, 379 L9 and 39 L12 warnings; one L2
push (the Laser Tender's point 0, (40, -40) -> (40, -56)) and 9 hand-fixed spawns (8 old entries), listed in DECISIONS (Phase 15,
built in t20a). Gate: the lint sweep of `test_layout_lint.gd` (the one-time equivalence gate
`test_level1_layout_conversion.gd` was deleted by t21).

**Level 1's §20 patterns (Phase 15 t21).** deep_space 11.0 s: the sniper pair flies `sniper_corner_shot` (a `rail_shot` at each of its two
stops; it leaves past an upper corner after the first and comes back at the other, out of the view between them: first stop
1.9-4.1 s after spawn, second 12.9-15.1 s); the 13.5 s fighter (from the left, `fighter_low_sweep_left` unslid) and the
14.0 s five (from the right, the same shape mirrored about x 640; `DiagonalFormation` `step_x` 30 / `step_y` 10 so every slot stays in the corridor)
stop at view y 560 / 580 with an `aimed_burst` and fire at y >= 480 while the sniper is away. planet_approach 65.0 s: the carrier holds at view
(750, 120) for 13 s (hull 176 x 280, bottom edge 260: a player at y 330 clears it by 56.5 px), launches two swarm drones from each hangar
(`launch` cues at 1.5 s and 6.5 s onto the `Drones` `RouteLaunchPath`, mirrored for the starboard hangar), fires its batteries, bow cannon and pulse
ring, and has left by about 85 s (before the 98.0 s column set). **Its beams and missiles (Phase 18 t15):** a starboard `side_beam` at 1.9 s into the
hold (the starboard `battery` moved 4.7 → 5.9 s to make room), a port one at 8.7 s (not on Easy), both lying at view y 160 beside the hull, and a
`missiles` cue at 11.0 s that does nothing until the player has opened the core; no `stern_gun` cue (the stern points off the top). No other
level ship's compiled route meets a lit beam at any difficulty (with the camera's ±100 px horizontal pan; vertical pan is not covered), so
retiming a neighbouring wave can fail `test_level1_patterns.gd`. The 7.5 s and 15.5 s rams are `ram_line_charge_top` (x 640 and x 400, both from the
top; the 15.5 s one used to enter from the bottom) with the action's own lead rule. `carrier_hold_top.tres` was lowered to the same hold (y 120).
Gate `tests/integration/test_level1_patterns.gd`.

**Level 1's Hacker Frigate and jamming tower.** planet_approach has one [Hacker Frigate](../../../assault/scenes/enemies/hacker_frigate/ENEMY.md),
in its 42.0 s wave (`PlanetApproach/W12_42_0s/HackerFrigate`, a `hijack_pulse` cue at its stop; its drawn route ends about 11 s after
it appears). After it has gone, the 62.0 s wave brings one local [jamming tower](../../../assault/scenes/enemies/jamming_structure/ENEMY.md)
(`…/W19_62_0s/JammingStructure`, an `OWN` spawn at world x 480 that drifts down), clear of every laser column lit while it is there; on
Hard and Very Hard the `JammedPair` turret preset stands there instead (*Difficulty variants*). No level holds an EMP source or the
sector jammer (lint L13, *Layout lint*).

**Level 1's gates since t20b (the old AI gates retired rule by rule).** No gate pins level 1's waves, offsets or paths as a whole
(owner choice 5). Parts of it are pinned: `test_level1_patterns.gd` the patterns above, `test_difficulty_layouts.gd` each section's
wave count, every seed position and the difficulty variants, `test_level1_laser_columns.gd` the column times and column counts.
What replaced the retired `test_engagement_deadline.gd` and `test_level1_{fighter,drone,specialist,heavy}_spawns.gd` *(all retired in
Phase 15 t20b)*: lint L8 (an ENEMIES_CLEARED section's route copies clear by the last trigger + the timeout over the pan box; an OWN
spawn there only for `cleared_own_allowlist`), L10 (density ceilings in `level_1_budget.tres`), L13 (no EMP in Assault), L7 (strict
motion), all gated by the `test_layout_lint.gd` sweep; `tests/integration/test_layout_boss_tails.gd` (an allowlisted boss's death sequence
+ its longest persisting round < its section's timeout, read off the built ship; a synthetic section 1 s short fails); and
`tests/integration/test_level1_layout_play.gd` (two section builds share no formation; the real `level_1.tscn` for 3 s of deep_space at
16x: every `BaseEnemy` route-driven and AI-suspended; cloud_descent's tail replayed with the camera parked at pan y −380 and +380: empty
before the timeout, every ship freed by its own follower's end rule). The "no DURATION-section ship outlives the next ENEMIES_CLEARED
section's last trigger" rows have **no error-level replacement** (*Layout lint*, **Known gap**). Helpers retired with
them: `level1_carrier_timeline.gd`, `level1_drone_concurrency.gd`, `level1_column_replay*.gd`, `scripts/measure-level1-columns.sh`;
`level1_slice_replay.gd` keeps only `section()` / `placed()`.

**The climax (there is no boss entity in it; the level's boss is in `station_assault`).** It is encoded entirely in
the layout's `CloudDescent` section.
Instead of a single boss node, the phase is an **`ENEMIES_CLEARED` section**: it opens with
a 5-ship ally escort arrowhead, then escalates through fighter sweeps, sniper crossfire,
ram surprises, and two **Heavy Gunship waves** (50.0 s, and a pair at 62.0 s; the heaviest ships of the section) interleaved
with drone screens. The gunships fly authored routes with their brains suspended and fire only on cues (level 1 cues only
`battery`, port then starboard; `cannon` and `rear_missiles` exist but no level-1 gunship uses them). The cues follow the hull's phase, so a
gunship at 60 % hull fires broadside walls wherever a healthy one fires bursts (`test_level1_patterns.gd`). Because the section
ends on `ENEMIES_CLEARED` (not a timer), the level will not complete until the enemy container is empty — the director's
`_wait_enemies_cleared()` polls it before advancing, and lint L8 `clears_in_time` checks that every route copy has left
by the section's last trigger plus its timeout.
`_on_level_complete()` then plays the debrief dialog, computes the final score/stars from
`ScoreTracker`, shows `gui/level_debrief.tscn`, persists to `MissionState`, and transitions
to the exit cutscene.

**`level_1.tscn` also carries static, non-wave children** — `PlayerFighter` (the `LaserWallWave` node
was removed in Phase 15 t20b: the director spawns the wall from the layout's `LASER_WALL` event) and (added for the log-records epic) one `InfoLogInteractable` instance (node name `LogRecord`,
see [global.md](global.md)) — parented directly under the level root at a resolved-pixel
`position`, never routed through `WaveManager`. A pickup or interactable spawned through
`WaveManager` would fire `ScoreTracker`'s `enemy_spawned`/`enemy_freed` bookkeeping (`_spawn_ship`
emits `enemy_spawned` for *any* `PackedScene`, and a spawned node with neither
`counts_in_wave` nor `counts_as_escape` defaults both to `true`), so collecting it would silently
misfire the wave-clear tally and the escape-combo penalty — static placement sidesteps that
entirely. `LogRecord`'s position is derived from the same design-space formula waves use, at
`t = 0` (`world_pos = Vector2(640, 360) + design_offset * ArenaCamera.WORLD_SCALE`), with the
derivation written as a `;`-comment in the `.tscn` file.

### Hazards

Source: `assault/scenes/hazards/`.

Hazards share `asteroid_base.gd` (`AsteroidBase`, which emits `died(world_position)` and
splits into shards) and include `big_asteroid/`, `small_asteroid/`, and `laser_ray/`
(telegraphed vertical laser columns lit by the level director). Asteroids are spawned by
`WaveManager` like enemies: in level 1 as route spawns of the layout, from code through
`WaveBuilder` (`b.big_asteroid()`, `b.small_asteroid()`). For per-hazard detail, see the source folders under `assault/scenes/hazards/<type>/`
(each has its `.gd` + `.tscn`).

`LaserRay` is also used **outside** the wave path, as a component: the race gauntlet instances it
with `race_hazard`/`loop`, and the retired space station's laser phase spawned it per volley. Its
`hit_mask_override` export was added for that second case; since Phase 15 t5 level 1's columns and all 12 rays of
`laser_wall.tscn` set it to 128 (player hurtbox): **level lasers hit only the player** (owner choice 10; a route ship cannot
dodge). They also set **`physics_clock`**: every phase (the warning, INIT and INCREASE with lengths read from the
`SpriteFrames`, the active span, DISSOLVE, the loop's OFF) is counted on the ray's own physics tick, a ray started on a tick
counts from the next one, and the re-hit timer runs on physics; static `LaserRay.lethal_window(warn, active)` gives the lethal
span from `start()` without instantiating anything. The race keeps the defaults (timers, full mask) — see
[`laser_ray/HAZARD.md`](../../../assault/scenes/hazards/laser_ray/HAZARD.md).

**Gravity Well (Phase 6 t6).** `assault/scenes/hazards/gravity_well/gravity_well.tscn` — a `GravityWell` (`class_name`, extends
`HazardField`; `gravity_well.gd` adds the `_draw()` radius ring and `glow_strength()`, `gravity_well_glow.gd` draws the inner
glow) with radius 420, core 90, pull 520, hull stress 5 / 0.5 s inside 150 px, over the t5 `swirl` sprite. No physics body, no
LOS block; stress bypasses `EnemyShield` and a plated Ram deflects it. See
[`HAZARD.md`](../../../assault/scenes/hazards/gravity_well/HAZARD.md); tests `tests/integration/test_gravity_well.gd`.

**Energy Anomaly (Phase 6 t7).** `assault/scenes/hazards/energy_anomaly/energy_anomaly.tscn` — a plain `HazardField` (`kind
&"anomaly"`) with radius 300, core 80, `tangential_force` 260 (an instance swirls the other way with −260) and the cycle
TELEGRAPH 1.0 s / ACTIVE 2.5 s / QUIET 3.0 s; `avoid_weight` 0.7, 0 while QUIET. Only ACTIVE swirls. Its sprite carries
`energy_anomaly_sprite.gd` (`EnergyAnomalySprite`), which follows `phase_changed` / `phase_progress()` for the look. See
[`HAZARD.md`](../../../assault/scenes/hazards/energy_anomaly/HAZARD.md); tests `tests/integration/test_energy_anomaly.gd`.

**Gravity Field (Phase 6 t17).** `assault/scenes/hazards/gravity_field/gravity_field.tscn` — a `GravityField` (`class_name`, extends
`HazardField`; `gravity_field.gd` adds the radius ring and the sprite fade over the last 0.5 s): radius 150, `movement_penalty` 0.4,
`duration` 3.5, `avoid_weight` 0.6, no pull or stress. A gravity bomb's `EnemyOrdnance._detonate()` leaves one at the blast point
through the deferred `spawn_into(Hazards.container(tree), …)` (no container → nothing; mines, pursuit bombs and a defused bomb leave
none). See [`HAZARD.md`](../../../assault/scenes/hazards/gravity_field/HAZARD.md); tests `tests/integration/test_enemy_ordnance.gd`.

**EMP Zone (Phase 9 t11).** `assault/scenes/hazards/emp_zone/emp_zone.tscn` — `EmpZone` (`Node2D`, `emp_seconds` 2.0) composing a child `Field`
`HazardField` (kind `&"emp_zone"`, radius 260, `avoid_weight` 0.6, cycle 1.0 / 0.25 / 4.75; never a `HazardField` subclass) and a code-drawn
`EmpZoneArt` (arming ring shrinking to 0.6 · radius, `EmpRing` on the pulse). On each TELEGRAPH → ACTIVE edge it makes one
`EmpPulse.emit(..., TARGET_ALL)`: the player, every enemy that answers EMP, and seekers. Scene-placed only (hub `TacticalSpace`, t13); no
Assault level holds one in Phase 9. See [`HAZARD.md`](../../../assault/scenes/hazards/emp_zone/HAZARD.md); tests `tests/integration/test_emp_zone.gd`.

**Wrecks, structures and debris (Phase 6 t10).** `assault/scenes/hazards/wreck/`: `Wreck` (`wreck.gd`, a `CharacterBody2D` on layer 1,
group `wrecks`) runs `wreck_small` / `wreck_medium` / `wreck_large.tscn` (r 13 / 25 / 40, HP 200, Open Space life 40 s) and the placed
`structure_satellite` / `structure_cargo_platform` / `structure_station_module.tscn` (HP 800, permanent). A wreck is two-sided cover: it
blocks bodies, `LineOfSight` (`blocks_line_of_sight()`), shots into its body-sized `HurtBox`, enemy rounds (`stops_enemy_rounds()`;
`enemy_bullet.tscn` masks 1152), the Sniper Shot (`stops_piercing()`) and the player's beam, which cannot cut it. Its `ContactHitBox` (1024,
damage 10) shares the body shape, so only a *drifting* wreck hurts, armed 0.6 s after entering the tree; it yields rather than keep
pushing into a ship. Assault drift is 60 px/s down until `ProjectileLifetime` (world rect + 30 s) ends it; `retire()` fades it out.
`DebrisFragment` (`debris_fragment.gd`, an `Area2D`, `debris_drift.tscn`) is a contact-only hazard (damage 8, no cover).
`WreckScenes.scene_for(size, explosive)` maps the three sizes (and returns `wreck_explosive.tscn` for any size when explosive). See [`HAZARD.md`](../../../assault/scenes/hazards/wreck/HAZARD.md); tests
`tests/integration/test_wreck.gd`.
**Capital wreck pieces (Phase 19 t10).** Nine scenes under `wreck/capital/` (r 50-65, HP 500, 45 s),
spawned as one ship's hull by `WreckScenes.spawn_capital(kind, ...)` with a shared `Wreck.piece_group`. `Wreck.solid_once_clear`
makes each a faint **ghost** (no body, hurtbox or contact; no sight or round stop; a hazard but never cover) until no ship is
within 8 px of it; `is_solid()`.
**The four heavy hulls crush wrecks (Phase 19 t12).** `HullCrusher` (`global/components/hull_crusher.gd`) under each breaks every
runtime wreck touching the hull (`Wreck.crush()`), and a placed structure only while the root answers `is_ramming()`; see
[global.md](global.md) → Hazards.
The four capital ships leave them on death (t11): `ShipConfig.capital_wreck` with `wreck_chance` 0.5 (Heavy Gunship), 0.75 (Carrier), 1.0
(Space Fortress, Dreadnought). `_maybe_leave_wreck()` spawns the pieces instead of one plain wreck, once; the two bosses call it from
`_finish_death()`, at the end of the death sequence.
**Wrecks from deaths (Phase 6 t11).** `ShipConfig` (group Hazards) gains `wreck_chance` / `wreck_size` (0 small, 1 medium, 2 large); the nine
`*_config.tres` carry the plan §2.9 values (Swarm / Razor 0, Fighter / Gatling 0.2 small, Sniper / Support 0.3 small, Missile Corvette / Ram 0.5
medium, Bomber 0.6 large). On death `BaseEnemy._maybe_leave_wreck()` (beside the explosion) needs a brain (legacy enemies leave none), a
`HazardContainer` (group `hazard_container`: now in `level_1.tscn` and `sector_hub.tscn`) and a positive chance, then rolls the **brain's seeded rng**;
with no container or chance 0 nothing is drawn. The wreck inherits 25 % of the ship's velocity and is attached with the deferred `spawn_into()`
(a real kill runs inside a bullet's `area_entered` flush). Alive cap: Assault 4, Open Space 8, enforced in `Wreck._ready()` as each runtime wreck enters
its container (`Wreck._enforce_cap()`; oldest by a static sequence number is `retire()`d; the pieces of one `piece_group` count as one entry and leave together), so two deaths in one frame cannot slip past it. Wrecks never
enter the enemy container, so `ENEMIES_CLEARED` is unaffected. Tests `tests/integration/test_wreck_spawning.gd`.
**Explosive wrecks (Phase 6 t12).** `ShipConfig.explosive_wreck_chance` (Bomber, Missile Corvette 0.5; others 0) is a second draw from the same seeded rng, only after a successful wreck roll and only when above 0; `WreckScenes.scene_for(size, true)` then returns `wreck_explosive.tscn` (a `Wreck` with `explosive`, HP 20). It goes off at HP 0 or 1.0 s after a ship's hurtbox overlaps its armed contact box: `Hazards.pulse_damage(110, 25)` by centre distance (both sides; a plated Ram deflects it), then a `ReactorField` (`reactor_field/`, r 90, 4 per 0.5 s for 2.0 s, no pull) through the deferred `spawn_into`. See [`HAZARD.md`](../../../assault/scenes/hazards/wreck/HAZARD.md) and [`reactor_field/HAZARD.md`](../../../assault/scenes/hazards/reactor_field/HAZARD.md); tests `test_wreck.gd`, `test_wreck_spawning.gd`.


**Minefields (Phase 7 t8).** `assault/scenes/hazards/minefield/` places `EnemyMine`s (hostility ALL, `placed`) as a visible structure with a warning
beacon; unlike a wreck, mines do not come from a death roll and are placed in the scene, not in `HazardContainer`. Mines register as `&"mine"` hazards, so
the Ph6 avoidance routes ships round them. See [`HAZARD.md`](../../../assault/scenes/hazards/minefield/HAZARD.md) and *Mines and the Mine Layer* above.

### Enemies

Source: `assault/scenes/enemies/`.

Each enemy type has its own folder with a scene, a `*_config.tres` (a `ShipConfig` carrying
HP, score value, fire pattern, etc.), and — for AI-driven ships — bespoke state scripts
(e.g. `razor_drone/razor_drone_brain.gd`). Roster: bomber, bonus_drone, razor_drone,
salvage_drone (`SalvageDroneBrain`, Phase 13 t10: Open Space-only reward object that flees, warps out unless hit and pays pickups; never combat, [`ENEMY.md`](../../../assault/scenes/enemies/salvage_drone/ENEMY.md)), mine_layer (`MineLayerBrain`, six-mine lines across the player's path, Ph7), defense_turret (`DefenseTurretBrain`, no mover, a static gun whose runtime-built `TurretMount` aims and fires, Ph8), missile_corvette (`MissileCorvetteBrain` + four rocket pools), support_ship (`SupportShipBrain`, unarmed repair / shield / escort), heavy_gunship (`HeavyGunshipBrain`, a modular gun platform: six `EnemyModule` parts on a `ModularHull`, broadside arcs and break-away boosts, Ph10 t4; one-way hull phases off its `Health` (a `PhaseDriver` ladder since Phase 18 t12, with `phase_snapshot()` and heat / crack hull overlays that show on a route too): overheat-and-vent through two weak-point vents that double a hit while open, then emergency boosts with a rear missile pod (open in Assault only while its budget runs) and a shielded nose cannon, t5; from overheat a second mount on each battery fires a broadside wall (Phase 18 t13); [`ENEMY.md`](../../../assault/scenes/enemies/heavy_gunship/ENEMY.md)), carrier (`CarrierBrain`, an armoured capital ship of seven `EnemyModule` parts whose core opens after three outer parts die and whose death is the carrier's; Open Space screen band and leash, an Assault crossing at a constant 90 px/s, Ph10 t6; a one-way `PhaseDriver` ladder with `phase_snapshot()` (Phase 18 t5): `screen` (breakable bubbles on engines and hangars, half speed inside the band) → `underway` at two outer parts lost (bubbles gone, batteries faster, the side beam armed) → `core_exposed` at three (core open, PANIC) → `overload` at core ≤ 40 % (cracked hull, burning exhaust, the ram); side batteries that each cover only their own side, a bow heavy cannon and a brain-ticked anti-approach `EnergyRing` (`carrier_pulse_ring.tscn`), t7; from `underway` a 900 px side beam on each gun part (`carrier_side_beam.tscn`, never both at once, under a two-at-once attack gate, Phase 18 t6); a PURSUIT missile bank beyond 450 px and an aft stern gun, both held until the core opens (Phase 18 t7); hangars (`CarrierHangars`) whose doors open, and make them hittable, 0.8 s before each launch of swarm drones / fighters (Open Space, every 9 s under caps 3 / 6) or swarm drones (Assault, once per hangar at 3.0 / 7.0 s), a wrecked hangar never launching again and PANIC launching each live one once more, t8; since Phase 18 t2 on the shared boss launcher, a lost gun making the hangar on its side launch once and the children escorts that die with the carrier; in `overload` a burning exhaust everywhere and a ram in Open Space only, Phase 18 t10; [`ENEMY.md`](../../../assault/scenes/enemies/carrier/ENEMY.md)), space_fortress (`FortressBrain`, Phase 11's 360 degree boss: an armoured ring hull r 176 with five ring batteries, a hangar, two shield generators whose `ShieldSector`s bubble the batteries and hangar of their half, and a core whose death is the fortress's; a four-phase `BossPhaseDriver` ladder (batteries, shields_exposed, core_exposed, critical) with `phase_snapshot()` for the IDEAS §25 gate; t5 built the shell; t6 its movement: the stronger sector turned to the player slower than a circling player, volley and critical spins, an Open Space combat zone it repositions round (away from the player, from `core_exposed`) with a hub idle and leash, and an Assault descent, hold and vertical bob with x fixed; t7 five battery mounts (spread, rapid pulse, heavy artillery, rocket battery on the corner diagonals, a sweep beam) under a two-at-once `attack_gate()`, a dead battery silencing its lane; t16 its geometry weapons, all brain-ticked: hull spoke beams (`HullBeams/Spoke0..3`, `fortress_spoke_beam.tscn`) in volleys that spin the hull from `shields_exposed`, an arena-control `EnergyRing` pulse (`fortress_pulse_ring.tscn`) from `core_exposed` and the precessing core bullet ring (`CoreRingPool` + a runtime `RadialAttackPattern`) in `critical`, EMP and death cancelling them with the root finishing their fade, gated for fairness and a measured Assault bullet density; t8 its bays (hangar drones, sector defenders, the critical surge); t9 its art (`assault/assets/sprites/enemies/space_fortress/`: hull, five distinct battery bases, hangar doors, generator shutters and core plating each closed / open / wreck, thrusters, the critical crack overlay; gate `test_fortress_sprites.gd`); [`ENEMY.md`](../../../assault/scenes/enemies/space_fortress/ENEMY.md)), dreadnought (`DreadnoughtBrain`, Phase 12's hunting boss: an armoured 208 × 448 hull of eight parts all vulnerable from the start, a generator bubble on core and engines, two phase tracks — hull hunting → critical, engines twin_engines → listing → crippled; t6 built the shell; [`ENEMY.md`](../../../assault/scenes/enemies/dreadnought/ENEMY.md)), gatling_interceptor, fighter, ram_corvette (`RamCorvetteBrain` predicted-intercept charge with a glowing wind-up, overshoot and wide turn + three breakable `ArmorPlate`s over a deflecting hull and an ARMOR contact profile), sniper (`SniperBrain` relocation cycle + `SniperTelegraph` + a pooled rail round with a `RailTrail`), swarm_drone. For the
catalogued stats and how to spawn each one, see the per-enemy detail in the source folders
under `assault/scenes/enemies/<type>/` and the consolidated
[enemy roster](../../enemy-roster.md).

#### Per-instance config resources

Every entity declares `@export var config: XConfig = load("res://.../x_config.tres")` and
`ResourceLoader` caches by path, so all instances of a type would otherwise share **one** config
object — the same one a test's `preload()` returns. `ShipConfig.privatise()` gives each entity a
`duplicate()` instead, called from `BaseEnemy._init()` **and** `_enter_tree()` (and the same pair on
`AllyFighter`, which is not a `BaseEnemy`). `_init()` covers writes made before `add_child`, which is
where `WaveManager` applies `initial_props`; `_enter_tree()` covers an override substituted in
afterwards and still lands before any child's `_ready()`, which a boss's behaviour children
depend on. Full reasoning: the `ShipConfig` section of [global.md](global.md). Pinned by
`tests/integration/test_config_instance_isolation.gd`.

**Difficulty rides the same hooks (Phase 16 t3).** `BaseEnemy.privatise_config()` also remembers the shared `.tres` as the shipped
values, and the first `_enter_tree()` resolves the difficulty (a `finish_route` child → Normal, so a route ship is always Normal; else
`difficulty_override`; else `EnemyDifficulty.current()`) and, off Normal, tunes the private copy through `EnemyDifficulty.apply()`
before any child's `_ready()`, then calls `_on_difficulty_applied(level)` for pool resizes. Normal writes nothing. Details: *Enemy
difficulty* in [global.md](global.md); gates `test_difficulty_seam.gd`, `test_difficulty_identity.gd`.

⚠️ **The object `load()`/`preload()` returns is still shared and must never be written** — that is
process-wide balance data. The per-instance copy is what `entity.config` holds, not what the loader
hands you.

**`space_fortress/`** is the odd one out: a multi-part **boss** rather than a wave enemy (Phase 11; it replaced the legacy
space station, whose folder, `WaveBuilder.space_station()` and tests were retired in Phase 11 t11). `SpaceFortress` (`extends
BaseEnemy`) is an **armoured ring hull** (r 176) over nine `EnemyModule` parts under `Modules` — five batteries, a hangar, two shield
generators and a core — coordinated by a `ModularHull`. The root answers `deflects_hit()` / `is_armored()` true and refuses all damage
(`armor_deflected`), so every player projectile crosses the hull to the parts; its root body is on layer 0 and answers
`is_laser_blocking()` false, so the mining laser is never blocked; **its death is the core's**. A `FortressBrain` drives the movement
phases and the geometry weapons, a `BossPhaseDriver` the four boss phases, `BossReinforcements` the escorts (into a
`<name>Escorts` container, scored through `EventBus.boss_escort_spawned`), and `BossDeathSequence` (`global/boss/`) the death
spectacle while the fortress itself owns the timer that frees the wreck. It is spawned by the **`station_assault`** section
of `level_1_layout.tscn`: one zero-delay wave holding one `LayoutMotion.OWN` spawn with no route. Behaviour,
numbers and gates: [`space_fortress/ENEMY.md`](../../../assault/scenes/enemies/space_fortress/ENEMY.md); the shared boss machinery:
[global.md](global.md).

The handoff to `planet_approach` needs **no director change**: `LevelDirector._wait_enemies_cleared()` polls the enemy container's
child count, so a boss that stays parented while it dies (and its escort container) holds `station_assault` open for free.
`tests/integration/test_level_1_sequence.gd` walks Level 1's real five-section sequence with a real fortress killed in the middle and
asserts it reaches `level_complete`; `test_level1_fortress_section.gd` replays the section. Two rules carried over from the station
stay load-bearing: **the boss owns `queue_free()`, not the sequence node** (a renamed `DeathSequence` costs only the explosions), and
**the `ExplosionEffect` is parented to the host, never to the sequence node** (one hop too deep puts every blast inside the spinning
hull). Pinned by `tests/integration/test_boss_death_sequence.gd`, `test_fortress_incoming_damage_paths.gd` and `test_space_fortress.gd`.

**`dreadnought/`** is the second boss (Phase 12, the fortress's opposite: it hunts). `Dreadnought` (`extends BaseEnemy`) is an **armoured
208 × 448 rectangular hull** (nose local +y, port local +x) over eight `EnemyModule` parts under `Modules`, all vulnerable from the start so the
player chooses the order: torpedo tube, missile rack and two broadsides (WEAPON), a shield generator whose one `ShieldSector` bubbles the core and both
engines, the core (**its death is the Dreadnought's**) and two engines. The fortress's armour, laser, death and EMP rules carry over unchanged. Because
the order is free it runs **two ordinary `BossPhaseDriver`s** on one host: `PhaseDriver` (hull: `hunting` → `critical` at core ≤ 35 %) and `EngineDriver`
(engines: `twin_engines` → `listing` → `crippled`), each entry forwarded to `DreadnoughtBrain.on_boss_phase(track, phase_id)`. Built in tasks: t6 the shell and `tests/helpers/dreadnought_fixture.gd`; t7 the movement (`DreadnoughtBrain` keeps its own heading and turns it at per-side rates: the Open Space hunt round a 700 px loiter orbit with jets and a leash, engine loss as a path property, the Assault stadium loop); t8 the weapons (rippling six-shell broadsides, the `MISSILE_FAN` rack, the `TORPEDO_TUBE`, the per-part gate with own-ordnance turn-taking); t9 the `EngineWake` hazard behind each live engine; t10 the critical ram (`RamCycle` and its `RamLane`, both in `global/boss/` since Phase 18 t8); t11 two Gatling Interceptors bursting from each wrecked weapon (`ON_OWN_DESTROYED` bays); t12 the measured Assault density; t13 hand-drawn modular art with wreck stumps and visual `DreadnoughtChunk`s; t14 hub draw 22 (far south-west). Spawn with `b.dreadnought()`; **not placed in a level**, and nothing was play-tested. Behaviour, numbers and gates: [`dreadnought/ENEMY.md`](../../../assault/scenes/enemies/dreadnought/ENEMY.md); pinned by `test_dreadnought.gd`,
`test_dreadnought_movement.gd`, `_weapons`, `_wake`, `_ram`, `_reinforcements`, `_density`, `_sprites` and `test_dreadnought_incoming_damage_paths.gd`.

**`LevelSection.enemies_cleared_timeout`** is the safety net for `ENEMIES_CLEARED`: seconds to
wait for `enemy_container` to empty before giving up. It defaults to `10.0` — the constant it
replaced, sized for "wait for the last stragglers to leave", which is what `cloud_descent` wants —
and `station_assault` sets `240.0` (the Space Fortress, Ph11 t10; it was 180.0 for the station), because there the fight *is* the section. On expiry
`LevelDirector` now **frees whatever is left** in the container before advancing, rather than
carrying it into the next section: a boss has no `RouteFollower`, so nothing else would ever
remove it, and `_wait_enemies_cleared()` polls that same container, so a leftover would block the
next `ENEMIES_CLEARED` section forever. Each freed child takes `ScoreTracker`'s escape path, so
timing out costs one combo penalty (x0.75) per leftover.

**How the wait actually polls.** `_wait_enemies_cleared()` loops on the container's child count (and, since Phase 15 t5,
`WaveManager.pending_count()`), each poll bounded by what is left of the timeout, so the timeout is tick-exact in physics time
(a 0.3 s timeout expires on the tick 0.3 s is used up), plus a 0.2 s settle in `_wait_seconds()` before `_advance()`. Both
helpers count summed physics delta (they used `Time.get_ticks_msec()` until t5) and create **no** `SceneTreeTimer`: the old implementation raced a `create_timer(poll_seconds)` against
`child_exiting_tree`, so every early return — which is the normal case, since a dying enemy ends
the poll on the next frame — abandoned a timer that kept ticking for the rest of the window and
leaked if anything tore the tree down first. Physics time is the level clock, so the waits agree
with the `WaveManager` at any `Engine.time_scale`. Pinned by
`tests/integration/test_level_director_polling.gd` and `test_level_clock.gd`.

### Race sub-mode

Source: `assault/scenes/race/` (high-level only).

The race sub-mode reuses the assault scene/background/effects stack but swaps the shmup
director for a **racing** one:

- **`race/core/race_director.gd`** owns the participant list and standings (sorted by
  `track_y`), the finish line, and the fail-on-player-death signal.
- **`race/core/race_world.gd`** implements a **track-space scroll model**: it scrolls the
  Track `Node2D` downward at the player's top speed (objects authored at negative Track-Y
  are encountered as the player advances) and maps each AI racer's `track_y` to a screen Y.
- **`race/core/`** also holds the shared racer chassis (`race_ship.gd`,
  `race_participant.gd`, `racer_state_machine.gd`, `racer_weapon.gd`, `sensors.gd`,
  `lateral_mover.gd`) and the side-wall/barrier collision pieces.
- **Lethal track-hazard system** (`race/core/hazard_system.gd`): hazards in group
  `race_hazards` expose a duck-typed contract (`danger_rect()`, `is_lethal_now()`).
  `HazardSystem` polls every ship vs every lethal hazard each frame and applies a
  **shield-bypassing one-shot** — player → `RaceDirector.fail_race()` (restart); AI →
  `RaceShip.apply_lethal_hazard()` (explode + eliminate = attrition). The same hazard data
  feeds AI avoidance: `sensors.gd` (`race_hazard_ahead()`, `safe_x()`) drives a pre-FSM
  **dodge reflex** in `race_ship.gd`. Hazard entities live in `race/track/`: breakable
  `RaceWall`, static `RaceAsteroid`, and pulsing `RaceLaser` (an inherited scene of the
  assault `laser_ray.gd` in `race_hazard`/`loop` mode — horizontal timing gate or vertical
  lateral band). See [RACE_HAZARDS.md](../../../assault/scenes/race/track/RACE_HAZARDS.md).
- **Laser timing & player throttle:** horizontal lasers can't be dodged — the AI brakes and
  crosses during the dark gap (`sensors.blocking_laser_ahead()` / `laser_should_brake()`),
  and the player has a **brake** (`race_brake`, Left Shift) that lowers their
  `RaceParticipant.cruise_factor` to slow and time the beam (`player_race_controller.gd`).
- **Trapped panels:** a wall authored within `panel_lunge` (650) ahead of a dash panel in
  its lane is rocket-or-die (the boost lunges you into it). `sensors.panel_is_trapped()`
  makes every AI panel-seeker refuse such panels (filtered in `nearest_panel_ahead()`).
- **Speed feel:** `race/ui/speed_streaks.gd` (a CanvasLayer overlay) draws vertical streaks
  whose speed/opacity scale with the player's `top_speed_fraction()`, and
  `player_race_controller.gd` adds a quick `Camera2D` zoom-out punch on each panel boost.
- **`race/track/`** holds furniture (dash panels, mines, obstacles, finish line) and the
  **lethal hazards** (`race_wall`, `race_asteroid` — [RACE_HAZARDS.md](../../../assault/scenes/race/track/RACE_HAZARDS.md));
  **`race/ui/`** the race HUD, and **`race/player_race_controller.gd`** /
  `race_level_config.gd` the player input + level wiring.

Each AI rival has a **bespoke FSM** under `assault/scenes/race/racers/<name>/states/`.
Rather than re-document each here, see the per-racer design docs:
[bogomol](../../../assault/scenes/race/racers/bogomol/RACER.md) ·
[booster_gold](../../../assault/scenes/race/racers/booster_gold/RACER.md) ·
[fang](../../../assault/scenes/race/racers/fang/RACER.md) ·
[isac](../../../assault/scenes/race/racers/isac/RACER.md) ·
[pacer](../../../assault/scenes/race/racers/pacer/RACER.md) ·
[reacher](../../../assault/scenes/race/racers/reacher/RACER.md).

### GUI

Source: `assault/scenes/gui/`.

The HUD and overlays are pure **view** layers — they subscribe to `EventBus` and own no
game logic:
- `hud_score_widget.gd` — top-right score + combo readout (tweened), driven by
  `EventBus.score_changed` / `combo_changed`.
- `score_popup.gd` / `score_popup_spawner.gd` — floating "+N" popups from
  `EventBus.score_event`.
- `health_shield_bar.gd`, `overheat`'s `overheat_bar.gd` (under `player/`) — vitals.
- `weapon_selector.gd` / `weapon_chip.gd` / `ability_chip.gd` — current weapon/ability
  indicators. `WeaponChip` follows `WeaponState.weapon_changed`, shows `EMPTY` and `icon_empty_slot.png` for no main
  weapon (`mode == null`), and otherwise draws
  `WeaponModeResource.icon`, set in each `assault/scenes/player/weapons/modes/*.tres`. That field
  is the single id → icon map: the ship menu's main-weapon column reads the same one. There used
  to be a second, hard-coded map in `player_menu.gd` keyed on a mode id that no longer existed;
  `tests/integration/test_weapon_unlock_sources.gd` now asserts every mode ships with an icon.
- `game_over.gd` — death overlay (spawned by the player; pauses the tree).
- `level_debrief.gd` — end-of-level score/stars breakdown screen.

---

## Links

- [Global module](./global.md) — shared components (PlayerBase, Health/HurtBox/HitBox,
  BulletPool, EventBus, UpgradeState/ShipModuleState, ArenaCamera).
- [Enemy roster & WaveBuilder reference](../../enemy-roster.md)
- [Scoring](../../game/systems/scoring.md)
- [Assault spawning & scoring internals](../../assault-spawning-scoring-internals.md)
- [Bullet pool](../../BULLET_POOL.md)
- Race racer designs:
  [bogomol](../../../assault/scenes/race/racers/bogomol/RACER.md) ·
  [booster_gold](../../../assault/scenes/race/racers/booster_gold/RACER.md) ·
  [fang](../../../assault/scenes/race/racers/fang/RACER.md) ·
  [isac](../../../assault/scenes/race/racers/isac/RACER.md) ·
  [pacer](../../../assault/scenes/race/racers/pacer/RACER.md) ·
  [reacher](../../../assault/scenes/race/racers/reacher/RACER.md)
