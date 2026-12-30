# Sniper — precision marksman

**Status:** Implemented

The Sniper holds a long firing line on you and fires one very fast rail shot after a telegraph: a red line that turns bright when it locks. Read that line and step aside before it locks; after each shot the Sniper retreats and picks a new firing spot.

**Concepts:** [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) · [projectiles](../../../../docs/game/systems/projectiles.md) · [encounters](../../../../docs/game/systems/encounters.md) · [squads](../../../../docs/game/systems/squads.md) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [hazards](../../../../docs/game/systems/hazards.md) · [health and armour](../../../../docs/game/systems/health_and_armour.md) · [enemy rounds](../../projectiles/enemy_bullet/ROUNDS.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Behaviour

The Sniper cycles through the same few steps for as long as it lives.

- **Arrive.** It flies to its first firing point, the nearest point that is allowed. There is no fly-in timer: the trip lasts as long as the distance takes.
- **Settle.** It stops dead and faces you. Only when it is almost still does it check that it can see you: if it can, it starts to aim; if it cannot, or if it has been settling too long, it breaks contact instead.
- **Aim.** Stationary, it draws a dim red line to the point where its shot would meet you, leading you the whole way, but it can only turn the line at a limited rate, so a sharp change of direction beats it. The barrel unfolds while it aims.
- **Lock.** The line turns bright and freezes. This is your window to leave the line. At the last moment it checks again that it can see you and that nothing blocks the locked line; if either fails, it fires nothing and breaks contact.
- **Fire.** One round leaves along the locked line, fast enough that it cannot be outrun, and leaves a trail behind it. The barrel folds away.
- **Break contact.** After every shot, hit or refused, it retreats for a real stretch of time, on the side of your line it is already on, so it never crosses your nose. Past a certain distance it stops and waits. If there is nowhere legal to go it holds and tries again.
- **Relocate.** It flies to a new firing point. The new spot differs from the last one by a good change of bearing from you, is not in front of you when you are moving fast, is not on a path that passes close by you, and in Assault lies inside the corridor. A seeded roll adds extra candidates, and the choice favours spots far in bearing from the last and near in travel. If the Sniper cannot reach the spot in good time it picks another.
- **Cover.** While a hazard exists, it avoids hazards and wrecks as firing points and prefers a spot behind a wreck, shifted sideways until it can see you. A Sniper that takes cover behind a wreck claims it, so no second Sniper takes the same one and its movement does not steer round it. It keeps a still-valid cover spot when it re-picks unless a clearly better spot exists. The rule of cover is on [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md).
- **A shot waits for the line.** It never aims while moving and never fires blind. Once its time in the fight runs out in Assault, it finishes a shot that is already in its aim or lock (or its refusal) and then leaves; in any other step it leaves at once.
- **A decoy.** At the highest difficulty, before the real aim it draws a short dim orange line at an angle off you. The decoy never turns bright, is not a lock and fires nothing.

### Telegraphs

A yellow state light and a dim red line while it aims, a white light and a bright wide line from the lock to the shot ([attack warnings](../../../../docs/game/systems/attack_warnings.md)). The line is long enough to reach into the view when the Sniper is off screen. The barrel unfolds before the aim and the decoy is a dim orange line. In Assault, a Sniper on a route draws the line only while its hull is inside the view.

### Counterplay

Leave the line before it locks, and keep moving across it: the aim leads you, but its turn rate is limited. After the lock the line is fixed, so any move off it wins. After each shot the Sniper retreats, which is the time to close in; before the aim it has no reaction to a player closing in and no rear defence. Cover works against you as well as for it: it fires from behind a wreck only when it can see you.

### Assault and Open Space

- **Open Space:** it patrols a slow ring round a post, notices you inside its sight radius, runs the whole cycle at long range and goes home when you are far enough away. Its firing range is longer than in Assault.
- **Assault:** it starts in combat at a shorter range, keeps its firing points inside the corridor, and leaves when its time in the fight runs out ([enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md)). A mission's Snipers fly a drawn route with the brain suspended and fire only when a cue says so, from a pause on screen ([enemy routes](../../../../docs/game/systems/enemy_routes.md)).

### Difficulty

The level changes how long it aims, how long it settles and retreats, how fast the aim turns, how much it must change bearing between shots, and how many candidates it picks among. The lock time never changes: it is your dodge window. A decoy line appears at the highest level only. A route Sniper plays as Normal. The shared rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

## Design checklist

**Combat verb:** Can you break the line before it locks?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A narrow hull with a long unfolding barrel, drawn 34 × 56 (class 48–64, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | 900 px in Open Space (`preferred_range`), 680 in Assault (`assault_preferred_range`). |
| 3 | Movement signature? | Relocates to a firing point, stops dead, shoots, breaks contact (`break_speed` 320). |
| 4 | How does it attack? | One rail round (`rail_damage` 28, `rail_speed` 2200) along a line frozen for `lock_seconds` 0.5. |
| 5 | Player approaches from behind? | Weak: no rear defence, and no reaction to a player closing in before AIM; it retreats (`break_speed` 320) only after a shot or a refusal (`test_after_the_shot_the_sniper_opens_the_range` in `test_sniper.gd`). |
| 6 | Player boosts away? | AIM tracks the full intercept at up to `aim_track_rate` 2 rad/s; it relocates to stay at range and gives up beyond `lose_radius` 1300. |
| 7 | Fights off-screen? | Open Space: yes, by distance alone, no camera. Assault: firing points stay `fire_margin` 96 inside the view. Its aim line (at least 900 px) reaches into the view. |
| 8 | Retreat or reposition? | Yes: BREAK_CONTACT then RELOCATE to a new bearing (`min_bearing_change` 45); DISENGAGE at `engage_seconds` 9. |
| 9 | Distinct telegraph? | Dim red aim line and yellow for `aim_seconds` 1.3, then a bright line and white for the lock (`test_sniper.gd`). |
| 10 | Does killing it change the encounter? | It removes the longest-range threat (`rail_damage` 28 from `preferred_range` 900) and its `Telegraph` line; nothing else changes. |
| 11 | Works in Open Space without camera coordinates? | Yes: the player frame and `TargetInfo`, no camera (`test_open_space_cold_start_begins_idle_and_assault_starts_in_combat` in `test_sniper.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the brain inside the corridor; on a route a `rail_shot` cue from a stop (`test_route_actions_sniper.gd`). |
| 13 | Does its sprite communicate its state? | The `Barrel` unfolds before it aims, plus the light and the `Telegraph` line. It smokes from 35 % health (`LowHealthSmoke`, `test_base_enemy.gd`). |
| 14 | Armour, shields, weak points? | None: `max_health` 60, one `HurtBox`. |
| 15 | Works alone? | Yes: its whole cycle needs no ally (`test_a_hub_sniper_stays_in_combat_through_a_full_cycle` in `test_sniper.gd`). |
| 16 | Better combined with? | Swarm Drones and flanking fighters (`swarm_sniper`, `sniper_ambush`, `carrier_sniper`); it shoots as a swarm commits (`SniperBrain._read_comms()`). |
| 17 | Deterministic tests? | `test_sniper.gd`, `test_route_actions_sniper.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** no reaction to a player closing in before AIM (accepted: that is the counterplay window); killing it changes nothing beyond removing its own shot (accepted: it is the long-range threat by design). The Design wording and the difficulty values were written from the code and judgement, not from play.

## Stats

Every value is read from `sniper_config.tres` (field named in Setting) unless another file is named; a field it does not set keeps the default in `sniper_config.gd`. Distances in px, times in s, speeds in px/s, turn rates in rad/s.

| Property | Value | Setting |
|---|---|---|
| Hull health | 60 (the `.tscn` `Health` node also says 60 and is overwritten in `_ready()`) | `max_health` |
| Contact damage | 20 | `collision_damage` |
| Rail round damage | 28 | `rail_damage` |
| Rail round speed | 2200 (round shape, life and trail: [enemy rounds](../../projectiles/enemy_bullet/ROUNDS.md)) | `rail_speed` |
| Rail round hitbox | a capsule, radius 1.5 × height 24 | `rail_round.tscn` → `CapsuleShape2D_rail` |
| Rail trail fade | 0.4 | `trail_fade` |
| Rail pool | 2 rounds, not persistent | `sniper.tscn` → `RailPool` `pool_size` |
| Speeds | cap 320, acceleration 520, braking 700, turn rate 4.0 | `max_speed`, `acceleration`, `braking`, `max_turn_rate` |
| Relocation speed | 260 (ENTER and RELOCATE) | `relocate_speed` |
| Break speed | 320 | `break_speed` |
| Exit speed (Assault) | 320 | `exit_speed` |
| Engagement budget (Assault) | 9.0 | `engage_seconds` |
| Firing range, Open Space | 900 ± 100 | `preferred_range`, `range_jitter` |
| Firing range, Assault | 680 ± 80 | `assault_preferred_range`, `assault_range_jitter` |
| Assault firing margin | 96 inside the corridor | `fire_margin` |
| Aim | 1.3, turning at most 2.0 | `aim_seconds`, `aim_track_rate` |
| Lock | 0.5 | `lock_seconds` |
| Barrel | unfolds in 0.4, folds in 0.3 | `barrel_unfold_seconds`, `barrel_fold_seconds` |
| Settle | still under 2 px/s; gives up after 1.5 | `settle_epsilon`, `settle_cap` |
| Arrival | within 12 of its point (released at twice that) | `arrive_radius` |
| Break contact | at least 1.0, until 0.9 × range or 2.0 | `break_min`, `break_cap` |
| Relocation cap | re-picks after the larger of 4.0 and the trip time plus 1 | `relocate_cap` |
| Firing-point seeds | seven at ±60°, ±90°, ±135°, 180°, each ± 15°, plus 3 random | `seed_jitter`, `random_candidates`; the seeds are constants in `sniper_brain.gd` |
| Player frame | velocity smoothed over 0.3; its facing below 60 px/s | `velocity_smoothing`, `frame_speed` |
| Forward cone | no point within 30° of a player moving at 200 or more | `forward_cone`, `forward_cone_speed` |
| Bearing change | at least 45° from the last firing bearing (a 5° slack in the first tier) | `min_bearing_change` |
| Path clearance | the route never passes closer than 0.45 × range | `pass_clearance_ratio` |
| Score weights | separation 1.0, travel 0.4 | `w_sep`, `w_travel` |
| Line-of-sight rays | at most 6 per choice | `max_los_rays` |
| Cover | wreck search 700; stands 50 behind the wreck; peeks sideways in steps of 30, at most 4; kept within 0.65–1.35 × range; near-cover radius 140; bonus 1.0; keeps a cover point unless a new one scores 0.15 more; 2 rays reserved for plain candidates | `cover_search_radius`, `cover_gap`, `cover_radius`, `w_cover`, `cover_hysteresis`; `COVER_PEEK_STEP`, `COVER_PEEK_STEPS`, `COVER_RANGE_MIN`, `COVER_RANGE_MAX`, `COVER_RESERVED_RAYS` in `sniper_brain.gd` |
| Decoy | 0.6 long, 25–35° off you, either side | `decoy_seconds`, `decoy_offset_min`, `decoy_offset_max` (on through `decoy_telegraph`) |
| Aim line | at least 900 long (300 past the aim point); tracking dim red, width 1; locked near-white, width 3; decoy dim orange, width 1 | `MIN_LENGTH`, `EXTEND`, colours and widths in `sniper_telegraph.gd` |
| Hub sight / lose radius | 700 / 1300 (at least 1200: `preferred_range` + `range_jitter` + 200, asserted from the fields) | `perceive_radius` / `lose_radius` |
| Hub notice beat | 0.35 (default) | `notice_time` |
| Hub patrol ring | radius 150, speed 0.5 | `idle_radius` / `idle_speed` |
| Hub idle profile | BURSTS, preset PERCH: hop to a perch on the ring, hold 2–4, hop again, capped at `relocate_speed` | `idle_profile` 3, `idle_burst_preset` 0 |
| Hazard profile | avoidance 1.0, margin 90, resistance 0.1 | `hazard_avoidance`, `hazard_margin`, `hazard_resistance` |
| Wreck | chance 0.3, small | `wreck_chance`, `wreck_size` 0 |
| Encounter cost | 4 | `threat_cost` |
| Body | one circle, r 14 scaled by 1.44, shared by the body, the hurtbox and the contact box | `sniper.tscn` → `CircleShape2D_se` |
| Sprite | `sniper.png`, 48 × 64, nose-up (`sprite_forward_angle` −π/2), steel-blue edge light on the outline so it reads against space; `sniper_barrel.png`, 8 × 42, on the `Barrel` node (rear end at y −4, tip at the `Muzzle`, y −46, once unfolded) | `sniper.tscn` |

### Per level

Applied to the private copy of the config; a route Sniper plays as Normal. Judgement numbers, not play-tested.

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Aim (s, floor 1.0) | 1.69 | 1.3 | 1.105 | 1.04 | `aim_seconds` |
| Break minimum / cap (s) | 1.4 / 2.8 | 1.0 / 2.0 | 0.8 / 1.6 | 0.7 / 1.4 | `break_min` / `break_cap` |
| Settle cap (s) | 2.1 | 1.5 | 1.2 | 1.05 | `settle_cap` |
| Aim turn rate (rad/s) | 1.2 | 2.0 | 2.4 | 2.4 | `aim_track_rate` |
| Bearing change (°) | 45 | 45 | 50 | 60 | `min_bearing_change` |
| Random candidates | 3 | 3 | 4 | 5 | `random_candidates` |
| Seed jitter (°) | 15 | 15 | 20 | 25 | `seed_jitter` |
| Decoy line | off | off | off | on | `decoy_telegraph` |

`lock_seconds` 0.5 (the dodge window) and `relocate_cap` (a travel timeout) are the same at every level; so are hull health and damage. The rail pool (2) covers a round's life at every level (registry rule `sniper_rail_pool`). Gate `test_difficulty_specialists_a.gd`.

## Implementation

### Scene

`sniper.tscn` with `sniper.gd` (`Sniper`) at the root, configured by the flat `SniperConfig` in `sniper_config.tres`. Children: `Sprite2D`, `Barrel`, the root `HurtBox` and `ContactHitBox`, `Health`, an `EnemyMover` (AUTO), the `Brain`, a `StateLight`, `Muzzle`, the `RailPool` and the `Telegraph`. Group `enemies`.

- **Mover:** `EnemyMover` AUTO. The brain only requests; it never writes `velocity` / `rotation`.
- **Death:** `BaseEnemy` emits `died`; points are on [scoring](../../../../docs/game/systems/scoring.md#base-points).

### Brain and phases

`SniperBrain.Phase` (`sniper_brain.gd`; one script, an in-script enum; `enter_phase()` is the one transition and emits `phase_changed(new_phase: int)`):

```text
ENTER ──arrived──► SETTLE ──still, LOS clear──► AIM ──1.3 s──► LOCK ──0.5 s, both lines clear──► FIRE
                     │  └─LOS blocked / 1.5 s─┐                  └─LOS blocked (refusal)─┐       │
                     ▲                        ▼                                         ▼       ▼
                  RELOCATE ◄──point chosen── BREAK_CONTACT ◄────────────────────────────┴───────┘
Assault budget expiry: DISENGAGE at once, except in AIM / LOCK, where it waits for the shot or the refusal.
With `SniperConfig.decoy_telegraph` (default false, true at Very Hard) SETTLE -> DECOY -> AIM: a 0.6 s dim orange line 25-35 deg off the player, CHARGING, never COMMIT, no round. A budget expiry in DECOY disengages at once.
```

- **ENTER** seeks the first firing point from `choose_firing_point()`: with no last bearing the score is pure travel, so it is the **nearest legal candidate** (fallback: `nearest_firing_point()`, a ring point) at `relocate_speed`, with an arrival latch (`arrive_radius` 12 px, released at twice that). No fly-in timer: its length is `distance / relocate_speed`.
- **SETTLE:** zero velocity, faces the player. Once under `settle_epsilon` 2 px/s it re-checks line of sight from the muzzle: clear → AIM, blocked → BREAK_CONTACT (a refusal). `settle_cap` 1.5 s (Normal; the `SETTLE_CAP` default) → BREAK_CONTACT.
- **AIM / LOCK, the player's window.** Stationary. AIM (1.3 s, light CHARGING, dim line) tracks the **full intercept** of the player for a 2200 px/s round, turning at most `aim_track_rate` 2 rad/s; the barrel unfolds over `barrel_unfold_seconds` 0.4. LOCK (0.5 s, light COMMIT, bright line) freezes the point. On the tick it would fire it re-checks line of sight to the player **and** along the locked line; either blocked → no round (a refusal) → BREAK_CONTACT.
- **FIRE:** one round along the locked line at `rail_speed` for `rail_damage`, plus its `RailTrail`; records the player-frame bearing of its position (`last_bearing`); the barrel folds over `barrel_fold_seconds` 0.3. Entered and left on the same tick.
- **BREAK_CONTACT:** `Steering.break_contact` at `break_speed`, lateral share on the side of the player's line (the player frame through the player) it is already on, so it never crosses the player's nose. Lasts at least `break_min` 1.0 s (so every shot is followed by a real retreat), then until `0.9 × range` or `break_cap` 2 s. Past `range + range_jitter` it stops and waits. Nothing legal → it holds and retries every `break_cap`. **Assault:** an outward request on an axis stops while it could still brake before the corridor's visible edge (at `break_speed`, half the acceleration, + 16 px); a remainder toward the player is turned round (a slide along the wall, which may cross the player's line: the corridor wins); in a corner it stops.
- **RELOCATE:** `arrive` at `relocate_speed`. Re-picks after `max(relocate_cap, trip / relocate_speed + 1 s)`.
- **DISENGAGE (Assault only):** releases the corridor and curves to the nearest edge of the world rect at `exit_speed`, freed once outside it.
- **Decoy:** the DECOY phase between SETTLE and AIM, behind `decoy_telegraph`, shows `SniperTelegraph.show_decoy_line()` and posts nothing.

**Choosing a firing point** (`choose_firing_point()`), in the **player frame** (the player's smoothed velocity, τ `velocity_smoothing` 0.3 s, while it moves at ≥ `frame_speed` 60; else its facing):

1. Seven seeds at ±60°, ±90°, ±135°, 180° (each ± `seed_jitter` 15°) plus `random_candidates` 3, at the mode's range ± jitter (Open Space 900 ± 100, Assault 680 ± 80).
2. Filters: Assault: inside `inner_rect()` shrunk by `fire_margin` 96; **path**: the straight route never passes closer to the player than `pass_clearance_ratio` 0.45 × range (or than the sniper already is); **forward cone**: not within 30° of a player moving ≥ 200 px/s.
3. Tiers after a shot: A ≥ 50° from the last firing bearing (`min_bearing_change` + a 5° slack, because the shot is fired from where it settles), B ≥ 45°, C the rest (the fallback for a cornered player, logged under `--verbose`).
4. Score `w_sep · Δ/180° − w_travel · travel / (2 · range)`; line of sight from each candidate in rank order, at most `max_los_rays` 6 rays.

Line of sight is `LineOfSight` (opt-in blockers: group `asteroids` or `blocks_line_of_sight()`); a fighter or the player never blocks. `EnemyBrain.can_see_player()` is the shared line-of-sight query (false with no player).

**Cover.** With `Hazards.count() > 0` the choice also: rejects a candidate inside a non-blocking hazard (`hazard_margin`) or inside a wreck's body; adds **cover candidates** (no rng) for every free wreck (or one this sniper holds) within `cover_search_radius` 700: the point on its far side at `radius + cover_gap` 50, peeked sideways in 30 px steps (4 at most, one extra step of margin, rays count against `max_los_rays`, two are kept for plain candidates) until the player is in view, kept within 0.65–1.35 × range of the player and outside every other hazard's `radius + hazard_margin`; and adds `w_cover` to any candidate within `cover_radius` 140 of a blocker. Taking a cover candidate **claims** the wreck (`HazardInfo.try_claim`), so the mover's avoidance skips it and a second sniper picks elsewhere; the claim is released on BREAK_CONTACT, DISENGAGE and when the sniper is freed. SETTLE next to a claimed wreck waits for the nose to finish turning before calling the line blocked. A travel-cap re-pick **keeps** a still-valid cover point (wreck alive, line clear) unless the new best scores more than `cover_hysteresis` 0.15 above it; no other pick is touched. With no hazard registered the pick and every rng draw are unchanged.

**Hub idle (Open Space only;** `budget.active == false` and not `start_engaged`; Assault starts in combat and builds no `AnchorIdle`). `Phase` gains `IDLE`, `NOTICING`, `RETURNING` after `DISENGAGE`. `patrol_anchor` (default: the spawn position), `start_engaged` (test seam: skip the idle) and `anchor_idle`.

- **IDLE** runs the shipped BURSTS profile on the ring round `patrol_anchor`; it never settles, aims or fires. **NOTICING** (`notice_time` 0.35 s): stands, blinks the light once, faces the player, then ENTER. **RETURNING**: `arrive` at the anchor, then IDLE.
- Radii: `perceive_radius` 700, `lose_radius` 1300. The inequality is `lose_radius >= preferred_range + range_jitter + 200` (1200), so BREAK_CONTACT / RELOCATE never read as losing the player (asserted from the fields).
- **RETURNING never interrupts DECOY, AIM or LOCK**: the return is retried every tick until the shot (or refusal) is done.
- **Idle profile:** `config.idle_profile` (an `IdleProfile.Kind`, default `RING`, the brain's own `mover.orbit(...)` line) is built lazily by `EnemyBrain.tick_idle_profile()` on the first IDLE tick (after every draw the brain makes at start, from its own `IdleProfile` rng, so the brain `rng` never moves), reset on IDLE entry and ticked only from `_tick_idle()`: NOTICING, combat and RETURNING never touch it. Reach is the ring's: within `idle_radius` + 30 px. Gate `tests/integration/test_idle_profile_families.gd` (kind from the shipped config, 60 s reach, the handover rows from two profile moments, the snapping negative control).

### Weapons

`RailPool` (a root child, size 2, not persistent) hands out `projectiles/enemy_bullet/rounds/rail_round.tscn` (`EnemyRounds.RAIL`); `rail_speed` and `rail_damage` are the Sniper's settings, the round's own shape and life are on [enemy rounds](../../projectiles/enemy_bullet/ROUNDS.md).

- **Rail trail:** every AI shot spawns a `RailTrail` (`rounds/rail_trail.gd`, a code-built `Line2D`) in the round's container. It follows the round until the round's `expired` (connected one-shot: a pooled round is recycled, not freed, so it never follows a parked round), or until the round is freed without `expired` (owner death, `cancel_active()`), then fades over `trail_fade` 0.4 s on its own clock and frees itself.
- **Aim line:** `Telegraph` (`SniperTelegraph`, the sniper's own `Node2D`) draws from the `Muzzle` marker toward an aim point, at least 900 px long: dim red, width 1 while tracking; near-white, width 3 once locked. The player weapon's `SniperAimVisualizer` is separate and untouched.

### Route actions

A route Sniper (`RouteFollower`) is suspended and acts only on a cue ([enemy routes](../../../../docs/game/systems/enemy_routes.md), [code](../../../../docs/architecture/modules/assault_routes.md#cues-and-route-actions)); `sniper_route_actions.gd` (it declares no class) accepts one action:

`rail_shot(aim = 0, lock = 0, lead = 0.0)` is `needs_stop`: refused unless the route clock is inside a stop's hold (or while a shot runs). The `Telegraph` line tracks `aim_point(lead)` for `aim` (0 = `aim_seconds` 1.3), freezes for `lock` (0 = `lock_seconds` 0.5; white COMMIT light), then one `RailPool` round (`rail_speed` / `rail_damage` plus a `RailTrail`) leaves the `Muzzle` along the frozen line. The barrel unfolds and folds through `SniperBrain.step_barrel()`. Line and round only while the hull is inside the shake-free view. `describe()` duration = the shipped `aim_seconds + lock_seconds`. A mission's stop for this cue is the aim, the lock and 0.4 s. Gate `tests/integration/test_route_actions_sniper.gd`.

### Encounter use

In the Open Space hub the Sniper is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. The tether, track grace, search, leash and regroup slot are the shared rules of [encounters](../../../../docs/game/systems/encounters.md); with `tether == null` (Assault, any test that builds the brain alone) it behaves as without them. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`.

- **Posts:** `TARGET_MARKED` at LOCK (claims 2) and `REPOSITION` at BREAK_CONTACT.
- **Answers:** `_read_comms()` drains the inbox every tick in every phase. A `BEGIN_ATTACK` of kind `&"swarm"` **read in RELOCATE** at a legal spot (the range band round the player plus arrival radius, and `can_see_player()`) sets `target_point` to the sniper's own position, marks it arrived and enters SETTLE now, so it shoots while the drones commit. SETTLE still brakes to `settle_epsilon` before AIM: it never aims while moving. Read in any other phase, or at an illegal spot, the message is consumed and dropped (so one posted in BREAK_CONTACT and still live never fires at RELOCATE's entry). The shared rule is on [squads](../../../../docs/game/systems/squads.md#what-each-message-does); `comms == null` is bit-identical.
- **Patrol and groups:** the patrol `sniper` (1700, bearing 135°, sees 700, loses 1300, leash 2100, threat 4) and the groups `sniper_ambush`, `swarm_sniper`, `carrier_sniper` and `strike_group` are on the hub map ([open space](../../../../docs/architecture/modules/open_space.md)) and the tables of [encounters](../../../../docs/game/systems/encounters.md); at most two live in random groups (`EncounterCatalog.TYPE_CAPS`).

### Spawning

WaveBuilder method `b.sniper()`, see [enemy roster](../../../../docs/enemy-roster.md). Level 1's snipers are route spawns of `level_1_layout.tscn`; the deep-space pair flies `sniper_corner_shot`, one `rail_shot` at each of its two stops, and on Easy the first volley is one shot ([assault levels](../../../../docs/architecture/modules/assault_levels.md)).

### Tests

`tests/integration/test_sniper.gd` (cover rows at the end, dual-mode plus one live-physics row; the cycle specs run in both harnesses); route shots in `test_route_actions_sniper.gd`; the `Sniper` cases in `test_enemy_dual_mode.gd`; the rail round in `test_enemy_bullet_lifetime.gd`; the per-level values in `test_difficulty_specialists_a.gd`; the encounter lifecycle in `test_encounter_lifecycle_brains.gd` and `test_encounter.gd`; the idle profile in `test_idle_profile_families.gd`.

### Files

```text
sniper/
├── ENEMY.md
├── sniper.tscn / .gd             Sniper (config, brain and telegraph wiring)
├── sniper_brain.gd               SniperBrain
├── sniper_telegraph.gd           SniperTelegraph (the aim line)
├── sniper_route_actions.gd       the `rail_shot` cue (declares no class)
└── sniper_config.gd / .tres      SniperConfig
```
