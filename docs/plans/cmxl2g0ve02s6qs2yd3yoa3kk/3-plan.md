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

## Measurement (done before this plan, from `/tmp`)

- **Room.** The suite's two-run mean at this task's start: t14's after-figure was 232.37 s (232.531 / 232.213). Re-measured here on a
  clean `git archive HEAD` copy with `scripts/gate-time.sh`: run 1 **232.518 s**, run 2 (see DECISIONS / README for the final pair).
  Budget = 237 − ≈ 232.5 ≈ **4.5 s**.
- **Prototype** (`/tmp/t15/run.gd`, a throw-away copy of the comms-on run: a real `EncounterDirector.spawn_at(strike_group)` 1400 px from
  a bare player, every member hand-ticked at 1/60 s, `director.tick()`, P1 then P2 / turn-back, pools recycled every 30 ticks):
  300 ticks = 3 000 ship-ticks in 0.161 s = **53.7 µs per ship-tick** (members alone 42.6 µs); 1 500 ticks = 15 000 ship-ticks in
  0.893 s = **59.5 µs** (members 46.1 µs). Both taken while a gate-time run used another core, so they are upper-ish.
  P1 ended at tick 133 (2.2 s); the channel logged the boost, 6 boost reactions, the sniper's mark (2 claims) and REPOSITION.
- **Projection** (§2.16 counts, ≈ 27 700–29 000 ship-ticks for both runs; worst case with every `REACTION_HOLD` cap ≈ 37 000):
  60 µs × 29 000 ≈ 1.74 s of ticks + per-tick recording (≈ +15 %) + two world builds and GUT overhead (≈ 0.2 s) ≈ **2.2 s**
  (≈ 2.8 s at the worst-case count). Fallback A would be ≈ 2.0 s, fallback B ≈ 1.9 s.
- **Chosen form: FULL** (both runs as §2.16 specifies, every control claim A2, A3, A4, A5, A7, A8, A9, A10, A11 asserted on the pinned
  seed). 2.2–2.8 s fits the ≈ 4.5 s room; the after-figure must still show a two-run mean ≤ 237 s, else the file drops to fallback A, then
  B (the measured after-figure decides; recorded either way).

## Design

### File and helper
- `tests/integration/test_emergent_strike_group.gd` (one file; the run machinery is file-local, no new helper: nothing else replays it).
- `before_all()` builds and runs **comms on** then **control** (`EncounterDirector.comms_enabled = false`) on the same `encounter_seed`,
  each into its own harness world, records everything into a per-run `Dictionary`, prints one summary `gut.p` line per run, frees the world
  with `free()`. Every test asserts on the two records. No await inside a run: pools are recycled synchronously every 30 ticks
  (emit `expired`, then `BulletPool._recycle()` directly, so the deferred recycle that follows is a no-op), so no frame is yielded and no
  real physics step ever runs (members have physics off and `collision_mask = 0`; members joining later — carrier, hangar children — get
  the same the first tick they are seen).
- **World:** `enemy_ai_harness.gd` Open Space, the player at the origin, `EnemyContainer`, director `manual_tick`, `dynamic_enabled =
  false`, the pinned `encounter_seed`; `spawn_at(strike_group, origin + AHEAD * 1400)`; `comms.record = true`. Tick order per tick:
  player script → player position += velocity × DT → every live member `_physics_process(DT)` then position = before + velocity × DT →
  `director.tick(DT)` → record.

