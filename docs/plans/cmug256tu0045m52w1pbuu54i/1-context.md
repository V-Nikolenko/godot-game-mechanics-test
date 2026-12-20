# Context — Enemy rework, phase 13: Open Space EncounterDirector and encounter-owned enemy lifecycle

Research stage, task `cmug256tz0049m52wn9d7bk1v`, epic `cmug256tu0045m52w1pbuu54i`, 2026-12-02. Code read at `9a197cd` (`agent/auto-dev`).
This file covers what already exists and the conventions that constrain the design. `2-research.md` covers the scope check, the web findings, the candidate
approaches with their tradeoffs, the starting numbers and the questions the plan must close.

## Requirements from the attached documents

Each requirement is quoted briefly with its source. IDEAS = `docs/ideas/cmufkkgmx0001o02y6bnf52bq/ENEMIES_OPEN_SPACE_REWORK_IDEAS.md`;
ENEMIES = `docs/ideas/cmufkkgmx0001o02y6bnf52bq/ENEMIES.md`. Rows marked *(decision log)* come from `DECISIONS.md` hand-overs, not from the attached documents.

| # | Requirement | Source |
|---|---|---|
| R1 | "Open Space needs a real encounter spawner": `EncounterDirector` with **encounter definitions, spawn budget, difficulty budget, world anchor, active enemy list, cleanup** | IDEAS §32 |
| R2 | Semantic spawn positions: "ahead of player, behind player, left flank, right flank, above, below, near encounter anchor, outside camera view, near objective"; `spawn("sniper", RelativeTo.PLAYER_REAR, distance=1000)`; "much more useful than camera coordinates" | IDEAS §32, epic text ("spawning takes a relative position and a distance instead of camera coordinates") |
| R3 | "Do not use screen visibility as an enemy lifetime rule in Open Space": use **encounter ownership** | IDEAS §3.3 |
| R4 | … **maximum engagement distance from player** | IDEAS §3.3 |
| R5 | … **maximum distance from encounter anchor** / **leash distance** | IDEAS §3.3, §33 (`if distance_from_encounter_anchor > leash: disengage`) |
| R6 | … **mission/sector despawn rules** | IDEAS §3.3 |
| R7 | … **tactical retreat and re-entry** | IDEAS §3.3 |
| R8 | Lifecycle: spawn → engage → lose target / player boosts away → search → reacquire **or** return to encounter anchor → **despawn only after encounter cleanup** | IDEAS §3.3 |
| R9 | `VISIBLE → FAR → SEARCHING → REENGAGE`; "Enemies should be allowed to leave the camera without immediately dying"; "avoid infinite enemy persistence" | IDEAS §33 |
| R10 | Scrap camera-edge enemy despawning — Open Space side ("use encounter/world persistence in Open Space") | IDEAS §38 |
| R11 | Bonus Drone stays the Assault reward; in Open Space "the same visual family can become a **Salvage Drone / Emergency Cache Drone** encountered as an optional world event … not a normal combat enemy and does not need to count toward combat clearance"; contact profile **None** for salvage drones | IDEAS §2, §38, §16; epic text ("own visual variant if the plan finds one is needed") |
| R12 | Movement primitives not built by phases 1–12: `regroup(anchor)`, `formation_slot(anchor, slot)`, `lead_target(target)` — "encounter-level regrouping needs them" | IDEAS §3.2, epic text |
| R13 | "Rebuild Open Space spawning around encounter compositions rather than ambient random drones"; SectorHub's ambient spawn replaced by the director | IDEAS §41 Phase 6, epic text |
| R14 | Deterministic tests for "leash behavior"; the epic: "Deterministic tests pin the budgets, spawn placement, the leash and the lifecycle" | IDEAS §40, epic text |
| R15 | The SectorHub spawn path ("the **only** spawn path in Open Space today — no `WaveManager`, no timed triggers") and the unbounded plane ("no ArenaCamera-equivalent bounding box"; "needs its own notion of 'world bounds' or 'distance from player/hub' for both spawn placement and despawn") | ENEMIES Part 1 §6, §7, porting notes |
| R16 | Encounter patterns: scout (2 Swarm + 1 Razor), convoy (Carrier, 2 Fighters, Support, 2 Swarm), sniper ambush (Sniper, 2 flank Fighters, Mine Layer), heavy patrol (Heavy Gunship, Missile Corvette, 2 Fighters) | IDEAS §19 (Phase 1 roadmap §7 row 13 assigns §19 to this phase; Ph14 owns *emergent* tactics) |
| R17 | `ProjectileLifetime.max_distance_from_player` | IDEAS §12; *(decision log)* Ph1 deferred it to Ph13 "(needs encounter ownership)" |
| R18 | Keep an equivalent of the hub clearance check when the director replaces `_spawn_patrol()` | *(decision log)* Ph2 "Names and places" and Ph2 as built |
| R19 | Leash / re-engage for Open Space fighters ("they fight until the player is beyond `lose_radius`"); escort cleanup / leash beyond the live cap (Carrier children, fortress / Dreadnought escorts); hub Dreadnought dragged into neighbours' fights | *(decision log)* Ph3 hand-over, Ph10 / Ph11 / Ph12 deferred tables |
| R20 | Idle "should not consume the same CPU budget as combat AI … when the player is far away" | IDEAS §18.5 (the profiles are Ph14's; dormancy of a far encounter is a director concern) |
| R21 | A director "should own a `HazardContainer` per encounter" | *(decision log)* Ph6 note (`DECISIONS.md` l.2272) — a suggestion, not a decision |

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `open_space/scenes/levels/sector_hub.gd` (328 lines) | `_ready()` → `_spawn_patrol()`: one local rng seeded by `patrol_seed`, **22 draws** (17 groups, ~25 ships), every ship spawned at once on frame 0 into `$EnemyContainer`. Ring/bearing exports per group (`:43-104`) | The thing this phase replaces (R13). Every spawner has the same shape: instantiate → `global_position = anchor` → `brain.rng_seed = _next_seed(rng)` → `brain.patrol_anchor = anchor` → optional shared `SquadController` → `add_child`. No respawn, no despawn, no `_process` |
| `open_space/scenes/levels/sector_hub.tscn` | `EnemyContainer` (scene children: `HubDefenseSite` (2520,1040), `SectorJammer` (2260,980), `PulsedJammer` (2900,0)); `HazardContainer` (group `hazard_container`); `TacticalSpace` (well, anomaly, cover structures, debris, `Minefield` (3300,560), `EmpZone`); 3 `MissionTrigger`s (edelia (595,342), voeter_k05m (-530,-384), fortuna_station (-635,385)); ~30 pickups on a bench at y ≈ −210…−515; player spawn (0,0); `Background` x −2280…4400, y −1791…2209 | The director's world. Scene-placed structures take no rng draw; outer anchors (fortress, Dreadnought, carrier) sit outside the backdrop |
| `tests/integration/test_sector_hub_patrol.gd` (2107 lines, 75 tests, ≈ 2.4 s) | The hub clearance gate (R18): `_patrol_groups()` (17 groups `{anchor, worst idle offset, perceive}`), `_element_radius()`, TacticalSpace sweep, sweeps A (site reach), B (site footprint), C (jammer field), seed reproducibility (`_expected_seeds()`, 22 draws + drone B), frame-0 idleness, ordnance lands in `EnemyContainer`, Dreadnought reach. Two techniques: instantiate-not-add for geometry; `_spawn_hub()` builds a bare `Node2D` with the real script + `EnemyContainer` under `HARNESS.open_space()` and hand-ticks | Every row reads `hub.<export>` ring/bearing values and the `EnemyContainer`'s children. Moving the spawn into a director **breaks most of its 75 rows unless the anchors, seeds and container stay readable the same way** |
| `global/enemy_ai/anchor_idle.gd` | `RefCounted`; `State { IDLE, NOTICING, COMBAT, RETURNING }`; `perceive_radius < lose_radius` (measured actor → **player**), `notice_time`, `home_radius`, `hold_combat`, `force_notice()`, `update(delta, actor_pos, target) -> int`. COMBAT → RETURNING the tick the player is beyond `lose_radius` (no delay, no search). **No anchor leash** | The single seam the lifecycle (R8, R9) can extend: 17 brains build one (below) |
| 17 brains using `AnchorIdle` (`assault/scenes/enemies/*/…_brain.gd`: swarm, razor, fighter, gatling, sniper, bomber, ram, missile corvette, support, mine layer, laser tender, twin drone, hacker, heavy gunship, carrier, fortress, dreadnought) | Each builds `AnchorIdle` in `_start()` only when `not budget.active and not start_engaged` (e.g. `fighter_brain.gd:454`); a `_tick_anchor_idle()` maps the returned state onto its own phases (IDLE / NOTICING / RETURNING appended) and protects its committed attacks (bursts, charges, salvos never interrupted) | Any new lifecycle state must be mapped in each brain, or be opt-in with a default that is bit-identical |
| `assault/scenes/enemies/dreadnought/dreadnought_brain.gd:742-756` | The only **search-like delay and anchor leash** in the code: HUNT → RETURNING after `lose_seconds` 4.0 beyond `lose_radius`, **or** hull > `hunt_leash_radius` 1400 from `patrol_anchor`; RETURNING ends only at home (no re-notice on the way — Ph12 decision: else a leashed hull flaps) | Precedent for R5/R9 and for leash hysteresis |
| `assault/scenes/enemies/carrier/carrier_brain.gd:335-370` | SCREEN never leaves the `leash_radius` 900 disc round the anchor (`_leashed()`); PANIC sets `anchor_idle = null` and never returns | Second leash precedent (a *positional clamp*, not a disengage) |
| `assault/scenes/enemies/space_fortress/fortress_brain.gd` | Combat zone `zone_radius` 600 round `patrol_anchor`; keeps phase and damage on return | Third precedent (a zone, not a leash) |
| `assault/scenes/enemies/carrier/carrier_hangars.gd:195-263` | Children spawned into `_host.get_parent()` (`EnemyContainer`), `start_engaged = true`, seeded from the carrier rng, own squad, announced on `EventBus.enemy_spawned_orphan`; caps 3 / 6; "never dock, and outlive the carrier" | **`start_engaged` ships build no `AnchorIdle`, so they never return: they fight forever** (R19). Encounter ownership must adopt them |
| `global/boss/escort_container.gd`, `boss_reinforcements.gd` | Fortress / Dreadnought escorts live in a lazily created `<boss>Escorts` sibling, freed on the boss's `tree_exiting`; announced on `boss_escort_spawned`, never `enemy_spawned_orphan`; Open Space cap 6 | Escorts already die with their boss; they still fight forever while it lives |
| `assault/scenes/enemies/laser_tender/laser_tender.gd:107-137` | `launch_pair()` adds two drones as siblings, emits `enemy_spawned_orphan`; docking frees them | Another child source an encounter must adopt |
| `assault/scenes/structures/turret_group/turret_group.gd` | Coordinator (never in `enemies`, never scored), spawns members deferred into its own parent, `enemy_spawned_orphan` each | Scene-placed site; a "near objective" encounter could place one |
| `global/systems/event_bus.gd:77,82` | `enemy_spawned_orphan(enemy: Node)`, `boss_escort_spawned(escort: Node, boss: Node)` | The hooks by which a director can adopt runtime children without each source knowing about encounters |
| `global/components/projectile_lifetime.gd` | `max_time`, `max_distance` (from the origin), `use_world_rect` (no-op in Open Space), `expire_now()`; arms lazily; never frees | R17 (`max_distance_from_player`) would be a fourth opt-in rule here |
| `assault/scenes/enemies/bonus_drone/` (`bonus_drone.gd`, `bonus_drone_config.gd/.tres`, `bonus_drone.tscn`, `ENEMY.md`) | `BonusDrone extends BaseEnemy`, **no brain, no mover** (rail-only: `EnemyPathMover` straight 560 px/s, `FREE_ON_DURATION` 4 s, from `level_1_director.gd:186-228`); 1 HP, `collision_damage` 0, no `ContactHitBox`, `score_value` 500, `counts_toward_wave_clear` / `counts_as_escape` false; art = `drone.png` gold-modulated, 1.5× | R11. Placed in Open Space as-is it would sit still (`base_enemy.gd:135` returns early with no brain). Assault behaviour must stay unchanged |
| `global/pickups/` (`PickupBase`, health/armor tanks, shield-up, boost-up, temp buffs, module / weapon unlockers, lore logs) + `PickupState` (`persistent_id`) | The only Open Space reward vocabulary. **No currency, credits or salvage system exists** (grep: nothing); `ScoreTracker` lives only in `level_1.tscn` | What a Salvage Drone can pay out (R11) |
| `open_space/scenes/entities/player/player_ship.gd`, `open_space_camera_rig.gd` | `max_speed` 420, `boost_exit_speed` 700 (decays to 420 in 0.7 s); camera zoom 1.0 at rest, `zoom_min` 0.85 at ≥ 400 px/s, −0.06 while boosting, 90 px lead; planet dwell zooms to 1.2. Viewport 1280×720 | Sizes "outside camera view" (R2): visible half-diagonal ≈ 734 px at rest, ≈ 864 at cruise, ≈ 930 boosting; + lead 90 → a ring ≥ ≈ 1050 px from the player is off-screen in every state |
| `global/enemy_ai/enemy_world.gd` | Mode lookup: `arena(tree)` non-null only in Assault; Open Space returns empty rects / null constraint | The director is Open Space-only; Assault never builds one |
| `global/hazards/hazards.gd:91` | `Hazards.container(tree)` = first node in group `hazard_container` | R21: a per-encounter hazard container would have to be found some other way (the lookup is global) |

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `global/enemy_ai/anchor_idle.gd` | The idle ↔ combat handover with perceive/lose hysteresis, `hold_combat` for squads, `force_notice()`. Extend (opt-in) rather than build a second lifecycle (Ph2 decision: "later families must use `AnchorIdle`") |
| `global/enemy_ai/target_info.gd` | `TargetInfo.player(tree)` (the only player lookup), `predicted_position(t)`, `intercept(from, speed) -> {ok, point, time}`, `aim_direction(from, speed, accuracy)` — `lead_target` already exists in substance (Ph3: "lead = `TargetInfo.aim_direction()`"); `line_of_sight()` for search reacquisition |
| `global/enemy_ai/steering.gd` | `seek`, `arrive`, `orbit`, `intercept(pos, target, speed, lookahead)` (Reynolds pursuit of the predicted position — the velocity form of `lead_target`), `hold_position`, `formation_slot(pos, vel, anchor, heading, slot_offset, speed, decel)` (**built in Ph2**), `break_contact` (**built in Ph4**), `separation` / `alignment` / `cohesion`, `clamped_lead_time`, `turn_toward`, `context_avoid`. **No `regroup`.** |
| `global/enemy_ai/enemy_mover.gd` | Request wrappers for every primitive (`formation_slot(anchor, heading, slot_offset, speed)` at `:210`, `intercept(target, speed, lookahead)` at `:178`); a new primitive needs a wrapper here too |
| `global/enemy_ai/squad_controller.gd` | Role board with `members()`, `set_engaged`/`is_engaged`, `update_target`; event-driven, weak membership. An encounter can hold one per squad it spawns, exactly as `_spawn_fighter_squad()` does today |
| `global/enemy_ai/engagement_budget.gd` | The Assault-only "time to leave" (inactive in Open Space, `remaining()` = INF). Shows the pattern of a mode-gated helper with a no-op in the other mode |
| `sector_hub.gd` spawners | The uniform spawn recipe (seed + anchor + squad before `add_child`) the director's spawner must keep **bit-for-bit** for the existing groups if their seeds are to survive |
| `test_sector_hub_patrol.gd` helpers | `_interactable_points()`, `_clearance_violations()`, `_element_radius()`, `_patrol_groups()`, the sweep functions — reuse for a director-wide clearance gate (R18) instead of writing a second one |
| `tests/helpers/enemy_ai_harness.gd` | `open_space()` / `assault()` harnesses (build from a label; never `use_parameters([HARNESS.open_space(), …])` — the default-argument leak) |
| `PickupBase` scenes under `global/pickups/scenes/` | Ready-made payouts for the Salvage Drone (health / shield / temp buff); `persistent_id` + `PickupState` if a payout must be once-only |
| `ContactProfile` (`Mode.NONE`), `StateLight`, `BaseEnemy.counts_toward_wave_clear` / `counts_as_escape` | A non-hostile, non-counting BaseEnemy (the Support Ship already runs `ContactProfile` NONE) |
| `EventBus.enemy_spawned_orphan` / `boss_escort_spawned` | Adoption hooks for runtime children (carrier hangars, tender pairs, turret members, boss escorts) |
| `Steering.break_contact` + the Sniper / Missile Corvette break-off phases | "Tactical retreat" already exists per family (R7); the encounter adds re-entry, not a second retreat |

## Conventions that constrain this

- **Open Space is the source of truth; Assault never runs a director.** The mode is declared by the world (`EnemyWorld.arena(tree)`); everything here must be inert
  when an `ArenaCamera` provider exists (as `EngagementBudget` and `AnchorIdle` already are). Assault spawning stays `WaveManager`'s (Ph15 owns its migration).
- **Design-unit coordinates are Assault-only.** Open Space positions are raw world px; nothing here may use `ArenaCamera.WORLD_SCALE` (no `ArenaCamera` reference under `global/`).
- **`EnemyMover` is the single writer** of an AI enemy's `velocity` / `rotation` / `move_and_slide()` (`test_enemy_mover_single_writer.gd` sweeps every `*_brain.gd` and
  `global/enemy_ai/*.gd`). A director, an encounter or a lifecycle helper may only *request* (set `patrol_anchor`, call `force_notice()`, etc.) — never move a ship.
  Placement before `add_child()` (`global_position = …`) is the sanctioned exception the hub already uses.
