# Context — Enemy rework, phase 15: Assault migration to spawn layouts and corridor-constrained AI

Research stage, task `cmug256uv005dm52w1d4ix4xo`, epic `cmug256uq0059m52wv34kmb52`, 2026-12-14. Code read at `b0b7f03` (`agent/auto-dev`, the Phase 14 close).
This file is *what exists*: the files involved, what can be reused, the conventions and gates that constrain the phase, the blast radius, and every
requirement the attached documents assign to it. `2-research.md` (same directory) has the **scope check**, the findings from shipped games, the
candidate approaches with their tradeoffs, starting numbers and the questions the plan must close.

Read before this: `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` — Phase 1 *Names and places / Conventions / Deliberately deferred* (lines 20–185),
Phase 2 *Squads from spawns* (≈ 300–370), Phase 3 *rails and brain-driven fire* (≈ 813–826, 1392), Phase 4 *Stationary / off-screen band* (≈ 1555–1575),
every `Ph15` row of the deferred tables (`grep -n Ph15`), and the Phase 10–14 *as built* sections.

A code-inventory subagent swept the project for rails, camera coupling, projectile lifetimes, pools, spawn math and squads; its findings were
spot-checked here (one was wrong and is corrected below: the ally `.move()` lines at 512–513 and 903–907 of the level-1 director are live).

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/enemies/enemy_path_mover.gd` (124 lines) | `EnemyPathMover`: writes the parent's position to `start + movement.sample(t) × ArenaCamera.WORLD_SCALE` (:83, :89); `_ready()` (:62–71) does `set_physics_process(false)`, disables a child named `"AIStateMachine"`, calls `suspend_ai()`; ends a ship by `FREE_ON_DURATION` (:98–103) or `FREE_ON_SCREEN_EXIT` (:107–124, **fixed resting screen ± 80**, `get_visible_rect`) | The thing the epic retires. Its `"AIStateMachine"` lookup has had **no production subject since Ph3** (only `tests/helpers/ai_state_machine_*`). It is the second and last runtime use of `WORLD_SCALE` outside spawn math |
| `global/resources/movement/*.gd` (8 classes: `MovementResource`, `Straight`, `Arc`, `Sine`, `Hold`, `Sequence`, `USweep`, `Curve`, `PlayerFocus`) | Path data sampled by the path mover only (no other `.sample()` consumer) | Retire with the mover, or keep only what a replacement uses |
| `assault/scenes/systems/wave_manager/wave_manager.gd` (253) | Time-driven spawner. `_spawn_ship()` :194 `spawn_pos = cam.global_position + cam.offset + offset × ArenaCamera.WORLD_SCALE` (needs a live camera, returns early :179–181; no `EnemyWorld` call); `on_spawned` before `add_child`; squad key `"<wave>:<squad_id or spawn index>"` (:132–143) resolved through a `WeakRef` map (:239) and set only when `"squad" in entity` (:206–207); attaches an `EnemyPathMover` when `spawn.movement is MovementResource` (:222–233); `_expand_formation()` (:149–168) adds slot offsets / delays in design units | The spawn-layout seam (§20, §31, §35, E §7). The squad key is the existing "formation is one squad" mechanism |
| `assault/scenes/systems/wave_builder.gd` (334) | Fluent DSL: `.at()` ("relative to camera centre", design units), `.move()` :30, `.formation()` :46, `.squad()` :53, `.delay()`, `.free_after()`; movement helpers `straight` :150 … `player_focus` :199; formation helpers v :207, wedge :216, line :224, diagonal :231, cluster :239, w :248; scene constants per family | `.move()` / the movement helpers are the rail surface to remove; formation helpers stay as layouts |
| `global/resources/waves/spawn_entry_resource.gd`, `wave_resource.gd`, `level_resource.gd`; `global/resources/formation/*.gd` (7 classes) | Resource form of a wave (`movement`, `exit_mode` fields on the entry) | Same rail surface in resource form |
| `assault/scenes/levels/edelia/1/level_1_director.gd` | Level 1: sections `deep_space` (DURATION), `asteroid_belt` (DURATION), `station_assault` (ENEMIES_CLEARED, 240 s, the Space Fortress), `planet_approach` (DURATION), `cloud_descent` (ENEMIES_CLEARED, 10 s), in that order (`_build_sections()` :284). Bonus drones built in code (:186–229: `StraightMovement` 560 du/s, `FREE_ON_DURATION` 4 s, spawn = the WaveManager formula copied at :207); laser columns at world y −380 (:233–237) | **Every enemy line is already off rails.** Left on rails: **9 `b.ally()` lines** (399, 416, 512, 513, 903–907), **40 asteroid lines** (25 big, 15 small, 573–636), the bonus drone (4 spawns per run) |
| `assault/scenes/levels/level_2.tscn` + `level_2_waves.gd` | 13 waves (most commented out), **8 live `.move()` lines** (V of 7 fighters, 2 snipers on `sequence`, a heavy gunship on `straight(55)` against `wave_builder.gd:93`'s "never give it a `.move()`", 4 arc fighters) | Unreferenced by any scene, menu, mission or `project.godot`; its camera is a plain `Camera2D`, so `EnemyWorld` finds no arena and every brain there behaves as in Open Space. Owed to Ph15 by Ph4/Ph5/Ph10 deferral rows |
| `assault/scenes/allies/ally_fighter/ally_fighter.gd` | Allied escort; standalone motion `velocity = (0, −speed)` (:59–63) and a **camera cull** past the top (:65–71, `cam.global_position − vp/2 − 80`); `BulletPool` child (:34–37) | Not an enemy, but a rail consumer and a camera-edge despawn |
| `assault/scenes/hazards/big_asteroid/big_asteroid.{gd,tscn}`, `small_asteroid/small_asteroid.gd` | Big asteroid's **scene-authored `EnemyPathMover` with no movement** (`.tscn`:54) still freezes its physics in `_ready()`; a wave spawn adds a second mover; `_last_velocity` is read from position deltas because the rail writes position. Small asteroid: `drift_velocity` path for split shards + its own **camera cull** (:23–34) | The bulk of the remaining rails, and a camera-edge despawn |
| `assault/scenes/enemies/bonus_drone/bonus_drone.gd` | No brain, no mover; "movement is supplied by `EnemyPathMover`" | The one `BaseEnemy` with no AI. Ph11 owner choice 7: it **deliberately keeps the legacy process-disable EMP freeze** |
| `assault/scenes/enemies/base_enemy.gd` (381) | `suspend_ai()` (:161–174: latch, clear EMP, arm the contact profile, `_brain.on_suspended()`, `_mover.halt()`); `_physics_process` returns early once suspended (:131); `is_ai_driven()` false then (:253); `answers_emp()` = `is_ai_driven()` (:184); death print already verbose-gated (:348) | `suspend_ai()` is also the fortress's death path (`space_fortress.gd:23, 271`) — it outlives the rails. Ph1 deferred "moving `BaseEnemy` to `global/`" to Ph15 |
| 16 brains' `on_suspended()` (fighter :474, gatling :241, sniper :255, bomber :225, missile corvette :193, mine layer :247, swarm :274, razor :275, ram :232, support :242, hacker :206, tender :136, twin :115, heavy gunship :251, carrier :164, salvage :89) and the root rail clocks (`bomber.gd:58`, `missile_corvette.gd:86`, `mine_layer.gd:64`), `SniperTelegraph.start_rail_cycle()`; `rail_*` fields in 6 configs (bomber 5, fighter 3, gatling 4, mine layer 2, missile corvette 1, sniper 12) | The Ph3 X1 "rail shooter is a brain with a fallback" machinery | Dead once nothing rides a rail; the round-lifetime sweep and the pool-size pins read some `rail_*` speeds (the rail Gatling's 36-round starving pool is a named exception, Ph3) |
| `assault/scenes/systems/assault_corridor_constraint.gd` (89) | Per-axis velocity filter: entry floor 60 px/s until entered; soft band 0–120 px (pressure `edge_pressure` 200 × d/120); outer band 120–450 px (outward scaled to 0); beyond 450 outward removed. `inner_rect()` = the 1480 × 1480 square (:80–89) | IDEAS §34's layer, built in Ph1. `EnemyMover.constraint_mode` is AUTO (corridor in Assault) on every small ship, **NONE on the Carrier and the Space Fortress** (bespoke Assault movement) |
| `assault/scenes/systems/arena_camera.gd` | `WORLD_SCALE` 2.0, `SCREEN_W/H`, `H_LIMIT` 100, `V_LIMIT` 380 (:39–43); providers `projectile_world_rect()` :88, `enemy_cull_rect()` :94 (**no production caller**), `enemy_view_rect()` :102, `enemy_movement_constraint()` :109; joins `&"assault_arena"` | The mode provider every Assault rule reads through `EnemyWorld` |
| `global/enemy_ai/enemy_world.gd` (81) | The only lookup of the provider: `arena`, `projectile_world_rect`, `cull_rect`, `view_rect`, `movement_constraint` (+ `has_*`) | Where a new provider query (an exit rect, a spawn frame) would go |
| `global/enemy_ai/engagement_budget.gd` | Assault-only life budget; expiry → DISENGAGE: `release_constraint()`, `exit_speed`, seek the nearest point outside `projectile_world_rect()`, free outside it | The world-rect (not camera) exit every brain-driven family uses; `EXIT_OVERSHOOT` + the free check are copied in **11 brains** (fighter :90/:2085, gatling :802, sniper :951, ram :627, swarm :567, razor :604, bomber :905, corvette :483, support :618, hacker :598; gunship `_exit_rect` :713; tender :451, twin :316, mine layer :979 own variants) |
| `global/enemy_ai/squad_controller.gd` (306) | Role board `Role { NONE, LEAD, FLANK_LEFT, FLANK_RIGHT, REAR }`, `Side`, `join/leave/role_of/claim_side/release_lead/_reassign()` on a death, `attack_window_open`, `convergence_*` | Only **Fighter, Swarm Drone and Gatling** have a `squad` property and join a board; carrier hangars and the twin-laser pair have their own coordination; every other family ignores the squad key |
| `global/enemy_ai/squad_comms.gd` (229) + `EnemyBrain.comms` | Ph14 facts-not-orders channel (8 types, deferred delivery, claims, read floor); owned by an Open Space `Encounter`, flushed in `Encounter.tick()` | **Null in Assault** (gated); Ph14 handed "Assault channels and wave-group messages" to Ph15. Ten brains already post / read (bomber, carrier, hacker, gunship, mine layer, corvette, ram, razor, sniper, support + fighter, swarm) |
| `global/components/bullet_pool.gd` (167) | `_container = get_parent().get_parent()` (:66; comment :39–40), no export / override; `persist_after_owner_death`; `_exit_tree()` cancels | E §7's last item. Scene pools (razor, bomber, fighter, corvette, disruptor, mine layer, sniper, gatling, hacker), `ally_fighter.gd:34–37`, `racer_weapon.gd:11–14`, and code-built host-child pools (`TurretMountBuilder` :33–38 for turrets / gunship / carrier / fortress / dreadnought; fortress `CoreRingPool` :138–142) all rely on "pool → ship → container" |
| `assault/scenes/systems/level_director/level_director.gd` (207) | ENEMIES_CLEARED poll counts **children of the enemy container, in-flight bullets included** (:169–185); frees what is left at the timeout | Load-bearing for the pool container choice: bullets in flight hold a section open today |
| `global/components/projectile_lifetime.gd` (106) | `max_time`, `max_distance` (from the arming origin), `use_world_rect` (default true, resolved at arm time); emits `expired` once, never frees | §12's controller; already on every enemy round, rocket, bomb, mine, torpedo, hijack dart and debris fragment (table in `2-research.md` §1) |
| `global/components/assault_drift.gd` (41) | Static things scroll down at 60 px/s in Assault and free below the projectile world rect | The world-rect free rule for structures; the model for asteroid / ally replacement motion |
| Carrier (`carrier.gd:79, 91–101`, `carrier_brain.gd`), Space Fortress (`space_fortress.gd:112`, `fortress_brain.gd:474, 543, 560`, `assault_hold_y` 180), Dreadnought (`dreadnought.gd:123`, `dreadnought_brain.gd:406, 621, 716, 1110–1136`, legs y 160 / 400), Laser Tender (`assault_hold_depth` 140 from the view top, :381) | Assault-specific movement of the large ships: Carrier CROSS 90 px/s, freed below the rect (≈ 20.6 s); fortress vertical hold at world y 180; dreadnought world-anchored stadium | §20's carrier pattern; Ph12's "stadium follows the player's x / camera pan → Ph15" deferral; fixed world-y anchors (§31) |
| `world_anchored_x` in six `_ready()`s: carrier :47/79, fortress :38/112, dreadnought :39/123, jamming structure :22/45, turret group :44/67, laser fence :40/75 | Each entity subtracts the camera's pan from its own x (`640 + 2·design_x`) | Camera knowledge spread over six entities; a spawn-layout concern (Ph8: "later placed Assault structures should keep it") |
| Brains gating on `view_rect()` | Fire: turret :127, heavy gunship :650, carrier :506/646, fortress :657, dreadnought :406. Clamps: support :395–611, hacker :429/585, tender :364–381, mine layer :602–609 | **Fighter, Gatling, Sniper, Bomber, Ram, Missile Corvette, Swarm, Razor and Twin-Laser have no "fire only in view" gate** (relevant to the §20 sniper leaving the view) |
| `cutscenes/intro/intro_cutscene.tscn:13`, `open_space/.../voeter_k05m_01_assault_mission_..._resource.tres:9` | Point to `res://assault/scenes/levels/level_1.tscn`, which **does not exist** (the level is `edelia/1/level_1.tscn`) | Out of scope; a follow-up for the owner. Also `fortuna_station_01_race_mission_first_cup.tres:11` holds an absolute Windows path |

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `global/enemy_ai/enemy_mover.gd` (+ `EnemyBrain`) | The single writer of motion, `constraint_mode` AUTO/NONE, `release_constraint()`, `boost()`, `seek/arrive/orbit/formation_slot/regroup` wrappers. A Bonus Drone brain or any rail replacement is a request on it, never a position write |
| `AssaultCorridorConstraint` + `MovementConstraint.inner_rect()` | §34's soft / hard bands; brains already clamp orbit centres and firing points with `inner_rect()`. An off-view excursion (§20 sniper) can be planned inside the 450 px hard band without a new constraint |
| `EngagementBudget` + the DISENGAGE free (11 copies) | The world-rect exit that replaces camera-edge despawn for brain-driven ships; one shared helper would remove the `EXIT_OVERSHOOT` copies bit-identically |
| `AssaultDrift` | Constant-velocity world motion + free below the world rect, already used by every static structure: the replacement shape for asteroids / allies (with a velocity other than straight down) |
| `ProjectileLifetime` | World-aware lifetime; a roster sweep over projectile scenes is the §12 deliverable (no new controller needed) |
| `SquadController` | Role board with LEAD / FLANK_L / FLANK_R / REAR, `claim_side`, `_reassign()` on a death, `attack_window_open`. §35 for the remaining families is roles on this board, not a new class |
| `SquadComms` + Ph14 reactions | Facts-not-orders messages. The fighter's `TARGET_MARKED` "mark claimed flank" reaction and the sniper's `BEGIN_ATTACK` read exist in Open Space; an Assault channel per wave group would turn §20's "sniper + fighters" on without a level script |
| `SpawnPlacement.RelativeTo` (Ph13) | A semantic placement enum (AHEAD, BEHIND, LEFT, RIGHT, ABOVE, BELOW, ANCHOR, OUTSIDE_VIEW, OBJECTIVE). Ph13: "Ph15 may reuse the enum for Assault layouts but not the view floor" |
| `EnemyWorld.view_rect()` | The mode-neutral "what the camera shows now" query, already used by the fire gates and the large ships; the legal way for a brain to keep a capital ship partly in view |
| `tests/helpers/level1_slice_replay.gd`, `level1_drone_concurrency.gd`, `specialist_exit_probe.gd`, `ph8/ph9/ph10_exit_keys.gd`, `level1_carrier_timeline.gd`, `enemy_ai_harness.gd` (`open_space()` / `assault()`) | Slice replays through a real `WaveManager`, peak-alive counts, memoised measured exits, the dual-mode harness. Every new level / behaviour row is built from these |
| `test_enemy_dual_mode.gd`, the frozen `_LEGACY_PEAK_*` pins in `test_level1_*_spawns.gd`, `test_engagement_deadline.gd` | The gates any migration must stay green under; the "freeze baselines before deleting rails" pattern (Ph3 t1) |

## Requirements from the attached documents

Every requirement this phase's scope assigns to it, quoted briefly (I = `docs/ideas/cmufkkgmx0001o02y6bnf52bq/ENEMIES_OPEN_SPACE_REWORK_IDEAS.md`,
E = `docs/ideas/cmufkkgmx0001o02y6bnf52bq/ENEMIES.md`), with where it stands at `b0b7f03` and the `2-research.md` section that discusses it.

| # | Requirement (doc §) | State in the code today | Research |
|---|---|---|---|
| R1 | "Replace old wave movement with spawn layouts + AI constraints, allowing existing level timing to remain mostly intact" (I §41 Phase 7) | Every level-1 **enemy** line is off rails (Ph2–Ph10). Left on rails: Bonus Drone (4 spawns), 9 ally lines, 40 asteroid lines; every live line of the unreferenced `level_2_waves.gd` (8) | §1, §3.1 |
| R2 | `EnemyPathMover` "is the wrong abstraction"; it "stops being the default movement model and is retired, or reduced to an explicitly documented exception" (I §3.1, §38; epic text) | Still the model of every `.move()` spawn; 16 `on_suspended()` fallbacks and 27 `rail_*` config fields exist only for it | §3.1, §3.2 |
| R3 | Formation helpers "kept only as spawn layouts. Their job ends when the enemies become active" → assign Leader, Flanker L/R, Support; "formation becomes dynamic" (I §35), **for every remaining enemy type** (epic) | True for Swarm Drone, Fighter, Gatling. Every other family ignores the squad key: level 1 spawns sniper pairs (8 waves, a 4-sniper wave at cloud_descent 32 s), ram pairs / triples (7 waves), a Heavy Gunship pair and a Razor pair that act as independent ships | §3.4 |
| R4 | "FormationSpawn → SquadController → role assignment → individual AI → dynamic regrouping"; "if F1 dies, F3 can become left flank … formation contracts; one ship may switch to attack role" (I §17), **finished project-wide** (epic) | `SquadController._reassign()` on a death for three families; Open Space regroup (`AnchorIdle.Lifecycle.REGROUPING`, Ph14 t7) is Open Space only | §3.4 |
| R5 | §20 **Sniper + Fighters** (Assault): "sniper leaves visible play area temporarily; fighters occupy the lower-left/lower-right corridor; sniper returns from upper-left or upper-right" | Assault firing points inside `inner_rect().grow(-96)` and BREAK_CONTACT stops before the corridor edge (Ph4 rule); no deliberate off-view leg; no fire-in-view gate; fighters cannot know a sniper exists (`comms` null in Assault) | §3.5.1 |
| R6 | §20 **Carrier** (Assault): "carrier enters vertically; player can move laterally around it; carrier remains partially inside the corridor rather than simply crossing the screen" | Assault CROSS: 90 px/s straight down for its whole life, freed below the projectile rect (≈ 20.6 s) — literally "simply crossing the screen" (Ph10 t6 decision: "No budget, no DISENGAGE") | §3.5.2 |
| R7 | §20 **Ram Corvette** (Assault): "predicts player's horizontal/diagonal movement inside the corridor" | Largely built (Ph4): LINE_UP aims at `clamped_lead_time(d, charge, 0.15, 0.6)` ahead, corridor-clamped; APPROACH offsets 240 px to a side so the charge is diagonal (28–43° off vertical). **No row pins the lead against a horizontally / diagonally moving player in Assault** | §3.5.3 |
| R8 | "The player should feel like they are fighting the same machine in both modes" (I §20, §1.3) | Dual-mode rows per family; Assault-only branches remain per brain | §3.5 |
| R9 | "EnemyBrain → DesiredVelocity → AssaultMovementConstraint (corridor bounds, maximum vertical travel, maximum lateral travel, optional edge pressure) → MovementController"; "Sniper wants 900 px behind … Assault: limited to a maximum of 450 px outside the visible combat region, then forced to re-enter" (I §34) — **completed for the whole roster** (epic) | Built Ph1 (one uniform 450 px hard band per axis); AUTO on every small ship, NONE on Carrier / Fortress; Bonus Drone and allies have no mover | §3.3 |
| R10 | "Scrap camera-edge enemy despawning … use … a constraint system in Assault" (I §38, §3.3) | Camera-keyed culls left: `EnemyPathMover` (:107–124), `small_asteroid.gd:23–34`, `ally_fighter.gd:65–71`; `enemy_cull_rect()` has no production caller. Brain-driven ships already leave through the world rect | §3.6 |
| R11 | "A generic projectile lifetime controller (max_time, max_distance_from_owner, max_distance_from_player, world_bounds, explicit_destroy)" applied to **every remaining enemy projectile** (I §12) | `ProjectileLifetime` on every enemy projectile scene; beams / rings / `LaserRay` run on their owner's clock. `max_distance_from_player` was recorded as not built (Ph13); owner distance not built | §3.7 |
| R12 | "Remove current magic-number coupling … spawn distance, projectile lifetime, retreat behavior, and phase transitions" (I §31) | `FLY_IN_TIME` gone (Ph4). Left: `EXIT_OVERSHOOT` × 11, fixed world-y anchors (fortress 180, dreadnought 160 / 400, tender 140), bonus drone 560 / 4 s, laser columns at y −380, `RAIL_SPAWN_OFFSET` (fighter :96) | §3.8 |
| R13 | "The remaining Assault-only assumptions in EnemyPathMover, WaveManager spawn placement, WORLD_SCALE coupling and BulletPool's get_parent().get_parent() container" (E Part 1 §7, epic) | `wave_manager.gd:194`; `enemy_path_mover.gd:83/89`; `bullet_pool.gd:66`; six entities subtract the camera pan themselves | §3.2, §3.9, §3.10 |
| R14 | E §7's other items: `_rotate_sprite()` 180° flip; unconditional death `print`; Gunship screen-top parking | Flip kept as art correction (Ph1); print verbose-gated; Gunship replaced (Ph10). **Nothing left** | §1 |
| R15 | "Every enemy should have at least one automated test in both Open Space and Assault" (I §40) | Every brain-driven family has dual-mode rows; Bonus Drone is Assault-only by design (Salvage Drone is its Open Space form) | §5 |
| R16 | "It keeps existing level timing (sections, triggers, end conditions) mostly intact" (epic) | Frozen trigger / offset / delay pins and `_LEGACY_PEAK_*` constants cover every level-1 enemy row; asteroids, allies and bonus drones are pinned by nothing | §5 |

## Conventions that constrain this

- **Design-unit coordinates** (CLAUDE.md): waves are authored in 640×360 design units and scaled by `ArenaCamera.WORLD_SCALE` (2.0)
  at runtime, never pre-multiplied. `.at(x, y)` is camera-relative ("relative to camera centre") except the world-anchored-x families
  (`TurretGroup`, `LaserFence`, jammers, Carrier, Fortress, Dreadnought: `world_x = 640 + 2·design_x`, Ph8 rule). A plan may change
  *where* the scale is applied, but a level line must keep meaning the same place.
- **The Assault world is a fixed 1480 × 1480 arena**, not a scrolling world: `ArenaCamera.global_position` is pinned at (640, 360) and the
  camera pans only through `offset` (±100 x, ±380 y): reachable world x −100…1380, y −380…1100. The scroll is a background effect.
  `projectile_world_rect()` = that square + 64 px (x −164…1444, y −444…1164); `enemy_view_rect()` = the 1280 × 720 the camera shows now;
  `inner_rect()` = the square. Nothing under `global/` may name `ArenaCamera`; `EnemyWorld` is the only lookup of the provider (Ph1).
- **One writer of motion** (`test_enemy_mover_single_writer.gd`, empty permanent allowlist): brains request, `EnemyMover.step()` writes.
  Any rail replacement on an enemy goes through the mover. **Rails win while they exist** (Ph1).
- **A rail shooter is a brain with a fallback, not a silent ship** (Ph3 X1, inherited by Ph4 / Ph5); `aim_mode` / `shoot_forward()` /
  `shoot_at_player()` are rail-only inputs.
- **Frozen level baselines**: trigger, offset and delay of every level-1 enemy row are pinned; `_LEGACY_PEAK_*` constants divide the
  density gates (drones ≤ 2.0× / 2.5×, fighters ≤ 1.5× / 2.0× and shots ≤ 1.25×, specialists ≤ 2.5×). "Any later migration (Ph15)
  freezes its baselines the same way **before** deleting rails" (Ph3).
- **Section deadlines** (`test_engagement_deadline.gd`): every enemy in an `ENEMIES_CLEARED` section has a worst-case life (budget +
  deferral + **measured** curved exit) under `enemies_cleared_timeout`; persistent-ordnance families stay out of `ENEMIES_CLEARED` except
  the allowlisted {Heavy Gunship, Space Fortress}; Carrier, Bomber, Mine Layer, Corvette, Support, jammers, Disruptor are never in one.
- **Assault starts in combat**: no `AnchorIdle`, no tether, `comms` null, idle tier off.
- **Exit probes are memoised per GUT process** and built only through `tests/helpers/ph*_exit_keys.gd` (static `prepare_probe`).
- **Every projectile has exactly one owner**; `ProjectileLifetime` emits `expired` once and never frees; persistent ordnance through
  `BulletPool.persist_after_owner_death`; the LevelDirector counts in-flight rounds in the enemy container.
- **Flat `.tres` configs** (`test_config_instance_isolation.gd`); the round-lifetime sweep reads shooter speeds from config fields.
- **Signal arity and verbose-gated logging** (PROJECT.md → Conventions).
- **Gate time** (`tests/README.md` → *Gate time*): GUT `Time` ≤ 240 s, escalation at a 237 s two-run mean; Phase 14 closed at
  **233.82 s** (3822 tests). Rules: 1 clock speed-up of tick-paced files, 2 memoised probes, 3 strip unread work, 4 a bit-identical
  production speed-up proven by a differential run. Gate output < 1 MiB.
- **Resource UIDs**: never hand-type or copy a `uid://`.
- **Docs**: any structural change runs the `updating-project-docs` skill (CLAUDE.md, `docs/architecture/`, per-entity `ENEMY.md`).

## Dependencies and blast radius

- **Deleting `EnemyPathMover`** touches: `wave_manager.gd`, `wave_builder.gd` (`.move()`, `.free_after()`, movement helpers, `EXIT_SCREEN`),
  `spawn_entry_resource.gd`, 8 movement resource classes, `level_1_director.gd` (49 lines + bonus drone), `level_2_waves.gd`, `big_asteroid.tscn`,
  `small_asteroid.gd`, `ally_fighter.gd`, `arena_camera.gd` (doc), `base_enemy.gd` (doc), 16 brains' `on_suspended()` if the fallbacks go,
  6 configs' `rail_*` fields, `enemy_brain.gd` / `enemy_mover.gd` comments, and **≈ 20 test files**: `test_enemy_path_mover.gd`,
  `test_enemy_brain_contract.gd:129`, `test_enemy_dual_mode.gd:793`, `test_mine_layer.gd:260`, `test_missile_corvette.gd:305`,
  `test_swarm_drone.gd:612/1142`, `tests/unit/test_attack_patterns_forward.gd:294`, the "no rail at exit" checks in `test_level1_fighter_exit.gd`,
  `test_level1_drone_exit.gd`, `test_level1_specialist_exit.gd`, `test_level1_fighter_fire_density.gd:201`, the "no `.move()`" source
  checks in the five `test_level1_*_spawns.gd` files and `test_station_assault_section.gd:217`, and the rail-lifetime models
  (`test_level1_fighter_spawns.gd:272–284`, `test_level1_specialist_spawns.gd:217–229`, `test_level1_heavy_spawns.gd:165–175`), plus
  `tests/helpers/path_mover_actor.gd`, `ai_state_machine_*`. Every rail fallback has rows in its family's test file.
- **Changing spawn placement** (`wave_manager.gd:194`) moves every Assault spawn: all frozen offset pins and slice replays depend on it;
  9 test files copy the formula (`test_carrier.gd:766`, `test_jamming_structure.gd:302`, `test_laser_fence.gd:495`, `test_turret_group.gd:220`,
  `test_heavy_gunship.gd:1092`, `test_engagement_deadline.gd:691/1092`, `test_spawn_camera_pan.gd:53`, `level1_carrier_timeline.gd:74/81`).
- **`BulletPool` container**: every enemy shooter, allies, racers, Open Space encounters (ships kept flat in `EnemyContainer`
  because of it), and the LevelDirector's clear poll.
- **Giving every family a squad** touches `WaveManager` (squad set only when `"squad" in entity`), `EncounterDirector._spawn_instance()`
  (the same duck-typed set), each brain that gains roles, and every density / deadline gate (a role that holds back changes lifetimes).
- **An Assault comms channel** turns Ph14's reactions on in Assault for ten families at once: every Assault behaviour row and level-1
  density / deadline / attack-in-budget gate is exposed.
- **Carrier / Dreadnought / Fortress Assault movement**: `level1_carrier_timeline.gd`, `_carrier_column_conflicts()` (laser columns lit
  while the carrier sweeps x 620–880), `test_carrier.gd` CROSS rows, planet_approach's spill-over into the next section (cloud_descent is
  ENEMIES_CLEARED: a carrier alive at its start would hold it open), `test_dreadnought_movement.gd`, `test_space_fortress.gd`.

## Risks, edge cases, testing requirements

- **Level-1 density and deadline gates**: anything that lengthens an Assault life (a carrier that holds instead of crossing, a sniper's off-view
  leg, a group role that waits) moves the frozen 2.5× peak gates and, in `cloud_descent` / `station_assault`, the deadline rows.
- **Fairness**: an enemy that leaves the view must not fire from outside it (no fire-in-view gate on fighters, Gatlings, snipers, bombers, rams,
  corvettes, swarm, Razor, twin drones today); a re-entering sniper needs a visible window before its shot.
- **Bit-identity of rail replacements**: an asteroid on `StraightMovement` moves `start + v·t` with `v = speed × WORLD_SCALE` (design u/s →
  px/s); a drift replacement can be bit-identical in position only if the velocity and integration match (`move_and_slide` vs a direct
  position write differ when the body collides), so the differential row must compare positions over the asteroid belt, not just "it moves".
- **The bonus drone's EMP** (Ph11 owner choice 7): making it brain-driven flips `answers_emp()` to true unless overridden.
- **Big asteroid's scene mover**: removing it un-freezes a scene-placed big asteroid's own physics (it has none that moves it today besides the rail).
- **Pool container**: in-flight rounds holding an ENEMIES_CLEARED section open is current behaviour the clear poll relies on (`RailTrail` too).
- **Gate time**: 6.2 s of headroom to the 240 s ceiling, 3.2 s to the 237 s line. Retiring rail rows gives some back; new replays cost.
- **Tests that pin bugs**: characterization rows of the rail fallbacks (pool starvation of the rail Gatling, the sniper's rail cycle) go away
  with the rails; the plan must list which rows are deleted vs. rewritten.

## Open questions for the plan

Listed with options and recommended defaults in `2-research.md` §7 (owner choices marked there): retire vs. keep `EnemyPathMover` as an
exception; delete the rail fallbacks now or in Ph17; level 2 delete vs. migrate; the carrier's Assault pattern; the sniper's off-view leg
against the Ph4 rule; Assault comms scope; roles for the remaining families without building Ph16's attack tokens; spawn-placement rule
(camera-relative kept vs. world-anchored); the pool container rule; Ph6–Ph12 placement deferrals (hazards, minefields, structures,
jammers, Dreadnought) as capability vs. content; `BaseEnemy` to `global/`; gate room.
