# Enemy rework, phase 14: squad communication, idle profiles and emergent encounters — plan

Plan stage, task `cmug256ui004xm52wnsxl4cux`, epic `cmug256ua004pm52wdvir9jd0`, 2026-12-07. Built on `1-context.md` (what exists, R1–R21, H1–H10) and
`2-research.md` (scope check S1–S17, measured idle cost, findings F1–F8, options) in this directory, `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md`
(Phases 1–13, especially *Phase 13 - as built*) and the code at `08f6cf3`. Tasks t1–t16 are in `tasks.json`. First version (no earlier review).

## Summary for the owner

- **For the player:** enemies in one Open Space encounter start reacting to each other. A sniper that locks on sends up to two fighters round your flanks
  while it relocates; when you boost away the swarm leads your new path, the bomber lays its line across your escape route, the missile corvette fires a
  predicted salvo and the fighters turn for a flank; when you turn back the Razor comes from behind you. Hit a fighter and the support ship switches to
  it; kill the support ship and the survivors break off and regroup, and a carrier can arrive and launch a fresh squad.
- **Idle ships look busy and cost less:** bombers, corvettes and the heavy gunship fly lopsided loops, the mine layer a figure-eight, the sniper and ram
  hop and hold, fighter pairs drift in formation, the support ship shadows its ally, and carrier drones circle their carrier and occasionally dock
  against it. Far-away idle ships think only ten times a second, and hazard checks get cheaper for everyone.
- **What gets built:** an encounter-level message channel with the eight messages, about fifteen small, bounded reactions, a shared idle-motion helper,
  eight new encounter definitions (the seven combinations plus the full "strike group"), a one-time reinforcement call, and an automated replay of the
  whole final design scenario with no level script.
- **Left out:** a general attack-token system and morale (difficulty phase), squad use of cover and line-of-sight through ship hulls (later phases),
  Assault behaviour (the channel is simply absent there until the Assault migration), voice barks and HUD.
- **Main risks:** the test suite is near its time ceiling, so the phase opens by freeing about 18 s; reactions could change existing measured fights, so
  each is off without a channel and proven harmless with an idle channel; nothing here can be judged without playing it.
- **Choices (default in brackets):** (1) How does "the carrier arrives"? [a once-per-encounter reinforcement that may exceed the difficulty budget by
  16 threat; alternative: a carrier parked far off from the start] (2) Freeze far idle groups entirely? [no, a cheaper think rate instead] (3) Should the
  full strike group appear in normal play? [yes, rarely: weight 0.25; 0 keeps it test-only] (4) Weight of each new combination? [0.5, so the four
  existing encounters keep about 70 % of rolls] (5) Carrier drones "dock" by flying into a hangar mouth, holding and backing out, never removed? [yes;
  real docking would reverse a Phase 10 rule] (6) "Razor attacks from the previous blind side" = from behind the player's new facing? [yes]

## For every task

- **Scope:** Open Space only. Assault has no encounters, so `EnemyBrain.comms` stays null and the idle tier never runs there; Assault behaviour must not
  move (level-1 density, deadline and exit gates unedited). Phase 15 decides whether wave groups get a channel.
- **Channel:** `SquadComms` (`global/enemy_ai/squad_comms.gd`, `class_name SquadComms extends RefCounted`), one per `Encounter`
  (`Encounter.comms`, built in `Encounter._init`). `enum Type { TARGET_MARKED, BEGIN_ATTACK, PLAYER_BOOSTING, ALLY_DAMAGED, ALLY_DESTROYED, RETREAT,
  REPOSITION, FORMATION_BROKEN }` — **append-only**. A message is a `SquadComms.Message` (`seq`, `type`, `sender` (checked with `is_instance_valid`),
  `sender_id`, `kind: StringName`, `position`, `direction`, `value: float`, `posted_at` (channel seconds), `ttl`, `claims_left`, claim records).
- **Delivery is deferred and double-buffered:** `post()` during tick *k* goes to an outbox; `Encounter.tick()` (which runs after every member) calls
  `comms.flush(delta)` as its **last** step: expire, then append the outbox to the inbox. Receivers read on tick *k + 1*. A sender never reads its own
  message. Delivery order = post order. Messages are **facts**, never orders; `TARGET_MARKED` carries claim slots.
