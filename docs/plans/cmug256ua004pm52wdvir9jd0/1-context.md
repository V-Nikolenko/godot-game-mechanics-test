# Context — Enemy rework, phase 14: squad communication, idle profiles and emergent encounters

Research stage, task `cmug256uf004tm52w73qaz0r0`, epic `cmug256ua004pm52wdvir9jd0`, 2026-12-07. Code read at `08f6cf3` (`agent/auto-dev`, the Phase 13 close).
This file is *what exists*: the files involved, what can be reused, the conventions and gates that constrain the phase, the blast radius, and every
requirement the attached documents assign to it. `2-research.md` (same directory) has the scope check, the findings from shipped games, the candidate
approaches with their tradeoffs, starting numbers and the questions the plan must close.

Read before this: `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` (Phase 2 *SquadController / AnchorIdle*, Phase 3 deferred items, Phase 13 *planned*
and *as built*), `docs/epics-done/cmug256tu0045m52w1pbuu54i/REPORT.md`.

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `global/enemy_ai/squad_controller.gd` (296 lines) | `SquadController`, a `RefCounted` **role board** for one same-family squad: `Role { NONE, LEAD, FLANK_LEFT, FLANK_RIGHT, REAR }`, `Side`, `join/leave/role_of/members/member_index/member_count/rear_index/claim_side/release_lead/update_target/set_engaged/is_engaged`, shared fields `attack_window_open`, `rear_ring_angle`, `convergence_point/stage`, signal `role_changed(member, role: int)`. Event-driven, no clock, moves nothing; weak membership (`tree_exiting -> leave`) | The only coordination object today. Ph2 decision: "**Engagement is shared state, not a message bus**; Ph14 adds messages on top of it". It is **per family**: an `EncounterEntry.squad` key gives one board per key per encounter, so a sniper and two fighters never share one |
| `global/enemy_ai/anchor_idle.gd` (296) | `AnchorIdle`: the idle → combat handover (`State { IDLE, NOTICING, COMBAT, RETURNING }`) with perceive / lose hysteresis, `notice_time`, `hold_combat`, `force_notice()`, plus Ph13's opt-in lifecycle (`Lifecycle { IDLE, NOTICING, VISIBLE, FAR, SEARCHING, REENGAGE, RETURNING, LEASHED }`, `apply_tether`, `force_combat`, `engage_inbound`, `order_return`, `notify_damaged`, `hold_home`, `return_point`) | Ph2 rule: **every idle profile must use `AnchorIdle`**. It decides *when*; the brain decides the idle *motion*. The handover half of §18.5 already exists |
| `global/enemy_ai/encounter_tether.gd` (26) | Per-member lifecycle numbers, all "off" by default | The precedent for an opt-in per-member object set by the director before the first tick and inert elsewhere |
| `global/enemy_ai/enemy_brain.gd` (135) | Base brain: `rng_seed`, `actor`, `mover`, `attack`, `tether`, `new_anchor_idle()`, `return_home()`, `can_see_player()`, virtuals `tick / on_suspended / on_emp_started / accepts_tow` | Where a shared `post()` / `inbox` helper and an idle-tier hook would live. Its header lists the IDEAS §4 state vocabulary the message names map onto (REPOSITION, DISENGAGE, PANIC) |
| `global/enemy_ai/enemy_mover.gd` (342) | The single writer of enemy motion. `step()` every physics frame: hazard penalty, context avoidance, drift (`Hazards.penalty_at/around/accel_at`), `move_toward`, constraint, `move_and_slide`, facing. Wrappers `seek/arrive/orbit/formation_slot/regroup/boost/hold_position/…` | **Measured: ≈ 75 % of an idle ship's per-tick cost** (`2-research.md` §1.2). Any idle-cost rule that does not touch the mover saves little |
| `global/enemy_ai/steering.gd` (425) | Pure steering primitives (`orbit`, `spiral`, `corkscrew`, `formation_slot`, `separation/alignment/cohesion`, `turn_toward`, `regroup`, `ring_slot`, `lead_target`, `break_contact`, `context_avoid`) | Idle profiles (figure-eight, loop, escort ring) are new pure primitives here; no wander / lissajous exists |
| `global/enemy_ai/target_info.gd` (120) | `TargetInfo.player(tree)` (one `get_first_node_in_group(&"player")` + a fresh object per call), `position / velocity / facing`, `predicted_position`, `intercept`, `aim_direction`, `line_of_sight` | The only perception path (Ph1 rule). `PLAYER_BOOSTING` must be derived from it or from a duck-typed player query |
| `global/hazards/hazards.gd` | Static registry; `penalty_at / accel_at / around` each walk **every** registered node and call `hazard_info()` (no spatial index; `hazard_info()` reuses one object, it does not allocate) | The idle cost sink (21 hazards in the hub). A bit-identical pre-filter here is a candidate gate-time and idle-cost lever (rule 4) |
| `assault/scenes/enemies/base_enemy.gd:120-139` | `_physics_process`: `_brain.tick(delta)` then `_mover.step(delta)` every frame; only a rail (`_ai_suspended`) or an EMP window skips the brain. Line 120 deliberately never calls `set_physics_process(false)` | Where an idle think-rate would be applied, if it is applied outside the brain. No throttling / LOD exists anywhere (subagent sweep of `global/`, `assault/`, `open_space/`) |
| `assault/scenes/enemies/*/*_brain.gd` (20 brains) | Per-family decisions; 17 build an `AnchorIdle` via `new_anchor_idle()`; 13 have a near-copy `_tick_idle()` (solo or shared ring orbit at `idle_radius` / `idle_speed`); each has `signal phase_changed(new_phase: int)` and a phase enum that already names SEARCH / POSITION / ATTACK / REPOSITION / DISENGAGE moments | Message senders (a phase entry is the natural emit point) and receivers (a reaction = a bounded change of the next decision). Per-family idle table below |
| `open_space/systems/encounters/encounter.gd` (306) | One live encounter: a registry of members (`add_member`, `live_members`, `engaged`, `threat`, `tick_dwell`, `cleanup`); `tick()` runs after the members: unit leash (edge-triggered `order_return`, `hold_home`), unit re-engage (`force_notice` on calm mates), status; `_on_member_health()` re-engages wired members on a `Health` decrease | **Already an encounter-level reaction engine** for two "messages" (a mate noticed / a mate was hit). The natural owner of a message channel and of encounter-sensed messages (`ALLY_DAMAGED`, `ALLY_DESTROYED`, `PLAYER_BOOSTING`, `FORMATION_BROKEN`) |
| `open_space/systems/encounters/encounter_director.gd` (626) | Owns every Open Space encounter; ambient spawn (seed-stable), dynamic rolls under budgets (difficulty 30, 2 encounters, 12 dynamic / 48 owned members, type caps Carrier 1, Gunship 1, Sniper 2, Mine Layer 1), placement, cleanup, respawn, adoption of runtime children (`_with_capture`, `boss_escort_spawned`, meta `launched_by`), `spawn_at()` (budget-free seam), `try_spawn()` → `SpawnResult`; inert in Assault | Where encounter definitions are spawned, where a squad/channel is handed to each member before `add_child()` (`_spawn_instance()` sets `node.squad`), and where a reinforcement request ("Carrier arrives") would be served |
| `open_space/systems/encounters/encounter_catalog.gd` (308) | Static, code-built definitions: `hub_ambient()` (16 encounters, 17 entries, 22 seed draws — frozen), `hub_dynamic()` (scout 4.0, sniper_ambush 2.0, heavy_patrol 2.0, convoy 1.0 weights), `salvage_event()`, `tether_for()`, `BESPOKE_SCENES`, `UNIT_NOTICE_EXEMPT_SCENES`, `TYPE_CAPS` | §19's four patterns **already exist as data** (Ph13 t8); §37 combinations and the §42 composition would be appended here |
| `open_space/systems/encounters/encounter_definition.gd`, `encounter_entry.gd` | Immutable data: `Kind { AMBIENT, DYNAMIC, EVENT }`, entries (scene, count, squad key, `relative_to`, distance, spread, order), leash / grace / search / respawn / weight / `engage_on_spawn` | A role or reaction field per entry (e.g. "this entry answers TARGET_MARKED by flanking", "reserve until FORMATION_BROKEN") would be added here, append-only |
| `open_space/scenes/levels/sector_hub.gd` / `.tscn` | Builds the director; ring / bearing exports for every ambient anchor | Ambient groups are where idle profiles are *seen*; `test_sector_hub_patrol.gd` (frozen seeds, clearance sweeps) must stay green |
| `assault/scenes/enemies/carrier/carrier_hangars.gd` | Hangar door cycle; Open Space launches every `launch_period` while engaged under caps 3 / 6; children `start_engaged`, a `SquadController` per payload scene, meta `launched_by`, announced on `enemy_spawned_orphan`; **children never dock** (Ph10 t8); `emergency_deploy()` on PANIC | "Carrier arrives and launches another squad" (§42) and "escort circling a carrier" / "docking-undocking" (§18.5) touch it |
| `assault/scenes/enemies/laser_tender/` | `LaserTender.launch_pair()`, `recalls_drones()`, docking (`dock_radius`, `dock()` frees the drone), rearm clock | The only docking behaviour in the game (combat → dock) |
| `assault/scenes/enemies/defense_turret/mounts/turret_mount.gd:142,305` | `TurretMount.scan(delta)`: triangle sweep, `scan_arc_deg` 90, `scan_speed` 0.4 | "Turret scanning arcs" **already exist** on the Heavy Gunship, Carrier, Fortress, Dreadnought and the defense turrets |
| `global/systems/event_bus.gd` | Global signals; enemy-relevant: `enemy_spawned_orphan(enemy)`, `boss_escort_spawned(escort, boss)` | A global bus is the rejected alternative for squad messages (`2-research.md` §3.1) |
| `global/entities/player_base.gd`, `open_space/scenes/entities/player/player_ship.gd` | Player boost: `_boosting` (private), `boost_exit_speed` 700, `max_speed` 420, `cruise_speed()` (public, per ship), `boost_efficiency()` | No public "is boosting" query exists; the test harness player is a bare `CharacterBody2D` with only `velocity` |
| `tests/helpers/enemy_ai_harness.gd` | `open_space()` / `assault()` worlds with a fake player (`CharacterBody2D` in group `player`, test-set `global_position` / `velocity`) | Every message / idle / handover row is built on it; a velocity-based boost rule is testable here, a private-flag rule is not |
| `tests/integration/test_encounter_*.gd`, `test_anchor_idle.gd`, `test_encounter_tether.gd`, `test_sector_hub_patrol.gd`, `test_encounter_lifecycle_brains.gd` | Ph13's hand-ticked encounter worlds (`_world()`, `_tick()`, `_fight()` with `_expire_ordnance()` every 30 ticks), differential rows ("no tether = today's machine") | The shapes Ph14's rows copy; the differential-row pattern is how "no channel = bit-identical" is proven |

