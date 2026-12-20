# Enemy rework, phase 14: squad communication, idle profiles and emergent encounters — plan

Plan stage, task `cmug256ui004xm52wnsxl4cux`, epic `cmug256ua004pm52wdvir9jd0`. **Revision 7 (2026-12-13)**, answering the round-6 review in `4-review.md`
(1 blocking + 3 minor findings, §14 says what changed for each) and the owner's fifth send-back; revision 6 answered round 5 (§13), revision 5 round 4
(§12), revision 4 round 3 (§11), revision 3 round 2 (§10), revision 2 round 1 (§9). Built on `1-context.md` (what exists, R1–R21, H1–H10) and `2-research.md` (scope check, measured idle cost,
findings, options) in this directory, `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` (Phases 1–13, especially *Phase 13 - as built*) and the code at
`2cbdadc`. Tasks t1–t16 are in `tasks.json`.

## Summary for the owner
- **For the player:** enemies in one Open Space encounter react to each other. A sniper that locks on sends two fighters round your flanks; boost away
  and the swarm aims where you are going, the bomber switches to mines across your escape route, the missile corvette fires an early predicted salvo and
  the fighter pair splits into a pincer; turn back and the Razor strikes from behind you. Hurt a fighter and the support ship switches to it and repairs
  it; kill the support ship and the survivors pull together for a moment while a carrier arrives and launches a fresh squad.
- **Idle ships look busy and cost less:** lopsided loops, a figure-eight, hop-and-hold perches, formation drift, a support ship shadowing an ally, carrier
  drones circling and nosing into their hangars; far idle ships think once every six frames instead of every frame.
- **What gets built:** a per-encounter message channel with the eight messages, about fifteen small reactions (each changes one decision, never
  interrupts an attack), a shared idle-motion helper, eight new encounter types (the seven combinations and a rare "strike group"), a once-only carrier
  reinforcement, and a replay of the final design scenario run twice on one seed, with and without messages, that must differ wherever messages act.
- **Left out:** attack tokens and morale, squad use of cover, Assault, the Razor "inspecting debris" and a ring round a real space structure (both
  recorded for later), voice, HUD, new art.
- **Main risks:** the tests sit at about 228 s of a 240 s ceiling. A results-identical speed-up frees about 4–6 s; the other tasks' tests, counted run by
  run, cost about 11.0 s, leaving the final scenario test about 1.7 s under the 237 s working line (3.7 s if the speed-up reaches 6 s). **Expect it to stop
  for your decision, or to ship reduced (shorter comparison run, three comparisons resting on earlier tests) if there is more room.** Reactions could change measured Phase 13 fights. A fighter's reaction is
  flown on its next real attack run, 10–13 s after a boost (sometimes about 21 s), so a pincer may not read as caused by the boost. Nothing is play-tested.
- **Choices (default in brackets):** (1) Keep 237 s for the final test (reduced, or stop for you), not let it take the tests to 239 s? [keep 237 s] If the
  speed-up frees under 2 s, stop at that first task for your decision? [yes] (2) Carrier arrival = a once-per-encounter reinforcement that starts fighting
  at once and may exceed the difficulty budget by one carrier? [yes] (3) Freeze far idle groups? [no] (4) Strike group in normal play? [yes, rarely]
  (5) Drones "dock" by flying into a hangar mouth and backing out, never removed? [yes] (6) "Razor from the previous blind side" = behind the direction you
  now fly, read from movement, not mouse aim? [yes]

## For every task

- **Scope:** Open Space only. Assault has no encounters: `EnemyBrain.comms` stays null and the idle tier never runs there; Assault behaviour must not move
  (level-1 density, deadline and exit gates unedited). Phase 15 decides whether wave groups get a channel.
- **Channel:** `SquadComms` (`global/enemy_ai/squad_comms.gd`, `class_name SquadComms extends RefCounted`), one per `Encounter` (`Encounter.comms`, built in
  `Encounter._init` unless the director's test-only `comms_enabled` is false). `enum Type { TARGET_MARKED, BEGIN_ATTACK, PLAYER_BOOSTING, ALLY_DAMAGED,
  ALLY_DESTROYED, RETREAT, REPOSITION, FORMATION_BROKEN }` — **append-only**. A message is a `SquadComms.Message` (`seq`, `type`, `sender`, `sender_id`,
  `kind: StringName`, `position`, `direction`, `value: float`, `posted_at`, `ttl`, claim slots).
- **Delivery is deferred and double-buffered:** `post()` during tick *k* goes to an outbox; `Encounter.tick()` (after every member) calls `comms.flush(delta)`
  last. Receivers read on tick *k + 1*; a sender never reads its own message; delivery order = post order. Messages are **facts, never orders**.
- **Brain side** (`global/enemy_ai/enemy_brain.gd`): `var comms: SquadComms = null` (set only by `EncounterDirector` before `add_child()` and in `_adopt()`),
  `comms_kind() -> StringName` (virtual, default `&""`; families return `&"swarm"`, `&"razor"`, `&"fighter"`, `&"gatling"`, `&"bomber"`, `&"sniper"`, `&"ram"`,
  `&"corvette"`, `&"support"`, `&"mine_layer"`, `&"hacker"`, `&"gunship"`, `&"carrier"`), `post(type, position, direction := Vector2.ZERO, value := 0.0,
  claims := 0)` (no-op when null), `inbox(type) -> Array` (unread live messages not sent by this brain; `[]` when null), `react_ready(type)` / `reacted(type)`
  (per-receiver cooldown `SquadComms.REACT_COOLDOWN` 3.0 s of channel time; `reacted()` also counts it on the channel). **A brain handed a channel reads
  no history:** the `comms` setter puts its read floor at the channel's `last_seq` (every message already posted, flushed or still in the outbox), so a
  reinforcement or an adopted hangar child never reacts to the message that summoned it.
- **A reaction is a bounded impulse:** read only where the brain makes that decision anyway; **never interrupts a committed or telegraphed phase**; never
  makes `accepts_tow()` lie; draws from the brain `rng` only when a message is consumed; shows through motion or the existing `StateLight`, never new art.
  **Squad members keep their squad role's side**: a reaction may change a member's lead time or timing, and only the rules in §2.4 change a LEAD's pass.
- **Receivers drain their inbox every tick, and act only on what they read in their reacting phase.** Every reacting brain calls its `_read_comms()`
  once per brain tick, in every phase and in IDLE; a message read outside the phase where that family reacts is consumed and dropped (no cooldown spent,
  nothing stored), so a message posted in an earlier phase and still live never fires at a later phase's entry. By design two kinds of reaction are not
  phase-bound: the fighter stores what it reads in any combat phase for its next unlatched pass (§2.4), and the swarm / Razor windows are time windows
  over the message or channel state, applied to whatever phase the window covers (§2.5). Each reacting family has a "posted in the previous phase, still
  live at entry" row.
- **Bit-identical when off:** with `comms == null` every brain is today's code. Each reacting family gets a differential row: the same seeded run with
  `comms` null and with a quiet channel (no other members) hashes identically. **Every reaction test also has a behavioural control**: the same seed with
  comms null must do something observably different (a test that only reads a reaction counter proves nothing).
- **Encounter → director:** `Encounter.tick(delta, player: TargetInfo, player_cruise := SquadComms.DEFAULT_CRUISE)`; `EncounterDirector.tick()` reads the
  player node once per tick (`get_first_node_in_group(&"player")`) and passes its duck-typed `cruise_speed()` when it answers one > 0, else 420.
- **Lifecycle addition:** `AnchorIdle.Lifecycle.REGROUPING` (appended; `update()` reports `State.RETURNING`), `AnchorIdle.regroup(point, seconds)`, written
  only by `Encounter`. REGROUPING counts as **engaged** in `Encounter` (not calm, never a unit re-engage trigger).
- **Director additions (t10):** `EncounterDefinition.reinforcement` (null default), `EncounterDefinition.start_engaged` (false default),
  `EncounterDefinition.max_from_player` (0 = the director's 2000), `EncounterDirector.request_reinforcement(enc)`, `SpawnResult.ALREADY_REINFORCED`
  (appended), a separate reinforcement rng stream (`encounter_seed ^ 0x2E1F0C3`).
- **Idle:** `IdleProfile` (`global/enemy_ai/idle_profile.gd`, `RefCounted`), `enum Kind { RING, LOOP, FIGURE_EIGHT, BURSTS, FORMATION, ESCORT }` (append-only;
  RING = no profile object, the brain's existing ring line). Chosen by a config `@export var idle_profile: int` (default RING). Own `RandomNumberGenerator`
  (seed `rng_seed ^ IdleProfile.SEED_SALT`, 0 = randomize) so no brain draw moves. Mover requests only; `AnchorIdle` still decides *when* a ship is idle.
- **Idle tier (t14):** opt-in `EncounterTether.idle_tier` (true from `EncounterCatalog.tether_for()` for non-bespoke scenes); a calm far IDLE member thinks every
  `EnemyBrain.IDLE_THINK_TICKS` (6) ticks; the mover repeats its last request in between. No tether = today.
- **Rules that stay:** single writer of motion (`test_enemy_mover_single_writer.gd`, empty allowlist: channel, profiles, encounters and director never write
  `velocity` / `rotation` or call `move_and_slide()`); brain clock = accumulated `delta` (no `Timer`, `create_timer`, `_process`); perception only through
  `TargetInfo`; a new `signal` declares exactly what it emits; per-tick prints only under `OS.is_stdout_verbose()`; never hand-type a `uid://`;
  `test_sector_hub_patrol.gd` green **unedited**; every Phase 13 row green — a measured row that fails because a reaction changed it is investigated and
  reported, **never widened**. Throw-away scripts run from `/tmp` (`godot --headless --path /workspaces -s /tmp/x.gd`), never inside `/workspaces`.
