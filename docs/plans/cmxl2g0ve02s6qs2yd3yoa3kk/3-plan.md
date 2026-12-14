# t15 — the §42 acceptance replay, sized by measurement

Epic `cmug256ua004pm52wdvir9jd0` (Phase 14), task `cmxl2g0ve02s6qs2yd3yoa3kk` (plan key t15). The behaviour, player script and assertion
table are the epic plan's §2.16 (approved after six review rounds); this plan does not redesign them. It records the measurement that picks
the form, the file's structure, and how each claim is observed.

## Problem

The phase promises that the §42 chain ("player boosts away → swarm predicts → fighters pincer → bomber mines the route → corvette salvo →
sniper relocates and marks → Razor from the blind side → support repairs the wounded fighter → player kills the support → collapse →
carrier arrives and launches") emerges from the squad channel with no level script. t2–t14 proved each link alone; nothing yet plays the
whole chain from one director-spawned encounter, and nothing proves the chain is *caused by the messages* (the same seed with the channel
off must behave differently at every step).

**Round 2 (2026-12-14), with the round-2 review's fixes (end of file).** Revised after review round 1 (`4-review.md`, CHANGES_REQUESTED) and the owner's two decisions of 2026-12-14
(below, *Owner decisions*). Every review point is answered in place; the list at the end maps them.

## Owner decisions (2026-12-14)

1. **P3 stays at the approved −H × 300 px/s, and A8's control claim is dropped.** At 300 px/s the player flies past the Razor, which then
   chases from behind, so the control Razor also stops inside the ±60° rear sector on every seed measured (1–16). The replay asserts the
   comms-on rear strike; "differs without messages" for A8 rests on `test_razor_drone.gd`'s eight-seed rear-sector rows and their
   comms-null controls (t5), the way the fallback forms rest dropped control claims on earlier rows. No game code changes.
2. **P1 also waits for the missile corvette to enter HOLD_ARC.** The corvette reacts to `PLAYER_BOOSTING` only in HOLD_ARC (t6); at P1's
   original trigger (tick 134 on every seed) it is still in APPROACH ≈ 940 px out and drops the boost by the drain rule, so A5 could never
   happen. With the wait the boost starts on tick 191 (seed 9). Still a player-only script: the player waits, nothing enemy-side is moved.

## Measurement (done before the file was built, from `/tmp`)

- **Room.** Suite two-run mean at this task's start, `scripts/gate-time.sh` on a clean `git archive HEAD` copy: **232.518 / 232.764 s →
  232.64 s**. Budget = 237 − 232.64 = **4.36 s**.
- **Prototype** (`/tmp/t15/run.gd`, a throw-away copy of the comms-on run): 300 ticks = 3 000 ship-ticks in 0.161 s = **53.7 µs per
  ship-tick**; 1 500 ticks = 15 000 ship-ticks in 0.893 s = **59.5 µs** (taken while a gate-time run used another core).
- **Projection** (§2.16's ≈ 27 700–29 000 ship-ticks for both runs; ≈ 37 000 with every `REACTION_HOLD` cap reached): 60 µs × 29 000 ≈
  1.74 s + recording (≈ 15 %) + two world builds (≈ 0.2 s) ≈ **2.2 s** (≈ 2.8 s worst case). Fallback A ≈ 2.0 s, fallback B ≈ 1.9 s.
- **Chosen form: FULL**: both runs to their §2.16 ends; every control claim the full form keeps is asserted (A2, A3, A4, A5, A7, A9, A10,
  A11; A8's is dropped by owner decision 1). The measured after-figure decides: a two-run mean > 237 s drops the file to fallback A, then B.
- **The draft is the prototype's successor and is measured too:** seed 9, both runs, 1 807 + 1 387 ticks = 18 117 + 13 800 = 31 917
  ship-ticks, GUT `Time` 2.45 s alone (≈ 77 µs per ship-tick including the two builds, recording and GUT start-up).

## Design

### File and helper
- `tests/integration/test_emergent_strike_group.gd` (one file; the run machinery is file-local, no new helper: nothing else replays it).
- `before_all()` runs **comms on** then **control** (`EncounterDirector.comms_enabled = false`) on the same `encounter_seed`, each in its
  own harness world, records into a per-run `Dictionary`, prints one summary `gut.p` line per run, frees the world with `free()`. Tests read
  the records only. No await inside a run: pools are recycled synchronously every 30 ticks (emit `expired`, then `BulletPool._recycle()`
  directly, so the deferred recycle is a no-op); members have physics off and `collision_mask = 0`, members joining later (carrier, hangar
  children) get the same the tick they are first seen.
- **World:** `enemy_ai_harness.gd` Open Space, player at the origin, an `EnemyContainer`, director `manual_tick`, `dynamic_enabled = false`,
  `encounter_seed` = the pinned seed; `spawn_at(strike_group, origin + (0, −1400))`; `comms.record = true`. Per tick: player script → player
  position += velocity × DT → every live member `_physics_process(DT)`, position = before + velocity × DT → `director.tick(DT)` → record.
- **No environment hooks, no debug dumps.** Nothing reads `OS.get_environment()`; the seed and the turn-back speed are `const`s; the only
  full-log print sits behind `OS.is_stdout_verbose()`.

### Player script (§2.16 P1–P6, the same in both runs)
- **P1** hold until `engaged()`, ≥ 3 combat members within 900 px **and the corvette has entered HOLD_ARC** (owner decision 2; fail after 8 s).
- **P2** H × 700 for 1.5 s, then H × 420 for 1.0 s (H = the anchor direction rotated 90° clockwise).
- **P3** −H × **300** px/s until the Razor enters WINDUP / FEINT_WINDUP (fail after 6 s), then velocity zero.
- **P4** starts once P3 has ended **and** the LEAD's first non-breach latch after its boost read has happened **and**, for the first
  TARGET_MARKED granted to a fighter before then, each claimant's first non-breach latch after the grant — each capped at `REACTION_HOLD`
  after its message (a reached cap fails A3 / A7 and lets the run continue). Control: the LEAD's first non-breach latch after P2. P4 wounds
  the live fighter other than the support's current ward that `is_candidate()` accepts, nearest the support: three hits of 40 % / 3 of max
  health 0.2 s apart (`HurtBox.received_damage.emit()`; fail after 4 s with no candidate).
- **P5** kill the support (health to 0) once its ward is the wounded fighter and a repair landed on it, or 5.0 s after the trailing post;
  control: P4's first hit + 5.5 s.
- **P6** comms on: the first port LAUNCH + 0.5 s (fail at P5 + 12 s), extended past a grant made after P4 until its claimants latch;
  control: P5 + 1.0 s and never before the LEAD's first non-breach latch after the first sniper LOCK (capped at `REACTION_HOLD`).
- Between P3's end and P4 the player's velocity is zero on every tick (asserted).

### What is recorded per run (in memory) — and how the inputs the log lacks are observed (review 4)
- **Event log**: the channel's `log` (`[time, "post"|"react", type, id, kind]`, comms on), every member's phase change (polled per tick),
  doors, launches, repairs, latches; each line tagged with its tick.
- **Ids.** A brain's posts and reacts carry the **brain's** instance id; the encounter's own posts (`ALLY_DAMAGED`, `ALLY_DESTROYED`) carry
  the **ship's**. The label lookup tries both (ship id, then the ship's `Brain` child id).
- **ALLY_DAMAGED values** (A9's 0.867 / 0.60): read from the `Message` objects by a per-tick `comms.unread(ALLY_DAMAGED, -1, cursor)`
  (reader id −1 is never a sender), keeping `{tick, sender label, value}`.
- **Mark grants** (A7, P4): a fighter's `react` entry for TARGET_MARKED is the claim *request*. The grant lives only in `Message.grants`;
  the recorder keeps every `Message` it sees in a fighter's `_claim_msg` while that is non-null (it is cleared on resolution) and, each tick,
  the first such message with a non-empty `grants` becomes `first_grant {tick, posted, grantees, sides, roles}`.
- **Fighters**: every RUN_IN latch `{tick, pass_kind, _lead, latch_was_breach, reactions_flown, role}`; per tick `_reaction_kind`,
  `_pass_from_reaction`, `_latched`, `pass_kind`, role; the LEAD's boost read tick (`_react_at` gains PLAYER_BOOSTING) and its mate's role.
- **Swarm**: per drone per tick, while APPROACH before and after its tick, in the window below: `approach_aim`, player position and velocity.
- **Bomber**: per tick `[tick, phase, ordnance_kind]`; its boost read tick and the phase it was in before that tick.
- **Corvette**: every TELEGRAPH entry `[tick, salvo_kind]`; its first HOLD_ARC entry (P1).
- **Razor**: every WINDUP / FEINT_WINDUP entry with `_hold_at`, player position and velocity. **Sniper**: LOCK ticks; whether it is beyond
  1200 px after its first LOCK. **Support**: `ward` per tick from P4, `repaired` events. **Lifecycles** of every member just before the kill
  and on the kill tick; REGROUPING ticks after it; `enc.engaged()`. **Carrier**: spawn tick, membership, channel, first-tick phase, distance
  per tick, `door_changed`, `launched` and each child's membership and channel.

### How each row is observed (comms on / control)
**Guard (review 5):** the control rows that read a comms-on tick (A2's window, A4's read tick, A5's post tick) are sound only while both
runs are the same world up to the boost. `test_both_runs_play_the_whole_script` asserts P2 on the same tick in both runs **and** every
non-channel event before P2 identical, line for line.

| # | Comms on | Control |
|---|---|---|
| A1 | PLAYER_BOOSTING posted ≤ 2 ticks after P2 starts | nothing posted, no channel |
| A2 | window = ticks **post + 1 … post + 179** (read at post + 1, `_boost_window_open` closes at 3.0 s of channel time): one assertion over every swarm APPROACH tick in it, `approach_aim == player_pos + player_vel × 0.6` (± 1e-3 px), first failing tick + count; ≥ 1 such tick; ≥ 1 boost `react` | one assertion: `approach_aim == player_pos` on every APPROACH tick in the same window; ≥ 1 such tick |
| A3 | the LEAD's first non-breach latch after its boost read: kind = flank opposite its mate's role, `_lead == REACTION_LEAD`, `reactions_flown` +1 at that latch, ≤ `REACTION_HOLD` after the read; one assertion over read → latch: the slot kind stays that flank and no unlatched tick with `_pass_from_reaction` derives anything else (first failing tick + count); breach latches in between listed in the message; **boost-owned span (round 2):** from the read until `_reaction_type` first changes, every tick has type PLAYER_BOOSTING, that flank and `_reaction_lead == REACTION_LEAD`, span non-empty (on seed 9 the LEAD's own mark grant takes the type over at tick 241 with the same kind and lead, so the latch spends both: disclosed) | the LEAD's first non-breach latch after P2: FRONTAL, `_lead == LEAD_MAX` |
| A4 | **asserted preconditions, no fallback branch (review 3):** the bomber read the boost in APPROACH (not capturing: it reacted, which it does only there) and its kind on the tick before the read is not MINE; then `ordnance_kind == MINE` on read + 1 | its own kind on read − 1 equals the comms-on kind before the read, and is unchanged on read + 1 |
| A5 | **reference = the post + the 1-tick delivery latency (review 1):** the corvette's first TELEGRAPH after the post has `salvo_kind == DUMB` and comes ≤ 1.0 s + 1 tick after the post (it reads the post one tick later and cuts its cooldown to `boost_salvo_cooldown` 1.0 s there) | **one claim:** the control's first TELEGRAPH after the post comes strictly later than the comms-on one (or never in the run); its tick and kind printed |
| A6 | context, **restricted (review 6):** after its first LOCK the sniper is beyond 1200 px of the player at least once | same |
| A7 | the first TARGET_MARKED granted to a fighter: ≤ 2 grantees, opposite sides; each claimant's first non-breach latch after the grant flies its granted flank with `REACTION_LEAD`, inside `REACTION_HOLD` | each comms-on claimant's first non-breach latch after the control's first LOCK flies its role pass with `LEAD_MAX` (the LEAD FRONTAL); the control runs until those latches (capped at `REACTION_HOLD`) |
| A8 | the Razor's first WINDUP / FEINT_WINDUP from P3's start: stop point within ±60° of −v̂ | **not asserted** (owner decision 1); recorded, and the row checks only that the control Razor attacked after P3 too |
| A9 | an ALLY_DAMAGED ≤ 0.75 from the wounded fighter at P4 + 0.5 s ± 1 tick with value 0.60; `ward` == that fighter on the read tick + 1; it stays the ward until the first repair on it; that repair lands ≤ 5.0 s after the switch and raises its health | `ward` ≠ that fighter on every tick of [P4, P4 + 2.0 s] |
| A10 | ALLY_DESTROYED and FORMATION_BROKEN posted within 1 tick of the kill; every non-bespoke survivor that was NOTICING / VISIBLE / FAR / REENGAGE just before the kill is REGROUPING on the kill tick, ≥ 3 of them; every other survivor keeps its lifecycle; `engaged()` true from the break to the end | no member REGROUPING on any tick from the kill to the end |
| A11 | a carrier joins in the break's director tick (not earlier: spawn tick == kill tick), in `enc`, on `enc.comms`, 1200–1600 px from the player, SCREEN on its first tick, its distance never rising; port doors not OPENING before exactly 3.0 s; port LAUNCH at 3.8 s ± 1 tick after the spawn; every launched child an `enc` member on `enc.comms` | no Carrier in the run (its end is P5 + 1.0 s or later) |

Tolerances: tick-exact where the plan says "next tick" / "± 1 tick"; A5 ≤ 1.0 s + 1 tick; A3 / A7 ≤ `REACTION_HOLD`; A9 0.5 s ± 1 tick and
the 5.0 s hold. The measured windows of the pinned seed are recorded in DECISIONS (and printed in the summary lines).

### Output discipline
`_check(run, cond, msg, tick)`: the first failure of a run prints the summary and at most the 100 event lines before and the 100 after
`tick`; later failures of that run print one line each. Per-tick checks are one `_check` naming the first failing tick and the count. The
full log only under `OS.is_stdout_verbose()`. A passing run prints its one summary line (≈ 0.6 KB each).

### Seed
Seed 9: the first seed on which every asserted row holds at 300 px/s with the corvette wait. Rejected: **7** (A4: the bomber's kind is
already MINE before the read; A8's control inside the sector), **8 / 10** (A9: no repair inside the 5.0 s hold; A8's control), 1–6
(attempt 2's sweep: A8's control on every one, others not re-swept once A8 was dropped; the first passing seed counting up from 7 is
pinned, as the plan's rule says). Recorded in DECISIONS.

## Build sequence
1. Record the baseline pair, the prototype figures, the projection and the form in DECISIONS (Phase 14 t15) and `tests/README.md` → *Gate
   time* (acceptance criterion 1). *(The figures above; written with this round.)*
2. The file (from the parked draft): remove every environment hook and the per-30-tick dump, `const SEED := 9`, `const TURN_BACK := 300.0`,
   the corvette wait in P1 as plain code, A8's control assertion removed. Run alone: 19 / 19 on seed 9.
3. `scripts/gate-time.sh` × 2 on a clean `git archive HEAD` copy and × 2 on the final tree, interleaved; `scripts/check-test-leaks.sh`;
   `bash /agent/verify.sh`.
4. Record the after-figure, the file's time and per-ship-tick cost (README, DECISIONS); docs (`updating-project-docs`: CLAUDE.md test
   list, `tests/README.md`, the open-space module doc's test list if it has one).

## Test plan
The file is the test: A1–A11 with their control claims (A8's dropped), plus the guards: every script step reached (a timed-out step fails
with its name), both runs identical up to P2, the player still from P3's end to P4 (one per-tick check), P4 after the A3 / A7 latches,
P4 never wounding the support's ward. Boundaries: A3 / A7 against `REACTION_HOLD` (a reached cap fails), A11 ± 1 tick, A9's 0.75 threshold
read from the posted value, A5's 1.0 s + 1 tick.

## Risks
- A later change to any family moves seed 9 off a row: the dump names the step; re-sweep seeds from `/tmp`, never widen a window.
- Worst-case run length ≈ 37 000 ship-ticks: fallback A / B if the after-figure passes 237 s.
- Hand-ticking without frames: deferred calls (wreck spawns, `queue_free`) wait for the end of `before_all()`; rows read only live members.

## Out of scope
Any production change; the phase close (t16).

## Review round 1 → round 2 map
1 (A5 off by one) → A5 row: reference post + 1 tick, one control claim (strictly later). 2 (P3 speed) → 300 px/s restored, owner decision
1; env hooks and the dump removed. 3 (A4 fallback) → preconditions asserted, branch deleted, kind-before ≠ MINE. 4 (observation) → *What
is recorded*: values via `unread()`, grants via `_claim_msg` / `Message.grants`, both id kinds. 5 (control windows) → the guard; A2's window
stated as post + 1 … post + 179. 6 (A6) → after the first LOCK. 7 (process) → figures in DECISIONS / README before the build is final;
baseline pair filled in, room 4.36 s, DECISIONS path `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md`.

## History (resolved)

- **Attempt 2 (2026-12-14)** ran the draft on the approved §2.16 script and found three steps that could not show on any seed: A5 (the corvette
  is still in APPROACH at P1's trigger and drops the boost), and A8 both ways at 300 px/s (the control Razor also strikes from the rear) and at
  100–250 px/s (the Razor rolls at or after the 4.0 s blind window ends). A temporary `RAZOR_BLIND_WINDOW` 5.0 s with a 200 px/s turn-back
  passed every row on seed 9; it was reverted, never shipped. The run asked the owner; its gate went red on the draft, so the question never
  reached them.
- **Attempt 3** re-measured 300 px/s with the corvette wait (seed 9: every row but A8's control) and asked again, parking the draft outside
  `tests/`.
- **Attempt 4 (this one)** applied the owner's decisions (*Owner decisions* above): the draft moved back to
  `tests/integration/test_emergent_strike_group.gd`, the parked `.txt` deleted, every `DEBUG-T15` / environment hook removed, seed 9 pinned;
  then review round 2's fixes (below).

## Review round 2 → fixes
1. **A3 and the mark share the LEAD's latch on seed 9.** The boost reaction lands at the read (tick 192: flank opposite the mate, lead 1.2,
   `_reaction_type` PLAYER_BOOSTING); the LEAD's own mark grant (tick 241, higher precedence) takes the slot's type over with the **same** kind
   and lead, so the tick-930 latch spends both, by the epic's merge rule (§2.4). The slot trace now records `_reaction_type` and
   `_reaction_lead`, and A3 asserts the boost-owned span: from the read until the type first changes, every tick has type PLAYER_BOOSTING, the
   flank opposite the mate and lead `REACTION_LEAD`, and the span is non-empty; the latch row is unchanged. The overlap is disclosed in the
   test, DECISIONS and here.
2. `tests/README.md` → *Gate time* gets the Ph14 t15 row with the before / after pairs (build step 3).
3. A11: the port doors must not open before exactly 3.0 s (the one-tick slack removed).
4. A4: the control's own kind on read − 1 equals the comms-on kind before the read, and is unchanged on read + 1.
5. A7's control: the "no claims" check (true by construction without a channel) is removed; instead every comms-on claimant's first
   non-breach latch after the control's first LOCK flies its role pass with `LEAD_MAX` (the LEAD FRONTAL), and the control run lasts until those
   latches (capped at `REACTION_HOLD`).
6. This history replaces the stale "waiting for the owner" sections.
7. The tick reported where the carrier's distance rises is now exact (`spawn + i`).