- **Brains tick on physics from `BaseEnemy._physics_process`; clocks are accumulated `delta`, no `Timer`, randomness only from a seeded rng** (`brain.rng`; the hub's
  local `patrol_seed` rng). A director's clocks follow the same rule, and its placement rng must be seedable so tests are deterministic (R14).
- **Configs are flat** `@export_group` fields (`test_config_instance_isolation.gd`); encounter *definitions* are not enemy configs, but if they are `Resource`s with arrays they
  must not live in a `ShipConfig`. Loaded resources are shared — **never write to a `load()`ed object**.
- **Signals are declared with their arity**; anything per-frame or per-hit prints only behind `OS.is_stdout_verbose()` (`test_signal_emit_arity.gd`; gate output < 1 MiB).
- **Every projectile has exactly one owner** (pool or self-free). Persistent ordnance (mines) outlives its ship by design; cleanup of an encounter must not free pooled
  rounds out from under a live pool, and must decide what happens to an encounter's persistent mines.
- **Rails suspend brains** (`suspend_ai()`); not relevant in Open Space (no `EnemyPathMover` there) but a Salvage Drone must not reuse the Assault rail.
- **Appending, not reordering, rng draws** has been every phase's rule for the hub ("appended after draw N so every earlier seed is unchanged"); the seed rows of
  `test_sector_hub_patrol.gd` pin it.