- **Gate time:** **every gate-time figure is a two-run mean, the 240 s project ceiling included** (one run carries ≈ ±2 s, so one 240.5 s run of a 239 s
  mean is not a breach). Baseline 228.3 s (2026-12-08). Allotments (new GUT s, sized from counted runs at measured tick costs, §2.15): t2 0.3 · t3 0.5 ·
  **t4 3.5** · t5 0.8 · t6 0.6 · **t7 0.8** · t8 0.8 · t9 0.6 · t10 0.8 · t11 0.2 · t12 0.8 · t13 0.8 · t14 0.5 = **11.0 s**. t1 frees ≥ 4 s (aim 6 s)
  first; **if t1 frees under 2 s it ends `Result: ESCALATE`** (owner choice 1: then t15 cannot fit at all). **A task t2–t14 escalates** only if its own
  after-figure passes a **239 s** two-run mean (a backstop; at counted allotments they land at ≈ 235.3 s with t1's 4 s, ≤ 237.3 s with 2 s) or it costs
  more than 1.5× its allotment **and** the excess is not covered by t1's surplus above 4 s (the pool; each draw logged in DECISIONS). **t15** has no fixed
  allotment: its budget is 237 s minus the suite's two-run mean when it starts (expected ≈ 1.7 s); it measures itself first and builds the full replay or a
  fallback (§2.16) that fits, else ESCALATE with figures. Run `scripts/gate-time.sh` before and after; record both in `tests/README.md` → *Gate time*. Hand-ticked
  test files share their control runs in `before_all()` and stop each run at its first evidence. **A hand-ticked fighter row's player moves for at most
  `T_MOVE` 6.0 s, then holds still** (§2.4; a player moving all run makes every solo / LEAD attack run a breach). Tests follow
  `tests/README.md` (rules 1–4, hand-ticked worlds freed with `free()`, `_expire_ordnance()` every 30 ticks in long hand-ticked fights).
- **Docs and log:** a structural change runs the `updating-project-docs` skill; a deviation a later phase depends on is appended to `DECISIONS.md` under this
  phase. **Nothing here was play-tested**; say so wherever a number is judged.

## 1. Problem

In Open Space today every enemy fights alone. An encounter is a registry (Phase 13): its members wake together and go home together, but a sniper, a bomber
and two fighters in one encounter know nothing about what the others are doing, so the player meets ten independent projectiles rather than a small
tactical scenario (IDEAS §18). Idle ships mostly fly the same circle round their anchor (13 near-identical copies), and an idle ship costs what a fighting one
costs (measured: `2-research.md` §1.2). The four §19 encounters exist as data, but their role sentences ("Mine Layer closes escape routes, Fighters force
movement, Sniper attacks from outside view") are not delivered by any mechanism, five of the seven §37 combinations do not exist, and the §42 chain ("player
boosts away … carrier arrives and launches another squad") cannot happen without a script.

After this phase: an encounter carries a channel of eight facts; a handful of families answer specific facts with one bounded change to their next decision;
idle ships fly family-specific paths and far idle ships think less often; the combinations and the strike group are director definitions; and one automated
replay, run with and without the channel on the same seed, proves that the §42 chain emerges from a single definition with only the player scripted and that
each message-driven step is caused by the messages.

## 2. Design

### 2.1 Scope after the re-check

Re-validated against the code and the Phase 1–13 as-built notes (`2-research.md` §1):

| Scope item | Status before this phase | This phase |
|---|---|---|
| §18 channel, eight messages | nothing; `SquadController` is a same-family role board ("not a message bus", Ph2) and stays unchanged | build (§2.2–§2.8) |
| §18.5 idle for every family | turret scan arcs and the Razor's reversing orbit **done**; 13 families fly one copied ring | LOOP, FIGURE_EIGHT, BURSTS, FORMATION, ESCORT + dock legs (§2.11–§2.13); Razor "inspect debris" and a ring round a structure deferred (§2.18) |
| "idle cheaper than combat" | false today (idle ≈ combat cost) | idle think tier (§2.14), counted, not timed |
| natural handover | `AnchorIdle` NOTICING exists (Ph2 / Ph13) | handover rows per profile that can fail (§2.12) |
| §19 four encounters | **done as data** (Ph13 t8) | their role sentences via reactions (§2.4–§2.6) |
| §37 combinations | Support + Ram (ambient) and Carrier + Support + Drones (inside convoy) exist | seven dynamic definitions (§2.9) |
| §42 chain | every single-ship step exists except "react to each other" and "carrier arrives" | reactions, regroup, reinforcement, acceptance replay with a no-message control (§2.7, §2.10, §2.16) |
| §41 Phase 6 | done (Ph13) | append definitions only |
| §40 "support changes target when ally dies", "squad reassigns leader", "formation recovery" | done (Ph5 t11, Ph2 / Ph3) | encounter-level counterparts (§2.7, §2.8) |

Earlier decisions kept: **Ph2 "engagement is shared state, not a message bus"** — the channel sits beside `SquadController`, which is not changed.
**Ph10 t8 "carrier children never dock"** — dock legs are motion only (§2.13). **Ph13 "no re-anchor on contact"** — `PLAYER_BOOSTING` never moves an anchor
or a leash. **Ph13 "bespoke members get the all-default tether"** — kept; the reinforcement Carrier gets its fight from `start_engaged`, not a tether (§2.10).

### 2.2 The squad channel (`SquadComms`)

**Owner and lifetime.** `Encounter._init()` builds `comms = SquadComms.new()`; with `EncounterDirector.comms_enabled == false` (a test-only export, default true)
the director sets `enc.comms = null` right after building it and hands out nothing. Members hold the only other references (through `EnemyBrain.comms`).
`Encounter.cleanup()` calls `comms.clear()`. No `EventBus` signal (rejected: global scope, connection-order delivery, reentrancy — `2-research.md` §3.1 A3);
no member-to-member signal wiring (rejected: synchronous, order-dependent, A4).

**Hand-out.** `EncounterDirector._spawn_instance()` sets `brain.comms = enc.comms` next to the existing `tether` line, before `add_child()`.
`EncounterDirector._adopt()` sets it for adopted children (hangar launches, tender drones, boss escorts). A `TwinLaserPairSpawn`'s drones get it through the
capture/adopt path like their tether.

**API** (channel time `comms.time`, advanced by `flush(delta)`):

| Member | Meaning |
|---|---|
| `enum Type { TARGET_MARKED, BEGIN_ATTACK, PLAYER_BOOSTING, ALLY_DAMAGED, ALLY_DESTROYED, RETREAT, REPOSITION, FORMATION_BROKEN }` | append-only |
| `const DEFAULT_TTL` | seconds: TARGET_MARKED 3.0, BEGIN_ATTACK 1.5, PLAYER_BOOSTING 1.5, ALLY_DAMAGED 1.0, ALLY_DESTROYED 3.0, RETREAT 3.0, REPOSITION 3.0, FORMATION_BROKEN 5.0 |
| `const REACT_COOLDOWN := 3.0`, `const DEFAULT_CRUISE := 420.0` | per receiver per type; the player cruise when none is known |
| `post(type, sender: Node, kind: StringName, position: Vector2, direction := Vector2.ZERO, value := 0.0, claims := 0, ttl := -1.0) -> Message` | to the outbox; `ttl < 0` = `DEFAULT_TTL[type]`; `seq` monotonic, assigned at `post()` |
| `last_seq: int` | the highest `seq` assigned so far (outbox included); 0 on a new or cleared channel |
| `flush(delta)` | resolve the queued claim requests (below); `time += delta`; drop inbox messages with `time - posted_at >= ttl - 1e-6`; append the outbox (post order); clear it |
| `unread(type, reader_id, last_seq) -> Array` | live inbox messages of `type` with `seq > last_seq`, not sent by `reader_id`, oldest first |
| `claim(msg, reader_id, side: int, required := false) -> void` | a message posted with `claims` 2 has **two side slots, −1 and +1**. `claim()` only **queues a request** (ignored if the message has expired, or this reader already has a request or a grant on it). **Requests are resolved in `flush()`**, before expired messages are dropped: first every **required** request queued since the last flush, in request order, then every **preferred** one, in request order. A required request is granted slot `side` if free, else refused **without taking a slot**; a preferred one gets slot `side` if free, else the other free slot, else refused. So a squad FLANK's required side always beats a solo's preferred request made in the same tick, and two grants are always on opposite sides, whatever the order |
| `claim_result(msg, reader_id) -> int` | `SquadComms.CLAIM_PENDING` (2) while the request waits for `flush()`; then the granted side (−1 / +1) or `CLAIM_NONE` (0: refused, or never requested). A brain claiming on tick *k* reads its result on tick *k + 1* (delivery latency 1 tick, like every message) |
| `refresh(sender_id, type)` | resets `posted_at` of that sender's newest live message of `type` (REPOSITION → TARGET_MARKED, §2.4) |
| `note_reaction(type, reader_id)` / `reactions(type) -> int` | counters for tests and the acceptance log |
| `player_boosting`, `boost_direction`, `boost_started_at`, `boost_ended_at` (−INF before any), `support_alive`, `formation_broken` | state written only by `Encounter` (§2.3) |
| `record: bool` (false) / `log: Array` | when true, `post` and `note_reaction` append `[time, "post"|"react", type, id, kind]` (the acceptance replay sets it) |
| `clear()` | everything back to empty |

`EnemyBrain` keeps a `Dictionary` type → last read `seq` and an `int` read floor; `inbox(type)` calls `unread(type, id, maxi(last_read[type], floor))` and
advances `last_read[type]`. **No history for a joiner:** `EnemyBrain.comms` has a setter that, for a non-null channel, sets the floor to `comms.last_seq`
and clears the per-type cursors (null leaves everything at 0). A brain handed a channel therefore never reads a message posted before the hand-out —
flushed, live or still in the outbox. This matters for every late joiner: the reinforcement Carrier is spawned by the director in the same tick
`FORMATION_BROKEN` is flushed and must not read it (else its hangar reaction, §2.8, pulls its first launch from 3.8 s to ≈ 0.8 s), and an adopted hangar
child must not react to a mark or a boost from before it existed. `react_ready(type)` is true when this brain has not
reacted to `type` within `REACT_COOLDOWN`; `reacted(type)` stamps it and calls `note_reaction()`.

**Test rows (t2, `tests/unit/test_squad_comms.gd` + `tests/integration/test_squad_comms_routing.gd`):**
1. A post on tick *k* is not readable on tick *k*; readable after `flush`; gone at `ttl` (boundary: `ttl - 2e-6` still live, `ttl` gone).
2. Order: three posts read back in post order; a sender never reads its own.
3. `inbox()` returns each message once per reader; two readers each get it.
4. Claims (results read after `flush()`; `claim_result()` is `CLAIM_PENDING` before it): slots 2 → a preferred −1 gets −1, a second preferred −1 (same
   flush) gets +1, a third refused; **in one flush a preferred −1 queued before a required −1 still loses −1 to it** (required first) and gets +1; a required
   −1 made in a later flush, after −1 was granted, is refused and leaves +1 free for the next claimant; one reader cannot request twice; an expired message
   ignores the request (`CLAIM_NONE`); two grants never share a side in any of the 3! request orders of {required −1, required +1, preferred −1}, whether the
   three land in one flush or in three.
5. Freed sender: still delivered, `is_instance_valid(sender)` false, no error.
6. Scope: two encounters from one director; a post in one never reaches the other.
7. Hand-out: members spawned by `spawn_at()` and an adopted orphan share their encounter's `comms`; a scene-placed enemy and an Assault wave spawn have
   `comms == null`; with `comms_enabled = false` every member's `comms` is null and `enc.comms` is null.
8. Cleanup clears the channel; `scripts/check-test-leaks.sh` shows no new leak.
9. `react_ready` / `reacted` cooldown at 3.0 s (boundary 2.99 / 3.0).
10. No history for a joiner: on a channel holding a live flushed message and an outbox message, a brain whose `comms` is set now reads neither (after the
    flush too); a message posted after the hand-out is read once; `last_seq` counts outbox posts; setting `comms` to null and back re-floors at the current
    `last_seq`. Negative control: a brain whose floor is forced to 0 reads both old messages.

### 2.3 Encounter sensing and brain-side posting

**Encounter-side sensors**, in `Encounter.tick(delta, player, player_cruise)` after the existing unit leash / re-engage / status steps, all skipped when
`comms == null`, then `comms.flush(delta)` last. `player_cruise` comes from `EncounterDirector.tick()`: the player node (`get_first_node_in_group(&"player")`,
read once per director tick) answering a duck-typed `cruise_speed()` > 0 gives that value (the Open Space ship returns its `max_speed`, 420), anything else
(the harness player, a bare `CharacterBody2D`) gives `SquadComms.DEFAULT_CRUISE` 420. A hand-ticked row calling `enc.tick(delta, player)` gets the default.

| Message | Rule |
|---|---|
| `PLAYER_BOOSTING` | only while `engaged()`. **Start** (edge): speed > `BOOST_START_FACTOR` 1.15 × cruise → post once (position = player, direction = velocity normalised), `player_boosting = true`, `boost_direction`, `boost_started_at = time`. **End:** speed < cruise for `BOOST_END_HOLD` 0.5 s → `player_boosting = false`, `boost_ended_at = time` (no message). A new start needs a prior end. Velocity-based on purpose: no player-ship change, and the harness can drive it. |
| `ALLY_DAMAGED` | every member's root `Health` (a second connection beside the Ph13 wired one; adopted members too). **Leading post + trailing post, per member, window `DAMAGE_COALESCE` 0.5 s:** a decrease with no post in the last 0.5 s posts at once (sender = member, position = member, value = health fraction left) and opens a window; a decrease inside an open window only marks the member *pending*. In `Encounter.tick()` (before `flush`), a pending member whose window has closed (`time − last_post_at ≥ 0.5 − 1e-6`) posts its **current** fraction if it is still below the last posted value (a repair back above it cancels the post), and that post opens a new window. So at most 2 posts per member per second, and the latest, lowest value is never lost. The Ph13 `notify_damaged()` re-engage is unchanged. |
| `ALLY_DESTROYED` | a member's `died` signal: post (sender, kind = its brain's `comms_kind()`, position). A cleanup free or any free without `died` posts nothing. |
| `FORMATION_BROKEN` | once per encounter, edge: a member whose `comms_kind()` is in `SquadComms.LINCHPIN_KINDS` (`[&"support"]`) dies, **or** killed combat members ≥ `BREAK_LOSS_FRACTION` 0.5 × the combat members added with `adopted = false`. Sets `formation_broken = true`; position = centroid of the live combat members. Consequences: §2.7 (regroup), §2.8 (carrier), §2.10 (reinforcement). |
| state | `support_alive` = any live member with `comms_kind() == &"support"`, refreshed every tick |

**Brain-side posts** (one line each through `EnemyBrain.post()`, at the phase entry named; `comms_kind()` overrides added to every family below):

| Family | Phase entry → message (position / direction / claims) |
|---|---|
| Sniper | LOCK → `TARGET_MARKED` (locked aim point / sniper → aim point / claims 2); BREAK_CONTACT → `REPOSITION` (own position) |
| Hacker Frigate | TELEGRAPH → `TARGET_MARKED` (player position / claims 2); BREAK_OFF → `REPOSITION` |
| Swarm Drone | WINDUP entered by the squad LEAD (or a solo drone) → `BEGIN_ATTACK` (own position / attack direction) |
| Fighter | RUN_IN entered by a LEAD or a solo fighter → `BEGIN_ATTACK` (`pass_start` / `pass_dir`) |
| Bomber | RUN → `BEGIN_ATTACK` (the run line's start point / run direction) |
| Missile Corvette | TELEGRAPH → `BEGIN_ATTACK` (salvo aim point / launch direction) |
| Ram Corvette WIND_UP, Razor Drone WINDUP | `BEGIN_ATTACK` |
| Mine Layer | BREAK_OFF → `REPOSITION` |
| Heavy Gunship EMERGENCY, Carrier PANIC | `RETREAT` |

Gatling, Twin-Laser, Laser Tender, Space Fortress, Dreadnought, turrets and the Salvage Drone post nothing this phase (§2.18).

**Test rows (t3, `tests/integration/test_squad_comms_sensing.gd`):** boost start posts once at 1.15 × 420 (boundary 1.149 / 1.151 × cruise); a 0.4 s dip below
cruise does not end it, 0.5 s does; no second start before an end; nothing posted while not `engaged()`; the director passes 300 from a stub player answering
`cruise_speed()` 300 (start at 345) and 420 from the harness player; `ALLY_DAMAGED` coalescing (a 10-hit/s stream posts ≤ 2 per second per member, and the last post of the stream carries the fraction at its window's
close); **trailing post:** a 60 HP fighter hit three times for 8 HP 0.2 s apart (fractions 0.867, 0.733, 0.60) posts 0.867 at the first hit and 0.60 at
first hit + 0.5 s (± 1 tick), nothing else; a repair above 0.867 inside the window cancels the trailing post; a single hit posts once;
`ALLY_DESTROYED` on a kill, not on `cleanup()`; `FORMATION_BROKEN` once on a support kill, once at exactly 50 % losses (boundary 49 %), never twice; every
sensor silent with `comms == null`. One posting row per family in the table (hand-built channel, phase forced, the message read back with its fields), in Open
Space; one Assault row: the same phase entry with `comms == null` posts nothing and errors nothing.

### 2.4 Fighter reactions

The fighter is the main receiver (§18 example, §42, Bomber + Fighter, Missile Corvette + Fighter). Everything goes through one **reaction slot** in
`fighter_brain.gd`: `_reaction_kind: int = -1`, `_reaction_side: float = 0.0`, `_reaction_lead: float = -1.0` (when ≥ 0, `_derive_pass()` uses it as `_lead`
**instead of** `Steering.clamped_lead_time(...)`, unclamped), `_reaction_sigma: float = 0.0` (replaces the FRONTAL `_frontal_sigma` for one pass),
`_reaction_type`, `_reaction_read_at` (channel time) and `_reaction_hold_until` (the corvette's RUN_IN hold). `_kind_for()` consults the slot **after** the test
seam `forced_pass_kind` and **before** the squad role and solo alternation. Messages are read by `_read_comms()` once per brain tick in every phase (no-op
without `comms`); a reaction is **stored** only when read in a combat phase (APPROACH, RUN_IN, EXTEND, TURN, REPOSITION, COVER) and dropped when read in
DISENGAGE or outside combat.

**The reaction lead is one the fighter cannot reach on its own: `REACTION_LEAD` 1.2 s.** `_derive_pass()` sets `_lead = clamped_lead_time(distance, 300,
LEAD_MIN 0.3, LEAD_MAX 0.8)`, and a fighter at its station is always ≥ `reposition_min_radius` 288 px from the player (measured 440–741 px at the latch), past
the 240 px where the clamp reaches `LEAD_MAX`: the round-4 review recorded 0.80 on all 48 comms-off latches. So a reaction lead equal to `LEAD_MAX` would be a
no-op. Every reaction below that "leads" sets `_reaction_lead = REACTION_LEAD`, applied without the distance clamp, so its anchor
(`target.predicted_position(_lead)`) and therefore its station S move by `(1.2 − 0.8) × player velocity` against the control — observable whenever the player
moves, invisible (and harmless) when it holds still. Rows that test the station shift post their message while the test player still moves (before
`T_MOVE` 6.0 s, below); the lead itself is asserted at the latch.

**Lifetime of a reaction: it is spent by the attack run it shapes, and it survives a search or a regroup.**
- **Read → stored → adopted.** (The loiter rule below is the one exception.) A reaction stored while the fighter is latched (RUN_IN entry to EXTEND's end; `_derive_pass()` returns early while `_latched`)
  waits; the latched pass is never changed. Every unlatched `_derive_pass()` (APPROACH / TURN / REPOSITION, and the one `_enter_run_in()` runs when no pass
  is prepared) applies the slot, so S moves to the reacting station once and stays there every tick until the run — no dithering. `_derive_pass()` sets
  `_pass_from_reaction = true` when it used any slot field (kind, side, lead or σ).
- **The slot's use is frozen at loiter entry.** A solo fighter's REPOSITION that ends in a loiter derived S with the slot every tick; on arrival
  `_tick_reposition()` sets `_loiter_time = 0.0`, and from then until the loiter's RUN_IN latch S must not move, because `_tick_loiter()` has no drift check
  (`_tick_hold()` has `HOLD_DRIFT_PX` 160), corrects at only `LOITER_SPEED` 60 px/s and launches after `regroup_seconds` 1.5 s from where the fighter is: a slot
  appearing or disappearing mid-loiter would move S by up to ≈ 960 px (one flank to the other) and launch the run across the player. So on the arrival tick
  the brain records **`_loiter_uses_slot = _pass_from_reaction`** (what the last derivation before the loiter did), and while `_loiter_time >= 0`:
  - **if `_loiter_uses_slot` is true**, `_derive_pass()` applies the slot exactly as before the loiter, and the slot is **frozen**: no write lands on it
    (a reaction read during the loiter is ignored like a merge none of whose fields land: nothing stored, no `react_ready` cooldown spent; it is consumed
    from the inbox, so it is lost — at most 1.5 s of messages). The loiter's run latches with `_pass_from_reaction` true and **spends** the slot.
    Two edge cases are decided (round 6): **(a) the `REACTION_HOLD` safety bound never clears a frozen slot** — a bound that falls due while
    `_loiter_uses_slot` is true waits for the loiter's end, and the loiter's run spends the slot anyway, so S never jumps mid-loiter; **(b) no claim while
    frozen** — `_read_comms()` (which runs at the start of each brain tick, before the phase tick, so a mark read on the arrival tick is claimed before
    the arrival freezes the slot) does not call `claim()` for a `TARGET_MARKED` read in a frozen loiter (it is ignored like any other message), and a
    `claim_result()` read while frozen (a claim requested on the arrival tick, granted on the first loiter tick) is treated as `CLAIM_NONE`: no slot field
    changes. The granted side then stays reserved on the channel until the mark expires (≤ 3.0 s) and nobody flies it — accepted and logged
    (`gut.p` / verbose), because a release call would add channel surface for a ≤ 3 s, single-tick-window case;
  - **if `_loiter_uses_slot` is false** (the slot was empty at arrival), `_derive_pass()` ignores the slot entirely and sets `_pass_from_reaction = false`;
    a reaction read during the loiter is stored as usual and shapes the first derivation after the loiter's run.
  `_loiter_uses_slot` is reset when the loiter ends. S is therefore continuous across loiter entry either way, and the loiter's run never starts off its
  line. (Rejected: a drift check in `_tick_loiter()` — it would change comms-off loiters too, breaking bit-identical-when-off.)
- **Spent at the latch it shaped.** In `_enter_run_in()`, when `_latched` is set and `_pass_from_reaction` is true, the slot is **spent**: cleared, with
  `reaction_flown_kind = pass_kind`, `reaction_flown_lead = _lead` and `reactions_flown += 1` recorded for tests. That pass is frozen from RUN_IN to EXTEND's
  end, so it is flown exactly as the reaction shaped it. A message read during that pass fills the now-empty slot and shapes the **next** pass.
- **The breach pass does not spend it.** `_begin_breach_pass()` builds its FRONTAL pass without `_kind_for()` and sets `_pass_from_reaction = false`, so its
  latch leaves the slot as it was; the reaction shapes the first derivation after that pass. Tests name the latches that count: **"the first non-breach
  latch"** = the first RUN_IN latch that **could** fly the slot — not made by `_begin_breach_pass()`, and, for a solo fighter, not the run of a loiter
  that began with the slot unused (`_loiter_uses_slot` false). A test probe records `latch_was_breach` and `latch_skipped_slot` for each latch; "non-breach"
  excludes both. A squad fighter never loiters (it holds through `_tick_hold()`), so for it the definition is just "not a breach".
- **Calm clears it only when the fight is really over.** `_enter_calm()` no longer touches the slot. Instead `_read_comms()` clears it on any tick on which the
  fighter's `anchor_idle` reports `lifecycle()` **IDLE, RETURNING (home-bound) or LEASHED**. `AnchorIdle.lifecycle()` reports SEARCHING (and, from t7,
  REGROUPING) as their own values, so **a SEARCHING or REGROUPING interlude keeps the slot**: both run the fighter's `_enter_calm()` (the brain maps
  `State.RETURNING` to `Phase.RETURNING`), which forgets the pass in progress, and the slot then shapes the first derivation after REENGAGE → NOTICING →
  APPROACH. A fighter with no `anchor_idle` (a `start_engaged` hangar child) uses only the clears below.
- **Other clears:** DISENGAGE entry; a role change that makes the kind illegal (the kind and side are dropped, the lead kept; below); the safety bound
  **`REACTION_HOLD` 24.0 s** (read through `reaction_hold`, below) after the last landed write while the slot is unspent.
- **Why 24 s, measured.** The round-4 review hand-ticked a real pair against the §42 player script (a 700 then 420 px/s boost, a 300 px/s turn-back; 4 boost
  times × 3 layouts): boost → the LEAD's next **non-breach** latch 10.15–12.5 s in 10 of 12 runs and **20.5 / 20.9 s** in 2; the first latch after the boost
  was a breach in 3 of 12 (5.75–8.1 s after it); both fighters stayed beyond `lose_radius` 900 px longer than `track_grace` 2.0 s in 2 of 12 (→ SEARCHING).
  A holding player gives ≈ 6.9–9.7 s. The pass ladder has no closed-form bound: RUN_IN remainder ≤ `run_in_max` 4.0 + EXTEND ≤ 1.5 + TURN ≤ 3.5 + peel ≤
  `PEEL_MAX_SECONDS` 2.5 + REPOSITION path + ≤ `reposition_max` 3.0 + an unsettled hold ≤ `UNSETTLED_WAIT_FACTOR` 2 × `lead_wait_max` 3.5 = 7.0 ⇒ 21.5 s + the
  path, plus any SEARCHING interlude. So the bound is empirical: the measured maximum 20.9 s + 2 s, rounded up to **24.0 s**. t4's calibration (row 15)
  re-measures it on a director-spawned pair and sets `REACTION_HOLD = max(24.0, ceil(measured maximum + 2 s))` — a whole second, so a suite run that
  repeats a calibrated case never compares the bound with itself; it is never lowered. The bound is a backstop, not the normal end.
- **Test seam for the bound:** the brain reads the bound from `var reaction_hold: float = REACTION_HOLD` (like `forced_pass_kind`, written only by tests),
  so row 11 exercises the boundary logic at 3.0 s instead of ticking 24 s several times; one assertion pins the default to `REACTION_HOLD`.
- **Merging, field by field.** Each reaction writes only its own fields: a granted mark → kind, side, lead; boost → lead, and kind / side for a one-flank
  LEAD; bomber → kind / side (solo) or σ (LEAD); corvette → `_reaction_hold_until` and lead. A write to an **empty** field always lands; a write to a field
  an unspent earlier reaction already set lands only if its precedence is higher (a granted mark > corvette > bomber side > boost), else that field is kept
  (a reaction none of whose fields land is ignored and spends no `react_ready` cooldown). A granted claim's kind and side are never overwritten. Any write
  that lands restarts the `REACTION_HOLD` clock; nothing lands on a slot frozen for a loiter (above). This matters in §42, where the corvette's early salvo (`BEGIN_ATTACK` `&"corvette"`) follows the boost
  within ≈ 1 s: under a whole-slot replacement it would wipe the boost's pincer kind; merged, the LEAD keeps the pincer and also waits for the salvo.
- **Mark claims.** A fighter reading a live `TARGET_MARKED` in range with `react_ready` calls `claim()` (a request; `reacted()` is stamped then) and reads
  `claim_result()` on the next tick: a granted side fills the slot (a `CLAIM_NONE` result changes nothing). A granted claim shapes every unlatched derivation from
  the grant and **the first non-breach latch after the grant, even if the mark expired meanwhile**; it is spent at that latch like any reaction. A `REPOSITION`
  from the same marker calls `comms.refresh(marker_id, TARGET_MARKED)` once, which extends the mark's **claimable** life ("flank while the sniper relocates",
  §18), not a claim already granted.

**The side rule (separation), re-checked at every derivation.** A squad FLANK / REAR member never changes kind or side from a reaction (only its lead). A
squad LEAD may change its FRONTAL pass only into the flank **opposite its live flank mate's side** (`SquadController.role_of()`), so the pair becomes a pincer
and two fighters of one squad never share a lane. **A LEAD whose squad has both flanks manned** (a live FLANK_LEFT and a live FLANK_RIGHT) **never changes its
side and never claims a mark** (it keeps FRONTAL; a reaction may still set its lead). A LEAD with no live flank may take either flank, like a solo fighter.
`_kind_for()` re-checks these rules **before** applying a slot kind on every derivation: if the fighter's role has changed since the read (a `_reassign()`
turned the LEAD into a FLANK, or the squad now has both flanks manned) or the slot side now equals its flank mate's, the slot kind and side are dropped
(logged) and the role pass is derived; `_reaction_lead` still applies.

**A solo's reaction flank flies the outer lane.** A fighter that is not in a squad and flies a flank kind **taken from the slot** (a granted mark side or the
bomber's far side) uses the lane `l = h × (pass_offset + 2 × flank_lane_gap)` — 360 px with the shipped 160 / 100, the index-0 REAR lane distance — instead of
`h × pass_offset`. A squad flank's lane is 160 px (FLANK_LEFT) or 260 px (FLANK_RIGHT with the `_role_shaped()` gap), so a solo and a squad flank on the same
side are ≥ 100 px apart, more than 2 hull radii (2 × 13 × 2.2 = 57.2 px), whichever claimed first. Strangers still never give way to each other
(`test_fighter_squad.gd::test_strangers_do_not_give_way`); the outer lane is what keeps a reaction from putting two strangers in one lane. A solo's own
alternation (no slot kind) is unchanged, so comms-off is bit-identical.

| Message (sender kind) | Reaction |
|---|---|
| `TARGET_MARKED` (any marker) within `MARK_RESPONSE_RANGE` 1800 px of the mark | `react_ready` → `claim(msg, id, side, required)`: a squad FLANK member requests its **role side, required** (FLANK_LEFT −1, FLANK_RIGHT +1); a squad LEAD with one flank manned requests the side **opposite its flank mate, required**; a LEAD with both flanks manned does not claim; a solo fighter (or a LEAD with no live flank) requests the side of the marker → mark line it is on, **not required**. Requests resolve at `flush()`, required first, so in one tick a squad's required sides always win. Granted (read next tick) → the slot holds the flank on the granted side with `_reaction_lead = REACTION_LEAD` (a FLANK member's kind is its role kind, so only the lead changes; a solo flies the outer lane). Refused → nothing. |
| `PLAYER_BOOSTING` | every fighter: `_reaction_lead = REACTION_LEAD` (its anchor is predicted farther along the escape route). A squad LEAD whose role pass is FRONTAL and whose squad has exactly one flank manned: the slot kind is the flank opposite its mate (pincer). |
| `BEGIN_ATTACK` (`&"bomber"`) within 1800 px | a solo fighter: the flank on the side of the player **away from** the bomb line start, on the outer lane ("fighters exploit the remaining space"); a squad LEAD flying FRONTAL: `_reaction_sigma` = that far side; flank members unchanged. |
| `BEGIN_ATTACK` (`&"corvette"`) within 1800 px | `_reaction_hold_until = message time + CORVETTE_FOLLOW_DELAY 1.0 s`: the next RUN_IN entry (APPROACH / REPOSITION → RUN_IN) waits for it (never once latched, and never a breach: `_begin_breach_pass()` enters RUN_IN on its deadline, ignores the hold and keeps it for the next entry, like the rest of the slot), and that pass is derived with `_reaction_lead = REACTION_LEAD` ("rockets force turns; fighters attack the new direction") |

A reaction never changes `passes`, the engagement budget, the burst or fire cadence. Gatlings do not react (§2.18).

**Test rows (t4, `tests/integration/test_fighter_reactions.gd`, Open Space harness, hand-ticked at 1/60 s, rounds recycled every tick).**

