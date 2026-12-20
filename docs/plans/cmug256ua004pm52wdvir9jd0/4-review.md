# Plan review — round 1 (2026-12-08)

VERDICT: CHANGES_REQUESTED

Reviewer: independent subagent. Read `3-plan.md`, `1-context.md`, `2-research.md`, `tasks.json`, `CLAUDE.md`, `tests/README.md` → *Gate time*,
`DECISIONS.md` (Phase 13 sections and the Phase 14 planned section), the IDEAS §18 / §18.5 / §37 / §40 / §42 text, and the code at `f81579a`
(`open_space/systems/encounters/*`, `global/enemy_ai/*`, `global/hazards/*`, `base_enemy.gd`, and the fighter, swarm, razor, sniper, bomber, mine
layer, missile corvette, support ship and carrier brains / configs). Two measurements were taken for this review: a clean `scripts/gate-time.sh` run
of the working tree, and a full GUT run of a `/tmp` copy with timing counters around every `Hazards` walk (copy deleted afterwards; the log is in
`/tmp/review14_hazards_instrumented_gut.log`).

**What is sound and should stay.** The architecture is right and reuses what exists: an encounter-scoped, null-when-absent `RefCounted` channel
beside the unchanged `SquadController`; deferred, double-buffered delivery flushed by `Encounter.tick()` (which already runs after the members,
`encounter.gd:5`); messages as facts with claim slots; brain-side posts for brain facts and encounter-side sensing for the others; the opt-in /
bit-identical-when-off pattern from Phase 13; `IdleProfile` with its own rng, so no seed moves; a reinforcement with its own rng stream; the §2.18
deferral table. The research has real tradeoffs per subsystem and its sources support the claims made from them. The problems are in the gate budget,
the §42 acceptance replay, and several reactions whose design does not match the code they ride on.

## Findings

### 1. Blocking: t1's main gate-room lever is worth under 2 s, not 18 s (t1, and every later allotment)

§2.15 and t1 rely on a rule-4 `Hazards` pre-filter as the main way to free 18 s. That figure comes from the **hub** measurement (21 registered hazards,
`2-research.md` §1.2), and it does not carry over to the test suite:

- `EnemyMover.step()` skips every `Hazards` call when `Hazards.count() == 0` (`global/enemy_ai/enemy_mover.gd:230`). Most test worlds, including
  the largest file `test_fighter_squad.gd` (38.8 s, which never mentions a hazard), register none.
- Measured directly: with timers around `penalty_at`, `accel_at`, `around` and `jammer_at` (the `hazard_info()` calls inside them included),
  the whole suite spent **1.75–2.0 s** in them, over 279,524 calls and 1.1 M node visits, out of GUT `Time` 228.2 s. Removing every `Hazards`
  walk outright would save less than 2 s. A bit-identical pre-filter still has to call `hazard_info()` to learn where a moving hazard is, so it
  would save a fraction of that.
- Today's baseline (`scripts/gate-time.sh`, this tree): GUT 228.465 s. The slowest files are `test_fighter_squad.gd` 38.8 s (already given rule 4
  in Ph12 t1), `test_level1_fighter_fire_density.gd` 18.3 s (CPU-bound at 16× per README rule 1), then files of 6.5 s and under. The Phase 13
  encounter files are not in the slowest 15, and they are hand-ticked (CPU-bound), so §2.15 item 2's "Phase 13 encounter files at 16×" frees
  almost nothing.
- The allotments add up to **17.0 s**, not the "about 15.9 s" §2.15 states (0.4 + 0.8 + 1.2 + 0.8 + 0.8 + 0.5 + 0.8 + 0.6 + 0.6 + 0.4 + 0.8 + 0.8
  + 0.5 + 8.0). From 228.5 s that is about 245.5 s, so the phase needs at least 5.5 s freed just to reach 240, and 8.5 s to stay under the 237 s
  escalation line.
- t15's 8.0 s is also optimistic. Phase 13's `_fight()` costs about 1.2 s for 900 ticks of 3–4 ships (about 0.38 ms per ship-tick). The §42
  replay is about 1,500–1,800 ticks of 10 ships plus a carrier and up to six hangar children (≈ 20–25k ship-ticks ≈ 8–9.5 s), before the two
  negative controls.

**Fix:** re-plan t1 with measured levers. Name the files and rules and their expected seconds, using the measurement above to keep the Hazards
pre-filter as an *idle-cost* item, not the gate lever. Correct the allotment sum and set t15's figure from the Ph13 per-ship-tick cost. State the
fallback if t1 lands short: e.g. a smaller §42 replay (shared `before_all()` with the negative controls truncated), or `Result: ESCALATE` with an
owner choice. Also say where t1 runs the `.gd.txt` measure scripts: from a `/tmp` path (`-s /tmp/x.gd`), never copied into `/workspaces`, where
`test_project_load_integrity.gd` and the UID gates would pick them up.

### 2. Blocking: the §42 replay can pass, and its negative control "fail", without any message having an effect (t15)

- Step 2's "a fighter flank pass (`pass_kind` FLANK_*)" happens **with or without** the channel. A two-fighter squad is always LEAD + one FLANK
  (`squad_controller.gd:226-239`), and `_kind_for()` returns FLANK_LEFT / FLANK_RIGHT for that role (`fighter_brain.gd:642-647`). The negative
  control's claim that "at least the fighter-flank and bomber-line steps fail" without comms is therefore false for the flank step.
- The bomber already lays its line across the predicted path without any message (`1-context.md` reuse table; `bomber_brain.gd` `_choose()`), so
  "a bomber MINE choice across the predicted path" does not separate the two runs either.
- Every other negative-control difference is a counter (`reactions(...)`, the `comms.log`), and a counter is zero **by construction** when `comms`
  is null. "No reaction is counted" proves only that the null path is null.

**Fix:** each chain step should assert a *behavioural* difference against the comms-null control on the same seed. Examples: the pass derived
after `PLAYER_BOOSTING` comes from `_reaction_kind` and lies on the side the reaction computes, on a fighter that would otherwise have flown
FRONTAL; the bomber re-choice tick falls within N ticks of the message, where the control re-chooses later or not at all; the corvette's next kind
was DUMB where the control's seeded roll was not. The negative control should name which of these steps it expects to fail, and the plan should
check each claim against the code.

### 3. Blocking: the reinforcement Carrier is never inbound, so "Carrier … launches another squad" is not delivered (t10, t15)

- §2.10 says `carrier_reinforcement` has `engage_on_spawn` true and the carrier arrives "inbound". But the Carrier is in `BESPOKE_SCENES`, and
  `tether_for()` returns the all-default tether (not inbound) for every bespoke scene, whatever the definition says
  (`encounter_catalog.gd:33,112-115`).
- The carrier brain then builds an `AnchorIdle` and CRUISEs: it orbits `patrol_anchor` (`carrier_brain.gd:231-233,316-317`), which
  `_spawn_instance()` sets to the **parent** encounter's anchor (`encounter_director.gd:549`). It flies at 70 px/s (`carrier_config.tres:15`) and
  notices only inside 1,100 px (`:36`), but it is placed at least 1,200 px from the player.
- Hangars run only in SCREEN or PANIC (`carrier_brain.gd:618-629`).
- Unit re-engage wakes a calm member only on another member's calm → NOTICING / REENGAGE *transition* (`encounter.gd:237-255`). Survivors that are
  already fighting, or coming back from the new REGROUPING (not in `_TRIGGER_FROM`), produce none.

So step 7, and §2.16's "≈ 25–30 s" timeline, depend on unplanned geometry.

**Fix:** specify the mechanism and pin it with a row. Options: set the Carrier brain's existing `start_engaged` before `add_child()` for a
reinforcement spawn (then account for SCREEN's 900 px leash to `patrol_anchor` and for `engaged()` falling back to the 1,500 px proximity rule once
`anchor_idle` is null); or call `force_notice()` / `engage_inbound()` on its idle after the first tick; or let `tether_for()` honour
`engage_on_spawn` for a reinforcement. State the expected arrival and launch time (`first_launch_delay` 3.0 + `door_open_seconds` 0.8 after
SCREEN entry) and assert it in t10, not only in t15.

### 4. Blocking: the `ALLY_DAMAGED` waiver cannot make "Support repairs the wounded Fighter" happen in the strike group (t8, t15)

The waiver lifts only `min_ward_seconds`. `_update_selection()` still needs `threat_score(best) ≥ ward_switch_margin (1.3) × ward_score`
(`support_ship_brain.gd:364-375`, `support_ship_config.tres:23`), and `threat_score` = `score_value / (1 + d/600) × (1 + damage)` (`:308-314`). In
the strike group the Support's first ward will be the Bomber (`score_value` 80) or the Missile Corvette (70), but a Fighter scores only 25
(`fighter_config.tres:9`). Fighter A at 60 % health scores 35 × closeness, against the 104 × closeness it needs to replace the Bomber. It switches
only if it is about three times "closer" (e.g. the fighter on the player and the bomber 1,200 px or more away), which nothing arranges. §2.16
step 5 ("the Support's ward becomes fighter A") is therefore not delivered by design. §2.16's escape hatch (tune "a §8 number inside its stated
range") has no number for this, and t8's row passes only because it builds a two-candidate world where the margin happens to hold.

**Fix:** design the reaction so it actually redirects the ward. Examples: an `ALLY_DAMAGED` sender below an hp fraction becomes the ward,
bypassing the margin, for one selection; or a "recently damaged" term in `threat_score` while comms exist. Then add a t8 row with the strike
group's real `score_value`s (fighter vs bomber).

### 5. Blocking: the Razor reaction reads the player's facing, but the replay never sets it (t5, t15)

§2.5 keys the Razor reaction on `player facing · boost_direction < 0` and on a rear sector of ±60° about −facing. `TargetInfo.facing` is
`Vector2.UP.rotated(node.rotation)` (`target_info.gd:41`). The harness player is a bare `CharacterBody2D` whose rotation nothing changes
(`tests/helpers/enemy_ai_harness.gd:47-50`), and §2.16 scripts "velocity and position only". The turn-back is therefore never detected, and the
rear sector never moves.

Also note that in Open Space the real ship's rotation follows the mouse (`ShipTurnController`), not the travel direction, so "turned back" by
facing and by velocity are different events.

**Fix:** either script `rotation` in the replay as well, or define the turn-back and the blind side from the velocity history (the direction
before and after `boost_ended_at`), and say which.

### 6. Blocking: the swarm reaction sits in the wrong phase and has no defined "aim point" (t5, t15)

CLOSE_IN is a spiral round the player's *current* position (`mover.spiral(target.position, …)`, `swarm_drone_brain.gd:388`); it has no aim point
for `Steering.lead_target()` to replace. `lead_target()` returns a seek *velocity* toward the intercept, with no "+0.4 s" parameter
(`steering.gd:135-142`).

A player boosting away at 700 px/s also leaves `_reenter_radius()` within ticks, and the lead drops to APPROACH (`swarm_drone_brain.gd:375-376`).
APPROACH is a pure-pursuit corkscrew at `target.position` (`:302-303`), and that is where "the swarm predicts the new path" would be seen. As
written, the reaction rarely fires during a boost, and §2.16 checks only its counter.

**Fix:** apply the lead in APPROACH (and CLOSE_IN, if wanted) by centring the corkscrew or spiral on `target.predicted_position(t + SWARM_BOOST_LEAD)`.
Replace the "aim point is `lead_target()`" wording, and assert the predicted-point offset in t5 and t15.

### 7. Minor: the Mine Layer reaction contradicts the planner (t6)

