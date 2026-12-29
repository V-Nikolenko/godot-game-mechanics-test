# Sniper — precision marksman

**Role:** Holds a long firing line on the player and fires a single fast rail shot after a telegraph.
**Fantasy / threat:** A patient sniper. The shot is broadcast by a red line that turns bright when it locks; reading that tell and stepping aside is the whole fight.

> **Build state:** the scene, config, rail round and trail, aim line, Assault exit, the AI relocation cycle (firing-point
> choice, line-of-sight refusal), the decoy (behind `decoy_telegraph`, on only at Very Hard), the art (a 48x64 canvas hull
> `sniper.png` and an 8x42 `sniper_barrel.png` whose length the brain scales), the hub idle and hub patrol are built. Level
> 1's snipers fly routes and shoot on cues.
> Plans: `docs/plans/cmufs7ele0015nm2xvag3vrwc/3-plan.md` §2.5, §2.8; `docs/plans/cmuyk2qq0008loa2xqwco8raj/3-plan.md` (the cycle).
> Known gaps: see `docs/epics-done/cmufs7ele0015nm2xvag3vrwc/REPORT.md`.

---

## Stats

| Property | Value |
|---|---|
| HP | 60 (`sniper_config.tres`; the `.tscn` Health node is overwritten in `_ready()`) |
| Damage | 20 contact (`ContactHitBox`); rail round 28 (`rail_damage`) |
| Speed | `max_speed` 320, `relocate_speed` 260, `break_speed` 320, `exit_speed` 320 |
| Score | 50 (`SniperConfig.score_value`; it used to be hardcoded in `_ready()`) |
| Sprite | `sniper.png` (nose-up, so `sprite_forward_angle = -PI / 2`) plus `sniper_barrel.png` on the `Barrel` node (rear end at y -4, tip at the `Muzzle`, y -46, once unfolded); steel-blue edge light on the outline (`scripts/rim-sprite.sh`, Phase 17) so it reads against space |
| Scene / config | `sniper.tscn` / `sniper_config.tres` (flat `SniperConfig`) |

---

## Behaviour & Movement