- **Enemies that fly in both modes live under `assault/scenes/enemies/`** until Ph15 moves `BaseEnemy` (the invariant gates sweep that directory; a new enemy
  directory there fails the roster-completeness guards until added to each roster).
- **Never call a boss a "station"** (Fortuna Space Station is a mission trigger). Never hand-type a `uid://`.
- **Gate time:** GUT ≈ 222.3 s at the Ph12 close against the 240 s ceiling (escalation line 237 s); `scripts/gate-time.sh` before/after any awaiting test; rules 1–4 of
  `tests/README.md` → *Gate time* are the only ways to buy room.

## Dependencies and blast radius

- **`sector_hub.gd` / `.tscn`**: the spawn moves out of the hub script. Six test files load the hub scene (`test_sector_hub_patrol.gd`, `test_hub_log_placement.gd`,
  `test_module_unlock_sources.gd`, `test_weapon_unlock_sources.gd`, `test_boost_upgrade_source.gd`, `test_open_space_camera_wiring.gd`); only the first reads the patrol.
- **`AnchorIdle`** is shared by 17 brains and by `test_sector_hub_patrol.gd`, every family's hub-idle rows and the dual-mode suites. Any change must be opt-in and
  default bit-identical, or touch every brain and re-pin every hub-idle row.