- **Brain side** (`global/enemy_ai/enemy_brain.gd`): `var comms: SquadComms = null` (set by `EncounterDirector` before `add_child()` in `_spawn_instance()`,
  and in `_adopt()`; null everywhere else), `func comms_kind() -> StringName` (virtual, default `&""`; families return `&"swarm"`, `&"razor"`, `&"fighter"`,
  `&"gatling"`, `&"bomber"`, `&"sniper"`, `&"ram"`, `&"corvette"`, `&"support"`, `&"mine_layer"`, `&"hacker"`, `&"gunship"`, `&"carrier"`),
  `post(type, position, direction := Vector2.ZERO, value := 0.0, claims := 0)` (no-op when `comms` is null), `inbox(type) -> Array` (unread live
  messages of that type not sent by this brain; advances this brain's read mark; `[]` when null), `react_ready(type) -> bool` / `reacted(type)`
  (per-receiver cooldown `SquadComms.REACT_COOLDOWN` 3.0 s on channel time; `reacted()` also counts the reaction on the channel for tests).
- **A reaction is a bounded impulse:** consulted only where the brain makes that decision anyway (pass derivation, ordnance choice, salvo kind, AIM
  entry, ward selection, lane choice); it **never interrupts a committed or telegraphed phase** and never makes `accepts_tow()` lie; it draws from the
  brain's `rng` only when a message is actually consumed; it shows through motion or the existing `StateLight`, never new art.
- **Bit-identical when off:** with `comms == null` every brain is today's code path. Each reacting family gets a differential row: the same seeded run with
  `comms` null and with a quiet channel (no other members) hashes identically.
- **Idle:** `IdleProfile` (`global/enemy_ai/idle_profile.gd`, `RefCounted`), `enum Kind { RING, LOOP, FIGURE_EIGHT, BURSTS, FORMATION, ESCORT }`
  (append-only; RING = no profile object, the brain's existing ring code). Chosen per family by a config `@export var idle_profile: int` (default RING).
  The profile owns its **own** `RandomNumberGenerator` (seed `rng_seed ^ IdleProfile.SEED_SALT`, 0 = randomize) so no brain draw moves. It only issues
  mover requests; `AnchorIdle` still decides *when* a ship is idle. Every kind keeps the ship within the family's `idle_radius` of its anchor (ESCORT /
  FORMATION: see §2.13).
- **Idle tier:** opt-in through `EncounterTether.idle_tier` (false by default, set true by `EncounterCatalog.tether_for()` for non-bespoke scenes). A calm
  far member thinks every `EnemyBrain.IDLE_THINK_TICKS` (6) ticks; the mover repeats the last request in between. No tether = today.
- **Lifecycle addition:** `AnchorIdle.Lifecycle.REGROUPING` (appended; `update()` reports `State.RETURNING`), `AnchorIdle.regroup(point, seconds)`,
  written only by `Encounter`.
- **Director additions:** `EncounterDefinition.reinforcement` (null default), `EncounterDirector.request_reinforcement(enc)`,
  `SpawnResult.ALREADY_REINFORCED` (appended), a separate reinforcement rng stream (`encounter_seed ^ 0x2E1F0C3`).
- **Rules that stay:** single writer of motion (`test_enemy_mover_single_writer.gd`, empty allowlist — the channel, profiles, encounters and director never
  write `velocity` / `rotation` or call `move_and_slide()`); brain clock = accumulated `delta` (no `Timer`, `create_timer`, `_process`); perception only through
  `TargetInfo`; a new `signal` declares exactly what it emits; per-tick prints only under `OS.is_stdout_verbose()`; never hand-type a `uid://`;
  `test_sector_hub_patrol.gd` green **unedited** (22 frame-0 draws, clearance sweeps); every Phase 13 row green — a measured fight row that fails because a
  reaction changed it is investigated and reported, **never widened**.
- **Gate time:** GUT ≤ 240 s after every task (escalation line 237 s). t1 frees ≥ 18 s first. Allotments: t2 0.4, t3 0.8, t4 1.2, t5 0.8, t6 0.8, t7 0.5,
  t8 0.8, t9 0.6, t10 0.6, t11 0.4, t12 0.8, t13 0.8, t14 0.5, t15 8.0 s. Run `scripts/gate-time.sh` before and after; report both. Tests follow
  `tests/README.md` (rules 1–4, hand-ticked worlds freed with `free()`, `_expire_ordnance()` every 30 ticks in long hand-ticked fights).
- **Docs and log:** a structural change runs the `updating-project-docs` skill (module docs, `PROJECT.md`, per-entity `ENEMY.md`, `CLAUDE.md`); a deviation
  a later phase depends on is appended to `DECISIONS.md` under this phase's section. **Nothing here was play-tested**; say so wherever a number is judged.

## 1. Problem

In Open Space today every enemy fights alone. An encounter is a registry (Phase 13): its members wake together and go home together, but a sniper, a bomber
and two fighters in one encounter know nothing about what the others are doing, so the player meets ten independent projectiles rather than a small
tactical scenario (IDEAS §18). Idle ships mostly fly the same circle round their anchor (13 near-identical copies), and an idle ship costs exactly what a
fighting one costs (measured: `2-research.md` §1.2). The four §19 encounters exist as data, but their role sentences ("Mine Layer closes escape routes,
Fighters force movement, Sniper attacks from outside view") are not delivered by any mechanism, five of the seven §37 combinations do not exist, and the
§42 chain ("player boosts away … carrier arrives and launches another squad") cannot happen without a script.

After this phase: an encounter carries a channel of eight facts; a handful of families answer specific facts with one bounded change to their next
decision; idle ships fly family-specific paths at a lower cost; the combinations and the strike group are director definitions; and one automated replay
proves the §42 chain emerges from a single definition with only the player scripted.

## 2. Design

### 2.1 Scope after the re-check

Re-validated against the code and the Phase 1–13 as-built notes (`2-research.md` §1):

| Scope item | Status before this phase | This phase |
|---|---|---|
| §18 channel, eight messages | nothing; `SquadController` is a same-family role board ("not a message bus", Ph2) and stays unchanged | build (§2.2–§2.8) |
| §18.5 idle for every family | turret scan arcs and the Razor's reversing orbit **done**; 13 families fly one copied ring | new kinds LOOP, FIGURE_EIGHT, BURSTS, FORMATION, ESCORT (+ dock legs) (§2.11–§2.13) |
| "idle cheaper than combat" | false today (idle ≈ combat cost; ≈ 75 % is the mover's hazard work) | Hazards pre-filter (§2.15) + idle think tier (§2.14) |
| natural handover | `AnchorIdle` NOTICING exists (Ph2 / Ph13) | measured continuity rows per profile, no new machinery (§2.12) |
| §19 four encounters | **done as data** (Ph13 t8) | their role sentences via reactions (§2.4–§2.6) |
| §37 combinations | Support + Ram (ambient) and Carrier + Support + Drones (inside convoy) exist | seven dynamic definitions (§2.9) |
| §42 chain | every single-ship step exists except "react to each other" and "carrier arrives" | reactions, regroup, reinforcement, acceptance replay (§2.7, §2.10, §2.16) |
| §41 Phase 6 | done (Ph13) | append definitions only |
| §40 "support changes target when ally dies", "squad reassigns leader", "formation recovery" | done (Ph5 t11, Ph2 / Ph3) | encounter-level counterparts only (§2.7, §2.8) |

Earlier decisions touched: **Ph2 "engagement is shared state, not a message bus"** stands — the channel sits beside `SquadController`, which is not changed.
**Ph10 t8 "carrier children never dock"** stands — dock legs are motion only, nothing is freed or re-launched (§2.13). **Ph13 "no re-anchor on contact"**
stands — `PLAYER_BOOSTING` never moves an anchor or a leash.

### 2.2 The squad channel (`SquadComms`)

**Owner and lifetime.** `Encounter._init()` builds `comms = SquadComms.new()`. Members hold the only other strong references (through `EnemyBrain.comms`), as
with `SquadController`. `Encounter.cleanup()` calls `comms.clear()` (drops every message and claim). No `EventBus` signal is added (rejected: global scope,
connection-order delivery, reentrancy — `2-research.md` §3.1 A3); no direct signal wiring between members (rejected: synchronous, order-dependent, A4).

**Hand-out.** `EncounterDirector._spawn_instance()` sets `brain.comms = enc.comms` next to the existing `tether` line, before `add_child()`.
`EncounterDirector._adopt()` sets it for adopted children (hangar launches, tender drones, boss escorts). A `TwinLaserPairSpawn`'s drones get it through the
capture/adopt path like their tether.

**API** (all on channel time `comms.time`, advanced by `flush(delta)`):

| Member | Meaning |
|---|---|
| `enum Type { TARGET_MARKED, BEGIN_ATTACK, PLAYER_BOOSTING, ALLY_DAMAGED, ALLY_DESTROYED, RETREAT, REPOSITION, FORMATION_BROKEN }` | append-only |
| `const DEFAULT_TTL` | per type, seconds: TARGET_MARKED 3.0, BEGIN_ATTACK 1.5, PLAYER_BOOSTING 1.5, ALLY_DAMAGED 1.0, ALLY_DESTROYED 3.0, RETREAT 3.0, REPOSITION 3.0, FORMATION_BROKEN 5.0 |
| `const REACT_COOLDOWN := 3.0` | per receiver per type |
| `post(type, sender: Node, kind: StringName, position: Vector2, direction := Vector2.ZERO, value := 0.0, claims := 0, ttl := -1.0) -> Message` | to the outbox; `ttl < 0` = `DEFAULT_TTL[type]`; `seq` monotonic |
| `flush(delta)` | `time += delta`; drop inbox messages with `time - posted_at >= ttl - 1e-6`; append outbox (post order); clear outbox |
| `unread(type, reader_id, last_seq) -> Array` | live inbox messages of `type` with `seq > last_seq`, not sent by `reader_id`, oldest first |
| `claim(msg, reader_id, preferred_side := 0) -> int` | 0 = refused (no slots left, already expired, or already claimed by this reader); else the side granted: the first claimant gets its `preferred_side` (±1), the second the opposite of the first |
| `refresh(msg_sender_id, type)` | resets `posted_at` of that sender's newest live message of `type` (used by REPOSITION → TARGET_MARKED, §2.4) |
| `note_reaction(type, reader_id)` / `reactions(type) -> int` | counters for tests and the acceptance log |
| `player_boosting: bool`, `boost_direction: Vector2`, `boost_ended_at: float` (−INF before any end), `support_alive: bool`, `formation_broken: bool` | state written only by `Encounter` (§2.3) |
| `record: bool` (false) / `log: Array` | when true, `post` and `note_reaction` append `[time, "post"|"react", type, sender_id/reader_id, kind]` (test-only; the acceptance replay sets it) |
| `clear()` | everything above back to empty |

`EnemyBrain` keeps a `Dictionary` type → last read `seq`; `inbox(type)` calls `unread()` and advances it. `react_ready(type)` is true when this brain has not
reacted to `type` within `REACT_COOLDOWN` of channel time; `reacted(type)` stamps it and calls `note_reaction()`.

**Test rows (t2, `tests/unit/test_squad_comms.gd` + `tests/integration/test_squad_comms_routing.gd`):**
1. A post on tick *k* is not readable on tick *k*; readable after `flush`; gone at `ttl` (boundary: exactly `ttl - 1e-6` and `ttl`).
2. Order: three posts read back in post order; a sender never reads its own.
3. `inbox()` returns each message once per reader; two readers each get it.
4. Claims: slots 2 → first claimant gets its preferred side, second the opposite, third refused; one reader cannot claim twice; an expired message refuses.
5. Freed sender: a message whose sender was freed is still delivered, `is_instance_valid(sender)` false, no error.
6. Scope: two encounters from one director; a post in one is never in the other's inbox.
7. Hand-out: members spawned by `spawn_at()` and an adopted orphan share their encounter's `comms`; a scene-placed enemy and an Assault wave spawn have
   `comms == null`.
8. Cleanup: `cleanup()` clears the channel; `scripts/check-test-leaks.sh` shows no new leak.
9. `react_ready` / `reacted` cooldown at 3.0 s (boundary 2.99 / 3.0).

### 2.3 Encounter sensing and brain-side posting

**Encounter-side sensors** (in `Encounter.tick()`, after the existing unit leash / re-engage / status steps, then `comms.flush(delta)` last):

| Message | Rule |
|---|---|
| `PLAYER_BOOSTING` | only while `engaged()`. Cruise = the player node's duck-typed `cruise_speed()` if it answers, else `SquadComms.DEFAULT_CRUISE` 420 (the harness player is a bare `CharacterBody2D`). **Start** (edge): speed > `BOOST_START_FACTOR` 1.15 × cruise → post once (position = player, direction = velocity normalised), `player_boosting = true`, `boost_direction` = that direction. **End:** speed < cruise for `BOOST_END_HOLD` 0.5 s → `player_boosting = false`, `boost_ended_at = time` (no message). A new start needs a prior end (hysteresis). Velocity-based on purpose: no player-ship change, and the harness can raise it. |
| `ALLY_DAMAGED` | every member's root `Health` (a second connection beside the Ph13 wired one; adopted members too): a decrease posts (sender = member, position = member, value = health fraction left), coalesced to ≤ 1 per member per `DAMAGE_COALESCE` 0.5 s. The Ph13 `notify_damaged()` re-engage is unchanged. |
| `ALLY_DESTROYED` | a member's `died` signal (`BaseEnemy.died`): post (sender = member, kind = its brain's `comms_kind()`, position). A cleanup free, a warp-out or any free without `died` posts nothing. |
| `FORMATION_BROKEN` | once per encounter, edge: a member whose `comms_kind()` is in `SquadComms.LINCHPIN_KINDS` (`[&"support"]`) dies, **or** killed combat members ≥ `BREAK_LOSS_FRACTION` 0.5 × the combat members at spawn (members with `counts_toward_wave_clear` added by `add_member(…, adopted = false)`). Sets `formation_broken = true`; position = centroid of the live combat members. Its consequences are §2.7, §2.8 and §2.10. |
| state | `support_alive` = any live member with `comms_kind() == &"support"`, refreshed every tick |

The existing Ph13 reactions (unit re-engage, damage re-engage, unit leash, `hold_home`) stay exactly as they are (`2-research.md` §3.1 choice (i)).

**Brain-side posts** (one line each through `EnemyBrain.post()`, at the phase entry named; `comms_kind()` overrides added to every family below):

| Family | Phase entry → message (position / direction / claims) |
|---|---|
| Sniper | LOCK → `TARGET_MARKED` (locked aim point / sniper → aim point / claims 2); BREAK_CONTACT → `REPOSITION` (own position) |
| Hacker Frigate | TELEGRAPH → `TARGET_MARKED` (player position / claims 2) (H6 mark-and-flank); BREAK_OFF → `REPOSITION` |
| Swarm Drone | WINDUP entered by the squad LEAD (or a solo drone) → `BEGIN_ATTACK` (own position / attack direction) |
| Fighter | RUN_IN entered by a LEAD or a solo fighter → `BEGIN_ATTACK` (`pass_start` / `pass_dir`) |
| Bomber | RUN → `BEGIN_ATTACK` (the run line's start point / run direction) |
| Missile Corvette | TELEGRAPH → `BEGIN_ATTACK` (the salvo aim point / launch direction) |
| Ram Corvette | WIND_UP → `BEGIN_ATTACK`; Razor Drone WINDUP → `BEGIN_ATTACK` |
| Mine Layer | BREAK_OFF → `REPOSITION` |
| Heavy Gunship | EMERGENCY → `RETREAT`; Carrier PANIC → `RETREAT` |

Gatling, Twin-Laser, Laser Tender, Space Fortress, Dreadnought, turrets and the Salvage Drone post nothing this phase (recorded in §2.18).

**Test rows (t3, `tests/integration/test_squad_comms_sensing.gd`, harness world with a director):** boost start posts once at 1.15 × 420 (boundary 1.149 /
1.151 × cruise); a 0.4 s dip below cruise does not end it, 0.5 s does; a second start before an end posts nothing; nothing posted while not `engaged()`;
a player answering `cruise_speed()` 300 starts at 345. `ALLY_DAMAGED` coalescing (a 10-hit/s stream posts ≤ 2 per second per member). `ALLY_DESTROYED` on a
kill, not on `cleanup()`. `FORMATION_BROKEN` once on a support kill; once at exactly 50 % losses (boundary 49 %); never twice. One posting row per family in
the table (hand-built channel, phase forced, the message read back with its fields), each run in Open Space; one Assault row proving the same phase entry
with `comms == null` posts nothing and errors nothing.

### 2.4 Fighter reactions

The fighter is the main receiver (§18 example, §42, Bomber + Fighter, Missile Corvette + Fighter). All four reactions go through **one seam**: a
production `_reaction_kind: int = -1` consulted in `_kind_for()` **after** the test seam `forced_pass_kind` and **before** the squad role and solo
alternation, plus an optional `_reaction_lead: float = -1.0` that `_derive_pass()` uses instead of `Steering.clamped_lead_time(...)` when set. They are read
only when `_derive_pass()` runs unlatched (APPROACH / TURN / REPOSITION), so a RUN_IN or EXTEND is never changed. Messages are read in a
`_read_comms()` call at the top of the combat tick (no-op without `comms`).

| Message (sender kind) | Reaction |
|---|---|
| `TARGET_MARKED` (any) | if the fighter is within `MARK_RESPONSE_RANGE` 1800 px of the mark and `react_ready`: `claim(msg, id, preferred_side)` where preferred_side = the side of the line (marker → mark point) the fighter is on. Granted → while the mark lives, every derived pass is `FLANK_LEFT` (side −1) / `FLANK_RIGHT` (+1) with heading reference = the mark's direction. A third fighter is refused and flies its normal pass. A `REPOSITION` from the same marker calls `comms.refresh(marker_id, TARGET_MARKED)` once — fighters flank "while the sniper relocates" (§18). |
| `PLAYER_BOOSTING` | next pass: a flank on the side the fighter is on relative to `boost_direction` through the player, with `_reaction_lead = LEAD_MAX`; one pass |
| `BEGIN_ATTACK` (`&"bomber"`) within 1800 px | next pass: the flank on the side of the player **away from** the bomb line's start point (Bomber + Fighter: "fighters exploit the remaining space"); one pass |
| `BEGIN_ATTACK` (`&"corvette"`) within 1800 px | the next RUN_IN entry is held until `CORVETTE_FOLLOW_DELAY` 1.0 s after the message (never once latched), then derived with `_reaction_lead = LEAD_MAX` ("rockets force turns; fighters attack the new direction"); one pass |

Precedence when several are live: a granted mark > corvette hold > bomber side > boost. A reaction never changes `passes`, the engagement budget, the
burst or fire cadence. Gatlings do not react (their convergence is already a squad protocol; H2 stays unbuilt).

**Test rows (t4, `tests/integration/test_fighter_reactions.gd`, Open Space harness, hand-ticked; the sniper rows use a real `sniper.tscn` on the same
channel):** (1) sniper LOCK → exactly two of three fighters claim, on opposite sides, each next `pass_kind` a flank on its claimed side; the third keeps
its role pass; (2) the claim ends with the mark's ttl, and a sniper `REPOSITION` extends it once; (3) boundary: a fighter mid-RUN_IN when the mark arrives
finishes the pass unchanged (`pass_dir` identical every tick to the end of EXTEND); (4) boost → next pass a flank with lead `LEAD_MAX`; (5) bomber line
→ flank on the far side from the line start; (6) corvette BEGIN_ATTACK → RUN_IN entry ≥ message + 1.0 s; (7) cooldown: a second boost within 3 s does
nothing; (8) differential: seeded 20 s fighter-pair run with `comms` null vs a quiet channel hashes identically (position, velocity, phase, `pass_kind`,
rounds fired); (9) beyond 1800 px nothing reacts (boundary 1799 / 1801).

### 2.5 Swarm Drone, Razor Drone and Sniper reactions

| Family | Message | Reaction (bounded) |
|---|---|---|
| Swarm Drone | `PLAYER_BOOSTING` | for `BOOST_REACT_SECONDS` 3.0 s the squad LEAD's (or solo drone's) CLOSE_IN aim point is `Steering.lead_target()` with lead time + `SWARM_BOOST_LEAD` 0.4 s ("swarm predicts the new path"; first consumer of `lead_target`). Flanks and REAR keep their role geometry. Never inside WINDUP / BURST. |
| Razor Drone | boost end (`comms.boost_ended_at` within the last 3.0 s **and** the player's facing · `boost_direction` < 0, i.e. it turned back) | its next attack lane is chosen in the player's **current rear sector** (within ±60° of −facing): `_try_start_attack()` rejects lanes outside it until `RAZOR_BLIND_WINDOW` 4.0 s after the turn, then falls back to today's rule. Owner choice 6: "previous blind side" = behind the player's new facing (it was ahead of the boosting player). Never changes a WINDUP / DASH in progress. |
| Sniper | `BEGIN_ATTACK` (`&"swarm"`) | if in SETTLE, line of sight clear (`can_see_player()`) and AIM is otherwise allowed: enter AIM now instead of finishing the settle ("drones force movement while the sniper punishes predictable escape paths"). Never from any other phase. |

The Sniper's own posting (`TARGET_MARKED` / `REPOSITION`) is §2.3's. Its relocation ("disappears off-screen") is unchanged.

**Test rows (t5, appended to `test_swarm_drone.gd`, `test_razor_drone.gd`, `test_sniper.gd` or a new `test_swarm_razor_sniper_reactions.gd`):** swarm
lead's aim point moves ≥ 0.4 s × player speed farther along the boost than without a message (paired run); a REAR drone's slot unchanged; razor lane
after a turn-back lies in the rear sector (angle to facing > 120°) on 8 seeds, control without the message has at least one front lane; razor ignores the
boost end if the player did not turn (facing · boost_direction > 0); sniper in SETTLE enters AIM the tick after the swarm message; sniper in RELOCATE does
not; differential rows (null vs quiet channel) for all three.

### 2.6 Bomber, Mine Layer and Missile Corvette reactions

| Family | Message | Reaction (bounded) |
|---|---|---|
| Bomber | `PLAYER_BOOSTING` | in APPROACH only: re-choose now (`_needs_choice = true`) with kind `EnemyOrdnance.Kind.MINE` forced for that choice, so the existing predictive `_choose()` lays the line across the retreat route; RUN still begins only when `_on_line()` holds. Never in RUN / ESCAPE. |
| Mine Layer | `PLAYER_BOOSTING` | in APPROACH or REPOSITION: the next `plan_pass()` uses the fence form ahead of the predicted path (sniper ambush: "Mine Layer closes escape routes"). Never in LAY. |
| Missile Corvette | `PLAYER_BOOSTING` | in HOLD_ARC: next `_roll_kind()` returns DUMB (predicted-path aim, through the existing `_forced_kind` seam) and `salvo_cooldown = minf(salvo_cooldown, config.boost_salvo_cooldown)` (new config field, 1.0 s); TELEGRAPH still needs the launch cone and `_attack_allowed()`. Never in TELEGRAPH / SALVO. |

**Test rows (t6, `tests/integration/test_ordnance_reactions.gd`):** the bomber's chosen line crosses the segment player → player + v × 2 s (boost
velocity) and the control without a message does not on the pinned seed; the mine layer's next plan is the fence form and lies ahead of the predicted
path; the corvette's next salvo kind is DUMB and its cooldown ≤ 1.0 s; boundary per family: a message during RUN / LAY / TELEGRAPH changes nothing that
phase (the planned line / salvo identical); differential rows; `boost_salvo_cooldown` added to the corvette config passes
`test_config_instance_isolation.gd`.

### 2.7 The collapse: regroup on `FORMATION_BROKEN`

"Player kills Support → formation collapses" (§42) and §17's "formation contracts" are delivered once, at encounter level, for every plain-shape family,
by reusing Phase 13's regroup:

- `AnchorIdle.Lifecycle.REGROUPING` is **appended**; `update()` reports `State.RETURNING` while in it (so no brain phase enum changes). New API:
  `regroup(point: Vector2, seconds: float)` (no-op unless the lifecycle is VISIBLE, FAR or REENGAGE, and never while LEASHED), `is_regrouping()`,
  `regroup_point`. When `seconds` have elapsed it re-enters combat exactly as REENGAGE does (NOTICING-style re-notice using `reengage_notice_factor`).
  `lose_radius` / leash rules keep priority (a member beyond its leash goes LEASHED, not REGROUPING).
- `Encounter.tick()`, on the tick it posts `FORMATION_BROKEN`, calls `regroup(centroid, REGROUP_SECONDS)` (2.5 s) on every live member whose tether has
  `leash_radius > 0` (so bespoke members — Carrier, Fortress, Dreadnought, Twin-Laser — are never regrouped).
- `EnemyBrain.return_home()` gains one branch: `elif idle.is_regrouping(): mover.regroup(idle.regroup_point, idle.slot_index, idle.slot_count,
  idle.slot_spacing, speed)`. Brains already enter RETURNING only when not committed, so a charge, burst or salvo finishes first.

**Test rows (t7, appended to `tests/unit/test_anchor_idle.gd` and `tests/integration/test_encounter_lifecycle_brains.gd`):** REGROUPING reports
RETURNING; ends after 2.5 s into combat (boundary 2.49 / 2.5); a LEASHED member ignores `regroup()`; differential row (no `regroup()` call = today's
machine); a scout + fighter encounter with a support killed: every non-bespoke survivor enters REGROUPING the next tick, flies toward the centroid, and is
back in combat by 2.5 s + notice; a ram in CHARGE finishes the charge before RETURNING.

### 2.8 Support Ship and Carrier reactions

| Family | Message / state | Reaction (bounded) |
|---|---|---|
| Support Ship | `ALLY_DAMAGED` | if the damaged member is a legal candidate (`best_candidate()`'s filter) and `react_ready`: `min_ward_seconds` is waived **once** for it, so `_update_selection()` may switch to it this tick if its score ≥ `ward_switch_margin` × the ward's ("Support repairs the wounded fighter"). Never during ESCORT. |
| Support Ship | `RETREAT` | if the sender is a legal candidate: same waiver for the sender ("covers the retreat"). |
| Carrier | `comms.support_alive` | while true, the hangars use `launch_period × config.supported_launch_scale` (new field, 0.6) for the next due time and `hangar_live_cap + config.supported_cap_bonus` (new field, 1) / `carrier_live_cap + 1`; recomputed at each `_open()` (Carrier + Support + Drones: "destroying the support first reduces the carrier's ability to regenerate its escort force"). |
| Carrier | `FORMATION_BROKEN` | the earliest-due live hangar that may launch gets `due = min(due, clock)` once (its 0.8 s door telegraph still runs; caps still apply). |

`CarrierHangars` gets the scale / bonus through a small setter the brain calls each tick (`set_support(alive: bool)`); with it never called the hangars are
today's (Ph10 rows unedited).

**Test rows (t8, appended to `test_support_ship.gd`, `test_carrier_hangars.gd`):** support with a ward held 0.2 s switches to a damaged fighter the tick
after `ALLY_DAMAGED` (control: without the message it waits `min_ward_seconds`); not during ESCORT; RETREAT waiver; carrier with `support_alive` true opens
its second launch at 0.6 × 9 s = 5.4 s after the first (boundary) and holds 4 children per hangar; false again → 9 s; `FORMATION_BROKEN` opens the next
hangar within one tick + 0.8 s; a destroyed hangar never launches on it; differential rows.

### 2.9 Encounter definitions (§19, §37, §42)

The §19 four (`scout`, `sniper_ambush`, `heavy_patrol`, `convoy`) are unchanged. Appended to `EncounterCatalog.hub_dynamic()` in this order (threat from
`ShipConfig.threat_cost`: Swarm 1, Razor 2, Fighter 2, Support 3, Bomber 4, Sniper 4, Ram 4, Missile Corvette 5, Heavy Gunship 10, Carrier 16):

| id | weight | anchor rule / distance | entries (scene ×count, squad key, placement) | threat / members | rationale delivered by |
|---|---|---|---|---|---|
| `swarm_sniper` | 0.5 | PLAYER_AHEAD 1400 | Swarm ×3 `swarm` ANCHOR 120; Sniper PLAYER_BEHIND 1400 | 7 / 4 | swarm `BEGIN_ATTACK` → sniper AIM (§2.5) |
| `bomber_fighters` | 0.5 | PLAYER_AHEAD 1400 | Bomber ANCHOR 0; Fighter ×2 `fighters` ANCHOR 160 | 8 / 3 | bomber `BEGIN_ATTACK` → far-side flank (§2.4) |
| `support_ram` | 0.5 | PLAYER_AHEAD 1400 | Ram ANCHOR 0; Support ANCHOR 160 | 7 / 2 | existing ward + repair; `ALLY_DAMAGED` waiver (§2.8) |
| `carrier_sniper` | 0.5 | PLAYER_AHEAD 1600 | Carrier ANCHOR 0; Sniper PLAYER_BEHIND 1400 | 20 / 2 | composition only (the sniper's relocation keeps it outside the hangar fight; no new reaction, recorded) |
| `gunship_swarm` | 0.5 | PLAYER_AHEAD 1600 | Heavy Gunship ANCHOR 0; Swarm ×3 `swarm` ANCHOR 160 | 13 / 4 | swarm boost lead (§2.5); gunship suppression unchanged |
| `corvette_fighters` | 0.5 | PLAYER_AHEAD 1400 | Missile Corvette ANCHOR 0; Fighter ×2 `fighters` ANCHOR 160 | 9 / 3 | corvette `BEGIN_ATTACK` → fighter hold + lead (§2.4) |
| `carrier_escort` | 0.5 | OBJECTIVE 1300 (convoy spread) | Carrier ANCHOR 0; Support ANCHOR 160; Swarm ×3 `swarm` ANCHOR 160 | 22 / 5 | `support_alive` launch link (§2.8) |
| `strike_group` | 0.25 (owner choice 3) | PLAYER_AHEAD 1400 | Swarm ×3 `swarm` ANCHOR 120; Fighter ×2 `fighters` ANCHOR 160; Bomber ANCHOR 160; Sniper PLAYER_BEHIND 1400; Missile Corvette ANCHOR 160; Razor ANCHOR 120; Support ANCHOR 160; `reinforcement` = `carrier_reinforcement` | 25 / 10 | the §42 chain (§2.16) |

`carrier_reinforcement` (not in the roll, returned by `EncounterCatalog.carrier_reinforcement()`): DYNAMIC, one Carrier, anchor rule ANCHOR (relative to
the parent encounter's anchor) at 1400 px, spread 360, `engage_on_spawn` true, threat 16. Every new definition uses `_dynamic()` (inbound, grace 2 s,
search 5 s, `leash_for()`), so `Encounter.leash_for_placement()` sizes each instance. Type caps (Carrier 1, Gunship 1, Sniper 2, Mine Layer 1) are unchanged:
a carrier definition cannot roll while another carrier is live.

Weights: §19 four total 9.0 of 12.75 (≈ 71 %). Appending changes which encounter a given seed rolls: `test_the_catalog_holds_the_four_dynamic_definitions`
is updated **deliberately** to the twelve ids, weights, threats and member counts (DECISIONS entry). Every other dynamic row must stay green unedited; if
a pinned seeded row moves, the lever is to have that row set `director.dynamic_defs = EncounterCatalog.hub_dynamic().slice(0, 4)` (the Phase 13 roll),
stated in DECISIONS — never a widened bound.

**Test rows (t9, appended to `tests/integration/test_encounter_dynamic.gd`):** the twelve-definition table; per new definition one `spawn_at()` row
(every member placed, the expected squads share one `SquadController`, all share one `comms`, `threat()` as tabled, no member leashed on the first tick,
`leash_radius` ≤ 4500); the carrier definitions refuse while another carrier is live (`TYPE_CAP`); a 64-seed roll frequency row (each new id appears,
§19 four ≥ 60 %), computed once.

### 2.10 Reinforcements: "Carrier arrives"

Owner choice 1 (default R-b of `2-research.md` §3.8.2):

- `EncounterDefinition.reinforcement: EncounterDefinition = null`. `Encounter` gains `reinforced: bool` and `reinforce_retry: float`.
- `EncounterDirector._tick_reinforcements()` (after each encounter's `tick()` in the director's tick, Open Space only): for an ACTIVE encounter with
  `comms.formation_broken`, a non-null `definition.reinforcement`, not `reinforced`, and `reinforce_retry <= 0`: call `request_reinforcement(enc)`; on refusal
  `reinforce_retry = RETRY_SECONDS` (5); give up `REINFORCEMENT_WINDOW` 30 s after the break.
- `request_reinforcement(enc: Encounter) -> SpawnResult` refuses, in order: `NO_PLAYER`, `ALREADY_REINFORCED` (appended to `SpawnResult`), `LIVE_CAP`
  (owned 48 / dynamic members 12), `TYPE_CAP`, `THREAT` (engaged + dynamic threat + the reinforcement's threat > `difficulty_budget` +
  `reinforcement_allowance`, a new `@export` default 16), `NO_PLACEMENT`. Placement: `SpawnPlacement.find()` with the reinforcement definition's anchor rule
  (ANCHOR → centred on `enc.anchor`), `max_from_player` 2000 and the 1200 px view floor, drawing from a **separate** rng stream (`_reinforce_rng`, seeded
  `encounter_seed ^ 0x2E1F0C3`, randomized at 0), so no existing dynamic or event seed moves.
- The reinforcement members **join the parent encounter** (same `Encounter`, same `comms`, same leash; spawned through `_spawn_instance()` inside
  `_with_capture(enc, …)`, so its hangar children are adopted by the same encounter). `reinforced = true` on success. At most one per encounter, so 46 threat is
  the ceiling for one strike group.

**Test rows (t10, `tests/integration/test_encounter_reinforcement.gd`):** a strike group with its support killed spawns one Carrier 1200–2000 px from the
player within one director tick, a member of the same encounter with the same `comms`, inbound; never a second; refused `TYPE_CAP` with a convoy live,
retried every 5 s, abandoned after 30 s; `THREAT` refusal at allowance 0 (boundary: exactly budget + allowance accepted); a definition without a
reinforcement never requests; the reinforcement stream does not move `test_the_same_encounter_seed_reproduces_600_s`; Assault: the director is inert.

### 2.11 Idle profiles (`IdleProfile`)

`global/enemy_ai/idle_profile.gd`, `class_name IdleProfile extends RefCounted`, pure motion through the mover:

```
enum Kind { RING, LOOP, FIGURE_EIGHT, BURSTS, FORMATION, ESCORT }   # append-only
const SEED_SALT := 0x1D1E
func _init(kind: int, anchor: Vector2, radius: float, idle_speed: float, cruise: float, seed: int)
var host: Node2D            # ESCORT: the node circled; FORMATION: the leader
var slot_index := 0, slot_count := 1
func reset() -> void        # on IDLE entry (the brain calls it where it zeroes _phase_time)
func tick(delta: float, mover: EnemyMover, pos: Vector2) -> void   # exactly one primary request
```

- **Own rng**, seeded `seed ^ SEED_SALT` (0 → randomize). All shape parameters are drawn at construction and per leg; the brain's `rng` is never touched.
- **Curves are followed by a lookahead point** (P3 inside P2): the profile advances a phase θ by `idle_speed` (rad/s, the family's existing number) and
  requests `mover.seek(point(θ + LOOKAHEAD_RAD 0.35), cruise)`; the mover's acceleration smooths it. No per-tick allocation.
- **LOOP** (asymmetric patrol): ellipse centred at `anchor + c`, |c| drawn 0–0.2 r; semi-major `a = r − |c|`, aspect drawn 1.4–2.0, axis angle and direction
  drawn; θ rate × (1 ± 0.25) varying with curvature (slow on the long sides, quick round the ends).
- **FIGURE_EIGHT:** lissajous 1 : 2 (`x = a sin θ`, `y = (a/2) sin 2θ`), `a = r`, rotated by a drawn axis angle.
- **BURSTS** (hop and hold / braking bursts): legs drawn on the profile rng: HOP (arrive at a perch on the ring at r × 0.6–1.0, bearing ± 60–150° from the
  current one, at cruise), HOLD (request zero velocity, `hold_min`–`hold_max` s), SURGE (seek along the ring at 1.6 × cruise for 0.4 s). Two presets:
  `PERCH` (sniper: HOP then HOLD 2–4 s) and `ENGINE_TEST` (ram: HOP, HOLD 0.4–0.8 s, SURGE).
- **FORMATION:** `mover.formation_slot()` behind `host` (the squad LEAD, who flies LOOP), slot offset from `slot_index`; falls back to LOOP when the host is
  gone.
- **ESCORT:** a ring round `host.global_position` at `escort_radius` with `Steering.ring_slot(slot_index, slot_count)` spacing, angle advancing at
  `idle_speed`; optional dock legs (§2.13); falls back to RING round the brain's own anchor when `host` is invalid.
- **Reach invariant:** LOOP, FIGURE_EIGHT and BURSTS keep the requested point within `radius` of the anchor; the ship stays within `radius + 30` px once
  settled (the margin existing ring rows use).

**Test rows (t11, `tests/unit/test_idle_profile.gd`, no physics, a stub mover recording requests):** each kind's requested points stay within `radius`
over 120 s; LOOP is asymmetric (max/min distance from its centre ≥ 1.4) and same-seed reproducible, different seeds differ; FIGURE_EIGHT crosses its centre
twice per period; BURSTS PERCH holds 2–4 s and ENGINE_TEST holds 0.4–0.8 s (boundaries); FORMATION / ESCORT fall back when the host is freed; constructing a
profile does not advance a given brain `rng` (draw a value before and after); one request per `tick()`.

### 2.12 Family → profile table and migration

Config field `@export var idle_profile: int = IdleProfile.Kind.RING` (and, where a kind needs it, `idle_burst_preset`) on each migrated family's config;
the shipped `.tres` sets the table's kind. The brain builds the profile lazily on its first IDLE tick (after every existing draw) when the kind is not RING,
calls `reset()` where it zeroes `_phase_time` for IDLE, and in `_tick_idle()` calls `idle_profile.tick(delta, mover, actor.global_position)` instead of its
`mover.orbit(...)` line. RING keeps today's line unchanged.

| Family | Profile | Task |
|---|---|---|
| Bomber | LOOP (wide) | t12 |
| Missile Corvette | LOOP | t12 |
| Heavy Gunship | LOOP (slow; mounts keep `scan()`) | t12 |
| Mine Layer | FIGURE_EIGHT | t12 |
| Sniper | BURSTS `PERCH` | t12 |
| Ram Corvette | BURSTS `ENGINE_TEST` | t12 |
| Fighter / Gatling Interceptor pairs | LEAD: LOOP; others: FORMATION on the LEAD; solo: LOOP | t13 |
| Support Ship | ESCORT round `best_candidate()` evaluated on IDLE entry and every 5 s (no ward claim taken), else RING | t13 |
| Carrier hangar children (swarm / fighter / gatling) | ESCORT round their carrier, with dock legs | t13 |
| Swarm Drone | its own shared ring + flock (unchanged signature) | — |
| Razor Drone | its own irregular legs (Ph2 signature, the BURSTS reference) | — |
| Hacker Frigate | its own lopsided ring (Ph9 signature) | — |
| Twin-Laser pair, Laser Tender | unchanged (pair ring; tender re-anchoring and docking of returning drones) | — |
| Carrier, Space Fortress, Dreadnought | unchanged (slow ring + scan; hold + spin; circling) — "slow orbit round a station" is the Carrier ring and the escort ring round it | — |
| Defense turrets, emplacement | unchanged: scanning arcs (`TurretMount.scan()`) | — |

**Existing rows.** A row that pins the exact ring (not just "within `idle_radius` + 30") sets `config.idle_profile = IdleProfile.Kind.RING` on its private
config copy with a comment; no bound is widened; `test_sector_hub_patrol.gd` stays green unedited (every profile stays inside the same reach).

**Handover ("natural, not snapping").** `AnchorIdle` NOTICING is unchanged. Rows per migrated family: from mid-profile (mid-HOP, mid-HOLD, mid-SURGE for
BURSTS; on a LOOP end) the player enters `perceive_radius`; across NOTICING → COMBAT the per-tick velocity change never exceeds `acceleration × delta + 1e-3`
and, for a family with `max_turn_rate`, the per-tick rotation change never exceeds `max_turn_rate × delta + 1e-3`.

**Test rows:** t12 — per solo family: profile kind built from the shipped config; reach over 60 s idle; handover continuity (both bounds) from two
profile moments; the profile does not move the brain's rng (the first combat decision equals the RING control's on the same seed). t13 — the FORMATION
wingman stays within slot spacing + 40 px of its slot while the lead loops; the support ESCORT stays within `escort_radius ± 40` of its host; handover rows as
t12; a Gatling pair's convergence rows unaffected.

### 2.13 Escort circling and dock legs

- `EnemyBrain.idle_host: Node2D = null`. `EncounterDirector._adopt()` sets it to the launcher when the orphan's `launched_by` meta is a node that answers
  duck-typed `dock_point(member: Node2D) -> Vector2` (only `Carrier` does this phase). The swarm, fighter and Gatling brains call
  `EnemyBrain.follow_idle_host()` at the top of their tick: while `idle_host` is valid, `patrol_anchor` and `anchor_idle.anchor` are set to its position, so
  RETURNING goes to the carrier and IDLE circles it; when the carrier dies they keep its last position (the encounter anchor is no longer used for them —
  recorded in DECISIONS).
- These children idle on ESCORT (radius `config.escort_radius`, new field per payload family, default 220 = the carrier's 192–320 px hull plus clearance;
  slot from the payload squad's `member_index()`).
- **Dock legs:** every `DOCK_EVERY` 3–5 escort laps (profile rng) a member flies to `dock_point(member)` (a live hangar's `Mouth` global position, or
  `Vector2.INF` if none), holds `DOCK_HOLD` 2–4 s facing the hull, then backs out along the mouth's outward direction for 120 px and rejoins its slot. At
  most one member per carrier docked at a time (`Carrier.dock_claim(member) -> bool` / `dock_release(member)`). Nothing is freed, no cap or launch count
  changes, the child stays a member: **Ph10 t8 "children never dock" is unchanged** (owner choice 5).
- A NOTICING / COMBAT entry mid-dock simply hands over (the hold is an ordinary zero request).

**Test rows (t13, `tests/integration/test_idle_escort.gd`):** an adopted hangar child of an idle carrier circles within `escort_radius ± 40` of the moving
carrier over 60 s; at most one docked at a time; a dock leg reaches within 24 px of a live mouth and backs out; a dead hangar's mouth is never used;
children of a dead carrier circle its last position; `CarrierHangars.launches()` and caps unchanged by docking; handover continuity from mid-dock.

### 2.14 Idle cost tier

- `EncounterTether.idle_tier: bool = false`; `EncounterCatalog.tether_for()` sets it true for every scene not in `BESPOKE_SCENES`.
- `EnemyBrain.IDLE_THINK_TICKS := 6`, `EnemyBrain.idle_tier_skip(delta: float) -> bool`, called by `BaseEnemy._physics_process` before `_brain.tick()`
  (EMP and rail branches unchanged). It returns true (skip this think) only when **all** hold: `tether != null and tether.idle_tier`; the brain's duck-typed
  `anchor_idle` is non-null and `lifecycle() == AnchorIdle.Lifecycle.IDLE`; `hold_home` is false; the player distance measured at the last think minus
  `IDLE_CLOSING_SPEED` 1000 px/s × the seconds since that think is > `idle_band` = max(1.5 × `perceive_radius`, 1400); and fewer than
  `IDLE_THINK_TICKS − 1` consecutive ticks were skipped. On a skip the skipped `delta` is accumulated and `mover.repeat_last_request()` (new: re-applies the
  previous step's primary request, nudge and facing request once) runs before `mover.step(delta)`; the next think calls `_brain.tick(accumulated + delta)`.
- The distance is read through a new allocation-free `TargetInfo.player_position(tree) -> Vector2` (`Vector2.INF` with no player) — perception still goes
  through `TargetInfo`.
- Counters for tests: `EnemyBrain.thinks` (incremented per real `tick()` call through the tier) and `EnemyBrain.skipped`.
- Rejected: an idle mover tier that skips avoidance or hazard sampling (C2) — the bit-identical Hazards pre-filter (§2.15) takes most of that cost without
  touching the hazard rule; dormancy (C4) — owner choice 2, not built.

**Test rows (t14, `tests/integration/test_idle_tier.gd`):** a tethered idle bomber 3000 px from the player thinks ≤ 101 times in 600 ticks; inside the band
600 of 600; a tether without `idle_tier` and no tether: 600 of 600 and a position hash identical to today's machine; a player closing at 900 px/s from
outside the band is noticed no later than the unthrottled control (same notice tick ± 0); a skipped tick keeps the profile motion (position after 600 ticks
within 12 px of the unthrottled run); an Assault spawn never skips; a gravity well at the anchor still drags a far idle ship (hazard drift every tick). One
printed (not asserted) line: mean µs per idle tick throttled vs unthrottled on the real hub.

### 2.15 Gate room and the Hazards pre-filter

GUT was 232.131 s at the Phase 13 close (ceiling 240, escalation 237). This phase adds about 15.9 s of rows, so **t1 must free ≥ 18 s first**, by the
`tests/README.md` → *Gate time* rules only (never fewer ticks, samples or assertions, never a widened bound):

1. **Rule 4 on `Hazards`** (also this phase's main idle-cost lever, `2-research.md` §1.2: ≈ 130 µs of an idle ship's ≈ 200 µs mover tick is
   `penalty_at` + `accel_at` + `around` walking all registered hazards): a bit-identical pre-filter — e.g. one combined walk where the mover now makes two,
   and a cheap reject of a hazard whose reach cannot touch the query point before the per-hazard maths — chosen by t1's own plan. It must compute exactly
   the same values for every caller (sum order kept; a skipped hazard is one whose contribution is exactly zero), and carries both rule-4 proofs (printed
   figures on a clean `git archive HEAD` copy; a throw-away differential run with three controls, idle delta pinned with `--fixed-fps`), recorded in
   `tests/README.md` and `DECISIONS.md`. No cache keyed on a frame counter (forbidden in hand-ticked loops).
2. Rules 1–3 on the slowest files `scripts/gate-time.sh` names (the Phase 13 encounter files at 16× where tick-paced; a repeated encounter fight computed
   once; `test_fighter_squad.gd`'s hot paths under rule 4 if needed).

t1 reports before / after GUT `Time` and the slowest-15 list, and the hub's measured idle mover µs per tick before / after (the throw-away
`measure_idle_cost.gd.txt` script in this plan directory).

### 2.16 The §42 acceptance replay

`tests/integration/test_emergent_strike_group.gd`. "Without bespoke level scripts" means no code moves an enemy or spawns one at a time; the **player** may
be scripted.

- **World:** an Open Space harness world with an `EncounterDirector` (the Phase 13 `_world()` shape), no hazards; `director.spawn_at(strike_group, anchor)`
  at a fixed anchor 1300 px ahead of the player with a fixed `encounter_seed`; `comms.record = true`.
- **Player script (velocity and position only, plus damage through real `HurtBox.received_damage` emits standing in for shots):** hold until the
  encounter is `engaged()` and ≥ 3 members are within 900 px; boost away at 700 px/s along a fixed heading H for 1.5 s, then 420 px/s for 1.0 s; turn back
  (velocity −H × 300 px/s); damage fighter A by 40 % in three hits; then damage the Support Ship to 0; then hold position until a Carrier hangar reaches
  `Door.LAUNCH` or a cap (≈ 25–30 s of game time in total).
- **Log:** `comms.log` (posts and reactions) plus every member's `phase_changed` and the carrier's `CarrierHangars.door_changed`, with tick numbers.
- **Assertions — a partial order with windows** (exact numbers set by t15's measured run, each with a stated tolerance; never exact ticks):
  1. `PLAYER_BOOSTING` posted within 2 ticks of the boost start.
  2. After it: a swarm reaction (`reactions(PLAYER_BOOSTING)` from a swarm member), a fighter flank pass (`pass_kind` FLANK_*), a bomber MINE choice across
     the predicted path, a corvette DUMB salvo kind, a mine-layer-free composition so no fence row.
  3. The sniper enters RELOCATE beyond 1200 px of the player (the view floor) at least once, and posts `TARGET_MARKED` at some LOCK; ≤ 2 fighters claim it.
  4. After the turn-back: the Razor's next WINDUP starts in the player's rear sector.
  5. After fighter A's damage: the Support's ward becomes fighter A and a repair pulse lands on it.
  6. On the Support's death: `ALLY_DESTROYED` and `FORMATION_BROKEN` within one tick; survivors enter REGROUPING.
  7. A Carrier joins the same encounter within one director tick, spawned 1200–2000 px from the player; a hangar reaches `LAUNCH` within its
     `first_launch_delay` + door time + a measured margin of the carrier noticing.
- **Negative control:** the same seed with `comms` forced null on every member (a test-only `EncounterDirector.comms_enabled = false` export that skips the
  hand-out) for the first phase only (until the turn-back): no reaction is counted and at least the fighter-flank and bomber-line steps fail; a cheap
  second control kills the support with comms disabled and asserts no Carrier spawns.
- **Cost:** one shared replay in `before_all()` (rule 2), `_expire_ordnance()` every 30 ticks, members hand-ticked then `director.tick()`, worlds freed
  with `free()`. Allotment 8.0 s.

If a step does not happen in the measured run, the task investigates the reaction (and may tune a §8 number inside its stated range, logged in DECISIONS);
it never deletes the step or widens a window past its stated tolerance.

### 2.17 Assault

The channel, profiles, idle tier, regroup and reinforcements are mode-neutral classes that Assault never receives: `WaveManager` hands out no `comms`,
`AnchorIdle` is never built in Assault, and the director is inert there (`test_open_space_no_camera_despawn.gd`). Guard rows: t2 (an Assault wave spawn has
`comms == null`), t3 (a posting phase entry in Assault posts nothing), t14 (an Assault spawn never skips a think). Level-1 gates are unedited.

### 2.18 Not built / deferred

| Item | Decision |
|---|---|
| General per-encounter attack tokens (H1, F2) | **Ph16** (a difficulty lever: "fewer coordinated attacks" on Easy). This phase has claim slots on `TARGET_MARKED` only |
| A third Gatling's REAR rule (H2) | not built again: no definition places three Gatlings in a squad |
| Morale / infectious panic (F4) | **Ph16** candidate; the collapse is the 2.5 s regroup |
| Squad use of cover, enemy hulls blocking LOS (H3, H6 part) | **Ph19** |
| Defense-site encounters, squad beams, re-pairing lone Twin-Laser drones (H5) | **Ph17 / Ph18** |
| Dormancy of far ambient groups (H7) | owner choice 2, default not built; the idle tier is the cost answer |
| Dreadnought `engaged()` proximity rule (H9); boost-away leash drag (H10) | unchanged; `PLAYER_BOOSTING` never re-anchors |
| Reactions for Gatling, Twin-Laser, Tender, Hacker (as receiver), Ram, Heavy Gunship (as receiver), Fortress, Dreadnought, turrets | none this phase; Hacker posts only |
| `ALLY_DESTROYED` "avoid where an ally died" (F1) | not built; the message is consumed by the support / linchpin rules and the log |
| Barks, audio, HUD tells | Ph17 (no pipeline); tells are motion and `StateLight` only |
| Assault channels / wave-group messages | Ph15 |
| Real docking of hangar children (freed and relaunched) | not built (owner choice 5) |

## 3. Build sequence

1. **t1** Gate room + bit-identical Hazards pre-filter (§2.15). Everything after depends on it.
2. **t2** `SquadComms`, `EnemyBrain` comms helpers, `Encounter` flush, director hand-out (§2.2).
3. **t3** Encounter sensors and brain-side posts (§2.3).
4. **t4** Fighter reactions (§2.4). **t5** Swarm / Razor / Sniper (§2.5). **t6** Bomber / Mine Layer / Corvette (§2.6). **t7** regroup (§2.7).
   **t8** Support / Carrier (§2.8). t4–t8 each depend on t3 only and can be built in any order.
5. **t9** the eight definitions (§2.9), **t10** reinforcements (§2.10).
6. **t11** `IdleProfile` (§2.11) → **t12** solo families (§2.12) → **t13** formation / escort / dock (§2.12, §2.13); **t14** idle tier (§2.14).
7. **t15** the §42 acceptance replay (§2.16), after t4–t8, t10, t13 and t14 (so idle and tier changes cannot move it afterwards).
8. **t16** phase close: docs, dossier, DECISIONS *as built*.

## 4. Test plan

The rows live under each design section (§2.2–§2.16) so each task sees its own. Summary of new files: `tests/unit/test_squad_comms.gd`,
`tests/unit/test_idle_profile.gd`, `tests/integration/test_squad_comms_routing.gd`, `test_squad_comms_sensing.gd`, `test_fighter_reactions.gd`,
`test_ordnance_reactions.gd`, `test_encounter_reinforcement.gd`, `test_idle_escort.gd`, `test_idle_tier.gd`, `test_emergent_strike_group.gd`, plus appended
rows in `test_swarm_drone.gd`, `test_razor_drone.gd`, `test_sniper.gd`, `test_support_ship.gd`, `test_carrier_hangars.gd`, `test_anchor_idle.gd`,
`test_encounter_lifecycle_brains.gd`, `test_encounter_dynamic.gd` and the migrated families' files. Every reacting family has a differential row (comms null
vs quiet channel). Boundaries are named per row. Integrity gates (`test_signal_emit_arity.gd`, `test_enemy_mover_single_writer.gd`,
`test_config_instance_isolation.gd`, `test_suite_integrity.gd`, `test_project_load_integrity.gd`) cover every new file automatically.

## 5. Risks

1. **Reactions change measured Phase 13 fights** (leash rows assert `farthest < leash`; B1 / N1 sweeps). Mitigation: reactions are bounded and one-pass;
   rows are investigated, never widened; t3–t8 each run `test_encounter_dynamic.gd` and `test_encounter_cleanup.gd` before finishing.
2. **Dithering on boost taps.** Edge + 0.5 s end hold + 3 s per-receiver cooldown.
3. **The acceptance replay is brittle or slow.** Partial order with windows; one shared replay; 8 s allotment; t15 is `large` (own plan and review).
4. **Idle tier hides a perception edge.** Band ≥ 1.5 × perceive and a 1000 px/s closing allowance; a notice-tick equality row.
5. **Profiles move seeded runs.** Own profile rng; built after existing draws; RING = today's code.
6. **Gate time.** t1 first (≥ 18 s); allotments per task; escalation at 237 s.
7. **Budget creep from reinforcements.** Once per encounter, allowance 16, refusal rows.
8. **Nothing is play-tested**: whether a flank reads as "because the sniper marked me", whether idle looks alive, whether the collapse is visible — stated in
   the dossier.

## 6. Out of scope

Everything in §2.18; Assault behaviour (Ph15); difficulty tiers over these numbers (Ph16); the §43 audit (Ph17); heavy-hull LOS / wreck work (Ph19);
new art.

## 7. Requirements coverage

| # | Requirement | Delivered by |
|---|---|---|
| R1 | encounter-level communication | t2 |
| R2 | the eight messages | t2 (enum), t3 (posting / sensing) |
| R3 | no planner | t2–t8 (facts + bounded reactions, claim slots only) |
| R4 | sniper marks → two fighters flank while it relocates | t3, t4 |
| R5 | a small tactical scenario | t4–t8, t15 |
| R6 / R11 | an idle profile for every family, extending the Razor handover | t11, t12, t13 (table §2.12; signatures kept for Swarm, Razor, Hacker, heavies) |
| R7 / R8 | distant ships look alive, anchor-driven local motion | t11–t13 |
| R9 | the nine idle patterns | slow orbit round a station: Carrier ring / escort ring (t13); asymmetric loop, figure-eight, braking bursts (t11, t12); formation drift, escort circling, docking / undocking (t13); turret scanning and Razor reversal: done (Ph2, Ph8–Ph12) |
| R10 | Razor signature, natural handover | done (Ph2); handover continuity rows t12, t13 |
| R12 / R13 | idle cheaper than combat | t1 (Hazards pre-filter), t14 (think tier) |
| R14 | §19 four patterns with their role sentences | done as data (Ph13 t8); role sentences t4–t6 |
| R15 | the seven §37 combinations as encounters | t9 (+ t8 support link, t4 / t5 rationale reactions) |
| R16 | the §42 chain without level scripts | t3–t10, proven by t15 |
| R17 | spawning around compositions | done (Ph13); t9 appends |
| R18 | §40 behaviour rows | done (Ph2 / Ph3 / Ph5); encounter counterparts t7, t8 |
| R19 | tests: routing, handover, idle cost, scripted-free reproduction | t2, t12 / t13, t14, t15 |
| R20 | dynamic formation after a loss | `SquadController` (done) + t7 regroup |
| R21 | §43 questions (boost away, combinations, destroying it changes the encounter) | t4–t8; the audit itself Ph17 |
| H1 | cross-family arbitration | claim slots t2 / t4; full tokens Ph16 |
| H2 | REAR Gatling rule | not built (§2.18) |
| H3 | squad cover | Ph19 |
| H4 | squad minefield use, Mine Layer compositions | t6 (fence on boost, sniper ambush) |
| H5 | defense sites, beams, re-pairing | Ph17 / Ph18 |
| H6 | Hacker mark-and-flank | t3 (Hacker posts `TARGET_MARKED`), t4 (fighters answer any marker) |
| H7 | dormancy | owner choice 2 (not built) |
| H8 | damage reactions beyond `notify_damaged` | t3, t8 |
| H9 / H10 | Dreadnought engaged rule; boost-away leash drag | unchanged |
| S17 | gate time | t1 |

## 8. Numbers

All *(judgement)* unless noted; starting values, none play-tested.

| Number | Value | Basis |
|---|---|---|
| Delivery latency | 1 tick | determinism |
| `BOOST_START_FACTOR` / `BOOST_END_HOLD` / `DEFAULT_CRUISE` | 1.15 × cruise / 0.5 s / 420 px/s | boost exit 700, `max_speed` 420; ceiling decay ≈ 0.7 s (measured config) |
| `REACT_COOLDOWN` | 3.0 s | ≥ one fighter pass |
| TTLs | §2.2 table | lock 0.5 s + relocate window |
| `TARGET_MARKED` claims | 2 | §18 "two fighters" |
| `MARK_RESPONSE_RANGE` | 1800 px | inside the sniper ambush geometry (fighters 1300 px from the anchor) |
| `DAMAGE_COALESCE` | 0.5 s | Gatling stream ≈ 10 hits / s |
| `BREAK_LOSS_FRACTION` / linchpins | 0.5 / `[&"support"]` | F5 "x members killed" |
| `REGROUP_SECONDS` | 2.5 s | visible collapse without leaving the fight |
| `SWARM_BOOST_LEAD` / `BOOST_REACT_SECONDS` | 0.4 s / 3.0 s | swarm lookahead 0.4–0.8 s (IDEAS §5.1) |
| `RAZOR_BLIND_WINDOW` / rear sector | 4.0 s / ±60° | one orbit leg |
| `CORVETTE_FOLLOW_DELAY` | 1.0 s | salvo gap × 3 |
| `boost_salvo_cooldown` | 1.0 s | corvette config |
| `supported_launch_scale` / `supported_cap_bonus` | 0.6 / +1 | launch period 9 s → 5.4 s |
| `reinforcement_allowance` / window / retry | 16 threat / 30 s / 5 s | Carrier threat 16; Ph13 `RETRY_SECONDS` |
| New definition weights | 0.5 each; `strike_group` 0.25 | owner choices 3, 4 |
| `IDLE_THINK_TICKS` / band / closing speed | 6 / max(1.5 × perceive, 1400 px) / 1000 px/s | F6; 1400 > view floor 1200 |
| LOOP aspect / rate variation | 1.4–2.0 / ± 25 % | F7 |
| BURSTS PERCH hold / ENGINE_TEST hold / SURGE | 2–4 s / 0.4–0.8 s / 1.6 × cruise for 0.4 s | Razor legs (Ph2) |
| `escort_radius` / dock every / dock hold | 220 px / 3–5 laps / 2–4 s | carrier hull 192–320 px |
| t1 target | ≥ 18 s freed | allotments §For every task |