### Idle motion per family today (subagent sweep; line numbers in the brains)

| Family | Idle motion now | Config (shipped) | Perceive / lose / notice |
|---|---|---|---|
| Swarm Drone | Shared ring round `patrol_anchor`, member-index spacing, flock nudge (O(n²) over `squad.members()`) | `idle_radius` 140, `idle_speed` 0.6 | 380 / 620 / 0.35 |
| Razor Drone | **Irregular solo ring**: 2–4 s legs, r 160 ± 40, speed 0.5 ± 0.2, then brake 0.6 s / reverse / boost ×1.8 0.4 s (Ph2 signature) | 160 / 0.5 | 450 / 700 / 0.35 |
| Fighter, Gatling Interceptor | Shared ring (pair), offset ± 0.35 rad | 150 / 0.5 | 540 / 900; 560 / 900; 0.35 |
| Bomber, Sniper, Ram Corvette, Missile Corvette, Support Ship, Mine Layer | **Identical solo ring** (`idle_phase_offset + idle_speed·t`) — the copy-pasted shape | 150 (Mine Layer 160) / 0.5 | 650/1700, 700/1300, 600/1300, 720/1500, 600/1300, 650/1500; 0.35 |
| Hacker Frigate | Solo ring in `orbit_dir`, cw / ccw speed ratio (lopsided) | 160 / 0.45 | 760 / 1600 / 0.35 |
| Twin-Laser pair | Both drones 180° apart on `pair.idle_anchor`, leader advances the angle | 140 / 0.5 | 650 / 1500 / 0.35 |
| Laser Tender | Solo ring, re-anchored on entry; docks returning drones each tick; rearm clock | 160 / 0.5 | 700 / 1600 / 0.35 |
| Heavy Gunship | Solo ring + **every mount `scan()`s** in IDLE / NOTICING / RETURNING | 180 / 0.4 | 900 / 1500 / 0.6 |
| Carrier | CRUISE: slow ring (0.12 rad/s at r 220 ≈ 26 px/s) + mounts scan; hangars tick inactive | 220 | 1100 / 1800 / 0.6 |
| Space Fortress | Holds position, spins at `idle_spin_rate` 0.08, mounts scan | home 8 | 1400 / 2600 / 0.8 |
| Dreadnought | Heading-based circling at 50 px/s round `patrol_anchor` r 300, mounts scan; nulls `anchor_idle` in COMBAT | 300 | 1100 / 1800 / 0.8 |
| Defense turrets / emplacement | No `AnchorIdle`; own SCAN → NOTICING → ENGAGED, mounts scan, no mover | — | 900 / 1100 / 0.3 |
| Salvage Drone | No `AnchorIdle`; ring at 60 px/s r 80, flees on perceive | 80 | 700 / — |