- **Brains' `start_engaged`** (17 brains + `DefenseTurretBrain`'s export): the escort / child path. Changing how children disengage changes the Carrier, fortress
  and Dreadnought Open Space reinforcement rows (`test_carrier_hangars.gd`, `test_fortress_reinforcements.gd`, `test_dreadnought_reinforcements.gd`).
- **`ProjectileLifetime`** is used by every enemy round, rocket, mine and the sniper shot; a new rule must default off.
- **`BonusDrone`**: level 1 places it through `level_1_director.gd`; `test_enemy_contact_damage.gd` documents its `no_hitbox` exception; the Support Ship's ward filter
  rows use a real Bonus Drone. A salvage variant must not change the Assault scene's numbers.
- **Docs**: `docs/architecture/modules/open_space.md` §3.1 / §3.3 (rewritten), `global.md` (enemy_ai additions), `docs/enemy-roster.md`, `CLAUDE.md` key conventions,
  `bonus_drone/ENEMY.md`, each brain's `ENEMY.md` "Hub idle" paragraph if the lifecycle changes it.

## Risks, edge cases, testing requirements

- **Leash flapping** at the leash edge (Ph12 hit it and fixed it with "RETURNING ends only at home"). Any leash needs a disengage threshold > re-engage threshold and a
  no-re-notice rule on the way home.