- **Mover:** `EnemyMover` AUTO. The brain only requests; it never writes `velocity` / `rotation`.
- **Rail round:** `RailPool` (a root child, size 2, not persistent) hands out `projectiles/enemy_bullet/rounds/rail_round.tscn` (`EnemyRounds.RAIL`): speed 2200, damage 28, capsule r 1.5 × h 24, `ProjectileLifetime` 4 s / 2400 px, no `WorldEnvironment`.
- **Rail trail:** every AI shot spawns a `RailTrail` (`rounds/rail_trail.gd`, a code-built `Line2D`) in the round's container. It follows the round until the round's `expired` (connected one-shot — a pooled round is recycled, not freed, so it never follows a parked round), or until the round is freed without `expired` (owner death, `cancel_active()`), then fades over `trail_fade` 0.4 s on its own clock and frees itself.
- **Aim line:** `Telegraph` (`SniperTelegraph`, the sniper's own `Node2D`) draws from the `Muzzle` marker toward an aim point, at least 900 px long: dim red, width 1 while tracking; near-white, width 3 once locked. The player weapon's `SniperAimVisualizer` is separate and untouched.
- **On a route (Phase 15 t13):** a route sniper (`RouteFollower`) is suspended and acts only on a `rail_shot` cue (`sniper_route_actions.gd`, `SniperRouteActions`). `rail_shot(aim = 0, lock = 0, lead = 0.0)` is `needs_stop`: refused unless the route clock is inside a stop's hold (or while a shot runs). The `Telegraph` line tracks `aim_point(lead)` for `aim` (0 = `aim_seconds` 1.3), freezes for `lock` (0 = `lock_seconds` 0.5; white COMMIT light), then one `RailPool` round (`rail_speed` / `rail_damage` plus a `RailTrail`) leaves the `Muzzle` along the frozen line. The barrel unfolds and folds through `SniperBrain.step_barrel()`. Line and round only while the hull is inside the shake-free view. `describe()` duration = the shipped `aim_seconds + lock_seconds`. Gate `tests/integration/test_route_actions_sniper.gd`.
- **Death / scoring:** `BaseEnemy` emits `died`, awards `score_value` 50.

---

## State Graph

`SniperBrain.Phase` (`sniper_brain.gd`; one script, an in-script enum; `enter_phase()` is the one transition and emits `phase_changed(new_phase: int)`):

```
ENTER ──arrived──► SETTLE ──still, LOS clear──► AIM ──1.3 s──► LOCK ──0.5 s, both lines clear──► FIRE
                     │  └─LOS blocked / 1.5 s─┐                  └─LOS blocked (refusal)─┐       │
                     ▲                        ▼                                         ▼       ▼
                  RELOCATE ◄──point chosen── BREAK_CONTACT ◄────────────────────────────┴───────┘
Assault budget expiry: DISENGAGE at once, except in AIM / LOCK, where it waits for the shot or the refusal.
With `SniperConfig.decoy_telegraph` (default false, true at Very Hard) SETTLE -> DECOY -> AIM: a 0.6 s dim orange line 25-35 deg off the player, CHARGING, never COMMIT, no round. A budget expiry in DECOY disengages at once.
```

### ENTER
Seeks the first firing point from `choose_firing_point()` — with no last bearing the score is pure travel, so it is the **nearest legal candidate** (fallback: the t12 `nearest_firing_point()` ring point) — at `relocate_speed`, with an arrival latch (`arrive_radius` 12 px, released at twice that). No fly-in timer: its length is `distance / relocate_speed`.

### SETTLE
Zero velocity, faces the player. Once under `settle_epsilon` 2 px/s it re-checks line of sight from the muzzle: clear → AIM, blocked → BREAK_CONTACT (a refusal). `settle_cap` 1.5 s (Normal; the `SETTLE_CAP` default) → BREAK_CONTACT.

### AIM / LOCK — the player's window
Stationary. AIM (1.3 s, light CHARGING, dim line) tracks the **full intercept** of the player for a 2200 px/s round, turning at most `aim_track_rate` 2 rad/s; the barrel unfolds over `barrel_unfold_seconds` 0.4. LOCK (0.5 s, light COMMIT, bright line) freezes the point. On the tick it would fire it re-checks line of sight to the player **and** along the locked line; either blocked → no round (a refusal) → BREAK_CONTACT.

### FIRE
One round along the locked line at `rail_speed` for `rail_damage`, plus its `RailTrail`; records the player-frame bearing of its position (`last_bearing`); the barrel folds over `barrel_fold_seconds` 0.3. Entered and left on the same tick.

### BREAK_CONTACT
`Steering.break_contact` at `break_speed`, lateral share on the side of the player's line (the player frame through the player) it is already on, so it never crosses the player's nose. Lasts at least `break_min` 1.0 s (so every shot is followed by a real retreat), then until `0.9 × range` or `break_cap` 2 s. Past `range + range_jitter` it stops and waits. Nothing legal → it holds and retries every `break_cap`. **Assault:** an outward request on an axis stops while it could still brake before the corridor's visible edge (at `break_speed`, half the acceleration, + 16 px); a remainder toward the player is turned round (a slide along the wall, which may cross the player's line — the corridor wins); in a corner it stops.

### RELOCATE
`arrive` at `relocate_speed`. Re-picks after `max(relocate_cap, trip / relocate_speed + 1 s)`.