For a moving player, `plan_pass()` **already** picks the LEAD form, "a LEAD line across the predicted track". FENCE is the form for a *standing*
player, "between the player and the layer" (`mine_layer_brain.gd:24-27,302-308`). "Use the fence form ahead of the predicted path" on
`PLAYER_BOOSTING` would replace the predictive line with a non-predictive one. The t6 row ("the next plan is the fence form and lies ahead of the
predicted path") cannot be met by the existing fence.

**Fix:** drop the reaction (the layer already closes the escape route), or make it a timing change: re-plan and leave REPOSITION / APPROACH now
with LEAD. Rewrite the row to match.

### 8. Minor: the handover-continuity rows cannot fail, and their velocity bound is wrong for some families (t12, t13)

`EnemyMover.step()` already caps every non-boost velocity change at `rate × delta` and every rotation change at `max_turn_rate × delta`
(`enemy_mover.gd:248-254,275-277`), so these rows test the mover, not the handover. The stated bound is also too tight: `rate` is `braking` when
slowing, so the bound must be `max(acceleration, braking) × delta`. Heavy Gunship braking 360 > acceleration 120; Ram Corvette 1600 > 500; most
NOTICING ticks request zero, i.e. braking. As written, those families fail legitimately.

**Fix:** use the correct bound, and add a criterion that can fail. Examples: no `boost()` within N ticks of NOTICING entry; the heading change
over NOTICING stays under X; or a deliberately snapping control profile that must fail the row.

### 9. Minor: REGROUPING is under-specified against `AnchorIdle.update()` and `Encounter` (t7)

- `update()`'s RETURNING branch re-notices on `perceive_radius` (`anchor_idle.gd:231-232`), so a regrouping member near the player would end its
  regroup on the next tick unless REGROUPING suppresses that.
- `Encounter._ENGAGED_LIFECYCLES`, `_CALM_LIFECYCLES` and `_TRIGGER_FROM` (`encounter.gd:27-35`) do not say where REGROUPING belongs. If it is not
  "engaged", an all-regrouping encounter reads `engaged()` false for 2.5 s: the `PLAYER_BOOSTING` sensor stops, threat moves between budget terms,
  and the Salvage event's "nothing engaged" gate opens.

**Fix:** state REGROUPING's membership in those three lists and its perceive behaviour, with rows.

### 10. Minor: shared files are edited by tasks with no dependency between them (t2/t13, t4/t5/t6/t8 vs t12/t13, t9/t10 vs t14)

The idle branch (t11 → t12 → t13 / t14 depends only on t1) and the comms branch (t2 → …) edit the same files without ordering:

- `EncounterDirector._adopt()`: t2 (comms hand-out) and t13 (`idle_host`).
- `support_ship_brain.gd`: t8 and t13. Carrier files: t8 and t13.
- `fighter_brain.gd`: t4 and t13. `swarm_drone_brain.gd`: t5 and t13.
- `sniper`, `bomber`, `mine_layer` and `missile_corvette` brains / configs: t5 / t6 and t12.
- `enemy_brain.gd`: t13 and t14.
- `encounter_catalog.gd` / `encounter_director.gd`: t9 / t10 and t14.
- Test files (`test_sniper.gd`, `test_support_ship.gd`, `test_carrier_hangars.gd`): several of the above.

On a single working branch this is a deterministic-order problem, not a merge problem. But each task's "existing rows green unedited" is then
checked against an arbitrary set of the other branch's changes. If the board can run tasks concurrently, it is a conflict.

**Fix:** make t11 depend on t8 (or t10), or add the specific edges (t12 after t5, t6; t13 after t2, t4, t5, t8; t14 after t10).

### 11. Minor: t9 needs a field that t10 adds (t9, t10)

The §2.9 table gives `strike_group` a `reinforcement = carrier_reinforcement`, and t9 adds `EncounterCatalog.carrier_reinforcement()`. But
`EncounterDefinition.reinforcement` is t10's (§2.10), and t9 does not list §2.10.

**Fix:** either t9 adds the field (and lists §2.10's first bullet), or t10 wires `strike_group.reinforcement`. Say which.

### 12. Minor: t15's `planSections` lack §2.2 (t15)

The replay relies on `comms.record`, `comms.log`, `reactions(type)` and `note_reaction`, all defined only in §2.2.

**Fix:** add "2.2".

### 13. Minor: the 64-seed roll-frequency row is likely to fail on an arbitrary seed set (t9)

With weights 0.5 / 12.75 and 0.25 / 12.75:
- P(a 0.5 id never appears in 64 rolls) ≈ 0.08;
- P(`strike_group` never appears) ≈ 0.28;
- P(every new id appears) ≈ 0.4.

The row invites seed-shopping.

**Fix:** a roll is one `randf()`, so run thousands of rolls once and assert each id's frequency within a stated tolerance of its weight share,
plus "§19 four ≥ 60 %".

### 14. Minor: the idle-tier "same notice tick ± 0" row is not justified (t14)

The throttled ship's position differs from the unthrottled one (the plan itself allows 12 px). A player closing at 900 px/s moves 15 px per tick,
so the notice tick can legitimately differ by one.

**Fix:** assert "no later than control + 1 tick", or pin both runs to the same position (e.g. a stationary idle request). Also state that the tier
changes the motion of every hub ship (every hub tether gets `idle_tier`), and which Ph13 hub rows were checked against that.

### 15. Minor: two §18.5 / R10 items are dropped without being listed (t12, t16)

- R10's "inspect nearby debris" (IDEAS §18.5, `1-context.md` R10) does not exist in `razor_drone_brain.gd` and is marked "done (Ph2)" in §7.
- "Slow orbit around a station" is reinterpreted as the Carrier ring. The research's option of anchoring a ring on a structure (derelict site /
  `EncounterObjective`) is not discussed.

**Fix:** build them, or list both in §2.18 with a reason.

### 16. Minor: `PLAYER_BOOSTING` needs the player node, which `Encounter` does not have (t3)

`Encounter.tick()` receives a `TargetInfo`, a snapshot that holds no node reference (`target_info.gd:1-5`), so it cannot ask `cruise_speed()`.

**Fix:** say how the director passes the cruise speed (e.g. reads it once per tick from the player node in `EncounterDirector.tick()`). Also
`IdleProfile`'s `cruise` argument is undefined: is it the config's `max_speed`? The BURSTS SURGE of 1.6 × cruise is then above `max_speed` and gets
clipped.

### 17. Minor: two fighters in one squad can be sent down the same lane (t4)

The boost and bomber reactions pick a flank side from each fighter's own position and run *before* the squad role (§2.4). Both fighters of a pair
can get the same `FLANK_*`, and the LEAD loses FRONTAL. Lane separation is only built into role-shaped FLANK_RIGHT (`fighter_brain.gd:589-593`).

**Fix:** keep the role side for squad members (a reaction changes only lead time / timing), or give the second reactor the opposite side as the
`TARGET_MARKED` claim does. Add a separation row with comms on.

# Plan review — round 2 (2026-12-08)

VERDICT: CHANGES_REQUESTED

Reviewer: independent subagent, round 2. Read the revised `3-plan.md` (revision 2, §9), `1-context.md`, `2-research.md`, round 1 above, `tasks.json`,
`CLAUDE.md`, `tests/README.md` → *Gate time*, `DECISIONS.md` (Phase 13 as built, the Phase 14 section), and the code at `77f7884`:
`carrier_brain.gd`, `carrier_hangars.gd`, `carrier_config.tres`, `support_ship_brain.gd` / `_config.tres`, `fighter_brain.gd`,
`swarm_drone_brain.gd`, `razor_drone_brain.gd`, `sniper_brain.gd`, `mine_layer_brain.gd`, `missile_corvette_brain.gd`, `anchor_idle.gd`,
`enemy_brain.gd`, `enemy_mover.gd`, `steering.gd`, `target_info.gd`, `base_enemy.gd`, `encounter.gd`, `encounter_director.gd`,
`encounter_catalog.gd`, `spawn_placement.gd`, `player_ship.gd`, `test_fighter_squad.gd`, `test_encounter_dynamic.gd`.

**Measurement taken for this review** (a `/tmp` copy, deleted afterwards; nothing in `/workspaces` edited). It used `test_fighter_squad.gd` alone,
uninstrumented. Baseline GUT `Time` was 39.55 s and 39.47 s. I then made **one call run twice**. The printed figures stayed byte-identical, so the
behaviour was identical. The extra seconds are the cost of that call across the whole file:

| Call doubled | GUT `Time` | Cost of the call |
|---|---|---|
| the mates' `predicted_track()` calls in `_slow_for_mates()` and `_slide_aside()` | 41.84 s | ≈ 2.3 s |
| `_mates()` | 41.31 s | ≈ 1.8 s |
| `_squad()` (`actor.get(&"squad")`) | 40.14 s | ≈ 0.6 s |
| REPOSITION's `_derive_pass()` | 42.60 s | ≈ 3.0 s |
| the fighter's own track in `_closest_on_horizon()` | 40.13 s | ≈ 0.7 s |

For scale, removing `_give_way()` outright (not bit-identical, and one test fails) gives 27.6 s.

The design is now right in every place round 1 questioned. The remaining problems fall into three groups:
- the budget arithmetic for t1;
- one cross-task contradiction (t8 against t10);
- one sensor detail (t3) that stops the §42 support step from ever firing.

All three are small edits to the plan.

## Round-1 findings

| # | Status | Evidence |
|---|---|---|
| 1 | partly | The `Hazards` lever is dropped (§2.18), the sum is right (15.9 s, itemised), `/tmp` is stated and t15's figure is derived. But the new lever is about half the target: see new finding 1. |
| 2 | resolved | Same-seed comms-off control for every step (A1–A11). A squad LEAD's role pass is FRONTAL with no comms (`fighter_brain.gd:639-647`, `_kind_for`), so A3 / A7 separate the runs. `approach_aim` is a production field in both runs, so A2 separates them too. |
| 3 | resolved | `_start()` enters SCREEN when `start_engaged` is set and leaves `anchor_idle` null (`carrier_brain.gd:228-230`). `_tick_hangars` is active in SCREEN with a player (`:628`). `_clock` runs from tick 1, so port due 3.0 + doors 0.8 = 3.8 s (`carrier_hangars.gd:88,95-112`). `_leashed()` round the spawn point reaches the 775 px band from D ≤ 1600 (`:341-346`). New conflict: new finding 2. |
| 4 | partly | The margin bypass is real (`_update_selection()` is skipped by a direct `_set_ward()`, `support_ship_brain.gd:364-375,402`). But see new findings 3 and 4: the §42 hits never post a value ≤ 0.75, and the ward reverts after 2 s. |
| 5 | resolved | Velocity-based "turned back" and rear sector. `TargetInfo.velocity` comes from `CharacterBody2D.velocity` (`target_info.gd:41-44`), which the replay scripts. P3 at 300 px/s < cruise 420 ends the boost after 0.5 s, which opens the window. |
| 6 | resolved | Lead applied in APPROACH, `corkscrew(pos, aim - pos, …)` (`swarm_drone_brain.gd:302-303`, `steering.gd:106`). Row asserts the offset against the control. |
| 7 | resolved | "Re-plan now". `plan_pass()` already switches FENCE → LEAD on a moving `v_bar` unless frozen (`mine_layer_brain.gd:292-318`), so REPOSITION → APPROACH plus unfreezing is the only lever, and the plan uses exactly that. |
| 8 | resolved | Bound is `max(acceleration, braking) × delta` (`enemy_mover.gd:248-254`). Rows 1–2 can fail, and the snapping stub is the negative control. |
| 9 | resolved | REGROUPING suppresses perceive in the RETURNING branch (`anchor_idle.gd:229-232`), is in `_ENGAGED_LIFECYCLES` only (`encounter.gd:27-35`), and `force_notice` / `notify_damaged` are no-ops on it. Every non-bespoke family routes RETURNING through `EnemyBrain.return_home()`. Committed phases are respected (ram `:305`, corvette `:264`, sniper `:255`, swarm `:583`, fighter bursts). |
| 10 | resolved (files) | Every pair of tasks that edits one file is now ordered (checked against the §3 file lists). A behavioural edge is still missing: new finding 2 (t8 ↔ t10). |
| 11 | resolved | t10 owns `reinforcement` and the wiring. |
| 12 | resolved | t15 lists 2.2. |
| 13 | partly | 10 000 draws from one seed, but ±0.01 is not "≈ 5 σ for every id": new finding 8. |
| 14 | resolved | "≤ control + 1 tick". The hub files are named. |
| 15 | resolved | Both items are in §2.18 with reasons; R9 / R10 are corrected. |
| 16 | resolved | `player_ship.gd:483` `cruise_speed()` returns `max_speed`. The director reads it once per tick. Profile speeds are the RING line's own caps (`mover.orbit(…, config.max_speed / relocate_speed / cruise_speed())` checked in all six brains). |
| 17 | resolved (pairs) | Role side kept and the LEAD gets the opposite flank, which is right for the shipped pairs (`SHOOTER_SQUAD_SIZE` 2). A trio can still double up under a mark: new finding 5. |

**14 resolved, 3 partly (1, 4, 13), 0 not resolved.**

## New findings

### 1. Blocking: t1's named levers are worth about 4 s, not ≥ 8 s, and t1's own criterion then stops the phase (t1; every allotment)

`3-plan.md` §2.15, "t1's levers", item 1 estimates ≈ 8 s from three things:
- sharing a mate's `predicted_track()`;
- the `_squad()` / `_mates()` lookups;
- REPOSITION's repeated `_derive_pass()`.

The estimate works from shares of an instrumented profile, which the plan itself says are inflated by the timers. The doubling measurement above
gives each one's real cost in `test_fighter_squad.gd`:
- **Mate tracks: ≈ 2.3 s in total.** Sharing them across askers removes at most one half (V3) to three quarters (W5) of that, so ≈ 1.2–1.7 s.
- **`_mates()`: ≈ 1.8 s.**
- **`_squad()`: ≈ 0.6 s.**
- **REPOSITION's `_derive_pass()`: ≈ 3.0 s, but it is called once per tick, not repeatedly** (`fighter_brain.gd:1027`). Its inputs (own position,
  the lead from distance) change every tick, so a memo keyed on inputs (README rule 4) never hits.

So the named levers come to **≈ 3–4 s**, plus a proportional ≈ 0.5 s from `test_level1_fighter_fire_density.gd`. Lever 2 (the probes) gave ≈ 1 s
in Ph12 t1. t1's acceptance says ESCALATE when 228.3 − freed + 15.9 > 237, which needs ≥ 7.2 s freed, so the likely outcome is that **the phase
stops at its first task**.

The 15.9 s is itself conservative:
- t15's 8.0 s uses 0.38 ms per ship-tick, while §2.16 notes a bare fighter tick is ≈ 45 µs.
- Most hand-ticked allotments in Ph12 / Ph13 landed well under their figure.

The up-front projection is therefore the wrong gate.

**Fix:**
- Restate t1 with the measured figures. Target what rule 4 can honestly give, ≥ 4 s. It may add further bit-identical work, such as pruning
  `_closest_on_horizon()` once a step's partial minimum can no longer change `best_k`.
- Drop the "projection after mean + 15.9 s > 237 → ESCALATE" criterion and rely on the per-task 237 s / 1.5× allotment checks, which every task
  already carries.
- Have t15's own plan measure the replay before it commits to its size (it is `large`, so it gets its own review).
- Alternatively, put the choice to the owner now (owner choice 1): either "accept ≈ 4 s from t1 and a measured t15", or "a smaller acceptance replay".

### 2. Blocking: the reinforcement Carrier reads the stale `FORMATION_BROKEN` and launches at ≈ 0.8 s, not 3.8 s (t8, t10, t15)

How the conflict arises:
- §2.8 (t8): on `FORMATION_BROKEN` the Carrier pulls its earliest-due hangar to `due = min(due, clock)`.
- §2.3: `FORMATION_BROKEN` is posted inside `Encounter.tick()` and flushed at its end. It lives 5.0 s.
- §2.10: `_tick_reinforcements()` runs after the encounters' ticks in the same director tick, and spawns the Carrier with `comms` already set.
- §2.2: a brain's read cursor starts empty, so `inbox()` returns every live message.

So the Carrier's first tick reads the 0-s-old `FORMATION_BROKEN` and sets port `due = 0`. Its doors open at once and it **launches at 0.8 s + 1 tick**
(`carrier_hangars.gd:104-112`). That contradicts:
- t10's acceptance, "port LAUNCH at 3.8 s ± 1 tick";
- t15's A11;
- DECISIONS ("first launch 3.8 s after spawn").

t10 depends on t9 and t7 but **not on t8**, and does not list §2.8, so whichever of the two lands second goes red.

**Fix:**
- Specify in §2.2 that a brain handed a channel starts its read cursor at the channel's current `seq`. It reads no history, which is also right
  for adopted hangar children.
- Make t10 depend on t8 and list 2.8.
- Add a t10 row: the reinforcement carrier's first launch is not pulled forward by the `FORMATION_BROKEN` that summoned it.

The other choice is to keep the history read and change t10 / A11 / DECISIONS to ≈ 0.8 s.

### 3. Blocking: the §42 wound never posts an `ALLY_DAMAGED` at or below 0.75, so A9 cannot happen (t3, t15)

- §2.3 coalesces `ALLY_DAMAGED` to "at most 1 per member per `DAMAGE_COALESCE` 0.5 s". t3's row ("a 10-hit/s stream posts ≤ 2 per second") pins
  leading-edge suppression.
- §2.16 P4 wounds the fighter (max 60 HP) with **three hits 0.2 s apart for 40 % in total**:
  - hit 1 posts value 0.867;
  - hits 2 (0.733) and 3 (0.60) fall inside the same 0.5 s window and are dropped.
- The Support reacts only to `value ≤ 0.75` (§2.8).

So in the comms-on run the support never switches, and A9 fails by construction. t8's row passes because it delivers one 60 % hit.

**Fix:**
- Specify a trailing post: when a window closes with a newer, lower fraction pending, post that value. Add a t3 row: three hits 0.2 s apart post
  0.867 and then 0.60 at +0.5 s.
- Or space P4's hits ≥ 0.5 s apart.

### 4. Minor: the Support's direct switch reverts after `min_ward_seconds` before a repair is guaranteed (t8, t15)

- `_set_ward()` resets `ward_held_for` and `_repair_clock` (`support_ship_brain.gd:418-421`).
- A repair needs 1.5 s of *supporting* time, which requires being within `beam_range` 380 px (`:334-344,605-611`).
- From 2.0 s, `_update_selection()` returns to the Bomber when 80 / (1 + d_b/600) ≥ 1.3 × 35 / (1 + d_f/600). With the fighter at 300 px from the
  player, that holds for any bomber within ≈ 980 px of the player.

So unless the support starts within ≈ 0.5 s of beam range of a fighter that is flying passes, it flips back before any repair lands. t8's row ("a
repair lands within follow-in + `repair_period`") and A9 ("health rises within 4 s") depend on luck.