*Definitions used by every row.* Every "flies" is read **at a RUN_IN latch** (`pass_kind` and `_lead` on the tick `_latched` becomes true), never at
derivation. "Next latch" = the next **counting** latch: not a breach latch and, for a solo, not the run of a loiter that began with the slot unused
(probes `latch_was_breach`, `latch_skipped_slot`). **"S shifted"** = at the first derivation after the read, `pass_start` differs from the control's on
the same tick by `(REACTION_LEAD − the control's own _lead on that tick) × player velocity` ± 2 px (both runs are identical up to that tick); it is checked
**only for a fighter whose pass kind the reaction leaves unchanged** (a squad FLANK, the trio's members); a fighter whose kind changes (a LEAD turned
pincer, a solo claimant) is checked by kind and `_lead` at its latch. **A row that checks "S shifted" posts its message so that the first post-read
derivation falls before `T_MOVE`** (at ≤ 5.5 s; the LEAD's APPROACH lasts to ≈ 7.6 s), while the player still moves; `_lead == REACTION_LEAD` at the
latch is asserted whatever the player's speed is by then.

*The player script (round-6 fix).* **In every run, controls included, the harness player moves at 200 px/s across the heading for the first
`T_MOVE` = 6.0 s and then holds still** for the rest of the run (rows 15 / 17 use the §42 script instead, which also ends in a hold). Why: the round-6
review ran nine layouts for 45 s against a player moving at a constant 200 px/s — **every** squad-LEAD latch and 29 of 30 solo latches were breach
passes (a LEAD's FRONTAL station sits `standoff_radius` ahead of a player moving at 2/3 of the fighter's 300 px/s, so `reposition_max` runs out; a solo
hits APPROACH's distance breach), and a solo never loitered, so no row could reach a counting latch. Measured under this script (layout 0): **solo** —
breach 9.78 s, counting latch 19.98 s, loiter 30.07 s, loiter run 31.58 s, next counting latch 41.62 s; **pair LEAD** — breach 7.65 s, counting latches
20.80 / 30.53 / 40.23 s. A still player (from 0 s) gives counting latches at 3.1 / 12.8 / 22.5 s (pair) and a solo loiter at 24.05 s; the script keeps
the early moving window the "S shifted" checks need. One script for every run keeps one control per geometry.

*Set-ups.* Fighters are spawned through a real `WaveManager` into the Open Space harness as in `test_fighter_squad.gd` (`start_engaged`, a 600 s budget,
seeded). The test builds a `SquadComms`, assigns it to each brain's `comms` (a test-only write) and calls `comms.flush(delta)` after every tick. **Messages
are posted by the test** from a stub sender (`Node2D` at the stated position, the stated `kind`) — routing and sensing are t2 / t3's rows — except row 1's
first run (a real `sniper.tscn` on the channel, the end-to-end sniper → fighter proof) and rows 15 / 17 (a director-spawned pair). Geometries: **G-pair**
(LEAD + FLANK_LEFT, the V2 layout), **G-solo** (one fighter), **G-trio** (LEAD + FLANK_LEFT + FLANK_RIGHT), **G-mark** (G-pair plus a solo at G-solo's spawn
and seed, plus the sniper). The times quoted in the rows below (≈ 7.7 s breach, ≈ 20 / 21 s counting latch, ≈ 30 s loiter) are the round-6 measurements
under the `T_MOVE` script on layout 0; a row is written against "the first / next counting latch", never against a clock time, and t4 records the
measured times of its own layouts in the file header.

*Shared controls* (comms null, computed once in `before_all()`; each comms-on run below is compared with the control of its geometry, which no message
can affect, so one control serves every row on that geometry; lengths are upper estimates under the `T_MOVE` script): **C-pair** 24 s (the LEAD's first
counting latch ≈ 20.8 s and that pass) · **C-solo** 42 s (to the counting latch after its first loiter's run, ≈ 41.6 s) · **C-trio** 22 s (FLANK_RIGHT
killed at the fixed 4.0 s used by row 1b; to the LEAD's first counting latch) · **C-mark** 22 s (to the LEAD's first counting latch after the real sniper's first LOCK; t4 reads the LOCK time from C-mark, and if it falls after
that latch the run continues to the next one, ≈ 32 s) · **C-breach** 22 s (row 13's private config; to the
counting latch after the breach) · **C-join-near** and **C-join-far** 22 s each (row 14's joins; the third fighter spawned at the join tick, 10.0 s). One
sub-assertion checks that C-mark's solo latches exactly as C-solo's (strangers never give way), so C-solo is also the solo's control where the pair is
placed differently (row 1's late squad). Every comms-on run **stops at its first evidence** (the latch or pass end its row names).

1. **Sniper LOCK, G-mark** (the real sniper): the FLANK is granted −1, the LEAD +1, the solo refused (required first at `flush()`); the LEAD's next latch
   flies FLANK_RIGHT with `REACTION_LEAD`; that latch comes after the 3.0 s mark has expired (row 2's "flown after expiry"). **Other request order:** the same
   grants with the solo ticked first (stub mark; the run stops 2 ticks after the grant). **Late squad** (stub mark; the pair starts beyond 1800 px and enters
   range while the mark lives; the solo, on the left, reads it ≥ 1 tick earlier): the solo is granted −1 and flies FLANK_LEFT **on the outer lane**; the
   FLANK's required −1 is refused without taking a slot and it flies its role FLANK_LEFT; the LEAD's required +1 is granted; no two grants share a side, and
   **over the next full pass the solo's and the FLANK's run lines stay ≥ 2 hull radii apart** (the `test_fighter_squad.gd` measure). **Controls:** C-mark —
   the LEAD's next latch flies FRONTAL with `LEAD_MAX`, the solo its own alternation on the inner lane; C-solo for the late-squad solo.
1b. **Trio, stub mark at 3.0 s:** the two flanks are granted (−1, +1); at their first post-grant derivation (before the 4.0 s kill) S is shifted against
   C-trio; the LEAD never calls `claim()` (both flanks manned), so its `react_ready(TARGET_MARKED)` stays true. Then FLANK_RIGHT is killed at **4.0 s**
   (C-trio: the same kill; the row asserts as a precondition that `_reassign()` keeps the LEAD in place on this layout, else t4 picks one where it does and
   records it) and a second stub mark arrives at 4.5 s: FLANK_LEFT ignores it (its cooldown from the 3.0 s claim runs to 6.0 s), the LEAD claims +1. At
   the next counting latches: the LEAD flies FLANK_RIGHT with `REACTION_LEAD`, FLANK_LEFT flies its role flank with `REACTION_LEAD` (its 3.0 s grant kept
   to its first counting latch after the grant). **Control** C-trio: the LEAD flies FRONTAL, both with their clamped lead. **Separation:** over that pass
   the two run lines stay ≥ 2 hull radii apart. (The three-way separation of a full trio is row 12's.)
2. A fighter reading a mark after its ttl requests nothing; a sniper `REPOSITION` from the marker lets a late fighter still claim once (two G-solo runs,
   ≤ 4 s each, stopping at the claim result). (Flown after expiry: row 1.)
3. Boundary (G-pair, stub mark posted on the LEAD's **first counting** RUN_IN entry, ≈ 20.8 s): the LEAD finishes that pass unchanged (`pass_dir`
   identical to C-pair every tick to the end of EXTEND); the run stops there.
4. **Boost, G-pair** (stub `PLAYER_BOOSTING` at a fixed tick T_B ≤ 5.0 s, the LEAD in APPROACH, the player still moving): the FLANK keeps its role flank
   and S is shifted at its first post-read derivation; at the next counting latches the LEAD flies the flank opposite its mate with `REACTION_LEAD` and the
   FLANK latches with `REACTION_LEAD` (a breach latch before them, ≈ 7.7 s, is allowed and spends nothing). **Control** C-pair: LEAD FRONTAL. **Separation:**
   the two pass starts lie on opposite sides of the heading line and the two run lines stay ≥ 2 hull radii apart over the pass. This run is also row 7's and
   row 19's boost-only twin.
5. Bomber line (stub `BEGIN_ATTACK` `&"bomber"` at 1.5 s): G-solo with the fighter on the bomb side — its next counting latch (≈ 20 s, after the ≈ 9.8 s
   breach) flies the far-side flank on the outer lane (C-solo: its own side, inner lane); G-pair — the LEAD's next counting latch is FRONTAL with σ on the
   far side, the FLANK unchanged (C-pair).
6. Corvette (stub `BEGIN_ATTACK` `&"corvette"`, G-solo), posted **0.5 s before C-solo's first counting RUN_IN entry** (read from C-solo, ≈ 19.5 s; both
   runs are identical up to the post): the counting latch comes **≥ message + 1.0 s** (C-solo's came at message + 0.5 s) with `_lead == REACTION_LEAD`
   (C-solo: its clamped lead) and `latch_was_breach` false. S is not checked here: the player is still by then, so the lead moves nothing; the hold is
   the behavioural difference. (Posting before `T_MOVE` would make the hold vacuous: the counting latch is ≈ 15 s away.)
7. Cooldown: in row 4's run a second boost 2.0 s after T_B changes nothing (`_reaction_read_at` and the latch identical to a run without it — checked on
   row 4's own run: the slot's fields are unchanged on the tick after the second post and `react_ready` was false).
8. Differential: G-pair with a quiet channel for 20 s hashes identically to C-pair (position, velocity, phase, `pass_kind`, `_lead`, rounds fired).
9. Range: a stub mark at 1799 / 1801 px from a G-solo fighter: requested / not (3 ticks each).
10. **Mid-run read (G-pair, stub boost on the LEAD's first RUN_IN entry** — under the `T_MOVE` script the ≈ 7.7 s breach, else the layout's first
    latch; either is a latched pass): that pass is identical to C-pair to EXTEND's end; **every** unlatched derivation from EXTEND's end to the next
    counting latch has the reacting flank (S never returns to the FRONTAL station); that latch (≈ 20.8 s) flies the flank opposite its mate with
    `REACTION_LEAD` and spends the slot; the counting latch after it (≈ 30.5 s) flies the role pass (FRONTAL with its clamped lead, ≤ `LEAD_MAX`, not
    `REACTION_LEAD`). **Control** C-pair: FRONTAL at its first counting latch.
11. **Safety bound, through the seam `reaction_hold = 3.0`:** a G-pair LEAD kept from any RUN_IN (a private config with the squad hold forced open-ended and
    the flanks never ready) drops its boost reaction at 3.0 s after the read (boundary 2.99 / 3.0) and the next derivation is the role pass; the same
    reaction on a LEAD released to latch at 2.9 s is flown. Two runs of ≈ 4 s. One assertion pins the shipped default `reaction_hold == REACTION_HOLD`.
12. Trio boost (G-trio, stub boost at 3.0 s, so the first post-read derivations fall before C-trio's 4.0 s kill): the LEAD keeps FRONTAL (both flanks
    manned); S is shifted for all three at their first post-read derivation (against C-trio, identical to an unkilled trio until 4.0 s); all three next
    counting latches use `REACTION_LEAD` (a control lead is the clamped one); run lines pairwise ≥ 2 hull radii apart over that pass.
13. **Breach pass** (G-pair with a private config whose APPROACH deadline forces `_begin_breach_pass()`, stub boost at ≤ 5.0 s, before it): that latch
    flies FRONTAL and does **not** spend the slot (`reactions_flown` unchanged, `latch_was_breach` true); the next counting latch flies the reaction's
    flank. **Control** C-breach (to the counting latch after the breach).
14. **Role change** (G-pair LEAD holding an unspent stub-boost flank reaction from a boost at ≤ 5.0 s): a third fighter is spawned and joins the squad at
    the fixed 10.0 s **nearer the target hint** than the LEAD (`_reassign()` re-sorts by distance to the hint), so the old LEAD becomes a FLANK before its
    next counting latch: that latch flies its **new role kind**, the slot kind is dropped, `REACTION_LEAD` still applies (C-join-near: the same kind with
    its clamped lead). Second case: the third fighter joins **farther** away and takes the other flank, so the LEAD has both flanks manned at its counting
    latch: it flies FRONTAL with `REACTION_LEAD` (C-join-far: FRONTAL, its clamped lead).
15. **Measured interval, on the scenario's own player.** A pair spawned by a real `EncounterDirector.spawn_at()` from a test-local dynamic definition (two
    Fighters, squad key `fighters`, built like the catalog's `_dynamic()` entries, so its `AnchorIdle` has `track_grace` 2.0 s and search 5 s), a moving
    harness player following the §42 script (hold until engaged; boost H × 700 px/s for 1.5 s and H × 420 px/s for 1.0 s, H perpendicular to player →
    squad; turn back −H × 300 px/s for 4 s **or 6 s**; then hold still). **Calibration first, outside the suite:** t4 runs the full set — boost at 3.0 / 4.5 /
    6.0 / 7.5 s × layouts 0–2 × turn-back 4 s and 6 s (24 runs; 6 s is the §2.16 P3 maximum) — once from a throw-away script in `/tmp`, sets
    `REACTION_HOLD = max(24.0, ceil(measured maximum + 2 s))` and logs every figure in DECISIONS. **The suite keeps one run:** the calibration's longest case,
    in `before_all()`; the boost → next-latch interval is printed once (`gut.p`, one line) and asserted **≤ `REACTION_HOLD` − 2 s**.
16. **Drain** (G-pair, three runs of ≈ 3 s): a boost read in DISENGAGE (entered by the test through the public `enter_phase(Phase.DISENGAGE)`; DISENGAGE is Assault-only in play), one read while IDLE and one
    while home-bound RETURNING are dropped (slot empty the next tick and on every tick to the end of the run, no cooldown spent).
17. **Search keeps, home clears** (row 15's director set-up, stub boost on the encounter's channel, the player then holding still): (a) the player jumps
    beyond `lose_radius` for 2.5 s (lifecycle SEARCHING, the fighter in `Phase.RETURNING`) and back inside `perceive_radius`: the slot is held through
    SEARCHING → REENGAGE → APPROACH and the LEAD's next latch flies the flank opposite its mate; **control** (same set-up, comms null) FRONTAL. (b) The player
    stays away until the search expires (lifecycle RETURNING, home-bound): the slot is cleared that tick and stays empty; the run stops there ((a) is its
    behavioural twin).
18. **Read during a loiter** (G-solo; under the `T_MOVE` script the solo's first loiter starts ≈ 30.1 s, the player long still; a stub bomber far-side
    message posted 0.5 s into it, so `_loiter_uses_slot` is false): every loiter tick `pass_start` equals C-solo's (no S jump); the loiter's run latches
    from the held station with C-solo's kind and does not spend the slot (`latch_skipped_slot` true); the next counting latch (≈ 41.6 s) flies the far-side
    flank on the outer lane. **Control** C-solo: that latch is its own alternation.
18b. **Stored before the loiter** (G-solo; a stub bomber message posted on the first tick of the REPOSITION that ends in that loiter, read from C-solo, with
    the bomb line placed so its far side is the side C-solo's loiter run flies: the slot then moves S only by the lane change, 160 → 360 px, so the
    REPOSITION still ends in the loiter — asserted as a precondition): `pass_start` is continuous across loiter entry (± 2 px between the arrival tick T_A
    and the next) and constant through the loiter (± 2 px; the player is still), `_loiter_uses_slot` true; the loiter's run latches with the far-side flank
    on the outer lane and spends the slot. **Inside that frozen loiter:** (i) a stub `PLAYER_BOOSTING` posted 0.5 s in is ignored — `_reaction_lead`
    stays −1 (a solo's bomber reaction writes kind and side only, so without the freeze the boost's lead would land) and `react_ready(PLAYER_BOOSTING)` is
    still true afterwards; (ii) edge (a): on T_A the test sets the seam `reaction_hold` to (T_A − the slot's last write) + 0.5 s, so the bound falls due
    0.5 s into the loiter — the slot is not cleared and `pass_start` does not move; (iii) edge (b): a stub `TARGET_MARKED` posted 0.6 s in makes no
    `claim()` request (the channel's claim count is unchanged). **Control** C-solo (inner lane).
18c. **Claim straddling loiter entry** (18b's set-up re-run, with a stub mark posted at T_A − 1 tick so it is read on T_A; every tick before T_A is
    identical to 18b's): `_read_comms()` runs at the start of the brain tick, so the fighter requests a claim on T_A before the arrival freezes the slot;
    the grant is read on T_A + 1 inside the frozen loiter and treated as `CLAIM_NONE` — no slot field changes and the loiter's run latches exactly as
    18b's; the channel keeps that side reserved until the mark's ttl. The run stops at that latch.
19. **Merge** (G-pair): a stub boost at row 4's T_B and a stub corvette `BEGIN_ATTACK` 0.8 s later within 1800 px: right after the second read the slot
    keeps the pincer kind and side and has gained the hold (`_reaction_hold_until` set); the LEAD's next counting latch flies the flank opposite its mate
    with `REACTION_LEAD` (that latch is ≈ 15 s after the corvette message, so its "≥ message + 1.0 s" is not a test of the hold; row 6 is). **Controls:**
    row 4's run (boost only: the same flank, no hold field); C-pair (FRONTAL). And (G-solo) a second bomber `BEGIN_ATTACK` from the other side at 5.0 s,
    3.5 s after row 5's 1.5 s post (past the cooldown), while that far-side reaction is unspent, changes nothing (equal precedence: no field lands) and
    spends no cooldown: the counting latch equals row 5's solo latch.

**Counted run list and cost (t4's allotment 3.5 s; revision 7 re-priced it for the `T_MOVE` script).** Priced, conservatively, at the round-5 review's
cost per fighter tick — 20 µs solo, 40 µs in a pair or trio, 60 µs against the boosting, turning §42 player — and 40 µs per sniper tick (assumed, a
fighter's order), at 60 ticks per second. Lengths are the round-6 measurements under the `T_MOVE` script plus the evidence's own pass where a row checks
separation; a run stops at its evidence. (Ship-seconds × µs × 60 = cost; a run where a ship joins or dies is counted by ship-seconds.)

| Runs | Length × ships × µs | Cost |
|---|---|---|
| C-pair · C-solo · C-trio · C-mark · C-breach · C-join-near + far | 24 s × 2 × 40 · 42 s × 20 · (4 s × 3 + 18 s × 2) × 40 · 22 s × (3 × 40 + 40) · 22 s × 2 × 40 · 2 × (10 s × 2 + 12 s × 3) × 40 | 0.115 + 0.050 + 0.115 + 0.211 + 0.106 + 0.269 = **0.87 s** |
| Row 1 (real sniper; other order; late squad) | 22 s × 160 · 1 s × 120 · 24 s × 3 × 40 | 0.211 + 0.007 + 0.173 = 0.39 s |
| Rows 1b, 12 (trio) | (4 s × 3 + 20 s × 2) × 40 · 24 s × 3 × 40 | 0.125 + 0.173 = 0.30 s |
| Rows 2, 3, 6, 9 | 2 × 4 s × 20 · 24 s × 2 × 40 · 21 s × 20 · ≈ 0 | 0.010 + 0.115 + 0.025 = 0.15 s |
| Rows 4 (+ 7), 5, 8, 10, 19 | 24 s × 80 · (21 s × 20 + 22 s × 80) · 20 s × 80 · 31 s × 80 · (24 s × 80 + 21 s × 20) | 0.115 + 0.131 + 0.096 + 0.149 + 0.140 = 0.63 s |
| Rows 11, 13, 14, 16 | 2 × 4 s × 80 · 22 s × 80 · 2 × (10 s × 2 + 12 s × 3) × 40 · 3 × 3 s × 80 | 0.038 + 0.106 + 0.269 + 0.043 = 0.46 s |
| Row 15 (one run) · row 17 (a + control + b) | 28 s × 2 × 60 · (2 × 20 s + 8 s) × 2 × 40 | 0.202 + 0.230 = 0.43 s |
| Rows 18, 18b, 18c (solo) | (42 s + 32 s + 31 s) × 20 | 0.13 s |
| **Ticks** | | **≈ 3.36 s** |
| World build and free (≈ 37 runs × ≈ 10 ms), GUT per-test overhead (≈ 27 tests) | | ≈ 0.47 s |
| **t4 total** | | **≈ 3.8 s at these prices; ≈ 3.4 s at the round-6 review's measured 19–21 / 32–34 / 37–39 µs** (allotment 3.5 s; escalation line 1.5 × 3.5 = 5.25 s) |

What changed from revision 6 (3.0 s): every counting latch now comes later (≈ 20 s, then ≈ 10 s apart), so C-solo and rows 18 / 18b run ≈ 42 / 32 s,
the pair rows ≈ 22–31 s; row 1b kills FLANK_RIGHT at 4.0 s (two ships after that) instead of running a trio to 26 s; row 14's third fighter is spawned
only at its 10.0 s join; row 18c is new (round-6 finding 3). Without the shared controls the ticks would be ≈ 4.6 s; without the seam, row 11 alone would
tick 2 × 24 s.

### 2.5 Swarm Drone, Razor Drone and Sniper reactions

| Family | Message | Reaction (bounded) |
|---|---|---|
| Swarm Drone | `PLAYER_BOOSTING` | for `BOOST_REACT_SECONDS` 3.0 s after the message, every drone in **APPROACH** centres its corkscrew on `target.predicted_position(SWARM_BOOST_LEAD)` (0.6 s) instead of `target.position` ("the swarm predicts the new path"): `Steering.corkscrew(pos, aim - pos, ...)`. A production `approach_aim: Vector2` holds the aim used this tick. The APPROACH exit test (distance to `target.position`) is unchanged; CLOSE_IN, FORM, WINDUP and BURST are unchanged. A boosting player at 700 px/s leaves `_reenter_radius()` within ticks, so the reacting phase is APPROACH, where the drones actually are. |
| Razor Drone | the player **turned back**: within `RAZOR_BLIND_WINDOW` 4.0 s after `comms.boost_ended_at`, the player's velocity (≥ 60 px/s) · `comms.boost_direction` < 0 | Open Space only (Assault has its own lane rule): `_try_start_attack()` accepts a pending attack only when its stop point lies in the player's **rear sector** — within ±60° of −v̂, v̂ = the player's velocity direction — and otherwise waits like the Assault lane wait, until the window ends, then today's rule. Read from **velocity**, never from the player's facing: the Open Space ship's facing follows the mouse (`ShipTurnController`), the harness player's never changes, and "turned back" is a movement event. Owner choice 6. Never changes a WINDUP / DASH in progress. |
| Sniper | `BEGIN_ATTACK` (`&"swarm"`) | in RELOCATE only: if the sniper's current spot passes its own firing-point checks (range band to the player and `can_see_player()`), it stops travelling (`target_point` = its position) and SETTLEs now — so it shoots while the drones commit. SETTLE still brakes to `settle_epsilon` before AIM: **the sniper stays stationary while it aims**. Never from any other phase. |

**Inbox (the drain rule):** each of the three brains reads its inbox once per tick in every phase. The swarm records the window start (`posted_at`) from a
`PLAYER_BOOSTING` read in any phase, because the window is about the player's boost, not about the drone's phase: a drone that drops into APPROACH inside
the window leads. The Razor reads channel state (`boost_ended_at`, `boost_direction`), not the inbox. The sniper acts on a swarm `BEGIN_ATTACK` **only when
it read it in RELOCATE**; read in any other phase it is dropped.

**Test rows (t5, appended to `test_swarm_drone.gd`, `test_razor_drone.gd`, `test_sniper.gd`):**
- Swarm: during the window every APPROACH tick's `approach_aim` equals `target.predicted_position(0.6)`; **control** (comms null) `approach_aim ==
  target.position`; after 1.0 s the swarm centroid's offset along the boost direction exceeds the control's by ≥ 0.5 × 0.6 × boost speed; a FORM drone's slot
  is unchanged; boundary: the window ends at 3.0 s (2.99 still led, 3.0 not).
- Razor: on 8 seeds, the first attack after a turn-back has its stop point within ±60° of −v̂; **control**: at least one of the 8 does not; no reaction when
  the player did not turn (v · boost_direction > 0); the window ends at 4.0 s.
- Sniper: in RELOCATE at a legal spot, the swarm message → SETTLE the next tick and AIM only once `own_velocity() < settle_epsilon`; **control** keeps
  travelling; in RELOCATE at an illegal spot (out of band or LOS blocked) nothing changes; in BREAK_CONTACT or AIM nothing changes. **Phase-entry
  backlog:** a swarm `BEGIN_ATTACK` posted while the sniper is in BREAK_CONTACT and still live (ttl 1.5 s) when it enters RELOCATE does not settle it on
  entry or later in that RELOCATE; the same message posted after RELOCATE entry does.
- Swarm drain: a drone in CLOSE_IN when the boost message is read, dropping to APPROACH 1.0 s later, leads for the rest of the 3.0 s window.
- Differential rows (null vs quiet channel) for all three.

### 2.6 Bomber, Mine Layer and Missile Corvette reactions

| Family | Message | Reaction (bounded) |
|---|---|---|
| Bomber | `PLAYER_BOOSTING` | in APPROACH and not `_capturing()` only: `_needs_choice = true` with `EnemyOrdnance.Kind.MINE` forced for that choice, so the next tick re-chooses MINE and `_replan()` lays the line across the predicted retreat route; RUN still begins only when `_on_line()` holds. Never in RUN / ESCAPE. |
| Mine Layer | `PLAYER_BOOSTING` | **re-plan now**, never a new form: in REPOSITION → `enter_phase(APPROACH)` at once (the planner then gives the moving player its LEAD line across the predicted track, as it already does); in APPROACH with a frozen FENCE plan (made for a standing player) and no run-in started → unfreeze, so the planner re-plans for the now-moving player. Never in LAY. |
| Missile Corvette | `PLAYER_BOOSTING` | in HOLD_ARC: next `_roll_kind()` returns DUMB (predicted-path aim, through `_forced_kind`) and `salvo_cooldown = minf(salvo_cooldown, config.boost_salvo_cooldown)` (new config field, 1.0 s); TELEGRAPH still needs the launch cone and `_attack_allowed()`. Never in TELEGRAPH / SALVO. |

**Inbox (the drain rule):** each brain reads its inbox once per tick in every phase and acts on a `PLAYER_BOOSTING` only when it read it in the phase named
above (bomber APPROACH, mine layer REPOSITION / APPROACH, corvette HOLD_ARC); read anywhere else it is dropped, so a boost posted during RUN / ESCAPE /
LAY / TELEGRAPH / SALVO never fires at the next phase's entry.

**Test rows (t6, `tests/integration/test_ordnance_reactions.gd`):**
- Bomber in APPROACH with a GRAVITY or PURSUIT choice made: the boost message → `ordnance_kind == MINE` the next tick; in a 4 s boost its line at RUN entry
  crosses the segment player → player + boost velocity × 2 s; **control** keeps its kind. A message in RUN changes nothing that RUN (line identical).
- Mine layer in REPOSITION with 3 s left: the message → APPROACH the next tick and its plan's form is LEAD; **control** stays in REPOSITION until its timer.
  A frozen FENCE plan in APPROACH is replaced by a LEAD plan; a message in LAY changes nothing.
- Corvette in HOLD_ARC with 4 s of cooldown: the message → next salvo kind DUMB and TELEGRAPH ≤ 1.0 s later (cone permitting); **control** waits its cooldown
  and rolls its seeded kind. A message in TELEGRAPH changes nothing that salvo.
- **Phase-entry backlog**, one row per family, each with its own positive twin (the same message posted after entry reacts): a boost posted in the
  bomber's ESCAPE and still live (ttl 1.5 s) at APPROACH entry leaves its kind unchanged; one posted in the mine layer's LAY and live at REPOSITION entry
  leaves it in REPOSITION until its timer; one posted in the corvette's SALVO and live at HOLD_ARC entry leaves its seeded roll and cooldown unchanged.
- Differential rows; `boost_salvo_cooldown` passes `test_config_instance_isolation.gd`.

### 2.7 The collapse: regroup on `FORMATION_BROKEN`

"Player kills Support → formation collapses" (§42) and §17's "formation contracts" are delivered once, at encounter level, for every plain-shape family:

- **`AnchorIdle`:** `Lifecycle.REGROUPING` **appended**. A side flag `_regrouping` with `_regroup_left`, like `_searching`: `regroup(point, seconds)` sets
  `_state = RETURNING`, `_regrouping = true`, `regroup_point = point`; it is a no-op unless `lifecycle()` is NOTICING, VISIBLE, FAR or REENGAGE (never IDLE,
  RETURNING, SEARCHING or LEASHED). `lifecycle()` returns REGROUPING while the flag is set (after LEASHED, before SEARCHING). In `update()`: the leash check
  includes `_regrouping` (beyond the leash → LEASHED, which clears it); the RETURNING branch, while regrouping, **does not perceive** (no re-notice on
  `perceive_radius`, so a regroup near the player is not ended the next tick) and counts `_regroup_left -= delta`; at `<= 1e-6` it clears the flag and calls
  `_enter_noticing(true)` (REENGAGE, the shortened `reengage_notice_factor` notice). `force_notice()`, `notify_damaged()` and `order_return()` treat a
  regrouping member as engaged: the first two are no-ops, `order_return()` leashes it as today. `is_regrouping()` reads the flag.
- **`Encounter`:** `REGROUPING` is added to `_ENGAGED_LIFECYCLES` (so `engaged()` stays true, the boost sensor keeps running, threat stays in the engaged
  term and the Salvage event's "nothing engaged" gate stays shut); it is **not** in `_CALM_LIFECYCLES` (a mate's notice never yanks it) nor in `_TRIGGER_FROM`
  (its REGROUPING → REENGAGE end is not a unit re-engage trigger). On the tick it posts `FORMATION_BROKEN`, it calls `regroup(centroid, REGROUP_SECONDS)`
  (2.5 s) on every live member whose tether has `leash_radius > 0` (bespoke members — Carrier, Fortress, Dreadnought, Twin-Laser — never).
- **Brains:** `EnemyBrain.return_home()` gains one branch first: `if idle != null and idle.is_regrouping(): mover.regroup(idle.regroup_point, idle.slot_index,
  idle.slot_count, idle.slot_spacing, speed)`. Brains enter RETURNING only when not committed, so a charge, burst or salvo finishes first.

**Test rows (t7, appended to `tests/unit/test_anchor_idle.gd` and `tests/integration/test_encounter_lifecycle_brains.gd`):** REGROUPING reports RETURNING;
a player inside `perceive_radius` does not end it early; it ends after 2.5 s into REENGAGE (boundary 2.49 / 2.5); `regroup()` from IDLE / RETURNING / SEARCHING /
LEASHED is a no-op; beyond the leash → LEASHED; `force_notice()` / `notify_damaged()` leave it regrouping; differential (no `regroup()` call = today's machine);
`engaged()` true while every member regroups, and the boost sensor still posts then; a calm mate noticing does not change a regrouping member; a scout +
fighter + support encounter with the support killed while every member is VISIBLE: every non-bespoke survivor REGROUPING the next tick (a member set to
SEARCHING before the kill stays SEARCHING), flies toward the centroid, back in REENGAGE at 2.5 s; **its comms-off twin** (same seed,
`EncounterDirector.comms_enabled = false`, the support killed on the same tick): **no member's `lifecycle()` is ever REGROUPING** on any tick from the kill
to kill + 3.0 s (the A10 control claim of the §42 replay's reduced forms rests on this row); a ram in CHARGE finishes the charge before RETURNING.

**A regrouping fighter keeps its stored reaction (this row needs t4's reaction slot, so t7 runs after t4).** The fighter brain (t4) keeps its reaction slot
(`_reaction_kind` / `_reaction_side` / `_reaction_lead`, spent at the RUN_IN latch it shapes) through any `Phase.RETURNING` interlude and clears it only on a
tick whose `anchor_idle.lifecycle()` is IDLE, RETURNING (home-bound) or LEASHED. `lifecycle()` returning `Lifecycle.REGROUPING` (a distinct value, never
`Lifecycle.RETURNING`) is therefore what keeps the slot through the collapse, and t7 must not report a regrouping member's `lifecycle()` as RETURNING. Row
(in `test_encounter_lifecycle_brains.gd`): a fighter pair in an encounter with a support, the pair's LEAD holding an unspent `PLAYER_BOOSTING` flank reaction
(posted by the encounter's sensor from a boosting harness player), the support killed: the LEAD is REGROUPING the next tick, `_reaction_kind` is still set
through the 2.5 s regroup and the REENGAGE that follows, and the LEAD's first non-breach RUN_IN latch after REENGAGE flies the flank opposite its mate
(`reactions_flown` +1); **control** (same seed, `comms_enabled = false`: no reaction, no regroup): that latch flies FRONTAL. **Player script, both runs:**
once the encounter is engaged the harness player boosts H × 700 px/s for 1.0 s (H perpendicular to player → pair; long enough for the t3 sensor's post)
and then **holds still for the rest of the run** — a player still moving keeps the LEAD from ever flying a non-breach run (round-6 measurement: against a
constant 200 px/s every squad-LEAD latch was a breach). The support is killed 0.5 s after the boost ends, once the LEAD has read the reaction; the row
asserts as a precondition that the LEAD's lifecycle is then NOTICING, VISIBLE, FAR or REENGAGE (a short boost keeps it out of SEARCHING; if a layout
drops it there, t7 picks one that does not and records it). (The home-bound clear itself is t4's row 17 (b).) "First non-breach latch" is t4's term (§2.4): the first RUN_IN latch not made by `_begin_breach_pass()` (t4's probe
`latch_was_breach`; a squad fighter never loiters, so nothing else is excluded); breach latches before it are allowed.

**Cost (t7's allotment 0.8 s; 0.7 s in revision 6).** The regrouping-fighter row and its control are ≈ 2 runs × 3 ships × 22 s (the still player
after the boost gives the first non-breach latch ≈ 10 s after REENGAGE) ≈ 7 900 ship-ticks at ≈ 40 µs ≈ 0.32 s; the scout + fighter + support row
≈ 0.15 s and its comms-off twin (to kill + 3.0 s) ≈ 0.06 s; the ram row and the `AnchorIdle` unit rows ≈ 0.1 s; world builds and GUT overhead ≈ 0.15 s. The two rows share
nothing but the fixture builder; each stops at its evidence (the REENGAGE tick, the first non-breach latch).

### 2.8 Support Ship and Carrier reactions

| Family | Message / state | Reaction (bounded) |
|---|---|---|
| Support Ship | `ALLY_DAMAGED` with `value ≤ DAMAGED_WARD_FRACTION` 0.75 | if the sender is a legal candidate (`is_candidate()`: alive, AI-driven, in `ward_search_radius` 900, unclaimed, …), not the current ward, and `react_ready`: `_set_ward(sender)` **directly**, bypassing both `min_ward_seconds` and the `ward_switch_margin` score test ("Support repairs the wounded fighter"). Not during ESCORT (an escort keeps its ward). **The damage-switched ward is then held** (`_damage_hold = true`): `_update_selection()` is skipped until one repair pulse lands on that ward or `config.damaged_ward_hold` (new field, 5.0 s) passes since the switch, whichever first; the ward dying or leaving `is_candidate()` ends the hold at once (normal selection then). After the hold the normal rules apply (`min_ward_seconds` is already spent, so the margin test decides). The 3 s cooldown stops ping-pong between two damaged allies. |
| Support Ship | `RETREAT` | the same direct switch to the sender if it is a legal candidate ("covers the retreat"), with the same hold. |
| Carrier | `comms.support_alive` | while true, `CarrierHangars` uses `launch_period × config.supported_launch_scale` (new field, 0.6) for the next due time and `hangar_live_cap + config.supported_cap_bonus` (new field, 1) / `carrier_live_cap + 1`; recomputed at each `_open()` (Carrier + Support + Drones: "destroying the support first reduces the carrier's ability to regenerate its escort force"). |
| Carrier | `FORMATION_BROKEN` | the earliest-due live hangar that may launch gets `due = min(due, clock)` once (its 0.8 s door telegraph still runs; caps apply). Only a carrier that was on the channel **before** the break reads it: a carrier handed the channel later (the §2.10 reinforcement, spawned in the tick the break is flushed) reads no history (the `EnemyBrain.comms` setter floors its cursor at `comms.last_seq`), so its first launch stays at 3.8 s. |

Why the support needed the bypass: `_update_selection()` switches only to a candidate scoring ≥ 1.3 × the ward, with `threat_score = score_value / (1 + d/600)
× (2 − hp_fraction)`. In the strike group the first ward is the Bomber (`score_value` 80) or the Missile Corvette (70); a Fighter is 25, so a fighter at 60 %
health scores 35 × closeness against the ≈ 104 × closeness it would need. Only a direct switch delivers the §42 step. Why it needs the hold: `_set_ward()`
resets `ward_held_for` and `_repair_clock`, a repair needs 1.5 s (`repair_period`) of *supporting* time inside `beam_range` 380 px, and from 2.0 s
(`min_ward_seconds`) the margin test returns to a bomber within ≈ 980 px of the player. A support 600 px from the fighter needs ≈ 0.4 s to accelerate
(700 px/s²) and ≈ 0.8 s more at 270 px/s to reach 380 px, then 1.5 s: ≈ 2.7 s by that sum; the round-3 review measured beam range at 1.03–1.28 s (the
acceleration covers distance, it is not extra time), so the first repair lands at ≈ 2.53–2.78 s, which the 5.0 s hold covers with margin for a moving ward.

`CarrierHangars.set_support(alive: bool)` is the setter the brain calls each tick; never called, the hangars are today's (Ph10 rows unedited).

**Inbox (the drain rule):** the support reads its inbox once per tick in every phase and acts on `ALLY_DAMAGED` / `RETREAT` only when read outside ESCORT
(and in combat); the carrier reads once per tick and acts on `FORMATION_BROKEN` only when read in SCREEN or PANIC (where its hangars run). A message read
elsewhere is dropped, so it never fires when the ESCORT ends or SCREEN begins. `support_alive` is channel state, read every tick.

**Test rows (t8, appended to `test_support_ship.gd`, `test_carrier_hangars.gd`):** with the strike group's real configs — a support warding a Bomber at
800 px from the player, a Fighter at 60 % health at 300 px — the support switches to the fighter the tick after `ALLY_DAMAGED`, though `threat_score(fighter) <
1.3 × threat_score(bomber)` (asserted in the row); **control** (comms null) keeps the bomber for ≥ 3 s; a repair pulse lands on the fighter within the
follow-in time + `repair_period`; **hold:** the support starting 600 px from a fighter holding position 300 px from the player (> 380 px, `beam_range`), with the bomber
600 px from the player: the ward is the fighter **on every tick from the switch until the first `repaired(fighter)`** (or 5.0 s), and in particular at
**2.2 s**, after the control-without-hold build — `damaged_ward_hold = 0` on the private config — has returned to the bomber (measured 2.03 s) and before the
first repair can land (measured ≈ 2.53–2.78 s: beam range reached at 1.03–1.28 s, then `repair_period` 1.5 s); a repair pulse lands on the fighter before 5.0 s; once it lands the normal selection resumes (the
bomber may win back on the next selection); with no repair the hold ends at 5.0 s (boundary 4.99 / 5.0); the fighter dying ends the hold at once; no
switch at `value` 0.76 (boundary 0.75); no switch during ESCORT; no switch to a claimed or out-of-range sender; the
cooldown stops a second switch within 3 s; RETREAT switch; **phase-entry backlog:** an `ALLY_DAMAGED` 0.60 read during ESCORT and still live when the
ESCORT ends switches nothing (twin: posted after the ESCORT ends, it switches). Carrier backlog: a `FORMATION_BROKEN` read while the carrier is not in SCREEN
or PANIC pulls no hangar forward when SCREEN begins. Carrier: `support_alive` true → second launch at 0.6 × 9 s = 5.4 s after the first (boundary) and
4 children per hangar; false again → 9 s; `FORMATION_BROKEN` opens the next hangar within one tick + 0.8 s; a destroyed hangar never launches on it;
a carrier handed the channel in the tick after a `FORMATION_BROKEN` was flushed does **not** pull a hangar forward (its first launch at
`first_launch_delay` + 0.8 s); `damaged_ward_hold` passes `test_config_instance_isolation.gd`; differential rows.

### 2.9 Encounter definitions (§19, §37)

The §19 four (`scout`, `sniper_ambush`, `heavy_patrol`, `convoy`) are unchanged. Appended to `EncounterCatalog.hub_dynamic()` in this order (threat from
`ShipConfig.threat_cost`: Swarm 1, Razor 2, Fighter 2, Support 3, Bomber 4, Sniper 4, Ram 4, Missile Corvette 5, Heavy Gunship 10, Carrier 16):

| id | weight | anchor rule / distance | entries (scene ×count, squad key, placement) | threat / members | rationale delivered by |
|---|---|---|---|---|---|
| `swarm_sniper` | 0.5 | PLAYER_AHEAD 1400 | Swarm ×3 `swarm` ANCHOR 120; Sniper PLAYER_BEHIND 1400 | 7 / 4 | swarm `BEGIN_ATTACK` → sniper settles (§2.5) |
| `bomber_fighters` | 0.5 | PLAYER_AHEAD 1400 | Bomber ANCHOR 0; Fighter ×2 `fighters` ANCHOR 160 | 8 / 3 | bomber `BEGIN_ATTACK` → far-side σ / flank (§2.4) |
| `support_ram` | 0.5 | PLAYER_AHEAD 1400 | Ram ANCHOR 0; Support ANCHOR 160 | 7 / 2 | existing ward + repair; `ALLY_DAMAGED` switch (§2.8) |
| `carrier_sniper` | 0.5 | PLAYER_AHEAD 1600 | Carrier ANCHOR 0; Sniper PLAYER_BEHIND 1400 | 20 / 2 | composition only (the sniper's relocation keeps it outside the hangar fight; recorded) |
| `gunship_swarm` | 0.5 | PLAYER_AHEAD 1600 | Heavy Gunship ANCHOR 0; Swarm ×3 `swarm` ANCHOR 160 | 13 / 4 | swarm boost lead (§2.5); gunship suppression unchanged |
| `corvette_fighters` | 0.5 | PLAYER_AHEAD 1400 | Missile Corvette ANCHOR 0; Fighter ×2 `fighters` ANCHOR 160 | 9 / 3 | corvette `BEGIN_ATTACK` → fighter hold + lead (§2.4) |
| `carrier_escort` | 0.5 | OBJECTIVE 1300 | Carrier ANCHOR 0; Support ANCHOR 160; Swarm ×3 `swarm` ANCHOR 160 | 22 / 5 | `support_alive` launch link (§2.8) |
| `strike_group` | 0.25 | PLAYER_AHEAD 1400 | Swarm ×3 `swarm` ANCHOR 120; Fighter ×2 `fighters` ANCHOR 160; Bomber ANCHOR 160; Sniper PLAYER_BEHIND 1400; Missile Corvette ANCHOR 160; Razor ANCHOR 120; Support ANCHOR 160 | 25 / 10 | the §42 chain (§2.16) |

**The `strike_group`'s reinforcement is wired by t10, not here:** t9 builds the definition without it; t10 adds the `EncounterDefinition.reinforcement` field and
sets `strike_group.reinforcement` (§2.10). Every new definition uses `_dynamic()` (inbound, grace 2 s, search 5 s, `leash_for()`). Type caps (Carrier 1,
Gunship 1, Sniper 2, Mine Layer 1) are unchanged: a carrier definition cannot roll while another carrier is live.

Weights: §19 four total 9.0 of 12.75 (≈ 70.6 %). Appending changes which encounter a given seed rolls: `test_the_catalog_holds_the_four_dynamic_definitions` is
updated **deliberately** to the twelve ids, weights, threats and member counts (DECISIONS entry). Every other dynamic row must stay green unedited; if a pinned
seeded row moves, the lever is to have that row set `director.dynamic_defs = EncounterCatalog.hub_dynamic().slice(0, 4)` (the Phase 13 roll), stated in
DECISIONS — never a widened bound.

**Test rows (t9, appended to `tests/integration/test_encounter_dynamic.gd`):** the twelve-definition table; per new definition one `spawn_at()` row (every member
placed, the expected squads share one `SquadController`, all share one `comms`, `threat()` as tabled, no member leashed on the first tick, `leash_radius` ≤
4500); the carrier definitions refuse while another carrier is live (`TYPE_CAP`). **Roll frequencies:** a roll is one `randf()`, so one row draws n = 10 000
`_roll_dynamic()` results from a fixed seed and asserts each id's frequency within a **per-id** tolerance of `5 × sqrt(p (1 − p) / n)`, p = `weight / 12.75`
(5 standard deviations for every id: ±0.023 for `scout` at p 0.314, ±0.018 for `sniper_ambush` / `heavy_patrol` at 0.157, ±0.010 for the 0.5-weight ids
at 0.039, ±0.007 for `strike_group` at 0.0196), and the §19 four together ≥ 0.60 (their share 0.706, > 20 σ above). No seed-shopping; a flat ±0.01 is
rejected (only ≈ 2.2 σ for `scout`, ≈ 3 % flake rate). A boundary sub-row feeds the check a hand-made frequency table 6 σ off for one id and asserts it fails.

### 2.10 Reinforcements: "Carrier arrives and launches"

Owner choice 2 (default R-b of `2-research.md` §3.8.2). The review showed a carrier merely *placed* by the director never arrives: it is bespoke (all-default
tether, so never inbound), it CRUISEs round `patrol_anchor` at 70 px/s, notices only inside 1100 px, is placed ≥ 1200 px away, and its hangars run only in SCREEN
or PANIC. So the reinforcement is spawned **already fighting**:

- **Data:** `EncounterDefinition.reinforcement: EncounterDefinition = null`, `EncounterDefinition.start_engaged: bool = false` and
  `EncounterDefinition.max_from_player: float = 0.0` (0 = the director's `anchor_max_player_distance` 2000). `Encounter` gains `reinforced: bool`,
  `reinforce_retry: float`, `broken_at: float`. `EncounterCatalog.carrier_reinforcement()`: DYNAMIC, one Carrier, anchor rule `OUTSIDE_VIEW` (the
  player's course) at 1300 px, spread 120°, `max_from_player` 1600, `start_engaged` true, threat 16, not in the roll. t10 sets
  `strike_group.reinforcement = carrier_reinforcement()`.
- **Spawn:** `_spawn_instance()` gains an optional `start_engaged := false`; when true it sets the brain's existing `start_engaged = true` and
  `patrol_anchor = point` (its own spawn point) before `add_child()`. The Carrier brain then enters SCREEN on its first tick (`carrier_brain.gd` `_start()`),
  `anchor_idle` stays null, and its hangars run at once (`_tick_hangars`: SCREEN with a player). SCREEN holds the player in 600–950 px within 900 px of
  `patrol_anchor`; from a spawn D ≤ 1600 px away it can always reach the 775 px band middle (D − 900 ≤ 700). `Encounter.engaged()` counts it by the Ph13
  proximity rule (within 1500 px; `anchor_idle` null).
- **Expected timing** (`carrier_config.tres`: `first_launch_delay` 3.0, `door_open_seconds` 0.8, `starboard_launch_delay` 4.0, `max_speed` 70, `acceleration`
  40): port doors open at 3.0 s after spawn, **first launch (2 Swarm Drones) at 3.8 s**, starboard (2 Fighters) at 7.8 s; the carrier is within 950 px of a
  stationary player by (D − 950) / 70 + 70 / (2 × 40) s ≤ 10.2 s. Launched children are adopted by the same encounter (orphan route, `launched_by`), with its
  `comms`, and start engaged (Ph10).
- **No history for the joiner.** The carrier is spawned in the same director tick the `FORMATION_BROKEN` that summoned it is flushed. The Carrier's own
  `FORMATION_BROKEN` reaction (t8: pull the earliest-due hangar forward) must not fire on it, or the first launch moves from 3.8 s to ≈ 0.8 s. It does not,
  because setting `EnemyBrain.comms` floors the brain's read cursor at `comms.last_seq` (t2): a brain handed a channel reads only messages posted after the
  hand-out. The same holds for its launched children. This task therefore runs **after t8** and has a row proving it.
- **Request:** `EncounterDirector._tick_reinforcements()` runs after the encounters' ticks in `tick()` (Open Space only): for an ACTIVE encounter with
  `comms != null and comms.formation_broken`, a non-null `definition.reinforcement`, not `reinforced`, `reinforce_retry <= 0`: `request_reinforcement(enc)`; on
  refusal `reinforce_retry = RETRY_SECONDS` (5); give up `REINFORCEMENT_WINDOW` 30 s after the break.
- `request_reinforcement(enc) -> int` refuses, in order: `NO_PLAYER`, `ALREADY_REINFORCED` (appended to `SpawnResult`), `LIVE_CAP` (owned 48 / dynamic
  members 12), `TYPE_CAP`, `THREAT` (engaged + dynamic threat + 16 > `difficulty_budget` + `reinforcement_allowance`, a new `@export` default 16),
  `NO_PLACEMENT` (`SpawnPlacement.find()` with the reinforcement's rule, distance, spread, `max_from_player` 1600 and the 1200 px view floor, drawing from a
  **separate** rng `_reinforce_rng`, seeded `encounter_seed ^ 0x2E1F0C3`, randomized at 0, so no dynamic or event seed moves).
- The carrier **joins the parent encounter** (same `Encounter`, `comms`, leash; spawned inside `_with_capture(enc, …)`). `reinforced = true` on success. At
  most one per encounter.

**Test rows (t10, `tests/integration/test_encounter_reinforcement.gd`):** a strike group (hand-built, members parked) with its support killed: the request runs
the same director tick, one Carrier spawns 1200–1600 px from the player, a member of the same encounter with the same `comms`, phase SCREEN on its first tick,
`anchor_idle` null; **arrival:** hand-ticked with a stationary player, its distance to the player falls monotonically to ≤ 950 px by the bound above (+ 1 s);
**launch:** the port hangar's `door_changed` reaches LAUNCH at 3.8 s ± 1 tick after spawn and the starboard at 7.8 s ± 1 tick, and both children pairs are
members with the parent's `comms`; **not summoned early:** with the t8 carrier `FORMATION_BROKEN` reaction in place (this task runs after t8), the
reinforcement carrier's brain floor equals the `FORMATION_BROKEN` message's `seq` or later, its `inbox(FORMATION_BROKEN)` is empty on its first tick, and its
port doors do not open before 3.0 s (negative control: forcing its read floor to 0 opens them on its first tick); never a second carrier; `TYPE_CAP` with a convoy carrier live, retried every 5 s, abandoned after 30 s; `THREAT` at allowance 0
(boundary: exactly budget + allowance accepted); a definition without a reinforcement never requests; `comms_enabled = false` never requests; the reinforcement
stream does not move `test_the_same_encounter_seed_reproduces_600_s`; Assault: the director is inert.

### 2.11 Idle profiles (`IdleProfile`)

`global/enemy_ai/idle_profile.gd`, `class_name IdleProfile extends RefCounted`, pure motion through the mover:

```
enum Kind { RING, LOOP, FIGURE_EIGHT, BURSTS, FORMATION, ESCORT }   # append-only
enum Burst { PERCH, ENGINE_TEST }                                    # append-only
const SEED_SALT := 0x1D1E
func _init(kind: int, anchor: Vector2, radius: float, idle_speed: float, cap_speed: float, seed: int, burst := Burst.PERCH)
var host: Node2D            # ESCORT: the node circled; FORMATION: the leader
var slot_index := 0, slot_count := 1
func reset() -> void        # on IDLE entry (the brain calls it where it zeroes _phase_time)
func tick(delta: float, mover: EnemyMover, pos: Vector2) -> void   # exactly one primary request
```

- **Speeds are the family's own numbers.** `idle_speed` is the config's `idle_speed` (rad/s, the ring's angular speed); the path speed is
  `travel = idle_speed × radius` (px/s, the speed the RING ship already flies); `cap_speed` is the speed argument the brain's RING line passes today
  (`config.max_speed` for bomber, corvette, gunship, mine layer and fighter; `cruise_speed()` for the ram; `config.relocate_speed` for the sniper). Every request
  is ≤ `cap_speed`; a SURGE is `min(1.6 × travel, cap_speed)`, so nothing is clipped by the mover's `max_speed`.
- **Own rng**, seeded `seed ^ SEED_SALT` (0 → randomize). All shape parameters are drawn at construction and per leg; the brain `rng` is never touched.
- **Curves are followed by a lookahead point:** the profile advances θ at `idle_speed` rad/s × a shape-dependent factor and requests
  `mover.seek(point(θ + LOOKAHEAD_RAD 0.35), min(travel × 1.25, cap_speed))`; the mover's acceleration smooths it. No per-tick allocation.
- **LOOP** (asymmetric patrol): ellipse centred at `anchor + c`, |c| drawn 0–0.2 r; semi-major `a = r − |c|`, aspect drawn 1.4–2.0, axis angle and direction
  drawn; θ rate × (1 ± 0.25) varying with curvature (slow on the long sides, quick round the ends).
- **FIGURE_EIGHT:** lissajous 1 : 2 (`x = a sin θ`, `y = (a/2) sin 2θ`), `a = r`, rotated by a drawn axis angle.
- **BURSTS** (hop and hold / braking bursts): legs on the profile rng: HOP (arrive at a perch on the ring at r × 0.6–1.0, bearing ± 60–150° from the current one,
  at `travel × 1.25`), HOLD (request zero velocity, `hold_min`–`hold_max` s), SURGE (seek along the ring at `min(1.6 × travel, cap_speed)` for 0.4 s). Presets
  `PERCH` (sniper: HOP then HOLD 2–4 s) and `ENGINE_TEST` (ram: HOP, HOLD 0.4–0.8 s, SURGE).
- **FORMATION:** `mover.formation_slot()` behind `host` (the squad LEAD, who flies LOOP), slot offset from `slot_index`; falls back to LOOP when the host is gone.
- **ESCORT:** a ring round `host.global_position` at `escort_radius` with `Steering.ring_slot(slot_index, slot_count)` spacing, the angle advancing at
  `idle_speed`; optional dock legs (§2.13); falls back to RING round the brain's own anchor when `host` is invalid.
- **Reach invariant:** LOOP, FIGURE_EIGHT and BURSTS keep the requested point within `radius` of the anchor; the ship stays within `radius + 30` px once settled
  (the margin existing ring rows use).

**Test rows (t11, `tests/unit/test_idle_profile.gd`, no physics, a stub mover recording requests):** each kind's requested points stay within `radius` over 120 s;
every requested speed ≤ `cap_speed`; LOOP is asymmetric (max / min distance from its centre ≥ 1.4) and same-seed reproducible, different seeds differ;
FIGURE_EIGHT crosses its centre twice per period; BURSTS PERCH holds 2–4 s and ENGINE_TEST 0.4–0.8 s (boundaries); FORMATION / ESCORT fall back when the host is
freed; building a profile does not advance a given brain `rng` (a value drawn before and after matches the control); one request per `tick()`.

### 2.12 Family → profile table, migration and the handover rows

Config field `@export var idle_profile: int = IdleProfile.Kind.RING` (and `idle_burst_preset` where needed) on each migrated family's config; the shipped `.tres`
sets the table's kind. The brain builds the profile lazily on its first IDLE tick (after every existing draw) when the kind is not RING, calls `reset()` where it
zeroes `_phase_time` for IDLE, and in `_tick_idle()` calls `idle_profile.tick(delta, mover, actor.global_position)` instead of its `mover.orbit(...)` line. RING
keeps today's line unchanged. **The profile is ticked only from `_tick_idle()`**: NOTICING, COMBAT and RETURNING never touch it.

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
| Swarm Drone, Razor Drone, Hacker Frigate | their own signatures (shared ring + flock; irregular legs; lopsided ring) | — |
| Twin-Laser pair, Laser Tender, Carrier, Space Fortress, Dreadnought, turrets | unchanged (pair ring; tender docking; slow ring + scan; hold + spin; circling; scanning arcs) | — |

**Existing rows.** A row that pins the exact ring (not just "within `idle_radius` + 30") sets `config.idle_profile = IdleProfile.Kind.RING` on its private config
copy with a comment; no bound is widened; `test_sector_hub_patrol.gd` stays green unedited (every profile stays inside the same reach).

**Handover ("natural, not snapping").** `AnchorIdle` NOTICING is unchanged. The mover already caps every non-boost velocity change at `rate × delta` (rate =
`braking` when slowing, else `acceleration`) and every rotation change at `max_turn_rate × delta`, so a bound restating that cannot fail. The handover rows
therefore assert what *can* go wrong when a profile is added:
1. **The profile stops at NOTICING:** from NOTICING entry on, `idle_profile.tick()` is never called again until the next IDLE entry (a probe counts calls),
   and the first COMBAT tick's primary request equals the RING control's on the same seed and position (the combat code, not a leftover profile leg, steers).
2. **No boost in the handover:** no `mover.boost()` call between NOTICING entry and 0.5 s into COMBAT, and `is_boosting()` false then.
3. **Sanity bound:** per tick |Δv| ≤ `max(acceleration, braking) × delta + 1e-3` (Heavy Gunship braking 360 > acceleration 120; Ram 1600 > 500).
4. **Negative control:** a deliberately snapping test profile (a `RefCounted` stub that calls `mover.boost()` on its last IDLE tick and keeps being ticked one
   tick into NOTICING) must fail rows 1 and 2.
Rows 1–3 run per migrated family from two profile moments (mid-leg and mid-HOLD for BURSTS; a LOOP end for LOOP; a lobe crossing for FIGURE_EIGHT).

**Test rows:** t12 — per solo family: the profile kind built from the shipped config; reach over 60 s idle; handover rows 1–3 from two moments; the profile does
not move the brain rng (the first combat decision equals the RING control's); the negative control once. t13 — the FORMATION wingman stays within slot spacing +
40 px of its slot while the lead loops; the support ESCORT stays within `escort_radius ± 40` of its host; handover rows as t12; Gatling convergence rows unaffected.

### 2.13 Escort circling and dock legs

- `EnemyBrain.idle_host: Node2D = null`. `EncounterDirector._adopt()` sets it to the launcher when the orphan's `launched_by` meta is a node answering duck-typed
  `dock_point(member: Node2D) -> Vector2` (only `Carrier` this phase). The swarm, fighter and Gatling brains call `EnemyBrain.follow_idle_host()` at the top of
  their tick: while `idle_host` is valid, `patrol_anchor` and `anchor_idle.anchor` are set to its position, so RETURNING goes to the carrier and IDLE circles it;
  when the carrier dies they keep its last position (recorded in DECISIONS).
- These children idle on ESCORT (radius `config.escort_radius`, a new field per payload family, default 220; slot from the payload squad's `member_index()`).
- **Dock legs:** every `DOCK_EVERY` 3–5 escort laps (profile rng) a member flies to `dock_point(member)` (a live hangar's `Mouth` global position, or
  `Vector2.INF` if none), holds `DOCK_HOLD` 2–4 s facing the hull, then backs out along the mouth's outward direction for 120 px and rejoins its slot. One member
  per carrier docked at a time (`Carrier.dock_claim(member) -> bool` / `dock_release(member)`). Nothing is freed; no cap or launch count changes; the child stays a
  member: **Ph10 t8 "children never dock" is unchanged** (owner choice 5).
- A NOTICING / COMBAT entry mid-dock hands over (the hold is an ordinary zero request) and releases the claim.

**Test rows (t13, `tests/integration/test_idle_escort.gd`):** an adopted hangar child of an idle carrier circles within `escort_radius ± 40` of the moving carrier
over 60 s; at most one docked at a time; a dock leg reaches within 24 px of a live mouth and backs out; a dead hangar's mouth is never used; children of a dead
carrier circle its last position; `CarrierHangars.launches()` and caps unchanged by docking; handover rows 1–3 from mid-dock, with the claim released.

### 2.14 Idle cost tier

- `EncounterTether.idle_tier: bool = false`; `EncounterCatalog.tether_for()` sets it true for every scene not in `BESPOKE_SCENES`.
- `EnemyBrain.IDLE_THINK_TICKS := 6` and `EnemyBrain.idle_tier_skip(delta: float) -> bool`, called by `BaseEnemy._physics_process` before `_brain.tick()` (EMP
  and rail branches unchanged). It returns true (skip this think) only when **all** hold: `tether != null and tether.idle_tier`; the brain's duck-typed
  `anchor_idle` is non-null and `lifecycle() == AnchorIdle.Lifecycle.IDLE`; `hold_home` is false; the player distance measured at the last think minus
  `IDLE_CLOSING_SPEED` 1000 px/s × the seconds since that think is > `idle_band` = max(1.5 × `perceive_radius`, 1400); and fewer than `IDLE_THINK_TICKS − 1`
  consecutive ticks were skipped. On a skip the skipped `delta` is accumulated and `mover.repeat_last_request()` (new: re-applies the previous step's primary
  request, nudge and facing request once; saved before `_clear_requests()`) runs before `mover.step(delta)`; the next think calls `_brain.tick(accumulated +
  delta)`.
- The distance is read through a new allocation-free `TargetInfo.player_position(tree) -> Vector2` (`Vector2.INF` with no player).
- Counters for tests: `EnemyBrain.thinks` and `EnemyBrain.skipped`.
- **It changes hub motion.** Every hub ambient ship except the bespoke ones gets the tier, so its idle path is no longer bit-identical (a held velocity for up to
  5 ticks). t14 runs and reports `test_sector_hub_patrol.gd`, `test_encounter_director.gd`, `test_encounter_cleanup.gd`, `test_spawn_placement_hub.gd`,
  `test_open_space_no_camera_despawn.gd` and `test_encounter_lifecycle_brains.gd` green unedited; a failure there is investigated, never widened.
- Rejected: an idle mover tier that skips avoidance or hazard sampling (`2-research.md` C2: an idle ship could drift into a mine); dormancy (C4, owner choice 3);
  the `Hazards` pre-filter (C3) — deferred (§2.18).

**Test rows (t14, `tests/integration/test_idle_tier.gd`):** a tethered idle bomber 3000 px from the player thinks ≤ 101 times in 600 ticks; inside the band
600 of 600; a tether without `idle_tier` and no tether: 600 of 600 and a position hash identical to today's machine; a player closing at 900 px/s from outside the
band is noticed **no later than the unthrottled control + 1 tick** (the throttled ship's position differs by a few px, and at 900 px/s the player covers 15 px a
tick); a skipped tick keeps the profile motion (position after 600 ticks within 12 px of the unthrottled run); an Assault spawn never skips; a gravity well at
the anchor still drags a far idle ship every tick. One printed (not asserted) line: mean µs per idle tick throttled vs unthrottled on the real hub.

### 2.15 Gate room and time budget

**Measured baseline (2026-12-08, this tree, one full GUT run with `-gjunit_xml_file`):** GUT `Time` 228.263 s (the round-1 review's `gate-time.sh` run:
228.465 s; the Phase 13 close read 232.131 s on a noisy machine, so one run carries ≈ ±2 s), 203 scripts, 3540 tests; testcase times sum to 201.9 s, so
≈ 26.4 s is outside any testcase (the `before_all()` exit probes, GUT's own per-script and per-test overhead). Slowest files: `test_fighter_squad.gd`
39.0 s, `test_level1_fighter_fire_density.gd` 18.3 s, then 6.5 s and under.

**What does not buy room** (recorded so no later phase retries it): the `Hazards` pre-filter (the round-1 review timed every `Hazards` walk across a full
run: 1.75–2.0 s, because most test worlds register no hazard and `EnemyMover.step()` skips the calls when `Hazards.count() == 0`); README rule 1 (every
tick-paced file is already at 16× or pinned lower; the Phase 13 encounter files are hand-ticked, CPU-bound); GUT's headless repaint pause
(`-gpaint_after=0`: −1.76 s **and 8 failing tests** — fortress, dreadnought, fence and level-1 rows rely on a frame between tests); and a memo on
REPOSITION's `_derive_pass()` keyed on its inputs (it runs **once** per tick, `fighter_brain.gd` REPOSITION branch, and its inputs — own position, the lead
from distance — change every tick, so such a memo never hits).

**What the levers are worth — measured, not estimated.** The round-2 review ran `test_fighter_squad.gd` alone (baseline 39.55 / 39.47 s) with **one call
made twice per tick**; the printed figures stayed byte-identical, so the extra time is that call's whole-file cost:

| Call (in `fighter_brain.gd`) | Whole-file cost | What a bit-identical change can recover |
|---|---|---|
| the mates' `predicted_track()` in `_slow_for_mates()` / `_slide_aside()` | ≈ 2.3 s | share one track per mate per tick between the fighters that ask (memo on the **mate's own inputs** — position, velocity, phase, path state — never a frame counter): ½ (V3) to ¾ (W5) of it, **≈ 1.2–1.7 s** |
| `_mates()` | ≈ 1.8 s | resolve once per tick and pass it down (the squad's membership version as the key): **≈ 1.0–1.5 s** |
| `_squad()` (`actor.get(&"squad")`) | ≈ 0.6 s | cache the reference, re-read on the squad-changed path: **≈ 0.4–0.5 s** |
| the fighter's own track in `_closest_on_horizon()` | ≈ 0.7 s | prune samples once the partial minimum can no longer change `best_k`: **≈ 0.2–0.4 s** |
| REPOSITION's `_derive_pass()` | ≈ 3.0 s | none by memo (above); only a cheaper body that computes the same values, if one exists |

Plus, proportionally, `test_level1_fighter_fire_density.gd` (≈ 0.5 s) and the `before_all()` exit probes (Phase 12 t1 got ≈ 1 s there; the README's
"rest of the time" note names `EnemyWorld.projectile_world_rect()` looking the arena group up twice per call as a probe-tick lever). **Honest total
≈ 4–6 s.**

**What this phase's own tests cost — counted, not rounded.** The round-5 review timed the real fighter tick (hand-ticked through a `WaveManager` in the
Open Space harness, tick loop only): **≈ 20 µs per fighter tick solo, 33–44 µs in a pair or trio against a straight-moving or still player, 58–75 µs
against a turning player.** Revision 5's t4 allotment (1.0 s) was a round number set before its rows grew to nineteen; at these costs its rows need
≈ 2.5–3 s. t4 and t7 are therefore sized from a counted run list (each row's runs, length and ship count, priced at those costs, with one shared
comms-null control per geometry in `before_all()` and every run stopped at its first evidence). **Revision 7 re-priced both for the round-6 player script**
(the hand-ticked player moves for `T_MOVE` 6.0 s and then holds still, because a player moving all run makes every solo and squad-LEAD attack run a breach
and no row reaches a counting latch; counting latches then come ≈ 20 s in and ≈ 10 s apart, so the runs are longer): **t4 3.5 s** (§2.4's table: ≈ 3.36 s
of ticks + ≈ 0.47 s of world builds and GUT overhead ≈ 3.8 s at the conservative 20 / 40 / 60 µs, ≈ 3.4 s at the round-6 review's measured 19–21 / 32–34 /
37–39 µs; a test seam `reaction_hold` keeps the 24 s bound from being ticked in full, and only one of the measured-interval runs stays in the suite;
escalation line 5.25 s), **t7 0.8 s** (§2.7: its regrouping-fighter row is ≈ 7 900 ship-ticks ≈ 0.32 s, plus the new comms-off twin). The other
allotments were already set from their row lists and stand.

**Targets and the rule each task follows.**
- **t1 frees ≥ 4 s (aim 6 s)**, two-run means, by README rule 4 only, from the levers above in the order of the table, then the probes. It ends DONE with its
  measured saving when that is **≥ 2 s**; a saving under 4 s is stated plainly and the shortfall falls on t15. **If it frees under 2 s after trying every
  lever above, it ends `Result: ESCALATE`** with its figures (owner choice 1, default yes): t2–t14 then land at ≥ 237.3 s at their counted allotments, over the
  237 s line (so t15 cannot fit at all) and within ≈ 1.7 s of the 239 s backstop (so noise could stop a task in the chain); the phase could not close without
  an owner decision anyway, and deciding at the first task, with the numbers, wastes the least work. (This is not revision 1's "projected phase total" rule, which stopped the phase on a ≥ 8 s target the measurements
  already ruled out: the 2 s line is half of the measured lower bound of the levers.)
- **Every task t2–t14** escalates only by the per-task rule:
  - its own after-figure passes a **239 s** two-run mean — a backstop against a gross error, not the budget. At the counted allotments t2–t14 land at
    ≈ 235.3 s with t1's 4 s and ≤ 237.3 s with t1's 2 s minimum, ≥ 1.7 s under the line, so two-run noise (≈ ±1.4 s) does not stop a task; **or**
  - it costs more than 1.5× its allotment **and** the excess over 1.5× is not covered by **t1's surplus pool** (t1's measured saving above 4 s, minus the
    draws already made). Each draw is logged in DECISIONS (task, cost, allotment, draw, pool left) and the pool shrinks t15's room exactly as the suite
    figure shows.
- **Allotments** (new GUT s): t2 0.3 · t3 0.5 · **t4 3.5** · t5 0.8 · t6 0.6 · **t7 0.8** · t8 0.8 · t9 0.6 · t10 0.8 · t11 0.2 · t12 0.8 · t13 0.8 ·
  t14 0.5 = **11.0 s** (sum checked; revision 6 had 10.4 s with t4 at 3.0 and t7 at 0.7). From 228.3 s: ≈ 235.3 s after t14 with t1's 4 s, ≈ 233.3 s with
  its 6 s aim, and lower again at the costs earlier phases' hand-ticked allotments actually landed (most came in under their figure; t4 itself is ≈ 3.4 s
  at measured prices).
- **Every gate-time figure is a two-run mean, the 240 s project ceiling included**: a single 240.5 s run of a 239 s mean is noise, not a breach of the
  ceiling, and no task treats it as one. `/agent/verify.sh` does not enforce 240 s (its GUT step's timeout is 1800 s); the ceiling is the project rule in
  `tests/README.md`.
- **t15** (the §42 replay) has **no fixed allotment**: its budget is **237 s minus the suite's two-run mean when it starts** — expected ≈ 1.7 s (t1 4 s,
  t2–t14 at their counted allotments), ≈ 3.7 s if t1 reaches its 6 s aim, more if tasks land under allotment. Its full form is estimated at 2.8–5.8 s and
  fallback B at ≈ 2.4–5.1 s (§2.16), so at the expected room **the most likely outcome is `Result: ESCALATE` with its measured figures** (owner choice 1:
  keep 237 s rather than let t15 take the suite to 239 s); fallback B fits when t1 frees ≥ ≈ 4.7 s or the tasks land ≥ 0.7 s under allotment, at the low
  end of the per-ship-tick estimate (a fighter tick measures 33–46 µs against the estimate's 100 µs floor, so the prototype may well come in lower). Its own plan
  stage (it is `large`) **measures before it commits**: a 300-tick prototype of the comms-on run gives the per-ship-tick cost, the file is projected from
  §2.16's tick counts, and it builds the largest form that fits (§2.16). 237 s, not 239 s, because the next phases start from what this one leaves.
- Rule-4 proofs for t1, both mandatory and recorded in `tests/README.md` and `DECISIONS.md`: (a) every printed figure byte-identical on a `git archive HEAD`
  copy vs the changed tree (lines that already differ between two HEAD runs judged against their bounds); (b) a throw-away differential run with A/A identical,
  A/B 0 mismatches and a negative control that shows mismatches, idle delta pinned with `--fixed-fps`, hashing every field the change could touch. Throw-away
  scripts and copies live in `/tmp`, never in `/workspaces`.

t1 reports before / after GUT `Time` (two-run means), the slowest-15 list and the measured saving of each lever, in `tests/README.md` → *Gate time*.

### 2.16 The §42 acceptance replay

`tests/integration/test_emergent_strike_group.gd`. "Without bespoke level scripts" means no code moves an enemy or spawns one at a time; the **player** is scripted.
The replay runs **twice on the same `encounter_seed`**: once as shipped (comms on) and once with `EncounterDirector.comms_enabled = false` (the control: no
channel, so no sensor, no post, no reaction, no regroup, no reinforcement). Every message-driven step asserts both the comms-on behaviour **and** that the
control did something different, so the test cannot pass on behaviour the enemies already have (a two-fighter squad already flies LEAD + FLANK; the bomber
already leads its line on a moving player).

- **World:** an Open Space harness world with an `EncounterDirector` (the Phase 13 `_world()` shape, `manual_tick`), no hazards; the player (bare
  `CharacterBody2D`) at the origin; `director.spawn_at(strike_group, anchor)` with the anchor 1400 px ahead of the player and a fixed `encounter_seed`;
  `comms.record = true`. Members hand-ticked, then `director.tick()`, at 1/60 s. `_expire_ordnance()` every 30 ticks; worlds freed with `free()`.
- **Player script** (the same reactive script in both runs; position integrated from the scripted velocity each tick; damage through real
  `HurtBox.received_damage` emits standing in for shots):
  - P1 hold still until `enc.engaged()` and ≥ 3 combat members within 900 px (fail after 8 s);
  - P2 boost: velocity H × 700 px/s for 1.5 s then H × 420 px/s for 1.0 s, H = the unit vector perpendicular (clockwise) to the player → anchor direction;
  - P3 turn back: velocity −H × 300 px/s until the Razor enters WINDUP or FEINT_WINDUP (fail after 6 s; the turn-back must last until the Razor commits,
    because its reaction needs a player moving ≥ 60 px/s against the boost direction); **from P3's end until P4 starts the player holds still (velocity
    zero)** — the script t4's calibration measured (row 15: turn back 4 s or 6 s, then hold; 6 s is P3's maximum), so `REACTION_HOLD` covers this wait; a
    player still flying at 300 px/s, the fighters' own top speed, could keep them from ever reaching a station;
  - **P4 waits for the flank latches** (so the P5 collapse can never pre-empt them): it starts only once P3 has ended **and** the fighter squad LEAD's first
    non-breach RUN_IN latch after the P2 `PLAYER_BOOSTING` read has happened (A3) **and**, for the first `TARGET_MARKED` granted to at least one fighter
    before that moment, every claimant's first non-breach latch after its grant (A7) — each capped at `REACTION_HOLD` (24.0 s, t4's figure) after its message;
    a cap reached fails A3 / A7 (logged), it never skips them. "Non-breach" = not made by `_begin_breach_pass()` (the t4 probe's `latch_was_breach`); breach
    latches in between are allowed and recorded. The fighter reaction survives a SEARCHING or REGROUPING interlude (t4 / t7), so a boost that drops the pair
    out of range for > `track_grace` 2.0 s does not cancel it. In the control the same wait applies to the LEAD's first non-breach latch after P2 (no claims
    exist there);
  - P4 wound a fighter (the player is already still): pick the live fighter **other than the support's current ward** that the support's `is_candidate()` accepts, nearest the
    support (the player shoots the one near the support; the current ward is excluded because wounding it switches nothing, and A9's control claim would
    then fail), and
    hit it three times for 40 % of its max health in total, 0.2 s apart (if none qualifies, hold up to 4 s, then fail). With the §2.3 trailing post
    this posts `ALLY_DAMAGED` 0.867 at the first hit (above the support's 0.75 threshold) and 0.60 at first hit + 0.5 s, which is the one the support answers;
  - P5 kill the support once its ward is that fighter and a repair has landed on it, or `damaged_ward_hold` 5.0 s after the 0.60 post (whichever first);
    in the control, which posts nothing, P5 comes at P4's first hit + 5.5 s (where the 0.60 post + the hold would end);
  - P6 end: the first carrier LAUNCH + 0.5 s (fail 12 s after P5); comms on, if the first claimed `TARGET_MARKED` was granted only after P4 started, the run
    continues past P6 until its claimants' first non-breach latches (capped at `REACTION_HOLD`). The control ends at P5 + 1.0 s, **and never before** the
    LEAD's first non-breach latch after the control's first sniper LOCK (capped at `REACTION_HOLD`), so A7 always has a control latch to compare.
- **Assertions** (windows measured by t15 and stated with a tolerance; never exact ticks):

| # | Step (§42) | Comms on | Control (same seed) |
|---|---|---|---|
| A1 | player boosts away | `PLAYER_BOOSTING` posted ≤ 2 ticks after P2 | — (no channel) |
| A2 | swarm predicts the new path | every swarm APPROACH tick in the 3.0 s window has `approach_aim == predicted_position(0.6)`; ≥ 1 drone reacted | `approach_aim == target.position` on every APPROACH tick in the same window |
| A3 | fighters turn for a flank | **at the squad LEAD's first non-breach RUN_IN latch after the message** (measured 10–12.5 s later, up to ≈ 21 s; breach latches before it allowed): `pass_kind` = the flank opposite its mate, `_lead == REACTION_LEAD` (1.2 s), and that latch spent the reaction (`reactions_flown` +1); between the read and that latch no `_derive_pass()` produced a FRONTAL kind (a breach pass is not a derivation) | the LEAD's first non-breach RUN_IN latch after P2 flies FRONTAL with `_lead == LEAD_MAX` (0.8 s) |
| A4 | bomber mines the retreat route | if the bomber is in APPROACH at the message: `ordnance_kind == MINE` the next tick | its kind unchanged at that tick |
| A5 | corvette predicted salvo | next salvo kind DUMB, TELEGRAPH ≤ 1.0 s after the message (cone permitting) | the next TELEGRAPH later, kind = its seeded roll |
| A6 | sniper disappears off-screen | context, both runs: the sniper relocates beyond 1200 px of the player at least once | same |
| A7 | sniper marks → flank | the first `TARGET_MARKED` granted to a fighter is granted to ≤ 2 fighters, on opposite sides; **at each claimant's first non-breach RUN_IN latch after the grant** it flies the flank on its granted side (a squad FLANK: its role flank) with `_lead == REACTION_LEAD` (even if the mark expired before it) | no claims; the LEAD's first non-breach RUN_IN latch after the control's first LOCK flies FRONTAL with `LEAD_MAX` |
| A8 | Razor from the blind side | its first attack after P3 starts with its stop point within ±60° of −v̂ | its first attack after P3 starts outside that sector |
| A9 | support repairs the wounded fighter | an `ALLY_DAMAGED` with value ≤ 0.75 from that fighter is posted (the trailing post, ≈ P4 + 0.5 s); ward == the wounded fighter the tick after it is read; the ward is still that fighter until a repair lands; its health rises before the 5.0 s hold ends | ward ≠ that fighter for ≥ 2.0 s after P4 |
| A10 | player kills support → collapse | `ALLY_DESTROYED` and `FORMATION_BROKEN` within 1 tick; **every non-bespoke survivor whose lifecycle at the break was NOTICING, VISIBLE, FAR or REENGAGE** is REGROUPING the next tick, and there are **≥ 3** of them on the pinned seed; a survivor that was IDLE, RETURNING, SEARCHING or LEASHED keeps its lifecycle (`regroup()` is a no-op there); `engaged()` true throughout | no member ever REGROUPING |
| A11 | carrier arrives and launches | `request_reinforcement` SPAWNED in the same director tick; carrier in the same encounter and `comms`, 1200–1600 px away, SCREEN on its first tick, distance to the player falling; port doors not open before 3.0 s (the summoning `FORMATION_BROKEN` is not read by the joiner, §2.2) and port LAUNCH at 3.8 s ± 1 tick after spawn; the launched children are members with the parent's `comms` | no carrier exists 1.0 s after P5 |

- **The event log is kept in memory, not printed:** `comms.log`, `phase_changed`, `door_changed` and the fighter latches (`pass_kind`, `_lead`,
  `latch_was_breach`, tick) are recorded per run; each run prints **one** summary `gut.p` line (seed, ticks, posts and reactions per type, latch kinds, first
  launch tick). **At most one dump per run:** the first failing assertion of a run (a helper wraps each assertion and remembers that the run has dumped) prints **at
  most 200 log lines: the 100 before and the 100 after the failing step's tick** (plus that summary line); later failures of the same run print one line
  each. **A per-tick check is one assertion**, not one per tick: A2 ("every swarm APPROACH tick in the window") and A3's "no FRONTAL derivation between read
  and latch" each loop over the recorded ticks and assert once, reporting the first failing tick and the count of failing ticks. Never the whole log: two runs of ≈ 20–25 s × 10+ ships can log thousands of lines, and the gate output
  (≈ 457 KB of the 1 MiB `maxBuffer`) has ≈ 540 KB of headroom, so an uncapped dump could kill the gate and hide the failure. Only under
  `OS.is_stdout_verbose()` (never in the gate) is the full log printed. A passing run grows the gate output by two lines.
- **The pinned seed must show every difference.** If the measured run's control coincides on a step (A4, A5, A8 depend on where the ships happen to be), t15
  chooses another `encounter_seed` and records it with the reason; the t4–t8 rows prove each reaction over several geometries, so this is not seed-shopping
  for a weaker claim. A step that does not happen in the comms-on run is investigated (a §8 number may be tuned inside its stated range, logged in DECISIONS);
  it is never deleted or its window widened past the stated tolerance.
- **Cost (budget = 237 s minus the suite's two-run mean at t15's start, expected ≈ 1.7 s; §2.15), measured before the file is built.** P4 now waits for the A3 latch, which the round-4 review measured 10–12.5 s after the boost
  (P3 runs inside that wait), so the runs are longer than in revision 4. Comms on: P1 ≈ 3 s + P2 to the A3 latch ≈ 12.5 s + P4→P5 ≈ 3–5 s (0.5 s to the
  0.60 post, ≈ 1.3 s to beam range, a 1.5 s repair) + P5→P6 4.3 s ≈ 23–25 s ≈ 1 380–1 500 ticks × ≈ 10.5 ships ≈ 14 500–15 750 ship-ticks (the carrier and
  its first children included); worst case at the `REACTION_HOLD` cap ≈ 3 + 24 + 5 + 4.3 ≈ 36 s. Control: P1 3 s + 12.5 s + 5.5 s (P5 at P4 + 5.5 s) + 1.0 s
  ≈ 22 s ≈ 1 320 ticks × 10 ≈ 13 200. **≈ 27 700–29 000 ship-ticks in all.** Per ship-tick: a fighter tick in `test_fighter_squad.gd` costs ≈ 46 µs all-in
  (39 s over 837 489 hand-ticked fighter ticks), the other families' brains are of the same order, and the director, encounters and channel add a per-tick
  constant; **estimate 0.1–0.2 ms per ship-tick ⇒ 2.8–5.8 s for the full form, ≈ 2.5–5.3 s for fallback A and ≈ 2.4–5.1 s for fallback B.** Against the expected
  ≈ 1.7 s of room (≈ 3.7 s if t1 reaches its 6 s aim), **`Result: ESCALATE` is the most likely outcome and fallback B the next** (the owner summary says so);
  fallback B needs ≥ ≈ 2.4 s of room and the low end of the estimate, the full form t1 near its 6 s aim, tasks landing under their allotments and the low end. The round-5 review's fighter measurement (33–75 µs per fighter tick) leaves room for
  the low end; only the prototype decides. The Phase 13 `_fight()` figure (0.38 ms: 1.2 s for 900 ticks of 3–4 ships) amortises
  world construction over only 900 ticks and is an upper bound. Both runs are computed once in `before_all()` (README rule 2) and every test asserts on the
  shared logs.
- **Measure first, then size (t15's own plan stage):** a throw-away 300-tick prototype of the comms-on run (in `/tmp`, a copy of the tree) gives the measured
  ms per ship-tick; the file is projected from the counts above (with the A3-latch wait taken from the prototype's own boost if it reaches it, else 12.5 s);
  t15 builds the largest of these that keeps the suite's two-run mean ≤ 237 s (its budget; the 1.5× rule does not apply to it), and records the choice and the figures in
  DECISIONS and `tests/README.md`:
  - **Full:** both runs as specified.
  - **Fallback A** (≈ −2 400 ship-ticks): the control ends at P4 + 2.5 s; A9's control claim stays; the A10 / A11 control claims rest on the t7 / t10 rows,
    which assert them against their own comms-null controls.
  - **Fallback B** (≈ −3 300 ship-ticks): the control ends 1.0 s after the later of the Razor's first attack after P3 (A8) and the A3 / A7 control latches
    (in practice ≈ P4 + 1.0 s, since P4 already waits for the A3 latch); the A9–A11 control claims rest on the t8 / t7 / t10 rows. Every comms-on assertion
    A1–A11 is kept in every form.
  - If even fallback B cannot fit, t15 ends `Result: ESCALATE` with the measured figures (owner choice 1); nothing is cut silently.

### 2.17 Assault

The channel, profiles, idle tier, regroup and reinforcements are mode-neutral classes that Assault never receives: `WaveManager` hands out no `comms`,
`AnchorIdle` is never built in Assault, and the director is inert there (`test_open_space_no_camera_despawn.gd`). Guard rows: t2 (an Assault wave spawn has
`comms == null`), t3 (a posting phase entry in Assault posts nothing), t14 (an Assault spawn never skips a think). Level-1 gates are unedited.

### 2.18 Not built / deferred

| Item | Decision |
|---|---|
| General per-encounter attack tokens (H1) | **Ph16** (a difficulty lever). This phase has claim slots on `TARGET_MARKED` only |
| A third Gatling's REAR rule (H2) | not built: no definition places three Gatlings in a squad |
| Morale / infectious panic (F4) | **Ph16** candidate; the collapse is the 2.5 s regroup |
| Squad use of cover, enemy hulls blocking LOS (H3, part of H6) | **Ph19** |
| Defense-site encounters, squad beams, re-pairing lone Twin-Laser drones (H5) | **Ph17 / Ph18** |
| Razor "inspect nearby debris" (R10, IDEAS §18.5) | **not built, deferred to Ph19** (hazards, LOS and wrecks for the heavy ships). It needs an idle wreck / debris query, and the Razor's idle leg roll is pinned by hub rows (`test_sector_hub_patrol.gd` unedited), so a new leg would move every seeded hub Razor. The Razor's other idle legs (accelerate, brake, reverse) are done (Ph2). |
| "Slow orbit around a station" as a ring round an actual structure (derelict site, `EncounterObjective`) | **deferred to Ph17**. Delivered this phase as RING (13 families orbit an anchor point) and ESCORT round the Carrier (a mobile station); no current encounter anchors on a structure, and moving a hub anchor would move the pinned hub draws. |
| `Hazards` rule-4 pre-filter (`2-research.md` C3) | **deferred** (Ph17 cleanup candidate): worth < 2 s of suite time (review measurement) and not needed for "idle cheaper than combat", which the think tier delivers; its real value is hub CPU (≈ 130 µs of a ≈ 200 µs mover tick with 21 hazards) |
| Dormancy of far ambient groups (H7) | owner choice 3, default not built; the think tier is the cost answer |
| Dreadnought `engaged()` proximity rule (H9); boost-away leash drag (H10) | unchanged; `PLAYER_BOOSTING` never re-anchors |
| Reactions for Gatling, Twin-Laser, Tender, Hacker (as receiver), Ram, Heavy Gunship (as receiver), Fortress, Dreadnought, turrets | none this phase; Hacker, Gunship and Carrier post only |
| `ALLY_DESTROYED` "avoid where an ally died" (F1) | not built; the message feeds the linchpin rule and the log |
| Barks, audio, HUD tells | Ph17; tells are motion and `StateLight` only |
| Assault channels / wave-group messages | Ph15 |
| Real docking of hangar children (freed and relaunched) | not built (owner choice 5) |

## 3. Build sequence

Shared files make the order matter (review finding 10): the comms branch and the idle branch edit the same brains, `enemy_brain.gd`, `EncounterDirector` and the
catalog, so the edges below put every pair of tasks that edit one file in a fixed order.

1. **t1** gate room (§2.15). Everything depends on it.
2. **t2** channel, brain helpers, `Encounter` flush, director hand-out and `comms_enabled` (§2.2) — after t1.
3. **t3** sensors and brain-side posts (§2.3) — after t2.
4. **t4** fighter (§2.4), **t5** swarm / razor / sniper (§2.5), **t6** bomber / mine layer / corvette (§2.6), **t7** regroup (§2.7), **t8** support / carrier
   (§2.8) — each after t3; they edit disjoint brain files and test files. **t7 also runs after t4** (revision 5): its "a regrouping fighter keeps its stored
   reaction" row needs t4's reaction slot.
5. **t9** the eight definitions (§2.9) — after t3. **t10** reinforcement, `EncounterDefinition` fields, `strike_group.reinforcement` (§2.10) — after t9, t7
   (t7 edits `encounter.gd`, as t10 does) and **t8** (t8's carrier `FORMATION_BROKEN` reaction is what t10's "not summoned early" row proves the joiner
   ignores; whichever landed second would otherwise go red).
6. **t11** `IdleProfile` (§2.11) — after t1 (a new file only). **t12** solo families (§2.12) — after t11, t5 and t6 (the sniper, bomber, mine layer and corvette
   brains and configs; the ram and gunship brains were touched in t3). **t13** formation / escort / dock (§2.12, §2.13) — after t12, t4, t8 and t10 (fighter,
   support, carrier and `EncounterDirector._adopt()` edits). **t14** idle tier (§2.14) — after t13 (`enemy_brain.gd`, catalog and director edits).
7. **t15** the §42 replay (§2.16) — after t14 (and so after every reaction, the reinforcement and the idle changes, which cannot move it afterwards).
8. **t16** phase close: docs, dossier, DECISIONS *as built* — after t15.

## 4. Test plan

The rows live under each design section (§2.2–§2.16) so each task sees its own. New files: `tests/unit/test_squad_comms.gd`, `tests/unit/test_idle_profile.gd`,
`tests/integration/test_squad_comms_routing.gd`, `test_squad_comms_sensing.gd`, `test_fighter_reactions.gd`, `test_ordnance_reactions.gd`,
`test_encounter_reinforcement.gd`, `test_idle_escort.gd`, `test_idle_tier.gd`, `test_emergent_strike_group.gd`; appended rows in `test_swarm_drone.gd`,
`test_razor_drone.gd`, `test_sniper.gd`, `test_support_ship.gd`, `test_carrier_hangars.gd`, `test_anchor_idle.gd`, `test_encounter_lifecycle_brains.gd`,
`test_encounter_dynamic.gd` and the migrated families' files. Every reaction row has a behavioural comms-null control and every reacting family a differential
(null vs quiet channel) row; the handover rows have a negative control; boundaries are named per row. The integrity gates (`test_signal_emit_arity.gd`,
`test_enemy_mover_single_writer.gd`, `test_config_instance_isolation.gd`, `test_suite_integrity.gd`, `test_project_load_integrity.gd`) cover every new file.

## 5. Risks

1. **Reactions change measured Phase 13 fights** (leash rows assert `farthest < leash`; sweeps). Reactions are bounded and one-pass; rows are investigated,
   never widened; t3–t8 each run `test_encounter_dynamic.gd` and `test_encounter_cleanup.gd` before finishing.
2. **Dithering on boost taps.** Edge + 0.5 s end hold + 3 s per-receiver cooldown.
3. **The acceptance replay is brittle or slow.** Reactive player script, windows with tolerances, a pinned seed that must show each difference, one shared
   replay per run, a budget of the room left under 237 s (expected ≈ 1.7 s) measured first with fallbacks A / B; t15 is `large` (own plan and review).
4. **The idle tier hides a perception edge.** Band ≥ 1.5 × perceive with a 1000 px/s closing allowance; a notice-tick row (≤ control + 1).
5. **Profiles move seeded runs.** Own profile rng; built after existing draws; RING = today's code.
6. **Gate time.** t1 first (≥ 4 s, aim 6 s, from measured hot paths, rule 4; under 2 s it ends ESCALATE). Allotments counted run by run at measured
   tick costs (t2–t14 11.0 s, t4 3.5 s of it, re-priced for the round-6 `T_MOVE` player script); a task escalates only past a 239 s two-run mean or 1.5× its allotment not covered by t1's surplus above 4 s.
   Every figure, the 240 s ceiling included, is a two-run mean. t15 gets the room left under 237 s (expected ≈ 1.7 s), measures itself first and most
   likely ESCALATEs with the figures or ships fallback B (owner choice 1).
7. **A rule-4 speed-up that is not bit-identical.** The two README rule-4 proofs (printed figures, differential run with a negative control) are mandatory; a memo keyed on anything but the mate's own inputs is forbidden.
8. **Budget creep from reinforcements.** Once per encounter, allowance 16, refusal rows.
9. **Nothing is play-tested**: whether a pincer reads as "because the sniper marked me", whether idle looks alive, whether the collapse is visible.
10. **A fighter reaction is flown late.** By design it is flown on the next non-breach attack run: measured 10–12.5 s after a §42-style boost, ≈ 21 s in
   2 of 12 runs, ≈ 7–10 s for a player holding still; it survives a SEARCHING or REGROUPING interlude and is capped by `REACTION_HOLD` 24 s. So the pincer
   can read as unrelated to the boost that caused it. Not play-tested; the delay is the fighter's own pass cycle, not a reaction timer. Lever if play-testing
   finds it unreadable: a later phase lets a reaction cut REPOSITION's hold short (not built here: it would change the pass ladder every Phase 3 row pins).
11. **The reaction lead moves the fighter's station.** `REACTION_LEAD` 1.2 s against a 700 px/s boost puts the anchor ≈ 840 px ahead; the station may be
   harder to reach before REPOSITION's deadline, so more breach passes are possible. The breach pass never spends the slot (the reaction is flown on the
   next run); `REACTION_LEAD` is a §8 number tunable in 1.0–1.4 s.
12. **Two different squads can still share a lane.** Strangers never give way (Phase 3); the outer lane only separates a solo's reaction flank from a
   squad flank. Two squads in one encounter (the strike group's pair plus the reinforcement carrier's fighter pair) can pincer onto one side, as they
   could already without messages. Recorded for Ph16 (attack tokens).

## 6. Out of scope

Everything in §2.18; Assault behaviour (Ph15); difficulty tiers over these numbers (Ph16); the §43 audit (Ph17); heavy-hull LOS / wreck work (Ph19); new art.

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
| R9 | the nine idle patterns | asymmetric loop, figure-eight, braking bursts (t11, t12); formation drift, escort circling, docking / undocking (t13); slow orbit: RING (existing) and the escort ring round the Carrier (t13), a ring round a structure deferred (§2.18); turret scanning and Razor reversal: done (Ph2, Ph8–Ph12) |
| R10 | Razor signature, natural handover | reversing / braking / boosting legs done (Ph2); "inspect debris" deferred to Ph19 (§2.18); handover rows t12, t13 |
| R12 / R13 | idle cheaper than combat | t14 (think tier, counted) |
| R14 | §19 four patterns with their role sentences | done as data (Ph13 t8); role sentences t4–t6 |
| R15 | the seven §37 combinations as encounters | t9 (+ t8 support link, t4 / t5 rationale reactions) |
| R16 | the §42 chain without level scripts | t3–t10, proven by t15 against a no-message control |
| R17 | spawning around compositions | done (Ph13); t9 appends |
| R18 | §40 behaviour rows | done (Ph2 / Ph3 / Ph5); encounter counterparts t7, t8 |
| R19 | tests: routing, handover, idle cost, scripted-free reproduction | t2, t12 / t13, t14, t15 |
| R20 | dynamic formation after a loss | `SquadController` (done) + t7 regroup |
| R21 | §43 questions (boost away, combinations, destroying it changes the encounter) | t4–t8; the audit itself Ph17 |
| H1 | cross-family arbitration | claim slots t2 / t4; full tokens Ph16 |
| H2 | REAR Gatling rule | not built (§2.18) |
| H3 | squad cover | Ph19 |
| H4 | squad minefield use, Mine Layer compositions | t6 (re-plan on boost; sniper ambush) |
| H5 | defense sites, beams, re-pairing | Ph17 / Ph18 |
| H6 | Hacker mark-and-flank | t3 (Hacker posts `TARGET_MARKED`), t4 (fighters answer any marker) |
| H7 | dormancy | owner choice 3 (not built) |
| H8 | damage reactions beyond `notify_damaged` | t3, t8 |
| H9 / H10 | Dreadnought engaged rule; boost-away leash drag | unchanged |
| S17 | gate time | t1 |

## 8. Numbers

All *(judgement)* unless noted; starting values, none play-tested.

| Number | Value | Basis |
|---|---|---|
| Delivery latency | 1 tick (claim results too: resolved at `flush()`, required before preferred) | determinism |
| `BOOST_START_FACTOR` / `BOOST_END_HOLD` / `DEFAULT_CRUISE` | 1.15 × cruise / 0.5 s / 420 px/s | boost exit 700, `max_speed` 420 (measured config) |
| `REACT_COOLDOWN` | 3.0 s | ≥ one fighter pass |
| TTLs | §2.2 table | lock 0.5 s + relocate window |
| `TARGET_MARKED` claims | 2 | §18 "two fighters" |
| `MARK_RESPONSE_RANGE` | 1800 px | inside the sniper ambush geometry |
| `DAMAGE_COALESCE` | 0.5 s, leading + trailing post | Gatling stream ≈ 10 hits / s; the trailing post keeps the latest, lowest value |
| `REACTION_HOLD` (fighter safety bound, from the last landed write, unspent only) | 24.0 s | measured (round-4 review, §42 player script, 12 runs): boost → next non-breach latch 10.15–12.5 s, max 20.9 s; + 2 s, rounded up. The ladder has no closed-form bound (RUN_IN ≤ 4.0 + EXTEND ≤ 1.5 + TURN ≤ 3.5 + peel ≤ 2.5 + REPOSITION path + ≤ 3.0 + unsettled hold ≤ 7.0 = 21.5 s + path, plus a SEARCHING interlude); t4 calibrates on a director-spawned pair (24 runs from `/tmp`: 4 boost times × 3 layouts × turn-back 4 / 6 s) and sets `max(24.0, ceil(max + 2 s))`, never lower; tests reach it through the `reaction_hold` seam |
| `REACTION_LEAD` | 1.2 s, unclamped | above the clamp's `LEAD_MAX` 0.8 that every comms-off latch uses (measured 48 / 48); tunable 1.0–1.4 s *(judgement)* |
| `T_MOVE` (t4 / t7 hand-ticked test player, not a game value) | 200 px/s across the heading for 6.0 s, then still | measured (round-6 review, 9 layouts × 45 s): a constant 200 px/s player makes every squad-LEAD latch and 29 / 30 solo latches a breach, and a solo never loiters; with 6 s then still: counting latches from ≈ 20 s, ≈ 10 s apart, a solo loiter at ≈ 30 s |
| Solo reaction-flank lane | `pass_offset + 2 × flank_lane_gap` = 360 px | the index-0 REAR lane; ≥ 100 px from a squad flank's 160 / 260 px lane > 2 hull radii 57.2 px |
| `damaged_ward_hold` (support config) | 5.0 s | ≈ 2.7 s to reach beam range from 600 px and land one 1.5 s repair, with margin for a moving ward |
| `BREAK_LOSS_FRACTION` / linchpins | 0.5 / `[&"support"]` | F5 |
| `REGROUP_SECONDS` | 2.5 s | visible collapse without leaving the fight |
| `SWARM_BOOST_LEAD` / `BOOST_REACT_SECONDS` | 0.6 s / 3.0 s | IDEAS §5.1 lookahead 0.4–0.8 s |
| `RAZOR_BLIND_WINDOW` / rear sector / min speed | 4.0 s / ±60° about −v̂ / 60 px/s | one orbit leg; `SpawnPlacement.AHEAD_MIN_SPEED` |
| `CORVETTE_FOLLOW_DELAY` | 1.0 s | salvo gap × 3 |
| `boost_salvo_cooldown` | 1.0 s | corvette config |
| `DAMAGED_WARD_FRACTION` | 0.75 | a visible wound; a 3-hit stream on a fighter crosses it |
| `supported_launch_scale` / `supported_cap_bonus` | 0.6 / +1 | launch period 9 s → 5.4 s |
| `reinforcement_allowance` / window / retry | 16 threat / 30 s / 5 s | Carrier threat 16; Ph13 `RETRY_SECONDS` |
| Reinforcement placement | OUTSIDE_VIEW 1300 px, spread 120°, ≤ 1600 px | ≥ 1200 view floor; ≤ 1600 so SCREEN's 900 px leash reaches the 775 px band |
| Reinforcement timing | first launch 3.8 s, starboard 7.8 s, in band ≤ 10.2 s | `carrier_config.tres` (measured config) |
| New definition weights | 0.5 each; `strike_group` 0.25 | owner choice 4 |
| `IDLE_THINK_TICKS` / band / closing speed | 6 / max(1.5 × perceive, 1400 px) / 1000 px/s | F6; 1400 > view floor 1200 |
| LOOP aspect / rate variation | 1.4–2.0 / ± 25 % | F7 |
| Profile path speed / SURGE | `idle_speed × radius` (× 1.25 following) / min(1.6 × travel, cap) | the family's own ring speed |
| BURSTS PERCH hold / ENGINE_TEST hold / SURGE time | 2–4 s / 0.4–0.8 s / 0.4 s | Razor legs (Ph2) |
| `escort_radius` / dock every / dock hold | 220 px / 3–5 laps / 2–4 s | carrier hull 192–320 px |
| Gate | baseline 228.3 s; t2–t14 +11.0 s (t4 3.5, t7 0.8: counted runs at 20 / 40 / 60 µs per fighter tick under the `T_MOVE` 6.0 s player script); t1 ≥ 4 s (aim 6), ESCALATE under 2 s; per-task line 239 s or 1.5× allotment net of t1's surplus pool; t15 = the room under 237 s; every figure a two-run mean | §2.15 (measured lever costs, round-2 review; fighter tick costs, round-5 review; noise ±1.4 s two-run, round-3 review) |
| §42 replay cost | ≈ 2.8–5.8 s full form, ≈ 2.5–5.3 s fallback A, ≈ 2.4–5.1 s fallback B, against an expected ≈ 1.7 s of room (≈ 3.7 s at t1's aim): ESCALATE most likely, else fallback B; measured first by t15 | 0.1–0.2 ms / ship-tick × ≈ 27 700–29 000 ship-ticks (P4 waits for the A3 latch); upper bound 0.38 ms (Ph13 `_fight()`) |

## 9. Response to review round 1

(Kept as written in revision 2. Rows 1 and 13 are superseded by §10 rows 1 and 8.)

| # | Finding | What changed |
|---|---|---|
| 1 | gate room rests on a < 2 s lever; sums wrong; t15 optimistic | The `Hazards` pre-filter is dropped from this phase (§2.18) on the review's measurement. A fresh measured baseline (228.263 s, per-file list); an instrumented profile of the largest file names the lever (the fighters' give-way ≈ 1/3 of their brain tick, `_squad()` / `_mates()` lookups, REPOSITION), so t1 is rule 4 on those with a ≥ 8 s target, the probes as second lever, and an ESCALATE fallback; GUT's repaint pause was measured and rejected (−1.76 s, 8 failures) (§2.15). Allotments re-summed (15.9 s, itemised). t15's 8.0 s derived from the Ph13 per-ship-tick cost and a phase-by-phase tick count, with a fallback. Measurement scripts run from `/tmp` (For every task). |
| 2 | §42 replay passes without messages | The replay runs twice on one seed, comms on and `comms_enabled = false`; every message-driven step asserts a behavioural difference against the control (table A1–A11), with the reasons the old steps did not separate (LEAD + FLANK already, bomber already leads). Each reaction row in t4–t8 has its own control too. |
| 3 | the reinforcement carrier never arrives | It spawns `start_engaged` with `patrol_anchor` at its own spawn point, 1200–1600 px from the player, so it is in SCREEN on its first tick, closes to the 600–950 px band (always reachable within its 900 px leash) and launches at 3.8 s / 7.8 s; t10 asserts arrival and launch timing, t15 asserts it again (§2.10). |
| 4 | the support never switches to the fighter | `ALLY_DAMAGED` (≤ 0.75 health) from a legal candidate switches the ward directly, bypassing the hold and the 1.3× margin; t8 tests it with the strike group's real `score_value`s (bomber 80 vs fighter 25) and asserts the margin would have refused (§2.8). |
| 5 | Razor reads a facing nobody sets | "Turned back" and the blind side are read from the player's velocity (and the boost direction), never from facing (§2.5). |
| 6 | swarm lead in the wrong phase | The lead applies in APPROACH (corkscrew centred on the predicted point, `approach_aim` exposed); rows assert the offset against a control (§2.5). |
| 7 | mine layer contradicts its planner | Now a "re-plan now" (REPOSITION → APPROACH, unfreeze a FENCE plan made for a standing player); the planner's own LEAD form does the rest (§2.6). |
| 8 | handover rows cannot fail; wrong bound | Bound fixed to `max(acceleration, braking)`; new rows that can fail (profile never ticked after NOTICING, first combat request equals the control, no boost), plus a snapping negative control (§2.12). |
| 9 | REGROUPING under-specified | REGROUPING suppresses perceive, ends by its own clock into REENGAGE, sits in `_ENGAGED_LIFECYCLES` only; `force_notice` / `notify_damaged` no-ops; rows for each (§2.7). |
| 10 | shared files without dependencies | §3 orders every pair of tasks that edit one file: t10 after t7; t12 after t5, t6; t13 after t4, t8, t10; t14 after t13. |
| 11 | t9 uses a field t10 adds | t10 owns `EncounterDefinition.reinforcement` and wires `strike_group.reinforcement`; t9 builds the definition without it (§2.9, §2.10). |
| 12 | t15 lacks §2.2 | t15's sections include 2.2 (and 2.17). |
| 13 | 64-seed frequency row | 10 000 rolls from one seed, each frequency within ±0.01 of its share, §19 four ≥ 0.60 (§2.9). |
| 14 | "same notice tick ± 0" | "no later than the control + 1 tick"; the tier's effect on hub motion is stated and the Ph13 hub files it must keep green are named (§2.14). |
| 15 | two idle items dropped silently | Razor "inspect debris" → Ph19 and a ring round a real structure → Ph17, both in §2.18 with reasons; coverage rows R9 / R10 corrected. |
| 16 | boost sensor cannot read cruise; idle cruise undefined | The director reads the player node's `cruise_speed()` once per tick and passes it to `Encounter.tick()` (§2.3); the profile's speeds are the family's own `idle_speed × radius` under the cap the RING line passes today, so a SURGE is never clipped (§2.11). |
| 17 | two fighters sent down one lane | Squad members keep their role side; a LEAD only turns FRONTAL into the flank opposite its mate; a separation row with comms on (§2.4). |

## 10. Response to review round 2 and the owner's send-back

(Kept as written in revision 3. Row 6 is superseded by §11 row 1.)

The owner returned revision 2 with CHANGES_REQUESTED and no further text; this revision answers the round-2 review's eight findings, which are the open
points on record. Nothing else in the design changed.

| # | Finding | What changed |
|---|---|---|
| 1 | t1's levers are worth ≈ 4 s, not ≥ 8 s, and its projection rule would stop the phase at task one | §2.15 rewritten on the review's doubling measurements (mate tracks 2.3 s, `_mates()` 1.8 s, `_squad()` 0.6 s, own track 0.7 s, `_derive_pass()` 3.0 s but once per tick, so no memo): t1 targets **≥ 4 s, aim 6 s**, adds the `_closest_on_horizon()` pruning and the probe-tick lever, and has **no up-front projection escalation**. Every task follows only the per-task rule (237 s two-run mean, 1.5× allotment). t2–t14 total 7.9 s and land under the line even if t1 frees nothing. t15's allotment drops from 8.0 to **4.5 s** on a per-ship-tick estimate of 0.1–0.2 ms (a fighter tick costs ≈ 46 µs all-in; the Ph13 0.38 ms is an upper bound that amortises world construction), and t15 **measures a prototype before building**, choosing the full replay, fallback A or fallback B to fit, else ESCALATE with figures (owner choice 1 restated). For every task, §5 risk 6 and §8 updated. |
| 2 | the reinforcement Carrier reads the stale `FORMATION_BROKEN` and launches at ≈ 0.8 s | §2.2: the `EnemyBrain.comms` setter floors the read cursor at `comms.last_seq` (outbox included), so **a joiner reads no history**; t2 row 10 with a negative control. §2.8 and §2.10 state the consequence; t10 now **depends on t8**, lists §2.8, and has a "not summoned early" row (doors not open before 3.0 s; forcing the floor to 0 opens them on the first tick). A11 asserts it in the replay. |
| 3 | the §42 wound never posts a value ≤ 0.75 | §2.3: `ALLY_DAMAGED` is a **leading + trailing** post per member per 0.5 s window: a pending member posts its current (lower) fraction when the window closes, a repair above the last post cancels it; still ≤ 2 per second. t3 row: three 8 HP hits 0.2 s apart on a 60 HP fighter post 0.867 and then 0.60 at +0.5 s. §2.16 P4 / A9 cite the trailing post. |
| 4 | the direct switch reverts after `min_ward_seconds` before a repair | §2.8: a damage- or retreat-switched ward is **held** until one repair lands on it or `damaged_ward_hold` 5.0 s (new config field) passes; the ward dying ends it. t8 row with the support starting 600 px from the fighter (> `beam_range` 380), asserted at 2.5 s against a `damaged_ward_hold = 0` control that has returned to the bomber, repair before 5.0 s, boundary 4.99 / 5.0. P5 and A9 use the hold. |
| 5 | a trio's LEAD can share a lane with its own flank | §2.4: **a LEAD whose squad has both flanks manned never claims a mark and never changes side** (it keeps FRONTAL; only its lead time may change); with one flank dead it may take the opposite of the survivor. t4 row 1 split into a pair row (with a refused solo) and a trio row 1b with a pairwise separation check and the one-flank-dead case; row 12 trio boost. |
| 6 | a mid-pass reaction is cleared before use or expires | §2.4: a reaction is *pending* until an unlatched derivation latches with it (`_reaction_latched` at RUN_IN entry); `_complete_pass()` clears only a latched reaction; an unlatched one expires after `REACTION_HOLD` 4.0 s (ttl 1.5 s + one pass). t4 rows 10 (mid-RUN_IN arrival shapes the *next* pass, not the one after) and 11 (expiry boundary). |
| 7 | A10 over-claims | A10 asserts REGROUPING only for survivors that were NOTICING / VISIBLE / FAR / REENGAGE at the break, requires ≥ 3 of them on the pinned seed, and that IDLE / RETURNING / SEARCHING / LEASHED survivors keep their lifecycle. t7's row states its members are VISIBLE and adds a SEARCHING member that stays SEARCHING. |
| 8 | ±0.01 is ≈ 2.2 σ for `scout` | §2.9: per-id tolerance `5 × sqrt(p (1 − p) / n)` at n = 10 000 (±0.023 for `scout` … ±0.007 for `strike_group`), plus a boundary sub-row where a table 6 σ off fails. |

## 11. Response to review round 3 and the owner's second send-back

(Kept as written in revision 4. Row 1 is superseded by §12 row 1.)

The owner returned revision 3 with CHANGES_REQUESTED and no further text; this revision answers the round-3 review's eight findings, the open points on
record. Nothing else in the design changed, no task was added or removed, and no dependency edge changed.

| # | Finding | What changed |
|---|---|---|
| 1 | a fighter reaction (and a mark claim) expires before the RUN_IN it should shape; the replay checked the derived pass, not the flown one | §2.4 lifetime rewritten: a reaction stored in any combat phase is applied by every unlatched derivation (S stays at the reacting station every tick, no dithering) and is **spent at the RUN_IN latch it shaped** (`_pass_from_reaction`), which freezes that pass to EXTEND's end — equivalent to "kept until the pass completes" without a second slot; a message read during that pass shapes the next one. The 4.0 s expiry is replaced by a **16.0 s safety bound** from the read (measured ≈ 8.9 s; composed ladder in §8), which t4 re-measures (row 15) and may only raise. A granted claim is flown at the first latch after the grant even if the mark expired; `refresh()` extends only the claimable life. t4 rows 2, 10, 11 rewritten, rows 13–16 added, every "flies" asserted **at the latch**. §2.16 A3 / A7 assert the kind at the RUN_IN latch; the control runs at least until those latches (P6), in every fallback form. |
| 2 | t8 hold row checked at 2.5 s, inside the first-repair window | §2.8: the ward is asserted on **every tick from the switch until the first `repaired(fighter)`**, and at **2.2 s** (control back on the bomber at 2.03 s; first repair ≥ ≈ 2.53 s); the arithmetic note corrected with the measured 1.03–1.28 s to beam range. |
| 3 | `claim()` could hand a squad FLANK the side opposite its role | §2.2: a message with 2 claims has **two side slots**; `claim(msg, id, side, required)` — a squad FLANK and a pair LEAD claim **required** (role side / opposite the mate) and a mismatch is refused without taking a slot; a solo claims preferred. Two grants never share a side in any order (t2 row 4, all 3! orders). t4 row 1 runs pair-first and solo-first. |
| 4 | the breach pass would consume a pending reaction; a role change could leave a LEAD reaction on a FLANK | §2.4: `_begin_breach_pass()` sets `_pass_from_reaction = false`, so its latch does not spend the slot (row 13); `_kind_for()` re-checks the side rule (role, both flanks manned, mate's side) before applying a slot kind on every derivation and drops an illegal kind, keeping the lead (row 14, both a LEAD turned FLANK by `_reassign()` and a LEAD whose squad regains both flanks). |
| 5 | one-phase receivers act on a live backlog at phase entry | For every task: **receivers drain their inbox every tick and act only on what they read in their reacting phase**; the fighter (stores for its next pass) and the swarm / Razor windows (time windows) are the stated exceptions. Phase-entry backlog rows: sniper (t5), bomber, mine layer, corvette (t6), support and carrier (t8), each with a positive twin; fighter drain row 16 (t4); swarm drain row (t5). |
| 6 | P4 could wound the support's current ward | §2.16 P4 excludes the support's current ward. |
| 7 | with t1 freeing ≈ 0 s, t13 / t14 could stop on noise | Decided now, under owner choice 1 (summary, For every task, §2.15, §5, §8): if t1 frees under 2 s, the per-task line for t2–t14 is a **239 s** two-run mean (the 240 s ceiling is a project rule; the gate's GUT timeout is 1800 s), and t15 takes the whole shortfall through its fallbacks or ESCALATE. |
| 8 | the replay's event log could swell the gate output | §2.16: the log is kept in memory; one summary `gut.p` line per run; the full log only on a failing assertion or under `OS.is_stdout_verbose()`. |

## 12. Response to review round 4 and the owner's third send-back

(Kept as written in revision 5. Its allotment figures and row 4 are superseded by §13 rows 1 and 2.)

The owner returned revision 4 with CHANGES_REQUESTED and no further text; this revision answers the round-4 review's six findings, the open points on
record, plus one gap found while fixing them (row 7). §11 is kept as written; its row 1 is superseded by row 1 below. Task changes: t4's allotment 0.8 →
1.0 s (t2–t14 now 8.1 s), **t7 now depends on t4**, t16 lists §11 and §12; no task was added or removed.

| # | Finding | What changed |
|---|---|---|
| 1 | in the §42 boost the fighter reaction is cleared by `_enter_calm()` (SEARCHING, REGROUPING) or starved by breach passes; the 16 s bound and the 7–9 s figure are typical-case only; row 15 measured a holding player | §2.4: `_enter_calm()` no longer clears the slot; `_read_comms()` clears it only on a tick whose `anchor_idle.lifecycle()` is **IDLE, home-bound RETURNING or LEASHED**, so a **SEARCHING or REGROUPING interlude keeps it** (t4 row 17: search keeps, home clears; t7 row: regroup keeps — hence t7 → t4). `REACTION_HOLD` **24.0 s** from the review's §42-script measurement (max 20.9 s + 2 s; the ladder sum is corrected to 21.5 s + path + any search, so no closed form exists); row 15 now runs a **director-spawned pair with its dynamic tether against the §42 player script** (three long-tail runs in the suite, the full 12-run calibration from `/tmp`) and may only raise the bound. **"Next latch" means the first non-breach latch** everywhere (probe `latch_was_breach`). §2.16: **P4 waits for the A3 latch and the first claimed mark's claimant latches** (capped at `REACTION_HOLD`), so the P5 collapse can never pre-empt them; A3 / A7 assert at the first non-breach latch; the cost is re-estimated (≈ 27 700–29 000 ship-ticks, 2.8–5.8 s full form, fallbacks resized). Risk 10, the summary and §8 carry the measured 10–12.5 s (≈ 21 s tail). |
| 2 | `_reaction_lead = LEAD_MAX` equals the lead every comms-off latch already uses, so lead-only reactions are no-ops | New `REACTION_LEAD` **1.2 s, applied without the distance clamp** (§2.4, §8). Every lead assertion compares `_lead` at the latch (1.2 vs 0.8) and the station shift `(1.2 − 0.8) × player velocity` ± 2 px at the first derivation after the read, with the player kept moving; rows 1, 1b, 4, 6, 10, 12, 19 and A3 / A7 rewritten. Risk 11 (a farther station may raise breach passes; tunable 1.0–1.4 s). |
| 3 | solo-first claims put a solo and a squad FLANK_LEFT in one lane | §2.2: `claim()` queues a request; **`flush()` resolves required requests before preferred ones**, results read next tick through `claim_result()` (t2 row 4 rewritten, both one-flush and cross-flush orders). §2.4: **a solo's reaction flank (mark grant or bomber far side) flies the outer lane** `pass_offset + 2 × flank_lane_gap` = 360 px, ≥ 100 px from any squad flank lane (> 2 hull radii 57.2 px), which covers a squad that comes into range after the solo claimed. Row 1's late-squad case asserts the lane separation. Risk 12 records that two different squads can still share a lane (pre-existing stranger rule). |
| 4 | a reaction adopted while a solo loiters moves S, but the loiter launches from the old station | §2.4: while `_loiter_time >= 0`, `_derive_pass()` **ignores the slot entirely**, so S stays where the loiter holds and the loiter's run does not spend the slot; the next run flies the reaction. A drift check in `_tick_loiter()` was rejected (it would change comms-off loiters). Row 18. |
| 5 | "GUT ≤ 240 s after every task" vs a 239 s two-run mean | For every task, §2.15, §5 risk 6, §8: **every gate-time figure, the 240 s ceiling included, is a two-run mean.** |
| 6 | an uncapped failure dump can exceed the gate-output headroom; t16 omits §11 | §2.16: a failing assertion prints **at most the 200 log lines around the failing step's tick** plus the summary line; the full log only under verbose. t16's sections now include 11 and 12. |
| 7 | *(found in this revision)* in §42 the corvette's early salvo `BEGIN_ATTACK` follows the boost within ≈ 1 s, and "higher precedence replaces the slot" would wipe the boost's pincer kind | §2.4: reactions **merge field by field** (each writes only its own fields; an empty field always takes the write, a set one only from higher precedence; a landed write restarts the hold clock). Row 19: boost then corvette → pincer kept and held for the salvo. |

## 13. Response to review round 5 and the owner's fourth send-back

The owner returned revision 5 with CHANGES_REQUESTED and no further text; this revision answers the round-5 review's four findings, the open points on
record. §12 is kept as written. The design is unchanged apart from the loiter rule (row 2). Task changes: allotments t4 1.0 → **3.0 s** and t7 0.4 → **0.7 s**
(t2–t14 now **10.4 s**); t1 ends ESCALATE if it frees under 2 s; the per-task line for t2–t14 is a 239 s two-run mean, with t1's surplus above 4 s covering
over-allotment; t15 has no fixed allotment (the room under 237 s); t7 lists §2.4; t16 lists §13. No task was added or removed and no dependency changed.

| # | Finding | What changed |
|---|---|---|
| 1 | t4's 1.0 s allotment cannot hold its nineteen rows (measured ≈ 2–4 s), so by the 1.5× rule t4 escalates and stalls the chain; t7's new row overruns 0.4 s; the summary hides that t15 will most likely need its fallback | §2.4 now carries a **counted run list** priced at the review's measured tick costs (20 / 40 / 60 µs per fighter tick): six **shared comms-null controls** (C-pair, C-solo, C-trio, C-mark, C-breach, C-join) computed once in `before_all()`, test-posted messages from stub senders except row 1's real sniper and rows 15 / 17's director pair, every run stopped at its first evidence, a **`reaction_hold` test seam** so row 11 runs at 3.0 s, and **one** measured-interval run in the suite (the 24-run calibration stays in `/tmp`): ≈ 2.6 s of ticks + ≈ 0.45 s overhead → **t4 3.0 s**. §2.7 costs t7's rows → **0.7 s** and lists the term t7 needs. §2.15 re-totals t2–t14 at **10.4 s**: ≈ 234.7 s after t14 with t1's 4 s. The rules: t2–t14 escalate past a **239 s** two-run mean (a backstop; ≥ 2.3 s of margin at counted allotments once t1 frees ≥ 2 s) or at 1.5× allotment **net of t1's surplus pool above 4 s** (the review's alternative, logged per draw); **t1 under 2 s ends ESCALATE** (then t15 cannot fit at all, so the owner decides at the first task); **t15's budget is the room under 237 s**, expected ≈ 2.3 s, so **fallback B or ESCALATE is the expected outcome** — the summary, owner choice 1, §2.16, §5 risk 6 and §8 say so. |
| 2 | a reaction adopted in the REPOSITION before a solo's loiter is dropped at loiter entry, so S jumps up to ≈ 960 px; "next latch" for a solo is undefined against loiter runs | §2.4: **the slot's use is frozen at loiter entry** — `_loiter_uses_slot` records whether the arrival tick's derivation used the slot; if it did, the loiter keeps applying it, nothing lands on the slot during the loiter (a message read then is ignored, no cooldown spent), and the loiter's run spends it; if not, the loiter ignores the slot and a reaction read then waits for the next run. S is continuous across loiter entry either way. "Next latch" = the next **counting** latch: not a breach, and not the run of a loiter that began with the slot unused (probe `latch_skipped_slot`). New row 18b (stored before the loiter: `pass_start` continuous ± 2 px, the loiter's run flies and spends it, a second message in the frozen loiter ignored); row 18 states `_loiter_uses_slot` false. |
| 3 | §2.16 does not say what the player does between P3 and P4 | §2.16 P3: **from P3's end until P4 the player holds still**, as the calibration does. P3 keeps its "until the Razor commits, ≤ 6 s" end (the Razor reaction needs a moving player), and the calibration (row 15) now measures turn-backs of **4 s and 6 s** (24 runs), so `REACTION_HOLD` covers P3's whole range; the suite keeps the longest case. |
| 4 | four test-definition slips | (a) "S shifted" uses **the control's own `_lead` on that tick**, and only for fighters whose kind the reaction leaves unchanged; a LEAD turned pincer or a solo claimant is checked by kind and `_lead` at the latch. (b) Row 15 asserts **≤ `REACTION_HOLD` − 2 s** and the calibration sets `REACTION_HOLD = max(24.0, ceil(max + 2 s))`. (c) §2.16: **at most one 200-line dump per run**, later failures one line each; **a per-tick check is one assertion** that reports the first failing tick and the count (A2, A3's no-FRONTAL check). (d) t7's `planSections` now include 2.4, and §2.7 restates "first non-breach latch" itself. |

## 14. Response to review round 6 and the owner's fifth send-back

The owner returned revision 6 with CHANGES_REQUESTED and no further text; this revision answers the round-6 review's four findings. §13 is kept as written.
The design is unchanged apart from the two frozen-loiter edge cases (row 3 below) and one clarification (a breach pass ignores the corvette hold). Task
changes: allotments t4 3.0 → **3.5 s** and t7 0.7 → **0.8 s** (t2–t14 now **11.0 s**: ≈ 235.3 s after t14 with t1's 4 s, ≈ 233.3 s at its 6 s aim); t15's
expected room falls from ≈ 2.3 s to ≈ 1.7 s, so its most likely outcome is now `Result: ESCALATE` with figures, fallback B the next (the owner summary
says so). No task was added or removed, no dependency changed, and every task keeps its plan sections.

| # | Finding | What changed |
|---|---|---|
| 1 | Against the default player moving at a constant 200 px/s, a solo and a squad LEAD only ever fly breach passes and a solo never loiters, so about ten t4 rows (and t7's fighter row) can never reach their evidence | §2.4 **player script: in every run, controls included, the harness player moves at 200 px/s across the heading for `T_MOVE` = 6.0 s and then holds still** (rows 15 / 17 keep the §42 script, which also ends in a hold); "For every task" and §8 state it. Rows that check "S shifted" post before `T_MOVE` (≤ 5.5 s: rows 1b, 4, 12 at 3.0–5.0 s); `_lead == REACTION_LEAD` is asserted at the latch whatever the player does then. Every row now names **counting** latches and quotes the round-6 times only as estimates (solo: breach 9.78, counting 19.98, loiter 30.07, loiter run 31.58, next 41.62 s; pair LEAD: breach 7.65, counting 20.80 / 30.53 / 40.23 s). Row-level changes: 1b kills FLANK_RIGHT at **4.0 s** (not 16.0 s, which fell before the first counting latch) and posts the second mark at 4.5 s, the full-trio separation moving to row 12 (boost at 3.0 s, before C-trio's kill); row 3 posts on the LEAD's **first counting** RUN_IN entry; row 6 posts the corvette message **0.5 s before C-solo's first counting RUN_IN entry**, so the 1.0 s hold is the measured difference (posted before `T_MOVE` it would be vacuous, the latch being ≈ 15 s away; S is not checked there); row 10 posts on the LEAD's first RUN_IN entry (the ≈ 7.7 s breach under the script, a latched pass) and runs to the second counting latch; row 13 boosts at ≤ 5.0 s; row 14's third fighter spawns at its 10.0 s join; rows 18 / 18b run into the ≈ 30 s loiter with the player long still; row 19 states that its latch-time inequality is not the hold's test (row 6 is). C-solo runs ≈ 42 s, the other controls ≈ 22–24 s. **§2.7's fighter row:** the player boosts 1.0 s and then holds still in both runs; the support is killed 0.5 s after the boost, with a precondition that the LEAD is not SEARCHING. **Re-priced** (§2.4's table): ≈ 3.36 s of ticks + 0.47 s overhead = **≈ 3.8 s** at the conservative 20 / 40 / 60 µs, **≈ 3.4 s** at the round-6 measured costs → allotment **3.5 s**, line 5.25 s; t7 **0.8 s**. §2.15, §2.16, §5 risks 3 / 6 and §8 re-totalled: 11.0 s, 235.3 s, t1 under 2 s still ESCALATE (now ≥ 237.3 s, over the 237 s line), t15 expected room ≈ 1.7 s. |
| 2 | Row 18b's second message is the same type as the first, so the cooldown, not the freeze, refuses it | Row 18b's freeze check is now a stub **`PLAYER_BOOSTING`** 0.5 s into the frozen loiter: `_reaction_lead` stays −1 (a solo's bomber reaction writes kind and side only, so the boost's lead would land without the freeze) and `react_ready(PLAYER_BOOSTING)` is still true afterwards. |
| 3 | Two frozen-loiter edge cases are unstated: the safety bound expiring mid-loiter, and a claim granted inside a frozen loiter | §2.4 decides both: **(a)** a `REACTION_HOLD` bound that falls due while `_loiter_uses_slot` is true waits for the loiter's end (the loiter's run spends the slot anyway), so S never jumps mid-loiter; **(b)** `_read_comms()` (which runs at the start of the brain tick) makes no `claim()` while frozen, and a `claim_result()` grant read while frozen counts as `CLAIM_NONE`; the side stays reserved on the channel until the mark expires (≤ 3.0 s) — accepted and logged rather than adding a release call. Tests: row 18b (ii) sets the seam so the bound falls due 0.5 s into the loiter (slot kept, S still), (iii) a mark 0.6 s in makes no claim; new **row 18c** re-runs 18b with a mark read on the arrival tick, so the claim straddles loiter entry and its grant is read frozen (treated as none, latch unchanged, side reserved until ttl). |
| 4 | Fallbacks A / B rest A10's control on t7, but no t7 row asserts it; row 11's acceptance written against the 24 s constant; "row 17b" | §2.7's scout + fighter + support row gains its **comms-off twin**: with `comms_enabled = false` and the support killed on the same tick, no member's `lifecycle()` is ever REGROUPING from the kill to kill + 3.0 s (t7's acceptance says so). t4's acceptance writes row 11 against the seam (`reaction_hold` = 3.0 s: 2.99 / 3.0, released at 2.9 s) plus the one assertion pinning the default to `REACTION_HOLD`. §2.7 cites **t4's row 17 (b)**. |