- **Kiting exploit**: a leashed enemy that returns at full health is a free reset for the player; a leash that is too short makes enemies trivially escapable; too long
  re-creates the Dreadnought "dragged into a neighbour's fight" gap.
- **Squad split by the leash**: `hold_combat` keeps a squad fighting while any member is engaged; a leash must act on the encounter (or the squad) as a unit, or one
  member returns while its mates hold it in COMBAT forever.
- **Committed attacks** (bursts, charges, salvos, the Dreadnought ram, the tender's LAUNCH) are never interrupted by RETURNING today; a leash must keep that rule.
- **Spawning in view / inside geometry**: "outside camera view" must hold at every zoom and with the 90 px lead (≥ ≈ 1050 px); a spawn point must also clear
  `MissionTrigger`s, the pickup bench, the player spawn and hazards (R18), or a pack appears on top of a dwelling player.
- **Spawn points far from the player on an unbounded plane**: with no world bounds a "behind the player" spawn at boost speed lands in empty space; the director must
  clamp to a sector disc or accept it (R15).
- **Cleanup while engaged**: freeing ships the player is fighting is a visible pop; cleanup must only remove an encounter that is idle/out of range for a window.
- **Persistent mines and wrecks** after cleanup: mines (`EnemyMine` `placed`/persistent) and wrecks in `HazardContainer` outlive their encounter by design.
- **Runtime children** (carrier hangars, tender pairs, boss escorts, turret members) must be adopted by the encounter whose ship launched them, or they are orphans
  that never leash (R19).
- **Frame-0 behaviour**: the hub rows assert nobody perceives the player on frame 0 and the twin pair exists on frame 0 (`TwinLaserPairSpawn` stays a queued child for
  the frame).
- **Determinism**: placement must come from a seeded rng; per-draw seeds of existing groups should not move (the hub's append-only rule).
- **Gate time**: the hub file already costs ≈ 2.4 s; lifecycle rows must hand-tick (no real-physics waits) or run on the 8×/16× clock.
- **Tests that must exist (R14)**: budget caps (spawn and difficulty) refuse an over-budget spawn; each semantic position lands where stated relative to the player's
  heading/velocity (and off-screen for OUTSIDE_VIEW) with a boundary row; the leash disengages past it and re-engages only after home, with a flap boundary; the
  lifecycle sequence VISIBLE → FAR → SEARCHING → REENGAGE / RETURN; cleanup frees exactly the encounter's members and nothing else; no camera-edge despawn path
  remains in Open Space (a sweep, like the single-writer gates); the Salvage Drone does not count toward clearance, deals no contact damage and escapes on its timer;
  every existing hub sweep still covers every director-placed group (R18); Assault rows prove the director and the lifecycle extension are inert there.

## Open questions for the plan

1. **Persistent anchored groups vs dynamic encounters.** Do the 17 hub groups become *ambient encounter definitions* (same anchors, same seeds, owned by the director),
   and are dynamic player-relative encounters added on top? Or does the director replace the fixed rings with budget-driven spawns? (See `2-research.md` §3.1.)
2. **Activation / dormancy**: does a far encounter despawn (and rematerialise when the player returns), or stay alive but dormant? Does a killed group stay dead
   for the session, respawn on a timer, or come back on hub reload only?
3. **Where the lifecycle lives**: extend `AnchorIdle` (opt-in SEARCHING + anchor leash) vs an encounter-side supervisor that overrides `patrol_anchor` /
   `force_notice()`; per-brain mapping of a new state in 17 brains vs a default that reuses RETURNING motion.
4. **Leash measure**: actor → encounter anchor (IDEAS §33) and/or player → anchor; per-family radius or per-encounter; what overrides `hold_combat`.
5. **`start_engaged` children**: adopted by the launching ship's encounter (with a leash) or left fighting forever (today).
6. **Budgets**: what a "difficulty budget" means before Ph16's tiers (a threat-point cap on concurrent live members?) and what the "spawn budget" counts.
7. **Objective**: there is no objective system; does "near objective" mean a `MissionTrigger`, a scene-placed marker node (`EncounterObjective`), or the defended site?
8. **Salvage Drone**: its own scene + brain beside the Bonus Drone (shared art family) vs a mode switch on `BonusDrone`; what it pays (pickups), whether it flees,
   how long before it escapes, whether it needs a new sprite (generated with PixelLab under the `pixel-art-generation` skill) or a modulate variant.
9. **`regroup`**: a `Steering` primitive (arrive at a squad-relative point with cohesion) plus a `EnemyMover` wrapper; who calls it in this phase (the encounter's
   return / re-entry), given Ph14 owns squad messages.
10. **`lead_target`**: a thin named alias over `TargetInfo.intercept()` / `Steering.intercept()` or recorded as already satisfied (Ph3 decision 20).
11. **`max_distance_from_player`** projectile rule: build it (opt-in, Open Space) or record it as unnecessary.
12. **Per-encounter hazard container** (Ph6 suggestion): needed or not, given `Hazards.container()` is a global group lookup.
13. **Gate room**: whether a gate-room task is needed first (≈ 18 s headroom at the Ph12 close).