### Player script (§2.16 P1–P6, same in both runs)
P1 hold until `engaged()` and ≥ 3 combat members within 900 px (fail after 8 s) · P2 H × 700 for 1.5 s, H × 420 for 1.0 s (H = the
anchor direction rotated clockwise) · P3 −H × 300 until the Razor enters WINDUP / FEINT_WINDUP (fail after 6 s), then velocity zero ·
P4 starts once P3 ended **and** the LEAD's first non-breach latch after its P2 boost read happened **and**, for the first TARGET_MARKED
granted to a fighter before that moment, every claimant's first non-breach latch after its grant (each capped at `REACTION_HOLD` after the
message; a reached cap fails A3 / A7 and lets the run continue); the control waits for the LEAD's first non-breach latch after P2 ·
P4: the live fighter other than the support's current ward that `is_candidate()` accepts, nearest the support; three hits of 40 % / 3 of
max health 0.2 s apart through `HurtBox.received_damage.emit()` (fail after 4 s of no candidate) · P5: kill the support (its `Health`
to 0) once its ward is that fighter and a repair landed on it, or 5.0 s after the 0.60 post; control: P4's first hit + 5.5 s · P6: comms
on, the first port LAUNCH + 0.5 s (fail at P5 + 12 s), extended past a late grant's claimant latches; control: P5 + 1.0 s and never
before the LEAD's first non-breach latch after the first sniper LOCK (capped at `REACTION_HOLD`).

### What is recorded per run (in memory)
`comms.log` (comms on); every member's `phase_changed` (brains that have it) and a per-tick phase sample for brains without one;
`door_changed`; per fighter: every RUN_IN latch `{tick, pass_kind, lead, breach, flown}`, and per tick `_reaction_kind`,
`_pass_from_reaction`, `_latched`, `pass_kind`, the role; per swarm drone per tick in the A2 window: `phase`, `approach_aim`, the player's
position and velocity; razor WINDUP / FEINT_WINDUP entries with `_hold_at` and the player's position / velocity; bomber `ordnance_kind`
and phase at the boost read tick and the next; corvette TELEGRAPH entries with `salvo_kind`; sniper phase changes with its distance to
the player; support `ward` per tick around P4–P5 and `repaired`; the wounded fighter's health; every member's `lifecycle()` at the break
and the tick after; the carrier's spawn tick, distance per tick, first-tick phase, doors; launched children's membership and `comms`.

### How each row is observed (comms on / control)
| # | Comms on | Control |
|---|---|---|
| A1 | the log's PLAYER_BOOSTING post ≤ 2 ticks after P2 starts | `enc.comms == null` |
| A2 | one assertion over every swarm APPROACH tick in `[boost, boost + 3.0 s)`: `approach_aim == player_pos + player_vel × 0.6` (± 1e-3 px), first failing tick + count; ≥ 1 swarm `react` in the log | one assertion: `approach_aim == player_pos` on every APPROACH tick in the same window, and ≥ 1 such tick |
| A3 | the LEAD's first non-breach latch after its boost `react` tick: kind = flank opposite its mate's role side, `lead == REACTION_LEAD`, `flown` +1 at that latch; one assertion over the ticks read → latch: the slot kind stays that flank (never dropped to the role's FRONTAL) and every unlatched tick whose `_pass_from_reaction` is true has `pass_kind` = that flank; breach latches in between are recorded in the message | the LEAD's first non-breach latch after P2: FRONTAL, `lead == LEAD_MAX` |
| A4 | if the bomber was in APPROACH (not capturing) on its boost read tick: `ordnance_kind == MINE` the next tick; if it was not, the row records why and asserts the drain rule instead (kind unchanged) — the seed is chosen so the bomber is in APPROACH | the same tick: kind = its own (≠ MINE on the pinned seed) |
| A5 | the corvette's next TELEGRAPH after the boost: `salvo_kind == DUMB`, ≤ 1.0 s after the boost message | the control's next TELEGRAPH is later, kind = its seeded roll (on the pinned seed ≠ DUMB or later; at least one of the two differs, both are asserted as recorded) |
| A6 | context: the sniper is beyond 1200 px of the player at least once | same |
| A7 | the first TARGET_MARKED granted to a fighter: ≤ 2 grantees, opposite sides; each claimant's first non-breach latch after the grant flies its granted flank with `REACTION_LEAD` | no claims; the LEAD's first non-breach latch after the first LOCK: FRONTAL, `LEAD_MAX` |
| A8 | the Razor's first WINDUP / FEINT_WINDUP after P3 starts: stop point within ±60° of −v̂ | its first attack after P3 starts: outside that sector |
| A9 | an ALLY_DAMAGED ≤ 0.75 from the wounded fighter ≈ P4 + 0.5 s; `ward` == that fighter the tick after it is read; `ward` stays it until `repaired(fighter)`; the fighter's health rises before switch + 5.0 s | `ward` ≠ that fighter on every tick of [P4, P4 + 2.0 s] |
| A10 | ALLY_DESTROYED and FORMATION_BROKEN posted within 1 tick of the kill; every non-bespoke survivor NOTICING / VISIBLE / FAR / REENGAGE at the break is REGROUPING the next tick, ≥ 3 of them; the others keep their lifecycle; `engaged()` true from the break to the run's end | no member REGROUPING on any tick from the kill to the run's end |
| A11 | a carrier member appears in the break's director tick, in `enc`, on `enc.comms`, 1200–1600 px from the player, SCREEN on its first tick, its distance falling (non-increasing) until ≤ 950 px or the run ends; port doors not OPENING before 3.0 s; port LAUNCH at 3.8 s ± 1 tick after spawn; launched children are `enc` members on `enc.comms` | no Carrier in the container at P5 + 1.0 s |

Tolerances: tick-exact where the plan says "next tick" / "± 1 tick"; the measured windows (boost → A3 latch, P4 → 0.60 post, repair
time) are stated in the file header from the pinned run, and asserted against the plan's bounds (A3 / A7 ≤ `REACTION_HOLD`; A5 ≤ 1.0 s;
A9 0.5 s ± 1 tick and the 5.0 s hold).