**Fix:** hold a damage-switched ward until one repair lands or `damaged_ward_hold` (say 4 s) passes, then apply the normal rules. Add a t8 row with
the support starting more than 380 px from the fighter.

### 5. Minor: in a squad of three a LEAD's `TARGET_MARKED` claim can share a lane with its own flank (t4)

§2.4 says the LEAD's preferred side is "opposite its mate". With two flank mates that side is undefined, and claim order is tick order. Suppose:
- the LEAD claims +1 first;
- FLANK_LEFT claims second and gets −1;
- FLANK_RIGHT is refused and keeps its role pass.

Then the LEAD (now flying FLANK_RIGHT, lane `pass_offset + flank_lane_gap` because it is role-shaped, `fighter_brain.gd:589-593`) and FLANK_RIGHT fly
the same lane. t4 row 1 uses a trio.

**Fix:** a LEAD whose squad has both flanks manned never claims (the two flanks take the slots). Add a separation row for the trio.

### 6. Minor: a reaction that arrives mid-pass is cleared before it is used (t4, t15)

- §2.4 sets `_reaction_*` on reading the message and clears it in `_complete_pass()`.
- A `PLAYER_BOOSTING` read while the LEAD is in RUN_IN / EXTEND (latched) is therefore wiped by the completion of *that* pass, before the TURN
  derivation that should use it.
- If instead it is read only when unlatched, its 1.5 s ttl can lapse during a 2–3 s pass.

A3 / A7 then rest on seed choice.

**Fix:** a reaction persists until the first unlatched `_derive_pass()` consumes it, bounded by the message ttl + one pass. It is cleared at the
completion of the pass that used it.

### 7. Minor: A10's "every non-bespoke survivor REGROUPING the next tick" over-claims (t15)

`regroup()` is a no-op from IDLE / RETURNING / SEARCHING / LEASHED (§2.7). After a 700 px/s boost, a survivor can be SEARCHING (lose radius ≈ 1300 px).

**Fix:** assert it for every survivor whose lifecycle was NOTICING / VISIBLE / FAR / REENGAGE at the break, and that there are ≥ 3 of them on the
pinned seed.

### 8. Minor: the roll-frequency tolerance is ≈ 2.2 σ for `scout`, not 5 σ (t9)

`scout` has weight 4.0, a share of 0.314. At n = 10 000, σ = 0.0046, so ±0.01 is 2.2 σ (≈ 3 % failure chance). `sniper_ambush` and `heavy_patrol`
(share 0.157) sit at 2.7 σ. The claim "≈ 5 standard deviations for every id" holds only for the new 0.5 / 0.25 ids.

**Fix:** use a per-id tolerance of `5 × sqrt(p(1−p)/n)`, or 100 000 draws (≈ 0.2 s).

## What does not need changing

- Dependencies and `planSections` were otherwise checked against every task's file list. Every heading cited exists.
- Complexities fit (t1, t13, t14 and t15 are `large`, so they get their own plan and review).
- No new code reinvents existing machinery: `Steering.regroup` / `ring_slot`, `EnemyMover.regroup`, `SquadController.role_of`,
  `force_next_kind` / `_forced_kind`, `TargetInfo.predicted_position` and the carrier's own `start_engaged` all exist and are reused.
- The single-writer, accumulated-delta and `TargetInfo` rules hold.
- The three blocking fixes above are each a paragraph of plan text plus one dependency edge, so round 3 should be short.

# Plan review — round 3 (2026-12-08)

VERDICT: CHANGES_REQUESTED

Reviewer: independent subagent, round 3. I read the following:
- planning documents: revision 3 of `3-plan.md` (§9, §10), `1-context.md`, `2-research.md`, `tasks.json`, rounds 1 and 2 above, the Phase 14 section of
  `DECISIONS.md` and `CLAUDE.md`;
- code at `f52a278`: `fighter_brain.gd`, `fighter_config.tres`, `support_ship_brain.gd`, `support_ship_config.tres`, `carrier_brain.gd`,
  `carrier_hangars.gd`, `carrier_config.tres`, `squad_controller.gd`, `anchor_idle.gd`, `enemy_brain.gd`, `enemy_mover.gd`, `encounter.gd`,
  `encounter_director.gd`, `encounter_catalog.gd`, `spawn_placement.gd`, `placement_context.gd`, `tests/README.md` → *Gate time*.

**Measurements for this review.** Both ran in a throw-away copy of the tree under `/tmp`, with GUT `-gtest` on two scratch files. The copy was deleted
afterwards, and nothing in `/workspaces` was touched except this file.
- **(a) Fighter pass cycle.** A real two-fighter squad (`v_formation(2)`, `start_engaged`, long budget) was hand-ticked at 1/60 s for 60 s against a
  holding Open Space harness player, on 3 seeds × 3 spawn points. I recorded the LEAD's phase every tick:
  - **from mid-RUN_IN to the next RUN_IN entry: 8.82–8.93 s** (15 passes);
  - **from TURN entry to the next RUN_IN entry: 6.85–6.97 s**;
  - a solo fighter: 9.1–10.7 s and 7.2–8.7 s.
- **(b) Support switch.** A real Support Ship with a real Fighter (36 / 60 HP) held 300 px from the player, and a real Bomber 600 px from the player.
  The test called `_set_ward(bomber)` then `_set_ward(fighter)` at t = 0, from three starting points 600 px from the fighter, on 5 seeds:
  - **in `beam_range` at 1.03–1.28 s**, so with the hold the first repair lands at ≈ 2.53–2.78 s;
  - with today's code (no hold) the ward returns to the bomber at **2.033 s** on every seed.

## Round-2 findings

| # | Status | Evidence |
|---|---|---|
| 1 | resolved | **Allotments.** §2.15 now uses the measured lever costs, and the sum is right: 0.3+0.5+0.8+0.8+0.6+0.4+0.8+0.6+0.8+0.2+0.8+0.8+0.5 = 7.9 s, plus 4.5 s for t15 = 12.4 s. **Landing figures.** 228.3 + 7.9 = 236.2 s; 228.3 − 4 + 12.4 = 236.7 s. **The projection escalation is gone.** t1 ends DONE with whatever it measures. **What happens if t1 frees under 4 s and t15 cannot fit?** t15 measures a prototype first, then builds the full replay or fallback A / B. If even B cannot fit, it escalates with figures (owner choice 1). That is a decision for the owner, not a stall. The levers exist (`fighter_brain.gd:1478, 1725, 1795, 1813, 1858, 1904`). The margin is thin (see minor finding 7). |
| 2 | resolved | **Read floor.** The setter floors the read cursor at `last_seq`, outbox included (§2.2), and t2 row 10 has a negative control. **Dependency.** t10 now depends on t8 and lists §2.8. **Carrier timing, checked against the code:** `_start()` enters SCREEN when `start_engaged` is set (`carrier_brain.gd:228-230`); `_tick_hangars` is active in SCREEN with a player (`:628`); `bay.due` = `first_launch_delay` 3.0, plus `starboard_launch_delay` 4.0 for the starboard bay (`carrier_hangars.gd:88`); OPENING launches at `door_time ≥ door_open_seconds` 0.8 (`:104-107`). So port LAUNCH is at tick 228 = 3.8 s, and starboard at 7.8 s. **Adoption.** The children launched later reach the parent encounter through `_on_orphan` → `LAUNCHED_BY_META` → `encounter_of(launcher)` (`encounter_director.gd:578-589`), not through the capture, and they get the floor in `_adopt()`. **Placement.** The parent's own anchor is in `other_anchors` (`:337-340`, separation 1200 px). At least one of `find()`'s 8 fallback bearings at 1300 px always clears it, so the spawn still succeeds in the same tick. |
| 3 | resolved | **Hit fractions.** 60 HP (`fighter_config.tres:7`), 8 HP per hit: 0.867 / 0.733 / 0.600. The leading post is above 0.75. The trailing post carries 0.60 at +0.5 s. **Rate.** At most 2 posts per member per second. **No i-frames.** `Health.invincibility_frames_enabled` defaults to false (`health.gd:17`), so hits 0.2 s apart all land. **Cooldown.** The support stamps its cooldown only when it switches, so the 0.867 post does not consume it. |
| 4 | resolved (design) | **Hold.** It skips `_update_selection()` (`support_ship_brain.gd:169-170`), while `_ward_still_valid()` (`:165`) still ends it on a lost ward. `repaired` (`:48, 619`) is the "repair landed" event. `is_candidate()` accepts the support's own claimed ward (`:398-404`). **Margin arithmetic.** 80 / (1 + d/600) ≥ 1.3 × 23.3 holds for d ≤ 982 px. **Control.** Measurement (b) confirms the no-hold control returns to the bomber at 2.03 s. Its t8 row's 2.5 s check point is tight: minor finding 2. |
| 5 | resolved | **Roles.** `_reassign()` gives a trio LEAD + FLANK_LEFT + FLANK_RIGHT by side (`squad_controller.gd:226-239, 282-289`), so "both flanks manned" is well defined. Pair + solo claim order: minor finding 3. |
| 6 | **not resolved** | **What is right.** The latch model matches the code: `_latched` is set in `_enter_run_in()` (`fighter_brain.gd:904-906`), cleared in `_complete_pass()` (`:674-676`) and `_enter_calm()` (`:504`), and `_kind_for()` runs on every unlatched `_derive_pass()` (`:568-576`). **What is wrong.** `REACTION_HOLD` 4.0 s, counted from the read, is about half the real unlatched interval, so the reaction expires before the pass it should shape: blocking finding 1. |
| 7 | resolved | **Lifecycles.** A10 asserts REGROUPING only for the four engaged lifecycles, and needs at least 3 of them. `regroup()` is a no-op elsewhere. This matches `AnchorIdle.lifecycle()` (`anchor_idle.gd`, `lifecycle()`) and `_ENGAGED_LIFECYCLES` (`encounter.gd:27-30`). |
| 8 | resolved | **Tolerance.** `_roll_dynamic()` is one `_rng.randf()` per roll with no filtering (`encounter_director.gd:511-525`). The §19 weights are 4 + 2 + 2 + 1 = 9.0 (`encounter_catalog.gd:182-198`) and the total is 12.75. 5σ at n = 10 000 gives ±0.0232 / ±0.0182 / ±0.0097 / ±0.0069, as stated. The §19 four sit 23σ above 0.60. |

**7 resolved, 0 partly, 1 not resolved (6).**

## New findings

### 1. Blocking: a fighter reaction usually expires before the RUN_IN it should shape; a mark claim lapses the same way (t4, t15)

`3-plan.md` §2.4 (lines 215-221) does two things:
- it expires a pending reaction "that no unlatched derivation has latched" `REACTION_HOLD` 4.0 s **after it was read**, justified as "a 1.5 s
  message ttl plus one 2–3 s pass";
- it clears a `TARGET_MARKED` claim "at expiry when no pass is latched" (mark ttl 3.0 s, plus one refresh).

The real interval is much longer. Measurement (a) gives a two-fighter squad LEAD:
- **≈ 8.9 s from mid-RUN_IN to its next RUN_IN latch;**
- **≈ 6.9 s from TURN entry.**

The interval comes from:
- EXTEND (`EXTEND_MAX_SECONDS` 1.5, `fighter_brain.gd:102`);
- TURN (up to `TAU / turn_rate`, `:983-991`; `turn_rate` 1.8);
- the REPOSITION path (`reposition_max` 3.0);
- the squad hold at S (`lead_wait_max` 3.5, `_tick_hold` `:1096`).

Consequences:
- **Row 10 fails as written.** Its reaction is read mid-RUN_IN; it expires during REPOSITION; the LEAD's S jumps back from the flank to FRONTAL; the
  RUN_IN that latches is the control's. So "the pass derived next … is the flank opposite its mate … cleared at the completion of the reacting pass"
  fails.
- **Even a read in TURN expires before it latches.** Roughly only reads made in the last 4 s before a RUN_IN ever shape a flown pass, and the LEAD
  visibly dithers between two stations.
- **The mark behaves the same way.** The pair LEAD is the only fighter whose pass a `TARGET_MARKED` actually changes (flank members keep their role
  flank). Its claim is cleared mid-REPOSITION when the mark expires.
- **The replay hides it.** §2.16 A3 checks the *derived* kind, so it passes while the flank is never flown, which delivers §42's "fighters turn for a
  flank" falsely. A7 ("each flying the flank on its side") then depends on seed choice, which is exactly what round 2's finding 6 warned of.

**Fix (plan text, §2.4 and §8; t4 rows):** let the clock run only while the reaction has never been applied.
- A reaction read while latched waits; the first unlatched `_derive_pass()` that uses it *adopts* it.
- An adopted reaction persists until the RUN_IN it shapes latches and that pass completes.
- It is cleared earlier only by `_enter_calm()`, DISENGAGE, or a role change that makes it illegal.
- The safety bound is measured, not judged: e.g. `REACTION_HOLD` ≥ 12 s from the read, against the measured ≈ 8.9 s.
- A claim granted while the mark lives shapes every unlatched derivation, and the first pass that latches after the grant even if the mark expired
  meanwhile. It is cleared when that pass completes.

Add a t4 row: a pair LEAD that reads a boost mid-RUN_IN flies the flank opposite its mate on its **next RUN_IN latch** (≈ 9 s later on the measured
layout), and the control flies FRONTAL. Make A3 / A7 assert the kind at the RUN_IN latch, not at derivation. Fix row 11 to the new rule. Correct §8's
`REACTION_HOLD` basis.

### 2. Minor: the t8 hold row is checked at 2.5 s, only 2–17 ticks before the first repair can end the hold (t8)

§2.8's row asserts at 2.5 s that "the ward stays the fighter". Measurement (b) puts the support in `beam_range` at 1.03–1.28 s, so the first repair lands
at ≈ 2.53–2.78 s. A repair ends the hold, and the margin test then returns to the bomber at once (`support_ship_brain.gd:364-375`; the no-hold build does
so at 2.033 s).
- A support that starts moving, or one jink draw, can bring the repair before 2.5 s, and the row fails on a correct build.
- §2.8's "≈ 2.7 s" works the 0.4 s acceleration in as extra time rather than as distance covered (≈ 1.0 s to range, not 1.2 s).

**Fix:** check the hold at 2.2 s, after the control's 2.03 s switch-back and before any repair can land. Alternatively assert "ward == fighter on every
tick from 2.0 s until the first `repaired(fighter)`". Or start the support ≥ 800 px from the fighter (still inside `ward_search_radius` 900).

### 3. Minor: `claim()`'s "second gets the opposite of the first" can give a squad FLANK the side opposite its role (t4)

§2.2 `claim()` grants the second claimant the opposite of the first. With a solo fighter, or a fighter from another squad, claiming first:
- a FLANK_LEFT member can be granted +1;
- §2.4 says a FLANK member never changes side, and does not say what it does with that grant;
- t4 row 1 ("the solo is refused, third claimant") holds only if the solo ticks last.

**Fix:** a squad FLANK claims with a *required* side, and `claim()` refuses a mismatch without spending a slot. Or a FLANK takes `_reaction_lead` only
and never claims. Add the solo-first order to row 1.

### 4. Minor: the breach pass and role changes are not covered by the reaction seam (t4)

**Breach pass.** `_begin_breach_pass()` (`fighter_brain.gd:727-747`) sets a FRONTAL pass and enters RUN_IN without calling `_kind_for()`. Under the
latch rule, a pending reaction would be marked latched and then cleared by a pass it never shaped.