**No escort circling and no idle docking exist.** The support ship's ESCORT is a combat tow; boss escorts and hangar children are `start_engaged`.

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `SquadController` | Role assignment, side claims (`claim_side`, first-claimant semantics), shared engaged flag, `attack_window_open` (the Ph2/Ph3 "lead commits → flanks answer once" pattern is already a one-message protocol). A same-family squad keeps it; a channel sits **above** it |
| `Encounter.tick()` (unit leash / unit re-engage) and `_on_member_health()` | An existing after-the-members tick with edge-triggered group reactions and Health wiring — the delivery point and the ALLY_DAMAGED source already exist (wired only for leashed / searching tethers today) |
| `EncounterDirector._spawn_instance()` | The one place every Open Space member gets per-encounter objects before `add_child()` (`squad`, `tether`, `patrol_anchor`, seed); a channel reference is one more line |
| `EncounterDirector._with_capture()` / `_adopt()` / `LAUNCHED_BY_META` | Hangar / tender / escort children already join their launcher's encounter, so they can join its channel too |
| `EncounterDirector.spawn_at(def, anchor)` | Budget-free spawn seam: the §42 acceptance row can spawn a composition without the pacing clock |
| `AnchorIdle` (+ `force_notice`, `hold_combat`, `notice_time`) | The idle → combat handover; a "natural handover" is a NOTICING blend, not a new state |
| `Steering.orbit / formation_slot / regroup / ring_slot / turn_toward / break_contact` and `EnemyMover` wrappers | Building blocks for loops, figure-eights, formation drift and escort rings; `turn_toward` is the Ph2-mandated way to curve a path (the mover's turn cap only turns the sprite) |
| Razor idle legs (`razor_drone_brain.gd:638-697`) | The reference idle profile: leg roll, brake, reverse, boost — the generalisation target |
| `TurretMount.scan()` | Turret scanning arcs (done) |
| `LaserTender` dock / `recalls_drones()` | The docking verb (combat side) |
| `CarrierHangars` (`door_changed`, caps, `emergency_deploy()`) | "Carrier launches another squad" exists; a message can pull a launch forward without new spawn code |
| `SupportShipBrain.best_candidate()` / `threat_score()` (hurt ally × kind × closeness) | "Support repairs the wounded fighter" already happens by score; `ALLY_DAMAGED` would only make it re-evaluate sooner |
| Fighter `PassKind { FLANK_LEFT, FLANK_RIGHT, FRONTAL, REAR }` and the `forced_pass_kind` test seam | "Fighters turn for a flank": a reaction is a *requested* pass kind for one pass (a production twin of the seam) |
| Sniper phases `BREAK_CONTACT / RELOCATE / SETTLE / AIM / LOCK / FIRE` (`aim_seconds` 1.3, `lock_seconds` 0.5) | `TARGET_MARKED` (LOCK entry or the first AIM) and `REPOSITION` (BREAK_CONTACT entry) emit points; "sniper disappears off-screen" is RELOCATE |
| Bomber / Mine Layer / Missile Corvette predictive planners (`predicted_drop_point`, `plan_pass`, `_aim_point` along the predicted path) | "Bomber drops mines across the retreat route" and "Corvette launches a predicted salvo" are existing behaviour; a reaction only changes *when* (start now) |
| `Steering.lead_target()` (Ph13, no consumer) | "Swarm predicts the new path" — a longer lead while the player boosts |
| `tests/helpers/enemy_ai_harness.gd`, Ph13 `_world()` / `_fight()` shape, `scripts/gate-time.sh` | Test worlds and gate measurement |

## Conventions that constrain this

- **Single writer of motion** (`test_enemy_mover_single_writer.gd`, empty allowlist): brains, `global/enemy_ai/*.gd` and the director / encounters never write
  `velocity` / `rotation` / call `move_and_slide()`. A channel, an idle profile helper or a reaction only *requests* through the mover.
- **Brain rules** (`enemy_brain.gd` header): clock = accumulated `delta` in `tick()` (no `Timer`, `create_timer`, `_process`); randomness only from `rng`;
  perception only through `TargetInfo`. An idle think-rate must be a tick counter / accumulator, never a timer.
- **Determinism and seeds:** `test_sector_hub_patrol.gd` pins the hub's 22 frame-0 draws and the container order; `test_encounter_dynamic.gd` pins the dynamic
  stream. A new draw for an idle profile must be taken *after* every existing draw of that brain (the Ph2 `phase_offset` / Ph3 `idle_phase_offset` precedent), or
  only when a profile other than today's ring is selected. Ambient definitions are append-only (`order`); a new ambient group must also enter `_patrol_groups()`.
- **Opt-in, bit-identical when off:** every Ph13 addition is inert without a tether (differential rows in `test_anchor_idle.gd`). The same shape is expected here:
  no channel → today's behaviour; profile RING → today's motion.
- **Assault:** the director and lifecycle are inert in Assault (gated by `test_open_space_no_camera_despawn.gd`); `AnchorIdle` is never built there (an
  `EngagementBudget` is). Assault squads exist (`WaveManager` builds `SquadController`s); Ph15 migrates Assault spawning. Level-1 density, deadline and exit gates
  (`test_level1_*`, `test_engagement_deadline.gd`) must not move.
- **Every phase changes ≥ 2 aspects; never interrupt a committed attack** (Ph13: LEASHED never interrupts a committed attack; brains enter RETURNING only when
  not bursting / charging). A message reaction obeys the same rule; telegraph promises (`accepts_tow()` false while telegraphed) stand.
- **Signal arity and logging** (`test_signal_emit_arity.gd`): a new `signal` declares exactly what it emits; anything per-tick prints only under
  `OS.is_stdout_verbose()`.
- **Gate time:** GUT `Time` 232.131 s at the Ph13 close; ceiling **240 s** (escalation 237 s). Rules in `tests/README.md` → *Gate time* (8× / 16× clocks,
  compute a replay once, drop bookkeeping, **rule 4: bit-identical production speed-ups with printed-figure and differential proofs**). Gate output well under
  1 MiB (Ph13 close: 457 545 bytes).
- **Docs:** structural changes go through `updating-project-docs` (module docs, `PROJECT.md`, per-entity `ENEMY.md`, `CLAUDE.md`).
- **Art:** an idle profile is motion only; any new tell (a light, a marker) reuses `StateLight` (IDEAS §21.1: one gameplay light per state, COMMIT white is
  exclusive to a real attack) — no new art is required by this scope.

## Dependencies and blast radius

- **`EnemyMover.step()`** is called by every brain-driven enemy in both modes. An idle-tier change to hazard sampling or avoidance touches every mover row
  (`test_enemy_mover.gd`, `test_context_avoidance.gd`, `test_hazards.gd`, the Ph6 well / drift rows, every level-1 replay). Only a bit-identical or a
  strictly-Open-Space-idle-gated change is safe.
- **`BaseEnemy._physics_process`** is shared by Assault; a think-rate gate there must be inert in Assault (no `AnchorIdle` there) and while not IDLE.
- **17 brains** would each gain a reaction hook and possibly an idle-profile call; 13 `_tick_idle()` copies could collapse into one helper. Each family's
  behaviour specs (`test_<family>.gd`, dual-mode rows) must stay green, so reactions must be off without a channel.
- **`Encounter` / director:** adding channel delivery to `Encounter.tick()` affects every Ph13 row that ticks encounters (they hand-tick members then
  `director.tick()`); delivery must not change lifecycle outcomes when no member reacts.
- **`EncounterCatalog`:** appending dynamic definitions changes the **dynamic roll** (weights) and so every pinned seeded dynamic row in
  `test_encounter_dynamic.gd` (`test_the_same_encounter_seed_reproduces_600_s`, the B1 / N1 sweeps). New definitions must either be appended with the existing
  roll unchanged (a separate table / weight 0 in the hub roll) or those pins must be re-derived deliberately.
- **`CarrierHangars`:** "children never dock" (Ph10 t8, re-affirmed Ph13) — an idle docking or escort-circling profile for hangar children contradicts it and
  must be stated in DECISIONS.
- **Player:** a public `is_boosting()` on `PlayerBase` subclasses touches both player ships (Assault `player_fighter.gd` has dash, not Shift boost).

## Risks, edge cases, testing requirements

- **Message storms / oscillation:** PLAYER_BOOSTING flips every time the player taps Shift; a reaction without hysteresis and a cooldown makes squads dither
  (Days Gone: dead-bands on shared values). Edge-trigger + minimum hold + per-receiver cooldown.
- **Reentrancy:** a message delivered synchronously inside the sender's tick runs the receiver's reaction before the receiver's own tick of that frame, so the
  outcome depends on child order. Delivery must be deferred to a defined point (after `Encounter.tick()`), read on the receiver's next tick.
- **Stale senders / freed members:** messages carry a sender that can be freed before delivery (`is_instance_valid` on read); a cleaned encounter's channel must
  drop everything (no leak, `scripts/check-test-leaks.sh`).
- **Committed attacks and telegraphs** must never be interrupted by a reaction (the sniper's LOCK, a ram charge, a corvette salvo, a Twin-Laser beam).
- **Determinism:** delivery order = join order; any reaction randomness from the receiver's `rng`, drawn only when a message arrives (so a channel-less run
  keeps its rng sequence).
- **Idle throttling vs perception latency:** at a 700 px/s boost, a 6-tick think interval is ≈ 70 px of approach before noticing; perceive radii are
  380–1400 px, so the latency must be bounded by a distance band (full rate inside `perceive_radius` × k).
- **Idle throttling vs hazards:** "hazards affect enemies according to their physical rules too" (IDEAS §3.2.5) — an idle ship drifting into a gravity well
  must still be dragged. Skipping sampling is only legal where no hazard can reach.
- **Cost measurement in tests** must be deterministic: count work (thinks, hazard samples, avoidance calls) rather than time it; a timing row would be flaky
  under the shared CI machine.
- **Testing requirements from the scope (§40 + epic):** message routing (sender → channel → receivers, scope = one encounter, no cross-encounter leak, no
  channel = bit-identical), the idle → combat handover per profile (no snap: velocity continuity at NOTICING → COMBAT), idle-cost gating (a far idle member does
  bounded work), and at least one scripted-free reproduction of the §42 chain; plus §40 rows "support ship changes target when ally dies", "squad reassigns
  leader", "formation recovery".
- **Gate room:** 232.1 s of 240 s. A §42 reproduction is a multi-ship, multi-second hand-ticked fight (Ph13's 15 s fights cost ≈ 1.2 s each with 3–4 ships);
  the phase cannot fit without first recovering time.

## Requirements from the attached documents

`IDEAS` = `docs/ideas/cmufkkgmx0001o02y6bnf52bq/ENEMIES_OPEN_SPACE_REWORK_IDEAS.md`; the epic text is the phase description in the work item.

| # | Requirement (quoted briefly) | Source |
|---|---|---|
| R1 | "a lightweight encounter-level communication system" | IDEAS §18 |
| R2 | messages `TARGET_MARKED`, `BEGIN_ATTACK`, `PLAYER_BOOSTING`, `ALLY_DAMAGED`, `ALLY_DESTROYED`, `RETREAT`, `REPOSITION`, `FORMATION_BROKEN` | IDEAS §18, epic |
| R3 | "This does not need a complex AI planner" / "There is no complex planner" | IDEAS §18, epic |
| R4 | "if the sniper marks the player, two fighters could temporarily attempt a flank while the sniper relocates" | IDEAS §18, epic |
| R5 | "The player then experiences a small tactical scenario instead of ten independent projectiles" | IDEAS §18 |
| R6 | "Every enemy family should have a lightweight idle movement profile that is cheaper and calmer than combat AI" | IDEAS §18.5, epic |
| R7 | distant enemies seen before an encounter "should feel like ships operating in the world, not objects waiting for a trigger" | IDEAS §18.5 |
| R8 | idle "driven by an anchor and local motion rather than random teleportation": anchor → soft orbit / drift / patrol → small variation → perception → combat | IDEAS §18.5 |
| R9 | patterns: slow orbit around a station; asymmetric patrol loop; figure-eight drift; short braking bursts; gentle formation drift; escort circling a carrier; docking / undocking; turret scanning arcs; Razor reversing orbit | IDEAS §18.5, epic |
| R10 | Razor signature: irregular orbit, accelerate / brake / reverse / "inspect nearby debris"; "transitions naturally into the full combat sequence instead of instantly snapping" | IDEAS §18.5 |
| R11 | "extending the Razor Drone handover from phase 2" to every family | epic |
| R12 | idle "should communicate faction identity"; "should not consume the same CPU budget as combat AI or attempt complex target reasoning when the player is far away" | IDEAS §18.5 |
| R13 | "Idle AI runs at a lower cost than combat AI and hands over naturally when the enemy perceives the player" | epic |
| R14 | encounter patterns as director definitions: scout (2 Swarm + 1 Razor), convoy (Carrier, 2 Fighters, Support, 2 Swarm), sniper ambush (Sniper, 2 flank Fighters, Mine Layer), heavy patrol (Heavy Gunship, Missile Corvette, 2 Fighters), with the role sentences ("Drones harass; Razor attempts the actual intercept", "Mine Layer closes escape routes, Fighters force movement, Sniper attacks from outside view", "Gunship controls space, Corvette launches rockets, Fighters chase the player out of safe angles") | IDEAS §19, epic |
| R15 | combinations authored as encounters: swarm + sniper; bomber + fighter; support + ram; carrier + sniper; gunship + swarm; missile corvette + fighter; carrier + support + drones, each with its stated rationale (e.g. "Destroying the support ship first reduces the carrier's ability to regenerate its escort force") | IDEAS §37, epic |
| R16 | the §42 chain — player boosts away → swarm predicts the new path → fighters turn for a flank → bomber drops mines across the retreat route → sniper disappears off-screen → corvette launches a predicted salvo → player turns back → Razor attacks from the previous blind side → Support repairs the wounded fighter → player kills Support → formation collapses → Carrier arrives and launches another squad — "without bespoke level scripts" | IDEAS §42, epic |
| R17 | "Once individual AI feels good, rebuild Open Space spawning around encounter compositions" | IDEAS §41 Phase 6 |
| R18 | behaviour tests: "support ship changes target when ally dies", "squad reassigns leader", "formation recovery", deterministic; mode compatibility where the behaviour exists in both modes | IDEAS §40 |
| R19 | tests cover message routing, the idle → combat handover, idle-cost gating, and at least one scripted-free reproduction of the target scenario | epic |
| R20 | §17 / §35 dynamic formation: "If F1 dies: F3 can become left flank … formation contracts … one ship may switch to attack role" | IDEAS §17, §35 (context for `FORMATION_BROKEN`) |
| R21 | §43 checklist questions this phase touches: "What does it do when the player boosts away?", "Does it become more interesting when combined with another enemy?", "Does destroying it change the encounter?" | IDEAS §43 (the audit itself is Ph17) |

Hand-overs from earlier phases that land here (DECISIONS.md):

| # | Item | Source |
|---|---|---|
| H1 | Cross-squad / cross-family attacker arbitration ("needs squad messages") | Ph3 deferred (lines ≈ 953, 1437) |
| H2 | REAR Gatlings "hold, never fire" in a squad of three — "Ph14 or a later level edit must decide" | Ph3 as built #13 |
| H3 | Cover for squad wingmen and squad-coordinated use of cover | Ph6 deferred |
| H4 | Squad use of minefields; encounter compositions with a Mine Layer | Ph7 deferred |
| H5 | Encounters around defense sites; squad use of beams; re-pairing lone Twin-Laser drones | Ph8 deferred |
| H6 | Hacker / jammer squad tactics ("pin the player in a field, mark-and-flank"); enemy bodies blocking LOS ("Ph19, maybe Ph14") | Ph9 deferred |
| H7 | Dormancy / streaming of far ambient groups (IDEAS §18.5) | Ph13 deferred |
| H8 | Encounter-level damage reactions beyond `notify_damaged` | Ph13 deferred |
| H9 | The hub Dreadnought counted engaged only within 1500 px while hunting; dragged into a neighbour's fight ("Ph14 / Ph16 may revisit") | Ph12 / Ph13 |
| H10 | A player who boosts away drags an inbound encounter past its leash and it goes home unseen ("intended; no re-anchor on contact") | Ph13 gaps |

## Open questions for the plan

Collected and argued in `2-research.md` §5; the short list: channel owner and delivery point; facts vs orders vs tokens; which families react to which
messages (and which deliberately do not); the `PLAYER_BOOSTING` rule; the `FORMATION_BROKEN` rule; how "Carrier arrives" is served inside the 30-point
budget; idle-profile helper vs per-brain code and the per-family profile table; the idle-cost lever(s) and how a test measures them; whether hangar children
dock (a Ph10 decision change); how the new §37 definitions enter the dynamic roll without moving pinned seeds; the gate-room task.