### Output discipline
`_check(run, cond, msg, tick)`: on the first failure of a run it prints the run's 100 log lines before and 100 after `tick` (the event log
merged from the channel log, phase changes, doors and latches, each line tagged with its tick), later failures one line. Per-tick checks are
one `_check`. The full log only under `OS.is_stdout_verbose()`. A passing run prints its one summary line.

### Seed
Start from `encounter_seed` 7 (the director tests' seed). If the control coincides on a step (A4, A5, A8 depend on where ships are) or a
comms-on step does not happen, try the next seeds in order (a throw-away `/tmp` sweep over the same run code) and pin the first seed on
which every row holds, recording each rejected seed and why in DECISIONS. A comms-on step that never happens on any of the first seeds is
investigated (it is a defect or a §8 number), never deleted.

## Build sequence
1. Record the baseline pair and the prototype figures in DECISIONS and `tests/README.md` → *Gate time* (acceptance criterion 1).
2. Write the file with the run machinery and the rows; run it alone (`-gselect`) on seed 7; read the summary lines.
3. Seed sweep from `/tmp` if a row fails on seed 7 for a geometry reason; pin the seed; record.
4. `scripts/gate-time.sh` twice on the final tree; `scripts/check-test-leaks.sh`; `bash /agent/verify.sh`.
5. Record the after-figure, the file's measured time and per-ship-tick cost (README, DECISIONS); docs (`updating-project-docs`:
   CLAUDE.md test list, `tests/README.md`).

## Test plan
The file is the test: rows A1–A11 (comms on), their control claims, plus two guards: P1–P6 each reached (a phase that times out fails
with its step named), and the run's own invariants (the player is still from P3's end to P4 — asserted per tick as one check; P4 never
picks the support's ward; P4 starts after the A3 / A7 latches). Boundary: A3 / A7 assert the latch against `REACTION_HOLD` (a reached cap
fails); A11's ± 1 tick; A9's 0.75 threshold read from the posted value.

## Risks
- A step does not happen on any early seed (e.g. the A3 latch only after a SEARCHING interlude that the cap cuts): investigate, then a §8
  number inside its range, logged — never a widened window.