**Role change.** `_reassign()` can turn a LEAD into a FLANK (when a member leaves, `squad_controller.gd:217-239`). Its pending LEAD reaction is then
consulted in `_kind_for()` *before* the squad role, which breaks the side rule.

**Fix:** set `_reaction_latched` only when the latched `pass_kind` came from the reaction. Re-check the role inside `_kind_for()` before applying a
reaction kind. Add one row for each.

### 5. Minor: receivers that react in one phase only can consume a live message at phase entry (t5, t6, t8)

`inbox()` advances the cursor only when it is called. The plan's receivers read only in their reacting phase:
- the sniper in RELOCATE;
- the bomber in APPROACH;
- the mine layer in REPOSITION / APPROACH;
- the corvette in HOLD_ARC.

So a message posted earlier and still live (ttl 1.5–5 s) is acted on when the phase is entered. For example, a sniper entering RELOCATE settles at once
on a swarm WINDUP posted during its BREAK_CONTACT, wherever the break left it. The boundary rows ("a message in RUN / LAY / TELEGRAPH changes nothing")
then say nothing about the next phase.

**Fix:** say whether a receiver drains its inbox every tick and reacts only to messages read in the phase (recommended), or reacts to a live backlog on
entry. Add one row per family for "posted in the previous phase, still live at entry".

### 6. Minor: P4 can pick the fighter that is already the support's ward (t15)

P4 picks "the live fighter the support's `is_candidate()` accepts, nearest the support". `is_candidate()` accepts the support's own claimed ward
(`support_ship_brain.gd:398-404`), and FOLLOW keeps the support 150 px from that ward (`follow_distance`). So if the first ward happens to be a fighter,
P4 wounds it:
- the comms-on switch is a no-op ("not the current ward");
- A9's control claim "ward ≠ that fighter for ≥ 2.0 s" fails.

**Fix:** P4 excludes the support's current ward, and holds or fails as it already does when no other fighter qualifies.

### 7. Minor: the "236.2 s even with none" margin is under the run noise, and there is no stated path for it (t1, t13, t14)

**The arithmetic.** With t1 freeing ≈ 0 s, t2–t14 land at 236.2 s on the 228.3 s baseline. A two-run mean carries ≈ ±1.4 s, and the Phase 13 close read
232.1 s. So t13 or t14 can pass 237 on noise alone.

**What the plan says.** The per-task rule makes the task escalate. That is a defined stop, but the plan calls it "under the line either way" and gives
the owner nothing to decide in advance.

**Fix:** state that if t1 frees under ≈ 2 s, t2–t14 may continue to a 240 s two-run mean and t15 takes the shortfall. Or put that under owner choice 1
now.

### 8. Minor: the replay's event log must not print unconditionally (t15)

t15 says "Log `comms.log`, `phase_changed` and `door_changed` with tick numbers". Two runs of 10+ ships would put thousands of lines into a gate output
that must stay under 1 MiB (currently ≈ 457 KB).

**Fix:** print the log only on a failing assertion or under `OS.is_stdout_verbose()`, and keep only one summary `gut.p` line per run.

## What does not need changing

- **Dependencies and `planSections`** were re-checked against every task's file list.
- **Edges added since round 2.** t10 after t8 (with §2.8); t13 after t10; t15 lists §2.2. They are right, and every heading cited exists.
- **Complexities.** t1, t13, t14 and t15 are `large` (each gets its own plan and review); the rest are `medium`.
- **Reuse.** Nothing reinvents existing machinery. The carrier's own `start_engaged` and the `repaired` / `ward_changed` signals are reused.
- **Rules.** The single-writer, accumulated-delta and `TargetInfo` rules hold.
- **The fix for finding 1 is plan text only.** It needs §2.4's lifetime paragraph, one §8 row and three t4 rows; no task, edge or file changes.

# Plan review — round 4 (2026-12-08)

VERDICT: CHANGES_REQUESTED

Reviewer: independent subagent, round 4. I read the following:
- planning documents: revision 4 of `3-plan.md` (§11, and every section it touches), `tasks.json`, round 3 above;
- code at `c20c012`: `fighter_brain.gd`, `fighter_config.tres`, `squad_controller.gd`, `anchor_idle.gd`, `enemy_brain.gd`, `encounter_catalog.gd`,
  `support_ship_brain.gd`, `support_ship_config.tres`, `tests/integration/test_fighter_squad.gd`, `tests/helpers/enemy_ai_harness.gd`.

**Summary.** Revision 4 fixes 7 of the 8 round-3 findings cleanly. The new reaction lifetime ("spent at the RUN_IN latch it shaped") matches the
fighter code and works for the case it was measured on: a player who holds still. It does not hold up in the scenario it exists for, the §42 boost.
- The boost itself can drop the pair out of combat into SEARCHING.
- The P5 support kill puts every fighter into REGROUPING.
- Both paths go through `_enter_calm()`, which clears the slot.
- The first latch after the boost is often a breach pass.
- The fighters' pass cycle under the §42 player script is 10–12.5 s, not 7–9 s, and twice it went past the 16 s bound.

So A3 / A7 can fail on a correct build, and row 15 cannot detect any of this. That is one blocking finding; the rest are minor. Every fix is plan text.

**Measurements for this review.** These ran in a throw-away copy of the tree under `/tmp`, through GUT `-gdir` on one scratch file. The copy was
deleted afterwards, and nothing in `/workspaces` was touched except this file.
- **Set-up.** A real two-fighter squad (`v_formation(2)` through a real `WaveManager`, `start_engaged`, a 600 s budget) in the Open Space harness,
  hand-ticked at 1/60 s exactly as `test_fighter_squad.gd` does it. There is no `AnchorIdle` (a wave spawn has none), so SEARCHING is inferred from
  distances.
- **Player script.** The player holds until `tb`, then follows the §2.16 P2 / P3 script: a boost at H × 700 px/s for 1.5 s and H × 420 px/s for 1.0 s,
  where H is perpendicular to the direction from the player to the squad. It then turns back at −H × 300 px/s for 4 s, then holds.
- **Runs.** `tb` ∈ {3.0, 4.5, 6.0, 7.5} s × 3 layouts (`PLAYERS[k]` / `OFFSETS[k]`, k = 0..2) = 12 runs, plus a control in which the player holds
  throughout.
- **What was recorded.** Every RUN_IN latch: tick, role, `pass_kind`, `_lead`, distance to the player, and whether it was a breach. A latch counts as
  a breach when `pass_start` equals the pre-tick position, which `_begin_breach_pass()` sets (`fighter_brain.gd:745`). Also recorded: the longest
  stretch in which each fighter, and both together, stayed beyond 900 px (`fighter_config.tres:51` `lose_radius`).

Results:
- **(a) The lead at every latch is 0.80 = `LEAD_MAX`, comms off.** That holds on all 48 latches recorded. At the latch the fighter is 440–741 px from
  the player, and `clamped_lead_time()` reaches `LEAD_MAX` from 240 px (0.8 × `max_speed` 300).
- **(b) From the boost to the LEAD's next latch that is not a breach:** 10.15, 12.5, 20.9, 12.4, 12.4, 8.7, 12.0, 11.8, 10.35, 10.3, 10.3 and 20.5 s.
  The control cycle is 9.7 s.
  - In 3 of 12 runs the LEAD's **first** latch after the boost is a breach (5.75–8.1 s after it).
  - In 2 of 12 runs the first non-breach latch is 20.5–20.9 s after the boost.
- **(c) Both fighters beyond 900 px together, longest stretch:** 2.47 s and 2.33 s (`tb` 6.0, layouts 0 and 1). That is longer than
  `TRACK_GRACE` 2.0 s (`encounter_catalog.gd:44`), so both would go to SEARCHING. In 7 of 12 runs one fighter alone spent more than 2 s out there.
- **(d) The seed changes nothing.** Seeds 100, 200 and 300 produced identical latches in every layout, so "3 seeds × 3 spawn points" is three
  samples.

## Round-3 findings

| # | Status | Evidence |
|---|---|---|
| 1 | **partly** | The mechanism matches the code. `_enter_run_in()` re-derives only when `_pass_prepared` is false, then sets `_latched` (`fighter_brain.gd:901-906`). `_begin_breach_pass()` sets `_pass_prepared` (`:746`), so "set `_pass_from_reaction`, spend at the latch" is implementable, and a breach latch is distinguishable. `_tick_hold`'s `HOLD_DRIFT_PX` check (`:1098`) sends a holding fighter back to a moved S, so the "no dithering" claim holds in REPOSITION. **But** in the §42 scenario the slot is cleared by `_enter_calm()` (through SEARCHING or REGROUPING) or starved by breach passes before it is flown, and the 16 s bound has no basis there: new finding 1. |
| 2 | resolved | §2.8 (lines 410-413) and t8's acceptance assert the ward on every tick from the switch until the first `repaired(fighter)`, and at 2.2 s: after the control's 2.03 s switch-back, before the measured 2.53 s first repair. `escort_hp_ratio` 0.35 (`support_ship_config.tres:38`) keeps a 60 % fighter out of ESCORT, so the row is reachable. |
| 3 | resolved | §2.2 line 145 gives two side slots. A required claim is refused without taking a slot. In all 3! orders the two grants are on opposite sides (checked by hand), and t4 row 1 runs both tick orders. A residual lane problem the rule does not cover is minor finding 3. |
| 4 | resolved | The breach latch does not spend the slot (§2.4 lines 238-239, row 13). `_kind_for()` re-checks the role on every derivation (lines 256-258, row 14). `_reassign()` re-sorts by distance to the hint on every membership change (`squad_controller.gd:216-246`), so both row-14 cases can be built. |
| 5 | resolved | For every task (lines 49-54) states the drain rule and its two exceptions. There are backlog rows for the sniper (t5), bomber, mine layer and corvette (t6), and support and carrier (t8), each with a positive twin. Fighter row 16 and the swarm drain row are present. tasks.json t5 / t6 / t8 carry them. |
| 6 | resolved | §2.16 P4 (lines 689-691) and t15's acceptance exclude the current ward. `is_candidate()` still bounds the pick to 900 px (`support_ship_brain.gd:289-305`). |
| 7 | resolved | The 239 s line is stated consistently in the summary, For every task (lines 76-79), §2.15 (lines 656-660), §5 risk 6, §8, and every t2–t14 description. t15 takes the shortfall. One wording point is in minor finding 5. |
| 8 | resolved | §2.16 (lines 714-717): one summary `gut.p` line per run; the full log only on a failing assertion or under verbose. |

**7 resolved, 1 partly, 0 not resolved.**

## New findings

### 1. Blocking: in the §42 boost the fighter reaction is cleared by `_enter_calm()` or starved by breach passes before its latch; A3 / A7 and row 15 cannot be relied on (t4, t7, t15)

Revision 4 makes a reaction live until "the RUN_IN latch it shaped", cleared earlier only by `_enter_calm()`, DISENGAGE, a role change, or
`REACTION_HOLD` 16 s (§2.4 lines 227-244). It was justified by the round-3 cycle for a player who holds still. In the scenario A3 / A7 assert, it
breaks in four places.

**(a) The boost drops the pair into SEARCHING.**
- `_tick_anchor_idle()` enters `Phase.RETURNING` for any `State.RETURNING` (`fighter_brain.gd:491-494`).
- `enter_phase(RETURNING)` runs `_enter_calm()` (`:372-373`).
- `AnchorIdle` reports `State.RETURNING` while SEARCHING. It starts searching after `track_grace` 2.0 s beyond `lose_radius` (`anchor_idle.gd:232-260`;
  `encounter_catalog.gd:44`, `_dynamic()` `:266`).
- `lose_radius` is 900 px (`fighter_config.tres:51`), and `hold_combat` ends once no squad member is inside it (`fighter_brain.gd:476-477`).
- Measurement (c): after a P2-style boost, both pair members stayed beyond 900 px for 2.33–2.47 s in 2 of 12 runs. So the slot read at P2 is wiped
  ≈ 2 s later, and the LEAD re-engages FRONTAL.

**(b) The P5 support kill clears it.**
- §2.7 makes REGROUPING report `State.RETURNING` (line 60), so every regrouping fighter also passes through `_enter_calm()`.
- P5 can come ≈ P2 + 4.5 s: 2.5 s of boost, a short P3, the 0.5 s trailing post, and a 1.5 s repair from a support already in beam range.
- The reacting latch comes ≈ 7–9 s after the boost by the plan's own figure, and 10–12.5 s by measurement (b).
- The "run continues past P6 until those latches" clause (line 697) does not help, because the slot is already gone. The LEAD's post-regroup latch
  flies FRONTAL in both runs, so A3 fails, and A7 fails the same way for a claim granted before the break.

**(c) The first latch after the boost is often a breach.**
- A3 asserts "at the squad LEAD's first RUN_IN latch after the message: `pass_kind` = the flank opposite its mate" (line 704).
- Row 13 makes a breach latch FRONTAL without spending the slot. Measurement (b) shows the LEAD's first latch after the boost is a breach in 3 of 12
  runs, because a player at 700 / 420 px/s outruns a 300 px/s fighter's REPOSITION deadline. A3 as written then fails on a correct build, and its
  control coincides.
- In 2 of 12 runs the first non-breach latch is 20.5–20.9 s after the boost. The 16 s bound drops the reaction before it flies.

**(d) The 16 s bound has no stated basis, and row 15 cannot see (a)–(c).**
- §8 (line 861) cites the composed ladder, but its own terms sum to 4.0 + 1.5 + 3.5 + 3.0 + 3.5 = 15.5 s **plus** the REPOSITION path. That already
  exceeds 16 s, and it leaves out TURN's peel (`PEEL_MAX_SECONDS` 2.5) and the unsettled hold (`UNSETTLED_WAIT_FACTOR` 2 × `lead_wait_max` 3.5 =
  7 s, `fighter_brain.gd:1124`). So 16 s is a typical-case bound, not a worst case.
- Row 15 (lines 304-305) re-measures a holding player with no `AnchorIdle`, where the seed does not matter (measurement d). It will report ≈ 7–10 s
  and pass, while the §42 player script gives 10–12.5 s with tails past 20 s.
- Risk 10's "≈ 7–9 s" (line 808) understates the delay the player will see.

**Fix (plan text; §2.4, §2.16, §8, t4 rows 13 / 15, t15):**
- Say whether a SEARCHING or REGROUPING calm keeps the slot. Recommended: `_enter_calm()` clears the slot only when the `AnchorIdle` lifecycle is IDLE,
  LEASHED, or a home-bound RETURNING. A slot surviving a SEARCHING → REENGAGE stays bounded by `REACTION_HOLD`.
- A3 / A7 assert at "the first latch not made by `_begin_breach_pass()`", and the control at the same.
- P4 starts only after the A3 latch and every A7 claimant's latch have happened (bounded by `REACTION_HOLD`), so the regroup cannot pre-empt them. Add
  the extra ticks to §2.16's cost.
- Row 15 adds the §42 player script (700 / 420 px/s boost, 300 px/s turn-back) on a director-spawned pair with its dynamic tether, and sets
  `REACTION_HOLD` from that maximum + 2 s.
- Correct the ladder sum in §8 and the 7–9 s in risk 10, A3 and the summary.

