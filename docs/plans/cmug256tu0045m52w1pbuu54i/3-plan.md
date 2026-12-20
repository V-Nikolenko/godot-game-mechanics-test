# Enemy rework, phase 13: Open Space EncounterDirector and encounter-owned enemy lifecycle

Plan stage, task `cmug256u2004dm52w1sw6sgez`, epic `cmug256tu0045m52w1pbuu54i`, 2026-12-04, **revision 4** (answers the round-3 CHANGES_REQUESTED review in
`4-review.md`, B-R3 and m1–m7, and the owner's CHANGES_REQUESTED; revision 3 answered round 2, N1–N7; revision 2 answered round 1, B1–B4 / M1–M11; see §9). Built on `1-context.md` (requirements R1–R21, what exists) and `2-research.md` (scope check S1–S18, findings F1–F8,
options, starting numbers) in this directory. Code read at `dba4e67` / `cdffb6d` (`agent/auto-dev`).

## Summary for the owner

- **For the player:** the hub's 17 patrols stay where they are, but each now belongs to an *encounter*. A group that loses you chases a moment longer,
  searches where it last saw you, then goes home and spreads out round its post; dragged too far from home it gives up as a unit and does not flap at the
  edge, but a ship you shoot on its way home turns and fights back. Away from the planets and the pickup bench, new encounters now arrive on their own (a scout pair, a sniper ambush with flankers and a mine layer, a
  heavy patrol, a carrier convoy), ahead of you, on your flanks or behind you, always outside the camera view, never on a planet or pickup, and paced so
  they do not pile up. Carrier launches and boss escorts go home and are cleaned up with their encounter. A new optional **Salvage Drone** (the Bonus
  Drone's family with a cargo pod) idles ahead, flees, warps out unless you keep hitting it, and drops one or two pickups when killed; it never fights.
- **Built:** an encounter director (definitions, spawn and difficulty budgets, world anchors, active list, cleanup), semantic spawn positions, a
  search / leash / re-engage lifecycle in the shared idle helper, the `regroup` and `lead_target` movement primitives, and the Salvage Drone with a sprite.
- **Left out:** squad messages (phase 14), Assault spawning (15), difficulty tiers (16; one Normal value here), a Salvage off-screen marker (17), a
  "too far from the player" projectile rule and per-encounter hazard containers (not needed; recorded), streaming far groups in and out.
- **Risks:** the hub migration must keep every patrol seed and position (a 75-row gate); 13 brains get a two-line edit; an encounter that comes to
  you must not give up as soon as one ship overshoots you (its leash covers the whole fight round you, pinned by a 15 s fight test); pacing, leash and
  the drone chase are judgement numbers that need a playtest; about 10 s of the gate's ~15 s time headroom is budgeted (no extra speed-up task).
- **A deviation from your spec:** nothing spawns closer than 1200 px (outside the camera view), so its 500 px flank / 1000 px rear examples become 1300–1400 px.
- **Your choices (default in brackets):** (1) Do destroyed hub patrols come back when you are far away? [Yes, after 150 s out of sight; the fortress,
  Dreadnought and Carrier never do until the hub reloads.] (2) Dynamic encounters in the hub this phase? [Yes, only beyond 2000 px of the hub centre;
  first after 45 s, then every 90–150 s.] (3) Does a ship that gives up the chase keep its damage? [Yes.] (4) A new sprite for the Salvage Drone? [Yes.]
  (5) How much engaged threat blocks a new encounter? [30 points: a convoy (25) fits, a boss (30) blocks.]

## For every task

- **Mode.** Everything in this phase runs in **Open Space only**. The director exists only where `SectorHub` builds it; `EncounterDirector.tick()` is a
  no-op while `EnemyWorld.arena(tree) != null`; `AnchorIdle` is never built in Assault (`budget.active`), so an `EncounterTether` is inert there. Assault
  spawning stays `WaveManager`'s (Ph15). Raw world px only: never `ArenaCamera.WORLD_SCALE` or design units here.
- **Names (new).** `EncounterTether` (`global/enemy_ai/encounter_tether.gd`, `RefCounted`), `AnchorIdle.Lifecycle` (append-only `{ IDLE, NOTICING, VISIBLE,
  FAR, SEARCHING, REENGAGE, RETURNING, LEASHED }`), `AnchorIdle.hold_home`, `EnemyBrain.tether`, `EnemyBrain.new_anchor_idle()`, `EnemyBrain.return_home()`,
  `Steering.regroup()` / `ring_slot()` / `lead_target()`, `EnemyMover.regroup()` / `lead_target()`, `ShipConfig.threat_cost`. Under `open_space/systems/encounters/`:
  `EncounterDirector` (Node; `spawn_ambient()`, `try_spawn()`, `spawn_at()`), `Encounter`, `EncounterDefinition`, `EncounterEntry` (RefCounted data),
  `EncounterCatalog` (static tables; `tether_for()`, `threat_of()`, `reach_of()`), `SpawnPlacement` + `PlacementContext`, `EncounterObjective` (marker Node2D,
  group `encounter_objective`). Salvage: `assault/scenes/enemies/salvage_drone/` (`SalvageDrone extends BaseEnemy`, `SalvageDroneBrain`, flat `SalvageDroneConfig`).
- **Enums are append-only**: `AnchorIdle.State`, `AnchorIdle.Lifecycle`, `SpawnPlacement.RelativeTo { PLAYER_AHEAD, PLAYER_BEHIND, PLAYER_LEFT, PLAYER_RIGHT,
  ABOVE, BELOW, ANCHOR, OUTSIDE_VIEW, OBJECTIVE }`, `EncounterDefinition.Kind { AMBIENT, DYNAMIC, EVENT }`, `Encounter.Status { ACTIVE, CLEARED, CLEANED,
  ENDED }`, `EncounterDirector.SpawnResult { SPAWNED, NO_PLAYER, PACING, SAFE_ZONE, CONCURRENCY, LIVE_CAP, TYPE_CAP, THREAT, NO_PLACEMENT }`.
- **Default is bit-identical.** A brain with `tether == null` behaves exactly as today (every family's existing rows stay green **without edits**).
  `AnchorIdle` with no tether applied has `track_grace = 0`, `search_seconds = 0`, `leash_radius = 0`, `hold_home = false` and runs today's four transitions.
- **The hub keeps its seeds.** The 17 ambient groups (**16 encounters holding 17 entries**: Ram and Support share one) are reproduced by the director in the
  same order with the same 22 `_next_seed()` draws from the `patrol_seed` rng, the same anchors (read from `SectorHub`'s ring/bearing exports, which stay),
  the same `SquadController` sharing, and the same container (`$EnemyContainer`). Dynamic encounters, respawns and the Salvage event draw from a **separate**
  rng seeded by `SectorHub.encounter_seed` (0 = randomize). `tests/integration/test_sector_hub_patrol.gd` must stay green with no edit to any assertion.
- **Ships live flat in `EnemyContainer`.** Encounter membership is a registry, never a parent node (`BulletPool` resolves its container as the ship's
  grandparent; a per-encounter parent would free rounds and mines with the encounter). The director node is a child of the hub, never of the container.
- **Single writer.** The director and encounters never write `velocity` / `rotation` / call `move_and_slide()`; they set `global_position` only before
  `add_child()`, set brain fields before the first tick, and call `AnchorIdle` methods (`force_notice()`, `order_return()`, `notify_damaged()`, `hold_home`).
  `test_enemy_mover_single_writer.gd` sweeps `global/enemy_ai/*.gd` and every `*_brain.gd`. Members are found duck-typed: brain =
  `member.get_node_or_null("Brain")`, idle helper = `brain.get("anchor_idle")` (all 17 brains name it so).
- **Clocks.** Accumulated `delta` only (no `Timer` / `create_timer`); `EncounterDirector.tick(delta)` is the public clock (`_physics_process` calls it unless
  `manual_tick`); seeded rngs only; signals declared with their arity; per-tick prints behind `OS.is_stdout_verbose()`; gate output well under 1 MiB.
- **The 13 "plain-shape" families** (RETURNING is a plain `mover.arrive(patrol_anchor, speed)`): swarm drone, razor drone, fighter, gatling interceptor,
  sniper, bomber, ram corvette, missile corvette, support ship, mine layer, laser tender, hacker frigate, heavy gunship. They get search, leash and
  regroup. The **bespoke** scenes — Carrier, Space Fortress, Dreadnought, Twin-Laser Drone (and `TwinLaserPairSpawn`) — keep their own return / leash rules
  in **every** encounter: tethers are built **per member** by `EncounterCatalog.tether_for(scene_path, encounter, slot_index, slot_count)`, which gives a
  bespoke scene an all-default tether (leash 0, grace 0, search 0, `engage_on_spawn` false, `slot_count` 1) whatever its encounter's numbers; children
  of the all-bespoke ambient Carrier / Fortress / Dreadnought encounters thus get zeros too and just return on `lose_radius`.
- **Leash is per encounter instance** (`Encounter.leash_radius`): AMBIENT = the definition's; DYNAMIC / EVENT with a non-zero definition leash = min(max(the
  definition's, farthest non-bespoke member spawn point from the anchor + 800, anchor → player at spawn + the members' largest `lose_radius` + 300), 4500), so
  no member is leashed on its first tick **nor while fighting round where the player was**. Every DYNAMIC / EVENT anchor lies 1200–2000 px from the player.
  **Unit leash (edge-triggered):** `Encounter.tick` calls `order_return()` on the other members only on the tick a member **enters** LEASHED (never
  every tick, so a member that damage re-engaged is not re-leashed until it crosses the leash again), and holds members that reach home IDLE
  (`hold_home`) until no member is LEASHED; both act only on members whose own tether has `leash_radius > 0` (bespoke members are never touched).
- **Damage re-engage wiring** (`Encounter.add_member`): only for a tether with `leash_radius > 0` or `search_seconds > 0`; listens to the member's
  `Health.amount_changed` and acts only on a decrease (modular-part hits reach the root `Health`); looks up `brain.get("anchor_idle")` when the signal
  arrives and skips a null one (built lazily on the first tick; nulled by the Dreadnought in HUNT and the Carrier in PANIC). A hit on one wired member
  calls `notify_damaged()` on **every** wired live member at that member's own position, so a group under fire answers together.
- **Child capture** (an orphan announced while the director is inside its own spawn call belongs to that encounter) is built by t5 for `spawn_ambient()`
  (route 1); t6 adds routes 2–4; t8 (`try_spawn` / `spawn_at`) and t9 (respawn) wrap their spawn calls in the same `_with_capture()` helper.
- **Threat costs** (`ShipConfig.threat_cost`, Scoring group; full table in §2.6): swarm 1 … heavy gunship 10, carrier 16, both bosses 30; 0 = non-combatant
  (bonus drone, salvage drone), never budgeted.
- **Key numbers** (judgement unless noted; px / s): view floor 1200 (overrides the spec's 500 / 1000 example distances, recorded); dynamic spawn distance
  1300–1600, anchor ≤ 2000 from the player; sector radius 6000 round the hub origin; safe radius 2000; no-search disc 1000; OBJECTIVE only round an objective
  within 2500 of the player; member reach = `idle_radius` + `perceive_radius`, largest dynamic 1320 (Carrier 220 + 1100); track grace 2.0; search 5.0;
  re-engage notice × 0.5; definition leash = clamp(max non-bespoke `lose_radius` + 800, 1800, 3000); re-engage-on-damage inside 0.75 × leash; regroup slot spacing min(90, 0.6 × home_radius); difficulty budget 30; max 2 dynamic encounters, 12 dynamic members, 48 owned members; first dynamic 45 s, interval
  90–150 s, relax 40 s, retry 5 s; cleanup dwell 30 s once the player is beyond the encounter's largest member reach + 1200 (not its leash); ambient
  respawn 150 s.
- **Tests.** GUT, `tests/`; build harnesses from `tests/helpers/enemy_ai_harness.gd` (`HARNESS.open_space()` / `assault()` by label, never inside
  `use_parameters([...])`). Hand-tick behaviour rows (`set_physics_process(false)` and call `_physics_process(DT)` / `tick()`); real physics only where a
  row needs collisions, on the 8×/16× clock. Read `tests/README.md` (save sandbox, signal-arity trap, `LevelDirector` leak trap, Gate time) first.
- **Gate time.** GUT ≈ 222.3 s at the Ph12 close, ceiling 240 s; escalate past a 237 s two-run mean or 1.5× the task's allotment (its test section). Allotments
  sum to **10.0 s** (≈ 232.3 s, no gate-room task). Run `scripts/gate-time.sh` before / after any task adding awaiting or looping rows; report both.
- **Every task** runs `bash /agent/verify.sh` green before it ends, logs any deviation a later task depends on under this phase's section of
  `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md`, never hand-types a `uid://` (leave references UID-less), and never calls a boss a "station".

## 1. Problem

Open Space today has one spawn path: `SectorHub._spawn_patrol()` places 17 anchored groups (about 25 ships, 22 seeded draws) on frame 0 and never touches
them again. A group that loses the player turns round the same tick and flies straight back to one point; a group dragged far from home has no limit
except its own `lose_radius`; a Carrier's launched drones and fighters and a boss's escorts fight forever (they skip the idle helper); nothing ever
arrives later, nothing is ever cleaned up, and a killed patrol is gone until the hub reloads. The sector beyond the patrol rings is empty. There is no
notion of "ahead of the player" or "outside the camera" for a spawn, and the Bonus Drone's family has no Open Space role.

After this phase the hub has an encounter director: every ship is owned by an encounter with a world anchor; enemies chase, lose you, search, re-engage
or go home and regroup, and give up as a unit past a leash; new encounters arrive by semantic placement under spawn and difficulty budgets and are
cleaned up once you are long gone; and the Salvage Drone is an optional reward event.

## 2. Design

### 2.1 Scope check and decisions against earlier phases

Re-validated against the code and the Ph1–Ph12 as-built notes (detail: `2-research.md` §1):

| Scope item | Status in the code | This phase |
|---|---|---|
| §32 EncounterDirector, semantic positions | nothing exists | built (§2.7–§2.12) |
| §3.3 / §33 lifecycle, leash, retreat and re-entry | `AnchorIdle` has IDLE / NOTICING / COMBAT / RETURNING, no search, no leash; per-family retreats exist (Ph4 `break_contact`) | opt-in `AnchorIdle` extension (§2.3); re-entry = encounter-level regroup + unit re-engage (§2.4, §2.7) |
| §38 scrap camera-edge despawning, Open Space | already true: no Open Space enemy is freed by camera, screen or distance | a guard test (§2.16) + cleanup as the only non-death removal (§2.12) |
| §3.2 `formation_slot` | built in Ph2 (`Steering.formation_slot`, `EnemyMover.formation_slot`) | nothing |
| §3.2 `regroup`, `lead_target` | not built (`lead_target` was "satisfied by `TargetInfo.aim_direction()`", Ph3 decision 20) | thin primitives (§2.4); `regroup` gets a consumer (`return_home`) |
| §2 / §38 Salvage / Emergency Cache Drone | Bonus Drone is rail-only (no brain); Open Space has no currency | a new brain-driven entity paying out pickups (§2.13–§2.15) |
| §41 Phase 6 / Ph2 hand-over "keep an equivalent clearance check" | 75-row `test_sector_hub_patrol.gd` | ambient groups reproduced bit-identically (§2.8) + a runtime and gate clearance check for dynamic spawns (§2.10) |
| Runtime children (Ph3 / Ph10 / Ph11 / Ph12 hand-overs) | carrier children and escorts fight forever | adopted by the launcher's encounter; they go home on losing the player, and search / leash only where that encounter has a leash (a dynamic convoy), never round the hub's all-bespoke Carrier, Fortress or Dreadnought (§2.9) |
| §19 encounter patterns | unauthored | four dynamic definitions as data (§2.11) |
| §12 `max_distance_from_player`, Ph6 "a `HazardContainer` per encounter" | every projectile has `max_time` + `max_distance`; wrecks self-free | **not built**, recorded (§2.17) |

**Earlier decisions this phase changes (logged in DECISIONS.md):**
- Ph1 roadmap put `regroup` in Ph14; this phase's own scope moves it here (encounter regrouping needs it). Ph14 still owns squad *messages*.
- Ph2 "the hub patrol is spawned by `SectorHub._spawn_patrol()`": the method stays as a one-line delegate; the director spawns.
- Ph10 t8 "carrier children never dock and outlive the carrier": they still outlive it, but are now members of its encounter and go home to its
  anchor. The hub Carrier's encounter is all-bespoke (leash / grace / search 0), so its children get a zero tether: they return on losing the player
  (`lose_radius`) and never search or leash; a dynamic convoy Carrier's children get the convoy's leash, grace and search. Only a dynamic encounter's
  cleanup frees them; ambient encounters are never cleaned.
- Ph12 "RETURNING ends only at home" is generalised: a **leashed** member ends RETURNING only at home and ignores perceive re-notice and squad
  `force_notice()` on the way; an ordinary (lose-radius) return still re-notices as today.

### 2.2 Architecture and file map

```
SectorHub (open_space/scenes/levels/sector_hub.gd)            keeps every ring/bearing export, patrol_seed, squad_size
 ├── EncounterDirector  (code-built in _ready(), child of the hub)
 │     ├── encounters: Array[Encounter]      active list (AMBIENT, DYNAMIC, EVENT)
 │     ├── spawn budget / difficulty budget / pacing clocks
 │     └── listens: EventBus.enemy_spawned_orphan, EventBus.boss_escort_spawned
 ├── EnemyContainer     every ship, flat (unchanged)
 ├── HazardContainer, TacticalSpace, MissionTriggers, pickups (unchanged)
 └── EncounterObjective (new scene node at the derelict site, group encounter_objective)

Encounter (RefCounted)       definition, anchor, status, members[], tether per member, unit leash / unit re-engage
EncounterTether (RefCounted) per-member lifecycle settings handed to the brain before its first tick
AnchorIdle (RefCounted)      per-brain lifecycle state machine; reads its tether's numbers
```

| Path | New / changed |
|---|---|
| `global/enemy_ai/anchor_idle.gd` | changed: lifecycle extension (§2.3) |
| `global/enemy_ai/encounter_tether.gd` | new (§2.3) |
| `global/enemy_ai/enemy_brain.gd` | changed: `tether`, `new_anchor_idle()`, `return_home()` (§2.3, §2.4) |
| `global/enemy_ai/steering.gd`, `enemy_mover.gd` | changed: `regroup`, `ring_slot`, `lead_target` (§2.4) |
| 13 plain-shape brains + carrier / fortress / dreadnought / twin brains | changed: factory call; plain ones also `return_home` (§2.5) |
| `global/resources/ship_config.gd` + 26 `*_config.tres` | changed: `threat_cost` (§2.6) |
| `open_space/systems/encounters/*.gd` | new: director, encounter, definition, entry, catalog, placement, objective (§2.7–§2.12) |
| `open_space/scenes/levels/sector_hub.gd` / `.tscn` | changed: delegates to the director; new exports `encounter_seed`, `dynamic_encounters`; `EncounterObjective` node (§2.8, §2.10) |
| `assault/scenes/enemies/carrier/carrier_hangars.gd`, `laser_tender/laser_tender.gd` | one line each: `child.set_meta(&"launched_by", <launcher>)` (§2.9) |
| `assault/scenes/enemies/salvage_drone/` | new entity (§2.13); art in `assault/assets/sprites/enemies/salvage_drone/` (§2.15) |

### 2.3 The lifecycle: `AnchorIdle` extension and `EncounterTether`

`AnchorIdle` (`global/enemy_ai/anchor_idle.gd`, Ph2) stays the single idle → combat seam (Ph2 rule "later families must use `AnchorIdle`"). It gains
**opt-in** fields; with all of them at their defaults it runs exactly today's four transitions. `update()` keeps returning `State` (`IDLE, NOTICING,
COMBAT, RETURNING`) as an int, so no brain's phase enum changes; the richer view is `lifecycle()`.

**`EncounterTether`** (`global/enemy_ai/encounter_tether.gd`, `class_name EncounterTether extends RefCounted`), plain fields, written by the director before
the member's first tick, never by the brain:

| Field | Default (= off) | Meaning |
|---|---|---|
| `leash_radius` | 0.0 | actor → `AnchorIdle.anchor` distance beyond which the member is LEASHED; 0 = no leash |
| `track_grace` | 0.0 | seconds a COMBAT member keeps pursuing after the target passes `lose_radius` (FAR) |
| `search_seconds` | 0.0 | seconds spent at the last known position before going home; 0 = no search |
| `reengage_notice_factor` | 1.0 | `notice_time` multiplier for a NOTICING entered from SEARCHING or by damage (REENGAGE); director sets 0.5 |
| `engage_on_spawn` | false | the member starts inbound (below) |
| `slot_index`, `slot_count` | 0, 1 | regroup ring slot (§2.4) |
| `no_search_center`, `no_search_radius` | ZERO, 0.0 | a disc where the member never tracks or searches (the director sets the hub origin, 1000) |

**New `AnchorIdle` API** (all append-only; `State` and `_init` signature unchanged):

- `apply_tether(t: EncounterTether) -> void` — copies the numbers; called once by `EnemyBrain.new_anchor_idle()`.
- `lifecycle() -> int` — `Lifecycle { IDLE, NOTICING, VISIBLE, FAR, SEARCHING, REENGAGE, RETURNING, LEASHED }`:
  VISIBLE = COMBAT with the target within `perceive_radius`; FAR = COMBAT with it beyond `perceive_radius` (the hysteresis band) or inside the track
  grace; REENGAGE = NOTICING entered from SEARCHING or by damage; SEARCHING and LEASHED report `State.RETURNING` from `update()`; REENGAGE reports NOTICING.
- `return_point() -> Vector2` — `last_known` while SEARCHING; else `anchor + Steering.ring_slot(slot_index, slot_count, slot_spacing)` (equals `anchor`
  with no tether: `slot_count` 1 gives `Vector2.ZERO`). `slot_spacing = min(90.0, 0.6 * home_radius)`.
- `is_searching() -> bool`, `is_leashed() -> bool`, `last_known: Vector2`.
- `force_combat()` — any state → COMBAT (for an adopted `start_engaged` child, §2.9).
- `engage_inbound()` — IDLE → NOTICING with `_inbound = true` (§2.11): while inbound, COMBAT does not drop on `lose_radius`; inbound ends the first tick
  the target is within `lose_radius`, or after 20 s (`INBOUND_MAX_SECONDS`). The leash still applies.
- `order_return()` — any state except IDLE → LEASHED (the encounter's unit leash). No-op without a tether leash. `Encounter` calls it only on the
  tick another member **enters** LEASHED (edge-triggered, §2.7), never every tick, so a member that `notify_damaged()` re-engaged stays engaged until it
  crosses its own leash again.
- `notify_damaged(actor_pos: Vector2)` — from SEARCHING, RETURNING or LEASHED: → REENGAGE only when `leash_radius == 0` or the actor is within
  `0.75 × leash_radius` of `anchor`; ignored in every other state. It is called only by `Encounter` (on a `Health` decrease of this member **or of any
  wired mate**, each called with its own position, and only for a tether with `leash_radius > 0` or `search_seconds > 0`), never by a brain, so a bespoke (all-default tether) member is never re-engaged by damage.
- `force_notice()` — unchanged from IDLE / RETURNING; **from SEARCHING** it enters REENGAGE (NOTICING with `notice_time × reengage_notice_factor`), so a
  squad mate engaging pulls a searching member back in; a **no-op while LEASHED**.
- `hold_home: bool` (default false) — written only by `Encounter` (the unit leash, §2.7), never by a brain. While true, IDLE ignores `perceive_radius`
  and `force_notice()` (a member that is already home stays IDLE), and `order_return()` from IDLE stays a no-op. The encounter sets it on every member
  **whose tether has `leash_radius > 0`** while any live member is LEASHED and clears it the first tick none is, so a member home early does not cycle IDLE → NOTICING → LEASHED → IDLE every
  few ticks while a mate is still flying home; the group then notices together. IDLE ignores `notify_damaged()` as before, so a hit does not lift it.

**Transitions** (in `update(delta, actor_pos, target)`; order matters):

1. **Leash first** (only `leash_radius > 0`): in NOTICING / COMBAT / SEARCHING / REENGAGE, `actor_pos` beyond `leash_radius` of `anchor` → LEASHED. This
   overrides `hold_combat`. LEASHED moves like RETURNING; it ignores `perceive_radius` and `force_notice()`; it ends only within `home_radius` of `anchor`
   (→ IDLE, flag cleared) — the Ph12 anti-flap rule. `notify_damaged()` is the only early exit (rule above).
2. COMBAT, `hold_combat` false, target beyond `lose_radius`, not inbound: with `track_grace > 0` and the target outside the no-search disc → stay COMBAT
   (FAR) for `track_grace` s (re-entering `lose_radius` cancels the grace); then, with `search_seconds > 0`, → SEARCHING with `last_known` = the target's
   position at that tick (if `last_known` lies beyond `0.9 × leash_radius` of the anchor it is pulled onto that circle; if it lies inside the no-search
   disc, skip SEARCHING); otherwise → RETURNING. With no tether: today's immediate RETURNING.
3. SEARCHING: target within `perceive_radius` → REENGAGE (NOTICING with `notice_time × reengage_notice_factor`); after `search_seconds` (counted from
   entry, arrival or not) → RETURNING.
4. RETURNING (ordinary) and IDLE: exactly as today (perceive → NOTICING; home → IDLE), except that IDLE with `hold_home` true does not notice.

Committed attacks stay protected the way they are today: brains map `State.RETURNING` onto their RETURNING phase only when not bursting / charging
(e.g. `fighter_brain.gd` `_tick_anchor_idle`: `if phase != Phase.RETURNING and not is_bursting()`), and this is unchanged.

**`EnemyBrain` additions** (`global/enemy_ai/enemy_brain.gd`):

```gdscript
## Set by the encounter director before the first tick; null everywhere else (Assault, tests, scene-placed enemies).
var tether: EncounterTether = null

## Every brain builds its AnchorIdle through this (replaces AnchorIdle.new(...)): identical arguments, plus the tether.
func new_anchor_idle(anchor: Vector2, perceive: float, lose: float, notice: float, home: float) -> AnchorIdle

## The RETURNING request of a plain-shape brain (replaces mover.arrive(patrol_anchor, speed)).
## idle == null or no tether -> mover.arrive(fallback, speed)  (bit-identical)
## searching -> mover.arrive(idle.last_known, speed)
## tether with slot_count > 1 -> mover.regroup(idle.anchor, idle.slot_index, idle.slot_count, idle.slot_spacing, speed)
## else -> mover.arrive(idle.anchor, speed)
func return_home(idle: AnchorIdle, fallback: Vector2, speed: float) -> void
```

`new_anchor_idle()` applies `tether` (if any) and, if `tether.engage_on_spawn`, calls `engage_inbound()`. It does nothing else.

### 2.4 Movement primitives: `regroup`, `ring_slot`, `lead_target`

In `global/enemy_ai/steering.gd` (pure static functions, like every primitive there) and request wrappers in `global/enemy_ai/enemy_mover.gd` (the
`formation_slot` wrapper at `enemy_mover.gd:210` is the pattern: `request_velocity(Steering.x(_pos(), _vel(), ..., _decel()))`):

- `Steering.ring_slot(index: int, count: int, spacing: float) -> Vector2` — `Vector2.ZERO` for `count <= 1`, else `Vector2.RIGHT.rotated(TAU * index /
  count) * spacing`.
- `Steering.regroup(pos, vel, anchor, index, count, spacing, speed, decel) -> Vector2` — `arrive(pos, vel, anchor + ring_slot(index, count, spacing),
  speed, decel)`: members fan out on a ring round the anchor instead of stacking on one point. `EnemyMover.regroup(anchor, index, count, spacing, speed)`.
- `Steering.lead_target(pos, target: TargetInfo, speed, t_min, t_max) -> Vector2` — seek toward `target.intercept(pos, speed).point` when `ok`, else toward
  `target.predicted_position(clamped_lead_time(pos.distance_to(target.position), speed, t_min, t_max))`; `Vector2.ZERO` with no target.
  `EnemyMover.lead_target(target, speed, t_min, t_max)`. **No consumer migrates** (the fighters keep `TargetInfo.aim_direction()`); it completes §3.2.

`regroup`'s consumer this phase is `EnemyBrain.return_home()` (§2.3).

### 2.5 Brain migration

Mechanical, default bit-identical. For every brain that builds an `AnchorIdle` (the 17 listed by `grep -rn "AnchorIdle.new" assault`):
replace `AnchorIdle.new(` with `new_anchor_idle(` (same arguments).

For the **13 plain-shape families** (swarm `swarm_drone_brain.gd:602`, razor `:720`, fighter `:533`, gatling `:340`, sniper `:277`, bomber `:320`,
ram `:333`, missile corvette `:296`, support `:277`, mine layer `:379`, laser tender `:395`, hacker `:322`, heavy gunship `:486`; line numbers at
`dba4e67`): replace the RETURNING `mover.arrive(patrol_anchor, <speed>)` with `return_home(anchor_idle, patrol_anchor, <speed>)`, keeping each family's
own speed expression. The Carrier (`carrier_brain.gd:327`, `:362`), the Space Fortress, the Dreadnought and the Twin-Laser Drones keep their own return
code: only the factory line changes.

**Adopted `start_engaged` children** (the swarm drone, fighter and gatling interceptor are the only families any launcher spawns: carrier hangar
payloads, fortress and Dreadnought escorts). Their `_start()` changes from `if not budget.active and not start_engaged:` to:

```gdscript
if not budget.active and (not start_engaged or tether != null):
    anchor_idle = new_anchor_idle(...)          # same arguments as today
    if start_engaged:
        anchor_idle.force_combat()              # fights at once, no IDLE entry; now it can lose the player and go home (search / leash only if its tether has them)
    else:
        <today's IDLE entry, unchanged>
```

With `tether == null` the condition is today's. A brain whose RETURNING is entered from a phase that `start_engaged` skipped must still reach its idle
ring at home (the `_enter_calm()`-style reset each brain already runs on IDLE / RETURNING entry covers it).

### 2.6 Threat cost

`global/resources/ship_config.gd`, Scoring group, after `counts_as_escape`:

```gdscript
## The encounter director's difficulty weight for one live ship of this type (EncounterDirector difficulty budget). 0 = non-combatant (never budgeted).
@export var threat_cost: int = 0
```

Set in each shipped `*_config.tres` (text edit, one line, no UID touched) to this table: swarm 1, razor 2, fighter 2, laser_emitter 2, shield_generator 2,
power_source 1, gatling 3, support 3, twin drone 3, defense_turret 3, jamming_structure 3, pulsed_jammer 3, sniper 4, bomber 4, ram 4, laser_tender 4,
missile corvette 5, mine layer 5, sector_jammer 5, hacker frigate 6, heavy_emplacement 6, hacker disruptor 7, heavy gunship 10, carrier 16, space
fortress 30, dreadnought 30; bonus drone and salvage drone 0; `bonus_drone_config.tres` keeps 0 (the line
may be omitted). `ShipConfig` stays flat (`test_config_instance_isolation.gd`). The director reads a scene's cost once through
`EncounterCatalog.threat_of(scene: PackedScene) -> int` (instantiate off-tree, read `node.config.threat_cost`, free, cache by `resource_path`); a
`TwinLaserPairSpawn` scene counts `2 × twin_laser_drone_config.threat_cost`.

### 2.7 Encounter definitions, the catalog and the `Encounter` object

All under `open_space/systems/encounters/`. **Definitions are code-built immutable data** (the `WaveBuilder` precedent): no hand-written nested `.tres`
(the UID rules), diffable, unit-testable. Nothing writes to a definition after the catalog builds it.

`EncounterEntry` (RefCounted): `scene: PackedScene`, `count: int = 1`, `squad: StringName = &""` (non-empty: every member of every entry with the same key in one encounter shares one `SquadController`, set
as `node.squad` before `add_child()`), `relative_to: int = SpawnPlacement.RelativeTo.ANCHOR`, `distance: float = 0.0`, `spread_deg: float = 30.0`,
`order: int = -1` (AMBIENT only: global draw order, §2.8).

`EncounterDefinition` (RefCounted): `id: StringName`, `kind: Kind { AMBIENT, DYNAMIC, EVENT }`, `entries: Array[EncounterEntry]`, `anchor: Vector2`
(AMBIENT: fixed world point), `anchor_rule: int` + `anchor_distance: float` + `anchor_spread_deg: float = 40.0` (DYNAMIC / EVENT: where the anchor is placed, §2.10; the convoy uses 160), `leash_radius`,
`track_grace`, `search_seconds`, `respawn_seconds` (AMBIENT; 0 = never), `weight: float` (DYNAMIC roll), `engage_on_spawn: bool`,
`func threat() -> int` (sum of `threat_of(entry.scene) × entry.count`), `func member_count() -> int`.

`EncounterCatalog` (static): `hub_ambient(hub: Node) -> Array[EncounterDefinition]` (§2.8), `hub_dynamic() -> Array[EncounterDefinition]` (§2.11),
`salvage_event() -> EncounterDefinition` (§2.14), `threat_of(scene)` (§2.6), `reach_of(scene) -> float` (config `idle_radius` + `perceive_radius`, read off-tree
and cached by `resource_path` like `threat_of`; a `TwinLaserPairSpawn` reads its drone's; 0 for a config with neither), `max_lose_of(scenes: Array) ->
float` (the largest `lose_radius` over the **non-bespoke** scenes, read as `leash_for` reads it; 0 when all are bespoke), `leash_for(scenes: Array) -> float` = `clamp(max(lose_radius of each
**non-bespoke** scene's config) + 800, 1800, 3000)` (reading `config.lose_radius`, or the brain's export where the family keeps it there, as the swarm and
razor do; 0 when every scene is bespoke), `TYPE_CAPS := { "<scene path>": cap }` (carrier 1, heavy gunship 1, sniper 2, mine layer 1; live **dynamic**
members per scene), and:

- `BESPOKE_SCENES: PackedStringArray` — the scene paths of the Carrier, Space Fortress, Dreadnought, Twin-Laser Drone and `TwinLaserPairSpawn`: families
  that keep their own return / leash rules in **every** encounter.
- `tether_for(scene_path: String, enc: Encounter, slot_index: int, slot_count: int) -> EncounterTether` — the **only** place a member's tether is built. A
  bespoke scene gets `EncounterTether.new()` unchanged (leash 0, grace 0, search 0, `engage_on_spawn` false, `slot_count` 1) whatever `enc`'s numbers;
  any other scene gets `enc.leash_radius`, the definition's `track_grace` / `search_seconds` / `engage_on_spawn`, `reengage_notice_factor` 0.5, the
  no-search disc (director `origin`, 1000) and the slot. So the convoy's Carrier never gets the convoy's leash or search.

`Encounter` (RefCounted):

| Member | Meaning |
|---|---|
| `definition`, `anchor: Vector2`, `status: Status { ACTIVE, CLEARED, CLEANED, ENDED }` | `anchor` is the definition's (AMBIENT) or the placed point (DYNAMIC / EVENT) |
| `leash_radius: float` | set once before any member is added. AMBIENT: `definition.leash_radius`. DYNAMIC / EVENT: `leash_for_placement(points)` (below) |
| `reach: float` | set once at creation: the largest `EncounterCatalog.reach_of(scene)` over the definition's scenes (config `idle_radius` + `perceive_radius`; ≤ 1320 px this phase). Used by the dwell cleanup and the ambient respawn (§2.12), never by the leash |
| `static leash_for_placement(def_leash: float, anchor: Vector2, points: Array[Vector2], player_pos: Vector2, max_lose: float) -> float` | `points` = the placed spawn points of the **non-bespoke** members; `player_pos` = the player's position at spawn; `max_lose` = `EncounterCatalog.max_lose_of()` over the definition's scenes. Returns `min(max(def_leash, max(anchor.distance_to(p)) + LEASH_SPAWN_MARGIN, anchor.distance_to(player_pos) + max_lose + LEASH_FIGHT_MARGIN), DYNAMIC_LEASH_MAX)` with `LEASH_SPAWN_MARGIN` 800, `LEASH_FIGHT_MARGIN` 300 and `DYNAMIC_LEASH_MAX` 4500; returns `def_leash` unchanged when it is 0 (the Salvage event) or `points` is empty. The **spawn term** keeps every member un-leashed on its first tick; the **fight term** keeps a member that fights within its `lose_radius` of where the player was (plus 300 px for an overshoot during the 2 s track grace) inside the leash |
| `add_member(node: Node2D, tether: EncounterTether, adopted: bool)` | registers. **Damage wiring:** only when `tether.leash_radius > 0` or `tether.search_seconds > 0`, connects the member's `Health` (`node.get("health")`, else `node.get_node_or_null("Health")`) `amount_changed(current_health)` to a handler that keeps the last value per member and, on a **decrease** only, resolves `brain.get("anchor_idle")` of **every** wired live member at that moment and calls `notify_damaged(<that member's own global_position>)` on each non-null one (the group answers together; each re-engages only inside its own 0.75 × leash). The member's tether is stored with it (`hold_home` and the leash order read `tether.leash_radius`). Root `Health` is where modular-part hits land (`ModularHull` forwards `hull_share`), so a part hit counts; a bespoke member (all-default tether) is never wired |
| `live_members() -> Array[Node2D]` | prunes freed nodes (`is_instance_valid`, not queued for deletion) |
| `combat_alive() -> int` | live members whose `counts_toward_wave_clear` is true (the Salvage Drone is false) |
| `engaged() -> bool` | any live member whose `anchor_idle.lifecycle()` is NOTICING, VISIBLE, FAR, SEARCHING or REENGAGE; a member with no `anchor_idle` counts as engaged while within 1500 px of the player |
| `threat() -> int` | sum of live members' `config.threat_cost` |
| `tick(delta, player: TargetInfo)` | (1) **unit leash, edge-triggered** (review B-R3): the encounter keeps `_leashed_last` (instance ids of members LEASHED at the end of the previous tick). If a live member `is_leashed()` now and its id is **not** in `_leashed_last` (it *entered* LEASHED since the last tick), call `order_return()` on every other live member whose tether has `leash_radius > 0` (null-checked `anchor_idle`; a no-op from IDLE). It is **never** re-issued on later ticks, so a member that `notify_damaged()` moved to REENGAGE is not pulled back while a mate is still LEASHED; it is ordered home again only if it, or another member, newly enters LEASHED (the 0.75 × leash damage hysteresis keeps that from flapping). Then, while any live member is LEASHED, set `hold_home = true` on every member whose tether has `leash_radius > 0` (review m7: never on a bespoke member, so the convoy's Carrier keeps its own rules); the first tick none is, set `hold_home = false` on them (a member home early stays IDLE until the last one is home). Finally `_leashed_last` = the ids LEASHED now (after the orders, so an ordered member is not itself an edge next tick); (2) **unit re-engage**: if any member went IDLE / RETURNING / SEARCHING / LEASHED → NOTICING / REENGAGE this tick, call `force_notice()` on every other calm member (calm = IDLE, RETURNING or SEARCHING; `force_notice()` is a no-op while LEASHED); (3) status: no combat member left and at least one existed → CLEARED (EVENT: no live member → ENDED) |
| `cleanup()` | `queue_free()` every live member (adopted ones included); status CLEANED. Persistent mines, wrecks and in-flight rounds are left alone (§2.12) |

Members' `patrol_anchor` is always the encounter anchor; each member gets its own tether from `EncounterCatalog.tether_for()` with `slot_index` = its
join order and `slot_count` = the definition's `member_count()` (adopted children: `slot_count` 1, they arrive on the anchor; bespoke scenes always 1).

### 2.8 The director's ambient spawn and the hub migration

`EncounterDirector` (`open_space/systems/encounters/encounter_director.gd`, `class_name EncounterDirector extends Node`):

```gdscript
@export var manual_tick: bool = false            # tests tick it by hand
@export var dynamic_enabled: bool = true
@export var encounter_seed: int = 0              # dynamic / respawn / event stream; 0 = randomize
func setup(container: Node2D, reward_parent: Node2D, origin: Vector2 = Vector2.ZERO) -> void
func spawn_ambient(defs: Array[EncounterDefinition], patrol_seed: int) -> void   # synchronous, frame 0
func tick(delta: float) -> void
func encounters() -> Array[Encounter]
func encounter_of(node: Node) -> Encounter
func try_spawn(def: EncounterDefinition) -> int  # SpawnResult (§2.11)
func spawn_at(def: EncounterDefinition, anchor: Vector2) -> Encounter   # §2.11: no budget checks; try_spawn's last step and the test seam
```

**`spawn_ambient()`** reproduces `SectorHub._spawn_patrol()` exactly: one local `RandomNumberGenerator` seeded with `patrol_seed` (`randomize()` when 0);
every entry of every definition is visited in ascending `order`; for each ship: instantiate → `global_position = anchor` → brain `rng_seed =
_next_seed(rng)` (non-zero: `s if s != 0 else 1`) → `brain.patrol_anchor = anchor` → `brain.tether = <tether>` → `node.squad = <shared squad>` when
`entry.squad` → `container.add_child(node)` → `encounter.add_member(...)`. A `TwinLaserPairSpawn` entry is seeded on the spawner (one draw), added, and
`spawn_pair()` is called at once (the director **captures** the two drones it announces on `enemy_spawned_orphan`, §2.9). Same order and draws:

| order | Encounter id | Entry | Anchor (hub export) | leash / grace / search | respawn |
|---|---|---|---|---|---|
| 0 | `swarm` | swarm drone × `squad_size` (4), squad | `patrol_ring_radius` @ `swarm_anchor_bearing_deg` | `leash_for`, 2.0, 5.0 | 150 |
| 1 | `razor` | razor drone | `patrol_ring_radius` @ `razor_anchor_bearing_deg` | same rule | 150 |
| 2 | `fighters` | fighter × 2, squad | `shooter_ring_radius` @ fighter bearing | same | 150 |
| 3 | `gatlings` | gatling × 2, squad | `shooter_ring_radius` @ gatling bearing | same | 150 |
| 4 | `sniper` | sniper | `specialist_ring_radius` @ sniper bearing | same | 150 |
| 5 | `bomber` | bomber | specialist ring @ bomber bearing | same | 150 |
| 6 | `ram_support` | ram corvette | specialist ring @ ram bearing | same (one leash for both) | 150 |
| 7 | `missile_corvette` | missile corvette | `missile_corvette_ring_radius` @ its bearing | same | 150 |
| 8 | `ram_support` | support ship (same encounter as order 6) | ram anchor | — | — |
| 9 | `mine_layer` | mine layer | mine-layer ring @ bearing | same | 150 |
| 10 | `laser_tender` | laser tender | tender ring @ bearing | same | 150 |
| 11 | `twin_pair` | `TwinLaserPairSpawn` | twin ring @ bearing | 0 / 0 / 0 | 150 |
| 12 | `hacker` | hacker frigate | hacker ring @ bearing | same rule | 150 |
| 13 | `heavy_gunship` | heavy gunship | heavy ring @ bearing | same rule | 150 |
| 14 | `carrier` | carrier | carrier ring @ bearing | 0 / 0 / 0 | 0 (never) |
| 15 | `space_fortress` | space fortress | fortress ring @ bearing | 0 / 0 / 0 | 0 |
| 16 | `dreadnought` | dreadnought | dreadnought ring @ bearing | 0 / 0 / 0 | 0 |

(Draws: 4 + 1 + 2 + 2 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 = 22, as pinned by `_expected_seeds()`.) Ambient tethers come from
`EncounterCatalog.tether_for()`: `engage_on_spawn` false, `reengage_notice_factor` 0.5, `no_search_center` = the director's `origin`, `no_search_radius`
1000. The "0 / 0 / 0" rows are the **definition's own** `leash_radius`, `track_grace` and `search_seconds` (so those three encounters' instance
`leash_radius` is 0); their members are bespoke and get the all-default tether anyway. Their runtime children (carrier launches, fortress and
Dreadnought escorts) get the same zeros from `tether_for()` (§2.9): they return on `lose_radius` and never search or leash.

**Capture (route 1 of §2.9), built here:** the director keeps `_capturing: Encounter` (null outside a spawn call) and a private helper
`_with_capture(enc: Encounter, spawn: Callable)` that sets it, runs `spawn`, and clears it. `setup()` connects `EventBus.enemy_spawned_orphan` to
`_on_orphan(enemy)`, which in this task does only: if `_capturing != null` → `_adopt(enemy, _capturing)` (add as member with `tether_for(enemy's
scene_file_path, …, slot 0, count 1)`, `patrol_anchor` = the encounter anchor, before its first tick); otherwise ignore (t6 adds the other routes to the
same handler). `spawn_ambient()` runs each `TwinLaserPairSpawn`'s `spawn_pair()` inside `_with_capture()`. Later spawn paths (`try_spawn`, respawn,
the Salvage event) must use `_with_capture()` too.

**`SectorHub` after migration** (`open_space/scenes/levels/sector_hub.gd`): every ring / bearing / `patrol_seed` / `squad_size` export stays (the test
reads them); new exports `encounter_seed: int = 0` and `dynamic_encounters: bool = true`. `_ready()` builds `EncounterDirector.new()` (name
`"EncounterDirector"`, `encounter_seed` and `dynamic_enabled` copied), adds it as a **child of the hub** (not the container), calls `setup($EnemyContainer,
self)`, then `_spawn_patrol()`, which is now `director.spawn_ambient(EncounterCatalog.hub_ambient(self), patrol_seed)`. The per-group `_spawn_*` methods
and the scene preloads move into the catalog / director. The header comment keeps the placement history (Ph2–Ph12 ring notes).

**Assault inertness:** `tick()` returns at once when `EnemyWorld.arena(get_tree()) != null`; `spawn_ambient()` is never called outside the hub.

### 2.9 Ownership of runtime children

The director connects `EventBus.enemy_spawned_orphan(enemy)` and `EventBus.boss_escort_spawned(escort, boss)` in `setup()` and disconnects on exit. Every
adopted child is added with `encounter.add_member(child, tether, adopted = true)` and, **before its first tick** (both signals are emitted synchronously
right after `add_child()`; brains build `AnchorIdle` lazily in `_start()` on the first tick), gets `brain.patrol_anchor = encounter.anchor` and
`brain.tether = EncounterCatalog.tether_for(child.scene_file_path, encounter, 0, 1)` (the encounter's leash / grace / search for a swarm / fighter /
gatling child; the all-default tether for a twin drone), with `engage_on_spawn` then set to **false** (a `start_engaged` child enters COMBAT through
`force_combat()`, never inbound). Attribution, first match wins:

1. **Capture**: while the director is inside its own spawn call for encounter E (`spawn_ambient`, `try_spawn`, a respawn), every orphan belongs to E
   (the twin pair spawner's drones). Built by t5 (`_capturing`, `_with_capture()`, `_on_orphan()` in `encounter_director.gd`); t8 and t9 wrap
   `try_spawn` and the respawn in `_with_capture()`. **This task (t6) adds routes 2–4** to the same `_on_orphan()` handler (capture is still checked
   first) plus the `boss_escort_spawned` connection.
2. `boss_escort_spawned(escort, boss)` → `encounter_of(boss)`.
3. An orphan with meta `&"launched_by"` (`EncounterDirector.LAUNCHED_BY_META`) → `encounter_of(child.get_meta(&"launched_by"))`. Two sources set it,
   one line each, before the emit: `carrier_hangars.gd` `_spawn()` (`child.set_meta(&"launched_by", _host)`) and `laser_tender.gd` `launch_pair()`
   (`drone.set_meta(&"launched_by", self)`).
4. Anything else (asteroid shards, turret-group members, fence posts, scene-placed sites) is ignored, as today.

Effects: carrier drones / fighters and boss escorts (swarm, fighter, gatling, §2.5 `force_combat` path) now lose the player and go home to the
encounter anchor instead of fighting forever. **What else they do depends on their encounter's numbers** (review m3): the hub's ambient Carrier, Space
Fortress and Dreadnought encounters are all-bespoke with leash / grace / search 0, so `tether_for()` gives their children leash 0, grace 0, search 0:
they return as soon as the player passes their `lose_radius`, never search, are never leashed and are never damage-wired (a leash round the
Dreadnought's anchor would recall its escorts while it hunts far from home, so this is intended). A dynamic convoy's Carrier sits in an encounter with
an instance leash, grace 2.0 and search 5.0, so its children search, leash and are damage-wired like the escorts. Only a dynamic encounter's cleanup
frees children (ambient encounters are never cleaned); they keep `start_engaged`'s immediate combat and the launchers' caps. Launched twin
drones are members (cleanup, clearance) but keep the tender's recall rule (no `AnchorIdle` for a launched drone). An adopted child never changes its
launcher's behaviour and a child whose encounter is CLEARED stays a member until it dies or the encounter is cleaned.

### 2.10 Semantic spawn placement

`open_space/systems/encounters/spawn_placement.gd`: `class_name SpawnPlacement`, pure static functions over a `PlacementContext` and an rng; no tree
access inside (the director fills the context), so every case is unit-testable.

`PlacementContext` (RefCounted): `player: TargetInfo`, `origin: Vector2` (hub centre), `sector_radius` 6000, `view_floor` 1200, `interactables:
Array[Vector2]` (every `MissionTrigger`, `PickupBase` child of the hub and the player spawn point, the same walk as `test_sector_hub_patrol.gd`'s
`_interactable_points()`), `objectives: Array[Vector2]` (group `encounter_objective`), `objective_max_player_distance` 2500,
`anchor_max_player_distance` 2000 (the farthest a DYNAMIC / EVENT **anchor** may lie from the player, so its fight stays inside its leash), `anchor: Vector2` (the
encounter's, once placed), `other_anchors: Array[Vector2]` (**the anchor of every active encounter, the 17 ambient ones included**, so a dynamic
encounter never lands on the Hacker's or the Mine Layer's post), `encounter_separation` 1200, `hazard_infos: Array` (from `Hazards.around(point, 400)`
gathered by the director), `hazard_pad` 200.

**Directions** (`RelativeTo`): **ahead** = `player.velocity.normalized()` when `|velocity| >= 60`, else `player.facing` (IDEAS §5.6; the camera rig leads by
velocity too); **behind** = −ahead; **left / right** = ahead rotated −90° / +90° (screen-left / screen-right of travel); **ABOVE / BELOW** = world
`Vector2.UP` / `Vector2.DOWN`; **ANCHOR** = around `ctx.anchor`; **OUTSIDE_VIEW** = any bearing round the player; **OBJECTIVE** = around the nearest
`ctx.objectives` point **that lies within `objective_max_player_distance` (2500) of the player**; for ANCHOR and OBJECTIVE the base direction is the
bearing from that centre **toward the player** (the exact point sits on the player's side; the jitter cone swings it round the centre); if there is none (no objective, or every objective is
farther), OBJECTIVE resolves as **PLAYER_AHEAD** at the same distance (so a convoy never spawns 6000–8000 px away, unseen, holding budget). `find()`
reports the rule it actually used.

- `point(rel, distance, angle_offset_deg, ctx) -> Vector2` — the raw point: player (or anchor / objective) + direction rotated by the offset × distance.
- `is_valid(p: Vector2, reach: float, ctx, max_from_player := 0.0) -> bool` — rejects when: `p` is closer than `view_floor` to the player (every mode,
  including ANCHOR and OBJECTIVE); `max_from_player > 0` and `p` is farther than that from the player (the director passes
  `ctx.anchor_max_player_distance` 2000 when placing an **anchor**; members pass 0); `p` is farther than `sector_radius` from `origin`; any interactable is within `reach` of `p`; any `other_anchors` point is within
  `encounter_separation`; `p` is inside a hazard footprint + `hazard_pad`.
- `find(rel, distance, spread_deg, reach, ctx, rng, tries := 8, max_from_player := 0.0) -> Dictionary` (every candidate, the fallback included, is
  checked with `is_valid(..., max_from_player)`) — `{ok: bool, point: Vector2, fallback: bool, rule: int}` (`rule` = the
  `RelativeTo` actually used: PLAYER_AHEAD for an OBJECTIVE request with no objective within 2500, OUTSIDE_VIEW on the fallback): try the exact point,
  then `tries − 1` jittered candidates (offset ±`spread_deg`/2, distance ×[1.0, 1.25]); then **fallback** OUTSIDE_VIEW at the same distance round the player: the 8 bearings `base + k × 45°`
  (`base` = the bearing from the player to the exact, unjittered point of the requested rule) tried **nearest the requested direction first** (0°, then
  ±45°, ±90°, ±135°, then 180°; the order within each ± pair is one `rng.randf() < 0.5` draw, so it stays deterministic: review m6, an "ahead"
  request that falls back lands beside the player's course before it lands behind it); else `ok = false` (the caller defers; never places in view; a verbose print).

`reach` for a member = `EncounterCatalog.reach_of(scene)` = its config `idle_radius` + `perceive_radius` (the hub sweep's rule; the Salvage Drone 80 + 700 =
780, §2.13); for an anchor = the largest member reach. The largest reach of
any dynamic member this phase is **1320 px** (Carrier: `idle_radius` 220 + `perceive_radius` 1100, `carrier_config.gd:61-66`); t8 pins that the
catalog never exceeds it. **OBJECTIVE**: `EncounterObjective` (`encounter_objective.gd`, `class_name EncounterObjective extends Node2D`, `@export var
objective_id: StringName`), one instance placed in `sector_hub.tscn` at the derelict site `(2520, 1040)` (beside `HubDefenseSite`), not under
`EnemyContainer`, with the group **authored in the scene file** (`[node name="EncounterObjective" type="Node2D" parent="." groups=["encounter_objective"]]`
plus the script, the `HazardContainer` precedent at `sector_hub.tscn:102`), so it is in the group on an instantiated, never-added hub. The script does
not add the group itself. It takes no rng draw and has no collision.

The director places a DYNAMIC / EVENT encounter in two steps: the anchor with `find(def.anchor_rule, def.anchor_distance, def.anchor_spread_deg, anchor_reach, ..., max_from_player = 2000)`
(so **every DYNAMIC / EVENT anchor lies 1200–2000 px from the player**), then
each member with its entry's `relative_to` / `distance` (ANCHOR entries: `distance` ≤ 160, so members appear round the anchor); a member whose `find`
fails takes the anchor point itself (already validated). **The gate equivalent of the hub clearance check (Ph2 hand-over)**: §4.7 row 7 sweeps every
`RelativeTo` over a seeded grid of player positions in the real `sector_hub.tscn` and asserts every accepted point clears every interactable by 1320 px
(the largest dynamic reach) and lies beyond the view floor.

### 2.11 Dynamic encounters: catalog, budgets and pacing

**Definitions** (`EncounterCatalog.hub_dynamic()`, IDEAS §19; distances px; every DYNAMIC definition: `engage_on_spawn` true, `track_grace` 2.0,
`search_seconds` 5.0, definition `leash_radius` = `leash_for(scenes)` over its non-bespoke scenes). Tethers are built per member by
`EncounterCatalog.tether_for()`: the convoy's Carrier is bespoke and gets the all-default tether (leash 0, search 0, **not** inbound: it holds its own
900 px leash round the anchor while its escorts go out); every other member gets the encounter's numbers.

| id | weight | anchor rule | entries | threat |
|---|---|---|---|---|
| `scout` | 4 | PLAYER_AHEAD 1400 | swarm × 2 (squad, ANCHOR 120), razor × 1 (ANCHOR 120) | 4 |
| `sniper_ambush` | 2 | PLAYER_AHEAD 1300 | sniper (PLAYER_BEHIND 1400), fighter × 2 (squad; PLAYER_LEFT 1300 and PLAYER_RIGHT 1300 — one entry each), mine layer (ANCHOR 0) | 13 |
| `heavy_patrol` | 2 | PLAYER_AHEAD 1600 | heavy gunship (ANCHOR 0), missile corvette (ANCHOR 160), fighter × 2 (squad, ANCHOR 160) | 19 |
| `convoy` | 1 | OBJECTIVE 1300, spread 160° | carrier (ANCHOR 0), fighter × 2 (squad, ANCHOR 160), support (ANCHOR 160), swarm × 2 (squad, ANCHOR 160) | 25 |

The two sniper-ambush fighters share one `SquadController` across their two entries (both entries carry `squad = &"fighters"`: one controller per
key per encounter instance, as `EncounterEntry.squad` defines).

**The instance leash covers every spawn point and the fight round the player.** Every non-bespoke DYNAMIC member is `engage_on_spawn`: it flies
inbound to the **player** and fights there, and the anchor is 1200–2000 px from the player (§2.10). A leash sized only to the spawn points ends a few
hundred px past the player, so one attack run would send the whole encounter home seconds after contact (round-2 review N1). So `spawn_at()` places the
anchor and **every** member first, then sets `encounter.leash_radius = Encounter.leash_for_placement(def.leash_radius, anchor, <non-bespoke member
points>, player_pos, EncounterCatalog.max_lose_of(<the definition's scenes>))` = min(max(definition leash, farthest member + 800, anchor → player + max
lose + 300), 4500), and only then builds the tethers (`tether_for`) and adds the members. Worst cases (anchor and entry distances × 1.25 from `find()`'s
jitter, maximised over both spread cones, and the 2000 px anchor bound):

| id | max non-bespoke `lose_radius` | definition leash | spawn term | fight term | instance leash (worst) |
|---|---|---|---|---|---|
| `scout` | 700 (razor; swarm 620) | 1800 (clamp of 1500) | ≤ 120 + 800 | 1750 + 700 + 300 = 2750 | **2750** |
| `sniper_ambush` | 1500 (mine layer) | 2300 | sniper 1625 + 1750 + 800 = 4175; flank fighters ≈ 2883 + 800 = 3683 (anchor ±20° and entry ±15° put them up to 125° apart) | 1625 + 1500 + 300 = 3425 | **4175** |
| `heavy_patrol` | 1500 (heavy gunship, missile corvette) | 2300 | ≤ 160 + 800 | 2000 + 1500 + 300 = 3800 | **3800** |
| `convoy` | 1300 (support; fighter 900, swarm 620) | 2100 | ≤ 160 + 800 | 2000 + 1300 + 300 = 3600 | **3600** |

The 4500 cap never binds for this catalog (pinned by a row); a future definition that would hit it must place its members or its anchor closer. A
player who boosts **away** from an inbound encounter drags the fight past its leash and the encounter goes home: intended (IDEAS §33, "player boosts
away"), and the exception, because encounters are placed ahead of a moving player.

**Spawn budget** (all live *owned* members count wherever they are — F4's lesson): `max_owned_members` 48 (ambient first population exempt, never
refused); `max_dynamic_encounters` 2; `max_dynamic_members` 12; `TYPE_CAPS` on live dynamic members per scene. **Difficulty budget:** `difficulty_budget`
30 threat points: a DYNAMIC spawn needs `engaged_threat() + dynamic_threat_not_engaged() + def.threat() <= difficulty_budget`, where
`engaged_threat()` sums the `threat()` of every engaged encounter (ambient or dynamic). One Normal value; Ph16 scales it.

**`try_spawn(def) -> SpawnResult`** checks, in this order, and returns the first refusal: no player → `NO_PLAYER`; player within `safe_radius` 2000 of
`origin` or beyond `sector_radius` → `SAFE_ZONE`; concurrency → `CONCURRENCY`; owned / dynamic member caps → `LIVE_CAP`; any `TYPE_CAPS` scene over
→ `TYPE_CAP`; threat → `THREAT`; anchor placement fails → `NO_PLACEMENT`; else calls `spawn_at(def, anchor)`, which places every member, sets the instance leash (above), then spawns inside
`_with_capture(encounter, …)` (the capture helper built by t5; each member: seed from the dynamic rng, `patrol_anchor` = anchor, `tether_for(...)`,
squad, `add_child`) and returns the new `Encounter`; `try_spawn` then returns `SPAWNED`. `spawn_at(def, anchor: Vector2) -> Encounter` checks no budget
and draws nothing for the anchor: it is `try_spawn`'s last step and the test seam that pins a worst-case anchor (§4.8 rows 10–11). A refused spawn changes nothing (no rng draw is consumed before placement; placement draws are consumed even
when it fails). The convoy's OBJECTIVE anchor rule resolves through `SpawnPlacement` (objective within 2500 px of the player, else PLAYER_AHEAD at the same
distance) and, like every DYNAMIC / EVENT anchor, lands only 1200–2000 px from the player: its 160° spread lets the jitter swing round the objective onto
that band (at offset 1300: an objective 2400 px away gives the band ≈ 17–55° off the objective → player bearing, one 1500 px away ≈ 52–80°), else the OUTSIDE_VIEW fallback at 1300.

**Pacing** (in `tick()`, `dynamic_enabled` only): a `_next_dynamic` clock starts at `first_dynamic_delay` 45 s; when it elapses, roll a definition by
`weight` from the dynamic rng and `try_spawn()`; `SPAWNED` → next in `rng.randf_range(90, 150)` s; any refusal → retry in 5 s (same rolled definition
for `NO_PLACEMENT`, a fresh roll otherwise). Any encounter turning CLEARED pushes the clock to at least 40 s (relax).

### 2.12 Cleanup, sector despawn rules and ambient respawn

This is the **only** non-death removal path for an Open Space enemy (IDEAS §38: no camera-edge despawn).

- **DYNAMIC cleanup** (per encounter, in `tick()`): a `dwell` clock runs while the player is farther than `encounter.reach + view_floor` (1200) from
  the anchor, where `encounter.reach` = the largest `EncounterCatalog.reach_of(scene)` over the definition's scenes (config `idle_radius` +
  `perceive_radius`, ≤ 1320 px this phase, so the distance is ≤ 2520 px; the ambient-respawn rule below uses the same number). It is deliberately **not**
  the instance `leash_radius` (2750–4175 px for a dynamic encounter): measured from the leash, two half-fought encounters left near the hub would hold
  both dynamic slots until the player crossed the sector (review m1). The other two conditions protect a live fight: the dwell also needs
  the encounter not `engaged()` and every live member at least `view_floor` from the player; anything else resets it to 0. At `cleanup_seconds`
  30 → `encounter.cleanup()` (members freed, status CLEANED, budget released). A CLEARED dynamic encounter is dropped from the active list at once.
- **EVENT** (Salvage): ENDED when its drone is gone (killed or warped out); cleaned by the same dwell rule with `cleanup_seconds` 10 if it outlives
  `event_life` 90 s unnoticed (§2.14).
- **AMBIENT** encounters are never cleaned up (the hub's residents; scene exit — a mission launch or the death reload — frees everything as today). A
  CLEARED ambient encounter with `respawn_seconds > 0` respawns after that long, **only** while the player is farther than its reach (the largest member
  `idle_radius + perceive_radius`, or the boss reach used by `test_sector_hub_patrol.gd`) + `view_floor` from its anchor; otherwise it waits and re-checks
  every tick. Respawn uses the same definition and anchor; seeds come from the dynamic rng (the 22 frame-0 seeds are never re-drawn). Respawn ignores the
  difficulty budget (ambient groups are the hub's fixed population) but counts toward `max_owned_members`. It runs inside the director's
  `_with_capture(encounter, …)` helper (built in t5: `_capturing` is set for the call, so a respawned `TwinLaserPairSpawn`'s two drones, announced on
  `EventBus.enemy_spawned_orphan`, join the respawning encounter), and tethers come from `EncounterCatalog.tether_for()` as at frame 0.
- **Persistence row (moved here from the guard task):** an owned ambient member moved 20 000 px from the player and ticked 600 hand ticks with the
  director ticking is still in the tree; only `cleanup()` (dynamic) frees an Open Space enemy.
- **What cleanup leaves:** persistent mines (own life; the Mine Layer's 240 s backstop), wrecks and debris (self-freeing in `HazardContainer`),
  in-flight rounds (their pools free them with the ship, `BulletPool._exit_tree`). A boss's escort container dies with the boss (`escort_container.gd`).
- **Sector disc:** dynamic anchors and members are never placed beyond `sector_radius` 6000 of the hub origin; nothing bounds the player (a player far
  outside gets no dynamic encounters — recorded).

### 2.13 The Salvage / Emergency Cache Drone entity

`assault/scenes/enemies/salvage_drone/` (beside the Bonus Drone so every roster gate sweeps it): `salvage_drone.tscn`, `salvage_drone.gd` (`class_name
SalvageDrone extends BaseEnemy`), `salvage_drone_brain.gd` (`SalvageDroneBrain extends EnemyBrain`), an `EnemyMover`, `StateLight`, `salvage_drone_config.gd`
/ `.tres` (`SalvageDroneConfig extends ShipConfig`, flat), `ENEMY.md` (with the §43 checklist answered). **The Assault `bonus_drone/` is not touched.**

| Config field | Value | Note |
|---|---|---|
| `max_health` | 120 | no one-shot (F8); the Standard gun needs several hits |
| `collision_damage` / contact | 0, **no `ContactHitBox`**, a scene-authored `ContactProfile` in mode **NONE** | contact profile None (IDEAS §16); the contact-damage gate's `no_hitbox` exception, like the Bonus Drone; `"salvage_drone": ContactProfile.Mode.NONE` joins `test_base_enemy.gd::_AUTHORED_CONTACT_MODES` (its sweep expects COLLISION from every unlisted enemy) |
| `score_value`, `counts_toward_wave_clear`, `counts_as_escape`, `threat_cost` | 0, false, false, 0 | never combat, never clearance, never budgeted |
| `idle_speed`, `idle_radius`, `perceive_radius` | 60, 80, 700 | drifts on an 80 px orbit round its spawn until the player is within 700 or hits it; named like every family's fields so `EncounterCatalog.reach_of()` reads its placement reach (80 + 700 = 780) with no special case |
| `flee_speed`, `burst_speed`, `burst_seconds` | 370, 520, 1.5 | below the player's 420 cruise so a chase closes; a burst after each interrupted escape |
| `roam_radius` | 1500 | flees with `Steering.break_contact` but steers back toward its spawn beyond this (never toward the bench) |
| `escape_after`, `escape_telegraph`, `interrupt_reset` | 18.0, 2.0, 6.0 | after 18 s of fleeing it telegraphs (`StateLight` CHARGING) for 2 s and warps out; damage during the telegraph cancels it, bursts, and the next telegraph comes 6 s later |
| `idle_life` | 60.0 | never noticed → warps out quietly once beyond `view_floor` 1200 of the player |
| `payout_scenes` | `PackedStringArray` of `health_tank_pickup`, `armor_tank_pickup`, `temporary_shield_up_pickup`, `temporary_damage_up_pickup`, `temporary_health_up_pickup` (`global/pickups/scenes/`) | flat; if `test_config_instance_isolation.gd` refuses a packed array, use five `String` fields |
| `payout_min`, `payout_max` | 1, 2 | drawn from the brain rng |

Brain phases (append-only `enum Phase { IDLE, FLEE, ESCAPE, GONE }`): IDLE → FLEE on notice or damage; FLEE → ESCAPE after `escape_after`; ESCAPE → FLEE
on damage (cancel + burst), → GONE after `escape_telegraph`. **GONE** (warp-out) frees the drone with a `HitEffect` burst; `was_killed` stays false; no
payout. **Killed**: `SalvageDrone` overrides the death path to spawn `payout_min..payout_max` pickups, **deferred** (`call_deferred`; death happens inside a
hurtbox signal), at its position into `reward_parent` (a field the director sets; null → the drone's parent), each with an empty `persistent_id` (never
recorded by `PickupState`). In Assault (never placed; a dual-mode row only) the same brain runs and warps out on its timers. It joins group `enemies`
(player weapons target it); the Support Ship's ward filter already skips non-combatants (verify; add a row if it does not).

**Visual until §2.15:** `drone.png` modulated teal-white with a 1.3 scale, hurtbox / body one circle r 22 (frozen for the art task).

### 2.14 The Salvage event in the director

`EncounterCatalog.salvage_event()`: kind EVENT, one entry (salvage drone, ANCHOR 0), anchor rule PLAYER_AHEAD 1250 with spread 40° (≤ 1562 px, inside the 2000 px anchor bound), placement reach 780 (`reach_of`: `idle_radius` 80 +
`perceive_radius` 700, §2.13), leash / search 0 (so `leash_for_placement` returns 0).
Pacing: its own clock `salvage_interval` `rng.randf_range(120, 200)` s from hub load; when it elapses, spawn if `dynamic_enabled`, no EVENT encounter is
live, no encounter is `engaged()`, and the player is outside `safe_radius` 2000 and inside `sector_radius`; otherwise retry in 10 s. A spawn ignores the
difficulty budget (threat 0) and the dynamic caps but counts toward `max_owned_members`. The director sets `reward_parent` (the hub) on the drone before
`add_child()`. ENDED when the drone is gone; `event_life` 90 s + the §2.12 dwell (10 s) cleans an unnoticed one.

### 2.15 Salvage Drone art

Invoke the `pixel-art-generation` skill before any generation; **strict top-down** (`view: "high top-down"`, `isometric: false`). One sprite,
`assault/assets/sprites/enemies/salvage_drone/salvage_drone.png`, 48 × 48, the Bonus Drone's drone family (same hull language) carrying a cargo pod with
one bright beacon light, a cool edge highlight (IDEAS §21.2), facing up; plus `salvage_drone_beacon.png` (8 × 8) if the beacon blinks as a child sprite.
Save only through `./scripts/pixellab.sh`, open and look at every image, ≤ 90 % opaque with clear corners (`test_entity_sprite_transparency.gd`; fix
with `./scripts/strip-sprite-bg.sh`), drawn to the frozen r 22 circle at scale 1 (no shape changes). Replace the modulated placeholder in
`salvage_drone.tscn`.

### 2.16 No camera-edge despawn guard and Assault inertness

- A source sweep (`tests/integration/test_open_space_no_camera_despawn.gd`) over every `.gd` / `.tscn` under `assault/scenes/enemies/`, `global/enemy_ai/`,
  `global/boss/`, `open_space/systems/encounters/` and `open_space/scenes/levels/` (the hub script) for `VisibleOnScreenNotifier2D`, `screen_exited`,
  `get_visible_rect`, `is_on_screen`, `get_camera_2d`, with a permanent allowlist of exactly `assault/scenes/enemies/enemy_path_mover.gd` (Assault rails,
  Ph15's to retire; today it is also the only `get_camera_2d` caller in these directories, `enemy_path_mover.gd:43`); a boundary row feeds a synthetic
  source string and proves the sweep rejects it. If the implementer finds another legitimate hit under `open_space/scenes/levels/` that is not a
  despawn (e.g. a camera read for an effect), they stop and report it rather than widening the allowlist silently; the allowlist may only grow with a
  DECISIONS.md line.
- The 20 000 px persistence row lives in the cleanup task's file (`test_encounter_cleanup.gd`, §4.9 row 3), not here.
- Assault rows: an `EncounterDirector` under `HARNESS.assault()` spawns nothing and adopts nothing from a `tick()`; a brain given a tether in Assault never
  builds an `AnchorIdle` (the tether is inert).

### 2.17 Not built (recorded decisions)

- **`ProjectileLifetime.max_distance_from_player`** (IDEAS §12, handed here by Ph1 / Ph5): every enemy projectile already expires on `max_time` and
  `max_distance` (rounds 18 s / 2400 px, rockets 4–7 s / 1200–1300 px, mines their own life); a player-distance rule would make rounds vanish in view when the
  player boosts away. Not built.
- **A `HazardContainer` per encounter** (Ph6 suggestion): `Hazards.container(tree)` is a global lookup and nothing needs per-encounter hazard cleanup;
  mines left after cleanup are intended (IDEAS §6.3 "spatial memory"). Not built.
- **Streaming / dormancy of far ambient groups** (IDEAS §18.5, option C): the hub runs every group at ≈ 9.1 ms per headless frame; Ph14 owns idle
  profiles. Not built.
- **A no-damage leash timer** (F5): the distance leash round a fixed anchor already bounds dragging; a timer would make enemies give up mid-fight.
- **Encounter-level damage reaction beyond `notify_damaged`** and squad messages (`ALLY_DAMAGED`, `RETREAT`): Ph14.

### 2.18 Docs and phase close

`updating-project-docs` skill: `docs/architecture/modules/open_space.md` (§3.1 hub spawn → the director; a new encounters section), `global.md`
(`AnchorIdle` lifecycle, `EncounterTether`, `regroup`, `lead_target`, `threat_cost`), `docs/architecture/PROJECT.md` (conventions: encounter ownership,
the only non-death removal), `docs/enemy-roster.md` (Salvage Drone; threat costs), `CLAUDE.md` key conventions (one dense paragraph in the house style),
each plain-shape brain's `ENEMY.md` *Hub idle* paragraph (search / leash / regroup), `bonus_drone/ENEMY.md` (points at the salvage variant),
`salvage_drone/ENEMY.md`, `tests/README.md` (new gates, gate time). Then the dossier `docs/epics-done/cmug256tu0045m52w1pbuu54i/` (PRD, SOURCES,
REPORT) and the `## Phase 13 - as built` section of `DECISIONS.md`. Nothing in this phase is play-tested: say so.

## 3. Build sequence

1. **t1** primitives (§2.4): `ring_slot`, `regroup`, `lead_target` + wrappers. Unit rows.
2. **t2** lifecycle (§2.3): `EncounterTether`, `AnchorIdle` extension, `EnemyBrain.tether` / `new_anchor_idle()` / `return_home()`. Unit rows incl. the
   differential row against a reference model of today's machine.
3. **t3** brain migration (§2.5): 17 factory lines, 13 `return_home` lines, 3 `force_combat` paths. Per-family rows; every existing row green unedited.
4. **t4** `threat_cost` (§2.6): field, 26 `.tres` lines, roster row.
5. **t5** encounters + director ambient spawn + hub migration + `threat_of()` + capture route 1 (§2.6, §2.7, §2.8, §2.9 route 1):
   `test_sector_hub_patrol.gd` green with no assertion edited. After t3 and t4.
6. **t6** children ownership, routes 2–4 (§2.9). After t5.
7. **t7** `SpawnPlacement` + `EncounterObjective` (§2.10) — independent of t2–t6, can run in parallel.
8. **t8** dynamic encounters, budgets, pacing, instance leash (§2.11). **After t6 and t7** (t6 and t8 both edit `encounter_director.gd`; capture inside
   `try_spawn` is built by t8 with t5's helper).
9. **t9** cleanup and ambient respawn (§2.12). After t8.
10. **t10** Salvage Drone entity (§2.13) — after t4 (it asserts `threat_cost` 0); otherwise parallel to t5–t9.
11. **t11** Salvage event (§2.14).
12. **t12** Salvage art (§2.15).
13. **t13** guards (§2.16).
14. **t14** docs and phase close (§2.18).

## 4. Test plan

Every row named below is hand-ticked unless it says otherwise. "Both harnesses" = run once under `HARNESS.open_space()` and once under
`HARNESS.assault()`, built from a label.

### 4.1 Primitives (t1) — `tests/unit/test_steering.gd` (append) and `tests/unit/test_enemy_mover.gd` (append); allotment 0.1 s

1. `ring_slot(0, 1, 90)` is ZERO; `ring_slot(i, 4, 90)` are four points 90 px out, 90° apart; `ring_slot(i, 3, 90)` 120° apart.
2. `regroup` from a member at rest 600 px away points at `anchor + ring_slot(...)`, not at `anchor` (boundary: `count` 1 equals `arrive(anchor)` exactly).
3. Four members regrouping for 300 steps (integrating the returned velocity) end within 8 px of four distinct slots (no stacking).
4. `lead_target` against a target crossing at 300 px/s points at `TargetInfo.intercept().point`; with an unreachable target (target faster than `speed`,
   receding) it points at `predicted_position(clamped_lead_time(...))`; with no target it is ZERO.
5. The wrappers request exactly the static result (`EnemyMover.regroup` / `lead_target` vs `Steering.*` on the same state).

### 4.2 Lifecycle (t2) — `tests/unit/test_anchor_idle.gd` (append; create if absent) and `tests/unit/test_encounter_tether.gd`; allotment 0.3 s

1. **Differential (bit-identical default):** a reference model of today's four-state machine (written in the test) and a no-tether `AnchorIdle` fed the
   same seeded random walk of actor and target (4000 ticks, three seeds, `hold_combat` toggled at random) return the same state every tick.
2. FAR grace: COMBAT, target steps beyond `lose_radius` → `lifecycle()` FAR and `update()` COMBAT for `track_grace` (2.0 s ± one tick), then SEARCHING with
   `last_known` = the target position on that tick; re-entering `lose_radius` inside the grace keeps COMBAT (VISIBLE / FAR).
3. SEARCHING: `update()` reports RETURNING; `return_point()` is `last_known`; target within `perceive_radius` → REENGAGE, COMBAT after `notice_time × 0.5`;
   no target for `search_seconds` → RETURNING (ordinary) and `return_point()` = anchor + slot.
4. **Leash:** actor beyond `leash_radius` in COMBAT → LEASHED even with `hold_combat` true; `force_notice()` and a target within `perceive_radius` are
   ignored on the way home; home → IDLE. **Flap boundary:** a target parked 0.95 × leash from the anchor and the actor driven back and forth across the
   leash circle (±50 px, 200 ticks) and **then moved inside `home_radius` of the anchor**: the lifecycle trace holds exactly one LEASHED entry and one
   LEASHED → IDLE transition (at the home step), with no COMBAT / NOTICING anywhere between the first LEASHED and IDLE.
5. `notify_damaged`: LEASHED at 0.8 × leash → ignored; at 0.7 × leash → REENGAGE; SEARCHING → REENGAGE; with `leash_radius` 0 → REENGAGE from RETURNING.
   `force_notice()`: from SEARCHING → REENGAGE (COMBAT after `notice_time × 0.5`); from LEASHED → no change; from IDLE / RETURNING → NOTICING as today.
   After `order_return()` (LEASHED) then `notify_damaged()` at 0.7 × leash, 60 `update()` ticks with the actor held at 0.7 × leash and the target inside
   `perceive_radius` never return LEASHED (only crossing `leash_radius` again does).
6. `last_known` beyond 0.9 × leash is pulled onto that circle; inside the no-search disc → no SEARCHING (ordinary RETURNING), and no grace either.
7. `engage_inbound()`: a target 1400 px away (beyond `lose_radius`) stays COMBAT until it first comes within `lose_radius`, then ordinary rules; and the
   inbound flag ends after 20 s even if it never does (boundary at 19.9 / 20.1 s).
8. `force_combat()` from IDLE → COMBAT; `order_return()` with no leash is a no-op.
9. `EnemyBrain.new_anchor_idle()` with `tether == null` returns an `AnchorIdle` equal field-for-field to `AnchorIdle.new(...)`; with a tether it carries its
   numbers; `return_home()` requests exactly `arrive(fallback)` with no tether, `arrive(last_known)` while searching, `regroup(...)` with `slot_count` 4.
10. **`hold_home` (review N4):** IDLE with `hold_home` true and the target inside `perceive_radius` stays IDLE for 300 ticks and ignores `force_notice()`;
    clearing it → NOTICING the next tick; `order_return()` from IDLE is a no-op with or without it; `notify_damaged()` in IDLE is ignored either way;
    an untethered `AnchorIdle` has `hold_home` false (row 1's differential covers the default).

### 4.3 Brain migration (t3) — `tests/integration/test_encounter_lifecycle_brains.gd`; allotment 1.5 s

1. **Every family's existing suite is green with no edits** (the regression net: hub-idle rows of each family, `test_sector_hub_patrol.gd`, the dual-mode
   suites).
2. Parameterised over the 13 plain-shape families (scene + brain class table; `first_pulse_delay = 1000` on the Hacker per CLAUDE.md), Open Space:
   spawn with a tether (grace 2.0, search 5.0, leash 2000), engage, move the player beyond `lose_radius`: the brain's phase stays a combat phase through the
   grace, then its RETURNING phase requests a velocity toward `last_known` (sign of the dot product with `last_known − pos` > 0.9), then toward the anchor
   slot after `search_seconds`.
3. Same table: drag the player so the ship passes the leash: RETURNING phase within one tick of leaving a committed attack, never re-enters a combat phase
   before home with the player parked inside `perceive_radius` on the way.
4. Swarm, fighter, gatling: `start_engaged` + tether → COMBAT from the first tick, no IDLE phase; then loses / searches / returns like row 2.
   Without a tether, `start_engaged` → no `AnchorIdle` (today).
5. Assault harness, same three families and the fighter: a tether set before `add_child()` leaves `anchor_idle` null and the phase sequence equal to an
   untethered twin's over 300 ticks.
6. Carrier, fortress, Dreadnought, twin drone: the factory line only — their own leash rows (existing) stay green; an all-default tether
   (`EncounterTether.new()`, what `EncounterCatalog.tether_for()` gives a bespoke scene) changes nothing over 300 ticks (phase sequence equal to an
   untethered twin). No damage clause here: nothing wires `notify_damaged` until t5, so the bespoke-damage check is §4.5 row 11 (`is_connected` false
   for a bespoke member), which can fail.

### 4.4 Threat cost (t4) — `tests/integration/test_threat_cost.gd`; allotment 0.2 s

1. Roster completeness: every `<dir>/<dir>.tscn` with a `BaseEnemy` root under `assault/scenes/enemies/` has `config.threat_cost > 0`, except the allowlist
   `{bonus_drone, salvage_drone}` (whose cost must be 0). The sweep shape of `test_enemy_contact_damage.gd::test_every_baseenemy_scene_is_in_the_roster`.
2. Values equal the table (a `const EXPECTED` in the test), so a retune is a visible diff.
3. Boundary: a synthetic config with 0 for a combat scene is reported by the sweep's checker function.
4. `test_config_instance_isolation.gd` stays green (flatness).

### 4.5 Encounters and the ambient spawn (t5) — `tests/integration/test_encounter_director.gd` (+ `tests/unit/test_encounter.gd`); allotment 1.5 s

1. **`test_sector_hub_patrol.gd` is green with no assertion edited** (seeds, anchors, frame-0 idleness, container ordnance, every clearance sweep).
2. The director builds **16 ambient encounters holding 17 entries** (`director.encounters().size() == 16`; orders 6 and 8 are one `ram_support`
   encounter) with the §2.8 ids, members and anchors; Ram + Support are one encounter; the Twin pair encounter owns both drones
   (capture); the swarm / fighter / gatling members of one encounter share one `SquadController`.
3. Every ambient member's brain has `tether != null`, `patrol_anchor` = the encounter anchor, distinct `slot_index` 0..n−1; the boss / twin tethers have
   `leash_radius` 0.
4. `Encounter.engaged()`: false on frame 0; true once one member reaches NOTICING; **unit re-engage**: engaging the Ram puts the Support into NOTICING the
   same director tick; **unit leash**: leashing one fighter of the pair leashes the other (it stops reporting engaged; no flap over 400 ticks with the
   player parked between them). **Home hold (review N4):** with one fighter already home (IDLE) and the other still LEASHED far out, and the player
   parked inside the home fighter's `perceive_radius`, the home fighter's lifecycle trace stays IDLE (`hold_home` true; no NOTICING or LEASHED after
   its first IDLE) until the second arrives home; the tick after no member is LEASHED, `hold_home` is false on both and the pair notices together
   (unit re-engage). `hold_home` is never set on a bespoke member: a stub encounter of one fighter + one Carrier with the fighter LEASHED leaves the
   Carrier's `anchor_idle.hold_home` false (review m7).
5. `Encounter.cleanup()` frees exactly its members (adopted included) and nothing else in `EnemyContainer` (a mine, another encounter's ship and a wreck in
   `HazardContainer` survive).
6. CLEARED when every combat member is dead; a member with `counts_toward_wave_clear` false (a stub) does not hold it open.
7. Two hubs on the same `patrol_seed` give identical ambient members; changing `encounter_seed` changes nothing at frame 0.
8. Assault: a director under `HARNESS.assault()` `tick()`s 100 times and touches nothing.
9. Gate-time check: report the hub file's time before / after.
10. **Roster completeness (R18, the `test_enemy_contact_damage.gd` pattern):** the number of entries over `EncounterCatalog.hub_ambient(hub)` (17) equals
    the number of keys of `test_sector_hub_patrol.gd::_patrol_groups(hub)`, and every entry's anchor equals one key's anchor (± 0.01 px). The row loads
    that script (`load("res://tests/integration/test_sector_hub_patrol.gd").new()`), calls `_patrol_groups(hub)` on the instantiated hub and frees the
    instance. Boundary: a synthetic 18th ambient definition at an unlisted anchor, fed to the same checker function, is reported. (If instantiating the
    GutTest script proves awkward, move `_patrol_groups()` and its anchor helpers verbatim into `tests/helpers/hub_patrol_groups.gd` and have both files
    call it: a move, not an assertion edit.)
11. **Damage wiring:** a tethered plain member (fighter) in RETURNING with the actor within 0.75 × leash is re-engaged by a `Health` decrease; a heal
    (`Health.increase`) and a no-op `amount_changed` do not; a hit on a Heavy Gunship **part** (reaching the root `Health` through `ModularHull`)
    re-engages a tethered gunship; a member whose `anchor_idle` is null at signal time (before its first tick) takes a hit without error; a bespoke
    member (all-default tether) has no connection to its `Health` (`is_connected` false).
12. Per-member tethers: the `carrier`, `space_fortress`, `dreadnought` and `twin_pair` members' tethers equal `EncounterTether.new()` field by field,
    whatever their definition's numbers.
13. **Damage re-engage survives a leashed mate (review B-R3):** an ambient-style fighter pair (instance leash L) is LEASHED as a unit; fighter A is held at
    0.7 × L from the anchor and fighter B at 0.9 × L (neither home, positions reset after each tick). A `Health` decrease on A → A is REENGAGE that
    director tick and still REENGAGE or COMBAT (never LEASHED) after 60 more director + brain ticks while B is still LEASHED; B is untouched by the
    group answer (0.9 > 0.75). **Group answer:** with B at 0.6 × L instead, the same hit on A also re-engages B. **Boundaries:** with A at 0.8 × L the hit
    changes nothing (both stay LEASHED); and the **edge**: if A is then dragged past L it enters LEASHED again and B, if re-engaged, is ordered home on
    that tick only (`order_return()` is called once per entry, counted with a spy on the call count).

### 4.6 Children ownership (t6) — `tests/integration/test_encounter_children.gd`; allotment 1.0 s

1. A hub-spawned (director-owned, ambient, all-bespoke) Carrier's hangar launch: both children join the carrier's encounter (meta `launched_by`), get its
   anchor and a tether before their first tick, start in COMBAT, and with the player moved 3000 px away (beyond their `lose_radius`) are in RETURNING
   **within 1 s** (their tether has grace 0 and search 0; today they never return), never SEARCHING and never LEASHED.
2. A fortress escort (`boss_escort_spawned`) joins the fortress's encounter; cleaning that encounter frees boss and escorts.
3. A tender's launched pair joins the tender's encounter; the tender's recall still docks them (existing rows green).
4. An orphan with no attribution (a big-asteroid shard, a turret-group member) is not adopted.
5. Capture: an orphan announced inside `spawn_ambient()` goes to the encounter being spawned, not to a nearer one.
6. `test_carrier_hangars.gd`, `test_fortress_reinforcements.gd`, `test_dreadnought_reinforcements.gd`, `test_laser_tender.gd` green unedited.
7. Adopted tethers (review m3): a child of the **ambient** Carrier (and a fortress escort) has `leash_radius` 0, `track_grace` 0, `search_seconds` 0 and
   `engage_on_spawn` false, and its `Health` is not connected (`is_connected` false); a child of a Carrier in an encounter **with** numbers (a synthetic AMBIENT
   definition, one carrier entry, leash 3600 / grace 2.0 / search 5.0, passed to `spawn_ambient()`: the stand-in for a dynamic convoy, since `spawn_at()`
   arrives only with t8) has `leash_radius` 3600, `track_grace` 2.0, `search_seconds` 5.0, `engage_on_spawn` false, and is damage-wired; an adopted twin
   drone's tether equals `EncounterTether.new()`.

**The idle-delta trap (tests/README.md, rule near l.449):** launched children `mover.boost` on launch, and a hand-ticked `move_and_slide()` moves by the
*idle* delta, not `DT`, so a hand-ticked boosted child drifts by a machine-dependent amount. Every hand-ticked row here that steps a boosted child
either asserts only on states and directions with a **position-reset `_tick`** (the `test_fighter.gd:57` pattern: `var before := e.global_position;
e._physics_process(DT); e.global_position = before + e.velocity * DT`), which makes motion exactly `velocity × DT` whatever the idle delta, or
starts with `await _fresh_idle_delta()` (copy the helper from `test_heavy_gunship.gd:1141`: it scales `Engine.time_scale` by 1e-6 until `after_each`).
Note that `_fresh_idle_delta()` alone makes a hand-ticked `move_and_slide()` move by ≈ 0, so any row that needs members to **travel** uses the
position-reset `_tick`.

### 4.7 Placement (t7) — `tests/unit/test_spawn_placement.gd` and `tests/integration/test_spawn_placement_hub.gd`; allotment 0.8 s

1. AHEAD uses velocity at ≥ 60 px/s and facing below it (boundary at 59 / 61 px/s); BEHIND is its opposite; LEFT / RIGHT are ∓90° of it; ABOVE / BELOW are
   world up / down whatever the player's heading.
2. ANCHOR and OBJECTIVE are measured from the anchor / nearest objective, their exact point on the bearing from that centre toward the player;
   OBJECTIVE with no objective (or none within 2500 px of the player) resolves as **PLAYER_AHEAD** at the same distance and `find()` reports `rule`
   PLAYER_AHEAD (as §2.10 says; row 8 has the 2500 boundary).
3. `is_valid` rejects a point at `view_floor − 1` and accepts `view_floor + 1` from the player; rejects beyond `sector_radius`; rejects a point whose reach
   covers an interactable (boundary ±1 px); rejects inside `encounter_separation` of another anchor and inside a hazard + pad.
4. `find` returns the exact point when valid; a jittered candidate when the exact one is blocked; the OUTSIDE_VIEW fallback (with `fallback` true) when the
   whole cone is blocked; `ok == false` when every candidate is blocked (and never a point inside the view floor).
5. Determinism: same rng seed → same point.
6. `EncounterObjective` in `sector_hub.tscn` (instantiated, never added) is an `EncounterObjective`, is in group `encounter_objective` (authored in the
   scene file), sits at (2520, 1040) and is not under `EnemyContainer`.
7. **Hub clearance equivalent (Ph2 hand-over):** on the real `sector_hub.tscn` (instantiated, not added — `test_hub_log_placement.gd`'s pattern), for a
   seeded grid of 64 player positions in the annulus 2000–6000 and 8 headings, every point `find` accepts for each `RelativeTo` at 1300 with `reach`
   **1320 px** (the largest dynamic member: Carrier `idle_radius` 220 + `perceive_radius` 1100) clears every interactable by 1320 px and lies ≥
   `view_floor` 1200 from the player.
8. **OBJECTIVE distance bound:** with one objective 2400 px from the player, OBJECTIVE places round it (`rule` OBJECTIVE); at 2600 px it resolves as
   PLAYER_AHEAD at the same distance (`rule` PLAYER_AHEAD); boundary 2499 / 2501 px.
9. `other_anchors`: a candidate 1199 px from an other anchor is rejected, 1201 px accepted (the director passes every active encounter's anchor,
   ambient ones included; asserted on the director side by §4.8 row 7).
10. **Anchor bound (review N1):** `is_valid(p, reach, ctx, 2000)` rejects a point 2001 px from the player and accepts one at 2000; with
    `max_from_player` 0 there is no upper bound; `find(OBJECTIVE, 1300, 160, reach, ctx, rng, 8, 2000)` with the objective 2400 px and then 1500 px from
    the player returns, on 32 seeds, a point 1200–2000 px from the player every time (round the objective, or the OUTSIDE_VIEW fallback at 1300).
11. **Fallback order (review m6):** a PLAYER_AHEAD request whose whole jitter cone is blocked by an `other_anchors` point, with the ±45° bearings valid,
    returns a fallback point at +45° or −45° of ahead (never 90° or more), the side fixed per rng seed; with ±45° also blocked it returns ±90°; with
    everything but 180° blocked it returns the point behind. `test_spawn_placement_hub.gd` reports (one print, no assertion) the share of PLAYER_AHEAD
    requests over row 7's grid that fell back and the mean angle of their points from ahead, for the task report.

### 4.8 Dynamic encounters (t8) — `tests/integration/test_encounter_dynamic.gd`; allotment 2.0 s (rows 1–10 ≈ 1.5 s, the 15 s fight of row 11 ≈ 0.5 s)

1. Each of the four definitions spawns with the §2.11 members, each placed where its entry says relative to a scripted player (velocity set) and ≥ 1200 px
   from it; the sniper-ambush fighters share one squad; every **non-bespoke** member's tether has `engage_on_spawn` and the member reaches COMBAT within
   its notice time and stays COMBAT though 1300 px away (inbound); the convoy's Carrier is not inbound (bespoke, row 7).
2. Budgets, one row each and a boundary each: `SAFE_ZONE` at 1999 / 2001 px from the origin; `CONCURRENCY` with 2 live dynamic encounters; `LIVE_CAP` at
   12 dynamic members and at 48 owned; `TYPE_CAP` with a live dynamic carrier; `THREAT` when engaged threat 6 + convoy 25 > 30, and spawned when
   engaged threat 5 + 25 = 30 (equality allowed); `NO_PLACEMENT` with every candidate blocked; `NO_PLAYER`.
3. A refused spawn adds no child and consumes no seed (the next spawn's member seeds equal a run that never had the refusal), except `NO_PLACEMENT`.
4. Pacing: nothing before 45 s; one spawn attempt at 45 s; the next 90–150 s after a `SPAWNED`; a refusal retries 5 s later; a CLEARED encounter pushes
   the clock to ≥ 40 s. Driven by `tick()` with `manual_tick`, no real time.
5. Same `encounter_seed` → same definitions, anchors and member seeds over 600 s of ticks; `dynamic_enabled` false → nothing.
6. **No member is leashed on its first tick (B1 boundary):** for every dynamic definition, over 32 `encounter_seed`s with the player moving at 300 px/s
   and the exact candidates blocked so `find()` uses jittered points (worst case × 1.25), after `try_spawn` and one director + brain tick, no member's
   `lifecycle()` is LEASHED and every non-bespoke member satisfies `encounter.leash_radius − anchor.distance_to(spawn point) ≥ 800`. Analytic row:
   `Encounter.leash_for_placement` over each definition's worst-case geometry (anchor distance × 1.25 and entry distance × 1.25, maximised over both
   spread cones: the sniper 4175, the flank fighters ≈ 3683 at 125° apart) is < 4500 (the cap never binds), and the `sniper_ambush` sniper reaches COMBAT and **stays COMBAT** at 1300 px from the player (inbound) — the member the
   revision-1 plan leashed at once.
7. **Per-member tethers and anchors:** the convoy's Carrier tether equals `EncounterTether.new()` (no leash, no search, not inbound) while its fighters /
   support / swarm carry the instance leash, grace 2.0, search 5.0 and `engage_on_spawn`; a dynamic anchor is never within 1200 px of any ambient
   anchor (the director passes all active anchors as `other_anchors`); `try_spawn` wraps its spawn in `_with_capture()`.
8. **Convoy anchor (OBJECTIVE bound):** with the player 2400 px from the derelict objective the convoy anchors round it; with the player in the west of the
   sector (objective 6000+ px away) it anchors PLAYER_AHEAD 1300 instead, within 1625 px of the player; in both cases the anchor lies 1200–2000 px from
   the player and the instance leash is ≤ 3600.
9. **Reach pin:** the largest `idle_radius + perceive_radius` over every dynamic definition's scenes is ≤ 1320 (the number §4.7 row 7 sweeps with).
10. **The leash covers the fight (review N1, analytic):** over 32 `encounter_seed`s per definition, with the exact candidates blocked (worst-case
    jitter), every spawned encounter's anchor is 1200–2000 px from the player and its `leash_radius ≥ anchor.distance_to(player at spawn) +
    max_lose_of(scenes) + 300` and `≥` the farthest non-bespoke spawn point + 800. With `spawn_at()` forcing the anchor to its far end (scout 1750 px,
    sniper ambush 1625, heavy patrol 2000, convoy 2000 from the player) the leash equals 2750 / 3800 / 3600 within 1 px for scout / heavy patrol /
    convoy (fight-term governed); for `sniper_ambush`, whose members are still placed by `find()`, it equals `max(3425, <farthest placed non-bespoke
    point from the anchor> + 800)` within 1 px (3825–4175 depending on the seed; review m2). The 4175 worst case is asserted only by row 6's analytic
    `leash_for_placement` call.
11. **Sustained fight (review N1, hand-ticked):** a stationary player stub that is never killed, `spawn_at()` placing `scout` 1750 px and, in a second
    row, `heavy_patrol` 2000 px from it (the worst-case anchors); the director and every member ticked for 15 s (900 ticks at 1/60 s). **Each member is
    stepped with the position-reset tick** (`var before := m.global_position; m._physics_process(DT); m.global_position = before + m.velocity * DT`,
    the `test_fighter.gd:57` pattern, so motion is exactly `velocity × DT` whatever the idle delta; review m5). Do **not** use `_fresh_idle_delta()`
    here: it makes a hand-ticked `move_and_slide()` move by ≈ 0, so nothing would travel and the boundary below would fail confusingly. Asserted: no member's `lifecycle()` is ever LEASHED, every non-bespoke member
    reaches COMBAT, and the encounter stays `engaged()` throughout. **Boundary (proves the row can fail):** the largest distance any member reaches
    from the anchor during the fight is recorded and must **exceed** the revision-2 leash for that definition (scout 1800, heavy patrol 2300, the
    failure the round-2 review found) while staying below the instance leash. If a member never passes the old leash, the row reports it and the
    implementer moves the stub until one does (the fight must reach past the old leash for the row to mean anything).

### 4.9 Cleanup and respawn (t9) — `tests/integration/test_encounter_cleanup.gd`; allotment 1.0 s

1. A dynamic encounter whose player is beyond its `reach` (largest member `idle_radius + perceive_radius`) + 1200 from the anchor, with nobody engaged
   and nobody within 1200 of the player, is cleaned at 30 s (boundary 29.9 / 30.1 s); a player at `reach + 1199` does not start the dwell, at
   `reach + 1201` does; a member hit at 20 s resets the dwell; a member within the view floor blocks it; an engaged member blocks it. **Review m1:** a
   `sniper_ambush` spawned with `spawn_at()` (instance leash ≥ 3425) starts the dwell with the player at `reach + 1300` from the anchor, which is inside
   its instance leash, with every member moved ≥ 1200 px from the player and calm (IDLE / RETURNING / LEASHED).
2. A CLEARED dynamic encounter leaves the active list and releases its budget the same tick.
3. **Persistence:** an owned ambient member moved 20 000 px from the player and ticked 600 hand ticks with the director ticking is still in the tree and
   its encounter is never cleaned; only `cleanup()` (dynamic) frees an Open Space enemy. Ambient CLEARED → respawns after 150 s only while the player
   is beyond reach + 1200 (a player parked inside the reach holds it; leaving releases it the next tick); new members get dynamic-rng seeds, the same
   anchor and fresh tethers from `tether_for()`; a respawned `twin_pair` owns both of its new drones (captured through `_with_capture()`).
4. The carrier, fortress and Dreadnought encounters never respawn.
5. After cleanup a mine laid by a cleaned Mine Layer is still in `EnemyContainer` and still registered as a hazard.

### 4.10 Salvage Drone (t10) — `tests/integration/test_salvage_drone.gd`; allotment 1.0 s

1. Scene: one r 22 circle shared by body and hurtbox, no `ContactHitBox`, exactly one scene-authored `ContactProfile` in mode NONE; config values as
   §2.13 (`idle_radius` 80, `perceive_radius` 700); `counts_toward_wave_clear` / `counts_as_escape` false; `threat_cost` 0. Rosters: added to the
   contact-damage (`no_hitbox`), contact-geometry, hurtbox-geometry rosters and to `test_base_enemy.gd::_AUTHORED_CONTACT_MODES` as
   `"salvage_drone": ContactProfile.Mode.NONE` (that sweep expects COLLISION from every unlisted enemy, so it fails until the drone is listed); the transparency and config-isolation
   sweeps cover it automatically.
2. Open Space: idles within `idle_radius` 80 of its spawn at ≤ `idle_speed`; the player at 699 px → FLEE, at 701 px → still IDLE (the `perceive_radius`
   700 boundary; review m4); a hit in IDLE → FLEE.
3. FLEE moves away from the player at ≤ `flee_speed` and turns back toward its spawn beyond `roam_radius`.
4. ESCAPE after 18 s of FLEE; GONE (freed, `was_killed` false, no pickups) 2 s later; a hit during ESCAPE → FLEE with `burst_speed` for 1.5 s and the next
   ESCAPE 6 s later.
5. Killed → 1–2 pickups (seeded) appear in `reward_parent` the next frame, each from `payout_scenes`, each with an empty `persistent_id`.
6. Never noticed for 60 s and beyond 1200 px of the player → GONE quietly.
7. Assault harness: the brain runs, never deals contact damage, warps out on its timers; the Bonus Drone's own rows and level 1 are untouched.

### 4.11 Salvage event (t11) — rows appended to `tests/integration/test_encounter_dynamic.gd`; allotment 0.3 s

1. The event spawns one drone 1250 px ahead of a moving player (≥ 1200, outside view) after the rolled interval, never while an encounter is engaged,
   never within the safe radius, at most one live.
2. The event does not count in `engaged_threat()`, does not block a dynamic spawn's budget, never makes an encounter CLEARED, and ENDS when the drone is
   gone; an unnoticed drone's event is cleaned by the dwell.
3. `reward_parent` is the hub; `EncounterCatalog.reach_of()` of the salvage scene is 780 (`idle_radius` 80 + `perceive_radius` 700) and the event's anchor
   is placed with that reach, 1200–2000 px from the player.

### 4.12 Art (t12) — existing gates; allotment 0

`test_entity_sprite_transparency.gd` covers the new texture; `test_salvage_drone.gd` row 1 asserts the sprite's texture size is 48 × 48 at scale 1 and the
circle r 22 is unchanged.

### 4.13 Guards (t13) — `tests/integration/test_open_space_no_camera_despawn.gd`; allotment 0.3 s

1. The source sweep over the five directories of §2.16 (`assault/scenes/enemies/`, `global/enemy_ai/`, `global/boss/`, `open_space/systems/encounters/`,
   `open_space/scenes/levels/`) and the five tokens (`VisibleOnScreenNotifier2D`, `screen_exited`, `get_visible_rect`, `is_on_screen`, `get_camera_2d`),
   allowlist exactly `enemy_path_mover.gd`; boundary: a synthetic source containing `get_camera_2d()` is rejected.
2. Assault inertness: a director under `HARNESS.assault()` spawns and adopts nothing from 100 `tick()`s (an `enemy_spawned_orphan` emitted meanwhile is
   not adopted); a brain given a tether in Assault never builds an `AnchorIdle`.
(The 20 000 px persistence row is §4.9 row 3, in the cleanup task; it is not repeated here.)

## 5. Risks

1. **Hub migration breaks the seed / anchor pins.** Mitigation: same order, draws, container and exports; t5's first acceptance row is the unedited
   `test_sector_hub_patrol.gd`.
2. **Seventeen brains touched.** Mechanical and default bit-identical; each family's existing suite is the regression net; the differential row (§4.2 row
   1) proves the default machine is today's.
3. **Leash exploits both ways.** Leash first, no re-notice while leashed, re-engage on damage only well inside the leash (0.75 ×), damage kept; flap
   boundary rows. The unit leash orders the group home only on the tick a member enters LEASHED, and a hit re-engages every wired member inside its
   own 0.75 × leash, so a retreating squad answers fire instead of being shot unanswered for its 10–20 s trip home (review B-R3, §4.5 row 13).
4. **Dynamic spawns ambushing a dwelling player.** Safe radius 2000 round the hub, view floor at every zoom (1200 ≥ 930 boosting half-diagonal + 90 lead
   + 180 body), runtime clearance of interactables, budget and pacing.
5. **Inbound encounters that never arrive** (the player outruns them): the inbound flag ends at 20 s, the leash and the dwell cleanup then remove them.
6. **Children attribution**: only explicit routes (capture, the escort signal, `launched_by` meta); everything else stays unowned as today.
7. **A boss's encounter and `engaged()`.** The Dreadnought sets `anchor_idle = null` on entering HUNT (`dreadnought_brain.gd:738-739`) and the Carrier
   does in PANIC, so `Encounter.engaged()` falls back to its proximity rule for them: engaged only while within 1500 px of the player. A Dreadnought
   hunting farther than 1500 px from the player (e.g. dragged into a neighbour's fight) therefore counts as **not** engaged, and its 30 threat does not
   block a dynamic spawn meanwhile. Accepted (it is out of the player's fight; the view floor and placement still apply); recorded in DECISIONS; Ph14 /
   Ph16 may revisit.
8. **Nothing here is play-testable by the gate.** Pacing, leash feel and the Salvage chase need an owner playtest; the dossier says so.
9. **Gate time.** The per-task allotments sum to 10.0 s against ≈ 15 s of headroom (222.3 + 10.0 = 232.3 s projected, under the 237 s line and at the
   research's ≈ 10 s threshold; the extra 0.5 s over revision 2 is the 15 s sustained-fight row), so no gate-room task is planned; per-task measurement with `scripts/gate-time.sh`; rule 4 / rule 1 of
   `tests/README.md` → *Gate time* if a task overruns.
10. **Large instance leashes.** Dynamic leashes run 2750–4175 px (they must cover the fight round the player, review N1), so dynamic members can be
    dragged farther than any ambient group before they give up. Bounded by the 4500 cap, the 6000 px sector disc for placement and the dwell cleanup; a playtest may shrink the ambush geometry instead.
11. **A player who boosts away from an inbound encounter** drags its fight past the leash and the encounter goes home, often unseen: intended (IDEAS
    §33, "player boosts away"); encounters are placed ahead of a moving player, so it is the exception. A re-anchor on contact is not built; a
    playtest may ask for it (Ph16 owns the numbers).

## 6. Out of scope (later phases)

| Item | Owner |
|---|---|
| Squad messages (`TARGET_MARKED`, `ALLY_DAMAGED`, `RETREAT` …), emergent tactics, idle profiles, far-group dormancy | Ph14 |
| Assault spawn layouts, corridor constraints, `EnemyPathMover` retirement, `cull_rect()` | Ph15 |
| Difficulty tiers scaling `difficulty_budget`, pacing and lifecycle numbers | Ph16 |
| Salvage off-screen indicator, encounter HUD, audio, §43 audit | Ph17 |
| Carrier / Heavy Gunship on the boss machinery; heavy wrecks and LOS | Ph18 / Ph19 |
| Encounters around jammer-linked turret groups | Ph20 |

## 7. Requirements coverage

| Requirement (1-context.md) | Delivered by |
|---|---|
| R1 director: definitions, spawn budget, difficulty budget, world anchor, active list, cleanup | t5, t8, t9 |
| R2 semantic spawn positions, relative position + distance | t7, t8 |
| R3 encounter ownership, not screen visibility | t5, t6, t13 |
| R4 maximum engagement distance from the player | existing `lose_radius` + `track_grace` (t2, t3) |
| R5 maximum distance from the anchor / leash | t2, t3, t5 (unit leash) |
| R6 mission / sector despawn rules | t9 (dwell cleanup, sector disc, ambient never cleaned; scene exit as today) |
| R7 tactical retreat and re-entry | retreat: existing Ph4 break-offs; re-entry: t1 regroup, t2 REENGAGE, t5 unit re-engage |
| R8 spawn → engage → search → reacquire / return → cleanup | t2, t3, t9 |
| R9 VISIBLE → FAR → SEARCHING → REENGAGE + leash | t2 (`lifecycle()`) |
| R10 scrap camera-edge despawning, Open Space | t13 (already true; guarded) |
| R11 Salvage / Emergency Cache Drone, not combat, contact None, own visual | t10, t11, t12 |
| R12 regroup, formation_slot, lead_target | t1 (`formation_slot` built in Ph2) |
| R13 SectorHub ambient spawn replaced by the director | t5 |
| R14 deterministic tests for budgets, placement, leash, lifecycle | t2, t4, t5, t7, t8, t9 |
| R15 SectorHub spawn path and the unbounded plane | t5, t7 / t9 (sector disc) |
| R16 §19 encounter patterns | t8 (as data); emergent coordination Ph14 |
| R17 `max_distance_from_player` | not built, recorded (§2.17), t14 logs it |
| R18 keep the hub clearance check | t5 (existing file unedited), t7 row 7 (dynamic) |
| R19 leash for fighters, children, escorts; Dreadnought dragged into neighbours | t3, t6; the drag stays intended (recorded) |
| R20 idle should not cost combat CPU | out of scope (Ph14), recorded |
| R21 per-encounter hazard container | not built, recorded (§2.17) |

## 8. Numbers and their basis

| Quantity | Value | Basis |
|---|---|---|
| view floor | 1200 px | `open_space_camera_rig.gd`: 930 px half-diagonal while boosting + 90 px lead + 180 px largest dynamic body (judgement) |
| dynamic distance | 1300–1600 px | F2 "close but out of sight"; ~2 s at boost |
| ahead threshold | 60 px/s | judgement |
| track grace / search / re-engage factor | 2.0 s / 5.0 s / 0.5 | F6 (2–3 s intuition, last-known check), judgement |
| leash | definition: clamp(max non-bespoke lose + 800, 1800, 3000); dynamic instance: max(that, farthest member spawn distance + 800, anchor → player + max lose + 300), cap 4500; worst scout 2750, sniper ambush 4175, heavy patrol 3800, convoy 3600 | Ph12 reach 2500; F5; review B1 (spawn term), review N1 (fight term); the 300 px overshoot margin is judgement |
| objective / anchor bound | objective used only within 2500 px of the player, else PLAYER_AHEAD; every dynamic / event anchor 1200–2000 px from the player (convoy spread 160°) | reviews M6, N1; judgement |
| largest dynamic reach | 1320 px | Carrier `idle_radius` 220 + `perceive_radius` 1100 (`carrier_config.gd:61-66`) |
| re-engage-on-damage radius | 0.75 × leash | hysteresis, judgement |
| sector / safe / no-search radius | 6000 / 2000 / 1000 px | outermost anchor 4800; bench and triggers within ≈ 800 px of the origin |
| encounter separation | 1200 px | judgement |
| difficulty budget, caps | 30; 2 encounters, 12 dynamic, 48 owned; type caps | F2, F3; compositions 4 / 13 / 19 / 25 |
| pacing | first 45 s, 90–150 s, relax 40 s, retry 5 s | F1 (90–180 s, relax 30–45 s) |
| cleanup dwell | 30 s (event 10 s), once the player is beyond the encounter's largest member reach + 1200 (≤ 2520 px), not its leash | F4 (30 s band); review m1 |
| ambient respawn | 150 s, out of reach + view | F1, F4 |
| salvage | HP 120, 370 / 520 px/s, roam 1500, escape 18 s + 2 s, reset 6 s, idle life 60 s, payout 1–2, interval 120–200 s, event life 90 s; idle orbit 80, perceive 700 (placement reach 780) | F8 (6 s channel scaled to a larger space), player 420 px/s |

## 9. Response to the plan reviews

### 9.1 Revision 4 (round-3 review B-R3, m1–m7, and the owner's CHANGES_REQUESTED)

The owner's CHANGES_REQUESTED again carried no notes of its own; this revision reads it as endorsing the round-3 findings and answers all eight. Every
earlier answer (§9.2, §9.3) stands.

| # | Change | Where |
|---|---|---|
| B-R3 | The unit leash is **edge-triggered**: `Encounter.tick` keeps `_leashed_last` and calls `order_return()` on the other members only on the tick a member *enters* LEASHED, never again on later ticks, so a member that `notify_damaged()` re-engaged stays engaged until it crosses the leash itself. `hold_home` is unchanged in meaning. A hit on one wired member now calls `notify_damaged()` on every wired live member at its own position (the group answers together, each inside its own 0.75 × leash). Unit leash, `hold_home` and the group answer act only on members whose tether has `leash_radius > 0`. New rows: a leashed fighter pair, one hit at 0.7 × leash, stays engaged 60 ticks while its mate is LEASHED; 0.8 × leash changes nothing; `order_return()` is called once per entry; an AnchorIdle unit row that REENGAGE is not re-leashed inside the leash. | For every task; §2.3; §2.7; §4.2 row 5; §4.5 rows 4, 13; §5 risk 3; tasks.json t2, t5 |
| m1 | The dynamic / event dwell cleanup measures the player's distance from the anchor against `Encounter.reach` (largest member `idle_radius + perceive_radius`, ≤ 1320) + 1200, the ambient-respawn rule, not the 2750–4175 px instance leash; "not engaged" and "nobody in view" still protect a live fight. | For every task; §2.7 (`reach`); §2.12; §4.9 row 1; §8; tasks.json t9 |
| m2 | §4.8 row 10 asserts the sniper ambush's `spawn_at()` leash as `max(3425, farthest placed non-bespoke point + 800)`; 4175 stays in row 6's analytic call. | §4.8 row 10; tasks.json t8 |
| m3 | Children of the all-bespoke ambient encounters (Carrier, Space Fortress, Dreadnought) get leash / grace / search 0: they return on `lose_radius`, never search, leash or get damage-wired (intended: a leash on the Dreadnought's anchor would recall its hunting escorts). The §2.8 "0 / 0 / 0" is the definition's own numbers. A dynamic convoy Carrier's children get the convoy's numbers. §4.6 rows 1 and 7 are concrete. | For every task; §2.1; §2.8; §2.9; §4.6 rows 1, 7; DECISIONS; tasks.json t5, t6 |
| m4 | §4.10 row 2: 699 px → FLEE, 701 px → IDLE. | §4.10 row 2; tasks.json t10 |
| m5 | §4.8 row 11 inlines the position-reset tick (`before + velocity × DT`) and forbids `_fresh_idle_delta()` there; §4.6's trap paragraph says the same; t8 also gets §4.6. | §4.6; §4.8 row 11; tasks.json t8 |
| m6 | The OUTSIDE_VIEW fallback tries its 8 bearings nearest the requested direction first (0°, ±45°, ±90°, ±135°, 180°; each ± order one rng draw). New unit row; the hub test reports the fallback share. | §2.10; §4.7 row 11; tasks.json t7 |
| m7 | `hold_home` is set only on members whose tether has `leash_radius > 0` (the convoy's Carrier keeps its own rules); row in §4.5 row 4. | §2.3; §2.7; §4.5 row 4; tasks.json t5 |

### 9.2 Revision 3 (round-2 review N1–N7, and the owner's CHANGES_REQUESTED)

The owner's CHANGES_REQUESTED carried no notes of its own; this revision reads it as endorsing the round-2 findings and answers all seven. Every
round-1 answer (§9.3) stands.

| # | Change | Where |
|---|---|---|
| N1 | The dynamic leash gains a **fight term**: `Encounter.leash_for_placement(def_leash, anchor, points, player_pos, max_lose)` also covers anchor → player at spawn + the members' largest non-bespoke `lose_radius` (`EncounterCatalog.max_lose_of()`) + 300. Every DYNAMIC / EVENT anchor is placed 1200–2000 px from the player (`find(..., max_from_player = 2000)`, `PlacementContext.anchor_max_player_distance`), which also bounds the convoy (OBJECTIVE spread 160°, base bearing toward the player). Worst leashes: scout 2750, sniper ambush 4175, heavy patrol 3800, convoy 3600, all under the 4500 cap. New `EncounterDirector.spawn_at()` seam; an analytic leash-margin row and a 15 s sustained-fight row (scout, heavy patrol, stationary player) whose boundary proves the fight reaches past the revision-2 leash. t8 allotment 1.5 → 2.0 s (total 10.0 s). | For every task; §2.7; §2.8; §2.10; §2.11; §4.7 row 10; §4.8 rows 8, 10, 11; §5 risks 9–11; §8; tasks.json t7, t8 |
| N2 | §4.7 row 2: OBJECTIVE with no objective in range resolves as PLAYER_AHEAD, matching §2.10. | §4.7 row 2; tasks.json t7 |
| N3 | "16 ambient encounters holding 17 entries" (Ram and Support share one) in For every task, §4.5 row 2 and t5. | For every task; §4.5 row 2; tasks.json t5 |
| N4 | `AnchorIdle.hold_home`: while any member is LEASHED the encounter holds every member that is home IDLE (no perceive, no `force_notice()`), then releases them together. | §2.3; §2.7; §4.2 row 10; §4.5 row 4; tasks.json t2, t5 |
| N5 | The Salvage Drone authors a `ContactProfile` NONE and joins `test_base_enemy.gd::_AUTHORED_CONTACT_MODES`; its config names `idle_radius` 80 and `perceive_radius` 700 (was `notice_radius`), so `EncounterCatalog.reach_of()` reads its reach (780) with no special case; t11 gets §2.13. | §2.10; §2.13; §2.14; §4.10 rows 1–2; §4.11 row 3; tasks.json t10, t11 |
| N6 | Flank-fighter worst case corrected to ≈ 3683 px (up to 125° apart); the analytic row maximises over both spread cones. | §2.11; §4.8 row 6 |
| N7 | §4.3 row 6 drops its damage clause (it could not fail in t3); the bespoke-damage check is §4.5 row 11. | §4.3 row 6; tasks.json t3 |

### 9.3 Revision 2 (round-1 review)

Answers `4-review.md` (AI reviewer, CHANGES_REQUESTED, on revision 1). Every point was accepted.

| # | Change | Where |
|---|---|---|
| B1 | The sniper ambush no longer leashes its sniper on the first tick: a DYNAMIC / EVENT encounter's leash is per instance, `Encounter.leash_for_placement()` = min(max(definition leash, farthest non-bespoke member spawn distance + 800), 4500), computed after every member is placed and before any tether is built. New boundary row over 32 seeds at the worst-case jitter; analytic row that the 4500 cap never binds (worst 4175). | For every task; §2.7; §2.11; §2.12; §4.8 rows 6; §4.9 row 1; §5 risk 10 |
| B2 | t8 depends on t6 (both edit `encounter_director.gd`); capture inside `try_spawn` is built by t8 with t5's `_with_capture()` helper. | §3; §2.9; tasks.json |
| B3 | t10 depends on t4 (`threat_cost`). | §3; tasks.json |
| B4 | t5 gets §2.6 and §2.9; t5 builds capture route 1 (`_capturing`, `_with_capture()`, `_on_orphan()`), t6 adds routes 2–4. | For every task; §2.8; §2.9; tasks.json |
| M1 | The largest dynamic reach is stated: 1320 px (Carrier 220 + 1100); t8 pins the catalog never exceeds it. | §2.10; §4.7 row 7; §4.8 row 9 |
| M2 | The `encounter_objective` group is authored in `sector_hub.tscn` (the `HazardContainer` precedent), not added in `_ready()`. | §2.10; §4.7 row 6 |
| M3 | Damage re-engage is wired only for tethers with a leash or a search, listens to `Health.amount_changed` decreases (catches modular-part hits), resolves `anchor_idle` at signal time and skips null. Bespoke members are never wired; §4.3 row 6 now applies damage. | For every task; §2.3; §2.7; §4.3 row 6; §4.5 row 11 |
| M4 | Risk 7 corrected (Dreadnought nulls `anchor_idle` in HUNT; Carrier in PANIC → proximity rule, 1500 px); DECISIONS row corrected. | §5 risk 7; DECISIONS |
| M5 | Tethers are per member via `EncounterCatalog.tether_for()`; the bespoke scenes always get the all-default tether (convoy Carrier included, not inbound); `leash_for` skips bespoke scenes. | For every task; §2.7; §2.11; §4.5 row 12; §4.8 row 7 |
| M6 | OBJECTIVE anchors only round an objective within 2500 px of the player, else PLAYER_AHEAD at the same distance. | §2.10; §2.11; §4.7 row 8; §4.8 row 8 |
| M7 | Gate-time figure corrected to 9.5 s, projection 231.8 s, no gate-room task. | For every task; §5 risk 9; owner summary |
| M8 | Roster-completeness row ties `hub_ambient()` to `test_sector_hub_patrol.gd::_patrol_groups()`. | §4.5 row 10 |
| M9 | Guard sweeps `get_camera_2d` and `open_space/scenes/levels/` (checked: today only `enemy_path_mover.gd` matches). | §2.16; §4.13 |
| M10 | The view floor overriding the spec's 500 / 1000 px example distances is recorded in the owner summary and DECISIONS. | Owner summary; For every task; DECISIONS |
| M11 | `other_anchors` includes the 17 ambient anchors; the flap row ends by moving the actor home; `force_notice()` from SEARCHING → REENGAGE (and the unit re-engage treats SEARCHING as calm); the persistence row lives only in §4.9; the idle-delta trap is named in §4.6. | §2.3; §2.7; §2.10; §4.2 rows 4–5; §4.6; §4.9 row 3; §4.13 |