- The run is longer than projected (worst case ≈ 37 000 ship-ticks): fallback A / B per §2.16 if the after-figure passes 237 s.
- Hand-ticking without frames: deferred calls (wreck spawns on the support's death, queue_free) wait for the end of `before_all()`; the
  rows only read live members (`live_members()` skips queued nodes), so nothing reads a stale node.

## Out of scope
Any production change beyond a logged §8 tuning; the phase close (t16).

## Measured findings before round 2 (attempt 2, 2026-12-14) — waiting for the owner

Review round 1 (`4-review.md`) is CHANGES_REQUESTED. Running the draft file on the approved §2.16 script found three steps that cannot
show on ANY seed. Member placement is fixed (`SpawnPlacement` ANCHOR places each member at its exact distance toward the player), and
the Razor's and corvette's approach paths draw nothing from the rng.
- **A5:** at P1's trigger (tick 134 on every seed) the corvette is still in APPROACH, ≈ 940 px out (HOLD_ARC at `preferred_range` 620
  ± drift ± `range_tolerance` 120). It reads the boost there and drops it (the drain rule). Fix measured: P1 also waits for the corvette
  to **enter HOLD_ARC** (boost at tick 191; the corvette holds 190–290 before its first TELEGRAPH). The DUMB salvo then telegraphs at
  post + 61 ticks = 1.0 s + the 1-tick delivery latency.
- **P3 / A8 at 300 px/s:** with the plan's P1 the Razor (ENTER 200 px/s, ORBIT inside 130 px) never commits (closest approach 172 px).
  With the corvette wait it commits, but it **chases from behind**, so on every seed 1–16 the CONTROL Razor also stops inside the
  ±60° rear sector, and A8's control claim cannot hold.
- **A8 at 100 / 150 / 200 / 250 px/s:** the Razor reaches ORBIT ≈ 3.7 s into P3 (the boost leaves it ≈ 1250 px behind), and its first
  roll comes 1–2 s later, at or after the end of the `RAZOR_BLIND_WINDOW` 4.0 s (boost end = P3 + 0.5 s). On every seed 1–20, either
  the control is also inside the sector, or the comms-on Razor waits the window out and then strikes outside it.
- **Measured with a temporary production change (reverted):** `RAZOR_BLIND_WINDOW` 5.0 s with a 200 px/s turn-back and the corvette
  wait: seed 9 passes all 19 tests (2.18 s for both runs, 27 777 ship-ticks), and seeds 8 / 10 / 14 show A8 both ways. 6.0 s: seed 9
  passes, seed 5 fails P3 (the wait outlasts P3's 6 s). t5's boundary row `test_razor_drone.gd:1021-1025` hard-codes 3.99 / 4.0 and
  would have to read the constant.
- **Seed-dependent rows (a seed sweep covers them):** A4's control (and comms-on) kind is already MINE on some seeds (the choice jitter
  turns a still player's PURSUIT into MINE); A9's repair lands within the 5.0 s hold only on some seeds (the wounded fighter outruns the
  support's beam).
- **A6** is recorded after the sniper's first LOCK, in any phase. Its comms-on RELOCATE is cut short by the t5 swarm reaction, but the
  sniper is beyond 1200 px of the player at ticks 210–390.

Owner decision requested (NEEDS DECISION, attempt 2): how A8 may be made demonstrable, and whether P1's corvette wait is accepted.

### Attempt 3 (2026-12-14): the approved 300 px/s turn-back, re-measured

The question in attempt 2 never reached the owner: that run's gate went red on the draft test, so the task was marked FAILED. This run re-measured
the approved P3 speed with P1's corvette wait added (`T15_P1C=2 T15_TB=300`, the draft run from `/tmp`):
- **seed 9: every row passes except A8's control claim.** The control Razor also stops inside the ±60° rear sector, because at 300 px/s the
  player flies past it and the Razor chases from behind, so "struck from the blind side" happens without the channel on this geometry.
- seed 7: A8 control, plus A4 (the bomber's kind is already MINE before the read); seeds 8 / 10: A8 control, plus A9 (no repair inside the
  5.0 s hold). Seeds 1–16 at 300 px/s: A8's control is inside the sector on every one (attempt 2).
- The only measured way to show A8 both ways is a 200 px/s turn-back + `RAZOR_BLIND_WINDOW` 5.0 s (a production change; §8 gives that
  number no range, and t5's boundary row `test_razor_drone.gd` hard-codes 3.99 / 4.0) + the corvette wait: seed 9 passes all 19 tests.
- The draft is parked as `draft_test_emergent_strike_group.gd.txt` in this directory (outside `tests/`, so the gate stays green) until the
  owner decides. It still has the `DEBUG-T15` environment hooks; they come out when the decision is applied.