### 2. Minor: `_reaction_lead = LEAD_MAX` is the lead the control already uses at every latch, so every lead-only reaction is a no-op (t4, t15)

**Why it is a no-op.**
- `_derive_pass()` sets `_lead = clamped_lead_time(distance to player, 300, 0.3, 0.8)` (`fighter_brain.gd:572`).
- A fighter at S is ≥ `reposition_min_radius` 288 px from the player (`fighter_config.tres:17`; measured 440–741 px), and anything past 240 px clamps
  to `LEAD_MAX`.
- Measurement (a): `_lead` was 0.80 on all 48 latches recorded with comms off. So "`_reaction_lead = LEAD_MAX`" changes nothing at any latch.

**What follows.**
- The FLANK member's mark claim ("only the lead changes", line 262) does nothing.
- The boost reaction "every fighter: … its anchor is predicted farther along the escape route" (line 263) does nothing, except the one-flank LEAD's
  kind change.
- The corvette reaction's "attack the new direction" is only the 1.0 s hold.
- Row 12 (trio boost) and row 1b (trio mark) have no observable difference from comms null. They cannot satisfy For every task's "every reaction test
  also has a behavioural control that does something observably different", which t4's acceptance repeats.
- The `LEAD_MAX` clauses of rows 4, 6, 10 and 14 and of A3 / A7 pass vacuously.

**Fix:** give the reaction a lead the control cannot reach: a §8 `REACTION_LEAD`, e.g. 1.2 s, applied without the distance clamp. Otherwise drop the
lead-only reactions, and rewrite rows 1b / 12 as "unchanged from the control" (separation and no claim), with the `LEAD_MAX` clauses removed.

### 3. Minor: in row 1's solo-first order, the solo and the squad FLANK_LEFT fly the identical lane (t2, t4)

**The overlap.**
- Solo first, the solo is granted −1 and the squad FLANK_LEFT's required −1 is refused. The FLANK still flies its role pass, FLANK_LEFT.
- A solo FLANK_LEFT and a squad FLANK_LEFT build the same lane: `b = h.rotated(−π/2)`, `l = h × pass_offset`. Only FLANK_RIGHT gets the
  `_role_shaped()` gap (`fighter_brain.gd:579-588`).
- Both use the same `heading_ref()` and, by finding 2, the same lead. So S and the run line coincide.
- Strangers never give way to each other (`test_fighter_squad.gd::test_strangers_do_not_give_way`).

**Consequence.** "No two grants share a side" passes while three fighters fly two lanes, two of them on one. This happens in play once a carrier's
fighter pair or a surviving solo shares a channel with the strike group's pair.

**Fix:** resolve claims at `flush()`, required claims before preferred ones, so a solo can never take a side a squad FLANK requires. Or have a solo's
preferred claim skip a side held by a live squad FLANK on the channel. Add a lane-separation assertion (≥ 2 hull radii) to the solo-first row.

### 4. Minor: a reaction adopted while a solo fighter loiters moves S, but the loiter still launches RUN_IN from the old station (t4)

**How it happens.** After `passes` in Open Space, a fighter that is not in a squad loiters at S (`_regroup_pending`, `fighter_brain.gd:1038-1039`).
`_tick_loiter()` enters RUN_IN after `regroup_seconds` 1.5 s with no drift check (`:1048-1052`). `_hold_station()` caps the correction at
`LOITER_SPEED` 60 px/s (`:1058`).

**The failure.** A bomber-side or mark reaction read mid-loiter moves a solo's S from one flank station to the other, ≈ 960 px apart. The fighter then
starts the latched run from the old station, crossing the player. That is the "S jump" §2.4 says cannot happen. `_tick_hold` has the guard
(`HOLD_DRIFT_PX`, `:1098`); the loiter does not. This arises in the §42 chain once a pair loses a fighter.

**Fix:** in `_tick_loiter()`, an S that moved more than `HOLD_DRIFT_PX` ends the loiter and flies to the new S, as `_tick_hold` does. Or do not adopt a
slot kind or side while `_loiter_time ≥ 0`. Add one row.

### 5. Minor: "GUT ≤ 240 s after every task" and a 239 s two-run mean can disagree (t1–t14)

For every task (line 76) keeps "GUT ≤ 240 s after every task", and the 239 s line is a two-run mean. With ≈ ±2 s one-run noise, a task at a 239 s mean
can have one run at 240.5 s. That breaks the first sentence while meeting the second.

**Fix:** state that under the 239 s line the 240 s ceiling is judged on the two-run mean as well.

### 6. Minor: a failing replay can print a log large enough to kill the gate output; t16 omits §11 (t15, t16)

**The log.** §2.16 prints the full log when an assertion fails. Two runs of ≈ 20 s × 10+ ships with every post, phase change and latch can exceed the
≈ 540 KB of headroom under the 1 MiB `maxBuffer`. The failure detail would then be lost to a killed process.

**Fix:** cap the failure dump, e.g. the 200 lines around the failing step.

**t16.** Its `planSections` list "9" and "10" (the earlier responses) but not "11". Add "11" so the dossier records the round-3 changes.

## What does not need changing

- **Claims and the side rule.** Required / preferred side slots, the both-flanks-manned rule and the role re-check are right in the abstract (see
  finding 3 for the cross-squad lane). They match `SquadController._reassign()` / `_side_for()`.
- **The breach exclusion and the spend point.** Both match the code and are the right shape. Only the scenario coverage is missing (finding 1).
- **The drain rule.** It is consistent across For every task, §2.4–§2.8 and tasks t4–t8. The two stated exceptions (the fighter's stored slot, the
  swarm / Razor time windows) are the only ones needed.
- **The t8 hold row at 2.2 s**, P4's ward exclusion, the 239 s owner choice and the event-log rule.
- **Earlier verifications still hold:** §2.9 threats and member counts (strike group 25 / 10; 25 + 16 ≤ 30 + 16), weights summing to 12.75, the
  carrier timings and joiner floor, dependencies (every shared file ordered; t15 after t14 / t10 / t8 / t6 / t5 / t4), complexities (t1, t13, t14, t15
  `large`) and `planSections` (apart from the t16 note).
- **Everything above is plan text only.** It touches §2.4's lifetime paragraph, three rows (13, 15 and a loiter row), §2.16 P4 / A3 / A7 and §8. No
  task, file or dependency changes.

# Plan review — round 5 (2026-12-10)

VERDICT: CHANGES_REQUESTED

Reviewer: independent subagent, round 5. I read the following:
- planning documents: revision 5 of `3-plan.md` (all of it, §12 first), `tasks.json` (every task's description, acceptance, dependencies and
  `planSections`), rounds 1–4 above, `1-context.md` / `2-research.md` where §12 cites them;
- code at `1cc6b7f`: `fighter_brain.gd` (tick, `_tick_anchor_idle`, `_enter_calm`, `_derive_pass`, `_kind_for`, `_begin_breach_pass`, `_enter_run_in`,
  `_tick_reposition` / `_tick_loiter` / `_tick_hold`, `_in_squad` / `_role_shaped`), `fighter_config.tres`, `fighter.tscn` (hull 13 × 2.2),
  `anchor_idle.gd`, `enemy_brain.gd`, `enemy_mover.gd` (signatures), `squad_controller.gd` (outline), `open_space/systems/encounters/*` (the symbols the
  plan names), `steering.gd::clamped_lead_time`, `tests/integration/test_fighter_squad.gd` (set-up), `tests/helpers/enemy_ai_harness.gd`,
  `tests/README.md` → *Gate time*.

**Summary.** Revision 5 resolves the round-4 blocking finding. The new lifetime rule is implementable as written: `AnchorIdle.lifecycle()` already
returns SEARCHING and LEASHED as their own values and a home-bound return as RETURNING (`anchor_idle.gd:166-178`). The fighter ticks every phase
through `tick()` (`fighter_brain.gd:308-341`), so a `_read_comms()` there sees every lifecycle. P4 waiting for the A3 latch removes the regroup
race. The new rules for the reaction lead, the claim queue and the solo outer lane check out against the code and the config. Two things stop me approving:
- **Blocking:** t4's 1.0 s gate-time allotment cannot hold the nineteen rows it now carries. I measured the fighter tick. By the plan's own per-task rule
  (more than 1.5× its allotment ⇒ ESCALATE), t4 would stop the chain half-way through the phase.
- **Minor:** the loiter fix covers a reaction read during the loiter, but not one adopted just before it. That case reproduces round-4 finding 4 in
  reverse.

The rest is wording.

**Measurements for this review.** These ran in a throw-away `git archive HEAD` copy under `/tmp/p14r5`, through GUT `-gdir` on one scratch file. The
copy was deleted afterwards, and nothing in `/workspaces` was touched except this file.
- **Set-up.** As in `test_fighter_squad.gd`: fighters spawned through a real `WaveManager` into the Open Space harness, `start_engaged`, a 600 s
  budget, seeded, hand-ticked at 1/60 s with rounds recycled every tick. Wall time is `Time.get_ticks_usec()` around the tick loop only (no spawn,
  no world build).
- **Results** (two runs each, µs per fighter tick):

| Player | Solo | Pair (V2) | Trio (V3) |
|---|---|---|---|
| 200 px/s straight, then holds | 19.8 / 20.0 | 33.2–44.2 | 39.1 / 39.4 |
| 300 px/s on a slowly turning heading | 60.2 | 58.1 | 74.7 |

- So a 10 s hand-ticked pair run against a moving player costs ≈ 50–70 ms of ticks alone.

## Round-4 findings

| # | Status | Evidence |
|---|---|---|
| 1 | **resolved** | **The clear rule is implementable.** `_enter_calm()` (`fighter_brain.gd:502-520`) no longer touches the slot. Instead `_read_comms()` clears it on a tick whose `anchor_idle.lifecycle()` is IDLE, RETURNING or LEASHED. That is distinguishable today: `lifecycle()` returns LEASHED, then SEARCHING, ahead of the `State.RETURNING → Lifecycle.RETURNING` mapping (`anchor_idle.gd:166-178`), and t7 is told to return REGROUPING as its own value, before SEARCHING (§2.7, t7 description). A search that expires leaves `_searching` false in `State.RETURNING` (`:270-271`), which reads as a home-bound RETURNING, so row 17b can be built. `_read_comms()` reaches the calm phases because `tick()` runs every phase (`:308-341`), and the clear needs no phase, only the lifecycle. **The other parts are fixed too.** "First non-breach latch" is detectable: `_pass_prepared` is true at `_enter_run_in()` only after `_begin_breach_pass()` (`:746`, `:903`). P4 now waits for the A3 latch (§2.16), so the collapse can no longer pre-empt it. Row 15 uses a director-spawned pair against the §42 script, and §8 carries the corrected ladder sum and the 24 s figure. **Does P4's wait fit t15?** Yes on the measured cycle (≈ 23–25 s per run). A run that reaches the cap fails A3 anyway, so the cap adds no cost to a passing build. One wording gap remains around P3 → P4 (new finding 3). |
| 2 | resolved | `_derive_pass()` sets `_lead` from `clamped_lead_time(d, 300, 0.3, 0.8)` (`:572`). `REACTION_LEAD` 1.2 s, applied without the clamp, is therefore out of the control's reach. Its effect is easy to trace: `_lead` feeds only the pass anchor (`:573`), the breach anchor (`:731`) and the RUN_IN path anchor (`:935`), so a longer lead moves the station and the run line and nothing else. **A farther station breaks nothing in the code.** RUN_IN still ends on passing the anchor or at `run_in_max`, and the breach rule is unchanged. More breach passes are possible (risk 11), but they no longer spend the slot. One definitional slip in "S shifted" is in new finding 4. |
| 3 | resolved | **The claim queue.** Requests queue, and `flush()` resolves the required ones before the preferred ones. The fighter reads the grant on the next tick and stores it for a later derivation, so it never needs the answer within the tick it asks: one tick of latency is harmless. **The outer lane.** `pass_offset + 2 × flank_lane_gap` = 160 + 2 × 100 = 360 px (`fighter_config.tres:15-16`). A squad FLANK_LEFT flies at 160 px, and FLANK_RIGHT at 260 px because `_role_shaped()` adds the gap (`:585-593`, `:1747`). The hull radius is 13 × 2.2 = 28.6 px (`fighter.tscn:35`, `:83`), so 2 radii = 57.2 px. "Not in a squad" is `_in_squad()` false, i.e. a squad of one (`:1741`), which matches the "LEAD with no live flank" clause. **The leads only widen the gap.** In the late-squad case the solo uses 1.2 s and the refused FLANK 0.8 s. With `h` = the player's velocity direction (`heading_ref`, `:559-564`), the solo's lane moves another 0.4·v *ahead*, so the gap is ≥ 200 px. A squad REAR also flies at 360 px, but no definition puts four fighters in one squad. |
| 4 | **partly** | The read-during-loiter case is fixed: `_enter_run_in()` re-derives while `_loiter_time` is still ≥ 0 (`:903-909`), so the loiter's run ignores the slot, as §2.4 says. A slot adopted *before* the loiter, during the REPOSITION that ends in it, is not handled: see new finding 2. |
| 5 | resolved | For every task, §2.15, §5 risk 6, §8 and every t2–t15 description say "every gate-time figure, the 240 s ceiling included, is a two-run mean". |
| 6 | **partly** | The dump is capped at 200 lines, and t16 lists §11 and §12. But the cap applies **per failing assertion**, so a per-tick assertion that fails many times multiplies it: new finding 4(c). |
| 7 | resolved | The merge is field by field, with an explicit precedence order, and a landed write restarts the hold clock. Row 19 pins the §42 case: a boost, then a corvette salvo within ≈ 1 s. A stale, equal-precedence bomber side survives a fresh one from the other side; the hold bounds that, and it is a judgement call, not a defect. |

**Of the six round-4 findings, 4 are resolved (1, 2, 3, 5) and 2 partly (4, 6); none is unresolved. Row 7, which the planner found, is resolved.**

## New findings

### 1. Blocking: t4's 1.0 s allotment cannot hold its nineteen rows; by the per-task 1.5× rule t4 would ESCALATE and stall t7, t10 and t13–t16 (t4, t7; §2.15)

**What the allotment has to cover.** Revision 5 raised t4 from 0.8 to 1.0 s for row 15's three runs and rows 17 and 18 (§2.15 lines 726-728). The
file now has rows 1–19, and nearly every one runs at least one comms-on and one comms-null hand-ticked fight up to the fighter's **next non-breach
latch**. That is ≈ 7–13 s of game time, and the rows that wait for two latches (10, 17, 18) need ≈ 20–25 s.

**Cost, from the measured per-tick figures (above).**
- Row 15 alone is 3 director-spawned runs × ≈ 28 s × 2 fighters against a boosting, turning player: ≈ 10 000 fighter ticks × ≈ 60 µs ≈ **0.6 s**.
- Row 11 needs ≥ 2 runs of 24 s with a pair: ≈ 0.25–0.35 s.
- Rows 1 / 1b (three fighters, four to six runs), 10, 12, 14, 17 and 19 cost ≈ 0.15–0.45 s each.
- Counting a minimal run list row by row gives **≈ 3–4 s of ticks before any world-building overhead**. Sharing every control run (README rule 2)
  plausibly halves that, to ≈ 2 s.

