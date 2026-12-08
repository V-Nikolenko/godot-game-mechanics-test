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
