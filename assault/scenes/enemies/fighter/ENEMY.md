# Fighter — gun-armed Tier 1 fighter

**Status:** Implemented

The Fighter is the baseline shooter: a small, quick gunship that flies attack runs past you, alone or as a squad, and is manageable alone but dangerous in numbers. Fly out of the lane of its run and its burst, and shoot it while it turns for the next pass.

**Concepts:** [squads](../../../../docs/game/systems/squads.md) · [encounters](../../../../docs/game/systems/encounters.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [health and armour](../../../../docs/game/systems/health_and_armour.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [rounds](../../projectiles/enemy_bullet/ROUNDS.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Behaviour

The Fighter flies passes. A pass has a side it comes from, a straight line it flies along and a lane beside you where that line runs. It flies a curved lead-in to the start of the line, arriving already pointing along it, then runs past you at the lane's distance and shoots as it goes. When the run is over it turns wide, back toward you, and fires a close spray if its nose comes on you in the turn. It then breaks away, flies the lead-in of the next pass and goes again.

- **Which pass.** A lone Fighter alternates a pass on your left with a pass on your right, the first on the side it is already on.
- **Aiming.** It aims where you will be a moment from now, not where you are. A player who flies straight and fast is led by more than one who holds still.
- **Which gun.** From far away it fires a short burst of pulse rounds at a point it fixes when the burst starts. Close in, with its nose on you, it fires a longer spray of scatter rounds along its nose. In between it keeps the gun it used last, so it does not flicker between them. A close spray with the nose off you is skipped.
- **A player who moves.** If you cruise or boost away it cannot close on you, and its attack comes as a pass that goes by without touching you, now and then. It gives up a run that cannot reach you, and in the hub it goes home when you are far enough away.
- **Taking cover.** A Fighter with a wreck between itself and you slips behind the wreck, waits there out of your sight, and swoops straight out of cover into its pass. Only a lone Fighter or a squad's lead does this, and not again until its next run ([wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md)). An exploding wreck hurts the Fighter hiding behind it.
- **In a squad.** A formation fights as one squad ([squads](../../../../docs/game/systems/squads.md)): the Fighter closest to you leads head-on, the next two close as a pincer from both sides, and any more fly passes at the back that never fire, so at most three shoot at once. The lead goes first and the flanks answer. When the lead dies the next one takes its place. A Fighter also reacts to what its squad's other ships do: a mark on you, a boost, a Bomber's drop or a Corvette's volley ([squads](../../../../docs/game/systems/squads.md)).
- **Waiting in the hub.** A Fighter that has not noticed you flies a loop round its post; a squad's other Fighters fly behind its lead. When you come close it turns its nose on you and attacks. A Fighter launched from a Carrier circles the Carrier instead and now and then docks into a bay ([squads](../../../../docs/game/systems/squads.md#waiting-as-a-group)).

### Telegraphs

Before each burst its light turns yellow, then it turns red while the rounds leave. It is never white: the aim point is fixed on the tick the light turns red, so there is no earlier moment to read it by. A close spray goes along the nose, which keeps following you. The light colours are on [attack warnings](../../../../docs/game/systems/attack_warnings.md#colours). The hit flash and the light are all its sprite shows of its state; it begins to smoke when nearly dead.

### Counterplay

Leave the lane of its run, or boost away: a Fighter that cannot close on you only flies a pass that misses. Shoot it as it turns back in after its run. Kill a squad's lead first, then the flanks; the ones at the back never fire. Wrecks give it cover, so shoot the wreck, and an exploding wreck hurts what hides behind it.

### Assault and Open Space

- **Open Space:** it idles round a post in the hub until you come close, notices you, fights in passes for as long as you stay, and goes home when you are far away. It never breaks off.
- **Assault:** a Fighter without a route stays inside the corridor and leaves after a few seconds or two passes. The passes there are sweeps across the corridor, and one aimed burst fits in the time it has, so in the corridor it never fires the close spray. A mission's Fighters fly a drawn route with the brain suspended and fire only on cues ([enemy routes](../../../../docs/game/systems/enemy_routes.md)); the passes, the squad rules and cover never apply there.

### Difficulty

The level changes how long it telegraphs, how soon it can fire again, how well it aims and how widely it scatters, how long its squad waits for each other, how long it takes to decide and how far ahead of you it aims. Its hull, damage, speed and burst sizes stay the same, and pools grow with the shorter period. A route Fighter plays as Normal. The shared rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

## Design checklist

**Combat verb:** Can you evade its attack run?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | Dark hull, red centre stripe, twin engines, drawn 42 × 56 (class 56–72, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | Passes 160 px beside the player (`pass_offset`, plus `flank_lane_gap` 100 for the outer flank), from 480 px (`standoff_radius`). |
| 3 | Movement signature? | Acceleration-limited attack runs (`acceleration` 700, `turn_rate` 1.8): curved lead-in, straight pass, wide turn, second pass (`test_a_pass_cycle_runs_the_whole_phase_sequence` in `test_fighter.gd`). |
| 4 | How does it attack? | 3–5 Pulse Rounds aimed ahead (`aimed_min` / `max`) from far, 5–7 Scatter Rounds out of the nose below `forward_range` 325. |
| 5 | Player approaches from behind? | It does not turn on the spot: the pass is built on the player's heading, so it flies a lead-in round to the front (`test_fighter.gd`). |
| 6 | Player boosts away? | It degrades to a breach-shaped pass about every 15 s against a 200 px/s cruise; `run_in_max` 4 s ends a stuck run; it goes home beyond `lose_radius` 900. |
| 7 | Fights off-screen? | Open Space: yes, by distance alone, no camera. Assault: confined to the corridor until it leaves (`engage_seconds` 6, `passes` 2). |
| 8 | Retreat or reposition? | Yes: TURN and REPOSITION to the next start point, clear of `reposition_min_radius` 288; DISENGAGE in Assault (`test_assault_disengages_when_the_second_pass_extends_out` in `test_fighter.gd`). |
| 9 | Distinct telegraph? | Yellow for `burst_telegraph` 0.3 s, then red while firing. Never white: an AIMED burst locks its aim point once, on the tick the light turns red (`test_a_far_snapshot_fires_an_aimed_pulse_burst_at_the_locked_point` in `test_fighter.gd`), so there is no lock window before the first round; a FORWARD burst fires along the nose, which keeps tracking the player. |
| 10 | Does killing it change the encounter? | Yes: a fallen LEAD is replaced and a REAR promoted (`test_fighter_squad.gd`). |
| 11 | Works in Open Space without camera coordinates? | Yes: `TargetInfo`, the squad board, a world-space patrol anchor (`test_open_space_cold_start_begins_idle_on_the_spawn_point` in `test_fighter.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the brain inside `inner_rect()`; on a route `aimed_burst` / `forward_burst` cues (`test_route_actions_guns.gd`). The Assault brain never reaches a TURN snapshot, so it never fires FORWARD there. |
| 13 | Does its sprite communicate its state? | Only the `StateLight` and the hit flash; the sprite does not change. It smokes from 35 % health (`LowHealthSmoke`, `test_base_enemy.gd`). |
| 14 | Armour, shields, weak points? | None: `max_health` 60, one `HurtBox`. |
| 15 | Works alone? | Yes: a solo alternates left and right flank passes (`test_a_solo_fighter_alternates_flanks_at_the_lane` in `test_fighter.gd`). |
| 16 | Better combined with? | Its own V3 pincer, and the Bomber or Missile Corvette (`bomber_fighters`, `corvette_fighters`); it reacts to their attacks (`test_fighter_reactions.gd`). |
| 17 | Deterministic tests? | `test_fighter.gd`, `test_fighter_squad.gd`, `test_route_actions_guns.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** never white: an AIMED burst locks its aim as the light turns red, with no lock window (accepted: fixing it would change the attack timing; a route burst does the same at its first round); state on the light only (accepted); against a boosting player its attack degrades to a breach-shaped pass about every 15 s (accepted: boosting away is how the player breaks off); two fighters can come together after a squad member dies, and a late flank can leave an Assault pass without firing (accepted; an open owner decision, as is that fighters collide with one another). An open space attack can start outside the view with no warning (accepted: there is no off-screen marker). Nothing was play-tested.

## Stats

| Property | Value | Setting |
|---|---|---|
| Health | 60 | `max_health` in `fighter_config.tres` |
| Contact damage | 20 | `collision_damage` in `fighter_config.tres`; `Fighter._apply_config()` writes it onto `ContactHitBox.damage` |
| Pulse Round damage | 8 | `aimed_damage` |
| Scatter Round damage | 6 | `forward_damage` |
| Round speed | Pulse 300, Scatter 420 | `aimed_speed`, `forward_speed` |
| Route burst damage | 8 | `bullet_damage` |
| Speed, acceleration, braking | 300, 700, 700 | `max_speed`, `acceleration`, `braking` |
| Turn rate | 1.8 rad/s (turn radius ≈ 167 px) | `turn_rate` |
| Body | one circle of radius 13 scaled 2.2 (hull radius 28.6 px), shared by the body, `HurtBox` and `ContactHitBox` | `fighter.tscn` `CircleShape2D` |
| Sprite | `fighter.png` (64×64, drawn nose-up: dark hull, pale-blue edge light, red centre stripe, twin engines) in a single-frame `AnimatedSprite2D` flipped 180° by `_rotate_sprite`, so the nose is down in the root frame; `StateLight` sits on the cockpit at (0, 12); steel-blue edge light on the outline (`scripts/rim-sprite.sh`) so it reads against space | `fighter.tscn`; `sprite_forward_angle` PI/2 |
| Threat cost | 2 | `threat_cost` in `fighter_config.tres` |
| Hazard avoidance / margin / resistance | 0.8 / 60 / 0.1 | `hazard_avoidance`, `hazard_margin`, `hazard_resistance` |
| Wreck chance / size | 0.2 / 0 (small) | `wreck_chance`, `wreck_size` |
| Pass | starts 480 px from the player (`standoff_radius`), lane 160 px (`pass_offset`), the outer flank 100 px further out (`flank_lane_gap`) | `standoff_radius`, `pass_offset`, `flank_lane_gap` |
| Lead-in | seek target 220 px ahead on the pass line; handover within 80 px of the start; a run is at least 200 px long; repositions clear 288 px | `lookahead`, `start_tolerance`, `min_run_length`, `reposition_min_radius` |
| Passes, run limit, regroup | 2 passes; a run ends after 4 s; in Open Space it loiters 1.5 s between passes; a reposition's deadline allowance 3 s | `passes`, `run_in_max`, `regroup_seconds`, `reposition_max` |
| Prediction | the player's position 0.3–0.8 s ahead; a squad reaction leads 1.2 s | `aim_lead_min`, `aim_lead_max`, `reaction_lead` |
| Weapon mode | fires from 520 px; Scatter below 325 px, Pulse from 385 px (hysteresis 60), nose within 12° | `fire_range`, `forward_range`, `mode_hysteresis`, `nose_cone_deg` |
| Burst | telegraph 0.3 s; at least 1.2 s between two bursts | `burst_telegraph`, `min_burst_period` |
| Pulse burst | 3–5 rounds, 0.10 s apart, accuracy 0.7, spread 0.035 | `aimed_min`, `aimed_max`, `aimed_gap`, `aimed_accuracy`, `aimed_spread` |
| Scatter burst | 5–7 rounds, 0.05 s apart, spread 0.13 | `forward_min`, `forward_max`, `forward_gap`, `forward_spread` |
| Assault budget | 6 s; leaves at 520 px/s | `engage_seconds`, `exit_speed` |
| Squad | REAR passes from 560 px; a flank waits up to 2.0 s, the lead up to 3.5 s; a run that would cross a mate's within 0.4 s is delayed | `rear_standoff_radius`, `flank_wait_max`, `lead_wait_max`, `flank_stagger` |
| Hub idle | notices inside 540 px; loses you beyond 900 px; notice time 0.35 s; the loop stays within 150 px of its post; idle speed 0.5 rad/s; the shipped config sets LOOP | `perceive_radius`, `lose_radius`, `notice_time`, `idle_radius`, `idle_speed`, `idle_profile` in `fighter_config.tres` |
| Carrier escort | circles its carrier at 220 px | `escort_radius` |
| Cover | looks within 500 px; stands 40 px beyond the wreck; holds 1.2 s; breaks cover when you come within 300 px; at most 5.0 s; needs 5.0 s of budget; keeps 3.0 s back for the pass | `cover_search_radius`, `cover_gap`, `cover_hold`, `cover_break_range`, `cover_max`, `cover_min_budget`, `cover_pass_reserve` |
| Pools | 20 Pulse Rounds, 8 Scatter Rounds | `pool_size` of `AimedPool`, `ForwardPool` in `fighter.tscn` |

Difficulty values (`FighterConfig.DIFFICULTY_LEVERS`; judgement numbers, not play-tested; the pools only grow):

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Burst telegraph (s) | 0.39 | 0.3 | 0.255 | 0.25 | `burst_telegraph` |
| Shortest time between bursts (s) | 1.56 | 1.2 | 0.96 | 0.9 | `min_burst_period` |
| Pulse accuracy | 0.35 | 0.7 | 0.85 | 0.85 | `aimed_accuracy` |
| Pulse / Scatter spread | 0.0455 / 0.169 | 0.035 / 0.13 | 0.028 / 0.104 | 0.028 / 0.104 | `aimed_spread`, `forward_spread` |
| Flank wait / lead wait (s) | 3.0 / 5.25 | 2.0 / 3.5 | 1.6 / 2.8 | 1.6 / 2.8 | `flank_wait_max`, `lead_wait_max` |
| Flank stagger / run limit (s) | 0.6 / 6.0 | 0.4 / 4.0 | 0.32 / 3.2 | 0.32 / 3.2 | `flank_stagger`, `run_in_max` |
| Cover hold (s) | 1.68 | 1.2 | 0.96 | 0.84 | `cover_hold` |
| Reposition allowance (s) | 4.2 | 3.0 | 2.4 | 2.1 | `reposition_max` |
| Notice time (s) | 0.49 | 0.35 | 0.28 | 0.245 | `notice_time` |
| Prediction (s) | 0.18–0.48 | 0.3–0.8 | 0.36–0.96 | 0.36–0.96 | `aim_lead_min`, `aim_lead_max` |
| Squad reaction lead (s) | 0.72 | 1.2 | 1.44 | 1.44 | `reaction_lead` |
| Pulse pool / Scatter pool | 20 / 8 | 20 / 8 | 25 / 14 | 30 / 14 | `Fighter.difficulty_pool_sizes()` |

The brain's constants of the same names as the leads (`LEAD_MIN`, `LEAD_MAX`, `REACTION_LEAD`) stay as the Normal defaults, and a test pins that they equal the config. `Fighter` sizes its pools from `difficulty_pool_sizes(cfg)` after the level is applied, so a shorter period never starves a pool. At Easy and Normal that function asks for 15 / 7 and 20 / 7, under the scene's 20 / 8. The reaction lead reads with a hold of 24.0 s (`REACTION_HOLD`) after its last write, and a Corvette's volley delays the next run by 1.0 s (`CORVETTE_FOLLOW_DELAY`); both are brain constants.

## Implementation

### Scene

`Fighter` root, `Brain` (`FighterBrain`), `EnemyMover` (`constraint_mode = AUTO`), `StateLight`, the shared body /
`HurtBox` / `ContactHitBox` circle, and:

- `AimedAttack` + `ForwardAttack` — `AttackController`s, `driven_by_brain`, `enabled = false`;
- `AimedPool` (Pulse Round, 20) and `ForwardPool` (Scatter Round, 8) — **direct children of the root**:
  `BulletPool` takes its `container` export, else the nearest ancestor in group `projectile_container`, and only then its
  grandparent, so where no ancestor is in the group a pool under a controller would carry its live bullets with the ship. Gated by `tests/integration/test_fighter.gd`.

There is no `AIStateMachine` and no `states/` folder. The root script is `fighter.gd` and the config `fighter_config.tres` (a flat `FighterConfig`, `@export_group`ed); `Fighter._apply_config()` copies it onto the health, mover, contact hitbox, both attack patterns and the brain, so the `.tres` wins over the scene. The config's groups are Movement, Geometry, Prediction, Attack, Tactics, Idle, Cover and Route. The pin `turn_rate × max_speed ≤ acceleration` is asserted in `tests/integration/test_fighter.gd`.

Pool sizes come from `Fighter.difficulty_pool_sizes()` (`EnemyRounds.pool_size_for(...)`): the aimed burst
(5 × ceil(4.67 s / 1.2 s)) is 20; the Scatter pool is 8.

### Brain and phases

`FighterBrain.Phase`: `APPROACH, RUN_IN, EXTEND, TURN, REPOSITION, DISENGAGE, IDLE, NOTICING, RETURNING, COVER` (the idle phases and COVER were appended, so the earlier values did not move). `phase_changed(new_phase: int)`
fires on every transition; `enter_phase()` is the one transition path.

**A pass** is a bearing `b` (the side it comes from), a run direction `u = −b` and a lane `l ⟂ u`. It
starts at `S = P̂ + b·standoff_radius + l`, on the pass line `P̂ + l + u·t`, so the closest approach equals `|l|`.
`P̂` is the player predicted 0.3–0.8 s ahead. `h` = the player's velocity direction above 40 px/s, else its facing;
in Assault always UP.

| `PassKind` | `b` | `l` |
|---|---|---|
| `FLANK_LEFT` | `left(h)` | `h·pass_offset` (160, ahead) |
| `FLANK_RIGHT` | `right(h)` | `h·pass_offset` solo; `h·(pass_offset + flank_lane_gap)` (260) role-shaped |
| `FRONTAL` | `h` | `right(h)·σ·pass_offset`, σ the fighter's own side, flipping each FRONTAL pass |

A solo fighter alternates `FLANK_LEFT`/`FLANK_RIGHT`, the first matching the side it is on. `forced_pass_kind` (≥ 0) is
the test seam and the squad roles' hook. The pass is re-derived every tick until RUN_IN and **latched from RUN_IN
entry to EXTEND's end**, the lead time included. Read-only fields for tests and the squad: `pass_kind`, `pass_bearing`,
`pass_dir`, `pass_lane`, `pass_anchor` (this tick's P̂), `pass_start`, `seek_target`, `passes_done`.

- **APPROACH** — a `DubinsPath` lead-in to S, arriving pointing along the run heading `g` (`u`, plus the lane's
  sideways velocity for a moving player). Each 16 px sample must stay clear of where the player will be then, by
  `min(standoff_radius, |S − P̂|) − 1`. Inside that radius less 24 px it **breaches**: RUN_IN at once as a
  FRONTAL-shaped pass from the current bearing (lane ⟂ the new `u`, on the side it is drifting to). With no clear path
  it falls back to ring routing (a point on the standoff ring at most 90° round toward S). Handover within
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
- **COVER** — waits behind a wreck before the pass; see [Cover](#cover). Entered only from APPROACH's first tick.
- **DISENGAGE** — Assault only, when the `EngagementBudget` (`engage_seconds`) expires or `passes` passes are done:
  releases the corridor constraint, raises the mover to `exit_speed`, curves toward the nearest edge of the projectile
  world rect and frees itself once outside it. Open Space never disengages. **Deferred** while a telegraph or burst
  runs, to the burst's end (worst case 0.3 + 4 × 0.10 = 0.7 s).

**Assault rules.** The corridor is `mover.constraint.inner_rect()`. A flank lane that would sit within the hull of the
corridor top flips behind the player; a FRONTAL lane too close to a side wall flips σ. S is clamped along the run axis
into the corridor shrunk by `2 × 1.1 × turn radius + hull`, so the lead-in loop fits. If the clamped run is shorter
than `min_run_length`, the pass comes from the other side. Flank passes are therefore horizontal sweeps across the
corridor. At the shipped 6 s budget one lateral pass with one AIMED burst fits, and the fighter leaves during EXTEND,
so **Assault never reaches a TURN snapshot and never fires FORWARD** today.

**Moving player.** Against a player cruising at 200 px/s the fighter closes at only ≈ 100 px/s along its course, and
REPOSITION usually cannot reach a moving S before its deadline. The steady state is therefore a **breach-shaped pass
about every 15 s**, none of which touches the player (`test_a_cruising_player_still_gets_attack_runs_that_never_touch_it`).
A holding player gets a flank pass about every 10 s.

#### Squad

A formation spawned by `WaveManager` shares one `SquadController` ([squads](../../../../docs/game/systems/squads.md)): `Fighter.squad` is written before `add_child` and
`Fighter._ready()` joins it. A fighter leaves the board on DISENGAGE entry or when a route suspends it (`on_suspended()`); a squad of one
is a solo fighter (every rule below is gated on two or more members). Gated by `tests/integration/test_fighter_squad.gd`
(dual, through a real `WaveManager`).

| Role (`role_of()`, read every tick) | Pass kind | Fires |
|---|---|---|
| LEAD (closest to the player) | FRONTAL, head-on down one side | yes |
| FLANK_LEFT / FLANK_RIGHT | the pincer: FLANK_LEFT on lane `pass_offset`, FLANK_RIGHT on `pass_offset + flank_lane_gap` | yes |
| REAR (4th and later) | `PassKind.REAR`, a dry pass from `rear_standoff_radius` on its own lane, one `flank_lane_gap` further out per `rear_index` | **no** — no burst, no light |

- **Latch.** `pass_role` is latched with the pass at RUN_IN entry and released at EXTEND's end; a role change mid-run
  takes effect on the next pass. A fighter demoted to REAR mid-run stops firing at once.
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
  too, and the kept list is read, never written.
  Measured 0 overlaps over a full cycle on 168 V3/W5 layouts; **after a member dies** the recomputed roles can still
  bring two fighters together (not asserted).
- **Assault budget.** Holds are bounded by the `EngagementBudget`: a member never starts a run that would not reach its
  closest approach in time, so a flank that crossed most of the corridor can hold and leave without firing (7 of 84
  dense layouts; an open owner decision).
- Fighters physically collide with each other in game (layer 1 / mask 1; an open owner decision).

### Weapons

Ticked every AI tick before the phase logic. **Legs:** leg A = RUN_IN (+ EXTEND), leg B = TURN; at most one burst per
leg, and at least `min_burst_period` (1.2 s) between two burst starts. The rounds are on [rounds](../../projectiles/enemy_bullet/ROUNDS.md).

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

### Cover

A fighter that has a wreck on its way in slips behind it, waits there out of the player's sight, then swoops out of cover straight into its pass ([wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md)).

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
  - The claimed wreck is skipped by the mover's avoidance, so the fighter can reach C.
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
  Add to that the spawn-tick check and wrecks drifting away from the top: an unrouted Assault fighter almost never takes
  cover, and level 1's route fighters never do.
- **Bait.** Explosive wrecks pass the rules like any other. C is inside their 110 px blast, so a player who shoots the
  wreck hurts the fighter hiding behind it.
- **Drifting wrecks.** A settled fighter rides its wreck's drift, so in Assault, and on a moving Open Space death wreck,
  it leaves cover heading along the drift rather than the nose. That costs at most a turn at the start of the pass.

### Route actions

`BaseEnemy.suspend_ai()` calls `FighterBrain.on_suspended()`, which now only leaves the squad, drops its claims, turns the light off
and disables the attack controllers: **no fire starts there**. A route fighter fires only on a cue ([enemy routes](../../../../docs/game/systems/enemy_routes.md)), through
`fighter_route_actions.gd` (found by the `<root script basename>_route_actions.gd` rule; the file declares no class). Actions: **aimed_burst, forward_burst**.

- `aimed_burst(count 4, gap 0.12, speed = config.aimed_speed, lead 0.0, telegraph 0.25)`: Pulse rounds from `AimedPool`, aimed at the
  player (plus `lead` seconds of its velocity) when the first round leaves.
- `forward_burst(count 6, gap 0.08, speed = config.forward_speed, telegraph 0.2)`: Scatter rounds from `ForwardPool` along the nose
  at the first round.

Both: `StateLight` CHARGING for the telegraph, ARMED while the rounds leave, OFF at the end; the direction is **fixed at the first
round** and shared by the whole burst; a round is released only while the hull centre is inside the shake-free view (one due while it
is out is skipped); no random numbers; one burst at a time (a second cue is refused); damage `config.bullet_damage` (8, `Route` group).
The counts and gaps are *(judgement)*. `describe()`: duration = telegraph + (count − 1) × gap, `fires` true. Gate `tests/integration/test_route_actions_guns.gd`. The cue code is in [assault_routes.md](../../../../docs/architecture/modules/assault_routes.md#cues-and-route-actions).

### Encounter use

In the Open Space hub the Fighter is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. The tether, track grace, search, leash and regroup slot are the shared rules of [encounters](../../../../docs/game/systems/encounters.md); with `tether == null` (Assault, any test that builds the brain alone) it behaves as without them. A notice after a search is `notice_time` × 0.5. A squad stays engaged while any member is (`hold_combat`) and goes RETURNING together. The patrol `fighters` (2 Fighters, threat 4) posts at 1500 px and 180° from the hub centre: [encounters](../../../../docs/game/systems/encounters.md#patrols) and the hub map in [open_space.md](../../../../docs/architecture/modules/open_space.md#patrols). It posts `BEGIN_ATTACK` when the LEAD enters RUN_IN ([squads](../../../../docs/game/systems/squads.md)). Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `tests/unit/test_encounter.gd`.

#### Hub idle

Open Space only. A fighter with no `EngagementBudget` (no Assault arena) and `start_engaged == false` builds an
`AnchorIdle` on `patrol_anchor` (`Vector2.INF` = its spawn point; `SectorHub` sets one shared anchor per squad) and
starts in **IDLE**, where it flies its idle profile (see below), no shots. Within `perceive_radius` (540, ≥ `fire_range`) it goes
**NOTICING** (one `blink_once`, nose on the player, `notice_time` 0.35 s), then APPROACH. Engagement is recomputed
every tick; a squad stays engaged while any member is (`hold_combat`) and goes **RETURNING** together beyond
`lose_radius` (900), `arrive`-ing at the anchor, then IDLE. Entering IDLE/RETURNING drops the pass in progress, closes a
LEAD's window and clears the path.

IDLE, NOTICING and RETURNING never interrupt a telegraph or burst: the phase change is retried every tick until
`is_bursting()` is false. Assault skips idle. `start_engaged` is a test seam that every combat test sets; real spawns
never do. `idle_phase_offset` is drawn from `rng` only when idle starts, so a seeded combat sequence is unchanged.

#### Idle profile

The shipped `fighter_config.tres` sets `idle_profile` **LOOP**, so the hub patrol flies a loop, not a ring. In IDLE (Open Space only) `EnemyBrain.tick_idle_squad()` flies it: the squad's LEAD, a member alone in its squad and a fighter with no squad fly the lopsided LOOP round `patrol_anchor` (within `idle_radius` + 30 px); every other member flies **FORMATION** on the LEAD (70 px back and 90 px aside per rank, the slot frame turning at most 2 x `idle_speed` rad/s), measured within 28 px of its slot while the lead loops. A new LEAD rebuilds the profile (from `rng_seed`; the brain `rng` never moves). `RING` keeps the shared ring line (`_idle_ring_angle()`): a slow ring orbit at `idle_radius` 150 and `idle_speed` 0.5 rad/s, angle = `idle_phase_offset + member_index × TAU / member_count + idle_speed × t`, offset bounded to ±0.35 rad so it never undoes the spacing; no shipped config uses it.

**A Carrier's hangar child** (the director's `_adopt()` sets `idle_host` to the carrier) follows the carrier at the top of its tick (`follow_idle_host()`: `patrol_anchor` and `anchor_idle.anchor` move with it, so RETURNING goes to the carrier) and idles on **ESCORT** ([squads](../../../../docs/game/systems/squads.md#waiting-as-a-group); the code is in [global_enemy_ai.md](../../../../docs/architecture/modules/global_enemy_ai.md)): a ring of `escort_radius` 220 round the carrier, slot = its squad's `member_index()`, with a dock leg every 3-5 laps into a live hangar's `Mouth` (one child per carrier at a time; it holds 2-4 s, backs out 120 px and rejoins; nothing is freed and no launch count or cap changes). Once the carrier is gone it circles its last position. Leaving IDLE (`enter_phase` of any other phase) ends a dock leg and releases the claim. The profile is ticked only from `_tick_idle()`. Gate `tests/integration/test_idle_escort.gd`. Nothing in it was play-tested.

#### Squad reactions

Open Space only: the fighter answers its encounter's `SquadComms` channel ([squads](../../../../docs/game/systems/squads.md)); with `comms == null` (Assault, a scene-placed fighter) every line below is skipped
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
comms-on run and its comms-null control), helper `tests/helpers/fighter_reaction_pair.gd` (a director-spawned pair on a player script).

### Spawning

- WaveBuilder method: `b.fighter()` — see [enemy roster](../../../../docs/enemy-roster.md).
- `.formation(...)` on a fighter entry makes one squad of the whole formation ([Squad](#squad)); a V3 is LEAD + both flanks,
  a W5 adds two REARs. Loose lines in one wave share a squad only through `.squad(&"w<n>f")`.
- Level 1's fighters are route spawns of `level_1_layout.tscn`: each flies a drawn route with its brain suspended and fires
  only on `aimed_burst` / `forward_burst` cues ([Route actions](#route-actions)). The attack runs, the squad rules and [Cover](#cover) therefore never apply
  there. They run in the Open Space hub and would run for an unrouted Assault spawn; no shipped Assault spawn has one (a Space
  Fortress fighter escort flies its bay's `AssaultRoute`). The per-level placement is in [assault_levels.md](../../../../docs/architecture/modules/assault_levels.md).
  Gates: `tests/integration/test_layout_lint.gd` (density), `test_level1_layout_play.gd`, `test_level1_patterns.gd`.

### Tests

`tests/integration/test_fighter.gd` (scene, pools, pass geometry, weapons, Assault rules, idle, and
the cover rows, dual-mode: hide and run in, break range, one claimer, FLANK / LEAD, wreck freed or retired,
budget gate, no-wreck identity, each entry rule, the swoop boundaries and a 24-layout swoop sweep, every exit releasing
the claim, the Assault reserve, `cover_max`, once per RUN_IN / engagement, and a live-physics row on the 8× clock),
`test_fighter_squad.gd` (roles, window, separation, regroup), `test_enemy_dual_mode.gd` (both harnesses),
`test_enemy_rounds.gd` / `test_enemy_bullet_lifetime.gd` (the rounds it fires), `tests/unit/test_dubins_path.gd`,
`test_burst_clock.gd`, `test_difficulty_small_craft.gd` (the difficulty maps and pool growth), and the level-1 gates in [Spawning](#spawning).

### Files

```text
fighter/
├── ENEMY.md            ← this file
├── fighter.tscn
├── fighter.gd
├── fighter_brain.gd   (uses global/enemy_ai/dubins_path.gd)
├── fighter_route_actions.gd
└── fighter_config.gd / .tres
```