**Why that stalls the chain.** ≈ 2 s is still above the 1.5 s line, and the plan's per-task rule says a task costing more than 1.5× its allotment
escalates (For every task, lines 78-81; t4's description). t7, t10, t13, t14, t15 and t16 all depend on t4 directly or through t7.

**t7 has the same problem on a smaller scale.** Its new row is a pair plus a support, a boost, a 2.5 s regroup, then the first non-breach latch, with a
control: ≈ 2 × 3 ships × 20 s ≈ 7 200 ship-ticks ≈ 0.3 s. Its other rows come on top, against a 0.4 s allotment (0.6 s line). The allotment was not
raised when the row was added.

**What it does to the phase budget.** At honest t4 / t7 figures, t2–t14 total ≈ 10–10.5 s, not 8.1 s. With t1's 4 s the suite lands at ≈ 234.5 s,
leaving t15 ≈ 2.5 s under the 237 s line. That makes t15's fallback B (≈ 24 000 ship-ticks) or its ESCALATE the *expected* outcome, not the
exception. Owner choice 1 already covers that outcome, but the summary ("this phase adds about 12 s … only if it cannot fit does work stop there")
does not tell the owner it is now likely.

**Fix (plan text, §2.15, §8, the summary, t4 / t7 in `tasks.json`):**
- Size t4 from a counted run list, not a round number: list each row's runs, length and fighter count, priced at the measured 20 µs (solo) / 40 µs
  (squad) / 60 µs (turning or boosting player) per fighter tick. Require shared `before_all()` runs wherever rows share a set-up, e.g. one comms-null
  control per geometry, and stop each run at the first evidence. Expect ≈ 2.5–3 s.
- Give the brain a test seam for the bound (`reaction_hold` as a var defaulting to `REACTION_HOLD`), so row 11 runs on, say, 3 s instead of ticking
  24 s three times. The boundary logic is the same.
- Cut row 15 to the one long-tail run in the suite (the calibration in `/tmp` keeps all 12).
- Raise t7 to ≈ 0.7 s.
- Re-sum t2–t14 and restate the landing. Tell the owner in the summary that t15 then most likely builds fallback B or escalates.
- Alternatively, state explicitly that an over-allotment task draws on t1's measured surplus above 4 s (logged), rather than escalating while the
  phase total still fits.

### 2. Minor: a reaction adopted before a solo's loiter is dropped at loiter entry, so S jumps and the loiter's run starts off its line (t4)

**How it happens.**
- In Open Space a solo fighter loiters after every `passes` (2) passes. `_complete_pass()` sets `_regroup_pending` (`:684-690`). REPOSITION flies to S,
  and on arrival `_tick_reposition()` sets `_loiter_time = 0.0` (`:1035-1039`).
- That REPOSITION derived S **with** the slot every tick (`_loiter_time` was still −1). On the next tick `_derive_pass()` sees `_loiter_time >= 0` and,
  under the revision-5 rule, ignores the slot. S therefore jumps back to the non-reaction station:
  - a different lane (360 → 160 px);
  - a different lead (0.4·v);
  - for a bomber far-side or mark flank against the alternation, the other side of the player (≈ 960 px).
- `_hold_station()` corrects at most `LOITER_SPEED` 60 px/s (`:1055-1062`). After `regroup_seconds` 1.5 s, `_tick_loiter()` enters RUN_IN from where
  the fighter actually is (`:1048-1052`).

That is round-4 finding 4 in reverse: the run can start up to ≈ 960 px off its line and cross the player. Row 18 tests only a read *during* the loiter,
so it stays green.

**A related wording gap.** For a solo, "the first non-breach latch" can be a loiter run, which by this rule does not fly a reaction read during the
loiter. Rows 1 (late squad), 2 and 5 assert that a solo's "next latch" flies its reaction.

**Fix (§2.4, row 18, t4):**
- Freeze the slot's use at loiter entry. While `_loiter_time >= 0`, `_derive_pass()` applies the slot **iff** the derivation on the arrival tick used
  it (keep `_pass_from_reaction` as it was then). The loiter's run then spends a slot it was shaped by, and a slot read during the loiter waits.
- Add a row 18b: a reaction stored in REPOSITION before the loiter. `pass_start` is continuous across loiter entry (±2 px), and the loiter's run flies
  and spends the reaction.
- Define "the latch that counts" for a solo as the first non-breach latch whose derivation could use the slot, or have the solo rows pick
  `passes_done` so that latch is not a loiter run.

### 3. Minor: §2.16 does not say what the player does between P3's end and P4's start (t15)

**The gap.** P3 flies −H × 300 px/s "until the Razor enters WINDUP" (≤ 6 s). P4 now waits up to `REACTION_HOLD` for the A3 / A7 latches, and P4's own
text starts with "stop". So the wait in between has no defined player velocity.

**Why it matters.**
- If the implementer keeps P3's velocity through the wait, the 300 px/s fighters cannot reach a station ahead of a player moving at their own top
  speed. They breach, or drop out past `lose_radius` 900 px into a search that expires, which clears the slot. A3 then fails on a correct build.
- t4's calibration (row 15), which sets `REACTION_HOLD`, uses "turn back for 4 s; hold".

**Fix:** state that from P3's end until P4 the player holds still (velocity zero), as row 15 does. Optionally cap P3 at row 15's 4 s, so the
calibration covers the replay's script.

### 4. Minor: four test-definition slips an implementer would trip on (t4, t7, t15)

**(a) "S shifted" (§2.4 lines 306-309).**
- The formula is `(REACTION_LEAD − LEAD_MAX) × v` ± 2 px against the control at the first post-read derivation. The control's `_lead` there is
  `LEAD_MAX` only beyond 240 px from the player (`clamped_lead_time`). The first derivation after a read in TURN, right after EXTEND (≥ 350 px out,
  turning back), can be nearer than that.
- The formula also holds only when the slot leaves the kind unchanged. Row 4 applies "S shifted" to the LEAD, whose kind changes from FRONTAL to a
  flank, so its S moves by hundreds of px.
- **Fix:** use `(REACTION_LEAD − control _lead) × v`, and apply the S-shift check only to fighters whose pass kind is unchanged by the reaction.

**(b) Row 15's "every value < `REACTION_HOLD` − 2 s".**
- The calibration sets `REACTION_HOLD` = max(24, measured max + 2 s). If the max exceeds 22 s and falls on one of the three suite runs, the assertion
  compares the value with itself and fails.
- **Fix:** use "≤", or round the calibrated bound up to the next whole second.

**(c) The failure dump is capped per failing assertion (§2.16 lines 797-802).**
- A2 ("every swarm APPROACH tick in the 3.0 s window") written as one assertion per tick can fail ≈ 500 times. At 200 lines each that is ≈ 5 MB,
  which kills the gate output — the outcome the cap exists to prevent.
- **Fix:** at most one dump per run (or per test function), and per-tick checks folded into one assertion that reports the first failing tick.

**(d) t7's `planSections` omit 2.4.**
- t7's regrouping-fighter row asserts "the first non-breach RUN_IN latch" and `reactions_flown`. The definitions (`latch_was_breach`,
  `_pass_from_reaction`) are in §2.4, which t7 is not given.
- **Fix:** add "2.4" to t7.

## What does not need changing

- **The lifetime design.** Kept through SEARCHING and REGROUPING, cleared only at IDLE, a home-bound RETURNING or LEASHED; spent at the first non-breach
  latch; the breach latch never spends it. It is the right shape and matches the code (round-4 row 1 above).
- **`REACTION_LEAD` 1.2 s, unclamped**, with its risk 11 and its 1.0–1.4 s tuning range.
- **The claim queue.** Required before preferred, resolved at `flush()`, read next tick through `claim_result()`.
- **The solo outer lane at 360 px**, and the risk-12 note that two different squads can still share a lane.
- **The field-by-field merge** and its precedence order.
- **The ≤ 200-line dump** as a limit per run (apart from 4(c)).
- **The two-run-mean wording.**
- **t7 → t4.** The dependency is correct and sufficient. t15's dependencies still cover t7 and t9 through t10.
- **Earlier verifications still hold.** Every symbol the plan names in `open_space/systems/encounters/` exists (`_spawn_instance`, `_adopt`,
  `_with_capture`, `SpawnResult`, `_roll_dynamic`, `anchor_max_player_distance`, `RETRY_SECONDS`, `_ENGAGED_LIFECYCLES` / `_CALM_LIFECYCLES` /
  `_TRIGGER_FROM`, `cleanup`, `hub_dynamic`, `BESPOKE_SCENES`, `tether_for`, `leash_for`, `_dynamic`, `spawn_at`, `manual_tick`, `launched_by`). So do
  `EnemyBrain.return_home()` / `new_anchor_idle()`, `EnemyMover.regroup()` / `formation_slot()` / `orbit()` / `seek()` and `_clear_requests()`.
  Requirements coverage, out-of-scope reasons, complexities and the other dependency edges are unchanged from round 4.
- **Every fix above is plan text** (§2.4, §2.15, §2.16, §8, the summary, and t4 / t7 in `tasks.json`). No task or file is added.

# Plan review — round 6 (2026-12-10)

VERDICT: CHANGES_REQUESTED