### Choosing a firing point (`choose_firing_point()`)
In the **player frame** (the player's smoothed velocity, τ `velocity_smoothing` 0.3 s, while it moves at ≥ `frame_speed` 60; else its facing):
1. Seven seeds at ±60°, ±90°, ±135°, 180° (each ± `seed_jitter` 15°) plus `random_candidates` 3, at the mode's range ± jitter (Open Space 900 ± 100, Assault 680 ± 80).
2. Filters: Assault — inside `inner_rect()` shrunk by `fire_margin` 96; **path** — the straight route never passes closer to the player than `pass_clearance_ratio` 0.45 × range (or than the sniper already is); **forward cone** — not within 30° of a player moving ≥ 200 px/s.
3. Tiers after a shot: A ≥ 50° from the last firing bearing (`min_bearing_change` + a 5° slack, because the shot is fired from where it settles), B ≥ 45°, C the rest (the fallback for a cornered player, logged under `--verbose`).
4. Score `w_sep · Δ/180° − w_travel · travel / (2 · range)`; line of sight from each candidate in rank order, at most `max_los_rays` 6 rays.

Line of sight is `LineOfSight` (opt-in blockers: group `asteroids` or `blocks_line_of_sight()`); a fighter or the player never blocks.

### Cover (Phase 6; only while a hazard is registered)
With `Hazards.count() > 0` the choice also: rejects a candidate inside a non-blocking hazard (`hazard_margin`) or inside a wreck's body; adds **cover candidates** (no rng) for every free wreck (or one this sniper holds) within `cover_search_radius` 700 — the point on its far side at `radius + cover_gap` 50, peeked sideways in 30 px steps (4 at most, one extra step of margin, rays count against `max_los_rays`, two are kept for plain candidates) until the player is in view, kept within 0.65–1.35 × range of the player and outside every other hazard's `radius + hazard_margin`; and adds `w_cover` to any candidate within `cover_radius` 140 of a blocker. Taking a cover candidate **claims** the wreck (`HazardInfo.try_claim`), so the mover's avoidance skips it and a second sniper picks elsewhere; the claim is released on BREAK_CONTACT, DISENGAGE and when the sniper is freed. SETTLE next to a claimed wreck waits for the nose to finish turning before calling the line blocked. A travel-cap re-pick **keeps** a still-valid cover point (wreck alive, line clear) unless the new best scores more than `cover_hysteresis` 0.15 above it; no other pick is touched. With no hazard registered the pick and every rng draw are unchanged. `EnemyBrain.can_see_player()` is the shared line-of-sight query (false with no player).

---

## Config exports (added by t13; the rest are in `sniper_config.gd`)

| Export | Default | Meaning |
|---|---|---|
| `break_min` | 1.0 | BREAK_CONTACT never ends sooner (s) |
| `velocity_smoothing` | 0.3 | Player-velocity smoothing time constant (s) |
| `frame_speed` | 60 | Below this the player frame is its facing (px/s) |
| `forward_cone_speed` | 200 | The forward cone applies at or above this (px/s) |
| `seed_jitter` | 15 | Seed bearing jitter (deg) |
| `random_candidates` | 3 | Random bearings added to the seeds |
| `max_los_rays` | 6 | Ray cap per choice |
| `pass_clearance_ratio` | 0.45 | Relocation path clearance, as a share of the range |
| `barrel_unfold_seconds` / `barrel_fold_seconds` | 0.4 / 0.3 | Barrel animation (s) |
| `cover_search_radius` / `cover_gap` / `cover_radius` | 700 / 50 / 140 | Cover: wreck search reach, gap behind the wreck, "near cover" radius (px) |
| `w_cover` / `cover_hysteresis` | 1.0 / 0.15 | Score bonus near a blocker; re-pick margin that keeps a cover point |

---

## Difficulty (Phase 16 t5)

`SniperConfig`'s maps, applied to the private copy (route snipers stay Normal). Judgement numbers, not play-tested.

| Field | Easy | Normal | Hard | Very Hard |
|---|---|---|---|---|
| `aim_seconds` (floor 1.0) | 1.69 | 1.3 | 1.105 | 1.04 |
| `break_min` / `break_cap` (s) | 1.4 / 2.8 | 1.0 / 2.0 | 0.8 / 1.6 | 0.7 / 1.4 |
| `settle_cap` (s) | 2.1 | 1.5 | 1.2 | 1.05 |
| `aim_track_rate` (rad/s) | 1.2 | 2.0 | 2.4 | 2.4 |
| `min_bearing_change` (deg) | 45 | 45 | 50 | 60 |
| `random_candidates` / `seed_jitter` (deg) | 3 / 15 | 3 / 15 | 4 / 20 | 5 / 25 |
| `decoy_telegraph` | off | off | off | **on** |

`lock_seconds` 0.5 (the dodge window) and `relocate_cap` (a travel timeout) are the same at every level; so are HP and damage. The
rail pool (2) covers a round's life at every level (registry rule `sniper_rail_pool`). Gate `test_difficulty_specialists_a.gd`.

---

## Hub idle (t19)

Open Space only (`budget.active == false` and not `start_engaged`); Assault starts in combat and builds no `AnchorIdle`.
- `Phase` gains `IDLE`, `NOTICING`, `RETURNING` after `DISENGAGE` (values 9-11). `patrol_anchor` (default: the spawn
  position), `start_engaged` (test seam: skip the idle), `anchor_idle`.
- **IDLE** orbits `patrol_anchor` on a ring of `idle_radius` (150) at `idle_speed`; it never settles, aims or fires.
  **NOTICING** (`notice_time` 0.35 s): stands, blinks the light once, faces the player, then ENTER. **RETURNING**:
  `arrive` at the anchor, then IDLE.
- Radii: `perceive_radius` 700, `lose_radius` 1300. The §2.10 inequality is `lose_radius >= preferred_range +
  range_jitter + 200` (1200), so BREAK_CONTACT / RELOCATE never read as losing the player (asserted from the fields).
- **RETURNING never interrupts DECOY, AIM or LOCK**: the return is retried every tick until the shot (or refusal) is done.

## Spawn notes

- WaveBuilder method: `b.sniper()` — see `docs/enemy-roster.md`. Level 1's snipers are route spawns of `level_1_layout.tscn`; each fires one `rail_shot` per cue, from a stop.

## Tests

`tests/integration/test_sniper.gd` (cover rows at the end, dual-mode plus one live-physics row; the cycle specs run in both harnesses); route shots in `test_route_actions_sniper.gd`; the `Sniper` cases in `test_enemy_dual_mode.gd`; the rail round in `test_enemy_bullet_lifetime.gd`.

---

## Files

```
sniper/
├── ENEMY.md            ← this file
├── sniper.tscn
├── sniper.gd
├── sniper_brain.gd
├── sniper_telegraph.gd
└── sniper_config.gd / .tres
```

## Design checklist (IDEAS §43)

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

**Known gaps:** no reaction to a player closing in before AIM (accepted: that is the counterplay window); killing it changes nothing beyond removing its own shot (accepted: it is the long-range threat by design).

## Encounter lifecycle (Phase 13)

In the Open Space hub this ship is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. When the director gives the brain an `EncounterTether` it gains, on top of the hub idle above: a 2.0 s **track grace** after losing the player (it keeps chasing), a 5.0 s **search** at the last-seen point (cut short by the player re-entering `perceive_radius`: REENGAGE, a notice of `notice_time` x 0.5), a **leash** round the encounter anchor (past it the ship is LEASHED, goes home and ignores re-notice until it arrives; the group is ordered home on the tick a member enters LEASHED, and a hit re-engages members inside 0.75 x leash) and a **regroup slot**: RETURNING goes through `EnemyBrain.return_home()` -> `mover.regroup()`, so a squad spreads on a ring round its post instead of stacking. It is never despawned by the camera; only a dynamic encounter's cleanup frees it. With `tether == null` (Assault, any test that builds the brain alone) it behaves exactly as before. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`. Nothing here was play-tested.

## Squad reactions (Phase 14 t5, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.5)

Open Space only; `comms == null` is bit-identical. `_read_comms()` drains the inbox every tick in every phase. A `BEGIN_ATTACK` of kind `&"swarm"` **read in RELOCATE**
at a legal spot (the range band round the player plus arrival radius, and `can_see_player()`) sets `target_point` to the sniper's own position, marks it arrived
and enters SETTLE now, so it shoots while the drones commit. SETTLE still brakes to `settle_epsilon` before AIM: it never aims while moving. Read in any other
phase, or at an illegal spot, the message is consumed and dropped (so one posted in BREAK_CONTACT and still live never fires at RELOCATE's entry).

## Idle profile (Phase 14 t12, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.12)

The shipped `sniper_config.tres` sets **BURSTS** with `idle_burst_preset` = `PERCH`: hop to a perch on the ring, hold 2-4 s, hop again, capped at `relocate_speed`. `config.idle_profile` (an `IdleProfile.Kind`, default `RING` = the brain's own `mover.orbit(...)` line) is built lazily by `EnemyBrain.tick_idle_profile()` on the first IDLE tick (after every draw the brain makes at start, from its own `IdleProfile` rng, so the brain `rng` never moves), reset on IDLE entry and ticked only from `_tick_idle()`: NOTICING, combat and RETURNING never touch it. Open Space only (Assault has no IDLE). Reach is the ring's: within `idle_radius` + 30 px. Gate `tests/integration/test_idle_profile_families.gd` (kind from the shipped config, 60 s reach, the handover rows from two profile moments, the snapping negative control). Nothing in it was play-tested.

## Assault: route actions (Phase 15)

In an Assault level this ship flies an authored route with its brain suspended (`RouteFollower`); it acts only through cues. Actions: **rail_shot**. `SniperRouteActions`; fires only from a stop on screen, tracking then frozen aim line.
Actions draw no RNG, aim when they fire and release rounds only with the hull inside the shake-free `EnemyWorld.view_rect()`. Parameters and durations come from `describe()`; see [assault_routes.md](../../../../docs/architecture/modules/assault_routes.md) -> *Cues and route actions*. Open Space is unchanged (the brain).
