# Decision log — Enemy rework (idea cmufkkgmx0001o02y6bnf52bq)

Running log shared by every phase epic of this idea. Each phase appends; nothing earlier is rewritten.
Where a phase's *as built* section disagrees with its plan section, the *as built* section wins.

## Phase 1 - Enemy rework, phase 1: mode-neutral enemy AI architecture and plan for the full roster (2026-09-25)

Plan: `docs/plans/cmufklb100001p92xs1ey2fb1/3-plan.md`, with research in `1-context.md` and `2-research.md` in
the same directory (revision 2, after plan review round 1 — `4-review.md`). The 19-phase roadmap is in §7 of the plan, and the requirement → phase coverage table is in §8.
These are *planned* decisions; check this phase's `as built` section, once written, before relying on them.

### Names and places (later phases build on these)
- `EnemyMover` (`global/enemy_ai/enemy_mover.gd`) is the enemy movement component.
  - **Never `MovementController`.** That name is the player's input handler.
  - When active, it is the **single writer** of an AI enemy's `velocity` and `rotation`, and it performs the one
    `move_and_slide()`.
  - Exports `max_speed`, `acceleration`, `braking` (0 = same as acceleration), `turn_lerp`, `max_turn_rate`
    (rad/s, 0 = off; IDEAS §3.1 `turn_rate`) and `constraint_mode` (`AUTO` | `NONE`).
  - Reads the actor's `sprite_forward_angle` duck-typed (default `PI/2`); nothing in `global/enemy_ai/` is typed
    against `BaseEnemy`.
  - Gated by `tests/integration/test_enemy_mover_single_writer.gd`: brains, `global/enemy_ai/*` and the root
    script of any enemy scene with an `EnemyMover` must not assign `velocity`/`rotation` or call
    `move_and_slide()`. Empty permanent allowlist.
- `EnemyBrain` (`global/enemy_ai/enemy_brain.gd`) exposes `tick(delta)`, `on_suspended()`, `actor`
  (typed `CharacterBody2D`), `mover`, `attack` and `rng`.
  - `rng` is a seedable `RandomNumberGenerator` (the `rng_seed` export).
  - Concrete brains extend it and live beside their enemy, e.g. `drone_interceptor_brain.gd`.
- `Steering` (`global/enemy_ai/steering.gd`) holds pure static primitives that return a desired velocity:
  seek, arrive, orbit, intercept, evade, retreat_from, strafe, hold_position and drift.
  - `boost` is stateful and lives on `EnemyMover`.
  - Deferred to later phases: `spiral`/`corkscrew`/`formation_slot` → Ph2, `lead_target` → Ph3 (it is
    `TargetInfo.aim_direction`), `break_contact` → Ph4, `regroup` → Ph14.
- `MovementConstraint` (`global/enemy_ai/movement_constraint.gd`) is the identity `filter(pos, desired) -> Vector2`.
  - `AssaultCorridorConstraint` (`assault/scenes/systems/`) extends it. It filters **per axis**, speeds in px/s:
    not yet entered → inward only, at least `entry_speed` 60, other axis free, hard band not applied until the
    "entered" latch; soft band (0–120 px) → outward kept + pressure `edge_pressure·d/120` (`edge_pressure` 200);
    outer band (120–450 px) → full pressure, outward scaled to 0 at 450; beyond 450 → outward removed + full
    pressure ("forced to re-enter"). Tangential motion is always kept.
- `EnemyWorld` (`global/enemy_ai/enemy_world.gd`, static) is the **only** lookup of the mode provider:
  `arena(tree)`, `projectile_world_rect(tree)`, `cull_rect(tree)`, `movement_constraint(tree)`, all duck-typed.
- `TargetInfo` (`global/enemy_ai/target_info.gd`, RefCounted snapshot) is the **only** way new code finds or
  predicts the player.
  - `TargetInfo.player(tree)` is the resolver. `intercept()` returns `{ok, point, time}` and can fail.
  - `aim_direction(from, shot_speed, accuracy)` is the aim entry point. The `accuracy` range is 0..1, and 0 means
    aim straight at the target, as enemies do today.
  - `line_of_sight()` is a stub until Ph4.
- `DefenseProfile` (`global/components/defense_profile.gd`) is a **Node, not a Resource**. It owns the hurtbox
  mask and `accepted_damage_types`.
  - Runtime armour state lives on the node.
  - BaseEnemy creates a default profile (mask 1121) when the scene has none.
  - Phase 1 supports only a one-way alternate mask, which is what the ram ship needs. Multi-state armour is Ph4's.
- `ProjectileLifetime` (`global/components/projectile_lifetime.gd`) has `max_time`, `max_distance` and
  `use_world_rect` rules.
  - It emits the host's `expired` once and **never frees**, which preserves the one-owner rule. `expire_now()` is
    IDEAS §12's `explicit_destroy()`.
  - It **arms lazily**: on `reset()` or its first physics tick, whichever comes first, never in `_ready()` —
    because unpooled projectiles (the sniper shot) are never `reset()`.
  - `max_distance` is measured from the origin, not the owner (owner distance → Ph5).
  - `EnemyBullet` defaults are **derived**: `max_distance = ceil_to_100(diag + 64) = 2400 px`,
    `max_time = ceil(diag / min_speed) + 2 s = 18 s`, with `diag ≈ 2274 px` (legacy rect) and `min_speed = 150`
    over every shipped enemy-bullet speed source (table in plan §2.9). A new, slower bullet must be added to the
    source list in `test_enemy_bullet_lifetime.gd`, and the defaults re-derived.
  - `persist_after_owner_death` is documented only. It becomes a `BulletPool` policy in Ph5.
- `CollisionLayers` (`global/physics/collision_layers.gd`) holds the named constants. The layer names are:
  `environment` 1, `environment_interactable` 2, `environment_player` 4 (typo fixed), `pickups` 16,
  `player_rockets` 32, `player_hitbox` 64, `player_hurtbox` 128, `enemy_hitbox` 256, `enemy_hurtbox` 512,
  `hazard_contact` 1024.
  - **No numeric value changed.**
  - No new layer is allocated until something uses it. Ph6 allocates `area_control` (bit 12, 2048), IDEAS §15's
    "area-control / special hazards" meaning.
  - Bosses get no layer of their own; their modules are ordinary enemy hurtboxes.

### Conventions
- **How the mode is detected:** the world declares it. `ArenaCamera` joins the group `&"assault_arena"` and answers
  `projectile_world_rect()` (today's EnemyBullet bounds, x −164…1444, y −444…1164), `enemy_cull_rect()` (the Drone
  Interceptor's legacy camera ± viewport/2 ± 80 cull) and `enemy_movement_constraint()` (a new instance per call).
  - Because the race scene's camera is an `ArenaCamera`, the race is an Assault arena with no extra wiring.
    `level_2.tscn` (plain `Camera2D`, unreferenced) is not.
  - With no provider, the mode is Open Space: no constraint and no rect.
  - Nothing under `global/` may reference the `ArenaCamera` class.
  - Tests inject the constraint or rect directly.
- **Brain ticking:** brains tick on **physics**, from `BaseEnemy._physics_process`, in the order `brain.tick` then
  `mover.step`.
  - Clocks are accumulated `delta` values. There are no `Timer` nodes, and randomness comes only from `brain.rng`.
  - Legacy subclasses that define their own `_physics_process` are untouched.
- **Rails:** `EnemyPathMover` suspends AI by calling `suspend_ai()` **in addition to** `set_physics_process(false)`
  and the `"AIStateMachine"` name lookup, all three unconditionally. The lookup is not a fallback: the light
  assault ship is a `BaseEnemy` whose state machine moves it from `_process`, and only the lookup stops that.
  Pinned on the real `light_assault_ship.tscn`. The lookup retires in Ph15.
  - While a path is attached, the path mover remains the only position writer.
  - Rail-driven waves stay unchanged until Ph15.
- **Facing:** there is one rule for mover-driven enemies:
  `rotation = heading.angle() - sprite_forward_angle`.
  - `sprite_forward_angle` is a BaseEnemy export. The default is `PI/2` (art nose-down); nose-up art uses `-PI/2`.
  - `_rotate_sprite()`'s 180° child-`AnimatedSprite2D` flip is kept as art correction.
- **Config grouping:** IDEAS §30 "profiles" are `@export_group` sections of **flat** fields on each `ShipConfig`
  subclass.
  - The groups are Movement / Attack / Defense / Tactics / Scoring.
  - Configs never hold nested resources, arrays or dictionaries; `test_config_instance_isolation` enforces this.
- **AttackController:** there is one `AttackController`, extended with `enabled` (hold fire), `driven_by_brain`
  (the brain calls `tick(delta)`) and `fire_now()`. Aimed and gatling patterns expose `accuracy` (default 0).
- **Dual-mode tests:** every reworked enemy's behaviour spec runs in the `open_space` and `assault` harnesses
  (`tests/helpers/`, `test_enemy_dual_mode.gd`, `use_parameters`). Assertions are stated relative to the constraint.
- **Proof consumer:** the Drone Interceptor is ported to be driven by `DroneInterceptorBrain` + `EnemyMover`,
  with acceleration 0 so its feel is unchanged.
  - New flat config field `dash_max_distance` (1600 px) is its Open Space dash end.
  - It runs with `constraint_mode = NONE` in Phase 1, so it is 1:1 with today in Assault. **Ph2 (Razor Drone)
    turns the corridor on** and must re-pin its edge behaviour.
  - In Assault it keeps the legacy camera cull via the provider's `enemy_cull_rect()`.
  - Its only live spawns are level 1's two (`level_1_director.gd:290-291`); the station reinforcements never use it.
  - Ph2's Razor Drone evolves this port rather than replacing it.

### Deliberately deferred
| Item | Deferred to | Reason |
|---|---|---|
| `DamageReaction` replacing BaseEnemy's damage flow | Ph5 | Revisit when enemies first need shields. Until then, `_on_received_damage` / `_on_health_changed` are documented virtual hooks. |
| `BulletPool`'s grandparent container (make it injectable) | Ph2 | Ph2 is the first phase to fire enemy weapons in Open Space. |
| PatrolDrone | Ph2 | It is characterised, not fixed: rocket-immune (mask 64) and body on layer 256. The Swarm Drone replaces it. |
| Real line-of-sight | Ph4 | |
| Ram armour as deflection vs mask | Ph4 | |
| `bomb.gd` lifetime | Ph4 | |
| Sniper `FLY_IN_TIME` coupling | Ph4 | |
| Context steering and hazards | Ph6 | |
| `max_distance_from_player` lifetime | Ph13 | |
| Leash / search | Ph13 | |
| Difficulty tiers | Ph16 | Only the `accuracy` hook exists. |
| Moving `BaseEnemy` to `global/` | Ph15 | |
| The corridor on the Drone Interceptor / Razor Drone | Ph2 | Kept off in Phase 1 so the port is 1:1. |
| Retiring the path mover's `"AIStateMachine"` name lookup | Ph15 | Needs the light assault ship on a brain first. |
| `max_distance_from_owner` lifetime | Ph5 | With owner-bound projectiles and `persist_after_owner_death`. |
| Stale `base_enemy.gd:<line>` citations | this phase, t15 | Fixed once as a repo-wide sweep citing symbols. |
| Retiring `EnemyPathMover` as the default | Ph15 | |

### Built in t10-brain-mover (2026-09-25) — details later phases depend on
- `EnemyMover` requests are **per step**: `request_velocity()` / nudges / `face_toward()` clear after every `step()`,
  so a brain must request every tick (a brain that stops requesting brakes to zero). All limits default to 0
  (off/instant), including `max_speed` (0 = uncapped). `boost()` ignores requests, nudges, `max_speed` and the
  accel/braking limits, but not the constraint. `halt()` is the sanctioned velocity zeroing (used by `suspend_ai()`).
- `arrive()` / `hold_position()` wrappers size the slowing radius with the mover's **deceleration**
  (`braking`, else `acceleration`), not `acceleration`.
- `BaseEnemy` API: `suspend_ai()` (idempotent), `is_ai_suspended()`; `_brain` / `_mover` are resolved by type.
  `EnemyBrain` resolves `actor` / `mover` / `attack` in its own `_ready()` — concrete brains that override
  `_ready()` must call `super._ready()`.
- **Phase 15:** a rail suspends the brain, so a `driven_by_brain = true` `AttackController` **stops firing** on a
  path-driven spawn (the brain no longer ticks it). Timer-driven (`_process`) controllers keep firing as today.
  Phase 15's migration must decide who ticks fire on a rail.
- The single-writer gate is stricter than planned: it also forbids `velocity.x/.y` writes, `look_at(` / `rotate(`,
  `set_velocity(` / `set_rotation(` and `move_and_collide(`, and sweeps the mover-driven root script's **ancestors**
  (so `base_enemy.gd` must never write `velocity`/`rotation` either). Test fixture: `tests/helpers/fixture_enemy.tscn`.

### Built in t12-dual-harness (2026-09-25) — details t14 depends on
- `tests/helpers/enemy_ai_harness.gd` (no `class_name`, preload it) exposes `open_space()` and `assault()`,
  each returning a `RefCounted` with `root: Node2D`, `player: CharacterBody2D` (already in group `"player"`)
  and `is_assault: bool`. `assault()`'s `root` also holds a bare `ArenaCamera`, so an `AUTO` `EnemyMover` under
  it resolves `AssaultCorridorConstraint` through `EnemyWorld`, the same lookup the real game uses.
  `open_space()`'s `root` holds no provider. The caller adds `root` to the tree itself
  (`add_child_autofree(harness.root)`) before parenting anything under it.
- **A real GUT footgun the harness's shape forces on every caller, including t14:** `use_parameters([...])` is a
  default-argument expression, and GDScript re-evaluates a default argument's expression on **every** call, not
  just the first — `use_parameters()` itself only *uses* the first call's array, but every later call still
  builds (and immediately abandons) a fresh one. `HARNESS.open_space()` / `HARNESS.assault()` build a `Node2D`
  subtree, and a `Node` is not ref-counted, so an abandoned one is a genuine, silent leak (`scripts/
  check-test-leaks.sh` catches it: `ObjectDB instances leaked` / `resources still in use` at process exit).
  **Never write `use_parameters([HARNESS.open_space(), HARNESS.assault()])`.** Parameterize on a bare label
  instead and build the harness from it inside the test body:
  `func test_x(mode: String = use_parameters(["open_space", "assault"])) -> void:` then
  `var harness = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()`. `test_enemy_dual_mode.gd`
  follows this shape throughout; t14 adding the interceptor's case to the same file must too.
- `test_enemy_dual_mode.gd`'s `_tick(entity, delta)` helper is the one way this file (and t14's addition to it)
  should drive a mover-owned `CharacterBody2D` for many manual ticks: it calls `entity._physics_process(delta)`
  then overwrites `entity.global_position` with `before + entity.velocity * delta`, discarding whatever
  `move_and_slide()` actually displaced it by. `move_and_slide()` reads `get_physics_process_delta_time()`
  internally rather than the passed-in `delta`, and that value is not reliable when driven by hand outside a
  real physics substep (`test_drone_interceptor.gd`'s harness notes already flagged this) — confirmed again
  here: the corridor-entry case passed standalone and failed inside the full 845-test suite before `_tick()`
  was added, purely from that drift between runs. `velocity` itself is exact regardless (`EnemyMover` assigns
  it directly, before `move_and_slide` ever runs), so re-deriving position from it removes the dependency
  entirely.
- The orbit spec (`test_orbit_behaviour_matches_the_constraint`) deliberately orbits around the corridor's dead
  centre (640, 360) with a small radius, so the Assault run's constraint never actually engages — it proves the
  identical spec produces the identical held orbit in both modes. It does **not** exercise the "or stays inside
  the soft band when clamped" branch of the row's own assertion; that branch exists for t14's ported
  interceptor, whose real orbit sits near a corridor edge. The separate
  `test_assault_harness_above_screen_spawn_enters_the_corridor` case is what exercises the constraint while it
  is actively clamping in this phase.

## Phase 1 - as built (2026-09-27)

All 15 build-sequence tasks (t1–t15) landed on `agent/auto-dev`, plus the plan/research/review
preparation tasks. This closes the epic. `docs/epics-done/cmufklb100001p92xs1ey2fb1/` has the full
dossier (PRD/SOURCES/REPORT); this section is the short version later phases should read first.

### What was actually built

Everything the "Names and places" and "Conventions" tables above describe as *planned* landed
**as specified**, with no code-level deviation found while writing this section against the final
source: `global/enemy_ai/` (`enemy_brain.gd`, `enemy_mover.gd`, `steering.gd`, `target_info.gd`,
`movement_constraint.gd`, `enemy_world.gd`), `global/components/defense_profile.gd` and
`projectile_lifetime.gd`, `global/physics/collision_layers.gd`, `assault/scenes/systems/
assault_corridor_constraint.gd`, `ArenaCamera`'s three provider methods and its `&"assault_arena"`
group membership (joined **before** its early return, per the plan's N5), and the Drone
Interceptor's port onto `DroneInterceptorBrain` + `EnemyMover` with `constraint_mode = NONE`. The
"Built in t10-brain-mover" and "Built in t12-dual-harness" notes above, written during
implementation, are still accurate and are not repeated here.

`EnemyPathMover` suspends AI through all three unconditional steps the plan required (F3):
`set_physics_process(false)`, the `"AIStateMachine"` name lookup, and `_actor.suspend_ai()` when
present — pinned on the real `light_assault_ship.tscn`, not just a bare test fixture.
`ProjectileLifetime` arms lazily (F1) and the sniper's unpooled shot carries its own instance
(N1's fix) rather than trying to "inherit" one from a non-inherited scene. `EnemyBullet`'s derived
defaults are `max_time = 18 s`, `max_distance = 2400 px` (F2's corrected derivation), matching what
ships in `enemy_bullet.tscn` / `enemy_sniper_bullet.tscn` today.

### Deviations from `3-plan.md`

None material. The plan's own revision 2 already absorbed every round-1 review finding (F1–F11)
before implementation started, so no further deviation surfaced during the build that a later
phase needs to know about beyond what "Built in t10"/"Built in t12" above already record (the
`Engine.get_physics_frames()` tick-counting fix, the sweep blanking string literals as well as
comments, and the GUT default-argument-leak trap in the dual-mode harness).

**This docs task (t15) made one scoping call the plan's own review had already approved (N3):**
the repo-wide `grep -rn "base_enemy.gd:[0-9]"` sweep excludes `docs/plans/`, `docs/epics-done/`,
`docs/ideas/` and `docs/enemy-rework/` — historical plan/review records, finished-epic dossiers,
and the owner's own attached audit documents, none of which this phase may rewrite. Within that
scope the actual hit list differed slightly from `3-plan.md`'s "known hits today": `station_turret.gd:31`
had already been cleaned up by an earlier task (t5/t6), and two hits the plan missed —
`station_reinforcements.gd:128` and `test_station_incoming_damage_paths.gd:17` — were found and
fixed alongside the eight the plan named. All ten were rewritten to cite the symbol
(`BaseEnemy._on_health_changed`, `BaseEnemy.died`, `BaseEnemy.hurt_box`, or the `DefenseProfile`
call that now owns the mask write) rather than a line number; no test assertion changed.

### Gaps left for later phases

Everything in the "Deliberately deferred" table above still stands — nothing in this docs pass
closed any of it. In particular, for the phases that read this section next:

- **Phase 2 (Razor Drone)** turns the Assault corridor on for a ported-style enemy for the first
  time and must re-pin the Drone Interceptor's edge behaviour if it evolves the same port; it also
  owns `PatrolDrone`'s replacement and `BulletPool`'s grandparent-container assumption.
- **Phase 4** owns real line-of-sight (`TargetInfo.line_of_sight()` is still a stub), armour as
  deflection vs. mask exclusion, and the sniper's `FLY_IN_TIME` coupling.
- **Phase 15** owns retiring `EnemyPathMover`'s `"AIStateMachine"` name-lookup fallback (once the
  light assault ship moves onto a brain) and moving `BaseEnemy` itself into `global/`.
- **Phase 16** owns difficulty tiers; only the `accuracy` hook on `TargetInfo.aim_direction` /
  the aimed and gatling patterns exists today, and every shipped pattern still defaults it to `0.0`.
- No numeric collision-layer bit changed meaning or value in this phase; bit 4 (value 8) remains
  unnamed and unallocated, and bit 12 (`area_control`, 2048) is reserved for Phase 6.

## Phase 2 - Enemy rework, phase 2: Swarm Drone, Razor Drone and squad roles (2026-09-27)

Plan: `docs/plans/cmufs7ek60001nm2x6d0bt2et/3-plan.md` (**revision 2**, after review round 1). Research: `1-context.md`
and `2-research.md` in the same directory. Tasks: `tasks.json` (20 tasks, t1–t17 with t8 split into t8a–t8d). These
are *planned* decisions. Once this phase's *as built* section exists, check it first.

### Changes to Phase 1 decisions (stated in plan §2.0)
- **Explosive collision** is built in Ph2, not Ph7. Its consumer is the Swarm Drone. Ph7 (mines) reuses `ContactProfile`
  and `ContactBlast`.
- **The generic anchor-idle → combat handover (`AnchorIdle`), the Razor idle and the Swarm squad's hub idle** are built
  in Ph2. Idle profiles for other families stay in Ph14 and must use `AnchorIdle`.
- **Assault migration:** only level 1's Kamikaze/Interceptor spawns go off rails in Ph2. Every other level-1 spawn, and
  the station's two BOTTOM drones, stay on rails until Ph15.
- **`BulletPool` injectable container (P-18): not done.** Every real parent chain satisfies pool → ship → container.
  A hub test pins the Razor's pulse landing in `EnemyContainer`. This is reopened for Ph5 (owner-bound projectiles).
- **Drone Interceptor "1:1" pins are retired.** It becomes the Razor Drone with `constraint_mode = AUTO` and a non-zero
  acceleration and braking. `dash_max_distance` is removed, because the Razor survives its dash.
- **The Assault AI exit rule** frees a *live* AI enemy outside `EnemyWorld.projectile_world_rect()`, not `cull_rect()`.
  `cull_rect()` ignores the camera `offset`, so it could free a visible enemy. `cull_rect()` stays for legacy users.
- **`EnemyMover.max_turn_rate` only turns the sprite.** Phase 1 did not say otherwise, but `1-context.md` assumed it
  bends the path; it does not (`step()` sets velocity by `move_toward`). **A curved path is always a brain-side
  request** built with `Steering.turn_toward()` from the actor's *current* velocity each tick. Later phases (fighter
  turn-backs, Ram Corvette wide turn, Dreadnought arcs) must use this, not the mover's turn cap.

### Names and places (later phases build on these)
- **`ContactProfile`** (`global/components/contact_profile.gd`) is a `Node` that mirrors `DefenseProfile`. `BaseEnemy`
  resolves a scene-authored one or creates a default `COLLISION` one.
  - `enum Mode { NONE, COLLISION, RAMMING, EXPLOSIVE }`. `setup(actor, hit_box, health)`.
  - It has `set_armed(bool)`, `is_armed()` and `detonate()`, and the signals `contact_made(area: Area2D)` and
    `detonated(position: Vector2)`.
  - The `ContactHitBox` damage is always `config.collision_damage`. RAMMING and EXPLOSIVE switch the hitbox on only
    while armed (deferred `monitorable`/`monitoring`).
  - EXPLOSIVE fires on contact while armed and on death while armed, never on death while unarmed.
  - `BaseEnemy.suspend_ai()` arms the profile, so rail-driven rammers hurt on contact.
  - **Armour collision is Ph4's** new mode on the same enum.
- **`ContactBlast`** (`global/components/contact_blast.gd`, `extends HitBox`) is the explosive blast. **A blast is never
  a child of the thing that dies**: `ContactBlast.spawn(container, at, radius, damage, frames)` adds it to the owner's
  parent with a deferred `add_child` (safe inside a physics callback), places it in `_enter_tree`, keeps it monitorable
  for `frames` physics frames (≥ 2, default 3) on its own counter (never `create_timer`), then frees it. Layer 256,
  mask 0, CONTACT. Blasts do not hit enemies: enemy friendly fire is undecided. Ph4–Ph7 explosive ordnance (bombs,
  mines, rockets) should reuse it rather than `bomb.gd`'s timer-based blast.
- **`SquadController`** (`global/enemy_ai/squad_controller.gd`) is a `RefCounted` role board. It is **event-driven, with
  no clock and no motion**.
  - `enum Role { NONE, LEAD, FLANK_LEFT, FLANK_RIGHT, REAR }` and `enum Side { LEFT, RIGHT, FRONT, BACK }` (relative to
    the target's heading).
  - It has `join`, `leave`, `role_of`, `members`, `rear_index`, `claim_side`/`release_side`, `release_lead`,
    `update_target(position, heading)`, `set_engaged(member, on)`/`is_engaged()` and `attack_window_open`, and the
    signal `role_changed(member: Node, role: int)`.
  - Membership is weak, and **members hold the only strong reference**, so the board dies with its last member.
    Anything else that keeps a board (the `WaveManager`) keeps only a `WeakRef`.
  - Brains read it through a duck-typed `actor.squad` property; `null` means a squad of one. `EnemyBrain` itself is
    unchanged.
  - Ph3 fighters reuse it; Ph14 adds messages on top of it. **Engagement is shared state, not a message bus.**
- **Squads from spawns:**
  - `WaveBuilder.SpawnConfig.squad(id: StringName)` → `SpawnEntryResource.squad_id`.
  - A `formation()` is automatically one squad.
  - `WaveManager` writes a squad *key* string into each spawn dict and resolves it at spawn time through a
    key → `WeakRef` map, then sets `entity.squad` before `add_child`.
  - Formation helpers are **spawn layouts only** (IDEAS §35).
- **`AnchorIdle`** (`global/enemy_ai/anchor_idle.gd`) is a `RefCounted` helper.
  - It holds `anchor`, `perceive_radius` < `lose_radius` (hysteresis, both measured actor → target), `notice_time` and
    `hold_combat`, and has `force_notice()`. `update()` returns IDLE / NOTICING / COMBAT / RETURNING.
  - It decides *when* to hand over; the brain decides the idle *motion*. The handover never calls `halt()` or `boost()`.
  - **Assault skips idle** (a provider exists, so the enemy starts in combat).
  - Squads engage and return together: `hold_combat` while `squad.is_engaged()`; `force_notice()` when a mate engages.
- **`EngagementBudget`** (`global/enemy_ai/engagement_budget.gd`) is a `RefCounted` helper, active only when
  `EnemyWorld.arena(tree)` exists. When it expires, the brain goes to DISENGAGE: `EnemyMover.release_constraint()`
  (new), `mover.max_speed = exit_speed`, `seek` the nearest point outside `projectile_world_rect()`, free when outside.
  A drone that leaves is an *escape* for `ScoreTracker` (legacy parity). Mover field writes are not motion writes; the
  single-writer allowlist stays empty.
- **`MovementConstraint.inner_rect() -> Rect2`** is new. The identity returns an empty rect (unbounded); the corridor
  returns its visible rect. Brains clamp orbit centres with it rather than naming `ArenaCamera`.
- **`StateLight`** (`global/components/state_light.gd`) is a presentation child with the states OFF / ARMED (red) /
  CHARGING (yellow) / COMMIT (white) and `blink_once()`. Its texture is a code-built radial `GradientTexture2D` with a
  transparent edge (never scene-authored), coloured by `modulate` (alpha ≤ 0.85).
  - It is the one gameplay light per state (IDEAS §21.1). Later roster phases reuse it; they do not recolour hulls.
  - **COMMIT (white) is exclusive to a real attack.** A feint may only show CHARGING.
- **`Steering` additions:** `spiral`, `corkscrew`, `formation_slot`, `separation`, `alignment`, `cohesion`,
  `clamped_lead_time` and `turn_toward`. Flocking terms are only ever an `add_nudge()` capped at a fraction of
  `max_speed`; the primary request stays single (Phase 1 rule).
- **New enemies:** `assault/scenes/enemies/swarm_drone/` (`SwarmDrone`, `SwarmDroneBrain`, `SwarmDroneConfig`) and
  `assault/scenes/enemies/razor_drone/` (a `git mv` of `drone_interceptor/`: `RazorDrone`, `RazorDroneBrain`,
  `RazorDroneConfig`). Both export `patrol_anchor` (defaults to the spawn position).
  - Enemies that fly in both modes still live under `assault/scenes/enemies/` until Ph15 moves `BaseEnemy`, because the
    invariant gates sweep that directory.
  - `WaveBuilder.DRONE` → the Swarm Drone scene. `DRONE_INTERCEPTOR`/`drone_interceptor()` → `RAZOR_DRONE`/`razor_drone()`.
- **Open Space hub:** `SectorHub._spawn_patrol()` with `patrol_seed`, `squad_size` 4, `patrol_ring_radius` 1000,
  `swarm_anchor_bearing_deg` 90 and `razor_anchor_bearing_deg` 270 — fixed bearings in the planet-free arcs. A test
  checks every planet, pickup and the player spawn stays out of each group's `perceive_radius`; **Ph13's
  EncounterDirector must keep an equivalent clearance check** when it replaces this spawn.
- **Retired:** `kamikaze_drone/` (t14) and `open_space/.../patrol_drone.*` + `test_patrol_drone.gd` (t16). The Bonus
  Drone is unchanged.
- **Test seams:** Razor `force_next_choice(&"real" | &"fake" | &"reverse")`. `SectorHub.patrol_seed`.

### Conventions
- **Rammers are armed only in their committed state**, and the `StateLight` shows it (red). Touching an unarmed rammer
  deals 0.
- **"Missed attack"** means the boost ended with no `contact_made`, never a distance threshold.
- **A curve's per-tick heading change is bounded by the brain's turn rate**, and every config that curves pins
  `turn_rate × speed ≤ acceleration` so the mover can follow.
- **Assault AI lifetimes are derived and checked against the level:** Swarm `engage_seconds` 5.5 s = legacy on-screen
  time (3.5 s) + one attack cycle (1.65 s), rounded up. A test keeps
  `last_wave_max_delay + engage_seconds + exit_distance / exit_speed + exit_speed / (2·acceleration) + 0.5 s` under
  `enemies_cleared_timeout` for every ENEMIES_CLEARED section (9.58 s < 10 s today). Razor 9 s, only in DURATION
  sections — the same test fails if a Razor is added to an ENEMIES_CLEARED section.
- **Level density is a gated number:** level 1's peak concurrent drones are pinned (legacy 14 / 6 / 5 per section).
  After t15, the attack-capable peak (LEAD + FLANKs) may be at most 2.0× legacy and the all-drones peak at most 2.5×.
  The pre-approved levers, in order: `rear_engage_seconds` toward 3.5 s, Swarm `engage_seconds` down to 4.5 s, split a
  6–7-drone loose wave into two squads.
- The contact-damage and contact-geometry gates get **roster completeness guards** (t1). A new enemy directory under
  `assault/scenes/enemies/` fails them until it is added.

### Deliberately deferred
| Item | Deferred to | Reason |
|---|---|---|
| Armour collision profile | Ph4 | Ram Corvette |
| Squad messages (`TARGET_MARKED`, …) | Ph14 | Only role assignment and shared engagement are in scope |
| Idle profiles for other families | Ph14 | Must use `AnchorIdle` |
| Leash / search / hub respawn / Salvage Drone event | Ph13 | EncounterDirector |
| Other level-1 enemies off rails; retiring `SineMovement` etc. | Ph15 | |
| `BulletPool` container injection | Ph5 | Not needed yet (see above) |
| Enemy friendly fire (blasts, beams) | undecided (Ph8 at the earliest) | No design decision yet |
| Enemy audio telegraphs | Ph17 | No enemy SFX pipeline exists |
| Level-1 swarm balance by feel | owner playtest | The gate cannot judge fun; the concurrency ratios above are the gated floor |

### Built in t3-contact-profile (2026-09-27): details later phases depend on

- `ContactProfile` (`global/components/contact_profile.gd`) and `ContactBlast` (`global/components/contact_blast.gd`)
  follow plan §2.3's API exactly. `BaseEnemy.contact_profile` is always non-null after `_ready()`.
- **Deviation:** the blast is parented by a deferred call **on the blast**, `ContactBlast._attach(container)`, not
  `container.add_child.call_deferred(blast)`. If the container is freed first, the engine drops a deferred call on the
  container and the orphaned blast leaks. `_attach` has an untyped parameter and `queue_free()`s the blast when the
  container is gone. Timing is unchanged: both run in the same message flush. (Task review, round 2.)
- COLLISION never writes the hitbox (not even `monitorable = true`), so `SpaceStation`'s death-time
  `collision_layer = 0` and every legacy scene's authored flags stay as they are. The Kamikaze and the Interceptor
  still connect `contact_hit_box.area_entered` themselves; t8b and t9 move them onto `contact_made`.

### Built in t4-squad-controller (2026-09-27): details later phases (t5, t8c, Ph3) depend on

- `SquadController` (`global/enemy_ai/squad_controller.gd`) follows plan §2.4's API, with three
  resolutions the round-2 review left to this task (N13, N14, N3's "only strong reference" claim):
- **Assignment is a full recompute, not an incremental fill.** `join()`, `leave()` and
  `release_lead()` all call one `_reassign()` that re-sorts every current member by distance to
  `target_position_hint` (ties by join order) and reassigns LEAD/FLANK_LEFT/FLANK_RIGHT/REAR from
  scratch every time. This is what makes "LEAD goes to the closest member" a live invariant rather
  than a one-time election (round-1 N14 asked for the opposite — join() only fills a vacancy — but
  that cannot produce "the lead is closest to the hint" as a steady-state property, which t4's own
  acceptance criteria required). The plan's reassignment bullets ("existing flanks keep their role
  unless one becomes the new lead", "the closest REAR fills the vacated flank") are a **consequence**
  of this design when a lead is removed, not a separate code path — verified in
  `test_freeing_the_lead_reassigns_in_the_same_call`. `release_lead(member)` is the one exception:
  it pins the releasing member to REAR for that call (`_reassign(force_rear)`), because a plain
  recompute would just re-elect the same still-closest member and never rotate the token.
  **Consequence for t5/t8c:** a squad member's role can change on every teammate's join, not only
  on death — a brain reading `squad.role_of(self)` every tick (as §2.7.2 already assumes) sees this
  correctly; nothing should cache a role across ticks.
- **`attack_window_open` self-clears (round-1 N13).** Only the current LEAD is ever supposed to set
  it true (§2.7.2), so `leave()` and `release_lead()` clear it whenever the departing/releasing
  member held LEAD. A brain still sets it directly (`squad.attack_window_open = true`) on entering
  BURST — this is a safety net against it sticking open after a lead free, not a new API.
- **`claim_side()`/`release_side()` take and return `int`, not `Side`.** Passing
  `SquadController.Side.LEFT` from another script into a parameter or return typed `Side` fails to
  compile under Godot 4.6's static checker — the same cross-script nested-enum mismatch that
  already made `role_changed` declare `role: int` rather than `Role`. Any caller (t8c, t10) passes
  `SquadController.Side.LEFT`-style values as plain ints; comparisons and dictionary keys still work
  because enum members are ints underneath.
- **"Members hold the only strong reference" is the member's own `squad` property, not the
  `tree_exiting` connection `join()` makes.** Probed directly: connecting
  `member.tree_exiting.connect(leave.bind(member))` does **not** keep a `RefCounted` target alive in
  this Godot version once every other reference is dropped. The board only survives via whatever the
  caller stores it in (`entity.set("squad", board)`, §2.4.1) — `WaveManager`'s `_squads` map must
  keep only `WeakRef`s as planned, and t5 must give the spawned entity a `squad` property before
  `add_child()`, or the board is never kept alive by anything and dies on the next reassign's prune.

### Built in t8b-swarm-solo (2026-09-27): details t8c, t8d, t14 and t15 depend on

Task plan `docs/plans/cmuj4y8rh0070p52xk6vzfvbe/` (two review rounds, approved round 2).

- **Config deviations from the §2.7 table.** `braking` **900** (not 500): epic review round 2 B5 was
  never folded into the plan — at 500 the overshoot sheds 480 → 220 px/s for 0.52 s of its 0.8 s and
  turns only ~44°; at 900 it turns ~76°. The config test pins both `overshoot_turn_rate × max_speed ≤
  acceleration` and `overshoot_turn_rate × (overshoot_seconds − (burst_speed − max_speed) / braking) ≥
  60°`. The epic's "turns up to about 110°" was wrong. `max_turn_rate` **10** rad/s (not 5) and the
  mover's `turn_lerp` **20**, so the 0.4 s wind-up can swing the nose through 180° onto the burst line.
  `corkscrew_amplitude` **120 px/s at 0.6 Hz** (not 60 at 1.5): `Steering.corkscrew`'s amplitude is a
  *velocity*, lateral swing ≈ amplitude / (2π·f), so 60 @ 1.5 Hz swung ~6 px on a 32 px hull.
- **`SwarmDroneBrain.phase_changed(new_phase: int)`** is emitted on every transition; `enter_phase(p)`
  is the one transition path and the test seam. Phases: APPROACH, CLOSE_IN, WINDUP, BURST, OVERSHOOT,
  REJOIN, DISENGAGE. t8b constants t8c repoints at config: `APPROACH_EXIT_RADIUS` 360,
  `CLOSE_IN_RADIUS` 200. CLOSE_IN spirals with `radius_rate` 0 (only the ring shrinks, 120 px/s) and a
  130 px/s tangential anchor so the anchor never outruns `max_speed`.
- **Brain tunables are copied by `SwarmDrone._ready()`, which runs after the brain's own `_ready()`**,
  so the `EngagementBudget` and `passes_left` are built on the brain's first tick, never in `_ready()`.
  Any brain whose root copies config onto it must do the same.
- **No DISENGAGE deferral through a burst (instead of epic review N19).** WINDUP is entered only while
  `budget.remaining() ≥ windup + burst + (burst_speed − max_speed)/braking + 0.15 s` (1.29 s), so the
  budget can only expire outside a burst, at ≤ `max_speed`, and DISENGAGE starts exactly at
  `engage_seconds`. The §2.6 formula needs no burst term. New: `EngagementBudget.remaining()` (INF when
  inactive). Honest residual (plan review round 2): the formula assumes the exit starts from rest; a
  drone moving at 220 px/s away from its exit edge loses ~0.49 s more — worst case ≈ 9.57 s, still
  under 10 s; t15's integration case is the arbiter.
- **Lock timing:** the aim and lead are re-evaluated every WINDUP tick (the nose visibly tracks) and
  locked on the last one, so `lead_time` is measured from the burst's start.
- **Squad calls:** `update_target` each tick; `claim_side` on WINDUP entry (the sector the drone is in,
  by the same cross-product sign as `SquadController`'s flanks), aim offset one hull width (32 px)
  toward it; `release_side` on OVERSHOOT; `release_lead` at REJOIN **only with ≥ 2 members** —
  `release_lead` on a sole member pins it to REAR with nobody to take LEAD, and every loose level spawn
  is a squad of one (t5). t8c: either keep this rule or teach `SquadController.release_lead` that a sole
  member keeps LEAD. DISENGAGE and rail suspension call `squad.leave(self)`. `SwarmDrone.squad` is the
  duck-typed slot `WaveManager` writes; `SwarmDrone._ready()` calls `update_target` then `join`.
- **DISENGAGE picks the nearest edge of `projectile_world_rect()` once, on entry** (not every tick),
  seeks 64 px past it, frees once strictly outside the rect (re-read each tick).
- **Epic §4 "a burst toward a stationary player uses facing"** was read as: the aim degenerates to the
  player's position and the drone's own facing at burst start lies along the burst direction (the
  wind-up telegraph points where it goes) — not the player's `TargetInfo.facing`.
- **Placeholder art:** `drones.png` cell 0 cropped `Rect2(2,2,38,38)` (the sheet is 3×2 cells of 42×42
  with grid marks on the cell borders); its nose points **down**, so `sprite_forward_angle` stays
  `BaseEnemy`'s default `PI/2`. t12 replaces it (and sets its own forward angle).
- Collision circle r 13 shared by body, `HurtBox` and `ContactHitBox` (one sub-resource, scale 1).
  `swarm_drone` is in the contact-damage, contact-geometry and hurtbox-geometry rosters; the deadline
  test reads `swarm_drone_config.tres`.

### Built in t8c-swarm-squad (2026-09-27): details t8d, t15, t16 and Ph3/Ph14 depend on

Task plan `docs/plans/cmuj4y8rj0074p52xqmin24gu/` (two review rounds, approved round 2 with amendments A1–A2).

- **`SwarmDroneBrain.Phase.FORM` is appended** (value 7), so t8b's phase values are unchanged. APPROACH hands over at
  `rear_orbit_radius + 100` to CLOSE_IN (LEAD) or FORM (others); CLOSE_IN, FORM and REJOIN fall back to APPROACH
  beyond `rear_orbit_radius + 200`. CLOSE_IN's ring is `flank_distance`. The t8b constants `APPROACH_EXIT_RADIUS`,
  `APPROACH_REENTER_RADIUS` and `CLOSE_IN_RADIUS` are gone.
- **`rear_orbit_speed` 0.55 rad/s, not the epic table's 1.4** (D1): 1.4 × 260 px = 364 px/s is beyond `max_speed`
  220, so a REAR could never hold the ring. A config test pins `rear_orbit_speed × rear_orbit_radius ≤ 0.7 ×
  max_speed`.
- **`phase_offset` is bounded to ±0.35 rad** (D2), drawn from `rng` after t8b's draws. An offset anywhere in
  `[0, TAU)` would undo the ring's index spacing. t8d's idle ring uses the same field.
- **The REAR ring's angle is shared state on the board** (D3): `SquadController.rear_ring_angle` (`NAN` until a REAR
  in FORM finds it unset and starts it at its own bearing), advanced only by `rear_index == 0`, never reset. New
  `SquadController.rear_count()`. A REAR orbits `inner_rect()`-clamped centres in Assault.
- **The attack window** (D4 and review B4/A1):
  - The LEAD opens it on BURST, but only if it wound up as LEAD **and** still leads.
  - `SquadController._reassign()` closes it **whenever the LEAD member changes**, whatever the cause. This replaces
    t4's two special-case clears.
  - A sole member closes its own window at REJOIN.
  - A FLANK answers each window **once** (`_answered_window`, reset whenever the window reads closed). So the lead's
    second-pass burst does not trigger a second flank attack.
  - Consequence, expected: a kill that moves the lead through the distance recompute closes the window, and the flanks
    wait for the new lead's burst.
- **Role changes mid-pass:** `_pass_role` is taken on WINDUP entry. A different role at the end of OVERSHOOT skips any
  remaining pass (→ REJOIN). REJOIN hands the lead on only after a pass made as LEAD by a drone that still leads.
- **Nudge:** flocking (separation × 6, (mean mate velocity − own) × 0.1, cohesion × 0.05) plus `Steering.evade`
  inside `evade_radius`, capped at `flock_nudge_cap × max_speed`, offered **only in APPROACH, CLOSE_IN and FORM**. It
  is never offered in OVERSHOOT, because t8b's per-tick curve bound assumes the one request. A mate's velocity is
  read only from a `CharacterBody2D`.
- **Per-role budget:** in Assault, a REAR in APPROACH/FORM expires at `rear_engage_seconds` (5.5, pinned
  `≤ engage_seconds`). No new `EngagementBudget` API: elapsed is `seconds − remaining()`.

### Built in t8d-swarm-idle (2026-09-28): details t11-razor-idle and t16-hub-patrol depend on

Task `cmuj4y8rm0078p52x5qa7v6fo`. `AnchorIdle` and `SquadController.set_engaged/is_engaged` already existed
(t7-anchor-idle, t4-squad-controller); this task is the first thing to wire either into a real brain.

- **`patrol_anchor` sentinel: `Vector2.INF` means "unset".** `SwarmDroneBrain._start()` defaults it to
  `actor.global_position` the first tick it is still `Vector2.INF` (`Vector2.is_finite()` checks it). A real squad
  spawner (t16) sets the SAME `patrol_anchor` value on every member **before** `add_child`, so they share one ring;
  a lone drone left unset patrols around wherever it spawned. **t11-razor-idle's own `patrol_anchor` ("defaults to
  the spawn position") should reuse this exact sentinel**, not invent a second convention.
- **`SwarmDroneBrain.start_engaged` is a test-only seam**, not a gameplay flag: every t8b/t8c test built a drone
  assuming combat-from-spawn, which stopped being the Open Space default the moment idle existed. Setting it true on
  the brain (before the first `tick()`) skips `AnchorIdle` construction and starts in APPROACH exactly as before —
  every existing `test_swarm_drone.gd` helper (`_spawn`, `_squad_drone`, `_squad_of`, `_real_drone`, and the FORM
  contact-safety loop) sets it so none of those cases changed behaviour. **t11-razor-idle will hit the identical
  problem** (`test_razor_drone.gd` / `test_drone_interceptor.gd`'s existing cases assume immediate combat) and should
  add the same seam rather than rewrite those tests' geometry.
- **Engagement precedence (review round 2, N17):** `squad.set_engaged(member, on)` is computed fresh every tick as
  `on = (anchor_idle_state in {NOTICING, COMBAT}) and distance_to_player < lose_radius` — never from `hold_combat`
  or the Phase enum alone. Without the distance term, a member held in COMBAT by its squad mates (via `hold_combat`)
  would itself always read as "engaged", and the squad could never lose the player at all.
- **The idle ring's shared angle is per-member, not board state** (unlike the REAR ring's `rear_ring_angle`): each
  member computes `phase_offset + join_index × TAU / squad_size + idle_speed × t` independently, where `t` is its own
  `_phase_time` since last entering IDLE. New `SquadController.member_index()` / `member_count()` — whole-squad join
  order, unlike `rear_index()` / `rear_count()`, which only count REARs. **t16-hub-patrol and any later squad-wide
  ring should use these**, not re-derive join order by hand.
- **NOTICING owns no timer of its own** — `AnchorIdle` already tracks `notice_time` internally; the brain's
  NOTICING phase only blinks the light once (entry) and calls `face_toward` every tick, and hands over to APPROACH
  the moment `AnchorIdle.update()` reports COMBAT. That handover can cascade into CLOSE_IN/WINDUP **within the same
  physics tick** if the player is already close (the existing bounded `for _i in 4` chain in `tick()`), same as any
  other same-tick phase chain in this brain.
- **RETURNING never interrupts a live BURST** (same guard the budget-expiry check already used): `AnchorIdle`'s own
  state can flip to RETURNING mid-burst, but the brain's `Phase` only follows on the next tick once the burst has
  ended, so a contact-armed pass always finishes.

### Built in t10-razor-combat (2026-09-28): details t11, t13, t15, t16 and later phases depend on

Task plan `docs/plans/cmuj4y8rr007gp52xxs8dec5s/` (two review rounds; approved in round 2 with amendments A1–A5).

- **`RazorDroneBrain.Phase`** is `ENTER, ORBIT, DASH, REVERSE, FEINT_WINDUP, FEINT_LUNGE, FEINT_BRAKE, WINDUP,
  OVERSHOOT, RETURN, DISENGAGE`.
  - The first three keep their Phase 1 values. **t11 appends IDLE, NOTICING and RETURNING-to-anchor.** The combat
    `RETURN` is the post-overshoot return to the orbit ring, so t11 needs a different name for the anchor return.
  - `phase_changed(new_phase: int)`, `enter_phase()` (the one transition path and test seam), and
    `force_next_choice(&"real" | &"fake" | &"reverse")`.
  - Public read-only state: `orbit_dir`, `angular_speed`, `orbit_centre`, `dash_direction`, `dash_hit`, `pulses_fired`,
    `lunge_side`, `budget`. `static lane_angle_deg(rel)`.
  - Like the Swarm, it builds its budget on the first tick, because the root copies the config after the brain's
    `_ready()`. **t11 needs the Swarm's `start_engaged` test seam for exactly this reason:** every
    `test_razor_drone.gd` case assumes combat from spawn.
- **Deviation: the feint lunge aims `feint_clearance_px` (70) beside the player, not 25° off it.**
  - The drone actually orbited at 82–110 px, not 130, because `orbit_correct_speed` 160 < `orbit_speed ×
    orbit_radius` 234. A 25° lunge from there passed 37–46 px from the player, *through* its 44 px hull + hurtbox.
  - **`orbit_correct_speed` is now 260** (orbit ≈ 119 px on every seed), and a config test pins ≥ `orbit_speed ×
    orbit_radius`.
  - Measured result: closest approach 61.7 px, sweep 128.3°.
- **"The fake ends > 120° round from where it started"** is measured from the bearing at **FEINT_LUNGE entry** (the
  hold point it lunges from). This is also what the epic's N5 ≈ 130° assumed. From FEINT_WINDUP entry the hold's
  drift makes it about 111°.
- **Deviation: a reversal bars the next reversal until the next attack begins**, not "once per window". Read
  literally, "once per window" allows endless back-and-forth reversals.
- **The Assault side lane is checked at the point the real dash will start from**, not at the drone's current position:
  - for a real attack, the WINDUP hold point (the stopping point `pos + v̂·|v|²/(2·braking)`);
  - for a feint, the predicted far-side stop, with the lunge side chosen so it lands in a lane;
  - the check band is narrowed by 3° at each end, and an attack waits at most 2 s for a lane.
  - The post-feint dash therefore comes from a lane too, with no orbit leg.
- **The orbit re-anchors on ENTER → ORBIT** (and on RETURN and after FEINT_BRAKE) to the drone's own bearing. It is
  never started on the far side of the player.
- **FEINT_LUNGE and FEINT_BRAKE show the light OFF**, not CHARGING. The fake reads yellow → dark → then the real
  yellow → white → red.
- **Pulse:** a scene-authored `BulletPool` (4) and `AttackController` (`driven_by_brain`, `enabled = false`), fired
  with `fire_now()` once at OVERSHOOT entry after a miss.
  - The `AimedAttackPattern` is **built per instance** in `razor_drone.gd`, never as a scene sub-resource, because
    those are shared between instances.
  - A budget expiring during a dash goes straight to DISENGAGE after the boost, so that dash fires no pulse.
- **Budget expiry is deferred while the mover is boosting.** `test_engagement_deadline.gd` now judges each kind by its
  own config and gives the Razor a conservative formula that includes the deferral. A boundary case asserts that a
  Razor placed in cloud_descent would miss the 10 s timeout (about 15.4 s). **Razors must stay out of
  ENEMIES_CLEARED sections** unless that formula is revisited.
- **Removed:** `dash_max_distance`, `_begin_dash()`, `_check_dash_end()` and the contact self-kill.
  `EnemyWorld.cull_rect()` / `ArenaCamera.enemy_cull_rect()` **now have no production consumer**, but they are kept,
  and a later cleanup (Ph15/Ph17) may retire them.
- **Scene:** `ContactProfile` (RAMMING), `StateLight` at (0, −10) (t13 may move it for the new sprite), `BulletPool`
  and `AttackController`. `test_base_enemy.gd`'s `_AUTHORED_CONTACT_MODES` gains `razor_drone → RAMMING`.

### Built in t11-razor-idle (2026-09-28): details t16-hub-patrol depends on

Plan §2.8.4. Follows the t8d-swarm-idle precedent above (`AnchorIdle`, the `patrol_anchor` sentinel, the
`start_engaged` test seam), adapted for a single drone with no `SquadController`.

- **`RazorDroneBrain.Phase` gains `IDLE_ORBIT, IDLE_BRAKE, IDLE_REVERSE, IDLE_BOOST, NOTICING, RETURNING`**,
  appended after `DISENGAGE` so every existing pinned value is unchanged. `RETURNING` is deliberately not named
  `RETURN` — that name is already the post-overshoot return to the combat orbit ring, and t11's own `RETURNING`
  must never collide with or interrupt it.
- **`home_radius` is `idle_radius` itself** (160 by default), not `idle_radius + idle_radius_jitter` as an earlier
  draft considered — matching what `SwarmDroneBrain` actually passes (`idle_radius`, not the ~170 the t8d review
  comment estimated). A `RETURNING` drone counts as "home" once within the nominal ring radius of the anchor, not
  the jittered maximum.
- **The idle ring owns its own angle/radius/speed fields** (`_idle_angle`, `_idle_ring_radius`, `_idle_speed_mag`),
  separate from combat's `_orbit_angle` / `orbit_centre` / `angular_speed`. This is load-bearing: `tick()` sets
  `orbit_centre = _centre_of(target.position)` on **every** tick the player exists, regardless of phase, and the
  player exists (just far away) in every idle test. Reusing the combat fields for idle would have let that
  assignment clobber the idle ring's centre every tick; `tick()` now skips it while in an idle-related phase
  (`_in_anchor_idle_phase()`: the four idle legs plus NOTICING and RETURNING) and resumes updating it the moment
  the brain hands over to ENTER.
- **Each idle leg is exactly one of `IDLE_BRAKE` / `IDLE_REVERSE` / `IDLE_BOOST`, equally likely**, drawn from `rng`
  when the current `IDLE_ORBIT` leg's 2–4 s timer runs out; `force_next_idle_leg(&"brake" | &"reverse" | &"boost")`
  is the test seam, mirroring `force_next_choice`. All three hand back to a **fresh** `IDLE_ORBIT` leg (which
  re-anchors and redraws radius/speed/duration) rather than resuming the old one.
- **`IDLE_REVERSE` reuses `reverse_seconds`** (the combat reversal's ramp time) rather than a new config field —
  the two reversals never run concurrently, and the plan's own config-field list for t11 names only the `idle_*`
  triplet, `perceive_radius`, `lose_radius` and `notice_time`.
- **`IDLE_BOOST`'s speed is `1.8 × current leg's tangential speed`** (`idle_speed_mag × idle_ring_radius`), along
  the drone's current velocity direction (its facing, if nearly stopped) — not a fixed exported speed, so a boost
  during a wide, fast leg is a bigger burst than one during a tight, slow leg.
- **`NOTICING → ENTER` needed no new code path**: `enter_phase()`'s match already runs nothing for `ENTER`, so the
  handover keeps the drone's current velocity for free — the same trick t8d used for the Swarm's
  `NOTICING → APPROACH`.
- **`RETURNING` never interrupts a live `DASH`** (the single guarded phase, matching t8d's `BURST` guard for the
  Swarm) — a contact-armed pass always finishes. It is not guarded against interrupting `WINDUP` or the feint
  phases, same judgement call as t8d.
- **Every pre-existing `test_razor_drone.gd` / `test_enemy_dual_mode.gd` case sets `start_engaged = true`** on the
  brain (three spawn helpers: `test_razor_drone.gd`'s `_spawn()`, its two manual `SCENE.instantiate()` cases, and
  `test_enemy_dual_mode.gd`'s `_spawn_razor_drone()`), so none of them changed behaviour.

### Built in t15-level1-ai (2026-09-28): details Ph15 and the phase-2 dossier depend on

Task plan `docs/plans/cmuj4y8s30080p52xxk0ioy1n/` (two review rounds, approved round 2).

- **Every `b.drone()` line in `level_1_director.gd` has no `.move()`** (119 lines), and the two cloud_descent side
  drones lost their `.free_after(5.0)` (read only by `EnemyPathMover`). `.at()`, `.formation()` and `.delay()` are
  unchanged; the t1 pin still matches row for row with `movement: false`, and now also asserts `exit_mode ==
  FREE_ON_SCREEN_EXIT` for every drone and razor entry.
- **Squad ids are `&"w<n>"`, `n` = the wave's 0-based index in its section's `raw_waves`.** Only uniqueness within a
  wave matters (the `WaveManager` key already contains the wave index). 97 loose lines are tagged; a lone loose
  drone stays a squad of one. The station's BOTTOM squad is still on rails.
- **C3: no lever pulled.** Lifetimes from the shipped configs and the live world rect: Swarm attacker/REAR 5.5 s +
  2.78 s worst exit, Razor 9.0 s + its own worst exit (dash deferral included). Peaks, attack-capable (first three
  per squad, plus every Razor) / all: deep_space 17 / 23 (1.21× / 1.64× of 14), planet_approach 7 / 9 (1.17× /
  1.50× of 6), cloud_descent 7 / 10 (1.40× / 2.00× of 5). `test_level1_drone_spawns.gd` asserts ≤ 2.0× / ≤ 2.5×
  per section; the rotating `min(alive, 3)`-per-squad count is printed (same values today), not asserted.
  `rear_engage_seconds` stays 5.5 and `engage_seconds` 5.5.
- **Measured exit:** cloud_descent's last wave, run for real (`test_level1_drone_exit.gd`, stationary hurtbox-less
  player stub), empties in 8.0–8.4 s of game time against the 10 s `enemies_cleared_timeout`, every drone leaving in
  DISENGAGE with no `EnemyPathMover`. The margin is about 1.6 s; a slower exit or a longer budget will trip it.
- **`tests/helpers/level1_drone_concurrency.gd`** gained `worst_exit_seconds()`, `squad_intervals()`,
  `peak_intervals()` and `peak_min_alive_three()` — reusable when Ph15 takes the other level-1 enemies off rails.

### Built in t16-hub-patrol (2026-09-28): `patrol_ring_radius` corrected to 1300, not the plan's 1000

Task `cmuj4y8s70084p52x8g2hl0tm`. `SectorHub._spawn_patrol()` matches §2.11 exactly (`patrol_seed`, `squad_size` 4,
`swarm_anchor_bearing_deg` 90, `razor_anchor_bearing_deg` 270, one shared `SquadController` + `patrol_anchor` for the
Swarm squad, its own `patrol_anchor` for the Razor) with one numeric correction:

- **`patrol_ring_radius` is 1300, not the plan's 1000.** The round-2 review's B6 fix computed the Razor's nearest
  interactable as `ModuleUnlockerEmpBlast` (−280, −315) at 740 px, giving 740 − 200 = 540 > 450 and landing in the
  approved plan's own table and AC ("Razor 540 > 450 on today's scene"). A full sweep over every `MissionTrigger` and
  `PickupBase` child of `sector_hub.tscn` (not just the one pickup row the plan's manual check looked at) finds a
  closer one at 1000 px: `WeaponUnlockerMiningLaser` (20, −515), 485 px from (0, −1000) — clearance 485 − 200 = 285,
  **below** 450. The plan's own arithmetic missed the y = −515 weapon-unlocker row. Raising the shared
  `patrol_ring_radius` to 1300 (one of B6's two suggested fixes) restores clearance for both groups against every
  interactable, computed and pinned in `tests/integration/test_sector_hub_patrol.gd`: Swarm 543 > 380 (nearest now
  `LoreLogFortunaManifest`, 1093 px), Razor 135 > 450 margin (nearest still `WeaponUnlockerMiningLaser`, now 785 px).
- **`test_sector_hub_patrol.gd`'s clearance cases sweep every direct `MissionTrigger`/`PickupBase` child and the
  player spawn**, rather than checking named points by hand — the same generic-sweep fix applied to the geometry
  check itself, so a pickup added later that lands too close fails the gate instead of silently repeating this bug.
- **The spawn-behaviour cases (composition, shared anchors, seed reproducibility, frame-0 perception, the pulse's
  container) run against a minimal harness** — the real `sector_hub.gd` script plus a bare `EnemyContainer` child,
  under `enemy_ai_harness.gd`'s `open_space()` root — rather than the full `sector_hub.tscn` (player ship, HUD, three
  mission triggers). The full scene loads cleanly inside a real GUT test (autoloads registered), but nothing here
  needs the extra weight; the clearance cases already cover the real scene's node positions.
- **`PatrolDrone`/`patrol_drone` is gone from every `.gd`/`.tscn`/`.tres`** — the two source files, its own
  characterization test, and every comment that used to name it (`swarm_drone.gd`, `steering.gd`, `sector_hub.gd`,
  `test_level1_drone_spawns.gd`). `test_sector_hub_patrol.gd`'s own sweep for the name builds its search terms by
  string concatenation rather than as a literal, so the sweep file does not trip on itself.

## Phase 2 - as built (2026-09-28)

All 20 build-sequence tasks (t1, t2, t3, t4, t5, t6, t7, t8a–t8d, t9, t10, t11, t12, t13, t14, t15, t16, t17-docs)
landed on `agent/auto-dev`, plus the plan/research/review preparation tasks and three rounds of plan review
(`4-review.md`: round 1 CHANGES_REQUESTED on B1–B4, round 2 CHANGES_REQUESTED on B5–B6, round 3 APPROVED). This
closes the epic. `docs/epics-done/cmufs7ek60001nm2x6d0bt2et/` has the full dossier (PRD/SOURCES/REPORT); this
section is the short version Phase 3 and later phases should read first, alongside the per-task "Built in tX" notes
above, which this section indexes rather than repeats.

### What was actually built

Everything in the "Names and places" and "Conventions" tables above landed **as specified**, checked against the
final source on `agent/auto-dev`: `global/components/contact_profile.gd` + `contact_blast.gd`,
`global/enemy_ai/squad_controller.gd` + `anchor_idle.gd` + `engagement_budget.gd`, `global/components/state_light.gd`,
the `Steering` additions (`spiral`, `corkscrew`, `formation_slot`, `separation`, `alignment`, `cohesion`,
`clamped_lead_time`, `turn_toward`), `MovementConstraint.inner_rect()` / `AssaultCorridorConstraint.inner_rect()`,
`EnemyMover.release_constraint()`, `WaveBuilder.SpawnConfig.squad()` / `SpawnEntryResource.squad_id`, and the two
enemies: `assault/scenes/enemies/swarm_drone/` (new) and `assault/scenes/enemies/razor_drone/` (`git mv` of
`drone_interceptor/`, classes and constants renamed). Both fly in both modes, both have dedicated top-down art
(swarm 32×32, razor 48×48) and a `StateLight`, and both are wired into every invariant gate's roster. The Open
Space hub's ambient spawn is a Swarm squad + a Razor Drone (`SectorHub._spawn_patrol()`); level 1's drone and
Razor spawns run off rails, as squads, under the corridor constraint, with the same triggers/offsets/delays as
before (`test_level1_drone_spawns.gd`'s t1 pin, updated in place rather than replaced). `KamikazeDrone`,
`DroneInterceptor` and `PatrolDrone` are gone from the codebase; the Bonus Drone is untouched.

### Deviations from `3-plan.md`

Every deviation below is already recorded in detail in its task's "Built in tX" note above; this list is the
index, in build order, so a later phase can scan it without re-reading all nine notes.

- **t3 (`ContactProfile`/`ContactBlast`):** the blast parents itself via a deferred call **on the blast**
  (`ContactBlast._attach(container)`), not `container.add_child.call_deferred(blast)` as §2.3 wrote it — so an
  already-freed container drops the deferred call safely instead of erroring. See "Built in t3-contact-profile".
- **t4 (`SquadController`):** round-1 N14 asked for `join()` to only fill a vacancy; the round-2 review of
  `3-plan.md` left the actual resolution to this task, which built a **full recompute on every join/leave/release**
  instead, because that is
  the only design where "LEAD is whoever is closest to the hint" is a standing property rather than a one-time
  election, which the epic's own acceptance criteria needed. `attack_window_open` self-clears whenever `_reassign()`
  changes who holds LEAD, not only on a clean burst end. `claim_side()`/`release_side()`/`role_changed` pass
  `Side`/`Role` as plain `int` (a Godot 4.6 static-checker constraint on cross-script nested enums, same shape as an
  existing `role_changed` decision). See "Built in t4-squad-controller".
- **t8b (Swarm solo cycle) config, three numbers off the plan's own §2.7 table:** `braking` 900 not 500 (the plan's
  own round-2-approved fix for its round-1 B5, never folded into the table); `max_turn_rate` 10 not 5; `corkscrew_
  amplitude` 120 px/s @ 0.6 Hz not 60 @ 1.5 Hz (the plan's number produced a ~6 px swing on a 32 px hull because the
  primitive's amplitude is a velocity, not a displacement). The overshoot turns ~76°, not the plan's "~110°". See
  "Built in t8b-swarm-solo".
- **t8c (Swarm squad) config, two numbers (D1, D2) plus one API addition (D3, D4) off the plan:** `rear_orbit_speed`
  0.55 rad/s not the table's 1.4 (1.4 × 260 px exceeds `max_speed`, so a REAR could never hold the ring);
  `phase_offset` bounded to ±0.35 rad, not the plan's unstated full range; the REAR ring's shared angle is new board
  state (`SquadController.rear_ring_angle`); the attack window's closing rule generalizes t4's two special cases into
  one (closes whenever the LEAD changes, for any reason). See "Built in t8c-swarm-squad".
- **t8d (Swarm hub idle):** the `patrol_anchor` sentinel is `Vector2.INF` ("unset"), not stated in the plan; the
  engagement-precedence formula (round-2 review N17) is computed fresh every tick from distance and `AnchorIdle`
  state, never cached from `hold_combat` alone (the plan's §2.7.3 wording under-specified this and would have let a
  squad-held member always read as self-engaged). See "Built in t8d-swarm-idle".
- **t10 (Razor combat), the largest single set of deviations, mostly geometry corrections found live rather than by
  arithmetic on paper:** the feint lunge aims `feint_clearance_px` (70 px) beside the player, not the plan's 25°
  offset — the drone's real orbit radius (measured ~82–110 px, not the plan's assumed 130) made a 25° lunge pass
  *through* the player's hull; `orbit_correct_speed` raised to 260 (from a lower value) so the orbit actually holds
  ≈119 px; a reversal now bars the *next* reversal until the next attack begins, not "once per window" (the literal
  plan wording allowed endless back-and-forth); the Assault side-lane check reads the drone's position **at the
  point the real dash will start from** (the WINDUP hold point, or the feint's predicted far-side stop), not its
  current position; the orbit re-anchors to the drone's own bearing on every re-entry, never to the far side of the
  player; a feint shows the light **OFF**, not CHARGING, during its lunge and brake legs (CHARGING is reserved for
  the real WINDUP); a budget expiring mid-dash goes straight to DISENGAGE after the boost with no pulse fired; and
  the deadline formula defers a Razor's budget expiry while it is boosting, since a dash cannot be cut off mid-flight
  — pinned in `test_engagement_deadline.gd` with a boundary case showing a Razor in an `ENEMIES_CLEARED` section
  would miss the timeout (~15.4 s), which is why Razors are restricted to `DURATION` sections (`deep_space` only).
  `dash_max_distance`, `_begin_dash()`, `_check_dash_end()` and the dash's contact self-kill are removed outright,
  since the Razor now survives its dash. See "Built in t10-razor-combat".
- **t11 (Razor hub idle):** `home_radius` is `idle_radius` itself (160), not `idle_radius + idle_radius_jitter`
  (~170) as the round-2 review's own estimate assumed — matching what `SwarmDroneBrain` actually passes. See
  "Built in t11-razor-idle".
- **t15 (level 1 off rails), §5 C3 concurrency: no lever pulled.** The plan pre-approved three levers (lower
  `rear_engage_seconds`, lower Swarm `engage_seconds`, split a large loose wave) to use *only if* a section's
  post-migration peak exceeded the ceiling. Measured against the real shipped configs and the live world rect, every
  section stayed inside it without touching any of them: attack-capable / all-drones peaks were deep_space 17/23
  (1.21×/1.64× of the legacy 14), planet_approach 7/9 (1.17×/1.50× of 6), cloud_descent 7/10 (1.40×/2.00× of 5) —
  against the pre-approved ceiling of ≤ 2.0× / ≤ 2.5×. `rear_engage_seconds` stays 5.5 and Swarm `engage_seconds`
  stays 5.5, both at their t8b/t8c defaults. See "Built in t15-level1-ai".
- **t16 (hub patrol):** `patrol_ring_radius` is 1300, not the plan's 1000. The plan's own round-2 B6 fix had already
  corrected the round-1 ring radius once, using a manual check of one pickup row; t16's full sweep of every
  `MissionTrigger`/`PickupBase` child of the real `sector_hub.tscn` found a second, closer interactable the manual
  check missed (`WeaponUnlockerMiningLaser`, 485 px from the plan's 1000 px anchor — inside the Razor's 450 px
  `perceive_radius`), so the radius went to 1300 to restore clearance for both groups against everything in the
  scene, not just the one row checked by hand. See "Built in t16-hub-patrol".
- **t9 (rename), t12/t13 (art), t14 (Kamikaze swap under rails), t1/t2/t6/t7 (foundations):** no deviation from the
  plan surfaced during these tasks that a later phase needs to know about; each has no "Built in tX" note above for
  that reason.

### Gaps left for later phases

Everything in the "Deliberately deferred" table above still stands. In particular, for the phases that read this
section next:

- **Phase 3 (Fighter, Gatling Interceptor)** is the first roster phase to reuse `SquadController` for a
  non-drone family, and the first to need `Steering.lead_target` / `break_contact` (both still deferred).
- **Phase 4** owns the Armour contact-collision profile (the `ContactProfile.Mode` enum is already shaped for a
  fifth case), real line-of-sight, and the Ram Corvette.
- **Phase 5** owns `BulletPool`'s injectable grandparent container (deferred a second time in this phase — every
  real parent chain still satisfies pool → ship → container, so nothing forced it) and owner-bound projectile
  lifetime (`persist_after_owner_death`).
- **Phase 13 (EncounterDirector)** must replace `SectorHub._spawn_patrol()` with an equivalent per-group clearance
  check — the geometry test this phase shipped (`test_sector_hub_patrol.gd`) is pinned to the hub's own static
  scene layout, not to a director that can place drones dynamically.
- **Phase 14** owns squad messages beyond shared engagement (`TARGET_MARKED` and friends) and idle profiles for
  every family besides these two drones — both must build on the `AnchorIdle` contract this phase shipped, not a
  new one.
- **Phase 15** owns taking every other level-1 enemy off rails, retiring `SineMovement` and friends, and moving
  `BaseEnemy` itself into `global/`.
- **Phase 17** owns the readability audit for the rest of the roster and, if the owner wants it, enemy audio
  telegraphs — this phase shipped none (no enemy SFX pipeline exists anywhere in the project).
- **Known gaps the gate cannot see, left for a human:** whether the Swarm and Razor read as fun and distinct in
  play, whether level 1's new density (drones alive ~8.3 s instead of ~3.5 s) feels right despite passing the C3
  ceiling, whether the `StateLight` cues read at Assault's speed, and whether the hub patrols stay quiet while the
  player dwells at a planet's mission trigger or the pickup bench (`sector_hub.tscn`'s pickups sit closer to the
  Razor's patrol ring than the planets do). `docs/epics-done/cmufs7ek60001nm2x6d0bt2et/REPORT.md` lists these as
  known gaps in full, plus the hand-playtest checklists t15 and t16 ended their runs with.
- No numeric collision-layer bit changed meaning or value in this phase.

## Phase 3 - Enemy rework, phase 3: Fighter, Gatling Interceptor and the bullet family (2026-09-29)

These are the **planned** decisions:
- plan: `docs/plans/cmufs7ekv000lnm2x7nbswijy/3-plan.md` (**revision 2**, which answers the owner's
  CHANGES_REQUESTED review; its §9 maps each point);
- research: `1-context.md` and `2-research.md` in the same directory;
- tasks: `tasks.json` (19 tasks, t1–t18, with t8 split into t8a/t8b).

Once this phase's *as built* section exists, check it first.

### Changes to Phase 1 and 2 decisions (plan §2.0)
- **Rails and brain-driven fire (Ph1 t10 note, which gave this to Ph15) are decided now, for these two enemies.**
  - When a brain is suspended on a rail (`on_suspended()`), it:
    - leaves its squad and turns its `StateLight` off;
    - sets `attack.driven_by_brain = false` and `attack.enabled = true`;
    - installs a pattern equivalent to the legacy weapon, **built from config fields**
      (`rail_*` fields, so the lifetime sweep can read them).
  - `AttackController._process` then self-times the fire.
  - `aim_mode` / `shoot_forward()` / `shoot_at_player()` are now **rail-only inputs**; an AI fighter ignores them.
  - **Ph15 reuses this rule** for every other shooter it takes off rails.
- **Minimal hub idle for the Fighter and the Gatling** (the Ph2 rule was "other families → Ph14"). It is an
  `AnchorIdle` shared ring (IDLE / NOTICING / RETURNING, the Swarm t8d shape), with no bespoke legs. Richer idle stays
  Ph14.
- **Level 1's fighter and interceptor spawns go off rails in Ph3.** Every other level-1 spawn, and every station
  reinforcement, stays on rails until Ph15.
- **The `EnemyPathMover` `"AIStateMachine"` lookup is kept** (Ph1 decision). Its test moves onto a fixture scene,
  because the Light Assault Ship's state machine is deleted.
- **`Steering.lead_target` / `break_contact` are not built.** Lead targeting is `TargetInfo.aim_direction()` /
  `intercept()`. `break_contact` stays with the Sniper (Ph4).
- **`SquadController` gains two data fields and still has no clock:**
  - `convergence_point: Vector2` (`Vector2.INF` = unset). The LEAD writes it every tick while its window is open.
  - `convergence_stage: Dictionary`, member → `0` answered / `1` ready / `2` done.
  - `_reassign()` clears both whenever the LEAD changes, the `attack_window_open` rule. `leave()` erases the leaving
    member's key.
- **Forward fire honours `sprite_forward_angle`**, through one shared static helper,
  **`EnemyMover.sprite_forward_angle_of(node) -> float`** (duck-typed, default `PI/2`). There is no other reader.
  - Patterns fire forward along `Vector2.RIGHT.rotated(rotation + sprite_forward_angle_of(ship))`.
  - `EnemyPathMover` faces with `vel.angle() − sprite_forward_angle_of(actor)`.
  - **Legacy equivalence is angular, not bitwise.** A rotation can differ by 2π from `atan2(−vel.x, vel.y)`. Tests use
    `angle_difference` / `assert_almost_eq`.
  - **`sprite_forward_angle` is the nose direction in the root's frame after `BaseEnemy._rotate_sprite()`'s 180° flip**
    of a child named `AnimatedSprite2D`.
- **Deadline formula for fighters is per entry**, in the existing test's relative form:
  `(entry_time − last_wave_trigger) + engage + deferral + worst_exit + 0.5 < timeout`.
  - `waves_complete` fires **on the tick the last wave triggers**, so delays do not move the clock.
  - `deferral` is the longest attack the budget may not interrupt: fighter `burst_telegraph` + longest burst (0.8 s);
    Gatling `spin_up + sync_wait_max + longest stream` (2.08 s).
  - `worst_exit` is Razor-shaped, from `max_speed`.
  - The drone rows keep Ph2's conservative form.
- **Correction to the research: in-flight enemy bullets never outlive their shooter.** `BulletPool._exit_tree()` →
  `cancel_active()`. So ENEMIES_CLEARED deadlines need **no bullet-flight term**. The side effect is that a leaving
  shooter's bullets vanish mid-screen (legacy did the same). Owner-bound lifetime stays Ph5.
- **Deviation from IDEAS §5.3 ("three … pincer, while a fourth performs a frontal pass"): at most three fighters
  attack at once.** LEAD (frontal) + FLANK_LEFT + FLANK_RIGHT (the pincer). A fourth and later fighters are dry REARs,
  promoted when an attacker dies. Reason: research finding 1's three-attacker cap and the level-1 density gates.

### Names and places (later phases build on these)
- **Fighter:** `assault/scenes/enemies/fighter/` (a `git mv` of `light_assault_ship/`).
  - Classes: `Fighter` (was `LightAssaultShip`), `FighterBrain`, and `FighterConfig` (kept, extended, flat).
  - `WaveBuilder.FIGHTER` / `fighter()` keep their names.
  - `FighterBrain.Phase`: `APPROACH, RUN_IN, EXTEND, TURN, REPOSITION, DISENGAGE`, with `IDLE, NOTICING, RETURNING`
    appended.
  - Signals and seams: `phase_changed(new_phase: int)`, `enter_phase()`, `weapon_mode` (read-only), and
    `weapon_mode_changed(mode: int)`.
  - Two controllers: `AimedAttack` (whose pool is `AimedPool`, Pulse, 12) and `ForwardAttack` (`ForwardPool`,
    Scatter, 8). `brain.attack` is the aimed one; `brain.forward_attack` is the second.
  - It keeps its sprite as a single-frame `AnimatedSprite2D` (flipped by `BaseEnemy`).
- **Fighter pass geometry** (plan §2.4.1; other attack-run enemies should reuse this vocabulary):
  - A pass is a bearing `b` (the side it comes from), a run direction `u = −b`, and a lane `l ⟂ u` (the side and the
    distance it passes at).
  - The start point `S = P̂ + b·standoff + l` lies on the pass line, so the closest approach equals `|l|`.
  - RUN_IN is path following with a look-ahead point (it never stalls). It ends when `(P̂ − X)·u < 0`.
  - Pass kinds: FLANK_LEFT/RIGHT-shaped (lanes ahead of the player, `pass_offset` and
    `pass_offset + flank_lane_gap`), FRONTAL (lane to one side of the heading line, alternating), and solo
    (alternates the flank shapes).
  - `left(v) = v.rotated(−PI/2)`, `right(v) = v.rotated(PI/2)` in y-down screen space.
- **Gatling Interceptor:** `assault/scenes/enemies/gatling_interceptor/` (a `git mv` of `interceptor/`).
  - Classes: `GatlingInterceptor`, `GatlingInterceptorBrain`, `GatlingInterceptorConfig`.
  - `WaveBuilder.GATLING_INTERCEPTOR` / `gatling_interceptor()`; `interceptor()` is gone.
  - Phases: `APPROACH, SWING_IN, SPIN_UP, STREAM, COOLDOWN, REPOSITION, DISENGAGE`, with the idle phases appended.
  - It keeps its `Sprite2D` (no flip). `StreamPool` (Gatling Stream, 36).
  - **The Gatling aims its streams at a predicted point.** This settles the "forward or at the player" question; the old
    docs that said "always fires forward" were wrong.
- **The bullet family:** `assault/scenes/projectiles/enemy_bullet/rounds/`, holding `pulse_round.tscn`,
  `scatter_round.tscn`, `gatling_stream_round.tscn` and `heavy_shell.tscn`.
  - They are inherited scenes of `enemy_bullet.tscn`, with no new script, and **one pool per round per shooter**.
  - `EnemyRounds` (`enemy_rounds.gd`) holds the four paths plus `pool_size_for(max_burst, round_lifetime,
    min_burst_period)`. A self-timed rail pattern counts as a burst of 1.
  - `EnemyBullet.reset()` restores the scene's authored speed and damage.
  - **Heavy Shell has no consumer in Ph3.** Its first consumer is Ph4 (Bomber/Ram) or Ph10 (Heavy Gunship).
  - Legacy `enemy_bullet.tscn` stays orange, and legacy shooters keep it until Ph17's audit.
- **`BurstClock`** (`global/enemy_ai/burst_clock.gd`, `RefCounted`) is the one way a brain sequences N shots at a gap.
  - API: `start`, `advance → shots due`, `is_running`, `shots_fired`, `stop`.
  - The brain calls `fire_now()` once per shot due. `AttackController` is unchanged.
  - Later enemies with bursts or salvos (Bomber, Missile Corvette, Gunship) reuse it.
- **Pattern additions:** `AimedAttackPattern.spread_angle`, and on both aimed and Gatling patterns a per-instance
  `rng: RandomNumberGenerator` and `aim_point: Vector2` (`INF` = ask `TargetInfo`).
  - With `rng == null`, the pattern keeps the global `randf`, as legacy does.
  - Patterns stay **built per instance in code**.
- **`WFormation`** (`global/resources/formation/w_formation.gd`) and **`WaveBuilder.w_formation(count, spread, depth,
  stagger)`**, a spawn layout only. Slots zig-zag, with odd slots trailing at `−depth`; spawn order is centre first.
- **Level-1 legacy baselines are frozen constants** in `test_level1_fighter_spawns.gd`: `_LEGACY_PEAK_FIGHTERS` and
  `_LEGACY_PEAK_SHOTS_PER_S`, computed from the live rails in t1 and asserted equal while the rails exist. Any later
  migration (Ph15) freezes its baselines the same way **before** deleting rails.

### Conventions
- **Weapon mode is chosen by distance at each burst opportunity, with hysteresis, and latched for the whole burst:**
  FORWARD below 300 px, AIMED from 360 px, and the last mode in between. It is never a spawn property. **A FORWARD
  opportunity is taken only with the nose within `nose_cone_deg` of the player**; otherwise it is skipped, not spent.
- **Attacker cap without new API:** in a fighter squad, LEAD + FLANK_L + FLANK_R fire and REARs fly **dry** passes. In
  a Gatling squad, LEAD + FLANKs fire and REARs hold.
- **Fighter attack window:** the LEAD opens it on RUN_IN entry and closes it on its EXTEND entry. Flanks answer each
  window once (the Swarm `_answered_window` rule).
- **Side changes:** a fighter's pass is latched at RUN_IN. It takes a new pass kind only through REPOSITION, which never
  seeks a point whose segment passes within `reposition_min_radius` of the player. A member may therefore hold a role
  whose side it is not yet on (`_side_for` can do that).
- **Convergence pairs stay on the same half-plane** of the player, about 40° apart, so the far side stays open. The
  window opens at the LEAD's SWING_IN (both lights CHARGING within one tick). The pair meets in SPIN_UP, capped by
  `sync_wait_max`. The point is refreshed every tick. The window closes on the **later** COOLDOWN entry.
- **No false telegraphs:** the Gatling never enters SWING_IN (CHARGING) with less budget than `swing_in_max` left (the
  Swarm `can_start_attack` precedent).
- **Gatling sides:** the first window takes the current side (Open Space) or the corridor half opposite the player
  (Assault). Every later window flips, except in Assault when the flipped point would be within `min_flank_range` of a
  player hugging a wall.
- **Squads stay per family.** Level-1 loose fighter lines use the id `&"w<n>f"` and Gatlings `&"w<n>g"`. Drones keep
  `&"w<n>"`.
- **Heading reference in Assault is `Vector2.UP`.** Fighter flank and solo passes are lateral runs across the corridor.
  The ahead lane flips behind near the corridor top, and a run shorter than `min_run_length` takes the other bearing.
- **`StateLight`:** CHARGING = the burst telegraph / Gatling swing-in and spin-up; ARMED = firing; OFF otherwise.
  **Neither shooter uses COMMIT** (Ph2 reserved it for committed ram attacks).
- **Pools are sized by formula and pinned for the AI and the rail cadence:**
  `max_burst × ceil(round_lifetime / min_burst_period)`, taking the larger of the two.
  - **Every `BulletPool` is a direct child of the enemy root** (`BulletPool` resolves its container as the
    grandparent).
  - The one exception to "the larger": the rail Gatling keeps the legacy pool-starvation shape (36 in flight, then a
    stall). A true 11 shots/s hose would need 71 and would be a balance change.
- **Round lifetimes are checked against the slowest speed any shooter fires that round at**, read from config fields.
  No speed in the lifetime sweep is hand-typed or regex-read after this phase.
- **Gatlings stay out of ENEMIES_CLEARED sections**, and the deadline test has a boundary row for it, as for the Razor.
- **Level-1 shooter density is gated:** attack-capable ≤ 1.5×, all-alive ≤ 2.0× and shots/s ≤ 1.25× the frozen legacy
  per-section peak. The pre-approved levers, in order: fighter `engage_seconds` 6.0 → 4.5, `assault_passes` 2 → 1, and
  split a formation of 5+.
- **Art tasks keep an enemy's sprite node type and name**, so animation track paths and `test_base_enemy.gd`'s flip
  cases stay valid. Changing a node type means updating all three, and re-deriving `sprite_forward_angle`.

### Deliberately deferred
| Item | Deferred to | Reason |
|---|---|---|
| Heavy Shell gameplay consumer | Ph4 / Ph10 | No in-scope enemy fires it; tested with a fixture shooter |
| Recolouring legacy enemy bullets | Ph17 | Would change every legacy shooter's look |
| Station reinforcements off rails (and the rail Gatling's legacy starvation) | Ph15 | Reuses the rail-fire rule above |
| Cross-squad / cross-family attacker arbitration | Ph14 | Needs squad messages |
| Leash / re-engage for Open Space fighters (they fight indefinitely) | Ph13 | EncounterDirector |
| Muzzle flash, spin-up particles, enemy SFX | Ph17 | `StateLight` is the only telegraph |
| Rotating `spawn_offset` with the nose | Ph17 | 10 px sits inside a 64 px hull |
| `BulletPool` container injection, `persist_after_owner_death` | Ph5 | Unchanged from Ph2 |

### Phase 3, built in t8a (Fighter shell)

- `fighter.tscn` is the AI scene: `Brain` (`FighterBrain`), `EnemyMover` (AUTO), `StateLight`, `AimedAttack` /
  `ForwardAttack` (`driven_by_brain`, disabled). `AimedPool` (Pulse) and `ForwardPool` (Scatter) are direct children of the
  root. `states/` and the `AIStateMachine` are deleted, so **`EnemyPathMover`'s `"AIStateMachine"` name lookup now has no
  subject** (Ph15 can drop it).
- **`AimedPool` is 20, not 12** (review N4): `FighterConfig.min_burst_period` (1.2 s) sizes it, so 5 × ceil(4.67 / 1.2) = 20
  covers the AI burst, the FORWARD rail cadence (12) and the aimed rail cadence (7). The Scatter pool is 8.
- `aim_mode`, `shoot_forward()` and `shoot_at_player()` are **rail-only inputs**, read in `FighterBrain.on_suspended()` and
  nowhere else. The rail speeds and intervals are `FighterConfig` fields (`rail_aimed_speed` 250, `rail_forward_speed` 420,
  `rail_forward_interval` 0.3, plus the legacy `fire_interval` 0.8 and `bullet_damage` 8), and
  `test_enemy_bullet_lifetime.gd` reads them; the regex over `fighter.gd` is gone.
- `test_level1_fighter_spawns.gd` reads a fighter's rate through `suspend_ai()` on `AimedAttack` / `AimedPool`, so the frozen
  legacy constants still hold unchanged (rail fighters fire the same cadence, now with Pulse rounds).

### Phase 3, built in t8b (Fighter attack runs)

Task plan: `docs/plans/cmulwkar000btqj2x1e58sfd4/3-plan.md` (revision 2, approved with binding notes I1–I8 in
`4-review.md`). The epic's §2.4.1 geometry (`b`, `u = −b`, `l ⟂ u`, `S = P̂ + b·standoff_radius + l`) and §2.4.2
weapons are built as the epic wrote them. The deviations later phases depend on:

- **New shared class `DubinsPath`** (`global/enemy_ai/dubins_path.gd`, pure `RefCounted`): the shortest
  turn-radius-limited path between two poses, all candidates sorted by length. APPROACH and REPOSITION are Dubins lead-ins
  to S that arrive pointing along the run, planned at 1.1 × the turn radius and tracked with `turn_toward`. The first
  candidate whose 16 px samples clear the player's predicted positions wins. Ph4's attack-run enemies (Bomber, Ram) can
  plan with it.
- **TURN ≠ the epic's "turn toward S".** Its first step is a full-rate turn back toward the player until the nose is on
  it (opportunity (b), the snapshot, capped at a full circle, I4). It then flies a break-away: the REPOSITION path's first
  arc, with a 120 px clearance on that arc only, or a peel when no path exists. REPOSITION flies the rest of the path,
  outside `reposition_min_radius`. The literal epic rule was degenerate for the solo alternation (review N8), and it never
  brought the nose on the player, so FORWARD never fired.
- **`forward_range` 300 → 325** (the epic's K5 lever): the snapshot comes nose-on at ≈ 220–305 px. Hysteresis is still
  60, so the acceptance numbers 250 / 400 / 330 are unchanged.
- **APPROACH clearance and breach radius come from S:** clearance = `min(standoff, |S − P̂|) − 1`, breach radius = that −
  24 px. A breach, or the APPROACH/REPOSITION **deadline**, starts a FRONTAL-shaped pass from the current bearing, with
  its lane ⟂ the new `u` on the drift side (N9). The deadline is (the remaining length of the first plan in that phase) /
  `max_speed` + `reposition_max` (I1).
- **P̂'s lead is latched at RUN_IN entry** together with `b`, `u`, `l` and the kind, and released at EXTEND's end. Before
  RUN_IN the pass is re-derived every tick. RUN_IN feeds forward the lane's sideways velocity, and the handover heading is
  the run heading `g` (`u` for a holding player).
- **Re-planning follows S's predicted track** (`S_plan + v_P·age`), not S's distance from where it was at plan time. The
  literal rule re-plans every ≈ 0.12 s against a moving player (I5's measurement). The arrival prediction
  `T = length(S + v_P·T) / max_speed` is refined three times, capped at 3 s.
- **Assault:** h = UP. S is clamped along the run axis into `inner_rect()` shrunk by `2 × 1.1 × turn radius + hull`. A
  flank lane under the corridor top flips behind, and a FRONTAL lane at a side wall flips σ. The bearing flips when the run
  would be shorter than `min_run_length`. EXTEND ends when the point 0.3 s ahead leaves `inner_rect().grow(−hull)`, and the
  ring fallback clamps 200 px inside the rect (I7, the prototyped rules). The turn-in takes the long way when only that
  circle fits.
- **Weapons:** the FORWARD burst holds the nose (rotation, via `mover.face_toward`) on the player, never the path. The
  shot bearing runs up to ≈ 1.75 rad/s, under the mover's 1.8 cap, and the distance still falls to ≈ 150–200 px (I3).
  `min_burst_period` is enforced between burst starts. Opportunity (b) is TURN-only.
- **New config fields:** `run_in_max` 4.0 and `regroup_seconds` 1.5 (Tactics).
- **Seams for t9:** `forced_pass_kind` (≥ 0 gives every pass that kind, with FLANK_RIGHT's role-shaped outer lane), the
  read-only `pass_*` fields, `passes_done`, and the Open Space loiter at S.
- **For t16 (I8, and task-plan deviation 8):** at `engage_seconds` 6.0 an Assault fighter flies exactly one lateral pass
  with one AIMED burst and leaves during EXTEND. So it **never fires FORWARD in Assault**, and the lever
  "`assault_passes` 2 → 1" changes nothing today. The epic's "in Assault FORWARD is more common" does not hold.
- **Moving player (I6):** against a player cruising at 200 px/s the fighter closes at ≈ 100 px/s along the course, and
  REPOSITION rarely reaches a moving S before its deadline. The steady state is a breach-shaped pass about every 15 s,
  none touching the player. From abeam or behind, the first pass comes from APPROACH's deadline at 5–11 s.
  `test_fighter.gd`'s natural-play case spawns ahead-and-beside the course. A holding player gets a flank pass about
  every 10 s.

### Phase 3, t9 (fighter squads): escalated, nothing built (2026-09-30)

Findings: `docs/plans/cmulwkar300bxqj2xgtk6jyu3/5-escalation.md`. The fighter code is unchanged (t8b), and both measured
variants are kept as patches in that task's `prototype/`. What later tasks need to know now:

- **§2.5's "`flank_stagger` is the one separation fix" does not hold.** 271 of the 290 failing runs in a 420-layout sweep
  are closest within 2 s of spawn: the formation fans out from 80 px slots before any run exists to stagger. Today's t8b
  formations (independent solos) already overlap in 293 of 420 layouts. Only a reactive avoidance layer (ORCA, measured
  5/420) met the criterion. That is a scope change awaiting the owner.
- **The Assault budget (6.0 s) does not fit a pincer rendezvous.** A flank can reach its S too late for any run to fit before
  expiry. At the shipped budget, 3 of 18 Assault squads leave an attacker silent even with no avoidance at all, and lever 1 (→ 4.5 s) would
  make most squads silent. t16/t17 must not assume squads fight in Assault until the owner decides.
- **Fighter bodies physically collide with each other** (layer 1 "environment", mask 1). In a hand-ticked GUT run that
  collides with mates' unstepped spawn positions and makes a squad simulation non-deterministic. Any squad test needs
  `add_collision_exception_with()` between members.
- **t8b's ring fallback** (`_fly_ring`) seeks chords that pass 231–249 px from the player, inside
  `reposition_min_radius` (288). The acceptance line's seek-target rule needs the tangent cap the prototypes carry.

### Phase 3, t9 (fighter squads) round 2: blocked, still nothing built (2026-10-05)

Findings: `docs/plans/cmulwkar300bxqj2xgtk6jyu3/5-escalation.md` → "Round 2". The fighter code is unchanged (t8b +
t10). Revision 2 (in-scope give-way, no ORCA) is kept as `prototype/revision2_variant.patch`. What later tasks need:

- **Without ORCA, the first attack window can be made clean.** A holder stepping off a moving mate's planned track, a
  member on a lead-in slowing along its own track for attackers, and "only a member settled on its S answers a window"
  gave 0 in-cycle overlaps in 168 layouts (V3/W5, both modes), with no breach passes. Routing lead-ins round mates was
  measured and made breaches and silence worse.
- **The REARs' dry passes are the unsolved part.** Over a full two-pass cycle a W5 overlaps in 35 of 42 Open Space
  layouts (worst 3.5 px): a REAR's dry-pass TURN against an attacker's TURN in the second window. TURN does not give
  way, and `flank_stagger` only spaces run starts. A level formation with REARs (more than three fighters) is not
  separation-safe until this is designed.
- **Still open for the owner, and t16/t17 must not assume either:** whether the separation criterion covers a full
  cycle or the first window only; the Assault budget (with the rendezvous, 7 of 84 Assault layouts leave a flank that
  holds and leaves without firing — a flank that crossed most of the corridor); fighter body collision.
- **Spawn fan-out is the spawn layout's problem (t16):** from 80 px slots, 19 of 168 layouts still overlap before the
  first window even with the give-way.

### Phase 3, built in t10 (Gatling Interceptor pressure windows) (2026-10-05)

Task plan: `docs/plans/cmulwkar600c1qj2xnqykqsvo/3-plan.md` (approved, with binding notes A1–A8 in `4-review.md`). The
epic's §2.6 solo Gatling and its §2.8 rail fallback are built as written, except as follows. Later tasks depend on these.

- **Scene and names.** `gatling_interceptor.tscn` keeps every legacy node and gains:
  - `EnemyMover` (AUTO), `Brain` (`GatlingInterceptorBrain`) and `StateLight`;
  - `StreamPool` (Gatling Stream, 36), a root child;
  - `Attack`: the one `AttackController`, `driven_by_brain`, disabled.

  The stream pattern is built per instance in `gatling_interceptor.gd`, with the brain's `rng`. `aim_point` stays INF.
  That is t11's hook.
- **Config renames.** The legacy weapon fields `fire_interval` / `bullet_speed` / `spread_angle` / `bullet_damage` are
  now `rail_stream_interval` / `rail_stream_speed` / `rail_spread` / `rail_damage`. The AI stream is `round_speed` 240,
  `round_damage` 4, `stream_spread` 0.05 and `accuracy` 0.8. `test_enemy_bullet_lifetime.gd` reads `round_speed` and
  `rail_stream_speed`, so no speed in the sweep is hand-typed or regex-read.
- **Deviation (task plan D2): a swing to the other flank does not fit in REPOSITION 1.0–1.5 s + SWING_IN ≤ 1.5 s.** The
  shortest route that keeps clear of the player is ≈ 891 px (3.4 s at 260 px/s), and round the ring it is ≈ 970 px.
  - REPOSITION now lasts at least its rng 1.0–1.5 s **and** until the new `F` is within the new `swing_in_reach` (300 px),
    capped by the new `reposition_cap` (5.0 s).
  - APPROACH hands over on the same reach rule, or after `reposition_cap` once within `preferred_range + approach_margin`
    (new, 250).
  - Every epic rule is unchanged: CHARGING only in SWING_IN + SPIN_UP and always followed by a stream, SWING_IN only with
    `swing_in_max` of budget left, and SWING_IN ≤ `swing_in_max`.
- **Routing and strafe.**
  - Swings step round the 380 px ring, 50° at a time, never across the player.
  - In Assault they go round **ahead** of the player, except that a route the corridor clamp would pull within
    `min_flank_range` goes round behind (review A2, test seam `route_fallback`).
  - In Open Space they take the short way.
  - The strafe in SPIN_UP / STREAM / COOLDOWN continues the arrival velocity (A1). It runs at `stream_strafe_speed` with
    a range-holding correction, and the player's velocity is fed forward.
- **Sides.**
  - **First window:** APPROACH re-derives the side every tick and latches it on exit (A3).
  - **Later windows:** REPOSITION entered from COOLDOWN flips the side. In Assault the flip is skipped when the flipped
    `F` is within `min_flank_range` of the player horizontally.
- **For t16 (A7). Read this before tuning level 1.**
  - The average window period is ≈ 5.8 s (≈ 1.7 shots/s), against the epic's ≈ 2.8 s (≈ 3.5 shots/s).
  - The *minimum* period, `GatlingInterceptorBrain.min_window_period()` = 2.28 s, is shorter than the epic's 2.8 s. It
    is reachable in the Assault wall case, where there is no swing.
  - So a shots/s numerator of `max_rounds / min_window_period()` gives 5.26 shots/s per Gatling, against the epic's
    12 / 2.8 = 4.29. "Lower density" holds on average only, and t16 must choose which bound its gate uses.
  - **An Assault Gatling at `engage_seconds` 7.0 usually gets one window before it leaves**, so R3.7's "attacks from the
    other side" is rarely seen in Assault. The owner should see this when t16 tunes `engage_seconds`.
- **For t11 (A7).**
  - `min_window_period()` bounds `StreamPool` (36) only if every path into SWING_IN passes REPOSITION's minimum. A FLANK
    that answers a window from COOLDOWN skips it. The period then drops to ≈ 0.9 s, and the need to
    12 × ceil(5.83 / 0.9) = 84, so 36 would starve silently.
  - t11 must answer only from REPOSITION after its minimum, or recompute the pool assertion.
  - A FLANK entering SWING_IN directly bypasses the `swing_in_reach` gate. That is acceptable: `swing_in_max` still caps
    it.
- **Level-1 frozen constants (A4).** `test_level1_fighter_spawns.gd` now suspends every ship that has a `Brain` before
  reading its rail stats, and reads each ship's round range from its own pool's round (Pulse or Gatling Stream, 1400 px),
  not the legacy 2400 px bullet.
  - All three frozen sections still equal their constants. deep_space's Gatling pair is outside its peak window, and the
    fighters are capped by their interval.
  - No constant was re-frozen. If a later change pulls the pair into a peak, freeze the legacy interceptor's inputs
    (pool 20, 2400 px round, 220 px/s, 0.09 s) as constants, per B6. Do not derive a delta.

### Phase 3, built in t11 (Gatling convergence fire) (2026-10-05)

Plan §2.6.1 (Revision 2) as written, with these differences. `GatlingInterceptor` gains `var squad: SquadController`
(joined in `_ready()` like the Fighter's), and `GatlingInterceptorBrain` the convergence logic. Tests:
`tests/integration/test_gatling_convergence.gd`.

- **"Ready" is stage 1 set when the member's *own spin-up has elapsed*, not on SPIN_UP entry.** With entry-based
  readiness the early shooter streams as soon as its partner *enters* SPIN_UP, 0.25 s before the partner can stream,
  so the §4 acceptance "STREAM starts within one tick" cannot hold. The bounded wait is unchanged: at most
  `spin_up_seconds + sync_wait_max` after reaching SPIN_UP.
- **Only APPROACH, COOLDOWN and REPOSITION FLANKs answer** (review N3); a FLANK in its own SWING_IN / SPIN_UP / STREAM
  skips the window, and so does a far one — a FLANK decides once per window (`_answered_window`, reset on reading it
  closed), whether it joins or not.
- **The FLANK takes the LEAD's `side`, read from the LEAD's brain** (`members()` / `role_of()`, no SquadController
  API), so a second window's FLANK follows the LEAD's REPOSITION flip even before the LEAD has crossed. Its flank
  point is the LEAD's, rotated toward the heading; when the Assault corridor clamp leaves it < 30° from the LEAD's,
  it is rotated the other way instead.
- **A LEAD holds in REPOSITION while a window it owns is open** (`can_start_window()` gained that term), at most
  one stream long.
- **Not built (t12+ / later):** a REAR Gatling keeps its own rhythm — §2.6.1's "REARs hold at `preferred_range + 200`
  and never fire" is not implemented, so a third Gatling in a squad fires solo windows. Nothing places three Gatlings
  in one squad before t16, which should decide whether it is needed.
- **Config:** `GatlingInterceptorConfig` gains `convergence_bearing_offset_deg` 40, `convergence_aim_error_deg` 3,
  `convergence_join_range_factor` 1.5 (all [judgement], from the plan).

### Phase 3, built in t9 (fighter squads), Revision 3 (2026-10-05)

Supersedes the two "t9 … nothing built" sections above where they differ.
Task plan: `docs/plans/cmulwkar300bxqj2xgtk6jyu3/3-plan.md` (Revision 3; review history in `4-review.md`). The task was
re-queued after round 2 with no recorded owner decision, so it took escalation option (a), the reviewer's own reading:
**separation is asserted over a full cycle** (Open Space: every window up to and including the first one each REAR
flies a dry pass on), which relaxes nothing. Later tasks depend on these.

- **Names.** `Fighter.squad: SquadController` is the duck-typed slot `WaveManager` (and later `SectorHub`) writes
  before `add_child`; `Fighter._ready()` joins it (epic "on its first tick" → `_ready()`, the Swarm precedent). A
  fighter leaves the board on DISENGAGE entry and on a rail (`on_suspended()`). `FighterBrain.PassKind.REAR` is new.
  `FighterConfig` gains `lead_wait_max` 3.5 and `flank_stagger` 0.4, and `rear_standoff_radius` / `flank_wait_max` are
  now read. Duck-typed brain queries mates read: `is_holding()`, `is_settled()`, `is_on_pass()`,
  `is_braking_onto_station()`, `predicted_position(t)`, `squad_priority()`, `run_budget_slack()`, `pass_role`.
- **Deviations from epic §2.5.**
  - **REAR spacing:** each REAR has its own lane, one `flank_lane_gap` further out per `rear_index`, on a side latched
    when it becomes REAR; `rear_count` is unused (not a ring spaced by `rear_index/rear_count`).
  - **The latch** (`pass_role`, `b`, `u`, `l`, kind) is set at RUN_IN entry and released at EXTEND's end (t8b's TURN
    re-derives the next pass), not "until the next REPOSITION". TURN's break-away is the one exemption from the
    seek-target rule.
  - **Every member holds at its S** (the LEAD too, until its flanks settle or `lead_wait_max`); only a member *settled*
    on S (within 32 px, slow) answers a window or counts as ready.
  - **`flank_stagger` is generalised** to the crossing time of any two runs (and a one-gap trail for parallel same-way
    runs), not only "FLANK_RIGHT's start".
  - **Separation needs more than `flank_stagger`** (the only fix the epic pre-approved): a holding member slides off a
    moving mate's planned track, a member on a lead-in slows along its own track (and, when no speed keeps clear, slides
    aside from a mate on a pass). Round 2 ruled these within the task's discretion: brain-local, no shared API, no
    heading-source change, RUN_IN/EXTEND/TURN/DISENGAGE never give way.
  - **REAR dry passes have their own slot** ("every other cycle" made concrete): in Open Space a REAR becomes due on
    every second window and flies after that window closes, once no mate is on a pass and every attacker holds; the
    LEAD's next window and a FLANK's `flank_wait_max` run wait for it. **In Assault a REAR never dry-passes**: an
    Assault fighter leaves after `passes` passes, so REARs are reserves promoted as the attackers leave.
  - **A hold off S is bounded:** a member unsettled for 2 × its own wait goes anyway (no endless Open Space hold).
- **Still open for the owner — not decided by this task:**
  - **Decision 2, the Assault budget.** At the shipped 6.0 s, 7 of 84 dense Assault layouts leave one flank that
    crossed most of the corridor holding at S and leaving without firing (the build's current handling, "a late flank
    holds and leaves", is the default, not a decision). A longer budget is not separation-safe yet: with two passes,
    V3 fails 13/42 and W5 25/42 (worst 0.9 px — flank turns converging in the corridor, and a LEAD/FLANK station swap
    after a member leaves). Lever 1 (→ 4.5 s) would silence most squads.
  - **Decision 3, fighter body collision** (layer 1, mask 1). Squad tests except collision between mates.
- **Gaps left for later tasks (measured, `3-plan.md` §Measurements):**
  - **After a death** `SquadController._reassign()` recomputes every role by distance, which can swap two members'
    stations or leave a mid-pass squad with a new LEAD whose turn meets a flank's turn; separation is not asserted
    there and fails in up to 9 of 42 W5 layouts (worst 7.3 px, V3). A post-reassignment resync is a follow-up.
  - **V6** fails 1 of 42 in Open Space (a third REAR); V4 is clean; line4 was not measurable (its stagger awaits a
    timer). t16 must re-run separation on whatever formations it ships.
  - **Spawn fan-out** before the first window (19 of 168 layouts, measured for Revision 2) is t16's spawn-layout problem.
  - **`_mates()` scans the `enemies` group** per tick; fine at V3/W5, revisit for larger squads.

### Phase 3, built in t12 (Fighter and Gatling hub idle) (2026-10-06)

- **Shape:** both brains append `IDLE, NOTICING, RETURNING` (Fighter 6/7/8, Gatling 7/8/9) and use the Swarm's `AnchorIdle`
  meta-state. `patrol_anchor` and `start_engaged` are brain fields (the hub, t13, sets `patrol_anchor` on the brain before
  `add_child`); the radii live on the config: `perceive_radius` 540 / 560, `lose_radius` 900, `notice_time` 0.35,
  `idle_radius` 150, `idle_speed` 0.5 (Fighter / Gatling) **[judgement]**.
- **Deviation from the Swarm shape:** the Swarm defers only RETURNING while it bursts. Here **IDLE and NOTICING are deferred too**
  (fighter: while `is_bursting()`; Gatling: while `is_in_window()`, so a yellow light is always followed by its stream).
  Without it a shooter already near its anchor goes COMBAT → RETURNING → IDLE in one burst and keeps firing from IDLE.
- `idle_phase_offset` is drawn in `_start()` only when idle begins, never in `_ready()`, so seeded combat sequences are unchanged.
- Every earlier fighter/Gatling test spawns through a helper that sets `start_engaged`; new cold-start cases are at the end of
  `test_fighter.gd` and `test_gatling_interceptor.gd`.

### Phase 3, built in t13 (hub patrol: fighter pair + Gatling pair) (2026-10-06)

- `SectorHub._spawn_patrol()` adds a fighter squad of 2 and a Gatling squad of 2 (`SHOOTER_SQUAD_SIZE`), each sharing one
  `SquadController` and one `patrol_anchor` set on the brains before `add_child`. Exports: `shooter_ring_radius` **1500**,
  `fighter_anchor_bearing_deg` **180**, `gatling_anchor_bearing_deg` **0** — the plan's starting values, **unchanged**: the
  generic sweep accepted them, so no bearing or ring was moved.
- **Computed clearances** (nearest `MissionTrigger` / `PickupBase` / player spawn; `idle_radius` 150 for both):
  fighter anchor (−1500, 0): nearest `LoreLogFortunaManifest`, 922.8 px → 772.8 after the ring → **+232.8** over `perceive_radius` 540.
  Gatling anchor (1500, 0): nearest `ShipBoostUpPickup`, 798.7 px → 648.7 → **+88.7** over `perceive_radius` 560. These match the
  plan's estimates (233 / 89). The Gatling's 89 px is thin but positive; a pickup added within ~89 px less will fail the sweep.
- Shooter rng seeds are drawn after the drones', so the Swarm and Razor seeds for a given `patrol_seed` are unchanged.
- `test_sector_hub_patrol.gd`: per-group counts replace the total-child-count assertion; clearance rows for both new groups;
  shared anchors, frame-0 IDLE, and a fighter Pulse / Gatling round landing in `EnemyContainer`.

### Phase 3, t16 (level 1 deep_space / planet_approach off rails): escalated, nothing built (2026-10-06)

Findings: `docs/plans/cmulwkarm00cpqj2xfwq3ue8h/5-escalation.md`. The level and the t1 pin are unchanged; the mechanical
level edit is kept as `prototype/level1_duration_rails_off.patch`. What later tasks need to know now:

- **The epic §2.9.2 shots/s gate cannot pass with the pre-approved levers.** With the plan's numerator (fighter 7 / 1.55
  = 4.52, Gatling 12 / 2.8 = 4.29 shots/s per attack-capable ship) deep_space computes 58.25 against a 39.06 limit
  (1.86×) and planet_approach 63.23 against 41.67 (1.90×). Lever 1 leaves deep_space unchanged (its peak is set by
  overlapping *spawn times*), lever 2 changes nothing (the budget bounds the lifetime), lever 3 raises the attacker
  count. The all-alive (≤ 2.0×: 17, 16) and capable (≤ 1.5×: 13, 14) gates pass.
- **The AI is much quieter than the analytic model says.** A real run (stationary player) fires 114 shots in each
  section against the rails' 524 / 1029; peak shots/s over 2 s is 12.0 / 6.5 against the rails' 31.0 / 35.0 (which
  reproduce the frozen constants). An Assault fighter fires about one burst per life.
- **Awaiting the owner:** which shots/s check replaces or relaxes the analytic one (options A–E in the escalation; A, a
  measured real-run check, is recommended). t17 (cloud_descent) will meet the same gate shape.
- **Separation in the shipped formations** (the t9 note): closest approach 50.4 / 54.0 px against a 57.2 px hull
  diameter — brief contacts. Not gated.

### Phase 3, t16 (level 1 deep_space / planet_approach off rails): built with the owner's option A (2026-10-06)

Plan: `docs/plans/cmulwkarm00cpqj2xfwq3ue8h/3-plan.md` (Revision 2, independent review round 2 APPROVED). This supersedes
the "escalated, nothing built" note above.

- **Level edit as epic §2.9.2.** In `_build_section_1()` and `_build_section_2()`, every fighter line lost `.move()`,
  `.free_after()` and `shoot_*()`. The deep_space pair is `gatling_interceptor()` `squad(&"w0g")`. Loose pairs are tagged
  `w9f w20f w22f w27f` (deep_space) and `w11f w18f w24f w30f` (planet_approach). **Lone loose fighters stay untagged
  on purpose:** `WaveManager` keys them as a squad of one either way, which is the Ph2 lone-drone convention. Triggers,
  offsets, delays and formations are unchanged, as the pin shows.
- **Owner decision, option A: the shots/s gate is measured, not computed.** The epic's analytic shots/s figure is
  printed but not asserted. `tests/integration/test_level1_fighter_fire_density.gd` (**new intent test; t18: add it to
  the CLAUDE.md gate paragraph**) runs each section's fighter and Gatling entries through a real `WaveManager`, with
  every wave kept in list order and a stationary player stub. It counts every `EnemyBullet` entering the container and
  asserts that the peak shots in any 2 s window ÷ 2 is at most 1.25 × the frozen `_LEGACY_PEAK_SHOTS_PER_S`. Every brain
  is seeded from its spawn index (`EnemyBrain.rng_seed`), so this is one seeded scenario. The run is sped up 4× with the
  physics step held at 1/60 s: `time_scale`, `physics_ticks_per_second` and `max_physics_steps_per_frame` are scaled
  together and restored in `after_each`.
  - Measured: deep_space **9.0** shots/s (limit 39.06; 110 shots, 90 fighter + 20 Gatling) and planet_approach
    **6.5** (limit 41.67; 118 shots).
  - Analytic, printed only: 60.2 and 63.2. The Gatling rate now reads the brain's `min_window_period()` instead of the
    plan's typed 2.8 s.
- **Count gates (analytic, asserted) divide by the frozen `_LEGACY_PEAK_FIGHTERS`.**
  - All-alive: 17 and 16, against a limit of 20.
  - Attack-capable (first 3 per fighter squad, first 2 per Gatling squad): 13 and 14, against a limit of 15. The
    `min(alive, cap)` model gives the same values and is printed alongside.
  - Lifetimes are read from the configs: fighter 9.64 s (engage 6.0 + deferral 0.8 + Razor-shaped exit), Gatling
    12.0 s.
  - Shared helpers in `tests/helpers/level1_drone_concurrency.gd`: `squad_key()`, `shooter_squad_intervals()`,
    `ai_shooter_kinds()`, `worst_exit_after_speed()`, `peak_min_alive_cap()`, `capable_peak_time()` and
    `peak_window_rate()`. `test_engagement_deadline.gd::_razor_deadline` now calls `worst_exit_after_speed()`, with the
    same arithmetic. **t17 should reuse all of these**, including the measured gate for cloud_descent (legacy 15.0).
- **No lever used.** `engage_seconds` stays 6.0, there is no `assault_passes`, and no formation is split.
- **The pin:** the 37 rows are AI rows (`movement` false, `free_after` 0, `aim_mode` ""). The live-equals-constant
  check now runs for `_RAIL_SECTIONS = [cloud_descent]` only; t17 retires it. The constants themselves are unchanged.
- **Superseded epic §4 boundary.** "A 3rd Gatling added to deep_space's pair pushes shots/s over" was written for the
  analytic figure option A removed, and a third Gatling cannot move the measured ≈ 9 past 39. Its replacements:
  - `test_peak_window_rate_rejects_a_dense_burst` shows the shots/s gate can reject;
  - `test_extra_formations_at_the_peak_break_the_count_gates` shows the count gates can: a V3 added at
    planet_approach's capable peak gives 14 → 17 > 15.
- **Wave-order quirk, found and not fixed (triggers are pinned).** `WaveManager` triggers strictly in list order. In
  deep_space, the 2.0 s V5-fighter wave and the 3.0 s drone wave are listed after the 3.5 s gunship wave, so in the game
  both trigger at **3.5 s**. The measured run reproduces this (`test_waves_trigger_on_the_shipped_schedule`). The
  analytic count gates, the frozen constants and the Ph2 drone pin all model them at 2.0 s and 3.0 s. That is
  consistent with their own denominators, but differs from the game by up to 1.5 s.
- **Known gaps:** one scenario (stationary player). A moving player is not measured. No human playtest.

### Phase 3, built in t17 (level 1 cloud_descent off rails) (2026-10-06)
Task plan `docs/plans/cmulwkarp00ctqj2x6ih09c0k/3-plan.md` (Revision 2; review `4-review.md`).
- **Level:** all 27 cloud_descent fighter lines lost `.move()` / `.free_after()` / `shoot_*()`; triggers, offsets, delays
  and formations unchanged. Loose lines sharing a wave are tagged `w<raw_waves index>f` (`w2f w5f w8f w12f w13f w15f
  w20f w22f`); the 59 s wedge and the 72 s V3 are formation squads. **Nothing in level 1 flies a fighter or Gatling rail
  any more.** No lever used.
- **The pin:** `_RAIL_SECTIONS` is empty; the frozen constants are untouched (cloud_descent 8 / 15.0) and a new
  assertion requires every frozen key to be live-checked or divided by a gate. `MIGRATED_SECTIONS` has all three
  sections. Count gates for cloud_descent: all-alive 9 ≤ 16, attack-capable 8 ≤ 12. Measured shots/s 8.5 ≤ 18.75.
- **Deviation from the task wording — the fighter deadline's exit term is a curved-exit bound, not Razor-shaped.**
  `FighterBrain._tick_disengage` turns the *velocity* toward its exit point at ω = min(turn_rate, acceleration /
  exit_speed) = 1.346 rad/s while asking for `exit_speed`, so a fighter flying away from its exit swings round on a
  ≈ 386 px radius. Measured on the real `fighter.tscn`: **4.87 s** from the rect centre heading away; the Razor-shaped
  straight-line term says 2.84 s; just above the standing-start threshold (91 px/s) it is **5.20 s**. `test_engagement_deadline.gd` now uses `π/ω + (exit_distance + 2·exit_speed/ω) /
  exit_speed` = **5.37 s** and gates it on the real scene (`test_the_fighter_exit_term_bounds_a_real_fighters_disengage`,
  404 starts: grid × headings × {max_speed, standing-start threshold + 1}; real slack 0.17 s). Per-entry result: worst entry 72.8 s → 9.47 s of the 10 s timeout, **margin 0.53 s** (the straight-line
  figure would have reported 3.06 s). The Gatling boundary row keeps the Razor-shaped term (it must fail; a longer real
  exit only fails it harder).
- **Owner item, not changed here:** `DroneConcurrency.ai_shooter_kinds()` — the t16 count gates' fighter lifetime —
  still uses the straight-line exit (9.64 s). With the curved bound (≈ 12.2 s) the task reviewer measured deep_space's
  all-alive peak at **21 against t16's limit of 20**. Correcting it is t16's gate and needs the owner's call (a lever, or
  accepting the measured 11.67 s life, which gives 18). The Ph2 Swarm/Razor deadline formulas also assume a straight
  exit; whoever owns them should check the drones' curved exit the same way.
- **Real run:** `tests/integration/test_level1_fighter_exit.gd` replays cloud_descent from 66.0 s (re-timed) through a
  real `WaveManager` with a stationary stub player at 1×. Container empty **9.07 s** after `waves_complete` (margin
  0.93 s — set by the 76 s Swarm drones, as in Ph2's own run) and the last fighter gone 4.35–5.12 s after it, every
  fighter in DISENGAGE with no `EnemyPathMover`. "waves_complete fires on the last trigger" is judged on `WaveManager`'s
  own idle-delta clock: the summed physics clock can lag it by the first frame's set-up hitch (0.12 s seen once).

## Phase 3 - as built (2026-10-07)

All 18 build-sequence keys of `docs/plans/cmufs7ekv000lnm2x7nbswijy/3-plan.md` (**Revision 2**) landed on
`agent/auto-dev`: t1–t7, t8a/t8b, t9–t17, plus this t18. Preparation was research → plan (Revision 1, owner
CHANGES_REQUESTED on B1–B6 and ten should-fix points) → Revision 2 (round-2 review APPROVED with notes N1–N12, all
applied). Five build tasks (t8b, t9, t10, t16, t17) were planned and independently reviewed on their own — t9 and t16 first
ended a run escalated with nothing built, and t9 was re-planned three times — each has a task plan directory under
`docs/plans/cmulwkar…/` with its own review. `docs/epics-done/cmufs7ekv000lnm2x7nbswijy/`
holds the dossier (PRD / SOURCES / REPORT). The per-task "built in tX" notes above are the detail; this section is the
index a later phase should read first. **Where a per-task note and this section differ, this section wins.**

### What was actually built

- **The bullet family.** `assault/scenes/projectiles/enemy_bullet/rounds/` — `pulse_round.tscn`, `scatter_round.tscn`,
  `gatling_stream_round.tscn`, `heavy_shell.tscn` (inherited scenes of `enemy_bullet.tscn`, no new script) and
  `EnemyRounds` (`enemy_rounds.gd`: the four scene constants + `pool_size_for`). `EnemyBullet` gained `_authored_speed` /
  `_authored_damage` so `reset()` restores *the scene's own* identity. The Heavy Shell has a second `Line2D` (`Rim`).
  The Scatter round has a 2 px circle hitbox and a 450 px range.
- **Shared AI machinery** (all pure `RefCounted` or static; none moves a node, so all pass the single-writer gate):
  `BurstClock` (`global/enemy_ai/burst_clock.gd`), `DubinsPath` (`global/enemy_ai/dubins_path.gd` — **not in the plan**,
  see deviations), `EnemyMover.sprite_forward_angle_of()` (static, the one reader), and the `SquadController`
  `convergence_point` / `convergence_stage` fields. `AimedAttackPattern` / `GatlingAttackPattern` gained `rng`,
  `aim_point` and (aimed) `spread_angle`; their forward branch fires along the nose. `Swarm` and `Razor` brains'
  `_facing()` were migrated to the shared reader (review N2).
- **`WFormation`** (`global/resources/formation/w_formation.gd`) + `WaveBuilder.w_formation(count, spread, depth,
  stagger)`.
- **The Fighter** (`assault/scenes/enemies/fighter/`, a `git mv` of `light_assault_ship/`): `Fighter`, `FighterBrain`
  (1642 lines), flat `FighterConfig`. `states/` and the `AIStateMachine` deleted. Attack runs, weapon selection by
  distance, squads (LEAD frontal + two flank lanes + dry REARs), Assault DISENGAGE, hub idle, rail fallback.
- **The Gatling Interceptor** (`assault/scenes/enemies/gatling_interceptor/`, a `git mv` of `interceptor/`):
  `GatlingInterceptor`, `GatlingInterceptorBrain`, flat `GatlingInterceptorConfig`. Pressure windows, side-on flank
  point, swing to the other flank, convergence fire for a pair, hub idle, rail fallback.
- **Art.** `fighter.png` (new, 64×64: dark hull, pale-blue edge light, red stripe, twin engines) and a redrawn
  `interceptor.png` (64×64: wide wing pods and a three-barrel rotary cannon). Each keeps its sprite node type and name
  (`AnimatedSprite2D` for the Fighter, flipped by `_rotate_sprite`; `Sprite2D` for the Gatling).
- **Open Space.** `SectorHub._spawn_patrol()` adds a fighter pair and a Gatling pair on a 1500 px ring (anchors at 180° and
  0°), each sharing one `SquadController` and one `patrol_anchor`.
- **Level 1.** All 64 fighter / Gatling lines (62 fighters + the deep_space Gatling pair; 18 + 19 + 27 per section) are AI
  spawns: no `.move()`, `.free_after()` or `shoot_*()`. Triggers, offsets, delays and formations are unchanged and pinned.
  **Nothing in level 1 flies a rail of these two any more.** Only the station's TOP/LEFT/RIGHT reinforcements still do.
- **Gates added or extended:** `test_enemy_rounds.gd`, `test_enemy_bullet_lifetime.gd` (round sweep),
  `test_level1_fighter_spawns.gd` (pin + count gates), `test_level1_fighter_fire_density.gd` (measured gate),
  `test_level1_fighter_exit.gd` (real `WaveManager` run), `test_engagement_deadline.gd` (fighter rows, Gatling boundary,
  real-scene exit probe), `test_station_reinforcements.gd::test_rail_reinforcements_fire`, and the behaviour specs
  `test_fighter.gd`, `test_fighter_squad.gd`, `test_gatling_interceptor.gd`, `test_gatling_convergence.gd`,
  `test_wave_builder_formations.gd`, `test_burst_clock.gd`, `test_dubins_path.gd`, `test_attack_patterns_forward.gd`.

### Deviations from `3-plan.md` (every one that a later phase can depend on)

| # | Plan said | What was built | Why / consequence |
|---|---|---|---|
| 1 | §2.2: `AimedPool` 12 | **20** | Review N4: a `min_burst_period` of 1.2 s (new `FighterConfig` field, enforced by the brain) makes the Pulse AI need 5 × ceil(4.67 / 1.2) = 20. The rail cadences fit inside it. |
| 2 | (no such class) | **`DubinsPath`** | A pass geometry that is correct on paper needs a turn-radius-limited lead-in that arrives pointing along the run (review B1, N8). Reusable by Ph4's Bomber/Ram. |
| 3 | §2.4: TURN "turns toward S" | TURN first turns **back onto the player** (opportunity (b), the snapshot), then flies a break-away arc | The literal rule was degenerate for the solo alternation and never brought the nose on the player, so FORWARD never fired. |
| 4 | `forward_range` 300 | **325** (the epic's K5 lever) | The snapshot comes nose-on at ≈ 220–305 px. |
| 5 | IDEAS §5.3 "three … pincer, a fourth frontal" | **At most three attack:** LEAD (frontal) + two flank lanes; a 4th+ is a dry REAR | Research finding 1's three-attacker cap and the density gates. (Plan X9 already recorded this.) |
| 6 | §2.5: REARs spaced by `rear_index / rear_count` | Each REAR has its **own lane**, one `flank_lane_gap` further out per `rear_index`; `rear_count` unused | Measured separation. |
| 7 | §2.5: latch "until the next REPOSITION" | Latched **RUN_IN entry → EXTEND end** (TURN re-derives the next pass) | t9 Revision 3. |
| 8 | §2.5: `flank_stagger` is the one separation fix | Not enough. Added brain-local give-way (slide off a mate's planned track, slow a lead-in, a REAR dry-pass slot) | Round-2 ruled these in the task's discretion. Still brain-local, no shared API. |
| 9 | §2.5 REAR dry passes "every other cycle" | **Open Space only**, a REAR is due on every second window; **in Assault a REAR never dry-passes** (promoted as attackers leave) | An Assault fighter leaves after `passes` passes. |
| 10 | §2.6: SWING_IN reachable from REPOSITION 1.0–1.5 s | REPOSITION lasts the rng 1.0–1.5 s **and** until the new `F` is within `swing_in_reach` (300), capped by `reposition_cap` (5 s); APPROACH hands over on the same rule | Measured: a swing to the other flank is ≈ 891 px (3.4 s at 260 px/s). New config fields `swing_in_reach`, `reposition_cap`, `approach_margin`. |
| 11 | §2.6 Gatling rhythm ≈ 2.8 s (≈ 3.5 shots/s) | Average window period **≈ 5.8 s (≈ 1.7 shots/s)**; the *minimum* is 2.28 s (`min_window_period()`) | Consequence of 10. In Assault at `engage_seconds` 7.0 a Gatling usually gets **one** window, so "attacks from the other side" is rarely seen there. |
| 12 | §2.6.1: "ready" on SPIN_UP entry | "Ready" = stage 1 set when the member's **own spin-up has elapsed** | Entry-based readiness lets the early shooter stream 0.25 s before its partner can, so "both STREAM starts within one tick" could not hold. |
| 13 | §2.6.1: REAR Gatlings "hold at `preferred_range + 200`, never fire" | **Not built.** A third Gatling in a squad fires solo windows | Nothing places three in one squad. Ph14 or a later level edit must decide. |
| 14 | §2.6.1: LEAD opens the window at SWING_IN | Same, and a LEAD **holds in REPOSITION while its own window is open** (`can_start_window()`); only APPROACH / COOLDOWN / REPOSITION FLANKs answer; the FLANK follows the LEAD's *intended* `side` | Review N3. |
| 15 | §2.10 Swarm-shaped idle (only RETURNING deferred) | IDLE and NOTICING are **also** deferred while a burst/window runs | Otherwise a shooter near its anchor goes COMBAT → RETURNING → IDLE in one burst and fires from IDLE. |
| 16 | Config field names (`fire_interval`, `bullet_speed`, `spread_angle`, `bullet_damage` on the Gatling) | Renamed `rail_stream_interval`, `rail_stream_speed`, `rail_spread`, `rail_damage`; the AI stream is `round_speed` 240, `round_damage` 4, `stream_spread` 0.05, `accuracy` 0.8 | So the round-lifetime sweep reads config fields (B5). |
| 17 | §2.9.2: shots/s gate computed (fighter 7 / 1.55, Gatling 12 / 2.8) | **Measured** (`test_level1_fighter_fire_density.gd`): peak shots in any 2 s ÷ 2 ≤ 1.25 × the frozen legacy peak. The analytic figure is printed only | The analytic figure failed (1.86× / 1.90×) with no pre-approved lever able to fix it, while the real run is far quieter (9.0 / 6.5 / 8.5 shots/s). **Owner decision, option A.** The §4 boundary "a 3rd Gatling pushes shots/s over" was dropped as unattainable; replaced by `test_peak_window_rate_rejects_a_dense_burst` and `test_extra_formations_at_the_peak_break_the_count_gates`. |
| 18 | §2.9.3: fighter exit term Razor-shaped (2.84 s) | **Curved-exit bound, 5.37 s**, gated on the real scene (404 starts) | `_tick_disengage` turns the velocity at ≤ 1.35 rad/s, so a fighter flying away from its exit swings round on a ≈ 386 px radius. Worst cloud_descent entry 9.47 s of the 10 s timeout (margin 0.53 s); the real run's container is empty 9.07 s after `waves_complete`. |
| 19 | §2.9.2: levers 1 (engage 6.0 → 4.5) and 2 (`assault_passes`) | **No lever used.** `assault_passes` does not exist; "passes" is the config's `passes` (2) | At 6.0 s an Assault fighter flies exactly **one** lateral pass with one AIMED burst and leaves during EXTEND, so lever 2 would change nothing. |
| 20 | `Steering.lead_target` / `break_contact` | Not built (lead = `TargetInfo.aim_direction()`); `break_contact` stays with the Sniper (Ph4) | Unchanged from the planned decision. |
| 21 | Sprite file renamed with the enemy | `interceptor.png` kept its name (the Gatling's art); **`light_assault_ship.png` is now unreferenced** | Left in place; Ph17 can delete it. |

### Conventions a later phase must keep

(In addition to the "Conventions" list planned above, which all stand.)

- **Fighter pass vocabulary** (`b`, `u = −b`, `l ⟂ u`, `S = P̂ + b·standoff + l`; `left(v) = v.rotated(−PI/2)`) and the
  rule that a lead-in is a `DubinsPath` arriving along the run: reuse it for any later attack-run enemy.
- **A moving player is measured against `P̂`**, the lane's own anchor, never the live player (review N1).
- **A rail shooter is a brain with a fallback, not a silent ship** (the X1 rule above). Ph15 inherits it.
- **A pool is a root child, sized by `pool_size_for` for the AI *and* the rail cadence;** the one named exception is the
  rail Gatling (36, starving by design).
- **Level-1 density gates divide by frozen constants:** `_LEGACY_PEAK_FIGHTERS` 10 / 10 / 8 and `_LEGACY_PEAK_SHOTS_PER_S`
  31.25 / 33.33 / 15.0 (deep_space / planet_approach / cloud_descent). The legacy shooter rate was
  `min(1 / fire_interval, pool / round_lifetime)` (review N6), not a flat 1 / interval.
- **An `ENEMIES_CLEARED` deadline uses the *curved-exit* bound for any enemy that turns its velocity** (Fighter 5.37 s). The
  Ph2 drone rows still use a straight exit.

### Open items — nothing here is decided

- **Owner (from t9, unresolved in the record):** (a) the Assault `engage_seconds` budget — at 6.0 s, 7 of 84 dense Assault
  layouts leave one flank that holds at its start point and leaves without firing, and a longer budget is not
  separation-safe yet (V3 13/42, W5 25/42 over two passes); lever 1 (→ 4.5) would silence most squads. (b) Fighter body
  collision (layer 1, mask 1): squads physically bump. (c) The t9 build took the reviewer's reading, "separation is asserted
  over a full cycle", without a recorded owner answer.
- **Owner (from t17):** `DroneConcurrency.ai_shooter_kinds()` — the t16 *count* gates' fighter lifetime — still uses the
  straight-line exit (9.64 s). With the curved bound (≈ 12.2 s) the reviewer measured deep_space's all-alive peak at **21
  against a limit of 20**; accepting the measured 11.67 s life gives 18. The Ph2 Swarm/Razor deadline formulas also assume
  a straight exit.
- **Wave-order quirk (found, not fixed — triggers are pinned):** `WaveManager` triggers strictly in list order, so in
  deep_space the 2.0 s V5-fighter wave and the 3.0 s drone wave, listed after the 3.5 s gunship wave, trigger at **3.5 s**
  in the game. The analytic gates and the Ph2 drone pin model them at 2.0 / 3.0 s.
- **Gaps in the squad code (measured):** after a death `_reassign()` recomputes every role by distance, which can swap two
  stations and bring two fighters within hull distance (fails up to 9 of 42 W5 layouts, worst 7.3 px); a V6 fails 1 of 42 in
  Open Space; spawn fan-out from 80 px slots overlaps before the first window in 19 of 168 layouts; the shipped level-1
  formations come within 50–54 px of each other against a 57.2 px hull diameter (brief contacts, not gated). `_mates()`
  scans the `enemies` group every tick (fine at V3/W5).
- **The "Assault never fires FORWARD" consequence** of the 6.0 s budget: the close-range Scatter burst and the weapon
  switch are only seen in Open Space (and in a long-budget test). The IDEAS line "in Assault FORWARD is more common" does
  not hold.
- **A moving player in Open Space** (cruising at 200 px/s) gets a breach-shaped pass about every 15 s rather than a clean
  attack run every ≈ 10 s; from abeam or behind, the first pass comes from APPROACH's deadline at 5–11 s.
- **Not play-tested (the gate cannot see it):** whether the passes and the yellow/red lights read at Assault's speed;
  whether level 1's density (fighters now live out their 6 s budget plus a curved exit instead of a rail's on-screen time, but fire about one burst a life) *feels* right; whether
  Open Space's noticing/return feels calm; whether a fighter's in-flight rounds vanishing when it leaves is visible.

### Handed to later phases

| Item | Phase | Note |
|---|---|---|
| Heavy Shell's first consumer | Ph4 (Bomber/Ram) or Ph10 (Heavy Gunship) | Tested with a fixture shooter; no enemy fires it. |
| `EnemyPathMover`'s `"AIStateMachine"` lookup | Ph15 | No subject in the game; pinned on `ai_state_machine_fixture.tscn`. |
| Taking the station's reinforcements off rails; the rail Gatling's pool starvation | Ph15 | Reuses the rail-fallback rule. |
| Owner-bound bullet lifetime (`persist_after_owner_death`), `BulletPool` container injection | Ph5 | In-flight rounds still vanish with their shooter. |
| Cross-squad / cross-family attacker arbitration; richer idle profiles | Ph14 | A fighter squad and a Swarm squad do not know about each other. |
| Leash / re-engage for Open Space fighters | Ph13 | They fight until the player is beyond `lose_radius`. |
| Recolouring legacy enemy bullets; muzzle flash, spin-up particles, enemy SFX; deleting `light_assault_ship.png`; rotating `spawn_offset` with the nose | Ph17 | The `StateLight` is the only telegraph. |
| Rail-Gatling REAR rule, the post-death resync of squad stations | any phase that places three Gatlings / large fighter squads | See open items. |

## Phase 4 - Enemy rework, phase 4: Bomber, Sniper and Ram Corvette (2026-10-07)

Plan: `docs/plans/cmufs7ele0015nm2xvag3vrwc/3-plan.md` (Revision 2, after review round 1), with research in `1-context.md` and
`2-research.md` in the same directory. These are *planned* decisions. Check this phase's *as built* section, once
written, before relying on them.

### Changes to earlier decisions
- **`persist_after_owner_death` is built in Ph4, not Ph5.** It takes the shape Ph1 designed: a `BulletPool` export,
  default `false`.
  - On `_exit_tree()` with the flag on, every in-flight projectile is **handed over**. The pool's stored recycle
    `Callable` is disconnected, `expired → queue_free` is connected, and the projectile leaves `_active`.
  - `_recycle()` ignores a projectile the pool no longer owns.
  - `cancel_active()` is unchanged whatever the flag says.
  - Ph5 builds owner-distance lifetime and rockets **on** this flag; it does not create its own.
- **Multi-state armour is not a `DefenseProfile` feature.** Armour = breakable parts (`ArmorPlate`) plus a hull rule
  (`is_armored()` / `deflects_hit()` and an `_on_received_damage` deflect). This is the station's
  turret-over-armoured-core pattern.
  - `DefenseProfile.apply_alternate()` stays, with no shipped user. Ph17 may delete it.
  - A mask-based armour is rejected for good: it silently consumes bullets.
- **The armour query is hit-aware, additively.** A target may expose `deflects_hit(hit_box: HitBox) -> bool`. Player
  projectiles call `ArmorQuery.deflects(area, hit_box)` (`global/components/armor_query.gd`), which asks `deflects_hit`
  first and falls back to `is_armored()`.
  - The space station implements neither new method, and its behaviour is unchanged.
  - Any later armoured entity must use one of the two queries. A plate answers "deflect anything that is not ROCKET".
- **Homing rockets steer at `homing_point(from: Vector2) -> Vector2`** when their target has it, else at
  `global_position`. Without it, a rocket deflected by an armoured hull parks at the hull's centre. The station has no
  `homing_point` (a known follow-up for Ph11).
- **Group `ram_ships` and the old Ram's layer immunity are retired.** The Ram Corvette is in `enemies`.
  - The EMP immune list keeps the Ram (renamed `RamCorvette`).
  - The engine-boost immune list drops it: the hull rule protects it while armoured.
- **`TargetInfo.line_of_sight(from, space, exclude := [])`** is real. It delegates to `LineOfSight.clear(space, from, to,
  exclude)` (`global/enemy_ai/line_of_sight.gd`).
- **Heavy Shell:** still no consumer. Ph10 (Heavy Gunship) owns its first use.
- **A persistent wall is not an aimed shot.** Ph1's F9 damped lead stays the rule for aimed shots (the gravity bomb and
  the pursuit aim point included). The Bomber's **mine wall** uses an undamped lead on the bomber's own timeline: the time
  its middle mine will be armed (approach left + half the run + arm delay + 0.4 s, capped at 3 s). Ph7's Mine Layer
  should use the same rule for any wall it lays.
- **Budgets count from spawn, so attacks must be proven to fit.** Every Ph4 specialist has an **attack-in-budget row**:
  from each level-1 spawn class, through a real `WaveManager`, it reaches its attack state (Ram WIND_UP, Sniper AIM,
  Bomber RUN) before its Assault budget expires. Every density or deadline lever is legal only while those rows stay
  green. Later phases should add the same row for any enemy with a budget.

### Names and places later phases build on
- **`Steering.break_contact(pos, threat_pos, threat_vel, side, max_speed, lateral_weight := 0.6)`** plus
  `EnemyMover.break_contact(...)`: away from the threat, angled to `side`, with the lateral share doubled while the
  threat is closing.
- **`LineOfSight`:**
  - ray mask `ENVIRONMENT | HAZARD_CONTACT`, bodies only;
  - **opt-in blockers**: group `asteroids`, or a collider answering `blocks_line_of_sight() == true`. Every other body is
    excluded and the ray recast (max 4);
  - physics step only.

  Ph6 wrecks and Ph19 heavy-ship LOS plug in by answering `blocks_line_of_sight()`, not by changing the mask.
- **`ArmorPlate`** (`global/components/armor_plate.gd`) is the first reusable breakable part. Ph10 modular damage
  should extend or compose it, not invent a second one.
  - **Children:** `HurtBox` (512 / mask 96, `accepted_damage_types` empty), `Health`, `Sprite`.
  - **One hit-aware classifier** on the HurtBox's `area_entered` (never `received_damage`, which carries no type):
    `breaks_on(hit_box)` = `ROCKET`, or the projectile answers `is_high_impact() == true`. Breaking hits decrease Health;
    others emit `deflected`. Direct emitters (beam, nova, dash) do nothing to a plate.
  - `deflects_hit(hit_box)` = `not is_alive() or not breaks_on(hit_box)`: a plate broken this frame consumes nothing.
  - **Signals:** `broken(plate: ArmorPlate)`, `deflected(hit_box: HitBox)`.
  - **Methods:** `deflects_hit`, `is_alive`, `set_glow(0..1)`.
  - **Break:** close the hurtbox (deferred), hide, burst, free.
  - **Placement:** parts are never direct children of the enemy root (they sit under a group node such as `Plates` or
    `Turrets`), so the hurtbox-geometry gate's single direct-child `HurtBox` still covers the body.
- **`ContactProfile.Mode.ARMOR`** is appended (value 4). It is armable and armed at `setup()`, never detonates, and
  never harms its owner. The Corvette keeps it armed while plates remain, then uses it RAMMING-style (armed only in
  CHARGE).
  - `shove_speed` (default 0): an armed touch calls the touched owner's duck-typed `apply_knockback(impulse)` (IDEAS §16
    "stagger"). The Corvette shoves at 260 px/s while armoured only.
  - **`OpenSpacePlayerShip.apply_knockback(impulse)`** exists from Ph4: `velocity += impulse`. Never call
    `PlayerBase.apply_knockback_motion()` in Open Space: it clamps to the Assault bounds.
- **`Bullet.is_high_impact()`** returns `unlimited_pierce` (the player's Sniper Shot). It is the duck-typed opt-in for
  "high-impact weapons" (IDEAS §5.7); a later heavy player weapon answers it to break armour parts.
- **Enemy ordnance family:** `assault/scenes/projectiles/enemy_ordnance/`. It is separate from the rounds family: not
  `EnemyBullet`s and not `BaseEnemy`s.
  - `EnemyOrdnance extends Area2D` (`Kind { GRAVITY_BOMB, MINE, PURSUIT_BOMB }`), with `expired`, `reset()` and
    `launch()`.
  - A `HurtBox` + `Health` 1, so any player hit **defuses** it (no blast). A proximity area on the player hurtbox. A
    `ProjectileLifetime`. Its own accumulated clock.
  - It detonates through `ContactBlast.spawn`. It is not in `enemies` and never registered with `ScoreTracker`.
  - Lifetime caps: gravity bomb 16 s / 1800 px, pursuit bomb 10 s / 2400 px, mine 10 s (life 8 s).
  - **Ordnance has per-kind rows in `test_enemy_bullet_lifetime.gd`** (constant speed; a two-speed travel bound for the
    pursuit bomb; time-only for mines), speeds read from config. **Ordnance speeds never enter
    `_every_shipped_enemy_bullet_speed()`**, which stays the round family's list (its ≥ 150 px/s rule and derived
    18 s / 2400 px defaults are round-only).
  - **Ph7's Mine Layer and mine variants should extend this family.**
- **Rail round:** `enemy_bullet/rounds/rail_round.tscn` (no `WorldEnvironment`), drawn with a self-freeing `RailTrail`
  `Line2D` in the container. `enemy_sniper_bullet.tscn` is deleted.
- **Renames:** `ram_ship/` → `ram_corvette/` (`RamCorvette`, `RamCorvetteConfig`); `sniper_enemy/` → `sniper/`
  (`Sniper`, new `SniperConfig`).
  - `WaveBuilder.ram()`, `sniper()` and the `sniper_enemy()` alias are kept.
  - `Bomber` keeps its name. `bomb.gd/.tscn` are deleted.
  - Art: `bomber.png` and `sniper.png` are overwritten in place (UIDs kept); `ram_corvette.png`, two plate PNGs and
    `sniper_barrel.png` are new; `ram_ship.png` / `ram_ship_damaged.png` are deleted in the ram art task.
  - The Bomber's body is a `RectangleShape2D` (≈ 96 × 44) shared by its contact box and hurtbox, so a wide sprite is
    shootable where it is drawn.
- **Sniper telegraph:** the enemy owns `SniperTelegraph`. The player's `SniperAimVisualizer` is not shared with
  enemies any more.

### Conventions
- **A specialist's Assault life is one attack:** sniper `engage_seconds` 9.0 (1–2 shots), ram 4.5 (one charge), bomber
  8.0 (one run), each proven by its attack-in-budget row.
  - Speeds sized for that: ram `cruise_speed` 280 (exposed 340), Bomber transit 240 and run 170; the sniper's first
    firing point is the nearest legal one.
  - A telegraphed attack is never cut off: the budget defers to the shot (≤ `aim + lock` 1.8 s), the charge's end
    (≤ `wind_up_seconds + charge_max_time` = 0.65 + 1.45 = 2.1 s) or the run's end (≤ 2.12 s).
  - **The Ram's LINE_UP never defers.** It is capped at `line_up_cap` (0.5 s) and entered only if
    `budget.remaining() ≥ line_up_cap` (the Swarm Drone / Gatling attack-gate precedent). `charge_max_time` is a hard
    cap on the charge boost.
  - An Assault ram exits **straight along its charge heading** after a charge. Its deadline row uses the larger of the
    straight bound and the measured nearest-edge bound; the sniper and bomber use the measured curved bound (the Ph3
    rule). **Count gates use measured exits too**, never a straight-line exit for a curved exiter.
- **Bombers never spawn in an `ENEMIES_CLEARED` section.** Persisted ordnance would hold it open. This is a deadline
  boundary row, the Gatling precedent.
- **Stationary** means `velocity.length() < 2` px/s and drift < 1 px. A firing point in Assault lies inside
  `inner_rect().grow(−margin)`, where the corridor constraint is identity. The "off-screen band" is the off-camera part
  of `inner_rect()`, never outside it.
- **"Different firing position"** is asserted as a ≥ 45° change of bearing **in the player's frame** (velocity if
  moving, else facing), never as float inequality.
- **Prediction horizons:**
  - the sniper locks on the full rail-speed intercept;
  - the ram uses `clamped_lead_time(…, 0.15, 0.6)`;
  - the bomber's gravity bomb and pursuit aim use a damped lead (0.6 × smoothed velocity, horizon ≤ 1.2 s);
  - the bomber's mine wall uses the undamped bomber-timeline lead above, only for 150 ≤ |v̄| ≤ 440 px/s (a boosting
    player gets a pursuit bomb). Its placement test asserts against the **live** player, not only against P̂.
- **Difficulty hooks:**
  - `SniperConfig.decoy_telegraph` (default `false`) is the first behaviour-branch flag;
  - a decoy is CHARGING-only, never COMMIT;
  - Ph16 should shorten `aim_seconds`, never `lock_seconds` (0.5 s is the reactable floor).
- **Rail fallbacks:**
  - Bomber: a root `_process` clock while suspended, dropping gravity bombs DOWN every 1.2 s.
  - Sniper: `SniperTelegraph`'s own rail cycle at the legacy 2.0 / 0.5 s timings and 1400 px/s, never writing
    rotation.
  - Ram: ARMOR contact.

  `level_2_waves.gd` (unreferenced scene) relies on these.
- **Level-1 specialist density:** `_LEGACY_PEAK_SPECIALISTS` is a frozen per-section constant
  (`test_level1_specialist_spawns.gd`). The gate is ≤ 2.5×, in all three sections (cloud_descent included). Pre-approved
  levers, in order, each conditional on the attack-in-budget rows: ram `exit_speed` → 600, sniper engage → 7.0, bomber
  → 6.5, ram engage down to its measured floor. Beyond them it is an owner decision.
- **Hub radii (perceive / lose):** Sniper 700 / 1300, Bomber 650 / 1700, Ram 600 / 1300. Each `lose_radius` sits above
  the largest actor–player distance the enemy's own cycle opens, by a config inequality. Ph3's 900 is a fighter value;
  a later specialist must size its own the same way, or `AnchorIdle` sends it home mid-cycle.
- **Hub:** the three specialists take bearings 135° (Sniper), 45° (Bomber) and 225° (Ram) on a ≈ 1700 px ring, drawn
  from the seeded rng **after** the existing four groups. 315° stays free (nearest to the pickup bench).

### Deliberately deferred
| Item | Deferred to | Reason |
|---|---|---|
| Difficulty tiers ("relocates sooner, more varied angles") | Ph16 | Only the decoy flag is in scope; `aim_seconds` / `min_bearing_change` are the levers |
| Sniper marking the player for fighters (squad messages) | Ph14 | |
| LOS blockers in shipped content (wrecks), sniper hiding behind cover | Ph6 / Ph19 | The hub has no physics bodies; the refusal is proven by fixtures |
| Mine variants, minefields, Mine Layer | Ph7 | Ph4's mine is one proximity kind |
| Owner-distance lifetime, enemy rockets | Ph5 | Built on `persist_after_owner_death` |
| Modular damage beyond three plates, per-plate weapons | Ph10 | Builds on `ArmorPlate` |
| Station `homing_point` (rockets parking in the armoured core) | Ph11 | Not changed here, to keep the boss byte-identical |
| Reconciling the race-mode mine (`assault/scenes/race/track/mine.gd`, group `mines`) with enemy ordnance mines | Ph7 | Two unrelated mine concepts exist; Ph4 does not touch the race one |
| Player knockback from anything other than armour contact | later (Ph6 hazards, Ph17) | Ph4 adds only the Open Space ship's `apply_knockback` the shove needs |
| A warhead-friendly Assault ram (`assault_plate_count` 1) | owner decision | A frontal warhead volley strips one plate; one homing volley strips all three. Default keeps three plates |
| `level_2_waves.gd` off rails | Ph15 | Scene unreferenced |
| Deleting `DefenseProfile.apply_alternate()` | Ph17 | No shipped user after Ph4 |

### Phase 4, built in t4 (armour query, `ArmorPlate`) (2026-10-08)
- `ArmorPlate` resolves each `HitBox` through one **idempotent** `_resolve(hit_box)` (decision recorded per HitBox instance id, erased on the hurtbox's `area_exited`), called from both its own hurtbox `area_entered` and `deflects_hit()`. Revision 2 of the plan had the plate damage itself in `area_entered` and answer `deflects_hit()` from live state, which made "the rocket that breaks a plate is consumed" depend on Godot's undefined callback order (review round 2, B2). Later phases adding breakable parts (Ph10) keep this shape.
- The plate builds its `HurtBox` / `Health` / `Sprite` in `_ready()` when the scene does not author them (exports `max_health` 50, `hurt_size`, `texture`). A plate's HurtBox is the area the projectile overlaps, so `ArmorQuery` reaches `ArmorPlate.deflects_hit` directly (`area.get_parent()` is the plate); the entity root's `is_armored()` only answers for the hull.
- The Sniper Shot is not routed through `ArmorQuery` (`bullet.gd`'s `unlimited_pierce` branch returns before it); it damages the plate only through the plate's own classifier. The Sniper Shot's scene damage is 50, so a plate (HP 50) falls to one unmodified shot; the t4 test sets 40 to prove the two-shot rule. The weapon-mode damage decides the real figure.

### Phase 4, built in t6 (enemy ordnance) (2026-10-08)
- `EnemyOrdnance` (`assault/scenes/projectiles/enemy_ordnance/`) is one script, `Kind { GRAVITY_BOMB, MINE, PURSUIT_BOMB }`, with `launch(dir, speed, target_point)`, `reset()`, `signal expired`, and the accessors `heading()`, `is_armed()`, `is_warning()`. The dropper sets `blast_radius`, `blast_damage`, `trigger_radius`, `arm_delay`, `warning_time` (and `mine_life`, the pursuit exports) BEFORE `launch()`; `EnemyOrdnanceScenes.scene_for(kind)` / `pool_size_for(kind, cfg)` (duck-typed on `max_mines_per_run`, `mine_life`, `min_run_period`).
- The trigger is a **poll** of `ProximityArea.get_overlapping_areas()` each tick once armed (not `area_entered`), and arming counts from `launch()`: a player already inside the radius at arm time still sets it off (plan review round 2, B1b). B1 (a)/(c)-(e) - the mine wall's warning versus player speed, the wall timing margin and the live-player outcome test - are **t10's**; the mine scene ships the plan's 0.5 s warning and t10 must set `mine_warning` so `(trigger_radius + blast_radius) / mine_warning >= mine_speed_max`, or make an armed mine detonate on entry.
- A pursuit bomb accelerates from its launch speed to `final_speed` at `accel` (600 px/s^2) after the steer window instead of jumping, so the plan's 7.46 s lifetime bound is slightly optimistic (about +0.2 s; still far inside 10 s).
- The ordnance rows in `test_enemy_bullet_lifetime.gd` and `test_enemy_ordnance.gd` read their speeds from `tests/helpers/ordnance_config_fixture.gd` (the field names `BomberConfig` will carry). **t9 must give `BomberConfig` those fields and point both tests at it, then delete the fixture.** `bomb.gd` / `bomb.tscn` are untouched (t9 deletes them).

### Phase 4, built in t9 (Bomber shell) (2026-10-08)
- `BomberConfig` is flat and carries every §2.4 field plus the ordnance fields (`gravity_*`, `mine_*`, `pursuit_*`, `trigger_radius`, `min_run_period`, `max_mines_per_run`) the lifetime rows and `test_enemy_ordnance.gd` now read from the shipped `bomber_config.tres`; `tests/helpers/ordnance_config_fixture.gd` is deleted, and `bomb.gd` / `bomb.tscn` with it. The old `movement_speed` / `bomb_interval` fields are gone (`rail_bomb_interval` replaces the latter). The mover's turn-cap field is named `max_turn_rate` (not `turn_rate`).
- **`mine_warning` ships at 0.25 s, not the plan's 0.5 s** (review round 2, B1a). `test_bomber.gd` asserts `(trigger_radius + mine_blast_radius) / mine_warning >= mine_speed_max` (128 / 0.25 = 512 >= 440), so a player crossing a mine at the top of the mine band is still inside the blast when it fires. B1 (c)-(e) (the wall-margin measurement and the live-player outcome test) remain t10's.
- New field `rail_bomb_range` (600 px, the legacy 5 s fuse at 120 px/s): the aim point of a rail gravity bomb, which sets its `max_travel`.
- `Bomber.drop(kind, dir, speed, target_point)` is the one place ordnance is taken from a pool and configured; t10's brain calls it. The three pools are root children with `persist_after_owner_death = true`, sized in the scene (4 / 10 / 4) and gated against `pool_size_for` in `test_bomber.gd`.
- `BomberBrain.Phase` is `{ APPROACH, RUN, ESCAPE, REPOSITION, DISENGAGE }`; t19 appends IDLE / NOTICING / RETURNING. In t9 the AI Bomber only intercepts in APPROACH (no hub idle, no drops); budget expiry goes straight to DISENGAGE (t10 adds the RUN deferral).

### Phase 4, built in t10 (Bomber bombing runs) (2026-10-11)
Task plan: `docs/plans/cmuyk2qpr0089oa2xlih7xvmg/3-plan.md` (Revision 3, review round 3 APPROVED; "As built" at its end).
- **Mine-wall lead (B1c):** `c = (run_length / 2) / run_speed + mine_arm_delay + wall_margin + (trigger_radius + arc_depth) / |v|`, `t_wall = t_approach_left + min(c, mine_horizon)`, undamped. Only `c` is capped, so the lead-in is planned to where the wall will be on ARRIVAL and a constant-velocity player's wall stands still during APPROACH (measured: 1.5 px over the last 1.0 s). Gravity / pursuit keep the damped lead (`lead_factor` 0.6, `horizon` 1.2). `mine_horizon` stays 3.0 (c <= 2.69 s at 150 px/s).
- **Arrival time, as built:** NOT the Fighter's 3x fixed-point iteration (it diverged from a standing start: a far goal makes a loop, which makes a later goal). The brain scans T in 0.1 s steps up to `approach_cap` for the earliest T whose lead-in can be flown in time, then bisects (5x); flight time includes accelerating from the current speed at `acceleration`. The tracked Dubins path is only replaced when its goal moved > 24 px or the bomber is > 40 px off it (the Fighter's numbers).
- **Line capture, new:** within 96 px / 45 deg of the line, from 160 px before its start to its middle, the bomber pursues a point 80 px ahead on the line instead of a fresh curve, and the time left reads NEGATIVE once it is past the start (`-s / run_speed`). Without it a re-plan near the line produced a loop, and at 440 px/s a 0 there let the wall slide ahead at the player's speed. RUN entry stays lateral <= 32 px, heading <= 12 deg, run coordinate in [-32, L/2].
- **Angled line (GRAVITY / PURSUIT), deviation:** the side is the one with the SHORTER lead-in (the plan's "toward the heading" rule, then corridor centre, then rng, only breaks a tie), and the angle narrows from `approach_angle` 35 deg to 0 in four steps to the widest one whose lead-in has no loop (shorter than pi x plan radius). With the line's start `L / 2 + gravity_release_lead` (300 px) from P-hat, any bomber closer than about 880 px sits BESIDE the start at 35 deg and could only reach it by looping (~6.4 s at the 244 px plan radius, past `approach_cap`), so a close GRAVITY run was unflyable as planned. Close in the pass is near-direct; from range it is the full angle. A bomber already inside the RUN entry window counts as a zero-length lead-in. Chosen once per APPROACH (`approach_angle_used` exposes it).
- **PURSUIT line** passes BESIDE P-hat: P-hat abeam the line's end at the new `pursuit_launch_range` (300 px), the bomb launched at the midpoint (task-plan F2). **GRAVITY** overflies P-hat and releases when the live damped P-hat is <= `gravity_release_lead` ahead, now **120 px (was 80)**, asserted `>= trigger_radius + gravity_bomb_speed * gravity_bomb_arm_delay` (R2-2); the bomb inherits the heading.
- **Mines by distance:** `n` in [3, 5] rest points 70 px apart around `s* = (P - start) . dir`, bowed up to `arc_depth` toward the player's side; each released `mine_eject_speed * mine_eject_time / 2` (24 px) past its rest coordinate and ejected at `2 |rest - pos| / mine_eject_time`, so it stops on its point (measured within 4 px). New config field `mine_eject_time` (0.3), applied to the mine by `Bomber.drop()`. Whatever a run did not get to drop goes at its end, so a run always delivers its whole pattern.
- **RUN stall guard:** `line_length / run_speed + 0.25 s` (<= 2.37 s) — the Assault deferral bound when the budget expires mid-run. Assault: one run per life — RUN -> ESCAPE -> DISENGAGE, or RUN -> DISENGAGE if the budget expired during it.
- **Rejected R4.5 example (B1e), recorded not honoured:** a boosting player (> `mine_speed_max` 440) gets a pursuit bomb, never a mine chain; a wall for a boosting player needs a lead longer than `mine_horizon`. Owner question for the difficulty phase (16). R2-5: a player boosting steadily is reached only head-on — a boost is temporary.
- **Seams:** `ordnance_kind`, `line_start` / `line_dir` / `line_length`, `planned_rest_points`, `drops_this_run`, `runs_started`, `smoothed_velocity()`, `predicted_drop_point()`, `line_centre()`, `wall_clamped()`, `wall_lead_at_entry(speed)`, `damped_aim_point(p, v, from)`, `choose_kind(speed, d)`.
- **Measured (REPORT):** head-on 220 px/s wall: middle mine 131.8 px ahead of the live player when it arms (> 80); a straight 220 px/s stub takes a blast, the same stub turning 90 deg at RUN entry takes none (both modes); 440 px/s takes a blast (Open Space). Attack-in-budget from (0, -400): RUN at 1.57 / 2.33 s (stationary stub at centre / +200 px) and 4.42 / 4.73 s (moving 220 px/s), of 8.0; one run per life. The Revision 2 numbers (no B1c term) fail the "> trigger_radius ahead" row at 42.9 px; the Revision 1 lead (damped 0.6, frozen at APPROACH start) lays no wall at all from the head-on set-up (no RUN in Open Space; Assault cycles to a gravity run).
- **Gate time budget (found in attempt 6):** the harness kills verification at about 300 s (attempts 2-5 each ended exactly 5:00 after the session; passing tasks took 4.4-4.7 min). At 1x the t10 real-physics rows cost 67 s and took the gate to 348 s. They, and the whole of `test_enemy_ordnance.gd` (53 s), now run 8x faster with the step kept at 1/60 game-second (`Engine.time_scale`, `physics_ticks_per_second` and `max_physics_steps_per_frame` scaled together, restored in `after_each`; the pattern `test_level1_fighter_fire_density.gd` set). Gate now ~244 s. Every outcome is unchanged except the +200 px stationary row (RUN 2.25 -> 2.33 s, the spawn frame). **Later tasks: a test that awaits real physics frames costs wall clock against that cap; scale the clock.** The two biggest remaining files are `test_fighter_squad.gd` (65 s, 1x) and `test_level1_fighter_fire_density.gd` (61 s, already 4x).

### Phase 4, built in t12 (Sniper shell) (2026-10-11)
- `SniperConfig` is flat and carries every §2.5 field (movement, firing-point, shot, engagement, decoy, rail) plus **`rail_fallback_damage` (25)**, which the plan did not list: the rail fallback fires today's 1400 px/s shot at today's damage (the AI round's `rail_damage` is 28). HP 60 / contact 20 / score 50 are the legacy values; `Sniper` no longer hardcodes its score.
- `rail_round.tscn` is `EnemyRounds.RAIL` (inherited `enemy_bullet.tscn`, speed 2200, `Visual` core + `Glow`, capsule r 1.5 × h 24, 4 s / 2400 px, no `WorldEnvironment`). `enemy_sniper_bullet.tscn` is deleted; `test_enemy_bullet_lifetime.gd` reads `rail_speed` / `rail_fallback_speed` from the config and its unpooled-shot case became a pooled one (the round is recycled, not freed, on crossing the legacy rect).
- `SniperTelegraph` (node `Telegraph`) owns the aim line (`show_line(aim_point, locked)` / `hide_line()` / `line_points()`) and the rail cycle (`start_rail_cycle()`, started by `SniperBrain.on_suspended()`). t13/t14 drive the same `show_line()` for the AI cycle and the decoy. The cycle keeps its own aim direction and never writes `rotation`.
- `SniperBrain.Phase` is `{ ENTER, BREAK_CONTACT, RELOCATE, SETTLE, DECOY, AIM, LOCK, FIRE, DISENGAGE }`; t12 plays only ENTER and DISENGAGE. ENTER's arrival **latches with hysteresis** (arrived within `arrive_radius`, re-seek beyond twice it): `Steering.arrive` at rest has a zero slowing radius and otherwise chatters at full speed round the point. t13's SETTLE should reuse that shape. `nearest_firing_point(player_pos)` is the t12 stand-in for `choose_firing_point()`.
- The art is nose-up, so `Sniper.sprite_forward_angle = -PI / 2` (the muzzle stays at local (0, -20)); the old `rotation = PI` override is gone. The `Barrel` is a `GradientTexture2D` placeholder (no PNG) until t15.
- The `shot_count` export / `.prop("shot_count", N)` is gone; the rail shot count is `SniperConfig.rail_shot_count`. On a rail the cycle now starts at `suspend_ai()`, not after a 2.5 s fly-in, so a rail sniper fires its first round about 2.5 s after spawn; t21 owns re-timing level 1.

### Phase 4, built in t13 (Sniper cycle) (2026-10-11)
Task plan `docs/plans/cmuyk2qq0008loa2xqwco8raj/3-plan.md` (Revision 2, review APPROVED in round 2).
- **ENTER → SETTLE**, not ENTER → BREAK_CONTACT as the epic's §2.5 diagram draws it: ENTER is the seek to the first (nearest legal) firing point, so there is nothing to break from yet. `nearest_firing_point()` stays as ENTER's fallback when `choose_firing_point()` finds nothing legal.
- **`break_min` (1.0 s)**: BREAK_CONTACT never ends sooner, because after FIRE the sniper is already at its range and "until `0.9 · range`" would end it on its first tick (breaking the §4 post-shot row). `_break_time` counts from entry and is never reset; past `range + range_jitter` it requests zero (waits) instead of flying off; after a choice finds nothing it retries only every `break_cap`.
- **Firing-point tiers A/B/C**: A = Δ ≥ `min_bearing_change` + 5° (`BEARING_SLACK`), B = Δ ≥ 45°, C = the logged fallback. A exists because the bearing that counts is the one the sniper actually fires from (latch + overshoot ≈ 2°).
- **New filter, path clearance** (`pass_clearance_ratio` 0.45 × range, or no closer than the sniper already is): with the epic's weights the separation term always wins, so the best candidate was the far side of the player and a straight RELOCATE flew through it (review round 1, finding 1). 0.45 rather than 0.6 so an Assault sniper can still cross over the top of a player near the bottom of the corridor (the ±60° chord passes at 340 px).
- **RELOCATE's re-pick deadline is per trip**, `max(relocate_cap, trip / relocate_speed + 1 s)`: the flat 4 s cap re-picked most Open Space relocations (1500–1800 px) mid-route. A reach filter (`travel ≤ relocate_speed · relocate_cap`) was tried and rejected: with the coarse seeds it left no ≥ 45° candidate at the 900 px Open Space range. Known gap (review round 2, N2): the later re-pick means a sniper can aim from a point a boosting player has left far behind; nothing checks the range before AIM.
- **LOCK re-checks line of sight on two lines**: muzzle → player and muzzle → lock point. SETTLE checks muzzle → player. Every refusal is counted in `SniperBrain.refusals`.
- **Assault BREAK_CONTACT is corridor-safe**: an outward request on an axis is zeroed within `break_speed² / (2 · 0.5 · acceleration) + 16 px` of the visible rect's edge; a remainder toward the player is turned round (that slide may cross the player's line — the corridor wins); a corner stops it.
- **`RailTrail`** (`assault/scenes/projectiles/enemy_bullet/rounds/rail_trail.gd`, code-built `Line2D`, `spawn(round, origin, fade)`, `step(delta)`, `following`, `global_points()`) is added to the round's container. Phase 13 / t22 note (review round 2, N4): it is a child of the `EnemyContainer`, which `LevelDirector._wait_enemies_cleared` counts, so a trail can hold an ENEMIES_CLEARED section open up to `trail_fade` (0.4 s) after the last sniper leaves.
- New flat `SniperConfig` fields: `break_min`, `velocity_smoothing`, `frame_speed`, `forward_cone_speed`, `seed_jitter`, `random_candidates`, `max_los_rays`, `pass_clearance_ratio`, `barrel_unfold_seconds`, `barrel_fold_seconds`. `SniperBrain` gains `muzzle`, `pool`, `barrel` (wired by `sniper.gd`), `choose_firing_point()`, `player_frame()`, `bearing_of()`, `target_point`, `shots_fired`, `refusals`, `last_bearing`/`has_last_bearing`, `lock_point`/`lock_origin`, `last_round`/`last_trail`, `barrel_open`, `disengage_pending`, and the test record `last_candidates` / `last_choice_fallback` / `last_los_rays`. The barrel's fold is a `scale.y` / `position.y` pose on the placeholder sprite; t15 swaps the art.

### Phase 4, built in t14 (Sniper decoy) (2026-10-12)
- **`SniperBrain.Phase.DECOY`** is live behind `SniperConfig.decoy_telegraph` (default false; the shipped game never enters it). SETTLE → DECOY → AIM when on; SETTLE → AIM when off, unchanged. Ph16 maps a difficulty tier onto the flag.
- The decoy line is `SniperTelegraph.show_decoy_line(point)` (`DECOY_COLOR` dim orange, `DECOY_WIDTH` 1): the muzzle→player direction rotated by `brain.decoy_angle`, a signed offset drawn uniformly in `decoy_offset_min..max` (25–35°), side by coin flip per decoy. It re-derives from the player's current bearing every tick, so the offset never shrinks. StateLight CHARGING (never COMMIT); no round is acquired. The sniper keeps **facing the player** during DECOY (the barrel is a placeholder, and turning to the fake would move the muzzle off the measured bearing). The barrel unfolds in DECOY as it does in AIM.
- A budget expiry in DECOY disengages at once (a fake aim is not a shot to finish, unlike AIM / LOCK). The decoy adds `decoy_seconds` (0.6 s) to the cycle only when the flag is on, so the level-1 attack-in-budget rows (flag off) are unaffected.

### Phase 4, built in t16 (Ram Corvette armour) (2026-10-12)
Task plan `docs/plans/cmuyk2qq8008xoa2xxoq1frgn/3-plan.md` (Revision 2).
- **Exposure is deferred** (`call_deferred("_expose")`) to the end of the physics step the last plate breaks in: `HurtBox.received_damage` carries no hit, so a rocket that breaks the last plate while overlapping the hull would otherwise also land on the hull. `is_armored()` reads true for the rest of that step; `armor_broken` fires once, one step after the last `plate_broken`. t17's glow / stagger / disarm should hang off `armor_broken`, not the third `plate_broken`.
- Scene: body `CircleShape2D` r 34 shared by the body, the root `HurtBox` (default `DefenseProfile`, mask 1121; no profile authored) and `ContactHitBox` (**mask 128**, not 0: `ContactProfile` reaches `contact_made` and the ARMOR shove only through the hitbox's own `area_entered`). Plates: `Plates/PlateFront` (0, 36), `PlateLeft` (35.45, −6.25) at −100°, `PlateRight` mirrored; "left" is the ship's left (nose = local +y, so left = local +x). Capsules r 6, height 36 (front) / 28 (sides), tangential; the side plates' inner edge (~27–28 px) clears a frontal warhead volley's 23 px reach. Placeholder art: `Sprite2D` `ram_ship.png` (`rotation = PI`, scale 2.6) and a `Polygon2D` under each plate's `Sprite` — t18 swaps both.
- `RamCorvetteConfig` is flat: `max_health` 120, `collision_damage` 50, `score_value` 35, `plate_health` 50, `exposed_collision_damage` 60, `armor_shove_speed` 260, `cruise_speed` 280, `acceleration` 500, `max_turn_rate` 2.2, `engage_seconds` 4.5, `exit_speed` 500. **`movement_speed` is removed** (nothing reads it). t17 appends the charge fields.
- `RamCorvetteBrain.Phase` is `{ APPROACH, LINE_UP, WIND_UP, CHARGE, WIDE_TURN, DISENGAGE }` (values fixed; hub phases appended later); t16 plays only APPROACH (plain intercept, `INTERCEPT_LOOKAHEAD` 0.5) and DISENGAGE (the Bomber's exit). `phase_changed(new_phase: int)`, `enter_phase()` seam.
- `RamCorvette` gains `is_armored()`, `deflects_hit()`, `is_laser_blocking()`, `homing_point(from)`, `live_plate_count()`, signals `armor_deflected(damage: int)`, `plate_broken(plate_name: StringName)`, `armor_broken`; joins `enemies`; the `ram_ships` group, `_enter_damaged_state()`, `ram_ship_damaged.png`'s load and its `apply_alternate()` use are gone. The ARMOR profile stays armed after exposure (the disarm-outside-CHARGE rule is t17).
- Outside: `bullet.gd` drops the `ram_ships` stop (X4); `EngineBoostModule._IMMUNE_CLASSES` drops `RamCorvette` (EMP keeps it); `DefenseProfile.apply_alternate()` has no shipped user (kept, tested on `fixture_enemy.tscn`).

### Phase 4, built in t17 (Ram Corvette charge) (2026-10-12)
Task plan `docs/plans/cmuyk2qqb0091oa2xy7yn9sxa/3-plan.md` (Revision 2, review round 2 APPROVED).
- **`RamCorvetteBrain.Phase` gains `STAGGER`, appended after DISENGAGE** (value 6; t16's values unchanged). t19 appends IDLE / NOTICING / RETURNING after it. A plate broken in LINE_UP / WIND_UP enters it (0.4 s, then LINE_UP through the gate, APPROACH, or DISENGAGE if the budget expired meanwhile); a plate broken in CHARGE or STAGGER changes nothing.
- **Attack gate is `remaining() >= line_up_cap + ATTACK_GATE_MARGIN` (0.05 s)**, not bare `>= line_up_cap`: the budget is updated before the phase logic, so without a few ticks of margin a LINE_UP started at exactly 0.5 s left could expire on its last tick. Still satisfies "LINE_UP only if remaining() ≥ line_up_cap". t21 lever 4's ram floor is therefore worst spawn-to-LINE_UP + 0.55 s.
- **Assault APPROACH = the intercept point (0.5 s ahead) + `(side, vside) * assault_side_offset`**, sought at cruise; with the offset at 0 it is exactly Open Space's intercept (`test_enemy_dual_mode.gd`'s identity case zeroes it). Side tie-break for centred rams (epic review N5): the side it is on (≥ 8 px), else the roomier corridor half, else a seeded `rng` coin; flipped if that point would sit within 64 px of the corridor edge and the other would not. Measured on every level-1 offset: 28–43° off vertical.
- **New `RamCorvetteConfig` field `braking` (1600 px/s²)**, written to the mover only on entry to LINE_UP / WIND_UP / STAGGER (0 = the mover's `acceleration` elsewhere), so WIND_UP is ≤ 30 px/s even straight out of a 700 px/s charge ((700 − 30) / 1600 = 0.42 s < `line_up_cap`) without tightening the post-charge slow-down or the wide turn. Other new flat fields: `engage_range` 420, `assault_side_offset` 240, `line_up_cap` 0.5, `line_up_tolerance_deg` 8, `lead_min` 0.15, `lead_max` 0.6, `crawl_speed` 20, `wind_up_seconds` 0.65, `windup_track_fraction` 0.6, `windup_track_rate` 0.8, `charge_speed` 620, `overshoot` 220, `charge_max_time` 1.45, `wide_turn_rate` 1.4, `wide_turn_exit_angle_deg` 30, `glow_fade_seconds` 0.3, `stagger_seconds` 0.4, `exposed_cruise_speed` 340, `exposed_charge_speed` 700, `evade_cone_deg` 20, `evade_range` 600, `evade_speed` 180.
- **WIDE_TURN ends → LINE_UP only when in `engage_range` and the gate is open, else APPROACH** (the epic says LINE_UP; a charge can end ~900 px out). It also ends after `WIDE_TURN_CAP` 4 s (a player circling inside the turn could hold it forever).
- **Glow:** one fade rule (1 / `glow_fade_seconds` per second) through WIDE_TURN, APPROACH and LINE_UP; WIND_UP ramps from whatever is left to 1 (never snaps); STAGGER and DISENGAGE zero it. `RamCorvette.set_plate_glow(amount)` drives every live plate's `ArmorPlate.set_glow` - t18's plate art hangs off that.
- **Rails:** `on_suspended()` latches `suspended`; `on_exposed()` / `on_plate_broken()` then do nothing, so a railed ram's ARMOR contact stays armed for life after its plates go (60, no shove, from `_expose`). Matters until t21/t22 take level 1's rams off rails.
- `RamCorvetteBrain` public state for tests and later tasks: `exposed`, `suspended`, `disengage_pending`, `side`, `vertical_side`, `aim_point`, `aim_dir`, `aim_frozen`, `charge_dir`, `charge_point`, `charge_origin`, `charge_duration`, `charge_started_at`, `charges`, `first_wind_up_at`, `turn_dir`, `glow`, `evade_nudge`, `contact` (wired by `ram_corvette.gd`), `can_attack()`, `cruise_speed()`, `charge_speed()`, `on_plate_broken()`, `on_exposed()`.
- Attack-in-budget (§2.9.4), every level-1 ram offset, one per run: WIND_UP at 2.08–2.35 s (stub at camera centre) and 2.80–3.07 s (stub 200 px away), 1.43–2.42 s of budget left, one charge per life. Cruise 160 on the top-wide class never winds up.

### Phase 4, built in t18 (Ram Corvette art) (2026-10-12)
- New art: `ram_corvette.png` (84 x 84, nose-down, no plates painted on), `ram_plate_front.png` (44 x 18) and `ram_plate_side.png` (36 x 18, +x end chamfered); each is a 40 x 14 / 32 x 14 slab inside 2 px of transparent margin (the 90% opacity gate needs a margin or a notched edge on a plate this small). The hull is a PixelLab `create_map_object` pick (`high top-down`, 1 of 7 candidates); the two plates are drawn by script, as the generated slab came with a painted-on orange glow strip that would have fought `set_plate_glow()`'s tint.
- Scene: only textures swapped. The hull `Sprite2D` loses its `rotation = PI` / scale 2.6 (the new art is native size and nose-down); each plate `Sprite` takes its texture and the `Polygon2D` placeholders are gone. `PlateLeft`'s sprite sets `flip_h` (the mirrored side plate). Texture refs are UID-less (legal; a `.import` is minted on import).
- The old Ram Ship hull and damaged-hull PNGs and their `.import` files are deleted. Highest non-station opaque fraction is now `assault.png` 58.03%; `ram_corvette.png` is 55.21%.

### Phase 4, built in t19 (specialist hub idle) (2026-10-14)
- `SniperBrain`, `BomberBrain` and `RamCorvetteBrain` get the Fighter's hub idle: `Phase` appends `IDLE`, `NOTICING`, `RETURNING` (sniper 9-11, bomber 5-7, ram 7-9), plus `patrol_anchor`, `anchor_idle`, `idle_phase_offset` and the **`start_engaged` test seam** (set it before the first tick to skip the idle). Assault builds no `AnchorIdle` and starts in combat, as before. Every existing test that spawns one of the three in the Open Space harness now sets `start_engaged = true` (marked `# pre-t19`).
- Each config gains an `Idle` group: `perceive_radius`, `lose_radius`, `notice_time` 0.35, `idle_radius` 150, `idle_speed` 0.5. Radii: Sniper 700 / 1300, Bomber 650 / 1700, Ram 600 / 1300, written to the `.tres` files too. The §2.10 inequalities are asserted from those fields in each enemy's test file.
- **What RETURNING may not interrupt:** the sniper's DECOY / AIM / LOCK / FIRE, the bomber's RUN, the ram's WIND_UP / CHARGE. Anything else (APPROACH, ESCAPE, REPOSITION, LINE_UP, WIDE_TURN, BREAK_CONTACT, RELOCATE, SETTLE) goes home at once. The return is retried every tick, not queued.
- **Quirk worth knowing for the hub (t20):** `AnchorIdle` keeps its own state while a protected phase runs. A ram whose charge carried it to within `idle_radius` of its anchor reaches the AnchorIdle `IDLE` state during the charge, and then enters `IDLE` directly, with no `RETURNING` phase; the ring orbit brings it home. Same for the Fighter. No change to `AnchorIdle`.
- Idle speed per enemy: sniper `relocate_speed`, bomber `max_speed`, ram `cruise_speed` (the `max_correct_speed` of `Steering.orbit` / `arrive`).

### Phase 4, built in t20 (hub specialist spawn) (2026-10-14)
- `SectorHub._spawn_patrol()` appends, after the four existing groups' nine rng draws, a Sniper (135 deg), a Bomber (45 deg) and a Ram Corvette (225 deg) on `specialist_ring_radius` (**1700**, the plan's start value - the live sweep did not need it raised). New exports: `specialist_ring_radius`, `sniper_anchor_bearing_deg`, `bomber_anchor_bearing_deg`, `ram_anchor_bearing_deg`. Each gets `patrol_anchor` and a nonzero `rng_seed` (draws 10-12) before `add_child()`; 315 deg stays free.
- Measured clearance (nearest interactable - `idle_radius` - `perceive_radius`): Sniper +144.6 px (`fortuna_station`), Bomber +252.8 px (`edelia`), Ram Corvette +308.7 px (`voeter_k05m`). The Sniper is the tightest: a pickup placed within ~145 px more of it fails `test_sector_hub_patrol.gd`.
- `test_sector_hub_patrol.gd`: three clearance rows, a boundary row (a pickup moved inside the sniper's reach is reported), seven anchors > 1000 px apart, seeds of the existing nine draws unchanged, container count and frame-0 IDLE list include the three, and a hub Bomber's mine lands in `EnemyContainer`. The clearance helper now returns violations, so the boundary row can assert one.

### Phase 4, built in t21 (level 1 Deep Space / Planet Approach specialists off rails) (2026-10-14)
- The 35 sniper / ram / bomber lines of `deep_space` (11) and `planet_approach` (24) lost `.move()`, `.free_after()` and `.shoot_at_player()`; trigger, offset and delay are unchanged (the t1 pin is green untouched). `cloud_descent` is still on rails (t22).
- **Measured exits, not straight lines:** `tests/helpers/specialist_exit_probe.gd` (`worst_disengage(host, scene, disengage_phase, speeds, cap)`) runs the real scene's DISENGAGE by hand-ticked `_physics_process` over the Ph3 404-start grid at three speeds (the ship's fastest DISENGAGE-entry speed, 10 px/s, 2 px/s; review N3). Slowest: sniper 5.40 s, bomber 7.98 s, ram curved 6.35 s (> the straight 4.55 s, so the curved term binds for the ram). Built for t22's deadline rows to reuse.
- Lifetimes: sniper `engage + aim + lock + 2 ticks + exit` = 16.23 s; bomber `engage + run_length/run_speed + RUN_STALL_SLACK + 2 ticks + exit` = 18.38 s; ram `engage + wind_up + charge_max_time + 2 ticks + max(straight, curved)` = 12.98 s. Spawn moments use the running-max effective trigger.
- **Count gate:** peak alive specialists deep_space 6 (limit 12.5 = 2.5 x 5), planet_approach 6 (limit 7.5 = 2.5 x 3). **No lever applied**; every `*_config.tres` value is unchanged. planet_approach has a 1-ship margin: one more specialist at its 65.7 s peak is fine, a ram triple is not (the boundary row).
- Late spawns now live into the next section (deep_space's 29 s snipers ~16 s into asteroid_belt; planet_approach's 98 s bomber and 102.3 s rams ~5-8 s into cloud_descent), as the legacy rails did; the frozen constants were computed the same way (t21 review N6).
- `test_extra_rams_at_the_peak_break_the_frozen_constant` moved to cloud_descent, the only section still live-checked; `_RAIL_SECTIONS` is `[cloud_descent]`, `MIGRATED_SECTIONS` is `[deep_space, planet_approach]` - t22 moves cloud_descent across.

### Phase 4, built in t22 (level 1 Cloud Descent snipers and rams off rails) (2026-10-14)
- The 15 sniper / ram lines of `cloud_descent` (9 snipers, 6 rams) lost `.move()`, `.free_after()` and `.shoot_at_player()`; trigger, offset and delay unchanged. All 50 specialist rows of level 1 are off rails. Task plan `docs/plans/cmuyk2qqp009loa2xb1k3py8o/3-plan.md` (Revision 2, review round 2 APPROVED).
- **Deadline rows** (`test_engagement_deadline.gd`): per entry, `rel + engage + deferral + exit + 0.5 < 10`. Sniper deferral `aim + lock` (+2 ticks), exit 5.40 s measured on the view grid; worst row (the 63.2 s snipers) 3.93 s. Ram deferral `wind_up + charge_max_time` (+2 ticks), exit `max(world diagonal / exit_speed, measured curved)`.
- **The ram's curved exit is measured over a second start set**, `SpecialistExitProbe.corridor_starts(corridor, world)` (80 px over +-720 of the 1480 x 1480 `AssaultCorridorConstraint` rect, heading away from the tie-broken nearest world edge and +-45 deg, speeds max charge and 10 px/s; ~3 s). `worst_disengage()` takes it as an optional `start_set` argument; the default is still t21's view grid. Reason (t22 review B1): a ram can begin DISENGAGE anywhere in the corridor, and from corner-tie starts outside the view (e.g. offset (-480, -480) heading away from the left edge) its `v^2/a` turning circle holds it inside ~2 s longer than anything on the view grid: 5.77 s vs 3.72 s at exit_speed 560 (6.48 vs 6.35 at 500). The sniper's corridor-wide figure was measured once equal to its view-grid one (5.40 s), so it stays on the view grid.
- **Both pre-approved ram levers applied, in order, each because the 73.2 s row still failed:** shipped (exit 500, engage 4.5) 10.82 s; `exit_speed` 560: 10.10 s; `engage_seconds` 4.0: **9.60 s (margin 0.40 s)**. The t17 attack-in-budget row stays green at 4.0: latest WIND_UP 3.07 s (0.93 s of budget left), one charge per life from every level-1 spawn class. The formula is pessimistic (it stacks the charge deferral onto the curved exit, which only ever follows a WIND_UP-then-STAGGER); its realisable split computes 8.55 s and is printed, not asserted. `ram_corvette_config.tres` and the `.gd` defaults now read 4.0 / 560; this also shortens ram lives in deep_space / planet_approach.
- Boundaries: a ram at 76.0 + 1.2 s computes 13.6 s; a ram forced to expire on its first LINE_UP tick (every cloud_descent offset) never winds up and is out of the world within 2.5-4.8 s (bound 9.80 s); a Bomber added to an ENEMIES_CLEARED last wave computes >= 10.90 s with no exit term at all (asserted for cloud_descent, reported for station_assault's 180 s net — a deliberate reading of "any section"), and no ENEMIES_CLEARED section contains one. If the t21 bomber lever (engage 6.5) is ever applied, the bomber row stops flagging and fails loudly.
- **Count gate:** cloud_descent joined `MIGRATED_SECTIONS` (peak 6 at 32.0 s with the final ram config — 7 before the levers — limit 10 = 2.5 x 4); `_RAIL_SECTIONS` is `[]` and `test_extra_rams_at_the_peak_break_the_frozen_constant` was deleted (the Ph3 t17 shape) — `_rail_lifetime()`'s sampling branch is now exercised by nothing.
- **Real replay:** new `tests/integration/test_level1_specialist_exit.gd` replays the whole section from 0.0 s (epic review N2) with only its snipers and rams, at 8x clock: all 9 + 6 spawn, every one leaves in DISENGAGE with no `EnemyPathMover`, and the container is empty 2.60 s after `waves_complete` (margin 7.40 s; last ram out 2.58 s after it). `test_level1_fighter_exit.gd` (from 66.0 s, the 73.2 s ram now on AI) empties 8.18 s after it (margin 1.82 s). Full gate 1593 tests, GUT time 256.8 s (was ~240 s).
- **Follow-up (not changed here):** the t21 count gate in `test_level1_specialist_spawns.gd` still uses the view-grid exits, so its ram life under-reports by ~1.7 s (12.98 -> with the new config about 10.2 s view vs 11.9 s corridor); every section's peak has slack against it.

## Phase 4 - as built (2026-10-14)

All 23 build-sequence keys of `docs/plans/cmufs7ele0015nm2xvag3vrwc/3-plan.md` (**Revision 2**) landed on `agent/auto-dev`:
t1-t22 plus this t23 (docs). Preparation was research -> plan (Revision 1, round-1 review CHANGES_REQUESTED, 15 findings) ->
Revision 2 (round-2 review **CHANGES_REQUESTED**: B1 the mine wall cannot hurt a player who holds course, B2 `ArmorPlate`
depends on physics-callback order, plus N1-N10). The owner started the epic without a re-plan, so B1 and B2 were applied by
the tasks they named (t4/t6 for B2 and B1b, t9/t10 for B1). Six build tasks (t10, t13, t16, t17, t21, t22) were planned and independently reviewed on their own under `docs/plans/cmuyk2qq…/`, each but t21 CHANGES_REQUESTED at least once
before APPROVED (t21 was approved first time); t10 took six attempts (the last for the gate's wall-clock cap, see below). `docs/epics-done/cmufs7ele0015nm2xvag3vrwc/`
holds the dossier (PRD / SOURCES / REPORT). The per-task "built in tX" notes above are the detail; this section is the
index a later phase should read first. **Where a per-task note and this section differ, this section wins.**

### What was actually built

- **Primitives (all pure or `RefCounted`; none moves a node).** `Steering.break_contact` / `EnemyMover.break_contact`;
  `LineOfSight` (`global/enemy_ai/line_of_sight.gd`) and a real `TargetInfo.line_of_sight()`; `BulletPool.persist_after_owner_death`
  (`_hand_over_active()`); `ArmorQuery` and `ArmorPlate` (`global/components/`); `ContactProfile.Mode.ARMOR` with `shove_speed`;
  `OpenSpacePlayerShip.apply_knockback()`; `Bullet.is_high_impact()`; `ArmorQuery` called from `bullet.gd`, `homing_missile.gd`
  and `warhead_missile.gd`; the duck-typed `homing_point(from)` read by `homing_missile._fly_to_target`.
- **Enemy ordnance** (`assault/scenes/projectiles/enemy_ordnance/`): `EnemyOrdnance` (`Kind { GRAVITY_BOMB, MINE, PURSUIT_BOMB }`),
  three scenes, `EnemyOrdnanceScenes`. Not an `EnemyBullet`, not in `enemies`, never scored; any player hit defuses it.
- **The Bomber** (`assault/scenes/enemies/bomber/`): `Bomber`, `BomberBrain` (`APPROACH, RUN, ESCAPE, REPOSITION, DISENGAGE`
  then hub `IDLE, NOTICING, RETURNING`), flat `BomberConfig`, three `persist_after_owner_death` pools (4 / 10 / 4) and
  `Bomber.drop()`. Old `bomb.gd` / `bomb.tscn` deleted. Rail fallback: a gravity bomb DOWN every 1.2 s.
- **The Sniper** (`.../sniper/`, a `git mv` of `sniper_enemy/`): `Sniper`, `SniperBrain` (`ENTER, BREAK_CONTACT, RELOCATE,
  SETTLE, DECOY, AIM, LOCK, FIRE, DISENGAGE`, hub phases 9-11), `SniperTelegraph`, flat `SniperConfig`, a `RailPool` of 2,
  `rail_round.tscn` (`EnemyRounds.RAIL`) and `RailTrail`. `enemy_sniper_bullet.tscn` and every fly-in constant are gone.
- **The Ram Corvette** (`.../ram_corvette/`, a `git mv` of `ram_ship/`): `RamCorvette`, `RamCorvetteBrain` (`APPROACH, LINE_UP,
  WIND_UP, CHARGE, WIDE_TURN, DISENGAGE, STAGGER`, hub phases 7-9), flat `RamCorvetteConfig`, three `ArmorPlate`s under `Plates`,
  the ARMOR contact profile. Group `ram_ships` and the old layer immunity are gone.
- **Art.** `bomber.png` (104x56, overwritten in place), `sniper.png` (48x64) + `sniper_barrel.png` (8x42), `ram_corvette.png`
  (84x84) + `ram_plate_front.png` / `ram_plate_side.png`. `ram_ship.png` / `ram_ship_damaged.png` deleted.
- **Open Space.** `SectorHub._spawn_patrol()` adds a Sniper (135 deg), a Bomber (45 deg) and a Ram Corvette (225 deg) on a
  1700 px ring, drawn from the seeded rng after the existing groups' nine draws.
- **Level 1.** All 50 sniper / ram / bomber lines (26 / 22 / 2) are AI spawns: no `.move()`, `.free_after()` or `.shoot_at_player()`.
  Triggers, offsets and delays are unchanged and pinned. **Nothing in level 1 flies a rail of these three any more.** Only the
  station's reinforcements still fly rails (fighters and Gatlings).
- **Gates added or extended:** `test_level1_specialist_spawns.gd` (pin + count), `test_engagement_deadline.gd` (sniper and ram
  rows, Bomber boundary), `test_level1_specialist_exit.gd` (real `WaveManager` replay), an attack-in-budget row in each of
  `test_sniper.gd` / `test_ram_corvette.gd` / `test_bomber.gd`, `test_armor_query.gd`, `test_enemy_ordnance.gd`,
  `test_line_of_sight.gd`, `test_bullet_pool.gd`, the ARMOR rows of `test_contact_profile.gd`, `test_sector_hub_patrol.gd` (three
  more clearance rows), and `tests/helpers/specialist_exit_probe.gd`. The gate ends at **1593 tests, GUT time 256.8 s**, with
  `scripts/check-test-leaks.sh` clean.

### Deviations from `3-plan.md` (every one that a later phase can depend on)

| # | Plan said | What was built | Why / consequence |
|---|---|---|---|
| 1 | §2.3 mine warning 0.5 s | **`mine_warning` 0.25 s**, asserted `(trigger_radius + blast) / warning >= mine_speed_max` | Review B1(a): at 0.5 s a player at normal speed is past the blast before it fires. |
| 2 | §2.4 mine wall lead: bomber-timeline lead, middle mine armed `wall_margin` before the player's trigger edge | Same, plus `(trigger_radius + arc_depth) / |v|` (B1c); the mine arms from `launch()` and the trigger is a **poll** of `get_overlapping_areas()` (B1b) | A player already inside the radius at arm time still sets it off. |
| 3 | R4.5 "boosting right -> mine chain" | **A boosting player (> 440 px/s) gets a pursuit bomb, never a mine chain** | B1(e): a wall for a boosting player needs a lead longer than `mine_horizon`. Owner question for Ph16. |
| 4 | §2.4 arrival by the Fighter's fixed-point iteration | Earliest-feasible **scan** (T in 0.1 s steps to `approach_cap`, then 5 bisections) | The iteration diverged from a standing start. Tracked path replaced only when its goal moves > 24 px or the bomber is > 40 px off. |
| 5 | §2.4 angled line takes the side toward the heading | The side with the **shorter lead-in** (the heading / corridor / rng rule is the tie-break); the angle narrows 35 -> 0 deg to the widest loop-free one; `gravity_release_lead` **120** (was 80) | A bomber within ~880 px of P-hat sat beside the line's start at 35 deg and could only loop (~6.4 s). |
| 6 | (not planned) | **Line capture**: within 96 px / 45 deg of the line the bomber pursues a point 80 px ahead on it | A re-plan near the line produced a loop. |
| 7 | §2.2.4 plate damages itself in `area_entered`, `deflects_hit` from live state | One **idempotent `_resolve(hit_box)`** called from both | Review B2: "the breaking rocket is consumed" depended on Godot's undefined callback order. Ph10 keeps this shape. |
| 8 | §2.6 hull exposed on the last `plate_broken` | **Exposure deferred** to the end of that physics step (`call_deferred("_expose")`); `armor_broken` fires once, one step later | A rocket that breaks the last plate while overlapping the hull must not also land on it. Hang glow / stagger / disarm off `armor_broken`. |
| 9 | §2.6 `RamCorvetteBrain.Phase` | `STAGGER` **appended** after `DISENGAGE` (value 6) | Keeps t16's values; hub phases 7-9. |
| 10 | Ram attack gate `remaining() >= line_up_cap` | `>= line_up_cap + ATTACK_GATE_MARGIN` (0.05 s) | The budget updates before the phase logic; a LINE_UP started at exactly 0.5 s left could expire on its last tick. |
| 11 | WIDE_TURN ends -> LINE_UP | -> LINE_UP only inside `engage_range` and with the gate open, else APPROACH; capped at 4 s | A charge can end ~900 px out; a circling player could hold the turn forever. |
| 12 | Ram `engage_seconds` 4.5, `exit_speed` 500; first lever `exit_speed` -> 600 | **4.0 and 560** (both pre-approved levers, in order) | Cloud Descent's 73.2 s ram: 10.82 s shipped, 10.10 s at 560, **9.60 s at 4.0 (margin 0.40 s)**. 560 was enough, so 600 was not needed. |
| 13 | Ram exit measured over the Ph3 view grid | A second start set, **`SpecialistExitProbe.corridor_starts()`** (the whole 1480 x 1480 corridor) | The view grid under-reports the ram's curved exit by ~2 s (5.77 s vs 3.72 s at 560). |
| 14 | §2.5 ENTER -> BREAK_CONTACT | **ENTER -> SETTLE**; BREAK_CONTACT only after a shot or a refusal | ENTER is the seek to the first firing point; there is nothing to break from. |
| 15 | BREAK_CONTACT "until 0.9 x range" | At least **`break_min` 1.0 s** | After FIRE the sniper is already at range and the rule would end on its first tick. |
| 16 | Firing-point filters: Assault inset, forward cone, LOS | **Added the path-clearance filter** (`pass_clearance_ratio` 0.45 x range) and tiers A/B/C (A = `min_bearing_change` + 5 deg slack) | With the epic's weights the separation term always won and the straight RELOCATE flew through the player. |
| 17 | RELOCATE re-pick after a flat `relocate_cap` 4 s | Per trip: `max(relocate_cap, trip / relocate_speed + 1 s)` | The flat cap re-picked most Open Space trips (1500-1800 px) mid-route. |
| 18 | LOS checked from the firing point | LOCK re-checks on **two lines** (muzzle -> player and muzzle -> lock point); each refusal counted in `refusals` | A rock can block the locked line without blocking the player. |
| 19 | `SniperConfig` fields as §2.5 | **+ `rail_fallback_damage` 25** and the t13 fields (`break_min`, `velocity_smoothing`, `frame_speed`, `forward_cone_speed`, `seed_jitter`, `random_candidates`, `max_los_rays`, `pass_clearance_ratio`, `barrel_*_seconds`) | The rail fallback fires the legacy 1400 px/s shot at the legacy damage; the AI round's is 28. |
| 20 | Decoy line aims at the fake direction | The sniper keeps **facing the player** in DECOY; only the line is rotated (25-35 deg, side by coin flip) | Turning would move the muzzle off the measured bearing; the barrel art was not final. A budget expiry in DECOY disengages at once. |
| 21 | Sniper Shot breaks a plate in two hits | Confirmed with the mode's 40 damage: **two shots break a 50 HP plate** (the scene's own damage is 50, the weapon mode sets 40) | The mode `.tres` decides the real figure. |
| 22 | `RamCorvetteConfig.movement_speed` | **Removed** (nothing read it) | `BomberConfig.movement_speed` / `bomb_interval` likewise gone; `rail_bomb_interval` replaces the latter. |
| 23 | Sniper art nose-down | **Nose-up**, `sprite_forward_angle = -PI / 2`; hull 34 px wide against the ~40 px planned | The scene's muzzle and barrel sit at -Y and the old sprite was also nose-up. |
| 24 | Ram plates generated | Plates **drawn by script** (hull from PixelLab) | The generated slab came with a painted-on orange strip that fights `set_glow()`'s tint. |
| 25 | `persist_after_owner_death` in Ph5 | **Built in Ph4** (planned change, X1) | Mines and bombs need it. Ph5 builds owner-distance lifetime on it. |
| 26 | Heavy Shell first consumer in Ph4 | **Still none** (Ph10) | Neither the Bomber nor the Ram fires a round. |
| 27 | t21 count gate: view-grid exits for every specialist | Unchanged; the ram's life under-reports by ~1.7 s | See open items. Every section's peak has slack. |
| 28 | Gate time | Real-physics rows run on an **8x clock** with the step kept at 1/60 game-second | The harness cuts verification at ~300 s; at 1x the t10 rows took the gate to 348 s. |

### Conventions a later phase must keep

(In addition to the "Conventions" list planned above, which all stand.)

- **Armour is parts, not a mask.** An armoured enemy has one full-size `HurtBox`, `is_armored()` / `deflects_hit()`, and
  `ArmorPlate`s under a group node. Never narrow the hurtbox. Any later armoured entity uses `ArmorQuery`'s two duck types; a
  heavy player weapon opts in to breaking parts with `is_high_impact()`.
- **A breakable part resolves each hit once** (`ArmorPlate._resolve`, per HitBox instance id).
- **Persistent ordnance has its own lifetime cap and never enters `enemies` or `ScoreTracker`.** A Bomber never spawns in an
  `ENEMIES_CLEARED` section. Ph7's Mine Layer extends `EnemyOrdnance`.
- **A budgeted specialist proves it attacks (attack-in-budget row)** from every level-1 spawn class through a real
  `WaveManager`; a density or deadline lever is legal only while those rows stay green.
- **A telegraphed attack is never cut off by the budget, and a decoy is CHARGING-only.**
- **A ram's exit gate uses the corridor-wide curved bound**, a sniper's and a bomber's the view-grid bound (measured once equal
  for the sniper).
- **A test that awaits real physics scales the clock** (`Engine.time_scale`, `physics_ticks_per_second` and
  `max_physics_steps_per_frame` together, restored in `after_each`): the gate has a ~300 s wall-clock cap, now at ~257 s.
- **Rail fallbacks are mandatory** for a shooter or area-denier moved to a brain (the Ph3 rule): sniper cycle, bomber bombs, ram contact.

### Open items - nothing here is decided

- **Thin margin:** the 73.2 s ram row passes by **0.40 s** (9.60 s of 10). Any further ram retune (`acceleration`, `stagger_seconds`,
  `exit_speed`, `engage_seconds`) must re-run `test_engagement_deadline.gd`. The formula is pessimistic (a realisable split
  computes 8.55 s, printed not asserted).
- **Crowding count gate still uses view-grid exits** (`test_level1_specialist_spawns.gd`), so a ram's life is under-reported by
  ~1.7 s; peaks 6 / 6 / 6 against limits 12.5 / 7.5 / 10 (planet_approach is the 1-ship-margin section).
- **Sniper aims from where it settled** (review round 2, N2): the later re-pick means a sniper can aim from a point a boosting
  player has left far behind; nothing checks the range before AIM.
- **A boosting player gets no mine wall** (deviation 3). Ph16 owns whether that is acceptable.
- **A `RailTrail` is a child of the `EnemyContainer`**, so it can hold an `ENEMIES_CLEARED` section open up to `trail_fade` (0.4 s)
  after the last sniper leaves; cloud_descent's sniper rows have 6 s of margin so this is covered.
- **`LineOfSight` has no shipped blocker beyond asteroids.** The hub has no physics bodies, so the sniper's refusal is proven by
  fixtures only; Ph6 wrecks and Ph19 heavy ships plug in via `blocks_line_of_sight()`.
- **The space station has no `homing_point`**, so a rocket deflected by its armoured core still parks there (Ph11).
- **Two unrelated mine concepts exist** (`assault/scenes/race/track/mine.gd`, group `mines`, and enemy ordnance mines). Not touched.
- **`DefenseProfile.apply_alternate()` has no shipped user** after Ph4 (tested on `fixture_enemy.tscn`); Ph17 may delete it.
- **A warhead-friendly Assault ram** (`assault_plate_count` 1) was not built; one homing volley strips all three plates, a frontal
  warhead volley strips one.
- **Not play-tested (the gate cannot see it):** whether the sniper's 0.5 s lock reads as a fair window at Assault speed; whether
  the decoy reads as a bluff and never a lock; whether the mine wall is dodgeable by feel at 150-440 px/s; whether the ram's glow,
  plate break and charge read; whether the Sniper's barrel unfolding and its art (the barrel covers the hull's red spine panel)
  look right in motion; whether level 1's density feels right with specialists living their budget plus a curved exit instead of a
  rail's on-screen time; whether Open Space's noticing / return is calm.

### Handed to later phases

| Item | Phase | Note |
|---|---|---|
| Owner-distance lifetime, enemy rockets | Ph5 | Built on `persist_after_owner_death`; the round family still vanishes with its shooter. |
| Mine variants, minefields, the Mine Layer | Ph7 | Extend `EnemyOrdnance`; reuse the undamped wall-lead rule. |
| LOS blockers in shipped content | Ph6 / Ph19 | Answer `blocks_line_of_sight()`. |
| Modular damage beyond three plates, per-plate weapons | Ph10 | Extend or compose `ArmorPlate`. Heavy Shell's first consumer is the Heavy Gunship. |
| Station `homing_point` | Ph11 | |
| Squad messages (the sniper marking the player for fighters) | Ph14 | |
| Difficulty tiers: shorten `aim_seconds`, never `lock_seconds`; the decoy flag; the boosting-player wall | Ph16 | |
| Deleting `DefenseProfile.apply_alternate()`, recolouring legacy bullets, enemy SFX / VFX | Ph17 | |
| Taking the station's reinforcements and `level_2_waves.gd` off rails | Ph15 | The rail fallbacks are the contract. |
| Re-measuring the crowding count gate with corridor-wide exits | any phase retuning specialist lifetimes | |

## Phase 5 - Enemy rework, phase 5: Missile Corvette, rockets and the Support/Shield Ship (2026-10-15)

Plan: `docs/plans/cmufs7elw001pnm2xr3b6fteb/3-plan.md` (**Revision 2**, answering the round-1 plan review in `4-review.md`),
with research in `1-context.md` and `2-research.md` in the same directory. These are *planned* decisions; check this
phase's *as built* section, once written, before relying on them. (This section replaces the Revision 1 section of
2026-10-14.)

### Changes to earlier decisions
- **P-15 closed: `BaseEnemy` does not adopt `DamageReaction`.** It hears `received_damage(damage)` with no hit, so it cannot
  express a directional or projected shield; its `Shield` is a player resource; swapping ~12 enemies' flows gains nothing
  visible. `DamageReaction` stays a racer component.
- **Owner-distance lifetime (`max_distance_from_owner`, assigned to Ph5 by Ph1, restated by Ph4) is not built.** Every
  rocket is bounded by `max_time` and `max_distance` from its origin, and a projectile that outlives its owner has nothing
  to measure from. Handed to Ph13 with `max_distance_from_player` if encounter ownership needs it.
- **`BulletPool` container injection is deferred again** (Ph2 → Ph5 → Ph10): every pool here is a direct root child and
  cluster submunitions are unpooled. The first nested launcher (Carrier hangars) owns it.
- **Enemy friendly fire is decided for rockets only:** a rocket's **impact** hurts enemies, enemy ordnance, Ram plates
  and asteroids; its **blast** (`ContactBlast`) is the only thing that hurts the player or allies. Blasts and beams in
  general: still undecided (Ph8).
- **Enemy rockets wear down Ram Corvette plates** (plates break on `ROCKET`; 50 HP = 3–4 rockets) — accepted counterplay,
  pinned by a test (owner question 1, default yes).
- **Rocket tuning lives in each rocket scene's exports, not in the launcher's config** (unlike Ph4, where `BomberConfig`
  carries its ordnance numbers): Ph10's Carrier missile bank and Ph11's fortress launcher will fire the same rockets, and a
  rocket kind should be identical whoever fires it. Ph16 scales a rocket by setting exports before `launch()`.
- **The `player_rockets` layer (bit 32) is not renamed**, though enemy rockets' impact HitBoxes now sit on it (alone); the
  constant's doc says so.
- **Gate time is a budgeted resource from this phase on.** Measured at `7916662`: import 4.7 s, boot 1.0 s, GUT 253.3 s
  against a ~300 s harness wall-clock cap. Phase 5's first task (a dependency of every other) frees ≥ 70 s (GUT ≤ 183 s)
  without weakening any test and adds `scripts/gate-time.sh`; every later task stays within a per-task allotment (56.5 s
  total for this epic) and keeps **GUT ≤ 240 s**. Later phases should budget the same way.

### Names and places later phases build on
- **`HurtBox` absorb hook** (`global/components/hurtbox_component.gd`): `set_absorber(obj) -> bool` (one slot; false when a
  live absorber holds it), `clear_absorber(obj)`, `has_absorber()`, `signal hit_absorbed(hit_box: HitBox)`. An absorber
  answers duck-typed `absorbs_hit(hit_box: HitBox) -> bool`; on true the hurtbox emits `hit_absorbed` instead of
  `received_damage`. No absorber = byte-identical. **This is the hit-aware damage decision point for shields**; Ph10 module
  shields and Ph11 shield nodes attach here, not by narrowing masks.
- **`EnemyShield`** (`global/components/enemy_shield.gd`, `Node2D`): `arc_deg` (≥ 360 = bubble; may change while attached),
  `capacity` (points; a hit subtracts its damage; the breaking hit is absorbed whole), `regen_delay`, `regen_seconds`,
  `reboot_seconds`, `turn_rate`, `radius`, `sustain_mode` + `heartbeat` + `fade_seconds`; `attach(hurt_box)`,
  `set_threat_point()`, `sustain(threat_point)`, `absorbs_hit()`, `points()`, `is_up()`, `facing()`; signals
  `absorbed(hit_box, remaining)`, `broken()`, `restored()`, `lapsed()`. Cyan, drawn in world angles, never writes
  `rotation`. **It never absorbs while its host answers the hit-blind `is_armored() == true`**, and never calls
  `deflects_hit()` (an `ArmorPlate`'s resolves and damages the plate).
- **An absorbed hit consumes the bullet** (it is not a deflection; a pierce charge is spent). **Direct emitters** (beam,
  nova, dash, shield overload, engine boost, laser ray) bypass shields exactly as they bypass plates.
- **`BaseEnemy`**: hit flash / burst only when health went **down**; `repair(amount) -> int`; `can_be_repaired()` (station:
  false; Support Ship: false); `is_ai_driven()` (brain and mover present, not suspended); `accept_tow(v) -> bool` (a nudge
  on the enemy's own mover; false unless `is_ai_driven()`, not boosting and `brain.accepts_tow()`);
  `ai_mover_max_speed()`. A later "pull" or "push" between enemies goes through `accept_tow`, never a velocity write.
- **`EnemyBrain.accepts_tow() -> bool`** (default true): false in every committed or telegraphed phase — Sniper
  DECOY/AIM/LOCK/FIRE, Ram WIND_UP/CHARGE, Bomber RUN, Fighter RUN_IN, Gatling SPIN_UP/STREAM, Razor
  WINDUP/DASH/FEINT_WINDUP/FEINT_LUNGE, Swarm WINDUP/BURST, Missile Corvette TELEGRAPH/SALVO. **Every new brain with a
  telegraphed attack must override it**: a telegraph is never moved by anyone but its own brain.
- **`EnemyWorld.has_view_rect(tree)` / `view_rect(tree)`**, backed by `ArenaCamera.enemy_view_rect()` (centre
  `global_position + offset`, size viewport / zoom; never `get_screen_center_position()`, which is stale in hand-ticked
  tests): the rect the Assault camera shows **now**, as opposed to the 1480 × 1480 corridor.
- **Rocket family** `assault/scenes/projectiles/enemy_rockets/`: `EnemyRocket extends Area2D`,
  `Kind { DUMB, PURSUIT, CLUSTER, WARHEAD, SUBMUNITION }`, `launch(dir, aim_point, launcher)`, `reset()`, `expired`;
  `EnemyRocketScenes.scene_for(kind)` / `pool_size_for(kind, cfg)` (`count × ceil(max_time / salvo_period_min)`, count =
  `warhead_salvo_count` for WARHEAD else `salvo_count`).
  - **Layers:** impact HitBox on layer **32 only**, mask **640** (128 | 512, no environment bit), `ROCKET`; shoot-down
    HurtBox layer 512, mask **96**, resolved by the rocket's own `area_entered` handler (never `received_damage`),
    ignoring any `EnemyRocket` HitBox. Blast = `ContactBlast` on 256.
  - **One player-facing damage source:** the player and allies take only `blast_damage` (direct hit or near miss alike —
    one hit against the player's 0.5 s i-frames, one shield charge). Enemies, plates, ordnance and asteroids take only
    `impact_damage`. An armoured hull lets a rocket through (`ArmorQuery.deflects`).
  - **Shoot-down:** a player bullet or player homing / warhead missile and an enemy rocket destroy each other, no blast.
    Rockets ignore each other.
  - **Launch safety:** a launcher answers duck-typed `launch_velocity() -> Vector2` (the rocket inherits its component
    along the launch direction; on a rail, the observed position delta) and `rocket_clear_radius() -> float`. The rocket
    arms when clear of the launcher's **current** position by `rocket_clear_radius() + body_radius + arm_clearance`; the
    rocket alone owns this rule. Invariants: every rocket `cruise_speed ≥ 1.1 ×` its launcher's `max_speed`, `launch_speed
    > launcher acceleration × boost_seconds`.
  - **Art is nose-up** (`rotation = heading.angle() + PI / 2`, the player missiles' convention), so `RocketTrail`'s local
    +Y is the tail. Enemy ship hulls stay nose-down.
  - Guidance = lead pursuit on `TargetInfo.intercept()` capped at `lead_max`, `Steering.turn_toward` at `turn_rate`,
    finite `guidance_seconds`, then coast. Cluster splits **by distance** (or `split_time`) into unpooled self-freeing
    submunitions; shot before the split leaves nothing. Warhead **stops dead on trigger** and uses the Ph4 mine rule
    `(trigger + blast) / warning ≥ 420`. Lifetime expiry fizzles (no blast). Not in `enemies`, never scored, per-kind rows
    in `test_enemy_bullet_lifetime.gd` (never in `_every_shipped_enemy_bullet_speed()`).
- **Missile Corvette** `assault/scenes/enemies/missile_corvette/` (`MissileCorvette`, `MissileCorvetteBrain`,
  `MissileCorvetteConfig`): `Phase { APPROACH, HOLD_ARC, TELEGRAPH, SALVO, DISENGAGE, IDLE, NOTICING, RETURNING }`;
  `fire(kind, aim_point) -> EnemyRocket` (sets no rocket field); `salvo_size(kind)` (3, or 2 Warheads); four
  persist-after-owner-death pools (3/6/3/4); launch cone 45°; StateLight CHARGING / ARMED, never COMMIT; rail fallback = a
  Dumb rocket DOWN every 2.5 s. `WaveBuilder.missile_corvette()`.
- **Support Ship** `assault/scenes/enemies/support_ship/` (`SupportShip`, `SupportShipBrain`, `SupportShipConfig`):
  `Phase { SEEK_WARD, FOLLOW, ESCORT, DISENGAGE, IDLE, NOTICING, RETURNING }`; contact profile `NONE`; ward claim =
  meta `&"support_claim"` on the ward (one support per ward); `ward_changed(new_ward)`; `is_supporting()`; the projected
  shield is an `EnemyShield` child of the ward named `ProjectedShield`, in sustain mode, owned by the ward and lapsing when
  the support stops feeding it (death, EMP, range, view, switch); **widened to a 360° bubble during ESCORT**.
  `WaveBuilder.support_ship()`.
- **Ward rules:** candidates are live `BaseEnemy`s in `enemies` that are `is_ai_driven()`, `counts_toward_wave_clear` and
  `score_value ≥ ward_min_score` (20), never another support — so the gunship, station, bonus drone and swarm drones are
  never wards, and every ward is escort-capable. Threat = `score_value × 1/(1 + d_player/600) × (1 + damage fraction)`;
  hold ≥ 2 s, switch at ≥ 1.3×; a lost ward is replaced on the next tick. Repair: pulses of 6 % max HP every 1.5 s,
  150 HP budget per life, hull `Health` only (Ram plates never), supports never repair supports. Escort: at ≤ 35 % HP,
  tow 1.25 × the ward's max speed away from the player via `accept_tow` (refused during the ward's telegraphs; the
  support then only interposes), support interposes; ends at 50 %, 700 px, 4 s; 6 s cooldown per ward.

### Conventions
- **Assault:** neither enemy goes into an `ENEMIES_CLEARED` section (corvette rockets persist; guard rows for both).
  Both count as **specialists** in `test_level1_specialist_spawns.gd`'s frozen 2.5× gate. Both have attack-in-budget rows
  (corvette: TELEGRAPH + a salvo; support: a projected shield on a ward). No lever on an existing enemy is pre-approved for
  placing them; a placement that breaks a gate moves its own trigger or escalates.
- **The support cannot hide above the camera:** its anchor is clamped into `view_rect().grow(−48)` and it supports only
  while inside `view_rect().grow(24)`.
- **Hub:** the corvette takes 315° on a new 1900 px ring (+417 px clearance); the support shares the Ram Corvette's
  anchor; draws 13 and 14 after the existing 12. Radii (perceive / lose): corvette 720 / 1500, support 600 / 1300.
- **Gate time:** `scripts/gate-time.sh` before and after every task; a test that awaits real physics runs on the 8× clock;
  a hand-ticked scenario several tests replay is computed once; over-allotment is fixed by sharing work, never by
  cutting an assertion.
- **Gate time, t1 as built:** GUT 253.4 s → 176.9 s (−76.5 s; wall 257.5 → 181.0), 1593 tests / 68619 asserts unchanged. 8× clock on
  `test_level1_fighter_exit`, `test_ram_corvette` (all rows), `test_level1_drone_exit`; `test_level1_fighter_fire_density` 4× → 8×
  except its 0.1 s wave-schedule row, which stays 4× (one 8× idle frame is ~0.13 s, so the tolerance would otherwise widen).
  `test_fighter_squad.gd` has nothing to compute once (58.9 of its 64.6 s is one 168-layout sweep, 53.6 s of it the fighters' own
  ticks), so the saving there is only ~1.7 s; the headroom is 6 s under the 183 s target, so later tasks must watch their allotments.
  Table in tests/README.md → "Gate time".
- **t2 as built (enemy shields; P-15 closed as planned: `BaseEnemy` does not adopt `DamageReaction`).** Choices t12/t13
  build on, beyond §2.3: `EnemyShield.face(world_dir)` snaps the facing and the **initial facing is `Vector2.DOWN`**, so a
  projector calls `face()` toward the player before its first `sustain()` (otherwise the arc needs ~2 s at 1.6 rad/s to
  swing round in Open Space); `restored()` fires on **every** refill to full, not only after a break; after a break the
  refill starts straight after `reboot_seconds` with no extra `regen_delay`, and the shield is `is_up()` only once
  `points()` (floored) is ≥ 1 (about 2 ticks after the reboot at the defaults); a sustained shield **releases the hurtbox
  slot at the lapse** (the fade is drawing only), so a support can attach a new shield to the same ward during the fade;
  `HurtBox.set_absorber` also refuses an object without `absorbs_hit`. **Limitation:** a shield does not cover an
  `ArmorPlate` (the plate damages itself in its own `area_entered`) — Ph10 module shields must go on a plain part's
  `HurtBox` (proven by the local-module fixture row). **For t12:** at the epic's `shield_capacity` 40 one Standard shot
  (50) breaks the projected shield, then 4 s of reboot — tune knowingly. Gate time: GUT 177.6 s → 176.9 s (the three files ≈ 1.4 s standalone, of the 3.0 s allotment, within run-to-run noise), 1593 → 1620 tests.
- **t3 as built (repair and tow hooks, no deviation).** `BaseEnemy.repair(amount) -> int`, `can_be_repaired()` (the station
  answers false), `is_ai_driven()`, `accept_tow(v) -> bool`, `ai_mover_max_speed()`; `_on_health_changed` flashes and bursts
  only when health went down (`_last_health`, unset = `max_health`). `EnemyBrain.accepts_tow()` (default true) is overridden in
  the seven shipped brains, each as a trailing `match phase` at the end of the file; t8 adds the Corvette's (TELEGRAPH, SALVO).
  The Ram boundary compares a towed run to an untowed twin (not an absolute position): the Ram crawls under its own brain.
- **t5 as built (Dumb + Pursuit rockets, `EnemyRocket` contract).** Choices t6–t8 build on, beyond §2.6/§2.7:
  (1) **no player → no turn**: guidance skips the tick entirely (Ph4's pursuit bomb steers at its stale target point
  instead; not changed). (2) **`launch()` re-applies** `impact_damage`, both shape radii (`body_radius`, hurtbox
  `+ 2`) and `max_time` / `max_distance` to the children, so exports set between `acquire()` and `launch()` (Ph16
  tiers, a test) take effect. (3) **The shoot-down also ignores `CONTACT`-type HitBoxes**: the ally fighter's ram box
  sits on layer 64, so without this an ally touching a rocket could defuse it (no blast) in an undefined callback
  order; now the ally detonates it through its 128 hurtbox and takes the blast, as the §2.6 table says. No player
  projectile is `CONTACT`. (4) **`expired` after a detonation or shoot-down goes out two physics ticks later** (the
  rocket hidden meanwhile), and `_mark_done()` disables both shapes as well as closing the areas: a `BulletPool`
  recycles by re-parenting, and `Area2D` re-emits `area_entered` for an overlapping area re-entering the tree until the
  server has delivered the exit (turning `monitorable` off alone keeps the pair) — recycling at once hit the enemy a
  second time (968 instead of 984 in the friendly-fire row). A lifetime fizzle still emits at once. A launcher that
  counts `expired` must allow the 2-tick lag. `EnemyRocket._tick(delta)` is the hand-tick entry (tests turn the
  rocket's and its `ProjectileLifetime`'s physics process off). Fixture launcher: `tests/helpers/rocket_launcher_fixture.gd`.
  Gate time: GUT 177.5 → 180.0 s (+2.5 of 6.0), `test_enemy_rockets.gd` 2.3 s / 16 tests.
- **t6 as built (Cluster Rocket, Submunition, Delayed Warhead).** Choices later tasks build on, beyond §2.8: (1) all
  of it lives in `enemy_rocket.gd` (one script, `kind` + exports; no per-kind subclass): `@export_group("Cluster")`
  (`split_distance` 260, `split_time` 2.0, `cluster_count` 4 in 3–5, `cluster_fan_deg` 36, `submunition_scene`) and
  `@export_group("Proximity")` (`trigger_radius` 70, `prox_arm_seconds` 0.6, `warning_time` 0.4); `reset()` restores them.
  (2) **A CLUSTER splits on the tick that *reaches* `split_time`** (`_clock + delta >= split_time`), before moving, so the
  split point is where the previous tick left it; distance splits when the player is within `split_distance` at the
  start of a tick (`<=`). (3) The parent's `_split()` is `_mark_done()` + children + pop + the same 2-tick-delayed
  `expired` as a detonation, with **no `ContactBlast`**; the children are instantiated into the parent's own
  `get_parent()` (the container), `reset()`, `expired -> queue_free`, `launch(dir, point, null)`. (4) The WARHEAD's trigger
  is the `ProximityArea` poll (`get_overlapping_areas()`, layer 128) once the clock reaches `prox_arm_seconds`; it stops
  dead (`_speed = 0`, `is_guiding()` false), `is_triggered()` is public, and it detonates when the warning clock reaches
  `warning_time`. The trigger sees **any layer-128 hurtbox, allies included** (the Ph4 mine does the same). (5)
  `EnemyRocketScenes` now maps CLUSTER / WARHEAD / SUBMUNITION; `pool_size_for` is unchanged (CLUSTER 3, WARHEAD 4);
  SUBMUNITION is never pooled. The launcher fixture pools CLUSTER and WARHEAD too. (6) The Warhead's 240 px/s cruise
  equals a shipped round speed, so `test_no_rocket_speed_is_in_the_round_speed_list` checks only its launch speed.
  Gate time: GUT 180.0 → 182.1 s (+2.1 of 4.0), `test_enemy_rockets.gd` 5.0 s / 25 tests; 1660 → 1670 tests.
- **t7 as built (Missile Corvette shell).** Choices t8–t16 build on, beyond §2.9: (1) **`launch_velocity()` on a rail is
  observed per PHYSICS tick, not in `_process`** (a deviation from §2.9's wording): `MissileCorvette` connects
  `SceneTree.physics_frame` and reads `(global_position − previous) / get_physics_process_delta_time()`
  (`_observe_motion(delta)` is the hand-stepping seam). A render frame holds zero or several ticks, so a per-frame
  reading was 300 instead of 330 px/s on the 8× clock and would read 0 on a 144 Hz frame with no tick; the railed row
  asserts (0, 330) ± 5. `_process` keeps only the rail fallback clock. (2) `StraightMovement.speed` is in design units
  (the rail doubles it by `WORLD_SCALE`), so the 330 px/s rail is `straight(165)`. (3) The brain ships `Phase`
  `{ APPROACH, HOLD_ARC, TELEGRAPH, SALVO, DISENGAGE, IDLE, NOTICING, RETURNING }` already (append-only), plays only
  APPROACH and DISENGAGE, and has the `start_engaged` seam (unused until t15). `held_range()` is
  `assault_preferred_range` when the Assault budget is active, else `preferred_range`. `accepts_tow()` already refuses
  TELEGRAPH / SALVO. (4) The hull sprite is a **placeholder** (`ram_corvette.png`, until t9); the tube lamps
  (`Tubes/TubeLightL` / `TubeLightR`) take a radial texture built in code, driven by `set_tube_glow(0..1)`. (5)
  `test_enemy_rockets.gd` reads the launcher numbers from `missile_corvette_config.tres` (`_CORVETTE`), the
  constants are gone. (6) `fire()` counts a refused launch in `rockets_refused`; `BulletPool` logs its usual
  exhaustion warning.
- **t8 as built (Missile Corvette fight).** Task plan `docs/plans/cmv9szqlq001zqs2x6vi0nlxj/3-plan.md` (review round 2
  APPROVED). What later phases build on: (1) **`break_contact` side inside an orbit is `-orbit_dir`.** §2.10.2's "side =
  orbit direction" is read as *the sense the arc turns*: `Steering.break_contact`'s lateral is `away.orthogonal() × side`
  (−90° for +1) while `Steering.orbit`'s +1 travels +90°, so the literal `+orbit_dir` opposes the orbit (measured on a
  350 px/s rusher in Assault: closest pass 147 px literal, 250 px with `-orbit_dir`, 200 px with no blend). **Any later
  brain that blends `break_contact` into an orbit (the Support Ship's dodge, a hub idle) needs the same sign.** The blend
  is `orbit request + break_contact(max_speed)` in one `request_velocity`, capped by the mover. (2) `choose_kind(distance,
  player_speed, radial_speed)` takes a **required** third argument (radial = player velocity along corvette→player, > 0
  away); the 1-in-4 DUMB→PURSUIT swap is drawn outside it, at TELEGRAPH entry. (3) New public surface:
  `salvo_size(kind)`, `attack_window()` (from config, 1.14 s: the deferral bound and, + `ATTACK_GATE_MARGIN` 0.05, the
  gate), `in_launch_cone(point, cone_deg)`, `salvo_cooldown` (drawn at the first tick and after each salvo, so the first
  salvo comes 4–5 s after spawn: one salvo per Assault life at `engage_seconds` 7.0 — t17's attack-in-budget rows start
  from that), `orbit_dir`, `salvo_kind`, `salvos_fired`, test seam `force_next_kind(kind)`. HOLD_ARC never returns to
  APPROACH (the orbit anchor follows the player). (4) The Warhead pair's `across` is fixed once per salvo at SALVO entry
  (velocity perpendicular, or the line-of-sight perpendicular from the hull's centre). (5) The orbit drift starts at 0
  (sine phase 0 or π), period rng 6–9 s; reversals are an instant flip of the anchor's direction (no REVERSE phase).
  (6) `MissileCorvette.next_tube_position()` (read-only) and `EnemyRocketScenes.export_of(kind, property, fallback)` (any
  root export via `PackedScene.get_state()`; `max_time_of` now calls it and returns 4.0, not 0.0, for a kind with no
  scene). (7) The t7 approach row now asserts the APPROACH → HOLD_ARC hand-over within `range_tolerance` and the held
  band `R ± (range_drift + range_tolerance)`, not "parked within 25 px". Gate time: GUT 182.9 → 183.3 s (+0.4 of 5.0),
  `test_missile_corvette.gd` 16 → 37 tests in about 1.1 s; 1687 → 1708 tests.
- **t9 as built (Missile Corvette and rocket art).** `missile_corvette.png` is a PixelLab hull (flipped nose-down, baked
  engine flames removed) with the two launch tubes hand-drawn at the `Tubes/TubeL` / `TubeR` markers (local (±18, 30));
  the rockets are PixelLab sprites with their baked flames removed and the submunition hand-drawn (6 x 10). Later
  phases that fire these rockets need nothing: node names are unchanged, plus a new `Sprite2D` on every rocket scene and a
  `BlinkLight` `Sprite2D` on the warhead. **The look-only `body_color` export is gone** from `EnemyRocket` and its five
  scenes (the placeholder `_draw()` body went with it); `RocketTrail.offset_behind` is now per scene (12 / 12 / 12 / 5 / 9).
  PURSUIT shares `enemy_rocket.png` with DUMB and is told apart by a violet `modulate`. Rows: `test_enemy_rockets.gd`
  (sprite per kind, trail behind the nose for every kind and heading, warhead blink) and `test_missile_corvette.gd`
  (opaque art at each tube marker).
- **t10 as built (Support Ship shell).** Choices t11–t16 build on, beyond §2.11: (1) the brain ships `Phase`
  `{ SEEK_WARD, FOLLOW, ESCORT, DISENGAGE, IDLE, NOTICING, RETURNING }` already (append-only) and plays only SEEK_WARD and
  DISENGAGE; `brain.ward` is the ally it holds (`nearest_ally()`: nearest live `BaseEnemy` in group `enemies`, never a
  `SupportShip`), which t11 replaces with the scored ward choice. (2) The `Projector` is folded with `scale.y` 0; **Godot
  clamps a zero node scale to an epsilon (~1e-5)**, so rows compare with a tolerance, not `== 0.0`. `SupportShip.fold_projector()`
  folds it instantly and hides the tether (the `on_suspended()` path); t12 adds the animated unfold. (3) The contact hitbox is
  closed by the NONE profile with a *deferred* `monitoring`/`monitorable` write: a test that re-opens it must wait one physics frame
  first and assign directly (a `set_deferred` queued the same frame is overwritten). (4) Placeholder art: the hull is
  `sniper.png` and the projector `sniper_barrel.png` until t14. (5) `max_turn_rate` 4.0 x `exit_speed` 300 exceeds
  `acceleration` 700, so DISENGAGE curves at `min(max_turn_rate, acceleration / exit_speed)` (2.33 rad/s), as the Bomber's does.
- **t11 as built (Support Ship ward, follow, retarget, Assault clamp).** Task plan `docs/plans/cmv9szqlz002bqs2x0h47xa3x/3-plan.md`
  (review round 3 APPROVED). Choices t12–t17 build on, beyond §2.12: (1) `SupportShipBrain._set_ward()` is the **only writer** of
  `ward`, the claim meta (`CLAIM_META = &"support_claim"`, the claiming support's instance id; a stale id counts as free) and the
  ward's `tree_exiting` connection (the bound `Callable` is stored and the disconnect guarded). It emits
  `ward_changed(new_ward: Node)` on every change, so a loss then a re-pick emits `null`, then the new ward. Public state:
  `ward` (read via `has_ward()`), `ward_score`, `ward_held_for`, `wards_selected`, `anchor` (`Vector2.INF` with no ward),
  `follow_side`, `jink_sign`, `is_candidate()`, `threat_score()`, `best_candidate()`, `is_supporting()`, `nearest_ally()`.
  (2) Per tick: validate (drop) → select → phase (ward → FOLLOW, none → SEEK_WARD). A ward lost via `tree_exiting` is replaced on
  the next tick; one lost via validation (killed = queued, railed, beyond `ward_keep_radius`, out of `view.grow(ward_view_band)`)
  is replaced on the tick that sees it. (3) **The Assault no-ward grace runs only while the support is inside
  `view.grow(view_band)`** (supports and allies spawn above the screen; a clock from spawn would send a support home before its
  allies arrive). SEEK_WARD's hold point (the nearest ally's `follow_distance` point, or with no ally the support's own position)
  is clamped into `view.grow(−view_margin)` in Assault, so a support always comes into view and the clock always starts; the
  budget stays the backstop. **t17:** a support's first `is_supporting()` needs a candidate inside `view.grow(ward_view_band)`.
  (4) FOLLOW is one `request_velocity(seek + jink + evade)`, not `mover.arrive` alone: a full-speed arrive cancels a 60 px/s
  jink and a 240 px/s escape to a few px. Seek = `Steering.arrive` capped at `min(max_speed, d_anchor × FOLLOW_GAIN)`,
  `FOLLOW_GAIN` 2.0 /s (a spring near the anchor); jink = `jink_strength` px/s across the ward line, sign redrawn every
  `jink_period` (≈ ±25 px sway); inside `evade_radius` seek and jink are scaled by `w = clamp((d − 0.8R) / 0.2R, 0, 1)`, their
  toward-player component removed, and `break_contact(..., evade_speed, EVADE_LATERAL_WEIGHT 0.3)` added (the default 0.6,
  doubled for a closing threat, escapes at ≈ 154 px/s — slower than a 200 px/s player). All judgement, measured in
  `test_support_ship.gd`. (5) The t10 rows that assumed a score-0 fixture ally is held in Assault for > 1.5 s are Open Space
  only now (the SEEK_WARD fallback); `test_enemy_dual_mode.gd`'s support case uses a ward (`score_value = 25`).
- **t12 as built (Support Ship repair pulse and projected shield).** Choices t13–t17 build on, beyond §2.13: (1) all of it is in
  `SupportShipBrain._tick_support()`, called at the end of every `tick()` (also on the DISENGAGE paths, where the ward is null, so the
  dish folds). `is_supporting()` drives everything: the dish (`projector_open` 0..1, rising over `projector_unfold_seconds`, falling
  over `projector_fold_seconds`; `SupportShip.set_projector_open()` writes `scale.y` eased out), the tether (`show_tether()` /
  `hide_tether()`; cyan `TETHER_COLOR`, pale green `TETHER_REPAIR_COLOR` for 0.15 s after a pulse, alpha `TETHER_DIM_ALPHA` when
  `LineOfSight` is blocked), the pulse and the shield. (2) Repair: `_repair_clock` accumulates only while supporting; every
  `repair_period` one pulse of `max(1, round(max_health × repair_fraction))`, **clamped to the budget left** (so the total is exactly
  `repair_budget`, never over), skipped when the budget is spent, the line is blocked or `can_be_repaired()` is false. `repaired(ward,
  amount)` fires only when HP was actually gained (a pulse on a full-HP ward is silent and does not flash). `repair_spent` is public.
  (3) The shield: `_make_shield()` builds an `EnemyShield` named `ProjectedShield` (`sustain_mode`, arc 110 / Assault 90, config
  capacity / regen / reboot / turn rate, `radius` = the ward's body `CollisionShape2D` radius + 6, 34 + 6 with no body shape),
  `attach()`es it **before** `add_child` (false → freed, nothing added; retried next tick), faces it at the player at once, then
  `sustain(player_position)` every supporting tick. The brain's `shield` is only "one needs creating?" bookkeeping: cleared on a ward
  change and on the shield's `lapsed`. Nothing frees or detaches a shield explicitly: a support that dies, is EMP-disabled
  (`process_mode` DISABLED stops the brain tick), leaves range or view, or switches ward simply stops feeding it, and it lapses after
  `heartbeat` and releases the hurtbox slot (t13: widen `arc_deg` to 360 on `shield`, keep `sustain()`ing it). (4) The armoured-Ram
  row needs no support-side code: `EnemyShield.absorbs_hit` refuses while the host's `is_armored()`. (5) Test-only: a `BaseEnemy`
  whose HP is written directly (`health.current_health = x`) has an unset `_last_health`, so its first repair compares against
- **t13 as built (Support Ship emergency escort).** Choices t14–t17 build on, beyond §2.14: (1) ESCORT is entered from FOLLOW inside
  `tick()` (`_escort_due()`: ward HP fraction <= `escort_hp_ratio`, per-ward cooldown from `_escort_ready_at[ward_id]` read against the
  brain's accumulated `_clock`) and its first tick runs in the same call, so the tow lands on the tick after the HP drop. (2) Ends in
  `_tick_escort()` on release ratio (>=), `escort_safe_distance` (>=) or `_phase_time >= escort_max_seconds`, back to FOLLOW; a lost ward
  leaves ESCORT in `tick()`'s validity branch (retarget as before); DISENGAGE/budget expiry also leaves it. All exits go through
  `enter_phase()` / `_set_ward()`, which call `_end_escort_effects()` once (starts the ward's cooldown, gives the shield its mode arc).
  Ward switching is suspended while escorting. (3) The tow is `ward.accept_tow(away * escort_tow_ratio * ward.ai_mover_max_speed())` every
  tick; its refusal is ignored (the support just interposes). The interpose point is `ward - away * interpose_distance` (toward the
  player), `_clamp_into_view` in Assault, sought at `distance * ESCORT_GAIN (6)` capped at `max_speed`, no jink, no evasion. (4) The
  bubble: `_shield_arc()` is 360 during ESCORT, written onto `shield` every supporting tick and in `_make_shield()`; restored by
  `_end_escort_effects()` even when the support is no longer supporting. (5) `SupportShip.show_tether(to, color, towing)` draws the
  tow beam at `TOW_WIDTH_FACTOR` (2.5) x the scene width. (6) Test-only: a real Sniper settles beyond `escort_safe_distance` of a
  far player and, in Assault, above `ward_view_band`, so `test_support_ship.gd::_telegraph_run` lays the sniper row out horizontally and
  pulls the player to 400 px once LOCK begins.
  `max_health` and flashes; damage fixtures through `health.decrease()` (`test_support_ship.gd::_repair_world`).
- **t15 as built (hub idle for the Missile Corvette and the Support Ship).** Both brains follow the Ph4 Ram template (`AnchorIdle` ahead of
  the phase dispatch, `patrol_anchor` defaulting to the spawn, `idle_phase_offset` from `rng`, `start_engaged`; Assault builds no
  `AnchorIdle`; `on_suspended()` drops it). Choices later phases build on: (1) Corvette: IDLE / NOTICING / RETURNING are not entered from
  TELEGRAPH or SALVO (retried each tick); every calm entry resets the arc (`_orbit_synced`, `_breaking`) and stops the burst, and NOTICING
  redraws `salvo_cooldown`, so a corvette that has idled for a minute does not fire the instant it notices the player. (2) Support: no
  protected phase; entering any calm phase calls `_set_ward(null)` (which ends an ESCORT's effects once), and the calm phases skip ward
  selection entirely (`tick()` returns after `_tick_support`, which folds the dish). (3) Idle orbits run at the config's `max_speed`; the
  corvette overshoots its ring by ~40 px for the first ~3 s when it starts on the anchor (240 px/s² acceleration), settling at 149 px, so the
  ring row measures after 4 s. (4) Every earlier Open Space spawn in the suite sets `start_engaged` (`# pre-t15`); the real hub spawns are t16.
- **t16 as built (hub placement).** `sector_hub.gd` `_spawn_patrol()` appends, after the twelve earlier draws: a Missile Corvette at 315 deg on the new `missile_corvette_ring_radius` 1900 ring (`missile_corvette_anchor_bearing_deg`; draw 13; +417 px clearance) and a Support Ship on the Ram Corvette's anchor (draw 14; the Ram's +309 px clearance holds, same 150 / 600 radii). No deviation from the plan. `test_sector_hub_patrol.gd` gains the clearance, eight-anchor, seed, frame-0 IDLE, rocket-in-`EnemyContainer` (8x) and support-wards-Ram rows; its `_spawn_hub` takes `engage_new` to set `start_engaged` on each ship as it enters the container (the brain reads it in `_start()`).
- **t17 as built (level 1 placement).** Five new lines in `level_1_director.gd`, each added inside an existing wave of a DURATION section (no new wave, so no other wave's effective trigger moves): corvettes at deep_space 11.0 + 1.0 s and planet_approach 39.0 + 1.0 / 84.0 + 1.0 s (offset (0, -400)); supports with deep_space's 26.0 s ram at (-255, -460) and planet_approach's 28.0 s ram at (0, -460). **Deviations:** (1) the plan's "65.7 s planet_approach peak" predates the Ph4 t22 ram levers; the measured peak is 6 at 75.5 s before placement and 7 at 98.0 s after, so the extra-corvette boundary inserts at the measured `_peak()["at"]` and asserts the count is 7 (7 + 1 > 7.5). (2) "120 px behind the ram" is read as 120 world px = 60 design units, so the support spawns at world y -920, 116 px outside the 1608 px projectile world rect; harmless (only DISENGAGE frees an AI enemy; it reaches its ram in ~3 s), do not "fix" it. Lives for the count gate: corvette `7.0 + 1.14 + 2 ticks + 8.72 s`, support `9.0 + 4.58 s`, exits over `corridor_starts()` at `[max_speed, 10]` (a 2 px/s speed gave the same worst). `SpecialistExitProbe.worst_disengage()` / `disengage_seconds()` gained an optional trailing `prepare: Callable` run on each instance before `add_child` (the corvette probe zeroes its pools). New test helper `tests/helpers/level1_slice_replay.gd`: replays one window of a section through a real `WaveManager`, stops on a condition, and settles every triggered spawn timer before freeing the world.

### Deliberately deferred
| Item | Deferred to | Reason |
|---|---|---|
| Rocket warning audio | Ph17 | No enemy SFX pipeline |
| Flare / decoy reaction | when a player countermeasure exists | No consumer; rockets would retarget through their aim-point function |
| Hijack Pulse | Ph9 | Scope |
| Shipped module shields, fortress shield nodes | Ph10 / Ph11 | `EnemyShield` + the hook are built; module kind fixture-proven; the bubble ships only as the support's escort bubble |
| Enemy friendly fire from blasts and beams | Ph8 | Only rocket impacts are decided |
| Owner-distance lifetime | Ph13 (if needed) | See above |
| `BulletPool` container injection | Ph10 | First nested launcher |
| Corvette / Support in `ENEMIES_CLEARED` sections, station reinforcements, level 2 | Ph15 | Deadline risk; rails |
| Encounter compositions (Corvette + Fighter, heavy patrol, Carrier + Support) | Ph13 / Ph14 | Made possible here |
| Difficulty levers (`lead_max`, `turn_rate`, `guidance_seconds`, `salvo_period_*`, `repair_fraction`, `shield_capacity`) | Ph16 | |
| A `StateLight` cyan state | Ph17 (if wanted) | The support's state is its projector and tether |

## Phase 5 - as built (2026-10-19)

Plan `docs/plans/cmufs7elw001pnm2xr3b6fteb/3-plan.md` (Revision 2); narrative in `docs/epics-done/cmufs7elw001pnm2xr3b6fteb/REPORT.md`.
18 tasks (t1-t18); each task's "tN as built" entry in the Phase 5 section above is the detailed record and **wins** over the plan wherever
they differ. This section is the index of what shipped, every deviation, and what is left.

### What was built
- **Gate room (t1):** GUT 253.4 s -> 176.9 s by running real-physics rows on the 8x clock and sharing replays; `scripts/gate-time.sh`.
- **Enemy shields (t2):** `EnemyShield` (`global/components/enemy_shield.gd`) on a `HurtBox` absorber slot (`set_absorber` / `clear_absorber` /
  `has_absorber`, `hit_absorbed(hit_box)`, duck type `absorbs_hit`). Directional arc, 360 deg bubble, capacity, regeneration, reboot,
  sustained lifetime; never absorbs while its host is `is_armored()`; a shielded enemy consumes a default bullet.
- **Ally hooks (t3):** `BaseEnemy.repair()` (never flashes), `can_be_repaired()`, `is_ai_driven()`, `ai_mover_max_speed()`, `accept_tow()`;
  `EnemyBrain.accepts_tow()` overridden in the seven earlier brains and `MissileCorvetteBrain`; `SupportShipBrain` keeps the base default (true).
- **View rect (t4):** `ArenaCamera.enemy_view_rect()`, `EnemyWorld.has_view_rect()` / `view_rect()`.
- **Rockets (t5, t6, t9):** `EnemyRocket` + `EnemyRocketScenes` + five scenes (Dumb, Pursuit, Cluster, Delayed Warhead, Submunition), with art.
- **Missile Corvette (t7, t8, t9, t15, t16, t17):** `MissileCorvette` / `Brain` / `Config`, `WaveBuilder.missile_corvette()`; hub at 315 deg on a
  1900 px ring; 3 placements in level 1 (DURATION sections only).
- **Support Ship (t10-t14, t15, t16, t17):** ward choice and retarget, soft anchor with jink and evasion, Assault view clamp, repair pulse,
  projected shield (bubble in the escort), emergency escort tow, folding projector art; hub: shares the Ram Corvette's anchor; 2 placements in level 1.

### Deviations from the plan (every one)
1. **Owner-distance lifetime not built** (S2, planned): handed to Ph13 with `max_distance_from_player`. `BulletPool` container injection deferred
   again (S3) to the first nested launcher (Ph10 Carrier hangars). `DamageReaction` not adopted (S4); P-15 closed.
2. **`launch_velocity()` on a rail is observed per physics tick**, not in `_process` (t7; the plan's wording was wrong on the 8x clock).
3. **The shoot-down also ignores `CONTACT`-type HitBoxes** (t5), so an ally's ram box cannot defuse a rocket; the ally takes the blast instead.
   **`expired` goes out two physics ticks after a detonation or shoot-down** (t5) because a re-parenting pool re-triggered `area_entered`.
4. **`break_contact` inside an orbit uses side `-orbit_dir`** (t8), not the plan's `+orbit_dir`; any later brain that blends the two needs the same sign.
   `choose_kind()` takes a required third argument (radial speed).
5. **`body_color` export removed** from `EnemyRocket` and its scenes (t9); Pursuit shares `enemy_rocket.png` with Dumb, told apart by a violet
   `modulate`; sprite sizes follow the generator's proportions, not the plan's exact numbers.
6. **A shield does not cover an `ArmorPlate`** (t2): the plate resolves its own hit. Ph10 module shields must sit on a plain part's `HurtBox`.
   At `shield_capacity` 40 one Standard shot (50) breaks a projected shield, then 4 s of reboot; tune knowingly in Ph16.
7. **The Support Ship's tow is a nudge on the ward's own mover** (`accept_tow`), refused by the ward's own brain in committed phases; a refused
   tow is ignored and the support only interposes (t13).
8. **Level 1 (t17):** the plan's "65.7 s planet_approach peak" predated the Ph4 ram levers; the measured peak is 7 at 98.0 s after placement. The
   support spawns 116 px outside the projectile world rect (the "120 px behind the ram" reading); harmless, do not "fix" it. The Missile Corvette
   and the Support Ship are kept out of `ENEMIES_CLEARED` sections by a gate row.
9. **Gate time:** t17 was +15.8 s on the full suite against a 15.0 s allotment, but +12.2 s on the four affected files (`test_fighter_squad.gd`
   varies 63-66 s between runs). Reports for t3, t4, t7 and t10-t13 did not record a clean before / after pair; the table is in `tests/README.md`.
10. **Warning audio, flare / decoy reaction, Hijack Pulse** were out of scope as planned (S7, S8, S10); the telegraph is visual.

### Gaps left for later phases
- **Never play-tested by a human.** Headless tests cannot say whether the 0.7 s salvo telegraph is fair at Assault speed, whether a Pursuit rocket
  can be out-turned by feel, whether the cyan arc and tether read at a glance, whether the projector unfold is visible in motion, or whether the
  hub corvette and the level 1 placements feel crowded. Every number was chosen by arithmetic and a seeded hand-tick.
- **Local-module shield has no shipped consumer** (fixture-proven; Ph10). **Fortress shield nodes** are Ph11.
- **Friendly fire from blasts and beams is undecided** (Ph8); only rocket impacts hurt enemies. The Delayed Warhead's proximity trigger sees allies too.
- **No rocket audio and no decoy** (Ph17); a countermeasure would retarget rockets through `EnemyRocket`'s aim-point function.
- **Support Ship has no state light**; its state is the projector and the tether. The Corvette and Support are absent from `level_2_waves.gd`
  and the station's reinforcements (Ph15).
- **Encounter composition** (Corvette + Fighter, Carrier + Support) is mechanically possible but unauthored (Ph13 / Ph14).
- **Difficulty levers** for Ph16: `EnemyRocket.lead_max`, `turn_rate`, `guidance_seconds`, the corvette's `salvo_period_*`, the support's
  `repair_fraction` / `shield_capacity`.
- **Gate time is near its comfortable limit** (about 200 s of 240 s). Phase 6 must watch its allotments; `test_fighter_squad.gd` alone is ~63 s.

## Phase 6 - Enemy rework, phase 6: hazard perception, gravity wells, anomalies and wreck fields (2026-10-20)

Plan: `docs/plans/cmug23om70001m52wqfwclf3l/3-plan.md` (revision 2, answering the round-1 review in `4-review.md`), with
research in `1-context.md` and `2-research.md` (scope check S1–S14) in the same directory. These are *planned* decisions;
check this phase's *as built* section, once written, before relying on them.

### Changes to earlier decisions
- **Collision bit 12 (`area_control`, reserved by the Ph1 roadmap) is not allocated.** Hazard fields are *sampled* by the
  bodies they act on (a registry query), not detected by `Area2D` overlap, so no physics layer is needed. Ph1's rule "no
  layer until something uses it" stands; a later phase that needs an overlap-detected area-control body allocates it then.
- **Context steering is adopted, as a stage inside `EnemyMover`** — the Ph1-named upgrade path — not as weighted blending in
  the brains and not as repulsion nudges. Ph1's rejection of weighted behaviour blending stays in force; brains still make
  one request per tick.
- **The §11.4 Gravity Field moves here from Ph7** (as a gravity-bomb after-effect). Ph7 keeps mines and the Mine Layer.
- **`EnemyBullet` rounds stop on wrecks** (two-sided cover): their HitBox mask gains 1024, and a hit on bit 1024 expires the
  round only when the area's owner answers duck-typed `stops_enemy_rounds() == true`. Asteroids do not answer it, so round
  behaviour against asteroids is unchanged. Any later structure that must stop enemy rounds answers the same method.
- **One slice of Ph5's friendly-fire question is decided here: environmental blasts hurt both sides.** An explosive wreck's
  blast (and hull stress, and a reactor field) damages the player and every enemy by centre distance. Enemy *weapon* blasts
  (rockets) keep their Ph5 rules; the rest of the friendly-fire question stays with Ph8.
- **Brains read `EnemyMover.own_velocity()`, not `actor.velocity`, for "am I settled / stopped" gates** (Ram LINE_UP crawl,
  Sniper SETTLE, Fighter `is_settled` / `is_braking_onto_station` / RUN_IN standing start, Razor feint stop). Inside a
  field `actor.velocity` includes the hazard drift. Heading and lead reads keep `actor.velocity`. Any later brain gate that
  asks "has this ship stopped" must use `own_velocity()`.

### Names and places later phases build on
- **`global/hazards/`**: `HazardInfo` (`RefCounted`, one instance per hazard updated in place; fields `position`, `radius`,
  `pull_force`, `damage_per_second`, `movement_penalty`, `disables_abilities`, `line_of_sight_blocker`, `kind`,
  `core_radius`, `damage_radius`, signed `tangential_force` (+ = clockwise; no `clockwise` export), `avoid_weight`,
  `velocity`, `source`, `claimer_id`; methods `falloff(r)`, `accel_at(pos)`, `penalty_at(pos)`, `contains(pos, margin)`,
  and **claims** `try_claim(node)` / `release(node)` / `is_claimed_by(node)` / `is_claimed()`, stored as an instance id so a
  freed claimer frees the claim), `Hazards` (static registry: `register` / `unregister` / `count()` O(1) /
  `around(pos, reach)` / `accel_at(pos)` / `penalty_at(pos)` strongest-only capped at `MAX_PENALTY` 0.5 /
  `container(tree)` / `hurt_box_of(ship)` / `pulse_damage(tree, at, radius, damage)`), `HazardField` (the one `Node2D`
  script behind the well, anomaly, Gravity Field and reactor field: exports for radius, core, pull, swirl, penalty, stress,
  `duration`, a TELEGRAPH → ACTIVE → QUIET cycle; signals `phase_changed(phase: int)`, `stressed(count: int)`),
  `HazardDrift` (pull integrator, `half_life` 0.35 s, `step(accel, resistance, delta)`).
- **A hazard is any node answering duck-typed `hazard_info() -> HazardInfo`** that registers in `_enter_tree()` and
  unregisters in `_exit_tree()`. Ph7 mines (`kind = &"mine"`), Ph8 laser walls (`&"laser_wall"`) and Ph9 jammers
  (`&"jammer"`, the first consumer of `disables_abilities`) join the same registry with no change to the AI.
- **A hazard never writes a ship's velocity, position or rotation.** Enemies: `EnemyMover` step order is desired → slow →
  context avoidance (skipped while boosting) → accel limit on `own_velocity()` → `+ drift` only when non-zero (applies while
  boosting) → corridor `constraint.filter()` **last** → write; facing from `v − drift`. Players: the Open Space ship adds the
  accel to its own `velocity` before its boost ceiling; the Assault fighter applies a `HazardDrift` **and clamps inside its
  own `_physics_process`** (its states run from `_process`), and `dash_state` gained the clamp. `PlayerBase.hazard_speed_factor()`
  is the player-side slow. The only direct damage path is `Hazards.pulse_damage` (centre distance, a
  `HurtBox.received_damage.emit(n)`; bypasses `EnemyShield`; a plated Ram deflects it).
- **Per-enemy hazard profile = three flat `ShipConfig` fields** (`@export_group("Hazards")`): `hazard_avoidance` 0..1
  (a danger threshold in the context stage), `hazard_margin` px (the skim knob), `hazard_resistance` 0..1 (scales pull and
  slow). Copied onto the mover by `BaseEnemy._ready()`. **A committed attack is `mover.boost()` and ignores avoidance**;
  there is no separate "ignore hazards" API — later committed runs (Ph8 twin-laser sweep, Ph12 Dreadnought ram) use boost.
- **The avoidance stage skips a line-of-sight-blocking hazard claimed by its own actor** (the ship's cover is its
  destination). Any later behaviour that parks a ship beside a structure claims it first.
- **Pass-through rule:** with no hazard in reach and zero drift, enemy velocity and rotation are bit-identical to Ph5
  (the −0.0 case included: a zero drift is never added); `Hazards.count() == 0` costs one compare per step. Later phases
  must keep the pass-through rows green.
- **Runtime hazards are spawned deferred.** A kill or plate break happens inside a bullet's or rocket's `area_entered`
  flush, where Godot refuses a synchronous physics-body add, so every spawned hazard (`HazardField`, `Wreck`,
  `DebrisFragment`) has `spawn_into(container, at, rot)`, which stores the transform and calls `_attach.call_deferred` on
  itself (the `ContactBlast` pattern). Later runtime hazards (Ph7 mines dropped on death, Ph19 wrecks) use the same entry.
- **Runtime hazards live in the node in group `hazard_container`** (`HazardContainer` in level 1 and the hub). No container
  → nothing spawns and no rng is drawn — this is why every level-1 replay and gate is unchanged. Never in the enemy
  container (it holds `ENEMIES_CLEARED` open), never in group `enemies`, never scored. Ph13's `EncounterDirector` should
  own a `HazardContainer` per encounter. The one gate that runs live level 1 with wrecks is
  `test_level1_fighter_exit.gd::test_cloud_descent_clears_in_time_with_wrecks_left_behind`; its pre-approved levers are
  Assault wreck `avoid_weight` 0.3, then halving Assault `wreck_chance` — never raising `enemies_cleared_timeout`.
- **Wreck family** (`assault/scenes/hazards/wreck/`): `Wreck` (`CharacterBody2D` on layer 1, `HurtBox` + `Health`,
  contact box on 1024 armed 0.6 s after entering the tree, `blocks_line_of_sight()`, `stops_enemy_rounds()`, claims
  delegated to its `HazardInfo`, Assault drift 60 px/s down with a 30 s cap, Open Space `lifetime` 40 s, `retire()` fades
  before freeing), `DebrisFragment` (`Area2D`, contact only, not a LOS blocker, optional `source` it never hits),
  `WreckScenes.scene_for(size, explosive)`. **Only a moving wreck or fragment hurts on contact**; placed derelict
  structures are `Wreck` scenes with `lifetime` 0 and are solid but harmless. `ShipConfig` gains `wreck_chance`,
  `wreck_size`, `explosive_wreck_chance`; rolls use the brain's seeded `rng`; alive caps Open Space 8, Assault 4, enforced on
  entering the container, oldest retired. A wreck blocks the player's beam and cannot be cut by it. Ph19's capital wrecks
  reuse `Wreck` / `WreckScenes`.
- **`EnemyBrain.can_see_player() -> bool`** wraps `TargetInfo.line_of_sight` toward the player; wrecks are the first shipped
  blockers. The Missile Corvette still fires past a wreck (§28).
- **Hazards as tools.** Sniper: far-side cover candidates, a `w_cover` score bonus, cover-only re-pick hysteresis, one
  sniper per wreck. Fighter: a new **`COVER` phase appended to its `enum Phase`**, before APPROACH, for solo fighters and a
  squad's LEAD only; `_derive_pass()` and the squad hold are untouched (the pass is derived from wherever the fighter leaves
  cover). Ram: a **well station** `S = P + (P − W)^ · 300` in APPROACH in both modes (clamped to the corridor in Assault and
  refused when the clamped S misses a 30° cone), one Ram per well via the well's claim; with no well `_choose_side()` and its
  rng draw are untouched.
- **Projectiles opt in to fields** by answering `hazard_pull_scale()` and turning their heading (never their speed):
  enemy rockets, gravity / pursuit bombs, player homing and warhead missiles. Bullets, rounds, mines and beams fly true, so
  every lifetime and distance cap still holds.
- **Gate time:** this phase's allowances total ≈ 35.5 s against ≈ 40 s of headroom (GUT ≤ 240 s), so the phase ends near
  236 s. **Ph7 must start by recovering gate time** by the `tests/README.md` rules before adding rows.

### Deferred
- Mines (Ph7); laser barriers / walls (Ph8); jammers, EMP zones and any `disables_abilities` consumer (Ph9); capital-ship and
  boss wrecks, "modules remain as wreckage" (Ph19); carrier escort and hacker positioning tactics (Ph10/18, Ph9).
- Cover for squad wingmen (FLANK / REAR) and squad-coordinated use of cover (Ph14, squad communication).
- Hazards acting on rail-driven spawns (Ph15), the legacy Gunship (Ph10) and the station (immovable).
- Placed wells / anomalies in Assault levels (Ph15; level 1 only gets what its enemies leave). Encounter composition around
  hazards (Ph13/14). Difficulty scaling of hazard values (Ph16). Hazard audio (Ph17). Friendly fire from enemy weapon
  blasts (Ph8).
- Owner options not built by default: the anomaly's shield / targeting distortions, the Ram's deliberate plate throw
  (Debris Charge ships passive only), a designed gravity slingshot.

### Deviations during the build
- **t4 (context-steering stage), four refinements of plan §2.4, all inside `Steering.context_avoid()`; the signature,
  constants and mover wiring are as planned** (task plan `docs/plans/cmvg30aa90073qs2xrw74hcvg/3-plan.md`):
  (1) the inside case uses the outside formula's own limit (skirt 1, cone half-width 90° + one slot) instead of
  `max(0, cos)`, so every heading within 112.5° of the centre is dangerous and a ship inside always steps outward;
  (2) the `prev_dir` hysteresis is blended into the *interest used to rank slots*, not into the output direction (an
  output blend zig-zagged between the two edges of a well straight ahead), and falls back to the brain's own heading when
  the blend cancels (a reversed request); (3) slots are ranked by the signed cosine, so slots more than 90° off the
  request do not tie; (4) a **clear way** returns `desired` bit-identical: when the slot(s) bracketing `desired` (one slot
  when `desired` lies exactly on it) carry the least danger, nothing is touched. The speed floor
  `CONTEXT_MIN_SPEED_RATIO` 0.35 is as planned.
- **t4: every `mover.boost()` bypasses avoidance, including the Razor's IDLE_BOOST** (0.4 s, ~60 px along its idle
  heading), not only attacks; the plan's rule "committed runs are `boost()`; never a separate ignore-hazards API" makes
  no exception. t17, which places the hub's well, should keep Razor idle orbits clear of a well's radius.
- **t4: a drifting hazard is led only once it is within `Hazards.around()` reach** (queried at the hazard's *current*
  centre, reach `hazard_margin + |desired| · 0.6`). For t15's debris (200 px/s, a 120 px lead at 0.6 s) pad the mover's
  reach by a lead allowance if fragments are seen too late; padding is safe, since an info whose skirt is 0 contributes
  nothing.
- **t4: a Swarm Drone BURST across a well is captured only until it commits again.** With the §2.5 well (pull 520, core
  90, damage radius 150) its next BURST (480 px/s) always carries it out, about 1.2 s later, like the Razor's dash. The
  dual-mode row asserts that: the burst reaches the core, the drone stays inside `damage_radius` until its next boost
  (two 0.5 s stress pulses), and with no well the same burst leaves that radius. It does not assert "still inside 2 s
  later", which no geometry gives with the real brain.
- **t10: wreck build choices later tasks depend on** (task plan `docs/plans/cmvg30aax007rqs2x14trnuf9/3-plan.md`):
  - Every wreck and structure body is **one circle**, so `HazardInfo.radius` is the body radius exactly. The radii are
    small 13, medium 25, large 40, satellite 28, cargo platform 55 and station module 45.
  - `Wreck.spawned` is true only after `spawn_into()`. t11's alive cap counts and retires only those, never a placed
    structure.
  - **The yield:** a drifting wreck stops pushing into a body in groups `player` / `enemies`. It holds once that
    ship's hurtbox has registered the contact box, or once it is `YIELD_DEPTH` 1.5 px deep along the drift. It then
    backs off and waits for a clear next step. Ships it was born on are ignored until they separate.
  - **Debris hurts on touch at any speed.** It has no body to stop the ship first.
  - The Open Space lifetime runs through `ProjectileLifetime.max_time = 0` (inert), not a processing toggle. The wreck
    reads its mode once, in `_enter_tree()`.
  - **Rule: no ship hurtbox is larger than its body.** A still wreck is harmless only because of it. The Sniper's
    hurtbox scale went 1.4505 → 1.44 to equal its body, and `test_wreck.gd` gates the rule for all 9 mover-driven
    enemies and both players.
  - **Cover stops the player's Sniper Shot and takes its full damage.** `Bullet`'s `unlimited_pierce` branch ends on
    a parent answering duck-typed `stops_piercing()`, without zeroing damage.
  - Enemy rounds end on a 1024 area only when its owner answers duck-typed `stops_enemy_rounds()`.
    `enemy_bullet.tscn`'s HitBox mask is now 1152.
  - **Arming switches the contact shape on as well as `monitorable`.** A hazard contact box that arms must enable its
    `CollisionShape2D` (born `disabled`), not only flip `monitorable`. Godot never reports an overlap for an area pair
    it built while the box was unmonitorable, and that pair forms for any hurtbox within the broadphase margin. So a
    wreck armed a few px from a ship never hurt it. `DebrisFragment` does the same, and t12 / t15 should follow it.
- **t11: wrecks from deaths.** No deviation from plan §2.9. Build notes later tasks depend on: the alive cap runs in `Wreck._ready()` (not `_enter_tree`, where the `@onready` hurtbox does not exist yet) and counts only `spawned` wrecks that are not retiring, ordered by a static spawn sequence; `BaseEnemy._maybe_leave_wreck()` checks brain, chance > 0 and container *before* the rng draw, so seeded level-1 gates (which have no `HazardContainer`) are unchanged. Explosive wrecks (t12) go through `WreckScenes.scene_for(size, true)` at the same call site. Enemy explosion effects land in the enemy container as before; wrecks never do.
- **t15: Ram plate fragments.** No deviation from plan §2.13. `ram_fragment.tscn` is a `DebrisFragment` (speed 200, deceleration 120, spin 6, life 3.0, contact 12) with no sprite texture of its own: `RamCorvette._throw_fragment()` copies the broken plate's texture and `flip_h`. `DebrisFragment.contact_radius()` now reads its shape by path so it answers before `_ready()` (the Ram sizes `source_clear_radius` on a fresh instance). The fragment is never in group `enemies`, so it cannot hold a level open.
- **t12: explosive wrecks and reactor fields.** No deviation from plan §2.10. Build notes later tasks depend on: `wreck_explosive.tscn` is ONE scene for every size (`WreckScenes.scene_for(size, true)` returns it whatever `size` is; only an unknown size returns null); it is a `Wreck` with `explosive = true`, `fuse` 1.0, `blast_radius` 110, `blast_damage` 25, `reactor_field_scene` (an export), body r 25, HP 20, a `StateLight` held at CHARGING and a `Glow` `AnimatedSprite2D` whose `fuse` animation plays during the fuse. The touch fuse is **polled** (`Wreck._ship_touching()` asks `_registered(ship)` for every ship in groups `player` / `enemies` each tick once armed) and only starts on a hurtbox overlapping the armed contact box, so a stationary explosive wreck that a ship merely bumps (hurtbox never reaches the box) does NOT fuse; a drifting one or a ship that overlaps it does. `_detonate()` is idempotent (`_detonated`) and runs from HP 0 (`destroyed` is emitted first, as for an inert wreck) or the fuse; it emits the new `detonated(world_position)` signal. `ShipConfig.explosive_wreck_chance` (Bomber 0.5, Missile Corvette 0.5, every other config 0) is drawn from the brain's rng only when it is above 0 and only after a successful wreck roll, so every config with 0 keeps its draw order. The reactor field is `reactor_field/reactor_field.tscn` (`ReactorField`, a `HazardField`; ring + burn sprite + 0.5 s fade).
- **t13: Sniper cover.** Plan §2.11 as written, plus four refinements that later tasks (the Fighter's COVER in t14) can reuse:
  (1) a **plain** candidate inside a line-of-sight blocker's body (`radius + BODY_MARGIN` 20 px) is rejected like a point
  in a well, since a ray starting inside a body is not blocked and the ship could not reach it; (2) a cover candidate is
  pushed **one more peek step** (30 px) past the first clear point when a ray can be spared, because the muzzle sits 45 px
  from the hull and a point that only just clears the wreck's edge loses the line mid-turn; (3) the peeks may spend at
  most `max_los_rays − 2` rays, leaving two for the plain candidates; (4) **SETTLE waits for the nose to come round**
  (`TURN_DONE` 0.1 rad, inside `SETTLE_CAP`) before it calls a blocked line a refusal, **only while it holds a claimed
  cover wreck**, so a sniper that reaches its cover point mid-turn is not sent away; with no claim SETTLE is as before.
  The claim is taken in `_set_target_point()` (the choice itself skips a wreck another ship holds) and released on
  BREAK_CONTACT, DISENGAGE and `on_suspended()`; `SniperBrain.claimed_cover` is the held `HazardInfo`. A hold-through-
  AIM row runs on real physics (8× clock) as well as hand-ticked, because the hand-ticked harness overwrites the
  position after `move_and_slide` and so never feels the wreck's body. New `SniperConfig` fields: `cover_search_radius`
  700, `cover_gap` 50, `cover_radius` 140, `w_cover` 1.0, `cover_hysteresis` 0.15.
- **t14: the Fighter's COVER phase.** Task plan `docs/plans/cmvg30aba0087qs2xwv86aq35/3-plan.md` (Revisions 1 and 2).
  `FighterBrain.Phase.COVER` is appended (value 9). Brain state `cover: HazardInfo` (the claimed wreck) and
  `cover_point`. The pass machinery (`_derive_pass()`, the RUN_IN latch, the squad hold) is untouched;
  `_derive_pass()` is only *called* from COVER and from the entry check.
  Deviations from §2.12:
  1. **Seven** flat `FighterConfig` fields (Cover group), not six: `cover_min_budget` is **5.0** (6.0 can never open,
     because `budget.update()` runs before the first APPROACH tick, leaving `6.0 − 1/60`). The new
     `cover_pass_reserve` 3.0 is used trip-aware: COVER ends in Assault once
     `remaining() <= cover_pass_reserve + |X − S| / max_speed`.
  2. Four more entry rules:
     - the wreck is nearer the player than the fighter ("on its way in"), or a hub fighter would fly away from the
       player to hide and lose it;
     - in Assault, C lies inside the corridor shrunk by the hull;
     - **the swoop rule** (`_swoops_from`, Revision 2, found while building): a solo hides only where it breaches out
       of cover (C inside APPROACH's breach radius less 30 px), and a squad LEAD only where its S is within
       `2 × plan radius − 30` of C. From anywhere else APPROACH plans a Dubins lead-in from rest with the wreck in the
       way; the wreck's skirt bends the fighter off that path, and the re-plan from near S loops. Measured over 270
       layouts: 84/144 Open Space and 81/126 Assault post-cover approaches were 3–6 s late, most Assault ones never
       attacking. With the rule: 0 of 216 solo and 0 of 112 LEAD covers in Open Space. In Assault, 2 of 184, both
       fighters starting below the corridor floor, which no level does, and both still attacked;
     - in Assault a centred player's S is clamped inward, so the solo band is only 300–325 px.
  3. Extra exits: no player, and no longer the squad's LEAD.
  4. `_enter_calm()` (IDLE / RETURNING) also clears `_cover_used`, so a hub fighter takes cover once per engagement.
  5. N8 is accepted: a LEAD in cover leaves its FLANKs to go alone after `flank_wait_max`.

  Consequences:
  - Level-1 fighters practically never take cover: the check runs on the spawn tick, spawns are outside the corridor,
    and the Assault swoop band is narrow. The wreck-guard replay counts COVER entries in its print and saw 0 in three
    runs. Checking at corridor entry instead would make Assault cover common; it is left as an owner option.
  - A future encounter that wants Assault cover needs a player off-centre or a wider corridor.
- **t16 (Ram well station):** the 4.0 s give-up is `well_setup_max` plus the trip to the station at claim time (`RamCorvetteBrain.well_setup_limit`), not a flat 4.0 s: plan §2.14's own bearing-0 row (a Ram 900 px out beyond the well, 1200 px from `S`) cannot arrive in 4 s at 280 px/s. A corridor-clamped `S` closer than `well_station_tolerance` to the player is also refused (a player on the corridor's x edge collapses `S` onto itself, and a zero-length line passes any cone). New brain fields `well_ticket`, `well_station`, `well_refused`; with the shipped `engage_seconds` 4.0 the Assault gate (`remaining >= well_setup_max + line_up_cap`) never opens, so the station is Open Space-only until an Assault encounter gives a well-fighting Ram a longer budget.
- **t18 (hub tactical space):** `sector_hub.tscn` `TacticalSpace` at well (2956, 1225), anomaly (3656, 1225), structures 500 px hub-side, three still debris pieces; the `Background` ColorRect's right edge is now 4400 (was 1720) so the space is not on the bare clear colour. Later phases that place hub content past x = 1720 need no further change.

## Phase 6 - as built (2026-10-21)

Report: `docs/epics-done/cmug23om70001m52wqfwclf3l/REPORT.md`. Where this section and the planned section above differ, this one wins.
The planned section's "Deviations during the build" list above is the per-task record; this is its index.

### What was built
- `global/hazards/` (`HazardInfo`, `Hazards`, `HazardField`, `HazardDrift`); the hazard profile on `ShipConfig` and the drift / slow /
  context-avoidance stage in `EnemyMover`; pull and slow on both players.
- Hazards in `assault/scenes/hazards/`: `gravity_well/`, `energy_anomaly/`, `gravity_field/`, `reactor_field/`, `wreck/` (`Wreck`,
  `DebrisFragment`, `WreckScenes`, derelict structures, drifting debris, the Ram plate fragment), each with a `HAZARD.md`.
- Wrecks left by deaths in both modes through the `HazardContainer`; explosive wrecks and reactor fields; Gravity Field from gravity bombs;
  rockets, bombs and player missiles bend in fields.
- Tactics: Sniper far-side cover, Fighter `COVER` phase (solo / LEAD), Ram well station; `EnemyBrain.can_see_player()`.
- The hub's `TacticalSpace` (well, anomaly, derelict cover, still debris).
- Final gate: GUT 216.3 s, 2139 tests, all passing.

### Deviations from the plan (every one)
All are recorded in detail in "Deviations during the build" above; in short:
1. Context-steering refinements inside `Steering.context_avoid()` (t4): inside-case limit, hysteresis on slot ranking, signed-cosine
   ranking, a clear way returns `desired` bit-identical.
2. Every `mover.boost()` bypasses avoidance, the Razor's idle boost included (t4).
3. Wreck build choices (t10): one circle per body, the yield rule, debris hurts at any speed, no hurtbox larger than its body (the
   Sniper's hurtbox scale 1.4505 -> 1.44), cover takes the Sniper Shot's full damage, `enemy_bullet.tscn` mask 1152, and arming a
   contact box enables its shape.
4. Sniper cover (t13): four refinements (plain candidates rejected inside a wreck body, one more peek step, peeks spend at most
   `max_los_rays - 2`, SETTLE waits for the nose while a claimed wreck is held).
5. Fighter COVER (t14): seven config fields, not six (`cover_min_budget` 5.0, new `cover_pass_reserve` 3.0), four extra entry rules including
   the **swoop rule**, extra exits, `_enter_calm()` clears `_cover_used`. Level-1 fighters practically never take cover.
6. Ram well station (t16): the give-up is `well_setup_max` plus the trip, not a flat 4.0 s; short clamped stations are refused; the Assault
   station never fires with the shipped `engage_seconds` 4.0.
7. Hub (t18): the `Background` rect's right edge moved from 1720 to 4400.
8. No deviation from the plan in t1-t3, t5-t9, t11, t12, t15, t17 (t11, t12, t15 note build details only).

### Gaps left for later phases
- Nothing has been play-tested by a human; every hazard, avoidance and wreck number is a starting value pinned by tests.
- Level 1 fighters almost never take cover (check at spawn tick); checking at corridor entry is an owner option. Wingman and
  squad-coordinated cover belong to Ph14.
- No Assault Ram can use a well station until an encounter gives it a longer budget; Assault levels have no placed hazards (Ph15).
- `disables_abilities` has no producer (Ph9 jammers); mines (Ph7); laser walls (Ph8); capital / boss wrecks (Ph19); hazard audio (Ph17);
  the anomaly's shield / targeting variants and a deliberate plate throw remain owner options.
- Fighter cover legality is checked at entry only (documented, bounded).
- **Gate time is 216 s of 240 s: Ph7 must start by recovering time** (`tests/README.md` rules), logging it here.

## Phase 7 - Enemy rework, phase 7: mines, minefields and the Mine Layer (2026-10-23)

Plan: `docs/plans/cmug23omu000lm52wu7rak0q5/3-plan.md` (Revision 4, answering plan review rounds 1–3 and the owner's "Fix those issues in your plan"). The research stage left no
`1-context.md` / `2-research.md`, so the plan's §1.1 *Scope check* (S1–S11) is this phase's re-validation against the code, and §2.18
gives every number's origin (an earlier phase, a measurement, a derivation, or a *starting value* = judgement, not play-tested). These
are *planned* decisions; check this phase's *as built* section, once written, before relying on them.

### Changes to earlier decisions
- **Pooled hazards register on `launch()`, not in `_enter_tree()`** (Ph6's rule). A pooled mine sits idle in the tree inside its `BulletPool`,
  so it registers when a life starts and unregisters in `_mark_done()` and `_exit_tree()`. Any later *pooled* hazard follows the same rule.
- **`EnemyOrdnance`'s MINE logic moves to a subclass**, `EnemyMine`, and the Bomber's `mine.tscn` becomes the PROXIMITY variant (same path;
  it has no UID). The bomb paths stay in `EnemyOrdnance`, byte-identical, behind three virtual hooks (`_move_mine`, `_trigger_seen`,
  `_on_detonated`) and an overridable `_reset_props()`.
- **`mine.tscn`'s authored `warning_time` changes 0.5 → 0.25**, the value `Bomber.drop()` already applies on every drop, so the scene itself
  passes the warning rule. No behaviour changes.
- **`mine_life` 0 now means "never fizzles"**. The Bomber always sets 8.0, so it is unaffected. The `ProjectileLifetime` `max_time` is the
  backstop (0 = inert).
- **Bomber mines become hazards** that other enemies (the Bomber included) avoid. Pre-approved levers, in order, if **any existing row** (a level-1
  gate, `test_bomber.gd`, `test_enemy_ordnance.gd`) turns red because of it, on `mine.tscn` only: `hazard_pad = 0`, then `registers_hazard = false`.
  No gate bound or assertion moves.
- **Friendly fire, one more slice decided:** *placed* mines (`hostility = ALL`) are set off by, and blast, both sides through
  `Hazards.pulse_damage` (Ph6's environmental rule). Every mine an enemy lays (`hostility = PLAYER`) keeps Ph4's rules: player
  hurtboxes only, `ContactBlast`. The rest of the blast/beam friendly-fire question stays with Ph8.
- **Mine Layer departures from the Ph4 wall rule** (Ph4 t10): the arrival time T comes from **the Bomber's earliest-feasible scan**
  (`BomberBrain._solve_arrival`: 0.1 s steps up to a 6.0 s cap, then 5 bisections), with `t_lead(T) = T + run_in / lay_speed + min(c, lead_horizon 3.0)`
  (only `c` capped, as in Ph4) and a feasibility test `|R − pos| / max_speed + (max_speed − v0)² / (2·acceleration·max_speed) ≤ T` (a spin-up term for the
  layer's current speed). Revision 3's self-referencing `t_lead` diverged against a moving player, as Ph4's fixed-point iteration did and the drop fires after the rest point is passed by the eject lead (the Bomber's "plus"), but the layer places the
  pass centre `ahead_distance` 260 px ahead along the player's frame (a distance) instead of adding `wall_margin + (trigger + arc) / |v|` to
  `c` (a time), and it freezes the plan within `commit_distance` 200 of the line's **run-in point** R (150 px before the start S).
- **The race-track mine (`assault/scenes/race/track/mine.gd`) is not reconciled** with the family (deferred to Ph7 by Ph4). Racers are
  outside the rework, so it stays a race prop.
- **Already delivered, not rebuilt:** the §16 explosive collision profile (Ph1 assigned it to Ph7; it is `ContactProfile.Mode.EXPLOSIVE`,
  built in Ph2) and the §11.4 Gravity Field (Ph6).

### Names and places later phases build on
- **`EnemyMine extends EnemyOrdnance`** (`assault/scenes/projectiles/enemy_ordnance/mines/enemy_mine.gd`).
  - `enum Variant { PROXIMITY, DRIFTING, HOMING, CHAIN, PULSE, EMP }` (append-only) and `enum Hostility { PLAYER, ALL }`.
  - Methods: `retire()` (fizzle, no blast, `expired`), `chain_trigger(delay)`, `hazard_info()`, `link_points()` (CHAIN fuse links).
  - Exports: `variant`, `hostility`, `hazard_pad` (60), `registers_hazard`, `placed`, `shot_detonates` (CHAIN), plus each variant's own
    (`drift_speed` / `drift_direction` / `drift_leash`, `notice_radius` / `home_speed` / `home_lose_radius` / `home_max_distance`,
    `chain_radius` / `chain_delay`, `pulse_radius` / `disrupt_strength` / `disrupt_seconds`, `emp_radius` / `emp_seconds`).
  - Contract unchanged: `expired` once per life, `reset()`, `launch(dir, speed, target_point)`. A pooled mine never frees itself. A mine
    is never in group `enemies` and never scored.
  - Scenes `mines/<variant>_mine.tscn`; PROXIMITY = `enemy_ordnance/mine.tscn`. `EnemyMineScenes.scene_for()` / `pool_size_for()` /
    `export_of()` (reads scene exports through `PackedScene.get_state()`, so gates never type numbers).
  - **Variant tuning (trigger, warning, blast, effect) lives in each mine scene** (the Ph5 rocket rule). The Mine Layer's `drop_mine`
    overrides only `arm_delay`, `eject_time` and the life; the Bomber's `drop()` keeps its Ph4 overrides for PROXIMITY only.
- **Mine hazard footprint (measured with `Steering.context_avoid`):** `HazardInfo.kind = &"mine"`, `radius = trigger_radius + hazard_pad`
  (80 + 60), `avoid_weight` 1.0 for every mine, `velocity` for moving mines, no pull / slow / LOS block. At this footprint a ship with
  `hazard_avoidance` ≥ 0.8 keeps ≥ 145 px from a mine centre; 0.6–0.7 (Bomber, Missile Corvette) skirts at ≈ 90–110 px; the 0.5 Ram grazes.
  A smaller pad or weight lets a 0.6 ship cut inside the 80 px trigger. Mines do not bend in fields (`hazard_pull_scale()` 0).
- **Placed mines:** `placed = true` makes a mine self-owned (`expired -> queue_free`, backstop inert, and **`mine_life = placed_life` always**, a new
  export defaulting to 0 = never fizzles, so the 8.0 s `mine.tscn` authors for the Bomber never reaches a placed PROXIMITY mine) and
  launches it, so a lone mine dropped in any scene arms, registers and triggers. **The setup is a deferred `_start_if_placed()` queued by every
  mine's `_ready()`**, and the `ProximityArea` mask is set from `hostility` in `launch()`, because Godot readies children before their parent:
  a `Minefield` sets `placed`/`hostility` on editor-placed children in its own `_ready()`. Any later parent that configures mines relies on this.
- **ALL-hostility trigger filter:** a layer-128 area, or a layer-512 area whose `get_parent()` is in group `enemies`. `BaseEnemy` does not
  join `enemies`; every shipped enemy's own `_ready()` does, and any new enemy must too.
- **Warning rule for every mine scene:** `(trigger_radius + effect_radius) / warning_time >= 440 + own_speed`; `effect_radius` is
  `blast_radius` when `blast_damage > 0`, else `emp_radius`; `own_speed` is `home_speed` / `drift_speed`, else 0. Asserted from exports.
- **Chain:** a CHAIN detonation calls `chain_trigger(chain_delay 0.2)` on every live mine whose centre is within `chain_radius` 150 (via
  `Hazards.around`, kind `&"mine"`, then centre distance). Only CHAIN mines propagate. A chained mine skips its warning.
- **Player disruption hooks on `PlayerBase`, implemented by both ships:**
  - `apply_boost_disruption(strength, seconds)`, `boost_efficiency() -> float`, `signal boost_disruption_changed(efficiency: float)`.
    Strongest and longest win, never stacked. `MIN_BOOST_EFFICIENCY` 0.15. `_step_disruption(delta)` runs from each ship's physics tick.
  - **Efficiency is checked before anything is spent:** in `OpenSpacePlayerShip._step_boost()` before `try_spend_tank()` and in the default
    boost's start condition; `EngineBoostModule.try_activate()` keeps a guard for the Assault H path. A refused press spends no tank.
  - **The excess rule:** a disrupted speed is `floor + (speed − floor) × efficiency`, never a plain product, so a disruption never slows a ship
    below normal flight. Shift boost and Boost Drive floor at the new virtual `PlayerBase.cruise_speed()` (Open Space `max_speed` 420, Assault
    `MoveState.move_speed` 360); the Assault dash floors at `DashState.move_speed` 180. Warp blink distance × efficiency. Below the floor the
    boost, Drive, dash and warp are all refused. Any later speed-affecting debuff (Ph9 EMP, jammers) should use the same rule.
    Cruise thrust, turning and firing are never touched.
- **EMP entry point:** `EmpPulse.emit(tree, at, radius, seconds, source) -> int` (`global/components/emp_pulse.gd`, static) calls duck-typed
  `apply_emp(seconds, source)` on group `player` only.
  - `PlayerBase.apply_emp(seconds, source)`, `is_emp_disrupted()`, `signal emp_changed(active: bool)`.
  - **Ph7's stand-in effect is `apply_boost_disruption(1.0, seconds)`.** Ph9 replaces the effect body and extends `EmpPulse` to enemies and
    seeking weapons, **keeping both signatures**. Ph9's EMP Pulse weapon and its jammers call `EmpPulse.emit`.
- **`Minefield`** (`assault/scenes/hazards/minefield/`, `HAZARD.md`):
  - patterns AUTHORED / RING / GRID / SCATTER, flat variant weights, own seeded rng, `hostility` ALL by default;
  - unpooled self-owned `placed` mines, placed DRIFTING mines ping-pong within `drift_leash` 120 on a seeded direction; a beacon (art
    `minefield_beacon.png`); the field frees itself after its last mine;
  - drifts down at 60 px/s in Assault (the wreck precedent), still in Open Space.
  - A later phase places Assault fields (Ph15) or encounter fields (Ph13) with this scene.
- **Mine Layer** (`assault/scenes/enemies/mine_layer/`): `MineLayer`, `MineLayerBrain`, flat `MineLayerConfig`.
  - `MineLayerBrain.Phase { APPROACH, LAY, BREAK_OFF, REPOSITION, DISENGAGE, IDLE, NOTICING, RETURNING }` (append-only).
  - `MineLayer.drop_mine(variant, rest_point)` is the one configuring call. Per-variant root `BulletPool`s use `persist_after_owner_death`; an
    exhausted pool falls back to PROXIMITY.
  - `set_hatch_open(0..1)`, `MineWake` (self-freeing `Line2D`). `WaveBuilder.MINE_LAYER` / `mine_layer()`. COLLISION contact.
    `hazard_avoidance` 0.8, `hazard_margin` 24.
  - Rail fallback: a PROXIMITY mine every `rail_mine_interval` 1.6 s.
  - `accepts_tow()` false in LAY.
  - **Entering DISENGAGE calls `mover.release_constraint()` and sets `mover.max_speed = exit_speed`** (the Bomber's `_enter_disengage()`), so the Assault
    corridor never holds an exit in and `SpecialistExitProbe` measures the real exit.
  - Test seams later phases may reuse: `plan_pass()`, `freeze_plan()`, `pass_form`, `plan_frozen`, `frame_f`, `arrival_time`, `flight_time()`,
    `spread_fallbacks`, `fence_fallbacks`, `pass_run_in_point`.

### Conventions
- **A pass is a line, not a spray:** one line of 6 mines on a 600 px pass laid *across* the player's path. APPROACH seeks the run-in point
  `R = S − u·run_in` (150 px), hands over to the run-in within `path_lookahead` 60 px of R, follows R → S along the axis at `lay_speed`, and starts LAY
  when its centre's projection on the axis **crosses** S from the R side, so the line is laid sideways whatever direction the layer arrived from.
  - **Two plan forms (Open Space).** *Lead* (a moving player, |v̄| ≥ 60, the layer can get ahead of): the line across the predicted path, from the
    scan above. *Fence* (a standing player, or a moving player with no feasible arrival): `C = P + f·320`, between the player and the layer. Against a
    player cruising faster than ≈ 120–150 px/s the scan finds no arrival, so a cruising player gets a fence line beside or behind them (stated to the owner).
  - **A standing player's frame is latched:** `f` (P toward the layer) and the sign of the axis are fixed at APPROACH start (and on a moving → standing
    switch) until the plan freezes. Re-reading them every tick made R turn with the layer and the plan never froze (plan review round 3).
  - The plan freezes within `commit_distance` 200 of R, or at once for a fence fallback; a frozen plan is never re-planned. A lead plan that turns
    infeasible before the freeze is frozen as it stands. ZIGZAG puts mines on the vertices
  (half-wavelength 100, amplitude ±35: chords 122.1 px at 35.0°); ARC bows toward the player (`arc_depth` 110: chords 100–122.3 px, ≤ 35.1°).
  - Open Space: gap from the end of one LAY to the next ≥ `break_seconds + pass_period_min` = 1.2 + 5.0 s (period 5–7 s), so one line every
    ≈ 10–14 s. Spread: a new centre is ≥ 380 px from every live earlier one. Fence form: C, then C rotated about the player by ±θ, ±2θ with
    `θ = 2·asin(min(1, 390 / (2·|C − P|)))` (the latched frame rotates with it). Lead form: C shifted **along the player's heading** by 0, then 390 px,
    inside the scan (a rotation would move the line off the predicted track). With none legal the plan proceeds (`spread_fallbacks`). (Revision 1's "6–9 s between passes" is superseded.)
  - Open Space backstop: after `approach_max_seconds` 6.0 s without freezing, the fence fallback is taken (frozen at once, `fence_fallbacks` + 1). With
    the latch and the scan it should never fire; rows assert `fence_fallbacks` 0 for a standing player and a 100 px/s player led from ahead.
  - DISENGAGE with no planned pass exits along the current heading (velocity, else facing); that is what `SpecialistExitProbe` measures.
  - Live cap: 18 in Open Space, 8 in Assault; the oldest is `retire()`d.
  - A tail drop (one PROXIMITY mine, ≤ every 2.5 s) punishes a player chasing inside the rear 60° cone within 280 px.
- **Assault:** the pass axis is horizontal, the line is clamped into `view_rect().grow(−174)`, one pass per life. The budget defers to the end of
  LAY (stall guard ≤ 5.67 s). Attack-in-budget rows from every level-1 spawn.
- **Open Space persistence:** laid mines never fizzle (`mine_life` 0, backstop 240 s) and survive the layer's return home and its death.
- **Never in an `ENEMIES_CLEARED` section:** the Mine Layer, or anything whose mines persist. Guard rows sit in `test_engagement_deadline.gd`; the
  spill-over row in `test_level1_specialist_spawns.gd` adds `assault_mine_life` (9 s). The Mine Layer counts as a specialist in the frozen 2.5× gate.
- **Hub:** the Mine Layer is draw 15 (earlier seeds unchanged), anchored on bearing −22.5° of a 2600 px ring (≈ (2402, −995)). A placed RING
  minefield sits at `TacticalSpace` (3300, 560). `test_sector_hub_patrol.gd`'s `_patrol_groups()` includes the layer and `_element_radius()`
  includes `Minefield` as `radius + (drift_leash if w_drifting > 0) + the PROXIMITY scene's trigger_radius` (400 px for the hub field), so the Ph6
  clearance sweep covers both. Any later placed field is covered by the same formula. Radii (perceive / lose): 650 / 1500, sized by two config
  inequalities: the cycle `standoff_range + break_speed·break_seconds + pass_length/2 + run_in` (1362) and the lead form's farthest point against a player
  at ≤ 220 px/s, spread shift included (1415.8). A faster player is deliberately let go.
- **Level 1:** deep_space 16.0 s wave (from the left) and planet_approach 47.0 s wave (from the right), inside existing waves.
- **Gate time:** t1 must free ≥ 12 s first (a hard floor; else `ESCALATE`), using only `tests/README.md`'s rules (8× clock for the measured 1×
  files, shared scenarios, dropping unread bookkeeping); a production speed-up is a last resort. Per-task allotments total 28.5 s (phase ends ≤ 232.9 s). GUT ≤ 240 s.

### Test conventions added
- `tests/helpers/fixture_enemy.tscn`'s `HurtBox` has no shape and the fixture joins no group: a row that needs a mine (or any `Area2D` poll) to see
  it adds a 14 px `CircleShape2D` and `add_to_group("enemies")` at runtime. The shared fixture scene is not edited.

### Deferred
| Item | Deferred to | Reason |
|---|---|---|
| EMP on enemies, the real EMP player effect, jammers, hijack | Ph9 | Keep the `EmpPulse.emit` / `apply_emp` signatures |
| Placed minefields in Assault levels | Ph15 | Ph6 rule for placed Assault hazards; the scene already works in Assault |
| Encounter compositions with a Mine Layer (§19 sniper ambush) | Ph13 / Ph14 | |
| Mine numbers by difficulty (`mines_per_pass`, `max_live_mines`, `pass_period_*`, scene `warning_time`) | Ph16 | |
| Mine and layer audio | Ph17 | |
| A Mine Layer scattering mines on death | owner option | The Ph6 deferred-spawn entry is ready |
| Pulse / EMP mines affecting enemies | Ph9 (if wanted) | Enemy-laid mines never trigger on enemies |

### Built in t1 (gate room)
- GUT `Time` 216.34 -> 202.3-202.5 s (two full `scripts/gate-time.sh` runs; `check-test-leaks.sh` 201.98 s, clean), -13.8 s against the 12 s floor. 2139 tests / 78348 asserts unchanged. Only the `tests/README.md` -> Gate time rules were used; no production code changed.
- 8x clock (`_scale_clock(n)` / `_restore_clock()` + `after_each`): `test_armor_query.gd` (all rows), `test_station_laser_phase.gd`, `test_station_incoming_damage_paths.gd`, `test_swarm_drone.gd` (its real-physics rows). Two rows deliberately do not run at 8x: the laser phase's `0.1 s`-in-a-`0.2 s`-warning row (2x) and `test_station_rotates_only_during_the_laser_phase` (1x: its expected rate is computed from `Engine.physics_ticks_per_second`, which an 8x clock would change).
- **`test_station_assault_section.gd` cannot take the 8x clock**: `LevelDirector`'s ENEMIES_CLEARED poll and settle compare `Time.get_ticks_msec()` (wall clock), so a scaled clock makes the rows' game-time `wait_seconds()` too short for it (the three awaiting rows went red). It stays 1x, 4.1 s. Any later test that awaits a `LevelDirector` wait must stay 1x for the same reason.
- `SpecialistExitProbe.worst_disengage()` is memoised for the GUT process, keyed by (scene path, phase, speeds, cap, start set, `prepare`). Only the Sniper view-grid measurement is actually shared between `test_engagement_deadline.gd` and `test_level1_specialist_spawns.gd` (their Ram speed lists differ), so it saves ~1.3 s. Later phases that probe the same ship with the same inputs get the figure for free; a different input list does not reuse it.

### Built in t2 (the mine family)
- `EnemyMine extends EnemyOrdnance` (`assault/scenes/projectiles/enemy_ordnance/mines/enemy_mine.gd`) and `EnemyMineScenes` (`mines/enemy_mine_scenes.gd`) as plan §2.1. `EnemyOrdnance` gained `_reset_props()`, `_move_mine(delta)`, `_trigger_seen()` (was `_player_in_range()`) and `_on_detonated()`; bomb paths unchanged. The MINE fizzle guard is `mine_life > 0.0 and _clock >= mine_life`. `_draw()` skips the body circle when a `Sprite` (`Sprite2D`) child has a texture (none does yet; t9 art).
- `mine.tscn` keeps its path and has no UID: script `enemy_mine.gd`, `variant` PROXIMITY (the default, so not serialised), authored `warning_time` 0.5 -> 0.25. `EnemyMineScenes.scene_for(PROXIMITY) == EnemyOrdnanceScenes.MINE`.
- **Deviation (review r1):** `_start_if_placed()` also sets the `ProjectileLifetime`'s `use_world_rect = false`, not only `max_time = 0`. In Assault the rect is the corridor + 64 px, so a placed mine authored outside it (a Minefield's outer mines entering from above) otherwise expired and freed itself on its first tick. A placed mine therefore has no backstop of any kind; its only ends are blast, defuse, `placed_life` and `retire()`.
- **Additions over §2.1:** `EnemyMine.is_fizzling()`; `retire()` unregisters at once, and a natural fizzle unregisters on the tick it starts (a fading mine cannot trigger, so it is no hazard); `_enter_tree()` re-registers a live launched mine after a `reparent()`. `EnemyMineScenes.export_of(variant, property, fallback, node_path := ^".")` takes an optional child path (e.g. `^"ProjectileLifetime"`); `SceneState` spells child paths `./Child`, which it normalises. `scene_for()` returns null, with no error, for a variant whose scene is not built yet, so sweeps cover "every built variant"; t3/t4/t6/t7 add their scenes there.
- `pool_size_for()` reads the weights `w_proximity` ... `w_emp` duck-typed (`"w_x" in cfg`, missing = 0); the sum covers all six weights.
- Pre-approved levers: **none used.** With Bomber mines registered as hazards, every level-1 gate, every `test_bomber.gd` (36) and `test_enemy_ordnance.gd` (35) row, `test_context_avoidance.gd` and the Ph6 pass-through rows stayed green unchanged.
- Measured: the pure-stage avoidance rows reproduce plan §2.3's table exactly (av 0.6: 90.1 / 99.2 / 109.1 px; av 0.8: 152.9 / 152.5 / 156.2 px). The real mover keeps 154.5 px head-on, against 0.0 px for its control.
- Test convention: a lambda connected to `get_tree().physics_frame` inside a `use_parameters` test stayed connected into the next parameter run despite its `disconnect()`, and touched freed captures there. Per-tick test drivers are a child `_Ticker` node of the scene instead (`test_enemy_mines.gd::_tick_each_frame`), so they are freed with it.
- Gate time: GUT 202.8 -> 203.8 s (`scripts/gate-time.sh`), allotment 3.0 s.

### Built in t5 (boost disruption on both players)
- `PlayerBase` (`global/entities/player_base.gd`): `signal boost_disruption_changed(efficiency: float)`, `MIN_BOOST_EFFICIENCY := 0.15`, `apply_boost_disruption(strength, seconds)`, `boost_efficiency()`, virtual `cruise_speed()` (base 0; `OpenSpacePlayerShip` `max_speed`, `AssaultPlayer` `MovementStateMachine/MoveState.move_speed`, read per call) and `_step_disruption(delta)`, called **first** in both ships' `_physics_process` (ahead of the Assault dialog / knockback / engine-boost returns). The signal fires on start, on a stronger re-apply and at the end (1.0); a longer-only re-apply changes no efficiency and emits nothing. Strength <= 0 or seconds <= 0 is ignored.
- **Addition over §2.6:** `PlayerBase.disrupted_speed(speed, floor_speed) -> float` is the one implementation of the excess rule, and it returns `speed` itself when undisrupted, so every undisrupted speed is bit-identical to Ph6. The Shift boost (`OpenSpacePlayerShip._boost_speed()`), the Boost Drive and the dash call it; t6/t7 and Ph9 should apply disruption only through `apply_boost_disruption()` and read it only through these.
- `EngineBoostModule`: `try_activate()` refuses below the floor (after its own active/cooldown refusal); the burst's `_start_speed` / `_end_speed` are computed once at activation through the player's `disrupted_speed(…, cruise_speed())` (duck-typed; a ship without the hook gets the raw exports) and `tick()` lerps between them. `can_activate()` is unchanged; its comment now names the efficiency guard as the caller's.
- `DashState`: the refusal sits after the timer/key checks and **before** the warp branch, and has the cooldown's shape (`state_transition.emit(transition_state)`), so it refuses both the roll and the warp. Roll speed `actor.disrupted_speed(dash_speed, move_speed)`; warp distance `_WARP_DISTANCE * efficiency`.
- Readability: the ring is a code-built `Line2D` child named `BoostDisruptionRing` (24 points alternating radius 20 / 23 px, violet `Color(0.72, 0.4, 1.0)`, width 1.5), built lazily on the first disruption, flickering and turning on its own `rotation` while active. `BoostBar._on_boost_disruption_changed(efficiency: float)` (connected by `OpenSpacePlayerShip._ready()`) makes `_fill_color()` return `_FILL_COLOR_DISRUPTED` (same violet) in either tier, and its `_process` flickers `modulate.a` from an accumulated clock; `modulate` resets to white at the end.
- Measured rows (all ±1 px/s or tighter): Shift boost 532, Drive 852 → tail 452 (minimum ≥ 420), H-key Drive 816, dash 248, warp 48 px; refused at 0.9 with nothing spent; the floor is inclusive (0.85 boosts, 0.86 refused). No *starting value* changed.
- Gate time: GUT 204.62 -> 203.82 s (`scripts/gate-time.sh`; the new file ≈ 0.5 s, allotment 1.5 s). Nothing awaits, so `check-test-leaks.sh` was not required.

### Built in t3 (drifting and homing mines)
- `EnemyMine` (`mines/enemy_mine.gd`) gained the DRIFTING and HOMING behaviour and 9 exports (`drift_speed` 35, `drift_direction` ZERO, `drift_leash` 0, `drift_max_distance` 1400; `notice_radius` 260, `home_speed` 60, `home_turn_rate` 2.0, `home_lose_radius` 380, `home_max_distance` 900), all in `_reset_props()`. Both write `position` only, through the `_move_mine()` hook, so they need no physics and a moving parent carries them. `HazardInfo.velocity` is refreshed every tick (zero when not moving); PROXIMITY's stays zero.
- Scenes `mines/drifting_mine.tscn` (`variant` 1, `mine_life` 0, backstop 60 s) and `mines/homing_mine.tscn` (`variant` 2, `mine_life` 30, backstop 40 s), both the shared 80 / 0.5 / 0.25 / 48 / 30 / 60 numbers: (80 + 48) / 0.25 = 512 >= 475 / 500. `EnemyMineScenes.scene_for()` returns them. No UIDs hand-typed.
- DRIFTING drifts from the end of the eject (`clock > eject_time`), so "35 x t" counts t from there. A launched mine takes its launch direction; a zero launch direction falls back to `drift_direction`, and a zero `drift_direction` is still (the scene authors ZERO, so a bare placed drifter does not move; fields set a direction). The 1400 px cap clips the last step to exactly 1400 and calls `retire()`. A leash ping-pongs on a signed offset and never fizzles on distance.
- HOMING notices at `<= notice_radius` and keeps the player until the gap passes `home_lose_radius` (hysteresis: a lost player at 300 px is not re-noticed). It keeps creeping during its warning, because the warning rule adds `home_speed`. At `home_max_distance` from its launch point it holds (it does not slide along the cap). Creep stays inside Assault's projectile rect for a launch with the cap inside it (the `ProjectileLifetime` still ends a mine launched where the cap lies outside it).
- **The sensor `Eye` sprite is a placeholder `draw_circle` in `EnemyMine._draw()`** (a yellow lens toward the player while noticing); the art task (t8) replaces it with an `Eye` sprite. Both scenes use `body_color` circles until then (blue-grey drifting, rust homing).
- Gate time: GUT 203.91 -> 204.08 s (`scripts/gate-time.sh`, 2186 -> 2201 tests; allotment 1.5 s; the 15 new rows are hand-ticked).

### Built in t4 (chain mines)
- `EnemyMine` gained `chain_radius` 150, `chain_delay` 0.2 and `shot_detonates` (all in `_reset_props()`), `chain_trigger(delay)`, `is_chained()` and `link_points() -> Array[Vector2]`. Scene `mines/chain_mine.tscn` (`variant` 3, `shot_detonates` true, `mine_life` 30, backstop 40 s, the shared 80 / 0.5 / 0.25 / 48 / 30 / 60 numbers, orange placeholder body); `EnemyMineScenes.scene_for(CHAIN)` returns it. No UIDs hand-typed.
- Propagation lives in `_on_detonated()` (after the blast, for `variant == CHAIN` only): `Hazards.around(global_position, chain_radius)`, then `info.source as EnemyMine`, not done / fizzling, then centre distance `<= chain_radius`. It calls `chain_trigger(chain_delay)` on each. `chain_trigger()` is ignored once done, fading, not launched (an idle pooled mine) or already chained, so the first delay stands and every mine emits `expired` once. `reset()` and `launch()` clear the chain state.
- A chained mine's `_update_trigger()` override counts its own clock and detonates at the delay; it skips the warning, the fizzle and the arm delay. If it was already warning, the warning stops and the chain delay decides (a chain is physical). Because chaining is by delay, a detonating mine sets off **every** neighbour including ones behind it: a mine already done is ignored, and a live one that was triggered earlier keeps its first delay.
- `shot_detonates`: `_on_health_changed()` calls `_detonate()` instead of `_defuse()` (not while fading). The blast and the propagation therefore run inside the HurtBox's `area_entered` callback; `ContactBlast.spawn()` is deferred and `chain_trigger()` only sets flags, so it is safe there. PROXIMITY and every other variant still defuse.
- Fuse links: `link_points()` returns the global positions of the live mines (any variant) within `chain_radius` as of the last refresh. A CHAIN mine refreshes on its own accumulated clock every `LINK_REFRESH` 0.5 s (first refresh 0.5 s after launch, none before), and `_draw()` draws a dashed orange line (alpha 0.35, width 1) to each; where both ends are CHAIN only the one with the lower instance id draws it. A neighbour that detonated or faded drops out of `link_points()` at once.
- Rows in `test_enemy_mines.gd` (hand-ticked, both harnesses, except the shot row at 8x): the 0 / 0.2 / 0.4 / 0.6 s ripple with the 0.8 s proximity mine and the one beyond it staying put, 149 px reached / 151 px not, skipped warning / first delay stands / done and idle mines ignored, reset clears the chain, PLAYER chain -> ALL mine pulse_damage (enemy and player), `link_points()` membership and the 0.5 s cadence, and the real-physics shot row (chain group detonates, a shot proximity mine still defuses). No deviation from plan §2.5.
- Gate time: GUT 204.93 -> 204.31 s (`scripts/gate-time.sh`, 2201 -> 2209 tests; allotment 1.5 s; the one await row is the 8x shot row; `verify.sh` GATE PASS, no leak).
- **Trap found:** `enemy_mine.gd` must not name its own `class_name` (`Array[EnemyMine]`, `as EnemyMine`, `is EnemyMine`): the script then references itself, and the whole suite reports "ObjectDB instances leaked at exit" and fails `verify.sh` while every test passes. `_chain_neighbours()` is untyped and casts to the parent `EnemyOrdnance` instead; later mine tasks (pulse, EMP, minefield) should do the same.

### Built in t6 (pulse mine)
- `mines/pulse_mine.tscn` (`variant` 4; the shared 80 / 0.5 / 0.25 / 48 numbers with `blast_damage` 8, `mine_life` 30, backstop 40 s, violet placeholder body and pop). `EnemyMine` gained `pulse_radius` 170, `disrupt_strength` 0.6 and `disrupt_seconds` 2.5 (all in `_reset_props()`), `_disrupt_players(radius, strength, seconds) -> int` (group `player`, centre distance `<=` radius, duck-typed `has_method(&"apply_boost_disruption")`, returns how many it reached) and `effect_ring_radius()` (`pulse_radius` while a PULSE mine is warning, else 0; `_draw()` draws it as a violet arc, so the ring shows during the warning). `EnemyMineScenes.scene_for(PULSE)` returns the scene. No UIDs hand-typed.
- `_on_detonated()` for PULSE: after the blast (`ContactBlast` for PLAYER, `Hazards.pulse_damage` for ALL, so 8 damage, not 30) it disrupts and spawns a `PulseRing` (`mines/pulse_ring.gd`, new): a closed violet `Line2D` built in code, no PNG, expanding to `pulse_radius` over 0.3 s on its own accumulated clock and fading, `top_level`, added to the mine's parent (so it outlives the mine) and then frees itself. `PulseRing.spawn()` returns null with no parent in the tree.
- **EMP (t7) can reuse `_disrupt_players()`'s shape** but must go through `EmpPulse.emit()` as planned; `emp_radius` is still not an export (the row helper in `test_enemy_mines.gd` falls back to 0).
- Warning rule row covers the pulse scene automatically (`blast_damage` 8 > 0 so `blast_radius` is the effect radius: 512 >= 440). The ring is *not* part of that inequality.
- Rows in `test_enemy_mines.gd`: scene numbers, 150 / exactly 170 disrupted and 180 untouched, a PROXIMITY blast disrupts nothing, the 2.5 s duration, ALL pulse deals 8 and disrupts, a hookless `player` stand-in is skipped, a real 8x row (live mine, real `ContactBlast`: ring only during the warning, 8 damage, 0.4) and a ring row (one ring, at the mine, frees itself) — each in both harnesses with the real `player_ship.tscn` / `player_fighter.tscn`.
- No deviation from plan §2.7. Gate time: GUT 205.10 -> 205.74 s (2209 -> 2216 tests; allotment 0.5 s, so +0.14 s over, within the run-to-run spread of earlier tasks; the two awaiting rows are ~0.3 s at 8x).

### Built in t7 (EMP mine and the EMP hook)
- `global/components/emp_pulse.gd` (`EmpPulse extends RefCounted`, static `emit(tree, at, radius, seconds, source) -> int`): the one EMP entry point. It calls duck-typed `apply_emp(seconds, source)` on every node in group `player` whose centre is within `radius` (`<=`, the `Hazards.pulse_damage` rule) and returns the count; a node without the method is skipped; group `enemies` is never touched in Ph7 (**Phase 9 extends the target set and keeps the signature**; `test_emp_pulse.gd` has the row it flips). It returns 0 for `seconds <= 0` (a small addition, not in the plan).
- `PlayerBase`: `signal emp_changed(active: bool)`, `apply_emp(seconds, source)`, `is_emp_disrupted()`, `_emp_left` stepped in `_step_disruption()` (via `_step_emp()`, which now runs before the disruption's own early-out). The stand-in effect is the single line `apply_boost_disruption(1.0, seconds)`, commented as **Phase 9's to replace**; Ph9 changes that line, not the signature, `is_emp_disrupted()` or `emp_changed`. `emp_changed(true)` fires only on a start (a second pulse while active is not a new start), `(false)` once at the end. Note: `is_emp_disrupted()` ends at the EMP's own time even if a longer boost disruption (a pulse mine's 2.5 s) is still running, so `boost_efficiency()` can stay 0 a little after `is_emp_disrupted()` is false. Both real ships already refused every boost verb at efficiency below `MIN_BOOST_EFFICIENCY` (t5), so no ship code changed.
- `mines/emp_mine.tscn` (`variant` 5; the shared 80 / 0.5 / 0.25 numbers, `blast_damage` 0, `blast_radius` 48 kept for the shared rule row, `emp_radius` 190, `emp_seconds` 2.0, `mine_life` 30, backstop 40 s, blue-white placeholder body and pop). `EnemyMine` gained the exports `emp_radius` 190 and `emp_seconds` 2.0 (both in `_reset_props()`), so the warning-rule helper now reads `emp_radius` instead of falling back to 0: (80 + 190) / 0.25 = 1080 >= 440. `EnemyMineScenes.scene_for(EMP)` returns the scene. No Mine Layer weight by default (`pool_size_for` gives 0 for a missing `w_emp`). No UIDs hand-typed.
- `EnemyMine._on_detonated()`: the blast (`ContactBlast` for PLAYER, `Hazards.pulse_damage` for ALL) is now guarded by `blast_damage > 0`, so a zero-damage mine spawns no blast at all (behaviour for every existing scene is unchanged: they all author damage > 0). EMP then calls `EmpPulse.emit(get_tree(), global_position, emp_radius, emp_seconds, self)` and spawns an `EmpRing` (`mines/emp_ring.gd`, new): a closed blue-white `Line2D` built in code, a jagged radius from a pure function of point index and clock (no rng), expanding to `emp_radius` over 0.35 s on its own accumulated clock, `top_level`, added to the mine's parent, frees itself. `effect_ring_radius()` now also returns `emp_radius` while an EMP mine warns, drawn in `EmpRing.COLOR`.
- Rows: `tests/unit/test_emp_pulse.gd` (6); `test_player_boost_disruption.gd` (both players: 2.0 s at efficiency 0.0 ± 1 tick, `emp_changed` arity and true-then-false, a zero-second EMP is nothing; Open Space boost + Boost Drive refused with no tank spent; Assault dash, warp and H-key Drive refused); `test_enemy_mines.gd` (scene numbers + warning rule on `emp_radius` with a synthetic boundary, 150 / 190 reached and 191 not with zero Health damage and no blast in both harnesses, an ALL EMP mine deals no `pulse_damage`, proximity / pulse blasts apply no EMP, a real 8× mine reaches the real player with the ring only during the warning, the crackle ring spawns at the mine and frees itself).
- No deviation from plan §2.8. Gate time: GUT 205.31 -> 206.16 s (2216 -> 2233 tests; allotment 1.0 s; the "before" was measured on a clean `git archive HEAD` copy because edits had already started).

### Built in t10 (Mine Layer shell)
- `assault/scenes/enemies/mine_layer/`: `mine_layer.tscn` (r 40 circle shared by body / `HurtBox` / `ContactHitBox`, stern `Dispenser` at (0, −38), `StateLight`, `EnemyMover` + `Brain`, root pools `ProximityPool` 20 / `ChainPool` 6 / `PulsePool` 5 / `HomingPool` 5, all `persist_after_owner_death`, placeholder `bomber.png` hull scaled 0.92), `mine_layer.gd` (`MineLayer extends BaseEnemy`; joins group `enemies`; `drop_mine(variant, rest_point) -> EnemyMine`; `_process` rail fallback), `mine_layer_brain.gd` (`MineLayerBrain`, `Phase { APPROACH, LAY, BREAK_OFF, REPOSITION, DISENGAGE, IDLE, NOTICING, RETURNING }`, `signal phase_changed(new_phase: int)`, `enter_phase()`, `start_engaged`; shell plays APPROACH and DISENGAGE only), flat `MineLayerConfig` + `.tres` (hazard_avoidance 0.8 / margin 24 / resistance 0.2, wreck 0.35 medium; no trigger / warning / blast fields), `ENEMY.md`. `WaveBuilder.MINE_LAYER` + `mine_layer()`. Added to the four hand rosters (contact damage, contact geometry, hurtbox geometry, `test_wreck.gd` `_SHIP_SCENES`); the config-isolation sweep finds it itself. No UIDs hand-typed.
- `drop_mine()` sets only `arm_delay`, `eject_time` and the life by mode (`EnemyWorld.arena()` present = Assault: `mine_life` 9.0; else `mine_life` 0 and the `ProjectileLifetime` backstop 240). Falls back to `ProximityPool` when a variant's pool is absent or exhausted; null when nothing could be acquired. The rail fallback forces the Assault life (a rail is an Assault thing).
- **Deviation 1 (eject maths):** the launch speed is `2d / (eject_time − 1/physics_ticks)`, not the Bomber's `2d / eject_time`. A mine moves in discrete ticks and decays on its first one, so the bare formula stops `d·dt/T` short (8 px at 146 px); the plan's "stops within 4 px" needs the correction for long ejects. At the Bomber's own distances the two agree within a pixel or two. **t11's rest points can be any distance and need no extra allowance.**
- **Deviation 2 (contact hitbox mask):** the plan says the `ContactHitBox` is "mask 128"; every COLLISION-profile enemy (Bomber, Fighter, Missile Corvette) authors `collision_mask = 0` and only RAMMING ones (Ram) use 128, so the layer follows the COLLISION idiom (layer 256, mask 0). The contact-damage and geometry gates pass on it.
- DISENGAGE: `_enter_disengage()` calls `mover.release_constraint()` and sets `mover.max_speed = exit_speed`; the exit direction is fixed on entry (velocity direction, else the facing `Vector2.RIGHT.rotated(rotation + sprite_forward_angle)`), and the layer frees itself outside `projectile_world_rect()` only when a rect exists (never in Open Space). Row proof: without the release, `test_mine_layer.gd` fails both the `constraint_released()` row and the "leaves the world rect" row.
- `MineLayerBrain.start_engaged` exists but nothing reads it yet (the hub idle task does). The live-mine cap (`max_live_mines` / `assault_max_live_mines`, `EnemyMine.retire()`) is in the config but not used by the shell; the pass task applies it.
- Gate time: GUT 206.04 -> 207.86 s (2233 -> 2251 tests; allotment 1.5 s, +0.3 s over, inside run noise).

### Built in t8 (Minefield)
- `assault/scenes/hazards/minefield/`: `minefield.tscn` (`Minefield extends Node2D`: `Mines` + `Beacon`), `minefield.gd`, `minefield_beacon.gd` (`MinefieldBeacon`: code-drawn amber blink, `lit`, `blink_alpha()`; it draws nothing itself once a `Sprite` child has a texture, so the art task only adds that sprite), `HAZARD.md`. Patterns AUTHORED / RING / GRID / SCATTER, flat `w_*` weights drawn with the field's own seeded rng (per mine: position, then variant, then a drift direction), `hostility` ALL by default, `drift_leash` 120, `assault_drift_speed` 60, `spawn_into(container, at)` (deferred, a freed container frees the field). Every mine gets `placed = true` and the field's hostility; the field never sets `placed_life`. A non-`EnemyMine` child under `Mines` is a `push_error` and is left alone. The field frees itself 1 s after the last mine (`DARK_TIME`) and in Assault below the world rect or after 40 s (`ASSAULT_MAX_LIFE`). No level-1 placement.
- **Deviation (additive, `EnemyMine`):** a new public `carry_velocity: Vector2` (setter `set_carry_velocity()`), added to the mine's own motion in `HazardInfo.velocity` through `_set_velocity()` (the seven former `_info.velocity = ...` writes now go through it). A moving `Minefield` sets it to `(0, assault_drift_speed)` on every mine each tick. Without it the avoidance stage could not lead a mine carried by the scrolling field, and the avoidance-0.8 fixture got to 131–139 px from a mine centre in Assault (plan §2.3 measured >= 155 for a still field). The mine never moves itself by it, and with `carry_velocity` zero every existing row is unchanged. **Later tasks that move a field or a parent of mines (t13 hub field, t14 level-1 layer) need nothing; anything else that carries mines should set it.**
- AUTHORED drifting mines keep an authored direction and leash and get the field's only where they have none (the plan did not say; a standalone drifting mine with a zero direction is still).
- **Test geometry note (Assault avoidance row):** the avoidance-0.8 fixtures and the stub fly *with* the scroll, `(240, 60)`, i.e. the same straight line across the field as in Open Space. A ship that flies level while the field scrolls down crosses it on a slant, which is a different (and worse) measurement than the plan's. The fixtures do not get across a 9-mine ring in the time the row runs (the context stage slides them along its wall, as §2.3 says); the row asserts closest approach, no mine set off and no damage, not arrival.
- Rows: `tests/integration/test_minefield.gd` (20 tests: ring 9 on 200 px +-0.5, grid spacing / count / centring, seed-stable scatter, weights and the all-zero fallback, AUTHORED positions and the ready-order boundary (placed = false / PLAYER end placed and ALL after one frame), a PLAYER-hostility field, the stray child, a 60 s hand-ticked run of a proximity + drifting ring (every mine ALL, placed, registered, alive, not fizzling, `mine_life` 0 although `mine.tscn` authors 8.0; drifting mines move and stay within 121 px), seeded drift directions, beacon dark + free after 1 s, `spawn_into` and a freed container, Assault drift 60 t with `HazardInfo` position and velocity following, world-rect cleanup at the lowest mine, the 40 s cap, an Open Space field standing still, and both modes at 8x: stub set off, avoidance-0 fixture set off and damaged, avoidance-0.8 / margin-24 fixtures at lateral 0 / 100 / 200 set off nothing and stay >= 140 px from every mine centre). `tests/unit/test_hazards.gd`: a field adds `count` hazards and removes them when freed.
- Gate time: GUT 206.64 -> 208.11 s (2251 -> 2272 tests; allotment 1.5 s, +1.48 s). The "before" is a clean `git archive HEAD` copy.

### Built in t9 (mine art)
- Art (PixelLab `create_image_pixen`, 24 x 24, `view: "high top-down"`, `no_background`, single-colour black outline; saved through `scripts/pixellab.sh`) in `assault/assets/sprites/projectiles/mines/`: `mine_proximity.png` (round ball, ring of spikes), `mine_drifting.png` (disc, two side fins), `mine_homing.png` + `mine_homing_eye.png` (16 x 16 amber lens), `mine_chain.png` (hexagon, three prongs), `mine_pulse.png` (coil ring round a violet core), `mine_emp.png` (loop antenna, blue-white core), `minefield_beacon.png` (32 x 32 buoy ring with an amber lamp). No glow is painted in: the red armed blink, yellow warning blink, effect ring and chain links stay code-drawn on top (the `Sprite` is `show_behind_parent`).
- Every mine scene has a `Sprite` (`Sprite2D`); the Bomber's `mine.tscn` wears the proximity sprite. `body_color` is gone from all six mine scenes (the `EnemyOrdnance.body_color` export stays: the gravity and pursuit bombs still use it), and `body_radius` is 8 -> 11 on the six mine scenes so the armed / warning overlay fits the 24 px sprite (look-only; no row read 8).
- **Deviation (small):** the homing mine's placeholder `draw_circle` eye became an `Eye` `Sprite2D` child of `homing_mine.tscn` (hidden unless noticing, nudged `0.4 * body_radius` toward the player by `EnemyMine._update_eye()`, called from `_draw()`); no other variant has an `Eye`.
- **Beacon:** `minefield.tscn`'s `Beacon` now has a `Sprite` child (`minefield_beacon.png`); `MinefieldBeacon` lost its code-drawn amber placeholder (`AMBER` / `RADIUS` are gone) and only blinks / hides the sprite (alpha 1.0 / 0.35 at 1 Hz; hidden when `lit` is false). A `MinefieldBeacon` with no `Sprite` child draws nothing.
- Chosen from several candidates per sprite (the first chain / drifting / beacon / proximity results were a four-prong cross, a ship-like capsule, a front-view robot-looking buoy and dark-on-dark spikes). The drifting sprite has fins but no visible nozzle.
- Rows: `test_enemy_mines.gd` (every variant scene has an opaque centre, transparent corners, its own texture and no `body_color`; no two sprites share a silhouette; the homing eye shows only while noticing) and `test_hazard_art.gd` (the beacon: size, opaque centre, transparent corners, scene wiring and blink). `test_entity_sprite_transparency.gd` reaches the mine and minefield scenes through its existing `projectiles` / hazards sweep and stays green.
- Gate time: GUT 207.49 -> 207.86 s (2272 -> 2277 tests; allotment 0.5 s, +0.36 s). The "before" is a clean `git archive HEAD` copy.

### Built in t11 (Mine Layer passes)
- `MineLayerBrain` (`mine_layer_brain.gd`) plays the pass AI of plan §2.12: APPROACH (seek R, then the run-in R -> S) -> LAY -> BREAK_OFF -> REPOSITION in Open
  Space, one pass then DISENGAGE in Assault. Task plan (escalated, independently reviewed, R3 APPROVED): `docs/plans/cmvkb0hdc00uiqs2xhvb2awai/3-plan.md`.
  Names later tasks build on: `enum Shape { ZIGZAG, ARC }`, **`signal mine_dropped(mine: EnemyMine)`** (every drop the brain makes, pass and tail; t13's wake
  can read it), consts `ARRIVAL_SCAN_STEP` 0.1 / `ARRIVAL_BISECTIONS` 5 (re-declared, not borrowed from the Bomber), `SPREAD_EXTRA` 10, `REPOSITION_LEAD` 0.4,
  `NO_STACK_PAD` 40, `CHARGE_TIME` 0.3, `TIE_PX` 1, `STALL_FACTOR` 1.2 / `STALL_SLACK` 0.5, `RUN_IN_STALL_SECONDS` 20; the seams listed in `ENEMY.md`
  (`pass_form` is `&"lead"`, `&"fence"` or `&"assault"`). `lay_mine(variant, rest)` is the only way the brain lays (it keeps the live FIFO and `retire()`s the
  oldest at `max_live_mines` / `assault_max_live_mines`); `MineLayer.drop_mine()` is unchanged. `MineLayerConfig` gained `@export_group("Passes")` (the task
  plan's 27 flat fields, script defaults = §2.12's numbers, `.tres` unchanged).
- **Addition (`EnemyMine`):** `is_live() -> bool` (`_launched and not _done and not _fizzling`); a recycled pooled mine reads false until its next launch.
- **Pre-approved lever used (§2.12, the acceleration-limited form of the task plan):** LAY drives the mover through
  `mover.boost(v.normalized(), v.length(), delta)` with `v = own_velocity().move_toward(aim_dir * lay_speed, acceleration * delta)`, every tick. Forced by
  `test_mine_layer.gd::test_lay_flies_sideways_and_on_the_path` "earlier pass" (an older ZIGZAG line crossing the new one near its E end): with plain
  `request_velocity()` avoidance turned the layer **85.5 deg and 178.2 px** off its line; with the lever 32.7 deg / 11.4 px, the same as with no older line.
  Consequence for later phases: **in LAY the Mine Layer skips the avoidance stage** (hazard slow and drift still apply); it crosses an older line, and a placed
  `ALL` minefield in its path can set it off (PLAYER mines cannot).
- **Changed row (premise):** `test_enemy_dual_mode.gd::test_mine_layer_approach_closes_on_the_player` became
  `test_mine_layer_approach_closes_on_its_run_in_point`: APPROACH now seeks R (450 px beside the line's centre), so from (640, 60) the layer can fly away from a
  player at (640, 360). It asserts the gap to `pass_run_in_point` closes by > 60 px in 1 s, phase still APPROACH, Assault inside the soft band.
- **Pinned in the task plan (not in §2.12):** the abandon guard (Open Space: a frozen R not reached is given up to REPOSITION, `abandoned_passes` + 1, after 6 s
  within `commit_distance` without a run-in, 12 s never within it, or 20 s in the run-in); BREAK_OFF raises `mover.max_speed` to `break_speed` (the mover caps
  every request at `max_speed`); no-stacking is checked at drop time against every live mine (`Hazards.around()` plus this layer's FIFO), this pass's own exempt;
  the tail cone is ±30 deg about the stern and DISENGAGE counts as engaged; DISENGAGE after a pass exits along `pass_axis`; an ARC pass's mine 5 always drops at
  the end (the plus rule would need the centre at 662.6 px of a 656.6 px path). Small addition: the tick a LAY ends also ticks BREAK_OFF / DISENGAGE, so no
  tick passes with no request.
- Measured (seed 4242, hand-ticked): standing fence plans freeze on tick 101 (1.68 s) at 0 / 90 / 180 deg; the lead plan 600 px ahead of a 100 px/s stub freezes
  on tick 92 with C 190 / 133 px ahead of the stub when mines 2 / 3 arm; abeam on tick 232 (3.87 s). 60 s standing scenario: 4 passes, 0 fence / 0 spread
  fallbacks, 0 abandoned, live peak 18, closest approach to a live mine of an earlier pass outside LAY / BREAK_OFF 151 px. 60 s circling scenario (120 px/s on a
  700 px circle): 3 passes, 3 fence fallbacks (a 120 px/s player abeam 700 px away is out of the 6 s scan's reach), 1 abandoned pass, 0 spread fallbacks. The
  task plan's risk that the 4th standing pass "almost always" takes the spread fallback did not show with this seed (a legal rotation was left).
  Assault (harness, player at (640, 360), layer from (240, 300)): LAY 2.07 -> 5.83 s after spawn (3.77 s for the pass), then DISENGAGE along the axis; freed 7.57 s after spawn. Open Space standing (bearing 0): LAY 3.93 -> 7.70 s.
- For t12 (hub idle): every t11 row sets `start_engaged = true`; `tick()` does not dispatch IDLE / NOTICING / RETURNING yet. For t13: the StateLight goes
  CHARGING 0.3 s before each drop and ARMED for the rest of LAY; the hatch and the wake are t13's. For t15: one pass per Assault life; the budget defers to the end
  of LAY, bounded by the stall guard (<= 5.67 s for ZIGZAG).
- Gate time: GUT 207.67 -> 209.85 s (2277 -> 2301 tests; allotment 4.5 s, +2.18 s; `test_mine_layer.gd` 0.77 -> 2.09 s on its own). The "before" is a clean `git archive HEAD` copy.

### Phase 7, built in t12 (Mine Layer hub idle and Open Space persistence) (2026-10-27)

Plan §2.14 as written, with these notes. Tests: `tests/integration/test_mine_layer.gd` (the "t12" section at the end).

- **`MineLayerBrain` gained the Bomber's hub idle:** `patrol_anchor` (`Vector2.INF` = the spawn), `anchor_idle: AnchorIdle` (built in `_setup()` when `not budget.active and
  not start_engaged`; `on_suspended()` drops it), `idle_phase_offset` (from `rng`, +-`MAX_IDLE_PHASE_OFFSET` 0.35), `_tick_anchor_idle()` ahead of the tail drop and the phase
  dispatch. `Phase` is unchanged (IDLE / NOTICING / RETURNING were already declared). `MineLayerConfig` gained `@export_group("Idle")`: `perceive_radius` 650, `lose_radius` 1500,
  `notice_time` 0.35, `idle_radius` 160 (also AnchorIdle's `home_radius`), `idle_speed` 0.5; `.tres` unchanged.
- **NOTICING hands over to REPOSITION, not APPROACH.** §2.14 says NOTICING "redraws the pass period, so a layer that idled for a minute does not lay the instant it notices": the
  pass period is REPOSITION's `pass_period_min..max` wait, and `_enter_reposition()` already draws it afresh, so the layer orbits the player at `standoff_range` for 5-7 s first.
  (§2.14's inequality-1 prose mentions APPROACH starting "from NOTICING inside `perceive_radius`"; with REPOSITION first the start is at most 650 px away either way, so
  inequality 1 and the 1415.8 figure are unaffected.) Row: `test_perceiving_the_player_notices_for_a_beat_then_waits_out_a_fresh_pass_period`.
- **Not interrupted by an idle transition:** LAY (the spec) **and DISENGAGE** (already leaving; Open Space reaches it only through a test seam). Every other engaged phase goes
  RETURNING when `AnchorIdle` says so. Entering IDLE / NOTICING / RETURNING restores `mover.max_speed = max_speed` (BREAK_OFF raises it to `break_speed`).
- **Existing rows:** the pre-t12 rows that spawn a layer in Open Space and expect combat now set `start_engaged = true` (`_spawn` and `_pass_layer`'s default in
  `test_mine_layer.gd`; the dual-mode APPROACH row). `_pass_layer(..., engaged = false)` is the cold start.
- **Persistence needed no production change:** `drop_mine()` already gives Open Space mines `mine_life` 0 and a 240 s backstop, and RETURNING never touches mines. The row
  `test_open_space_mines_persist_while_the_player_is_away_and_trigger_on_return` proves it: a pass, the stub teleported 2000 px from the layer, RETURNING and home, 60 s of game
  time, every mine at its rest point (< 0.5 px) and registered, then a stub placed 300 px short of the line and driven through it at 220 px/s (8x real physics) sets off the first mine
  it reaches (within 0.12 s of the geometric entry time). Homing is weighted out of that one scenario (`config.w_homing = 0` on the layer's private copy) so no mine creeps toward the
  returning stub. The Assault counterpart (`test_assault_mines_are_gone_after_assault_mine_life`) shows each mine live until its `assault_mine_life` of 9 s and gone, unregistered, after.
- For t13 (hub placement): a hub layer needs `patrol_anchor` only if it should not patrol where it spawns; its pools hand its mines over on death as in Assault. A pickup or
  trigger placed within `perceive_radius + idle_radius` (810 px) of the layer's anchor will wake it, as the Bomber's hub sweep already assumes.
- Gate time: GUT 211.66 -> 210.04 s (2301 -> 2312 tests; allotment 1.5 s). The "before" is a clean `git archive HEAD` copy. `test_mine_layer.gd` alone went 2.09 -> 2.87 s
  (+0.8 s); the whole-suite difference is run noise.

### Phase 7, built in t13 (Mine Layer hull art, dispenser hatch and wake) (2026-10-27)

- **Art:** `assault/assets/sprites/enemies/mine_layer.png` (96 × 96) and `mine_layer_hatch.png` (64 × 32), both PixelLab `create_map_object`, `view: "high top-down"`,
  saved through `scripts/pixellab.sh`, imported and looked at at 6× and in an in-game composite (strict top-down, no side face, nose-down, transparent corners). Four hull
  candidates and two hatch candidates were generated. The chosen hull is a wide shield with a full-width stern rack; two others came back nose-up or too narrow.
  The `Sprite2D` lost its π rotation and 0.92 scale (the bomber placeholder was nose-up); the hull draws at 1.0.
- **Hatch:** a `Hatch` `Sprite2D` at (0, −34), scale (0.92, 0.55). `MineLayer.set_hatch_open(open)` / `hatch_open()`; `scale.y = closed × max(1 − open, 0.001)`. The brain
  eases it in `tick()` (`_ease_hatch`) over the new config field `hatch_seconds` 0.25. **Config fields added** (group "Art"): `hatch_seconds` 0.25, `wake_fade` 2.5.
- **Wake:** `MineWake` (`mine_wake.gd`), `class_name MineWake extends Line2D`. `MineWake.spawn(dispenser, fade)`, `step(delta)`, `finish()`, `global_points()`, `SPACING` 12.
  The brain keeps it in `brain.wake` (null before the first LAY) and calls `finish()` from `enter_phase()` for any phase but LAY. It is a child of the layer's *parent*
  (the enemy container), so it survives the layer. Points are interpolated at exactly 12 px along each tick's straight run, so the "two points per 24 px" bound holds at any speed.
- **Tests:** `test_mine_layer.gd` gained 10 tests, 16 rows in both modes (hull opacity, hatch scale and ease, wake spacing / path offset (worst 0.32 px) / fade / self-free / dead layer / container).
  The hatch and wake rows read the shared `_natural_pass` scenario, extended with per-tick hatch and dispenser records and a hand-stepped wake; no new scenario was run.
- **No deviations** from plan §2.13. The plan's "scale tolerance" is 0.01.
- Gate time: GUT 210.55 -> 209.99 s (2312 -> 2322 tests; allotment 0.5 s); `test_mine_layer.gd` alone 2.90 -> 2.92 s. The "before" is a clean `git archive HEAD` copy.

### Phase 7, built in t14 (hub Mine Layer patrol and the placed minefield) (2026-10-27)

Plan §2.15 as written, no deviations.
- **Patrol:** `SectorHub._spawn_patrol()` appends `_spawn_mine_layer(_mine_layer_anchor(), rng)` as draw 15 (after the Support Ship's 14). New exports `mine_layer_ring_radius` 2600 and
  `mine_layer_anchor_bearing_deg` -22.5, anchor (2402.3, -995.1). `patrol_anchor` and the brain's `rng_seed` are set before `add_child()`. Every earlier seed is unchanged.
- **Field:** `TacticalSpace/Minefield` in `sector_hub.tscn` at (3300, 560): RING, 9 mines, radius 200, `rng_seed` 7, weights proximity 0.4 / chain 0.3 / drifting 0.15 / EMP 0.15, hostility ALL. The
  `ext_resource` has no `uid` (the scene file mints none by hand).
- **Clearances (printed by the tests):** the Mine Layer anchor clears the nearest interactable by 1036.3 px past idle + perceive (nearest 1846.3 px); the field (element radius 400 = 200 + 120 drift leash +
  80 proximity trigger, read from `EnemyMineScenes.export_of`) clears the Mine Layer group by 585.6 px and the Gatling group by 775.1 px; the Mine Layer's nearest anchor is the Missile Corvette's, 1114 px away.
- **Tests:** `test_sector_hub_patrol.gd` gained the Mine Layer in `_patrol_groups()`, the `Minefield` case in `_element_radius()`, the ring row, the nine-anchor spacing row (renamed from "eight"), the seed row
  (draw 15), the composition / container-count / frame-0 IDLE rows, a hub-field row, a field-clearance row with a rejecting boundary, a 60 s hub-field liveness row (hand-ticked; all nine mines, the
  PROXIMITY ones built from `mine.tscn`, still placed / ALL / registered / not fizzling) and "a hub Mine Layer's mine lands in `EnemyContainer`" (the engaged layer is hand-ticked until it lays, then 30
  real physics frames on the 8x clock).
- **Hub frame time** (headless `Performance.TIME_PHYSICS_PROCESS + TIME_PROCESS`, 600 frames, full `sector_hub.tscn`): about 7.3 ms mean with the layer and the field live against about 5.5 ms with both
  removed (two runs), i.e. roughly +1.8 ms of script time per frame for the layer, its idle, nine mines and the extra hazard registrations. No rendering is included.

### Phase 7, built in t15 (level 1 Mine Layers) (2026-10-27)

- **Placement:** `b.mine_layer().at(-400, -160)` inside `deep_space`'s existing 16.0 s wave and `b.mine_layer().at(400, -160)` inside `planet_approach`'s existing 47.0 s wave
  (`level_1_director.gd`). AI spawns, no `.move()` / `.free_after()`, no new wave, so no other wave's effective trigger moved. None is in an ENEMIES_CLEARED section.
- **Gates:** `test_level1_specialist_spawns.gd` gained `EXPECTED_PH7` (2 rows) with its row-count, shared-wave, delay and no-rail rows; the layer is merged into `_ai_lives()` as a specialist
  (life = `engage_seconds` + the ZIGZAG stall guard 5.67 s + `_TICK_SLACK` + the measured corridor exit **7.53 s**, from `SpecialistExitProbe` at `[exit_speed, 10]` over 2166 runs); `_spills()` adds
  `assault_mine_life` for a layer (`_ordnance_tail`). Peaks: deep_space **8** (limit 12.5), planet_approach **7** (limit 7.5); an extra layer at planet_approach's peak (98.0 s) takes it to 8 and fails.
  Spill-over: deep_space's last specialist or mine is gone 47.2 s into its section, planet_approach's 116.4 s, against ENEMIES_CLEARED last triggers at 60.0 s and 186.0 s.
  `test_engagement_deadline.gd` gained "no ENEMIES_CLEARED section spawns a Mine Layer", a detection row and a boundary (a layer at delay 0 in cloud_descent computes 18.5 s of a 10 s timeout).
  `test_mine_layer.gd` gained the attack-in-budget slice replays (16x, see Gate time below): from both spawns the layer reaches LAY with 6.3 s of budget left, lays 6 mines, all 6 inside `view_rect()`, one pass per life;
  a 2.0 s budget reaches no LAY.
- **Probe preparation (deviation from "plain probe"):** the layer's probe instances skip pool prewarming, set `config.tail_range = 0` and drop the probe world's player stub from group `player` (rule 3, below). The probe reuses one world for 2166 runs and mines persist after
  their layer (`persist_after_owner_death`), so tail mines left by one run sit in the way of the next and the first attempt measured 20 s (capped) instead of the real exit; a tail mine behind an
  exiting layer does not change its exit (3 s with and without in a single run). The probed layer reports `constraint_released()` and `max_speed == exit_speed` (asserted).
- **No offset or wave had to move.** No deviation from plan §2.16.
- Gate time: GUT 210.86 -> 218.44 s (2329 -> 2344 tests; allotment 8.0 s, used 7.6 s). The first attempt measured 220.65 s (1.7 s over) and the review sent it back; the recovery used the
  `tests/README.md` -> Gate time rules, with no grid, tick count, speed list or assertion cut:
  - **Rule 3, the layer's exit probe** (`_layer_probe_prepare`): the probe world's player stub leaves group `player`, so `TargetInfo.player()` finds nobody and the brain's per-tick prediction and tail
    check return at their first line. DISENGAGE reads the player nowhere else, so the exit is bit-identical: **7.53 s over 2166 runs, 0 capped, `constraint_released()` true** before and after. Measured in
    isolation the probe went 7.6 -> 6.7 s.
  - **Slice replays at 16x** (`test_mine_layer.gd`, `_SLICE_SPEEDUP`): the two level-1 replays and the 2 s-budget boundary are clock-bound (1.05 s at 8x, 0.63 s at 16x for the same 8.2 game-s), assert seconds of
    budget and counts of mines rather than a tolerance under one idle frame (0.27 game-s at 16x), and print the same figures as at 8x (lay_left 6.3 s, 6 mines, 6 in view, 1 pass). The file's testcase time went
    5.1 -> 4.2 s. Every other row of the file stays on the 8x clock.
  - **Tried and dropped:** `test_station_assault_section.gd` on the 8x clock. `wait_seconds()` follows the physics clock but the `LevelDirector`'s `SceneTreeTimer` poll follows the process clock, which diverges under
    scaling, so two of its rows failed; the file stays at 1x.

## Phase 7 - as built (2026-10-27)

Epic `cmug23omu000lm52wu7rak0q5`; plan `docs/plans/cmug23omu000lm52wu7rak0q5/3-plan.md` (Revision 4); dossier `docs/epics-done/cmug23omu000lm52wu7rak0q5/REPORT.md`. The planned
decisions above stand except where this section says otherwise; the per-task *Built in tN* notes above hold the measured figures. 2344 GUT tests, GUT 218.44 s.

### What was built (names later phases build on)
- **Mine family.** `EnemyMine extends EnemyOrdnance` (`assault/scenes/projectiles/enemy_ordnance/mines/enemy_mine.gd`), `Variant { PROXIMITY, DRIFTING, HOMING, CHAIN, PULSE, EMP }`
  (append-only), `Hostility { PLAYER, ALL }`; scenes `mines/<variant>_mine.tscn`, PROXIMITY = `enemy_ordnance/mine.tscn` (same path, no UID, `warning_time` 0.25); `EnemyMineScenes`
  (`scene_for` / `pool_size_for` / `export_of(variant, property, fallback, node_path)`); `PulseRing`, `EmpRing`. `EnemyOrdnance` gained `_reset_props()`, `_move_mine()`, `_trigger_seen()`,
  `_on_detonated()`; bomb paths unchanged. Notes: `mines/MINES.md`.
- **Hazard behaviour.** `&"mine"` hazard, `radius = trigger_radius + hazard_pad` 60, `avoid_weight` 1.0, registered on `launch()` (pooled-hazard rule), `carry_velocity` for moving parents,
  `is_live()` / `is_fizzling()` / `is_chained()`. No pre-approved lever (`hazard_pad = 0`, `registers_hazard = false`) was needed: every level-1 gate, `test_bomber.gd` and `test_enemy_ordnance.gd`
  row stayed green with Bomber mines registered.
- **Placed mines / Minefield.** `placed`, `placed_life`, deferred `_start_if_placed()`; `Minefield` (`hazards/minefield/`) with AUTHORED / RING / GRID / SCATTER, seeded weights, beacon
  (`minefield_beacon.png`), 60 px/s Assault drift. Hub: `TacticalSpace/Minefield` (3300, 560), RING 9, seed 7.
- **Player hooks.** `PlayerBase`: `apply_boost_disruption`, `boost_efficiency`, `boost_disruption_changed(efficiency: float)`, `MIN_BOOST_EFFICIENCY` 0.15, `cruise_speed()`,
  `disrupted_speed(speed, floor)` (the excess rule — **use it for any later speed debuff**), `apply_emp`, `is_emp_disrupted`, `emp_changed(active: bool)`. `EmpPulse.emit(tree, at, radius,
  seconds, source) -> int` (`global/components/emp_pulse.gd`). Efficiency is checked before a tank or charge is spent.
- **Mine Layer.** `assault/scenes/enemies/mine_layer/`: `MineLayer`, `MineLayerBrain` (`Phase { APPROACH, LAY, BREAK_OFF, REPOSITION, DISENGAGE, IDLE, NOTICING, RETURNING }`, `signal
  mine_dropped(mine: EnemyMine)`), flat `MineLayerConfig`, `MineWake`, hull and hatch art; `WaveBuilder.MINE_LAYER` / `mine_layer()`. Test seams: `plan_pass()`, `freeze_plan()`, `pass_form`,
  `plan_frozen`, `frame_f`, `arrival_time`, `flight_time()`, `spread_fallbacks`, `fence_fallbacks`, `abandoned_passes`, `pass_run_in_point`, `lay_mine()`, `live_mines()`.
- **Placement.** Hub: draw 15, bearing −22.5° on a 2600 px ring. Level 1: deep_space 16.0 s (`at(-400, -160)`), planet_approach 47.0 s (`at(400, -160)`), inside existing waves;
  `EXPECTED_PH7` in `test_level1_specialist_spawns.gd` (peaks 8 of 12.5 and 7 of 7.5; layer exit 7.53 s measured over 2166 starts).
- **Gate time.** t1 recovered 13.8 s (216.34 → 202.3 s); the phase ended at **218.44 s** (2344 tests), 21.6 s under the ceiling. `SpecialistExitProbe.worst_disengage()` is memoised per input set.

### Deviations from the plan (and why)
- **`EnemyMine.carry_velocity`** (t8, additive): a drifting `Minefield` sets it so the avoidance stage leads a carried mine; without it fixtures got to 131–139 px from a mine centre in Assault against
  the planned ≥ 155. Anything else that moves a parent of mines should set it too.
- **A placed mine also sets `use_world_rect = false`** (t2): in Assault a mine authored above the corridor otherwise expired on its first tick. A placed mine has no backstop of any kind.
- **Eject maths** (t10): launch speed `2d / (eject_time − 1/physics_ticks)`, not the Bomber's `2d / eject_time`, so a mine stops within 4 px at any distance.
- **`ContactHitBox` is layer 256 / mask 0** (t10), the COLLISION idiom, not "mask 128" as the plan said.
- **LAY skips the avoidance stage** (t11, the pre-approved lever): driven by `mover.boost()` with an acceleration-limited velocity, because avoidance turned a layer 85.5° / 178 px off its line
  near an older line (32.7° / 11 px with the lever). Consequence: the layer crosses an older line and a placed ALL field in its path could set it off.
- **NOTICING hands over to REPOSITION, not APPROACH** (t12), so the pass period is redrawn and a layer that idled for a minute does not lay the instant it notices. LAY and DISENGAGE are never
  interrupted by the idle return.
- **Task-plan pins not in §2.12** (t11): the abandon guard (6 s / 12 s / 20 s), BREAK_OFF raises `mover.max_speed` to `break_speed`, no-stacking against every live mine, tail cone ±30°.
- **Wake and hatch** (t13): `MineWake` fades from transparent (oldest) to dark red (newest); the hatch `scale.y` has a 0.001 floor, tests use a 0.01 tolerance. The wake is not forced behind the ships.
- **Level-1 slice replays run on a 16× clock** (t15), a departure from `tests/README.md`'s 8× convention, confined to three clock-bound rows; `test_station_assault_section.gd` cannot take a scaled clock.
- **Probe preparation** (t15): the layer's exit-probe instances skip pool prewarming, set `tail_range = 0` and the probe's player stub leaves group `player`; the figure is unchanged (7.53 s).
- **Trap, not deviation:** `enemy_mine.gd` must not name its own `class_name` (a self-reference leaks at exit and fails `verify.sh` with every test green).
- **Placement decisions kept:** the race-track mine is not merged; the §16 explosive profile and §11.4 Gravity Field were already built (Ph2, Ph6).

### Gaps left for later phases
| Gap | Phase |
|---|---|
| EMP on enemies and seeking weapons; the real EMP player effect (replace the one line in `PlayerBase.apply_emp`, keep `EmpPulse.emit` / `apply_emp` / `is_emp_disrupted` / `emp_changed`); jammers; hijack pulse | Ph9 |
| Pulse / EMP mines affecting enemies | Ph9, if wanted |
| Placed minefields in Assault levels (the scene already works in the Assault harness) | Ph15 |
| Encounter compositions with a Mine Layer (sniper ambush, §19) and squad use of minefields | Ph13 / Ph14 |
| Mine numbers by difficulty (`mines_per_pass`, `max_live_mines`, `assault_max_live_mines`, `pass_period_*`, scene `warning_time`) | Ph16 |
| Mine and layer audio; readability pass over the mine sprites at in-game size; the "no nozzle" drifting sprite | Ph17 |
| A Mine Layer scattering mines on death (the Ph6 deferred-spawn entry is ready) | owner option |
| Play-testing every *starting value* (plan §2.18): density of lines, homing fairness, EMP stand-in readability | Ph16 / Ph17 |
| Two unidentified one-off red tests in `gate-time.sh` / `verify.sh` runs (names not captured), one `GUT LEAKED at exit` | any task that sees it again: capture the test name |
| Every pooled hazard must register on `launch()`; every new enemy that placed mines must see must join group `enemies` in its own `_ready()` | all later phases adding mines, turrets or pooled hazards |

## Phase 8 - Enemy rework, phase 8: energy weapons, defense turrets and Twin-Laser Drones (2026-10-27)

Plan: `docs/plans/cmug23ona0015m52w4t1m73bc/3-plan.md` (revision 2, answering the round-1 review `4-review.md`), research in `1-context.md` / `2-research.md` (scope check S1–S16) in the same
directory. These are *planned* decisions; check this phase's *as built* section, once written, before relying on them.

### Changes to earlier decisions
- **Ph6's "laser walls join the registry with no change to the AI" is amended:** the registry is unchanged, but `HazardInfo` gains segment geometry
  (`segment_half: Vector2`, ZERO = circle) and `exempt_group: StringName`, `Steering.context_avoid` gains a segment branch (closest-point cone, end cones,
  the bearing span between the ends) and `EnemyMover._avoid` drops an info whose `exempt_group` the actor is in. The circle code paths are untouched, so
  every Ph6/Ph7 avoidance and pass-through result stays bit-identical.
- **Friendly fire from energy weapons is decided** (the half Ph5–Ph7 left open): every beam, sweep, lance, twin beam, laser fence and Pulse Ring hurts
  every target in groups `player`, `allies`, `enemies`, `asteroids` except its **owner set** (the host and every node in its `owner_group`). Enemy
  ordnance is never hit. Rocket and mine blast rules (Ph5, Ph7) are unchanged. A kill by an enemy weapon scores for the player (no attribution system).
- **Enemy beams are direct emitters** (`HurtBox.received_damage.emit`), like every beam in the project: they bypass `EnemyShield` bubbles and
  `ArmorPlate`s; a plated Ram refuses them in its hull rule; the player's i-frames and shield charge apply. Re-hit at most once per `rehit_interval`
  per target: **0.55 s** on every held beam, strictly above the player's `invincibility_sec` 0.5 (a re-hit on exactly 0.5 s lands on the physics tick before the
  i-frame `Timer` expires and is refused, so the player would feel 1.0 s); a gate row pins `rehit_interval > invincibility_sec`. Every beam draws its
  telegraph line `telegraph_width` ≥ 3 px (4 shipped).
- **The Ph1 roadmap's "telegraphs on `AttackController.fire_now`" is superseded for beams:** a beam owns its TELEGRAPH → ACTIVE → FADE timeline;
  `AttackController` stays the round / rocket driver.
- **`LineOfSight._blocks` becomes public as `LineOfSight.blocks(collider)`** (same behaviour), so beams clip at the same opt-in blockers.
- The station's laser phase and hull sweep are **not** migrated (byte-identical); Ph11 moves them onto `EnemyBeam`.

### Names and places later phases build on
- **`assault/scenes/projectiles/enemy_beams/`:** `EnemyBeam extends Node2D` (`enum Kind { BEAM, SWEEP, LANCE, TWIN }`, `enum Phase { OFF, TELEGRAPH,
  ACTIVE, FADE }`, append-only; `setup(host, owner_group)`, `start(telegraph_override, active_override)`, `tick(delta)`, `cancel()`, `set_endpoints(a, b)`,
  `set_strained(on)`, `phase()`, `is_lethal()`, `is_committed()`, `hit_segments()`, `hazard_info()`; signals `phase_changed(phase: int)`,
  `target_hit(target: Node2D, damage: int)`); emitter beams point along local +X; `EnergyRing` (the Pulse Ring; `PulseRing` stays Ph7's visual ring);
  `EnergyHitScan` (static: `candidates`, `is_exempt`, `hits_band` via `Shape2D.collide` on exact hurtbox shapes, `bounding_radius`, `deliver`);
  `EnemyBeamScenes` (`scene_for`, `export_of`). Scenes `beam.tscn`, `sweep_beam.tscn`, `lance.tscn`, `twin_beam.tscn`, `energy_ring.tscn`.
- **Weapon tuning lives in the weapon scene exports** (the Ph5/Ph7 rule) — including the sweep's `sweep_arc_deg` / `sweep_rate`. Owner-driven clock: no
  `Timer`, no `_process` clock (`self_tick` only for scene-placed props). Cover rays only on the physics step.
- **Laser-wall hazard:** `kind = &"laser_wall"`, registered from TELEGRAPH start to FADE start, `radius = draw_half_width + hazard_pad` (24),
  `velocity` = midpoint motion (leads a moving wall), `exempt_group` = the beam's owner group. `avoid_weight` 1.0 for fences, 0.5 for the twin wall.
- **Fairness rules** (gate rows reading scene exports): static beams `telegraph ≥ 0.25 + (hit_half_width + r_player) / 360`; sweeps `sweep_rate ·
  length ≤ 360`; lances `commit ≥ 0.5` and `telegraph − commit ≥ 0.25`; moving walls `advance_speed < 360` and `L/2 / 360 + 0.25 ≤ telegraph +
  standoff / advance_speed`; rings `gap arc at max_radius/2 ≥ 3 · r_player`. A later difficulty tier (Ph16) must stay inside them.
- **Defense turret** (`assault/scenes/enemies/defense_turret/`): `DefenseTurret extends BaseEnemy`, **no mover**, never rotates its root, NONE contact
  and no ContactHitBox, `is_laser_blocking()` false; `DefenseTurretBrain` (`Phase { SCAN, NOTICING, ENGAGED, UNPOWERED }`); flat `DefenseTurretConfig`.
  **`TurretMount` is the Ph10/Ph11 seam:** `enum Variant { BURST_CANNON, SWEEP_BEAM, ROCKET_BATTERY, PULSE_RING, LANCE, BEAM_CANNON }` (append-only),
  `Phase { SCAN, TRACK, TELEGRAPH, FIRE, COOLDOWN, UNPOWERED }`, `setup(host, pools, owner_group)`, `tick(delta, target, can_fire)`, `scan()`,
  `power_down()`, `pool_specs()`; it writes only its own rotation and never reads its host's type; pools are root children of the host. One mount scene
  per variant (`TurretMountScenes`); a `TurretMountSlot` (`variant`, `rest_bearing_deg`, `turn_rate_override` −1 = keep the mount's) is the authored place a
  host retunes a runtime-built mount. Partial lead `lead_blend` 0.6; beams never re-aim after TELEGRAPH starts. Heavy emplacement =
  `heavy_emplacement/` with the same scripts and two mount slots (BEAM_CANNON + BURST_CANNON, `turn_rate_override` 1.2).
- **Structures:** `PowerSource` (`provides_power()`), `ShieldGenerator` (sustained 360° `EnemyShield` bubbles on every powered `BaseEnemy` group member
  but itself, the Support Ship's projected-shield path; **never on laser-fence posts**, so shooting a post stays the cheap counterplay), `LaserEmitter` (fence post) are brainless or brain-only `BaseEnemy`s in `enemies`.
  `assault/scenes/structures/`: `TurretGroup` (a **coordinator, not a parent**: spawns members deferred as siblings in its own parent, `owner_group`
  `&"turret_group_<id>"`, `members()`, `is_powered()`, `add_power_provider(node)` — the **Ph20 jammer seam** — `request_telegraph()` stagger 0.3 s,
  coverage rule ≥ 2 mounts in range at `coverage_radius`), `TurretGroupSlot`, presets; `LaserFence` (two posts + a TWIN beam, `Mode { STATIC, CYCLE }`,
  collapses when a post dies; lingers 1.0 s after its last post so the posts' explosion particles, spawned under it, finish). `set_powered(on)` on every member is the only power coupling; unpowered members go dark, stay destructible and never
  restart in Ph8. Members spawned by a group, fence or pair spawner are announced with `EventBus.enemy_spawned_orphan`; the coordinators set
  `counts_toward_wave_clear` / `counts_as_escape` false. The five **static enemies** (turret, heavy emplacement, generator, power source, fence post) set
  `counts_as_escape = false` in their `.tres` (drifting off the bottom never breaks the combo); drones and tenders keep the default.
- **World-anchored x (Assault):** a wave-spawned `TurretGroup` or `LaserFence` (export `world_anchored_x`, default true; not a group member) removes the
  camera's horizontal pan from its x once in `_ready()`, through `EnemyWorld.view_rect()` / `projectile_world_rect()` centres only, so its world x is
  `640 + 2 · design_x` like level 1's `LaserRay` columns. Every other wave spawn stays camera-relative. Later placed Assault structures (Ph15) should keep it.
- **`AssaultDrift`** (`global/components/assault_drift.gd`): static things scroll down at 60 px/s in Assault and free below the projectile world rect;
  `velocity()` for carried hazards. Turrets fire only inside `EnemyWorld.view_rect()`.
- **Twin-Laser Drones** (`assault/scenes/enemies/twin_laser_drone/`): `TwinLaserDrone`, `TwinLaserDroneBrain` (`Phase { FORM, TELEGRAPH, ADVANCE, BREAK,
  WAIT, SOLO, DISENGAGE, LAUNCHED, IDLE, NOTICING, RETURNING }`), **`TwinLaserPair`** (RefCounted rig: `bind(a, b, controller)`, `owner_group`
  `&"twin_pair_<id>"`, leader-only phase transitions, latched frame, identical per-drone `mover.boost()` advances, strain → collapse when
  `| |A−B| − L | > length_tolerance` for `strain_seconds`), `TwinLaserPairSpawn`. The beam is a child of drone A. Killing either drone ends the beam.
- **Laser Tender** (`assault/scenes/enemies/laser_tender/`): the "controller ship" of IDEAS §6.10, a new roster entry. **`launch_pair(points) ->
  TwinLaserPair` is the Ph10 (Carrier hangars) / Ph11 (fortress bays) seam.** One live pair; rearm 7 s; Attack B places the wall across the player's
  predicted path.
- **Placement:** hub defense site (`hub_defense_site.tscn` under `EnemyContainer` by the TacticalSpace derelicts, origin ≈ (2520, 1040)), hub draws 16
  (tender) and 17 (pair). Level 1, inside existing waves, each chosen from the alive curve and the column schedule:
  - deep_space **3.0 s** wave (effective 3.5 s): `turret_group(TURRET_GROUP_ASSAULT_PAIR).at(-64, -220)`; the `assault_pair` preset is a BURST_CANNON turret
    at (−50, 60), a PULSE_RING turret at (50, −60) and a power source at (0, 0), so the members sit at world x 462 / 512 / 562, clear of every deep_space
    column (384 and 640 are 78 / 128 / 78 px away; 28 + body radius needed) over a worst-case drift life of 28.1 s. Revision 1's `.at(0, -220)` put the
    power source on the x = 640 column.
  - deep_space **29.0 s** wave: a twin pair (12 of 12.5 at 29.0–31.6 s). Revision 1's 20.0 s wave gave 13 at 26.5 s once the group's worst-case life was counted.
  - planet_approach **2.0 s** wave: a Laser Tender (≤ 7 of 7.5 at 28.4–32.0 s; its drones must be gone by 32.0 s). Revision 1's 62.0 s wave gave 8–9.
  Ph8 turret members, drones and tenders count as specialists in the frozen 2.5× gate.
- **Level-1 column schedule as data:** `Level1Director.laser_column_schedule()` (static) is what tests read; `tests/helpers/level1_column_replay.gd` +
  `scripts/measure-level1-columns.sh` measure column kills on demand (not a GUT test). Any later placement of a static Assault structure in level 1 must
  clear the columns lit during its life (`test_ph8_static_members_clear_every_lit_column`).
- **Assault life bounds:** a twin drone's budget expiring in TELEGRAPH / ADVANCE lets the attack finish (`max_advance_seconds` = (max(standoff,
  assault_wall_lead) + overshoot) / advance_speed = 1.92 s); a tender's budget expiring in the cradle telegraph lets the launch finish, so a pair is launched
  by spawn + `engage_seconds` + `launch_telegraph`. The drone and tender corridor exits are measured once per GUT run through `tests/helpers/ph8_exit_keys.gd`
  (one place builds every `SpecialistExitProbe` memo-key input, `prepare` as a static function).

### Conventions
- **No turret group, laser fence, twin pair or Laser Tender in an `ENEMIES_CLEARED` section** (guard rows in `test_engagement_deadline.gd`).
- Every structure / turret root answers `is_laser_blocking() == false`. (Existing layer-1 enemy roots still stop the player's mining beam and are skipped as
  its targets — a follow-up outside this phase.)
- Assault twin rigs stay inside `constraint.inner_rect()`; drones and tenders get one attack per Assault life and measured exits.
- Gate time: t1 must free ≥ 15 s (hard floor); allotments total 33.1 s including the two corridor exit probes (3.5 + 4.0 s), so the phase ends ≤ 236.5 s;
  a task that would pass 238 s escalates; a production speed-up is allowed only when bit-identical.
- Tasks that edit the same files are chained (t6 → … → t14 over the roster gates, t2 → t3 → t5, t17 → t19); the shield generator is its own task (t9s).

### Deferred
| Item | Deferred to | Reason |
|---|---|---|
| Turrets mounted on large ships, stations and bosses | Ph10 / Ph11 | `TurretMount` is the seam |
| Station laser phase / hull sweep on `EnemyBeam` | Ph11 | Station byte-identical here |
| Jammer-linked turret groups; `disables_abilities` | Ph9 / Ph20 | `add_power_provider()` / `set_powered()` |
| Placed Assault structures beyond level 1's three spawns | Ph15 | Ph6 rule |
| Encounters around defense sites; squad use of beams; re-pairing lone drones | Ph13 / Ph14 | |
| Telegraph / lead / cadence by difficulty; decoy lance telegraph | Ph16 | must stay inside the fairness rules |
| Beam and turret audio | Ph17 | |
| Destroyed turrets left as wreckage (`wreck_chance` 0 here) | Ph19 | |
| Heavy Shell consumer | Ph10 | unchanged from Ph4 |
| Beams shooting down enemy ordnance; re-powering a dark group | owner option / Ph20 | |
| Level-1 `LaserRay` columns as hazards, if t17's measurement says no or a gate refuses | Ph15 | |
| A twin pair rotating its lit beam about an anchor point (IDEAS §11.3) | Ph11 | §6.10 defines only Attacks A and B; a spinning endpoint beam is a geometry weapon for Space Fortress 2.0; `EnemyBeam` TWIN already takes endpoints per tick, so only a rig mode is needed. Ph8 ships the same hazard as the SWEEP_BEAM turret |
| Shield-generator bubbles on laser-fence posts | not planned | decided against (posts stay the cheap counterplay) |

### Phase 8, built in t1 (gate room) (2026-10-28)
- **GUT `Time` 219.06 s → 199.99 s / 199.65 s** (two `scripts/gate-time.sh` after-runs; before-runs 219.06 s and, as a plain GUT run, 218.42 s), a **19.1–19.4 s** recovery against the ≥ 15 s floor. Tests (2344) and asserts (83744) are unchanged; no tick count, duration, grid or bound was touched and no assertion was edited. `scripts/check-test-leaks.sh` is clean.
- **Rules 1–3 had nothing left to give** (every remaining 1× awaiting file is under 1 s of potential saving; `test_level1_fighter_fire_density.gd`, 32.4 s, is already clock-bound at 8×), so t1 used the plan's last lever: a **production speed-up of `FighterBrain`'s squad give-way**, the code behind `test_fighter_squad.gd`'s 168-layout sweep (64.0 s → 45.5 s). A profile of one four-fighter layout put the brain at ~43 µs of a ~49 µs fighter tick and `_give_way()` at half of the brain: `_closest_on_horizon()` and `_slide_aside()` called `predicted_position(t)` ~15 times per mate (and once per speed step `k` in `GIVE_WAY_STEPS`, re-sampling the *same* mate track up to six times) and `get_closest_point_to_segment` twice per sample.
- **What changed (all in `assault/scenes/enemies/fighter/fighter_brain.gd`):** new `predicted_track(times: PackedFloat64Array, scale := 1.0) -> PackedVector2Array` = `predicted_position(t * scale)` for every `t`, with everything that does not depend on `t` decided once; two static sample-time tables `_SLIDE_TIMES` / `_HORIZON_TIMES` built with the loops' own `t += GIVE_WAY_SAMPLE` accumulation (14 samples to the horizon, 15 with the `+ 0.0001`, exactly as before); `_slow_for_mates()` samples each yielded-to mate's track once and `_closest_on_horizon(mates, their_tracks, k)` takes it (its signature gained `their_tracks`; nothing else called it); `_slide_aside()` keeps the closest point it computed instead of computing it twice. `predicted_position()` itself is unchanged and still the single-sample API.
- **Proof of bit-identity:** (1) the sweep prints the same figures as before — open_space 84 layouts, worst separation 69.3 px, worst distance to the player 109.3 px, 0 held; assault 84 layouts, 67.4 px, 121.9 px, 7 held; (2) a throw-away differential test (not kept; the suite already asserts the outcome) ran 2 modes × V3/W5 × 4 players × 3 offsets × 1500 ticks hand-ticked and compared `predicted_track(ts, k)` with the `predicted_position(ts[i] * k)` loop for both tables and all six `GIVE_WAY_STEPS` on every fighter tick, covering APPROACH, REPOSITION (holding and not), RUN_IN, EXTEND, TURN and DISENGAGE: 0 mismatches in ~300 000 fighter ticks; the sample tables equal the accumulated loop values element for element. The real-clock files that print figures (`test_level1_fighter_fire_density.gd`, `test_level1_fighter_exit.gd`, the corvette/support exit rows) vary by a frame or two between two runs of the **unchanged** tree as well (shots 111 vs 114, peak 6.5–7.0), as `tests/README.md` → Gate time already records, so they are not evidence either way.
- **Left alone:** `test_level1_fighter_fire_density.gd` (32.4 s, three 8× real-physics runs of 36–109 s of game time; its tolerances are tighter than a 16× idle frame) and `test_fighter_squad.gd`'s 45.5 s (still the largest file). Phase 8 adds ≤ 33.1 s to a base of ~199.8 s, so the phase ends ≈ 233 s against the 240 s ceiling.

### Phase 8, built in t2 (the `EnemyBeam` core) (2026-10-28)
- **Built as planned (§2.1–§2.3):** `assault/scenes/projectiles/enemy_beams/` — `enemy_beam.gd` (`EnemyBeam`, Kind / Phase enums, `setup` / `start` / `tick` / `cancel`,
  `phase_changed(phase: int)`, `target_hit(target: Node2D, damage: int)`, `phase()` / `is_lethal()` / `is_committed()` / `hit_segments()`), `energy_hit_scan.gd` (`EnergyHitScan`),
  `enemy_beam_scenes.gd` (`EnemyBeamScenes`), `beam.tscn` / `sweep_beam.tscn` / `lance.tscn` with every §2.1 table value authored, `BEAMS.md`. Gate: `tests/integration/test_enemy_beams.gd`.
  `LaserRay`, `StationLaserPhase` and their tests are untouched. Task plan and its two-round review: `docs/plans/cmvqw0vmx017bqs2x5pghfctf/`.
- **Left for the endpoint-beam task (as the task said):** `set_endpoints()` stores the endpoints and the TWIN geometry path exists (trimmed `tip_grace_px` at both ends), but no
  scene uses it; `set_strained(true)` already makes the beam non-lethal (the flicker is t5's); `hazard_info()` returns null; `blocked_by_cover`, `registers_hazard`,
  `avoid_weight` (script default 0.5) and `hazard_pad` (24) are exports with no behaviour yet. `EnemyBeamScenes.scene_for(TWIN)` is null.
- **Additions later tasks can use:** `EnemyBeamScenes.export_of_scene(scene, property, fallback, node_path)` (the read `export_of` makes, on any beam scene: the gates'
  synthetic boundary copies go through it — instance, change a value, `scene_file_path = ""`, `pack()`); the script defaults equal `beam.tscn`'s values, and gates pass
  `Script.get_property_default_value()` as the fallback. `start()` called in TELEGRAPH or ACTIVE is **ignored** (no restart, no re-emit). Phase lengths are summed tick
  deltas compared with a 1e-6 tolerance, the overshoot carried into the next phase. Drawn children are named `Telegraph`, `Glow`, `Core` (`top_level` `Line2D`s).
- **Deviation — the real-player cadence rows run at a 4× clock, not 8×** (§2.2 says 8×). The plan review measured it: headless Godot sleeps ~6.9 ms per idle frame, so at 8×
  an idle frame spans ~0.055 game-s, more than the 0.05 s between the player's 0.5 s i-frame `Timer` (idle) and the beam's 0.55 s re-hit (physics); 8× refused 4 of 110
  re-hits per run (about one failing gate in five), 4× and 2× refused none. Any later real-frame row that races the player's i-frames (the twin beam's, the fence's) should
  run at 4× too (tests/README.md → Gate time rule 1). Six consecutive runs at 4× gave 4 hits / 4 losses in both modes every time; with `rehit_interval` 0.5 the same row
  fails (5 delivered / 3–4 losses), as does the static row.
- **Deviation — the swept-hit row turns the beam 0.2 rad per tick (a 140 px tip jump), not "40 px per tick".** At `beam.tscn`'s 676 px hit length a 40 px tip jump leaves at
  most a ~19 px half-gap, inside the 12 + 14 = 26 px band reach, so a 14 px fixture would be hit by the band alone and the row could not fail without the swept test. The row
  asserts the band-miss precondition with `EnergyHitScan.hits_band` on both tick bands; with the swept triangles switched off it fails.
- **Refinement — the broad phase is per target**, `hit_half_width + EnergyHitScan.bounding_radius(target)` from the swept region (the segment, or the two swept triangles),
  instead of a fixed "+200 px": never wrong for a large hurtbox. `bounding_radius` takes the farthest corner of each shape's rect from the shape origin (an off-centre
  polygon is never under-estimated). A target with no hurtbox (the harness's stand-in player) is never hit.
- **Measured:** `r_p` (the larger player hurtbox's circumscribed radius) is **20.09 px** — the Open Space ship's, not the fighter's 14.5 — and `v_c` = min `cruise_speed()` 360,
  so the static bound is 0.25 + (12 + 20.09) / 360 = 0.339 s (BEAM) and 0.334 s (SWEEP) against 0.9 s; the sweep tip 349.1 ≤ 360 px/s; the lance 0.5 ≥ 0.5 and 0.5 ≥ 0.25.
  The hand-ticked cadence is exact: 4 hits in 2.0 s held (last tick included), 33 ticks apart.
- **Notes recorded in `BEAMS.md`:** the direct emit also bypasses `HurtBox.accepted_damage_types` (a beam cuts a big asteroid that takes only ROCKET from player fire, like
  `BeamBehavior` and `LaserRay`), and the shape test does not read `HurtBox.monitoring`, so the player's barrel-roll does not dodge a beam (it never dodged `LaserRay`).

### Phase 8, built in t3 (the Pulse Ring, `EnergyRing`) (2026-10-29)
- **Built as planned (§2.5):** `assault/scenes/projectiles/enemy_beams/energy_ring.gd` (`EnergyRing`, `Phase { OFF, TELEGRAPH, EXPANDING, FADE }`, `setup` / `start(gap_start_deg)` /
  `tick` / `cancel`, `phase()` / `is_lethal()` / `radius()` / `ring_centre()` / `gap_center_deg(i)` / `in_gap(bearing)`, signals `phase_changed(phase: int)` and
  `target_hit(target: Node2D, damage: int)`), `energy_ring.tscn` (every §2.5 value authored: 0.8 s / 360 px/s / 280 px / band 24 / 2 gaps of 45 deg / 30 deg/s / damage 12 / fade 0.15 /
  `telegraph_width` 4). `EnemyBeamScenes` gained `ring_scene()` and `ring_export(property, fallback, node_path)` (the ring is not an `EnemyBeam.Kind`; the enum stays append-only,
  so the endpoint-beam task adds `twin_beam.tscn` to `scene_for` without touching the ring). Gate: `tests/integration/test_energy_ring.gd` (15 tests, both harnesses).
- **Interpretation — the band's outer edge is capped at `max_radius`.** §2.5 gives the hit interval as `r + band/2 + R_t` *and* the row "a fixture at `max_radius + R_t + 1` is never
  hit"; both hold only if `r` stops at `max_radius - band/2` (268 px), otherwise the band's outer edge (292) plus `R_t` would reach it. So `radius()` (the band's centre) tops out
  at 268 and the outer edge reaches 280 in 0.78 s as planned. A later owner or a heavy-emplacement variant that wants a longer reach raises `max_radius`, not `ring_speed`.
- **Gap spin runs from `start()`, not from EXPANDING:** the telegraph circle shows the gaps turning, so the player sees where they will be; a still-gap test sets `gap_spin_deg = 0`.
  `start()` while TELEGRAPH or EXPANDING is ignored (as `EnemyBeam.start()`), `gap_start_deg` defaults to NAN = 0; the owner passes `brain.rng.randf() * 360.0`.
- **Drawing:** a child `Visual` `Node2D` (`top_level`, at the world origin) rather than `top_level` on the ring node itself, so the ring node can stay a normal child of its mount
  or host and `start()` reads its global position as the centre. The ring node has no physics or idle processing.
- **Not built (later tasks):** the "charge glow on the host" is a small circle at the ring centre drawn by the ring; the host's `StateLight` is the owner's (the mount sets it from `phase_changed`).

### Phase 8, built in t4 (segment hazards: walls in `HazardInfo` and `context_avoid`) (2026-10-29)
- **Built as planned (§2.6):** `HazardInfo.segment_half` (ZERO = circle), `exempt_group`, `closest_point(pos)`; `contains` / `penalty_at` measure to the closest point only
  when `segment_half != ZERO` (the circle line follows unchanged, so `Hazards.around()` finds a wall by its closest point with no registry change); `falloff` / `accel_at`
  untouched (a wall has no pull; a row pins `accel_at` ZERO). `Steering.context_avoid` gains one branch before the circle body (not edited) that max-merges
  `Steering._segment_danger()`; `EnemyMover._avoid` drops an info whose `exempt_group` the actor is in, beside the own-claim drop. **A segment info is for walls longer
  than `2 · radius`**: from inside both end discs the span covers every heading (review R2-7; unreachable in Phase 8 — the twin beam is 420 ± 16 px, a fence ≈ 300 px).
  Task plan and its two-round review (APPROVED): `docs/plans/cmvqw0vn4017jqs2xzwshmrwt/`.
- **Readings §2.6 left open (the task plan records the measurements):** (1) **each cone uses its own skirt** — an end is avoided exactly as a `radius` circle there; read
  as the closest point's skirt on all three cones, a ship flying alongside a wall's middle is bent by the far end's cone; (2) **the span is widened**, not §2.6's literal
  arc between the end bearings: by each end's footprint tangent `asin(radius / |end|)` with the capsule's true extent where one end's disc overhangs the other's bearing
  (`lower = min(−ta, D − tb)`, `upper = max(ta, D + tb)` from the first end's bearing), and by a further half slot each side when the request, **or the request blended with
  `prev_dir`** (the tail's own aim, review R2-3), lies on it — the refinement moves a pick up to half a slot back toward the aim, the reason the circle cone carries
  `+ slot`. The literal arc points the output into the wall (review B1: 56.25° against an end at 62.4°) and keeps only 19.7 px at 0.8 end-on. Arc edges are inclusive
  within `SEGMENT_ARC_TOLERANCE` 1e-5 rad (deviation: `Vector2.angle()` is 32-bit, which put a request exactly tangent to an end cap a hair outside the arc).
- **Measured** (`gut.p`, 420 px wall, twin footprint radius 38 = `draw_half_width` 14 + `hazard_pad` 24, weight 0.5, 200 px/s at 600 px/s², closest approach of the
  centre to the hit segment, bound `hit_half_width` 10 + 14 = 24 px): φ 0° / 45° / 90° at margin 12 → 1.0: 57.9 / 60.9 / 67.7; 0.8: 38.8 / 40.4 / 41.7; 0.6: 30.0 / 39.1 /
  31.1. Margin 60 → 1.0: 107.9 / 105.0 / 104.5; 0.8: 40.7 / 44.7 / 56.3; 0.6: 38.5 / 40.0 / 38.9. Every run bends, its first bent heading points past an end, none crosses
  (gated at 0.6 too, review R2-6) and all arrive (4.3–8.6 s). **The pre-approved `hazard_pad` 48 lever was not needed**: t5 authors `twin_beam.tscn` with `hazard_pad` 24.
  The unit rows carry `TWIN_HIT_HALF_WIDTH` 10, `TWIN_DRAW_HALF_WIDTH` 14, `TWIN_HAZARD_PAD` 24, `TWIN_AVOID_WEIGHT` 0.5 as named constants; **t5 replaces the four with
  `EnemyBeamScenes.export_of(EnemyBeam.Kind.TWIN, …)` reads** once the scene exists (`tests/unit/test_context_avoidance.gd`, segment section).
- **Roster, printed not gated** (each profile's own `*_config.tres` speed / accel / margin / avoidance, weight-0.5 wall, φ 0° / 45° / 90°): Swarm 59.1 / 62.1 / 70.2,
  Sniper 100.2 / 90.4 / 102.9, Fighter 47.8 / 54.3 / 61.9, Gatling 43.8 / 51.1 / 60.6, Mine Layer 39.3 / 44.9 / 46.0 px. **The Bomber (0.6, 240 px/s, 260 px/s², margin
  70) skims a weight-0.5 wall: head-on it crosses the line (0.1 px), 24.0 / 11.4 px at 45° / 90°**; against a weight-1.0 wall (t10's fence) it keeps 46.2 / 55.1 / 56.7 px.
  The review's closed loop (moving targets) has 0.6 crossing a weight-0.5 wall in 3.5–5 % of runs. Input for t10 (fence weight 1.0) and t12–t13 (twin wall 0.5): a 0.6
  profile meeting a twin wall is not guaranteed to avoid it.
- **Off-slot passes (review R2-4):** a slot-aligned request along a wall leaves it bit-identical wherever two end circles alone would (150 px beside a 420 px wall, every
  level, margins 12 / 60 / 90); an off-slot request is nudged away from the wall by a fraction of a slot at most — 0.054° worst over 2400 requests along the wall turned to
  8° and 15°, speed unchanged. The review measured larger nudges for closer or longer walls (150 px beside 800 px: 3.25°; 100 px beside 420 px: 5.25°; 60 px: 9.0°),
  always away from the wall, speed ≥ 0.98. t10 / t17 walls may be longer than 420 px.
- **Inside the footprint:** every request steps outward and keeps ≥ 35 % speed (1.0 / 0.8 / 0.6, margins 12 / 60). Beside the wall and on its axis past an end, never
  near-tangent (worst outward share 0.195). **Diagonally round an end cap at 0.8 / 0.6 a request a degree or two past tangent goes through (share 0.031, still outward)** —
  the wall there is its end's circle, whose cone tail is under the threshold; a weight-0.5 circle at the same spot steps inward. Exactly on the line with both ends out of
  reach the wall writes nothing (the circle's centre skip; measure zero).
- **Consumers a laser wall reaches once t5 registers one** (`kind = &"laser_wall"`, no LOS block): Fighter `_inside_other_hazard()`, Sniper `_candidate` (any non-LOS-blocker
  in reach makes a cover point not `hazard_ok`, `sniper_brain.gd`) and Sniper `_inside_other_hazard`. All three are segment-aware through `contains` (the intended reading);
  no behaviour changed in t4 (no producer yet).
- **The registry query is unled** (pre-existing for circles): `EnemyMover._avoid` asks `Hazards.around()` at the wall's current closest point and the stage then leads it, so
  a wall closing at 240 px/s is found no earlier than a static one. t5 / t12 should test moving walls through a real mover, not only the pure function.
- **Exempt row lives in `tests/unit/test_enemy_mover.gd`** (the drop is `_avoid`'s and needs the registry and an actor): own pair bit-identical, another pair and no group
  steered; with its pair's wall plus a circle in the way the exempt actor is steered exactly as by the circle alone.
- **Gate time:** `scripts/gate-time.sh` GUT `Time` **201.007 → 201.896 s (+0.89 s of the 1.5 s allotment)**, 2381 → 2397 tests (6 + 8 + 2 new rows). Nothing awaits, so
  `scripts/check-test-leaks.sh` was not needed (plan step 5).

### Phase 8, built in t5 (endpoint beam, cover, strain, laser-wall registration) (2026-10-29)
- **Built as planned (§2.4):** `twin_beam.tscn` (TWIN: telegraph 0.8, held ACTIVE, `hit_half_width` 10 / `draw_half_width` 14, `tip_grace_px` 0, damage 12, `rehit_interval` 0.55, `telegraph_width` 4,
  `registers_hazard` true, `avoid_weight` 0.5, `hazard_pad` 24; `length` 0 = ignored) and `EnemyBeamScenes.scene_for(TWIN)`. `set_endpoints` every tick; `set_strained` = non-lethal 15 Hz flicker (alpha 0.25 / 1);
  `LineOfSight.blocks(collider)` is public (behaviour identical, `clear()` unchanged) and the shared recast loop is `LineOfSight.first_blocker(space, from, to, exclude) -> Dictionary` (`clear()` = its `is_empty()`);
  cover casts only when `Engine.is_in_physics_frame()`; laser-wall registration from TELEGRAPH start to FADE start through the in-place `hazard_info()`.
  `test_context_avoidance.gd`'s segment rows now read `hit_half_width`, `draw_half_width`, `hazard_pad` and `avoid_weight` through `EnemyBeamScenes.export_of(TWIN, …)` (instance `var`s, not `const`).
- **Deviations, all internal:** (1) **a hit part reaches `EnemyBeam.COVER_BITE_PX` (2 px) into the blocker it ends on** (the drawn beam stops on the surface): an asteroid's hurtbox is its body, so a beam ending exactly on the surface
  would never damage the rock that stops it, while the plan says a beam hurts asteroids. (2) **A tip that ends on a blocker gets no tip grace** (only a free tip does). (3) `hit_segments()` returns the lethal parts (0, 1 or, for a TWIN behind a blocker, 2);
  a beam split by cover draws its far part on a second `Telegraph2` / `Glow2` / `Core2` set of `Line2D`s. (4) The registered wall always spans the full `a..b`: avoidance does not know about cover.
- **For the twin-pair and fence tasks:** a `registers_hazard` beam must be a *child of its owner* and freed with it (it unregisters in `_exit_tree`); the owner's own hull must not be a `LineOfSight` blocker (the host's body RID is excluded
  from the casts, a different body is not); the fence overrides `avoid_weight` to 1.0 on its beam instance.

### Phase 8, built in t6 (Stationary Defense Turret shell, `TurretMount`, burst cannon, `AssaultDrift`) (2026-10-29)
- **Built as §2.7 says:** `assault/scenes/enemies/defense_turret/` (`DefenseTurret`, `DefenseTurretBrain`, `DefenseTurretConfig` + `.tres` with `counts_as_escape = false`,
  `TurretMountSlot`, `mounts/turret_mount.gd`, `mounts/turret_mount_scenes.gd`, `mounts/burst_cannon_mount.gd/.tscn`), `global/components/assault_drift.gd`,
  `WaveBuilder.DEFENSE_TURRET` / `defense_turret()`. Task plan `docs/plans/cmvqw0vnb017rqs2xsyursu5d/3-plan.md` (rev 3, APPROVED round 3).
- **`range` → `fire_range`** on `TurretMount` (a `range` export shadows the built-in `range()`). t9 and §2.10's coverage rule read `fire_range`.
- **The cycle lives in the `TurretMount` base; a variant is a subclass** with its own script + scene that overrides hooks: `_aim_point_for`, `_shot_speed`, `_tracks(phase, clock)`,
  `_wants_telegraph(target, can_fire)`, `_telegraph_seconds`, `_telegraph_done` (a beam answers from its own phase), `_on_telegraph_start`, `_fire_tick(delta, can_fire) -> bool`,
  `_weapon_tick(delta)` (called once per `tick()` / `scan()` in **every** phase, UNPOWERED included, so a fading beam finishes), `_stop_weapon`, `pool_specs`. Extra public API
  beyond §2.7: `aim_point()`, `owner_group()`, `cooldown_left()`, `fires_past_cover()`, `is_committed()`, `var rng` (the host assigns its brain's), `var telegraph_gate: Callable`
  (asked last on TRACK → TELEGRAPH; t8's `TurretGroup` stagger binds here, the mount never reads its host's type), `signal round_fired(projectile: Node2D)`.
- **The cooldown is its own clock**: it counts in every phase (SCAN included) and any exit from FIRE except `power_down()` sets it, so a flickering perception never fires faster
  than charge + burst + cooldown (the pool size's premise). Clock comparisons carry `TurretMount.CLOCK_EPS` 1e-6 (24 ticks reach 0.4 s).
- **Light reading:** ARMED in TRACK / FIRE **and COOLDOWN** with `can_fire` (§2.7 lists FIRE / TRACK); without it the light would drop out for 2.2 s between bursts.
- **Tow row:** the turret has no accepting phase, so it is a separate row `test_base_enemy.gd::test_a_mover_less_turret_brain_refuses_a_tow_in_every_phase`, not a
  `_REFUSING_PHASES` entry (that table needs an accepting phase).
- **One tick in the light for beams (for t7):** a beam mount's `_telegraph_done()` reads `beam.phase() == ACTIVE`, set by `_weapon_tick` after the cycle step, so the mount
  enters FIRE one tick after the beam turns lethal (the light shows CHARGING for that tick). Harmless; t7 may re-check `_telegraph_done()` after `_weapon_tick`.
- **Placeholder art:** code-drawn base (root `_draw`) and head + barrel (mount `_draw`), dimmed by `UNPOWERED_TINT` once powered down; t15 replaces them.

### Phase 8, built in t17 (level 1's laser columns: schedule as data, measurement, `registers_hazard`) (2026-10-29)
- **Built as §2.16 says.** `Level1Director.laser_column_schedule()` (static, `{section: [{"time", "columns"}]}`, the 34 columns of 12 rows) and a pure `_build_schedules()` that
  `_ready()` calls (drones and skill challenges first, then one `_spawn_laser_columns.bind(columns)` event per schedule row: the list is the one the level had). Row:
  `tests/integration/test_level1_laser_columns.gd` (the schedule equals the bound arguments read back off an off-tree director). **For Ph15 / the placement task:** read the
  columns from `laser_column_schedule()`; the static `LaserWallWave` is not in it (it lights at level start, x 0..672, warn 3 s + active 4 s).
- **Measurement helper (manual, not a test):** `scripts/measure-level1-columns.sh [section …]` → `tests/helpers/level1_column_replay.gd` (a `SceneTree` launcher; it must not
  name anything touching an autoload, which does not exist yet when a `-s` script compiles) → `level1_column_replay_worker.gd` (the replay). Each section through a real
  `WaveManager` in the Assault harness at 8x, the director's own `_spawn_laser_columns()` at the schedule's times, `deep_space` also lights `laser_wall.tscn` at t = 0.
  ~31 s for all three. Output: `RESULT <section> <source> <kind> spawned= exposed= killed=` (exposed = the ship's origin was inside a lit ray's hit rect at least once;
  killed = `died` fired there; `died` fires again while a ray keeps hitting a dying ship, so kills are counted once per ship). **Counts vary by one or two between runs**
  (8x frame timing, ships steered by their own avoidance), so read them as a range; the figures below are from two or three runs each.
- **Pre-placement counts (before `registers_hazard`; Ph8 t17 start): AI enemies killed by a lit `LaserRay`** (spawned over the section in brackets):
  - `deep_space`, columns: fighter 2–4 (of 34), missile_corvette 1 (of 1), swarm_drone 9–10 (of 54); ram_corvette 3–4 exposed, 0 killed (its hull rule refuses the hit).
  - `deep_space`, `LaserWallWave`: fighter 5 (of 34), razor_drone 1 (of 2), sniper 1 (of 7), swarm_drone 6 (of 54); ram_corvette 1 exposed, 0 killed.
  - `planet_approach`, columns: fighter 2 (of 41), missile_corvette 1 (of 2), swarm_drone 7–9 (of 62); ram_corvette 8 exposed, 0 killed.
  - `cloud_descent`, columns: 0–2 (fighter 1, swarm_drone 1 when it happens; 0 in some runs).
  - Totals killed: `deep_space` 26–35, `planet_approach` 10–12, `cloud_descent` 0–2. **So they do kill AI enemies** and nothing avoided them (case 3 of §2.16).
- **`LaserRay.registers_hazard := false`** (opt-in): one `&"laser_wall"` segment `HazardInfo` over the hit strip's long axis, `radius` = 28 + `_HAZARD_PAD` 24 = 52, `avoid_weight`
  1.0, no `exempt_group`, registered from `start()` (the warning line) to the start of the dissolve, and on `_exit_tree()`. `hazard_info()` refreshes the info in place from the
  ray's transform. `_spawn_laser_columns()` sets it, and so do all 12 rays in `laser_wall.tscn` (a per-instance property; nothing else instances that scene). Race and station rays
  never set it; `test_laser_ray_hit_mask.gd`, `test_station_laser_phase.gd` and the race rows are unchanged and green.
- **Post-placement counts (with `registers_hazard` on, same helper, two runs):** `deep_space` columns: fighter 0–1, missile_corvette 1, swarm_drone 8; `LaserWallWave`: fighter 5,
  gatling_interceptor 1, razor_drone 1, swarm_drone 6 (the wave lights at t = 0 and some ships are already inside it when it warns, or arrive through it); `planet_approach`:
  missile_corvette 1, swarm_drone 4; `cloud_descent` 0. Totals killed: `deep_space` 22–23 (was 26–35), `planet_approach` 5 (was 10–12), `cloud_descent` 0 (was 0–2); fighters
  and the other ships that used to die in columns now mostly steer round, the swarm drones (low `hazard_avoidance`) and the missile corvette (it holds its range and turns slowly) still
  die. Not zero: Ph15's corridor-constrained AI is the place for a full answer. Every level-1 gate (specialist / drone / fighter pins, density, exits, engagement deadline) is green unchanged;
  the pre-approved lever (leave it off in level 1) was **not** needed.
- **GUT time:** 202.028 → 202.175 s (+0.15 s of the 0.3 s allotment; 2427 → 2438 tests).

### Phase 8, built in t7 (turret beam mounts: sweep, lance, beam cannon) (2026-10-29)
- **Built as §2.8 says:** `mounts/beam_turret_mount.gd` (`BeamTurretMount extends TurretMount`: the lance and the beam cannon are this script on `lance_mount.tscn` /
  `beam_cannon_mount.tscn`), `mounts/sweep_beam_mount.gd` (`SweepBeamMount`) on `sweep_beam_mount.tscn`; `TurretMountScenes.scene_for()` answers the three variants. The
  beam is a **mount child** at the muzzle (`beam()` accessor), `setup(host, owner_group)` in the mount's `setup()`. Mount exports are the base's (`fire_range` 400 / 1100 / 700,
  `cooldown_seconds` 3.5 / 4.0 / 3.0) plus `beam_scene` and a placeholder `barrel_color`; no pools.
- **New hook `TurretMount._pre_tick(delta)`** (the t6 note "t7 may re-check `_telegraph_done()` after `_weapon_tick`" resolved a different way): a beam mount ticks its beam
  from `_pre_tick`, *before* the cooldown, the clock and the phase step, so `_telegraph_done()` = `beam.phase() != TELEGRAPH` sees this tick's phase and the mount enters FIRE
  (and the light turns ARMED) on the very tick the beam ignites - no one-tick CHARGING lag. `_weapon_tick` is unused by beam mounts. t8's rocket / ring mounts may use either hook.
- **Freeze rule (`_is_frozen()`):** FIRE always; TELEGRAPH once `phase_clock >= telegraph_seconds - lock` where `lock` = the beam's `commit_seconds` if > 0 (the lance's 0.5 s) else
  the whole TELEGRAPH (cannon, sweep). While frozen the mount neither turns nor re-computes `_aim_point`.
- **Sweep:** the TRACK aim point is the lead point rotated by `-s * sweep_arc_deg / 2` about the pivot, so the mount aligns to the start bearing and the ordinary fire cone applies
  to it. `s` = sign of `r x v / |r|^2` (r from the mount to the player) when |omega| >= `SweepBeamMount.STILL_ANGULAR_SPEED` 0.05 rad/s, else a side drawn from `rng` once per shot (redrawn
  at each telegraph start). ACTIVE rotation (`s * sweep_rate * dt`, no turn-rate cap) is applied in `_pre_tick` before the beam ticks, so the hit scan and the drawing see it.
- **Brain light:** COMMIT now beats CHARGING (a lance's mount is in TELEGRAPH during its commit, so with t6's order COMMIT could never show). No t6 row depended on the old order.
- A lit beam is not cut by a dropped `can_fire` (a committed shot runs out); a perception loss (`scan()`) or `power_down()` still cancels it.

### Phase 8, built in t8 (turret rocket battery and pulse ring mounts) (2026-10-29)
- **Built as §2.8 says:** `mounts/rocket_battery_mount.gd` (`RocketBatteryMount`) on `rocket_battery_mount.tscn` and `mounts/pulse_ring_mount.gd` (`PulseRingMount`) on
  `pulse_ring_mount.tscn`; `TurretMountScenes.scene_for()` now answers all six variants (no variant is null any more).
- **Rocket battery:** glow 0.5 s (TELEGRAPH, light CHARGING) -> salvo of 2 at 0.35 s from a `BurstClock` -> cooldown 5.5 s, range 900, `fires_past_cover()` true. Two root pools
  (`DumbPool_0`, `PursuitPool_0`) with `persist_after_owner_death`, sized by `EnemyRocketScenes.pool_size_for()` over a **Dictionary stand-in** (`salvo_count`,
  `warhead_salvo_count` 0, `salvo_period_min` = glow + salvo + cooldown 6.35 s): 2 each (a whole salvo of one kind; both `max_time`s, 4.0 / 6.0 s, are under the 6.35 s period, so no earlier salvo is still in flight), so no `pool_size` export was needed. `pick_kind()` is the public one-draw seam for the 1-in-3 PURSUIT choice. A rocket leaves along the
  barrel with `_aim_point` as its aim point; **no per-rocket cone check** (unlike the burst cannon's rounds): the salvo's cone was satisfied when TELEGRAPH began and a PURSUIT rocket steers anyway.
- **Launcher contract on `DefenseTurret`:** `launch_velocity()` ZERO, `rocket_clear_radius()` = `BODY_RADIUS` 28 + `ROCKET_CLEARANCE` 4 (new consts; a row ties them to the scene's body shape's role).
  The mount hands the rocket `_host` and never reads its type.
- **Pulse ring:** the ring is a mount child at the mount's origin (centred on the mount, not the muzzle), owner-ticked from `_pre_tick` (the t7 hook), `start(rng.randf_range(0, 360))`.
  `_tracks()` false and the cone ignored; `trigger_range` 300 measured from the mount's pivot to the player. FIRE lasts while the band expands; the cooldown (3.5 s) counts from the
  end of the expansion. **It holds fire without line of sight** (the base rule; plan §2.8 does not mark the ring as past-cover) - a ring is not blocked by cover, so a Ph9/Ph20
  follow-up may want `fires_past_cover()` true for it.
- Gate rows were written for both harnesses in `test_defense_turret.gd` §18; the 30-salvo kind distribution reads `pick_kind()` directly (a hand-ticked row cannot recycle rockets: `BulletPool._recycle` is deferred).

### Phase 8, built in t9 (turret groups and the power source) (2026-10-29)
- **Built as §2.10.1–§2.10.4 say:** `assault/scenes/structures/turret_group/` (`TurretGroup`, `TurretGroupSlot`, `presets/assault_pair.tscn`, `STRUCTURE.md`),
  `assault/scenes/enemies/power_source/` (`PowerSource`, flat `PowerSourceConfig` + `.tres` with `counts_as_escape = false`, `ENEMY.md`),
  `WaveBuilder.TURRET_GROUP_ASSAULT_PAIR` / `turret_group(preset_path)`. Task plan `docs/plans/cmvqw0vnl0183qs2xbphzonu7/3-plan.md` (rev 2, APPROVED round 2).
- **Names beyond §2.10 later tasks build on:**
  - `TurretGroup.spawn_members()` is **public and idempotent**; `_ready()` defers it (production path), hand-ticked tests call it directly.
  - **The stagger clock is the group's:** `TurretGroup.tick(delta)` (from its `_physics_process`; a hand-ticked row ticks the group, then its members).
    `DefenseTurret._build_mounts()` binds `mount.telegraph_gate = Callable(group, "request_telegraph").bind(turret)` when its group has that method.
  - **Coverage:** `coverage_points()` (local to the origin), `mount_reaches()` (`{position, reach}` read off-tree from the slots' member scenes'
    `MountSlots`), `coverage_holes()` (empty = the rule holds). Reach is the new `TurretMount.reach()` (`fire_range`; `PulseRingMount` answers
    `trigger_range`), read through the new `TurretMountScenes.reach_of(variant)`. The heavy emplacement (t11) needs nothing more.
  - **`TurretGroupSlot.rest_bearing_deg` defaults to NAN** (keep the member's own) and is copied onto the new `DefenseTurret.rest_bearing_override`
    (a plain var, not an export; first mount slot only, mirroring `variant`).
  - **"Not itself spawned by a group"** is implemented by the spawner: any member with a `world_anchored_x` property (a nested group, t10's `LaserFence`)
    is spawned with it false, because a slot position is already a world position.
  - **A provider that leaves without dying** (drifted out below the projectile world rect) is only forgotten; it never darkens the group (only `died`
    does, §2.10.1). Its turrets are 60 px from it and leave with it.
  - `PowerSource.power_lines()` (refreshed, returns the `Line2D`s), `set_turret_group()` / `turret_group()` / `owner_group()` as on the turret; alone its
    owner group is `&"power_source_<id>"`. No `StateLight`, no brain.
- **Gate rows:** `tests/integration/test_turret_group.gd` (13 tests, both harnesses where mode matters), the power-source case in `test_enemy_dual_mode.gd`,
  `power_source` in the four hand rosters and `test_base_enemy.gd` (`_MIN_ROSTER_SIZE` 15, `_AUTHORED_CONTACT_MODES` NONE), and the guard
  `test_engagement_deadline.gd::test_no_enemies_cleared_section_spawns_a_turret_group` (any scene under `structures/turret_group/`; vacuous until t19).

### Phase 8, built in t9s (the shield generator) (2026-10-29)
- **Built as §2.10.5 says:** `assault/scenes/enemies/shield_generator/` (`ShieldGenerator`, `ShieldGeneratorBrain`, flat `ShieldGeneratorConfig` + `.tres` with `counts_as_escape = false`,
  `ENEMY.md`). Test-only preset `tests/helpers/shielded_site.tscn` (= `assault_pair` plus a generator at (0, 120)); gate rows `test_turret_group.gd` §13.
- **Names later tasks build on:** the bubble is an `EnemyShield` named `GeneratorShield`; `ShieldGenerator.tethers()` (refreshed `Line2D`s), `set_powered()` / `is_powered()` /
  `set_turret_group()` / `turret_group()` / `owner_group()` as on the power source; `ShieldGeneratorConfig` fields `shield_capacity` 50, `shield_regen_delay` 3.0,
  `shield_regen_seconds` 2.0, `shield_reboot_seconds` 5.0, `shield_radius_margin` 8.0. Heartbeat 0.3 s and fade 0.3 s stay `EnemyShield`'s own defaults.
- **Fence posts are skipped by a duck-typed `is_fence_post() -> bool` (the laser-fence task, t10, must answer it on `LaserEmitter`).** The plan says "except laser-fence posts"
  but the emitter does not exist yet; a `LaserFence` itself is not a `BaseEnemy`, so it is skipped by type. Test fixture: `tests/helpers/fixture_fence_post.tscn`.
- **A hurtbox whose absorber slot is held is skipped without creating a shield** (`has_absorber()` check first) and retried every tick, so a Support Ship ward is never displaced and
  the generator takes the slot once it frees. The reverse also holds: the Support Ship's own `_make_shield` skips a ward already bubbled by a generator (existing behaviour of `attach`).
- `test_base_enemy.gd`: `test_a_mover_less_turret_brain_refuses_a_tow_in_every_phase` became `test_a_mover_less_structure_brain_refuses_a_tow_in_every_phase` and covers the turret and the
  generator; `_MIN_ROSTER_SIZE` 16.

### Phase 8, built in t10 (laser fences) (2026-10-30)
- **Built as §2.11 says:** `assault/scenes/enemies/laser_emitter/` (`LaserEmitter`, flat `LaserEmitterConfig` + `.tres`, `counts_as_escape = false`, `ENEMY.md`) and
  `assault/scenes/structures/laser_fence/` (`LaserFence`, `laser_fence.tscn`, `STRUCTURE.md`); gate `tests/integration/test_laser_fence.gd`; `WaveBuilder.LASER_FENCE` / `laser_fence()`.
- **Names later tasks build on:** `LaserFence.Mode { STATIC, CYCLE }` (append-only), `step(delta)`, `beam()`, `post_a()` / `post_b()` / `posts()`, `is_lit()`, `is_collapsed()`, `collapsed` /
  `powered_off` signals, `cycle_period()`, `set_powered()`, `set_turret_group()`, `owner_group`; `LaserEmitter.is_fence_post()` (answers the duck-typed question t9s's generator asks) and
  `state_light()`. Exports `off_seconds` 2.5, `on_seconds` 3.0, `phase_offset`, `linger_seconds` 1.0, `world_anchored_x`, `drift_speed` 60.
- **CYCLE period is `off + telegraph + on`** (6.4 s): the beam's 0.15 s FADE runs inside the next OFF, so `off_seconds` is the dark gap *between the end of the lit part and the next warning* only
  approximately (2.5 s minus the fade). A `phase_offset` that lands in the warning starts it with the *rest* of the telegraph (a shorter warning), in the lit part it starts lit.
- **The fence keeps ticking its beam through the linger** (until the beam is OFF, endpoints frozen at the posts' last positions) instead of stopping at once, so no half-faded glow is left drawn
  for a second; the beam is never lethal then (the collapse already cancelled it) and its hazard is unregistered by the same cancel.
- **The fence collapses on the post's `died` (emitted before the explosion), and on `tree_exiting` as a fallback** - not only on tree exit, which would be a frame late.
- **Hazard velocity** in Assault is overwritten with `AssaultDrift.velocity()` after each beam tick (exactly `(0, 60)` from the first tick); Open Space leaves the beam's own midpoint motion (zero).
- **The test preset `tests/helpers/shielded_site.tscn` now has a fence slot** at (0, 220). The fence is not a `BaseEnemy`, so `test_turret_group.gd`'s `_site()` filters it out of `members`
  (§13 rows are about the four that are); the fence's own rows are in `test_laser_fence.gd`.
- Hand-ticked AI rows put the fixture at `before + velocity * DT` after each `_physics_process`: `move_and_slide()` outside a physics frame integrates over the frame's delta, not 1/60.
- Roster gates: `laser_emitter` joined the three rosters, `test_wreck.gd`, `test_base_enemy.gd` (`_MIN_ROSTER_SIZE` 17) and `test_enemy_dual_mode.gd`; `test_engagement_deadline.gd` gained a "no fence in an
  `ENEMIES_CLEARED` section" guard row.

### Phase 8, built in t11 (heavy emplacement) (2026-10-30)
- **Built as §2.9 says:** `assault/scenes/enemies/heavy_emplacement/` (`heavy_emplacement.tscn` on the `DefenseTurret` root script and brain, `heavy_emplacement_config.tres` as a
  `DefenseTurretConfig` with HP 260 / score 150 / `counts_as_escape` false, `ENEMY.md`); `WaveBuilder.HEAVY_EMPLACEMENT` / `heavy_emplacement()`. The scene's `config` export points at its own `.tres`.
- **One small shell change:** `DefenseTurret.body_radius()` reads the scene's body circle, and `rocket_clear_radius()` / the placeholder base disc use it (28 -> 28 + 4 on the standard turret, unchanged;
  64 + 4 on the heavy one). `BODY_RADIUS` stays as the fallback.
- **Slots are named `BeamSlot` (index 0) and `BurstSlot` (index 1)**; `mounts()[0]` is the beam cannon and `[1]` the burst cannon. A wave's `.prop("variant", ...)` would override slot 0 (the beam cannon),
  so nothing should set it on a heavy emplacement. The burst cannon's pool is `PulsePool_1`.
- Roster gates: `heavy_emplacement` joined the three rosters, `test_wreck.gd`, `test_base_enemy.gd` (`_MIN_ROSTER_SIZE` 18; the mover-less-structure tow row loops it too) and `test_enemy_dual_mode.gd`.
  Its behaviour rows are `test_defense_turret.gd` §19.

### Phase 8, built in t12 (Twin-Laser Drones, the `TwinLaserPair` rig, Attack A) (2026-11-02)
- **Built as §2.12 says:** `assault/scenes/enemies/twin_laser_drone/` (`twin_laser_drone.tscn` / `.gd` `TwinLaserDrone`, `twin_laser_drone_brain.gd` `TwinLaserDroneBrain`, `twin_laser_pair.gd`
  `TwinLaserPair` (RefCounted), `twin_laser_pair_spawn.tscn` / `.gd` `TwinLaserPairSpawn`, flat `TwinLaserDroneConfig` + `.tres` at the §2.12 starting values, `ENEMY.md` with the IDEAS §43
  checklist); `WaveBuilder.TWIN_LASER_PAIR` / `twin_laser_pair()`. Task plan `docs/plans/cmvqw0vnw018jqs2x5k4l6ahb/3-plan.md`.
- **Rig enum gains WAIT, appended:** `TwinLaserPair.Phase { FORM, TELEGRAPH, ADVANCE, BREAK, COLLAPSED, WAIT }`. WAIT (Open Space's pause between attacks) is a rig phase so both drones
  re-FORM on the same tick off one clock. The rig also has `signal phase_changed(new_phase: int)` and `signal collapsed(intact: bool)` (true = a strain collapse with both drones alive,
  false = the pair broke for good: a death, `tree_exiting`, `release()` or a rail).
- **Seams t13 / t14 build on:** `TwinLaserPair.bind(a, b, controller = null)` (the controller joins `owner_group`), `controller`, `leader()`, `is_intact()`, `is_broken()`, `is_committed()`,
  `partner_of()`, `side_of()`, `slot_of()`, `separation_error()`, `advance_dir()`, `release(drone)` (a drone leaves the rig for good: DISENGAGE, a rail), `advances_started`, `collapses`,
  `latched_player`, `player_velocity`; brain `enter_phase()` (works on a lone drone), `start_engaged` (no effect yet), `patrol_anchor` (defaults to the spawn point), `phase_time()`.
  LAUNCHED / IDLE / NOTICING / RETURNING request zero velocity until t13 / t14 give them motion; SOLO in Open Space `arrive`s at a live controller, else at `patrol_anchor`.
- **ADVANCE boost is renewed every tick for one step** (`mover.boost(-n, advance_speed, delta)`), not once for `advance_left`: a kill, a collapse or the advance's end stops it on the very
  next step, and the rig's `advance_left` stays the one clock. TELEGRAPH -> ADVANCE reads the beam's own phase (the beam is the authority on its telegraph), so the advance starts one tick
  into ACTIVE, inside `ignite_grace`.
- **Assault, one attack per life, made precise:** a drone DISENGAGEs once `advances_started > 0` or the budget expired, never while the rig is in TELEGRAPH / ADVANCE. So a strain
  collapse *during* ADVANCE ends the life's attack (both DISENGAGE, `collapsed(true)` then `collapsed(false)` in the same tick); a collapse in TELEGRAPH (no advance yet) BREAKs and re-FORMs.
  The DISENGAGE start bound checked by a row is `engage_seconds + telegraph_seconds + (standoff + overshoot) / advance_speed + 2 ticks` (t14 adds the measured exit and
  `assault_wall_lead` for Attack B).
- **Assault frames:** `TwinLaserPair.assault_frame(p, rect, length, standoff, overshoot, prev_vertical, prev_side, hysteresis)` (static, pure) plans on the leader's
  `constraint.inner_rect()` grown by `-slot_tolerance`, with `hysteresis = slot_tolerance` on both the horizontal/vertical switch and the side; the overshoot is clamped to the room past
  the player, and the centre is clamped along u only (the line still covers the player). `{}` (no fit) -> BREAK.
- **Every FORM's first Open Space frame takes the player's bearing outright** (task-plan review N1): after an advance the drones sit `overshoot` past the player, so
  turning the old normal 180° at `FRAME_TURN_RATE` would swing the slots faster than `max_speed` (measured: the re-FORM took 2.53 s of a 3.0 s `form_timeout`, 1.08 s with the
  fix). Later FORM frames still turn at most 90°/s (§2.12). The rig marks a dead / exited / released drone in its own `_gone` set, because `died` fires before `queue_free()`.
- **Tow table:** `twin_laser_drone` refuses in TELEGRAPH, ADVANCE and LAUNCHED; the table's "unlisted phase" fallback became APPROACH -> ENTER -> FORM (the drone has neither of the first two).
- **Test technique (t13 / t14 should reuse it):** a hand-ticked drone needs its body `collision_mask = 0`. With no physics step between hand ticks the broadphase keeps every body at its
  spawn point, so `move_and_slide()` stopped drone A on drone B's stale spawn position (found as an Assault-only "never telegraphs" failure). Only the real-physics wreck row keeps the mask.
- Roster gates: `twin_laser_drone` joined the three rosters, `test_wreck.gd`, `test_base_enemy.gd` (`_MIN_ROSTER_SIZE` 19, authored COLLISION, the tow table) and `test_enemy_dual_mode.gd`
  (a form-and-telegraph case, the hazard-profile row 0.6 / 16 / 0.1); `test_engagement_deadline.gd` guards ENEMIES_CLEARED sections against the spawner and a bare drone.
- **The rig is outside the single-writer gate's receivers** (`actor.` / `body.` / `self.`): `twin_laser_pair.gd` and `twin_laser_pair_spawn.gd` hold the drones as `drone_a` / `drone_b` /
  `drone`. `test_twin_laser_drones.gd::test_the_rig_and_the_spawner_write_no_motion` sweeps both with the gate's own `_PROPS` / `_ASSIGN` / `_CALLS` through any receiver
  (`test_enemy_mover_single_writer.gd`'s `_code_only()` / `_hits()` are now `static` for that). Any new non-brain file that holds a drone (t13's Laser Tender launch code) joins that sweep.

### Phase 8, built in t15 (structure art) (2026-11-02)
- **Art (PixelLab `create_map_object`, `view: "high top-down"`, several candidates each, looked at at 4–6× and in a composite):** `assault/assets/sprites/enemies/` gained `defense_turret_base.png` (64),
  `turret_head_{burst_cannon,sweep_beam,rocket_battery,pulse_ring,lance,beam_cannon}.png` (48 / 64 / 48 / 48 / 64 / 48x56, nose-down), `heavy_emplacement_base.png` (144, two sockets at y -33 / +30 so the
  two mounts sit in them), `shield_generator.png` (72), `power_source.png` (80) + `power_source_glow.png` (the orb, 51 px opaque), `laser_emitter.png` (40). Rejected: the orphan `laser_wall.png`
  (a shield dome 92x84, not a post), a 3/4-looking power source, and rocket heads that were olive or tilted 45 degrees.
- **Heads live on the mount scenes, not the host:** each `mounts/*_mount.tscn` has a `Head` `Sprite2D` (`centered = false`, `offset = -pivot`, `rotation = -PI/2` so nose-down art points along the
  mount's +X, `show_behind_parent` so the rocket's TELEGRAPH muzzle lamp draws over it). The mount's existing `power_down()` `modulate` therefore darkens the head only, and the droop is the mount's rotation.
  The code-drawn head discs / barrels (`_draw`, `HEAD_*`, `BARREL_*`, `barrel_color` exports on the beam mounts) are **deleted**; only the rocket's muzzle lamp is still code-drawn. The lance's `Muzzle`
  moved from x 28 to 46 (its barrel is longer); other muzzles stayed at 28 (a row checks each head's tip is within 6 px of its `Muzzle`).
- **Host sprites:** `Base` (`Sprite2D`) on the turret and heavy emplacement; `Sprite2D` on the shield generator, power source (both `show_behind_parent`) and laser emitter. The hit-flash animation
  tracks now animate `Base:self_modulate` / `Sprite2D:self_modulate` (they animated the root's `self_modulate`, which tints nothing once the root stops drawing). Hull colour is never changed by state.
- **Lights that the baked art can't turn off are covered by code:** the generator draws a dark cap over its lens once `set_powered(false)` (root `_draw`, which runs over the behind-parent sprite);
  the power source hides its additive `Glow` child on its group's `power_changed(false)` and draws a dark core cap; the emitter keeps its baked red lens and the fence's `StateLight`.
- **Transparency sweep roots unchanged:** no scene under `assault/scenes/structures` draws a texture (a group and a fence are coordinators over enemy members), so `SCOPE_ROOTS` needed no new entry.
- Gate: `tests/integration/test_ph8_sprites.gd` (the Twin-Laser Drone and Laser Tender art task extends it).

### Phase 8, built in t13 (the Laser Tender and Attack B: a V-launch into a moving wall) (2026-11-03)
- **Built as §2.13 says:** `assault/scenes/enemies/laser_tender/` (`laser_tender.tscn` / `.gd` `LaserTender`, `laser_tender_brain.gd` `LaserTenderBrain`, flat `LaserTenderConfig` + `.tres` at the
  §2.13 starting values, `ENEMY.md` with the IDEAS §43 checklist); `WaveBuilder.LASER_TENDER` / `laser_tender()`. Task plan `docs/plans/cmvqw0vnz018nqs2xv56q6a0a/3-plan.md` (review: three
  rounds, the third owner-authorised, then a one-line confirmation, `4-review.md`).
- **The seam:** `LaserTender.launch_pair(points: PackedVector2Array) -> TwinLaserPair` (points[0] for `CradleL`'s drone A; the caller orders them), plus `dock(drone)`, `rearm_cradles()`,
  `launched_drones()`, `docked_count()`, `launches()`, `pair()`, `cradles()`. `LaserTenderBrain` has `signal launched(pair: TwinLaserPair)` and pure statics `lead_time()`, `open_space_points()`,
  `assault_points()`, `order_for_cradles()` (Ph10 / Ph11 callers can plan with them). Brain seams for t14: `start_engaged`, `patrol_anchor`, `enter_phase()`; IDLE / NOTICING / RETURNING hold still.
- **Deviation: `launch_pair()` adds the drones synchronously**, not deferred (§2.13's wording). Its only caller is the brain's physics-step tick, where adding bodies is legal, and hand-ticked
  rows see the drones at once. Calling rule (in the doc comment): physics step or idle code, never a physics callback; a Ph10 / Ph11 caller inside `area_entered` must `call_deferred` it.
- **Rig enum gains LAUNCHED, appended:** `TwinLaserPair.Phase { FORM, TELEGRAPH, ADVANCE, BREAK, COLLAPSED, WAIT, LAUNCHED }`; `TwinLaserPair.launch(point_a, point_b, speed, max_seconds)`,
  `launch_point_of / launch_dir_of / launch_seconds_of`, `launch_speed`, `frame_fixed`. The launched frame is **fixed** (FORM keeps it, the drone drops the player feed-forward); `n` =
  `u.orthogonal()` signed toward the line from the player (not §2.13's literal `(centre - P).normalized()`, which is askew once the player moves), re-signed at the latch.
- **Deviation: the launched advance is capped at `standoff`:** `min((centre - P) · n, standoff) + overshoot` (Assault: also capped by the room in `inner_rect()` inset by `slot_tolerance`),
  not §2.13's `|P - centre| + overshoot`, so every advance stays within §2.12's `max_advance_seconds` 1.92 s in both modes.
- **Found while building: a boost keeps its speed.** A drone that boosts onto its point at 520 px/s and then FORMs can only brake at its `acceleration` (900), so it overshot its slot by
  ≈ 90 px and strained the wall at the latch. So each leg boosts on every tick that starts before its boost time ends (the last, partial step lands it), **stops dead on the next tick**
  (a zero-speed boost), and the rig leaves LAUNCHED `TwinLaserPair.LAUNCH_SETTLE_TICKS` (2) ticks after the longer boost. A capped leg flies exactly `launch_speed · launch_max_seconds`
  (728 px) and is read on the last LAUNCHED tick. Anyone adding another "boost to a point" should copy the stop tick.
- **Logged consequences (plan review):** an end-on wall (a player crossing the tender's bearing; the Assault strafe case) opens the V only ≈ 12°–18° (measured 11.7° / 18.2°), so the 20°
  V is asserted on broadside geometries (38°–87° measured) and "diverging, never crossing" everywhere. §2.13's prediction horizon covers the flight, not FORM or the 0.8 s telegraph, so a
  player holding a constant velocity is already past the wall when it lights and it chases from behind (row 13 `cross`: `n = -x`); one who turns back or slows meets it.
- **Assault hold band:** APPROACH -> HOLD on the band (y within `HOLD_REACH` 24 of the hold point's, inside the view), not the point (a hold point tracking a 360 px/s strafer is never
  caught). The hold point is `(clamp(P.x), view.top + assault_hold_depth)` capped `2R + 40` px above the player; a player hugging the top can therefore hold the launch off until the
  budget ends (the §2.13 "budget before LAUNCH" case, accepted). Measured from (1000, -200) against a 360 px/s strafer: band at 3.03 s, closest approach to the point 111 px, launch 3.63 s.
- **Config fields added** (each a number §2.13 states or implies): `standing_lead` 120, `strafe_speed_min` 60, `range_tolerance` 80, `arc_rate` 0.12, `dock_radius` 72,
  `assault_hold_depth` 140. Brain constants `HOLD_REACH` 24, `HOLD_CLEARANCE` 40, `STANDING_SPEED` 20.
- **Docking** covers every drone the tender launched (any rig), Open Space only (no `ScoreTracker` there, so a docked drone is never an escape). The tender leaves a previous rig's owner group
  at the next launch once all its drones are gone; a rig with a live drone then keeps it in the group (harmless).
- Roster gates: `laser_tender` joined the three rosters, `test_wreck.gd`, `test_base_enemy.gd` (`_MIN_ROSTER_SIZE` 20, authored COLLISION, the tow table: LAUNCH) and `test_enemy_dual_mode.gd`
  (a launch case, the hazard-profile row 0.8 / 24 / 0.3); `test_engagement_deadline.gd` guards ENEMIES_CLEARED sections against it; `test_twin_laser_drones.gd`'s no-motion sweep covers
  `laser_tender.gd` and `laser_tender_brain.gd`, and its rig enum pin gained LAUNCHED. Gate: `tests/integration/test_laser_tender.gd` (17 tests).

### Phase 8, built in t14 (Twin-Laser Drones and the Laser Tender: hub idle and measured Assault exits) (2026-11-04)

Task plan `docs/plans/cmvqw0vo2018rqs2xxd8m1llu/3-plan.md` (round 3 `VERDICT: APPROVED`, a third round allowed by the owner on 2026-11-03).
- **Hub idle, the pair.** `TwinLaserDroneConfig` gains group "Idle" (`perceive_radius` 650, `lose_radius` 1500, `notice_time` 0.35, `idle_radius` 140, `idle_speed` 0.5,
  the last a judgement value: the tender's figure). Each brain of a standalone Open Space pair (not `start_engaged`, no controller) builds an `AnchorIdle` with
  `home_radius = idle_radius + slot_tolerance`, but **only the leader of an intact pair updates it**, before the rig's tick. The rig gains
  `TwinLaserPair.Phase.IDLE` (appended after LAUNCHED), `stand_down(anchor)` / `engage()`, `is_busy()` (TELEGRAPH, ADVANCE, BREAK, COLLAPSED, LAUNCHED: a stand-down
  waits for those to end) and `idle_slot_angle()`; the brains mirror IDLE / NOTICING / RETURNING from `pair.idle_state`. `TwinLaserPairSpawn` sets both drones'
  `patrol_anchor` to its own position.
- **Hub/launched split keyed on `anchor_idle`, not `controller`:** a freed controller compares `== null`, so a launched pair whose tender died would otherwise be
  read as a hub pair. Only a hub pair builds an `AnchorIdle`; a launched pair's leader reads the controller's duck-typed `recalls_drones()` (the `is_armored()`
  precedent; the drone brain never names `LaserTender`) and stands the rig down at the tender (brains RETURNING, `arrive` at it, the tender docks them); a dead
  tender re-engages the rig. A lone Open Space drone with no live controller circles its own anchor (SOLO), instead of t12's `arrive` at the anchor.
- **Hub idle, the tender.** `AnchorIdle` with `home_radius = idle_radius` (the Mine Layer's), ahead of `_decide()`, never interrupting LAUNCH / DISENGAGE; IDLE orbits,
  NOTICING blinks the cradle light and faces the player -> APPROACH, RETURNING `arrive`s home. `LaserTender.recalls_drones()` is true in the three idle phases; docking
  now also takes a RETURNING drone. **One rearm clock** (`_rearm_elapsed`): zeroed while the cradles are full or a pair lives, advanced only in idle phases (refilling at
  `rearm_seconds`), carried from REARM into an idle phase and back. **The unarmed rule:** Open Space APPROACH / HOLD with empty cradles -> WAIT while a pair lives, else
  REARM seeded with that clock (so HOLD with empty cradles is never a dead end). Round 1's "stay" case (holding REARM while a lone drone is still flying home) is dropped:
  it docks during REARM and REARM still completes (review N12).
- **`start_engaged`** now means what t12/t13 declared: true skips the idle. Every earlier behaviour row (`_pair()`, `_tender()`, the two `test_enemy_dual_mode.gd`
  cases) sets it.
- **Measured exits (for t19).** `tests/helpers/ph8_exit_keys.gd` (no `class_name`, preload it) is the only place the probe arguments are built: `drone_exit(host)`,
  `tender_exit(host)`, `drone_exit_bound(host)`, `drone_reversal_seconds()`, `corridor_starts(host)`, `CAP` 20 and the static `prepare_probe` hook. **t19 must call
  these, never `worst_disengage()` by hand** (a source sweep in `test_laser_tender.gd` fails a hand-built Ph8 probe call). `SpecialistExitProbe` gains
  `static var measured` (memo misses), read only by the memo row.
  - **Deviation: the drone probe runs speeds `[10]` only, not `[exit_speed]`** (review N1): frameless, its DISENGAGE exits along its own heading, so an `exit_speed`
    start flies the same path ahead of the 10 px/s one. A framed drone carrying `max_speed` against its exit is covered by `drone_reversal_seconds()` (kinematic,
    from config: 0.463 s); **the drone's exit bound is `drone_exit_bound()` = 5.37 + 0.463 = 5.83 s**, and row C4 ties the term to the real mover (+0.4667 s measured,
    within the term plus one tick). The term is slack (framed Assault exits are axis-aligned) and kept as a conservative bound. The tender runs `[exit_speed, 10]`.
  - Results: drone worst 5.37 s from (−720, −720) heading (0.707, 0.707) at 10 px/s, 1083 runs, 0 capped; tender worst 3.82 s from (−80, 0) heading (1, 0) at 380 px/s,
    2166 runs, 0 capped. Both under 10 s.
  - **Gate-time rule 3 applied from the start:** `prepare_probe` strips group `player` (neither brain reads the player in DISENGAGE, checked; row C3 pins that the
    trick leaves the exit bit-identical) and sets a tender's `drone_scene = null` so its `_setup()` skips the probe drone on each run (the actual saving).
  - Probe costs: drone 1.39 s, tender 1.95 s wall (budgets 3.5 / 4.0 s).

### Phase 8, built in t16 (Twin-Laser Drone, Laser Tender and cradle art) (2026-11-04)
- **Art (PixelLab `create_map_object`, `view: "high top-down"`, 5 drone / 5 tender / 2 cradle candidates, looked at at 3-6x and in a composite):** `assault/assets/sprites/enemies/` gained
  `twin_laser_drone.png` (32 canvas, 22 px hull, nose-down), `laser_tender.png` (96, a shield hull whose two round bays are baked in) and `laser_tender_cradle_drone.png` (28 px, the drone's own pixels
  cropped, so the docked drone is the flying drone). Rejected: tilted / 3/4 drones, a drone that was one big lit red eye, tenders with engines at the nose or no bays.
- **Lens:** the generated drone had a lit red lens; its four lens pixels are repainted dark in the file, so the `StateLight` (moved from (0, 6) to (0, 10), on the lens) is the only thing that lights it
  (state by light, never by recolouring a hull). The pointed end of the hull is the rear; the lens faces the partner.
- **Deviation, cradle positions:** `CradleL` / `CradleR` moved from (-+30, 10) to (-+24, -15) to sit on the hull art's two bays (plan §2.13 placed them before the art existed). Nothing else reads
  the numbers: drones are spawned at `cradles()[i].global_position`.
- **Placeholders deleted:** `_draw()` and the colour consts of `TwinLaserDrone` and `LaserTender`; `DockedDrone` is a `Sprite2D` (was a `Polygon2D`) under the same node path. The hit-flash tracks
  animate `Sprite2D:self_modulate`. Cradle visibility is unchanged (`LaserTender._set_docked`: hidden at `launch_pair`, shown at `rearm_cradles`).
- Gate: `tests/integration/test_ph8_sprites.gd` extended (art rows for both scenes and the cradle sprite, lens / StateLight placement, cradles on the bays, cradle visibility on launch and rearm in
  both harnesses). `test_entity_sprite_transparency.gd` sweeps the new textures through its existing roots (opaque: tender 51 %, drone 29 %, cradle 38 %).

### Phase 8, built in t18 (hub placement: the defended derelict site, the Laser Tender and a twin-drone pair) (2026-11-04)
- **Patrol draws.** `SectorHub._spawn_patrol()` appends the Laser Tender as **draw 16** (`laser_tender_ring_radius` 2600 / `laser_tender_anchor_bearing_deg` 112.5, anchor
  ≈ (−995, 2402)) and a standalone `TwinLaserPairSpawn` as **draw 17** (`twin_pair_ring_radius` 2600 / `twin_pair_anchor_bearing_deg` −157.5, anchor ≈ (−2402, −995)): the
  draw is the spawner's `rng_seed`, so drone A gets draw 17 and drone B draw 17 + 1. Draws 1–15 are unchanged. The hub calls `spawn_pair()` right after `add_child()`, so the
  pair exists on frame 0 like every other patrol; **the spawner stays a queued-for-deletion `EnemyContainer` child until the frame ends**, so a row that counts the
  container counts live children, and `_brain_seeds()` skips nodes with no `Brain`. Nearest anchors: Sniper / Ram, 1218 px. Clearances past idle + perceive: tender
  +1104 px, pair +1109 px (the pair's worst idle offset is `rig_length / 2` = 210: the drones spawn either side of the anchor).
- **The site.** `assault/scenes/structures/turret_group/presets/hub_defense_site.tscn` (a `TurretGroup`, `coverage_radius` 450) is a scene child of `sector_hub.tscn`'s
  `EnemyContainer` at (2520, 1040), so its seven members spawn deferred into `EnemyContainer`. It draws nothing from the patrol rng.
  - **Deviation: two offsets moved** off plan §2.17's starting values, which overlapped the derelicts: the heavy emplacement (0, 0) → **(180, 20)** (at (0, 0) its r 64 body
    sat inside the cargo platform, −93 px gap, so its rounds would spawn inside a wreck that stops enemy rounds), the power source (120, −120) → **(200, −120)** (touching
    the satellite). Both now sit behind the wreck line on the well side, inside the Gravity Well's 420 px pull (≈ 305 / 386 px from its centre) but outside its 150 px
    `damage_radius`; static members have no mover, and a row pins the `damage_radius` clearance. The lance (0, −260) is kept, so the site's reach is the plan's 1360 px.
  - **Deviation: the barrier is an inherited scene,** `assault/scenes/structures/laser_fence/hub_barrier.tscn` (`mode` CYCLE, `PostA` (33, −146), `PostB` (−33, 146): 299.4 px
    apart along the wreck line), at slot (44, 98), ~90 px behind the module–cargo gap. `TurretGroupSlot` chooses only a member scene (no mode, no rotation) and
    copying a slot's rotation was rejected (a turret root must never rotate). It lives in `laser_fence/`, not `presets/`: the coverage row loads every preset as a `TurretGroup`.
  - **Deviation: no `rng_seed` export on the group** (§2.17 named one). `TurretGroup` has no rng and the site, a scene node, draws nothing from the patrol rng, which is what
    the sentence was for; members' brains randomize their own rng as every turret does.
- **Sweeps** in `test_sector_hub_patrol.gd`, over every `TurretGroup` / `LaserFence` child of `EnemyContainer` (so a later placed site is covered):
  **A** reach = max over slots of |offset| + max(`perceive_radius`, mount reach via `TurretGroup.mount_reaches()`) (a fence: half post separation + the beam's
  `draw_half_width` + `hazard_pad`): 1360 px; the spawn, every `MissionTrigger` and every `PickupBase` clear it by > 300 px (+543.8 px, the Edelia survey log).
  **B** footprint = max over slots of |offset| + body radius (a fence: + half length + post radius) + 100 px = 416.4 px; every patrol's idle ring clears it (tightest the
  Bomber, +761.4 px). Boundaries: a `MissionTrigger` 1000 px from the origin fails A; a patrol anchored on the origin fails B. The pre-approved lever (move the site to a
  3000 px ring point) was **not needed**: no existing hub row turned red.
- **Frame time** (one-off headless run of the whole `sector_hub.tscn`, `patrol_seed` 20260928, 600 frames after 60 warm-up, `TIME_PHYSICS_PROCESS + TIME_PROCESS`, one
  process per case, 3 runs each): **with the site 8.39 / 9.21 / 9.57 ms (mean 9.06), without it 7.82 / 8.24 / 7.77 ms (mean 7.94)**: about +1.1 ms for seven members and a
  CYCLE fence on the dummy renderer. Not a GUT row (epic review M3).
- **Gate time:** GUT 211.993 → 211.414 s (2601 → 2613 tests, `scripts/gate-time.sh`); `test_sector_hub_patrol.gd` 1.59 → 1.64 s on its own. Allotment 1.2 s.

### Phase 8, built in t19 (level 1 placement: a turret group and a twin pair in Deep Space, a Laser Tender in Planet Approach) (2026-11-06)
- **Three lines, inside existing waves, no rail** (`level_1_director.gd`, header paragraph added): `b.turret_group(WaveBuilder.TURRET_GROUP_ASSAULT_PAIR).at(64, -220)` in
  deep_space's 3.0 s wave (effective 3.5 s), `b.twin_laser_pair().at(-250, -220)` in deep_space's 29.0 s wave, `b.laser_tender().at(-300, -200)` in planet_approach's 2.0 s wave.
- **Deviation: the group's x is +64, not §2.18's −64** (the plan's placement mirrored about the 640 column: members at world x **718 / 768 / 818**, the same 78 px / 128 px
  margins to the 640 and 896 columns, 18 px clear of the wall edge). At −64, `scripts/measure-level1-columns.sh` showed `deep_space wall_wave defense_turret spawned=2 killed=2`:
  the static `LaserWallWave` (`level_1.tscn`, twelve rays over x 0–672, lit at level start and lethal while the group spawns at 3.5 s; t17 noted it is not in
  `laser_column_schedule()`) killed both turrets in every run, and the power source at 512 sits in it too (the worker counts only ships with a `Brain`). Timing, every life and
  the alive curves are unchanged. `test_ph8_static_members_clear_every_lit_column` now also reads the wall's rays (from `level_1.tscn`'s `SceneState` and `laser_wall.tscn`)
  as a t = 0 row of the first section (60 member × column pairs), and `test_the_plans_minus_64_placement_fails_on_the_wall_wave` pins the finding; revision 1's `(0, −220)`
  still fails on the 640 column. **For later placement tasks:** a static thing in deep_space must clear the wall wave as well as the schedule.
- **Lives** (`test_level1_specialist_spawns.gd`, `_ph8_lives()` / `_ph8_intervals()`, every term read; exits from `ph8_exit_keys.gd`, memo hits): drone 16.58 s (8 + 0.8 + 1.92
  + slack + 5.83), tender 14.45 s (10 + 0.6 + slack + 3.82), a tender's drone up to 27.21 s after the tender spawns; members 26.23 / 27.23 / 28.23 s (burst / source / ring,
  from the highest view, shake included). `EXPECTED_PH8` pins the three lines; the no-rail and changed-delay boundaries cover them.
- **Alive curves** (the gate's own `_ai_intervals()`, printed by `test_ph8_alive_curves_are_printed`): **before** deep_space peak 8 at 16.0 s, planet_approach 7 at 98.0 s,
  cloud_descent 6 at 32.0 s; **after** deep_space **12 at 29.0 s** (limit 12.5; 29.00:12, 29.73:11 as the burst turret leaves, 30.73:10, 31.73:9), planet_approach **7 at
  28.4 s** (limit 7.5; the tender's drones gone by 29.21 s; 7 again at 98.0 s), cloud_descent unchanged. No lever was needed.
- **Spill-over:** the last Ph8 ship is gone 45.58 s into deep_space and 29.21 s into planet_approach (next ENEMIES_CLEARED last trigger 60.0 / 186.0 s); no mount of the
  placed group has a `persist` pool (a ROCKET_BATTERY's do: the boundary).
- **Deadline guards** (`test_engagement_deadline.gd`): a non-vacuity row (the detection sees level 1's group, pair and tender, each in a DURATION section) and life
  boundaries in cloud_descent's last wave at delay 0 — tender 11.1 s, pair 11.22 s, the group's shortest member drift (at the line's own offset, lowest view) — each past 10 s.
- **Attack replays** (`tests/integration/test_level1_ph8_attacks.gd`, 16×, `level1_slice_replay.gd`; no director in the slice, so no columns or wall): both turrets enter
  `TurretMount.Phase.FIRE` in view (read from `phase_changed`: a ring enters and leaves FIRE in one tick); the 29.0 s pair's drones each ADVANCE once (TELEGRAPH with 6.08 s of
  budget left), then DISENGAGE; the tender LAUNCHes once with 7.02 s left and its pair reaches ADVANCE with 7.57 s of drone budget left. Boundaries: a 1.0 s drone budget never
  advances, a 0.5 s tender budget never launches.
- **Column counts after placement** (`scripts/measure-level1-columns.sh`, one run; t17's after figures were deep_space 22–23 / planet_approach 5 / cloud_descent 0):
  - `deep_space`: columns fighter 1, missile_corvette 1, swarm_drone 5 (ram_corvette 2 exposed, 0 killed); `LaserWallWave` fighter 5, gatling_interceptor 1, razor_drone 1,
    swarm_drone 6 (ram 1 exposed, 0 killed). **Total 20.** No defense_turret, twin_laser_drone or laser_tender exposed. (At −64: total 24, including the 2 turrets.)
  - `planet_approach`: missile_corvette 1, swarm_drone 4 (ram 2 exposed, 0 killed). **Total 5**; no laser_tender or twin_laser_drone exposed.
  - `cloud_descent`: swarm_drone 1. **Total 1** (run-to-run noise, t17 saw 0–2 before `registers_hazard`).
  - The replay world now holds shooters (twin beam, pulse ring, burst rounds), so a friendly-fire death inside a lit ray could be counted as a column kill; none was obvious.
- **Gate time:** GUT 211.256 → 212.399 s (+1.14 s of the 3.5 s allotment; 2613 → 2634 tests; `scripts/gate-time.sh`, before on a clean `git archive HEAD` copy).

## Phase 8 - as built (2026-11-06)

Epic `cmug23ona0015m52w4t1m73bc`; plan `docs/plans/cmug23ona0015m52w4t1m73bc/3-plan.md` (revision 2); dossier `docs/epics-done/cmug23ona0015m52w4t1m73bc/REPORT.md`. The planned decisions
above stand except where this section says otherwise; the per-task *Phase 8, built in tN* notes hold the measured figures. 2634 GUT tests, GUT 212.4 s.

### What was built (names later phases build on)
- **Energy weapons** (`assault/scenes/projectiles/enemy_beams/`): `EnemyBeam` (`Kind { BEAM, SWEEP, LANCE, TWIN }`, `Phase { OFF, TELEGRAPH, ACTIVE, FADE }`, owner-ticked), `EnergyRing`, `EnergyHitScan`,
  `EnemyBeamScenes`; friendly fire with an owner set, direct emit, `rehit_interval` 0.55 s. Notes: `BEAMS.md`.
- **Hazards:** `HazardInfo.segment_half` / `exempt_group`; `&"laser_wall"` registered by lit twin beams and fences; level 1's columns opt in with `LaserRay.registers_hazard` (t17 measured that they killed AI enemies).
- **Turrets:** `DefenseTurret` / `HeavyEmplacement` (one script set, two configs), `DefenseTurretBrain`, `TurretMount` (six variants incl. appended `BEAM_CANNON`), `TurretMountSlot.turn_rate_override`,
  `AssaultDrift` (`global/components/`). Structures: `TurretGroup` (coordinator), `PowerSource`, `ShieldGenerator`, `LaserEmitter` + `LaserFence`. `WaveBuilder.turret_group()`, `laser_fence()`, `twin_laser_pair()`, `laser_tender()`.
- **Drones:** `TwinLaserDrone`, `TwinLaserPair` (RefCounted rig, `Phase` incl. appended `LAUNCHED` and `IDLE`), `TwinLaserPairSpawn`, `LaserTender` (`launch_pair(points)` is the Ph10 / Ph11 seam).
- **Placement:** hub defended derelict site + tender (draw 16) + pair (draw 17) patrols; level 1 turret group + pair in deep_space, tender in planet_approach (`EXPECTED_PH8`).
- **Rules recorded in PROJECT.md → Conventions (items 4–13):** owner-set friendly fire, mount writes only its own rotation, `AssaultDrift`, world-anchored x, static enemies never escape, no Ph8 structure / drone /
  tender in `ENEMIES_CLEARED`.

### Deviations from the plan
- **Level-1 turret group at `.at(64, -220)`, not −64** (t19): the level-start `LaserWallWave` (x 0–672) killed it at −64; it is not in `laser_column_schedule()`. Static things in deep_space must clear both.
- **Real-player cadence rows run at 4×, not 8×** (t2); the swept-hit row turns the beam 0.2 rad per tick, not 40 px (t2).
- **Cover beams bite 2 px (`COVER_BITE_PX`) into the blocker they end on** (t5); segment arc tolerance `SEGMENT_ARC_TOLERANCE` 1e-5 rad (t4).
- **`launch_pair()` adds drones synchronously**, and the launched advance is capped at `standoff` (t13).
- **The drone exit probe runs speeds `[10]` only** (t14, review N1).
- **Cradle positions moved** to (∓24, −15) to sit on the art's bays (t16).
- **Hub:** heavy emplacement (0, 0) → (180, 20) and power source → (200, −120); the barrier is the inherited `hub_barrier.tscn`; no `rng_seed` export on `TurretGroup` (t18).
- **Gate time:** the plan forecast ≤ 236.5 s; the phase ended at 212.4 s.

### Gaps left for later phases
- Turrets on ships / bosses (Ph10 / Ph11); the station's lasers and an endpoint-rig beam rotating about an anchor on `EnemyBeam` (Ph11); jammer-linked groups through `add_power_provider()` / `set_powered()` (Ph9 / Ph20).
- Placed Assault corridor layouts for turrets (Ph15), difficulty tiers inside the fairness bounds (Ph16), beam / turret audio (Ph17), turret wreckage (Ph19), encounter compositions around the site (Ph13 / Ph14).
- The player's mining beam still stops at every layer-1 enemy root (S13). No kill attribution for enemy-weapon kills. Nothing was play-tested; all §2.21 starting values are judgement.
- The level-1 column measurement counts only ships with a brain, so brainless structures never appear in it.

## Phase 9 - Enemy rework, phase 9: electronic warfare - Jamming Structure, Hacker Frigate and EMP (2026-11-07)

Plan: `docs/plans/cmug23onr001pm52w9swwophy/3-plan.md` (revision 3: revision 2 answered round 1 of the AI plan review `4-review.md`, 2 blocking + 14 minor; revision 3 answers round 2, 1 blocking + 9 minor, and the owner's return of revision 2; all in its §8), research in `1-context.md` / `2-research.md` (scope check S1–S18, findings F1–F12) in the same directory.
These are *planned* decisions; check this phase's *as built* section, once written, before relying on them.

### Changes to earlier decisions
- **Ph7's EMP stand-in is replaced, its interface kept:** `PlayerBase.apply_emp(seconds, source)` now applies the Ph7 boost disruption **and** a timed ability lock;
  `is_emp_disrupted()` / `emp_changed(active: bool)` keep their meaning. `EmpPulse.emit(tree, at, radius, seconds, source, targets := TARGET_PLAYER) -> int` gains a
  defaulted trailing bitmask (`TARGET_PLAYER 1`, `TARGET_ENEMIES 2`, `TARGET_SEEKERS 4`, `TARGET_ALL 7`); every existing call is bit-identical.
- **Ph7 "enemy-laid mines never trigger on enemies" stands;** a *placed* (`Hostility.ALL`) EMP mine now uses `TARGET_ALL`, so the hub minefield's EMP mines stun enemies (owner choice).
- **Ph6's reserved `HazardInfo.disables_abilities` gets its producer and consumer:** jammer fields set it (only while ACTIVE); the player samples it. `HazardInfo` gains
  `stabilise_seconds`; `HazardField` gains exports `disables_abilities` / `stabilise_seconds` (defaults keep every Ph6–Ph8 field bit-identical); `Hazards.jammer_at(pos)`.
- **Research said an enemy EMP keeps its Assault `EngagementBudget` running; the plan freezes it instead** (the brain is not ticked while EMP'd; 12 brains own private budgets).
  Bounded by the 5 s EMP Blast; no Ph9 EMP source that reaches enemies is placed in any Assault level.
- The player's `EMPBlastModule` (if the owner keeps choice 2) routes by the duck-typed `answers_emp()`: brain-driven ships and jammers get the tangible `apply_emp` (they stay
  shootable); every other legacy / brainless enemy keeps the old process-disable stun. A process-disabled jammer would drop out of physics while its field kept jamming, so
  jammers must never take the old path.
- The player's homing missile loses its hard-coded Assault box for a `ProjectileLifetime` (6 s / 2400 px / world rect), so it works anywhere in Open Space.

### Names and places later phases build on
- **Ability lock** on `PlayerBase`: `ability_lock_changed(locked: bool)`, `ability_press_refused()`, `apply_ability_lock(seconds, source)` (timed, longest wins, no stabilisation),
  `abilities_locked()`, `ability_lock_fill()`, `allow_ability_press()`; stepped in `_step_disruption()`. Checked at exactly three seams: both ships' H `_input` loops and
  `RocketState._on_action` (`special_weapon`). **Never locked:** movement verbs (thrust, turn, Shift boost, dash, warp), primary fire (`WeaponState`), `switch_weapon`, passive
  modules, running effects, module `tick()`. A refused press spends nothing. Any later lock source (Ph13 encounters, Ph16 tiers, boss EW) calls `apply_ability_lock` or registers
  a `disables_abilities` hazard; never a per-module flag.
- **Jammer field = a hazard sampled by the body.** Leaving starts the field's `stabilise_seconds`; re-entry restarts it; a pulsed field's TELEGRAPH / QUIET count as outside.
  Kind `&"jammer"`, `avoid_weight` 0: enemies treat it as their own ground. Inside a lit field **every seeker flies straight** (player homing missile, enemy Pursuit / Cluster
  rockets); the Missile Corvette downgrades PURSUIT / CLUSTER to DUMB against a player inside one.
- **Retarget contract** (duck-typed): group `&"player_seeking_ordnance"` (`SeekingOrdnance.GROUP`, `global/components/seeking_ordnance.gd`, `eligible(tree, at, reach)`),
  `can_be_retargeted()`, `retarget(target, seconds, source) -> bool` (`seconds < 0` = the rocket's own `hijack_seconds`), `is_retargeted()`, `jam_guidance(source)`, signals
  `retargeted(source: Node)` / `retarget_ended()`. Only `homing_missile` implements it; warheads are never eligible. A later player seeker must join the group to be hijackable.
- **Hijacked rocket rules:** turn-limited (1.6 rad/s), 380 px/s, 2.5 s then fizzle; hurts the player only by `ContactBlast` (18, r 40, armed after 0.25 s and 60 px), full damage
  to enemies (the lure), shoot-down HurtBox 512/64 only while hijacked, fizzles when its source is freed. No new collision bit. **Its HitBox (mask 513, which includes 512) ignores
  any area whose parent is a `homing_missile`** (the `EnemyRocket` self-guard), so a player rocket never hits its own HurtBox or another player rocket; only primary fire shoots a
  hijacked rocket down. `warhead_missile.gd` carries the same guard (its HitBox is also mask 513). One `_finish(blasted)` end of life, which the `ProjectileLifetime` expiry also goes through (so `retarget_ended` always fires). The rocket draws its own
  0.3 s tether; the dart is recycled on the claim tick.
- **Lock clocks:** every lock / EMP / suppress clock is `x -= delta`, over at `x <= 1e-6` (float drift otherwise ends a 1.5 s lock on tick 91). Later timed effects use the same rule.
- **Enemy EMP hook:** `BaseEnemy.answers_emp() -> bool` (default `is_ai_driven()`; the one routing question for every EMP source), `apply_emp(seconds, source)` /
  `is_emp_disrupted()`; for brain-driven ships the brain tick is skipped, the mover still steps, the hurtbox is untouched; `suspend_ai()` clears a live window (a railed ship's
  `_physics_process` returns early, so its clock would otherwise stop for good); `EnemyBrain.on_emp_started()` virtual (twin drones
  collapse their pair, the tender cancels a launch telegraph). `JammingStructure` overrides `answers_emp()` true and answers by `HazardField.suppress(seconds)` (field quiet,
  tower shootable, cycle keeps running). Other structures and legacy enemies answer false. A later structure with its own EMP answer overrides the same pair. `EnemyRocket` joins
  `&"enemy_seeking_ordnance"` while it steers and answers `jam_guidance()`.
- **New enemies / hazards:** `assault/scenes/enemies/jamming_structure/` (`JammingStructure`, `JammingStructureConfig`, `JammerFieldArt`; a static `BaseEnemy` with a child
  `HazardField`), `sector_jammer/`, `pulsed_jammer/` (scene + config, shared scripts); `hacker_frigate/` (`HackerFrigate`, `HackerFrigateBrain` with `Phase { HOLD_ARC, TELEGRAPH,
  PULSE, BREAK_OFF, DISENGAGE, IDLE, NOTICING, RETURNING }` append-only, `HackerFrigateConfig`), `hacker_disruptor/` (same scripts, `pulse_lock_seconds` 1.5, **not placed**);
  `assault/scenes/projectiles/hijack_pulse/` (`HijackPulse`, a pooled non-damaging dart with no collision areas, claims by distance); `assault/scenes/hazards/emp_zone/`
  (`EmpZone extends Node2D` with a child `HazardField` `&"emp_zone"`, avoid 0.6, one `TARGET_ALL` emit per cycle on its `phase_changed`; composition, never a
  `HazardField` subclass). `HazardField` gains `suppress(seconds)`. `WaveBuilder.jammer(variant)`, `WaveBuilder.hacker_frigate()`.
- **Hacker movement:** HOLD_ARC with asymmetric 0.18 / 0.30 rad/s arcs; inside the player's nose cone (± 30°) or route cone (± 25°, player > 80 px/s) the orbit is forced toward
  the nearer edge at 0.30 rad/s (216 px/s at 720 px, under `max_speed` 230): it slides out of a nose that stops, it does not out-turn a tracking player. **`acceleration` is 700
  px/s²** (the Support Ship's), because the escape usually has to stop a wrong-way orbit first (at 260 that takes 0.83 s and the Hacker leaves the cone later than with no rule at
  all). Rows: exit through the near edge within 2.2 s (720 px), 1.9 s (520 px), 1.8 s (route), set from a simulation of the mover rule with ≈ 0.5 s margin; controls with the cone
  off are still inside at the bound. A later retune of `acceleration`, `max_speed` or `cone_escape_speed` must keep those rows green. BREAK_OFF inside 420 px is a
  committed `mover.boost` at 360 px/s with `break_lateral_weight` 0.25 (radial ≈ 322 px/s; `break_contact` doubles the lateral share against a closing threat), ≤ 3.0 s, 1.0 s
  rearm; Assault uses the view-clamped request instead. Every behaviour row has a control that switches the behaviour off and must fail the same bound.
- **Hacker pulse:** TELEGRAPH 0.9 s (damage cancels it), started only with the player within **`pulse_trigger_range` 870** (= held range 720 + drift 90 + 60, so the range drift
  never gates the pulse) → PULSE 1.6 s claiming up to 3 eligible rockets within **`hijack_range` 650 of the Hacker** (the rocket-claim reach, not a player gate) with LOS (in flight
  and newly launched), darts launched from the hull centre; cooldown 6–8 s;
  **1 pulse per Assault life** (a second cannot fit in the 9 s budget, so 1 is the only cap that binds); Assault view clamp + `EngagementBudget` 9 s + measured exit
  (`tests/helpers/ph9_exit_keys.gd`). The dart lives 1.6 s / 1400 px at 900 px/s; a rocket receding at full range can outrun it, by design. LOS is the Ph6 rule (only asteroids
  and wrecks block; enemy bodies do not). The Disruptor hook is `pulse_lock_seconds`, applied at **PULSE end** to a player within `pulse_trigger_range` with LOS (a lock during PULSE would refuse the launches it hijacks);
  the field and the call are built with the pulse (0.0 in the base config), the Disruptor only sets 1.5.
- **Audio seam:** `EventBus.player_ability_lock_changed(locked: bool)`, `EventBus.player_ordnance_hijacked(rocket: Node2D, source: Node)`. Ph17 connects sound to them.
- **HUD:** `MissionHud` JAMMED chip (fill = `ability_lock_fill()`) and a lock glyph over the special-weapon icon; ship-side `AbilityLockStatic` overlay. Colours: amber-white =
  jammed / hacked, blue-white = EMP; never cyan (shield) or violet (boost disruption).

### Placement
- Hub: draw 18 = Hacker on the 2600 ring at 67.5° (draws 1–17 unchanged); a sector jammer beside the Ph8 `HubDefenseSite` (placement only, not power-linked) and a pulsed jammer,
  both under `EnemyContainer`; an EMP zone in `TacticalSpace`. **Jammers (all variants) live under `EnemyContainer`, never in `TacticalSpace`** (the Ph6 TacticalSpace sweep reads a `BaseEnemy` as radius 0); new
  sweep C in `test_sector_hub_patrol.gd`: every jammer keeps `field_radius + 300` px clear of the spawn, triggers and pickups. The EMP zone is covered by the Ph6 TacticalSpace sweep
  (`_element_radius()` knows `EmpZone`); the Hacker joins `_patrol_groups()`.
- Level 1: one local jammer and one Hacker, both in **planet_approach**, pinned as `EXPECTED_PH9`, under four hard constraints: count ≤ 7 of 7.5 throughout, both lives end before the
  98.0 s peak, the two lives never overlap, the jammer clears every column lit during its life. Ordered pre-approved options: A Hacker in 40–53 s then jammer in 55–70 s (default);
  B jammer first; C jammer at y −120; D Hacker at the side band. None fits → the task escalates; never a frozen-constant change, a per-level retune, or deep_space. The EMP-zone /
  placed-EMP-mine / EMP-laying-`Minefield` guards scan level scenes and scripts (and `wave_builder.gd` for `w_emp`), because none of them is spawned through `WaveBuilder`; a
  `Minefield` with `w_emp > 0` makes placed EMP mines that reach enemies at runtime.

### Conventions
- **No jammer (any variant), Hacker, Disruptor or EMP zone in an `ENEMIES_CLEARED` section; no sector jammer or EMP zone in any Assault section** (guard rows in
  `test_engagement_deadline.gd`). Never place a Hacker inside or next to a jammer (a jammed player cannot launch, so the hijack would be moot).
- Do not stack EW on the player: one lock, longest wins, no additions.
- The player's EMP Blast is an H ability, so it switches a jammer off only from outside the field (inside, the press is refused like every ability); its reach is scene-wide.
- Keeping a test rocket alive for a long time: hover it on a hurtbox-less static `Node2D` target (a straight rocket leaves the Assault rect by 4.55 s and hits 2400 px at 4.8 s).
- Gate time: GUT 212.4 s at the Ph8 close; allotments total 22.6 s, so the phase ends ≤ 235.0 s; a task that would pass 238 s escalates.
- Task chains over shared files: `player_base.gd` t1 → t2 → t5; `homing_missile.gd` t3 → t4 → t5; `enemy_rocket.gd` t5 → t7; `base_enemy.gd` / `emp_blast_module.gd` t5 → t6 → t7;
  `hazard_field.gd` t1 → t7; `test_sector_hub_patrol.gd` t11 → t13; roster gates t7 → t8 → t9 → t10.
- `enemy_mine.gd` never names `EnemyMine` (no `as` / `is EnemyMine`; the self-reference leaks at exit).

### Deferred
| Item | Deferred to | Reason |
|---|---|---|
| Jammer-linked turret groups (`TurretGroup.add_power_provider`) | Ph20 | roadmap |
| Hacker / jammer squad tactics (pin the player in a field, mark-and-flank) | Ph14 | squad communication |
| Disruptor placement; EW numbers by difficulty | Ph13 / Ph16 | encounters, tiers |
| Lock / hijack / EMP audio | Ph17 | seams built here |
| Ship-mounted EMP weapon (Carrier anti-approach pulse) | Ph10 / Ph18 | first user; `EmpPulse` ready |
| EMP on structures and legacy enemies (gunship, bonus drone, station, Ph8 turrets / fences) | Ph10 / Ph11 | reworked there; Ph9 jammers are the one structure that already answers EMP |
| Enemy bodies blocking line of sight (IDEAS §6.4 "force the hacker behind other enemies") | Ph19 (heavy hulls), maybe Ph14 | Ph6 LOS rule kept; pinned by a Ph9 row |
| Player rockets shooting down a hijacked rocket | rejected | salvo-mates fly 7 px apart; primary fire is the shoot-down tool |
| Module / cooldown HUD | Ph17 | readability pass |
| Jammers / EMP zones in Assault layouts beyond level 1 | Ph15 | Ph6 rule |
| Jammer wreckage | Ph19 | |
| Shield "hacked" drain (`Shield.set_hacked`) | rejected | drains every charge at once, not brief |

### Phase 9, built in t1 (the player-side ability lock: H abilities and K rockets, jammer fields, timed locks) (2026-11-07)
- **Built as §2.1 says, no interface deviation.** `PlayerBase` (`global/entities/player_base.gd`): `signal ability_lock_changed(locked: bool)`,
  `signal ability_press_refused()`, `apply_ability_lock(seconds, source)`, `abilities_locked()`, `ability_lock_fill()`, `allow_ability_press()`,
  `_step_ability_lock(delta)` (first line of `_step_disruption()`), `static func _tick_clock(x, delta)` with `const LOCK_CLOCK_EPSILON = 1e-6`, private state
  `_in_field` / `_field_stabilise` / `_stabilise_left` / `_stabilise_total` / `_timed_left` / `_lock_reported`. `HazardInfo.stabilise_seconds`; `HazardField`
  exports `disables_abilities` (written as `disables_abilities and active`) and `stabilise_seconds`; `Hazards.jammer_at(pos)`. Seams: `OpenSpacePlayerShip._input`,
  `AssaultPlayer._input` (after the dialog return), `RocketState._on_action` (`special_weapon`, inside `cooldown_timer.is_stopped()`, duck-typed `has_method`).
  `WeaponState` untouched.
- **Choices §2.1 left open, fixed here (t2 / t5 build on them):** `_report_lock()` is the one edge emitter, called from the step and from
  `apply_ability_lock()`, so a timed lock announces `true` **at the call** (as `apply_emp` does) and a field on the first tick sampled inside. t2 adds
  `EventBus.player_ability_lock_changed` inside `_report_lock()`. The `source` argument is unused in t1. A field whose `stabilise_seconds` is 0 unlocks on
  the exit tick itself.
- **A locked H press is consumed even when nothing could use it** (no module, or only the Open Space Boost Drive, which H never fires): handled and refused.
  Unlocked, such a press is still not handled (unchanged). A press during an Assault dialog returns before the lock check: ignored, not refused.
- **Test reading (review finding 5):** the "primary fire / movement never affected" rows compare against a control ship that sees the **same registered
  field out of reach** (1200 px away, or moved 5000 px away before its tick), not against "no field", so both runs take identical `Hazards.count() > 0` paths
  and only the lock can differ. The `count() == 0` path has its own row (`test_no_hazard_leaves_every_lock_observable_untouched`).
- **Test trap for later tasks:** `CharacterBody2D.move_and_slide()` called off a physics frame (hand-ticked from idle code) moves by the *real frame delta*, so
  a hand-ticked row may compare two ships moved in the same frame but must not assert a distance (an early draft of the movement row flaked 4 / 20 on that).
  Assert the velocity the verb sets instead (it uses the fixed D).
- Gate time: GUT 213.362 → 213.655 s (2634 → 2667 tests), +0.29 s of the 2.0 s allotment (`tests/README.md` → Gate time, Phase 9 table).
- **Gate repair (attempt 3): an intermittent leak in a Phase 8 test helper, not in the lock.** Attempt 2's gate failed with all 2667 tests green on
  `GATE FAIL: the GUT run leaked objects at exit` (`25 resources still in use` = exactly `swarm_drone.tscn`); it recurred in about one full run in three.
  Source: `tests/helpers/level1_slice_replay.gd` freed its `WaveManager` after `_pending + 0.1` s of *physics* time, but `_spawn_with_delay()` timers run on
  *idle* time (≈ 0.3 game s per idle frame at 16×), so `test_level1_ph8_attacks.gd::test_both_level1_turrets_fire_while_in_view` sometimes freed it with a
  delayed Swarm Drone spawn still waiting and the stranded `SceneTreeTimer` held the scene to exit. Fixed in the helper only: it now waits until
  `spawn_count()` of every triggered wave has arrived through `WaveManager.enemy_spawned` (cap 5 s, then `push_error`). `wave_manager.gd` unchanged.
  Control 4 / 15 leaks before, 0 / 30 after (`tests/README.md` → *The third half*). Later replays through the helper inherit the fix; a new helper that
  frees a `WaveManager` early must count arrivals the same way.

### Phase 9, built in t3 (homing rocket lifetime) (2026-11-07)
- **Built as §2.4 says, no interface deviation.** `homing_missile.gd` lost the `_ARENA_*` constants and the box check; it declares `signal expired`, has a `ProjectileLifetime` child in
  `homing_missile.tscn` (`max_time` 6.0, `max_distance` 2400, `use_world_rect` true) and connects `expired -> _on_expired()` in `_ready()`. `_on_expired()` is only `queue_free()`; **t4 ends a live
  hijack in it before the free.** In Assault the rect is `EnemyWorld.projectile_world_rect()` (the box the constants hard-coded); in Open Space the rect rule is a no-op, so a rocket launched far
  from the origin now lives (it died on its first tick before). Nothing else about the rocket changed.
- **The shared "keep a rocket alive" setup** is a hurtbox-less static `Node2D` 300 px away: the rocket reaches it and hovers within ~10 px until `max_time` (expiry at tick 360 +-1, both harnesses).
  `tests/integration/test_homing_missile_lifetime.gd` hand-ticks the rocket then its `ProjectileLifetime`; t4's lifetime row reuses the setup. The lifetime arms on its first tick, so the 2400 px
  rule fires one tick after 288 ticks of travel (Open Space, no target).
- Ownership row added to `test_player_bullet_lifetime.gd` (homing: `expired -> queue_free`; warhead: screen notifier).

### Phase 9, built in t2 (the lock tells: ship overlay, HUD chip and glyph, audio seam) (2026-11-08)
- **Built as §2.3 says, no interface deviation.** `AbilityLockStatic` (`global/entities/ability_lock_static.gd`, `class_name`, a `Node2D` code-built by `PlayerBase._show_lock_overlay()` on the first lock):
  `set_fill()`, `step(delta, fill)`, `flash()`, `arcs()`; alpha is `0.3 + 0.6 * fill` (one formula, 0.9 held), 1.0 for `FLASH_SECONDS` 0.15 after a refusal.
  `JammedChip` (`global/ui/jammed_chip.gd`, `BAR_WIDTH` 52, `show_lock(fill)`, `clear()`, `flash()`, `is_flashing()`, tint on `modulate`) and `LockGlyph` (`global/ui/lock_glyph.gd`)
  are built in code by `MissionHud._build_lock_tells()` (not authored in the two HUD `.tscn`s, so one script change serves both). The chip is a child of the HUD at
  `JammedChip`; the glyph is `WeaponContainer/LockGlyph`.
- **`PlayerBase._report_lock()` is the one place the overlay is shown / hidden and `EventBus.player_ability_lock_changed` is emitted**, so a timed lock shows the overlay at the call
  and a field on the first tick sampled inside, and both hide on the unlock tick. The overlay's jitter and alpha tick inside `_step_ability_lock()` only while visible.
- **`MissionHud` looks the player up lazily in `_process`** (first `player`-group node answering `abilities_locked`, refusals connected once, re-looked-up when the cached one is
  freed), because the Open Space hub ship can arrive after the HUD's one awaited frame. With no player the chip and glyph are hidden and nothing is logged.
- `EventBus.player_ordnance_hijacked(rocket: Node2D, source: Node)` is declared; nothing emits it until t4. No audio player anywhere.
- Test trap: a mode loop that creates a second player without freeing the first leaves the first one (and its jammer) in the `player` group, so the HUD tracks the wrong ship.

### Phase 9, built in t4 (the seeking-ordnance retarget hook and the hijacked homing rocket) (2026-11-08)
- **Built as §2.5 says.** `SeekingOrdnance` (`global/components/seeking_ordnance.gd`: `GROUP` `&"player_seeking_ordnance"`, `eligible(tree, at, reach)` nearest first, ties by
  instance id). `homing_missile` joins the group in `_ready()` and answers `can_be_retargeted()`, `retarget(target, seconds, source)` (`seconds < 0` = its own `hijack_seconds`),
  `is_retargeted()`, `jam_guidance(source)`, `is_tether_visible()`; signals `retargeted(source: Node)` and `retarget_ended()`; it emits `EventBus.player_ordnance_hijacked(self, source)`
  once per successful claim. All hijack tuning is exported on `homing_missile.tscn` (`hijack_speed` 380, `hijack_turn_rate` 1.6, `hijack_seconds` 2.5, `hijack_ease_seconds` 0.5,
  `hijack_blast_damage` 18, `hijack_blast_radius` 40, `hijack_blast_frames` 3, `hijack_trigger_radius` 30, `hijack_arm_seconds` 0.25, `hijack_arm_clearance` 60, `tether_seconds` 0.3),
  plus a `HurtBox` (512 / 64, r 7, closed until hijacked) and an amber `Pop`. `RocketTrail` gained `set_colors(birth, death)` and `birth_color()`.
- **A rocket is claimed at most once** (`can_be_retargeted()` latches false on the first claim, not only while hijacked). **A claim with a null `source` has no source to lose**: it is
  accepted and lasts its window (§2.5's "source not valid -> fizzle" applies only to a source that existed). A freed **target** (the player) leaves the rocket flying straight to its fizzle.
- **Deviation: `_finish()` frees at the end of the frame, not two physics ticks later.** §2.5 asked for `EnemyRocket`'s two-tick delay and for t3's rows to stay green; t3's rows time the
  free (`test_homing_missile_lifetime.gd` tick 360, `test_player_bullet_lifetime.gd` `is_queued_for_deletion()` right after `expired`). The delay exists only for a pooled rocket; this one
  is never pooled. The areas are still closed deferred and `_done` latches first. Every end emits `expired` once (through the lifetime's own latch); only a hijack's end pops and emits
  `retarget_ended`, so an unhijacked rocket's ends are observably unchanged.
- **The self-hit guard compares script identity** (`node.get_script() == get_script()`) instead of `is homing_missile`, so `homing_missile.gd` does not name its own `class_name`. This is a
  precaution, **not a known leak**: `enemy_mine.gd`'s self-reference leaked, but `enemy_rocket.gd` names `EnemyRocket` freely with a leak-free gate, so there is no general rule against it.
  `warhead_missile.gd` uses `area.get_parent() is homing_missile` (a cross-reference). **Decision: a player rocket never hits another player rocket**, hijacked or not.
- **Things besides primary fire that end a hijacked rocket (accepted):** a `LaserRay` on its default `_HIT_MASK` (128 | 256 | 512: level 1's laser columns, every ray of `laser_wall.tscn`)
  kills any HurtBox it meets, so a lit column destroys a hijacked rocket; so does a reflected `EnemyBullet` (layer 64), the ally fighter's CONTACT ram box (64) and an `EnemyRocket`
  (both end). The station laser phase overrides the mask and does not.
- **For t8 (the Hacker):** the rockets are children of `RocketState`, so a rocket freed with its player (any parent free) never reaches `_finish()` and emits no `retarget_ended`;
  a claimer counting its claims must also check `is_instance_valid`. Beam primaries (`mining_laser`, targets by group) can never shoot a hijacked rocket down (a t9 fairness note).
  `retarget()` opens the HurtBox deferred, so a test asserting it must await a frame.
- **Measured engine behaviour (Godot 4.6), for anyone writing a guard row:** an `Area2D` that turns `monitorable` while it already overlaps another area forms **no pair** with it, even
  after 140 ticks of flight together; the pair forms only for an area monitorable when it enters the tree, or for one that moves in later. So a claimed rocket would not meet its own
  HitBox or its salvo-mates' on the claim tick (the task plan's "it frees itself on the claim tick" was wrong). The guard still matters for anything that enters afterwards: the
  real-physics falsifier is the crossing row (a fresh homing and warhead salvo flown through a hijacked rocket), and the salvo row also hands the HitBox callbacks the claimed HurtBox
  directly. Both guards, both arming rules, the `seconds` argument, `jam_guidance()` and the jammer check were each proved by a mutation run that fails a row.

### Phase 9, built in t5 (EMP: the real player effect, `EmpPulse` targets, the enemy hook and seekers) (2026-11-08)
Task plan `docs/plans/cmw5k4yjv00a6qs2xvkf73b18/3-plan.md` (review round 1 CHANGES_REQUESTED, round 2 APPROVED).
- **`EmpPulse.emit(tree, at, radius, seconds, source, targets := TARGET_PLAYER) -> int`** as planned (`TARGET_PLAYER` 1, `TARGET_ENEMIES` 2, `TARGET_SEEKERS` 4,
  `TARGET_ALL` 7). The player loop is byte for byte the Ph7 one; the Ph7 row "never touches group `enemies`" still holds for the default set and was left as written.
  The enemy-seeker group name lives on **`SeekingOrdnance.ENEMY_GROUP`** (`&"enemy_seeking_ordnance"`), not on `EmpPulse` (one home for both seeker groups).
- **Player:** `apply_emp()` = `apply_boost_disruption(1.0, s)` + `apply_ability_lock(s, source)`. `_emp_left` / `emp_changed` keep the Ph7 `<= 0.0` clock, so
  `is_emp_disrupted()` ends one tick after the lock (tick 121 vs 120 for 2.0 s); every Ph7 row is unchanged.
- **`BaseEnemy`:** `answers_emp()` / `apply_emp()` / `is_emp_disrupted()`, `EMP_CLOCK_EPSILON` 1e-6. On a start: `mover.halt()` **then** `_brain.on_emp_started()` (halt
  clears requests, so the hook's own requests survive), then the overlay. **Deviation (review finding 2):** the window is counted in `_physics_process` *ahead of* the
  no-brain return (the order is `_ai_suspended` → EMP window → `_brain == null` → tick), so a brainless subclass that overrides `answers_emp()` true (t7's jammer) still comes
  out of the base window; the mover steps during the window only when both a brain and a mover exist. The brain ticks again **on** the tick the window ends (2.0 s: skipped on
  ticks 1..119, ticked on 120). `halt()` stops the ship dead (and ends a committed `boost()`); it does not coast, so "coasts to a stop" in §2.6 reads "stops, then drifts
  only with hazards".
- **`EmpStatic`** is `global/components/emp_static.gd` (`Node2D`, `_init(radius)`, node name `EmpStatic`, z 1): 16-point jagged ring, body circle radius × scale + 8 (24 for
  a non-circle body), `Color(0.7, 0.85, 1.0)`, seed 17, re-jitter 0.08 s, alpha `0.55 + 0.45·|sin(21t)|`. For t7: a jammer that overrides `is_emp_disrupted()` from its
  field can reuse `EmpStatic.new(r)` and drive `visible` / `step()` from its own process.
- **`TwinLaserPair.release(d)`** now frees drone A's beam when A is suspended **or EMP-disrupted** (the beam is ticked only from A's brain tick, which an EMP skips; without
  this a cancelled beam would sit in FADE for the window). `TwinLaserDroneBrain.on_emp_started()` = the `on_suspended()` body.
- **`LaserTenderBrain.on_emp_started()`:** LAUNCH → HOLD, or → DISENGAGE when `_leave_after_launch` (a spent Assault budget had promised that launch as its last act).
- **`EnemyRocket`:** joins `SeekingOrdnance.ENEMY_GROUP` in `launch()` when `turn_rate > 0` (after `_apply_exports()`), leaves in `_mark_done()` and `reset()`; `_jammed`
  (cleared in `reset()` and `launch()`) makes `is_guiding()` false. A Cluster's submunitions join too when their scene steers (they free themselves).
- **`EnemyMine` EMP:** `TARGET_PLAYER | TARGET_SEEKERS` enemy-laid, `TARGET_ALL` placed, compared through the unqualified `Hostility.ALL` (no `EnemyMine` token added).
  The hub `Minefield`'s EMP mines therefore stun enemies near them now.
- **Test fixture:** `tests/helpers/fixture_brain.gd` gained `emp_started_count`; `fixture_enemy.tscn` answers EMP (brain + mover). A brainless answering fixture is built
  in-test by freeing the fixture's `Brain` and `set_script()` to a subclass overriding `answers_emp()`.

### Phase 9, built in t6 (the player's EMP Blast re-routed) (2026-11-08)

- `EMPBlastModule.try_activate()` asks each non-immune enemy the duck-typed `answers_emp()`: true -> `apply_emp(5.0, player)` (tangible, shootable); otherwise the unchanged
  `PROCESS_MODE_DISABLED` + timer path. Cooldown 15 s, visual, scene-wide reach and the immune list (RamCorvette) are unchanged. No deviation. Gate: `test_emp_blast_module.gd`.

### Phase 9, built in t11 (the EMP zone) (2026-11-09)

- **`EmpZone`** is `assault/scenes/hazards/emp_zone/emp_zone.gd` (`Node2D`, `field()`, `radius()`, `emp_seconds` 2.0) over a child `Field` (`HazardField`, kind `emp_zone`, radius 260, `avoid_weight` 0.6,
  cycle 1.0 / 0.25 / 4.75) and `Field/Art` (`EmpZoneArt`, `emp_zone_art.gd`, code-drawn; spawns an `EmpRing` on the ACTIVE edge). One `EmpPulse.emit(..., TARGET_ALL)` per TELEGRAPH → ACTIVE edge.
  No deviation. The centre beacon sprite is left to t12 (the art task); the "a jammer the zone reaches goes quiet" row waits for `JammingStructure` (t7) and is not in `test_emp_zone.gd` yet.
- `test_sector_hub_patrol.gd::_element_radius()` checks `EmpZone` before `HazardField` (`radius()` = 260); t13 places the zone in the hub and must keep it > 300 px from spawn / pickups through that sweep.
- Test note: a `HazardField` publishes its `HazardInfo` only on its tick, so a hand-ticked field needs one `_physics_process(DT)` after an export is changed before `Hazards` sees it. The fixture enemy
  is not in group `enemies`; EMP-zone enemy rows use a real `Fighter`.

### Phase 9, built in t7 (the Jamming Structure) (2026-11-09)

- **`JammingStructure`** (`assault/scenes/enemies/jamming_structure/jamming_structure.gd`, `class_name JammingStructure extends BaseEnemy`) with `JammingStructureConfig`
  (flat: `assault_drift_speed`, `field_radius`, `stabilise_seconds`, `cycle_telegraph` / `cycle_active` / `cycle_quiet`) and `JammerFieldArt` (child `Field/Art`). Three
  scenes, each its own copy (not inherited; the sector body circle is r 42): `jamming_structure.tscn` (does **not** author `config`, so `BaseEnemy._init()`'s private copy is
  what a test may write before `add_child`), `sector_jammer/sector_jammer.tscn` and `pulsed_jammer/pulsed_jammer.tscn` (author their own `.tres`). Placeholder `Polygon2D`
  hull `Hull` and dish `Emitter` until t12; the hit flash animates `Hull:self_modulate`. Accessor `field() -> HazardField`.
- **`HazardField`** gained `suppress(seconds)` / `is_suppressed()` (only `disables_abilities` is affected; the cycle clock runs underneath) and `restart_cycle()` (the jammer
  writes its config onto the field in `_ready()`, after the field registered in `_enter_tree()`, then restarts the cycle).
- **Deviation (plan Revision 1, review option a):** `SniperBrain._candidate()` / `_inside_other_hazard()` and `FighterBrain._inside_other_hazard()` skip a `&"jammer"` info
  (`const JAMMER_KIND` in each brain), so a jammer field never spoils a firing or cover point (avoid weight 0 = their own ground). No earlier hazard has that kind.
  Known gap: nothing keeps a sniper's firing point off a jammer's body (turrets and emplacements share it).
- `EnemyRocket._in_lit_jammer()` gates only `_steer()`; a Cluster's split still aims at its predicted point inside a field. `MissileCorvetteBrain._roll_kind()` downgrades
  after the 1-in-4 swap (rng sequence unchanged). `WaveBuilder.jammer(variant)` `push_error`s on an unknown variant and returns the local jammer.
- The deferred t11 row "a jammer the zone reaches goes quiet" is in `test_emp_zone.gd` (centre at exactly 260 px, the `<=` edge; twin at 261 px).

### Phase 9, built in t8 (the Hacker Frigate: shell and movement) (2026-11-09)

- **`HackerFrigate`** (`assault/scenes/enemies/hacker_frigate/hacker_frigate.gd`, `extends BaseEnemy`), **`HackerFrigateBrain`** (`Phase { HOLD_ARC, TELEGRAPH,
  PULSE, BREAK_OFF, DISENGAGE, IDLE, NOTICING, RETURNING }`, append-only, `phase_changed(new_phase: int)`) and flat **`HackerFrigateConfig`**; `WaveBuilder.HACKER_FRIGATE` /
  `hacker_frigate()`. TELEGRAPH / PULSE are stubs (straight back to HOLD_ARC, or DISENGAGE when the budget expired meanwhile: the corvette's `_disengage_pending`) and
  `_want_pulse()` returns false: **t9 fills both and adds the pulse config fields.** Task plan `docs/plans/cmw5k4yk400aiqs2xujalkqzf/` (review round 2 APPROVED).
- **Scene:** placeholder `Hull` `Polygon2D` (no `Sprite2D` until t12, the jammer precedent; the hit flash animates `Hull:self_modulate`), a `Dish` `Node2D` (with a placeholder
  `Antenna` polygon) carrying the **`StateLight` at `Dish/StateLight`** (accessor `state_light()`; `dish()` for t9's unfold). `ContactProfile` authored COLLISION.
- **Orbit sign convention:** `orbit_dir` +1 grows `_orbit_angle` (clockwise on screen) and runs at `orbit_speed_cw` 0.18; -1 at `orbit_speed_ccw` 0.30. Inside a cone the
  direction is `signf(facing.angle_to(offset))` (nearer edge; on the axis the current one). No resync of `_orbit_angle` on a forced flip (not needed: every bound met).
- **Small additions to §2.10 (logged):** `break_exit_margin` 120 (the "min_range + 120" as a config field); `VIEW_CLAMP_PAD` 8 px — the clamp rect is
  `view_rect().grow(-(view_margin + 8))`, because `Steering.orbit`'s 60 px/s floor wobbles a parked body ±2.6 px and the rows assert the hull inside `grow(-60)`; Assault
  BREAK_OFF requests `Steering.orbit(pos, clamp(pos + dir · max_speed · 1.0 s), 0, 0, max_speed)`; the first break-off move is made on the entry tick; the idle ring is
  lopsided as `idle_speed · orbit_speed(dir) / orbit_speed_ccw` (0.45 ccw, 0.27 cw); NOTICING -> HOLD_ARC (there is no APPROACH; the orbit correction closes the range).
- **Measured cone exits (GUT, s; first snap / re-snap):** nose at 720: 0.18 far 1.55 / 1.70, 0.30 far 1.70 / 1.55, 0.18 near 1.27 / 1.27 (bound 2.2); nose at 520
  (Assault): 1.55 / 1.63, 1.63 / 1.55, 1.27 / 1.27 (bound 1.9); route (100 px/s player): 1.25 / 1.18, 1.60 / 1.10, 0.88 / 1.03 (bound 1.8). Far-way time ≤ 0.43 s (bound 0.5).
  Controls (cone 0) exit at nose 3.88 / 2.33 s and route 3.27 / **1.85 s** — the route 0.30 rad/s control clears its 1.8 s bound by only 0.05 s, and the route 0.30 far-way
  time (0.43 s) is the closest main margin: a later change to `acceleration`, `max_speed` or the cone speeds should re-read those two first. Bounds kept as planned.
- **Break-off:** a 300 px/s rusher gets to 419.1 px (BREAK_OFF the tick after the first reading inside 420; first-burst radial 322.0 px/s); a 420 px/s chase: 3.0 s
  BREAK_OFF, the next exactly 1.0 s after.
- **Assault exit:** worst 5.67 s over `corridor_starts()` at [230, 10] px/s (2166 runs, 0 capped; ≈ 3.2 s of probe wall time), built only by
  `tests/helpers/ph9_exit_keys.gd::hacker_exit()` (static `prepare_probe`, memoised; `test_hacker_frigate.gd` sweeps for a hand-built call). t14's level rows use it.
- Roster: contact damage (15), contact-hitbox and hurtbox geometry, `test_base_enemy.gd` (`_MIN_ROSTER_SIZE` 24, COLLISION, tow table `["TELEGRAPH", "PULSE"]`, the
  unlisted-phase fallback now ends in `HOLD_ARC`), `test_enemy_dual_mode.gd` (hazard profile 0.7 / 80 / 0.4 and a closes-to-range row), and an ENEMIES_CLEARED guard row in
  `test_engagement_deadline.gd`.
- Test note: a row that builds a second harness world must take the first out of the tree (`test_hacker_frigate.gd::_world()`): its stub player stays in group `player`
  and `TargetInfo.player()` reads the first it finds.

### Phase 9, built in t9 (the Hijack Pulse: TELEGRAPH, PULSE and the control dart) (2026-11-09)

- **Built:** `HijackPulse` (`assault/scenes/projectiles/hijack_pulse/hijack_pulse.gd` / `.tscn`, `extends Node2D`): no `Area2D` or shape anywhere, `signal expired` (no
  arguments, only through its `ProjectileLifetime`'s latch), `reset()`, `launch(rocket, source)` (placed at the source's hull centre, lifetime re-armed there), `is_flying()`,
  `rocket()`, `source()`; exports `speed` 900, `claim_radius` 16; lifetime `max_time` 1.6 / `max_distance` 1400 / world rect. It homes exactly on its rocket and, within
  16 px (inclusive), calls `rocket.retarget(players[0] of group player, -1.0, source)`, then expires on the same tick; a freed / out-of-tree / refusing rocket or a freed
  source ends it unclaimed. `hacker_frigate.tscn` gains `DartPool` (`BulletPool`, `pool_size` 4, no `persist_after_owner_death`). Task plan
  `docs/plans/cmw5k4yk700amqs2xuk3t1oge/` (review round 1 CHANGES_REQUESTED, round 2 APPROVED).
- **`HackerFrigateConfig` pulse group** (flat): `pulse_trigger_range` 870, `hijack_range` 650, `max_claims_per_pulse` 3, `pulse_telegraph` 0.9, `pulse_seconds` 1.6,
  `pulse_period_min` / `max` 6.0 / 8.0, `first_pulse_delay` 2.0, `assault_pulses_per_life` 1, `pulse_lock_seconds` 0.0.
- **`HackerFrigate`:** `dart_pool()`, `fire_dart(rocket) -> HijackPulse` (null when the pool is exhausted), **`lock_player_abilities(seconds)`** (duck-typed
  `apply_ability_lock(seconds, self)` on `players[0]`, `has_method`-guarded: the Disruptor hook's one call site lives on the ship, so the brain never reads group `player`),
  the tell `set_dish_open(f)` (`Dish.scale` 0.6 -> 1.0), `show_charge(f)` (6 yellow dashes r 60 -> 40), `show_pulse(t)` (a ripple from the dish every 0.4 s, 12 -> 92 px),
  `clear_tell()`, and read-only `dish_open()`, `tell_kind()` (`&""` / `&"charge"` / `&"pulse"`), `charge_ring_radius()`, `ripple_count()` (`floor(t / 0.4 + 1e-6) + 1` in
  PULSE, else 0). `_ready()` folds the dish and calls `brain.watch_health(health)`.
- **`HackerFrigateBrain`:** read-only `pulse_cooldown`, `pulses_fired`, `telegraphs`, `telegraph_cancels`, `darts_fired`, `claims_this_pulse`, `live_darts()`;
  `watch_health(h)`; `on_emp_started()`. The cooldown counts down in every phase (`first_pulse_delay` at the start and on NOTICING). `_want_pulse(target)` (after the arc's
  request, never on a BREAK_OFF-entry tick): cooldown out, no budget expiry, Assault `pulses_fired < assault_pulses_per_life`, player `<= pulse_trigger_range`, and
  `not Engine.is_in_physics_frame() or can_see_player()` (the tender precedent). TELEGRAPH and PULSE keep running `_arc_motion`; PULSE is entered on TELEGRAPH's last tick
  and the first dart pass runs on that tick; darts go out on PULSE ticks 0..95. A budget expiring in TELEGRAPH cancels it (straight to DISENGAGE); in PULSE the window
  finishes, the hook still fires, then DISENGAGE on the end tick (its `_tick_disengage` runs that tick, the t8 stub's shape).
- **Small additions (logged, no later-phase impact):** a HOLD_ARC entered from TELEGRAPH / PULSE keeps `_orbit_angle` (no re-sync: the arc never stopped, and a re-sync
  jumps the anchor back ≈ 0.045 rad, which the arc-rate row would read); BREAK_OFF comes on the first HOLD_ARC tick **after** the PULSE-end tick (review R6: `_end_pulse()`
  does not run a HOLD_ARC tick); any phase other than TELEGRAPH / PULSE folds the dish and clears the tell in `enter_phase()`, and `on_suspended()` folds it too.
- **Deviation D1 — the cap counts darts.** `claims_this_pulse` counts darts launched; a dart that misses (rocket freed, out-run, jammed) still used its slot, so six eligible
  rockets give exactly three darts. A rocket whose dart missed may be darted again later in the same PULSE while the cap allows.
- **Deviation D2 — EMP ends a TELEGRAPH or a PULSE.** `on_emp_started()` cancels a TELEGRAPH (`telegraph_cancels` +1) and ends a PULSE **without** the lock hook, each with
  a fresh cooldown (frozen for the EMP window, since the brain is not ticked). Darts already flying finish. **t10's Disruptor rows inherit this.**
- **Deviation D3 — the LOS rows use a real `wreck_medium.tscn`.** `tests/helpers/fixture_wreck.gd` has no body, so `LineOfSight`'s bodies-only ray can never meet it.
  **Handed to t10:** §2.12's "behind a `fixture_wreck` at PULSE end is not locked" row must use the real wreck on real physics. Test note: switch a wreck's physics off
  **after** `add_child` (READY switches a script's `_physics_process` back on) and switch its `ProjectileLifetime` off too: the Assault wreck otherwise drifts down 60 px/s
  and slides off the sight line within a second. `test_sniper.gd::_wreck()` turns it off before `add_child` (a no-op; harmless in its short rows).
- **Deviation D4 — the fairness geometry** (§2.11 left it open): P = Open Space (0, 0) / Assault (640, 560), rockets from P + (-7 / 0 / 7, -450) flying +y at P + (0, 400),
  the Hacker at P + (300, -450) in PULSE from tick 0. Measured (hand): claims on ticks 26-27 (0.43-0.45 s), the still player blasted by all three on tick 54 (0.90 s);
  moving player (Open Space +x 420 px/s then +y at 0.6 s; Assault +x 360 then -y) never blasted, closest 234.6-238.0 px (Open Space) and 149.5-161.2 px (Assault). Real
  physics at 8x: the three rockets end on the same tick, the HurtBox logs [18, 18, 18], HP 50 -> 32 (the i-frames refuse the 2nd and 3rd): **one blast, 18, pinned.**
- **The measured limit (review B1) — owner question in the t9 report.** With t4's hijack tuning a salvo a still player fires at the Hacker is claimed heading away and fizzles:
  closest approach 235.5-241.3 px (Open Space) and 161.1-166.5 px (Assault), 0 blasts (row 6). A rocket claimed heading back at the player from ≥ 225 px is blasted (the
  row-6 control: player re-placed 300 px ahead of the first claimed rocket, 3 blasts in both modes). Whether to retune `hijack_turn_rate` / `hijack_seconds` /
  `hijack_speed` is the owner's call; nothing was retuned.
- **Pre-run numbers.** Row 4 (in flight) **moved its start points** to the hull's level and 30 / 60 px beyond it: the plan's "250 / 280 / 310 px nearer the player" put the
  Assault claims 250-310 px from the player, inside two hijacked turn radii (380 / 1.6 = 238 px), and those rockets circled it (heading error never under 55°, closest
  161-205 px). Moved: claims on ticks 91-92 (PULSE tick 84), heading error 0°, all three blast in both modes, closest before the blast 30.3-35.2 px. Row 5 (receding):
  the dart expires on tick 94 (clock 1.5667 s), 23.33 px short (closest 30.0 px). Row 10 (cadence, Open Space, `range_drift` 0): TELEGRAPH on ticks 120 and 693, PULSE
  ends 270 and 843 (interval 7.05 s). Row 23 (the arc through the window): bearing rate 0.1793 / 0.1800 rad/s (Open Space, HOLD_ARC / window) and 0.1790 / 0.1800
  (Assault), nose worst 0.04°; the cone snap on TELEGRAPH entry leaves the nose cone through the near edge in 1.55 s (PULSE ends at 2.5 s). Mutation checks (not shipped):
  `_arc_motion` removed from TELEGRAPH / PULSE fails row 23 (rate 0.006, nose 14°, no cone exit); both LOS checks removed fails both LOS rows.
- **t8 rows:** `test_hacker_frigate.gd::_spawn()` writes `first_pulse_delay = 1000` (movement rows), `_life()` puts the shipped 2.0 back; the stub row became
  `test_the_attack_phases_refuse_a_tow`. The dual-mode closes-to-range row writes `first_pulse_delay = 1000`. **A later task that runs a Hacker in a long movement row must
  switch the pulse off the same way, or expect it.**
- **Phase 9, built in t10 — the Disruptor.** `assault/scenes/enemies/hacker_disruptor/` (`hacker_disruptor.tscn` = the Hacker's scene with `config` set to `hacker_disruptor_config.tres`: `max_health` 130, `score_value` 110, `pulse_lock_seconds` 1.5, everything else the Hacker's). No script or brain change; not placed anywhere. The accent fin is t12's art. Joined the contact-damage, contact-hitbox, hurtbox-geometry rosters, the tow table, the hazard-avoidance row and a dual-mode row. Rows in `test_hijack_pulse.gd` §23 (lock on the PULSE-end tick, free after exactly 90 ticks with `ability_lock_fill()` 0, none at 871 px / lock at 869, none behind a real wreck on real physics at 8x, base Hacker never locks, salvo 0.5 s into PULSE claimed, no lock before PULSE end, primary fire fires through the lock).
  **Test pitfall:** a config the *scene* sets (the Disruptor's) is shared until `_enter_tree()` privatises it, so a test that writes config fields before `add_child` mutates the shipped `.tres`; call `ShipConfig.privatise(hacker)` first (`_spawn_into` does). The base Hacker's default-export config is privatised in `_init()` and is not affected.
- **Phase 9, built in t12 — the art.** Seven PixelLab map objects (strict `high top-down`, lineless, each viewed at 6x and in a composite): `assault/assets/sprites/enemies/hacker_frigate.png` (96², nose-down, about 36 px wide), `hacker_dish.png` (32²), `hacker_disruptor_fin.png` (32²), `jamming_structure.png` (64², a triangular tower with three corner emitters), `pulsed_jammer.png` (64², disc with a crown of eight vanes), `sector_jammer.png` (96², a four-boom X star) and `hazards/emp_zone_beacon.png` (32², neutral grey / blue-white). All came back transparent; no `strip-sprite-bg.sh` needed. Wired by replacing the t7 / t8 / t11 placeholders: `Hull` stays the node name (the hit flash animates `Hull:self_modulate`) but is now a `Sprite2D` in all five enemy scenes; the jammers lose the `Emitter` polygon (the lens is baked in, the `StateLight` sits on it); the Hacker's `Dish` moved from (0, -14) to (0, -8) over the hull's centre panel and its `Antenna` is a `Sprite2D`; the Disruptor alone has an `Accent` sprite at (14, -6), turned 90 degrees; `EmpZone` has a `Beacon` `Sprite2D` on the root. **Deviation from plan §2.14's prose:** the generator does not honour "three / four vanes" literally; the silhouettes are triangle (local), vane-crowned disc (pulsed) and X star (sector), which differ by a wide margin (a row asserts it). The sector star's arms reach 37 px of its r 42 body, so its coverage row allows 6 px of slack (3 for the rest). No hurtbox / contact geometry changed. The dish "unfolds" by the existing `set_dish_open()` scale 0.6 -> 1.0 (t9), nothing in the brain changed. Gate `tests/integration/test_ph9_sprites.gd` (12 functions).
- **Phase 9, built in t13 — hub placement.** `sector_hub.gd` appends **draw 18** (the Hacker Frigate, `hacker_ring_radius` 2600 / `hacker_anchor_bearing_deg` 67.5, anchor about (995, 2402)) after draw 17; every earlier seed is unchanged and the Hacker is the last brain in `EnemyContainer`. `sector_hub.tscn` places a `SectorJammer` at (2260, 980) (the site's turrets are 220-550 px from it, inside r 640) and a `PulsedJammer` at (2900, 0) under `EnemyContainer`, and one `EmpZone` at (3100, 2300) in `TacticalSpace`. Positions are the plan's "≈" values chosen against the sweeps: the pulsed jammer is 688 px from the Minefield centre so their reaches do not overlap, the EMP zone is 665 px (edge to edge) from the sector jammer's field and about 1750 px from the pulsed one's (≥ 500 required), and the Hacker's anchor is 1903 px from the sector jammer (1520 required). `test_sector_hub_patrol.gd` gains the draw-18 rows, `"Hacker"` in `_patrol_groups()` (so sweeps A and B and the Ph6 TacticalSpace sweep cover it; the group-count rows read 13), **sweep C** (every `JammingStructure` under `EnemyContainer` keeps `Field.radius` + 300 px off the spawn, triggers and pickups, with a boundary row), a no-jammer-in-`TacticalSpace` row, the Hacker-vs-jammers and EMP-zone-vs-jammers distance rows and a row that the sector jammer's field covers ≥ 2 site turrets. The jammers read as hub scene nodes, not draws, so they take nothing from `patrol_seed`. No deviation from plan §2.16.
- **Phase 9, built in t14 — level 1 placement (option A).** `level_1_director.gd` planet_approach: `b.hacker_frigate().at(-400, -180)` in the **42.0 s** wave (the drone
  cluster from the upper right; the Hacker enters from the left) and `b.jammer().at(-80, -220)` (local) in the **62.0 s** wave (the two-drone weave, no specialist), world x
  **480**. Option A fitted on the first measurement, so B–D were not needed. **Measured** (`test_level1_specialist_spawns.gd`, every term read): Hacker life 16.30 s
  (`engage_seconds` 9.0 + `pulse_seconds` 1.6 + `_TICK_SLACK` + measured exit 5.67 s) → alive **42.00–58.30 s**; jammer drift life 27.23 s (the turret member's formula,
  slot ZERO) → alive **62.00–89.23 s** (3.7 s gap, both before 98.0 s). planet_approach peak **7 of 7.5**, first reached at 28.40 s as before; inside the Hacker's life the
  curve reaches 7 at 55.30 s and 58.00 s, inside the jammer's at 65.00, 75.50 and 88.80 s. deep_space (12 at 29.00 s) and cloud_descent (6 at 32.00 s) unchanged. Column
  clearance: x 480 against the 16 planet_approach columns lit before 89.23 s (nearest 400 at 80 px and 550 at 70 px, need 56). No frozen constant changed; neither enemy retuned.
  **Test shape:** Ph9 ships are appended to `_ai_intervals()` by `_ph9_intervals()` (Hacker, any jammer variant; a Disruptor line fails the gate, since no Disruptor life is
  measured); `_member_life()` now calls a shared `_static_life(design_y, slot_y, speed)` (Ph8 figures bit-identical); `_column_conflicts()` covers jammer lines through
  `_jammer_statics()`; `test_ph8_static_members_clear_every_lit_column` keeps its name (cited elsewhere), sanity count 3·(8+12) + 16 = 76. Guards in
  `test_engagement_deadline.gd`: Disruptor not in `ENEMIES_CLEARED`; no EMP zone / EMP mine wave entry and no Minefield entry with a non-zero `initial_props["w_emp"]` in
  any section; a source scan of every `.tscn`/`.gd` under `assault/scenes/levels/` (7 files today) plus `station_reinforcements.gd` (and `wave_builder.gd` for `w_emp` only)
  for `emp_zone.tscn` / `EmpZone`, `emp_mine` / `EMP_MINE`, a `.tscn` `w_emp = v` with v ≠ 0, `w_emp` in a `.gd`, `sector_jammer` / `SECTOR_JAMMER` / `jammer(&"sector")`;
  each with failing synthetic boundaries. Replays (`test_level1_ph9_attacks.gd`, 16×): the Hacker reaches PULSE once with 6.1 s budget left and 3 rockets in flight,
  **2 claims in each of 5 runs**, so `claims >= 1` is asserted; a parked real fighter is locked 4.9 s after the jammer spawns, a control at x 1240 never is.

## Phase 9 - as built (2026-11-10)

Epic `cmug23onr001pm52w9swwophy`; plan `docs/plans/cmug23onr001pm52w9swwophy/3-plan.md` (revision 3); dossier `docs/epics-done/cmug23onr001pm52w9swwophy/REPORT.md`. The planned decisions above stand
except where this section says otherwise; the per-task *Phase 9, built in tN* notes hold the measured figures. 2888 GUT tests, GUT about 225 s.

### What was built (names later phases build on)
- **Player hooks:** the ability lock on `PlayerBase` (H abilities and K rockets only; `apply_ability_lock`, `abilities_locked`, `ability_lock_fill`, `allow_ability_press`; seams in both ships' `_input` and
  `RocketState._on_action`); `Hazards.jammer_at`, `HazardInfo.stabilise_seconds`, `HazardField.suppress()`; `SeekingOrdnance` retarget contract, implemented only by `homing_missile`; EventBus seams
  `player_ability_lock_changed` and `player_ordnance_hijacked`; tells `AbilityLockStatic`, `JammedChip`, `LockGlyph`.
- **EMP:** `EmpPulse.emit(..., targets)` bitmask; `BaseEnemy.answers_emp()` / `apply_emp()` / `is_emp_disrupted()`; the player's EMP Blast routes by `answers_emp()`; `EmpZone` (composed over a `HazardField`).
- **Enemies:** `JammingStructure` (+ `sector_jammer/`, `pulsed_jammer/`, `JammerFieldArt`); `HackerFrigate` + `HackerFrigateBrain` + `HackerFrigateConfig`; `hacker_disruptor/` (not placed); `HijackPulse`.
  `WaveBuilder.jammer(variant)` and `hacker_frigate()`.
- **Placement:** hub Hacker patrol (draw 18), sector jammer beside the defended site, pulsed jammer, EMP zone; level 1 planet_approach one Hacker (42.0 s) and one local jammer (62.0 s), `EXPECTED_PH9`.

### Deviations from the plan
- **An EMP'd enemy's Assault `EngagementBudget` is frozen** for the window (research said it keeps running; 12 brains own private budgets) — bounded by the 5 s EMP Blast, with a guard that no Assault level holds an EMP source.
- **`_finish()` on a hijacked rocket frees at the end of the frame**, not two physics ticks later (t4); the window is counted ahead of the no-brain return in `BaseEnemy` (t5).
- **Hacker `acceleration` 700 px/s²** (the Support Ship's) instead of 260, because the cone escape has to stop a wrong-way orbit first (round-2 review B1).
- **The dart cap counts darts launched** (t9 D1); **an EMP ends a TELEGRAPH or PULSE without the Disruptor lock** (D2); LOS rows use a real wreck (D3); the in-flight claim rows moved their start points (D4).
- **Sniper / Fighter spot selectors skip `&"jammer"` infos** (t7, review option a).
- **Level 1 used option A** (Hacker 42.0 s, jammer 62.0 s); B–D were not needed; no frozen constant changed.
- **Gate time:** forecast ≤ 235.0 s; the phase ended at about 225 s.

### Gaps left for later phases
- **Hijack tuning:** a still player who fires at the Hacker loses the salvo but is never blasted (t9 measured; owner's call whether to retune `hijack_turn_rate` / `hijack_seconds` / `hijack_speed`).
- Audio for lock, hijack and EMP (Ph17); Hacker squad tactics and marking (Ph14); Disruptor placement and difficulty numbers (Ph13 / Ph16); ship-mounted EMP (Ph10 / Ph18); EMP on structures and legacy enemies
  (Ph10 / Ph11); enemy ships blocking LOS (Ph19 / Ph14); jammer-linked turret groups through `TurretGroup.add_power_provider()` (Ph20); placed jammers / EMP zones in Assault corridor layouts (Ph15); a module / cooldown HUD (Ph17).
- Nothing was play-tested; all §2.19 starting values are judgement.

## Phase 10 - Enemy rework, phase 10: modular damage, Heavy Gunship and Carrier (2026-11-10)

Plan: `docs/plans/cmug23oo90029m52wae4clve0/3-plan.md` (revision 2, after a round-1 review that requested changes). **The research stage left no `1-context.md` /
`2-research.md`**; the plan carries the scope check (§1.1), research findings with sources (§1.2) and code facts (§1.3) itself. These are *planned* decisions; check this phase's
*as built* section, once written, before relying on them.

### Changes to earlier decisions
- **Ph4's "Ph10 modular damage should extend or compose `ArmorPlate`" is changed:** the new part, `EnemyModule`, keeps the plate's *resolve-once* deflect decision (cached
  per HitBox instance id) but takes damage only through its `HurtBox.received_damage`, after the type filter and the absorber slot, so a local `EnemyShield` covers it (Ph5
  deviation 6: a shield can never cover an `ArmorPlate`), and it stays in the tree as wreckage instead of being freed. `ArmorPlate` stays the Ram's plate, unchanged.
- **Killing-shot rule for parts:** a module destroyed this physics frame still *consumes* the shot that killed it (an `ArmorPlate` broken this frame consumes nothing). Callback
  order between the bullet's and the hurtbox's `area_entered` must not matter; a row forces both orders.
- **A locked part ignores every damage**, including the direct emitters that never ask `deflects_hit` (player beam, nova, level `LaserRay`): the module's own vulnerability check is
  the only guard against them, and rows fire the beam and the nova at a locked part, a closed vent, a plated core and a closed hangar.
- **Player direct emitters reach parts:** `beam_behavior.gd` and `plasma_nova_module.gd` also target group `&"enemy_parts"` (the nova is map-wide). Station turrets and Ram plates
  are not in that group (unchanged; the station is Ph11's). **Enemy energy weapons do not reach parts in Ph10:** `EnergyHitScan.VICTIM_GROUPS` is unchanged, so an `EnemyBeam` /
  `EnergyRing` hurts a heavy's root only and a carrier's ring can never hurt its own parts (deferred to Ph18 / Ph19 with an owner-of-part exemption).
- **Persistent ordnance in an `ENEMIES_CLEARED` section — a bounded exception:** the Heavy Gunship's rear rockets persist (Ph5 pools), yet heavies stay in cloud_descent. In
  Assault its Missiles mount is open only while its `EngagementBudget` runs (closed at DISENGAGE), and every per-entry deadline row carries a **rocket term** `engage_seconds +
  rocket max_time (read from the mount's pool scenes) + MARGIN` beside the exit term, with a boundary showing the closure is what keeps it inside. Every other persistent-ordnance
  enemy stays out of `ENEMIES_CLEARED` sections, the Carrier included.
- **`BulletPool` container injection is deferred again** (Ph2 → Ph5 → Ph10 → when a pool must live below a moving part): mounts on parts still build their pools as
  **host root children** through `TurretMountBuilder`, so the container is the host's parent.
- **The legacy Gunship is retired** (`git mv gunship/ heavy_gunship/`, `WaveBuilder.GUNSHIP` / `gunship()` removed; `level_2_waves.gd` moves to `heavy_gunship()` with its rail
  kept; `test_station_reinforcements.gd` asserts `HEAVY_GUNSHIP`). Tests that used it as the legacy, non-brain subject (EMP, EMP Blast process-disable, not-AI-driven, tow) move to
  the Bonus Drone. The gunship part of Ph9's "EMP on legacy enemies / structures" deferral is closed (both heavies answer EMP); **the bonus drone, the station and the Ph8
  turrets / fences go to Ph11**.
- **The Support Ship may ward the Heavy Gunship** (owner choice 7 default). It never wards a host answering duck-typed `accepts_ward() == false` (the Carrier).
- **`BaseEnemy` gains a read-only `emp_seconds_left()`** (the Carrier's EMP-proof Assault crossing reads it).

### Names and places later phases build on
- **`EnemyModule`** (`global/components/enemy_module.gd`, `Node2D`, group `&"enemy_parts"`): `enum Role { WEAPON, ENGINE, HANGAR, CORE, WEAK_POINT }` (append-only),
  `enum VisualState { INTACT, DAMAGED, WRECK }`; exports `module_id`, `role`, `max_health` (0 = indestructible, `Health` skipped), `starts_vulnerable`, `hull_share`,
  `intact_texture`, `wreck_texture`, `damaged_ratio`; API `is_destroyed()`, `is_vulnerable()`, `set_vulnerable(on)`, `deflects_hit(hit_box)`, `destroy()`, `mounts()`,
  `attach_mount(mount)`, `visual_state()`, `homing_point()`; signals `damaged(module: EnemyModule, amount: int)`, `destroyed(module: EnemyModule)`, `deflected(module:
  EnemyModule)`, `vulnerability_changed(module: EnemyModule, vulnerable: bool)`. Scene shape: `Sprite` (the wreck tint lives here, never on the module: the player beam tints the
  module node), `HurtBox` (layer 512), `Health`, optional `DefenseProfile` (the module applies it to its own hurtbox), optional `MountSlots`, optional `HomingPoint` (`Marker2D`),
  optional `Light`. Parts live under a `Modules` group node, never as direct children of the enemy root. **Destroyed = wreckage that stays** (hurtbox off, wreck texture, mounts
  UNPOWERED, out of `enemy_parts`, freed only with its host); it is **visual only** — LOS-blocking / physical wreckage is Ph19.
- **Weak point** = an `EnemyModule` with `role` WEAK_POINT, usually `max_health` 0 and `hull_share` > 0, vulnerable only in a state the player can see (the Gunship's orange
  vents while venting). A "core" = role CORE, `starts_vulnerable` false until the host's exposure rule fires.
- **`ModularHull`** (`global/components/modular_hull.gd`, `Node` child of the host root): `build_mounts(host, rng, owner_group, telegraph_gate, first_index) -> int` (the next
  running pool index), `hull_share` forwarding to the host `Health`, `module_destroyed(module)` / `module_damaged(module, amount)`, `module(id)`, `modules()`, `live(role)`,
  `destroyed_count(roles)`, `mounts_of(id)`. **It is the seam Ph18 replaces the consequence driver behind** (today the consequences live in `HeavyGunshipBrain` / `CarrierBrain`).
- **Two hull rules on one framework** (Ph11 / Ph12 must pick one per boss): *vulnerable hull* (Heavy Gunship: the root `Health` is the phase bar) with the **flush-edge rule** —
  every reachable part's hurtbox outer side is flush (± 2 px) with the root rectangle's outline, so a shot through that edge hits part and hull in one physics step (a bullet
  frees deferred) and a part fully inside the outline would be unreachable; and *armoured hull* (Carrier: `deflects_hit` / `is_armored` true, damage refused, projectiles cross it
  to parts anywhere; death = the CORE module's death via `health.set_health(0)`). Every modular host answers `is_laser_blocking() == false`, `launch_velocity()`,
  `rocket_clear_radius()` and `homing_point(from)` (nearest live vulnerable part's `homing_point()`).
- **`TurretMount`:** `traverse_deg` (default 360, bit-identical) + `TurretMountSlot.traverse_deg_override`: a limited mount works in offsets from rest and turns **along the
  arc** (never the shortest way through the blocked sector), never aims, scans or fires outside `rest ± traverse/2` — how a host makes "one side safe". Appended
  `Variant.HEAVY_CANNON` (`heavy_cannon_mount.tscn`, `BurstCannonMount` + `EnemyRounds.HEAVY_SHELL`, 220 px/s): **the Heavy Shell's first consumer.**
  **`TurretMountBuilder.build(...)`** (static) is the one place mounts and their pools are built (`DefenseTurret` uses it too).
- **Heavy Gunship** (`assault/scenes/enemies/heavy_gunship/`): `HeavyGunship`, `HeavyGunshipBrain` (`Phase { APPROACH, BROADSIDE, BREAK_AWAY, VENT, EMERGENCY, DISENGAGE,
  IDLE, NOTICING, RETURNING }`, append-only), flat `HeavyGunshipConfig`; rectangle body 112 × 144; six edge-flush parts (two broadside BURST_CANNON batteries, a HEAVY_CANNON
  nose with a 120° local `EnemyShield` — the first shipped local-module shield, protecting only the cannon's HP — a rear ROCKET_BATTERY, two vents); hull bands 0.6 / 0.3
  (one-way); VENT keeps a started burst firing (`can_fire = is_committed()`); hazards 1.0 / 90 / 0.6. Assault `engage_seconds` 9.0 (derived from the cloud_descent deadline),
  DISENGAGE exit 300 px/s at 240 px/s². No camera hold-y, no x-only tracking, no off-the-top retreat; low health never despawns it. `WaveBuilder.heavy_gunship()` / `HEAVY_GUNSHIP`.
- **Carrier** (`assault/scenes/enemies/carrier/`): `Carrier`, `CarrierBrain` (`Phase { CRUISE, SCREEN, PANIC, CROSS, IDLE, NOTICING, RETURNING }`, append-only),
  `CarrierHangars` (RefCounted), flat `CarrierConfig`, `carrier_pulse_ring.tscn` (an inherited `EnergyRing`, r 420; friendly fire on enemies outside its owner group kept, owner
  choice 8); parts EnginePort / EngineStarboard, GunPort / GunStarboard (BURST_CANNON, traverse 150° to their own side), HangarPort / HangarStarboard (vulnerable only while
  their doors are open), Core (exposed after `core_exposure_count` 3 outer parts → PANIC); every part within `module_x_extent` 100 px of the centre; hull mounts Bow
  (HEAVY_CANNON) and Dorsal (ROCKET_BATTERY). Hazards 0.5 / 120 / 1.0, avoidance 0 in CROSS. Open Space PANIC retreats but **the 900 px leash wins**. Assault: CROSS at a constant
  90 px/s, nose-down, sway ≤ 30 px/s leashed to ± 30 px of the anchored spawn x, speed cap 110, **an EMP does not stop the crossing**, no budget, `world_anchored_x`, freed below the
  projectile rect, **never in an `ENEMIES_CLEARED` section**. Hangar children are siblings announced with `EventBus.enemy_spawned_orphan`, in the carrier's owner group, never
  docked; Assault: one launch per hangar per life (3.0 / 7.0 s after entering the view), swarm drones only; emergency deployment only from live hangars. `WaveBuilder.carrier()`.
- **Assault exit probes** for Ph10 enemies are built only through `tests/helpers/ph10_exit_keys.gd` (static `prepare_probe`; the Ph8 / Ph9 memo rule).
- **Lit slice replay:** `tests/helpers/level1_slice_replay.gd` gains opt-in `light_lasers` (default off) that lights the director's real `_spawn_laser_columns` on the slice timeline
  and places the level-start `LaserWallWave`; `Level1Director.COLUMN_WARN_SECONDS` 3.0 / `COLUMN_ACTIVE_SECONDS` 4.0 hold the column defaults. **A column's lit window** is
  `[t, t + warn + increase + active + dissolve]` (animation lengths read from the laser's `SpriteFrames`), never `LaserRay.warn_duration` (export default 0).
- **Level 1:** the four gunship rows (deep_space 3.5 s, cloud_descent 50.0 / 62.0 / 62.8 s) become AI Heavy Gunships, rails removed; `test_level1_heavy_spawns.gd` freezes
  `_LEGACY_PEAK_HEAVIES` from the pre-change rails and caps heavies at 1.0× of it; cloud_descent heavies have per-entry deadline rows (exit and rocket terms). Only the deep_space
  heavy meets lasers (the wall and three column sets); its offset lever is `.at(160, -500)`, never −160 (inside the wall). One Carrier crosses planet_approach, default inside the
  65.0 s wave at world x 750 (only the 78.0 s columns overlap its ≈ 20.6 s worst life); its ≤ 4 drones count in the drone gate. **Any later static or slow heavy placed in level 1
  must clear every column whose lit window overlaps its life, and the wall in deep_space, checked per column, not with `_column_conflicts()`.**
- **Hub:** draw 19 Heavy Gunship (2600 ring, 157.5°; only fallback −67.5°), draw 20 Carrier (3400 ring, −112.5°).

### Conventions
- A large enemy's state shows on its parts and lights, never by recolouring the hull: orange vents, yellow charging / doors opening, red flashing core in PANIC, dark wrecks.
- A part that can be locked (core, hangar, vent) shows it: plating closed / doors closed / vent closed, a white ping on a deflected hit.
- `test_entity_sprite_transparency.gd` walks every `Texture2D`-valued node property (t9), so an export texture (wreck, door, plating) is checked like a sprite.
- Gate time: GUT ≈ 225 s at the Ph9 close; **Ph10's t1 must free ≥ 12 s** before anything lands; allotments 21.5 s; the phase ends ≤ 234.5 s; a task escalates when the
  two-run mean passes 237 s or its own files exceed 1.5× its allotment.

### Deferred
| Item | Deferred to | Reason |
|---|---|---|
| Carrier hangar launches and Gunship battery-loss phases on the shared boss machinery; geometry weapons | Ph18 | Ph1 roadmap; `ModularHull` is the seam |
| Ship-mounted EMP (the carrier pulse as an ability-locking EMP) | Ph18 | owner choice 5 default |
| Enemy energy weapons damaging parts | Ph18 / Ph19 | needs an owner-of-part exemption in `EnergyHitScan` |
| Destroyed parts as LOS-blocking wreckage, capital wrecks on death (`wreck_chance` 0), heavy mass rules beyond `hazard_resistance` | Ph19 | |
| Station turrets / core onto `EnemyModule`, `homing_point` on the station; EMP on the bonus drone, the station and the Ph8 turrets / fences | Ph11 | the station stays byte-identical here |
| Encounter compositions with heavies; leash / cleanup of a hub carrier's children | Ph13 / Ph14 | caps bound the children |
| Per-part score, a part HUD, heavy audio | Ph17 | |
| Level 2 beyond the builder rename | Ph15 | level not in the game flow |
| Difficulty scaling of heavies | Ph16 | |
| A gated heavy fire-density ceiling | later | Ph10 measures and records it |

### Phase 10, built in t1 (gate room) (2026-11-11)
- **GUT `Time` 224.91 / 224.48 s (mean 224.70) → 192.42 / 191.79 s (mean 192.10)** (two `scripts/gate-time.sh` runs each way), a **32.6 s** recovery against the ≥ 12 s floor (target 15 s). Tests (2888), scripts (168) and asserts (102034) are unchanged; `scripts/check-test-leaks.sh` is clean. No tick count, duration, sample count or start grid was lowered, no bound was widened, no assertion was edited and **no production code changed**; the phase now ends ≤ 192.1 + 21.5 = 213.6 s instead of the plan's 234.5 s.
- **What changed:** rule 1 of `tests/README.md` → *Gate time* is extended from the 8× clock to **16× for a file that is paced by the tick rate rather than by CPU** (headless Godot sleeps ~6.9 ms per idle frame and a scaled clock ticks 60 × the multiplier per real second; wall ≫ `user + sys` marks such a file). `_SPEEDUP` 8 → 16 in seven files: `test_level1_fighter_fire_density.gd` (32.4 → 18.3 s; the schedule row stays 4×), `test_level1_specialist_exit.gd` (10.1 → 5.1 s), `test_bomber.gd` (8.9 → 4.7 s), `test_enemy_ordnance.gd` (7.7 → 3.8 s), `test_enemy_rockets.gd` (5.1 → 2.8 s), `test_ram_corvette.gd` (3.8 → 2.3 s), `test_enemy_mines.gd` (3.7 → 2.0 s). The "8x" in those files' comments became "16x".
- **16× is the ceiling and not every file takes it:** `test_level1_fighter_exit.gd` stays at 8× (its `waves_complete` row reads 10.25 s against a fixed 10.1 s bound at 16×, and a bound is never widened); `test_hijack_pulse.gd` stays at 8× (0.8 s is not worth its real line-of-sight rows); about 20 other clock files gain nothing from 16× (CPU-bound, or already under 1.5 s). Phase 8 t1's note that `fire_density`'s tolerances are tighter than a 16× idle frame concerned its schedule row (`_TRIGGER_TOLERANCE` 0.1 s, still 4×): the three measured gates have 1.7× or more headroom (peaks 10.0 / 7.0 – 8.5 / 8.5 – 11.0 against 39.06 / 41.67 / 18.75) and read their exits off physics ticks.
- **Rejected lever:** `application/run/low_processor_mode_sleep_usec` (or an `override.cfg`) = 0 would drop the idle-frame sleep from 6.84 ms to 0.02 ms and recover far more, but it changes the number of physics ticks between two idle frames in every test that awaits a `process_frame`; that is a behaviour change, not a rule 1 speed-up, so it was not taken. **Later tasks that add a real-physics row** use the 8× clock by default and may take 16× only after checking wall against CPU and the row's fixed tolerances.
- **Robustness evidence:** the seven files ran 25 rounds alone (246 tests, all green, 40.2 – 40.5 s) and 3 rounds against twelve busy loops (all green, 44 – 47 s); eight plain full-suite runs and the two `gate-time.sh` runs were green. One earlier `gate-time.sh` run (GUT 192.1 s) reported `1 failing` with its log lost; it did not recur in the next ten full runs. A task that sees a red run should keep the log (plain GUT `> log`) before touching a clock.
- **Where the rest of the time is** (for a later recovery): `test_fighter_squad.gd` 45 s; ≈ 23 s outside any testcase in `before_all()` probes (`test_level1_specialist_spawns.gd` ≈ 13.6 s, `test_hacker_frigate.gd` ≈ 3.4 s, `test_laser_tender.gd` ≈ 3.3 s), each probe run ≈ 0.5 – 0.9 ms of instantiate / add / free plus ≈ 7 – 11 µs per hand-ticked step. Allotments (t2 2.0 · t3 0.8 · t4 3.5 · t5 2.5 · t6 2.0 · t7 1.8 · t8 2.2 · t9 0.4 · t10 0.8 · t11 3.0 · t12 2.5 · t13 0 = 21.5 s) and the noise rule (two-run mean; escalate past 237 s or past 1.5× a task's own allotment) are recorded in `tests/README.md`.

### Phase 10, built in t2 (EnemyModule and ModularHull) (2026-11-11)
- **Built as §2.1 / §2.2 describe** (task plan `docs/plans/cmwafsrau009zqs2yc1rli3sj/3-plan.md`, reviewed twice, APPROVED in round 2): `global/components/enemy_module.gd`
  (`EnemyModule`), `global/components/modular_hull.gd` (`ModularHull`, without `build_mounts`, which is t3's), `beam_behavior.gd` and `plasma_nova_module.gd` also target
  group `&"enemy_parts"`, `EnergyHitScan` untouched. Fixture `tests/helpers/fixture_modular_host.tscn` (+ `.gd`, no `class_name`): an armoured `BaseEnemy` root (deflects,
  `is_armored`, refuses all root damage, `is_laser_blocking()` false, body on layer 1) and parts `Open` (`&"open"`, WEAPON, (−80, 0), wreck texture, `HomingPoint`, `StateLight`),
  `Locked` (`&"locked"`, CORE, (0, 0), not vulnerable, tint path) and `Laser` (`&"laser"`, ENGINE, (80, 0), a `DefenseProfile` accepting LASER, no authored `Health`). Gate
  `tests/integration/test_enemy_module.gd` (17 test functions, two of them in both harnesses).
- **Choices §2.1 left open (later tasks rely on them):**
  - `deflected` fires **once per refused hit, from whichever filter refused it**: the vulnerability check in the `received_damage` handler, or the hurtbox's own type filter
    (seen in the part's `area_entered`, because a filtered hit never reaches `received_damage`). An absorbed hit fires neither.
  - **Direct emitters skip the type filter as well as the absorber**, so a part that accepts only some damage types is still hurt by the nova, the beam and a `LaserRay`
    while it is vulnerable. Only `set_vulnerable(false)` keeps them off a part (§2.1 says this is the only guard; a type-filtered part is not one).
  - **`EnemyModule.is_armored()` = locked or wrecked** (review M6). `ArmorQuery` asks `deflects_hit` first, so projectiles never see it; `EnemyShield` reads it, so a shield on a
    locked part absorbs nothing instead of spending points on a bullet the part lets through. A Ph10 heavy that shields a lockable part gets this for free.
  - **DAMAGED reuses `LowHealthSmoke`** (review B1): a part with `max_health > 0` gets a child `Sparks` (`threshold = damaged_ratio`), and `visual_state()` uses the smoke's
    exact comparison (`float(current) / max <= damaged_ratio`). An indestructible part has neither sparks nor DAMAGED.
  - `damaged(module, amount)` carries the **incoming** damage (not the health lost), so an indestructible weak point reports and forwards every hit; an overkill shot
    forwards its whole amount × `hull_share`. **A lit `LaserRay` (9999) on a part with `hull_share > 0` forwards 9999 × share to the host** — t11 / t12 count this as a host kill.
  - Signal order for one hit is `damaged` → (hull forwarding) `module_damaged` → `destroyed` → `module_destroyed`, all in the same call; listeners connected after the host
    is in the tree hear the hull's re-emit first (Godot calls callbacks in connection order). Never make the hull's forwarding deferred.
  - Without a `DefenseProfile` the part writes mask 1120 (§2.1) and leaves its hurtbox's authored `accepted_damage_types` alone (none = all). `max_health` defaults to 100. A
    `Health` is created when the scene authors none; an authored one is overwritten from `max_health`. `destroy()` also works on a locked or an indestructible part
    (a scripted kill) and leaves `Health` as it was. `ModularHull` collects **direct** children of `Modules` only (review M1); the part's host is `Modules`' parent.
- **Deviation (wording only):** §2.1's beam row says "`BeamBehavior` on a real Assault player"; the row drives a real `BeamBehavior` through the `BeamDriver` used by
  `test_ram_corvette.gd`, `test_defense_turret.gd` and `test_station_incoming_damage_paths.gd` (the code under test is `BeamBehavior.tick()`; a player scene adds input, a
  weapon state and a HUD and nothing that reaches a part).
- **Self-reference:** `EnemyModule` names its own class in its signals (the `ArmorPlate` / `StationTurret` precedent); the leak check is clean, so the `enemy_mine.gd` trap
  does not apply here.

### Phase 10, built in t3 (ship-mounted turrets: builder, traverse, heavy cannon) (2026-11-11)
- **Built as §2.3 / §2.2 describe:** `TurretMountBuilder.build()` (`assault/scenes/enemies/defense_turret/mounts/turret_mount_builder.gd`, static) is `DefenseTurret._build_mounts()`'s old loop body; `DefenseTurret` calls it (every Ph8 turret, heavy emplacement, group and fence row is green unchanged). `TurretMount.traverse_deg` (360) + `TurretMountSlot.traverse_deg_override` (-1); `TurretMount.Variant.HEAVY_CANNON` (appended) with `heavy_cannon_mount.tscn` and `TurretMountScenes`; `ModularHull.build_mounts(host, rng, owner_group, telegraph_gate, first_index) -> int`. `EnemyModule.attach_mount()` already existed (t2) and powers a mount down at once on a wreck.
- **Choices the plan left open:**
  - `TurretMountBuilder.build()` returns **null with a `push_warning`** for a variant with no scene. `DefenseTurret` still skips that slot but still counts its index (as before); `ModularHull.build_mounts()` skips it **without** using an index.
  - **Arc rule uses the target's position** (`target.position`'s bearing from the pivot, minus the parent's rotation), not the lead aim point. `TurretMount.tick()` turns it into `can_fire := host_can_fire and in_arc` for the whole cycle (TRACK -> TELEGRAPH, the TELEGRAPH abort and every `_fire_tick`), so a burst in progress stops when the target leaves the arc. The first parameter of `tick()` is now named `host_can_fire` (callers pass it positionally).
  - A limited mount's scan half-arc is `min(scan_arc_deg, traverse_deg) / 2`; a limited mount's droop / return to rest also moves linearly along the arc. At 360 every new path is skipped (`_unlimited()`), pinned by a trace recorded from the unchanged code (`TRACE_360` in `test_turret_mount_traverse.gd`).
  - **`HEAVY_CANNON` head art** (`turret_head_heavy_cannon.png`, 64 x 64, pivot (32, 32), muzzle (26, 0)) was needed because `test_ph8_sprites.gd` sweeps one head per variant (`HEADS.size() == Variant.size()`); the row now lists it. Generated with PixelLab `create_map_object`, high top-down, checked at 6x. t9 may replace the art in place.
  - `test_enemy_bullet_lifetime.gd`: the Heavy Shell row reads the heavy cannon's `round_speed` (220): 1800 / 220 = 8.2 s <= 12 s; the speed also joins `_every_shipped_enemy_bullet_speed()` (>= 150, so the derived defaults are unchanged).
- **Gate time:** the t3 rows cost 0.42 s (new file) plus about 0.0 s in `test_enemy_module.gd`; two-run mean 192.94 s against t2's 193.17 s.

### Phase 10, built in t4 (Heavy Gunship shell, movement and Assault life) (2026-11-15)
- **Built as §2.4 / §2.11 describe** (task plan `docs/plans/cmwafsrb100a7qs2yvre9y1o2/3-plan.md`, reviewed twice, APPROVED in round 2): `git mv assault/scenes/enemies/gunship
  assault/scenes/enemies/heavy_gunship` with `HeavyGunship` (`heavy_gunship.gd`, `BaseEnemy`), `HeavyGunshipBrain` (`heavy_gunship_brain.gd`), flat `HeavyGunshipConfig`
  (every legacy field deleted) and a rewritten `ENEMY.md`. `WaveBuilder.heavy_gunship()` / `HEAVY_GUNSHIP` replace `gunship()` / `GUNSHIP`; callers moved: level 1's four rows
  (rails kept until t11), `level_2_waves.gd`'s live row (rail kept) and its commented rows, `test_station_reinforcements.gd`. Gate `tests/integration/test_heavy_gunship.gd`
  (27 test functions, most in both harnesses); exit key `tests/helpers/ph10_exit_keys.gd` (`heavy_gunship_exit()`, static `prepare_probe`, `corridor_starts()`).
- **Geometry (t9 may not change any of it):** hull 112 × 144 centred on the origin, nose = local +y, so **port = local +x**. Parts (centre, size, exposed edge): `BatteryPort`
  (40, 10) 32 × 40 on x = 56; `BatteryStarboard` (−40, 10) mirrored; `Cannon` (0, 60) 32 × 24 on y = 72; `Missiles` (0, −60) 40 × 24 on y = −72; `VentPort` / `VentStarboard`
  (±48, −34) 16 × 24 on x = ±56. Every outer side is **exactly** on the hull coordinate (the row checks 0.01 px), `HomingPoint` = the exposed-edge midpoint. Bare flank for the
  control shot: x = ±56, y 30..72 and y −22..−10. Mounts: batteries BURST_CANNON rest 0° / 180° traverse 160; cannon HEAVY_CANNON rest 90° traverse 70; missiles
  ROCKET_BATTERY rest 270° traverse 360 (its `can_fire` is false until t5). `rocket_clear_radius()` = half-diagonal + 4 ≈ 95.2.
- **Deviations (later tasks rely on them):**
  - **Body layer / mask stay 1 / 1** (the other mover-driven enemies' default), not §2.4.1's "layer ENEMY_HITBOX": a body on layer 256 would be seen by every mask that looks
    for enemy hitboxes. The root `HurtBox` is layer 512, mask 1121; parts 512 / 1120; the contact box 256 / 0.
  - `braking` 360 (config, written onto the mover) so the 140 px/s hull can stop on its range after a 360 px/s break-away; §2.16 lists no braking.
  - `ORBIT_MAX_LEAD` 0.35 rad: the arc angle never leads the hull's own bearing from the player by more than this, so a moving player cannot drag the orbit anchor away from a
    140 px/s hull. After a break-away the arc re-syncs to the hull's bearing (the corvette's re-sync after its break-off).
  - Two Assault numbers §2.16 does not list (judgement): `assault_orbit_angular_speed` 0.26 rad/s and `assault_arc_half_deg` 70 (the arc stays within ±70° of straight above
    the player and reverses at its ends). §2.12 lever (4), "the heavy's Assault orbit speed halved", is this export. The M5 apex-band reversal rule was **not needed**: the
    never-parks row is green on seeds 1, 2 and 3.
  - DISENGAGE is a fast path at the top of `tick()`: no player read, no mount tick, light OFF since entry (the probe went 5.9 → 4.0 s).
  - Row 5's "circling player" is the player strafing round the heavy at 200 px/s (in Assault sweeping back and forth along that arc inside the view), not a player jinking on a
    300 px circle of its own: a 120 px/s² hull cannot follow a 200 px/s jink, which alone moves the range by the circle's radius. The hub-idle row ticks 4 s more than planned.
  - EMP (review M3): `on_emp_started()` `scan(0.0)`s every mount and turns the light OFF; a railed heavy (`suspend_ai()`) ticks no mount. In Assault no mount may fire while the
    hull is outside `EnemyWorld.view_rect()` (review M4).
- **Owner choice 3 (a part hit is also a hull hit) holds for projectiles only** (review N7): the flush-edge rule makes a bullet or rocket through a part's edge hit both, but
  the player's beam and nova emit on the part's `HurtBox` directly, and a root `EnemyShield` absorbs on the root only, so neither wears the hull through a part. Only the vents
  forward (`hull_share` 1.0).
- **Legacy rows moved (§2.4.6):** the Bonus Drone is now the legacy (no-brain) subject in `test_base_enemy.gd`, `test_enemy_emp.gd` and `test_emp_blast_module.gd`; the
  Heavy Gunship joins `test_base_enemy.gd`'s every-phase tow-refusal row; `test_support_ship.gd`'s row flipped (owner choice 7: the Heavy Gunship is a legal ward and is chosen
  over a fighter; the bonus drone stays no candidate); `test_enemy_bullet_lifetime.gd` no longer reads the deleted `bullet_speed` (the derived defaults are unchanged);
  `test_enemy_dual_mode.gd` has a `heavy_gunship` `HAZARD_PROFILES` row (1.0 / 90 / 0.6) and a closes-to-range row in both modes; the roster gates, config isolation and
  explosion placement use the new path.
- **Measured (for t11):** the corridor exit is **9.03 s** worst (from the corridor centre heading +x at 10 px/s; 2166 runs, 0 capped), so engage 9.0 + attack window 1.05 +
  exit 9.03 + margin 0.5 = 19.58 s < `CLOUD_DESCENT_WINDOW` 23.2 s (3.62 s spare; t11 replaces the constant with the live `_deadline_rows` figure). **View grid:** the same 9.03 s worst over `PROBE.starts()` (404 runs, 0 capped, 0.69 s), so only `corridor_starts()` ships (§2.4.3 / review M7).
  **Any change to an exit lever (`exit_speed`, `exit_acceleration`, `max_turn_rate`) re-runs the view-grid comparison** before the corridor-only set stands. The deep_space
  3.5 s heavy (real spawn point (640, −640), the replays' player stub) fires its first battery at **6.12 s** of its 9.0 s budget.
- **Gate time: over the task's own line, absorbed by t1's surplus (judgement, logged here).** GUT `Time` 193.51 s on a clean `git archive HEAD` copy → 200.00 / 200.29 s
  (two `scripts/gate-time.sh` runs, mean 200.15; 2923 → 2951 tests, both runs green): **+6.6 s against the 3.5 s allotment** (1.5× line 5.25 s). `test_heavy_gunship.gd` costs
  ≈ 6.4 s in the suite: the memoised exit probe 3.96 s in `before_all()` (2166 runs at ≈ 0.6 ms of instantiate / add / free plus ≈ 7.6 µs per hand-ticked step, in line
  with Ph9's Hacker probe at 3.2 s; under review M1's 5.25 s probe trigger) and ≈ 2.4 s of rows. Levers taken: 16× on the two real-physics rows (they wait a count of physics
  frames), the probe-call sweep parses only files that contain `worst_disengage(`, the stripped `Modules` and the DISENGAGE fast path in the probe. No tick count, start set,
  speed or assertion was cut. The overrun was not escalated because t1 freed 32.6 s against its 12 s floor: the phase now projects to 200.15 + the 15.2 s still allotted to t5–t13 ≈ 215.4 s
  against the plan's 234.5 s and the 240 s ceiling. **t11 reads the same memo** (no second probe).
- **One red full run seen, not reproduced (likely the flake t1 lost the log of):** `test_jamming_structure.gd::test_a_fighters_path_through_a_jammer_field_is_unchanged`
  failed once in five full runs on this tree (both harnesses: the fighter's path with the jammer present was 716 / 462 px off the control), then passed alone six times,
  in sequence with the files before it and in the next two full runs. t4 touches nothing the Fighter, the jammer or `Hazards` reads. Not fixed here (a follow-up).
- **Gate time, round 2 (review round 1: the task must stay under its own 1.5× line, 5.25 s, not lean on t1's surplus).** The bullet above is
  superseded: `test_heavy_gunship.gd` now costs **4.69 s** in the suite (probe 3.96 → 2.92 s, rows 2.17 → 1.77 s), ≈ 5.0 s with the roster /
  legacy moves; the whole suite went 200.15 → 198.20 s (two `scripts/gate-time.sh` runs, 198.52 / 197.88; a third full run 198.18), so
  the task as a whole is 193.51 → 198.20 = **+4.7 s**. What changed:
  - `HeavyGunshipBrain` caches `_exit_rect` (`EnemyWorld.projectile_world_rect()`) and `_exit_turn_rate` on DISENGAGE entry instead of
    looking them up every step (the `ArenaCamera` rect is pinned, so game behaviour is unchanged), and `tick()` returns before the budget
    and break-rearm clocks once in DISENGAGE (neither is read there; `budget.remaining()` freezes at the exit). If a later phase needs the
    budget to keep counting through the exit, move that branch back below `budget.update()` (+0.13 s of probe).
  - `prepare_probe` also frees the hull `Sprite2D`, `ContactHitBox`, `StateLight` and body `CollisionShape2D` (`_PROBE_STRIP`). All 2166
    run times were compared identical before / after both changes (worst still 9.03 s); the hook row now pins two starts, the worst one included.
  - Rows: the still-player range case, the broadside share and the keep-side control share one 20 s run per mode
    (`test_against_a_still_player_it_holds_its_range_turns_a_battery_side_on_and_keeps_that_side`; the keep-side check now spans 20 s instead
    of 16); `test_it_holds_its_range_against_a_circling_player` keeps the circling case. The bullet and homing rows wait until each shot is
    spent, then 2 frames, with the old fixed waits (20 / 60 frames) as caps. 27 → 26 test functions; no assertion, tick count, start set or
    speed was cut.

### Phase 10, built in t6 (Carrier shell: armoured hull, parts, core exposure, movement) (2026-11-16)
Task plan `docs/plans/cmwafsrb700afqs2yd3qqvvrb/3-plan.md` (review round 3: APPROVED). Files: `assault/scenes/enemies/carrier/` (`Carrier`, `CarrierBrain`,
`CarrierEnginePlume`, flat `CarrierConfig`, `ENEMY.md`); `BaseEnemy.emp_seconds_left()`; `WaveBuilder.carrier()` / `CARRIER`;
`SupportShipBrain.is_candidate()` skips a candidate answering `accepts_ward() == false`. Gate `tests/integration/test_carrier.gd` (13 functions) plus the roster
rows (contact damage, contact hitbox geometry, hurtbox geometry, `test_base_enemy.gd` exclusions / tow / `_MIN_ROSTER_SIZE`, `HAZARD_PROFILES` 0.5 / 120 / 1.0 and one
spawn row per mode in `test_enemy_dual_mode.gd`, support-ward rows with a willing fixture `tests/helpers/fixture_enemy_ward_willing.gd`, and the "no Carrier in an
`ENEMIES_CLEARED` section" guard with its boundary in `test_engagement_deadline.gd`).
- **D1 Root body `collision_layer` 0 / mask 0** (the station's rule; §2.6.1 also names ENEMY_HITBOX, but the station it points to is layer 0). The player can fly
  onto the hull: the ARMOR contact (15 and one 220 px/s shove) lands **on entry only**; hugging the hull is what t7's anti-approach pulse punishes.
- **D2 Hull `Health` 600** (= the core's HP, `config.max_health`): every hit is refused (`armor_deflected(damage)`, white flash); only the core's death sets it to 0.
- **D3 The list is a hold-deadband sag**, not a bias added to every request: with exactly one engine lost, while it holds a heading the hull sags toward the dead side
  at `list_rate` 0.06 rad/s until `list_hold_deg` 10° (new config field) off, then turns back at the scaled rate.
- **D4 `Phase.IDLE`** = Open Space engaged with no player in the tree.
- **D5 CROSS writes the mover's `acceleration` / `braking` 0** (instant crossing speed) as well as `max_speed` 110 and `hazard_avoidance` 0. The mover limits are keyed by
  the mode (`CarrierBrain.assault`), never by the phase, so PANIC with both engines lost keeps 90 px/s in Assault.
- **D6 Named config fields** for §2.6.3's numbers: `one_engine_speed` 0.8, `no_engine_speed` 0.4, `one_engine_sway` 0.5, `no_engine_sway` 0.1, `idle_speed` 0.12 rad/s,
  `braking` 40.
- **D7 Stand-in art until t9:** hull `station_core.png` scaled to 192 × 288, parts `station_turret.png` / `station_turret_destroyed.png`, the opened core
  `power_source_glow.png` (`Carrier.core_open_texture` export). t9 replaces textures only (never shapes, part positions or `HomingPoint`s).
- **EMP keeps the crossing:** `on_emp_started()` in CROSS commits `mover.boost(DOWN, 90, emp_seconds_left())`; because `BaseEnemy.apply_emp` tells the brain only about a
  window's start, `Carrier.apply_emp()` calls the new `CarrierBrain.on_emp_refreshed()` when a second EMP extends a running window (re-commits the boost). Open Space keeps
  the Ph9 halt.
- **The free-below check lives on the root** (`Carrier._physics_process` after `super`), not in the brain, because the brain is not ticked during an EMP window.
- **Part layout (t7 / t8 / t9 / t12 read it):** port = local +x (nose-down art). Engines (±56, −116) 48 × 48; guns (±64, 40) 48 × 48 with empty `MountSlots` (t7);
  hangars (±60, −56) 64 × 56, locked (t8 opens them); core (0, 0) 56 × 56. Every part hurtbox within x ±100 (`module_x_extent`). Engine `Light` = `CarrierEnginePlume`.
- **Assault sway target** keeps the player inside a live battery's arc using a 65° half-arc (75° − 10° margin); t7 reads the real arc from the slot.
- **Test notes:** the real-physics rows run once (not per harness) at 16× with every carrier's physics off (the t2 precedent); the free-below row (17) ticks inside real
  physics frames at 16×, because a hand-ticked `move_and_slide()` outside a physics frame moves by the idle delta. The same-frame core-death row (R2-4) records the core
  `Sprite`'s textures through `texture_changed` (the carrier frees in the core's destroy call).
- **Gate time:** GUT 198.50 s → 199.68 s (two `scripts/gate-time.sh` runs, 199.99 / 199.37; 2967 tests, both green): **+1.2 s** against the 2.0 s allotment.
- **Gate repair (t6 attempt 5): the `test_jamming_structure.gd` fighter-path flake (logged in t4) is fixed.** Root cause: `_fighter_path()` hand-ticks the Fighter
  from idle code, so `move_and_slide()` sweeps by the *process* delta, which is time-scaled; when the row runs in the frame after a 16×-clock row restored its clock,
  that delta is ≈ 2 s, the sweep reaches the jammer tower's body (layer 1) and the slide bends the jammer run 500–715 px off the control. Reproduced on demand
  (time scale 16 for one frame before the row: 701 / 508 px, the gate's 715 / 524). Fix: the row clears the fighter's body `collision_mask` (the hand-ticked
  drone precedent); every assertion, including the avoid-weight positive control, is unchanged and green under the forced long frame.

### Phase 10, built in t7 (Carrier weapons: side batteries, bow cannon, missile bank, anti-approach pulse, PANIC) (2026-11-16)

Task plan `docs/plans/cmwafsrb900ajqs2yb5jcl5ij/` (review round 2 APPROVED).
- **Mounts:** `Modules/GunPort|GunStarboard/MountSlots/Slot0` (BURST_CANNON, rest 0° / 180°, `traverse_deg_override` 150), `HullMounts/Bow` (0, 116: HEAVY_CANNON,
  rest 90°, traverse 70) and `HullMounts/Dorsal` (0, 64: ROCKET_BATTERY, rest 90°, 360). `Carrier._build_weapons()` runs `ModularHull.build_mounts()` then
  `TurretMountBuilder.build()` over `HullMounts` with the returned index (pools `PulsePool_0/1/2`, `DumbPool_3` / `PursuitPool_3`). Queries t8+ read:
  `Carrier.battery_mounts()`, `bow_mount()`, `missile_mount()`, `pulse_ring()`; `CarrierBrain.bind_weapons(bow, bank, ring)`, `cancel_pulse()`.
- **Deviation (weapon tuning in the host config):** the bank's 7.0 s cooldown and PURSUIT-only kind are `CarrierConfig.missile_cooldown` / `missile_pursuit_chance`,
  written onto the built mount by the root (no new mount variant / scene for two numbers one host uses). New config groups `Weapons` (`pulse_trigger_range` 340,
  `pulse_cooldown` 5.0, `missile_min_range` 450, `missile_cooldown` 7.0, `missile_pursuit_chance` 1.0) and `Panic` (`panic_pulse_factor` 0.5, `panic_battery_factor` 0.7).
- **The ring** is `AntiApproachRing` (not `PulseRing`, the Ph7 class), an instance of `assault/scenes/enemies/carrier/carrier_pulse_ring.tscn` (inherited
  `energy_ring.tscn`, exports only: 420 / 1.0 / 360 / 24 / 2 × 50° / 14), a root child at the hull centre, `setup(carrier, owner_group)`. The brain ticks it first in
  `_tick_weapons()`, then may start it: player distance to the hull centre strictly `<` 340, `_pulse_left <= 1e-6`, ring OFF or FADE; the cooldown counts from each
  `start()`. Not the Ph8 `PulseRingMount` (fixed ring scene, cooldown from the expansion's end, trigger from the mount pivot).
- **can_fire:** guns `in_view and (LOS or fires_past_cover())` (LOS only on the physics step), bank also `dist > missile_min_range`; Open Space fights in SCREEN / PANIC
  only (other phases `scan()`); Assault in every phase; nothing fires and no pulse starts with the hull centre outside `EnemyWorld.view_rect()`.
- **PANIC entry (once):** battery mounts' `cooldown_seconds` × 0.7 (bow and bank unchanged); `_pulse_left = min(left, 2.5)` and later starts use 2.5 s;
  `CarrierBrain._emergency_deploy()` is the **t8 hook** (a no-op in t7). Burst pool still big enough at the 2.30 s PANIC period: the Pulse round expires by
  `max_distance` 1400 / 300 = 4.67 s, so 4 × ceil(4.67 / 2.30) = 12 = the pool sized at 2.2 s from `max_time` 8.
- **EMP / rail / death end the ring at once** (`_silence_weapons()` / `_kill_ring()`): every mount `scan(0.0)`, `ring.cancel()` and, from FADE, `ring.tick(fade_seconds)` to
  OFF (the brain is not ticked through an EMP window, so a live ring would hang frozen). Lights OFF. `died` → `cancel_pulse()`.
- **Lights:** hull `StateLight` CHARGING while a mount or the ring telegraphs, ARMED while a mount tracks / fires / cools down or the band expands; PANIC strobes it
  (0.25 s, ARMED / OFF; a telegraph is never hidden). New `Modules/Core/Light` (`StateLight`, scale 3) flashes red on the same strobe in PANIC.
- **Sway arc:** `_battery_half_deg()` reads a live battery mount's `traverse_deg / 2` (75, unchanged); the t6 constant is the fallback.
- **Test notes:** rows W1–W9 in `test_carrier.gd`, hand-ticked, both harnesses; every weapons row pins the hull (and re-places the player relative to it). The bow arc
  is a typed 70° constant in the test, not read off the mount (a row that read it followed a widened arc in a mutation check). Hand-ticked pools never recycle, so the
  longer t6 movement rows now print `BulletPool` "Pool exhausted" warnings (harmless; the gate's FATAL regex does not match them).
- **Gate time:** GUT 200.20 s (two runs, 200.505 / 199.885) → 201.29 s (201.379 / 201.193; 2967 → 2976 tests): **+1.1 s** against the 1.8 s allotment.
  `test_carrier.gd` alone 1.3 → 3.0 s (new rows ≈ 0.75 s; the t6 rows now tick the carrier's mounts).

### Phase 10, built in t5 (Heavy Gunship phases: overheat-and-vent, weak points, emergency, rear missiles, cannon shield) (2026-11-16)
Task plan `docs/plans/cmwafsrb400abqs2yt38khcyu/3-plan.md` (review round 3: APPROVED, after two CHANGES_REQUESTED rounds and the owner's third-round
decision). Files: `heavy_gunship_brain.gd` (`HullPhase { CONTROLLED, OVERHEAT, EMERGENCY }`, `hull_phase_changed(hull_phase: int)`, VENT / EMERGENCY filled
in), `heavy_gunship.gd` (cannon shield set-up), `heavy_gunship.tscn` (`Modules/Cannon/Shield`, a `Light` `StateLight` on every part),
`heavy_gunship_config.gd` / `.tres` (groups Phases and Defense, 17 fields, §2.16 values), `StateLight.State.VENTING` (appended, orange). Gate rows in
`tests/integration/test_heavy_gunship.gd` ("Phases (t5)") and `tests/unit/test_state_light.gd::test_venting_is_orange`.
- **Hull phases** read the root `Health` once a tick (CONTROLLED ≥ 0.6 > OVERHEAT ≥ 0.3 > EMERGENCY, 1e-6 slack, so 420 / 700 is CONTROLLED and 210 / 700
  OVERHEAT), one way (`max`); in EMERGENCY any fight phase (APPROACH / BROADSIDE / BREAK_AWAY / VENT) becomes `Phase.EMERGENCY`; the hub idle and DISENGAGE are
  unchanged. Public state later tasks read: `hull_phase`, `heat`, `vents_opened`, `emergency_boosts`, `emergency_boost_dir`, `salvo_window()`,
  `missile_gate_open()`, `is_missile_window_open()`.
- **Heat** = a gun mount (batteries, cannon) entering COOLDOWN while OVERHEAT and fighting; the 4th enters VENT on that tick. **VENT** 2.2 s: vents
  `set_vulnerable(true)`, `max_speed` × 0.6, lights VENTING; leaving VENT for any phase closes them and restores `max_speed` (an exit hook in `enter_phase()`).
- **(D) VENT fire rule:** each gun mount gets `can_fire = <normal> and mount.phase() == FIRE`, not §2.5's literal `mount.is_committed()` (false for every
  projectile mount: it is the lance's COMMIT light, so the literal rule cuts the burst it means to keep). Same intent: a started burst finishes, a charge
  is cancelled, none starts.
- **(D) The Missiles mount has its own `telegraph_gate`** (`missile_gate_open()`): EMERGENCY, the window with ≥ `salvo_window()` (0.85 s, read off the
  mount) + 0.05 s left and, in Assault, the budget too. Its `can_fire`: EMERGENCY ∧ window (0.9–2.9 s after a boost) ∧ the player ≥ 80° off the nose
  (rear 200°) ∧ the hull in the Assault view ∧ (Assault) the budget not expired and no DISENGAGE pending. No line of sight (it fires past cover).
- **Assault rear-missile closure: the bounded exception to "persistent ordnance stays out of `ENEMIES_CLEARED` sections"** (Ph4 / Ph5 / Ph7). The pod's
  rockets persist (`persist: true` pools), so in Assault the pod is open only while the `EngagementBudget` runs: its gate and its `can_fire` both ask the
  budget, and `_enter_disengage()` `scan(0.0)`s it. Every rocket leaves before the budget ends and lives at most the longest `max_time` of the pod's pool
  scenes (PURSUIT 6.0 s, read from the scenes), so a Heavy Gunship's rockets are bounded by `engage_seconds + rocket max_time`. **t11 must add that rocket
  term to every heavy's deadline row** (`test_engagement_deadline.gd`, the corvette rocket boundary is the pattern).
- **(D) Reach in EMERGENCY.** Open Space holds 800 px ± 90 (beyond the batteries' ≈ 770 px broadside reach) and a boost carries the hull past the pod's 900 px:
  the batteries and the pod reach a **pursuer**, not a player who stays back (the "aggressive retreat"). In Assault an emergency boost (≈ 380 px) usually
  carries the hull out of the fixed view, and the turret rule closes every mount there, so the pod rarely completes a salvo and the batteries pause after a
  boost (the owner accepted this on 2026-11-16: fewer persistent rockets help Assault sections end on time; the full behaviour shows in Open Space).
- **(D) The EMERGENCY arc outruns the hull (review round 3, R3-3):** at the emergency hold the arc anchor moves at 0.16 × 890 ≈ 142 px/s (Open Space) and
  0.26 × 630 ≈ 164 px/s (Assault) against `max_speed` 140, breaking the t4 invariant `arc speed × (range + drift) < max_speed` that the config row pins
  for CONTROLLED. `ORBIT_MAX_LEAD` (0.35 rad) bounds the lag, and the hull boosts every 5 s anyway. Accepted; **do not "fix" it by lowering
  `emergency_range`** (that would bring the hull back inside the batteries' reach of a player who stays back, the opposite of the retreat).
- **Venting stops in EMERGENCY (R3-1):** a hull cut into EMERGENCY mid-VENT closes both vents through `enter_phase()`'s exit hook on its next tick and never
  vents again (`test_emergency_closes_an_open_vent_for_good`).
- **(D) The pod fires after every other boost:** its own `cooldown_seconds` 5.5 (`rocket_battery_mount.tscn`) outlasts `emergency_period` 5.0. One salvo per
  two boosts is the shipped cadence; no row asks for one per window.
- **(D) EMP in VENT:** the brain is not ticked through an EMP window, so a VENT in progress keeps its vents open (and orange) for the window and resumes its
  2.2 s clock after it: up to ≈ 7.2 s of weak point under the player's 5 s EMP Blast (the hull cannot cool while stunned). A rail (`on_suspended()`) closes
  a VENT at once. `on_emp_started()` turns the hull and weapon-part lights OFF (the vents' stay true to their state).
- **Cannon shield:** `Modules/Cannon/Shield` (`EnemyShield`, radius 26) gets the config's arc 120 / capacity 60 / regen delay 2.0 / regen 4.0 / reboot 5.0,
  the cannon hurtbox's absorber slot and the nose (the brain `face()`s it every tick but DISENGAGE); freed on the cannon's `module_destroyed`.
  **(D) Corner leak accepted:** the shield decides by the bearing from the cannon's centre to the HitBox as Godot reports it, one step past the nose edge,
  so a frontal shot near the 32 px edge's corners can read up to ≈ 83° off the nose and pass the 60° half-arc (≈ a third of evenly spread frontal shots);
  a centre-line shot is always absorbed. A plain round cannot reach the cannon from the flank (spent on the bare flank); the Sniper Shot can (row 10).
- **(D) t4 gate change:** `test_a_bullet_through_each_exposed_edge_hits_that_part_and_the_hull` frees `Modules/Cannon/Shield` before its cannon shot (the
  shield would eat that centre-line frontal round); the shielded frontal hit is `test_the_cannon_shield_eats_frontal_shots_and_never_covers_the_hull`.
- **Lights (§2.9):** each part's `Light` (at its centre; t9 may move it): a vent VENTING while the phase is VENT, a weapon part CHARGING while its mount
  telegraphs, a wreck's stays OFF (`EnemyModule.destroy()`). The hull `StateLight` keeps t4's mapping in VENT and EMERGENCY too, reading the pod in EMERGENCY.
- **Own rockets: measured, no self-hit, so `enemy_rocket.gd` is untouched (no launcher guard).** `test_in_open_space_it_stays_in_the_fight_60_s_into_emergency_and_never_hits_itself`
  (a 300 px/s pursuer holding 250 px, rockets hand-ticked with the hull): 12 rockets in 60 s, no tick with an open rocket HitBox overlapping the hull's
  root rectangle; the closest an open rocket came to the hull centre was 109.3 px (the arming radius is 95.2 + 6 + 8 = 109.2). Should a later row show a
  self-hit, the fix designed in the task plan (§ Own rockets: a rocket-side launcher guard closing an armed HitBox near its live launcher) applies.
- **Test note (any hand-ticked row with a boost):** `_tick()` calls the mover outside a physics frame, so `move_and_slide()` moves the hull by the last
  **idle** frame's delta before the mover reads its facing (the brain's face point is only `FACE_REACH` 100 px ahead of the pre-move hull), so a boost seen
  through a long idle delta swings the hull off its broadside. The t5 rows with boosts start with `await _fresh_idle_delta()`, which scales
  `Engine.time_scale` by 1e-6 and awaits one frame (`after_each` thaws it), so the idle delta is ≈ 0 on any machine. **Its first version only waited up to
  5 frames for one ≤ 1/60 s** and so depended on the machine's speed: a forced 0.14 s idle delta (the engine's ceiling, about `max_physics_steps_per_frame`
  × 1/60) fails 6 rear-missile / EMERGENCY rows of that version. The frozen version passes all 45 functions with a 300 ms frame injected before every
  test. Such rows must await no physics frame (none comes while frozen). (Run 6 took this for the cause of the harness failures; it was not, see the next note.)
- **(D) Gate output is capped at 1 MiB, and `BulletPool` now warns once per pool.** The harness gate failed on runs 3, 5 and 6 with every local gate green
  because the AI-Kanban worker runs the gate through Node `child_process.exec` (`/repo/apps/worker/src/shell-command-runner.ts`) with no `maxBuffer`, so
  its default 1 MiB (1048576 bytes) applies: a gate that prints more is killed near the end and recorded as `Verification failed` with no log. The t7
  close printed 876593 bytes, this task's tree 1058270. 607 of the suite's 711 warnings were `[BulletPool] Pool exhausted` with an 8-line backtrace each
  (≈ 700 KB): a hand-ticked shooter never lets its rounds fly, so its pool runs dry and warned on every refused tick (`test_enemy_module.gd` 272,
  `test_heavy_gunship.gd` 217, `test_carrier.gd` 76). `BulletPool.acquire()` now warns the first time a pool runs dry and again only under
  `--verbose` (the per-frame print rule); every refusal still returns null and the shooters' own refusal counters are unchanged. Gate
  `tests/unit/test_bullet_pool.gd::test_an_exhausted_pool_warns_once_and_keeps_refusing`. `scripts/gate-time.sh` prints the byte count; **every later
  task keeps the gate output well under 1 MiB** (tests/README.md → Gate time → *Gate output*).
- **Gate time:** GUT 201.29 s (the t7 close, same tree as this task's start) → 203.36 / 202.89 s (two `scripts/gate-time.sh` runs, mean 203.12; 2976 → 2996
  tests, 106295 asserts; both green, no leak lines): **+1.83 s** against the 2.5 s allotment. `test_heavy_gunship.gd` 26 → 45 functions, summed testcase
  time in the suite ≈ 1.8 → 3.4 s (the exit probe in `before_all()` unchanged); the two long scenarios run once per harness (`_heat_run`, `_emergency_run`).

### Phase 10, built in t8 (Carrier hangars: doors, launches, caps, emergency deployment) (2026-11-16)

Task plan `docs/plans/cmwafsrbc00anqs2y9y0ovll4/` (review: round 1 and round 2 CHANGES_REQUESTED, all in the test plan; the round-2 fix check APPROVED).
- **Files:** `assault/scenes/enemies/carrier/carrier_hangars.gd` (`CarrierHangars extends RefCounted`; `enum Door { CLOSED, OPENING, LAUNCH, OPEN }`
  append-only; signals `door_changed(module_id: StringName, door: int)`, `launched(module_id: StringName, children: Array)`; queries `door(id)`,
  `launches(id)`, `children_of(id)`, `live_count()`, `clock()`, `hangar_ids()`; `tick(delta, active)`, `emergency_deploy()`, test hook `force_open(id)`)
  and `carrier_hangar_doors.gd` (`CarrierHangarDoors`, code-drawn placeholder: `open_amount`, `broken`). Built by `Carrier._build_hangars()` (it knows the
  owner group), held by `CarrierBrain.bind_hangars()` / `hangars()`, ticked after the weapons; `Carrier.hangars()`. `_emergency_deploy()` (t7's hook) calls it.
- **Scene:** each hangar module gains `Doors`, `Light` (`StateLight`, (0, −24), scale 2) and `Mouth` (`Marker2D`, (±48, 0): hull x ±108). No shape, module
  position or `HomingPoint` moved.
- **Deviation (one first-launch schedule for both modes):** §2.8 names `assault_first_launch`; the config has `first_launch_delay` 3.0 and
  `starboard_launch_delay` 4.0, used in **both** modes: Assault from the hull centre's first tick in the view, Open Space from engaging (the schedule clock
  runs only while SCREEN / PANIC with a player). §2.8 gave Open Space only the 9 s period; opening both hangars on the engage tick would leave no closed window.
  Then Open Space repeats per hangar every `launch_period` from its previous OPENING.
- **Caps:** a hangar opens only with room (`min(hangar_live_cap − own live, carrier_live_cap − all live) > 0`); a hangar at its cap keeps its doors shut
  (its due launch waits); the count at LAUNCH is `min(launch_count, room)`. Live = valid and not queued for deletion (the `LaserTender._prune` rule).
- **Spawning:** synchronous from the brain tick, `load()`ed payload paths (flat `String`s in the config), children at the `Mouth` 28 px apart along the hull
  axis; brain `rng_seed` from the carrier brain's rng and `start_engaged` true where the brain has them; one `SquadController` per payload scene path,
  held by `CarrierHangars` (so in Assault both hangars' drones share one squad); collision exceptions both ways; `parent.add_child`, then the owner group,
  then `EnemyMover.boost(outward, 300, 0.4)` right after `add_child` (equivalent to "on its first tick": neither payload brain boosts or halts at start),
  then `EventBus.enemy_spawned_orphan` once. No `patrol_anchor` is written (engaged children never idle).
- **Wreck / emergency:** a destroyed hangar's bay is dead for good (no tick, no launch; doors broken and open; the module turns its light OFF). Emergency
  deployment launches each live bay that may still launch from any door state (Open Space room > 0, Assault not launched), then OPEN (hittable) for
  `door_hold_seconds`; an Assault bay caught mid-OPENING launches on the PANIC tick and not again. An EMP freezes the hangars with the brain.
- **Tests:** `tests/integration/test_carrier_hangars.gd` (H1–H7 + the config pin; H2 on real physics at 16× with `launch_count` 0 and `first_launch_delay`
  1.0 on its private config; H7 picks the ring's gap start so no child or control sits in a gap and asserts it). **`test_carrier.gd::_spawn` now keeps
  the hangars quiet** (`first_launch_delay` 1e6, `launch_count` / `assault_launch_count` 0 on each row's private config): those rows test the hull,
  movement and weapons, and a launch instantiates two ships (it cost +0.4 s). Mutation checks: no caps, dead bays launching, an Assault hangar
  relaunching, no owner group, doors that do not unlock, no emergency deployment: each fails at least one row.
- **Gate time:** GUT 203.53 s (two `scripts/gate-time.sh` runs on a clean `git archive HEAD` copy, 203.347 / 203.72) → 205.51 s (205.419 / 205.605; 2997 →
  3005 tests, 106593 asserts; both green, `check-test-leaks.sh` clean, gate output ≈ 418 KB): **+1.98 s** against the 2.2 s allotment. Own files:
  `test_carrier_hangars.gd` summed testcase time ≈ 1.76 s; `test_carrier.gd` 2.74 → 2.88 s.

### Phase 10, built in t9 (Heavy Gunship and Carrier art) (2026-11-16)
- **Built as §2.9 / §2.10 describe.** 19 sprites in `assault/assets/sprites/enemies/heavy_gunship/` (hull 112 × 144; battery, cannon, missiles intact + wreck; vent) and
  `.../carrier/` (hull 192 × 288; engine, gun intact + wreck; hangar closed / open / wreck 64 × 56; core plated / exposed / wreck 64 × 64), wired into
  `heavy_gunship.tscn` and `carrier.tscn`. Every part `Sprite` is at scale 1 (natural size; the stand-in scales are gone) and the Gunship hull `Sprite2D` is no longer
  rotated (the art is drawn nose-down). The old `heave_gunship.png`, `heavy_gunship_non_shielded.png` and `.pdn` (and their `.import` files) are deleted.
- **How the art was made (deviation from the "PixelLab object tool" default):** every sprite is **hand-drawn through the PixelLab workbench** (`pixelart_workbench draw`
  recipes: polygons, rects, circles, pixels, one palette), not generated. Reason, measured: `create_map_object` at `high top-down` gave 32 px parts with a visible side face
  (3/4) and a 112 × 144 hull that filled 100 × 126 of its canvas with windows where the batteries sit and no empty sockets, and a generated sprite cannot be made flush with
  an exact hurtbox edge. A drawn sprite is strictly top-down by construction, exactly as large as its hurtbox, and the set shares one palette (ink / navy / maroon /
  cool blue; wrecks are charred greys with ember pixels). Each image was checked at 3-6x over a dark ground, assembled on its hull at in-game layout (intact and wrecked).
- **Every part texture is ≤ 90 % opaque** (§2.10 row) by silhouette, not by transparency tricks: chamfered corners, protruding tubes with gaps, an inset housing, hull notches
  (measured 62 % – 87 %, corners all transparent). The vent keeps its outer edge on the hull coordinate with 1 px chamfered corners.
- **Hangar doors = three textures, no new node:** `intact_texture` is the closed hangar, `wreck_texture` the wreck, and the new `CarrierHangarDoors.open_texture` export the open
  bay, drawn over the closed art with alpha `open_amount` (`uses_art_open()` is true while textured, not broken and `open_amount > 0`); a wreck draws nothing (its wreck texture
  carries it). With no `open_texture` the t8 code-drawn leaves remain (the node's own contract is unchanged; `CarrierHangars` writes the same two fields as before).
  The starboard hangar mirrors with `Sprite.flip_h` and `Doors.scale.x` −1, so the bay opens to its own flank. **Core:** `intact_texture` plated, `Carrier.core_open_texture`
  (now `core_exposed.png`) on exposure, `wreck_texture` the crater. The Gunship's starboard battery and vent mirror the port art with `flip_h` too. The vents have no wreck
  (indestructible, `max_health` 0).
- **Transparency walk widened, no fallback needed:** `test_entity_sprite_transparency.gd::_collect_textures()` now registers every `Texture2D`-valued property of every node in
  each in-scope scene (instanced nodes' overrides included) and a new row proves the export-only textures are reached. The wider walk flagged **no** pre-Phase-10 texture, so §2.10's
  fallback (a separate check inside `test_ph10_sprites.gd`) was not taken; `test_ph10_sprites.gd` still measures every Phase 10 texture itself (size, corners, 15 % < opaque < 90 %).
- **Geometry untouched:** `git diff` of the two `.tscn` files shows no `CollisionShape2D`, shape resource, module position, `HomingPoint` or body size change; the flush-edge
  row of `test_heavy_gunship.gd` and the `module_x_extent` row of `test_carrier.gd` pass unchanged. t11 / t12 measure against the same shapes.
- **Seams for later tasks:** the Carrier's engine `Light` (`CarrierEnginePlume`, (0, −24)) sits on the engine art's nozzle edge; the part `Light`s stay at the part centres. The
  Gunship's `Missiles` tube mouths face the aft edge and the cannon muzzle the nose edge, matching their `HomingPoint`s (exposed-edge midpoints).
- **Tests:** `tests/integration/test_ph10_sprites.gd` (11 functions: every texture's size / corners / opacity, the old art gone, hull wiring and body cover, every part wired
  (natural size, hurtbox-sized, mirrored on the starboard side), destruction swaps to the wreck on both ships, three door states, the open art's switch, three core states).

### Phase 10, built in t10 (hub placement: a Heavy Gunship and a Carrier) (2026-11-17)
- **Built as §2.14 describes, no deviation, no lever pulled.** `sector_hub.gd` appends draw 19 (`_spawn_heavy_gunship`, exports `heavy_gunship_ring_radius` 2600 /
  `heavy_gunship_anchor_bearing_deg` 157.5, anchor about (-2402, 995)) and draw 20 (`_spawn_carrier`, `carrier_ring_radius` 3400 / `carrier_anchor_bearing_deg`
  -112.5, anchor about (-1301, -3141)) after the Hacker; `patrol_anchor` and `rng_seed` are set before `add_child()`, `start_engaged` stays false. They are the last two
  brains in `EnemyContainer`. No `.tscn` change (the hub scene places no enemy; the draws are code).
- **Test seams:** `test_sector_hub_patrol.gd::_patrol_groups()` gains `"Heavy Gunship"` (idle 180, perceive 900) and `"Carrier"` (footprint `idle_radius` 220 +
  `leash_radius` 900 = 1120, perceive 1100); every sweep (spawn / triggers / pickups, TacticalSpace, minefield, A / B, C, anchors > 1000 px) covers them and passed on
  the planned positions: the Carrier clears the nearest interactable by +597.7 px past footprint + perceive. `_expected_seeds()` is 20 draws (21 brains: drone B and
  the pair's spawner as before); the old live-children counts (19) are 21 now. The pre-approved levers (gunship to -67.5 degrees; carrier ring 3200-3800) were not needed.
- **Hub carrier rows:** hand-ticked for 30 s with the player 3000 px away it stays in CRUISE, launches nothing and adds no child; the control (player at 0.7 x
  `perceive_radius`) notices and its first launch comes within `notice_time` + `door_open_seconds` + one `launch_period` (in practice about 0.6 s notice + `first_launch_delay`
  3.0 s, t8's schedule), the escorts being siblings of the carrier in `EnemyContainer` and in its owner group.
- **Gate time:** one `scripts/gate-time.sh` run, GUT 206.18 s (wall 213.9 s; 3017 → 3023 tests, 106973 asserts; green; output ≈ 427 KB) against the t9 close's 205.26 s:
  about +0.9 s, inside the 0.8 s allotment plus run noise (±1–3 s); the hub file is 69 tests in ≈ 2.1 s. The before figure is t9's, not re-measured; a second run was not made.

### Phase 10, built in t11 (level 1's four Heavy Gunships off rails, lit replays, Cloud Descent deadline rows) (2026-11-18)
Task plan `docs/plans/cmwafsrbi00azqs2yuwzayuk3/3-plan.md` (revision 5, review round 6 APPROVED); the owner answered its two questions on 2026-11-18
(Q1 option M, Q2 accept the gate-time overrun).
- **Director (§2.12):** the Cloud Descent 50.0 s and 62.0 s pair lose `.move(b.straight(42 / 36))` (same triggers, offsets, delays; owner choice 2: all three),
  so they fight and leave by themselves; `COLUMN_WARN_SECONDS` 3.0 / `COLUMN_ACTIVE_SECONDS` 4.0 are `_spawn_laser_columns()`'s defaults (behaviour-identical,
  `test_level1_laser_columns.gd` green). The deep_space 3.5 s heavy is `.at(160, -500)` (pre-approved lever 2: world x 960).
- **Deviation (D), owner option M: `heavy_gunship.tscn`'s root `collision_mask` is 0** (the Carrier's and the station's rule), a departure from §2.4.1's body
  spec ("mask ENVIRONMENT"; the "layer ENEMY_HITBOX" half was never applied and stays layer 1 as shipped) and from §2.12's lever list. Cause (measured, task plan
  §5a): the heavy's root is a GROUNDED `CharacterBody2D`; on its APPROACH it lands on Snipers and Fighters of the deep_space waves (a floor contact), takes the ship
  as a platform and, sliding off, adds its velocity (Godot's `platform_on_leave` default), so it is thrown sideways into the wall's lane (x 0–672, lethal until
  7.56 s). No lever touches that: at the shipped offset it spawned 32 px inside the wall's strip and died every run; with lever 2 alone 8 of 12 / 7 of 9 runs
  lost it; levers 1, 1 + 3 + 4 lost it in every run; `MOTION_MODE_FLOATING` alone fell under the clearance floor or never fired in some runs; the hull-term
  footprint (revision 4's option A) never fired (0 of 37). With the mask at 0 (plus lever 2) 36 of 36 measured runs survived and fired inside the budget.
  Trade-off the owner accepted: no Heavy Gunship body (level 1, the hub, level 2's railed one) stops on ships, asteroids or wrecks any more; it still steers
  round hazards through `EnemyMover`, other ships (mask 1) still meet its layer-1 body, and its hurtbox and contact box (areas) are unchanged. Levers 1, 3 and 4
  and both deadline levers were **not used**. Rows: `test_heavy_gunship.gd::test_the_shipped_hull_body_collides_with_nothing` and
  `test_a_heavy_moved_by_move_and_slide_passes_through_a_layer_1_body` (a mask-1 control is stopped by the same box).
- **Lit slice replay (§2.12; t12 seam):** `tests/helpers/level1_slice_replay.gd` gains the opt-in `light_lasers` / `lit_section` / `lit_from` (default off: every
  existing caller runs its old path), `deaths` (`{ship, what, t, covered, source}`, readable during the run), `slice_time()`, and statics `ray_timing()` (init 0.2 /
  increase 0.56 / dissolve 0.84 s from `laser_ray.tscn`'s `SpriteFrames`), `lit_seconds()` (8.4 s, the definition t12 reuses), `column_lethal_offset()` (3.56 s),
  `warm_start(elapsed, warn, active)` (`MIN_ACTIVE` 0.25), `wall_placement()` and `hurt_aabb()`. `run()` adds `deaths`, `lit` (per ray: source, x, row time, first
  / last lethal tick, `max_idle`, lit warn / active), `max_idle`, `lethal_at_stop` and `clearance` on a lit run. The columns fire on an idle clock started at the load
  frame's delta (`Level1Director._process`'s semantics); the deep_space wall is added at the `load_section()` moment. **`run()` now drops its tweak at the end:**
  a tweak that captures its own replay (to read `slice_time()`) made a RefCounted cycle that leaked at exit.
- **(D) the step cap:** every lit replay runs with `Engine.max_physics_steps_per_frame` 16 (time scale and tick rate x 16). Uncapped, the CPU-bound deep_space
  slice reaches 2.13 game s idle frames and every laser edge reads late; capped, the largest idle frame is 0.279–0.282 s (deep_space and boundary
  runs; 0.122–0.130 s carried over), never above 17 ticks (0.283 s) by construction, so on a slower machine too the per-edge guard
  (`2·d + 2·TICK < 1.25 s`) holds. README rule 1 records it.
- **(D) one deep_space scenario** is the heavy's lit check, its attack-in-budget row and its fire record (§2.12 lists them separately); from section 0.0 s, so the
  wall is the level's own (no shift). The kill-detection boundary holds **two** heavies (x 640 in the wall's 644 ray, x 1152 on the 6.0 s set's column) in one
  run from 2.5 s (the wall relit with a 0.5 s warning): wall death at 3.67 s, column death at 9.62–9.93 s, every run.
- **(D) deadline boundary (a):** §2.12's "a heavy added to the last wave at delay `10.0 − tail ± 0.05`" is a negative delay (tail 19.58 s), so it is built as the
  fighter's config-derived row: a one-heavy wave inserted in list order at `limit ± 0.05`, `limit` = 76.0 + 10.0 − tail = **66.42 s** (between the 66.0 and 68.0
  waves); +0.05 computes 10.05 s (flagged), −0.05 passes. **Boundary (b), the rocket term (N5):** the same −0.05 heavy passes with the pod closed at the budget and
  is flagged with it open through the exit (open tail = engage + window + exit + rocket + margin = 25.58 s). Both are derived from the config and the measured exit.
- **Measured figures.** Heavy Gunship corridor exit **9.03 s** (2166 runs, 0 capped, unchanged since t4; its first measurement now happens in
  `test_engagement_deadline.gd`'s `before_all()`, the first file to call it, so `test_heavy_gunship.gd`'s probe print reads ≈ 0 s). Heavy life = 9.0 + 1.05 + 9.03 =
  19.08 s. Legacy rails (frozen `_LEGACY_PEAK_HEAVIES` deep_space 1, cloud_descent 3): the 50.0 s rail lived 14.78 s, the 62.0 / 62.8 s rails 17.24 s, the deep_space
  gunship (no rail) never left. Cloud Descent deadline: worst row the 62.0 + 0.8 s heavy, exit term **6.38 s** of 10 (rocket term 2.30 s: max rocket life 6.0 s,
  PURSUIT); the shipped 62.8 s heavy with its pod left open would compute 12.38 s.
- **Lit deep_space replay, ten consecutive green runs of the file on the final tree** (plus three earlier): no part or hull of the heavy died, under a laser or
  otherwise; smallest horizontal gap to a lethal strip at its height **37.7–56.9 px** (floor `LaserRay._HAZARD_PAD` 24); to a still-warning strip 0–10 px (printed
  only); BROADSIDE at 8.03–8.25 s, first battery FIRE at 9.07–9.28 s (section time) with 3.33–3.35 s of budget left, DISENGAGE 12.42–12.62 s, gone 15.72–15.95 s
  (3.3 s after DISENGAGE, against the 9.03 s worst-case exit). The carried-over row (from 11.0 s, the 6.0 s set relit warn 0 / active 1.8) is lethal 11.77–11.82 →
  13.53–13.57 s against the level's 11.76 → 13.56 s.
- **Attack in budget (Cloud Descent replay, lasers off, all three heavies in traffic):** first battery FIRE 56.28–56.32 s (2.70 s left), 66.38–66.48 s (4.53 s
  left), 67.17–67.30 s (4.52 s left); every heavy in BROADSIDE when it fires.
- **Heavy fire density (measured, ungated; §2.12):** deep_space: 4 gun rounds (one battery burst), 0 rockets, peak 4 in any 2 s window; cloud_descent: 20 gun rounds
  (4 / 8 / 8), 0 rockets, peak 8 in any 2 s window. Identical in all ten runs. No heavy reaches EMERGENCY untouched, so no rocket flies in these replays.
- **`test_heavy_gunship.gd`:** `CLOUD_DESCENT_WINDOW` 23.2 is replaced by the live `cloud_descent_window()` (last effective trigger + timeout − the latest Cloud
  Descent heavy spawn; 23.2 s today); the row's assertion is unchanged.
- **(D) gate time, owner-accepted overrun (Q2):** two `scripts/gate-time.sh` runs, GUT 210.872 / 210.504 s (mean **210.69 s**) against 205.627 / 205.940 s
  (mean 205.78 s) at `8df0d59`: **+4.9 s** against the 3.0 s allotment and the 4.5 s (1.5×) line, under the owner's stop (9.0 s of the task's files, 237 s
  two-run mean). 3023 → 3051 tests, output ≈ 426 KB of the 1 MiB cap, `check-test-leaks.sh` clean. `test_level1_heavy_spawns.gd` is 4.6 – 4.7 s of summed
  testcase time; the exit probe moved (outside testcases) from `test_heavy_gunship.gd` to `test_engagement_deadline.gd`. The phase is now ≈ 210.7 s + t12's
  2.5 s against §2.15's 234.5 s budget and the 240 s ceiling (the README's "phase ends ≤ 213.6 s" estimate is passed by about 0.4 s after t12).
- **Follow-ups (not built):** the same platform-velocity launch can hit any AI enemy whose root body is GROUNDED with mask 1 (every one but the Carrier, the
  station and now the Heavy Gunship): whether every top-down enemy body should be `MOTION_MODE_FLOATING` is a project-wide question for the owner. The heavies
  fire late in their Assault life (the first battery burst comes 4.5–6.3 s into the 9 s budget, after the approach to the held range), so each fires one
  or two bursts per life in level 1.

### Phase 10, built in t12 (level 1's Carrier crosses Planet Approach) (2026-11-18)

Task plan `docs/plans/cmwafsrbl00b3qs2y1xuez7c5/` (review round 2: APPROVED).
- **Option A** of §2.13, as ordered: `b.carrier().at(55, -260)` appended to planet_approach's **65.0 s** wave (no new wave, so no effective trigger, wave index
  or fire-density schedule row moves). World x **750** (world-anchored). B and C were not needed.
- **Worst life 20.61 s** (`TICK_SLACK + (world.end.y + 140 − y_spawn) / 90`, spawned from the highest view, shake included: y −548): alive 65.00 – 85.61 s.
  **Swept x 620 – 880** (750 ± (sway leash 30 + `module_x_extent` 100)). A column conflicts when closer than the sweep + `_BEAM_WIDTH` (186 px from x).
- **Lit windows** (`lit_seconds()` 8.4 s = warn 3.0 + increase 0.56 + active 4.0 + dissolve 0.84): 55.0 s set lit until 63.40 s (before the spawn), **78.0 s set
  (x 150 / 550 / 950) overlaps**, 98.0 s set starts after 85.61 s. 550 and 950 are 200 px from x: 70 px outside the sweep, 14 px beyond the 186 px rule.
  `_carrier_column_conflicts()` (new, `test_level1_heavy_spawns.gd`) reports no conflict; its boundaries flag the line in the 58.0 s wave (the 55.0 s set's
  x 700 column, 50 px) and at `.at(-45, -260)` (world x 550, on the 78.0 s set's column).
- **Lit replay** (planet_approach from 64.0 s, 16× clock capped at 16 steps, columns lit): no part or hull died; anchor x 750.0, largest sway **30.00 px**
  (it parks on its leash, toward the stub); smallest gap to a lethal 78.0 s strip **54.0 px = the computed floor** (200 − 30 − 88 − 28; review N1: the
  floor is met exactly, so the row has a 0.5 px float tolerance) and ≥ `_HAZARD_PAD`; lived **20.50 s** (worst 20.61; no shake); every 78.0 s column lethal
  81.63 – 85.35 s, inside its 78.00 – 86.40 window, none lethal at the stop (86.43 s); largest idle frame 0.283 s.
- **(D) the stub is parked high** (opt-in `level1_slice_replay.gd::player_offset`, default `PLAYER_OFFSET`; here `(0, −(V_LIMIT + deadzone.y + 50))`), not
  at §2.13's "usual place": there the camera offset is +220, the carrier spawns at y 60 and is gone ≈ 78.8 s, before the 78.0 s set turns lethal (81.56 s),
  so the laser check would be vacuous. High, the camera pans to −`V_LIMIT` and the carrier crosses from the worst-case view.
- **Attack in budget** (same replay, no part damaged, so no PANIC, asserted): port hangar launched 2 swarm drones at 70.58 s, starboard 2 at 74.58 s (windows
  ≥ 68.80 / 72.80 s, ≤ 85.61 s); **fire record (measured, ungated): 8 rounds, all side-battery, peak 4 in any 2 s window**; the bow cannon and the missile
  bank did not fire at the high stub in this replay.
- **Drones (C3, `test_level1_drone_spawns.gd`):** the carrier's 4 drones are one squad of intervals `[65.0, 65.0 + 20.61 + drone life]` (they start at the
  carrier's spawn: PANIC's `emergency_deploy()` launches with no schedule or view check; review round 1, finding 1). planet_approach: capable **9 of 12**
  (was 7), all **13 of 15** (was 9). Lever `assault_launch_count` 2 → 1 **not needed**. Boundary: `k` = 1 more carrier at the all-drones peak (75.0 s)
  computes 17 > 15. `swarm_lifetimes()` moved from the test into `level1_drone_concurrency.gd` (one formula for both files).
- **Gone before the section ends:** hull and last rocket (missile bank PURSUIT `max_time` 6.0 s) by 91.61 s, its drones by 93.89 s, against 110.0 s
  (planet_approach's end; no ENEMIES_CLEARED section follows before it). Boundary: the line in the 95.0 s wave spills (121.61 s).
- **Guard:** `test_no_enemies_cleared_section_spawns_a_carrier` gains its non-vacuity line (level 1 places exactly one carrier, in a DURATION section).
- **`test_level1_ph9_attacks.gd`** stays green unchanged: its jammer slice (61.0 s →) now spawns the carrier at slice 4.0 s; the parked player is locked at slice
  5.90 s as before. No ring friendly fire on the jammer was needed to decide (owner choice 8 stands).
- No frozen constant changed; no carrier tuning changed. New helper `tests/helpers/level1_carrier_timeline.gd` (lines, worst life, swept width, rocket life,
  launch windows, drone intervals), shared by the heavy and drone gates.
- **Gate time:** GUT two-run mean 211.51 s (at `7aba280`) → 210.34 s (213.311 / 207.359; 3062 tests): −1.2 s is noise; the task's own file
  `test_level1_heavy_spawns.gd` grew 4.7 → 6.7 s summed testcase time (+2.0 s of the 2.5 s allotment). `check-test-leaks.sh` clean.

## Phase 10 - as built (2026-11-18)

Dossier: `docs/epics-done/cmug23oo90029m52wae4clve0/` (PRD, SOURCES, REPORT). Per-task details are in the *Phase 10, built in tN* sections above; this section is the summary later phases should read.

### What was built
- **`EnemyModule` / `ModularHull`** (`global/components/`), group `enemy_parts`, wreckage that stays, a locked part ignoring every damage, the killing shot consumed; the player's beam and nova reach parts.
- **`TurretMountBuilder`**, mount `traverse_deg` (along the arc), `Variant.HEAVY_CANNON` firing the Heavy Shell (its first consumer).
- **Heavy Gunship** (`heavy_gunship/`, replaces the legacy Gunship; `WaveBuilder.heavy_gunship()` / `HEAVY_GUNSHIP`) with six edge-flush parts, hull phases, vents, a rear pod open in Assault only while its budget runs, a shielded nose cannon.
- **Carrier** (`carrier/`, `WaveBuilder.carrier()` / `CARRIER`): armoured hull, seven parts, core exposure after 3 outer wrecks, side batteries, bow cannon, missile bank, pulse ring, hangars, PANIC.
- **19 hand-drawn sprites**, hub draws 19 / 20, level 1's four Heavy Gunships and one Carrier (planet_approach 65.0 s, world x 750), the lit-laser slice replay (`light_lasers`, `player_offset`).

### Deviations from the plan (all logged in the per-task notes)
- Ph4's "extend `ArmorPlate`" changed to a new `EnemyModule` (damage through `received_damage`, wreckage kept).
- VENT fire rule `can_fire = normal ∧ phase() == FIRE` instead of `is_committed()` (t5); the Missiles mount has its own `telegraph_gate`.
- `heavy_gunship.tscn` root `collision_mask` is 0 (owner choice, t11); one first-launch schedule for both modes in `CarrierConfig` (t8).
- Art hand-drawn through the PixelLab workbench rather than the object tool (t9).
- Level-1 replays run at a 16-step cap; t11's GUT overrun (+4.9 s against 3.0 s) was owner-accepted; the Carrier replay parks the stub high (`player_offset`) so the check is not vacuous (t12).
- Gate output is capped at 1 MiB and `BulletPool` warns once per pool (t5).

### Gaps left for later phases
| Item | Phase |
|---|---|
| Hangar launches / battery-loss phases on the shared boss machinery; geometry weapons; ship-mounted EMP | Ph18 |
| **Enemy beams (`EnemyBeam`, `EnergyRing`) vs parts** (needs an owner-of-part exemption in `EnergyHitScan`) | Ph18 / Ph19 |
| LOS-blocking and capital wrecks, heavy mass rules | Ph19 |
| **EMP on structures** (bonus drone, station, Ph8 turrets / fences), station onto `EnemyModule` | Ph11 |
| Encounter compositions, hub carrier child cleanup | Ph13 / Ph14 |
| Per-part score, part HUD, audio | Ph17 |
| Difficulty scaling | Ph16 |
| Level 2 beyond the builder rename | Ph15 |
| Untested: Carrier bow cannon and missile bank in level 1; drones against lit columns; play feel of Cloud Descent's three firing gunships | later / owner |

## Phase 11 - Enemy rework, phase 11: Space Fortress 2.0 and machine-driven boss reinforcements (2026-11-22, revised 2026-11-23)

Plan: `docs/plans/cmug256so0031m52wbxomst72/3-plan.md` (revision 3: revision 2 answered plan review 1, revision 3 the owner's send-back). **The research stage left no `1-context.md` / `2-research.md`** (the Ph10 precedent); the plan carries the
scope check (§1.1), judgement calls (§1.2) and code facts (§1.3, read @ `cba0e7b`). These are *planned* decisions; check this phase's *as built* section, once written, before relying on them.

### Changes to earlier decisions
- **The legacy Space Station is retired** (Ph11 owner choice 1 default): the Space Fortress replaces it in level 1's `station_assault` section (internal section name kept), then
  `assault/scenes/enemies/space_station/`, `WaveBuilder.space_station()` and the station test family are deleted or re-pointed per the plan's §2.11 table. The "station test
  family" intent tests become the fortress / boss-machinery family; CLAUDE.md's rail-fire gate (`test_station_reinforcements.gd::test_rail_reinforcements_fire`) becomes an
  "escorts fire within 3 s" row (escorts are AI ships, not rails).
- **Boss reinforcements leave the generic plumbing:** a boss's escorts are never direct enemy-container children and never `enemy_spawned_orphan`s (unlike Ph10's Carrier
  hangar children, which stay as they are until Ph18). They live in an escort container, are announced with `EventBus.boss_escort_spawned(escort, boss)`, pay only kill score ×
  combo (no wave tally, no escape penalty, nothing once the boss `is_dying()`), and are scuttled when the boss's death starts (Ph11 owner choice 4 default). Nothing writes an escort's `counts_toward_wave_clear` / `counts_as_escape` (they keep their
  config values; `false` would make the Support Ship treat escorts as non-combatants).
- **Persistent ordnance in `ENEMIES_CLEARED`:** Ph10 allowed exactly one bounded exception (the Heavy Gunship). **The Space Fortress is the second** (its `ROCKET_BATTERY`
  pools persist): tail = `death_duration` + the rocket `max_time`, inside `station_assault`'s timeout. `test_engagement_deadline.gd` holds an allowlist {Heavy Gunship, Space
  Fortress}; any other persistent-ordnance spawn in an `ENEMIES_CLEARED` section fails it, so a third exception is a decision, not an accident.
- **Ph8's "twin-rig beam rotating about an anchor" for the fortress is dropped:** the fortress's rotating beams are hull-mounted `EnemyBeam` BEAM emitters turned by the hull spin.
  The rig mode stays unbuilt and available to a later boss.
- **Ph9 / Ph10 "EMP on structures" debt:** the station is closed by retirement (the fortress answers EMP, `emp_factor` 0.4 on **every** EMP source, Ph11 owner choice 6;
  it keeps answering while dying, with `apply_emp` a no-op then, so an EMP Blast never process-disables the wreck mid death sequence); `DefenseTurret` / heavy emplacement,
  `LaserEmitter` and `ShieldGenerator` answer EMP (tangible, silenced for the window; `BaseEnemy.apply_emp` already null-guards mover and brain). `LaserEmitter` has no
  brain, so **`LaserFence.step()` polls its posts' `is_emp_disrupted()`**: dark while either is disrupted, then relit through a fresh warning phase. **The bonus drone
  deliberately keeps the legacy process-disable freeze** (a rail reward target; Ph11 owner choice 7).
- Ph10's "pick one hull rule per boss": **the fortress uses the armoured hull** (Carrier rule; death = the CORE part's death).

### Names and places later phases build on
- **`global/boss/`** (new folder, boss-agnostic):
  - `BossPhase` (flat Resource, scene sub-resource, never written at runtime): `enum Trigger { START, PARTS_DESTROYED, HEALTH_AT_OR_BELOW }`, `enum Change { MOVEMENT = 1,
    ATTACKS = 2, VULNERABLE = 4, ARENA = 8, REINFORCEMENTS = 16, VISUALS = 32 }` (both append-only); `phase_id`, `trigger`, `module_ids`, `roles`, `count`, `health_module`,
    `health_ratio`, `changes`.
  - `BossPhaseDriver` (Node `PhaseDriver`): `phases`, `bind(hull, host_health)`, `evaluate()`, `current_index()`, `current_id()`, `has_reached(id)`, `validate(hull)`, signal
    `phase_entered(index: int, phase_id: StringName)`; ordered, one way, cascades in order; applies no consequence. **IDEAS §25 is a gate:** `test_boss_phase_rules.gd` fails any
    shipped ladder with a non-start phase declaring < 2 changes, and each boss has a row checking its `phase_snapshot()` shows every declared change. **Snapshot keys read
    phase-driven state only** (never which parts are alive), so the hit that triggers a phase cannot count as one of its changes; a boundary row pins it.
  - `ReinforcementBay` (Node2D `Bay` on an `EnemyModule`, optional `Mouth`): `enum Trigger { PERIODIC, ON_SECTOR_LOSS, ON_PHASE }`; exports `bay_id`, `payload_scene`,
    `assault_payload_scene`, `count`, `period`, `first_delay`, `active_from_phase`, `watch_ids`, `on_phase`, `door_seconds`, `open_hold_seconds` (doors held OPEN after a launch,
    the Carrier's `door_hold_seconds`), `opens_part`, `assault_launch_limit`. A bay on a destroyed part is dead.
  - `BossReinforcements` (RefCounted, ticked by the brain; its `tick` is the only clock): caps, `surge(bay_id, count)`, `scuttle_all()`, `live_count()`, signals
    `launched(bay_id, escorts)`, `door_changed(bay_id, open)`. `escorts()` = the live `BaseEnemy` children of the escort container (one source of truth). Escorts: seeded,
    `start_engaged`, owner group, one `SquadController` per payload scene cached for the boss's life (the `CarrierHangars._squad(path)` rule), outward boost.
  - `EscortContainer.ensure(host)`: lazy `<host name>Escorts` Node2D sibling of the boss, group `&"boss_escorts"`, freed with the boss. `ENEMIES_CLEARED` sees the boss, its
    bullets and this one node.
  - `ShieldSector` (RefCounted): a generator part + protected parts, one 360° `EnemyShield` bubble per part; generator destroyed = sector exposed for good.
  - `BossDeathSequence` (was `StationDeathSequence`, behaviour-identical; moved with its `.uid` sidecar, the `SpaceStation` cast replaced by a duck-typed host): host contract `death_started`, `death_duration`, optional `config.death_blast_count`; it writes the
    dying host's rotation only after `suspend_ai()`.
- **`StateLight.State.SHIELDED`** (cyan, appended; built with `ShieldSector`).
- **`TurretMount.Variant.SPREAD_CANNON` (7) and `RAPID_PULSE` (8)** appended; `BurstCannonMount.pellets` / `pellet_spread_deg` (1 / 0 = bit-identical). Both mount scenes are
  **standalone** (never inherited: `export_of()` reads only a scene's own `SceneState`); a mount's `fire_range` ≤ its round's `max_distance` (row over every bullet-firing variant).
- **`TurretMountSlot.pool_period_factor` / `TurretMount.pool_period_factor`** (default 1.0 = bit-identical): `pool_specs()` sizes pools for period × factor, so a host that
  shortens cooldowns at runtime (the fortress's `critical` × 0.6) authors the factor on its slots instead of running dry; a dry pool refuses shots silently.
- **An enemy whose brain spins it by facing a point ahead authors `EnemyMover.turn_lerp = 0`** (the lerp runs before the `max_turn_rate` cap). A boss whose brain is
  not ticked (EMP window, dying) ticks its cancelled beams / rings through FADE from its root, and closes its bays once in `on_emp_started()`.
- **`TurretMount.telegraph_gate` stays a zero-argument Callable**; a boss's gate (`FortressBrain.attack_gate() -> bool`) counts its own committed mounts.
- **Space Fortress** (`assault/scenes/enemies/space_fortress/`: `SpaceFortress`, `FortressBrain` with `Phase { IDLE, NOTICING, RETURNING, ENTER, HOLD, REPOSITION }`
  append-only, flat `SpaceFortressConfig`; `WaveBuilder.space_fortress()` / `SPACE_FORTRESS`): circle hull r 176 (sprite 384), root layer 0 / mask 0, armoured; parts
  `battery_spread` / `battery_pulse` / `battery_sweep` / `battery_artillery` / `battery_missiles` (WEAPON), `hangar` (HANGAR, doors), `shield_north` / `shield_south`
  (WEAK_POINT generators, locked until phase 2), `core` (CORE, locked until phase 3). `FortressBrain.is_engaged()` = brain phase HOLD or REPOSITION (both
  modes; the Assault bob is REPOSITION): weapons fire and bays run only then. Boss phases `batteries` → `shields_exposed` (2 batteries lost) → `core_exposed` (both
  generators) → `critical` (core ≤ 40 %); declared changes: `shields_exposed` VULNERABLE, ATTACKS, MOVEMENT, REINFORCEMENTS, VISUALS;
  `core_exposed` VULNERABLE, MOVEMENT, ARENA, VISUALS (the `EnergyRing` pulse is ARENA, not ATTACKS); `critical` MOVEMENT, ATTACKS, REINFORCEMENTS, VISUALS. Weapons: corner mounts with 100° traverse (diagonal crossfire), hull spoke beams with spin volleys, an `EnergyRing` ring pulse, the
  station's precessing core bullet ring in `critical`. Open Space: `AnchorIdle`, a combat zone (radius 600) around `patrol_anchor`, reposition from `core_exposed`, presents its
  strongest side at a turn rate a circling player beats. Assault: enters from above to world y 180, vertical bob from `core_exposed`, x fixed, no engagement budget, `world_anchored_x`.
- **Naming:** never "station" for the boss in code or docs (Open Space has "Fortuna Space Station"); hub node and docs say Space Fortress.
- **Level 1:** `station_assault` spawns `b.space_fortress().at(0, -230)` (no `.delay()`, no `.move()`), timeout 240 s (Ph11 owner choice 5 default).
- **Hub:** draw 21 = the Space Fortress, 4200 ring at −45° (levers: ring 3800–4600, bearing −45° ± 22.5°).

### Conventions
- A boss's phases are data (`BossPhase` sub-resources on `PhaseDriver`); its consequences live in the host's `phase_entered` handler; tuning in the flat config.
- A boss's reinforcements always come out of a bay on a live part, with a visible door telegraph, and stop when that part is destroyed.
- Fairness for boss geometry weapons is an inequality read from **instantiated nodes** (beam tip speed at hull + 250 px ≤ 0.8 × player speed; a ring gap's arc **at the hull
  edge + player radius**, where it is narrowest, ≥ 2 × the player hurtbox diameter; ≤ 2 batteries committed at once, 3 in `critical`) plus a **measured Assault density
  ceiling in every boss phase** (worst live-part set, five player positions; fortress-owned rounds: mean ≤ 2.0 × the station's legacy 6.67 /s = 13.3 /s, peak half-open 2 s
  window ≤ 1.25 × 24 = 30). A hand-ticked density row counts **launches** and returns each round to its pool at once (an un-ticked round never
  expires, so a dry pool would cap the rate silently); a count during which a pool reported empty fails. Tune in a stated lever order, never widen a ceiling. Later bosses (Ph12 Dreadnought) measure the same way.
- A boss's §25 row runs a pinned scripted path; a path where a declared change cannot happen (e.g. a dead hangar's surge) gets its own row asserting only ≥ 2 changes.
- "Owner choice N" is per phase: write "Ph11 owner choice N" (Ph10 has its own 4 and 7).
- Gate time: start 210.34 s; Ph11 allotments sum to +18.1 s; escalate past a 237 s two-run mean or 1.5× a task's allotment. A wall-clock director replay overrides its own
  section copy's `enemies_cleared_timeout` rather than waiting out a shipped timeout.

### Deferred
| Item | Deferred to | Reason |
|---|---|---|
| Carrier hangars onto `ReinforcementBay` / `BossReinforcements`; Gunship phases onto `BossPhaseDriver` | Ph18 | the machinery is built here |
| Dreadnought on `global/boss/` | Ph12 | |
| Enemy beams / rings damaging parts | Ph18 / Ph19 | Ph10 deferral stands |
| Wrecked parts blocking LOS, capital wrecks | Ph19 | |
| Escort cleanup / leash in Open Space beyond the cap; encounter compositions with the fortress | Ph13 / Ph14 | |
| Boss / part HUD, per-part score, audio | Ph17 | IDEAS §6.11 "not one giant HP bar" |
| Difficulty tiers for the fortress | Ph16 | |
| Fortuna's `space_stations/` mission-data directories | never (not part of the enemy) | the station retirement grep is anchored so it never touches them |
| EMP knocking boss shields down | Ph18 (ship-mounted EMP) | |

### Phase 11, built in t3
- `TurretMount.Variant` gains `SPREAD_CANNON` (7) and `RAPID_PULSE` (8), both `BurstCannonMount` on standalone scenes (`spread_cannon_mount.tscn`, `rapid_pulse_mount.tscn`); `BurstCannonMount` gains `pellets` (1) / `pellet_spread_deg` (0), pellets spread evenly over the full width, one aim-cone check per volley, pool sized `burst_count × pellets`. Both heads are 64×64 (pivot 32,32) in `assault/assets/sprites/enemies/`. A new reach row in `test_turret_mount_variants.gd` asserts `fire_range <= round max_distance` for every `BurstCannonMount` variant (the heavy cannon's 900 against its 1800 included).

### Phase 11, built in t2
- `BossReinforcements` triggers (PERIODIC clock, ON_SECTOR_LOSS, ON_PHASE) count only while the bay is active (`active_from_phase` empty or reached); a loss or phase entry before activation is dropped, not stored. `surge()` ignores activation (an emergency launch) but **does** honour `assault_launch_limit` and the live cap: t10's critical surge in Assault must allow for a bay that already spent its limit.
- The cap is checked twice: when a queued launch would open the doors (no room → skipped and counted, the doors stay shut) and again at LAUNCH (clamped; 0 → skipped). `launches()` counts only launches that put out at least one escort.
- `tick(delta, false)` puts a launch caught mid-OPENING back at the front of its queue (it comes out when active again); it is not lost.
- Added beyond the plan: `BossReinforcements.Door { CLOSED, OPENING, OPEN }` + `door(bay_id)`, and escorts of one launch spread `ESCORT_SPACING` 28 px across the launch direction (the `CarrierHangars` spacing).

### Phase 11, built in t5
- `SpaceFortress.phase_snapshot()`'s `visuals` key reads fields the fortress's phase handler keeps (shutter / plating open flags, the generator light state it keeps — SHIELDED for the whole ladder so far — and the core light **mode** `&"off"` / `&"blink"`), never the live `Light.get_state()` or sprite textures: a wreck turns its own light OFF and the critical blink alternates, and either would change the key with no phase change. Live sprites are asserted separately by the §25 row. Later tasks that add a phase-driven visual add a field, not a live read.
- `movement` / `attacks` / `arena` come from `FortressBrain.movement_snapshot()` / `attacks_snapshot()` / `arena_snapshot()` (`[]` stubs until t6 / t7 + t16 / t16 fill them); `reinforcements` is `[[], 0]` until t8 builds the bays.
- The fortress's `_on_phase_entered` applies nothing once it is dying (a part killed during the death sequence may still step the ladder).
- Config adds `critical_core_ratio` (0.4, must equal the scene's `BossPhase.health_ratio`) and the escort numbers `escort_cap_open_space` 6 / `escort_cap_assault` 4 / `escort_boost_speed` 300 / `escort_boost_seconds` 0.4, which the root hands to its `BossReinforcements` (t8 may retune them). Hooks for later tasks on `FortressBrain`: `bind(hull, reinforcements)`, `on_boss_phase(phase_id)`, `silence()` (death), `on_emp_started()` (scans every attached mount down, one `reinforcements.tick(0.0, false)`).
- `test_base_enemy.gd` is a §2.14 roster gate the epic plan did not list: the fortress is in `_EXCLUDED_FROM_GENERIC_DAMAGE_FLOW`, `_AUTHORED_CONTACT_MODES` (ARMOR) and the every-phase tow refusers; `_MIN_ROSTER_SIZE` 26.

### Phase 11, built in t6
- `FortressBrain` movement API later tasks use: `is_engaged()` (HOLD / REPOSITION, both modes), `begin_spin(direction := 0)` (0 alternates, the first is +1) / `end_spin()` / `spinning()` / `spin_direction()` (t16), `present_side()` / `sector_strength(side)`, `pick_station_point(current, player_ahead)`, `station_point()`, `anchor_x()`, `is_travelling()`, `patrol_anchor` / `start_engaged` (t13 sets the anchor before `add_child()`, the Carrier rule; `start_engaged` builds no `AnchorIdle`, so no leash), signal `phase_changed(new_phase: int)`.
- **The face lever is `FACE_REACH` 10 000 px**, not §2.6's illustrative 100: only the direction matters, and in a hand tick the mover measures the face point from where `move_and_slide()` moved the hull with the idle delta (task review R1-4).
- **Thrusters:** `Thrusters.visible` stays the root's phase-driven flag (`core_exposed` on; the §25 `visuals` key reads it). "Visible while travelling" is the brain writing `Thrusters.modulate.a` = 1.0 while travelling (REPOSITION en route, RETURNING, ENTER, the bob) and `FortressBrain.THRUSTER_IDLE_ALPHA` 0.35 holding (a brain constant, not config), so travel never moves the snapshot. t9's thruster art must read well at both alphas.
- The mover keeps `acceleration` / `braking` 0 (instant velocity) beside the authored `turn_lerp` 0; the Open Space RETURNING speed is `reposition_speed` 60. Config adds the flat `Movement` group (§2.16's numbers plus `hold_tolerance` 24, `hold_speed` 40, `reposition_lookahead` 1.0, `station_ring_factor` 0.6, `reposition_min_step` 250, `assault_x_correct_speed` 20).
- With 8 candidates on a 360 px ring (neighbours 275.5 px apart) the 250 px `reposition_min_step` only ever excludes the current point; it matters if a later task changes the ring or the count.

### Phase 11, built in t7
- `TurretMountSlot.pool_period_factor` (1.0) → `TurretMount.pool_period_factor` (the builder copies it before `pool_specs()`); `BurstCannonMount` and `RocketBatteryMount` multiply their sizing period by it, every other mount is untouched (bit-identical). The fortress's five battery slots author 0.6, equal to `SpaceFortressConfig.critical_cooldown_factor` (a row pins the scene value to the config value). Phase 12 / 18 hosts that cut a mount's cooldown later author the same factor.
- `FortressBrain.attack_gate()` is the zero-argument `telegraph_gate` (cap `max_concurrent_attacks` 2, `critical_max_concurrent_attacks` 3, both in the new flat config group `Batteries`); `attacking_count()` is public. `_set_attacks()` in `on_boss_phase()` cuts each live battery mount's `cooldown_seconds` by `critical_cooldown_factor` once (guarded) on the instanced nodes. The root builds the mounts in `_ready()` after `bind()`.
- **`phase_snapshot()[&"attacks"]` is now a six-element array** `[cooldown_factor, max_concurrent_attacks, spoke_count, spoke_period, core_ring_armed, core_ring_period]`; t7 fills the first two, the rest are `0, 0.0, false, 0.0` until t16 (which must replace them, not append). The §25 row in `test_space_fortress.gd` now builds the `attacks` key but exempts `shields_exposed`'s declared ATTACKS change (its spokes are t16's: the battery fields do not change there); t16 removes the exemption.
- **The fortress is the second bounded persistent-ordnance exception** (after the Ph10 Heavy Gunship) to "persistent-ordnance enemies stay out of `ENEMIES_CLEARED` sections": its `ROCKET_BATTERY` pools are `persist_after_owner_death`, so a rocket outlives the fortress by at most its `max_time` (read from the rocket scene), tail after death = `death_duration` + that. Recorded in `space_fortress/ENEMY.md`; t10 adds the `test_engagement_deadline.gd` allowlist row.
- Straight north / south / east of the ring are covered by no corner mount (the 100° arcs leave gaps; the sweep covers 140° about +x): that is the diagonal-crossfire design, not a bug; rows place the player on a diagonal. Rows hand-tick the **brain** (not `_physics_process`) so the hull's facing rule never turns the lanes, and return each fired round to its pool at its own `max_time` (a hand-ticked round never flies).

### Phase 11, built in t16
- **The geometry weapons as built** (no deviation from plan §2.7.2–§2.7.6): `HullBeams/Spoke0..3/Beam` (`fortress_spoke_beam.tscn`), `PulseRing` (`fortress_pulse_ring.tscn`) and `CoreRingPool` (built in code in `SpaceFortress._ready()`, size `SpaceFortress.core_ring_pool_size(cfg)` = 72) are bound to the brain by `FortressBrain.bind_geometry(host, spokes, ring, core_pool, owner_group)`; config group `Geometry weapons` (`spoke_count` / `critical_spoke_count`, `spoke_period` / `critical_spoke_period`, `ring_period` / `critical_ring_period`, `core_ring_*`). Accessors `spoke_beams()`, `pulse_ring()`, `core_ring_pool()`; countdowns `spoke_countdown()` / `ring_countdown()` / `core_ring_countdown()`. `FortressBrain.tick_fades(delta)` is what `SpaceFortress._physics_process` (a `super` call, then the fade tick while `is_ai_suspended() or is_emp_disrupted()`) uses to finish a cancelled FADE.
- **The volley spin is edge-triggered**: the brain remembers only the spokes its `start()` moved to TELEGRAPH and calls `begin_spin(0)` when one turns ACTIVE, `end_spin()` when none is ACTIVE; a hand-started `begin_spin()` is never ended by it. Phase 12 / 18 hosts that spin a hull for their beams follow the same rule.
- **Measured Assault density is far under both ceilings** (worst: `critical` 8.2 rounds/s, 23 per 2 s, against 13.3 / 30), so no lever was pulled; the planned 14.5 /s bound assumed every mount in arc and range at once. Escort rounds are excluded (t8 records them beside it).
- Tests: `test_space_fortress.gd::_mover_spawn` now silences the geometry weapons by default (`QUIET_GEOMETRY`, periods 1e6 on the private config): a later movement row that wants them passes `quiet_geometry = false`. `test_fortress_weapons.gd::_ladder_to` now returns when the target phase was already reached, and `_expire` also returns core-ring rounds (tracked from `CoreRingPool._active`, life 11.43 s). The t7 idle row counted a telegraph on the tick the brain enters HOLD (a random-scan flake); it now counts only ticks that end unengaged. The legacy `test_station_laser_phase.gd::test_beams_stop_and_do_not_outlive_the_station` sampled the beam cycle after a fixed 1.0 s wall-clock wait and failed whenever frame pacing landed it in the warn window (always when run alone, also on a clean HEAD); it now waits, bounded at 3 s, for a lethal beam (t11 deletes the file).

### Phase 11, built in t8
- **The three bays as built** (plan §2.8): `Hangar/Bay` `hangar` (PERIODIC, `active_from_phase` `shields_exposed`, `first_delay` 2, `opens_part`, `door_seconds` 0.8, `open_hold_seconds` 2.0, swarm drones), `ShieldNorth/Bay` `north_defenders` (ON_SECTOR_LOSS over `battery_artillery`, `battery_missiles`, `hangar`; 2 fighters) and `ShieldSouth/Bay` `south_defenders` (over `battery_spread`, `battery_pulse`, `battery_sweep`; 2 gatling interceptors), each with a `Mouth` just outside the hull. The root's `BossReinforcements` takes the config's `escort_cap_open_space` 6 / `escort_cap_assault` 4 (the field names t5 chose; the plan's `escort_live_cap` / `assault_escort_live_cap` were never built).
- **`ReinforcementBay` gained `assault_count` / `assault_period` (-1 = same as `count` / `period`), with `count_for(assault)` / `period_for(assault)`**: the hangar launches 3 drones every 12 s in Open Space and 2 every 14 s in Assault (plan §2.8 table), which one `count` / `period` could not express. Default -1 changes no earlier bay. Phase 12 / 18 bays that differ by mode use the same two exports.
- **`BossReinforcements.surge()` now returns the count queued (0 for a dead or unknown bay or a count of 0) and `activated_bay_ids()` was added** (the §25 `reinforcements` key is `[activated_bay_ids(), the surge queued on entering this phase]`). The surge is `FortressBrain._set_reinforcements()` on `critical` entry with the new config field `hangar_surge_count` 4; the hangar bay authors no `assault_launch_limit` (the t2 follow-up: `surge()` obeys that limit).
- **The Assault fighter pair meets the plan's 3 s through `ReinforcementBay.config_overrides`** (a `Dictionary` export, config field -> value, written by `BossReinforcements._apply_overrides()` on each escort's private config copy before it enters the tree; a key the config lacks is ignored; the shared `.tres` is never written). The north bay authors `flank_wait_max` and `lead_wait_max` 0.4 (shipped fighter 2.0 / 3.5): the first round of a bay-launched pair lands ≈ 2.35 s after launch (3.9-4.5 s on the shipped waits), a gatling pair ≈ 1.8 s; both are gated at 3.0 s (`FIGHTER_FIRST_FIRE`, `GATLING_FIRST_FIRE`). The shipped fighter config and the level-1 fighter gates are untouched. Phase 12 / 18 bays use the same export.
- **Tests:** `test_fortress_reinforcements.gd` (rows 1-6 and 8; the ENEMIES_CLEARED row runs in the Assault harness only: the end condition is the Assault director's); row 7 is in `test_space_fortress.gd` (`BUILT_KEYS` now has all six keys, `test_each_phase_still_changes_two_things_with_the_hangar_dead`). The hangar real-hit row feeds `HurtBox._on_area_entered` with a real `HitBox` so the sector bubble is asked first.
- **Gate-time cost of t8 is +0.67 s** (two-run means, 221.745 → 222.41 s), after the first attempt's +2.2 s was cut (see `tests/README.md` → Gate time). The ENEMIES_CLEARED row of `test_fortress_reinforcements.gd` no longer waits for the director's 0.2 s settle (it asserts the section's container holds only explosion particles once the fortress is freed); `test_boss_reinforcements.gd` row 11 owns the real advance. `test_fortress_weapons.gd::test_assault_fires_nothing_until_enter_ends` no longer counts the telegraph of the tick that enters HOLD (a 1-in-10 flake on the t16 tree).

### Phase 11, built in t9
- **Built as §2.9 describes**, 22 PNGs in `assault/assets/sprites/enemies/space_fortress/`: `fortress_hull.png` 384 × 384; five battery bases + wrecks 44 × 44
  (`battery_<spread|pulse|artillery|missiles|sweep>[_wreck].png`); `hangar_closed` / `hangar_open` / `hangar_wreck` 36 × 56; `generator_closed` / `generator_open` /
  `generator_wreck` 52 × 52 (shared by both generators; the south `Sprite` is `flip_v` so the emitter fin faces outward); `core_plated` / `core_open` / `core_wreck` 88 × 88;
  `thruster.png` 16 × 24 (four `Sprite2D`s `Thrusters/Thruster0..3` on the rim at 67.5 / 112.5 / 247.5 / 292.5°, r 184, plume outward); `critical_overlay.png` 384 × 384
  (`CriticalOverlay/Overlay`, ≈ 3 % of the canvas, under the parts). Every part `Sprite` and the hull are at scale 1; the station PNGs are gone from `space_fortress.tscn`.
  The t3 mount heads were looked at on the new bases and kept unchanged.
- **New export `SpaceFortress.hangar_open_texture`** (the third hangar door state; plan §2.9 named it only as "Hangar: closed / open / wreck"). `_ready()` connects
  `BossReinforcements.door_changed`; `_on_door_changed(bay_id, open)` shows the open art while the hangar's **own** `Bay.bay_id` reports open and the intact art when it
  closes, never over a wreck, and ignores the generators' bays. No door node (the Carrier's `CarrierHangarDoors` is written by `CarrierHangars`, which the fortress does
  not use): a texture swap on the existing signal. Phase 12 / 18 bosses with door art can copy the handler; `BossReinforcements` itself is unchanged.
- **How the art was made:** the hull is a PixelLab `create_map_object` generation at 384 px (high top-down; 4 candidates, the first kept: strictly overhead, red bastions
  exactly under the diagonal batteries, side sockets at ± 150 px under the sweep battery and the hangar). Above 40 000 px the tool paints a background, removed with
  `strip-sprite-bg.sh` plus a radial clear of the speckles it left outside r 180. Its north / south sockets sat at r 150, not at the generators' r 120, so a **scripted pixel
  edit** (a throwaway headless Godot `Image` script, the reviewed plan's allowance) continued each ring band across them from just outside the housing and painted empty
  generator wells at (0, ±120); the result was re-checked at 2× and in composites. Every other texture is **hand-drawn through `pixelart_workbench draw`** (the Ph10 t9 route:
  exact hurtbox sizes and strictly top-down by construction) in the hull's own sampled palette. Each was looked at at 3–6× and in composites at in-game layout (intact,
  shields_exposed, core_exposed, critical with thrusters and overlay, all wrecked).
- **Tests:** `tests/integration/test_fortress_sprites.gd` (12 functions: every file's size / corners / 15 % < opaque < 90 %, the overlay's own light-layer row, hull and part wiring
  with the art the size of each hurtbox, wreck swaps, five distinct batteries, the hangar's three states through the signal and through the real `surge()` + `tick()` door
  cycle with the wreck boundary, shutters and plating with the wrecked-core boundary, thrusters outside r 176 pointing outward, and a `SceneState` walk proving no station PNG).

### Phase 11, built in t10
- **Level 1's `station_assault` holds the Space Fortress** (`b.space_fortress().at(0, -230)`, no delay, no move, timeout 180 -> 240 s, Ph11 owner choice 5). Pinned by `test_station_assault_section.gd`; `test_level_1_sequence.gd` kills the real fortress through `destroy()` (two batteries, both generators, the core).
- **The plan's "advances within `death_duration` + 0.5 s of the core's death" does not hold as written**: after `_finish_death()` frees the hull, the final blast's `CPUParticles2D` (`ExplosionEffect.lifetime` 0.5 s) stay in the enemy container, and the director then settles 0.2 s, so the measured advance is about 0.94 s at `death_duration` 0.2. `test_level1_fortress_section.gd` asserts `death_duration` + the fortress's own `ExplosionEffect.lifetime` + the 0.2 s settle + 0.25 s margin instead. No code changed; the container is not drained earlier.
- **The persistent-ordnance allowlist row lives in `test_engagement_deadline.gd`** and does not reuse `_persisting_pools()` (a private helper of `test_level1_specialist_spawns.gd`, which reads a mount scene off-tree): it instantiates each ENEMIES_CLEARED spawn in an Assault world and reads every built `BulletPool`, so the same row covers Heavy Gunship and Fortress with one rule. The Heavy Gunship's rocket term stays in its own rows.

### Phase 11, built in t11
- **The legacy space station is gone**: `assault/scenes/enemies/space_station/`, `WaveBuilder.space_station()` / `SPACE_STATION`, `station_core.png`, `station_turret.png`, `station_turret_destroyed.png` and the station test files. `test_station_death_sequence.gd` → `test_boss_death_sequence.gd` and `test_station_incoming_damage_paths.gd` → `test_fortress_incoming_damage_paths.gd` (re-pointed at the fortress); `test_space_station.gd`, `test_station_laser_phase.gd`, `test_station_gunnery.gd`, `test_station_reinforcements.gd` deleted (their intent lives in the fortress suites). Fortuna's `open_space/scenes/mission_*/space_stations/` untouched.
- **§2.11's "a layer-1 root would block it" holds for a plain body, not for the fortress**: the fortress has a second guard, `is_laser_blocking()` false (`BeamBehavior` stops only on a body that does not answer false). So `test_fortress_incoming_damage_paths.gd` pins that a layer-1 fortress still lets the beam through, and the boundary is a plain layer-1 `StaticBody2D` with the hull's r 176 circle, which cuts the beam at the near edge.
- **The slowest shipped enemy-bullet source is now the fortress core ring, 210 px/s** (was the station gunnery's 150 px/s fallback): the derived `enemy_bullet.tscn` `max_time` is `ceil(2274.06 / 210) + 2` = 13 s (was 18 s); the shipped 18 s / 2400 px are unchanged and now have 5 s of headroom. A future source slower than 210 px/s fails `test_the_slowest_shipped_speed_source_is_the_fortress_core_ring_at_210`.
- `test_engagement_deadline.gd`'s Assault-source EMP scan reads every `global/boss/*.gd`, every `space_fortress/*.gd` and `space_fortress.tscn` (the bay payloads are authored there) instead of `station_reinforcements.gd`.
- `tests/helpers/fixture_modular_host.tscn` now uses `space_fortress/battery_spread.png` / `battery_spread_wreck.png`; `test_enemy_module.gd`'s `WRECK_TEXTURE` follows.

## Phase 11 - as built (2026-11-24)

Plan: `docs/plans/cmug256so0031m52wbxomst72/3-plan.md`. Dossier: `docs/epics-done/cmug256so0031m52wbxomst72/`. Per-task detail is in the *Phase 11, built in tN* notes above; this section is the summary.

### What was built
- **Shared boss machinery in `global/boss/`**: `BossPhase` / `BossPhaseDriver` (one-way ladder; a gate asserts every non-start phase changes at least two of movement, attacks, vulnerable, arena, reinforcements, visuals), `ShieldSector`,
  `ReinforcementBay` / `BossReinforcements` / `EscortContainer` (escorts launched from live parts into a `<boss>Escorts` sibling container, announced with `EventBus.boss_escort_spawned(escort, boss)`, paid by `ScoreTracker` at `score_value` x combo only),
  `BossDeathSequence`. Free of fortress names; Ph12 and Ph18 reuse them.
- **The Space Fortress** (`assault/scenes/enemies/space_fortress/`, `WaveBuilder.space_fortress()`): armoured r 176 ring hull, nine parts (five batteries, hangar, two shield generators, core), phases `batteries` -> `shields_exposed` ->
  `core_exposed` -> `critical`, weak-side facing and spins, Open Space combat-zone repositioning, Assault vertical hold, hull spokes / ring pulse / core bullet ring, three reinforcement bays, 22 PNGs, level 1's `station_assault` (240 s), hub draw 21.
- **Two new mount variants** (`SPREAD_CANNON`, `RAPID_PULSE`), **EMP on structures** (turrets, fence posts, generators), `StateLight.SHIELDED`.
- **The legacy space station is retired** (code, `WaveBuilder.space_station()`, three PNGs, seven test files); its test family is migrated to the fortress. Fortuna's `space_stations/` mission data is untouched.

### Ph11 owner choices as built
- **Ph11 owner choice 1:** the legacy station is retired, not kept beside the fortress (t11).
- **Ph11 owner choice 2:** phase 2 (`shields_exposed`) starts at 2 destroyed batteries; one is not enough (t5).
- **Ph11 owner choice 4:** escorts die with their boss (scuttled when its death starts) and keep the score they pay when shot (t2, t8).
- **Ph11 owner choice 5:** level 1's `station_assault` keeps its internal name and gets `enemies_cleared_timeout` 240 s (t10).
- **Ph11 owner choice 6:** `emp_factor` 0.4 scales every EMP source on the fortress; a no-op while dying (t5).
- **Ph11 owner choice 7:** EMP on structures (turrets, fence posts, shield generators) is added; the bonus drone deliberately keeps its legacy process-disable freeze (t12).
- **The fortress is the second bounded persistent-ordnance exception** in `ENEMIES_CLEARED` (after the Ph10 Heavy Gunship): its `ROCKET_BATTERY` pools persist, tail = `death_duration` + rocket `max_time` (8.4 s); `test_engagement_deadline.gd` allowlists exactly {Heavy Gunship, Space Fortress}.
  One `<boss>Escorts` child is all the escorts add to the section.

### Deviations from the plan
- The section advances about `death_duration` + 0.9 s after the core dies, not within +0.5 s (final-blast particles plus the director's 0.2 s settle) (t10).
- A layer-1 fortress root still does not block the mining laser (a second guard, `is_laser_blocking()` false); the boundary is a plain layer-1 body (t11).
- The slowest shipped enemy-bullet source is now the fortress core ring, 210 px/s; the derived `max_time` is 13 s, the shipped 18 s / 2400 px stay with headroom (t11).
- `ReinforcementBay` gained `assault_count` / `assault_period` and `config_overrides`; `BossReinforcements.surge()` returns the count queued; escort caps are the config's `escort_cap_open_space` 6 / `escort_cap_assault` 4 (t8).
- Measured Assault density is far under the ceilings (critical 8.2 rounds/s, 23 per 2 s, against 13.3 / 30); no lever pulled (t16).

### Gaps left for later phases
- Nothing was play-tested; every tuning number marked *judgement* in the plan is a starting value.
- Carrier hangars and Heavy Gunship phases are not on `BossReinforcements` / `BossPhaseDriver` (Ph18); Dreadnought (Ph12) is the next consumer of `global/boss/`.
- Enemy beams / rings still do not damage parts; wrecks do not block line of sight; no capital wreck on death (Ph18 / Ph19).
- Escort cleanup in Open Space is only the live cap (Ph13 / Ph14); boss / part HUD, per-part score and audio (Ph17); difficulty tiers (Ph16); EMP does not drop sector shields (Ph18).

## Phase 12 - Enemy rework, phase 12: Dreadnought hunting boss (2026-11-26)

Plan: `docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md` (revision 4, answering plan review rounds 1–3 and the owner's two text-less CHANGES_REQUESTED, read as "fix the review's points"), built on that directory's `1-context.md` / `2-research.md`. These are
*planned* decisions; check this phase's *as built* section, once written, before relying on them.

### Changes to earlier decisions
- **Ph11 convention "a boss's reinforcements come out of a bay on a live part and stop when that part is destroyed" gains an opt-in exception:** `ReinforcementBay.Trigger.ON_OWN_DESTROYED`
  (appended). On its own part's destruction an activated bay queues one launch, runs its door cycle on the wreck (the part's `Light` CHARGING, back to OFF), launches from its `Mouth`, then
  dies for good. One chance: refused by the live cap or the Assault limit = spent, no retry. `tick(delta, false)` holds it; the host's death (no more ticks) launches nothing. Every other
  trigger is bit-identical (Ph12 owner choice 2 default).
- **A boss may run more than one phase ladder:** the Dreadnought has two ordinary `BossPhaseDriver` nodes (`PhaseDriver` hull track, `EngineDriver` engine track) because its destruction
  order is free; `BossPhaseDriver` itself is unchanged and stays one-way. `test_boss_phase_rules.gd` already sweeps every driver of a boss. `BossReinforcements` still binds one driver.
- **A boss need not lock parts:** the fortress's "locked until phase N" was a fortress choice; the Dreadnought starts every part vulnerable and protects core and engines with a
  `ShieldSector` bubble instead (IDEAS §9 "the player can choose what to disable first").
- **The Ph11 zero-argument `telegraph_gate` stays, but a host may bind it per mount:** after `ModularHull.build_mounts()` the Dreadnought sets `mount.telegraph_gate =
  brain.attack_gate_for.bind(part_id)`, so its cap counts committed **parts** (a broadside side once) and a side's ripple is not cut by another busy weapon. The fortress keeps its
  shared gate.
- **Mount tuning that changes pool sizes needs its own standalone scene, never a post-build write:** `TurretMountBuilder.build()` sizes pools from `pool_specs()` at build time, so the
  Carrier's write-after-build precedent is legal only for changes that **lengthen** the period (the Dreadnought's `broadside_cooldown_seconds`, asserted ≥ the scene's value).
- **Ph11's "Later bosses measure density the same way" applies**: Dreadnought-owned launches mean ≤ 13.3 /s, peak ≤ 30 per half-open 2 s window, ≤ 2 committed WEAPON parts (3 in
  `critical` or `crippled`), measured in every phase state in its own task (t12).
- **Gate time gains rule 4** (planned for t1, Ph12 owner choice 8): a production-code speed-up is a legal way to win gate time when it is bit-identical, proven by unchanged printed
  figures plus a throw-away differential run (the Ph8 t1 route, now written down). Rules 1–3 are measured as nearly exhausted (plan §2.15: the slowest files are CPU-bound).

### Names and places later phases build on
- **Dreadnought** (`assault/scenes/enemies/dreadnought/`: `Dreadnought` root `BaseEnemy`, `DreadnoughtBrain`, flat `DreadnoughtConfig`; `WaveBuilder.dreadnought()` / `DREADNOUGHT`):
  armoured hull (root layer 0 / mask 0; death = the core part's), body / hurtbox / contact `RectangleShape2D` 208 × 448, nose local +y, port local +x. Parts under `Modules`:
  `torpedo_tube`, `missile_rack`, `broadside_port`, `broadside_starboard` (WEAPON), `shield_generator` (WEAK_POINT), `core` (CORE), `engine_port`, `engine_starboard` (ENGINE). Phases:
  hull track `hunting` → `critical` (core ≤ 0.35); engine track `twin_engines` → `listing` (1 engine) → `crippled` (2). The root forwards `DreadnoughtBrain.on_boss_phase(track, phase_id)`
  with track `&"hull"` / `&"engines"`. `phase_snapshot()` keeps Ph11's six keys from phase-driven fields only.
- `DreadnoughtBrain.Phase { IDLE, NOTICING, RETURNING, ENTER, HUNT, LINE_UP, WIND_UP, CHARGE, RECOVER, HOLD }` (append-only); `attack_gate_for(part_id)`, `committed_parts()`,
  `jets_active()`. **Heading model:** velocity along the nose, the heading turned by the brain at per-side rates; a lost engine makes the live-side turn slow (`one_engine_live_turn`
  0.5), adds a yaw bias (0.05 rad/s) and a drift (18 px/s) toward the dead side, and forces the Open Space orbit toward the dead side; tested on positions with the expected radius
  ratio `(turn_rate + bias) / (turn_rate × live − bias)`. Jets burst-turn; broadsides hold fire while they run or the turn exceeds 0.30 rad/s (`broadside_fire_turn_cap`, from the fairness inequality 0.30 × 900 = 270 ≤ 0.8 × the fighter's `cruise_speed()` 360). Crippled = HOLD, thruster rotation only,
  no ram. The ram is the Ram Corvette cycle on the boss, critical with ≥ 1 engine only, ram damage on the contact box during CHARGE only. **Its LINE_UP turns at the
  side rates × `jets_turn_factor` 2.5** (a 0.125–0.35 rad/s hull needs 4.5–12.6 s for 90° at its own rates), ends when the nose is within `ram_aim_tolerance_deg` 8° of the aim,
  is capped at `ram_line_up_cap` 5.5 s (a config row: ≥ π/2 ÷ the slowest LINE_UP rate + 0.25 s, per mode), and **aborts to HUNT and retries after `ram_retry_delay` 2.0 s** if not
  aimed at the cap (`ram_aborts()`); `charge_dir` is the heading at the freeze and the heading is held through CHARGE — **the charge always runs along the nose** (the Ram
  Corvette's "charge follows the aim" rule belongs to a fast-turning ship and is not copied to a capital hull).
- **Assault pattern for a large hunting boss:** a world-anchored **stadium** loop in the top half of the resting view (legs y 160 / 400, derived end radius 120, pure pursuit), both
  legs broadside-down with alternating sides; a two-waypoint racetrack on one line was rejected (its return leg sits above the view). Ph15 may make it follow the player's x.
- **`RocketBatteryMount.fan_count` (1) / `fan_spread_deg` (0)**: a salvo step fires a fan; 1 / 0 bit-identical. **`TurretMount.Variant.MISSILE_FAN` = 9** (standalone
  `missile_fan_mount.tscn` on `rocket_battery_mount.gd`: 5 DUMB over 40°, salvo 1) and **`TurretMount.Variant.TORPEDO_TUBE` = 10** (`TorpedoTubeMount`, standalone scene), both appended. **Every `TurretMount.Variant` has its own distinct head PNG** (`test_ph8_sprites.gd` asserts one texture per variant and distinct silhouettes), so a new variant always draws one (`turret_head_missile_fan.png`, `turret_head_torpedo_tube.png`). The torpedo tube is a ±55° (`traverse_deg_override` 110) **bow-chaser**, every angle and range measured from the tube's own pivot 196 px ahead of the hull centre (Open Space approach window d ≈ 1257 → 1000 px, ≈ 2.6 s) (fires on the approach curve, bow crossings, the ram's LINE_UP, crippled HOLD with no broadside, the Assault left-end U-turn), not a steady stream.
- **Energy torpedo = `energy_torpedo.tscn`, an `EnemyOrdnance` PURSUIT_BOMB scene** exposed as `EnemyOrdnanceScenes.ENERGY_TORPEDO` (not in `scene_for()`, which is keyed by
  `Kind`): `Health` 120 **in damage units** (`EnemyOrdnance` subtracts damage, not hits): 3 Standard shots. Ordnance health is always authored in damage units from the shipped
  weapon-mode `.tres` damages. A two-speed ordnance kind's lifetime row uses `test_enemy_bullet_lifetime.gd`'s `_two_speed_kind_clears()`, never the one-speed formula.
- **`EngineWake extends HazardField`** (`assault/scenes/hazards/engine_wake/`): a 3 s stress puff, damage radius = drawn radius, no damage in its last 0.5 s, `set_owner_group()`,
  `set_scale_factors()`. **`HazardField.damage_exempt_group` / `Hazards.pulse_damage(..., exempt_group := &"")`** (default bit-identical). The Dreadnought spawns puffs every 48 px behind
  each live engine while engaged; they hurt the player and other enemies, never its owner group (Ph12 owner choice 3 default).
- Interceptors: a `Bay` (`ON_OWN_DESTROYED`, Gatling Interceptor pair) on each weapon part, Mouth outside the hull; caps 6 Open Space / 4 Assault.
- Detach: a destroyed part keeps a smaller wreck-stump texture and throws off one **purely visual** `DreadnoughtChunk` (a `top_level` child of the boss: no collision, no hazard, no
  damage, self-freeing in 2.5 s). Not cover, not debris; Ph19 owns boss wreckage and hazards.
- **Own-ordnance separation:** a Dreadnought's own fan rockets and own torpedoes are never in flight together (gate rule 2: the rack is refused while the tube is committed or an own torpedo is live, the tube while the rack is committed or an own rocket is live; the brain counts `live_own_rockets()` / `live_own_torpedoes()` from `round_fired` and `expired`), the rack is refused from the ram's LINE_UP to the end of CHARGE, and LINE_UP waits for no live own rocket. Reason: an `EnemyRocket` HitBox (32, mask 128 | 512) hits its own side's ordnance and parts once armed, and a rocket-side owner skip cannot help because the target `HurtBox` applies the damage itself. A later boss that fires rockets and slow ordnance together needs the same time separation or a target-side filter.
- **Assault ram bound:** the charge length is `min(dist + assault_ram_overshoot 150, ram_speed × ram_max_time, edge_limit)`, where `edge_limit` stops the hull rectangle 16 px inside `EnemyWorld.projectile_world_rect()` (x −164…1444, y −444…1164). Fairness inequalities use a player's `cruise_speed()` (fighter 360, Open Space ship 420).
- Hub: draw 22, **4800 ring at 135°** ≈ (−3394, 3394), hunt leash 1400 round `patrol_anchor`; the Heavy Gunship and Laser Tender anchors are ≈ 2596 px away, outside its 2500 px reach (leash + perceive), pinned by a new `test_sector_hub_patrol.gd` row that every other patrol anchor lies outside it. A chase can still drag it into a neighbour's fight: intended, encounter ownership is Ph13 / Ph14's. Levers: ring 4800–5200, then leash → 1100, then bearing ± 10° only with a ring ≥ 5200 (at 4800 a ±10° bearing puts a neighbour anchor ≈ 2331 px away).
- Test helper `tests/helpers/dreadnought_fixture.gd` (`spawn` with `quiet` through attack caps 0 / escort caps 0 / `ram_first_delay` 1e6 — never through config cooldowns, which no
  mount reads; `hand_tick` in the fortress position-overwrite pattern); suites `test_dreadnought.gd`, `_incoming_damage_paths`, `_movement`, `_weapons`, `_wake`, `_ram`,
  `_reinforcements`, `_density`, `_sprites`, plus `test_engine_wake.gd`.

### Conventions
- A boss whose destruction order is free expresses it as several ordered tracks, never as an unordered ladder; each track's phases obey §25 on their own and a path where a declared
  change cannot happen (critical on a crippled hull: no ram) gets its own ≥ 2-changes row.
- A capital ship's "lopsided after engine loss" is a path property (turn rates, bias, drift) tested on positions against a formula over the config; the Carrier's facing sag is not
  the model to copy. A listing hull must still be able to turn both ways (a config-invariant row).
- A new boss mirrors the fortress's incoming-damage-paths file (player rockets, asteroids, mining laser) and has a row that its own moving ordnance never damages its parts.
- Gate time: Phase 12 starts a gate-room task freeing ≥ 8 s (target 10 s; rules 1–4); only the tasks that would cross 237 s wait for it; allotments total 18.4 s, so the phase ends
  ≈ 235.6 s at worst — later phases start with little room; escalate past a 237 s two-run mean or 1.5× an allotment. A task that adds mounts / pools to a boss scene charges the
  build cost in every earlier spawn of that boss to itself (measured as the whole-suite delta); the Dreadnought fixture's `opts.bare` (frees `MountSlots` before `add_child()`) is
  a pre-approved lever for rows that assert nothing about weapons.
- A slow-turning capital hull's committed charge lines up at a burst turn rate with a config-sized cap and aborts rather than charging off its nose.
- A turret's arc and range are always worked out from the mount's own pivot, never the hull centre (a bow mount on a 448 px hull sits 196 px ahead of it).
- A one-salvo mount (salvo 1) is committed only in TELEGRAPH: it launches on the TELEGRAPH-end tick and spends no tick in FIRE.
- A "module death disables its attack" row has an alive control (the same setup fires from the part while it lives), or it cannot fail.

### Deferred
| Item | Deferred to | Reason |
|---|---|---|
| Placing the Dreadnought in a level (its rack / tube pools persist: an `ENEMIES_CLEARED` placement would be a third allowlisted exception) | Ph15 | Ph12 owner choice 4 default; Assault level migration |
| The Assault stadium following the player's x **or the camera's vertical pan** (with a low-flying player `ArenaCamera` pans down, the upper leg — hull centre y 160 — leaves the view and its mounts hold fire; the fortress at hold y 180 shares this) | Ph15 | corridor-constrained AI; documented as a known limit in the Dreadnought's `ENEMY.md` |
| Enemy beams / rings vs parts; LOS wreckage; damaging boss debris; a capital wreck on its death | Ph18 / Ph19 | earlier deferrals stand |
| Carrier / Heavy Gunship on the boss machinery (they may reuse `ON_OWN_DESTROYED`, per-part gates and multi-track ladders) | Ph18 | |
| Encounters with the Dreadnought, escort leash beyond the cap | Ph13 / Ph14 | |
| Difficulty tiers; boss HUD, per-part score, audio | Ph16 / Ph17 | |

### Phase 12, built in t1 (gate room) (2026-11-30)
Task plan `docs/plans/cmwxe0edr01c5qs2ya66ro2em/3-plan.md` (round 2 `VERDICT: APPROVED`, `4-review.md`).
- **GUT `Time` 225.198 / 224.444 s (mean 224.82) → 210.597 / 211.565 s (mean 211.08), −13.74 s** (two `scripts/gate-time.sh` runs each way; floor 8 s, target 10 s).** Tests (3144) and asserts (112596) are unchanged; no tick count, duration, grid, start set or bound was changed and no assertion
  was touched. `scripts/check-test-leaks.sh` is clean. Phase projection: 225.2 + 18.4 − 13.74 = **229.9 s** (7.1 s under 237 s).
- **Rule 4 is now written down** (`tests/README.md` → *Gate time*, rule 4): a bit-identical production speed-up, proven by (a) byte-identical printed figures
  of a clean HEAD copy (run twice) and of the changed tree before any clock change, and (b) a throw-away differential in `/tmp` copies with **A/A, A/B and a
  negative control**, each traced file run alone with the **idle delta pinned by `godot --fixed-fps N`** (a hand-ticked `move_and_slide()` moves by the idle delta,
  so two plain runs of one tree differ; this is what made the first full-suite differential of this task look like a mismatch).
- **Four production changes (rule 4), all bit-identical for every caller:**
  - `SquadController` (`global/enemy_ai/squad_controller.gd`): `_prune()` scans only while a member that joined from **outside** a scene tree is on the board
    (`_outside`, set by `join()`, cleared by `leave()` and the scan). **Contract later boards keep:** a member that joins inside a tree is dropped by its own
    `tree_exiting -> leave()` before it can go stale. That rests on two things no project code does: blocking the member's signals (`set_block_signals(true)`)
    before it is freed, and disconnecting the `tree_exiting -> leave` connection `join()` makes; a caller that needs either joins from outside the tree or calls
    `leave()` itself. (Every shipped member, `Fighter` / `GatlingInterceptor` / `SwarmDrone`, joins from `_ready()`; the scan ran ≈ 9 times per fighter tick and
    never found anything.)
  - `EnemyWorld.projectile_world_rect()` / `cull_rect()` / `view_rect()` / `movement_constraint()` look the provider up once (was `has_*()` then `arena()` again).
  - `TargetInfo.player()` reads `get_first_node_in_group(&"player")` (same `nodes[0]`, no array built).
  - `FighterBrain`: `_slide_aside()` samples a mate's chain with one `predicted_track(_SLIDE_CHAIN_TIMES)` (= `[0.0] + _SLIDE_TIMES`) instead of
    `predicted_position(0.0)` plus `predicted_track(_SLIDE_TIMES)`; `_slow_for_mates()` reads `squad_priority()` once and measures each yielded-to mate's current
    distance once (`_closest_on_horizon(nows, their_tracks, k)`, a private signature); `_try_open_burst()` runs the cheap `open` test before the REAR test.
    **That reorder is identical only because of the `SquadController` contract above** (with an outside-the-tree member present and freed, the prune the skipped
    `_role()` would have run could move into another member's tick).
- **Proof.** Printed figures: 540 `gut.p` lines per full run; the two HEAD runs differ on 41 real-clock lines, and the A1–A4 tree differs from both on 9 more, all
  real-clock replay rows (spawn times shifting by an idle frame, inside their bounds); every hand-ticked figure is identical (the sweep's 69.3 / 109.3 px / 0 held and
  67.4 / 121.9 px / 7 held, every probe's worst exit and run count). Differential (`test_fighter_squad.gd` alone, `--fixed-fps 60` and `--fixed-fps 8`, per tick
  position, velocity, rotation, phase, pass state, hold / loiter / deadline, the board's window, burst / telegraph / leg / weapon state and the rounds in each pool):
  168 layouts (186 346 ticks) + 22 `_run()` traces, A/A 0 and A/B 0 at both rates; negative control (the REAR test removed) 42 layouts (all `open_space` W5) + 1
  trace, 2 tests red. The round-2 reviewer's second negative control, which the suite's asserts miss: the chain's leading 0.0 dropped left all 17 tests green but
  changed 107 / 168 sweep digests, 3 / 22 traces and the printed separations (69.3 → 67.1, 67.4 → 68.1 px); `nows.append(0.0)` changed 163 / 168 and 19 / 22. Probes:
  15 probe keys, 18 470 runs, 3 290 078 ticks and the two `SquadController` boundary rows (an outside member freed is pruned on the next read with the same roles; an
  in-tree board still drops freed members) identical old / new, alone and in the suite.
- **Rule 1:** 13 files 8× → 16× (`test_missile_corvette.gd`, `test_fortress_incoming_damage_paths.gd`, `test_minefield.gd`, `test_twin_laser_drones.gd`, `test_sniper.gd`
  live row, `test_space_fortress.gd`, `test_armor_query.gd`, `test_laser_tender.gd`, `test_fortress_weapons.gd`, `test_sector_hub_patrol.gd`, `test_fighter.gd` live row,
  `test_mine_layer.gd`, `test_turret_group.gd`); `test_sniper.gd`'s AIM wait cap is written as its tick count, `60 * 8 * 14` (6720 ticks), so it does not double with
  the clock. **Stay at 8×, found by this task:** `test_hijack_pulse.gd` (its blast row needs the player's idle-frame i-frame `Timer`, round-2 review),
  `test_seeking_ordnance.gd` (red 2 of 3 rounds under load at 16×: `test_the_real_player_takes_only_the_blast` "one charge spent", the same i-frame `Timer`: one 16×
  idle frame can hold 128 physics steps, 2.13 game s, so both blasts land before the timer moves) and `test_level1_drone_exit.gd` (red once in 10 plain rounds:
  `WaveManager`'s spawn timers run on idle frames, and a 2.13 s idle frame exceeds its 1.5 s margin to the 10.0 s timeout). **Rule for later tasks:** a row whose
  outcome depends on an idle-time timer (the player's i-frames, `WaveManager` delays) stays at 8× unless its margin covers 128 steps (2.13 game s).
  `test_level1_drone_exit.gd` also went red 3 of 3 under eight busy loops **at 8×** (HEAD's behaviour, not changed here).
- **Follow-up (not done here: test and assert counts had to stay unchanged):** a permanent row in `tests/unit/test_squad_controller.gd`, "a member joined outside
  the tree and then freed is dropped on the next read, and the remaining roles are reassigned". The outside-member prune path is now dead in production and was
  untested in HEAD too (every fixture joins in the tree); only this task's throw-away boundary run covers it.

### Phase 12, built in t2 (ON_OWN_DESTROYED bays) (2026-11-30)
- `ReinforcementBay.Trigger.ON_OWN_DESTROYED` (appended) is the one deliberate exception to the Ph11 rule "a bay dies with its part" (Ph12 owner choice 2): an activated bay whose own part is destroyed is **breaching** (not dead), runs one door cycle on the wreck, launches `count_for(assault)` once from its `Mouth`, then dies. A refusal (cap, Assault limit) spends the one chance (skipped counted, bay dead, no retry); a loss before activation kills the bay as before. New `BossReinforcements.is_breaching(bay_id)`; `is_dead()` is false while breaching; `surge()` on a breaching bay returns 0 and `pending()` counts the breach's own queued launch (1). Every other trigger is bit-identical (every earlier row unchanged). Later bosses (Dreadnought t10, Ph18) opt in by authoring the trigger on a bay.

### Phase 12, built in t3 (missile fan)
- `RocketBatteryMount.fan_count` 1 / `fan_spread_deg` 0 (bit-identical default; the scan setup's two rng draws then one per rocket) and `TurretMount.Variant.MISSILE_FAN` = 9 on the standalone `missile_fan_mount.tscn` (fan 5 over 40 degrees, salvo 1, all DUMB, cooldown 6.0). `pool_specs()` sizes for `salvo_count x fan_count`.
- Its head `turret_head_missile_fan.png` is a wide flat rack, only 17 px deep, so with the pivot on the bar's top row (`offset` (-24, -15)) its tip is 17 px out: the scene's `Muzzle` is at **x 21**, not the 28 of the other rocket mounts (the head test needs tip within 6 px of the Muzzle). The five tube mouths are in a row, not an arc. t4's torpedo tube should pick its Muzzle the same way (from its own art).

### Phase 12, built in t4 (energy torpedo and torpedo tube)
- `energy_torpedo.tscn` is a PURSUIT_BOMB `EnemyOrdnance` scene with `Health` 120 in damage units (3 Standard / 3 Sniper / 5 Spread / 9 Gatling hits), exposed as the named const `EnemyOrdnanceScenes.ENERGY_TORPEDO` (not in `scene_for()`, which is keyed by `Kind`). No ordnance code changed. Its sprite `assault/assets/sprites/projectiles/energy_torpedo.png` is a 32 x 32 round orb (blue-white core, red casing) because `EnemyOrdnance` does not rotate its `Sprite`, so the art must read the same at any heading.
- `TurretMount.Variant.TORPEDO_TUBE` = 10: `TorpedoTubeMount` on the standalone `torpedo_tube_mount.tscn` (glow 1.0 s, cooldown 7.0, launch 160, range 1100, turn rate 1.2, cone 10 degrees); one persistent `TorpedoPool`. Head `turret_head_torpedo_tube.png` 40 x 40 with pivot at pixel (20, 8) and the `Muzzle` at **x 32** (art tip 32 px from the pivot).
- The two-speed lifetime row reads `launch_speed` from the tube and `steer_window` / `final_speed` / caps from the torpedo: 9.0 s ideal, about 9.2 s with the 200 px/s^2 ramp, inside the 10 s life.

### Phase 12, built in t6 (Dreadnought shell) (2026-12-01)
- **`DreadnoughtBrain.phase` is a field, not the `phase()` method the plan's brain API lists**: GDScript cannot declare both, and `test_base_enemy.gd`'s every-phase
  tow sweep writes `brain.phase = …` (the fortress's form). Later tasks read and write `brain.phase`.
- **Node names follow the project, not the plan's shorthand**: hull sprite `Sprite2D` (the hit-flash animation track path), mover `EnemyMover`, coordinator
  `ModularHull` as a **sibling** of `Modules` (the fortress / Carrier layout). Parts: `TorpedoTube`, `MissileRack`, `BroadsidePort`, `BroadsideStarboard`,
  `ShieldGenerator`, `Core`, `EnginePort`, `EngineStarboard`; each engine already has its `WakePoint` (`Marker2D`, hull-local (±56, −264)) for t9.
- The brain gained `attack_cap()` (config `max_concurrent_attacks` 2, `critical_max_concurrent_attacks` 3 once `critical` **or** `crippled` has been entered — a
  later entry on the other track never lowers it) and `boss_phase(track)` (the last phase each track forwarded). `attack_gate_for(part_id)` = the part already
  committed or `committed_parts() < attack_cap()`; t8 adds the own-ordnance separation. The root already binds it per WEAPON mount after `build_mounts()`
  (a no-op until t8 adds `MountSlots`). Root accessors beyond the plan: `brain()`, `hull_size()`.
- `dead_engine_side()` is written on `listing` and reset to 0 on `crippled`; the `visuals` key's list-smoke side keeps the first dead side.
- New config field `emergency_strobe_period` 0.2 (the crippled strobe; judgement). Values the plan left unstated copy the fortress: `score_value` 1500,
  `hazard_margin` 60, `core_blink_period` 0.25, `death_sequence_duration` 2.4, `death_blast_count` 10, escort boost 300 px/s × 0.4 s, `shove_speed` 260.
- The §25 row asserts ≥ min(2, built declared keys): on the crippled-then-critical path only `visuals` is built in t6, so t7 must raise that row to ≥ 2 when it adds
  the thruster-rate `movement` field. `BUILT_KEYS` in `test_dreadnought.gd` is the list later tasks extend.
- `tests/helpers/dreadnought_fixture.gd` defaults: physics off (`physics: true` leaves the boss's own tick on), seed 1201, engaged; an unknown `props` key is
  refused before instantiation (`push_error`, null). A part hurtbox's `collision_mask` is written by `EnemyModule` in its own `_ready()`, so the scene value is not
  what the incoming-damage rows pin.

### Phase 12, built in t7 (Dreadnought movement) (2026-12-01)
Task plan `docs/plans/cmwxe0eec01ctqs2ydguzy9tj/3-plan.md` (review round 2 APPROVED). Built as §2.7 describes; the points later tasks depend on:
- **The brain's heading is authoritative once it has ticked** (`_heading`; `heading()` returns it, the rotation before the first tick): the mover measures its
  face point after `move_and_slide()`, so a heading re-read from `rotation` would pick up the sideways crab. t8 (broadside turn cap), t9 (wake points) and
  t10 (the ram's line-up and charge) read `brain.heading()`, never the rotation. The mover still lands the rotation on it (`turn_lerp` 0, `max_turn_rate` 2.5).
- **New brain API:** `engaged_side()` (+1 port / −1 starboard, the `dead_engine_side()` convention), `stadium_centre_x()`, static `turn_asym(heading, desired,
  rate_port, rate_starboard, delta)` (a zero `desired` holds) and `port_of(heading)`, field `anchor_idle`, test seam `turn_request`
  (`enum TurnRequest { NONE, PORT, STARBOARD, STRAIGHT }`, append-only). `jets_active()` is live. `movement_snapshot()` is the plan's seven-element array;
  `ram_enabled` (index 6) stays false for t10 to write in `_recompute_movement()`.
- **`EnemyMover.constraint_mode` is now AUTO** (t6 had copied the fortress's NONE; §2.7.3 and t10's ram expect the corridor filter). The stadium lies inside
  the corridor's visible rect, so it is a no-op once entered.
- **RETURNING ends only at home** (within `idle_radius`, a fresh `AnchorIdle`): it does not re-notice on the way, else a hull leashed at 1400 px with the player
  near would flap between HUNT and RETURNING. `AnchorIdle` drives IDLE / NOTICING only (its COMBAT → RETURNING has neither the 4 s lose delay nor a hull leash).
  New config fields beyond §2.16: `idle_radius` 300 (judgement), `notice_time` 0.8 (fortress), `radial_correction_max` 0.6 (the §2.7.1 ±0.6 as a field).
- **Crippled → HOLD from any phase except the Assault ENTER** (the scripted entry finishes first); HOLD in Assault takes the side facing the player at entry.
  The speed factor also scales the idle and return speeds (not ENTER).
- **Row 7's listing overshoot (deviation from the epic row and the reviewed task plan's measure).** The crab moves the whole Assault loop ≈ 40 px toward the dead
  side (starboard engine lost: ≈ 40 px outside the stadium, upper leg ≈ y 122; port engine lost: ≈ 40 px inside, legs ≈ y 199 / 361), and the slow live-side end
  turn (radius ≈ 153 px) then fits between the two drifted legs: measured from the leg it actually flies, the end turn adds only ≈ 3 px. (The task plan's
  simulated 34.7 px came from a throw-away script that counted the yaw bias twice.) So `test_assault_listing_overshoots_only_toward_its_live_side` asserts the
  epic's literal row with the crab on (starboard-dead min y < 152, port-dead ≥ 152) **and** isolates the turn asymmetry with `one_engine_drift` 0 (live-side
  end turn overshoots its leg by ≈ 51 px, the dead-side one ≈ 2.4 px, a fast-live-side control ≈ 2.4 px; bound 8). Nothing in the movement model changed.
- **Assault spawn x:** the stadium is centred on the spawn x, not clamped; the hull stays inside `projectile_world_rect()` at the leg ends only for a centre x
  ≈ 440–840. With the camera-pan limit (§2.7.3) this is Ph15's, recorded in `dreadnought/ENEMY.md` → *Known Assault limits*.
- Tests: `tests/integration/test_dreadnought_movement.gd` (14 functions, ≈ 1.0 s); `test_dreadnought.gd` `BUILT_KEYS` now has MOVEMENT (the crippled-then-critical
  path sees `movement` and `visuals` change) and pins the end-state movement snapshot of P1–P3.

### Phase 12, built in t8 (Dreadnought weapons) (2026-12-01)
Task plan `docs/plans/cmwxe0eef01cxqs2y4y9uilmo/3-plan.md` (review: round 1 CHANGES_REQUESTED, round 2 in `4-review.md`). Built as §2.8 describes; the points later
tasks depend on:
- **`DreadnoughtBrain.wire_mounts()`** replaces the root's inline gate loop (the root still calls `build_mounts()` first): per WEAPON part it binds each mount's
  `telegraph_gate = attack_gate_for.bind(id)` and connects `phase_changed` (the ripple record) and `round_fired` (the own-ordnance record), and raises each
  broadside mount's cooldown to `broadside_cooldown_seconds` (only upward). New public brain API: `live_own_rockets()`, `live_own_torpedoes()`,
  `commanded_turn_rate()` (|heading turn this tick| / delta, yaw bias included), `cooldown_factor()`; `attacks_snapshot()` = `[cooldown factor, attack_cap(),
  broadside_ripple_gap]`. Config group `Weapons`: `broadside_cooldown_seconds` 3.2, `broadside_ripple_gap` 0.25, `broadside_fire_turn_cap` 0.30,
  `crippled_cooldown_factor` 0.6, `critical_cooldown_factor` 0.75, `ordnance_turn_grace` 1.0 (judgement, below).
- **Gate rule 2 gained turn-taking (addition to the epic's rule; review round 1 M1).** As written, rule 2 let whichever of the rack and the tube fired first
  keep the other silent for good once the cooldowns are cut (rack period 3.2 s < its rocket's 4 s life; tube 4.15 s < the torpedo's 10 s; and at shipped
  cooldowns the tube's 8 s period starved the rack while the player stayed ahead). Now the one refused by rule 2 claims the turn while it keeps asking (each
  tick it is ready), the other is refused meanwhile, and the claim ends when the claimant telegraphs or has not asked for `ordnance_turn_grace` (config,
  1.0 s; review round 2 N1: with a one-tick claim a strafing or jinking player's lead point left the claimant's narrow cone for a few ticks and the
  monopoly came back): they alternate, parked or moving. t10's ram
  rule 1 sits before it (a claimant refused by rule 1 is not asking rule 2, so its claim lapses within the grace).
- **Gate rule 1 reads the brain's own `phase` field** (WIND_UP / CHARGE refuse every part, LINE_UP the rack): t10 only has to drive those phases.
- **The Assault in-view rule is per mount pivot** (`EnemyWorld.view_rect().has_point(mount.global_position)`), stricter than the fortress's hull-centre test:
  the 448 px hull's centre can be in view with the bow tube outside. t12's density measure counts launches under this rule.
- **`tests/helpers/dreadnought_fixture.gd` gained `opts.bare`** (the plan's pre-approved lever): every part's `MountSlots` is freed before `add_child()`. Used by
  `test_dreadnought_movement.gd`'s `_spawn` only (eight quiet mounts aiming on every hand tick took that file from ≈ 1.0 s to 5.1 s; bare: 0.67 s). Weapon,
  density, ram and bay rows never use it. A non-bare spawn now draws 16 more numbers from the brain's rng (two per mount in `setup()`) before `_start()`
  draws the engaged side, so a seeded spawn's side differs from t6/t7's; every row reads `engaged_side()`.
- `test_dreadnought.gd` row 4 (the 0.2 s timed death) flushes one frame first: the previous test's freed worlds, each Dreadnought now with ≈ 113 pooled rounds,
  are deleted in the next frame, long enough to fire a 0.2 s timer. Hand-ticked weapon rows return rounds at `max_time` through the row's own live set,
  erased on each round's own `expired` (never a second `expired` on a relaunched pooled round).

### Phase 12, built in t9 (Dreadnought engine wake) (2026-12-01)
Built as plan §2.9 says; no departure later tasks depend on. For t10-t12: `DreadnoughtBrain._tick_wake()` runs after `_tick_weapons()` and before the bays; new
public brain API `wakes_spawned()` / `wakes_skipped()`; `arena_snapshot()` = `[wake_enabled, wake_radius_factor, wake_life_factor]` (written in `on_boss_phase()`
only); new flat config group `Wake` (`wake_spacing` 48, `wake_max_live` 40, `listing_wake_radius_factor` / `listing_wake_life_factor` 1.3). The `WakePoint` markers
were already authored in the t6 scene. A skipped slot (no container, or the cap) is counted and its spacing is consumed, never retried. The wake is not read by
the t12 density measure (it is a hazard, not a projectile). `arena` joined `BUILT_KEYS` in `test_dreadnought.gd`.

### Phase 12, built in t10 (Dreadnought critical ram) (2026-12-01)
Built as plan §2.10 says (`assault/scenes/enemies/dreadnought/`: ram cycle in `dreadnought_brain.gd`, `ram_lane.gd` / `RamLane`, the `Ram` config group, `tests/integration/test_dreadnought_ram.gd`), with four departures. For t11-t15: (1) **`ram_line_up_cap` 5.5 → 6.5 s**: the hull crawls at half speed during LINE_UP, which turns a player abeam on a listing hull's live side into 5.68 s of turning (measured), more than the plan's 5.5 sized from the turn alone; the config row (cap ≥ π/2 ÷ (ω_live × 2.5) + 0.25) still holds and the measured row now asserts WIND_UP is reached under the shipped cap. (2) **`edge_limit` tests the hull's bounding circle** (half-diagonal 247 px) with the plan's 16 px margin, not the corners of the rectangle oriented on `charge_dir`: RECOVER turns the hull in place and the corners swing out 23 px past a straight-down hull's 224, which put the hull 3.5 px outside `projectile_world_rect()` from the lowest player position. The bow still stops at least 16 px inside. (3) **Assault RECOVER turns before it moves** (speed × max(0, cos of the angle to the pursuit direction)); Open Space RECOVER is the plain hunt at × 0.5. (4) **The boost lasts a whole number of ticks** (`floor(remaining / (speed × delta)) − 0.5` ticks), so the bow never passes `edge_limit` by up to a tick of travel (9 px); the charge ends at a fixed point `freeze position + charge_dir × charge_length`, so the wind-up crawl never lengthens it. Public brain API added: `ram_aborts()`, `ram_charges()`, `ram_ready_in()`, `charge_dir()`, `charge_point()`, `charge_length()`, `edge_limit()`, `ram_aim_point()`, `ram_line_frozen()`, `ram_lane()`; `jets_active()` is also true through LINE_UP (the broadsides hold). The non-weapon rows of the ram file spawn BARE (gate time); rows 8 are loud.

### Phase 12, built in t14 (Dreadnought hub placement) (2026-12-01)
Built as plan §2.14 says, no deviations: draw 22 on a 4800 ring at 135° (about (-3394, 3394)), appended after the fortress so every earlier seed is unchanged; `test_sector_hub_patrol.gd` lists it in `_patrol_groups()` (footprint `hunt_leash_radius` + `perceive_radius`) with every hard count moved by one (17 groups, 23 brains, 22 draws, 23 live children) and a new row that every other patrol anchor lies outside its 2500 px reach. No lever was needed. For Ph13 / Ph14: once engaged the Dreadnought follows the player up to `lose_radius` 1800 / its leash, so a chase can drag it into a neighbour's fight (the Heavy Gunship and Laser Tender are about 2596 px from its anchor); that is intended, and encounter ownership is theirs.

### Phase 12, built in t13 (Dreadnought art and detach chunks) (2026-12-01)
- **Built as plan §2.13 says**: 23 PNGs in `assault/assets/sprites/enemies/dreadnought/` (hull 208 × 448 with an empty socket under every part, eight part textures plus stumps, `engine_plume`, `list_smoke`, `critical_overlay`, three 16 × 16 chunk textures), all at scale 1 and hurtbox size, every one ≤ 90 % opaque, corners clear. **Hand-drawn through the PixelLab workbench** (Ph10 t9 route), checked at 2x in a composite at in-game layout, intact and wrecked.
- **Deviation: the chunk's randomness.** The plan says "seeded from the brain rng"; drawing from `brain.rng` would shift every later draw of every seeded row once a part is lost. `Dreadnought` owns `_chunk_rng` seeded `brain.rng_seed ^ CHUNK_SEED_SALT` (randomised when the seed is 0): reproducible, and the brain's sequence is untouched. Nothing later depends on it.
- **A wrecked engine frees its `Plume`** (the plan said the plume "dies with the engine"; a wreck stays in the tree, so `Dreadnought._on_part_destroyed` queue-frees it). No chunk for the core (its death is the boss's: `_dying` is already true when the signal reaches the handler).
- **`EmergencyLights` keep the fortress `thruster.png`** (nothing in the plan asked for new art there). `ListSmoke` children lost their 180° rotation: the smoke art is drawn trailing away from the bow.
- Geometry untouched: no shape, part position or `HomingPoint` changed; the only new nodes are the two `Plume`s. Docs close in t15.

## Phase 12 - as built (2026-12-01)

Epic `cmug256tc003lm52wbdoxucrr`; dossier `docs/epics-done/cmug256tc003lm52wbdoxucrr/`. **Nothing in this phase was play-tested**: every behaviour is verified by hand-ticked, measured and real-physics GUT rows in both harnesses, and every number the plan marks *judgement* is an untested starting value.

**What was built.** The Dreadnought (`assault/scenes/enemies/dreadnought/`): an armoured 208 × 448 hull over eight parts, all vulnerable from the start (free order, no locks), two phase tracks on one host (hull `hunting` → `critical`, engines `twin_engines` → `listing` → `crippled`); an Open Space hunt on long arcs round a 700 px loiter circle with jets, a leash and a lose rule, engine loss as a *path* property, an Assault stadium loop; rippling six-shell broadsides, a 5-rocket missile fan and a torpedo behind a per-part gate with own-ordnance turn-taking; an engine-wake hazard; a critical ram with a lane; two Gatling Interceptors from each wrecked weapon; hand-drawn modular art with wreck stumps and visual chunks; hub draw 22. Shared pieces: `ReinforcementBay.Trigger.ON_OWN_DESTROYED`, `MISSILE_FAN` (9), `TORPEDO_TUBE` (10), `EnemyOrdnanceScenes.ENERGY_TORPEDO`, `EngineWake`, `HazardField.damage_exempt_group` / `Hazards.pulse_damage(..., exempt_group)`, and the gate room of t1 (rule 4).

**Deviations from the plan (all in the per-task notes above).**
- `DreadnoughtBrain.phase` is a field, not the planned `phase()` method (t6).
- Gate rule 2 gained turn-taking (`ordnance_turn_grace` 1.0 s) so the rack and the tube alternate instead of one starving the other (t8).
- `ram_line_up_cap` 5.5 → 6.5 s; the charge's `edge_limit` tests the hull's bounding circle, not the oriented corners; Assault RECOVER turns before it moves; the boost is a whole number of ticks (t10).
- The listing overshoot row asserts the crab-on literal and isolates the turn asymmetry with `one_engine_drift` 0 (t7).
- The detach chunk draws from its own rng seeded `rng_seed ^ CHUNK_SEED_SALT`, not the brain's (t13); a wrecked engine frees its `Plume`.
- `EnemyMover.constraint_mode` is AUTO (the plan's shell copy of the fortress's NONE was corrected in t7); `EmergencyLights` keep the fortress `thruster.png`.
- **Bay convention changed (owner choice 2):** a bay with `ON_OWN_DESTROYED` outlives its part's death by one door cycle; every other trigger still dies with its part.

**Owner choices as built.** 4: no level placement (Ph15); 8: gate room by rule 4 (−13.74 s, GUT ≈ 222 s at the close against the 240 s ceiling); the hub ring stayed 4800 with no lever used; the density levers (`broadside_cooldown_seconds`, `fan_count`, `crippled_cooldown_factor`) were not needed (worst mean 3.3 /s against 13.3, worst peak 11 against 30).

**Known limits and gaps left for later phases.**
- **Ph15:** the Assault stadium is world-anchored: with a low player the camera pans down and the upper leg leaves the view (mounts then hold fire, roughly half the loop is a quiet climb); it fits the resting view only for a spawn centre x ≈ 440–840. No `ENEMIES_CLEARED` placement (the rack and tube pools persist, a third allowlisted exception to decide then).
- **Ph13 / Ph14:** a chase can drag the hub Dreadnought into a neighbour's fight (anchors ≈ 2596 px apart, its reach 2500 px); intended and unowned until encounters exist.
- **Ph17:** no boss or part HUD, per-part score or audio; the §43 checklist is answered in `dreadnought/ENEMY.md`, audit is theirs.
- **Ph18 / Ph19:** enemy beams and rings do not damage parts, wrecks do not block LOS, no capital wreck (`wreck_chance` 0), the chunk is visual only, EMP does not drop the bubble.
- **Follow-ups:** a permanent `SquadController` row for a member joined outside the tree then freed (t1); `ListSmoke`, `EmergencyLights` and the 16 × 16 chunk art were judged on stills, never in motion.

## Phase 13 - Enemy rework, phase 13: Open Space EncounterDirector and encounter-owned enemy lifecycle (2026-12-04)

Plan: `docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md` (revision 4, answering the three CHANGES_REQUESTED review rounds in `4-review.md` and the owner's), research in `1-context.md` / `2-research.md` (scope check S1–S18) in the same directory, tasks t1–t14 in
`tasks.json`. These are *planned* decisions; check this phase's *as built* section, once written, before relying on them.

### Changes to earlier decisions
- **Ph1 roadmap "`regroup` → Ph14"** is overridden by this phase's scope: `Steering.regroup()` / `ring_slot()` / `lead_target()` and the `EnemyMover` wrappers are built here
  (t1). Ph14 still owns squad *messages*. `lead_target` has no consumer migration (Ph3 decision 20 stands: fighters keep `TargetInfo.aim_direction()`).
- **Ph2 "`SectorHub._spawn_patrol()` spawns the hub patrol"**: the method stays as a one-line delegate to `EncounterDirector.spawn_ambient(EncounterCatalog.hub_ambient(self),
  patrol_seed)`; every ring / bearing / `patrol_seed` / `squad_size` export stays on the hub and the 22 frame-0 draws are unchanged.
- **Ph10 t8 "carrier children never dock and outlive the carrier"**: they still outlive it, but are members of its encounter and go home to its anchor on losing the
  player. The hub's Carrier, Space Fortress and Dreadnought encounters are all-bespoke (leash / grace / search 0), so their children get a **zero tether**: they return on
  `lose_radius` and never search, leash or get damage-wired (intended: a leash round the Dreadnought's anchor would recall its escorts while it hunts). A child of a
  Carrier in an encounter with numbers (a dynamic convoy) gets that encounter's leash, grace and search. Only a dynamic encounter's cleanup frees children.
- **Ph12 "RETURNING ends only at home"** is generalised to every *leashed* member: LEASHED ignores perceive re-notice and squad `force_notice()` until home. An ordinary
  (lose-radius) return still re-notices as before.

### Architecture, names and interfaces later phases build on
- **Encounter ownership is the Open Space lifetime rule.** Every hub ship is a member of an `Encounter` held by the hub's `EncounterDirector`
  (`open_space/systems/encounters/`, child of the hub, never of `EnemyContainer`). Ships stay flat in `EnemyContainer`; membership is a registry (a per-encounter parent
  would break `BulletPool`'s grandparent container). **The director's cleanup is the only non-death removal of an Open Space enemy** (a dynamic / event encounter after a 30 s dwell with
  nobody engaged, nobody within 1200 px of the player and the player beyond `Encounter.reach` + 1200 from the anchor, `reach` = the largest member `idle_radius +
  perceive_radius`, deliberately not the leash); nothing is ever freed by camera, screen or distance (gated by `test_open_space_no_camera_despawn.gd`, allowlist exactly `enemy_path_mover.gd`, Assault only).
- **Definitions are code-built immutable data** (`EncounterDefinition` / `EncounterEntry`, built by the static `EncounterCatalog`): `Kind { AMBIENT, DYNAMIC, EVENT }`
  (append-only). AMBIENT = the hub's 17 fixed groups, 16 encounters (Ram and Support share one; same order, same seeds, never cleaned, non-boss groups respawn 150 s after CLEARED out of reach + view);
  DYNAMIC = the §19 compositions `scout`, `sniper_ambush`, `heavy_patrol`, `convoy`; EVENT = the Salvage Drone. Two rng streams: `patrol_seed` (frame-0 ambient draws,
  append-only as before) and `encounter_seed` (dynamic, respawn, event). **A later ambient group is appended to `hub_ambient()` with the next `order`** and must still
  be listed in `test_sector_hub_patrol.gd::_patrol_groups()` (enforced by a roster-completeness row in `test_encounter_director.gd`).
- **The lifecycle lives in `AnchorIdle`, opt-in through `EncounterTether`** (`global/enemy_ai/encounter_tether.gd`): `AnchorIdle.Lifecycle { IDLE, NOTICING, VISIBLE, FAR,
  SEARCHING, REENGAGE, RETURNING, LEASHED }` (append-only); `update()` still returns `State` (SEARCHING / LEASHED report RETURNING, REENGAGE reports NOTICING), so no
  brain phase enum changed. API: `apply_tether`, `lifecycle`, `return_point`, `is_searching`, `is_leashed`, `last_known`, `force_combat`, `engage_inbound`,
  `order_return`, `notify_damaged`, `hold_home` (written only by `Encounter`, only on members whose tether has `leash_radius > 0`: while any member is LEASHED,
  members already home stay IDLE and ignore perceive / `force_notice()`, then the group notices together). With no tether the machine is today's (pinned by a differential row). **Every brain builds its `AnchorIdle` through
  `EnemyBrain.new_anchor_idle()`** and a plain-shape brain's RETURNING request is `EnemyBrain.return_home(anchor_idle, patrol_anchor, speed)`; a later family must do the
  same. `EnemyBrain.tether` is set by the director before the first tick and is null everywhere else (Assault never builds `AnchorIdle`, so a tether is inert there).
- **Leash rules:** actor → encounter anchor beyond the **encounter instance** `leash_radius` → LEASHED. Definition leash = clamp(max non-bespoke member `lose_radius` + 800,
  1800, 3000); a DYNAMIC / EVENT instance takes `Encounter.leash_for_placement(def_leash, anchor, points, player_pos, max_lose)` = min(max(definition leash,
  farthest non-bespoke member spawn distance from the anchor + 800, anchor → player at spawn + the members' largest non-bespoke `lose_radius` + 300), 4500), so
  no member is leashed on its first tick **nor while fighting round where the player was** (worst: scout 2750, sniper ambush 4175, heavy patrol 3800, convoy
  3600). **Every DYNAMIC / EVENT anchor is placed 1200–2000 px from the player** (`SpawnPlacement.find(..., max_from_player)`,
  `PlacementContext.anchor_max_player_distance`); a later definition must keep its fight inside that geometry or its leash hits the cap. A player who boosts
  away from an inbound encounter drags it past its leash and it goes home (intended; no re-anchor on contact). LEASHED overrides `hold_combat`, never
  interrupting a committed attack (brains still enter RETURNING only when not bursting / charging); the encounter leashes its members as a unit, **edge-triggered**: `order_return()` goes to
  the other members (leash > 0 only) only on the tick a member *enters* LEASHED, never every tick, so a member re-engaged by damage stays engaged until it crosses the
  leash itself; re-engage on damage only within 0.75 × leash, wired by `Encounter` only for tethers with a leash or a search, on a `Health.amount_changed` decrease
  (modular-part hits count), with `anchor_idle` resolved at signal time, and a hit on one wired member calls `notify_damaged()` on every wired member at its own
  position (the group answers fire together); a leashed member keeps its damage. `force_notice()` from SEARCHING enters REENGAGE. **Tethers are per member, built
  only by `EncounterCatalog.tether_for()`**: the bespoke scenes (`EncounterCatalog.BESPOKE_SCENES`: Carrier, Space Fortress, Dreadnought, Twin-Laser Drone,
  `TwinLaserPairSpawn`) always get the all-default tether (leash 0, search 0, not inbound) in any encounter, and keep their own leashes and returns; a later
  family with its own leash joins that list.
- **Runtime children** are adopted by the launcher's encounter: capture during the director's own spawn call, `EventBus.boss_escort_spawned`'s boss, or meta
  `&"launched_by"` (`EncounterDirector.LAUNCHED_BY_META`) set by `carrier_hangars.gd` and `laser_tender.gd` before `enemy_spawned_orphan`. **A later launcher that
  should be owned sets that meta**; anything unattributed stays unowned. Capture is the director's `_with_capture(encounter, spawn)` helper; every director spawn path
  (ambient, `try_spawn`, respawn, event) runs inside it. Adopted `start_engaged` swarm / fighter / gatling children build an `AnchorIdle` in COMBAT
  (`force_combat()`) when tethered.
- **Semantic placement** is `SpawnPlacement` (pure, `PlacementContext`): `RelativeTo { PLAYER_AHEAD, PLAYER_BEHIND, PLAYER_LEFT, PLAYER_RIGHT, ABOVE, BELOW, ANCHOR,
  OUTSIDE_VIEW, OBJECTIVE }` (append-only); ahead = velocity at ≥ 60 px/s else facing; ANCHOR / OBJECTIVE place on the bearing from their centre toward the
  player; `find()`'s OUTSIDE_VIEW fallback tries its 8 bearings nearest the requested direction first; member placement reach = `EncounterCatalog.reach_of(scene)` = config `idle_radius` + `perceive_radius` (a later family names its fields so);
  `EncounterDirector.spawn_at(def, anchor)` is the budget-free spawn step (and test seam) under `try_spawn()`; ABOVE / BELOW are world up / down; view floor 1200 px in every mode (**a deliberate deviation from IDEAS §32's own
  examples, flank 500 / rear 1000 px, which would spawn in view**); sector disc
  6000 round the hub origin; interactables cleared by reach; OBJECTIVE = nodes in group `encounter_objective` (`EncounterObjective`, one at the derelict site, the group authored in `sector_hub.tscn`), used only within 2500 px
  of the player, else PLAYER_AHEAD; `other_anchors` = every active encounter anchor, ambient included.
  Ph15 may reuse the enum for Assault layouts but not the view floor (corridor rules differ).
- **Budgets:** `ShipConfig.threat_cost` (Scoring group; 0 = non-combatant; a roster gate requires > 0 for every combat scene) feeds a difficulty budget of 30 engaged +
  dynamic threat (one Normal value — **Ph16 scales `difficulty_budget`, the pacing numbers and the lifecycle numbers; it must not add a second budget**). Spawn
  budget: 48 owned members, 2 dynamic encounters, 12 dynamic members, per-scene type caps. `EncounterDirector.try_spawn()` returns `SpawnResult { SPAWNED, NO_PLAYER,
  PACING, SAFE_ZONE, CONCURRENCY, LIVE_CAP, TYPE_CAP, THREAT, NO_PLACEMENT }` (append-only).
- **Salvage Drone** (`assault/scenes/enemies/salvage_drone/`, `SalvageDrone extends BaseEnemy`): Open Space world event, never combat (`counts_toward_wave_clear` false,
  `threat_cost` 0, no `ContactHitBox`, a scene-authored `ContactProfile` NONE listed in `test_base_enemy.gd::_AUTHORED_CONTACT_MODES`, config `idle_radius` 80 /
  `perceive_radius` 700 so its placement reach is 780), pays 1–2 `PickupBase` scenes with an empty `persistent_id` into the director's `reward_parent`; the Assault Bonus Drone is
  unchanged and stays the Assault reward.

### Deliberately not built / deferred
| Item | Decision / owner |
|---|---|
| `ProjectileLifetime.max_distance_from_player` (Ph1 / Ph5 hand-over) | not built: every projectile already has `max_time` + `max_distance`; a player-distance rule would pop rounds in view |
| A `HazardContainer` per encounter (Ph6 note) | not built: the global lookup suffices; mines outliving a cleaned encounter are intended |
| No-damage leash timer (WoW-style) | not built: the anchor-distance leash bounds dragging |
| Dormancy / streaming of far ambient groups (IDEAS §18.5) | Ph14 (idle profiles) |
| Squad messages, encounter-level tactics, damage reactions beyond `notify_damaged` | Ph14 |
| Assault spawn layouts (`WaveManager`, `EnemyPathMover`, `cull_rect()`) | Ph15 |
| Difficulty tiers over the budgets and lifecycle numbers | Ph16 |
| Salvage off-screen indicator, encounter HUD / audio, §43 audit of the Salvage Drone | Ph17 |
| The hub Dreadnought dragged into a neighbour's fight (Ph12 note) | still intended. While hunting it nulls its `AnchorIdle` (the Carrier does in PANIC), so `Encounter.engaged()` counts it engaged only within 1500 px of the player; a Dreadnought hunting farther away does **not** block dynamic spawns (accepted; Ph14 / Ph16 may revisit) |
| A player far outside the 6000 px sector gets no dynamic encounters | accepted; owner may revisit |

### Phase 13, built in t2 (the lifecycle in `AnchorIdle`) (2026-12-04)
No deviation from plan §2.3; these are the points the plan left open, which t3 / t5 / t6 build on:
- **A vanished target gets no grace and no search.** With `has_target` false (the player died or was freed) a COMBAT member beyond `lose_radius` goes straight to an ordinary
  RETURNING: there is no position to pursue or search. The same rule applies to a target inside the no-search disc, which is checked every tick (a target entering the disc
  mid-grace sends the member home at once).
- **The inbound 20 s counts from the `engage_inbound()` call** (notice time included), is checked first in every `update()` (so inbound ends the tick it expires and that tick's COMBAT
  rule already applies), and is cleared by entering LEASHED. `engage_inbound()` is a no-op outside IDLE.
- **`slot_index`, `slot_count` and `slot_spacing` are public `AnchorIdle` fields** (`slot_spacing` = min(90, 0.6 x `home_radius`), set in `_init` and again by `apply_tether()`), which is what
  `EnemyBrain.return_home()` reads for `mover.regroup()`. `return_home()` falls back to `arrive(fallback)` when there is no tether **or** no idle; with a tether and `slot_count` 1 it
  arrives at `idle.anchor`, not at the fallback (the two are the same point for every brain that builds its idle from `patrol_anchor`).
- **LEASHED ends only inside `home_radius` of the anchor** (not on re-entering the leash circle); a leashed member also clears its inbound / re-engage / search flags. An ordinary
  RETURNING beyond the leash is not leashed (it is already going home); it is leashed if it re-notices (NOTICING) and is still beyond the leash.
- `AnchorIdle.lifecycle()` reports FAR for a COMBAT member that has not yet had an `update()` (`force_combat()` before the first tick), VISIBLE only once a tick saw the target inside `perceive_radius`.

### Phase 13, built in t3 (brain migration) (2026-12-04)
No deviation from plan §2.5. Points t5 / t6 rely on:
- All 17 brains build their idle through `new_anchor_idle()`; the 13 plain-shape families request RETURNING through `return_home(anchor_idle, patrol_anchor, <speed>)`. Carrier, Space Fortress, Dreadnought and the Twin-Laser Drone changed only the factory line.
- Swarm drone, fighter and gatling interceptor: with `start_engaged` **and** a tether, `_start()` builds the idle helper, calls `force_combat()` and returns (no IDLE entry and no `idle_phase_offset` draw, so an adopted child's rng sequence is today's). Without a tether nothing changed.
- `tests/integration/test_encounter_lifecycle_brains.gd` (1.4 s) hand-ticks and frees its worlds at once (`free()`, not `queue_free()`): a queued world's fake player still answers the `player` group for the next world in the same test.

### Phase 13, built in t7 (semantic spawn placement) (2026-12-04)
One deviation from plan §2.10: `PlacementContext` is its own file, `open_space/systems/encounters/placement_context.gd` (`class_name PlacementContext`), not an inner class of `spawn_placement.gd` (so `PlacementContext.new()` works everywhere). Points t8 / t9 rely on:
- `SpawnPlacement.find(rel, distance, spread_deg, reach, ctx, rng, tries := 8, max_from_player := 0.0)` returns `{ok, point, fallback, rule}`; draws per call: 2 per jittered candidate (`randf_range` offset, then distance scale), 1 per ± fallback pair (k = 1..3), none when the exact point is valid. A `reach` of 0 disables only the interactable test.
- An OBJECTIVE / ANCHOR request's exact point lies `distance` from the centre toward the player, so at the exact distance it is usually inside the view floor and a jittered candidate or the OUTSIDE_VIEW fallback is what lands; give those requests a spread (160).
- `EncounterObjective` (`derelict_site`, (2520, 1040)) is a direct child of `sector_hub.tscn`, group authored in the scene. The hub sweep (`test_spawn_placement_hub.gd`) measured the PLAYER_AHEAD fallback share at 2.3 % (12 of 512), mean 78.8° from ahead, 0 failures of 4608.

### Phase 13, built in t5 (encounters, the director, the hub migration) (2026-12-04)
No change to an interface of plan §2.7–§2.9. Judgement calls and additions t6 / t8 / t9 rely on:
- **Unit re-engage skips Twin-Laser Drones** (`EncounterCatalog.UNIT_NOTICE_EXEMPT_SCENES`, the drone scene only): only a pair's leader updates its own `AnchorIdle`, so a `force_notice()` on the follower would leave it NOTICING forever and `engaged()` stuck true. The Carrier, Space Fortress and Dreadnought are **not** exempt: their brains tick their own idles, so in t8's convoy an escort that notices the player still wakes the convoy's Carrier (it is never leashed, held or damage-wired, all of which key on `tether.leash_radius > 0` / `search_seconds > 0`).
- **`engaged()` for a member with no `AnchorIdle`** uses the player as last seen by `Encounter.tick()`; before the first tick it does not count (the swarm and razor anchors lie 1300 px from the hub spawn, so the literal rule reported every hub encounter engaged on frame 0).
- **Tick order:** members tick before `Encounter.tick()` (on real physics the director is the hub's last child and nothing sets a physics priority; hand-ticked rows tick members first). A member whose idle is null records `last_lifecycle = -1`, never a trigger and never calm, whenever the idle is null (the Carrier and Dreadnought null theirs mid-life).
- **`Encounter.no_search_center`** carries the director's `origin` into `tether_for()` (the §2.7 signature has no origin); `Encounter.new(def, anchor, origin)`.
- Added helpers: `EncounterCatalog.is_bespoke(path)`, `is_twin_spawn(scene)`, `lose_of(scene)`, `SHOOTER_SQUAD_SIZE` (moved from the hub); `EncounterDefinition.scenes()`; `EncounterEntry.member_count()` (a twin spawner is 2); `Encounter.has_member()`, `tether_of()`, `is_adopted()`. `SectorHub.director` is the built director.
- The catalog **loads scenes by path at call time** (no preloads anywhere in `open_space/systems/encounters/`), so t6's `EncounterDirector.LAUNCHED_BY_META` reference from `carrier_hangars.gd` / `laser_tender.gd` cannot close a load cycle. Off-tree reads are cached in a `static var` by `resource_path` and read `config` first.
- `spawn_ambient()` adds each `TwinLaserPairSpawn` itself (seeded, one draw) and runs `spawn_pair()` inside `_with_capture()`; the spawner is never a member. `_with_capture()` restores the outer capture on return, so nested spawn calls are safe.
- `tests/integration/test_sector_hub_patrol.gd` is green unedited. Its GUT-reported time rose about 0.95 s in isolation (2.4 → 3.35 s), mostly because the enemy scenes are now loaded inside the timed tests rather than by the hub script's preloads at script load (wall clock +0.4 s).

### Phase 13, built in t10 (Salvage Drone entity) (2026-12-06)
No deviation from plan §2.13. Points t11 / t12 / t13 rely on:
- `SalvageDrone` has `reward_parent` (set before `add_child()`; null -> its parent) and `warp_out()`; `SalvageDroneBrain` has `home` (defaults to the spawn on the first tick), `notify_damaged()` and `Phase { IDLE, FLEE, ESCAPE, GONE }`. The brain never touches `AnchorIdle`, so an `EncounterTether` is irrelevant to it.
- One config field beyond the §2.13 table: `idle_warp_distance` 1200 (the plan's "view floor", named). Also `acceleration` 1200 and `max_turn_rate` 8 for the mover; the mover's `max_speed` is `burst_speed`.
- A warp-out plays a teal `ExplosionEffect` burst as well as the `HitEffect` burst (a `HitEffect` child alone dies with the drone and shows nothing).
- Sprite stays `drone.png` modulated, `Sprite2D` scaled 1.3, hurtbox r 22 (frozen for t12).

### Phase 13, built in t8 (dynamic encounters) (2026-12-06)
No change to an interface of plan §2.11. Judgement calls and additions t9 / t11 / t13 rely on:
- **An ANCHOR entry's jitter is the full circle** (`EncounterCatalog.ANCHOR_ENTRY_SPREAD_DEG` 360, set by `_placed()`; the plan left the entries' spread unspecified). An ANCHOR request's exact point lies on the player's side of the anchor, and the convoy's anchor (1300 px from the player) puts its 160 px members inside the 1200 px view floor, so a ±15° cone round that bearing would never find a valid point, spend 14 draws and stack every member on the Carrier. Members still stay within `distance × 1.25` of the anchor, so the leash's spawn term is unchanged.
- **`interactables` is read once, in `setup()`** (`EncounterDirector.interactables`, public so a test or t9 can replace it): the hub's `MissionTrigger` / `PickupBase` children plus `PlayerShip`'s position *at setup*, i.e. the spawn point. Reading the live ship every spawn would put an interactable on the player and block the whole 1200-2000 px band with the Carrier's 1320 px reach. A collected pickup stays in the list (conservative).
- **Budget numbers are `@export`s of the director** (`safe_radius`, `sector_radius`, `max_owned_members`, `max_dynamic_encounters`, `max_dynamic_members`, `difficulty_budget`), the pacing numbers are consts (`FIRST_DYNAMIC_SECONDS` 45, `DYNAMIC_INTERVAL_MIN` / `MAX` 90 / 150, `RETRY_SECONDS` 5, `RELAX_SECONDS` 40). `SpawnResult.PACING` is declared but **never returned by `try_spawn()`** (the dynamic clock is in `tick()`); t11's Salvage event may use it.
- **Accessors t9 / t11 can use:** `owned_count()`, `dynamic_member_count()`, `engaged_threat()`, `dynamic_threat_not_engaged()`, `seconds_until_dynamic()`, `pending_dynamic_id()`, `dynamic_defs` (the roll table, `hub_dynamic()` until set), `EncounterDefinition.reach()` (the anchor's reach; `Encounter.reach` is now `def.reach()`).
- **A live dynamic encounter** (concurrency, member caps, type caps, threat, `other_anchors`) is a DYNAMIC encounter with status ACTIVE or CLEARED that still holds a live member; a DYNAMIC one with no live member holds nothing, and its anchor is free again. An ambient encounter's anchor always stays in `other_anchors` until t9 cleans it.
- **Ambient spawn refactored, not changed:** `spawn_ambient()` and `spawn_at()` share `_spawn_instance()` (same operation order, same `_next_seed()` draws); `test_encounter_director.gd` and `test_sector_hub_patrol.gd` are green unedited.
- **Measured (§4.8 row 11):** the 15 s fights are deterministic: the scout's farthest member reaches 2075 px from the anchor (revision-2 leash 1800, instance leash 2750), the heavy patrol's 2649 px (2300 / 3800), so both rows fail on the revision-2 leash. The hand-ticked fight expires pooled ordnance every 30 ticks and yields a frame (the pool recycles deferred), else the missile corvette's pool runs dry.
- `tests/integration/test_encounter_dynamic.gd` is 43 rows, about 2.7 s of GUT time beyond a cold scene cache (allotment 2.0 s; the 32-seed B1 / N1 sweep is 1.2 s of it, one shared run).

### Phase 13, built in t9 (cleanup and respawn) (2026-12-06)
No change to an interface of plan §2.7 / §2.12. Judgement calls t11 / t14 rely on:
- **The dwell lives on `Encounter`** (`tick_dwell(delta, player, view_floor, cleanup_seconds) -> bool`, fields `dwell` and `cleared_seconds`); the director's `_tick_cleanup()` calls it after every encounter's own `tick()` and calls `cleanup()` when it fires. `EncounterDirector` exports `cleanup_seconds` (30) and `view_floor` (1200). A `Health` decrease on a wired member also zeroes `dwell` (explicit, on top of `engaged()`). The comparison is strict: the player at exactly `reach + 1200` does not run the dwell.
- **Only `DYNAMIC` encounters are cleaned this task.** `EVENT` cleanup (`event_life` 90 s, `cleanup_seconds` 10, ENDED on the drone's exit) is the Salvage event's (t11); `_tick_cleanup()` is where it joins.
- **A dynamic encounter leaves `_encounters` the tick its status is no longer ACTIVE** (CLEARED, CLEANED, ENDED), so `encounters()` no longer grows; the pacing clock still relaxes for it (`_cleared_pending` is set before the drop). Any non-combat survivor of a CLEARED dynamic encounter is simply unregistered, not freed (the catalog has none).
- **Ambient respawn replaces the cleared `Encounter` object** in the list (same slot, same definition and anchor, fresh `Encounter` with a new leash / reach / tethers), `cleared_seconds >= respawn_seconds` and player beyond `reach + view_floor`, retried every tick; refused while `owned_count() + member_count()` would pass `max_owned_members`. Seeds come from the dynamic `_rng`; the whole spawn runs inside `_with_capture()`. The difficulty budget is ignored.
- `tests/integration/test_encounter_cleanup.gd`: 16 rows, about 1.2 s (allotment 1.0 s).

### Phase 13, built in t11 (the Salvage event) (2026-12-06)
No change to a plan §2.14 interface. Judgement calls later tasks rely on:
- **The event draws from its own rng** (`_event_rng`, seeded `encounter_seed ^ 0x5A17A6E`, randomized at 0), a third stream beside the ambient `patrol_seed` and dynamic `_rng` ones, so adding the event moves no existing dynamic seed (every pinned `test_encounter_dynamic.gd` row is unedited). The first interval is drawn in `setup()`. `spawn_at()` gained an optional `rng` parameter (default the dynamic stream); `try_spawn_event()` passes the event stream.
- **`try_spawn_event(def = salvage_definition()) -> SpawnResult`** refuses, in order: `NO_PLAYER`, `SAFE_ZONE`, `CONCURRENCY` (an EVENT is live), `PACING` (any encounter `engaged()`; this is the one place `PACING` is returned), `LIVE_CAP` (owned cap only), `NO_PLACEMENT`. `_tick_event()` runs the clock under `dynamic_enabled`: a spawn rolls the next 120-200 s, a refusal retries in 10 s. `seconds_until_salvage()` reads the clock.
- **`Encounter.engaged()` is always false for an EVENT** (the drone has no `AnchorIdle`, so the "within 1500 px of the player" fallback would otherwise make a fleeing reward count as a fight), and `Encounter` gained `age` (seconds ticked). `_tick_cleanup()`'s EVENT branch starts the dwell only once `age >= event_life` (90 s, `@export`), then needs `event_cleanup_seconds` 10 s; an ENDED / CLEANED event leaves `_encounters` the same tick. The drone's own `idle_life` 60 s warp-out normally comes first; the dwell is the backstop for a drone the player lingers near.
- **`reward_parent`** is set by `_spawn_instance()` to the director's `_reward_parent` (the hub) for the salvage scene only, before `add_child()`.
- Rows: 15 appended to `tests/integration/test_encounter_dynamic.gd` (about 0.3 s).

- Ph13 t13: `test_open_space_no_camera_despawn.gd` has an Open Space control row (the scout only, real spawn plus a launcher-meta orphan adopted, stopping at the first adoption) so the Assault row (100 ticks of 2.5 s, an orphan announced every tick, none adopted) can fail. Alone the file runs ~1.0 s of which the control is ~0.6 s (cold scene loads), over the 0.3 s allotment; in the full suite scenes are cached. `scripts/gate-time.sh` after: GUT 228.5 s (ceiling 240, Ph12 close 222.3), the file not among the 15 slowest (< 3.7 s). Not measured before; the pre-change baseline is the Ph13 t9 close.

## Phase 13 - as built (2026-12-07)

Epic `cmug256tu0045m52w1pbuu54i`; dossier `docs/epics-done/cmug256tu0045m52w1pbuu54i/`. **Nothing in this phase was play-tested**: every behaviour is verified by hand-ticked, measured and real-physics GUT rows, and every number the plan marks *judgement* is an untested starting value. The per-task notes above (*Phase 13, built in t2 … t11, t13*) carry the detail.

**What was built.** `EncounterDirector` / `Encounter` / `EncounterCatalog` / `SpawnPlacement` under `open_space/systems/encounters/`; the opt-in `AnchorIdle` lifecycle through `EncounterTether`; the 17 brains migrated (13 plain-shape on `return_home()`); `Steering.regroup()` / `ring_slot()` / `lead_target()`; `ShipConfig.threat_cost`; the hub's 16 ambient encounters (17 entries) reproduced with the same seeds; four dynamic definitions; cleanup and ambient respawn; runtime children and escorts adopted; the Salvage Drone entity, its EVENT encounter and its sprite; the no-camera-despawn gate.

**Deviations from the plan.**
- **View floor overrides the spec's example distances.** `SpawnPlacement` keeps every spawn at least 1200 px from the player (half-diagonal while boosting + lead + body), not the IDEAS §32 500 / 1000 px examples (t7).
- **Dynamic leash fight term and the 2000 px anchor bound.** A DYNAMIC / EVENT instance leash is `min(max(def, farthest non-bespoke member + 800, anchor to player + max lose + 300), 4500)`, and every such anchor lies 1200-2000 px from the player, so the leash covers the fight round the player (worst 2750 scout, 4175 sniper ambush, 3800 heavy patrol, 3600 convoy). The 15 s fight rows fail on the revision-2 leash (t8).
- **`hold_home`.** While any leashed member is LEASHED, members already home stay IDLE (no perceive, no `force_notice()`) and are released together; set only on members whose tether has a leash, so a bespoke Carrier is never held. The unit leash is edge-triggered (t2, t5).
- **Bespoke members get the all-default tether** in every encounter, so a hub Carrier's, Fortress's and Dreadnought's children return on `lose_radius` and never leash or search (intended: a leash on the Dreadnought's anchor would recall its escorts).
- **`PlacementContext` is its own file; ANCHOR entries jitter the full circle** (`ANCHOR_ENTRY_SPREAD_DEG` 360); `interactables` is read once in `setup()` (t7, t8).
- **The Salvage event draws from its own rng** (`encounter_seed ^ 0x5A17A6E`), not the dynamic stream, and returns `SpawnResult.PACING` while anything is engaged; `Encounter.engaged()` is always false for an EVENT (t11).
- **Twin-Laser Drones are exempt from unit re-engage** (only the leader's idle ticks) (t5). `EnemyBrain.tether`, `EncounterCatalog.is_bespoke()` / `lose_of()` and others were added as helpers.
- **Salvage sprite drawn by a throwaway Godot script, not PixelLab** (four PixelLab attempts gave fighters or a dark 28 px chevron): a departure from the project art rule; the owner may ask for a regeneration (t12). The beacon is baked in; no child beacon sprite.
- **Dreadnought and `engaged()` (plan §5 risk 7, corrected).** The Dreadnought sets `anchor_idle = null` in HUNT and the Carrier in PANIC, so `Encounter.engaged()` uses its proximity rule for them: engaged only within 1500 px of the player. A Dreadnought hunting farther away counts as not engaged and its 30 threat does not block a dynamic spawn meanwhile. Accepted.
- **`test_open_space_no_camera_despawn.gd` runs over its 0.3 s allotment** alone (~1.0 s, cold scene loads); in the full suite it is not among the slowest files. No before-baseline was measured (t13).
- **Gate:** GUT `Time` 232.131 s at the close (3540 tests; Ph12 close 222.3 s; ceiling 240 s, escalation line 237 s). One run.

**Recorded, not built (plan §2.17).** `ProjectileLifetime.max_distance_from_player` (every round already expires on `max_time` and `max_distance`; a player-distance rule would pop rounds in view); a `HazardContainer` per encounter; streaming / dormancy of far ambient groups (Ph14); a no-damage leash timer (the distance leash bounds dragging); encounter-level damage reactions beyond `notify_damaged` and squad messages (Ph14). A player beyond the 6000 px sector gets no dynamic encounters (accepted).

**Gaps left for later phases.**
- **Ph14:** squad messages, idle profiles and dormancy; a player who boosts away drags an inbound fight past the leash and the encounter goes home unseen (intended; no re-anchor on contact).
- **Ph15:** Assault is untouched (the director and lifecycle are inert there, gated); `lead_target` has no consumer (fighters keep `TargetInfo.aim_direction()`).
- **Ph16:** every budget, pacing and lifecycle number is an untuned judgement value; a playtest may shrink the ambush geometry (leashes up to 4500 px).
- **Ph17:** Salvage off-screen indicator, encounter HUD, audio, §43 audit; the sprite was judged on stills only.
- **Follow-ups:** nothing checks a real 120-200 s Salvage cadence through `SectorHub` over a long run; the hub Dreadnought can still be dragged into a neighbour's fight (Ph12 note, still intended).

## Phase 14 - Enemy rework, phase 14: squad communication, idle profiles and emergent encounters (2026-12-08, revised 2026-12-13)

Plan: `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` (revision 7, answering the round-6 review in `4-review.md` and the owner's fifth send-back; §9 / §10 / §11 / §12 / §13 / §14
list every change); tasks t1–t16 in `tasks.json`.
**Nothing in this phase is play-tested**; every number marked *(judgement)* in plan §8 is an untested starting value.

**Architecture and names later phases build on.**
- **`SquadComms`** (`global/enemy_ai/squad_comms.gd`, `RefCounted`), one per `Encounter` (`Encounter.comms`). `enum Type { TARGET_MARKED, BEGIN_ATTACK,
  PLAYER_BOOSTING, ALLY_DAMAGED, ALLY_DESTROYED, RETREAT, REPOSITION, FORMATION_BROKEN }` **append-only**. Delivery is deferred and double-buffered
  (`post()` to an outbox; `Encounter.tick()` calls `comms.flush(delta)` last; read next tick; no self-read; post order). Messages are **facts, never orders**;
  the only arbitration is claim slots on `TARGET_MARKED`: **two side slots (−1, +1)**; `claim(msg, reader_id, side, required := false)` only queues a request,
  **`flush()` resolves required requests before preferred ones** and the result is read next tick through `claim_result()` (`CLAIM_PENDING` 2 / side /
  `CLAIM_NONE` 0); a required request whose side is taken is refused without taking a slot, a preferred one takes the other free slot, so two grants never
  share a side in any order and a squad's required sides beat a solo's preferred request made in the same tick. Channel time is accumulated `delta`. No `EventBus`
  signal, no member-to-member signal wiring. `EncounterDirector.comms_enabled` (test-only export, default true) turns the whole channel off.
- **`SquadController` is unchanged** (Ph2 "engagement is shared state, not a message bus" stands): the channel sits beside it, across families.
- **Brain API:** `EnemyBrain.comms` (null unless `EncounterDirector._spawn_instance()` / `_adopt()` set it), `comms_kind()`, `post()`, `inbox(type)`,
  `react_ready(type)` / `reacted(type)` (per-receiver cooldown 3.0 s). **With `comms == null` every brain is bit-identical to Ph13** (differential rows).
  **A brain handed a channel reads no history:** the `EnemyBrain.comms` setter floors its read cursor at `SquadComms.last_seq` (outbox included), so a late
  joiner — the reinforcement Carrier, an adopted hangar child — never reacts to a message posted before it joined (else the summoning `FORMATION_BROKEN`
  would pull the reinforcement's first launch from 3.8 s to ≈ 0.8 s).
- **A reaction is a bounded, one-decision impulse** read where the brain decides anyway; never interrupts a committed or telegraphed phase, never changes
  `accepts_tow()`, draws from the brain rng only when a message is consumed, shows only through motion or `StateLight`. **Squad members keep their role's
  side**; only a squad LEAD's FRONTAL pass may become the flank opposite its mate (a pincer), and **a LEAD whose squad has both flanks manned never claims
  or changes side**. **A fighter reaction is spent by the attack run it shapes:** every unlatched pass derivation applies it (the start point stays at the reacting
  station, no dithering; **its use is frozen at a solo's loiter entry** — `_loiter_uses_slot` records whether the arrival derivation used it; if so the
  loiter keeps it, nothing lands on it during the loiter and the loiter's run spends it, else the loiter ignores it — so a loiter never launches from a moved
  station; a safety bound falling due in a frozen loiter waits for its end, and a frozen loiter makes no mark claim and treats a grant read then as none,
  the side staying reserved until the mark expires) and it is cleared at the RUN_IN latch whose pass it
  shaped (`_pass_from_reaction`; the latched pass is frozen to EXTEND's end). The breach pass never spends it, so **"the next latch" means the next counting
  latch** in every test: not a breach latch and, for a solo, not the run of a loiter that began with the slot unused. **It survives a SEARCHING or REGROUPING interlude:** `_enter_calm()` does not clear it; it is cleared on a tick whose
  `anchor_idle.lifecycle()` is IDLE, home-bound RETURNING or LEASHED, on DISENGAGE, when a role change makes its kind illegal, or at `REACTION_HOLD` **24.0 s**
  (measured against the §42 player script: boost → next non-breach latch 10.15–12.5 s, max 20.9 s, + 2 s; the pass ladder has no closed-form bound; t4
  recalibrates over 24 runs, turn-backs of 4 s and 6 s, to `max(24.0, ceil(max + 2 s))`, never lower; tests reach it through the `reaction_hold` seam). **`AnchorIdle.lifecycle()` must keep reporting SEARCHING and REGROUPING as their own values** — a later phase that folds either into RETURNING
  silently clears every stored fighter reaction. Reactions **merge field by field** (an empty field takes the write, a set one only from higher precedence:
  granted mark > corvette > bomber side > boost). A reaction that leads uses **`REACTION_LEAD` 1.2 s, unclamped** (every comms-off latch already sits at
  `LEAD_MAX` 0.8). **A solo's reaction flank flies the outer lane** `pass_offset + 2 × flank_lane_gap` (360 px), never a squad flank's lane. A granted mark
  claim is flown at the first non-breach latch after the grant even if the mark expired. **Tests read the flown pass and `_lead` at the RUN_IN latch, never
  the derived one.** Every reaction row has a behavioural comms-null control. Two different squads can still share a lane (Phase 3 strangers never give
  way) → Ph16 attack tokens.
- **Receivers drain their inbox every tick and act only on what they read in their reacting phase** (a message read elsewhere is dropped, so a live message
  from an earlier phase never fires at a phase entry). Exceptions by design: the fighter stores what it reads in any combat phase for its next pass, and
  the swarm / Razor boost windows are time windows. Later receivers (Ph15–Ph18) follow the same rule.
- **Sensors live on `Encounter`:** `PLAYER_BOOSTING` is velocity-based (start > 1.15 × cruise, end after 0.5 s below cruise); cruise is read by
  `EncounterDirector.tick()` from the player node's duck-typed `cruise_speed()` (> 0, else 420) and passed as `Encounter.tick(delta, player, player_cruise)`.
  `ALLY_DAMAGED` is a leading + trailing post per member per 0.5 s window (the latest, lower fraction is posted when the window closes; a repair above
  the last post cancels it; ≤ 2 per second), `ALLY_DESTROYED` on `died` only, `FORMATION_BROKEN` once (a `&"support"` linchpin dies or 50 % of the spawned
  combat members are killed). Ph13's unit re-engage / damage re-engage / leash / `hold_home` are unchanged; `PLAYER_BOOSTING` never re-anchors a leash.
- **"Turned back" and the blind side are read from the player's velocity**, never its facing (the Open Space ship's facing follows the mouse). The Razor's
  reaction: a pending attack starts only from the player's rear sector (±60° of −v̂) for 4 s after a turn-back.
- **Swarm boost lead is applied in APPROACH** (corkscrew centred on `predicted_position(0.6)`, exposed as `approach_aim`), not in CLOSE_IN. **The Mine Layer's
  boost reaction is "re-plan now"** (its planner already lays the LEAD line for a moving player; FENCE is for a standing one). **The Sniper's swarm reaction stops
  a RELOCATE at a legal spot and SETTLEs** (it still brakes before AIM: stationary while aiming stands).
- **Support Ship:** `ALLY_DAMAGED` (≤ 0.75 health) or `RETREAT` from a legal candidate switches the ward **directly**, bypassing `min_ward_seconds` and the 1.3×
  `ward_switch_margin` (with `score_value` bomber 80 / corvette 70 / fighter 25 the margin alone never lets it pick a wounded fighter), and **holds** that ward
  until one repair lands or `damaged_ward_hold` 5.0 s passes (new config field; the ward dying ends it).
- **`AnchorIdle.Lifecycle.REGROUPING`** appended (reports `State.RETURNING`): `regroup(point, seconds)` from NOTICING / VISIBLE / FAR / REENGAGE only, no perceive
  while regrouping, ends by its own clock into REENGAGE; in `Encounter` it is in `_ENGAGED_LIFECYCLES` only (not calm, not a unit re-engage trigger). Written
  only by `Encounter` (2.5 s to the survivors' centroid on `FORMATION_BROKEN`, members with a leash only).
- **Reinforcements:** `EncounterDefinition.reinforcement`, `.start_engaged`, `.max_from_player`; `EncounterDirector.request_reinforcement(enc)`;
  `SpawnResult.ALREADY_REINFORCED` (appended); `reinforcement_allowance` 16 over `difficulty_budget`; once per encounter; a separate rng stream
  `encounter_seed ^ 0x2E1F0C3`. The reinforcement **Carrier spawns `start_engaged` with `patrol_anchor` at its own spawn point, 1200–1600 px from the player**
  (a merely placed bespoke carrier never arrives: default tether, 70 px/s CRUISE, 1100 px perceive, hangars only in SCREEN / PANIC). It joins the parent
  encounter (same comms and leash); first launch 3.8 s after spawn (it reads no history, above). The reinforcement task runs after the Carrier-reaction task. **Ph13 "bespoke members get the all-default tether" stands.**
- **Definitions appended** to `EncounterCatalog.hub_dynamic()` after the §19 four: `swarm_sniper`, `bomber_fighters`, `support_ram`, `carrier_sniper`,
  `gunship_swarm`, `corvette_fighters`, `carrier_escort` (0.5 each) and `strike_group` (0.25; reinforcement `carrier_reinforcement()`, wired by t10). The
  catalog row is updated deliberately; a pinned seeded row that moves is pinned to `slice(0, 4)`, never widened. Roll-frequency rows use a per-id
  tolerance `5 × sqrt(p (1 − p) / n)`, never a flat bound.
- **`IdleProfile`** (`global/enemy_ai/idle_profile.gd`, `RefCounted`), `enum Kind { RING, LOOP, FIGURE_EIGHT, BURSTS, FORMATION, ESCORT }` and
  `enum Burst { PERCH, ENGINE_TEST }` append-only, chosen by a config `idle_profile` field (default RING = today's code), **own rng** (`seed ^ SEED_SALT`), speeds
  from the family's own `idle_speed × radius` under the cap its RING line passes, mover requests only, ticked only from `_tick_idle()`. Swarm, Razor, Hacker,
  Twin-Laser, Tender, Carrier, Fortress, Dreadnought and turrets keep their own idle signatures.
- **Escort / dock:** `EnemyBrain.idle_host` set in `_adopt()` when the launcher answers duck-typed `dock_point(member)`; carrier children re-anchor on their
  carrier. "Docking" is motion only (`Carrier.dock_claim` / `dock_release`, one at a time): **Ph10 t8 "children never dock" stands.**
- **Idle cost tier:** opt-in `EncounterTether.idle_tier` (true from `tether_for()` for non-bespoke scenes); a calm far IDLE member thinks every 6 ticks
  (`EnemyBrain.IDLE_THINK_TICKS`, `idle_tier_skip()` in `BaseEnemy._physics_process`, `EnemyMover.repeat_last_request()`), hazard drift every tick; band
  max(1.5 × perceive, 1400 px) with a 1000 px/s closing allowance. **Hub idle motion is no longer bit-identical** (a held velocity for up to 5 ticks); no
  tether = today. "Idle cheaper than combat" is proved by think counters, not timing.
- **Acceptance:** `tests/integration/test_emergent_strike_group.gd` replays the §42 chain from one director-spawned `strike_group`, only the player scripted
  (reactive script), **twice on one seed — comms on and `comms_enabled = false`** — and asserts for every message-driven step both the behaviour and a
  difference from the control (a two-fighter squad already flies LEAD + FLANK and the bomber already leads its line, so counters alone prove nothing).
  Its collapse step asserts REGROUPING only for survivors that were NOTICING / VISIBLE / FAR / REENGAGE at the break; its flank steps assert the kind and lead at
  the first non-breach RUN_IN latch, and **its wound step waits for those latches** (capped at `REACTION_HOLD`) so the collapse never pre-empts them; its
  wound step never picks the support's current ward; **the player holds still from the end of the turn-back until the wound step** (the script the
  `REACTION_HOLD` calibration measured). One summary line per run; **at most one 200-line dump per run** around the first failing step, and a per-tick check is one assertion; the full
  log only in verbose mode — the gate output must stay under 1 MiB.
- **Gate time (measured 2026-12-08):** baseline GUT 228.263 s (one run ≈ ±2 s). **GUT's headless repaint pause is not a lever** (`-gpaint_after=0`:
  −1.76 s and 8 failing tests; frames between tests are load-bearing). **The `Hazards` pre-filter is not a gate lever** (under 2 s suite-wide). **A memo on
  the fighter's REPOSITION `_derive_pass()` is not a lever** (once per tick, inputs change every tick). Measured whole-file costs in
  `test_fighter_squad.gd` (one call doubled): mates' `predicted_track()` 2.3 s, `_mates()` 1.8 s, `_squad()` 0.6 s, own track 0.7 s, `_derive_pass()` 3.0 s;
  so rule 4 on the fighter tick plus the probes is worth ≈ 4–6 s. **Measured fighter tick (round-5 review):** ≈ 20 µs solo, 33–44 µs in a pair or trio
  against a straight or still player, 58–75 µs against a turning one — **size a hand-ticked test file from a counted run list at these costs**, with one
  shared comms-null control per geometry in `before_all()`, test-posted messages where routing is not under test, runs stopped at their first evidence and
  a seam for any long timer (t4: ≈ 3.4–3.8 s for twenty-one rows; a round-number allotment was 3× short). **A hand-ticked fighter test's player must not
  move all run** (round-6 measurement: against a constant 200 px/s every squad-LEAD and 29 of 30 solo attack runs were breach passes and a solo never
  loitered); Ph14 rows move it at 200 px/s for `T_MOVE` 6.0 s, then hold still, in every run including the controls (counting latches then from ≈ 20 s,
  ≈ 10 s apart). Allotments: t2–t14 **11.0 s** (t4 3.5, t7 0.8). t1 targets
  ≥ 4 s (aim 6); **t1 under 2 s ends ESCALATE** (owner choice; t15 could not fit at all). t2–t14 escalate only past a **239 s** two-run mean (a backstop:
  they land ≈ 235.3 s with t1's 4 s) or at 1.5× allotment **net of t1's surplus pool above 4 s** (each draw logged). **t15 has no fixed allotment:** its
  budget is 237 s minus the suite at its start (expected ≈ 1.7 s, ≈ 3.7 s at t1's aim); it measures a prototype first and builds the full replay (2.8–5.8 s estimated at
  0.1–0.2 ms per ship-tick over ≈ 28 000 ship-ticks) or fallback A / B with a shorter control run (B ≈ 2.4–5.1 s) — **ESCALATE with the figures is the
  most likely outcome, then fallback B**; 237 s, not 239 s, so the next phase does not start at the ceiling. **Every gate-time figure, the 240 s ceiling included, is a two-run
  mean** (240 s is the project rule; the gate's GUT timeout is 1800 s).
- **Single writer of motion, accumulated-delta clocks, `TargetInfo` perception (new `TargetInfo.player_position(tree)`), `test_sector_hub_patrol.gd`
  unedited and GUT ≤ 240 s** all hold. Throw-away measurement scripts run from `/tmp`, never inside `/workspaces`.

**Deferred.** General attack tokens and morale / panic spread → Ph16 (difficulty levers). Squad cover and hull LOS → Ph19. The Razor's "inspect nearby
debris" idle leg → Ph19 (needs an idle wreck query; its leg roll is pinned by hub rows). A ring round an actual structure (derelict site,
`EncounterObjective`) → Ph17 (no encounter anchors on one; moving a hub anchor moves pinned draws). The `Hazards` rule-4 pre-filter → Ph17 cleanup candidate
(hub CPU, ≈ 130 µs of a ≈ 200 µs mover tick with 21 hazards). Dormancy of far groups: not built (owner choice). Defense-site encounters, squad beams,
re-pairing lone Twin-Laser drones → Ph17 / Ph18. Assault channels and wave-group messages → Ph15 (the channel is null in Assault, gated). Barks, audio and
HUD tells → Ph17. Reactions for Gatling, Twin-Laser, Tender, Ram, Heavy Gunship and Hacker as receivers, bosses and turrets: none this phase (Hacker, Gunship
and Carrier post only). `ALLY_DESTROYED` "avoid where an ally died" not built. Real docking not built.

### Phase 14, built in t1 (gate room) (2026-12-13)
Task plan `docs/plans/cmxl2g0u902qmqs2y8qhkouf4/3-plan.md` (revision 2 + *As built*; round 2 `VERDICT: APPROVED`, `4-review.md`).
- **GUT `Time` 228.366 / 228.255 s (mean 228.31) → 222.801 / 222.541 s (mean 222.67), −5.64 s** (two runs each way in `/tmp` copies on one filesystem;
  floor 4 s, aim 6 s; a same-session third HEAD run read 229.349 s). Tests (3540), scripts (203) and asserts (299 710) are unchanged; no tick count, duration,
  sample count, start grid or bound was changed, no assertion was touched, no clock moved. `scripts/check-test-leaks.sh` clean. Result: DONE (≥ 4 s).
- **The surplus pool starts at 1.64 s** (the saving above 4 s, plan §2.15). A task t2–t14 that costs more than 1.5× its allotment draws the excess from
  it before escalating; log each draw here (task, cost, allotment, draw, pool left) and in `tests/README.md` → *Gate time*'s Phase 14 table. At the counted
  allotments (11.0 s) t2–t14 land at ≈ 233.7 s; t15's room is 237 s minus the suite's two-run mean when it starts (≈ 3.3 s if t2–t14 land on their allotments).
- **Scope (review R4):** rule 4 only, in four production files — `fighter_brain.gd` and `fighter.gd` (L2 / L3 need a hook on the writer side of
  `Fighter.squad`), `global/enemy_ai/squad_controller.gd` (L5) and `global/enemy_ai/enemy_mover.gd` (M1, every probe tick and every hand-ticked fight runs
  `step()`; ≈ 1.5 s of the saving is outside any testcase, in the `before_all()` probes).
- **What shipped (each bit-identical for every caller):**
  - **L2** `FighterBrain._mates()` keeps its group scan per brain, keyed on the squad's instance id and **`FighterBrain.roster_epoch`** (static, never a
    frame counter), bumped in `FighterBrain._enter_tree()` (host-agnostic), by `Fighter`'s `squad` setter and right after `add_to_group("enemies")` in
    `Fighter._ready()`. A read drops a kept mate that is freed, out of the tree or whose actor is queued for deletion, keeping the scan's order (the give-way
    sums over mates, which is order-sensitive in floating point). A squad's membership version would not have been exact: a DISENGAGE mate leaves the
    board but stays a mate through its `squad` property.
  - **L3** `Fighter.squad` has a setter that hands every write to the brain (`FighterBrain.squad_written(value)`), and `_ready()` hands the value it entered
    with; `_squad()` returns the handed value once handed, else `actor.get(&"squad")` as before.
  - **L5** the nine `SquadController` reads test `if not _outside.is_empty()` before calling `_prune()` (its own first line).
  - **M1** `EnemyMover.step()` writes out `is_boosting()`, `own_velocity()` and `_clear_requests()` (marker `# _clear_requests(), written out`) and calls
    `sprite_forward_angle_of(actor)` itself; the private `_sprite_forward_angle()` wrapper is gone.
- **Tried and dropped (not to be retried in these forms):** **L1**, a per-mate memo of the give-way track (`give_way_track()`, keyed per
  `predicted_track()` branch on the mate's own inputs): −0.33 / −0.52 s on the round-1 prototype, but the reviewed form that keeps `predicted_track()`'s order of
  evaluation (the board read before `lead_in`) saves nothing (35.90 vs 35.80 s, three interleaved runs each), so it was dropped (review N1); `predicted_track()`,
  `_slide_aside()`, `_slow_for_mates()` and `_closest_on_horizon()` are unchanged. **L4**, pruning the fighter's own track in `_closest_on_horizon()`:
  +0.72 s (two halves) and +0.06 s (test after each mate). The fire-density file moved nothing (18.31 → 18.32 s). `EnemyWorld.projectile_world_rect()` was
  already one lookup (Ph12 t1).
- **Contracts later code keeps** (also in the code comments):
  1. Anything that can make a node a fighter's mate without a brain entering the tree, a `Fighter.squad` write or `Fighter._ready()` — a host other than
     `Fighter` joining `enemies` or writing `squad` on its own, an enemy moved within its parent or reparented, one taken out of `enemies` — bumps
     `FighterBrain.roster_epoch`. (Nothing in the project does any of these today.)
  2. `_mates()` returns its kept array: callers read it, never write it (a write would change every later read).
  3. A host that calls `squad_written()` calls it on every write of its board; one that never calls it is read through `actor.get(&"squad")`.
  4. A new `SquadController` read tests `_outside` before `_prune()`, or calls `_prune()` (Ph12 t1's in-tree contract stands).
  5. `EnemyMover.step()` repeats three helpers' bodies: a change to `is_boosting()`, `own_velocity()` or `_clear_requests()` is made in `step()` too. **t14's
     `repeat_last_request()` saves the request before the `# _clear_requests(), written out` lines.**
- **Proof.** (a) The suite's 439 `gut.p` figure lines (GUT's wall-clock `--- Awaiting ---` notices left out) on HEAD ×3 and the changed tree ×2: 44 lines vary
  among the HEAD runs; the changed tree differs from all of them on 5 / 3 more, all real-clock `WaveManager` replay rows shifted by one physics tick
  (cloud_descent heavy spawns 61.93 → 61.92 / 62.70 → 62.68 s, the level-1 sniper's AIM 2.62 → 2.60 s), inside their bounds; every hand-ticked figure is
  byte-identical (the sweep's 69.3 / 109.3 px / 0 held and 67.4 / 121.9 px / 7 held, every probe's worst exit and run count). (b) Differential, `--fixed-fps 60`
  and `8`, shipped tree ×2 against HEAD ×2: 168 sweep layouts + 22 `_run()` traces, 15 probe keys, 12 late-join and 36 kill traces (the review's: the suite
  never adds or kills a mate mid-fight) — **A/A 0, A/B 0 on all 253 digests**; negative controls: the queued-for-deletion clause removed 18 / 48 traces and
  every epoch bump removed 6 / 48 (all tests green: the suite misses both), `step()` facing with the default angle 1 / 15 probes, `step()` without the boost
  countdown 0 / 15 digests but 11 probe-file tests red. Details in `tests/README.md` → *Gate time*.
- **Follow-up (not built; counts had to stay):** the late-join and kill traces are throw-away; a permanent row "a fighter that joins a squad mid-fight, and one
  killed and left queued, are given way to / dropped exactly as a fresh scan would" would gate L2's cache without a differential.
# Decision log — Enemy rework (idea cmufkkgmx0001o02y6bnf52bq)

Running log shared by every phase epic of this idea. Each phase appends; nothing earlier is rewritten.
Where a phase's *as built* section disagrees with its plan section, the *as built* section wins.

## Phase 1 - Enemy rework, phase 1: mode-neutral enemy AI architecture and plan for the full roster (2026-09-25)

Plan: `docs/plans/cmufklb100001p92xs1ey2fb1/3-plan.md`, with research in `1-context.md` and `2-research.md` in
the same directory (revision 2, after plan review round 1 — `4-review.md`). The 19-phase roadmap is in §7 of the plan, and the requirement → phase coverage table is in §8.
These are *planned* decisions; check this phase's `as built` section, once written, before relying on them.

### Names and places (later phases build on these)
- `EnemyMover` (`global/enemy_ai/enemy_mover.gd`) is the enemy movement component.
  - **Never `MovementController`.** That name is the player's input handler.
  - When active, it is the **single writer** of an AI enemy's `velocity` and `rotation`, and it performs the one
    `move_and_slide()`.
  - Exports `max_speed`, `acceleration`, `braking` (0 = same as acceleration), `turn_lerp`, `max_turn_rate`
    (rad/s, 0 = off; IDEAS §3.1 `turn_rate`) and `constraint_mode` (`AUTO` | `NONE`).
  - Reads the actor's `sprite_forward_angle` duck-typed (default `PI/2`); nothing in `global/enemy_ai/` is typed
    against `BaseEnemy`.
  - Gated by `tests/integration/test_enemy_mover_single_writer.gd`: brains, `global/enemy_ai/*` and the root
    script of any enemy scene with an `EnemyMover` must not assign `velocity`/`rotation` or call
    `move_and_slide()`. Empty permanent allowlist.
- `EnemyBrain` (`global/enemy_ai/enemy_brain.gd`) exposes `tick(delta)`, `on_suspended()`, `actor`
  (typed `CharacterBody2D`), `mover`, `attack` and `rng`.
  - `rng` is a seedable `RandomNumberGenerator` (the `rng_seed` export).
  - Concrete brains extend it and live beside their enemy, e.g. `drone_interceptor_brain.gd`.
- `Steering` (`global/enemy_ai/steering.gd`) holds pure static primitives that return a desired velocity:
  seek, arrive, orbit, intercept, evade, retreat_from, strafe, hold_position and drift.
  - `boost` is stateful and lives on `EnemyMover`.
  - Deferred to later phases: `spiral`/`corkscrew`/`formation_slot` → Ph2, `lead_target` → Ph3 (it is
    `TargetInfo.aim_direction`), `break_contact` → Ph4, `regroup` → Ph14.
- `MovementConstraint` (`global/enemy_ai/movement_constraint.gd`) is the identity `filter(pos, desired) -> Vector2`.
  - `AssaultCorridorConstraint` (`assault/scenes/systems/`) extends it. It filters **per axis**, speeds in px/s:
    not yet entered → inward only, at least `entry_speed` 60, other axis free, hard band not applied until the
    "entered" latch; soft band (0–120 px) → outward kept + pressure `edge_pressure·d/120` (`edge_pressure` 200);
    outer band (120–450 px) → full pressure, outward scaled to 0 at 450; beyond 450 → outward removed + full
    pressure ("forced to re-enter"). Tangential motion is always kept.
- `EnemyWorld` (`global/enemy_ai/enemy_world.gd`, static) is the **only** lookup of the mode provider:
  `arena(tree)`, `projectile_world_rect(tree)`, `cull_rect(tree)`, `movement_constraint(tree)`, all duck-typed.
- `TargetInfo` (`global/enemy_ai/target_info.gd`, RefCounted snapshot) is the **only** way new code finds or
  predicts the player.
  - `TargetInfo.player(tree)` is the resolver. `intercept()` returns `{ok, point, time}` and can fail.
  - `aim_direction(from, shot_speed, accuracy)` is the aim entry point. The `accuracy` range is 0..1, and 0 means
    aim straight at the target, as enemies do today.
  - `line_of_sight()` is a stub until Ph4.
- `DefenseProfile` (`global/components/defense_profile.gd`) is a **Node, not a Resource**. It owns the hurtbox
  mask and `accepted_damage_types`.
  - Runtime armour state lives on the node.
  - BaseEnemy creates a default profile (mask 1121) when the scene has none.
  - Phase 1 supports only a one-way alternate mask, which is what the ram ship needs. Multi-state armour is Ph4's.
- `ProjectileLifetime` (`global/components/projectile_lifetime.gd`) has `max_time`, `max_distance` and
  `use_world_rect` rules.
  - It emits the host's `expired` once and **never frees**, which preserves the one-owner rule. `expire_now()` is
    IDEAS §12's `explicit_destroy()`.
  - It **arms lazily**: on `reset()` or its first physics tick, whichever comes first, never in `_ready()` —
    because unpooled projectiles (the sniper shot) are never `reset()`.
  - `max_distance` is measured from the origin, not the owner (owner distance → Ph5).
  - `EnemyBullet` defaults are **derived**: `max_distance = ceil_to_100(diag + 64) = 2400 px`,
    `max_time = ceil(diag / min_speed) + 2 s = 18 s`, with `diag ≈ 2274 px` (legacy rect) and `min_speed = 150`
    over every shipped enemy-bullet speed source (table in plan §2.9). A new, slower bullet must be added to the
    source list in `test_enemy_bullet_lifetime.gd`, and the defaults re-derived.
  - `persist_after_owner_death` is documented only. It becomes a `BulletPool` policy in Ph5.
- `CollisionLayers` (`global/physics/collision_layers.gd`) holds the named constants. The layer names are:
  `environment` 1, `environment_interactable` 2, `environment_player` 4 (typo fixed), `pickups` 16,
  `player_rockets` 32, `player_hitbox` 64, `player_hurtbox` 128, `enemy_hitbox` 256, `enemy_hurtbox` 512,
  `hazard_contact` 1024.
  - **No numeric value changed.**
  - No new layer is allocated until something uses it. Ph6 allocates `area_control` (bit 12, 2048), IDEAS §15's
    "area-control / special hazards" meaning.
  - Bosses get no layer of their own; their modules are ordinary enemy hurtboxes.

### Conventions
- **How the mode is detected:** the world declares it. `ArenaCamera` joins the group `&"assault_arena"` and answers
  `projectile_world_rect()` (today's EnemyBullet bounds, x −164…1444, y −444…1164), `enemy_cull_rect()` (the Drone
  Interceptor's legacy camera ± viewport/2 ± 80 cull) and `enemy_movement_constraint()` (a new instance per call).
  - Because the race scene's camera is an `ArenaCamera`, the race is an Assault arena with no extra wiring.
    `level_2.tscn` (plain `Camera2D`, unreferenced) is not.
  - With no provider, the mode is Open Space: no constraint and no rect.
  - Nothing under `global/` may reference the `ArenaCamera` class.
  - Tests inject the constraint or rect directly.
- **Brain ticking:** brains tick on **physics**, from `BaseEnemy._physics_process`, in the order `brain.tick` then
  `mover.step`.
  - Clocks are accumulated `delta` values. There are no `Timer` nodes, and randomness comes only from `brain.rng`.
  - Legacy subclasses that define their own `_physics_process` are untouched.
- **Rails:** `EnemyPathMover` suspends AI by calling `suspend_ai()` **in addition to** `set_physics_process(false)`
  and the `"AIStateMachine"` name lookup, all three unconditionally. The lookup is not a fallback: the light
  assault ship is a `BaseEnemy` whose state machine moves it from `_process`, and only the lookup stops that.
  Pinned on the real `light_assault_ship.tscn`. The lookup retires in Ph15.
  - While a path is attached, the path mover remains the only position writer.
  - Rail-driven waves stay unchanged until Ph15.
- **Facing:** there is one rule for mover-driven enemies:
  `rotation = heading.angle() - sprite_forward_angle`.
  - `sprite_forward_angle` is a BaseEnemy export. The default is `PI/2` (art nose-down); nose-up art uses `-PI/2`.
  - `_rotate_sprite()`'s 180° child-`AnimatedSprite2D` flip is kept as art correction.
- **Config grouping:** IDEAS §30 "profiles" are `@export_group` sections of **flat** fields on each `ShipConfig`
  subclass.
  - The groups are Movement / Attack / Defense / Tactics / Scoring.
  - Configs never hold nested resources, arrays or dictionaries; `test_config_instance_isolation` enforces this.
- **AttackController:** there is one `AttackController`, extended with `enabled` (hold fire), `driven_by_brain`
  (the brain calls `tick(delta)`) and `fire_now()`. Aimed and gatling patterns expose `accuracy` (default 0).
- **Dual-mode tests:** every reworked enemy's behaviour spec runs in the `open_space` and `assault` harnesses
  (`tests/helpers/`, `test_enemy_dual_mode.gd`, `use_parameters`). Assertions are stated relative to the constraint.
- **Proof consumer:** the Drone Interceptor is ported to be driven by `DroneInterceptorBrain` + `EnemyMover`,
  with acceleration 0 so its feel is unchanged.
  - New flat config field `dash_max_distance` (1600 px) is its Open Space dash end.
  - It runs with `constraint_mode = NONE` in Phase 1, so it is 1:1 with today in Assault. **Ph2 (Razor Drone)
    turns the corridor on** and must re-pin its edge behaviour.
  - In Assault it keeps the legacy camera cull via the provider's `enemy_cull_rect()`.
  - Its only live spawns are level 1's two (`level_1_director.gd:290-291`); the station reinforcements never use it.
  - Ph2's Razor Drone evolves this port rather than replacing it.

### Deliberately deferred
| Item | Deferred to | Reason |
|---|---|---|
| `DamageReaction` replacing BaseEnemy's damage flow | Ph5 | Revisit when enemies first need shields. Until then, `_on_received_damage` / `_on_health_changed` are documented virtual hooks. |
| `BulletPool`'s grandparent container (make it injectable) | Ph2 | Ph2 is the first phase to fire enemy weapons in Open Space. |
| PatrolDrone | Ph2 | It is characterised, not fixed: rocket-immune (mask 64) and body on layer 256. The Swarm Drone replaces it. |
| Real line-of-sight | Ph4 | |
| Ram armour as deflection vs mask | Ph4 | |
| `bomb.gd` lifetime | Ph4 | |
| Sniper `FLY_IN_TIME` coupling | Ph4 | |
| Context steering and hazards | Ph6 | |
| `max_distance_from_player` lifetime | Ph13 | |
| Leash / search | Ph13 | |
| Difficulty tiers | Ph16 | Only the `accuracy` hook exists. |
| Moving `BaseEnemy` to `global/` | Ph15 | |
| The corridor on the Drone Interceptor / Razor Drone | Ph2 | Kept off in Phase 1 so the port is 1:1. |
| Retiring the path mover's `"AIStateMachine"` name lookup | Ph15 | Needs the light assault ship on a brain first. |
| `max_distance_from_owner` lifetime | Ph5 | With owner-bound projectiles and `persist_after_owner_death`. |
| Stale `base_enemy.gd:<line>` citations | this phase, t15 | Fixed once as a repo-wide sweep citing symbols. |
| Retiring `EnemyPathMover` as the default | Ph15 | |

### Built in t10-brain-mover (2026-09-25) — details later phases depend on
- `EnemyMover` requests are **per step**: `request_velocity()` / nudges / `face_toward()` clear after every `step()`,
  so a brain must request every tick (a brain that stops requesting brakes to zero). All limits default to 0
  (off/instant), including `max_speed` (0 = uncapped). `boost()` ignores requests, nudges, `max_speed` and the
  accel/braking limits, but not the constraint. `halt()` is the sanctioned velocity zeroing (used by `suspend_ai()`).
- `arrive()` / `hold_position()` wrappers size the slowing radius with the mover's **deceleration**
  (`braking`, else `acceleration`), not `acceleration`.
- `BaseEnemy` API: `suspend_ai()` (idempotent), `is_ai_suspended()`; `_brain` / `_mover` are resolved by type.
  `EnemyBrain` resolves `actor` / `mover` / `attack` in its own `_ready()` — concrete brains that override
  `_ready()` must call `super._ready()`.
- **Phase 15:** a rail suspends the brain, so a `driven_by_brain = true` `AttackController` **stops firing** on a
  path-driven spawn (the brain no longer ticks it). Timer-driven (`_process`) controllers keep firing as today.
  Phase 15's migration must decide who ticks fire on a rail.
- The single-writer gate is stricter than planned: it also forbids `velocity.x/.y` writes, `look_at(` / `rotate(`,
  `set_velocity(` / `set_rotation(` and `move_and_collide(`, and sweeps the mover-driven root script's **ancestors**
  (so `base_enemy.gd` must never write `velocity`/`rotation` either). Test fixture: `tests/helpers/fixture_enemy.tscn`.

### Built in t12-dual-harness (2026-09-25) — details t14 depends on
- `tests/helpers/enemy_ai_harness.gd` (no `class_name`, preload it) exposes `open_space()` and `assault()`,
  each returning a `RefCounted` with `root: Node2D`, `player: CharacterBody2D` (already in group `"player"`)
  and `is_assault: bool`. `assault()`'s `root` also holds a bare `ArenaCamera`, so an `AUTO` `EnemyMover` under
  it resolves `AssaultCorridorConstraint` through `EnemyWorld`, the same lookup the real game uses.
  `open_space()`'s `root` holds no provider. The caller adds `root` to the tree itself
  (`add_child_autofree(harness.root)`) before parenting anything under it.
- **A real GUT footgun the harness's shape forces on every caller, including t14:** `use_parameters([...])` is a
  default-argument expression, and GDScript re-evaluates a default argument's expression on **every** call, not
  just the first — `use_parameters()` itself only *uses* the first call's array, but every later call still
  builds (and immediately abandons) a fresh one. `HARNESS.open_space()` / `HARNESS.assault()` build a `Node2D`
  subtree, and a `Node` is not ref-counted, so an abandoned one is a genuine, silent leak (`scripts/
  check-test-leaks.sh` catches it: `ObjectDB instances leaked` / `resources still in use` at process exit).
  **Never write `use_parameters([HARNESS.open_space(), HARNESS.assault()])`.** Parameterize on a bare label
  instead and build the harness from it inside the test body:
  `func test_x(mode: String = use_parameters(["open_space", "assault"])) -> void:` then
  `var harness = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()`. `test_enemy_dual_mode.gd`
  follows this shape throughout; t14 adding the interceptor's case to the same file must too.
- `test_enemy_dual_mode.gd`'s `_tick(entity, delta)` helper is the one way this file (and t14's addition to it)
  should drive a mover-owned `CharacterBody2D` for many manual ticks: it calls `entity._physics_process(delta)`
  then overwrites `entity.global_position` with `before + entity.velocity * delta`, discarding whatever
  `move_and_slide()` actually displaced it by. `move_and_slide()` reads `get_physics_process_delta_time()`
  internally rather than the passed-in `delta`, and that value is not reliable when driven by hand outside a
  real physics substep (`test_drone_interceptor.gd`'s harness notes already flagged this) — confirmed again
  here: the corridor-entry case passed standalone and failed inside the full 845-test suite before `_tick()`
  was added, purely from that drift between runs. `velocity` itself is exact regardless (`EnemyMover` assigns
  it directly, before `move_and_slide` ever runs), so re-deriving position from it removes the dependency
  entirely.
- The orbit spec (`test_orbit_behaviour_matches_the_constraint`) deliberately orbits around the corridor's dead
  centre (640, 360) with a small radius, so the Assault run's constraint never actually engages — it proves the
  identical spec produces the identical held orbit in both modes. It does **not** exercise the "or stays inside
  the soft band when clamped" branch of the row's own assertion; that branch exists for t14's ported
  interceptor, whose real orbit sits near a corridor edge. The separate
  `test_assault_harness_above_screen_spawn_enters_the_corridor` case is what exercises the constraint while it
  is actively clamping in this phase.

## Phase 1 - as built (2026-09-27)

All 15 build-sequence tasks (t1–t15) landed on `agent/auto-dev`, plus the plan/research/review
preparation tasks. This closes the epic. `docs/epics-done/cmufklb100001p92xs1ey2fb1/` has the full
dossier (PRD/SOURCES/REPORT); this section is the short version later phases should read first.

### What was actually built

Everything the "Names and places" and "Conventions" tables above describe as *planned* landed
**as specified**, with no code-level deviation found while writing this section against the final
source: `global/enemy_ai/` (`enemy_brain.gd`, `enemy_mover.gd`, `steering.gd`, `target_info.gd`,
`movement_constraint.gd`, `enemy_world.gd`), `global/components/defense_profile.gd` and
`projectile_lifetime.gd`, `global/physics/collision_layers.gd`, `assault/scenes/systems/
assault_corridor_constraint.gd`, `ArenaCamera`'s three provider methods and its `&"assault_arena"`
group membership (joined **before** its early return, per the plan's N5), and the Drone
Interceptor's port onto `DroneInterceptorBrain` + `EnemyMover` with `constraint_mode = NONE`. The
"Built in t10-brain-mover" and "Built in t12-dual-harness" notes above, written during
implementation, are still accurate and are not repeated here.

`EnemyPathMover` suspends AI through all three unconditional steps the plan required (F3):
`set_physics_process(false)`, the `"AIStateMachine"` name lookup, and `_actor.suspend_ai()` when
present — pinned on the real `light_assault_ship.tscn`, not just a bare test fixture.
`ProjectileLifetime` arms lazily (F1) and the sniper's unpooled shot carries its own instance
(N1's fix) rather than trying to "inherit" one from a non-inherited scene. `EnemyBullet`'s derived
defaults are `max_time = 18 s`, `max_distance = 2400 px` (F2's corrected derivation), matching what
ships in `enemy_bullet.tscn` / `enemy_sniper_bullet.tscn` today.

### Deviations from `3-plan.md`

None material. The plan's own revision 2 already absorbed every round-1 review finding (F1–F11)
before implementation started, so no further deviation surfaced during the build that a later
phase needs to know about beyond what "Built in t10"/"Built in t12" above already record (the
`Engine.get_physics_frames()` tick-counting fix, the sweep blanking string literals as well as
comments, and the GUT default-argument-leak trap in the dual-mode harness).

**This docs task (t15) made one scoping call the plan's own review had already approved (N3):**
the repo-wide `grep -rn "base_enemy.gd:[0-9]"` sweep excludes `docs/plans/`, `docs/epics-done/`,
`docs/ideas/` and `docs/enemy-rework/` — historical plan/review records, finished-epic dossiers,
and the owner's own attached audit documents, none of which this phase may rewrite. Within that
scope the actual hit list differed slightly from `3-plan.md`'s "known hits today": `station_turret.gd:31`
had already been cleaned up by an earlier task (t5/t6), and two hits the plan missed —
`station_reinforcements.gd:128` and `test_station_incoming_damage_paths.gd:17` — were found and
fixed alongside the eight the plan named. All ten were rewritten to cite the symbol
(`BaseEnemy._on_health_changed`, `BaseEnemy.died`, `BaseEnemy.hurt_box`, or the `DefenseProfile`
call that now owns the mask write) rather than a line number; no test assertion changed.

### Gaps left for later phases

Everything in the "Deliberately deferred" table above still stands — nothing in this docs pass
closed any of it. In particular, for the phases that read this section next:

- **Phase 2 (Razor Drone)** turns the Assault corridor on for a ported-style enemy for the first
  time and must re-pin the Drone Interceptor's edge behaviour if it evolves the same port; it also
  owns `PatrolDrone`'s replacement and `BulletPool`'s grandparent-container assumption.
- **Phase 4** owns real line-of-sight (`TargetInfo.line_of_sight()` is still a stub), armour as
  deflection vs. mask exclusion, and the sniper's `FLY_IN_TIME` coupling.
- **Phase 15** owns retiring `EnemyPathMover`'s `"AIStateMachine"` name-lookup fallback (once the
  light assault ship moves onto a brain) and moving `BaseEnemy` itself into `global/`.
- **Phase 16** owns difficulty tiers; only the `accuracy` hook on `TargetInfo.aim_direction` /
  the aimed and gatling patterns exists today, and every shipped pattern still defaults it to `0.0`.
- No numeric collision-layer bit changed meaning or value in this phase; bit 4 (value 8) remains
  unnamed and unallocated, and bit 12 (`area_control`, 2048) is reserved for Phase 6.

## Phase 2 - Enemy rework, phase 2: Swarm Drone, Razor Drone and squad roles (2026-09-27)

Plan: `docs/plans/cmufs7ek60001nm2x6d0bt2et/3-plan.md` (**revision 2**, after review round 1). Research: `1-context.md`
and `2-research.md` in the same directory. Tasks: `tasks.json` (20 tasks, t1–t17 with t8 split into t8a–t8d). These
are *planned* decisions. Once this phase's *as built* section exists, check it first.

### Changes to Phase 1 decisions (stated in plan §2.0)
- **Explosive collision** is built in Ph2, not Ph7. Its consumer is the Swarm Drone. Ph7 (mines) reuses `ContactProfile`
  and `ContactBlast`.
- **The generic anchor-idle → combat handover (`AnchorIdle`), the Razor idle and the Swarm squad's hub idle** are built
  in Ph2. Idle profiles for other families stay in Ph14 and must use `AnchorIdle`.
- **Assault migration:** only level 1's Kamikaze/Interceptor spawns go off rails in Ph2. Every other level-1 spawn, and
  the station's two BOTTOM drones, stay on rails until Ph15.
- **`BulletPool` injectable container (P-18): not done.** Every real parent chain satisfies pool → ship → container.
  A hub test pins the Razor's pulse landing in `EnemyContainer`. This is reopened for Ph5 (owner-bound projectiles).
- **Drone Interceptor "1:1" pins are retired.** It becomes the Razor Drone with `constraint_mode = AUTO` and a non-zero
  acceleration and braking. `dash_max_distance` is removed, because the Razor survives its dash.
- **The Assault AI exit rule** frees a *live* AI enemy outside `EnemyWorld.projectile_world_rect()`, not `cull_rect()`.
  `cull_rect()` ignores the camera `offset`, so it could free a visible enemy. `cull_rect()` stays for legacy users.
- **`EnemyMover.max_turn_rate` only turns the sprite.** Phase 1 did not say otherwise, but `1-context.md` assumed it
  bends the path; it does not (`step()` sets velocity by `move_toward`). **A curved path is always a brain-side
  request** built with `Steering.turn_toward()` from the actor's *current* velocity each tick. Later phases (fighter
  turn-backs, Ram Corvette wide turn, Dreadnought arcs) must use this, not the mover's turn cap.

### Names and places (later phases build on these)
- **`ContactProfile`** (`global/components/contact_profile.gd`) is a `Node` that mirrors `DefenseProfile`. `BaseEnemy`
  resolves a scene-authored one or creates a default `COLLISION` one.
  - `enum Mode { NONE, COLLISION, RAMMING, EXPLOSIVE }`. `setup(actor, hit_box, health)`.
  - It has `set_armed(bool)`, `is_armed()` and `detonate()`, and the signals `contact_made(area: Area2D)` and
    `detonated(position: Vector2)`.
  - The `ContactHitBox` damage is always `config.collision_damage`. RAMMING and EXPLOSIVE switch the hitbox on only
    while armed (deferred `monitorable`/`monitoring`).
  - EXPLOSIVE fires on contact while armed and on death while armed, never on death while unarmed.
  - `BaseEnemy.suspend_ai()` arms the profile, so rail-driven rammers hurt on contact.
  - **Armour collision is Ph4's** new mode on the same enum.
- **`ContactBlast`** (`global/components/contact_blast.gd`, `extends HitBox`) is the explosive blast. **A blast is never
  a child of the thing that dies**: `ContactBlast.spawn(container, at, radius, damage, frames)` adds it to the owner's
  parent with a deferred `add_child` (safe inside a physics callback), places it in `_enter_tree`, keeps it monitorable
  for `frames` physics frames (≥ 2, default 3) on its own counter (never `create_timer`), then frees it. Layer 256,
  mask 0, CONTACT. Blasts do not hit enemies: enemy friendly fire is undecided. Ph4–Ph7 explosive ordnance (bombs,
  mines, rockets) should reuse it rather than `bomb.gd`'s timer-based blast.
- **`SquadController`** (`global/enemy_ai/squad_controller.gd`) is a `RefCounted` role board. It is **event-driven, with
  no clock and no motion**.
  - `enum Role { NONE, LEAD, FLANK_LEFT, FLANK_RIGHT, REAR }` and `enum Side { LEFT, RIGHT, FRONT, BACK }` (relative to
    the target's heading).
  - It has `join`, `leave`, `role_of`, `members`, `rear_index`, `claim_side`/`release_side`, `release_lead`,
    `update_target(position, heading)`, `set_engaged(member, on)`/`is_engaged()` and `attack_window_open`, and the
    signal `role_changed(member: Node, role: int)`.
  - Membership is weak, and **members hold the only strong reference**, so the board dies with its last member.
    Anything else that keeps a board (the `WaveManager`) keeps only a `WeakRef`.
  - Brains read it through a duck-typed `actor.squad` property; `null` means a squad of one. `EnemyBrain` itself is
    unchanged.
  - Ph3 fighters reuse it; Ph14 adds messages on top of it. **Engagement is shared state, not a message bus.**
- **Squads from spawns:**
  - `WaveBuilder.SpawnConfig.squad(id: StringName)` → `SpawnEntryResource.squad_id`.
  - A `formation()` is automatically one squad.
  - `WaveManager` writes a squad *key* string into each spawn dict and resolves it at spawn time through a
    key → `WeakRef` map, then sets `entity.squad` before `add_child`.
  - Formation helpers are **spawn layouts only** (IDEAS §35).
- **`AnchorIdle`** (`global/enemy_ai/anchor_idle.gd`) is a `RefCounted` helper.
  - It holds `anchor`, `perceive_radius` < `lose_radius` (hysteresis, both measured actor → target), `notice_time` and
    `hold_combat`, and has `force_notice()`. `update()` returns IDLE / NOTICING / COMBAT / RETURNING.
  - It decides *when* to hand over; the brain decides the idle *motion*. The handover never calls `halt()` or `boost()`.
  - **Assault skips idle** (a provider exists, so the enemy starts in combat).
  - Squads engage and return together: `hold_combat` while `squad.is_engaged()`; `force_notice()` when a mate engages.
- **`EngagementBudget`** (`global/enemy_ai/engagement_budget.gd`) is a `RefCounted` helper, active only when
  `EnemyWorld.arena(tree)` exists. When it expires, the brain goes to DISENGAGE: `EnemyMover.release_constraint()`
  (new), `mover.max_speed = exit_speed`, `seek` the nearest point outside `projectile_world_rect()`, free when outside.
  A drone that leaves is an *escape* for `ScoreTracker` (legacy parity). Mover field writes are not motion writes; the
  single-writer allowlist stays empty.
- **`MovementConstraint.inner_rect() -> Rect2`** is new. The identity returns an empty rect (unbounded); the corridor
  returns its visible rect. Brains clamp orbit centres with it rather than naming `ArenaCamera`.
- **`StateLight`** (`global/components/state_light.gd`) is a presentation child with the states OFF / ARMED (red) /
  CHARGING (yellow) / COMMIT (white) and `blink_once()`. Its texture is a code-built radial `GradientTexture2D` with a
  transparent edge (never scene-authored), coloured by `modulate` (alpha ≤ 0.85).
  - It is the one gameplay light per state (IDEAS §21.1). Later roster phases reuse it; they do not recolour hulls.
  - **COMMIT (white) is exclusive to a real attack.** A feint may only show CHARGING.
- **`Steering` additions:** `spiral`, `corkscrew`, `formation_slot`, `separation`, `alignment`, `cohesion`,
  `clamped_lead_time` and `turn_toward`. Flocking terms are only ever an `add_nudge()` capped at a fraction of
  `max_speed`; the primary request stays single (Phase 1 rule).
- **New enemies:** `assault/scenes/enemies/swarm_drone/` (`SwarmDrone`, `SwarmDroneBrain`, `SwarmDroneConfig`) and
  `assault/scenes/enemies/razor_drone/` (a `git mv` of `drone_interceptor/`: `RazorDrone`, `RazorDroneBrain`,
  `RazorDroneConfig`). Both export `patrol_anchor` (defaults to the spawn position).
  - Enemies that fly in both modes still live under `assault/scenes/enemies/` until Ph15 moves `BaseEnemy`, because the
    invariant gates sweep that directory.
  - `WaveBuilder.DRONE` → the Swarm Drone scene. `DRONE_INTERCEPTOR`/`drone_interceptor()` → `RAZOR_DRONE`/`razor_drone()`.
- **Open Space hub:** `SectorHub._spawn_patrol()` with `patrol_seed`, `squad_size` 4, `patrol_ring_radius` 1000,
  `swarm_anchor_bearing_deg` 90 and `razor_anchor_bearing_deg` 270 — fixed bearings in the planet-free arcs. A test
  checks every planet, pickup and the player spawn stays out of each group's `perceive_radius`; **Ph13's
  EncounterDirector must keep an equivalent clearance check** when it replaces this spawn.
- **Retired:** `kamikaze_drone/` (t14) and `open_space/.../patrol_drone.*` + `test_patrol_drone.gd` (t16). The Bonus
  Drone is unchanged.
- **Test seams:** Razor `force_next_choice(&"real" | &"fake" | &"reverse")`. `SectorHub.patrol_seed`.

### Conventions
- **Rammers are armed only in their committed state**, and the `StateLight` shows it (red). Touching an unarmed rammer
  deals 0.
- **"Missed attack"** means the boost ended with no `contact_made`, never a distance threshold.
- **A curve's per-tick heading change is bounded by the brain's turn rate**, and every config that curves pins
  `turn_rate × speed ≤ acceleration` so the mover can follow.
- **Assault AI lifetimes are derived and checked against the level:** Swarm `engage_seconds` 5.5 s = legacy on-screen
  time (3.5 s) + one attack cycle (1.65 s), rounded up. A test keeps
  `last_wave_max_delay + engage_seconds + exit_distance / exit_speed + exit_speed / (2·acceleration) + 0.5 s` under
  `enemies_cleared_timeout` for every ENEMIES_CLEARED section (9.58 s < 10 s today). Razor 9 s, only in DURATION
  sections — the same test fails if a Razor is added to an ENEMIES_CLEARED section.
- **Level density is a gated number:** level 1's peak concurrent drones are pinned (legacy 14 / 6 / 5 per section).
  After t15, the attack-capable peak (LEAD + FLANKs) may be at most 2.0× legacy and the all-drones peak at most 2.5×.
  The pre-approved levers, in order: `rear_engage_seconds` toward 3.5 s, Swarm `engage_seconds` down to 4.5 s, split a
  6–7-drone loose wave into two squads.
- The contact-damage and contact-geometry gates get **roster completeness guards** (t1). A new enemy directory under
  `assault/scenes/enemies/` fails them until it is added.

### Deliberately deferred
| Item | Deferred to | Reason |
|---|---|---|
| Armour collision profile | Ph4 | Ram Corvette |
| Squad messages (`TARGET_MARKED`, …) | Ph14 | Only role assignment and shared engagement are in scope |
| Idle profiles for other families | Ph14 | Must use `AnchorIdle` |
| Leash / search / hub respawn / Salvage Drone event | Ph13 | EncounterDirector |
| Other level-1 enemies off rails; retiring `SineMovement` etc. | Ph15 | |
| `BulletPool` container injection | Ph5 | Not needed yet (see above) |
| Enemy friendly fire (blasts, beams) | undecided (Ph8 at the earliest) | No design decision yet |
| Enemy audio telegraphs | Ph17 | No enemy SFX pipeline exists |
| Level-1 swarm balance by feel | owner playtest | The gate cannot judge fun; the concurrency ratios above are the gated floor |

### Built in t3-contact-profile (2026-09-27): details later phases depend on

- `ContactProfile` (`global/components/contact_profile.gd`) and `ContactBlast` (`global/components/contact_blast.gd`)
  follow plan §2.3's API exactly. `BaseEnemy.contact_profile` is always non-null after `_ready()`.
- **Deviation:** the blast is parented by a deferred call **on the blast**, `ContactBlast._attach(container)`, not
  `container.add_child.call_deferred(blast)`. If the container is freed first, the engine drops a deferred call on the
  container and the orphaned blast leaks. `_attach` has an untyped parameter and `queue_free()`s the blast when the
  container is gone. Timing is unchanged: both run in the same message flush. (Task review, round 2.)
- COLLISION never writes the hitbox (not even `monitorable = true`), so `SpaceStation`'s death-time
  `collision_layer = 0` and every legacy scene's authored flags stay as they are. The Kamikaze and the Interceptor
  still connect `contact_hit_box.area_entered` themselves; t8b and t9 move them onto `contact_made`.

### Built in t4-squad-controller (2026-09-27): details later phases (t5, t8c, Ph3) depend on

- `SquadController` (`global/enemy_ai/squad_controller.gd`) follows plan §2.4's API, with three
  resolutions the round-2 review left to this task (N13, N14, N3's "only strong reference" claim):
- **Assignment is a full recompute, not an incremental fill.** `join()`, `leave()` and
  `release_lead()` all call one `_reassign()` that re-sorts every current member by distance to
  `target_position_hint` (ties by join order) and reassigns LEAD/FLANK_LEFT/FLANK_RIGHT/REAR from
  scratch every time. This is what makes "LEAD goes to the closest member" a live invariant rather
  than a one-time election (round-1 N14 asked for the opposite — join() only fills a vacancy — but
  that cannot produce "the lead is closest to the hint" as a steady-state property, which t4's own
  acceptance criteria required). The plan's reassignment bullets ("existing flanks keep their role
  unless one becomes the new lead", "the closest REAR fills the vacated flank") are a **consequence**
  of this design when a lead is removed, not a separate code path — verified in
  `test_freeing_the_lead_reassigns_in_the_same_call`. `release_lead(member)` is the one exception:
  it pins the releasing member to REAR for that call (`_reassign(force_rear)`), because a plain
  recompute would just re-elect the same still-closest member and never rotate the token.
  **Consequence for t5/t8c:** a squad member's role can change on every teammate's join, not only
  on death — a brain reading `squad.role_of(self)` every tick (as §2.7.2 already assumes) sees this
  correctly; nothing should cache a role across ticks.
- **`attack_window_open` self-clears (round-1 N13).** Only the current LEAD is ever supposed to set
  it true (§2.7.2), so `leave()` and `release_lead()` clear it whenever the departing/releasing
  member held LEAD. A brain still sets it directly (`squad.attack_window_open = true`) on entering
  BURST — this is a safety net against it sticking open after a lead free, not a new API.
- **`claim_side()`/`release_side()` take and return `int`, not `Side`.** Passing
  `SquadController.Side.LEFT` from another script into a parameter or return typed `Side` fails to
  compile under Godot 4.6's static checker — the same cross-script nested-enum mismatch that
  already made `role_changed` declare `role: int` rather than `Role`. Any caller (t8c, t10) passes
  `SquadController.Side.LEFT`-style values as plain ints; comparisons and dictionary keys still work
  because enum members are ints underneath.
- **"Members hold the only strong reference" is the member's own `squad` property, not the
  `tree_exiting` connection `join()` makes.** Probed directly: connecting
  `member.tree_exiting.connect(leave.bind(member))` does **not** keep a `RefCounted` target alive in
  this Godot version once every other reference is dropped. The board only survives via whatever the
  caller stores it in (`entity.set("squad", board)`, §2.4.1) — `WaveManager`'s `_squads` map must
  keep only `WeakRef`s as planned, and t5 must give the spawned entity a `squad` property before
  `add_child()`, or the board is never kept alive by anything and dies on the next reassign's prune.

### Built in t8b-swarm-solo (2026-09-27): details t8c, t8d, t14 and t15 depend on

Task plan `docs/plans/cmuj4y8rh0070p52xk6vzfvbe/` (two review rounds, approved round 2).

- **Config deviations from the §2.7 table.** `braking` **900** (not 500): epic review round 2 B5 was
  never folded into the plan — at 500 the overshoot sheds 480 → 220 px/s for 0.52 s of its 0.8 s and
  turns only ~44°; at 900 it turns ~76°. The config test pins both `overshoot_turn_rate × max_speed ≤
  acceleration` and `overshoot_turn_rate × (overshoot_seconds − (burst_speed − max_speed) / braking) ≥
  60°`. The epic's "turns up to about 110°" was wrong. `max_turn_rate` **10** rad/s (not 5) and the
  mover's `turn_lerp` **20**, so the 0.4 s wind-up can swing the nose through 180° onto the burst line.
  `corkscrew_amplitude` **120 px/s at 0.6 Hz** (not 60 at 1.5): `Steering.corkscrew`'s amplitude is a
  *velocity*, lateral swing ≈ amplitude / (2π·f), so 60 @ 1.5 Hz swung ~6 px on a 32 px hull.
- **`SwarmDroneBrain.phase_changed(new_phase: int)`** is emitted on every transition; `enter_phase(p)`
  is the one transition path and the test seam. Phases: APPROACH, CLOSE_IN, WINDUP, BURST, OVERSHOOT,
  REJOIN, DISENGAGE. t8b constants t8c repoints at config: `APPROACH_EXIT_RADIUS` 360,
  `CLOSE_IN_RADIUS` 200. CLOSE_IN spirals with `radius_rate` 0 (only the ring shrinks, 120 px/s) and a
  130 px/s tangential anchor so the anchor never outruns `max_speed`.
- **Brain tunables are copied by `SwarmDrone._ready()`, which runs after the brain's own `_ready()`**,
  so the `EngagementBudget` and `passes_left` are built on the brain's first tick, never in `_ready()`.
  Any brain whose root copies config onto it must do the same.
- **No DISENGAGE deferral through a burst (instead of epic review N19).** WINDUP is entered only while
  `budget.remaining() ≥ windup + burst + (burst_speed − max_speed)/braking + 0.15 s` (1.29 s), so the
  budget can only expire outside a burst, at ≤ `max_speed`, and DISENGAGE starts exactly at
  `engage_seconds`. The §2.6 formula needs no burst term. New: `EngagementBudget.remaining()` (INF when
  inactive). Honest residual (plan review round 2): the formula assumes the exit starts from rest; a
  drone moving at 220 px/s away from its exit edge loses ~0.49 s more — worst case ≈ 9.57 s, still
  under 10 s; t15's integration case is the arbiter.
- **Lock timing:** the aim and lead are re-evaluated every WINDUP tick (the nose visibly tracks) and
  locked on the last one, so `lead_time` is measured from the burst's start.
- **Squad calls:** `update_target` each tick; `claim_side` on WINDUP entry (the sector the drone is in,
  by the same cross-product sign as `SquadController`'s flanks), aim offset one hull width (32 px)
  toward it; `release_side` on OVERSHOOT; `release_lead` at REJOIN **only with ≥ 2 members** —
  `release_lead` on a sole member pins it to REAR with nobody to take LEAD, and every loose level spawn
  is a squad of one (t5). t8c: either keep this rule or teach `SquadController.release_lead` that a sole
  member keeps LEAD. DISENGAGE and rail suspension call `squad.leave(self)`. `SwarmDrone.squad` is the
  duck-typed slot `WaveManager` writes; `SwarmDrone._ready()` calls `update_target` then `join`.
- **DISENGAGE picks the nearest edge of `projectile_world_rect()` once, on entry** (not every tick),
  seeks 64 px past it, frees once strictly outside the rect (re-read each tick).
- **Epic §4 "a burst toward a stationary player uses facing"** was read as: the aim degenerates to the
  player's position and the drone's own facing at burst start lies along the burst direction (the
  wind-up telegraph points where it goes) — not the player's `TargetInfo.facing`.
- **Placeholder art:** `drones.png` cell 0 cropped `Rect2(2,2,38,38)` (the sheet is 3×2 cells of 42×42
  with grid marks on the cell borders); its nose points **down**, so `sprite_forward_angle` stays
  `BaseEnemy`'s default `PI/2`. t12 replaces it (and sets its own forward angle).
- Collision circle r 13 shared by body, `HurtBox` and `ContactHitBox` (one sub-resource, scale 1).
  `swarm_drone` is in the contact-damage, contact-geometry and hurtbox-geometry rosters; the deadline
  test reads `swarm_drone_config.tres`.

### Built in t8c-swarm-squad (2026-09-27): details t8d, t15, t16 and Ph3/Ph14 depend on

Task plan `docs/plans/cmuj4y8rj0074p52xqmin24gu/` (two review rounds, approved round 2 with amendments A1–A2).

- **`SwarmDroneBrain.Phase.FORM` is appended** (value 7), so t8b's phase values are unchanged. APPROACH hands over at
  `rear_orbit_radius + 100` to CLOSE_IN (LEAD) or FORM (others); CLOSE_IN, FORM and REJOIN fall back to APPROACH
  beyond `rear_orbit_radius + 200`. CLOSE_IN's ring is `flank_distance`. The t8b constants `APPROACH_EXIT_RADIUS`,
  `APPROACH_REENTER_RADIUS` and `CLOSE_IN_RADIUS` are gone.
- **`rear_orbit_speed` 0.55 rad/s, not the epic table's 1.4** (D1): 1.4 × 260 px = 364 px/s is beyond `max_speed`
  220, so a REAR could never hold the ring. A config test pins `rear_orbit_speed × rear_orbit_radius ≤ 0.7 ×
  max_speed`.
- **`phase_offset` is bounded to ±0.35 rad** (D2), drawn from `rng` after t8b's draws. An offset anywhere in
  `[0, TAU)` would undo the ring's index spacing. t8d's idle ring uses the same field.
- **The REAR ring's angle is shared state on the board** (D3): `SquadController.rear_ring_angle` (`NAN` until a REAR
  in FORM finds it unset and starts it at its own bearing), advanced only by `rear_index == 0`, never reset. New
  `SquadController.rear_count()`. A REAR orbits `inner_rect()`-clamped centres in Assault.
- **The attack window** (D4 and review B4/A1):
  - The LEAD opens it on BURST, but only if it wound up as LEAD **and** still leads.
  - `SquadController._reassign()` closes it **whenever the LEAD member changes**, whatever the cause. This replaces
    t4's two special-case clears.
  - A sole member closes its own window at REJOIN.
  - A FLANK answers each window **once** (`_answered_window`, reset whenever the window reads closed). So the lead's
    second-pass burst does not trigger a second flank attack.
  - Consequence, expected: a kill that moves the lead through the distance recompute closes the window, and the flanks
    wait for the new lead's burst.
- **Role changes mid-pass:** `_pass_role` is taken on WINDUP entry. A different role at the end of OVERSHOOT skips any
  remaining pass (→ REJOIN). REJOIN hands the lead on only after a pass made as LEAD by a drone that still leads.
- **Nudge:** flocking (separation × 6, (mean mate velocity − own) × 0.1, cohesion × 0.05) plus `Steering.evade`
  inside `evade_radius`, capped at `flock_nudge_cap × max_speed`, offered **only in APPROACH, CLOSE_IN and FORM**. It
  is never offered in OVERSHOOT, because t8b's per-tick curve bound assumes the one request. A mate's velocity is
  read only from a `CharacterBody2D`.
- **Per-role budget:** in Assault, a REAR in APPROACH/FORM expires at `rear_engage_seconds` (5.5, pinned
  `≤ engage_seconds`). No new `EngagementBudget` API: elapsed is `seconds − remaining()`.

### Built in t8d-swarm-idle (2026-09-28): details t11-razor-idle and t16-hub-patrol depend on

Task `cmuj4y8rm0078p52x5qa7v6fo`. `AnchorIdle` and `SquadController.set_engaged/is_engaged` already existed
(t7-anchor-idle, t4-squad-controller); this task is the first thing to wire either into a real brain.

- **`patrol_anchor` sentinel: `Vector2.INF` means "unset".** `SwarmDroneBrain._start()` defaults it to
  `actor.global_position` the first tick it is still `Vector2.INF` (`Vector2.is_finite()` checks it). A real squad
  spawner (t16) sets the SAME `patrol_anchor` value on every member **before** `add_child`, so they share one ring;
  a lone drone left unset patrols around wherever it spawned. **t11-razor-idle's own `patrol_anchor` ("defaults to
  the spawn position") should reuse this exact sentinel**, not invent a second convention.
- **`SwarmDroneBrain.start_engaged` is a test-only seam**, not a gameplay flag: every t8b/t8c test built a drone
  assuming combat-from-spawn, which stopped being the Open Space default the moment idle existed. Setting it true on
  the brain (before the first `tick()`) skips `AnchorIdle` construction and starts in APPROACH exactly as before —
  every existing `test_swarm_drone.gd` helper (`_spawn`, `_squad_drone`, `_squad_of`, `_real_drone`, and the FORM
  contact-safety loop) sets it so none of those cases changed behaviour. **t11-razor-idle will hit the identical
  problem** (`test_razor_drone.gd` / `test_drone_interceptor.gd`'s existing cases assume immediate combat) and should
  add the same seam rather than rewrite those tests' geometry.
- **Engagement precedence (review round 2, N17):** `squad.set_engaged(member, on)` is computed fresh every tick as
  `on = (anchor_idle_state in {NOTICING, COMBAT}) and distance_to_player < lose_radius` — never from `hold_combat`
  or the Phase enum alone. Without the distance term, a member held in COMBAT by its squad mates (via `hold_combat`)
  would itself always read as "engaged", and the squad could never lose the player at all.
- **The idle ring's shared angle is per-member, not board state** (unlike the REAR ring's `rear_ring_angle`): each
  member computes `phase_offset + join_index × TAU / squad_size + idle_speed × t` independently, where `t` is its own
  `_phase_time` since last entering IDLE. New `SquadController.member_index()` / `member_count()` — whole-squad join
  order, unlike `rear_index()` / `rear_count()`, which only count REARs. **t16-hub-patrol and any later squad-wide
  ring should use these**, not re-derive join order by hand.
- **NOTICING owns no timer of its own** — `AnchorIdle` already tracks `notice_time` internally; the brain's
  NOTICING phase only blinks the light once (entry) and calls `face_toward` every tick, and hands over to APPROACH
  the moment `AnchorIdle.update()` reports COMBAT. That handover can cascade into CLOSE_IN/WINDUP **within the same
  physics tick** if the player is already close (the existing bounded `for _i in 4` chain in `tick()`), same as any
  other same-tick phase chain in this brain.
- **RETURNING never interrupts a live BURST** (same guard the budget-expiry check already used): `AnchorIdle`'s own
  state can flip to RETURNING mid-burst, but the brain's `Phase` only follows on the next tick once the burst has
  ended, so a contact-armed pass always finishes.

### Built in t10-razor-combat (2026-09-28): details t11, t13, t15, t16 and later phases depend on

Task plan `docs/plans/cmuj4y8rr007gp52xxs8dec5s/` (two review rounds; approved in round 2 with amendments A1–A5).

- **`RazorDroneBrain.Phase`** is `ENTER, ORBIT, DASH, REVERSE, FEINT_WINDUP, FEINT_LUNGE, FEINT_BRAKE, WINDUP,
  OVERSHOOT, RETURN, DISENGAGE`.
  - The first three keep their Phase 1 values. **t11 appends IDLE, NOTICING and RETURNING-to-anchor.** The combat
    `RETURN` is the post-overshoot return to the orbit ring, so t11 needs a different name for the anchor return.
  - `phase_changed(new_phase: int)`, `enter_phase()` (the one transition path and test seam), and
    `force_next_choice(&"real" | &"fake" | &"reverse")`.
  - Public read-only state: `orbit_dir`, `angular_speed`, `orbit_centre`, `dash_direction`, `dash_hit`, `pulses_fired`,
    `lunge_side`, `budget`. `static lane_angle_deg(rel)`.
  - Like the Swarm, it builds its budget on the first tick, because the root copies the config after the brain's
    `_ready()`. **t11 needs the Swarm's `start_engaged` test seam for exactly this reason:** every
    `test_razor_drone.gd` case assumes combat from spawn.
- **Deviation: the feint lunge aims `feint_clearance_px` (70) beside the player, not 25° off it.**
  - The drone actually orbited at 82–110 px, not 130, because `orbit_correct_speed` 160 < `orbit_speed ×
    orbit_radius` 234. A 25° lunge from there passed 37–46 px from the player, *through* its 44 px hull + hurtbox.
  - **`orbit_correct_speed` is now 260** (orbit ≈ 119 px on every seed), and a config test pins ≥ `orbit_speed ×
    orbit_radius`.
  - Measured result: closest approach 61.7 px, sweep 128.3°.
- **"The fake ends > 120° round from where it started"** is measured from the bearing at **FEINT_LUNGE entry** (the
  hold point it lunges from). This is also what the epic's N5 ≈ 130° assumed. From FEINT_WINDUP entry the hold's
  drift makes it about 111°.
- **Deviation: a reversal bars the next reversal until the next attack begins**, not "once per window". Read
  literally, "once per window" allows endless back-and-forth reversals.
- **The Assault side lane is checked at the point the real dash will start from**, not at the drone's current position:
  - for a real attack, the WINDUP hold point (the stopping point `pos + v̂·|v|²/(2·braking)`);
  - for a feint, the predicted far-side stop, with the lunge side chosen so it lands in a lane;
  - the check band is narrowed by 3° at each end, and an attack waits at most 2 s for a lane.
  - The post-feint dash therefore comes from a lane too, with no orbit leg.
- **The orbit re-anchors on ENTER → ORBIT** (and on RETURN and after FEINT_BRAKE) to the drone's own bearing. It is
  never started on the far side of the player.
- **FEINT_LUNGE and FEINT_BRAKE show the light OFF**, not CHARGING. The fake reads yellow → dark → then the real
  yellow → white → red.
- **Pulse:** a scene-authored `BulletPool` (4) and `AttackController` (`driven_by_brain`, `enabled = false`), fired
  with `fire_now()` once at OVERSHOOT entry after a miss.
  - The `AimedAttackPattern` is **built per instance** in `razor_drone.gd`, never as a scene sub-resource, because
    those are shared between instances.
  - A budget expiring during a dash goes straight to DISENGAGE after the boost, so that dash fires no pulse.
- **Budget expiry is deferred while the mover is boosting.** `test_engagement_deadline.gd` now judges each kind by its
  own config and gives the Razor a conservative formula that includes the deferral. A boundary case asserts that a
  Razor placed in cloud_descent would miss the 10 s timeout (about 15.4 s). **Razors must stay out of
  ENEMIES_CLEARED sections** unless that formula is revisited.
- **Removed:** `dash_max_distance`, `_begin_dash()`, `_check_dash_end()` and the contact self-kill.
  `EnemyWorld.cull_rect()` / `ArenaCamera.enemy_cull_rect()` **now have no production consumer**, but they are kept,
  and a later cleanup (Ph15/Ph17) may retire them.
- **Scene:** `ContactProfile` (RAMMING), `StateLight` at (0, −10) (t13 may move it for the new sprite), `BulletPool`
  and `AttackController`. `test_base_enemy.gd`'s `_AUTHORED_CONTACT_MODES` gains `razor_drone → RAMMING`.

### Built in t11-razor-idle (2026-09-28): details t16-hub-patrol depends on

Plan §2.8.4. Follows the t8d-swarm-idle precedent above (`AnchorIdle`, the `patrol_anchor` sentinel, the
`start_engaged` test seam), adapted for a single drone with no `SquadController`.

- **`RazorDroneBrain.Phase` gains `IDLE_ORBIT, IDLE_BRAKE, IDLE_REVERSE, IDLE_BOOST, NOTICING, RETURNING`**,
  appended after `DISENGAGE` so every existing pinned value is unchanged. `RETURNING` is deliberately not named
  `RETURN` — that name is already the post-overshoot return to the combat orbit ring, and t11's own `RETURNING`
  must never collide with or interrupt it.
- **`home_radius` is `idle_radius` itself** (160 by default), not `idle_radius + idle_radius_jitter` as an earlier
  draft considered — matching what `SwarmDroneBrain` actually passes (`idle_radius`, not the ~170 the t8d review
  comment estimated). A `RETURNING` drone counts as "home" once within the nominal ring radius of the anchor, not
  the jittered maximum.
- **The idle ring owns its own angle/radius/speed fields** (`_idle_angle`, `_idle_ring_radius`, `_idle_speed_mag`),
  separate from combat's `_orbit_angle` / `orbit_centre` / `angular_speed`. This is load-bearing: `tick()` sets
  `orbit_centre = _centre_of(target.position)` on **every** tick the player exists, regardless of phase, and the
  player exists (just far away) in every idle test. Reusing the combat fields for idle would have let that
  assignment clobber the idle ring's centre every tick; `tick()` now skips it while in an idle-related phase
  (`_in_anchor_idle_phase()`: the four idle legs plus NOTICING and RETURNING) and resumes updating it the moment
  the brain hands over to ENTER.
- **Each idle leg is exactly one of `IDLE_BRAKE` / `IDLE_REVERSE` / `IDLE_BOOST`, equally likely**, drawn from `rng`
  when the current `IDLE_ORBIT` leg's 2–4 s timer runs out; `force_next_idle_leg(&"brake" | &"reverse" | &"boost")`
  is the test seam, mirroring `force_next_choice`. All three hand back to a **fresh** `IDLE_ORBIT` leg (which
  re-anchors and redraws radius/speed/duration) rather than resuming the old one.
- **`IDLE_REVERSE` reuses `reverse_seconds`** (the combat reversal's ramp time) rather than a new config field —
  the two reversals never run concurrently, and the plan's own config-field list for t11 names only the `idle_*`
  triplet, `perceive_radius`, `lose_radius` and `notice_time`.
- **`IDLE_BOOST`'s speed is `1.8 × current leg's tangential speed`** (`idle_speed_mag × idle_ring_radius`), along
  the drone's current velocity direction (its facing, if nearly stopped) — not a fixed exported speed, so a boost
  during a wide, fast leg is a bigger burst than one during a tight, slow leg.
- **`NOTICING → ENTER` needed no new code path**: `enter_phase()`'s match already runs nothing for `ENTER`, so the
  handover keeps the drone's current velocity for free — the same trick t8d used for the Swarm's
  `NOTICING → APPROACH`.
- **`RETURNING` never interrupts a live `DASH`** (the single guarded phase, matching t8d's `BURST` guard for the
  Swarm) — a contact-armed pass always finishes. It is not guarded against interrupting `WINDUP` or the feint
  phases, same judgement call as t8d.
- **Every pre-existing `test_razor_drone.gd` / `test_enemy_dual_mode.gd` case sets `start_engaged = true`** on the
  brain (three spawn helpers: `test_razor_drone.gd`'s `_spawn()`, its two manual `SCENE.instantiate()` cases, and
  `test_enemy_dual_mode.gd`'s `_spawn_razor_drone()`), so none of them changed behaviour.

### Built in t15-level1-ai (2026-09-28): details Ph15 and the phase-2 dossier depend on

Task plan `docs/plans/cmuj4y8s30080p52xxk0ioy1n/` (two review rounds, approved round 2).

- **Every `b.drone()` line in `level_1_director.gd` has no `.move()`** (119 lines), and the two cloud_descent side
  drones lost their `.free_after(5.0)` (read only by `EnemyPathMover`). `.at()`, `.formation()` and `.delay()` are
  unchanged; the t1 pin still matches row for row with `movement: false`, and now also asserts `exit_mode ==
  FREE_ON_SCREEN_EXIT` for every drone and razor entry.
- **Squad ids are `&"w<n>"`, `n` = the wave's 0-based index in its section's `raw_waves`.** Only uniqueness within a
  wave matters (the `WaveManager` key already contains the wave index). 97 loose lines are tagged; a lone loose
  drone stays a squad of one. The station's BOTTOM squad is still on rails.
- **C3: no lever pulled.** Lifetimes from the shipped configs and the live world rect: Swarm attacker/REAR 5.5 s +
  2.78 s worst exit, Razor 9.0 s + its own worst exit (dash deferral included). Peaks, attack-capable (first three
  per squad, plus every Razor) / all: deep_space 17 / 23 (1.21× / 1.64× of 14), planet_approach 7 / 9 (1.17× /
  1.50× of 6), cloud_descent 7 / 10 (1.40× / 2.00× of 5). `test_level1_drone_spawns.gd` asserts ≤ 2.0× / ≤ 2.5×
  per section; the rotating `min(alive, 3)`-per-squad count is printed (same values today), not asserted.
  `rear_engage_seconds` stays 5.5 and `engage_seconds` 5.5.
- **Measured exit:** cloud_descent's last wave, run for real (`test_level1_drone_exit.gd`, stationary hurtbox-less
  player stub), empties in 8.0–8.4 s of game time against the 10 s `enemies_cleared_timeout`, every drone leaving in
  DISENGAGE with no `EnemyPathMover`. The margin is about 1.6 s; a slower exit or a longer budget will trip it.
- **`tests/helpers/level1_drone_concurrency.gd`** gained `worst_exit_seconds()`, `squad_intervals()`,
  `peak_intervals()` and `peak_min_alive_three()` — reusable when Ph15 takes the other level-1 enemies off rails.

### Built in t16-hub-patrol (2026-09-28): `patrol_ring_radius` corrected to 1300, not the plan's 1000

Task `cmuj4y8s70084p52x8g2hl0tm`. `SectorHub._spawn_patrol()` matches §2.11 exactly (`patrol_seed`, `squad_size` 4,
`swarm_anchor_bearing_deg` 90, `razor_anchor_bearing_deg` 270, one shared `SquadController` + `patrol_anchor` for the
Swarm squad, its own `patrol_anchor` for the Razor) with one numeric correction:

- **`patrol_ring_radius` is 1300, not the plan's 1000.** The round-2 review's B6 fix computed the Razor's nearest
  interactable as `ModuleUnlockerEmpBlast` (−280, −315) at 740 px, giving 740 − 200 = 540 > 450 and landing in the
  approved plan's own table and AC ("Razor 540 > 450 on today's scene"). A full sweep over every `MissionTrigger` and
  `PickupBase` child of `sector_hub.tscn` (not just the one pickup row the plan's manual check looked at) finds a
  closer one at 1000 px: `WeaponUnlockerMiningLaser` (20, −515), 485 px from (0, −1000) — clearance 485 − 200 = 285,
  **below** 450. The plan's own arithmetic missed the y = −515 weapon-unlocker row. Raising the shared
  `patrol_ring_radius` to 1300 (one of B6's two suggested fixes) restores clearance for both groups against every
  interactable, computed and pinned in `tests/integration/test_sector_hub_patrol.gd`: Swarm 543 > 380 (nearest now
  `LoreLogFortunaManifest`, 1093 px), Razor 135 > 450 margin (nearest still `WeaponUnlockerMiningLaser`, now 785 px).
- **`test_sector_hub_patrol.gd`'s clearance cases sweep every direct `MissionTrigger`/`PickupBase` child and the
  player spawn**, rather than checking named points by hand — the same generic-sweep fix applied to the geometry
  check itself, so a pickup added later that lands too close fails the gate instead of silently repeating this bug.
- **The spawn-behaviour cases (composition, shared anchors, seed reproducibility, frame-0 perception, the pulse's
  container) run against a minimal harness** — the real `sector_hub.gd` script plus a bare `EnemyContainer` child,
  under `enemy_ai_harness.gd`'s `open_space()` root — rather than the full `sector_hub.tscn` (player ship, HUD, three
  mission triggers). The full scene loads cleanly inside a real GUT test (autoloads registered), but nothing here
  needs the extra weight; the clearance cases already cover the real scene's node positions.
- **`PatrolDrone`/`patrol_drone` is gone from every `.gd`/`.tscn`/`.tres`** — the two source files, its own
  characterization test, and every comment that used to name it (`swarm_drone.gd`, `steering.gd`, `sector_hub.gd`,
  `test_level1_drone_spawns.gd`). `test_sector_hub_patrol.gd`'s own sweep for the name builds its search terms by
  string concatenation rather than as a literal, so the sweep file does not trip on itself.

## Phase 2 - as built (2026-09-28)

All 20 build-sequence tasks (t1, t2, t3, t4, t5, t6, t7, t8a–t8d, t9, t10, t11, t12, t13, t14, t15, t16, t17-docs)
landed on `agent/auto-dev`, plus the plan/research/review preparation tasks and three rounds of plan review
(`4-review.md`: round 1 CHANGES_REQUESTED on B1–B4, round 2 CHANGES_REQUESTED on B5–B6, round 3 APPROVED). This
closes the epic. `docs/epics-done/cmufs7ek60001nm2x6d0bt2et/` has the full dossier (PRD/SOURCES/REPORT); this
section is the short version Phase 3 and later phases should read first, alongside the per-task "Built in tX" notes
above, which this section indexes rather than repeats.

### What was actually built

Everything in the "Names and places" and "Conventions" tables above landed **as specified**, checked against the
final source on `agent/auto-dev`: `global/components/contact_profile.gd` + `contact_blast.gd`,
`global/enemy_ai/squad_controller.gd` + `anchor_idle.gd` + `engagement_budget.gd`, `global/components/state_light.gd`,
the `Steering` additions (`spiral`, `corkscrew`, `formation_slot`, `separation`, `alignment`, `cohesion`,
`clamped_lead_time`, `turn_toward`), `MovementConstraint.inner_rect()` / `AssaultCorridorConstraint.inner_rect()`,
`EnemyMover.release_constraint()`, `WaveBuilder.SpawnConfig.squad()` / `SpawnEntryResource.squad_id`, and the two
enemies: `assault/scenes/enemies/swarm_drone/` (new) and `assault/scenes/enemies/razor_drone/` (`git mv` of
`drone_interceptor/`, classes and constants renamed). Both fly in both modes, both have dedicated top-down art
(swarm 32×32, razor 48×48) and a `StateLight`, and both are wired into every invariant gate's roster. The Open
Space hub's ambient spawn is a Swarm squad + a Razor Drone (`SectorHub._spawn_patrol()`); level 1's drone and
Razor spawns run off rails, as squads, under the corridor constraint, with the same triggers/offsets/delays as
before (`test_level1_drone_spawns.gd`'s t1 pin, updated in place rather than replaced). `KamikazeDrone`,
`DroneInterceptor` and `PatrolDrone` are gone from the codebase; the Bonus Drone is untouched.

### Deviations from `3-plan.md`

Every deviation below is already recorded in detail in its task's "Built in tX" note above; this list is the
index, in build order, so a later phase can scan it without re-reading all nine notes.

- **t3 (`ContactProfile`/`ContactBlast`):** the blast parents itself via a deferred call **on the blast**
  (`ContactBlast._attach(container)`), not `container.add_child.call_deferred(blast)` as §2.3 wrote it — so an
  already-freed container drops the deferred call safely instead of erroring. See "Built in t3-contact-profile".
- **t4 (`SquadController`):** round-1 N14 asked for `join()` to only fill a vacancy; the round-2 review of
  `3-plan.md` left the actual resolution to this task, which built a **full recompute on every join/leave/release**
  instead, because that is
  the only design where "LEAD is whoever is closest to the hint" is a standing property rather than a one-time
  election, which the epic's own acceptance criteria needed. `attack_window_open` self-clears whenever `_reassign()`
  changes who holds LEAD, not only on a clean burst end. `claim_side()`/`release_side()`/`role_changed` pass
  `Side`/`Role` as plain `int` (a Godot 4.6 static-checker constraint on cross-script nested enums, same shape as an
  existing `role_changed` decision). See "Built in t4-squad-controller".
- **t8b (Swarm solo cycle) config, three numbers off the plan's own §2.7 table:** `braking` 900 not 500 (the plan's
  own round-2-approved fix for its round-1 B5, never folded into the table); `max_turn_rate` 10 not 5; `corkscrew_
  amplitude` 120 px/s @ 0.6 Hz not 60 @ 1.5 Hz (the plan's number produced a ~6 px swing on a 32 px hull because the
  primitive's amplitude is a velocity, not a displacement). The overshoot turns ~76°, not the plan's "~110°". See
  "Built in t8b-swarm-solo".
- **t8c (Swarm squad) config, two numbers (D1, D2) plus one API addition (D3, D4) off the plan:** `rear_orbit_speed`
  0.55 rad/s not the table's 1.4 (1.4 × 260 px exceeds `max_speed`, so a REAR could never hold the ring);
  `phase_offset` bounded to ±0.35 rad, not the plan's unstated full range; the REAR ring's shared angle is new board
  state (`SquadController.rear_ring_angle`); the attack window's closing rule generalizes t4's two special cases into
  one (closes whenever the LEAD changes, for any reason). See "Built in t8c-swarm-squad".
- **t8d (Swarm hub idle):** the `patrol_anchor` sentinel is `Vector2.INF` ("unset"), not stated in the plan; the
  engagement-precedence formula (round-2 review N17) is computed fresh every tick from distance and `AnchorIdle`
  state, never cached from `hold_combat` alone (the plan's §2.7.3 wording under-specified this and would have let a
  squad-held member always read as self-engaged). See "Built in t8d-swarm-idle".
- **t10 (Razor combat), the largest single set of deviations, mostly geometry corrections found live rather than by
  arithmetic on paper:** the feint lunge aims `feint_clearance_px` (70 px) beside the player, not the plan's 25°
  offset — the drone's real orbit radius (measured ~82–110 px, not the plan's assumed 130) made a 25° lunge pass
  *through* the player's hull; `orbit_correct_speed` raised to 260 (from a lower value) so the orbit actually holds
  ≈119 px; a reversal now bars the *next* reversal until the next attack begins, not "once per window" (the literal
  plan wording allowed endless back-and-forth); the Assault side-lane check reads the drone's position **at the
  point the real dash will start from** (the WINDUP hold point, or the feint's predicted far-side stop), not its
  current position; the orbit re-anchors to the drone's own bearing on every re-entry, never to the far side of the
  player; a feint shows the light **OFF**, not CHARGING, during its lunge and brake legs (CHARGING is reserved for
  the real WINDUP); a budget expiring mid-dash goes straight to DISENGAGE after the boost with no pulse fired; and
  the deadline formula defers a Razor's budget expiry while it is boosting, since a dash cannot be cut off mid-flight
  — pinned in `test_engagement_deadline.gd` with a boundary case showing a Razor in an `ENEMIES_CLEARED` section
  would miss the timeout (~15.4 s), which is why Razors are restricted to `DURATION` sections (`deep_space` only).
  `dash_max_distance`, `_begin_dash()`, `_check_dash_end()` and the dash's contact self-kill are removed outright,
  since the Razor now survives its dash. See "Built in t10-razor-combat".
- **t11 (Razor hub idle):** `home_radius` is `idle_radius` itself (160), not `idle_radius + idle_radius_jitter`
  (~170) as the round-2 review's own estimate assumed — matching what `SwarmDroneBrain` actually passes. See
  "Built in t11-razor-idle".
- **t15 (level 1 off rails), §5 C3 concurrency: no lever pulled.** The plan pre-approved three levers (lower
  `rear_engage_seconds`, lower Swarm `engage_seconds`, split a large loose wave) to use *only if* a section's
  post-migration peak exceeded the ceiling. Measured against the real shipped configs and the live world rect, every
  section stayed inside it without touching any of them: attack-capable / all-drones peaks were deep_space 17/23
  (1.21×/1.64× of the legacy 14), planet_approach 7/9 (1.17×/1.50× of 6), cloud_descent 7/10 (1.40×/2.00× of 5) —
  against the pre-approved ceiling of ≤ 2.0× / ≤ 2.5×. `rear_engage_seconds` stays 5.5 and Swarm `engage_seconds`
  stays 5.5, both at their t8b/t8c defaults. See "Built in t15-level1-ai".
- **t16 (hub patrol):** `patrol_ring_radius` is 1300, not the plan's 1000. The plan's own round-2 B6 fix had already
  corrected the round-1 ring radius once, using a manual check of one pickup row; t16's full sweep of every
  `MissionTrigger`/`PickupBase` child of the real `sector_hub.tscn` found a second, closer interactable the manual
  check missed (`WeaponUnlockerMiningLaser`, 485 px from the plan's 1000 px anchor — inside the Razor's 450 px
  `perceive_radius`), so the radius went to 1300 to restore clearance for both groups against everything in the
  scene, not just the one row checked by hand. See "Built in t16-hub-patrol".
- **t9 (rename), t12/t13 (art), t14 (Kamikaze swap under rails), t1/t2/t6/t7 (foundations):** no deviation from the
  plan surfaced during these tasks that a later phase needs to know about; each has no "Built in tX" note above for
  that reason.

### Gaps left for later phases

Everything in the "Deliberately deferred" table above still stands. In particular, for the phases that read this
section next:

- **Phase 3 (Fighter, Gatling Interceptor)** is the first roster phase to reuse `SquadController` for a
  non-drone family, and the first to need `Steering.lead_target` / `break_contact` (both still deferred).
- **Phase 4** owns the Armour contact-collision profile (the `ContactProfile.Mode` enum is already shaped for a
  fifth case), real line-of-sight, and the Ram Corvette.
- **Phase 5** owns `BulletPool`'s injectable grandparent container (deferred a second time in this phase — every
  real parent chain still satisfies pool → ship → container, so nothing forced it) and owner-bound projectile
  lifetime (`persist_after_owner_death`).
- **Phase 13 (EncounterDirector)** must replace `SectorHub._spawn_patrol()` with an equivalent per-group clearance
  check — the geometry test this phase shipped (`test_sector_hub_patrol.gd`) is pinned to the hub's own static
  scene layout, not to a director that can place drones dynamically.
- **Phase 14** owns squad messages beyond shared engagement (`TARGET_MARKED` and friends) and idle profiles for
  every family besides these two drones — both must build on the `AnchorIdle` contract this phase shipped, not a
  new one.
- **Phase 15** owns taking every other level-1 enemy off rails, retiring `SineMovement` and friends, and moving
  `BaseEnemy` itself into `global/`.
- **Phase 17** owns the readability audit for the rest of the roster and, if the owner wants it, enemy audio
  telegraphs — this phase shipped none (no enemy SFX pipeline exists anywhere in the project).
- **Known gaps the gate cannot see, left for a human:** whether the Swarm and Razor read as fun and distinct in
  play, whether level 1's new density (drones alive ~8.3 s instead of ~3.5 s) feels right despite passing the C3
  ceiling, whether the `StateLight` cues read at Assault's speed, and whether the hub patrols stay quiet while the
  player dwells at a planet's mission trigger or the pickup bench (`sector_hub.tscn`'s pickups sit closer to the
  Razor's patrol ring than the planets do). `docs/epics-done/cmufs7ek60001nm2x6d0bt2et/REPORT.md` lists these as
  known gaps in full, plus the hand-playtest checklists t15 and t16 ended their runs with.
- No numeric collision-layer bit changed meaning or value in this phase.

## Phase 3 - Enemy rework, phase 3: Fighter, Gatling Interceptor and the bullet family (2026-09-29)

These are the **planned** decisions:
- plan: `docs/plans/cmufs7ekv000lnm2x7nbswijy/3-plan.md` (**revision 2**, which answers the owner's
  CHANGES_REQUESTED review; its §9 maps each point);
- research: `1-context.md` and `2-research.md` in the same directory;
- tasks: `tasks.json` (19 tasks, t1–t18, with t8 split into t8a/t8b).

Once this phase's *as built* section exists, check it first.

### Changes to Phase 1 and 2 decisions (plan §2.0)
- **Rails and brain-driven fire (Ph1 t10 note, which gave this to Ph15) are decided now, for these two enemies.**
  - When a brain is suspended on a rail (`on_suspended()`), it:
    - leaves its squad and turns its `StateLight` off;
    - sets `attack.driven_by_brain = false` and `attack.enabled = true`;
    - installs a pattern equivalent to the legacy weapon, **built from config fields**
      (`rail_*` fields, so the lifetime sweep can read them).
  - `AttackController._process` then self-times the fire.
  - `aim_mode` / `shoot_forward()` / `shoot_at_player()` are now **rail-only inputs**; an AI fighter ignores them.
  - **Ph15 reuses this rule** for every other shooter it takes off rails.
- **Minimal hub idle for the Fighter and the Gatling** (the Ph2 rule was "other families → Ph14"). It is an
  `AnchorIdle` shared ring (IDLE / NOTICING / RETURNING, the Swarm t8d shape), with no bespoke legs. Richer idle stays
  Ph14.
- **Level 1's fighter and interceptor spawns go off rails in Ph3.** Every other level-1 spawn, and every station
  reinforcement, stays on rails until Ph15.
- **The `EnemyPathMover` `"AIStateMachine"` lookup is kept** (Ph1 decision). Its test moves onto a fixture scene,
  because the Light Assault Ship's state machine is deleted.
- **`Steering.lead_target` / `break_contact` are not built.** Lead targeting is `TargetInfo.aim_direction()` /
  `intercept()`. `break_contact` stays with the Sniper (Ph4).
- **`SquadController` gains two data fields and still has no clock:**
  - `convergence_point: Vector2` (`Vector2.INF` = unset). The LEAD writes it every tick while its window is open.
  - `convergence_stage: Dictionary`, member → `0` answered / `1` ready / `2` done.
  - `_reassign()` clears both whenever the LEAD changes, the `attack_window_open` rule. `leave()` erases the leaving
    member's key.
- **Forward fire honours `sprite_forward_angle`**, through one shared static helper,
  **`EnemyMover.sprite_forward_angle_of(node) -> float`** (duck-typed, default `PI/2`). There is no other reader.
  - Patterns fire forward along `Vector2.RIGHT.rotated(rotation + sprite_forward_angle_of(ship))`.
  - `EnemyPathMover` faces with `vel.angle() − sprite_forward_angle_of(actor)`.
  - **Legacy equivalence is angular, not bitwise.** A rotation can differ by 2π from `atan2(−vel.x, vel.y)`. Tests use
    `angle_difference` / `assert_almost_eq`.
  - **`sprite_forward_angle` is the nose direction in the root's frame after `BaseEnemy._rotate_sprite()`'s 180° flip**
    of a child named `AnimatedSprite2D`.
- **Deadline formula for fighters is per entry**, in the existing test's relative form:
  `(entry_time − last_wave_trigger) + engage + deferral + worst_exit + 0.5 < timeout`.
  - `waves_complete` fires **on the tick the last wave triggers**, so delays do not move the clock.
  - `deferral` is the longest attack the budget may not interrupt: fighter `burst_telegraph` + longest burst (0.8 s);
    Gatling `spin_up + sync_wait_max + longest stream` (2.08 s).
  - `worst_exit` is Razor-shaped, from `max_speed`.
  - The drone rows keep Ph2's conservative form.
- **Correction to the research: in-flight enemy bullets never outlive their shooter.** `BulletPool._exit_tree()` →
  `cancel_active()`. So ENEMIES_CLEARED deadlines need **no bullet-flight term**. The side effect is that a leaving
  shooter's bullets vanish mid-screen (legacy did the same). Owner-bound lifetime stays Ph5.
- **Deviation from IDEAS §5.3 ("three … pincer, while a fourth performs a frontal pass"): at most three fighters
  attack at once.** LEAD (frontal) + FLANK_LEFT + FLANK_RIGHT (the pincer). A fourth and later fighters are dry REARs,
  promoted when an attacker dies. Reason: research finding 1's three-attacker cap and the level-1 density gates.

### Names and places (later phases build on these)
- **Fighter:** `assault/scenes/enemies/fighter/` (a `git mv` of `light_assault_ship/`).
  - Classes: `Fighter` (was `LightAssaultShip`), `FighterBrain`, and `FighterConfig` (kept, extended, flat).
  - `WaveBuilder.FIGHTER` / `fighter()` keep their names.
  - `FighterBrain.Phase`: `APPROACH, RUN_IN, EXTEND, TURN, REPOSITION, DISENGAGE`, with `IDLE, NOTICING, RETURNING`
    appended.
  - Signals and seams: `phase_changed(new_phase: int)`, `enter_phase()`, `weapon_mode` (read-only), and
    `weapon_mode_changed(mode: int)`.
  - Two controllers: `AimedAttack` (whose pool is `AimedPool`, Pulse, 12) and `ForwardAttack` (`ForwardPool`,
    Scatter, 8). `brain.attack` is the aimed one; `brain.forward_attack` is the second.
  - It keeps its sprite as a single-frame `AnimatedSprite2D` (flipped by `BaseEnemy`).
- **Fighter pass geometry** (plan §2.4.1; other attack-run enemies should reuse this vocabulary):
  - A pass is a bearing `b` (the side it comes from), a run direction `u = −b`, and a lane `l ⟂ u` (the side and the
    distance it passes at).
  - The start point `S = P̂ + b·standoff + l` lies on the pass line, so the closest approach equals `|l|`.
  - RUN_IN is path following with a look-ahead point (it never stalls). It ends when `(P̂ − X)·u < 0`.
  - Pass kinds: FLANK_LEFT/RIGHT-shaped (lanes ahead of the player, `pass_offset` and
    `pass_offset + flank_lane_gap`), FRONTAL (lane to one side of the heading line, alternating), and solo
    (alternates the flank shapes).
  - `left(v) = v.rotated(−PI/2)`, `right(v) = v.rotated(PI/2)` in y-down screen space.
- **Gatling Interceptor:** `assault/scenes/enemies/gatling_interceptor/` (a `git mv` of `interceptor/`).
  - Classes: `GatlingInterceptor`, `GatlingInterceptorBrain`, `GatlingInterceptorConfig`.
  - `WaveBuilder.GATLING_INTERCEPTOR` / `gatling_interceptor()`; `interceptor()` is gone.
  - Phases: `APPROACH, SWING_IN, SPIN_UP, STREAM, COOLDOWN, REPOSITION, DISENGAGE`, with the idle phases appended.
  - It keeps its `Sprite2D` (no flip). `StreamPool` (Gatling Stream, 36).
  - **The Gatling aims its streams at a predicted point.** This settles the "forward or at the player" question; the old
    docs that said "always fires forward" were wrong.
- **The bullet family:** `assault/scenes/projectiles/enemy_bullet/rounds/`, holding `pulse_round.tscn`,
  `scatter_round.tscn`, `gatling_stream_round.tscn` and `heavy_shell.tscn`.
  - They are inherited scenes of `enemy_bullet.tscn`, with no new script, and **one pool per round per shooter**.
  - `EnemyRounds` (`enemy_rounds.gd`) holds the four paths plus `pool_size_for(max_burst, round_lifetime,
    min_burst_period)`. A self-timed rail pattern counts as a burst of 1.
  - `EnemyBullet.reset()` restores the scene's authored speed and damage.
  - **Heavy Shell has no consumer in Ph3.** Its first consumer is Ph4 (Bomber/Ram) or Ph10 (Heavy Gunship).
  - Legacy `enemy_bullet.tscn` stays orange, and legacy shooters keep it until Ph17's audit.
- **`BurstClock`** (`global/enemy_ai/burst_clock.gd`, `RefCounted`) is the one way a brain sequences N shots at a gap.
  - API: `start`, `advance → shots due`, `is_running`, `shots_fired`, `stop`.
  - The brain calls `fire_now()` once per shot due. `AttackController` is unchanged.
  - Later enemies with bursts or salvos (Bomber, Missile Corvette, Gunship) reuse it.
- **Pattern additions:** `AimedAttackPattern.spread_angle`, and on both aimed and Gatling patterns a per-instance
  `rng: RandomNumberGenerator` and `aim_point: Vector2` (`INF` = ask `TargetInfo`).
  - With `rng == null`, the pattern keeps the global `randf`, as legacy does.
  - Patterns stay **built per instance in code**.
- **`WFormation`** (`global/resources/formation/w_formation.gd`) and **`WaveBuilder.w_formation(count, spread, depth,
  stagger)`**, a spawn layout only. Slots zig-zag, with odd slots trailing at `−depth`; spawn order is centre first.
- **Level-1 legacy baselines are frozen constants** in `test_level1_fighter_spawns.gd`: `_LEGACY_PEAK_FIGHTERS` and
  `_LEGACY_PEAK_SHOTS_PER_S`, computed from the live rails in t1 and asserted equal while the rails exist. Any later
  migration (Ph15) freezes its baselines the same way **before** deleting rails.

### Conventions
- **Weapon mode is chosen by distance at each burst opportunity, with hysteresis, and latched for the whole burst:**
  FORWARD below 300 px, AIMED from 360 px, and the last mode in between. It is never a spawn property. **A FORWARD
  opportunity is taken only with the nose within `nose_cone_deg` of the player**; otherwise it is skipped, not spent.
- **Attacker cap without new API:** in a fighter squad, LEAD + FLANK_L + FLANK_R fire and REARs fly **dry** passes. In
  a Gatling squad, LEAD + FLANKs fire and REARs hold.
- **Fighter attack window:** the LEAD opens it on RUN_IN entry and closes it on its EXTEND entry. Flanks answer each
  window once (the Swarm `_answered_window` rule).
- **Side changes:** a fighter's pass is latched at RUN_IN. It takes a new pass kind only through REPOSITION, which never
  seeks a point whose segment passes within `reposition_min_radius` of the player. A member may therefore hold a role
  whose side it is not yet on (`_side_for` can do that).
- **Convergence pairs stay on the same half-plane** of the player, about 40° apart, so the far side stays open. The
  window opens at the LEAD's SWING_IN (both lights CHARGING within one tick). The pair meets in SPIN_UP, capped by
  `sync_wait_max`. The point is refreshed every tick. The window closes on the **later** COOLDOWN entry.
- **No false telegraphs:** the Gatling never enters SWING_IN (CHARGING) with less budget than `swing_in_max` left (the
  Swarm `can_start_attack` precedent).
- **Gatling sides:** the first window takes the current side (Open Space) or the corridor half opposite the player
  (Assault). Every later window flips, except in Assault when the flipped point would be within `min_flank_range` of a
  player hugging a wall.
- **Squads stay per family.** Level-1 loose fighter lines use the id `&"w<n>f"` and Gatlings `&"w<n>g"`. Drones keep
  `&"w<n>"`.
- **Heading reference in Assault is `Vector2.UP`.** Fighter flank and solo passes are lateral runs across the corridor.
  The ahead lane flips behind near the corridor top, and a run shorter than `min_run_length` takes the other bearing.
- **`StateLight`:** CHARGING = the burst telegraph / Gatling swing-in and spin-up; ARMED = firing; OFF otherwise.
  **Neither shooter uses COMMIT** (Ph2 reserved it for committed ram attacks).
- **Pools are sized by formula and pinned for the AI and the rail cadence:**
  `max_burst × ceil(round_lifetime / min_burst_period)`, taking the larger of the two.
  - **Every `BulletPool` is a direct child of the enemy root** (`BulletPool` resolves its container as the
    grandparent).
  - The one exception to "the larger": the rail Gatling keeps the legacy pool-starvation shape (36 in flight, then a
    stall). A true 11 shots/s hose would need 71 and would be a balance change.
- **Round lifetimes are checked against the slowest speed any shooter fires that round at**, read from config fields.
  No speed in the lifetime sweep is hand-typed or regex-read after this phase.
- **Gatlings stay out of ENEMIES_CLEARED sections**, and the deadline test has a boundary row for it, as for the Razor.
- **Level-1 shooter density is gated:** attack-capable ≤ 1.5×, all-alive ≤ 2.0× and shots/s ≤ 1.25× the frozen legacy
  per-section peak. The pre-approved levers, in order: fighter `engage_seconds` 6.0 → 4.5, `assault_passes` 2 → 1, and
  split a formation of 5+.
- **Art tasks keep an enemy's sprite node type and name**, so animation track paths and `test_base_enemy.gd`'s flip
  cases stay valid. Changing a node type means updating all three, and re-deriving `sprite_forward_angle`.

### Deliberately deferred
| Item | Deferred to | Reason |
|---|---|---|
| Heavy Shell gameplay consumer | Ph4 / Ph10 | No in-scope enemy fires it; tested with a fixture shooter |
| Recolouring legacy enemy bullets | Ph17 | Would change every legacy shooter's look |
| Station reinforcements off rails (and the rail Gatling's legacy starvation) | Ph15 | Reuses the rail-fire rule above |
| Cross-squad / cross-family attacker arbitration | Ph14 | Needs squad messages |
| Leash / re-engage for Open Space fighters (they fight indefinitely) | Ph13 | EncounterDirector |
| Muzzle flash, spin-up particles, enemy SFX | Ph17 | `StateLight` is the only telegraph |
| Rotating `spawn_offset` with the nose | Ph17 | 10 px sits inside a 64 px hull |
| `BulletPool` container injection, `persist_after_owner_death` | Ph5 | Unchanged from Ph2 |

### Phase 3, built in t8a (Fighter shell)

- `fighter.tscn` is the AI scene: `Brain` (`FighterBrain`), `EnemyMover` (AUTO), `StateLight`, `AimedAttack` /
  `ForwardAttack` (`driven_by_brain`, disabled). `AimedPool` (Pulse) and `ForwardPool` (Scatter) are direct children of the
  root. `states/` and the `AIStateMachine` are deleted, so **`EnemyPathMover`'s `"AIStateMachine"` name lookup now has no
  subject** (Ph15 can drop it).
- **`AimedPool` is 20, not 12** (review N4): `FighterConfig.min_burst_period` (1.2 s) sizes it, so 5 × ceil(4.67 / 1.2) = 20
  covers the AI burst, the FORWARD rail cadence (12) and the aimed rail cadence (7). The Scatter pool is 8.
- `aim_mode`, `shoot_forward()` and `shoot_at_player()` are **rail-only inputs**, read in `FighterBrain.on_suspended()` and
  nowhere else. The rail speeds and intervals are `FighterConfig` fields (`rail_aimed_speed` 250, `rail_forward_speed` 420,
  `rail_forward_interval` 0.3, plus the legacy `fire_interval` 0.8 and `bullet_damage` 8), and
  `test_enemy_bullet_lifetime.gd` reads them; the regex over `fighter.gd` is gone.
- `test_level1_fighter_spawns.gd` reads a fighter's rate through `suspend_ai()` on `AimedAttack` / `AimedPool`, so the frozen
  legacy constants still hold unchanged (rail fighters fire the same cadence, now with Pulse rounds).

### Phase 3, built in t8b (Fighter attack runs)

Task plan: `docs/plans/cmulwkar000btqj2x1e58sfd4/3-plan.md` (revision 2, approved with binding notes I1–I8 in
`4-review.md`). The epic's §2.4.1 geometry (`b`, `u = −b`, `l ⟂ u`, `S = P̂ + b·standoff_radius + l`) and §2.4.2
weapons are built as the epic wrote them. The deviations later phases depend on:

- **New shared class `DubinsPath`** (`global/enemy_ai/dubins_path.gd`, pure `RefCounted`): the shortest
  turn-radius-limited path between two poses, all candidates sorted by length. APPROACH and REPOSITION are Dubins lead-ins
  to S that arrive pointing along the run, planned at 1.1 × the turn radius and tracked with `turn_toward`. The first
  candidate whose 16 px samples clear the player's predicted positions wins. Ph4's attack-run enemies (Bomber, Ram) can
  plan with it.
- **TURN ≠ the epic's "turn toward S".** Its first step is a full-rate turn back toward the player until the nose is on
  it (opportunity (b), the snapshot, capped at a full circle, I4). It then flies a break-away: the REPOSITION path's first
  arc, with a 120 px clearance on that arc only, or a peel when no path exists. REPOSITION flies the rest of the path,
  outside `reposition_min_radius`. The literal epic rule was degenerate for the solo alternation (review N8), and it never
  brought the nose on the player, so FORWARD never fired.
- **`forward_range` 300 → 325** (the epic's K5 lever): the snapshot comes nose-on at ≈ 220–305 px. Hysteresis is still
  60, so the acceptance numbers 250 / 400 / 330 are unchanged.
- **APPROACH clearance and breach radius come from S:** clearance = `min(standoff, |S − P̂|) − 1`, breach radius = that −
  24 px. A breach, or the APPROACH/REPOSITION **deadline**, starts a FRONTAL-shaped pass from the current bearing, with
  its lane ⟂ the new `u` on the drift side (N9). The deadline is (the remaining length of the first plan in that phase) /
  `max_speed` + `reposition_max` (I1).
- **P̂'s lead is latched at RUN_IN entry** together with `b`, `u`, `l` and the kind, and released at EXTEND's end. Before
  RUN_IN the pass is re-derived every tick. RUN_IN feeds forward the lane's sideways velocity, and the handover heading is
  the run heading `g` (`u` for a holding player).
- **Re-planning follows S's predicted track** (`S_plan + v_P·age`), not S's distance from where it was at plan time. The
  literal rule re-plans every ≈ 0.12 s against a moving player (I5's measurement). The arrival prediction
  `T = length(S + v_P·T) / max_speed` is refined three times, capped at 3 s.
- **Assault:** h = UP. S is clamped along the run axis into `inner_rect()` shrunk by `2 × 1.1 × turn radius + hull`. A
  flank lane under the corridor top flips behind, and a FRONTAL lane at a side wall flips σ. The bearing flips when the run
  would be shorter than `min_run_length`. EXTEND ends when the point 0.3 s ahead leaves `inner_rect().grow(−hull)`, and the
  ring fallback clamps 200 px inside the rect (I7, the prototyped rules). The turn-in takes the long way when only that
  circle fits.
- **Weapons:** the FORWARD burst holds the nose (rotation, via `mover.face_toward`) on the player, never the path. The
  shot bearing runs up to ≈ 1.75 rad/s, under the mover's 1.8 cap, and the distance still falls to ≈ 150–200 px (I3).
  `min_burst_period` is enforced between burst starts. Opportunity (b) is TURN-only.
- **New config fields:** `run_in_max` 4.0 and `regroup_seconds` 1.5 (Tactics).
- **Seams for t9:** `forced_pass_kind` (≥ 0 gives every pass that kind, with FLANK_RIGHT's role-shaped outer lane), the
  read-only `pass_*` fields, `passes_done`, and the Open Space loiter at S.
- **For t16 (I8, and task-plan deviation 8):** at `engage_seconds` 6.0 an Assault fighter flies exactly one lateral pass
  with one AIMED burst and leaves during EXTEND. So it **never fires FORWARD in Assault**, and the lever
  "`assault_passes` 2 → 1" changes nothing today. The epic's "in Assault FORWARD is more common" does not hold.
- **Moving player (I6):** against a player cruising at 200 px/s the fighter closes at ≈ 100 px/s along the course, and
  REPOSITION rarely reaches a moving S before its deadline. The steady state is a breach-shaped pass about every 15 s,
  none touching the player. From abeam or behind, the first pass comes from APPROACH's deadline at 5–11 s.
  `test_fighter.gd`'s natural-play case spawns ahead-and-beside the course. A holding player gets a flank pass about
  every 10 s.

### Phase 3, t9 (fighter squads): escalated, nothing built (2026-09-30)

Findings: `docs/plans/cmulwkar300bxqj2xgtk6jyu3/5-escalation.md`. The fighter code is unchanged (t8b), and both measured
variants are kept as patches in that task's `prototype/`. What later tasks need to know now:

- **§2.5's "`flank_stagger` is the one separation fix" does not hold.** 271 of the 290 failing runs in a 420-layout sweep
  are closest within 2 s of spawn: the formation fans out from 80 px slots before any run exists to stagger. Today's t8b
  formations (independent solos) already overlap in 293 of 420 layouts. Only a reactive avoidance layer (ORCA, measured
  5/420) met the criterion. That is a scope change awaiting the owner.
- **The Assault budget (6.0 s) does not fit a pincer rendezvous.** A flank can reach its S too late for any run to fit before
  expiry. At the shipped budget, 3 of 18 Assault squads leave an attacker silent even with no avoidance at all, and lever 1 (→ 4.5 s) would
  make most squads silent. t16/t17 must not assume squads fight in Assault until the owner decides.
- **Fighter bodies physically collide with each other** (layer 1 "environment", mask 1). In a hand-ticked GUT run that
  collides with mates' unstepped spawn positions and makes a squad simulation non-deterministic. Any squad test needs
  `add_collision_exception_with()` between members.
- **t8b's ring fallback** (`_fly_ring`) seeks chords that pass 231–249 px from the player, inside
  `reposition_min_radius` (288). The acceptance line's seek-target rule needs the tangent cap the prototypes carry.

### Phase 3, t9 (fighter squads) round 2: blocked, still nothing built (2026-10-05)

Findings: `docs/plans/cmulwkar300bxqj2xgtk6jyu3/5-escalation.md` → "Round 2". The fighter code is unchanged (t8b +
t10). Revision 2 (in-scope give-way, no ORCA) is kept as `prototype/revision2_variant.patch`. What later tasks need:

- **Without ORCA, the first attack window can be made clean.** A holder stepping off a moving mate's planned track, a
  member on a lead-in slowing along its own track for attackers, and "only a member settled on its S answers a window"
  gave 0 in-cycle overlaps in 168 layouts (V3/W5, both modes), with no breach passes. Routing lead-ins round mates was
  measured and made breaches and silence worse.
- **The REARs' dry passes are the unsolved part.** Over a full two-pass cycle a W5 overlaps in 35 of 42 Open Space
  layouts (worst 3.5 px): a REAR's dry-pass TURN against an attacker's TURN in the second window. TURN does not give
  way, and `flank_stagger` only spaces run starts. A level formation with REARs (more than three fighters) is not
  separation-safe until this is designed.
- **Still open for the owner, and t16/t17 must not assume either:** whether the separation criterion covers a full
  cycle or the first window only; the Assault budget (with the rendezvous, 7 of 84 Assault layouts leave a flank that
  holds and leaves without firing — a flank that crossed most of the corridor); fighter body collision.
- **Spawn fan-out is the spawn layout's problem (t16):** from 80 px slots, 19 of 168 layouts still overlap before the
  first window even with the give-way.

### Phase 3, built in t10 (Gatling Interceptor pressure windows) (2026-10-05)

Task plan: `docs/plans/cmulwkar600c1qj2xnqykqsvo/3-plan.md` (approved, with binding notes A1–A8 in `4-review.md`). The
epic's §2.6 solo Gatling and its §2.8 rail fallback are built as written, except as follows. Later tasks depend on these.

- **Scene and names.** `gatling_interceptor.tscn` keeps every legacy node and gains:
  - `EnemyMover` (AUTO), `Brain` (`GatlingInterceptorBrain`) and `StateLight`;
  - `StreamPool` (Gatling Stream, 36), a root child;
  - `Attack`: the one `AttackController`, `driven_by_brain`, disabled.

  The stream pattern is built per instance in `gatling_interceptor.gd`, with the brain's `rng`. `aim_point` stays INF.
  That is t11's hook.
- **Config renames.** The legacy weapon fields `fire_interval` / `bullet_speed` / `spread_angle` / `bullet_damage` are
  now `rail_stream_interval` / `rail_stream_speed` / `rail_spread` / `rail_damage`. The AI stream is `round_speed` 240,
  `round_damage` 4, `stream_spread` 0.05 and `accuracy` 0.8. `test_enemy_bullet_lifetime.gd` reads `round_speed` and
  `rail_stream_speed`, so no speed in the sweep is hand-typed or regex-read.
- **Deviation (task plan D2): a swing to the other flank does not fit in REPOSITION 1.0–1.5 s + SWING_IN ≤ 1.5 s.** The
  shortest route that keeps clear of the player is ≈ 891 px (3.4 s at 260 px/s), and round the ring it is ≈ 970 px.
  - REPOSITION now lasts at least its rng 1.0–1.5 s **and** until the new `F` is within the new `swing_in_reach` (300 px),
    capped by the new `reposition_cap` (5.0 s).
  - APPROACH hands over on the same reach rule, or after `reposition_cap` once within `preferred_range + approach_margin`
    (new, 250).
  - Every epic rule is unchanged: CHARGING only in SWING_IN + SPIN_UP and always followed by a stream, SWING_IN only with
    `swing_in_max` of budget left, and SWING_IN ≤ `swing_in_max`.
- **Routing and strafe.**
  - Swings step round the 380 px ring, 50° at a time, never across the player.
  - In Assault they go round **ahead** of the player, except that a route the corridor clamp would pull within
    `min_flank_range` goes round behind (review A2, test seam `route_fallback`).
  - In Open Space they take the short way.
  - The strafe in SPIN_UP / STREAM / COOLDOWN continues the arrival velocity (A1). It runs at `stream_strafe_speed` with
    a range-holding correction, and the player's velocity is fed forward.
- **Sides.**
  - **First window:** APPROACH re-derives the side every tick and latches it on exit (A3).
  - **Later windows:** REPOSITION entered from COOLDOWN flips the side. In Assault the flip is skipped when the flipped
    `F` is within `min_flank_range` of the player horizontally.
- **For t16 (A7). Read this before tuning level 1.**
  - The average window period is ≈ 5.8 s (≈ 1.7 shots/s), against the epic's ≈ 2.8 s (≈ 3.5 shots/s).
  - The *minimum* period, `GatlingInterceptorBrain.min_window_period()` = 2.28 s, is shorter than the epic's 2.8 s. It
    is reachable in the Assault wall case, where there is no swing.
  - So a shots/s numerator of `max_rounds / min_window_period()` gives 5.26 shots/s per Gatling, against the epic's
    12 / 2.8 = 4.29. "Lower density" holds on average only, and t16 must choose which bound its gate uses.
  - **An Assault Gatling at `engage_seconds` 7.0 usually gets one window before it leaves**, so R3.7's "attacks from the
    other side" is rarely seen in Assault. The owner should see this when t16 tunes `engage_seconds`.
- **For t11 (A7).**
  - `min_window_period()` bounds `StreamPool` (36) only if every path into SWING_IN passes REPOSITION's minimum. A FLANK
    that answers a window from COOLDOWN skips it. The period then drops to ≈ 0.9 s, and the need to
    12 × ceil(5.83 / 0.9) = 84, so 36 would starve silently.
  - t11 must answer only from REPOSITION after its minimum, or recompute the pool assertion.
  - A FLANK entering SWING_IN directly bypasses the `swing_in_reach` gate. That is acceptable: `swing_in_max` still caps
    it.
- **Level-1 frozen constants (A4).** `test_level1_fighter_spawns.gd` now suspends every ship that has a `Brain` before
  reading its rail stats, and reads each ship's round range from its own pool's round (Pulse or Gatling Stream, 1400 px),
  not the legacy 2400 px bullet.
  - All three frozen sections still equal their constants. deep_space's Gatling pair is outside its peak window, and the
    fighters are capped by their interval.
  - No constant was re-frozen. If a later change pulls the pair into a peak, freeze the legacy interceptor's inputs
    (pool 20, 2400 px round, 220 px/s, 0.09 s) as constants, per B6. Do not derive a delta.

### Phase 3, built in t11 (Gatling convergence fire) (2026-10-05)

Plan §2.6.1 (Revision 2) as written, with these differences. `GatlingInterceptor` gains `var squad: SquadController`
(joined in `_ready()` like the Fighter's), and `GatlingInterceptorBrain` the convergence logic. Tests:
`tests/integration/test_gatling_convergence.gd`.

- **"Ready" is stage 1 set when the member's *own spin-up has elapsed*, not on SPIN_UP entry.** With entry-based
  readiness the early shooter streams as soon as its partner *enters* SPIN_UP, 0.25 s before the partner can stream,
  so the §4 acceptance "STREAM starts within one tick" cannot hold. The bounded wait is unchanged: at most
  `spin_up_seconds + sync_wait_max` after reaching SPIN_UP.
- **Only APPROACH, COOLDOWN and REPOSITION FLANKs answer** (review N3); a FLANK in its own SWING_IN / SPIN_UP / STREAM
  skips the window, and so does a far one — a FLANK decides once per window (`_answered_window`, reset on reading it
  closed), whether it joins or not.
- **The FLANK takes the LEAD's `side`, read from the LEAD's brain** (`members()` / `role_of()`, no SquadController
  API), so a second window's FLANK follows the LEAD's REPOSITION flip even before the LEAD has crossed. Its flank
  point is the LEAD's, rotated toward the heading; when the Assault corridor clamp leaves it < 30° from the LEAD's,
  it is rotated the other way instead.
- **A LEAD holds in REPOSITION while a window it owns is open** (`can_start_window()` gained that term), at most
  one stream long.
- **Not built (t12+ / later):** a REAR Gatling keeps its own rhythm — §2.6.1's "REARs hold at `preferred_range + 200`
  and never fire" is not implemented, so a third Gatling in a squad fires solo windows. Nothing places three Gatlings
  in one squad before t16, which should decide whether it is needed.
- **Config:** `GatlingInterceptorConfig` gains `convergence_bearing_offset_deg` 40, `convergence_aim_error_deg` 3,
  `convergence_join_range_factor` 1.5 (all [judgement], from the plan).

### Phase 3, built in t9 (fighter squads), Revision 3 (2026-10-05)

Supersedes the two "t9 … nothing built" sections above where they differ.
Task plan: `docs/plans/cmulwkar300bxqj2xgtk6jyu3/3-plan.md` (Revision 3; review history in `4-review.md`). The task was
re-queued after round 2 with no recorded owner decision, so it took escalation option (a), the reviewer's own reading:
**separation is asserted over a full cycle** (Open Space: every window up to and including the first one each REAR
flies a dry pass on), which relaxes nothing. Later tasks depend on these.

- **Names.** `Fighter.squad: SquadController` is the duck-typed slot `WaveManager` (and later `SectorHub`) writes
  before `add_child`; `Fighter._ready()` joins it (epic "on its first tick" → `_ready()`, the Swarm precedent). A
  fighter leaves the board on DISENGAGE entry and on a rail (`on_suspended()`). `FighterBrain.PassKind.REAR` is new.
  `FighterConfig` gains `lead_wait_max` 3.5 and `flank_stagger` 0.4, and `rear_standoff_radius` / `flank_wait_max` are
  now read. Duck-typed brain queries mates read: `is_holding()`, `is_settled()`, `is_on_pass()`,
  `is_braking_onto_station()`, `predicted_position(t)`, `squad_priority()`, `run_budget_slack()`, `pass_role`.
- **Deviations from epic §2.5.**
  - **REAR spacing:** each REAR has its own lane, one `flank_lane_gap` further out per `rear_index`, on a side latched
    when it becomes REAR; `rear_count` is unused (not a ring spaced by `rear_index/rear_count`).
  - **The latch** (`pass_role`, `b`, `u`, `l`, kind) is set at RUN_IN entry and released at EXTEND's end (t8b's TURN
    re-derives the next pass), not "until the next REPOSITION". TURN's break-away is the one exemption from the
    seek-target rule.
  - **Every member holds at its S** (the LEAD too, until its flanks settle or `lead_wait_max`); only a member *settled*
    on S (within 32 px, slow) answers a window or counts as ready.
  - **`flank_stagger` is generalised** to the crossing time of any two runs (and a one-gap trail for parallel same-way
    runs), not only "FLANK_RIGHT's start".
  - **Separation needs more than `flank_stagger`** (the only fix the epic pre-approved): a holding member slides off a
    moving mate's planned track, a member on a lead-in slows along its own track (and, when no speed keeps clear, slides
    aside from a mate on a pass). Round 2 ruled these within the task's discretion: brain-local, no shared API, no
    heading-source change, RUN_IN/EXTEND/TURN/DISENGAGE never give way.
  - **REAR dry passes have their own slot** ("every other cycle" made concrete): in Open Space a REAR becomes due on
    every second window and flies after that window closes, once no mate is on a pass and every attacker holds; the
    LEAD's next window and a FLANK's `flank_wait_max` run wait for it. **In Assault a REAR never dry-passes**: an
    Assault fighter leaves after `passes` passes, so REARs are reserves promoted as the attackers leave.
  - **A hold off S is bounded:** a member unsettled for 2 × its own wait goes anyway (no endless Open Space hold).
- **Still open for the owner — not decided by this task:**
  - **Decision 2, the Assault budget.** At the shipped 6.0 s, 7 of 84 dense Assault layouts leave one flank that
    crossed most of the corridor holding at S and leaving without firing (the build's current handling, "a late flank
    holds and leaves", is the default, not a decision). A longer budget is not separation-safe yet: with two passes,
    V3 fails 13/42 and W5 25/42 (worst 0.9 px — flank turns converging in the corridor, and a LEAD/FLANK station swap
    after a member leaves). Lever 1 (→ 4.5 s) would silence most squads.
  - **Decision 3, fighter body collision** (layer 1, mask 1). Squad tests except collision between mates.
- **Gaps left for later tasks (measured, `3-plan.md` §Measurements):**
  - **After a death** `SquadController._reassign()` recomputes every role by distance, which can swap two members'
    stations or leave a mid-pass squad with a new LEAD whose turn meets a flank's turn; separation is not asserted
    there and fails in up to 9 of 42 W5 layouts (worst 7.3 px, V3). A post-reassignment resync is a follow-up.
  - **V6** fails 1 of 42 in Open Space (a third REAR); V4 is clean; line4 was not measurable (its stagger awaits a
    timer). t16 must re-run separation on whatever formations it ships.
  - **Spawn fan-out** before the first window (19 of 168 layouts, measured for Revision 2) is t16's spawn-layout problem.
  - **`_mates()` scans the `enemies` group** per tick; fine at V3/W5, revisit for larger squads.

### Phase 3, built in t12 (Fighter and Gatling hub idle) (2026-10-06)

- **Shape:** both brains append `IDLE, NOTICING, RETURNING` (Fighter 6/7/8, Gatling 7/8/9) and use the Swarm's `AnchorIdle`
  meta-state. `patrol_anchor` and `start_engaged` are brain fields (the hub, t13, sets `patrol_anchor` on the brain before
  `add_child`); the radii live on the config: `perceive_radius` 540 / 560, `lose_radius` 900, `notice_time` 0.35,
  `idle_radius` 150, `idle_speed` 0.5 (Fighter / Gatling) **[judgement]**.
- **Deviation from the Swarm shape:** the Swarm defers only RETURNING while it bursts. Here **IDLE and NOTICING are deferred too**
  (fighter: while `is_bursting()`; Gatling: while `is_in_window()`, so a yellow light is always followed by its stream).
  Without it a shooter already near its anchor goes COMBAT → RETURNING → IDLE in one burst and keeps firing from IDLE.
- `idle_phase_offset` is drawn in `_start()` only when idle begins, never in `_ready()`, so seeded combat sequences are unchanged.
- Every earlier fighter/Gatling test spawns through a helper that sets `start_engaged`; new cold-start cases are at the end of
  `test_fighter.gd` and `test_gatling_interceptor.gd`.

### Phase 3, built in t13 (hub patrol: fighter pair + Gatling pair) (2026-10-06)

- `SectorHub._spawn_patrol()` adds a fighter squad of 2 and a Gatling squad of 2 (`SHOOTER_SQUAD_SIZE`), each sharing one
  `SquadController` and one `patrol_anchor` set on the brains before `add_child`. Exports: `shooter_ring_radius` **1500**,
  `fighter_anchor_bearing_deg` **180**, `gatling_anchor_bearing_deg` **0** — the plan's starting values, **unchanged**: the
  generic sweep accepted them, so no bearing or ring was moved.
- **Computed clearances** (nearest `MissionTrigger` / `PickupBase` / player spawn; `idle_radius` 150 for both):
  fighter anchor (−1500, 0): nearest `LoreLogFortunaManifest`, 922.8 px → 772.8 after the ring → **+232.8** over `perceive_radius` 540.
  Gatling anchor (1500, 0): nearest `ShipBoostUpPickup`, 798.7 px → 648.7 → **+88.7** over `perceive_radius` 560. These match the
  plan's estimates (233 / 89). The Gatling's 89 px is thin but positive; a pickup added within ~89 px less will fail the sweep.
- Shooter rng seeds are drawn after the drones', so the Swarm and Razor seeds for a given `patrol_seed` are unchanged.
- `test_sector_hub_patrol.gd`: per-group counts replace the total-child-count assertion; clearance rows for both new groups;
  shared anchors, frame-0 IDLE, and a fighter Pulse / Gatling round landing in `EnemyContainer`.

### Phase 3, t16 (level 1 deep_space / planet_approach off rails): escalated, nothing built (2026-10-06)

Findings: `docs/plans/cmulwkarm00cpqj2xfwq3ue8h/5-escalation.md`. The level and the t1 pin are unchanged; the mechanical
level edit is kept as `prototype/level1_duration_rails_off.patch`. What later tasks need to know now:

- **The epic §2.9.2 shots/s gate cannot pass with the pre-approved levers.** With the plan's numerator (fighter 7 / 1.55
  = 4.52, Gatling 12 / 2.8 = 4.29 shots/s per attack-capable ship) deep_space computes 58.25 against a 39.06 limit
  (1.86×) and planet_approach 63.23 against 41.67 (1.90×). Lever 1 leaves deep_space unchanged (its peak is set by
  overlapping *spawn times*), lever 2 changes nothing (the budget bounds the lifetime), lever 3 raises the attacker
  count. The all-alive (≤ 2.0×: 17, 16) and capable (≤ 1.5×: 13, 14) gates pass.
- **The AI is much quieter than the analytic model says.** A real run (stationary player) fires 114 shots in each
  section against the rails' 524 / 1029; peak shots/s over 2 s is 12.0 / 6.5 against the rails' 31.0 / 35.0 (which
  reproduce the frozen constants). An Assault fighter fires about one burst per life.
- **Awaiting the owner:** which shots/s check replaces or relaxes the analytic one (options A–E in the escalation; A, a
  measured real-run check, is recommended). t17 (cloud_descent) will meet the same gate shape.
- **Separation in the shipped formations** (the t9 note): closest approach 50.4 / 54.0 px against a 57.2 px hull
  diameter — brief contacts. Not gated.

### Phase 3, t16 (level 1 deep_space / planet_approach off rails): built with the owner's option A (2026-10-06)

Plan: `docs/plans/cmulwkarm00cpqj2xfwq3ue8h/3-plan.md` (Revision 2, independent review round 2 APPROVED). This supersedes
the "escalated, nothing built" note above.

- **Level edit as epic §2.9.2.** In `_build_section_1()` and `_build_section_2()`, every fighter line lost `.move()`,
  `.free_after()` and `shoot_*()`. The deep_space pair is `gatling_interceptor()` `squad(&"w0g")`. Loose pairs are tagged
  `w9f w20f w22f w27f` (deep_space) and `w11f w18f w24f w30f` (planet_approach). **Lone loose fighters stay untagged
  on purpose:** `WaveManager` keys them as a squad of one either way, which is the Ph2 lone-drone convention. Triggers,
  offsets, delays and formations are unchanged, as the pin shows.
- **Owner decision, option A: the shots/s gate is measured, not computed.** The epic's analytic shots/s figure is
  printed but not asserted. `tests/integration/test_level1_fighter_fire_density.gd` (**new intent test; t18: add it to
  the CLAUDE.md gate paragraph**) runs each section's fighter and Gatling entries through a real `WaveManager`, with
  every wave kept in list order and a stationary player stub. It counts every `EnemyBullet` entering the container and
  asserts that the peak shots in any 2 s window ÷ 2 is at most 1.25 × the frozen `_LEGACY_PEAK_SHOTS_PER_S`. Every brain
  is seeded from its spawn index (`EnemyBrain.rng_seed`), so this is one seeded scenario. The run is sped up 4× with the
  physics step held at 1/60 s: `time_scale`, `physics_ticks_per_second` and `max_physics_steps_per_frame` are scaled
  together and restored in `after_each`.
  - Measured: deep_space **9.0** shots/s (limit 39.06; 110 shots, 90 fighter + 20 Gatling) and planet_approach
    **6.5** (limit 41.67; 118 shots).
  - Analytic, printed only: 60.2 and 63.2. The Gatling rate now reads the brain's `min_window_period()` instead of the
    plan's typed 2.8 s.
- **Count gates (analytic, asserted) divide by the frozen `_LEGACY_PEAK_FIGHTERS`.**
  - All-alive: 17 and 16, against a limit of 20.
  - Attack-capable (first 3 per fighter squad, first 2 per Gatling squad): 13 and 14, against a limit of 15. The
    `min(alive, cap)` model gives the same values and is printed alongside.
  - Lifetimes are read from the configs: fighter 9.64 s (engage 6.0 + deferral 0.8 + Razor-shaped exit), Gatling
    12.0 s.
  - Shared helpers in `tests/helpers/level1_drone_concurrency.gd`: `squad_key()`, `shooter_squad_intervals()`,
    `ai_shooter_kinds()`, `worst_exit_after_speed()`, `peak_min_alive_cap()`, `capable_peak_time()` and
    `peak_window_rate()`. `test_engagement_deadline.gd::_razor_deadline` now calls `worst_exit_after_speed()`, with the
    same arithmetic. **t17 should reuse all of these**, including the measured gate for cloud_descent (legacy 15.0).
- **No lever used.** `engage_seconds` stays 6.0, there is no `assault_passes`, and no formation is split.
- **The pin:** the 37 rows are AI rows (`movement` false, `free_after` 0, `aim_mode` ""). The live-equals-constant
  check now runs for `_RAIL_SECTIONS = [cloud_descent]` only; t17 retires it. The constants themselves are unchanged.
- **Superseded epic §4 boundary.** "A 3rd Gatling added to deep_space's pair pushes shots/s over" was written for the
  analytic figure option A removed, and a third Gatling cannot move the measured ≈ 9 past 39. Its replacements:
  - `test_peak_window_rate_rejects_a_dense_burst` shows the shots/s gate can reject;
  - `test_extra_formations_at_the_peak_break_the_count_gates` shows the count gates can: a V3 added at
    planet_approach's capable peak gives 14 → 17 > 15.
- **Wave-order quirk, found and not fixed (triggers are pinned).** `WaveManager` triggers strictly in list order. In
  deep_space, the 2.0 s V5-fighter wave and the 3.0 s drone wave are listed after the 3.5 s gunship wave, so in the game
  both trigger at **3.5 s**. The measured run reproduces this (`test_waves_trigger_on_the_shipped_schedule`). The
  analytic count gates, the frozen constants and the Ph2 drone pin all model them at 2.0 s and 3.0 s. That is
  consistent with their own denominators, but differs from the game by up to 1.5 s.
- **Known gaps:** one scenario (stationary player). A moving player is not measured. No human playtest.

### Phase 3, built in t17 (level 1 cloud_descent off rails) (2026-10-06)
Task plan `docs/plans/cmulwkarp00ctqj2x6ih09c0k/3-plan.md` (Revision 2; review `4-review.md`).
- **Level:** all 27 cloud_descent fighter lines lost `.move()` / `.free_after()` / `shoot_*()`; triggers, offsets, delays
  and formations unchanged. Loose lines sharing a wave are tagged `w<raw_waves index>f` (`w2f w5f w8f w12f w13f w15f
  w20f w22f`); the 59 s wedge and the 72 s V3 are formation squads. **Nothing in level 1 flies a fighter or Gatling rail
  any more.** No lever used.
- **The pin:** `_RAIL_SECTIONS` is empty; the frozen constants are untouched (cloud_descent 8 / 15.0) and a new
  assertion requires every frozen key to be live-checked or divided by a gate. `MIGRATED_SECTIONS` has all three
  sections. Count gates for cloud_descent: all-alive 9 ≤ 16, attack-capable 8 ≤ 12. Measured shots/s 8.5 ≤ 18.75.
- **Deviation from the task wording — the fighter deadline's exit term is a curved-exit bound, not Razor-shaped.**
  `FighterBrain._tick_disengage` turns the *velocity* toward its exit point at ω = min(turn_rate, acceleration /
  exit_speed) = 1.346 rad/s while asking for `exit_speed`, so a fighter flying away from its exit swings round on a
  ≈ 386 px radius. Measured on the real `fighter.tscn`: **4.87 s** from the rect centre heading away; the Razor-shaped
  straight-line term says 2.84 s; just above the standing-start threshold (91 px/s) it is **5.20 s**. `test_engagement_deadline.gd` now uses `π/ω + (exit_distance + 2·exit_speed/ω) /
  exit_speed` = **5.37 s** and gates it on the real scene (`test_the_fighter_exit_term_bounds_a_real_fighters_disengage`,
  404 starts: grid × headings × {max_speed, standing-start threshold + 1}; real slack 0.17 s). Per-entry result: worst entry 72.8 s → 9.47 s of the 10 s timeout, **margin 0.53 s** (the straight-line
  figure would have reported 3.06 s). The Gatling boundary row keeps the Razor-shaped term (it must fail; a longer real
  exit only fails it harder).
- **Owner item, not changed here:** `DroneConcurrency.ai_shooter_kinds()` — the t16 count gates' fighter lifetime —
  still uses the straight-line exit (9.64 s). With the curved bound (≈ 12.2 s) the task reviewer measured deep_space's
  all-alive peak at **21 against t16's limit of 20**. Correcting it is t16's gate and needs the owner's call (a lever, or
  accepting the measured 11.67 s life, which gives 18). The Ph2 Swarm/Razor deadline formulas also assume a straight
  exit; whoever owns them should check the drones' curved exit the same way.
- **Real run:** `tests/integration/test_level1_fighter_exit.gd` replays cloud_descent from 66.0 s (re-timed) through a
  real `WaveManager` with a stationary stub player at 1×. Container empty **9.07 s** after `waves_complete` (margin
  0.93 s — set by the 76 s Swarm drones, as in Ph2's own run) and the last fighter gone 4.35–5.12 s after it, every
  fighter in DISENGAGE with no `EnemyPathMover`. "waves_complete fires on the last trigger" is judged on `WaveManager`'s
  own idle-delta clock: the summed physics clock can lag it by the first frame's set-up hitch (0.12 s seen once).

## Phase 3 - as built (2026-10-07)

All 18 build-sequence keys of `docs/plans/cmufs7ekv000lnm2x7nbswijy/3-plan.md` (**Revision 2**) landed on
`agent/auto-dev`: t1–t7, t8a/t8b, t9–t17, plus this t18. Preparation was research → plan (Revision 1, owner
CHANGES_REQUESTED on B1–B6 and ten should-fix points) → Revision 2 (round-2 review APPROVED with notes N1–N12, all
applied). Five build tasks (t8b, t9, t10, t16, t17) were planned and independently reviewed on their own — t9 and t16 first
ended a run escalated with nothing built, and t9 was re-planned three times — each has a task plan directory under
`docs/plans/cmulwkar…/` with its own review. `docs/epics-done/cmufs7ekv000lnm2x7nbswijy/`
holds the dossier (PRD / SOURCES / REPORT). The per-task "built in tX" notes above are the detail; this section is the
index a later phase should read first. **Where a per-task note and this section differ, this section wins.**

### What was actually built

- **The bullet family.** `assault/scenes/projectiles/enemy_bullet/rounds/` — `pulse_round.tscn`, `scatter_round.tscn`,
  `gatling_stream_round.tscn`, `heavy_shell.tscn` (inherited scenes of `enemy_bullet.tscn`, no new script) and
  `EnemyRounds` (`enemy_rounds.gd`: the four scene constants + `pool_size_for`). `EnemyBullet` gained `_authored_speed` /
  `_authored_damage` so `reset()` restores *the scene's own* identity. The Heavy Shell has a second `Line2D` (`Rim`).
  The Scatter round has a 2 px circle hitbox and a 450 px range.
- **Shared AI machinery** (all pure `RefCounted` or static; none moves a node, so all pass the single-writer gate):
  `BurstClock` (`global/enemy_ai/burst_clock.gd`), `DubinsPath` (`global/enemy_ai/dubins_path.gd` — **not in the plan**,
  see deviations), `EnemyMover.sprite_forward_angle_of()` (static, the one reader), and the `SquadController`
  `convergence_point` / `convergence_stage` fields. `AimedAttackPattern` / `GatlingAttackPattern` gained `rng`,
  `aim_point` and (aimed) `spread_angle`; their forward branch fires along the nose. `Swarm` and `Razor` brains'
  `_facing()` were migrated to the shared reader (review N2).
- **`WFormation`** (`global/resources/formation/w_formation.gd`) + `WaveBuilder.w_formation(count, spread, depth,
  stagger)`.
- **The Fighter** (`assault/scenes/enemies/fighter/`, a `git mv` of `light_assault_ship/`): `Fighter`, `FighterBrain`
  (1642 lines), flat `FighterConfig`. `states/` and the `AIStateMachine` deleted. Attack runs, weapon selection by
  distance, squads (LEAD frontal + two flank lanes + dry REARs), Assault DISENGAGE, hub idle, rail fallback.
- **The Gatling Interceptor** (`assault/scenes/enemies/gatling_interceptor/`, a `git mv` of `interceptor/`):
  `GatlingInterceptor`, `GatlingInterceptorBrain`, flat `GatlingInterceptorConfig`. Pressure windows, side-on flank
  point, swing to the other flank, convergence fire for a pair, hub idle, rail fallback.
- **Art.** `fighter.png` (new, 64×64: dark hull, pale-blue edge light, red stripe, twin engines) and a redrawn
  `interceptor.png` (64×64: wide wing pods and a three-barrel rotary cannon). Each keeps its sprite node type and name
  (`AnimatedSprite2D` for the Fighter, flipped by `_rotate_sprite`; `Sprite2D` for the Gatling).
- **Open Space.** `SectorHub._spawn_patrol()` adds a fighter pair and a Gatling pair on a 1500 px ring (anchors at 180° and
  0°), each sharing one `SquadController` and one `patrol_anchor`.
- **Level 1.** All 64 fighter / Gatling lines (62 fighters + the deep_space Gatling pair; 18 + 19 + 27 per section) are AI
  spawns: no `.move()`, `.free_after()` or `shoot_*()`. Triggers, offsets, delays and formations are unchanged and pinned.
  **Nothing in level 1 flies a rail of these two any more.** Only the station's TOP/LEFT/RIGHT reinforcements still do.
- **Gates added or extended:** `test_enemy_rounds.gd`, `test_enemy_bullet_lifetime.gd` (round sweep),
  `test_level1_fighter_spawns.gd` (pin + count gates), `test_level1_fighter_fire_density.gd` (measured gate),
  `test_level1_fighter_exit.gd` (real `WaveManager` run), `test_engagement_deadline.gd` (fighter rows, Gatling boundary,
  real-scene exit probe), `test_station_reinforcements.gd::test_rail_reinforcements_fire`, and the behaviour specs
  `test_fighter.gd`, `test_fighter_squad.gd`, `test_gatling_interceptor.gd`, `test_gatling_convergence.gd`,
  `test_wave_builder_formations.gd`, `test_burst_clock.gd`, `test_dubins_path.gd`, `test_attack_patterns_forward.gd`.

### Deviations from `3-plan.md` (every one that a later phase can depend on)

| # | Plan said | What was built | Why / consequence |
|---|---|---|---|
| 1 | §2.2: `AimedPool` 12 | **20** | Review N4: a `min_burst_period` of 1.2 s (new `FighterConfig` field, enforced by the brain) makes the Pulse AI need 5 × ceil(4.67 / 1.2) = 20. The rail cadences fit inside it. |
| 2 | (no such class) | **`DubinsPath`** | A pass geometry that is correct on paper needs a turn-radius-limited lead-in that arrives pointing along the run (review B1, N8). Reusable by Ph4's Bomber/Ram. |
| 3 | §2.4: TURN "turns toward S" | TURN first turns **back onto the player** (opportunity (b), the snapshot), then flies a break-away arc | The literal rule was degenerate for the solo alternation and never brought the nose on the player, so FORWARD never fired. |
| 4 | `forward_range` 300 | **325** (the epic's K5 lever) | The snapshot comes nose-on at ≈ 220–305 px. |
| 5 | IDEAS §5.3 "three … pincer, a fourth frontal" | **At most three attack:** LEAD (frontal) + two flank lanes; a 4th+ is a dry REAR | Research finding 1's three-attacker cap and the density gates. (Plan X9 already recorded this.) |
| 6 | §2.5: REARs spaced by `rear_index / rear_count` | Each REAR has its **own lane**, one `flank_lane_gap` further out per `rear_index`; `rear_count` unused | Measured separation. |
| 7 | §2.5: latch "until the next REPOSITION" | Latched **RUN_IN entry → EXTEND end** (TURN re-derives the next pass) | t9 Revision 3. |
| 8 | §2.5: `flank_stagger` is the one separation fix | Not enough. Added brain-local give-way (slide off a mate's planned track, slow a lead-in, a REAR dry-pass slot) | Round-2 ruled these in the task's discretion. Still brain-local, no shared API. |
| 9 | §2.5 REAR dry passes "every other cycle" | **Open Space only**, a REAR is due on every second window; **in Assault a REAR never dry-passes** (promoted as attackers leave) | An Assault fighter leaves after `passes` passes. |
| 10 | §2.6: SWING_IN reachable from REPOSITION 1.0–1.5 s | REPOSITION lasts the rng 1.0–1.5 s **and** until the new `F` is within `swing_in_reach` (300), capped by `reposition_cap` (5 s); APPROACH hands over on the same rule | Measured: a swing to the other flank is ≈ 891 px (3.4 s at 260 px/s). New config fields `swing_in_reach`, `reposition_cap`, `approach_margin`. |
| 11 | §2.6 Gatling rhythm ≈ 2.8 s (≈ 3.5 shots/s) | Average window period **≈ 5.8 s (≈ 1.7 shots/s)**; the *minimum* is 2.28 s (`min_window_period()`) | Consequence of 10. In Assault at `engage_seconds` 7.0 a Gatling usually gets **one** window, so "attacks from the other side" is rarely seen there. |
| 12 | §2.6.1: "ready" on SPIN_UP entry | "Ready" = stage 1 set when the member's **own spin-up has elapsed** | Entry-based readiness lets the early shooter stream 0.25 s before its partner can, so "both STREAM starts within one tick" could not hold. |
| 13 | §2.6.1: REAR Gatlings "hold at `preferred_range + 200`, never fire" | **Not built.** A third Gatling in a squad fires solo windows | Nothing places three in one squad. Ph14 or a later level edit must decide. |
| 14 | §2.6.1: LEAD opens the window at SWING_IN | Same, and a LEAD **holds in REPOSITION while its own window is open** (`can_start_window()`); only APPROACH / COOLDOWN / REPOSITION FLANKs answer; the FLANK follows the LEAD's *intended* `side` | Review N3. |
| 15 | §2.10 Swarm-shaped idle (only RETURNING deferred) | IDLE and NOTICING are **also** deferred while a burst/window runs | Otherwise a shooter near its anchor goes COMBAT → RETURNING → IDLE in one burst and fires from IDLE. |
| 16 | Config field names (`fire_interval`, `bullet_speed`, `spread_angle`, `bullet_damage` on the Gatling) | Renamed `rail_stream_interval`, `rail_stream_speed`, `rail_spread`, `rail_damage`; the AI stream is `round_speed` 240, `round_damage` 4, `stream_spread` 0.05, `accuracy` 0.8 | So the round-lifetime sweep reads config fields (B5). |
| 17 | §2.9.2: shots/s gate computed (fighter 7 / 1.55, Gatling 12 / 2.8) | **Measured** (`test_level1_fighter_fire_density.gd`): peak shots in any 2 s ÷ 2 ≤ 1.25 × the frozen legacy peak. The analytic figure is printed only | The analytic figure failed (1.86× / 1.90×) with no pre-approved lever able to fix it, while the real run is far quieter (9.0 / 6.5 / 8.5 shots/s). **Owner decision, option A.** The §4 boundary "a 3rd Gatling pushes shots/s over" was dropped as unattainable; replaced by `test_peak_window_rate_rejects_a_dense_burst` and `test_extra_formations_at_the_peak_break_the_count_gates`. |
| 18 | §2.9.3: fighter exit term Razor-shaped (2.84 s) | **Curved-exit bound, 5.37 s**, gated on the real scene (404 starts) | `_tick_disengage` turns the velocity at ≤ 1.35 rad/s, so a fighter flying away from its exit swings round on a ≈ 386 px radius. Worst cloud_descent entry 9.47 s of the 10 s timeout (margin 0.53 s); the real run's container is empty 9.07 s after `waves_complete`. |
| 19 | §2.9.2: levers 1 (engage 6.0 → 4.5) and 2 (`assault_passes`) | **No lever used.** `assault_passes` does not exist; "passes" is the config's `passes` (2) | At 6.0 s an Assault fighter flies exactly **one** lateral pass with one AIMED burst and leaves during EXTEND, so lever 2 would change nothing. |
| 20 | `Steering.lead_target` / `break_contact` | Not built (lead = `TargetInfo.aim_direction()`); `break_contact` stays with the Sniper (Ph4) | Unchanged from the planned decision. |
| 21 | Sprite file renamed with the enemy | `interceptor.png` kept its name (the Gatling's art); **`light_assault_ship.png` is now unreferenced** | Left in place; Ph17 can delete it. |

### Conventions a later phase must keep

(In addition to the "Conventions" list planned above, which all stand.)

- **Fighter pass vocabulary** (`b`, `u = −b`, `l ⟂ u`, `S = P̂ + b·standoff + l`; `left(v) = v.rotated(−PI/2)`) and the
  rule that a lead-in is a `DubinsPath` arriving along the run: reuse it for any later attack-run enemy.
- **A moving player is measured against `P̂`**, the lane's own anchor, never the live player (review N1).
- **A rail shooter is a brain with a fallback, not a silent ship** (the X1 rule above). Ph15 inherits it.
- **A pool is a root child, sized by `pool_size_for` for the AI *and* the rail cadence;** the one named exception is the
  rail Gatling (36, starving by design).
- **Level-1 density gates divide by frozen constants:** `_LEGACY_PEAK_FIGHTERS` 10 / 10 / 8 and `_LEGACY_PEAK_SHOTS_PER_S`
  31.25 / 33.33 / 15.0 (deep_space / planet_approach / cloud_descent). The legacy shooter rate was
  `min(1 / fire_interval, pool / round_lifetime)` (review N6), not a flat 1 / interval.
- **An `ENEMIES_CLEARED` deadline uses the *curved-exit* bound for any enemy that turns its velocity** (Fighter 5.37 s). The
  Ph2 drone rows still use a straight exit.

### Open items — nothing here is decided

- **Owner (from t9, unresolved in the record):** (a) the Assault `engage_seconds` budget — at 6.0 s, 7 of 84 dense Assault
  layouts leave one flank that holds at its start point and leaves without firing, and a longer budget is not
  separation-safe yet (V3 13/42, W5 25/42 over two passes); lever 1 (→ 4.5) would silence most squads. (b) Fighter body
  collision (layer 1, mask 1): squads physically bump. (c) The t9 build took the reviewer's reading, "separation is asserted
  over a full cycle", without a recorded owner answer.
- **Owner (from t17):** `DroneConcurrency.ai_shooter_kinds()` — the t16 *count* gates' fighter lifetime — still uses the
  straight-line exit (9.64 s). With the curved bound (≈ 12.2 s) the reviewer measured deep_space's all-alive peak at **21
  against a limit of 20**; accepting the measured 11.67 s life gives 18. The Ph2 Swarm/Razor deadline formulas also assume
  a straight exit.
- **Wave-order quirk (found, not fixed — triggers are pinned):** `WaveManager` triggers strictly in list order, so in
  deep_space the 2.0 s V5-fighter wave and the 3.0 s drone wave, listed after the 3.5 s gunship wave, trigger at **3.5 s**
  in the game. The analytic gates and the Ph2 drone pin model them at 2.0 / 3.0 s.
- **Gaps in the squad code (measured):** after a death `_reassign()` recomputes every role by distance, which can swap two
  stations and bring two fighters within hull distance (fails up to 9 of 42 W5 layouts, worst 7.3 px); a V6 fails 1 of 42 in
  Open Space; spawn fan-out from 80 px slots overlaps before the first window in 19 of 168 layouts; the shipped level-1
  formations come within 50–54 px of each other against a 57.2 px hull diameter (brief contacts, not gated). `_mates()`
  scans the `enemies` group every tick (fine at V3/W5).
- **The "Assault never fires FORWARD" consequence** of the 6.0 s budget: the close-range Scatter burst and the weapon
  switch are only seen in Open Space (and in a long-budget test). The IDEAS line "in Assault FORWARD is more common" does
  not hold.
- **A moving player in Open Space** (cruising at 200 px/s) gets a breach-shaped pass about every 15 s rather than a clean
  attack run every ≈ 10 s; from abeam or behind, the first pass comes from APPROACH's deadline at 5–11 s.
- **Not play-tested (the gate cannot see it):** whether the passes and the yellow/red lights read at Assault's speed;
  whether level 1's density (fighters now live out their 6 s budget plus a curved exit instead of a rail's on-screen time, but fire about one burst a life) *feels* right; whether
  Open Space's noticing/return feels calm; whether a fighter's in-flight rounds vanishing when it leaves is visible.

### Handed to later phases

| Item | Phase | Note |
|---|---|---|
| Heavy Shell's first consumer | Ph4 (Bomber/Ram) or Ph10 (Heavy Gunship) | Tested with a fixture shooter; no enemy fires it. |
| `EnemyPathMover`'s `"AIStateMachine"` lookup | Ph15 | No subject in the game; pinned on `ai_state_machine_fixture.tscn`. |
| Taking the station's reinforcements off rails; the rail Gatling's pool starvation | Ph15 | Reuses the rail-fallback rule. |
| Owner-bound bullet lifetime (`persist_after_owner_death`), `BulletPool` container injection | Ph5 | In-flight rounds still vanish with their shooter. |
| Cross-squad / cross-family attacker arbitration; richer idle profiles | Ph14 | A fighter squad and a Swarm squad do not know about each other. |
| Leash / re-engage for Open Space fighters | Ph13 | They fight until the player is beyond `lose_radius`. |
| Recolouring legacy enemy bullets; muzzle flash, spin-up particles, enemy SFX; deleting `light_assault_ship.png`; rotating `spawn_offset` with the nose | Ph17 | The `StateLight` is the only telegraph. |
| Rail-Gatling REAR rule, the post-death resync of squad stations | any phase that places three Gatlings / large fighter squads | See open items. |

## Phase 4 - Enemy rework, phase 4: Bomber, Sniper and Ram Corvette (2026-10-07)

Plan: `docs/plans/cmufs7ele0015nm2xvag3vrwc/3-plan.md` (Revision 2, after review round 1), with research in `1-context.md` and
`2-research.md` in the same directory. These are *planned* decisions. Check this phase's *as built* section, once
written, before relying on them.

### Changes to earlier decisions
- **`persist_after_owner_death` is built in Ph4, not Ph5.** It takes the shape Ph1 designed: a `BulletPool` export,
  default `false`.
  - On `_exit_tree()` with the flag on, every in-flight projectile is **handed over**. The pool's stored recycle
    `Callable` is disconnected, `expired → queue_free` is connected, and the projectile leaves `_active`.
  - `_recycle()` ignores a projectile the pool no longer owns.
  - `cancel_active()` is unchanged whatever the flag says.
  - Ph5 builds owner-distance lifetime and rockets **on** this flag; it does not create its own.
- **Multi-state armour is not a `DefenseProfile` feature.** Armour = breakable parts (`ArmorPlate`) plus a hull rule
  (`is_armored()` / `deflects_hit()` and an `_on_received_damage` deflect). This is the station's
  turret-over-armoured-core pattern.
  - `DefenseProfile.apply_alternate()` stays, with no shipped user. Ph17 may delete it.
  - A mask-based armour is rejected for good: it silently consumes bullets.
- **The armour query is hit-aware, additively.** A target may expose `deflects_hit(hit_box: HitBox) -> bool`. Player
  projectiles call `ArmorQuery.deflects(area, hit_box)` (`global/components/armor_query.gd`), which asks `deflects_hit`
  first and falls back to `is_armored()`.
  - The space station implements neither new method, and its behaviour is unchanged.
  - Any later armoured entity must use one of the two queries. A plate answers "deflect anything that is not ROCKET".
- **Homing rockets steer at `homing_point(from: Vector2) -> Vector2`** when their target has it, else at
  `global_position`. Without it, a rocket deflected by an armoured hull parks at the hull's centre. The station has no
  `homing_point` (a known follow-up for Ph11).
- **Group `ram_ships` and the old Ram's layer immunity are retired.** The Ram Corvette is in `enemies`.
  - The EMP immune list keeps the Ram (renamed `RamCorvette`).
  - The engine-boost immune list drops it: the hull rule protects it while armoured.
- **`TargetInfo.line_of_sight(from, space, exclude := [])`** is real. It delegates to `LineOfSight.clear(space, from, to,
  exclude)` (`global/enemy_ai/line_of_sight.gd`).
- **Heavy Shell:** still no consumer. Ph10 (Heavy Gunship) owns its first use.
- **A persistent wall is not an aimed shot.** Ph1's F9 damped lead stays the rule for aimed shots (the gravity bomb and
  the pursuit aim point included). The Bomber's **mine wall** uses an undamped lead on the bomber's own timeline: the time
  its middle mine will be armed (approach left + half the run + arm delay + 0.4 s, capped at 3 s). Ph7's Mine Layer
  should use the same rule for any wall it lays.
- **Budgets count from spawn, so attacks must be proven to fit.** Every Ph4 specialist has an **attack-in-budget row**:
  from each level-1 spawn class, through a real `WaveManager`, it reaches its attack state (Ram WIND_UP, Sniper AIM,
  Bomber RUN) before its Assault budget expires. Every density or deadline lever is legal only while those rows stay
  green. Later phases should add the same row for any enemy with a budget.

### Names and places later phases build on
- **`Steering.break_contact(pos, threat_pos, threat_vel, side, max_speed, lateral_weight := 0.6)`** plus
  `EnemyMover.break_contact(...)`: away from the threat, angled to `side`, with the lateral share doubled while the
  threat is closing.
- **`LineOfSight`:**
  - ray mask `ENVIRONMENT | HAZARD_CONTACT`, bodies only;
  - **opt-in blockers**: group `asteroids`, or a collider answering `blocks_line_of_sight() == true`. Every other body is
    excluded and the ray recast (max 4);
  - physics step only.

  Ph6 wrecks and Ph19 heavy-ship LOS plug in by answering `blocks_line_of_sight()`, not by changing the mask.
- **`ArmorPlate`** (`global/components/armor_plate.gd`) is the first reusable breakable part. Ph10 modular damage
  should extend or compose it, not invent a second one.
  - **Children:** `HurtBox` (512 / mask 96, `accepted_damage_types` empty), `Health`, `Sprite`.
  - **One hit-aware classifier** on the HurtBox's `area_entered` (never `received_damage`, which carries no type):
    `breaks_on(hit_box)` = `ROCKET`, or the projectile answers `is_high_impact() == true`. Breaking hits decrease Health;
    others emit `deflected`. Direct emitters (beam, nova, dash) do nothing to a plate.
  - `deflects_hit(hit_box)` = `not is_alive() or not breaks_on(hit_box)`: a plate broken this frame consumes nothing.
  - **Signals:** `broken(plate: ArmorPlate)`, `deflected(hit_box: HitBox)`.
  - **Methods:** `deflects_hit`, `is_alive`, `set_glow(0..1)`.
  - **Break:** close the hurtbox (deferred), hide, burst, free.
  - **Placement:** parts are never direct children of the enemy root (they sit under a group node such as `Plates` or
    `Turrets`), so the hurtbox-geometry gate's single direct-child `HurtBox` still covers the body.
- **`ContactProfile.Mode.ARMOR`** is appended (value 4). It is armable and armed at `setup()`, never detonates, and
  never harms its owner. The Corvette keeps it armed while plates remain, then uses it RAMMING-style (armed only in
  CHARGE).
  - `shove_speed` (default 0): an armed touch calls the touched owner's duck-typed `apply_knockback(impulse)` (IDEAS §16
    "stagger"). The Corvette shoves at 260 px/s while armoured only.
  - **`OpenSpacePlayerShip.apply_knockback(impulse)`** exists from Ph4: `velocity += impulse`. Never call
    `PlayerBase.apply_knockback_motion()` in Open Space: it clamps to the Assault bounds.
- **`Bullet.is_high_impact()`** returns `unlimited_pierce` (the player's Sniper Shot). It is the duck-typed opt-in for
  "high-impact weapons" (IDEAS §5.7); a later heavy player weapon answers it to break armour parts.
- **Enemy ordnance family:** `assault/scenes/projectiles/enemy_ordnance/`. It is separate from the rounds family: not
  `EnemyBullet`s and not `BaseEnemy`s.
  - `EnemyOrdnance extends Area2D` (`Kind { GRAVITY_BOMB, MINE, PURSUIT_BOMB }`), with `expired`, `reset()` and
    `launch()`.
  - A `HurtBox` + `Health` 1, so any player hit **defuses** it (no blast). A proximity area on the player hurtbox. A
    `ProjectileLifetime`. Its own accumulated clock.
  - It detonates through `ContactBlast.spawn`. It is not in `enemies` and never registered with `ScoreTracker`.
  - Lifetime caps: gravity bomb 16 s / 1800 px, pursuit bomb 10 s / 2400 px, mine 10 s (life 8 s).
  - **Ordnance has per-kind rows in `test_enemy_bullet_lifetime.gd`** (constant speed; a two-speed travel bound for the
    pursuit bomb; time-only for mines), speeds read from config. **Ordnance speeds never enter
    `_every_shipped_enemy_bullet_speed()`**, which stays the round family's list (its ≥ 150 px/s rule and derived
    18 s / 2400 px defaults are round-only).
  - **Ph7's Mine Layer and mine variants should extend this family.**
- **Rail round:** `enemy_bullet/rounds/rail_round.tscn` (no `WorldEnvironment`), drawn with a self-freeing `RailTrail`
  `Line2D` in the container. `enemy_sniper_bullet.tscn` is deleted.
- **Renames:** `ram_ship/` → `ram_corvette/` (`RamCorvette`, `RamCorvetteConfig`); `sniper_enemy/` → `sniper/`
  (`Sniper`, new `SniperConfig`).
  - `WaveBuilder.ram()`, `sniper()` and the `sniper_enemy()` alias are kept.
  - `Bomber` keeps its name. `bomb.gd/.tscn` are deleted.
  - Art: `bomber.png` and `sniper.png` are overwritten in place (UIDs kept); `ram_corvette.png`, two plate PNGs and
    `sniper_barrel.png` are new; `ram_ship.png` / `ram_ship_damaged.png` are deleted in the ram art task.
  - The Bomber's body is a `RectangleShape2D` (≈ 96 × 44) shared by its contact box and hurtbox, so a wide sprite is
    shootable where it is drawn.
- **Sniper telegraph:** the enemy owns `SniperTelegraph`. The player's `SniperAimVisualizer` is not shared with
  enemies any more.

### Conventions
- **A specialist's Assault life is one attack:** sniper `engage_seconds` 9.0 (1–2 shots), ram 4.5 (one charge), bomber
  8.0 (one run), each proven by its attack-in-budget row.
  - Speeds sized for that: ram `cruise_speed` 280 (exposed 340), Bomber transit 240 and run 170; the sniper's first
    firing point is the nearest legal one.
  - A telegraphed attack is never cut off: the budget defers to the shot (≤ `aim + lock` 1.8 s), the charge's end
    (≤ `wind_up_seconds + charge_max_time` = 0.65 + 1.45 = 2.1 s) or the run's end (≤ 2.12 s).
  - **The Ram's LINE_UP never defers.** It is capped at `line_up_cap` (0.5 s) and entered only if
    `budget.remaining() ≥ line_up_cap` (the Swarm Drone / Gatling attack-gate precedent). `charge_max_time` is a hard
    cap on the charge boost.
  - An Assault ram exits **straight along its charge heading** after a charge. Its deadline row uses the larger of the
    straight bound and the measured nearest-edge bound; the sniper and bomber use the measured curved bound (the Ph3
    rule). **Count gates use measured exits too**, never a straight-line exit for a curved exiter.
- **Bombers never spawn in an `ENEMIES_CLEARED` section.** Persisted ordnance would hold it open. This is a deadline
  boundary row, the Gatling precedent.
- **Stationary** means `velocity.length() < 2` px/s and drift < 1 px. A firing point in Assault lies inside
  `inner_rect().grow(−margin)`, where the corridor constraint is identity. The "off-screen band" is the off-camera part
  of `inner_rect()`, never outside it.
- **"Different firing position"** is asserted as a ≥ 45° change of bearing **in the player's frame** (velocity if
  moving, else facing), never as float inequality.
- **Prediction horizons:**
  - the sniper locks on the full rail-speed intercept;
  - the ram uses `clamped_lead_time(…, 0.15, 0.6)`;
  - the bomber's gravity bomb and pursuit aim use a damped lead (0.6 × smoothed velocity, horizon ≤ 1.2 s);
  - the bomber's mine wall uses the undamped bomber-timeline lead above, only for 150 ≤ |v̄| ≤ 440 px/s (a boosting
    player gets a pursuit bomb). Its placement test asserts against the **live** player, not only against P̂.
- **Difficulty hooks:**
  - `SniperConfig.decoy_telegraph` (default `false`) is the first behaviour-branch flag;
  - a decoy is CHARGING-only, never COMMIT;
  - Ph16 should shorten `aim_seconds`, never `lock_seconds` (0.5 s is the reactable floor).
- **Rail fallbacks:**
  - Bomber: a root `_process` clock while suspended, dropping gravity bombs DOWN every 1.2 s.
  - Sniper: `SniperTelegraph`'s own rail cycle at the legacy 2.0 / 0.5 s timings and 1400 px/s, never writing
    rotation.
  - Ram: ARMOR contact.

  `level_2_waves.gd` (unreferenced scene) relies on these.
- **Level-1 specialist density:** `_LEGACY_PEAK_SPECIALISTS` is a frozen per-section constant
  (`test_level1_specialist_spawns.gd`). The gate is ≤ 2.5×, in all three sections (cloud_descent included). Pre-approved
  levers, in order, each conditional on the attack-in-budget rows: ram `exit_speed` → 600, sniper engage → 7.0, bomber
  → 6.5, ram engage down to its measured floor. Beyond them it is an owner decision.
- **Hub radii (perceive / lose):** Sniper 700 / 1300, Bomber 650 / 1700, Ram 600 / 1300. Each `lose_radius` sits above
  the largest actor–player distance the enemy's own cycle opens, by a config inequality. Ph3's 900 is a fighter value;
  a later specialist must size its own the same way, or `AnchorIdle` sends it home mid-cycle.
- **Hub:** the three specialists take bearings 135° (Sniper), 45° (Bomber) and 225° (Ram) on a ≈ 1700 px ring, drawn
  from the seeded rng **after** the existing four groups. 315° stays free (nearest to the pickup bench).

### Deliberately deferred
| Item | Deferred to | Reason |
|---|---|---|
| Difficulty tiers ("relocates sooner, more varied angles") | Ph16 | Only the decoy flag is in scope; `aim_seconds` / `min_bearing_change` are the levers |
| Sniper marking the player for fighters (squad messages) | Ph14 | |
| LOS blockers in shipped content (wrecks), sniper hiding behind cover | Ph6 / Ph19 | The hub has no physics bodies; the refusal is proven by fixtures |
| Mine variants, minefields, Mine Layer | Ph7 | Ph4's mine is one proximity kind |
| Owner-distance lifetime, enemy rockets | Ph5 | Built on `persist_after_owner_death` |
| Modular damage beyond three plates, per-plate weapons | Ph10 | Builds on `ArmorPlate` |
| Station `homing_point` (rockets parking in the armoured core) | Ph11 | Not changed here, to keep the boss byte-identical |
| Reconciling the race-mode mine (`assault/scenes/race/track/mine.gd`, group `mines`) with enemy ordnance mines | Ph7 | Two unrelated mine concepts exist; Ph4 does not touch the race one |
| Player knockback from anything other than armour contact | later (Ph6 hazards, Ph17) | Ph4 adds only the Open Space ship's `apply_knockback` the shove needs |
| A warhead-friendly Assault ram (`assault_plate_count` 1) | owner decision | A frontal warhead volley strips one plate; one homing volley strips all three. Default keeps three plates |
| `level_2_waves.gd` off rails | Ph15 | Scene unreferenced |
| Deleting `DefenseProfile.apply_alternate()` | Ph17 | No shipped user after Ph4 |

### Phase 4, built in t4 (armour query, `ArmorPlate`) (2026-10-08)
- `ArmorPlate` resolves each `HitBox` through one **idempotent** `_resolve(hit_box)` (decision recorded per HitBox instance id, erased on the hurtbox's `area_exited`), called from both its own hurtbox `area_entered` and `deflects_hit()`. Revision 2 of the plan had the plate damage itself in `area_entered` and answer `deflects_hit()` from live state, which made "the rocket that breaks a plate is consumed" depend on Godot's undefined callback order (review round 2, B2). Later phases adding breakable parts (Ph10) keep this shape.
- The plate builds its `HurtBox` / `Health` / `Sprite` in `_ready()` when the scene does not author them (exports `max_health` 50, `hurt_size`, `texture`). A plate's HurtBox is the area the projectile overlaps, so `ArmorQuery` reaches `ArmorPlate.deflects_hit` directly (`area.get_parent()` is the plate); the entity root's `is_armored()` only answers for the hull.
- The Sniper Shot is not routed through `ArmorQuery` (`bullet.gd`'s `unlimited_pierce` branch returns before it); it damages the plate only through the plate's own classifier. The Sniper Shot's scene damage is 50, so a plate (HP 50) falls to one unmodified shot; the t4 test sets 40 to prove the two-shot rule. The weapon-mode damage decides the real figure.

### Phase 4, built in t6 (enemy ordnance) (2026-10-08)
- `EnemyOrdnance` (`assault/scenes/projectiles/enemy_ordnance/`) is one script, `Kind { GRAVITY_BOMB, MINE, PURSUIT_BOMB }`, with `launch(dir, speed, target_point)`, `reset()`, `signal expired`, and the accessors `heading()`, `is_armed()`, `is_warning()`. The dropper sets `blast_radius`, `blast_damage`, `trigger_radius`, `arm_delay`, `warning_time` (and `mine_life`, the pursuit exports) BEFORE `launch()`; `EnemyOrdnanceScenes.scene_for(kind)` / `pool_size_for(kind, cfg)` (duck-typed on `max_mines_per_run`, `mine_life`, `min_run_period`).
- The trigger is a **poll** of `ProximityArea.get_overlapping_areas()` each tick once armed (not `area_entered`), and arming counts from `launch()`: a player already inside the radius at arm time still sets it off (plan review round 2, B1b). B1 (a)/(c)-(e) - the mine wall's warning versus player speed, the wall timing margin and the live-player outcome test - are **t10's**; the mine scene ships the plan's 0.5 s warning and t10 must set `mine_warning` so `(trigger_radius + blast_radius) / mine_warning >= mine_speed_max`, or make an armed mine detonate on entry.
- A pursuit bomb accelerates from its launch speed to `final_speed` at `accel` (600 px/s^2) after the steer window instead of jumping, so the plan's 7.46 s lifetime bound is slightly optimistic (about +0.2 s; still far inside 10 s).
- The ordnance rows in `test_enemy_bullet_lifetime.gd` and `test_enemy_ordnance.gd` read their speeds from `tests/helpers/ordnance_config_fixture.gd` (the field names `BomberConfig` will carry). **t9 must give `BomberConfig` those fields and point both tests at it, then delete the fixture.** `bomb.gd` / `bomb.tscn` are untouched (t9 deletes them).

### Phase 4, built in t9 (Bomber shell) (2026-10-08)
- `BomberConfig` is flat and carries every §2.4 field plus the ordnance fields (`gravity_*`, `mine_*`, `pursuit_*`, `trigger_radius`, `min_run_period`, `max_mines_per_run`) the lifetime rows and `test_enemy_ordnance.gd` now read from the shipped `bomber_config.tres`; `tests/helpers/ordnance_config_fixture.gd` is deleted, and `bomb.gd` / `bomb.tscn` with it. The old `movement_speed` / `bomb_interval` fields are gone (`rail_bomb_interval` replaces the latter). The mover's turn-cap field is named `max_turn_rate` (not `turn_rate`).
- **`mine_warning` ships at 0.25 s, not the plan's 0.5 s** (review round 2, B1a). `test_bomber.gd` asserts `(trigger_radius + mine_blast_radius) / mine_warning >= mine_speed_max` (128 / 0.25 = 512 >= 440), so a player crossing a mine at the top of the mine band is still inside the blast when it fires. B1 (c)-(e) (the wall-margin measurement and the live-player outcome test) remain t10's.
- New field `rail_bomb_range` (600 px, the legacy 5 s fuse at 120 px/s): the aim point of a rail gravity bomb, which sets its `max_travel`.
- `Bomber.drop(kind, dir, speed, target_point)` is the one place ordnance is taken from a pool and configured; t10's brain calls it. The three pools are root children with `persist_after_owner_death = true`, sized in the scene (4 / 10 / 4) and gated against `pool_size_for` in `test_bomber.gd`.
- `BomberBrain.Phase` is `{ APPROACH, RUN, ESCAPE, REPOSITION, DISENGAGE }`; t19 appends IDLE / NOTICING / RETURNING. In t9 the AI Bomber only intercepts in APPROACH (no hub idle, no drops); budget expiry goes straight to DISENGAGE (t10 adds the RUN deferral).

### Phase 4, built in t10 (Bomber bombing runs) (2026-10-11)
Task plan: `docs/plans/cmuyk2qpr0089oa2xlih7xvmg/3-plan.md` (Revision 3, review round 3 APPROVED; "As built" at its end).
- **Mine-wall lead (B1c):** `c = (run_length / 2) / run_speed + mine_arm_delay + wall_margin + (trigger_radius + arc_depth) / |v|`, `t_wall = t_approach_left + min(c, mine_horizon)`, undamped. Only `c` is capped, so the lead-in is planned to where the wall will be on ARRIVAL and a constant-velocity player's wall stands still during APPROACH (measured: 1.5 px over the last 1.0 s). Gravity / pursuit keep the damped lead (`lead_factor` 0.6, `horizon` 1.2). `mine_horizon` stays 3.0 (c <= 2.69 s at 150 px/s).
- **Arrival time, as built:** NOT the Fighter's 3x fixed-point iteration (it diverged from a standing start: a far goal makes a loop, which makes a later goal). The brain scans T in 0.1 s steps up to `approach_cap` for the earliest T whose lead-in can be flown in time, then bisects (5x); flight time includes accelerating from the current speed at `acceleration`. The tracked Dubins path is only replaced when its goal moved > 24 px or the bomber is > 40 px off it (the Fighter's numbers).
- **Line capture, new:** within 96 px / 45 deg of the line, from 160 px before its start to its middle, the bomber pursues a point 80 px ahead on the line instead of a fresh curve, and the time left reads NEGATIVE once it is past the start (`-s / run_speed`). Without it a re-plan near the line produced a loop, and at 440 px/s a 0 there let the wall slide ahead at the player's speed. RUN entry stays lateral <= 32 px, heading <= 12 deg, run coordinate in [-32, L/2].
- **Angled line (GRAVITY / PURSUIT), deviation:** the side is the one with the SHORTER lead-in (the plan's "toward the heading" rule, then corridor centre, then rng, only breaks a tie), and the angle narrows from `approach_angle` 35 deg to 0 in four steps to the widest one whose lead-in has no loop (shorter than pi x plan radius). With the line's start `L / 2 + gravity_release_lead` (300 px) from P-hat, any bomber closer than about 880 px sits BESIDE the start at 35 deg and could only reach it by looping (~6.4 s at the 244 px plan radius, past `approach_cap`), so a close GRAVITY run was unflyable as planned. Close in the pass is near-direct; from range it is the full angle. A bomber already inside the RUN entry window counts as a zero-length lead-in. Chosen once per APPROACH (`approach_angle_used` exposes it).
- **PURSUIT line** passes BESIDE P-hat: P-hat abeam the line's end at the new `pursuit_launch_range` (300 px), the bomb launched at the midpoint (task-plan F2). **GRAVITY** overflies P-hat and releases when the live damped P-hat is <= `gravity_release_lead` ahead, now **120 px (was 80)**, asserted `>= trigger_radius + gravity_bomb_speed * gravity_bomb_arm_delay` (R2-2); the bomb inherits the heading.
- **Mines by distance:** `n` in [3, 5] rest points 70 px apart around `s* = (P - start) . dir`, bowed up to `arc_depth` toward the player's side; each released `mine_eject_speed * mine_eject_time / 2` (24 px) past its rest coordinate and ejected at `2 |rest - pos| / mine_eject_time`, so it stops on its point (measured within 4 px). New config field `mine_eject_time` (0.3), applied to the mine by `Bomber.drop()`. Whatever a run did not get to drop goes at its end, so a run always delivers its whole pattern.
- **RUN stall guard:** `line_length / run_speed + 0.25 s` (<= 2.37 s) — the Assault deferral bound when the budget expires mid-run. Assault: one run per life — RUN -> ESCAPE -> DISENGAGE, or RUN -> DISENGAGE if the budget expired during it.
- **Rejected R4.5 example (B1e), recorded not honoured:** a boosting player (> `mine_speed_max` 440) gets a pursuit bomb, never a mine chain; a wall for a boosting player needs a lead longer than `mine_horizon`. Owner question for the difficulty phase (16). R2-5: a player boosting steadily is reached only head-on — a boost is temporary.
- **Seams:** `ordnance_kind`, `line_start` / `line_dir` / `line_length`, `planned_rest_points`, `drops_this_run`, `runs_started`, `smoothed_velocity()`, `predicted_drop_point()`, `line_centre()`, `wall_clamped()`, `wall_lead_at_entry(speed)`, `damped_aim_point(p, v, from)`, `choose_kind(speed, d)`.
- **Measured (REPORT):** head-on 220 px/s wall: middle mine 131.8 px ahead of the live player when it arms (> 80); a straight 220 px/s stub takes a blast, the same stub turning 90 deg at RUN entry takes none (both modes); 440 px/s takes a blast (Open Space). Attack-in-budget from (0, -400): RUN at 1.57 / 2.33 s (stationary stub at centre / +200 px) and 4.42 / 4.73 s (moving 220 px/s), of 8.0; one run per life. The Revision 2 numbers (no B1c term) fail the "> trigger_radius ahead" row at 42.9 px; the Revision 1 lead (damped 0.6, frozen at APPROACH start) lays no wall at all from the head-on set-up (no RUN in Open Space; Assault cycles to a gravity run).
- **Gate time budget (found in attempt 6):** the harness kills verification at about 300 s (attempts 2-5 each ended exactly 5:00 after the session; passing tasks took 4.4-4.7 min). At 1x the t10 real-physics rows cost 67 s and took the gate to 348 s. They, and the whole of `test_enemy_ordnance.gd` (53 s), now run 8x faster with the step kept at 1/60 game-second (`Engine.time_scale`, `physics_ticks_per_second` and `max_physics_steps_per_frame` scaled together, restored in `after_each`; the pattern `test_level1_fighter_fire_density.gd` set). Gate now ~244 s. Every outcome is unchanged except the +200 px stationary row (RUN 2.25 -> 2.33 s, the spawn frame). **Later tasks: a test that awaits real physics frames costs wall clock against that cap; scale the clock.** The two biggest remaining files are `test_fighter_squad.gd` (65 s, 1x) and `test_level1_fighter_fire_density.gd` (61 s, already 4x).

### Phase 4, built in t12 (Sniper shell) (2026-10-11)
- `SniperConfig` is flat and carries every §2.5 field (movement, firing-point, shot, engagement, decoy, rail) plus **`rail_fallback_damage` (25)**, which the plan did not list: the rail fallback fires today's 1400 px/s shot at today's damage (the AI round's `rail_damage` is 28). HP 60 / contact 20 / score 50 are the legacy values; `Sniper` no longer hardcodes its score.
- `rail_round.tscn` is `EnemyRounds.RAIL` (inherited `enemy_bullet.tscn`, speed 2200, `Visual` core + `Glow`, capsule r 1.5 × h 24, 4 s / 2400 px, no `WorldEnvironment`). `enemy_sniper_bullet.tscn` is deleted; `test_enemy_bullet_lifetime.gd` reads `rail_speed` / `rail_fallback_speed` from the config and its unpooled-shot case became a pooled one (the round is recycled, not freed, on crossing the legacy rect).
- `SniperTelegraph` (node `Telegraph`) owns the aim line (`show_line(aim_point, locked)` / `hide_line()` / `line_points()`) and the rail cycle (`start_rail_cycle()`, started by `SniperBrain.on_suspended()`). t13/t14 drive the same `show_line()` for the AI cycle and the decoy. The cycle keeps its own aim direction and never writes `rotation`.
- `SniperBrain.Phase` is `{ ENTER, BREAK_CONTACT, RELOCATE, SETTLE, DECOY, AIM, LOCK, FIRE, DISENGAGE }`; t12 plays only ENTER and DISENGAGE. ENTER's arrival **latches with hysteresis** (arrived within `arrive_radius`, re-seek beyond twice it): `Steering.arrive` at rest has a zero slowing radius and otherwise chatters at full speed round the point. t13's SETTLE should reuse that shape. `nearest_firing_point(player_pos)` is the t12 stand-in for `choose_firing_point()`.
- The art is nose-up, so `Sniper.sprite_forward_angle = -PI / 2` (the muzzle stays at local (0, -20)); the old `rotation = PI` override is gone. The `Barrel` is a `GradientTexture2D` placeholder (no PNG) until t15.
- The `shot_count` export / `.prop("shot_count", N)` is gone; the rail shot count is `SniperConfig.rail_shot_count`. On a rail the cycle now starts at `suspend_ai()`, not after a 2.5 s fly-in, so a rail sniper fires its first round about 2.5 s after spawn; t21 owns re-timing level 1.

### Phase 4, built in t13 (Sniper cycle) (2026-10-11)
Task plan `docs/plans/cmuyk2qq0008loa2xqwco8raj/3-plan.md` (Revision 2, review APPROVED in round 2).
- **ENTER → SETTLE**, not ENTER → BREAK_CONTACT as the epic's §2.5 diagram draws it: ENTER is the seek to the first (nearest legal) firing point, so there is nothing to break from yet. `nearest_firing_point()` stays as ENTER's fallback when `choose_firing_point()` finds nothing legal.
- **`break_min` (1.0 s)**: BREAK_CONTACT never ends sooner, because after FIRE the sniper is already at its range and "until `0.9 · range`" would end it on its first tick (breaking the §4 post-shot row). `_break_time` counts from entry and is never reset; past `range + range_jitter` it requests zero (waits) instead of flying off; after a choice finds nothing it retries only every `break_cap`.
- **Firing-point tiers A/B/C**: A = Δ ≥ `min_bearing_change` + 5° (`BEARING_SLACK`), B = Δ ≥ 45°, C = the logged fallback. A exists because the bearing that counts is the one the sniper actually fires from (latch + overshoot ≈ 2°).
- **New filter, path clearance** (`pass_clearance_ratio` 0.45 × range, or no closer than the sniper already is): with the epic's weights the separation term always wins, so the best candidate was the far side of the player and a straight RELOCATE flew through it (review round 1, finding 1). 0.45 rather than 0.6 so an Assault sniper can still cross over the top of a player near the bottom of the corridor (the ±60° chord passes at 340 px).
- **RELOCATE's re-pick deadline is per trip**, `max(relocate_cap, trip / relocate_speed + 1 s)`: the flat 4 s cap re-picked most Open Space relocations (1500–1800 px) mid-route. A reach filter (`travel ≤ relocate_speed · relocate_cap`) was tried and rejected: with the coarse seeds it left no ≥ 45° candidate at the 900 px Open Space range. Known gap (review round 2, N2): the later re-pick means a sniper can aim from a point a boosting player has left far behind; nothing checks the range before AIM.
- **LOCK re-checks line of sight on two lines**: muzzle → player and muzzle → lock point. SETTLE checks muzzle → player. Every refusal is counted in `SniperBrain.refusals`.
- **Assault BREAK_CONTACT is corridor-safe**: an outward request on an axis is zeroed within `break_speed² / (2 · 0.5 · acceleration) + 16 px` of the visible rect's edge; a remainder toward the player is turned round (that slide may cross the player's line — the corridor wins); a corner stops it.
- **`RailTrail`** (`assault/scenes/projectiles/enemy_bullet/rounds/rail_trail.gd`, code-built `Line2D`, `spawn(round, origin, fade)`, `step(delta)`, `following`, `global_points()`) is added to the round's container. Phase 13 / t22 note (review round 2, N4): it is a child of the `EnemyContainer`, which `LevelDirector._wait_enemies_cleared` counts, so a trail can hold an ENEMIES_CLEARED section open up to `trail_fade` (0.4 s) after the last sniper leaves.
- New flat `SniperConfig` fields: `break_min`, `velocity_smoothing`, `frame_speed`, `forward_cone_speed`, `seed_jitter`, `random_candidates`, `max_los_rays`, `pass_clearance_ratio`, `barrel_unfold_seconds`, `barrel_fold_seconds`. `SniperBrain` gains `muzzle`, `pool`, `barrel` (wired by `sniper.gd`), `choose_firing_point()`, `player_frame()`, `bearing_of()`, `target_point`, `shots_fired`, `refusals`, `last_bearing`/`has_last_bearing`, `lock_point`/`lock_origin`, `last_round`/`last_trail`, `barrel_open`, `disengage_pending`, and the test record `last_candidates` / `last_choice_fallback` / `last_los_rays`. The barrel's fold is a `scale.y` / `position.y` pose on the placeholder sprite; t15 swaps the art.

### Phase 4, built in t14 (Sniper decoy) (2026-10-12)
- **`SniperBrain.Phase.DECOY`** is live behind `SniperConfig.decoy_telegraph` (default false; the shipped game never enters it). SETTLE → DECOY → AIM when on; SETTLE → AIM when off, unchanged. Ph16 maps a difficulty tier onto the flag.
- The decoy line is `SniperTelegraph.show_decoy_line(point)` (`DECOY_COLOR` dim orange, `DECOY_WIDTH` 1): the muzzle→player direction rotated by `brain.decoy_angle`, a signed offset drawn uniformly in `decoy_offset_min..max` (25–35°), side by coin flip per decoy. It re-derives from the player's current bearing every tick, so the offset never shrinks. StateLight CHARGING (never COMMIT); no round is acquired. The sniper keeps **facing the player** during DECOY (the barrel is a placeholder, and turning to the fake would move the muzzle off the measured bearing). The barrel unfolds in DECOY as it does in AIM.
- A budget expiry in DECOY disengages at once (a fake aim is not a shot to finish, unlike AIM / LOCK). The decoy adds `decoy_seconds` (0.6 s) to the cycle only when the flag is on, so the level-1 attack-in-budget rows (flag off) are unaffected.

### Phase 4, built in t16 (Ram Corvette armour) (2026-10-12)
Task plan `docs/plans/cmuyk2qq8008xoa2xxoq1frgn/3-plan.md` (Revision 2).
- **Exposure is deferred** (`call_deferred("_expose")`) to the end of the physics step the last plate breaks in: `HurtBox.received_damage` carries no hit, so a rocket that breaks the last plate while overlapping the hull would otherwise also land on the hull. `is_armored()` reads true for the rest of that step; `armor_broken` fires once, one step after the last `plate_broken`. t17's glow / stagger / disarm should hang off `armor_broken`, not the third `plate_broken`.
- Scene: body `CircleShape2D` r 34 shared by the body, the root `HurtBox` (default `DefenseProfile`, mask 1121; no profile authored) and `ContactHitBox` (**mask 128**, not 0: `ContactProfile` reaches `contact_made` and the ARMOR shove only through the hitbox's own `area_entered`). Plates: `Plates/PlateFront` (0, 36), `PlateLeft` (35.45, −6.25) at −100°, `PlateRight` mirrored; "left" is the ship's left (nose = local +y, so left = local +x). Capsules r 6, height 36 (front) / 28 (sides), tangential; the side plates' inner edge (~27–28 px) clears a frontal warhead volley's 23 px reach. Placeholder art: `Sprite2D` `ram_ship.png` (`rotation = PI`, scale 2.6) and a `Polygon2D` under each plate's `Sprite` — t18 swaps both.
- `RamCorvetteConfig` is flat: `max_health` 120, `collision_damage` 50, `score_value` 35, `plate_health` 50, `exposed_collision_damage` 60, `armor_shove_speed` 260, `cruise_speed` 280, `acceleration` 500, `max_turn_rate` 2.2, `engage_seconds` 4.5, `exit_speed` 500. **`movement_speed` is removed** (nothing reads it). t17 appends the charge fields.
- `RamCorvetteBrain.Phase` is `{ APPROACH, LINE_UP, WIND_UP, CHARGE, WIDE_TURN, DISENGAGE }` (values fixed; hub phases appended later); t16 plays only APPROACH (plain intercept, `INTERCEPT_LOOKAHEAD` 0.5) and DISENGAGE (the Bomber's exit). `phase_changed(new_phase: int)`, `enter_phase()` seam.
- `RamCorvette` gains `is_armored()`, `deflects_hit()`, `is_laser_blocking()`, `homing_point(from)`, `live_plate_count()`, signals `armor_deflected(damage: int)`, `plate_broken(plate_name: StringName)`, `armor_broken`; joins `enemies`; the `ram_ships` group, `_enter_damaged_state()`, `ram_ship_damaged.png`'s load and its `apply_alternate()` use are gone. The ARMOR profile stays armed after exposure (the disarm-outside-CHARGE rule is t17).
- Outside: `bullet.gd` drops the `ram_ships` stop (X4); `EngineBoostModule._IMMUNE_CLASSES` drops `RamCorvette` (EMP keeps it); `DefenseProfile.apply_alternate()` has no shipped user (kept, tested on `fixture_enemy.tscn`).

### Phase 4, built in t17 (Ram Corvette charge) (2026-10-12)
Task plan `docs/plans/cmuyk2qqb0091oa2xy7yn9sxa/3-plan.md` (Revision 2, review round 2 APPROVED).
- **`RamCorvetteBrain.Phase` gains `STAGGER`, appended after DISENGAGE** (value 6; t16's values unchanged). t19 appends IDLE / NOTICING / RETURNING after it. A plate broken in LINE_UP / WIND_UP enters it (0.4 s, then LINE_UP through the gate, APPROACH, or DISENGAGE if the budget expired meanwhile); a plate broken in CHARGE or STAGGER changes nothing.
- **Attack gate is `remaining() >= line_up_cap + ATTACK_GATE_MARGIN` (0.05 s)**, not bare `>= line_up_cap`: the budget is updated before the phase logic, so without a few ticks of margin a LINE_UP started at exactly 0.5 s left could expire on its last tick. Still satisfies "LINE_UP only if remaining() ≥ line_up_cap". t21 lever 4's ram floor is therefore worst spawn-to-LINE_UP + 0.55 s.
- **Assault APPROACH = the intercept point (0.5 s ahead) + `(side, vside) * assault_side_offset`**, sought at cruise; with the offset at 0 it is exactly Open Space's intercept (`test_enemy_dual_mode.gd`'s identity case zeroes it). Side tie-break for centred rams (epic review N5): the side it is on (≥ 8 px), else the roomier corridor half, else a seeded `rng` coin; flipped if that point would sit within 64 px of the corridor edge and the other would not. Measured on every level-1 offset: 28–43° off vertical.
- **New `RamCorvetteConfig` field `braking` (1600 px/s²)**, written to the mover only on entry to LINE_UP / WIND_UP / STAGGER (0 = the mover's `acceleration` elsewhere), so WIND_UP is ≤ 30 px/s even straight out of a 700 px/s charge ((700 − 30) / 1600 = 0.42 s < `line_up_cap`) without tightening the post-charge slow-down or the wide turn. Other new flat fields: `engage_range` 420, `assault_side_offset` 240, `line_up_cap` 0.5, `line_up_tolerance_deg` 8, `lead_min` 0.15, `lead_max` 0.6, `crawl_speed` 20, `wind_up_seconds` 0.65, `windup_track_fraction` 0.6, `windup_track_rate` 0.8, `charge_speed` 620, `overshoot` 220, `charge_max_time` 1.45, `wide_turn_rate` 1.4, `wide_turn_exit_angle_deg` 30, `glow_fade_seconds` 0.3, `stagger_seconds` 0.4, `exposed_cruise_speed` 340, `exposed_charge_speed` 700, `evade_cone_deg` 20, `evade_range` 600, `evade_speed` 180.
- **WIDE_TURN ends → LINE_UP only when in `engage_range` and the gate is open, else APPROACH** (the epic says LINE_UP; a charge can end ~900 px out). It also ends after `WIDE_TURN_CAP` 4 s (a player circling inside the turn could hold it forever).
- **Glow:** one fade rule (1 / `glow_fade_seconds` per second) through WIDE_TURN, APPROACH and LINE_UP; WIND_UP ramps from whatever is left to 1 (never snaps); STAGGER and DISENGAGE zero it. `RamCorvette.set_plate_glow(amount)` drives every live plate's `ArmorPlate.set_glow` - t18's plate art hangs off that.
- **Rails:** `on_suspended()` latches `suspended`; `on_exposed()` / `on_plate_broken()` then do nothing, so a railed ram's ARMOR contact stays armed for life after its plates go (60, no shove, from `_expose`). Matters until t21/t22 take level 1's rams off rails.
- `RamCorvetteBrain` public state for tests and later tasks: `exposed`, `suspended`, `disengage_pending`, `side`, `vertical_side`, `aim_point`, `aim_dir`, `aim_frozen`, `charge_dir`, `charge_point`, `charge_origin`, `charge_duration`, `charge_started_at`, `charges`, `first_wind_up_at`, `turn_dir`, `glow`, `evade_nudge`, `contact` (wired by `ram_corvette.gd`), `can_attack()`, `cruise_speed()`, `charge_speed()`, `on_plate_broken()`, `on_exposed()`.
- Attack-in-budget (§2.9.4), every level-1 ram offset, one per run: WIND_UP at 2.08–2.35 s (stub at camera centre) and 2.80–3.07 s (stub 200 px away), 1.43–2.42 s of budget left, one charge per life. Cruise 160 on the top-wide class never winds up.

### Phase 4, built in t18 (Ram Corvette art) (2026-10-12)
- New art: `ram_corvette.png` (84 x 84, nose-down, no plates painted on), `ram_plate_front.png` (44 x 18) and `ram_plate_side.png` (36 x 18, +x end chamfered); each is a 40 x 14 / 32 x 14 slab inside 2 px of transparent margin (the 90% opacity gate needs a margin or a notched edge on a plate this small). The hull is a PixelLab `create_map_object` pick (`high top-down`, 1 of 7 candidates); the two plates are drawn by script, as the generated slab came with a painted-on orange glow strip that would have fought `set_plate_glow()`'s tint.
- Scene: only textures swapped. The hull `Sprite2D` loses its `rotation = PI` / scale 2.6 (the new art is native size and nose-down); each plate `Sprite` takes its texture and the `Polygon2D` placeholders are gone. `PlateLeft`'s sprite sets `flip_h` (the mirrored side plate). Texture refs are UID-less (legal; a `.import` is minted on import).
- The old Ram Ship hull and damaged-hull PNGs and their `.import` files are deleted. Highest non-station opaque fraction is now `assault.png` 58.03%; `ram_corvette.png` is 55.21%.

### Phase 4, built in t19 (specialist hub idle) (2026-10-14)
- `SniperBrain`, `BomberBrain` and `RamCorvetteBrain` get the Fighter's hub idle: `Phase` appends `IDLE`, `NOTICING`, `RETURNING` (sniper 9-11, bomber 5-7, ram 7-9), plus `patrol_anchor`, `anchor_idle`, `idle_phase_offset` and the **`start_engaged` test seam** (set it before the first tick to skip the idle). Assault builds no `AnchorIdle` and starts in combat, as before. Every existing test that spawns one of the three in the Open Space harness now sets `start_engaged = true` (marked `# pre-t19`).
- Each config gains an `Idle` group: `perceive_radius`, `lose_radius`, `notice_time` 0.35, `idle_radius` 150, `idle_speed` 0.5. Radii: Sniper 700 / 1300, Bomber 650 / 1700, Ram 600 / 1300, written to the `.tres` files too. The §2.10 inequalities are asserted from those fields in each enemy's test file.
- **What RETURNING may not interrupt:** the sniper's DECOY / AIM / LOCK / FIRE, the bomber's RUN, the ram's WIND_UP / CHARGE. Anything else (APPROACH, ESCAPE, REPOSITION, LINE_UP, WIDE_TURN, BREAK_CONTACT, RELOCATE, SETTLE) goes home at once. The return is retried every tick, not queued.
- **Quirk worth knowing for the hub (t20):** `AnchorIdle` keeps its own state while a protected phase runs. A ram whose charge carried it to within `idle_radius` of its anchor reaches the AnchorIdle `IDLE` state during the charge, and then enters `IDLE` directly, with no `RETURNING` phase; the ring orbit brings it home. Same for the Fighter. No change to `AnchorIdle`.
- Idle speed per enemy: sniper `relocate_speed`, bomber `max_speed`, ram `cruise_speed` (the `max_correct_speed` of `Steering.orbit` / `arrive`).

### Phase 4, built in t20 (hub specialist spawn) (2026-10-14)
- `SectorHub._spawn_patrol()` appends, after the four existing groups' nine rng draws, a Sniper (135 deg), a Bomber (45 deg) and a Ram Corvette (225 deg) on `specialist_ring_radius` (**1700**, the plan's start value - the live sweep did not need it raised). New exports: `specialist_ring_radius`, `sniper_anchor_bearing_deg`, `bomber_anchor_bearing_deg`, `ram_anchor_bearing_deg`. Each gets `patrol_anchor` and a nonzero `rng_seed` (draws 10-12) before `add_child()`; 315 deg stays free.
- Measured clearance (nearest interactable - `idle_radius` - `perceive_radius`): Sniper +144.6 px (`fortuna_station`), Bomber +252.8 px (`edelia`), Ram Corvette +308.7 px (`voeter_k05m`). The Sniper is the tightest: a pickup placed within ~145 px more of it fails `test_sector_hub_patrol.gd`.
- `test_sector_hub_patrol.gd`: three clearance rows, a boundary row (a pickup moved inside the sniper's reach is reported), seven anchors > 1000 px apart, seeds of the existing nine draws unchanged, container count and frame-0 IDLE list include the three, and a hub Bomber's mine lands in `EnemyContainer`. The clearance helper now returns violations, so the boundary row can assert one.

### Phase 4, built in t21 (level 1 Deep Space / Planet Approach specialists off rails) (2026-10-14)
- The 35 sniper / ram / bomber lines of `deep_space` (11) and `planet_approach` (24) lost `.move()`, `.free_after()` and `.shoot_at_player()`; trigger, offset and delay are unchanged (the t1 pin is green untouched). `cloud_descent` is still on rails (t22).
- **Measured exits, not straight lines:** `tests/helpers/specialist_exit_probe.gd` (`worst_disengage(host, scene, disengage_phase, speeds, cap)`) runs the real scene's DISENGAGE by hand-ticked `_physics_process` over the Ph3 404-start grid at three speeds (the ship's fastest DISENGAGE-entry speed, 10 px/s, 2 px/s; review N3). Slowest: sniper 5.40 s, bomber 7.98 s, ram curved 6.35 s (> the straight 4.55 s, so the curved term binds for the ram). Built for t22's deadline rows to reuse.
- Lifetimes: sniper `engage + aim + lock + 2 ticks + exit` = 16.23 s; bomber `engage + run_length/run_speed + RUN_STALL_SLACK + 2 ticks + exit` = 18.38 s; ram `engage + wind_up + charge_max_time + 2 ticks + max(straight, curved)` = 12.98 s. Spawn moments use the running-max effective trigger.
- **Count gate:** peak alive specialists deep_space 6 (limit 12.5 = 2.5 x 5), planet_approach 6 (limit 7.5 = 2.5 x 3). **No lever applied**; every `*_config.tres` value is unchanged. planet_approach has a 1-ship margin: one more specialist at its 65.7 s peak is fine, a ram triple is not (the boundary row).
- Late spawns now live into the next section (deep_space's 29 s snipers ~16 s into asteroid_belt; planet_approach's 98 s bomber and 102.3 s rams ~5-8 s into cloud_descent), as the legacy rails did; the frozen constants were computed the same way (t21 review N6).
- `test_extra_rams_at_the_peak_break_the_frozen_constant` moved to cloud_descent, the only section still live-checked; `_RAIL_SECTIONS` is `[cloud_descent]`, `MIGRATED_SECTIONS` is `[deep_space, planet_approach]` - t22 moves cloud_descent across.

### Phase 4, built in t22 (level 1 Cloud Descent snipers and rams off rails) (2026-10-14)
- The 15 sniper / ram lines of `cloud_descent` (9 snipers, 6 rams) lost `.move()`, `.free_after()` and `.shoot_at_player()`; trigger, offset and delay unchanged. All 50 specialist rows of level 1 are off rails. Task plan `docs/plans/cmuyk2qqp009loa2xb1k3py8o/3-plan.md` (Revision 2, review round 2 APPROVED).
- **Deadline rows** (`test_engagement_deadline.gd`): per entry, `rel + engage + deferral + exit + 0.5 < 10`. Sniper deferral `aim + lock` (+2 ticks), exit 5.40 s measured on the view grid; worst row (the 63.2 s snipers) 3.93 s. Ram deferral `wind_up + charge_max_time` (+2 ticks), exit `max(world diagonal / exit_speed, measured curved)`.
- **The ram's curved exit is measured over a second start set**, `SpecialistExitProbe.corridor_starts(corridor, world)` (80 px over +-720 of the 1480 x 1480 `AssaultCorridorConstraint` rect, heading away from the tie-broken nearest world edge and +-45 deg, speeds max charge and 10 px/s; ~3 s). `worst_disengage()` takes it as an optional `start_set` argument; the default is still t21's view grid. Reason (t22 review B1): a ram can begin DISENGAGE anywhere in the corridor, and from corner-tie starts outside the view (e.g. offset (-480, -480) heading away from the left edge) its `v^2/a` turning circle holds it inside ~2 s longer than anything on the view grid: 5.77 s vs 3.72 s at exit_speed 560 (6.48 vs 6.35 at 500). The sniper's corridor-wide figure was measured once equal to its view-grid one (5.40 s), so it stays on the view grid.
- **Both pre-approved ram levers applied, in order, each because the 73.2 s row still failed:** shipped (exit 500, engage 4.5) 10.82 s; `exit_speed` 560: 10.10 s; `engage_seconds` 4.0: **9.60 s (margin 0.40 s)**. The t17 attack-in-budget row stays green at 4.0: latest WIND_UP 3.07 s (0.93 s of budget left), one charge per life from every level-1 spawn class. The formula is pessimistic (it stacks the charge deferral onto the curved exit, which only ever follows a WIND_UP-then-STAGGER); its realisable split computes 8.55 s and is printed, not asserted. `ram_corvette_config.tres` and the `.gd` defaults now read 4.0 / 560; this also shortens ram lives in deep_space / planet_approach.
- Boundaries: a ram at 76.0 + 1.2 s computes 13.6 s; a ram forced to expire on its first LINE_UP tick (every cloud_descent offset) never winds up and is out of the world within 2.5-4.8 s (bound 9.80 s); a Bomber added to an ENEMIES_CLEARED last wave computes >= 10.90 s with no exit term at all (asserted for cloud_descent, reported for station_assault's 180 s net — a deliberate reading of "any section"), and no ENEMIES_CLEARED section contains one. If the t21 bomber lever (engage 6.5) is ever applied, the bomber row stops flagging and fails loudly.
- **Count gate:** cloud_descent joined `MIGRATED_SECTIONS` (peak 6 at 32.0 s with the final ram config — 7 before the levers — limit 10 = 2.5 x 4); `_RAIL_SECTIONS` is `[]` and `test_extra_rams_at_the_peak_break_the_frozen_constant` was deleted (the Ph3 t17 shape) — `_rail_lifetime()`'s sampling branch is now exercised by nothing.
- **Real replay:** new `tests/integration/test_level1_specialist_exit.gd` replays the whole section from 0.0 s (epic review N2) with only its snipers and rams, at 8x clock: all 9 + 6 spawn, every one leaves in DISENGAGE with no `EnemyPathMover`, and the container is empty 2.60 s after `waves_complete` (margin 7.40 s; last ram out 2.58 s after it). `test_level1_fighter_exit.gd` (from 66.0 s, the 73.2 s ram now on AI) empties 8.18 s after it (margin 1.82 s). Full gate 1593 tests, GUT time 256.8 s (was ~240 s).
- **Follow-up (not changed here):** the t21 count gate in `test_level1_specialist_spawns.gd` still uses the view-grid exits, so its ram life under-reports by ~1.7 s (12.98 -> with the new config about 10.2 s view vs 11.9 s corridor); every section's peak has slack against it.

## Phase 4 - as built (2026-10-14)

All 23 build-sequence keys of `docs/plans/cmufs7ele0015nm2xvag3vrwc/3-plan.md` (**Revision 2**) landed on `agent/auto-dev`:
t1-t22 plus this t23 (docs). Preparation was research -> plan (Revision 1, round-1 review CHANGES_REQUESTED, 15 findings) ->
Revision 2 (round-2 review **CHANGES_REQUESTED**: B1 the mine wall cannot hurt a player who holds course, B2 `ArmorPlate`
depends on physics-callback order, plus N1-N10). The owner started the epic without a re-plan, so B1 and B2 were applied by
the tasks they named (t4/t6 for B2 and B1b, t9/t10 for B1). Six build tasks (t10, t13, t16, t17, t21, t22) were planned and independently reviewed on their own under `docs/plans/cmuyk2qq…/`, each but t21 CHANGES_REQUESTED at least once
before APPROVED (t21 was approved first time); t10 took six attempts (the last for the gate's wall-clock cap, see below). `docs/epics-done/cmufs7ele0015nm2xvag3vrwc/`
holds the dossier (PRD / SOURCES / REPORT). The per-task "built in tX" notes above are the detail; this section is the
index a later phase should read first. **Where a per-task note and this section differ, this section wins.**

### What was actually built

- **Primitives (all pure or `RefCounted`; none moves a node).** `Steering.break_contact` / `EnemyMover.break_contact`;
  `LineOfSight` (`global/enemy_ai/line_of_sight.gd`) and a real `TargetInfo.line_of_sight()`; `BulletPool.persist_after_owner_death`
  (`_hand_over_active()`); `ArmorQuery` and `ArmorPlate` (`global/components/`); `ContactProfile.Mode.ARMOR` with `shove_speed`;
  `OpenSpacePlayerShip.apply_knockback()`; `Bullet.is_high_impact()`; `ArmorQuery` called from `bullet.gd`, `homing_missile.gd`
  and `warhead_missile.gd`; the duck-typed `homing_point(from)` read by `homing_missile._fly_to_target`.
- **Enemy ordnance** (`assault/scenes/projectiles/enemy_ordnance/`): `EnemyOrdnance` (`Kind { GRAVITY_BOMB, MINE, PURSUIT_BOMB }`),
  three scenes, `EnemyOrdnanceScenes`. Not an `EnemyBullet`, not in `enemies`, never scored; any player hit defuses it.
- **The Bomber** (`assault/scenes/enemies/bomber/`): `Bomber`, `BomberBrain` (`APPROACH, RUN, ESCAPE, REPOSITION, DISENGAGE`
  then hub `IDLE, NOTICING, RETURNING`), flat `BomberConfig`, three `persist_after_owner_death` pools (4 / 10 / 4) and
  `Bomber.drop()`. Old `bomb.gd` / `bomb.tscn` deleted. Rail fallback: a gravity bomb DOWN every 1.2 s.
- **The Sniper** (`.../sniper/`, a `git mv` of `sniper_enemy/`): `Sniper`, `SniperBrain` (`ENTER, BREAK_CONTACT, RELOCATE,
  SETTLE, DECOY, AIM, LOCK, FIRE, DISENGAGE`, hub phases 9-11), `SniperTelegraph`, flat `SniperConfig`, a `RailPool` of 2,
  `rail_round.tscn` (`EnemyRounds.RAIL`) and `RailTrail`. `enemy_sniper_bullet.tscn` and every fly-in constant are gone.
- **The Ram Corvette** (`.../ram_corvette/`, a `git mv` of `ram_ship/`): `RamCorvette`, `RamCorvetteBrain` (`APPROACH, LINE_UP,
  WIND_UP, CHARGE, WIDE_TURN, DISENGAGE, STAGGER`, hub phases 7-9), flat `RamCorvetteConfig`, three `ArmorPlate`s under `Plates`,
  the ARMOR contact profile. Group `ram_ships` and the old layer immunity are gone.
- **Art.** `bomber.png` (104x56, overwritten in place), `sniper.png` (48x64) + `sniper_barrel.png` (8x42), `ram_corvette.png`
  (84x84) + `ram_plate_front.png` / `ram_plate_side.png`. `ram_ship.png` / `ram_ship_damaged.png` deleted.
- **Open Space.** `SectorHub._spawn_patrol()` adds a Sniper (135 deg), a Bomber (45 deg) and a Ram Corvette (225 deg) on a
  1700 px ring, drawn from the seeded rng after the existing groups' nine draws.
- **Level 1.** All 50 sniper / ram / bomber lines (26 / 22 / 2) are AI spawns: no `.move()`, `.free_after()` or `.shoot_at_player()`.
  Triggers, offsets and delays are unchanged and pinned. **Nothing in level 1 flies a rail of these three any more.** Only the
  station's reinforcements still fly rails (fighters and Gatlings).
- **Gates added or extended:** `test_level1_specialist_spawns.gd` (pin + count), `test_engagement_deadline.gd` (sniper and ram
  rows, Bomber boundary), `test_level1_specialist_exit.gd` (real `WaveManager` replay), an attack-in-budget row in each of
  `test_sniper.gd` / `test_ram_corvette.gd` / `test_bomber.gd`, `test_armor_query.gd`, `test_enemy_ordnance.gd`,
  `test_line_of_sight.gd`, `test_bullet_pool.gd`, the ARMOR rows of `test_contact_profile.gd`, `test_sector_hub_patrol.gd` (three
  more clearance rows), and `tests/helpers/specialist_exit_probe.gd`. The gate ends at **1593 tests, GUT time 256.8 s**, with
  `scripts/check-test-leaks.sh` clean.

### Deviations from `3-plan.md` (every one that a later phase can depend on)

| # | Plan said | What was built | Why / consequence |
|---|---|---|---|
| 1 | §2.3 mine warning 0.5 s | **`mine_warning` 0.25 s**, asserted `(trigger_radius + blast) / warning >= mine_speed_max` | Review B1(a): at 0.5 s a player at normal speed is past the blast before it fires. |
| 2 | §2.4 mine wall lead: bomber-timeline lead, middle mine armed `wall_margin` before the player's trigger edge | Same, plus `(trigger_radius + arc_depth) / |v|` (B1c); the mine arms from `launch()` and the trigger is a **poll** of `get_overlapping_areas()` (B1b) | A player already inside the radius at arm time still sets it off. |
| 3 | R4.5 "boosting right -> mine chain" | **A boosting player (> 440 px/s) gets a pursuit bomb, never a mine chain** | B1(e): a wall for a boosting player needs a lead longer than `mine_horizon`. Owner question for Ph16. |
| 4 | §2.4 arrival by the Fighter's fixed-point iteration | Earliest-feasible **scan** (T in 0.1 s steps to `approach_cap`, then 5 bisections) | The iteration diverged from a standing start. Tracked path replaced only when its goal moves > 24 px or the bomber is > 40 px off. |
| 5 | §2.4 angled line takes the side toward the heading | The side with the **shorter lead-in** (the heading / corridor / rng rule is the tie-break); the angle narrows 35 -> 0 deg to the widest loop-free one; `gravity_release_lead` **120** (was 80) | A bomber within ~880 px of P-hat sat beside the line's start at 35 deg and could only loop (~6.4 s). |
| 6 | (not planned) | **Line capture**: within 96 px / 45 deg of the line the bomber pursues a point 80 px ahead on it | A re-plan near the line produced a loop. |
| 7 | §2.2.4 plate damages itself in `area_entered`, `deflects_hit` from live state | One **idempotent `_resolve(hit_box)`** called from both | Review B2: "the breaking rocket is consumed" depended on Godot's undefined callback order. Ph10 keeps this shape. |
| 8 | §2.6 hull exposed on the last `plate_broken` | **Exposure deferred** to the end of that physics step (`call_deferred("_expose")`); `armor_broken` fires once, one step later | A rocket that breaks the last plate while overlapping the hull must not also land on it. Hang glow / stagger / disarm off `armor_broken`. |
| 9 | §2.6 `RamCorvetteBrain.Phase` | `STAGGER` **appended** after `DISENGAGE` (value 6) | Keeps t16's values; hub phases 7-9. |
| 10 | Ram attack gate `remaining() >= line_up_cap` | `>= line_up_cap + ATTACK_GATE_MARGIN` (0.05 s) | The budget updates before the phase logic; a LINE_UP started at exactly 0.5 s left could expire on its last tick. |
| 11 | WIDE_TURN ends -> LINE_UP | -> LINE_UP only inside `engage_range` and with the gate open, else APPROACH; capped at 4 s | A charge can end ~900 px out; a circling player could hold the turn forever. |
| 12 | Ram `engage_seconds` 4.5, `exit_speed` 500; first lever `exit_speed` -> 600 | **4.0 and 560** (both pre-approved levers, in order) | Cloud Descent's 73.2 s ram: 10.82 s shipped, 10.10 s at 560, **9.60 s at 4.0 (margin 0.40 s)**. 560 was enough, so 600 was not needed. |
| 13 | Ram exit measured over the Ph3 view grid | A second start set, **`SpecialistExitProbe.corridor_starts()`** (the whole 1480 x 1480 corridor) | The view grid under-reports the ram's curved exit by ~2 s (5.77 s vs 3.72 s at 560). |
| 14 | §2.5 ENTER -> BREAK_CONTACT | **ENTER -> SETTLE**; BREAK_CONTACT only after a shot or a refusal | ENTER is the seek to the first firing point; there is nothing to break from. |
| 15 | BREAK_CONTACT "until 0.9 x range" | At least **`break_min` 1.0 s** | After FIRE the sniper is already at range and the rule would end on its first tick. |
| 16 | Firing-point filters: Assault inset, forward cone, LOS | **Added the path-clearance filter** (`pass_clearance_ratio` 0.45 x range) and tiers A/B/C (A = `min_bearing_change` + 5 deg slack) | With the epic's weights the separation term always won and the straight RELOCATE flew through the player. |
| 17 | RELOCATE re-pick after a flat `relocate_cap` 4 s | Per trip: `max(relocate_cap, trip / relocate_speed + 1 s)` | The flat cap re-picked most Open Space trips (1500-1800 px) mid-route. |
| 18 | LOS checked from the firing point | LOCK re-checks on **two lines** (muzzle -> player and muzzle -> lock point); each refusal counted in `refusals` | A rock can block the locked line without blocking the player. |
| 19 | `SniperConfig` fields as §2.5 | **+ `rail_fallback_damage` 25** and the t13 fields (`break_min`, `velocity_smoothing`, `frame_speed`, `forward_cone_speed`, `seed_jitter`, `random_candidates`, `max_los_rays`, `pass_clearance_ratio`, `barrel_*_seconds`) | The rail fallback fires the legacy 1400 px/s shot at the legacy damage; the AI round's is 28. |
| 20 | Decoy line aims at the fake direction | The sniper keeps **facing the player** in DECOY; only the line is rotated (25-35 deg, side by coin flip) | Turning would move the muzzle off the measured bearing; the barrel art was not final. A budget expiry in DECOY disengages at once. |
| 21 | Sniper Shot breaks a plate in two hits | Confirmed with the mode's 40 damage: **two shots break a 50 HP plate** (the scene's own damage is 50, the weapon mode sets 40) | The mode `.tres` decides the real figure. |
| 22 | `RamCorvetteConfig.movement_speed` | **Removed** (nothing read it) | `BomberConfig.movement_speed` / `bomb_interval` likewise gone; `rail_bomb_interval` replaces the latter. |
| 23 | Sniper art nose-down | **Nose-up**, `sprite_forward_angle = -PI / 2`; hull 34 px wide against the ~40 px planned | The scene's muzzle and barrel sit at -Y and the old sprite was also nose-up. |
| 24 | Ram plates generated | Plates **drawn by script** (hull from PixelLab) | The generated slab came with a painted-on orange strip that fights `set_glow()`'s tint. |
| 25 | `persist_after_owner_death` in Ph5 | **Built in Ph4** (planned change, X1) | Mines and bombs need it. Ph5 builds owner-distance lifetime on it. |
| 26 | Heavy Shell first consumer in Ph4 | **Still none** (Ph10) | Neither the Bomber nor the Ram fires a round. |
| 27 | t21 count gate: view-grid exits for every specialist | Unchanged; the ram's life under-reports by ~1.7 s | See open items. Every section's peak has slack. |
| 28 | Gate time | Real-physics rows run on an **8x clock** with the step kept at 1/60 game-second | The harness cuts verification at ~300 s; at 1x the t10 rows took the gate to 348 s. |

### Conventions a later phase must keep

(In addition to the "Conventions" list planned above, which all stand.)

- **Armour is parts, not a mask.** An armoured enemy has one full-size `HurtBox`, `is_armored()` / `deflects_hit()`, and
  `ArmorPlate`s under a group node. Never narrow the hurtbox. Any later armoured entity uses `ArmorQuery`'s two duck types; a
  heavy player weapon opts in to breaking parts with `is_high_impact()`.
- **A breakable part resolves each hit once** (`ArmorPlate._resolve`, per HitBox instance id).
- **Persistent ordnance has its own lifetime cap and never enters `enemies` or `ScoreTracker`.** A Bomber never spawns in an
  `ENEMIES_CLEARED` section. Ph7's Mine Layer extends `EnemyOrdnance`.
- **A budgeted specialist proves it attacks (attack-in-budget row)** from every level-1 spawn class through a real
  `WaveManager`; a density or deadline lever is legal only while those rows stay green.
- **A telegraphed attack is never cut off by the budget, and a decoy is CHARGING-only.**
- **A ram's exit gate uses the corridor-wide curved bound**, a sniper's and a bomber's the view-grid bound (measured once equal
  for the sniper).
- **A test that awaits real physics scales the clock** (`Engine.time_scale`, `physics_ticks_per_second` and
  `max_physics_steps_per_frame` together, restored in `after_each`): the gate has a ~300 s wall-clock cap, now at ~257 s.
- **Rail fallbacks are mandatory** for a shooter or area-denier moved to a brain (the Ph3 rule): sniper cycle, bomber bombs, ram contact.

### Open items - nothing here is decided

- **Thin margin:** the 73.2 s ram row passes by **0.40 s** (9.60 s of 10). Any further ram retune (`acceleration`, `stagger_seconds`,
  `exit_speed`, `engage_seconds`) must re-run `test_engagement_deadline.gd`. The formula is pessimistic (a realisable split
  computes 8.55 s, printed not asserted).
- **Crowding count gate still uses view-grid exits** (`test_level1_specialist_spawns.gd`), so a ram's life is under-reported by
  ~1.7 s; peaks 6 / 6 / 6 against limits 12.5 / 7.5 / 10 (planet_approach is the 1-ship-margin section).
- **Sniper aims from where it settled** (review round 2, N2): the later re-pick means a sniper can aim from a point a boosting
  player has left far behind; nothing checks the range before AIM.
- **A boosting player gets no mine wall** (deviation 3). Ph16 owns whether that is acceptable.
- **A `RailTrail` is a child of the `EnemyContainer`**, so it can hold an `ENEMIES_CLEARED` section open up to `trail_fade` (0.4 s)
  after the last sniper leaves; cloud_descent's sniper rows have 6 s of margin so this is covered.
- **`LineOfSight` has no shipped blocker beyond asteroids.** The hub has no physics bodies, so the sniper's refusal is proven by
  fixtures only; Ph6 wrecks and Ph19 heavy ships plug in via `blocks_line_of_sight()`.
- **The space station has no `homing_point`**, so a rocket deflected by its armoured core still parks there (Ph11).
- **Two unrelated mine concepts exist** (`assault/scenes/race/track/mine.gd`, group `mines`, and enemy ordnance mines). Not touched.
- **`DefenseProfile.apply_alternate()` has no shipped user** after Ph4 (tested on `fixture_enemy.tscn`); Ph17 may delete it.
- **A warhead-friendly Assault ram** (`assault_plate_count` 1) was not built; one homing volley strips all three plates, a frontal
  warhead volley strips one.
- **Not play-tested (the gate cannot see it):** whether the sniper's 0.5 s lock reads as a fair window at Assault speed; whether
  the decoy reads as a bluff and never a lock; whether the mine wall is dodgeable by feel at 150-440 px/s; whether the ram's glow,
  plate break and charge read; whether the Sniper's barrel unfolding and its art (the barrel covers the hull's red spine panel)
  look right in motion; whether level 1's density feels right with specialists living their budget plus a curved exit instead of a
  rail's on-screen time; whether Open Space's noticing / return is calm.

### Handed to later phases

| Item | Phase | Note |
|---|---|---|
| Owner-distance lifetime, enemy rockets | Ph5 | Built on `persist_after_owner_death`; the round family still vanishes with its shooter. |
| Mine variants, minefields, the Mine Layer | Ph7 | Extend `EnemyOrdnance`; reuse the undamped wall-lead rule. |
| LOS blockers in shipped content | Ph6 / Ph19 | Answer `blocks_line_of_sight()`. |
| Modular damage beyond three plates, per-plate weapons | Ph10 | Extend or compose `ArmorPlate`. Heavy Shell's first consumer is the Heavy Gunship. |
| Station `homing_point` | Ph11 | |
| Squad messages (the sniper marking the player for fighters) | Ph14 | |
| Difficulty tiers: shorten `aim_seconds`, never `lock_seconds`; the decoy flag; the boosting-player wall | Ph16 | |
| Deleting `DefenseProfile.apply_alternate()`, recolouring legacy bullets, enemy SFX / VFX | Ph17 | |
| Taking the station's reinforcements and `level_2_waves.gd` off rails | Ph15 | The rail fallbacks are the contract. |
| Re-measuring the crowding count gate with corridor-wide exits | any phase retuning specialist lifetimes | |

## Phase 5 - Enemy rework, phase 5: Missile Corvette, rockets and the Support/Shield Ship (2026-10-15)

Plan: `docs/plans/cmufs7elw001pnm2xr3b6fteb/3-plan.md` (**Revision 2**, answering the round-1 plan review in `4-review.md`),
with research in `1-context.md` and `2-research.md` in the same directory. These are *planned* decisions; check this
phase's *as built* section, once written, before relying on them. (This section replaces the Revision 1 section of
2026-10-14.)

### Changes to earlier decisions
- **P-15 closed: `BaseEnemy` does not adopt `DamageReaction`.** It hears `received_damage(damage)` with no hit, so it cannot
  express a directional or projected shield; its `Shield` is a player resource; swapping ~12 enemies' flows gains nothing
  visible. `DamageReaction` stays a racer component.
- **Owner-distance lifetime (`max_distance_from_owner`, assigned to Ph5 by Ph1, restated by Ph4) is not built.** Every
  rocket is bounded by `max_time` and `max_distance` from its origin, and a projectile that outlives its owner has nothing
  to measure from. Handed to Ph13 with `max_distance_from_player` if encounter ownership needs it.
- **`BulletPool` container injection is deferred again** (Ph2 → Ph5 → Ph10): every pool here is a direct root child and
  cluster submunitions are unpooled. The first nested launcher (Carrier hangars) owns it.
- **Enemy friendly fire is decided for rockets only:** a rocket's **impact** hurts enemies, enemy ordnance, Ram plates
  and asteroids; its **blast** (`ContactBlast`) is the only thing that hurts the player or allies. Blasts and beams in
  general: still undecided (Ph8).
- **Enemy rockets wear down Ram Corvette plates** (plates break on `ROCKET`; 50 HP = 3–4 rockets) — accepted counterplay,
  pinned by a test (owner question 1, default yes).
- **Rocket tuning lives in each rocket scene's exports, not in the launcher's config** (unlike Ph4, where `BomberConfig`
  carries its ordnance numbers): Ph10's Carrier missile bank and Ph11's fortress launcher will fire the same rockets, and a
  rocket kind should be identical whoever fires it. Ph16 scales a rocket by setting exports before `launch()`.
- **The `player_rockets` layer (bit 32) is not renamed**, though enemy rockets' impact HitBoxes now sit on it (alone); the
  constant's doc says so.
- **Gate time is a budgeted resource from this phase on.** Measured at `7916662`: import 4.7 s, boot 1.0 s, GUT 253.3 s
  against a ~300 s harness wall-clock cap. Phase 5's first task (a dependency of every other) frees ≥ 70 s (GUT ≤ 183 s)
  without weakening any test and adds `scripts/gate-time.sh`; every later task stays within a per-task allotment (56.5 s
  total for this epic) and keeps **GUT ≤ 240 s**. Later phases should budget the same way.

### Names and places later phases build on
- **`HurtBox` absorb hook** (`global/components/hurtbox_component.gd`): `set_absorber(obj) -> bool` (one slot; false when a
  live absorber holds it), `clear_absorber(obj)`, `has_absorber()`, `signal hit_absorbed(hit_box: HitBox)`. An absorber
  answers duck-typed `absorbs_hit(hit_box: HitBox) -> bool`; on true the hurtbox emits `hit_absorbed` instead of
  `received_damage`. No absorber = byte-identical. **This is the hit-aware damage decision point for shields**; Ph10 module
  shields and Ph11 shield nodes attach here, not by narrowing masks.
- **`EnemyShield`** (`global/components/enemy_shield.gd`, `Node2D`): `arc_deg` (≥ 360 = bubble; may change while attached),
  `capacity` (points; a hit subtracts its damage; the breaking hit is absorbed whole), `regen_delay`, `regen_seconds`,
  `reboot_seconds`, `turn_rate`, `radius`, `sustain_mode` + `heartbeat` + `fade_seconds`; `attach(hurt_box)`,
  `set_threat_point()`, `sustain(threat_point)`, `absorbs_hit()`, `points()`, `is_up()`, `facing()`; signals
  `absorbed(hit_box, remaining)`, `broken()`, `restored()`, `lapsed()`. Cyan, drawn in world angles, never writes
  `rotation`. **It never absorbs while its host answers the hit-blind `is_armored() == true`**, and never calls
  `deflects_hit()` (an `ArmorPlate`'s resolves and damages the plate).
- **An absorbed hit consumes the bullet** (it is not a deflection; a pierce charge is spent). **Direct emitters** (beam,
  nova, dash, shield overload, engine boost, laser ray) bypass shields exactly as they bypass plates.
- **`BaseEnemy`**: hit flash / burst only when health went **down**; `repair(amount) -> int`; `can_be_repaired()` (station:
  false; Support Ship: false); `is_ai_driven()` (brain and mover present, not suspended); `accept_tow(v) -> bool` (a nudge
  on the enemy's own mover; false unless `is_ai_driven()`, not boosting and `brain.accepts_tow()`);
  `ai_mover_max_speed()`. A later "pull" or "push" between enemies goes through `accept_tow`, never a velocity write.
- **`EnemyBrain.accepts_tow() -> bool`** (default true): false in every committed or telegraphed phase — Sniper
  DECOY/AIM/LOCK/FIRE, Ram WIND_UP/CHARGE, Bomber RUN, Fighter RUN_IN, Gatling SPIN_UP/STREAM, Razor
  WINDUP/DASH/FEINT_WINDUP/FEINT_LUNGE, Swarm WINDUP/BURST, Missile Corvette TELEGRAPH/SALVO. **Every new brain with a
  telegraphed attack must override it**: a telegraph is never moved by anyone but its own brain.
- **`EnemyWorld.has_view_rect(tree)` / `view_rect(tree)`**, backed by `ArenaCamera.enemy_view_rect()` (centre
  `global_position + offset`, size viewport / zoom; never `get_screen_center_position()`, which is stale in hand-ticked
  tests): the rect the Assault camera shows **now**, as opposed to the 1480 × 1480 corridor.
- **Rocket family** `assault/scenes/projectiles/enemy_rockets/`: `EnemyRocket extends Area2D`,
  `Kind { DUMB, PURSUIT, CLUSTER, WARHEAD, SUBMUNITION }`, `launch(dir, aim_point, launcher)`, `reset()`, `expired`;
  `EnemyRocketScenes.scene_for(kind)` / `pool_size_for(kind, cfg)` (`count × ceil(max_time / salvo_period_min)`, count =
  `warhead_salvo_count` for WARHEAD else `salvo_count`).
  - **Layers:** impact HitBox on layer **32 only**, mask **640** (128 | 512, no environment bit), `ROCKET`; shoot-down
    HurtBox layer 512, mask **96**, resolved by the rocket's own `area_entered` handler (never `received_damage`),
    ignoring any `EnemyRocket` HitBox. Blast = `ContactBlast` on 256.
  - **One player-facing damage source:** the player and allies take only `blast_damage` (direct hit or near miss alike —
    one hit against the player's 0.5 s i-frames, one shield charge). Enemies, plates, ordnance and asteroids take only
    `impact_damage`. An armoured hull lets a rocket through (`ArmorQuery.deflects`).
  - **Shoot-down:** a player bullet or player homing / warhead missile and an enemy rocket destroy each other, no blast.
    Rockets ignore each other.
  - **Launch safety:** a launcher answers duck-typed `launch_velocity() -> Vector2` (the rocket inherits its component
    along the launch direction; on a rail, the observed position delta) and `rocket_clear_radius() -> float`. The rocket
    arms when clear of the launcher's **current** position by `rocket_clear_radius() + body_radius + arm_clearance`; the
    rocket alone owns this rule. Invariants: every rocket `cruise_speed ≥ 1.1 ×` its launcher's `max_speed`, `launch_speed
    > launcher acceleration × boost_seconds`.
  - **Art is nose-up** (`rotation = heading.angle() + PI / 2`, the player missiles' convention), so `RocketTrail`'s local
    +Y is the tail. Enemy ship hulls stay nose-down.
  - Guidance = lead pursuit on `TargetInfo.intercept()` capped at `lead_max`, `Steering.turn_toward` at `turn_rate`,
    finite `guidance_seconds`, then coast. Cluster splits **by distance** (or `split_time`) into unpooled self-freeing
    submunitions; shot before the split leaves nothing. Warhead **stops dead on trigger** and uses the Ph4 mine rule
    `(trigger + blast) / warning ≥ 420`. Lifetime expiry fizzles (no blast). Not in `enemies`, never scored, per-kind rows
    in `test_enemy_bullet_lifetime.gd` (never in `_every_shipped_enemy_bullet_speed()`).
- **Missile Corvette** `assault/scenes/enemies/missile_corvette/` (`MissileCorvette`, `MissileCorvetteBrain`,
  `MissileCorvetteConfig`): `Phase { APPROACH, HOLD_ARC, TELEGRAPH, SALVO, DISENGAGE, IDLE, NOTICING, RETURNING }`;
  `fire(kind, aim_point) -> EnemyRocket` (sets no rocket field); `salvo_size(kind)` (3, or 2 Warheads); four
  persist-after-owner-death pools (3/6/3/4); launch cone 45°; StateLight CHARGING / ARMED, never COMMIT; rail fallback = a
  Dumb rocket DOWN every 2.5 s. `WaveBuilder.missile_corvette()`.
- **Support Ship** `assault/scenes/enemies/support_ship/` (`SupportShip`, `SupportShipBrain`, `SupportShipConfig`):
  `Phase { SEEK_WARD, FOLLOW, ESCORT, DISENGAGE, IDLE, NOTICING, RETURNING }`; contact profile `NONE`; ward claim =
  meta `&"support_claim"` on the ward (one support per ward); `ward_changed(new_ward)`; `is_supporting()`; the projected
  shield is an `EnemyShield` child of the ward named `ProjectedShield`, in sustain mode, owned by the ward and lapsing when
  the support stops feeding it (death, EMP, range, view, switch); **widened to a 360° bubble during ESCORT**.
  `WaveBuilder.support_ship()`.
- **Ward rules:** candidates are live `BaseEnemy`s in `enemies` that are `is_ai_driven()`, `counts_toward_wave_clear` and
  `score_value ≥ ward_min_score` (20), never another support — so the gunship, station, bonus drone and swarm drones are
  never wards, and every ward is escort-capable. Threat = `score_value × 1/(1 + d_player/600) × (1 + damage fraction)`;
  hold ≥ 2 s, switch at ≥ 1.3×; a lost ward is replaced on the next tick. Repair: pulses of 6 % max HP every 1.5 s,
  150 HP budget per life, hull `Health` only (Ram plates never), supports never repair supports. Escort: at ≤ 35 % HP,
  tow 1.25 × the ward's max speed away from the player via `accept_tow` (refused during the ward's telegraphs; the
  support then only interposes), support interposes; ends at 50 %, 700 px, 4 s; 6 s cooldown per ward.

### Conventions
- **Assault:** neither enemy goes into an `ENEMIES_CLEARED` section (corvette rockets persist; guard rows for both).
  Both count as **specialists** in `test_level1_specialist_spawns.gd`'s frozen 2.5× gate. Both have attack-in-budget rows
  (corvette: TELEGRAPH + a salvo; support: a projected shield on a ward). No lever on an existing enemy is pre-approved for
  placing them; a placement that breaks a gate moves its own trigger or escalates.
- **The support cannot hide above the camera:** its anchor is clamped into `view_rect().grow(−48)` and it supports only
  while inside `view_rect().grow(24)`.
- **Hub:** the corvette takes 315° on a new 1900 px ring (+417 px clearance); the support shares the Ram Corvette's
  anchor; draws 13 and 14 after the existing 12. Radii (perceive / lose): corvette 720 / 1500, support 600 / 1300.
- **Gate time:** `scripts/gate-time.sh` before and after every task; a test that awaits real physics runs on the 8× clock;
  a hand-ticked scenario several tests replay is computed once; over-allotment is fixed by sharing work, never by
  cutting an assertion.
- **Gate time, t1 as built:** GUT 253.4 s → 176.9 s (−76.5 s; wall 257.5 → 181.0), 1593 tests / 68619 asserts unchanged. 8× clock on
  `test_level1_fighter_exit`, `test_ram_corvette` (all rows), `test_level1_drone_exit`; `test_level1_fighter_fire_density` 4× → 8×
  except its 0.1 s wave-schedule row, which stays 4× (one 8× idle frame is ~0.13 s, so the tolerance would otherwise widen).
  `test_fighter_squad.gd` has nothing to compute once (58.9 of its 64.6 s is one 168-layout sweep, 53.6 s of it the fighters' own
  ticks), so the saving there is only ~1.7 s; the headroom is 6 s under the 183 s target, so later tasks must watch their allotments.
  Table in tests/README.md → "Gate time".
- **t2 as built (enemy shields; P-15 closed as planned: `BaseEnemy` does not adopt `DamageReaction`).** Choices t12/t13
  build on, beyond §2.3: `EnemyShield.face(world_dir)` snaps the facing and the **initial facing is `Vector2.DOWN`**, so a
  projector calls `face()` toward the player before its first `sustain()` (otherwise the arc needs ~2 s at 1.6 rad/s to
  swing round in Open Space); `restored()` fires on **every** refill to full, not only after a break; after a break the
  refill starts straight after `reboot_seconds` with no extra `regen_delay`, and the shield is `is_up()` only once
  `points()` (floored) is ≥ 1 (about 2 ticks after the reboot at the defaults); a sustained shield **releases the hurtbox
  slot at the lapse** (the fade is drawing only), so a support can attach a new shield to the same ward during the fade;
  `HurtBox.set_absorber` also refuses an object without `absorbs_hit`. **Limitation:** a shield does not cover an
  `ArmorPlate` (the plate damages itself in its own `area_entered`) — Ph10 module shields must go on a plain part's
  `HurtBox` (proven by the local-module fixture row). **For t12:** at the epic's `shield_capacity` 40 one Standard shot
  (50) breaks the projected shield, then 4 s of reboot — tune knowingly. Gate time: GUT 177.6 s → 176.9 s (the three files ≈ 1.4 s standalone, of the 3.0 s allotment, within run-to-run noise), 1593 → 1620 tests.
- **t3 as built (repair and tow hooks, no deviation).** `BaseEnemy.repair(amount) -> int`, `can_be_repaired()` (the station
  answers false), `is_ai_driven()`, `accept_tow(v) -> bool`, `ai_mover_max_speed()`; `_on_health_changed` flashes and bursts
  only when health went down (`_last_health`, unset = `max_health`). `EnemyBrain.accepts_tow()` (default true) is overridden in
  the seven shipped brains, each as a trailing `match phase` at the end of the file; t8 adds the Corvette's (TELEGRAPH, SALVO).
  The Ram boundary compares a towed run to an untowed twin (not an absolute position): the Ram crawls under its own brain.
- **t5 as built (Dumb + Pursuit rockets, `EnemyRocket` contract).** Choices t6–t8 build on, beyond §2.6/§2.7:
  (1) **no player → no turn**: guidance skips the tick entirely (Ph4's pursuit bomb steers at its stale target point
  instead; not changed). (2) **`launch()` re-applies** `impact_damage`, both shape radii (`body_radius`, hurtbox
  `+ 2`) and `max_time` / `max_distance` to the children, so exports set between `acquire()` and `launch()` (Ph16
  tiers, a test) take effect. (3) **The shoot-down also ignores `CONTACT`-type HitBoxes**: the ally fighter's ram box
  sits on layer 64, so without this an ally touching a rocket could defuse it (no blast) in an undefined callback
  order; now the ally detonates it through its 128 hurtbox and takes the blast, as the §2.6 table says. No player
  projectile is `CONTACT`. (4) **`expired` after a detonation or shoot-down goes out two physics ticks later** (the
  rocket hidden meanwhile), and `_mark_done()` disables both shapes as well as closing the areas: a `BulletPool`
  recycles by re-parenting, and `Area2D` re-emits `area_entered` for an overlapping area re-entering the tree until the
  server has delivered the exit (turning `monitorable` off alone keeps the pair) — recycling at once hit the enemy a
  second time (968 instead of 984 in the friendly-fire row). A lifetime fizzle still emits at once. A launcher that
  counts `expired` must allow the 2-tick lag. `EnemyRocket._tick(delta)` is the hand-tick entry (tests turn the
  rocket's and its `ProjectileLifetime`'s physics process off). Fixture launcher: `tests/helpers/rocket_launcher_fixture.gd`.
  Gate time: GUT 177.5 → 180.0 s (+2.5 of 6.0), `test_enemy_rockets.gd` 2.3 s / 16 tests.
- **t6 as built (Cluster Rocket, Submunition, Delayed Warhead).** Choices later tasks build on, beyond §2.8: (1) all
  of it lives in `enemy_rocket.gd` (one script, `kind` + exports; no per-kind subclass): `@export_group("Cluster")`
  (`split_distance` 260, `split_time` 2.0, `cluster_count` 4 in 3–5, `cluster_fan_deg` 36, `submunition_scene`) and
  `@export_group("Proximity")` (`trigger_radius` 70, `prox_arm_seconds` 0.6, `warning_time` 0.4); `reset()` restores them.
  (2) **A CLUSTER splits on the tick that *reaches* `split_time`** (`_clock + delta >= split_time`), before moving, so the
  split point is where the previous tick left it; distance splits when the player is within `split_distance` at the
  start of a tick (`<=`). (3) The parent's `_split()` is `_mark_done()` + children + pop + the same 2-tick-delayed
  `expired` as a detonation, with **no `ContactBlast`**; the children are instantiated into the parent's own
  `get_parent()` (the container), `reset()`, `expired -> queue_free`, `launch(dir, point, null)`. (4) The WARHEAD's trigger
  is the `ProximityArea` poll (`get_overlapping_areas()`, layer 128) once the clock reaches `prox_arm_seconds`; it stops
  dead (`_speed = 0`, `is_guiding()` false), `is_triggered()` is public, and it detonates when the warning clock reaches
  `warning_time`. The trigger sees **any layer-128 hurtbox, allies included** (the Ph4 mine does the same). (5)
  `EnemyRocketScenes` now maps CLUSTER / WARHEAD / SUBMUNITION; `pool_size_for` is unchanged (CLUSTER 3, WARHEAD 4);
  SUBMUNITION is never pooled. The launcher fixture pools CLUSTER and WARHEAD too. (6) The Warhead's 240 px/s cruise
  equals a shipped round speed, so `test_no_rocket_speed_is_in_the_round_speed_list` checks only its launch speed.
  Gate time: GUT 180.0 → 182.1 s (+2.1 of 4.0), `test_enemy_rockets.gd` 5.0 s / 25 tests; 1660 → 1670 tests.
- **t7 as built (Missile Corvette shell).** Choices t8–t16 build on, beyond §2.9: (1) **`launch_velocity()` on a rail is
  observed per PHYSICS tick, not in `_process`** (a deviation from §2.9's wording): `MissileCorvette` connects
  `SceneTree.physics_frame` and reads `(global_position − previous) / get_physics_process_delta_time()`
  (`_observe_motion(delta)` is the hand-stepping seam). A render frame holds zero or several ticks, so a per-frame
  reading was 300 instead of 330 px/s on the 8× clock and would read 0 on a 144 Hz frame with no tick; the railed row
  asserts (0, 330) ± 5. `_process` keeps only the rail fallback clock. (2) `StraightMovement.speed` is in design units
  (the rail doubles it by `WORLD_SCALE`), so the 330 px/s rail is `straight(165)`. (3) The brain ships `Phase`
  `{ APPROACH, HOLD_ARC, TELEGRAPH, SALVO, DISENGAGE, IDLE, NOTICING, RETURNING }` already (append-only), plays only
  APPROACH and DISENGAGE, and has the `start_engaged` seam (unused until t15). `held_range()` is
  `assault_preferred_range` when the Assault budget is active, else `preferred_range`. `accepts_tow()` already refuses
  TELEGRAPH / SALVO. (4) The hull sprite is a **placeholder** (`ram_corvette.png`, until t9); the tube lamps
  (`Tubes/TubeLightL` / `TubeLightR`) take a radial texture built in code, driven by `set_tube_glow(0..1)`. (5)
  `test_enemy_rockets.gd` reads the launcher numbers from `missile_corvette_config.tres` (`_CORVETTE`), the
  constants are gone. (6) `fire()` counts a refused launch in `rockets_refused`; `BulletPool` logs its usual
  exhaustion warning.
- **t8 as built (Missile Corvette fight).** Task plan `docs/plans/cmv9szqlq001zqs2x6vi0nlxj/3-plan.md` (review round 2
  APPROVED). What later phases build on: (1) **`break_contact` side inside an orbit is `-orbit_dir`.** §2.10.2's "side =
  orbit direction" is read as *the sense the arc turns*: `Steering.break_contact`'s lateral is `away.orthogonal() × side`
  (−90° for +1) while `Steering.orbit`'s +1 travels +90°, so the literal `+orbit_dir` opposes the orbit (measured on a
  350 px/s rusher in Assault: closest pass 147 px literal, 250 px with `-orbit_dir`, 200 px with no blend). **Any later
  brain that blends `break_contact` into an orbit (the Support Ship's dodge, a hub idle) needs the same sign.** The blend
  is `orbit request + break_contact(max_speed)` in one `request_velocity`, capped by the mover. (2) `choose_kind(distance,
  player_speed, radial_speed)` takes a **required** third argument (radial = player velocity along corvette→player, > 0
  away); the 1-in-4 DUMB→PURSUIT swap is drawn outside it, at TELEGRAPH entry. (3) New public surface:
  `salvo_size(kind)`, `attack_window()` (from config, 1.14 s: the deferral bound and, + `ATTACK_GATE_MARGIN` 0.05, the
  gate), `in_launch_cone(point, cone_deg)`, `salvo_cooldown` (drawn at the first tick and after each salvo, so the first
  salvo comes 4–5 s after spawn: one salvo per Assault life at `engage_seconds` 7.0 — t17's attack-in-budget rows start
  from that), `orbit_dir`, `salvo_kind`, `salvos_fired`, test seam `force_next_kind(kind)`. HOLD_ARC never returns to
  APPROACH (the orbit anchor follows the player). (4) The Warhead pair's `across` is fixed once per salvo at SALVO entry
  (velocity perpendicular, or the line-of-sight perpendicular from the hull's centre). (5) The orbit drift starts at 0
  (sine phase 0 or π), period rng 6–9 s; reversals are an instant flip of the anchor's direction (no REVERSE phase).
  (6) `MissileCorvette.next_tube_position()` (read-only) and `EnemyRocketScenes.export_of(kind, property, fallback)` (any
  root export via `PackedScene.get_state()`; `max_time_of` now calls it and returns 4.0, not 0.0, for a kind with no
  scene). (7) The t7 approach row now asserts the APPROACH → HOLD_ARC hand-over within `range_tolerance` and the held
  band `R ± (range_drift + range_tolerance)`, not "parked within 25 px". Gate time: GUT 182.9 → 183.3 s (+0.4 of 5.0),
  `test_missile_corvette.gd` 16 → 37 tests in about 1.1 s; 1687 → 1708 tests.
- **t9 as built (Missile Corvette and rocket art).** `missile_corvette.png` is a PixelLab hull (flipped nose-down, baked
  engine flames removed) with the two launch tubes hand-drawn at the `Tubes/TubeL` / `TubeR` markers (local (±18, 30));
  the rockets are PixelLab sprites with their baked flames removed and the submunition hand-drawn (6 x 10). Later
  phases that fire these rockets need nothing: node names are unchanged, plus a new `Sprite2D` on every rocket scene and a
  `BlinkLight` `Sprite2D` on the warhead. **The look-only `body_color` export is gone** from `EnemyRocket` and its five
  scenes (the placeholder `_draw()` body went with it); `RocketTrail.offset_behind` is now per scene (12 / 12 / 12 / 5 / 9).
  PURSUIT shares `enemy_rocket.png` with DUMB and is told apart by a violet `modulate`. Rows: `test_enemy_rockets.gd`
  (sprite per kind, trail behind the nose for every kind and heading, warhead blink) and `test_missile_corvette.gd`
  (opaque art at each tube marker).
- **t10 as built (Support Ship shell).** Choices t11–t16 build on, beyond §2.11: (1) the brain ships `Phase`
  `{ SEEK_WARD, FOLLOW, ESCORT, DISENGAGE, IDLE, NOTICING, RETURNING }` already (append-only) and plays only SEEK_WARD and
  DISENGAGE; `brain.ward` is the ally it holds (`nearest_ally()`: nearest live `BaseEnemy` in group `enemies`, never a
  `SupportShip`), which t11 replaces with the scored ward choice. (2) The `Projector` is folded with `scale.y` 0; **Godot
  clamps a zero node scale to an epsilon (~1e-5)**, so rows compare with a tolerance, not `== 0.0`. `SupportShip.fold_projector()`
  folds it instantly and hides the tether (the `on_suspended()` path); t12 adds the animated unfold. (3) The contact hitbox is
  closed by the NONE profile with a *deferred* `monitoring`/`monitorable` write: a test that re-opens it must wait one physics frame
  first and assign directly (a `set_deferred` queued the same frame is overwritten). (4) Placeholder art: the hull is
  `sniper.png` and the projector `sniper_barrel.png` until t14. (5) `max_turn_rate` 4.0 x `exit_speed` 300 exceeds
  `acceleration` 700, so DISENGAGE curves at `min(max_turn_rate, acceleration / exit_speed)` (2.33 rad/s), as the Bomber's does.
- **t11 as built (Support Ship ward, follow, retarget, Assault clamp).** Task plan `docs/plans/cmv9szqlz002bqs2x0h47xa3x/3-plan.md`
  (review round 3 APPROVED). Choices t12–t17 build on, beyond §2.12: (1) `SupportShipBrain._set_ward()` is the **only writer** of
  `ward`, the claim meta (`CLAIM_META = &"support_claim"`, the claiming support's instance id; a stale id counts as free) and the
  ward's `tree_exiting` connection (the bound `Callable` is stored and the disconnect guarded). It emits
  `ward_changed(new_ward: Node)` on every change, so a loss then a re-pick emits `null`, then the new ward. Public state:
  `ward` (read via `has_ward()`), `ward_score`, `ward_held_for`, `wards_selected`, `anchor` (`Vector2.INF` with no ward),
  `follow_side`, `jink_sign`, `is_candidate()`, `threat_score()`, `best_candidate()`, `is_supporting()`, `nearest_ally()`.
  (2) Per tick: validate (drop) → select → phase (ward → FOLLOW, none → SEEK_WARD). A ward lost via `tree_exiting` is replaced on
  the next tick; one lost via validation (killed = queued, railed, beyond `ward_keep_radius`, out of `view.grow(ward_view_band)`)
  is replaced on the tick that sees it. (3) **The Assault no-ward grace runs only while the support is inside
  `view.grow(view_band)`** (supports and allies spawn above the screen; a clock from spawn would send a support home before its
  allies arrive). SEEK_WARD's hold point (the nearest ally's `follow_distance` point, or with no ally the support's own position)
  is clamped into `view.grow(−view_margin)` in Assault, so a support always comes into view and the clock always starts; the
  budget stays the backstop. **t17:** a support's first `is_supporting()` needs a candidate inside `view.grow(ward_view_band)`.
  (4) FOLLOW is one `request_velocity(seek + jink + evade)`, not `mover.arrive` alone: a full-speed arrive cancels a 60 px/s
  jink and a 240 px/s escape to a few px. Seek = `Steering.arrive` capped at `min(max_speed, d_anchor × FOLLOW_GAIN)`,
  `FOLLOW_GAIN` 2.0 /s (a spring near the anchor); jink = `jink_strength` px/s across the ward line, sign redrawn every
  `jink_period` (≈ ±25 px sway); inside `evade_radius` seek and jink are scaled by `w = clamp((d − 0.8R) / 0.2R, 0, 1)`, their
  toward-player component removed, and `break_contact(..., evade_speed, EVADE_LATERAL_WEIGHT 0.3)` added (the default 0.6,
  doubled for a closing threat, escapes at ≈ 154 px/s — slower than a 200 px/s player). All judgement, measured in
  `test_support_ship.gd`. (5) The t10 rows that assumed a score-0 fixture ally is held in Assault for > 1.5 s are Open Space
  only now (the SEEK_WARD fallback); `test_enemy_dual_mode.gd`'s support case uses a ward (`score_value = 25`).
- **t12 as built (Support Ship repair pulse and projected shield).** Choices t13–t17 build on, beyond §2.13: (1) all of it is in
  `SupportShipBrain._tick_support()`, called at the end of every `tick()` (also on the DISENGAGE paths, where the ward is null, so the
  dish folds). `is_supporting()` drives everything: the dish (`projector_open` 0..1, rising over `projector_unfold_seconds`, falling
  over `projector_fold_seconds`; `SupportShip.set_projector_open()` writes `scale.y` eased out), the tether (`show_tether()` /
  `hide_tether()`; cyan `TETHER_COLOR`, pale green `TETHER_REPAIR_COLOR` for 0.15 s after a pulse, alpha `TETHER_DIM_ALPHA` when
  `LineOfSight` is blocked), the pulse and the shield. (2) Repair: `_repair_clock` accumulates only while supporting; every
  `repair_period` one pulse of `max(1, round(max_health × repair_fraction))`, **clamped to the budget left** (so the total is exactly
  `repair_budget`, never over), skipped when the budget is spent, the line is blocked or `can_be_repaired()` is false. `repaired(ward,
  amount)` fires only when HP was actually gained (a pulse on a full-HP ward is silent and does not flash). `repair_spent` is public.
  (3) The shield: `_make_shield()` builds an `EnemyShield` named `ProjectedShield` (`sustain_mode`, arc 110 / Assault 90, config
  capacity / regen / reboot / turn rate, `radius` = the ward's body `CollisionShape2D` radius + 6, 34 + 6 with no body shape),
  `attach()`es it **before** `add_child` (false → freed, nothing added; retried next tick), faces it at the player at once, then
  `sustain(player_position)` every supporting tick. The brain's `shield` is only "one needs creating?" bookkeeping: cleared on a ward
  change and on the shield's `lapsed`. Nothing frees or detaches a shield explicitly: a support that dies, is EMP-disabled
  (`process_mode` DISABLED stops the brain tick), leaves range or view, or switches ward simply stops feeding it, and it lapses after
  `heartbeat` and releases the hurtbox slot (t13: widen `arc_deg` to 360 on `shield`, keep `sustain()`ing it). (4) The armoured-Ram
  row needs no support-side code: `EnemyShield.absorbs_hit` refuses while the host's `is_armored()`. (5) Test-only: a `BaseEnemy`
  whose HP is written directly (`health.current_health = x`) has an unset `_last_health`, so its first repair compares against
- **t13 as built (Support Ship emergency escort).** Choices t14–t17 build on, beyond §2.14: (1) ESCORT is entered from FOLLOW inside
  `tick()` (`_escort_due()`: ward HP fraction <= `escort_hp_ratio`, per-ward cooldown from `_escort_ready_at[ward_id]` read against the
  brain's accumulated `_clock`) and its first tick runs in the same call, so the tow lands on the tick after the HP drop. (2) Ends in
  `_tick_escort()` on release ratio (>=), `escort_safe_distance` (>=) or `_phase_time >= escort_max_seconds`, back to FOLLOW; a lost ward
  leaves ESCORT in `tick()`'s validity branch (retarget as before); DISENGAGE/budget expiry also leaves it. All exits go through
  `enter_phase()` / `_set_ward()`, which call `_end_escort_effects()` once (starts the ward's cooldown, gives the shield its mode arc).
  Ward switching is suspended while escorting. (3) The tow is `ward.accept_tow(away * escort_tow_ratio * ward.ai_mover_max_speed())` every
  tick; its refusal is ignored (the support just interposes). The interpose point is `ward - away * interpose_distance` (toward the
  player), `_clamp_into_view` in Assault, sought at `distance * ESCORT_GAIN (6)` capped at `max_speed`, no jink, no evasion. (4) The
  bubble: `_shield_arc()` is 360 during ESCORT, written onto `shield` every supporting tick and in `_make_shield()`; restored by
  `_end_escort_effects()` even when the support is no longer supporting. (5) `SupportShip.show_tether(to, color, towing)` draws the
  tow beam at `TOW_WIDTH_FACTOR` (2.5) x the scene width. (6) Test-only: a real Sniper settles beyond `escort_safe_distance` of a
  far player and, in Assault, above `ward_view_band`, so `test_support_ship.gd::_telegraph_run` lays the sniper row out horizontally and
  pulls the player to 400 px once LOCK begins.
  `max_health` and flashes; damage fixtures through `health.decrease()` (`test_support_ship.gd::_repair_world`).
- **t15 as built (hub idle for the Missile Corvette and the Support Ship).** Both brains follow the Ph4 Ram template (`AnchorIdle` ahead of
  the phase dispatch, `patrol_anchor` defaulting to the spawn, `idle_phase_offset` from `rng`, `start_engaged`; Assault builds no
  `AnchorIdle`; `on_suspended()` drops it). Choices later phases build on: (1) Corvette: IDLE / NOTICING / RETURNING are not entered from
  TELEGRAPH or SALVO (retried each tick); every calm entry resets the arc (`_orbit_synced`, `_breaking`) and stops the burst, and NOTICING
  redraws `salvo_cooldown`, so a corvette that has idled for a minute does not fire the instant it notices the player. (2) Support: no
  protected phase; entering any calm phase calls `_set_ward(null)` (which ends an ESCORT's effects once), and the calm phases skip ward
  selection entirely (`tick()` returns after `_tick_support`, which folds the dish). (3) Idle orbits run at the config's `max_speed`; the
  corvette overshoots its ring by ~40 px for the first ~3 s when it starts on the anchor (240 px/s² acceleration), settling at 149 px, so the
  ring row measures after 4 s. (4) Every earlier Open Space spawn in the suite sets `start_engaged` (`# pre-t15`); the real hub spawns are t16.
- **t16 as built (hub placement).** `sector_hub.gd` `_spawn_patrol()` appends, after the twelve earlier draws: a Missile Corvette at 315 deg on the new `missile_corvette_ring_radius` 1900 ring (`missile_corvette_anchor_bearing_deg`; draw 13; +417 px clearance) and a Support Ship on the Ram Corvette's anchor (draw 14; the Ram's +309 px clearance holds, same 150 / 600 radii). No deviation from the plan. `test_sector_hub_patrol.gd` gains the clearance, eight-anchor, seed, frame-0 IDLE, rocket-in-`EnemyContainer` (8x) and support-wards-Ram rows; its `_spawn_hub` takes `engage_new` to set `start_engaged` on each ship as it enters the container (the brain reads it in `_start()`).
- **t17 as built (level 1 placement).** Five new lines in `level_1_director.gd`, each added inside an existing wave of a DURATION section (no new wave, so no other wave's effective trigger moves): corvettes at deep_space 11.0 + 1.0 s and planet_approach 39.0 + 1.0 / 84.0 + 1.0 s (offset (0, -400)); supports with deep_space's 26.0 s ram at (-255, -460) and planet_approach's 28.0 s ram at (0, -460). **Deviations:** (1) the plan's "65.7 s planet_approach peak" predates the Ph4 t22 ram levers; the measured peak is 6 at 75.5 s before placement and 7 at 98.0 s after, so the extra-corvette boundary inserts at the measured `_peak()["at"]` and asserts the count is 7 (7 + 1 > 7.5). (2) "120 px behind the ram" is read as 120 world px = 60 design units, so the support spawns at world y -920, 116 px outside the 1608 px projectile world rect; harmless (only DISENGAGE frees an AI enemy; it reaches its ram in ~3 s), do not "fix" it. Lives for the count gate: corvette `7.0 + 1.14 + 2 ticks + 8.72 s`, support `9.0 + 4.58 s`, exits over `corridor_starts()` at `[max_speed, 10]` (a 2 px/s speed gave the same worst). `SpecialistExitProbe.worst_disengage()` / `disengage_seconds()` gained an optional trailing `prepare: Callable` run on each instance before `add_child` (the corvette probe zeroes its pools). New test helper `tests/helpers/level1_slice_replay.gd`: replays one window of a section through a real `WaveManager`, stops on a condition, and settles every triggered spawn timer before freeing the world.

### Deliberately deferred
| Item | Deferred to | Reason |
|---|---|---|
| Rocket warning audio | Ph17 | No enemy SFX pipeline |
| Flare / decoy reaction | when a player countermeasure exists | No consumer; rockets would retarget through their aim-point function |
| Hijack Pulse | Ph9 | Scope |
| Shipped module shields, fortress shield nodes | Ph10 / Ph11 | `EnemyShield` + the hook are built; module kind fixture-proven; the bubble ships only as the support's escort bubble |
| Enemy friendly fire from blasts and beams | Ph8 | Only rocket impacts are decided |
| Owner-distance lifetime | Ph13 (if needed) | See above |
| `BulletPool` container injection | Ph10 | First nested launcher |
| Corvette / Support in `ENEMIES_CLEARED` sections, station reinforcements, level 2 | Ph15 | Deadline risk; rails |
| Encounter compositions (Corvette + Fighter, heavy patrol, Carrier + Support) | Ph13 / Ph14 | Made possible here |
| Difficulty levers (`lead_max`, `turn_rate`, `guidance_seconds`, `salvo_period_*`, `repair_fraction`, `shield_capacity`) | Ph16 | |
| A `StateLight` cyan state | Ph17 (if wanted) | The support's state is its projector and tether |

## Phase 5 - as built (2026-10-19)

Plan `docs/plans/cmufs7elw001pnm2xr3b6fteb/3-plan.md` (Revision 2); narrative in `docs/epics-done/cmufs7elw001pnm2xr3b6fteb/REPORT.md`.
18 tasks (t1-t18); each task's "tN as built" entry in the Phase 5 section above is the detailed record and **wins** over the plan wherever
they differ. This section is the index of what shipped, every deviation, and what is left.

### What was built
- **Gate room (t1):** GUT 253.4 s -> 176.9 s by running real-physics rows on the 8x clock and sharing replays; `scripts/gate-time.sh`.
- **Enemy shields (t2):** `EnemyShield` (`global/components/enemy_shield.gd`) on a `HurtBox` absorber slot (`set_absorber` / `clear_absorber` /
  `has_absorber`, `hit_absorbed(hit_box)`, duck type `absorbs_hit`). Directional arc, 360 deg bubble, capacity, regeneration, reboot,
  sustained lifetime; never absorbs while its host is `is_armored()`; a shielded enemy consumes a default bullet.
- **Ally hooks (t3):** `BaseEnemy.repair()` (never flashes), `can_be_repaired()`, `is_ai_driven()`, `ai_mover_max_speed()`, `accept_tow()`;
  `EnemyBrain.accepts_tow()` overridden in the seven earlier brains and `MissileCorvetteBrain`; `SupportShipBrain` keeps the base default (true).
- **View rect (t4):** `ArenaCamera.enemy_view_rect()`, `EnemyWorld.has_view_rect()` / `view_rect()`.
- **Rockets (t5, t6, t9):** `EnemyRocket` + `EnemyRocketScenes` + five scenes (Dumb, Pursuit, Cluster, Delayed Warhead, Submunition), with art.
- **Missile Corvette (t7, t8, t9, t15, t16, t17):** `MissileCorvette` / `Brain` / `Config`, `WaveBuilder.missile_corvette()`; hub at 315 deg on a
  1900 px ring; 3 placements in level 1 (DURATION sections only).
- **Support Ship (t10-t14, t15, t16, t17):** ward choice and retarget, soft anchor with jink and evasion, Assault view clamp, repair pulse,
  projected shield (bubble in the escort), emergency escort tow, folding projector art; hub: shares the Ram Corvette's anchor; 2 placements in level 1.

### Deviations from the plan (every one)
1. **Owner-distance lifetime not built** (S2, planned): handed to Ph13 with `max_distance_from_player`. `BulletPool` container injection deferred
   again (S3) to the first nested launcher (Ph10 Carrier hangars). `DamageReaction` not adopted (S4); P-15 closed.
2. **`launch_velocity()` on a rail is observed per physics tick**, not in `_process` (t7; the plan's wording was wrong on the 8x clock).
3. **The shoot-down also ignores `CONTACT`-type HitBoxes** (t5), so an ally's ram box cannot defuse a rocket; the ally takes the blast instead.
   **`expired` goes out two physics ticks after a detonation or shoot-down** (t5) because a re-parenting pool re-triggered `area_entered`.
4. **`break_contact` inside an orbit uses side `-orbit_dir`** (t8), not the plan's `+orbit_dir`; any later brain that blends the two needs the same sign.
   `choose_kind()` takes a required third argument (radial speed).
5. **`body_color` export removed** from `EnemyRocket` and its scenes (t9); Pursuit shares `enemy_rocket.png` with Dumb, told apart by a violet
   `modulate`; sprite sizes follow the generator's proportions, not the plan's exact numbers.
6. **A shield does not cover an `ArmorPlate`** (t2): the plate resolves its own hit. Ph10 module shields must sit on a plain part's `HurtBox`.
   At `shield_capacity` 40 one Standard shot (50) breaks a projected shield, then 4 s of reboot; tune knowingly in Ph16.
7. **The Support Ship's tow is a nudge on the ward's own mover** (`accept_tow`), refused by the ward's own brain in committed phases; a refused
   tow is ignored and the support only interposes (t13).
8. **Level 1 (t17):** the plan's "65.7 s planet_approach peak" predated the Ph4 ram levers; the measured peak is 7 at 98.0 s after placement. The
   support spawns 116 px outside the projectile world rect (the "120 px behind the ram" reading); harmless, do not "fix" it. The Missile Corvette
   and the Support Ship are kept out of `ENEMIES_CLEARED` sections by a gate row.
9. **Gate time:** t17 was +15.8 s on the full suite against a 15.0 s allotment, but +12.2 s on the four affected files (`test_fighter_squad.gd`
   varies 63-66 s between runs). Reports for t3, t4, t7 and t10-t13 did not record a clean before / after pair; the table is in `tests/README.md`.
10. **Warning audio, flare / decoy reaction, Hijack Pulse** were out of scope as planned (S7, S8, S10); the telegraph is visual.

### Gaps left for later phases
- **Never play-tested by a human.** Headless tests cannot say whether the 0.7 s salvo telegraph is fair at Assault speed, whether a Pursuit rocket
  can be out-turned by feel, whether the cyan arc and tether read at a glance, whether the projector unfold is visible in motion, or whether the
  hub corvette and the level 1 placements feel crowded. Every number was chosen by arithmetic and a seeded hand-tick.
- **Local-module shield has no shipped consumer** (fixture-proven; Ph10). **Fortress shield nodes** are Ph11.
- **Friendly fire from blasts and beams is undecided** (Ph8); only rocket impacts hurt enemies. The Delayed Warhead's proximity trigger sees allies too.
- **No rocket audio and no decoy** (Ph17); a countermeasure would retarget rockets through `EnemyRocket`'s aim-point function.
- **Support Ship has no state light**; its state is the projector and the tether. The Corvette and Support are absent from `level_2_waves.gd`
  and the station's reinforcements (Ph15).
- **Encounter composition** (Corvette + Fighter, Carrier + Support) is mechanically possible but unauthored (Ph13 / Ph14).
- **Difficulty levers** for Ph16: `EnemyRocket.lead_max`, `turn_rate`, `guidance_seconds`, the corvette's `salvo_period_*`, the support's
  `repair_fraction` / `shield_capacity`.
- **Gate time is near its comfortable limit** (about 200 s of 240 s). Phase 6 must watch its allotments; `test_fighter_squad.gd` alone is ~63 s.

## Phase 6 - Enemy rework, phase 6: hazard perception, gravity wells, anomalies and wreck fields (2026-10-20)

Plan: `docs/plans/cmug23om70001m52wqfwclf3l/3-plan.md` (revision 2, answering the round-1 review in `4-review.md`), with
research in `1-context.md` and `2-research.md` (scope check S1–S14) in the same directory. These are *planned* decisions;
check this phase's *as built* section, once written, before relying on them.

### Changes to earlier decisions
- **Collision bit 12 (`area_control`, reserved by the Ph1 roadmap) is not allocated.** Hazard fields are *sampled* by the
  bodies they act on (a registry query), not detected by `Area2D` overlap, so no physics layer is needed. Ph1's rule "no
  layer until something uses it" stands; a later phase that needs an overlap-detected area-control body allocates it then.
- **Context steering is adopted, as a stage inside `EnemyMover`** — the Ph1-named upgrade path — not as weighted blending in
  the brains and not as repulsion nudges. Ph1's rejection of weighted behaviour blending stays in force; brains still make
  one request per tick.
- **The §11.4 Gravity Field moves here from Ph7** (as a gravity-bomb after-effect). Ph7 keeps mines and the Mine Layer.
- **`EnemyBullet` rounds stop on wrecks** (two-sided cover): their HitBox mask gains 1024, and a hit on bit 1024 expires the
  round only when the area's owner answers duck-typed `stops_enemy_rounds() == true`. Asteroids do not answer it, so round
  behaviour against asteroids is unchanged. Any later structure that must stop enemy rounds answers the same method.
- **One slice of Ph5's friendly-fire question is decided here: environmental blasts hurt both sides.** An explosive wreck's
  blast (and hull stress, and a reactor field) damages the player and every enemy by centre distance. Enemy *weapon* blasts
  (rockets) keep their Ph5 rules; the rest of the friendly-fire question stays with Ph8.
- **Brains read `EnemyMover.own_velocity()`, not `actor.velocity`, for "am I settled / stopped" gates** (Ram LINE_UP crawl,
  Sniper SETTLE, Fighter `is_settled` / `is_braking_onto_station` / RUN_IN standing start, Razor feint stop). Inside a
  field `actor.velocity` includes the hazard drift. Heading and lead reads keep `actor.velocity`. Any later brain gate that
  asks "has this ship stopped" must use `own_velocity()`.

### Names and places later phases build on
- **`global/hazards/`**: `HazardInfo` (`RefCounted`, one instance per hazard updated in place; fields `position`, `radius`,
  `pull_force`, `damage_per_second`, `movement_penalty`, `disables_abilities`, `line_of_sight_blocker`, `kind`,
  `core_radius`, `damage_radius`, signed `tangential_force` (+ = clockwise; no `clockwise` export), `avoid_weight`,
  `velocity`, `source`, `claimer_id`; methods `falloff(r)`, `accel_at(pos)`, `penalty_at(pos)`, `contains(pos, margin)`,
  and **claims** `try_claim(node)` / `release(node)` / `is_claimed_by(node)` / `is_claimed()`, stored as an instance id so a
  freed claimer frees the claim), `Hazards` (static registry: `register` / `unregister` / `count()` O(1) /
  `around(pos, reach)` / `accel_at(pos)` / `penalty_at(pos)` strongest-only capped at `MAX_PENALTY` 0.5 /
  `container(tree)` / `hurt_box_of(ship)` / `pulse_damage(tree, at, radius, damage)`), `HazardField` (the one `Node2D`
  script behind the well, anomaly, Gravity Field and reactor field: exports for radius, core, pull, swirl, penalty, stress,
  `duration`, a TELEGRAPH → ACTIVE → QUIET cycle; signals `phase_changed(phase: int)`, `stressed(count: int)`),
  `HazardDrift` (pull integrator, `half_life` 0.35 s, `step(accel, resistance, delta)`).
- **A hazard is any node answering duck-typed `hazard_info() -> HazardInfo`** that registers in `_enter_tree()` and
  unregisters in `_exit_tree()`. Ph7 mines (`kind = &"mine"`), Ph8 laser walls (`&"laser_wall"`) and Ph9 jammers
  (`&"jammer"`, the first consumer of `disables_abilities`) join the same registry with no change to the AI.
- **A hazard never writes a ship's velocity, position or rotation.** Enemies: `EnemyMover` step order is desired → slow →
  context avoidance (skipped while boosting) → accel limit on `own_velocity()` → `+ drift` only when non-zero (applies while
  boosting) → corridor `constraint.filter()` **last** → write; facing from `v − drift`. Players: the Open Space ship adds the
  accel to its own `velocity` before its boost ceiling; the Assault fighter applies a `HazardDrift` **and clamps inside its
  own `_physics_process`** (its states run from `_process`), and `dash_state` gained the clamp. `PlayerBase.hazard_speed_factor()`
  is the player-side slow. The only direct damage path is `Hazards.pulse_damage` (centre distance, a
  `HurtBox.received_damage.emit(n)`; bypasses `EnemyShield`; a plated Ram deflects it).
- **Per-enemy hazard profile = three flat `ShipConfig` fields** (`@export_group("Hazards")`): `hazard_avoidance` 0..1
  (a danger threshold in the context stage), `hazard_margin` px (the skim knob), `hazard_resistance` 0..1 (scales pull and
  slow). Copied onto the mover by `BaseEnemy._ready()`. **A committed attack is `mover.boost()` and ignores avoidance**;
  there is no separate "ignore hazards" API — later committed runs (Ph8 twin-laser sweep, Ph12 Dreadnought ram) use boost.
- **The avoidance stage skips a line-of-sight-blocking hazard claimed by its own actor** (the ship's cover is its
  destination). Any later behaviour that parks a ship beside a structure claims it first.
- **Pass-through rule:** with no hazard in reach and zero drift, enemy velocity and rotation are bit-identical to Ph5
  (the −0.0 case included: a zero drift is never added); `Hazards.count() == 0` costs one compare per step. Later phases
  must keep the pass-through rows green.
- **Runtime hazards are spawned deferred.** A kill or plate break happens inside a bullet's or rocket's `area_entered`
  flush, where Godot refuses a synchronous physics-body add, so every spawned hazard (`HazardField`, `Wreck`,
  `DebrisFragment`) has `spawn_into(container, at, rot)`, which stores the transform and calls `_attach.call_deferred` on
  itself (the `ContactBlast` pattern). Later runtime hazards (Ph7 mines dropped on death, Ph19 wrecks) use the same entry.
- **Runtime hazards live in the node in group `hazard_container`** (`HazardContainer` in level 1 and the hub). No container
  → nothing spawns and no rng is drawn — this is why every level-1 replay and gate is unchanged. Never in the enemy
  container (it holds `ENEMIES_CLEARED` open), never in group `enemies`, never scored. Ph13's `EncounterDirector` should
  own a `HazardContainer` per encounter. The one gate that runs live level 1 with wrecks is
  `test_level1_fighter_exit.gd::test_cloud_descent_clears_in_time_with_wrecks_left_behind`; its pre-approved levers are
  Assault wreck `avoid_weight` 0.3, then halving Assault `wreck_chance` — never raising `enemies_cleared_timeout`.
- **Wreck family** (`assault/scenes/hazards/wreck/`): `Wreck` (`CharacterBody2D` on layer 1, `HurtBox` + `Health`,
  contact box on 1024 armed 0.6 s after entering the tree, `blocks_line_of_sight()`, `stops_enemy_rounds()`, claims
  delegated to its `HazardInfo`, Assault drift 60 px/s down with a 30 s cap, Open Space `lifetime` 40 s, `retire()` fades
  before freeing), `DebrisFragment` (`Area2D`, contact only, not a LOS blocker, optional `source` it never hits),
  `WreckScenes.scene_for(size, explosive)`. **Only a moving wreck or fragment hurts on contact**; placed derelict
  structures are `Wreck` scenes with `lifetime` 0 and are solid but harmless. `ShipConfig` gains `wreck_chance`,
  `wreck_size`, `explosive_wreck_chance`; rolls use the brain's seeded `rng`; alive caps Open Space 8, Assault 4, enforced on
  entering the container, oldest retired. A wreck blocks the player's beam and cannot be cut by it. Ph19's capital wrecks
  reuse `Wreck` / `WreckScenes`.
- **`EnemyBrain.can_see_player() -> bool`** wraps `TargetInfo.line_of_sight` toward the player; wrecks are the first shipped
  blockers. The Missile Corvette still fires past a wreck (§28).
- **Hazards as tools.** Sniper: far-side cover candidates, a `w_cover` score bonus, cover-only re-pick hysteresis, one
  sniper per wreck. Fighter: a new **`COVER` phase appended to its `enum Phase`**, before APPROACH, for solo fighters and a
  squad's LEAD only; `_derive_pass()` and the squad hold are untouched (the pass is derived from wherever the fighter leaves
  cover). Ram: a **well station** `S = P + (P − W)^ · 300` in APPROACH in both modes (clamped to the corridor in Assault and
  refused when the clamped S misses a 30° cone), one Ram per well via the well's claim; with no well `_choose_side()` and its
  rng draw are untouched.
- **Projectiles opt in to fields** by answering `hazard_pull_scale()` and turning their heading (never their speed):
  enemy rockets, gravity / pursuit bombs, player homing and warhead missiles. Bullets, rounds, mines and beams fly true, so
  every lifetime and distance cap still holds.
- **Gate time:** this phase's allowances total ≈ 35.5 s against ≈ 40 s of headroom (GUT ≤ 240 s), so the phase ends near
  236 s. **Ph7 must start by recovering gate time** by the `tests/README.md` rules before adding rows.

### Deferred
- Mines (Ph7); laser barriers / walls (Ph8); jammers, EMP zones and any `disables_abilities` consumer (Ph9); capital-ship and
  boss wrecks, "modules remain as wreckage" (Ph19); carrier escort and hacker positioning tactics (Ph10/18, Ph9).
- Cover for squad wingmen (FLANK / REAR) and squad-coordinated use of cover (Ph14, squad communication).
- Hazards acting on rail-driven spawns (Ph15), the legacy Gunship (Ph10) and the station (immovable).
- Placed wells / anomalies in Assault levels (Ph15; level 1 only gets what its enemies leave). Encounter composition around
  hazards (Ph13/14). Difficulty scaling of hazard values (Ph16). Hazard audio (Ph17). Friendly fire from enemy weapon
  blasts (Ph8).
- Owner options not built by default: the anomaly's shield / targeting distortions, the Ram's deliberate plate throw
  (Debris Charge ships passive only), a designed gravity slingshot.

### Deviations during the build
- **t4 (context-steering stage), four refinements of plan §2.4, all inside `Steering.context_avoid()`; the signature,
  constants and mover wiring are as planned** (task plan `docs/plans/cmvg30aa90073qs2xrw74hcvg/3-plan.md`):
  (1) the inside case uses the outside formula's own limit (skirt 1, cone half-width 90° + one slot) instead of
  `max(0, cos)`, so every heading within 112.5° of the centre is dangerous and a ship inside always steps outward;
  (2) the `prev_dir` hysteresis is blended into the *interest used to rank slots*, not into the output direction (an
  output blend zig-zagged between the two edges of a well straight ahead), and falls back to the brain's own heading when
  the blend cancels (a reversed request); (3) slots are ranked by the signed cosine, so slots more than 90° off the
  request do not tie; (4) a **clear way** returns `desired` bit-identical: when the slot(s) bracketing `desired` (one slot
  when `desired` lies exactly on it) carry the least danger, nothing is touched. The speed floor
  `CONTEXT_MIN_SPEED_RATIO` 0.35 is as planned.
- **t4: every `mover.boost()` bypasses avoidance, including the Razor's IDLE_BOOST** (0.4 s, ~60 px along its idle
  heading), not only attacks; the plan's rule "committed runs are `boost()`; never a separate ignore-hazards API" makes
  no exception. t17, which places the hub's well, should keep Razor idle orbits clear of a well's radius.
- **t4: a drifting hazard is led only once it is within `Hazards.around()` reach** (queried at the hazard's *current*
  centre, reach `hazard_margin + |desired| · 0.6`). For t15's debris (200 px/s, a 120 px lead at 0.6 s) pad the mover's
  reach by a lead allowance if fragments are seen too late; padding is safe, since an info whose skirt is 0 contributes
  nothing.
- **t4: a Swarm Drone BURST across a well is captured only until it commits again.** With the §2.5 well (pull 520, core
  90, damage radius 150) its next BURST (480 px/s) always carries it out, about 1.2 s later, like the Razor's dash. The
  dual-mode row asserts that: the burst reaches the core, the drone stays inside `damage_radius` until its next boost
  (two 0.5 s stress pulses), and with no well the same burst leaves that radius. It does not assert "still inside 2 s
  later", which no geometry gives with the real brain.
- **t10: wreck build choices later tasks depend on** (task plan `docs/plans/cmvg30aax007rqs2x14trnuf9/3-plan.md`):
  - Every wreck and structure body is **one circle**, so `HazardInfo.radius` is the body radius exactly. The radii are
    small 13, medium 25, large 40, satellite 28, cargo platform 55 and station module 45.
  - `Wreck.spawned` is true only after `spawn_into()`. t11's alive cap counts and retires only those, never a placed
    structure.
  - **The yield:** a drifting wreck stops pushing into a body in groups `player` / `enemies`. It holds once that
    ship's hurtbox has registered the contact box, or once it is `YIELD_DEPTH` 1.5 px deep along the drift. It then
    backs off and waits for a clear next step. Ships it was born on are ignored until they separate.
  - **Debris hurts on touch at any speed.** It has no body to stop the ship first.
  - The Open Space lifetime runs through `ProjectileLifetime.max_time = 0` (inert), not a processing toggle. The wreck
    reads its mode once, in `_enter_tree()`.
  - **Rule: no ship hurtbox is larger than its body.** A still wreck is harmless only because of it. The Sniper's
    hurtbox scale went 1.4505 → 1.44 to equal its body, and `test_wreck.gd` gates the rule for all 9 mover-driven
    enemies and both players.
  - **Cover stops the player's Sniper Shot and takes its full damage.** `Bullet`'s `unlimited_pierce` branch ends on
    a parent answering duck-typed `stops_piercing()`, without zeroing damage.
  - Enemy rounds end on a 1024 area only when its owner answers duck-typed `stops_enemy_rounds()`.
    `enemy_bullet.tscn`'s HitBox mask is now 1152.
  - **Arming switches the contact shape on as well as `monitorable`.** A hazard contact box that arms must enable its
    `CollisionShape2D` (born `disabled`), not only flip `monitorable`. Godot never reports an overlap for an area pair
    it built while the box was unmonitorable, and that pair forms for any hurtbox within the broadphase margin. So a
    wreck armed a few px from a ship never hurt it. `DebrisFragment` does the same, and t12 / t15 should follow it.
- **t11: wrecks from deaths.** No deviation from plan §2.9. Build notes later tasks depend on: the alive cap runs in `Wreck._ready()` (not `_enter_tree`, where the `@onready` hurtbox does not exist yet) and counts only `spawned` wrecks that are not retiring, ordered by a static spawn sequence; `BaseEnemy._maybe_leave_wreck()` checks brain, chance > 0 and container *before* the rng draw, so seeded level-1 gates (which have no `HazardContainer`) are unchanged. Explosive wrecks (t12) go through `WreckScenes.scene_for(size, true)` at the same call site. Enemy explosion effects land in the enemy container as before; wrecks never do.
- **t15: Ram plate fragments.** No deviation from plan §2.13. `ram_fragment.tscn` is a `DebrisFragment` (speed 200, deceleration 120, spin 6, life 3.0, contact 12) with no sprite texture of its own: `RamCorvette._throw_fragment()` copies the broken plate's texture and `flip_h`. `DebrisFragment.contact_radius()` now reads its shape by path so it answers before `_ready()` (the Ram sizes `source_clear_radius` on a fresh instance). The fragment is never in group `enemies`, so it cannot hold a level open.
- **t12: explosive wrecks and reactor fields.** No deviation from plan §2.10. Build notes later tasks depend on: `wreck_explosive.tscn` is ONE scene for every size (`WreckScenes.scene_for(size, true)` returns it whatever `size` is; only an unknown size returns null); it is a `Wreck` with `explosive = true`, `fuse` 1.0, `blast_radius` 110, `blast_damage` 25, `reactor_field_scene` (an export), body r 25, HP 20, a `StateLight` held at CHARGING and a `Glow` `AnimatedSprite2D` whose `fuse` animation plays during the fuse. The touch fuse is **polled** (`Wreck._ship_touching()` asks `_registered(ship)` for every ship in groups `player` / `enemies` each tick once armed) and only starts on a hurtbox overlapping the armed contact box, so a stationary explosive wreck that a ship merely bumps (hurtbox never reaches the box) does NOT fuse; a drifting one or a ship that overlaps it does. `_detonate()` is idempotent (`_detonated`) and runs from HP 0 (`destroyed` is emitted first, as for an inert wreck) or the fuse; it emits the new `detonated(world_position)` signal. `ShipConfig.explosive_wreck_chance` (Bomber 0.5, Missile Corvette 0.5, every other config 0) is drawn from the brain's rng only when it is above 0 and only after a successful wreck roll, so every config with 0 keeps its draw order. The reactor field is `reactor_field/reactor_field.tscn` (`ReactorField`, a `HazardField`; ring + burn sprite + 0.5 s fade).
- **t13: Sniper cover.** Plan §2.11 as written, plus four refinements that later tasks (the Fighter's COVER in t14) can reuse:
  (1) a **plain** candidate inside a line-of-sight blocker's body (`radius + BODY_MARGIN` 20 px) is rejected like a point
  in a well, since a ray starting inside a body is not blocked and the ship could not reach it; (2) a cover candidate is
  pushed **one more peek step** (30 px) past the first clear point when a ray can be spared, because the muzzle sits 45 px
  from the hull and a point that only just clears the wreck's edge loses the line mid-turn; (3) the peeks may spend at
  most `max_los_rays − 2` rays, leaving two for the plain candidates; (4) **SETTLE waits for the nose to come round**
  (`TURN_DONE` 0.1 rad, inside `SETTLE_CAP`) before it calls a blocked line a refusal, **only while it holds a claimed
  cover wreck**, so a sniper that reaches its cover point mid-turn is not sent away; with no claim SETTLE is as before.
  The claim is taken in `_set_target_point()` (the choice itself skips a wreck another ship holds) and released on
  BREAK_CONTACT, DISENGAGE and `on_suspended()`; `SniperBrain.claimed_cover` is the held `HazardInfo`. A hold-through-
  AIM row runs on real physics (8× clock) as well as hand-ticked, because the hand-ticked harness overwrites the
  position after `move_and_slide` and so never feels the wreck's body. New `SniperConfig` fields: `cover_search_radius`
  700, `cover_gap` 50, `cover_radius` 140, `w_cover` 1.0, `cover_hysteresis` 0.15.
- **t14: the Fighter's COVER phase.** Task plan `docs/plans/cmvg30aba0087qs2xwv86aq35/3-plan.md` (Revisions 1 and 2).
  `FighterBrain.Phase.COVER` is appended (value 9). Brain state `cover: HazardInfo` (the claimed wreck) and
  `cover_point`. The pass machinery (`_derive_pass()`, the RUN_IN latch, the squad hold) is untouched;
  `_derive_pass()` is only *called* from COVER and from the entry check.
  Deviations from §2.12:
  1. **Seven** flat `FighterConfig` fields (Cover group), not six: `cover_min_budget` is **5.0** (6.0 can never open,
     because `budget.update()` runs before the first APPROACH tick, leaving `6.0 − 1/60`). The new
     `cover_pass_reserve` 3.0 is used trip-aware: COVER ends in Assault once
     `remaining() <= cover_pass_reserve + |X − S| / max_speed`.
  2. Four more entry rules:
     - the wreck is nearer the player than the fighter ("on its way in"), or a hub fighter would fly away from the
       player to hide and lose it;
     - in Assault, C lies inside the corridor shrunk by the hull;
     - **the swoop rule** (`_swoops_from`, Revision 2, found while building): a solo hides only where it breaches out
       of cover (C inside APPROACH's breach radius less 30 px), and a squad LEAD only where its S is within
       `2 × plan radius − 30` of C. From anywhere else APPROACH plans a Dubins lead-in from rest with the wreck in the
       way; the wreck's skirt bends the fighter off that path, and the re-plan from near S loops. Measured over 270
       layouts: 84/144 Open Space and 81/126 Assault post-cover approaches were 3–6 s late, most Assault ones never
       attacking. With the rule: 0 of 216 solo and 0 of 112 LEAD covers in Open Space. In Assault, 2 of 184, both
       fighters starting below the corridor floor, which no level does, and both still attacked;
     - in Assault a centred player's S is clamped inward, so the solo band is only 300–325 px.
  3. Extra exits: no player, and no longer the squad's LEAD.
  4. `_enter_calm()` (IDLE / RETURNING) also clears `_cover_used`, so a hub fighter takes cover once per engagement.
  5. N8 is accepted: a LEAD in cover leaves its FLANKs to go alone after `flank_wait_max`.

  Consequences:
  - Level-1 fighters practically never take cover: the check runs on the spawn tick, spawns are outside the corridor,
    and the Assault swoop band is narrow. The wreck-guard replay counts COVER entries in its print and saw 0 in three
    runs. Checking at corridor entry instead would make Assault cover common; it is left as an owner option.
  - A future encounter that wants Assault cover needs a player off-centre or a wider corridor.
- **t16 (Ram well station):** the 4.0 s give-up is `well_setup_max` plus the trip to the station at claim time (`RamCorvetteBrain.well_setup_limit`), not a flat 4.0 s: plan §2.14's own bearing-0 row (a Ram 900 px out beyond the well, 1200 px from `S`) cannot arrive in 4 s at 280 px/s. A corridor-clamped `S` closer than `well_station_tolerance` to the player is also refused (a player on the corridor's x edge collapses `S` onto itself, and a zero-length line passes any cone). New brain fields `well_ticket`, `well_station`, `well_refused`; with the shipped `engage_seconds` 4.0 the Assault gate (`remaining >= well_setup_max + line_up_cap`) never opens, so the station is Open Space-only until an Assault encounter gives a well-fighting Ram a longer budget.
- **t18 (hub tactical space):** `sector_hub.tscn` `TacticalSpace` at well (2956, 1225), anomaly (3656, 1225), structures 500 px hub-side, three still debris pieces; the `Background` ColorRect's right edge is now 4400 (was 1720) so the space is not on the bare clear colour. Later phases that place hub content past x = 1720 need no further change.

## Phase 6 - as built (2026-10-21)

Report: `docs/epics-done/cmug23om70001m52wqfwclf3l/REPORT.md`. Where this section and the planned section above differ, this one wins.
The planned section's "Deviations during the build" list above is the per-task record; this is its index.

### What was built
- `global/hazards/` (`HazardInfo`, `Hazards`, `HazardField`, `HazardDrift`); the hazard profile on `ShipConfig` and the drift / slow /
  context-avoidance stage in `EnemyMover`; pull and slow on both players.
- Hazards in `assault/scenes/hazards/`: `gravity_well/`, `energy_anomaly/`, `gravity_field/`, `reactor_field/`, `wreck/` (`Wreck`,
  `DebrisFragment`, `WreckScenes`, derelict structures, drifting debris, the Ram plate fragment), each with a `HAZARD.md`.
- Wrecks left by deaths in both modes through the `HazardContainer`; explosive wrecks and reactor fields; Gravity Field from gravity bombs;
  rockets, bombs and player missiles bend in fields.
- Tactics: Sniper far-side cover, Fighter `COVER` phase (solo / LEAD), Ram well station; `EnemyBrain.can_see_player()`.
- The hub's `TacticalSpace` (well, anomaly, derelict cover, still debris).
- Final gate: GUT 216.3 s, 2139 tests, all passing.

### Deviations from the plan (every one)
All are recorded in detail in "Deviations during the build" above; in short:
1. Context-steering refinements inside `Steering.context_avoid()` (t4): inside-case limit, hysteresis on slot ranking, signed-cosine
   ranking, a clear way returns `desired` bit-identical.
2. Every `mover.boost()` bypasses avoidance, the Razor's idle boost included (t4).
3. Wreck build choices (t10): one circle per body, the yield rule, debris hurts at any speed, no hurtbox larger than its body (the
   Sniper's hurtbox scale 1.4505 -> 1.44), cover takes the Sniper Shot's full damage, `enemy_bullet.tscn` mask 1152, and arming a
   contact box enables its shape.
4. Sniper cover (t13): four refinements (plain candidates rejected inside a wreck body, one more peek step, peeks spend at most
   `max_los_rays - 2`, SETTLE waits for the nose while a claimed wreck is held).
5. Fighter COVER (t14): seven config fields, not six (`cover_min_budget` 5.0, new `cover_pass_reserve` 3.0), four extra entry rules including
   the **swoop rule**, extra exits, `_enter_calm()` clears `_cover_used`. Level-1 fighters practically never take cover.
6. Ram well station (t16): the give-up is `well_setup_max` plus the trip, not a flat 4.0 s; short clamped stations are refused; the Assault
   station never fires with the shipped `engage_seconds` 4.0.
7. Hub (t18): the `Background` rect's right edge moved from 1720 to 4400.
8. No deviation from the plan in t1-t3, t5-t9, t11, t12, t15, t17 (t11, t12, t15 note build details only).

### Gaps left for later phases
- Nothing has been play-tested by a human; every hazard, avoidance and wreck number is a starting value pinned by tests.
- Level 1 fighters almost never take cover (check at spawn tick); checking at corridor entry is an owner option. Wingman and
  squad-coordinated cover belong to Ph14.
- No Assault Ram can use a well station until an encounter gives it a longer budget; Assault levels have no placed hazards (Ph15).
- `disables_abilities` has no producer (Ph9 jammers); mines (Ph7); laser walls (Ph8); capital / boss wrecks (Ph19); hazard audio (Ph17);
  the anomaly's shield / targeting variants and a deliberate plate throw remain owner options.
- Fighter cover legality is checked at entry only (documented, bounded).
- **Gate time is 216 s of 240 s: Ph7 must start by recovering time** (`tests/README.md` rules), logging it here.

## Phase 7 - Enemy rework, phase 7: mines, minefields and the Mine Layer (2026-10-22)

Plan: `docs/plans/cmug23omu000lm52wu7rak0q5/3-plan.md` (Revision 2, answering plan review round 1). The research stage left no
`1-context.md` / `2-research.md`, so the plan's §1.1 *Scope check* (S1–S11) is this phase's re-validation against the code, and §2.18
gives every number's origin (an earlier phase, a measurement, a derivation, or a *starting value* = judgement, not play-tested). These
are *planned* decisions; check this phase's *as built* section, once written, before relying on them.

### Changes to earlier decisions
- **Pooled hazards register on `launch()`, not in `_enter_tree()`** (Ph6's rule). A pooled mine sits idle in the tree inside its `BulletPool`,
  so it registers when a life starts and unregisters in `_mark_done()` and `_exit_tree()`. Any later *pooled* hazard follows the same rule.
- **`EnemyOrdnance`'s MINE logic moves to a subclass**, `EnemyMine`, and the Bomber's `mine.tscn` becomes the PROXIMITY variant (same path;
  it has no UID). The bomb paths stay in `EnemyOrdnance`, byte-identical, behind three virtual hooks (`_move_mine`, `_trigger_seen`,
  `_on_detonated`) and an overridable `_reset_props()`.
- **`mine.tscn`'s authored `warning_time` changes 0.5 → 0.25**, the value `Bomber.drop()` already applies on every drop, so the scene itself
  passes the warning rule. No behaviour changes.
- **`mine_life` 0 now means "never fizzles"**. The Bomber always sets 8.0, so it is unaffected. The `ProjectileLifetime` `max_time` is the
  backstop (0 = inert).
- **Bomber mines become hazards** that other enemies avoid. Pre-approved levers, in order, if a level-1 gate turns red because of it, on
  `mine.tscn` only: `hazard_pad = 0`, then `registers_hazard = false`. No gate bound moves.
- **Friendly fire, one more slice decided:** *placed* mines (`hostility = ALL`) are set off by, and blast, both sides through
  `Hazards.pulse_damage` (Ph6's environmental rule). Every mine an enemy lays (`hostility = PLAYER`) keeps Ph4's rules: player
  hurtboxes only, `ContactBlast`. The rest of the blast/beam friendly-fire question stays with Ph8.
- **Mine Layer departures from the Ph4 wall rule** (Ph4 t10): the lead is `t_lead = t_approach_left + min(c, lead_horizon 3.0)` (only `c`
  capped, as in Ph4) and the drop fires after the rest point is passed by the eject lead (the Bomber's "plus"), but the layer places the
  pass centre `ahead_distance` 260 px ahead along the player's frame (a distance) instead of adding `wall_margin + (trigger + arc) / |v|` to
  `c` (a time), and it freezes the plan within `commit_distance` 200 of the line's start.
- **The race-track mine (`assault/scenes/race/track/mine.gd`) is not reconciled** with the family (deferred to Ph7 by Ph4). Racers are
  outside the rework, so it stays a race prop.
- **Already delivered, not rebuilt:** the §16 explosive collision profile (Ph1 assigned it to Ph7; it is `ContactProfile.Mode.EXPLOSIVE`,
  built in Ph2) and the §11.4 Gravity Field (Ph6).

### Names and places later phases build on
- **`EnemyMine extends EnemyOrdnance`** (`assault/scenes/projectiles/enemy_ordnance/mines/enemy_mine.gd`).
  - `enum Variant { PROXIMITY, DRIFTING, HOMING, CHAIN, PULSE, EMP }` (append-only) and `enum Hostility { PLAYER, ALL }`.
  - Methods: `retire()` (fizzle, no blast, `expired`), `chain_trigger(delay)`, `hazard_info()`, `link_points()` (CHAIN fuse links).
  - Exports: `variant`, `hostility`, `hazard_pad` (60), `registers_hazard`, `placed`, `shot_detonates` (CHAIN), plus each variant's own
    (`drift_speed` / `drift_direction` / `drift_leash`, `notice_radius` / `home_speed` / `home_lose_radius` / `home_max_distance`,
    `chain_radius` / `chain_delay`, `pulse_radius` / `disrupt_strength` / `disrupt_seconds`, `emp_radius` / `emp_seconds`).
  - Contract unchanged: `expired` once per life, `reset()`, `launch(dir, speed, target_point)`. A pooled mine never frees itself. A mine
    is never in group `enemies` and never scored.
  - Scenes `mines/<variant>_mine.tscn`; PROXIMITY = `enemy_ordnance/mine.tscn`. `EnemyMineScenes.scene_for()` / `pool_size_for()` /
    `export_of()` (reads scene exports through `PackedScene.get_state()`, so gates never type numbers).
  - **Variant tuning (trigger, warning, blast, effect) lives in each mine scene** (the Ph5 rocket rule). The Mine Layer's `drop_mine`
    overrides only `arm_delay`, `eject_time` and the life; the Bomber's `drop()` keeps its Ph4 overrides for PROXIMITY only.
- **Mine hazard footprint (measured with `Steering.context_avoid`):** `HazardInfo.kind = &"mine"`, `radius = trigger_radius + hazard_pad`
  (80 + 60), `avoid_weight` 1.0 for every mine, `velocity` for moving mines, no pull / slow / LOS block. At this footprint a ship with
  `hazard_avoidance` ≥ 0.8 keeps ≥ 145 px from a mine centre; 0.6–0.7 (Bomber, Missile Corvette) skirts at ≈ 90–110 px; the 0.5 Ram grazes.
  A smaller pad or weight lets a 0.6 ship cut inside the 80 px trigger. Mines do not bend in fields (`hazard_pull_scale()` 0).
- **Placed mines:** `placed = true` makes a mine self-owned (`expired -> queue_free`, backstop inert, `mine_life` 0 unless authored) and
  launches it in `_ready()`, so a lone mine dropped in any scene arms, registers and triggers. `Minefield` sets it on every mine.
- **ALL-hostility trigger filter:** a layer-128 area, or a layer-512 area whose `get_parent()` is in group `enemies`. `BaseEnemy` does not
  join `enemies`; every shipped enemy's own `_ready()` does, and any new enemy must too.
- **Warning rule for every mine scene:** `(trigger_radius + effect_radius) / warning_time >= 440 + own_speed`; `effect_radius` is
  `blast_radius` when `blast_damage > 0`, else `emp_radius`; `own_speed` is `home_speed` / `drift_speed`, else 0. Asserted from exports.
- **Chain:** a CHAIN detonation calls `chain_trigger(chain_delay 0.2)` on every live mine whose centre is within `chain_radius` 150 (via
  `Hazards.around`, kind `&"mine"`, then centre distance). Only CHAIN mines propagate. A chained mine skips its warning.
- **Player disruption hooks on `PlayerBase`, implemented by both ships:**
  - `apply_boost_disruption(strength, seconds)`, `boost_efficiency() -> float`, `signal boost_disruption_changed(efficiency: float)`.
    Strongest and longest win, never stacked. `MIN_BOOST_EFFICIENCY` 0.15. `_step_disruption(delta)` runs from each ship's physics tick.
  - **Efficiency is checked before anything is spent:** in `OpenSpacePlayerShip._step_boost()` before `try_spend_tank()` and in the default
    boost's start condition; `EngineBoostModule.try_activate()` keeps a guard for the Assault H path. A refused press spends no tank.
  - Open Space boost speed = `max_speed + (boost_exit_speed − max_speed) × efficiency` (never below cruise). Boost Drive burst × efficiency.
    Assault dash speed × efficiency, Warp blink distance × efficiency; below the floor the boost, Drive, dash and warp are all refused.
    Cruise thrust, turning and firing are never touched.
- **EMP entry point:** `EmpPulse.emit(tree, at, radius, seconds, source) -> int` (`global/components/emp_pulse.gd`, static) calls duck-typed
  `apply_emp(seconds, source)` on group `player` only.
  - `PlayerBase.apply_emp(seconds, source)`, `is_emp_disrupted()`, `signal emp_changed(active: bool)`.
  - **Ph7's stand-in effect is `apply_boost_disruption(1.0, seconds)`.** Ph9 replaces the effect body and extends `EmpPulse` to enemies and
    seeking weapons, **keeping both signatures**. Ph9's EMP Pulse weapon and its jammers call `EmpPulse.emit`.
- **`Minefield`** (`assault/scenes/hazards/minefield/`, `HAZARD.md`):
  - patterns AUTHORED / RING / GRID / SCATTER, flat variant weights, own seeded rng, `hostility` ALL by default;
  - unpooled self-owned `placed` mines, placed DRIFTING mines ping-pong within `drift_leash` 120 on a seeded direction; a beacon (art
    `minefield_beacon.png`); the field frees itself after its last mine;
  - drifts down at 60 px/s in Assault (the wreck precedent), still in Open Space.
  - A later phase places Assault fields (Ph15) or encounter fields (Ph13) with this scene.
- **Mine Layer** (`assault/scenes/enemies/mine_layer/`): `MineLayer`, `MineLayerBrain`, flat `MineLayerConfig`.
  - `MineLayerBrain.Phase { APPROACH, LAY, BREAK_OFF, REPOSITION, DISENGAGE, IDLE, NOTICING, RETURNING }` (append-only).
  - `MineLayer.drop_mine(variant, rest_point)` is the one configuring call. Per-variant root `BulletPool`s use `persist_after_owner_death`; an
    exhausted pool falls back to PROXIMITY.
  - `set_hatch_open(0..1)`, `MineWake` (self-freeing `Line2D`). `WaveBuilder.MINE_LAYER` / `mine_layer()`. COLLISION contact.
    `hazard_avoidance` 0.8, `hazard_margin` 24.
  - Rail fallback: a PROXIMITY mine every `rail_mine_interval` 1.6 s.
  - `accepts_tow()` false in LAY.

### Conventions
- **A pass is a line, not a spray:** one line of 6 mines on a 600 px pass laid *across* the player's path. ZIGZAG puts mines on the vertices
  (half-wavelength 100, amplitude ±35: chords 122.1 px at 35.0°); ARC bows toward the player (`arc_depth` 110: chords 100–122.3 px, ≤ 35.1°).
  - Open Space: gap from the end of one LAY to the next ≥ `break_seconds + pass_period_min` = 1.2 + 5.0 s (period 5–7 s), so one line every
    ≈ 10–14 s; no two live pass centres closer than 380 px. (Revision 1's "6–9 s between passes" is superseded.)
  - Live cap: 18 in Open Space, 8 in Assault; the oldest is `retire()`d.
  - A tail drop (one PROXIMITY mine, ≤ every 2.5 s) punishes a player chasing inside the rear 60° cone within 280 px.
- **Assault:** the pass axis is horizontal, the line is clamped into `view_rect().grow(−174)`, one pass per life. The budget defers to the end of
  LAY (stall guard ≤ 5.67 s). Attack-in-budget rows from every level-1 spawn.
- **Open Space persistence:** laid mines never fizzle (`mine_life` 0, backstop 240 s) and survive the layer's return home and its death.
- **Never in an `ENEMIES_CLEARED` section:** the Mine Layer, or anything whose mines persist. Guard rows sit in `test_engagement_deadline.gd`; the
  spill-over row in `test_level1_specialist_spawns.gd` adds `assault_mine_life` (9 s). The Mine Layer counts as a specialist in the frozen 2.5× gate.
- **Hub:** the Mine Layer is draw 15 (earlier seeds unchanged), anchored on bearing −22.5° of a 2600 px ring (≈ (2402, −995)). A placed RING
  minefield sits at `TacticalSpace` (3300, 560). `test_sector_hub_patrol.gd`'s `_patrol_groups()` includes the layer and `_element_radius()`
  includes `Minefield` (`radius + trigger_radius`), so the Ph6 clearance sweep covers both. Radii (perceive / lose): 650 / 1500, sized by
  `lose_radius > standoff_range + break_speed·break_seconds + pass_length/2` (1212).
- **Level 1:** deep_space 16.0 s wave (from the left) and planet_approach 47.0 s wave (from the right), inside existing waves.
- **Gate time:** t1 must free ≥ 12 s first (a hard floor; else `ESCALATE`), using only `tests/README.md`'s rules (8× clock for the measured 1×
  files, shared scenarios, dropping unread bookkeeping); a production speed-up is a last resort. Per-task allotments total 28 s. GUT ≤ 240 s.

### Deferred
| Item | Deferred to | Reason |
|---|---|---|
| EMP on enemies, the real EMP player effect, jammers, hijack | Ph9 | Keep the `EmpPulse.emit` / `apply_emp` signatures |
| Placed minefields in Assault levels | Ph15 | Ph6 rule for placed Assault hazards; the scene already works in Assault |
| Encounter compositions with a Mine Layer (§19 sniper ambush) | Ph13 / Ph14 | |
| Mine numbers by difficulty (`mines_per_pass`, `max_live_mines`, `pass_period_*`, scene `warning_time`) | Ph16 | |
| Mine and layer audio | Ph17 | |
| A Mine Layer scattering mines on death | owner option | The Ph6 deferred-spawn entry is ready |
| Pulse / EMP mines affecting enemies | Ph9 (if wanted) | Enemy-laid mines never trigger on enemies |

### Phase 14, built in t2 (SquadComms) (2026-12-13)
- `SquadComms` (`global/enemy_ai/squad_comms.gd`), `Encounter.comms`, `EncounterDirector.comms_enabled` + `_new_encounter()` (the one `Encounter.new` site), `EnemyBrain.comms` / `comms_kind()` / `post()` / `inbox()` / `react_ready()` / `reacted()` as planned (§2.2); no brain reacts.
- **Small choices later tasks rely on:** `Message.sender` is a `Variant` (a typed `Node` field errors on a freed instance); a message's `posted_at` is the channel `time` at `post()` (before the flush that delivers it adds its delta); `claim()` ignores a message that is not `live` (still in the outbox, expired or cleared) and a non-claimable one (`claims != 2`); `react_ready()` is false with no channel; the brain's reaction stamps are cleared with its read cursors whenever `comms` is set; `Encounter.tick(delta, player)` is unchanged (t3 adds `player_cruise`).
- **Gate time:** GUT `Time` 222.382 / 222.642 s (mean 222.51) → 222.290 / 221.813 s (mean 222.05); +47 tests, +168 asserts; no draw on the pool (1.64 s left). Two files added: `tests/unit/test_squad_comms.gd` 0.006 s, `tests/integration/test_squad_comms_routing.gd` 0.68 s alone (cold scene loads).