Reviewer: independent subagent, round 6. I read the following:
- planning documents: revision 6 of `3-plan.md` (§13, the owner summary, "For every task", §2.2–§2.4, §2.7, §2.15, §2.16, §2.18, §3–§8), `tasks.json`
  (every task's dependencies and `planSections`; t1, t4, t7, t15 and t16 in full), and round 5 above;
- code at `60887e4`: `assault/scenes/enemies/fighter/fighter_brain.gd` (`tick` :308-341, `enter_phase` :345-378, `_derive_pass` :568-636, `_kind_for`
  :639-652, `_complete_pass` :674-693, `_tick_approach` :696-724, `_begin_breach_pass` :728-747, `_enter_run_in` :901-918, `_tick_reposition` /
  `_tick_loiter` / `_hold_station` :1023-1066, `_flanks_ready` / `_tick_hold` / `_go` :1074-1175), `fighter_config.tres`,
  `global/enemy_ai/target_info.gd`, `tests/integration/test_fighter_squad.gd` (set-up), `tests/helpers/enemy_ai_harness.gd`.

**Measurements for this review.** These ran in a throw-away `git archive HEAD` copy under `/tmp/p14r6`, through GUT `-gdir` on one scratch file. The copy
was deleted afterwards. I used the `test_fighter_squad.gd` set-up: a real `WaveManager`, the Open Space harness, `start_engaged`, seeds 100+, a 600 s
budget, hand-ticked at 1/60 s, rounds recycled every tick. The harness player's `velocity` was set and its position integrated.
- **The fighter tick.** This confirms round 5's costs, which the run list prices conservatively. In µs per fighter tick:

| Geometry | Measured |
|---|---|
| Solo | 18.7–20.7 |
| Pair | 32.4–33.9 |
| Trio | 36.8–38.6 |

- **The latch timeline.** I ran nine layouts (`test_fighter_squad.gd`'s 3 `PLAYERS` × 3 `OFFSETS`) for 45 s each. A breach latch was detected as
  `pass_start` equal to the pre-tick position, which is what `_begin_breach_pass()` writes (`:742`). The results are new finding 1.

**Summary.** Revision 6 answers round 5 correctly on paper:
- The counted run list's arithmetic is right: I re-multiplied every cell.
- The allotments sum to 10.4 s.
- The escalation rules are consistent.
- The loiter freeze can be built against the real `_tick_reposition()` / `_enter_run_in()`.
- §2.16's P3 hold and the four slips are fixed.

One thing stops me approving, and it is not in the new text: it is in revision 5's set-up line, which revision 6 now relies on for both its rows and
its costs. **A player that keeps moving at 200 px/s turns every solo latch and every squad LEAD's latch into a breach, and a solo never loiters.** So
on a correct build:
- rows 18 / 18b cannot happen;
- the comparisons that rows 1, 1b, 5, 6, 10, 12, 14 and 19 make at the "next counting latch" of a LEAD or a solo never arrive.

The fix is one paragraph of set-up text plus a re-pricing. Three minor findings remain.

## Round-5 findings

| # | Status | Evidence |
|---|---|---|
| 1 | **resolved**, as budgeting (but see new finding 1) | **The run list adds up.** §2.4 lines 411-430: every cell re-multiplies at 60 ticks/s. For example, C-pair 24 × 60 × 2 × 40 µs = 0.115 s and row 10 22 × 60 × 80 µs = 0.106 s. The rows sum 0.73 + 0.29 + 0.29 + 0.06 + 0.43 + 0.31 + 0.39 + 0.08 = 2.58 s, plus 0.45 s overhead ≈ 3.0 s. **The phase totals add up.** The t2–t14 allotments (line 79, line 809) sum to 10.4 s, and 228.3 − 4 + 10.4 = 234.7 s (236.7 s with 2 s). t15's room is 237 − 234.7 = 2.3 s. **The rules are consistent.** t1 under 2 s → ESCALATE (§2.15, the t1 description). The 239 s two-run-mean backstop sits ≥ 2.3 s above every counted landing. The 1.5× rule applies "excess over 1.5× not covered by the pool", and every draw is logged. t15 = room under 237 s, the 1.5× rule not applying. An unattended agent can apply all of these without judgement. Fallback B's low end (2.4 s) is above the expected 2.3 s, so ESCALATE is the likelier t15 outcome. The summary says so ("or to stop for your decision"). **The seam is consistent with the rules.** `reaction_hold` is a plain var read against channel time, which `flush(delta)` accumulates. It writes no motion and uses no timer, so it complies with the single-writer and brain-clock rules. **The run lengths are not right**, because the player script under them is wrong: new finding 1. |
| 2 | **resolved** in the design; the rows have slips (new findings 1 and 2) | **The freeze can be built.** `_tick_reposition()` calls `_derive_pass()` before the arrival test (`fighter_brain.gd:1027`, `:1035-1039`), so `_loiter_uses_slot = _pass_from_reaction` in the `elif _regroup_pending` branch records the arrival tick's own derivation. `_enter_run_in()` re-derives (`:903-904`) before it resets `_loiter_time` (`:909`), so the loiter's run is still derived under the freeze, then latched and spent. "Reset when the loiter ends" means at the three `_loiter_time = -1.0` sites (`:356`, `:509`, `:909`). A stale value is harmless anyway, because every arrival re-records it. **`latch_skipped_slot` is definable:** `_loiter_time >= 0 and not _loiter_uses_slot` at the latch. Two edge cases are not stated (new finding 3). |
| 3 | **resolved** | §2.16 line 844: the player holds still from P3's end to P4. The calibration covers turn-backs of 4 s and 6 s (row 15, t4 description). t15's acceptance has "holds still from P3's end until P4 in both runs". |
| 4 | **resolved** | (a) §2.4 lines 327-330: "S shifted" uses the control's own `_lead` and only unchanged kinds. I checked that the shift is exactly `(1.2 − lead_ctrl)·v`. The anchor moves along `h`, and `right·Δanchor = 0`, so neither the solo's `_kind_for()` side test (`:652`) nor `_frontal_sigma` (`:608`) can flip. (b) Row 15 now uses "≤", with `ceil` in the calibration (line 384). (c) §2.16 line 882 allows one dump per run, and per-tick checks are single assertions. (d) t7's `planSections` include 2.4, and §2.7 restates the term. |

**Of the four round-5 findings, all four are resolved as written. The rows behind findings 1 and 2 inherit new finding 1.**

## New findings

### 1. Blocking: against the default "constant 200 px/s" player, solo and squad-LEAD fighters only ever breach and a solo never loiters, so many t4 rows cannot reach their evidence on a correct build (t4, t7)

**What the plan says.** §2.4 line 332, also in the t4 description ("the player at a constant 200 px/s across the heading unless a row says otherwise"):
"Unless a row says otherwise the player moves at a **constant 200 px/s across the heading** from the first tick". Line 239 adds "Rows that test a lead keep
the player moving". Rows 18 and 18b say nothing about the player, so they get this default.

**What the code does with it.** I ran the measurements above for 45 s per layout:

| Player | Solo | Pair LEAD | Pair FLANK |
|---|---|---|---|
| Constant 200 px/s, 9 layouts | 30 latches, 29 breaches; the one exception is a non-breach latch at t = 0.45 s, before the fighter had moved; never loitered (90 s runs on layout 0: 6 / 6 breaches) | every latch a breach, in all 9 layouts | breaches every pass in 5 of 9 layouts |
| Constant 100 px/s | breaches | breaches | flank passes |
| Holding still | non-breach (3.9 / 14.0 s), loiter at 24.05 s, loiter run 25.57 s, next latch 35.60 s | latches at 3.1 / 12.8 / 22.5 / 32.2 s, none a breach | none a breach |
| 200 px/s for 6 s, then holding | first latch a breach (9.78 s), then non-breach 19.98 s, loiter 30.07 s, loiter run 31.58 s, next 41.62 s | first latch a breach (7.65 s), then non-breach 20.80 / 30.53 / 40.23 s | not recorded |

**Why the moving player does this.**
- A squad LEAD's FRONTAL station sits `standoff_radius` ahead of a player who keeps moving at 2/3 of the fighter's 300 px/s. The fighter cannot get
  there before `reposition_max` runs out, so `_tick_reposition()` / `_tick_approach()` call `_begin_breach_pass()` (`:1044-1045`, `:723-724`).
- A solo skips the squad hold and hits APPROACH's distance breach (`:711-713`).
- Because every pass ends in a breach, which clears `_loiter_time` in `_enter_run_in()`, a solo's `_regroup_pending` loiter never starts.

**What fails on a correct build.**
- **Rows 18 / 18b.** There is no loiter to post into. 18b's "± 2 px between the arrival tick and the next" would also fail on its own against a moving
  player: S moves with the player at 3.3 px per tick.
- **C-solo.** "32 s (reaches its first loiter and the run after it)" (line 337) is false. Even against a still player, row 18's control latch, the
  counting latch after the loiter's run, comes at ≈ 35.6 s.
- **Solo "next counting latch" rows: 1 (late squad), 5 (solo), 6, 19 (solo).** The solo's counting latch never comes in the reaction run or in the
  control.
- **LEAD-FRONTAL counting latches.** These never come:
  - row 1's control (C-mark);
  - row 1b's "LEAD … latches FRONTAL";
  - row 10's "the latch after that flies the role pass";
  - row 12's "all three latches use `REACTION_LEAD`";
  - row 14's second case.
- **How it shows.** Each of these runs either to a cap and fails, or tempts the implementer into the wrong fix, for example letting a breach pass fly or
  spend the reaction.

**t7's row has the same gap.** Its regrouping-fighter row (§2.7 line 513) has the player boost and then says nothing. Its control's "first non-breach
latch" needs a still player too.

**The run lengths change.** Every counting latch comes later under the corrected script (≈ 20 s, then ≈ 10 s apart), so the lengths in the run list are
low. Re-pricing with the measured per-tick costs (which are below the plan's 20 / 40 µs) and longer lengths gives roughly:
- pair runs +7–9 s each;
- solo runs to ≈ 20 s (rows 5 / 6 / 19) and ≈ 42 s (C-solo, 18, 18b).

That puts t4 at ≈ 3.2–3.5 s. This is inside the 4.5 s line, so no escalation, but it takes ≈ 0.2–0.5 s more of t15's room.

**Fix (plan text in §2.4 Set-ups, rows 18 / 18b, the C-solo length and the run list; §2.7's regrouping-fighter row; the t4 / t7 descriptions and
acceptance in `tasks.json`):**
- **Player script.** "The player moves at 200 px/s across the heading for the first `T_MOVE` = 6.0 s, then holds still for the rest of the run. Every
  run, controls included, uses the same script, so one control still serves each geometry. A player that keeps moving makes every solo and every
  squad-LEAD latch a breach (round-6 measurement)."
- **S shifted.** A row that checks "S shifted" posts its message so that the first post-read derivation falls before `T_MOVE` (≤ 5.5 s). This works for
  rows 1b, 4, 6 and 12: the LEAD's APPROACH lasts to ≈ 7.6 s. `_lead == REACTION_LEAD` at the latch is asserted whatever the player's speed is then.
- **Rows 18 / 18b** run with the player already still. Their lengths and C-solo's become "to the counting latch after the first loiter's run (≈ 42 s on
  layout 0)".
- **Run list.** Re-price it at these lengths. Alternatively, t4 first times its seven controls from `/tmp` and sets `T_MOVE` and the lengths from them.
  Either way, restate t4's figure (≈ 3.2–3.5 s), or say that the excess over 3.0 s is accepted inside 1.5×, and what that leaves t15.
- **t7.** The regrouping-fighter row's player holds still after the boost, as in §2.16.

### 2. Minor: row 18b's second message is the same type as the first, so the cooldown, not the freeze, refuses it, and "`react_ready(BEGIN_ATTACK)` still true afterwards" can fail on a correct build (t4)

**The row.** Line 401-404: the bomber `BEGIN_ATTACK` is read during the REPOSITION, and a corvette `BEGIN_ATTACK` is posted 0.5 s into the loiter.

**Why it cannot test the freeze.** `REACT_COOLDOWN` is per receiver per type (§2.2). Unless that REPOSITION ran ≥ 2.5 s after the first read, which the
row does not require, `react_ready(BEGIN_ATTACK)` is already false from the first read. Two things follow:
- the second message is dropped by the cooldown whether or not the slot is frozen;
- the closing assertion fails.

**Fix (row 18b, t4 acceptance).** Make the second message a stub `PLAYER_BOOSTING`. Its lead field is empty under a solo's bomber reaction, so without
the freeze it would land. Assert that `_reaction_lead` is unchanged and that `react_ready(PLAYER_BOOSTING)` is still true. Alternatively, post the first
message ≥ `REACT_COOLDOWN` before the second, and say so.

### 3. Minor: two edge cases of the frozen loiter are unstated (t4)

**(a) The safety bound can clear a frozen slot.** `REACTION_HOLD` runs from the last landed write. A slot written ≥ 22.5 s before a frozen loiter, after
several breach passes, expires inside it. The clear moves S by up to ≈ 960 px mid-loiter, which is the jump the freeze exists to prevent.
- **Fix:** while `_loiter_uses_slot` is true, the bound's clear waits for the loiter's end (the loiter's run spends the slot anyway).

**(b) A mark claim can straddle loiter entry.** A claim queued on the arrival tick is read as granted on the first loiter tick. If the slot is frozen,
"nothing lands", so the side stays reserved on the channel and another fighter is refused it, yet no one flies it.
- **Fix:** say that `_read_comms()` does not call `claim()` while the slot is frozen. A grant read in a frozen loiter is then treated as `CLAIM_NONE`;
  the side stays reserved until the mark expires (≤ 3 s), which is accepted and logged.

Neither case is likely in a row, but an implementer has to pick one behaviour, and the frozen-slot rule's own words ("no write lands") do not decide (a).

### 4. Minor: fallback A / B rest A10's control on t7, but no t7 row asserts it, and two wording nits (t7, t4)

**A10's control.** §2.16 lines 908-912 say the A10 control claim ("no member ever REGROUPING" with comms off) rests on t7's rows, "which assert them
against their own comms-null controls". t7's rows do not assert it:
- the regrouping-fighter row's control asserts only the FRONTAL latch, with "no regroup" in a parenthesis;
- the differential row is "no `regroup()` call = today's machine", which is not a comms-off encounter.

**Fix (t7 acceptance, §2.7 rows).** In the scout + fighter + support row, add: with `comms_enabled = false` and the support killed, no member's
`lifecycle()` is ever REGROUPING.

**Nits.**
- t4's acceptance gives row 11 as "REACTION_HOLD − 0.01 / REACTION_HOLD; released at REACTION_HOLD − 0.1 s". The bullet after it says "reaction_hold
  seam at 3.0 s (2.99 / 3.0)". Write `reaction_hold` in the first, so that nobody ticks the 24 s constant.
- §2.7 cites "t4's row 17b", but row 17 has cases (a) / (b).

## What does not need changing

- **The counted-run method.** Shared comms-null controls per geometry, stub senders, stop at the first evidence, one row-15 run, the `/tmp` calibration.
  It is the right shape. Only the player script under it and the lengths that script implies change (finding 1).
- **The per-tick prices.** The plan's 20 / 40 / 60 µs are conservative against this review's measured 19–21 / 32–34 / 37–39 µs.
- **The gate arithmetic.** 10.4 s, 234.7 s, the 239 s backstop, 1.5× net of the pool, t1 under 2 s → ESCALATE, and t15 = room under 237 s. These are
  consistent and unambiguous; re-totals after finding 1's re-pricing follow the same rules.
- **The loiter freeze** (`_loiter_uses_slot`, `latch_skipped_slot`, "next counting latch"). It can be built against `fighter_brain.gd` as it stands, and
  for a solo it never leaves a row without a counting latch once the player script lets counting latches happen.
- **The `reaction_hold` seam** with its default-pinning assertion. With a 3 s bound, row 11 can simply post during the LEAD's ≈ 7 s APPROACH.
- **t15's fallback B.** It is precise enough to build:
  - the control ends 1.0 s after the later of A8 and the A3 / A7 control latches;
  - it keeps the same-seed comms-on/off comparison for A2, A3, A4, A5, A7 and A8, and every comms-on assertion;
  - it names the three comparisons that move (A9 / A10 / A11 → t8 / t7 / t10). Those tasks exist, and t8 (comms-null keeps the bomber ≥ 3 s) and t10
    (`comms_enabled = false` never requests) assert theirs; t7's is finding 4.
- **planSections.** Every listed heading exists (2.1–2.18, 3, 5, 7, 8, 9–13). With "For every task", each task can be built from its own sections:
  - t1 needs §2.15's levers and proofs, which it has;
  - t4's per-task rule is restated in "For every task";
  - t7 now has §2.4;
  - t15's budget is restated in §2.16;
  - t16 has §13.
- **Dependencies, complexities and requirements coverage** are unchanged from round 5 and still correct.
- **Every fix above is plan text** (§2.4, §2.7, the run list, and t4 / t7 in `tasks.json`). No task or file is added.

# Plan review — round 7 (2026-12-13)

VERDICT: APPROVED

Reviewer: independent subagent, round 7. I read the following:
- planning documents: revision 7 of `3-plan.md` (the owner summary, "For every task", §2.2, §2.4 in full, §2.7, §2.15, §2.16, §8, §14), `tasks.json`
  (every task's dependencies and `planSections`; the t4 and t7 descriptions and acceptance in full), round 6 above, and `git diff 233c4f9 53a44cf -- docs/`;
- code at `53a44cf`: `assault/scenes/enemies/fighter/fighter_brain.gd` (`tick` :308-341, `enter_phase` :345-378, `_tick_anchor_idle` / `_enter_calm` /
  `_tick_noticing` :469-533, `heading_ref` :559-565, `_derive_pass` :568-636, `_kind_for` :639-652, `_complete_pass` :674-693, `_tick_approach` :696-724,
  `_begin_breach_pass` :728-747, `_enter_run_in` :901-918, `_tick_reposition` / `_tick_loiter` / `_hold_station` :1023-1066, `_tick_hold` :1096-1154,
  `_at_start` / `_fly_to_start` / `_set_deadline_from_path` :1280-1323), `fighter_config.tres`, `global/enemy_ai/target_info.gd`,
  `global/enemy_ai/squad_controller.gd` (`join` / `leave` / `_reassign` / `_side_for`), `open_space/systems/encounters/encounter.gd`
  (`_ENGAGED_LIFECYCLES`, `engaged()`), `tests/helpers/enemy_ai_harness.gd`, `tests/integration/test_fighter_squad.gd` (set-up),
  `tests/integration/test_encounter_lifecycle_brains.gd` (set-up).

**Measurements for this review.** These ran in a throw-away `git archive HEAD` copy under `/tmp/p14r7`, through GUT `-gtest` on two scratch files. The
copy was deleted afterwards. I used the `test_fighter_squad.gd` set-up: a real `WaveManager`, the Open Space harness, `start_engaged`, seeds 100+, a 600 s
budget, hand-ticked at 1/60 s, rounds recycled every tick, the harness player's `velocity` set and its position integrated. The player moved at
200 px/s along +x ("across the heading") for `T_MOVE`, then held still. A breach latch is `pass_start` equal to the pre-tick position (`:742`).
- **The latch timeline.** I ran solo, pair (`v_formation(2)`) and trio for 45 s on `test_fighter_squad.gd`'s three layouts (`PLAYERS[n]`, `OFFSETS[n]`),
  with four player scripts: `T_MOVE` 6 s or 3 s, and the player's `rotation` left at 0 (facing UP, the plan's script) or set so that its facing equals its
  velocity direction (kept after the stop). That is 36 runs, 194 400 ship-ticks in 7.44 s, ≈ 38 µs per ship-tick all-in, consistent with the plan's
  prices. The plan's script, layout 0, reproduces round 6 to within one tick:
  - **solo:** breach 9.80, counting 20.00, loiter 30.08, loiter run 31.60, next 41.63 s;
  - **pair LEAD:** breach 7.67, counting 20.78 / 30.52 / 40.22 s.

  The other results are in the tables under findings 2 and 3.
- **Trio with FLANK_RIGHT killed at 4.0 s (C-trio, row 1b).** On all three layouts `_reassign()` keeps the LEAD as LEAD and the survivor as FLANK_LEFT,
  so row 1b's precondition holds. The two survivors then latch exactly as the pair does: LEAD breach 7.45–7.87 s, counting 19.75–21.33 s; FLANK first
  counting 13.40–13.68 s.
- **Notice gap (t7's row).** I spawned one tethered fighter as `test_encounter_lifecycle_brains.gd` does and moved the player inside `perceive_radius`.
  Its `AnchorIdle.lifecycle()` became NOTICING at tick 30, which is when `Encounter.engaged()` turns true (`encounter.gd:27-30`). Its brain was in
  `Phase.NOTICING` from tick 30 to tick 51, 22 ticks (`notice_time` 0.35 s), before it reached a combat phase. That is new finding 1.

**Summary.** Revision 7 answers all four round-6 findings.
- **The player script is in the right places:** the set-up text, "For every task", the t4 / t7 descriptions and acceptance, and §8.
- **Every re-timed row can reach its evidence on a correct build.** I measured this rather than taking the quoted latch times on trust (the table
  below).
- **The re-priced run list multiplies out:** 3.35 s of ticks, ≈ 3.8 s with overhead. At the measured µs it is ≈ 3.4 s.
- **The allotments sum to 11.0 s.** 228.3 − 4 + 11.0 = 235.3 s, which leaves t15 ≈ 1.7 s of room.
- **The escalation rules are unchanged and consistent.** The plan says plainly, in the summary, in choice 1, in §2.15 and in §2.16, that t15's most
  likely outcome is `Result: ESCALATE`.

I found no blocking issue. Three findings are minor, and each is a plan-text edit that should go in before the task named starts:
- **New finding 1 (t7).** The new "once the encounter is engaged" boost timing drops the boost message while the LEAD is still NOTICING. Make this edit
  before t7.
- **New finding 2 (t4).** Row 6 now really exercises the corvette hold, which nothing says how a solo flies.
- **New finding 3 (t4, t15).** This one is the concrete lever that would make the default more likely to ship. A one-line harness choice (the player
  faces where it flies) brings every pair's first counting latch forward by ≈ 13 s. That would cut ≈ 1 s from t4 and lift t15's expected room above
  fallback B's floor.

## Round-6 findings

| # | Status | Evidence |
|---|---|---|
| 1 | **resolved** | **Where the script is stated.** §2.4 :338-345 (the player script), "For every task" :85-86, the t4 description and acceptance, §2.7 :564-568 and the t7 description.<br>**"S shifted" is still meaningful.** It is a same-tick comparison with the control at the first post-read derivation, posted ≤ 5.5 s (:334-336). While the player moves, `heading_ref()` uses the velocity (`:561-562`), so that derivation and the shift `(1.2 − 0.8) × 200` = 80 px are as round 5 checked them. The shift does not persist and is not meant to: the station turns with the frame at 6.0 s (finding 3) and the player is still at the latch. The latch asserts `_lead` alone. No breach latch spends the slot (`:269-270`), so `_lead == REACTION_LEAD` at the ≈ 20 s latch proves that the same slot survived. No row now needs a moving player at the latch; the plan says the lead is "invisible (and harmless)" against a still player (:238-240).<br>**Row 1b.** The kill keeps the roles, measured above. The 4.5 s second mark falls inside FLANK_LEFT's cooldown from the 3.0 s claim (until ≈ 6.02 s).<br>**Row 3** posts on C-pair's first counting entry, measured at 19.75–21.33 s.<br>**Row 6** posts 0.5 s before C-solo's first counting entry, measured at 20.00 s on layout 0. That entry is a REPOSITION → RUN_IN with the player still, so `_reaction_lead` moves nothing (`predicted_position(t)` = position) and the 1.0 s hold is the only difference. It is the measured difference, given new finding 2.<br>**Row 10** posts on the ≈ 7.7 s breach, a latched pass (`_pass_prepared`, `:745`). Its two counting latches come at 20.78 / 30.52 s.<br>**Rows 12 and 13** boost at ≤ 5.0 s, before the first latch.<br>**Row 14's** 10.0 s join falls after the breach (7.67 s) and before the counting latch (20.78 s), so the reaction is unspent then. At 10.0 s the LEAD is in its breach EXTEND, about 160–350 px from the player, so "nearer the hint than the LEAD" means spawning the joiner close to the player. This is an implementer's placement, not a defect.<br>**Rows 18 / 18b / 18c** run into the measured 29.9–30.1 s loiter (layouts 0 / 2). Layout 1 loiters at 23.47 s.<br>**Re-pricing.** I re-multiplied every cell of :461-473: 0.866 + 0.391 + 0.298 + 0.150 + 0.631 + 0.456 + 0.432 + 0.126 = 3.35 s.<br>**t7's row.** The script is right in substance, but its start ("once the encounter is engaged") is new finding 1. |
| 2 | **resolved** | Row 18b (i), :440-442: the second message is a stub `PLAYER_BOOSTING`. A solo's bomber reaction writes kind / side only (:291-292), so the boost's lead would land on the empty field without the freeze. `react_ready(PLAYER_BOOSTING)` stays true because an ignored reaction spends no cooldown (:253). |
| 3 | **resolved** | §2.4 :255-261 decides (a) and (b), and the t4 description repeats them. Rows 18b (ii) / (iii) and the new 18c (:442-448) test them.<br>**This matches the code's order.** `_enter_run_in()` re-derives (`:902-904`) before it resets `_loiter_time` (`:909`). So the loiter's own run is derived while the loiter is still frozen, and a bound held "until the loiter's end" never leaves the run without its slot.<br>18c's "`_read_comms()` at the start of the brain tick" lets the arrival tick's claim go out before the freeze. That ordering is stated, so the straddle is deterministic. |
| 4 | **resolved** | **Comms-off twin:** §2.7 :553-555 and t7's acceptance ("no member's lifecycle() is ever REGROUPING from the kill to kill + 3.0 s").<br>**Row 11:** the t4 acceptance is written against the seam ("reaction_hold = 3.0 s (dropped at 2.99 / 3.0 s; released to latch at 2.9 s it is flown), never ticking the 24 s REACTION_HOLD").<br>**Citation:** :569 cites "t4's row 17 (b)". |

**All four round-6 findings are resolved.**

## New findings

### 1. Minor: t7's regrouping-fighter row starts the boost "once the encounter is engaged", while the fighters are still NOTICING, so the boost is dropped and both runs fly FRONTAL (t7)

**What the plan says.** §2.7 :564-566, and the t7 description: "once the encounter is engaged the harness player boosts H × 700 px/s for 1.0 s".

**What the code does with it.**
- `Encounter.engaged()` is true as soon as any member's lifecycle is NOTICING (`encounter.gd:27-30`, `:149-157`).
- The fighter brain answers NOTICING with `Phase.NOTICING` for `notice_time` (`fighter_brain.gd:483-485`, measured 22 ticks).
- The t3 sensor posts on the boost's first tick, and the brains read it one tick later. So the LEAD reads `PLAYER_BOOSTING` in `Phase.NOTICING`.
- §2.4 (:230-232, and "For every task") consumes and drops a message read outside APPROACH / RUN_IN / EXTEND / TURN / REPOSITION / COVER.
- The sensor posts the start edge once, and nothing re-posts it.

**What fails.** With idle-spawned members, the natural reading of "once engaged", the LEAD holds nothing when the support dies. The comms-on run then flies
FRONTAL like the control, and the row fails on a correct build.

**Why minor, not blocking.**
- The acceptance names the state to arrange ("a pair LEAD holding an unspent PLAYER_BOOSTING flank reaction when the support is killed").
- The drain rule is in t7's own sections (§2.4, "For every task").
- With `start_engaged` + tether members the row passes as written.

**The risk is the wrong fix.** An implementer could let `_read_comms()` store in NOTICING. No t4 row would catch that, because row 16 drains only
DISENGAGE / IDLE / home-bound RETURNING.

**Fix (§2.7 :564-568, the t7 description and acceptance).** "The boost starts once the LEAD's brain is in a combat phase (APPROACH or later; a message read
while NOTICING is dropped, §2.4), and the row asserts as a precondition, before the kill, that the LEAD's slot holds the pincer kind." Optionally, add a
NOTICING read to t4's row 16 drain list, so the rule is pinned.

### 2. Minor: row 6 now really exercises the corvette hold for a solo, and the plan never says how a solo waits at S (t4)

**What the plan says.** §2.4 :323: "the next RUN_IN entry (APPROACH / REPOSITION → RUN_IN) waits for it". It does not say what the fighter flies
meanwhile. In revision 6 the hold was vacuous; revision 7's row 6 (:391-394) makes it the measured difference, which is right.

**What happens with the obvious implementation.** A squad member already holds at S, and the hold just gates `_go()`. A solo arrives at S at 300 px/s. If
the implementer only withholds `enter_phase(RUN_IN)` and lets `_fly_to_start()` continue:
- the solo tracks past the path end along the run heading (`_track`, `:1403-1405`);
- it leaves `start_tolerance` 80 px in ≈ 0.27 s;
- off its path by > 40 px, it re-plans a Dubins loop back to S, with a plan radius of 300 / 1.8 × 1.1 ≈ 183 px.

That loop is ≈ 1 150 px, ≈ 3.8 s. `_deadline_from_plan` keeps the original deadline, path time + `reposition_max` 3.0 s (`:1320-1323`, `:1308-1309`), so
the loop can run past it. The pass then latches by `_begin_breach_pass()`, and row 6's "`latch_was_breach` false" fails on a build that is arguably correct
to the plan's words.

**Fix (§2.4 :323, the t4 description).** "A solo that reaches S before `_reaction_hold_until` holds station there with `_hold_station()`, as a loiter does
(it stays inside `start_tolerance`, so `_at_start()` stays true and the deadline branch never runs). A squad member's hold gates `_go()`."

### 3. Minor (recommended): the `T_MOVE` script spins the fighters' heading frame 90° at 6.0 s; making the harness player face where it flies would remove the ≈ 7.7 s breach, bring the first counting latch forward by ≈ 13 s and likely let t15 ship fallback B (t4, t15)

**What the script does to the frame.** The harness player is a bare `CharacterBody2D` with `rotation` 0, so its `TargetInfo.facing` is UP
(`target_info.gd:41`). `heading_ref()` uses the velocity above 40 px/s and the facing below it (`fighter_brain.gd:561-565`). So at `T_MOVE`:
- every fighter's `h` turns from the sideways velocity to UP;
- every station rotates ≈ 90° round the player;
- every pair LEAD misses its station and breaches (≈ 7.7 s);
- the first counting latch slips to ≈ 20 s.

**What it does to stored sides.** Any side read before 6.0 s and flown after it is flown in a different world frame from the one it was read in. That
covers row 5's bomber far side, row 19's second bomber and a solo's mark side. The rows still pass, because they compare kinds, but "the far side" stops
being the far side.

**What a matching facing gives.** With `player.rotation` set so that its facing equals its velocity direction (kept after the stop), nothing before
`T_MOVE` changes: `h` is the velocity either way, so every "S shifted" check is bit-identical.

| Script (layouts 0 / 1 / 2) | Pair LEAD: first counting latch | Pair FLANK: first counting | Trio LEAD: first counting | Solo: first counting; loiter |
|---|---|---|---|---|
| Plan's (`rotation` 0) | 20.78 / 19.75 / 21.33 s (after a breach at 7.67 / 7.87 / 7.45) | 13.53 / 13.40 / 13.68 | 21.35 / 21.25 / 21.45 (after a breach) | 20.00 / 13.38 / 19.82 (after a breach); 30.08 / 23.47 / 29.90 |
| Facing = velocity | **7.22 / 7.27 / 7.20**, no breach | 7.80 / 7.85 / 7.78 | **9.70 / 9.92 / 9.53**, no breach | 8.55 / 14.00 / 8.37 (layout 1 still breaches at 4.17); 28.70 / 24.08 / 28.52 |

**What it would save.** Roughly re-pricing the run list:
- the pair / trio / mark / breach / join controls and their rows shorten by ≈ 10–13 s each;
- the solo loiter runs barely change.

That is ≈ −1.0 to −1.2 s at the plan's prices, so t4 would land at ≈ 2.3–2.6 s. Because t15's budget is "237 s minus the suite at its start", the saving
reaches it automatically: expected room ≈ 2.7–2.9 s instead of ≈ 1.7 s. That is above fallback B's 2.4 s floor, so the default outcome becomes
"fallback B if the prototype is at the low end" rather than "ESCALATE".

**What it costs.**
- Row 14's join (10.0 s) must move before the LEAD's first counting latch (≈ 7.2 s), to ≈ 5.5–6.5 s, after its ≤ 5.0 s boost. Otherwise that latch
  spends the reaction before the role change.
- The quoted times change, along with "≈ 7.7 s breach" in rows 4 / 10, and the run list must be re-priced.

Every other row is written against counting latches and still works. Row 10's first RUN_IN entry becomes a counting latch, but it is still a latched pass,
and its "next" and "after" latches come at ≈ 17.0 / 26.6 s.

**Fix (optional; §2.4 player script, rows 14 / 4 / 10, the run list, t4's description).** "The harness player's `rotation` is set so its facing equals its
velocity direction while it moves, and is kept after the stop." Alternatively: "t4 times both scripts in its `/tmp` calibration and builds on the
cheaper; any saving is t15's room." Either keeps owner choice 1's default and makes it more likely to ship.

### Nits (t4, t7)

- **Row 18b (iii).** "The channel's claim count is unchanged", but §2.2's API has no such counter. Assert `claim_result(mark, id) == CLAIM_NONE` after the
  next flush (never requested), or add a test-only counter to the API table.
- **§2.7's control.** It has no REGROUPING, so it has no REENGAGE, and "that latch" is undefined there. Say "the control LEAD's first non-breach latch
  after kill + 2.5 s".
- **Rows 1b / 4 separation "over that pass".** Under the plan's script the FLANK's reaction latch (≈ 13.5 s) and the LEAD's (≈ 20.8 s) are different
  passes. The separation is then between the LEAD's reaction pass and the FLANK's role pass that follows it 0.6–1.3 s later. That is fine, but say which.

## What does not need changing

- **The `T_MOVE` = 6.0 s script itself.** Under it every row can reach its evidence (round-6 finding 1, measured above). Finding 3 is a cheaper variant,
  not a correction.
- **"S shifted" posted ≤ 5.5 s, and `_lead` asserted at the latch.** Both are meaningful as explained in the round-6 table. No row needs a moving player at
  its latch.
- **Row 6's design.** Posting 0.5 s before C-solo's first counting entry is what makes the 1.0 s hold the measured difference; it only needs finding 2's
  sentence.
- **The frozen-loiter edge cases and rows 18b / 18c.** They are consistent with `_enter_run_in()`'s derive-then-reset order and with "`_read_comms()`
  first".
- **The gate arithmetic.**
  - The allotments sum to 11.0 s: 0.3 + 0.5 + 3.5 + 0.8 + 0.6 + 0.8 + 0.8 + 0.6 + 0.8 + 0.2 + 0.8 + 0.8 + 0.5.
  - 235.3 s after t14 with t1's 4 s, and 237.3 s with t1's 2 s, which is over 237 s; so t1 under 2 s → ESCALATE is consistent.
  - The 239 s backstop leaves 1.7 s of margin.
  - The 1.5× rule net of the pool is unchanged.
  - t15's room ≈ 1.7 s, with "fallback B fits when t1 frees ≥ ≈ 4.7 s or the tasks land ≥ 0.7 s under".

  An unattended agent can apply all of these without judgement.
- **Whether the plan solves the idea.** It does: every §42 mechanism is built and gated by t2–t14 against its own comms-null controls. t15 is the
  end-to-end proof, and its likely ESCALATE is a disclosed owner choice (choice 1, default keep 237 s), with the decision deferred to the point where it
  has measured figures. Nothing is cut silently. Fallbacks A / B keep every comms-on assertion and now rest A10's control on a t7 row that asserts it.
- **planSections.** Every listed heading exists (2.1–2.17, 3, 5, 7, 8, 9–14). t4 has §2.2 / §2.3 / §2.4 / §8 plus "For every task", which now states
  `T_MOVE`. t7 has §2.4, and with it the counting-latch terms and the drain rule. t16 lists §14.
- **Dependencies, complexities and requirements coverage** are unchanged from round 6 and still correct (t7 → t4, t10 → t7 / t8 / t9, t13 → t4 / t8 / t10 /
  t12, t15 → t14 and the reaction tasks).
- **Every fix above is plan text** (§2.4 :323 and the player script, §2.7 :564-568, the t4 / t7 descriptions). No task, file or dependency is added.
