# Fighter — gun-armed Tier 1 fighter (formerly the Light Assault Ship)

**Role:** The baseline shooter. Built as an AI enemy (`FighterBrain` decides, `EnemyMover` moves). A route ship
(Phase 15: a `RouteFollower` owns its motion and suspends the brain) fires only on a cue, through `FighterRouteActions` (§Route fire); the legacy rail weapon is gone.
**Fantasy / threat:** Bread-and-butter opposition. Manageable alone; dangerous in numbers.

> **Status (Phase 3, as built):** flies attack runs in both modes — a lead-in to the pass's start, a run past the
> player at a set lane with an aimed Pulse burst, a wide turn back in with a close Scatter spray when the nose comes
> on, a break-away and the next pass. A formation fights as a squad (§Squad), it idles around a patrol point in the
> Open Space hub (§Hub idle), and **every level-1 fighter is now an AI fighter** — none flies a rail any more (§Level 1).
> No shipped spawn rides one now (history: the retired station's TOP reinforcements did); Space Fortress escorts are brain-driven and fly no rails. Task plans: `docs/plans/cmulwkar000btqj2x1e58sfd4/3-plan.md`
> (t8b), `docs/plans/cmulwkar300bxqj2xgtk6jyu3/3-plan.md` (t9), `docs/plans/cmulwkarm00cpqj2xfwq3ue8h/3-plan.md` (t16),
> `docs/plans/cmulwkarp00ctqj2x6ih09c0k/3-plan.md` (t17). Epic plan: `docs/plans/cmufs7ekv000lnm2x7nbswijy/3-plan.md`.

---

## Stats

| Property | Value |
|---|---|
| HP | 60 (`fighter_config.tres`) |
| Damage | 20 contact / 8 per Pulse Round (`aimed_damage`; a route burst `bullet_damage`) / 6 per Scatter Round (`forward_damage`) |
| Speed | `max_speed` 300, `acceleration` 700, `turn_rate` 1.8 rad/s (turn radius ≈ 167 px) |
| Sprite | `fighter.png` (64×64, drawn nose-up: dark hull, pale-blue edge light, red centre stripe, twin engines) in a single-frame `AnimatedSprite2D` flipped 180° by `_rotate_sprite`, so the nose is down in the root frame; `sprite_forward_angle` PI/2; `StateLight` sits on the cockpit at (0, 12); steel-blue edge light on the outline (`scripts/rim-sprite.sh`, Phase 17) so it reads against space |
| Scene | `fighter.tscn` |
| Config | `fighter_config.tres` (flat, `@export_group`ed) |

---

## Scene

`Fighter` root, `Brain` (`FighterBrain`), `EnemyMover` (`constraint_mode = AUTO`), `StateLight`, the shared body /
`HurtBox` / `ContactHitBox` circle, and:

- `AimedAttack` + `ForwardAttack` — `AttackController`s, `driven_by_brain`, `enabled = false`;
- `AimedPool` (Pulse Round, 20) and `ForwardPool` (Scatter Round, 8) — **direct children of the root**:
  `BulletPool` resolves its container as `get_parent().get_parent()`, so a pool under a controller would carry its live
  bullets with the ship. Gated by `tests/integration/test_fighter.gd`.

There is no `AIStateMachine` and no `states/` folder.

Pool sizes are `max(AI need, rail need)` from `EnemyRounds.pool_size_for(...)`: the aimed burst (5 × ceil(4.67 s / 1.2 s))
is 20, the FORWARD rail cadence 12, the aimed rail cadence 7; the Scatter burst is 7, rounded to 8.

## Brain phases (`FighterBrain.Phase`)

`APPROACH, RUN_IN, EXTEND, TURN, REPOSITION, DISENGAGE, IDLE, NOTICING, RETURNING, COVER` (the idle phases were appended in t12 and COVER in Ph6 t14, so the earlier values did not move). `phase_changed(new_phase: int)`
fires on every transition; `enter_phase()` is the one transition path.

**A pass** (epic §2.4.1) is a bearing `b` (the side it comes from), a run direction `u = −b` and a lane `l ⟂ u`. It
starts at `S = P̂ + b·standoff_radius + l`, on the pass line `P̂ + l + u·t`, so the closest approach equals `|l|`.
`P̂` is the player predicted 0.3–0.8 s ahead. `h` = the player's velocity direction above 40 px/s, else its facing;
in Assault always UP.

| `PassKind` | `b` | `l` |
|---|---|---|
| `FLANK_LEFT` | `left(h)` | `h·pass_offset` (160, ahead) |
| `FLANK_RIGHT` | `right(h)` | `h·pass_offset` solo; `h·(pass_offset + flank_lane_gap)` (260) role-shaped |
| `FRONTAL` | `h` | `right(h)·σ·pass_offset`, σ the fighter's own side, flipping each FRONTAL pass |

A solo fighter alternates `FLANK_LEFT`/`FLANK_RIGHT`, the first matching the side it is on. `forced_pass_kind` (≥ 0) is
the test seam and t9's hook for squad roles. The pass is re-derived every tick until RUN_IN and **latched from RUN_IN
entry to EXTEND's end**, the lead time included. Read-only fields for tests and t9: `pass_kind`, `pass_bearing`,
`pass_dir`, `pass_lane`, `pass_anchor` (this tick's P̂), `pass_start`, `seek_target`, `passes_done`.

- **APPROACH** — a `DubinsPath` lead-in to S, arriving pointing along the run heading `g` (`u`, plus the lane's
  sideways velocity for a moving player). Each 16 px sample must stay clear of where the player will be then, by
  `min(standoff_radius, |S − P̂|) − 1`. Inside that radius less 24 px it **breaches**: RUN_IN at once as a
  FRONTAL-shaped pass from the current bearing (lane ⟂ the new `u`, on the side it is drifting to). With no clear path
  it falls back to the epic's ring routing (a point on the standoff ring at most 90° round toward S). Handover within
  `start_tolerance` of S with the heading within 30° of `g`.
- **RUN_IN** — path following: the seek target is always `lookahead` (220) ahead of the fighter's projection on the
  pass line, with the lane's sideways velocity fed forward. Ends at the closest approach (`(P̂ − X)·u < 0`) or after
  `run_in_max` (4 s).
- **EXTEND** — holds its heading until ≥ 350 px from the player after ≥ 0.6 s, or at 1.5 s. In Assault it also ends
  when the point 0.3 s ahead would leave the corridor. The pass is counted here.
- **TURN** — the visible wide turn: back in toward the player at full rate (radius ≈ 167 px) until the nose is within
  `nose_cone_deg` (the snapshot, burst opportunity (b)), capped at a full circle. Then a break-away: the first arc of
  the REPOSITION path, with a 120 px clearance on that arc only; with no such path it peels straight away.
- **REPOSITION** — the rest of that Dubins lead-in to the next S, clear of `reposition_min_radius` (288); ring
  routing with no clear path. After `passes` passes, Open Space loiters at S for `regroup_seconds` (1.5 s) first.
- **Liveness** — APPROACH and REPOSITION each have a deadline of (the first plan's remaining length / `max_speed`) +
  `reposition_max` (3 s). On it the fighter starts the FRONTAL breach pass from wherever it is.
- **COVER** (Ph6 t14) — waits behind a wreck before the pass; see §Cover. Entered only from APPROACH's first tick.
- **DISENGAGE** — Assault only, when the `EngagementBudget` (`engage_seconds`) expires or `passes` passes are done:
  releases the corridor constraint, raises the mover to `exit_speed`, curves toward the nearest edge of the projectile
  world rect and frees itself once outside it. Open Space never disengages. **Deferred** while a telegraph or burst
  runs, to the burst's end (worst case 0.3 + 4 × 0.10 = 0.7 s).

**Assault rules.** The corridor is `mover.constraint.inner_rect()`. A flank lane that would sit within the hull of the
corridor top flips behind the player; a FRONTAL lane too close to a side wall flips σ. S is clamped along the run axis
into the corridor shrunk by `2 × 1.1 × turn radius + hull`, so the lead-in loop fits. If the clamped run is shorter
than `min_run_length`, the pass comes from the other side. Flank passes are therefore horizontal sweeps across the
corridor. At the shipped 6 s budget one lateral pass with one AIMED burst fits, and the fighter leaves during EXTEND,
so **Assault never reaches a TURN snapshot and never fires FORWARD** today (a t16 tuning input).

**Moving player.** Against a player cruising at 200 px/s the fighter closes at only ≈ 100 px/s along its course, and
REPOSITION usually cannot reach a moving S before its deadline. The steady state is therefore a **breach-shaped pass
about every 15 s**, none of which touches the player (`test_a_cruising_player_still_gets_attack_runs_that_never_touch_it`).
A holding player gets a flank pass about every 10 s.

## Squad (t9, epic §2.5)

A formation spawned by `WaveManager` shares one `SquadController`: `Fighter.squad` is written before `add_child` and
`Fighter._ready()` joins it. A fighter leaves the board on DISENGAGE entry or a rail (`on_suspended()`); a squad of one
is a solo fighter (every rule below is gated on two or more members). Gated by `tests/integration/test_fighter_squad.gd`
(dual, through a real `WaveManager`).

| Role (`role_of()`, read every tick) | Pass kind | Fires |
|---|---|---|
| LEAD (closest to the player) | FRONTAL, head-on down one side | yes |
| FLANK_LEFT / FLANK_RIGHT | the pincer: FLANK_LEFT on lane `pass_offset`, FLANK_RIGHT on `pass_offset + flank_lane_gap` | yes |
| REAR (4th and later) | `PassKind.REAR`, a dry pass from `rear_standoff_radius` on its own lane, one `flank_lane_gap` further out per `rear_index` | **no** — no burst, no light |

- **Latch.** `pass_role` is latched with the pass at RUN_IN entry and released at EXTEND's end; a role change mid-run
  takes effect on the next pass. A fighter demoted to REAR mid-run stops firing at once (at most three ever shoot).
- **Rendezvous.** Every member flies to its S and **holds** there (nose along the run). It is *settled* within 32 px of
  S and slower than 0.3 × `max_speed`. The LEAD holds until both flanks are settled or `lead_wait_max` (3.5 s).
- **The window.** The LEAD opens `attack_window_open` on its RUN_IN entry and closes it on its EXTEND entry. A settled
  FLANK answers each window once (`_answered_window`, reset on reading it closed), or goes on its own after
  `flank_wait_max` (2 s). A member kept unsettled for 2 × its own wait goes anyway.
- **REAR dry passes.** Open Space: a REAR becomes due on every second window and flies after that window closes, once no
  mate is on a pass and every attacker holds; the LEAD's next window waits for it. Assault: never — a fighter leaves
  after `passes` passes there, so REARs are promoted as the attackers leave.
- **Separation (≥ 2 × hull radius, 57.2 px).** `flank_stagger` (0.4 s) delays a run that would reach the crossing with
  a mate's run within that time, and a parallel same-way run trails by `flank_stagger × max_speed`. A holding member
  slides off a moving mate's planned track (`predicted_position(t)`); a member on a lead-in slows along its own track,
  and slides aside when no speed keeps clear of a mate on a pass. RUN_IN, EXTEND, TURN and DISENGAGE never give way. `FighterBrain.predicted_track(times, scale)` is the batch form of `predicted_position` the give-way samples with (value for value the same).
  The mates it gives way to (`_mates()`) are kept between ticks and re-scanned only when `FighterBrain.roster_epoch` moves (a brain
  entering the tree, any write of `Fighter.squad`, `Fighter._ready()` joining `enemies`); anything else that could add a mate bumps it
  too, and the kept list is read, never written (Phase 14 t1, `DECISIONS.md`).
  Measured 0 overlaps over a full cycle on 168 V3/W5 layouts; **after a member dies** the recomputed roles can still
  bring two fighters together (not asserted; see the task plan's §Risks).
- **Assault budget.** Holds are bounded by the `EngagementBudget`: a member never starts a run that would not reach its
  closest approach in time, so a flank that crossed most of the corridor can hold and leave without firing (7 of 84
  dense layouts; an open owner decision).
- Fighters physically collide with each other in game (layer 1 / mask 1; an open owner decision).

## Weapons (epic §2.4.2)

Ticked every AI tick before the phase logic. **Legs:** leg A = RUN_IN (+ EXTEND), leg B = TURN; at most one burst per
leg, and at least `min_burst_period` (1.2 s) between two burst starts.

- **Opportunities:** (a) any RUN_IN tick within `fire_range` (520); (b) the TURN tick the nose comes on the player.
- **Mode** (`select_weapon_mode(d)`): below `forward_range` (325) → FORWARD; at `forward_range + mode_hysteresis`
  (385) or more → AIMED; in between the last burst's mode (initially AIMED). A FORWARD choice with the nose off
  `nose_cone_deg` (12°) is skipped and not spent. The mode is latched for the burst; `weapon_mode_changed(mode: int)`
  fires only when it differs from the last burst's.
- **Burst:** `StateLight` CHARGING for `burst_telegraph` (0.3 s), then ARMED while `BurstClock` fires the latched
  controller once per shot due. AIMED: 3–5 Pulse rounds 0.10 s apart at a point locked when the burst starts (the
  player's lead point, blended by `aimed_accuracy`). FORWARD: 5–7 Scatter rounds 0.05 s apart along the nose, the nose
  (not the path) held on the player through the burst. Light OFF and `aim_point` released at the end.
- A natural cycle against a holding player fires AIMED at ≈ 500 px on the run and FORWARD at ≈ 220–300 px in the TURN.

## Route fire (Phase 15 t11; the rail fallback is gone)

`BaseEnemy.suspend_ai()` calls `FighterBrain.on_suspended()`, which now only leaves the squad, drops its claims, turns the light off
and disables the attack controllers: **no fire starts there**. A route fighter fires only on a cue, through `FighterRouteActions`
(`fighter_route_actions.gd`, found by the `<root script basename>_route_actions.gd` rule):

- `aimed_burst(count 4, gap 0.12, speed = config.aimed_speed, lead 0.0, telegraph 0.25)`: Pulse rounds from `AimedPool`, aimed at the
  player (plus `lead` seconds of its velocity) when the first round leaves.
- `forward_burst(count 6, gap 0.08, speed = config.forward_speed, telegraph 0.2)`: Scatter rounds from `ForwardPool` along the nose
  at the first round.

Both: `StateLight` CHARGING for the telegraph, ARMED while the rounds leave, OFF at the end; the direction is **fixed at the first
round** and shared by the whole burst; a round is released only while the hull centre is inside the shake-free view (one due while it
is out is skipped); no random numbers; one burst at a time (a second cue is refused); damage `config.bullet_damage` (8, `Route` group).
The counts and gaps are *(judgement)*. `describe()`: duration = telegraph + (count − 1) × gap, `fires` true. The `rail_*` fields,
`fire_interval`, `aim_mode` and `Fighter.aim_mode` are deleted. Gate `tests/integration/test_route_actions_guns.gd`.

## Cover (Phase 6 t14)

Task plan `docs/plans/cmvg30aba0087qs2xwv86aq35/3-plan.md` (epic plan §2.12). A fighter that has a wreck on its way in
slips behind it, waits there out of the player's sight, then swoops out of cover straight into its pass.

- **Entry.** Checked once, on APPROACH's first tick with a target, and only with a hazard registered
  (`Hazards.count() > 0` is the first test, so with no hazard the brain does one bool write and one compare and draws
  no rng). All of these must hold:
  - **Who:** a solo fighter or a squad LEAD (`_role() == LEAD`; FLANKs and REARs never take cover), no
    `forced_pass_kind`, and no cover used since its last RUN_IN.
  - **Budget:** in Assault, `budget.remaining() >= cover_min_budget` (5.0 s; it opens on the spawn tick).
  - **The wreck:** a `kind == &"wreck"` line-of-sight blocker within `cover_search_radius` (500) of the fighter, not
    freed or retiring. It must be nearer the player than the fighter is ("on its way in"). Nearest first.
  - **The cover point** `C = W + (W − P)^·(radius + cover_gap)` (`cover_gap` 40), on the wreck's far side from the
    player. It must lie farther than `cover_break_range` (300) from the player, inside the Assault corridor shrunk by
    the hull, and outside every other hazard's `radius + hazard_margin`.
  - **The swoop rule** (`_swoops_from`): from C, APPROACH must go straight into the pass. A solo must be inside
    APPROACH's own breach radius less the hold's 30 px, so it breaches out of cover. A squad LEAD's S must be within
    `2 × plan radius − 30` (≈ 337 px) of C with the line clear of the player, so it slides straight onto its station.
    From anywhere else the fighter would plan a Dubins lead-in from rest with its own wreck in the way, and the wreck's
    avoidance skirt bends it off that path into a re-planned loop. That was measured over 270 layouts: 3–6 s late, and
    in Assault usually no attack at all.
  - **The claim:** `try_claim(actor)` succeeds (one fighter per wreck).
- **In COVER**, every tick:
  - The pass is derived exactly as APPROACH derives it.
  - C is recomputed, so it stays on the far side as the player moves.
  - The fighter `arrive`s at C and faces the player. An arrival latch (settled within 10 px, re-seek beyond 20 px)
    leaves it at rest, nose on the player. While settled it rides the wreck's own drift.
  - The claimed wreck is skipped by the mover's avoidance (epic §2.4), so the fighter can reach C.
  - No burst can open, and the light stays OFF.
- **Exit** to APPROACH (then the same tick's APPROACH, which breaches or slides onto S), on the first of:
  - no player;
  - no longer the squad's LEAD (a closer member joined);
  - the wreck freed or retiring, or C has left the Assault corridor;
  - the player within `cover_break_range`;
  - `cover_max` (5.0 s);
  - in Assault, `remaining() <= cover_pass_reserve (3.0) + |X − S| / max_speed`;
  - `cover_hold` (1.2 s) held continuously within 30 px of C with `can_see_player()` false.

  Budget expiry in COVER enters DISENGAGE that tick, as in APPROACH. The claim is released on every exit (in
  `enter_phase()`, and in `on_suspended()`). `_cover_used` is cleared on RUN_IN entry and on IDLE / RETURNING, so a hub
  fighter takes cover once per engagement.
- **A squad LEAD in cover** is not holding at S, so its FLANKs go alone after `flank_wait_max`, as for any late LEAD.
  The LEAD then slides onto S and the squad's normal rules time its run.
- **Where it shows.** Mainly in Open Space, where the swoop band for a solo is 300–425 px from the player. In Assault
  the corridor clamps S inward, so a centred player's breach radius is about 355 px and the band only 300–325 px.
  Add to that the spawn-tick check and wrecks drifting away from the top: level-1 fighters almost never take cover. The
  wreck-guard replay counted 0 in three runs.
- **Bait.** Explosive wrecks pass the rules like any other. C is inside their 110 px blast, so a player who shoots the
  wreck hurts the fighter hiding behind it.
- **Drifting wrecks.** A settled fighter rides its wreck's drift, so in Assault, and on a moving Open Space death wreck,
  it leaves cover heading along the drift rather than the nose. That costs at most a turn at the start of the pass.

## Config

Read the real fields from `fighter_config.gd` (groups: Movement, Geometry, Attack, Tactics, Cover, Rail). Ph6 t14 added
the Cover group: `cover_search_radius` 500, `cover_gap` 40, `cover_hold` 1.2, `cover_break_range` 300, `cover_max` 5.0,
`cover_min_budget` 5.0, `cover_pass_reserve` 3.0. t8b added
`run_in_max` (4.0) and `regroup_seconds` (1.5) and moved `forward_range` 300 → 325 (the epic's K5 lever: the TURN
snapshot comes nose-on inside it, so it can be FORWARD). The pin
`turn_rate × max_speed ≤ acceleration` is asserted in `tests/integration/test_fighter.gd`. t9 reads `rear_standoff_radius`
(560) and `flank_wait_max` (2.0) and adds `lead_wait_max` (3.5) and `flank_stagger` (0.4) to the Tactics group.

## Spawn notes

- WaveBuilder method: `b.fighter()` — see `docs/enemy-roster.md`. **Do not add `.move()`** in a level wave: that puts it
  on a rail and its brain is suspended (no shipped spawn does this; the retired station's TOP reinforcements once did, on purpose).
- `.formation(...)` on a fighter entry makes one squad of the whole formation (§Squad); a V3 is LEAD + both flanks,
  a W5 adds two REARs. Loose lines in one wave share a squad only through `.squad(&"w<n>f")`.
- `.shoot_forward()` / `.shoot_at_player()` set a spawn prop nothing reads any more (the rail fallback it fed is gone; Phase 15 t11).
- Typical placement: an Assault `DURATION` section (it **may** be in an `ENEMIES_CLEARED` section only if the per-entry
  deadline in `test_engagement_deadline.gd` *(retired in Phase 15 t20b)* clears — cloud_descent's does, by 0.53 s), or the Open Space hub patrol.

## Level 1 (t16 / t17, epic §2.9)

All 64 fighter and Gatling lines of level 1 (deep_space 18, planet_approach 19, cloud_descent 27) lost `.move()`,
`.free_after()` and `shoot_*()`; their triggers, offsets, delays and formations are unchanged, and the ships still arrive
at the same moments and places. They then fight inside the corridor and leave on `engage_seconds` (6.0 s) — no density
lever was used.

- **Pinned** by `tests/integration/test_level1_fighter_spawns.gd` *(retired in Phase 15 t20b)* (the spawn rows, the frozen legacy peak constants, the
  count gates ≤ 1.5× attack-capable / ≤ 2.0× all-alive).
- **Fire density is measured, not computed:** `test_level1_fighter_fire_density.gd` runs each section through a real
  `WaveManager` and asserts the peak shots in any 2 s ≤ 1.25× the legacy peak. Measured: deep_space 9.0, planet_approach
  6.5, cloud_descent 8.5 shots/s, against limits of 39.1 / 41.7 / 18.75. An Assault fighter fires about one burst a life.
- **Deadline.** cloud_descent is an `ENEMIES_CLEARED` section, so the fighter has a per-entry deadline in
  `test_engagement_deadline.gd` *(retired in Phase 15 t20b)*: `(entry − last wave trigger) + engage 6.0 + deferral 0.8 + exit + 0.5 < 10`. The exit
  term is a **curved-exit bound of 5.37 s**, not the Razor's straight line (2.84 s): `_tick_disengage` turns the *velocity*
  toward the exit at ≤ 1.35 rad/s, so a fighter flying away from its exit swings round on a ≈ 386 px radius (gated on the
  real scene, 404 starts). Worst entry 9.47 s of the 10 s timeout. `test_level1_fighter_exit.gd` replays the section
  through a real `WaveManager`: the container is empty 9.07 s after `waves_complete`.

## Design checklist (IDEAS §43)

| Question | Answer |
|---|---|
| Unique silhouette? | Dark hull with a red centre stripe, a pale-blue edge light and twin engines, drawn to be clearly different from the Gatling's wide wing pods. Sprite 64 × 64, nose-up in the file, flipped by `_rotate_sprite`. |
| Preferred combat distance? | Passes 160–260 px beside the player (`pass_offset`, `+ flank_lane_gap`), starting 480 px out (`standoff_radius`); bursts open inside 520 px (`fire_range`). |
| Movement signature? | Acceleration-limited attack runs: a curved lead-in, a straight pass, a visible wide turn (radius ≈ 167 px), a break-away, a second pass. Never orbits or rams. |
| How does it attack? | A burst per pass leg: AIMED 3–5 Pulse Rounds at the predicted point from ≥ 385 px, FORWARD 5–7 Scatter Rounds out of the nose below 325 px. Chosen by distance. |
| Player approaches from behind? | The pass geometry is relative to the player's heading `h`, so a fighter that is behind the player flies a Dubins lead-in round to a start point ahead of it and attacks from there; it does not turn on the spot. (In Assault `h` is always UP.) |
| Player boosts away? | A fast player drags out the closing speed (≈ 100 px/s at 200 px/s cruise): the fighter degrades to a breach-shaped pass about every 15 s rather than chasing forever, and `run_in_max` (4 s) and the APPROACH/REPOSITION deadlines stop any phase stalling. In Open Space it breaks off beyond `lose_radius` (900) and returns home. Measured; not play-tested. |
| Fights off-screen? | Open Space has no camera: it perceives and fights by distance alone. Assault confines it to the corridor (`inner_rect()`) until it exits. |
| Retreat / reposition? | Yes: TURN → REPOSITION flies a clear arc to the next start point outside `reposition_min_radius`; in Assault DISENGAGE curves out of the world. |
| Distinct telegraph? | A yellow `StateLight` 0.3 s before every burst, then ARMED while it fires. Rail fighters show none. |
| Does killing it change the encounter? | Yes. `SquadController` reassigns roles at once: a fallen LEAD is replaced by the next-closest, and a dry REAR is promoted so the squad keeps three attackers. Its in-flight rounds vanish with it (`BulletPool` cancels on exit; legacy behaviour). |
| Works in Open Space without camera coordinates? | Yes — it reads `TargetInfo` and the squad board, never a camera; idle uses a world-space patrol anchor. |
| Same behaviour in Assault, constrained? | Yes — the same brain with the corridor's `inner_rect()`: lateral runs, clamped start points, an `EngagementBudget` exit. Assault never reaches a TURN snapshot, so it never fires FORWARD there today. |
| Does its sprite communicate state? | Only through the `StateLight` (yellow telegraph, ARMED while firing) and the hit flash. The sprite does not change. |
| Armour, shields, weak points? | None. 60 HP, one hurtbox. |
| Works alone? | Yes: a solo fighter alternates FLANK_LEFT / FLANK_RIGHT passes. |
| Better combined with another enemy? | Yes: a V3 is a pincer plus a head-on pass; paired with Gatlings (deep_space) it adds a second gun axis. Cross-squad arbitration is not built (Ph14). |
| Deterministic tests? | Yes: seeded `rng`, `BurstClock`, `TargetInfo` stubs; `test_fighter.gd`, `test_fighter_squad.gd`, `test_enemy_dual_mode.gd` run in both harnesses. |

**Known gaps:** whether the pass reads at speed, whether the yellow light is seen in time, and whether level 1's density
*feels* right are untested by hand; nothing headless can say. Separation after a member dies, and the late-flank
silence in Assault, are documented in §Squad.

## Tests

`tests/integration/test_fighter.gd` (scene, pools, rail fallback, pass geometry, weapons, Assault rules, idle, and
the Ph6 t14 cover rows, dual-mode: hide and run in, break range, one claimer, FLANK / LEAD, wreck freed or retired,
budget gate, no-wreck identity, each entry rule, the swoop boundaries and a 24-layout swoop sweep, every exit releasing
the claim, the Assault reserve, `cover_max`, once per RUN_IN / engagement, and a live-physics row on the 8× clock),
`test_fighter_squad.gd` (roles, window, separation, regroup), `test_enemy_dual_mode.gd` (both harnesses),
`test_enemy_rounds.gd` / `test_enemy_bullet_lifetime.gd` (the rounds it fires), `tests/unit/test_dubins_path.gd`,
`test_burst_clock.gd`, and the level-1 gates in §Level 1.

## Files

```
fighter/
├── ENEMY.md            ← this file
├── fighter.tscn
├── fighter.gd
├── fighter_brain.gd   (uses global/enemy_ai/dubins_path.gd)
└── fighter_config.gd / .tres
```

## Hub idle (t12, epic §2.10, X2)

Open Space only. A fighter with no `EngagementBudget` (no Assault arena) and `start_engaged == false` builds an
`AnchorIdle` on `patrol_anchor` (`Vector2.INF` = its spawn point; `SectorHub` sets one shared anchor per squad) and
starts in **IDLE**: a slow ring orbit (`idle_radius` 150, `idle_speed` 0.5 rad/s, angle = `idle_phase_offset +
member_index × TAU / member_count + idle_speed × t`, offset bounded to ±0.35 rad so it never undoes the spacing), no shots. Within `perceive_radius` (540, ≥ `fire_range`) it goes
**NOTICING** (one `blink_once`, nose on the player, `notice_time` 0.35 s), then APPROACH. Engagement is recomputed
every tick; a squad stays engaged while any member is (`hold_combat`) and goes **RETURNING** together beyond
`lose_radius` (900), `arrive`-ing at the anchor, then IDLE. Entering IDLE/RETURNING drops the pass in progress, closes a
LEAD's window and clears the path.

IDLE, NOTICING and RETURNING never interrupt a telegraph or burst: the phase change is retried every tick until
`is_bursting()` is false. Assault skips idle. `start_engaged` is a test seam that every combat test sets; real spawns
never do. `idle_phase_offset` is drawn from `rng` only when idle starts, so a seeded combat sequence is unchanged.

## Encounter lifecycle (Phase 13)

In the Open Space hub this ship is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. When the director gives the brain an `EncounterTether` it gains, on top of the hub idle above: a 2.0 s **track grace** after losing the player (it keeps chasing), a 5.0 s **search** at the last-seen point (cut short by the player re-entering `perceive_radius`: REENGAGE, a notice of `notice_time` x 0.5), a **leash** round the encounter anchor (past it the ship is LEASHED, goes home and ignores re-notice until it arrives; the group is ordered home on the tick a member enters LEASHED, and a hit re-engages members inside 0.75 x leash) and a **regroup slot**: RETURNING goes through `EnemyBrain.return_home()` -> `mover.regroup()`, so a squad spreads on a ring round its post instead of stacking. It is never despawned by the camera; only a dynamic encounter's cleanup frees it. With `tether == null` (Assault, any test that builds the brain alone) it behaves exactly as before. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`. Nothing here was play-tested.

## Squad reactions (Phase 14 t4, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.4)

Open Space only: the fighter answers its encounter's `SquadComms` channel; with `comms == null` (Assault, a scene-placed fighter) every line below is skipped
and the brain is bit-identical. **One reaction slot** (`_reaction_kind` / `_reaction_side` / `_reaction_lead` / `_reaction_sigma` / `_reaction_hold_until`,
written only by `_read_comms()`, which runs at the start of every brain tick) is consulted in `_kind_for()` (after `forced_pass_kind`, before the squad role)
and `_derive_pass()` (as `_lead`, unclamped, and the FRONTAL σ). A message is stored only when read in a combat phase (APPROACH, RUN_IN, EXTEND, TURN,
REPOSITION, COVER); in DISENGAGE, IDLE, NOTICING or RETURNING it is consumed and dropped.

| Message | Reaction |
|---|---|
| `TARGET_MARKED` (in range 1800 px, `react_ready`) | `claim()`: a FLANK its role side (required), a LEAD with one flank the side opposite its mate (required), a LEAD with both flanks never, a solo (or a LEAD with no flank) the side of the mark line it is on (preferred). Granted: the flank on that side + `REACTION_LEAD`; a solo flies the **outer lane** (`pass_offset + 2 x flank_lane_gap`). A marker's `REPOSITION` refreshes the mark once. |
| `PLAYER_BOOSTING` | `_reaction_lead = REACTION_LEAD` 1.2 s (unclamped: every comms-off latch sits at `LEAD_MAX` 0.8); a LEAD with exactly one flank also takes the flank opposite its mate (pincer). |
| `BEGIN_ATTACK` bomber | a solo: the far-side flank on the outer lane; a squad LEAD: σ on the far side; flanks unchanged. |
| `BEGIN_ATTACK` corvette | the next RUN_IN entry waits until message + `CORVETTE_FOLLOW_DELAY` 1.0 s (a breach ignores it), and that pass leads by `REACTION_LEAD`. |

Merging is field by field with precedence granted mark > corvette > bomber > boost. The slot is **spent at the RUN_IN latch it shaped** (`reactions_flown`,
`reaction_flown_kind`, `reaction_flown_lead`), never by `_begin_breach_pass()` (probe `latch_was_breach`) nor by a solo loiter's run that began with the slot
unused (`latch_skipped_slot`). A solo's loiter **freezes** the slot if it shaped S on arrival (nothing lands, no claim, a claim granted inside is `CLAIM_NONE`, the bound
waits) and ignores it otherwise. Cleared by: DISENGAGE, an `AnchorIdle` lifecycle IDLE / RETURNING / LEASHED (a SEARCHING interlude keeps it), a role change that
makes the kind illegal (the lead is kept), and the safety bound `REACTION_HOLD` 24.0 s after the last landed write (test seam `reaction_hold`). Side rule: a FLANK /
REAR never changes kind or side; a LEAD only into the flank opposite its one live mate. Gate `tests/integration/test_fighter_reactions.gd` (rows 1-19, both the
comms-on run and its comms-null control), helper `tests/helpers/fighter_reaction_pair.gd` (a director-spawned pair on the §42 player script).

## Idle profile (Phase 14 t13, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.12 / §2.13)

The shipped `fighter_config.tres` sets `idle_profile` **LOOP**. In IDLE (Open Space only) `EnemyBrain.tick_idle_squad()` flies it: the squad's LEAD, a member alone in its squad and a fighter with no squad fly the lopsided LOOP round `patrol_anchor` (within `idle_radius` + 30 px); every other member flies **FORMATION** on the LEAD (70 px back and 90 px aside per rank, the slot frame turning at most 2 x `idle_speed` rad/s), measured within 28 px of its slot while the lead loops. A new LEAD rebuilds the profile (from `rng_seed`; the brain `rng` never moves). `RING` keeps the shared ring line (`_idle_ring_angle()`).
**A Carrier's hangar child** (the director's `_adopt()` sets `idle_host` to the carrier) follows the carrier at the top of its tick (`follow_idle_host()`: `patrol_anchor` and `anchor_idle.anchor` move with it, so RETURNING goes to the carrier) and idles on **ESCORT**: a ring of `escort_radius` 220 round the carrier, slot = its squad's `member_index()`, with a dock leg every 3-5 laps into a live hangar's `Mouth` (one child per carrier at a time; it holds 2-4 s, backs out 120 px and rejoins; nothing is freed and no launch count or cap changes). Once the carrier is gone it circles its last position. Leaving IDLE (`enter_phase` of any other phase) ends a dock leg and releases the claim. The profile is ticked only from `_tick_idle()`. Gate `tests/integration/test_idle_escort.gd`. Nothing in it was play-tested.

## Assault: route actions (Phase 15)

In an Assault level this ship flies an authored route with its brain suspended (`RouteFollower`); it acts only through cues. Actions: **aimed_burst, forward_burst**. `FighterRouteActions`; fixed bursts, aimed at the player when they fire, only with the hull in view.
Actions draw no RNG, aim when they fire and release rounds only with the hull inside the shake-free `EnemyWorld.view_rect()`. Parameters and durations come from `describe()`; see [assault.md](../../../../docs/architecture/modules/assault.md) -> *Cues and route actions*. Open Space is unchanged (the brain).
