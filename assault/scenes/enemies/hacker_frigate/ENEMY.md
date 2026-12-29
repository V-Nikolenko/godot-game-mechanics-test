# Hacker Frigate — the electronic-warfare frigate that keeps out of your nose

The rules these effects share (what they stop, who they reach, how long): [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md).

**Role:** A medium frigate that attacks the player's tools rather than the hull (IDEAS §6.4). It hangs back at medium-long range on a lopsided arc,
slides out of the player's nose and off their flight line, and breaks off hard when rushed. Its weapon is the **Hijack Pulse**: a visible charge, then a
window in which control darts fly from its hull to the player's homing rockets and turn them back on the player.
**Fantasy / threat:** A support threat that is hard to pin down: it is never where the gun is pointing, and it punishes lazy rocket spam. The
counterplay is to hit it while it charges (any damage cancels the pulse), hold the homing rockets while it pulses, kill it (its darts vanish and its
claimed rockets fizzle), lure a claimed rocket into another enemy, or chase it down (a 420 px/s cruise catches it).

> **Build state (Phase 9, t9).** Built: the scene and shell, the flat config, `HackerFrigateBrain` (the full append-only `Phase` enum, every phase
> played), the Hijack Pulse (TELEGRAPH, PULSE, the `HijackPulse` dart, the Disruptor hook with `pulse_lock_seconds` 0 on Normal),
> `WaveBuilder.hacker_frigate()`, the measured Assault exit (`tests/helpers/ph9_exit_keys.gd`). **Disruptor (t10):** `assault/scenes/enemies/hacker_disruptor/` reuses these scripts with `pulse_lock_seconds` 1.5 (lock at PULSE end), 130 HP, score 110; not placed. **Art (t12):** `Hull` is `hacker_frigate.png` (96 x 96, nose-down), `Dish/Antenna` is `hacker_dish.png` (32 x 32) and the Disruptor alone wears an `Accent` fin (`hacker_disruptor_fin.png`, 32 x 32); gate `tests/integration/test_ph9_sprites.gd`. **Level 1:** one Hacker, a route spawn of `level_1_layout.tscn` with a `hijack_pulse` cue. Plan:
> `docs/plans/cmug23onr001pm52w9swwophy/3-plan.md` §2.10, §2.11; task plans `docs/plans/cmw5k4yk400aiqs2xujalkqzf/3-plan.md` (t8) and
> `docs/plans/cmw5k4yk700amqs2xuk3t1oge/3-plan.md` (t9).

---

## Stats

| Property | Value |
|---|---|
| HP | 120 (`hacker_frigate_config.tres`) |
| Damage | 15 contact (`ContactHitBox`, `ContactProfile` COLLISION). No gun: its weapon is the Hijack Pulse, which deals no damage itself |
| Speed | `max_speed` 230, `acceleration` 700 (the Support Ship's; a wrong-way orbit stops in 0.31 s), `max_turn_rate` 1.4; break-off burst 360 (Open Space); DISENGAGE `exit_speed` 300 |
| Body | one `CircleShape2D` r 40 shared by the body (layer 1 / mask 1), the `HurtBox` (512 / 65) and the `ContactHitBox` (256 / 0) |
| Dish | `Dish` (`Node2D` at (0, -8)) with an `Antenna` `Sprite2D` (`hacker_dish.png`, 32 x 32): folded at scale 0.6, it unfolds to 1.0 through TELEGRAPH and stays open in PULSE; the `StateLight` is its child |
| Light | `Dish/StateLight`: CHARGING (yellow) in TELEGRAPH, COMMIT (white) in PULSE, OFF otherwise |
| Darts | `DartPool` (`BulletPool`, `pool_size` 4, no `persist_after_owner_death`) of `HijackPulse` (`assault/scenes/projectiles/hijack_pulse/`) |
| Hull | `Hull` `Sprite2D` (`hacker_frigate.png`, 96 x 96, nose-down, narrow: about 36 px wide); the Disruptor adds an `Accent` fin sprite at (14, -6) turned 90 degrees; the hit flash animates `Hull:self_modulate`. Hull and fin carry a steel-blue edge light (`scripts/rim-sprite.sh`, Phase 17); the dish lens is unlit slate, so only the `StateLight` on it shines (no baked cyan, which reads as a shield) |
| Scene / config | `hacker_frigate.tscn` / `hacker_frigate_config.tres` (flat `HackerFrigateConfig`) |
| Hazards | `hazard_avoidance` 0.7, `hazard_margin` 80, `hazard_resistance` 0.4 (the corvette's); `wreck_chance` 0.4, `wreck_size` 1; score 90 |

Every value is a plan §2.19 *starting value* (judgement, not play-tested).

---

## Behaviour

`HackerFrigateBrain.Phase { HOLD_ARC, TELEGRAPH, PULSE, BREAK_OFF, DISENGAGE, IDLE, NOTICING, RETURNING }` (append-only),
`signal phase_changed(new_phase: int)`. `enter_phase()` is the one transition (and the test seam).

- **HOLD_ARC** (composed from the Missile Corvette's; copied, not inherited). It orbits the player at `held_range()` — `preferred_range` 720 (Open Space)
  or `assault_preferred_range` 520 (Assault) — plus a slow `sin` drift of ± `range_drift` 90 (period 6–9 s). The arc is **lopsided**: `orbit_dir` +1
  (clockwise on screen, the bearing angle growing) runs at `orbit_speed_cw` 0.18 rad/s, -1 at `orbit_speed_ccw` 0.30 rad/s, and the direction reverses
  every `reversal_min`..`reversal_max` 3–6 s (from the brain's rng). The motion is the corvette's target-angle pattern (`_orbit_angle += dir · speed · dt`,
  then `Steering.orbit` toward that point at up to `max_speed`); there is no APPROACH: the orbit's correction closes a far start at `max_speed`. The
  nose faces the player.
- **Bearing penalty** (§18.6: stay out of the easiest attack angle and off the route). Two cones round the player, read from `TargetInfo` and from the
  config **every tick**: the **nose cone** ± `nose_cone_deg` 30 round its facing, then the **route cone** ± `route_cone_deg` 25 round its velocity
  (only above `route_min_speed` 80 px/s). While its bearing lies inside one, the arc is forced toward that cone's **nearer edge** (on the centre line it
  keeps its direction) at `cone_escape_speed` 0.30 rad/s, and no reversal is drawn. `in_cone` / `cone_kind` report it. It does not out-turn a player who
  keeps turning: it slides out of a nose that stopped, the short way, in about 1.3–1.7 s. A player faster than 230 px/s simply outruns it.
- **BREAK_OFF** (entered from HOLD_ARC inside `min_range` 420 once `break_rearm_seconds` 1.0 have passed since the last one; the first move is made on the
  entry tick). **Open Space:** committed `mover.boost` bursts at `break_speed` 360 for `break_burst_seconds` 0.8 along
  `Steering.break_contact(..., break_lateral_weight 0.25)` (side from the rng on entry), re-issued at each burst's end. Against a closing threat
  `break_contact` doubles the lateral share, so the radial part is 360 / √1.25 ≈ 322 px/s: it out-runs a 300 px/s rusher and loses to the player's
  420 px/s cruise. **Assault:** no boost (the view clamp is a target clamp a boost would bypass): a `max_speed` request toward a point 230 px ahead along
  the same line, clamped into view. It ends beyond `min_range + break_exit_margin` (540 px) or after `break_max_seconds` 3.0, then the rearm.
- **TELEGRAPH / PULSE:** the Hijack Pulse, below. The arc goes on through both, both refuse a tow, and BREAK_OFF waits for the first HOLD_ARC tick
  after them.
- **EMP:** the `BaseEnemy` default (it answers EMP: halts, not ticked for the window, stays shootable); a burst in progress ends with the halt, and
  BREAK_OFF re-issues one after the window. `on_emp_started()` cancels a TELEGRAPH and ends a PULSE at once, without the lock hook, each with a
  fresh cooldown (deviation D2); darts already flying finish.

### Assault (§2.10)

Every target point goes through `_clamp_into_view()`: `EnemyWorld.view_rect().grow(-(view_margin 60 + VIEW_CLAMP_PAD 8))`. The 8 px pad keeps the hull
itself inside `grow(-60)`: `Steering.orbit`'s 60 px/s correction floor makes a body parked on its point wobble ±2.6 px. `view_clamp_bound` reports
whether the last clamp moved its point. An `EngagementBudget(engage_seconds 9.0)`; at expiry **DISENGAGE** (the corvette's exit: release the
corridor, `exit_speed` 300, curve toward the nearest edge of the projectile world rect at `min(max_turn_rate, acceleration / exit_speed)`, free
once strictly outside). A TELEGRAPH is cancelled on the expiry tick; a PULSE finishes its window (the lock hook still fires), then DISENGAGE. **Measured exit:** worst 5.67 s over `corridor_starts()` at [230, 10] px/s (2166
runs, 0 capped). Never in an ENEMIES_CLEARED section (lint `clears_in_time`, `test_layout_lint.gd`).

**Build the exit probe calls only through `tests/helpers/ph9_exit_keys.gd`** (`hacker_exit()`, with the static `prepare_probe` as the
hook, never a lambda: the probe's memo keys on the Callable). A source sweep in `test_hacker_frigate.gd` fails a hand-built call.

### Hub idle

Open Space, not `start_engaged`: an `AnchorIdle` round `patrol_anchor` (`perceive_radius` 760, `lose_radius` 1600, `notice_time` 0.35,
`home_radius` = `idle_radius` 160) runs ahead of the phase dispatch and never interrupts a TELEGRAPH / PULSE.
- **IDLE:** a ring of `idle_radius` 160 round the anchor, lopsided like its arc: `idle_speed` 0.45 rad/s the ccw way, 0.45 · 0.18 / 0.30 = 0.27 the cw way.
- **NOTICING:** stop, face the player; after `notice_time` -> HOLD_ARC.
- **RETURNING:** beyond `lose_radius`: `arrive` at the anchor, then IDLE.
- **Placed (t13):** the sector hub draws one Hacker (draw 18) on the 2600 ring at 67.5 degrees, anchor about (995, 2402), clear of every trigger, pickup and the spawn by +1081 px past idle + perceive and ≥ 1520 px from the sector jammer (`idle_radius` + `preferred_range` + `field_radius`); see `open_space.md` → *Electronic warfare in the hub*.

### The Hijack Pulse (§2.11, t9)

- **When:** from HOLD_ARC (after the arc's request, never on a tick BREAK_OFF was entered) once the pulse cooldown has run out, the player is within
  `pulse_trigger_range` 870 (inclusive) and in sight, and in Assault fewer than `assault_pulses_per_life` 1 pulses have gone. The cooldown counts down in
  every phase: `first_pulse_delay` 2.0 at the start (and again on NOTICING), then `pulse_period_min..max` 6–8 s from the brain's rng after every PULSE
  or cancel. **Line of sight is the Ph6 rule:** only asteroids and wrecks block it, never an enemy body (so hiding the Hacker behind other enemies does
  not work in Ph9). It is cast only on the physics step; a hand-ticked test counts the line as clear (the `LaserTenderBrain` precedent).
- **TELEGRAPH** (`pulse_telegraph` 0.9 s): yellow light, the dish unfolding, a ring of 6 yellow dashes closing from r 60 to 40 round the hull. **Any
  damage cancels it** (`watch_health`: a decrease of `Health.current_health`; a repair does not), and so do an EMP, a lost player and the Assault budget's
  expiry (straight to DISENGAGE). A cancel draws a fresh cooldown.
- **PULSE** (`pulse_seconds` 1.6 s, entered on TELEGRAPH's last tick): white light, the dish open, a white-amber ripple from the dish every 0.4 s.
  Every tick (ticks 0..95) a dart goes to each rocket in `SeekingOrdnance.eligible(tree, hull, hijack_range 650)` (nearest first; claimable only:
  not already claimed, not done, not inside a lit jammer) that no live dart is already after and that is in sight, while this pulse's darts are under
  `max_claims_per_pulse` 3. **The cap counts darts** (deviation D1): a dart that misses still used its slot. Rockets already in flight are picked up on
  the first tick, rockets launched during the window on the tick after they appear. Warheads are never eligible; primary fire is never touched.
- **The dart** (`HijackPulse`, `assault/scenes/projectiles/hijack_pulse/`): a `Node2D` with **no collision areas**, launched from the hull centre (not
  the dish), homing exactly on its rocket at `speed` 900 px/s; within `claim_radius` 16 px it calls `rocket.retarget(player, -1.0, hacker)` (the
  rocket's own `hijack_seconds` window, t4) and expires on the same tick. The rocket draws the tether, not the dart. A freed / refusing rocket or a
  freed Hacker ends it unclaimed; a `ProjectileLifetime` (1.6 s / 1400 px / the Assault world rect) is the backstop, so a rocket 650 px out
  receding at 500 px/s outruns it (the dart expires 23 px short on tick 94). A 6 px white-amber diamond and a 3-dot fading trail, code-drawn.
- **PULSE end:** a fresh cooldown, then HOLD_ARC (DISENGAGE when the budget ran out during the window). **The Disruptor hook:** if `pulse_lock_seconds
  > 0` and the player is within `pulse_trigger_range` and in sight, `HackerFrigate.lock_player_abilities(pulse_lock_seconds)` calls the player's
  `apply_ability_lock(seconds, hacker)`. It is 0.0 on the base config and 1.0 on Very Hard (*Difficulty*), so the frigate locks only there; the Disruptor sets 1.5. At the end, not the start, so a lock never
  stops the player launching into its own hijack.
- **Killing it** frees its darts (the pool has no `persist_after_owner_death`) and fizzles every rocket it claimed (t4: a claimed rocket fizzles
  the tick after its source is freed).
- **What it threatens, measured** (the t9 owner question). With t4's hijack tuning (380 px/s, 1.6 rad/s, 2.5 s, armed at 0.25 s and 60 px) a salvo
  that a still or strafing player fires at the Hacker is claimed heading away and fizzles before it can come back: closest approach ≈ 236–241 px
  (Open Space) and ≈ 161–166 px (Assault), no blast. The blast lands on a player whose claimed rockets were already heading back at them from
  ≥ 225 px (rockets locked on an enemy behind the player as they pass the Hacker), or who flies after their own rockets (sometimes: it hangs on a few
  degrees and tens of px). A player moving off the line at cruise speed and turning dodges a claimed salvo heading at them (closest ≈ 235 px Open
  Space, ≈ 150 px Assault); a still one takes one 18-point blast (the 0.5 s i-frames refuse the other two).

| Pulse field | Value | Meaning |
|---|---|---|
| `pulse_trigger_range` | 870 | The player's distance for TELEGRAPH and the lock hook: `preferred_range + range_drift + 60`, so the whole held band of both modes is inside |
| `hijack_range` | 650 | Rocket-claim reach round the hull |
| `max_claims_per_pulse` | 3 | Darts per PULSE |
| `pulse_telegraph` / `pulse_seconds` | 0.9 / 1.6 | The charge and the window (s) |
| `pulse_period_min` / `pulse_period_max` | 6.0 / 8.0 | The cooldown after a PULSE or a cancel (s) |
| `first_pulse_delay` | 2.0 | The cooldown at the start and on NOTICING (s) |
| `assault_pulses_per_life` | 1 | The only value that can bind: the earliest second TELEGRAPH (2.0 + 0.9 + 1.6 + 6.0 = 10.5 s) is past the 9.0 s budget |
| `pulse_lock_seconds` | 0.0 (1.0 on Very Hard) | The Disruptor hook (the Disruptor: 1.5) |

The dart's own tuning is on `hijack_pulse.tscn` (`speed` 900, `claim_radius` 16, lifetime 1.6 s / 1400 px; 1400 / 900 = 1.56 s fits, the round
lifetime sweep's row).

### On an Assault route (Phase 15 t15)

`hacker_frigate_route_actions.gd` (shared by the Disruptor, same root script): `hijack_pulse()` is the only thing a route Hacker does.
TELEGRAPH `pulse_telegraph` 0.9 s (dish light CHARGING, dish and charge ring), **cancelled by any health decrease** (as the brain); PULSE
`pulse_seconds` 1.6 s (COMMIT, ripples) with a dart pass every tick: `HackerFrigate.fire_dart()` at each eligible rocket within `hijack_range`
650 not already darted, in sight on the physics step, up to `max_claims_per_pulse` 3, **only with the hull in view**; at its end the Disruptor
hook (`pulse_lock_seconds` > 0, player within `pulse_trigger_range` and in sight). No trigger-range check to start, no per-life cap and no
cooldown draw (the cue decides; no rng). `cancel()` folds the tell; darts in flight finish. Described duration 2.5 s, `ordnance_tail` 0 (the
`DartPool` does not persist past the ship). Gate `tests/integration/test_route_actions_heavy.gd`.

---

## Measured cone exits (t8, GUT)

The plan's cone-row procedure (warm-up 2.0 s in a forced direction, cones 0, reversals held, `range_drift` 0; then the cone axis snapped to the bearing
± 10°). Seconds to leave the cone through the near edge (first snap / re-snap 3.5 s after the exit):

| Case | Nose, 720 px (bound 2.2) | Nose, 520 px Assault (bound 1.9) | Route, 100 px/s player (bound 1.8) | Control (cone 0): still inside at the bound; exits at |
|---|---|---|---|---|
| 0.18 rad/s, far way | 1.55 / 1.70 | 1.55 / 1.63 | 1.25 / 1.18 | nose 3.88 (far edge); route 3.27 |
| 0.30 rad/s, far way | 1.70 / 1.55 | 1.63 / 1.55 | 1.60 / 1.10 | nose 2.33 (far edge); route 1.85 |
| 0.18 rad/s, near way | 1.27 / 1.27 | 1.27 / 1.27 | 0.88 / 1.03 | — |

Far-way time ≤ 0.43 s in every case (bound 0.5). The tightest margins: the route 0.30 rad/s control (1.85 s against 1.8) and its far-way time (0.43 s).

---

## Tests

`tests/integration/test_hacker_frigate.gd` (both harnesses): structure and config, holds range, the lopsided arcs (hull bearing rate) and reversals over
4 seeds, the nose and route cone rows with their controls, the 360 px/s outrun, the 300 px/s rusher and the 420 px/s chase (with controls), the Assault
break-off and life inside `view_rect().grow(-60)` (the life row with its real pulse), the measured exit and its memo / hook / source-sweep rows, hub
idle and notice at 760 px, the tow refusal of TELEGRAPH / PULSE, the budget expiry in TELEGRAPH and suspension. `tests/integration/test_hijack_pulse.gd`
(both harnesses; the line-of-sight and real-blast rows on real physics at 8x): the dart and pool structure, launch from the hull centre and the
claim tick, refused / freed / jammed rockets, in-flight and newly launched claims, the receding-rocket limit, the cap, no darts outside PULSE,
the 869 / 871 px trigger and 649 / 651 px claim reach, the cadence, the Disruptor hook (1.0 s test config: 60 ticks), the jammer, line of sight
(an enemy body never blocks, a wreck does; a bullet cancels the charge), source death, the tell, warheads, primary fire bit-identical, one pulse
per Assault life, EMP, fairness on both real player scenes and the arc through the window. `test_enemy_bullet_lifetime.gd` has the dart's row.
Roster gates: `test_enemy_contact_damage.gd`, `test_contact_hitbox_geometry.gd`, `test_enemy_hurtbox_geometry.gd`,
`test_base_enemy.gd` (tow table: TELEGRAPH / PULSE refuse), `test_enemy_dual_mode.gd` (hazard profile, closes to its range in both modes),
plus the automatic sweeps.

### Test seams

`force_orbit_direction(dir)` (±1; a cone still overrides it while inside), `orbit_speed(dir)`, `held_range()`, `in_cone`,
`cone_kind`, `view_clamp_bound`, `break_offs`, `start_engaged`, `patrol_anchor`. The pulse (read-only): `pulse_cooldown`, `pulses_fired`, `telegraphs`,
`telegraph_cancels`, `darts_fired`, `claims_this_pulse`, `live_darts()`; on the ship `dart_pool()`, `dish_open()`, `tell_kind()`, `charge_ring_radius()`,
`ripple_count()`. **A long movement row must switch the pulse off** (`first_pulse_delay = 1000`, as `test_hacker_frigate.gd::_spawn()` does).

## Design checklist (IDEAS §43)

**Combat verb:** Can you stop it from turning your weapons against you?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A narrow 96 px spine with a dish, drawn 36 × 90 (class 80–120, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | 720 px (`preferred_range`), 520 in Assault; breaks off inside `min_range` 420. |
| 3 | Movement signature? | A lopsided arc (`orbit_speed_cw` 0.18, `ccw` 0.30) that slides out of the player's nose and route cones. |
| 4 | How does it attack? | The Hijack Pulse: up to 3 darts turn the player's homing rockets (`max_claims_per_pulse`, `hijack_range` 650). No gun; 15 contact. |
| 5 | Player approaches from behind? | It leaves the nose cone (`nose_cone_deg` 30); rushed, it bursts away at `break_speed` 360, which loses to a 420 px/s cruise (`test_hacker_frigate.gd`). |
| 6 | Player boosts away? | It follows at `max_speed` 230 and never pulses beyond `pulse_trigger_range` 870. |
| 7 | Fights off-screen? | Open Space: yes, by distance alone, no camera. Assault: clamped into the view (`view_margin` 60). The pulse needs line of sight. |
| 8 | Retreat or reposition? | BREAK_OFF when rushed; DISENGAGE at `engage_seconds` 9. |
| 9 | Distinct telegraph? | Yellow, an unfolding dish and a charge ring for `pulse_telegraph` 0.9; any damage cancels it. White for the whole `pulse_seconds` 1.6 means the pulse is out: a recorded exception to white meaning a frozen aim. |
| 10 | Does killing it change the encounter? | Yes: its darts vanish and its claimed rockets fizzle (`test_hijack_pulse.gd`). |
| 11 | Works in Open Space without camera coordinates? | Yes: cones and ranges from `TargetInfo` (`test_hub_idle_then_notice_at_760_px` in `test_hacker_frigate.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the brain with one pulse a life (`assault_pulses_per_life`); on a route a `hijack_pulse` cue (`test_route_actions_heavy.gd`). |
| 13 | Does its sprite communicate its state? | Yes: the `Dish` unfolds and the light sits on it. It smokes from 35 % health (`LowHealthSmoke`, `test_base_enemy.gd`). |
| 14 | Armour, shields, weak points? | None: `max_health` 120, one circle of r 40 (`test_the_scene_shares_one_40_px_circle_and_collides_for_15`). |
| 15 | Works alone? | Weak: alone it only threatens a player who fires homing rockets (`test_a_warhead_salvo_is_never_darted_and_a_homing_salvo_is`, `test_primary_fire_is_identical_while_a_hacker_hijacks` in `test_hijack_pulse.gd`). |
| 16 | Better combined with? | Anything that makes the player fire homing rockets, or an enemy a claimed rocket (`max_claims_per_pulse` 3) can be lured into. No dynamic encounter lists it; the hub has one ambient ship (`test_sector_hub_patrol.gd`). |
| 17 | Deterministic tests? | `test_hacker_frigate.gd`, `test_hijack_pulse.gd`, `test_route_actions_heavy.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** alone it is no threat to a player who fires no homing rockets (accepted: it is a support specialist by design); a player at cruise speed outruns both its burst and its follow speed (accepted: closing in is the counterplay); a still player who fires at it loses the salvo but is not hit (accepted here; the hijack tuning is the owner's); line of sight ignores enemy bodies (Phase 19); in the hub it is only an ambient ship, in no dynamic encounter (accepted); the Disruptor variant is placed nowhere (owner's decision).

## Variants

`hacker_disruptor` (`assault/scenes/enemies/hacker_disruptor/`) is this frigate with its own config and a fin (`Accent`
sprite): 130 HP, score 110, `threat_cost` 7, and `pulse_lock_seconds` 1.5, so a finished pulse also locks the player's
abilities. Its question is "Can you interrupt it before your abilities lock?" It is built and tested
(`test_hijack_pulse.gd`, `test_mode_compatibility.gd`) and placed nowhere: the owner decides where it goes. The checklist
above holds for it otherwise.

## Encounter lifecycle (Phase 13)

In the Open Space hub this ship is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. When the director gives the brain an `EncounterTether` it gains, on top of the hub idle above: a 2.0 s **track grace** after losing the player (it keeps chasing), a 5.0 s **search** at the last-seen point (cut short by the player re-entering `perceive_radius`: REENGAGE, a notice of `notice_time` x 0.5), a **leash** round the encounter anchor (past it the ship is LEASHED, goes home and ignores re-notice until it arrives; the group is ordered home on the tick a member enters LEASHED, and a hit re-engages members inside 0.75 x leash) and a **regroup slot**: RETURNING goes through `EnemyBrain.return_home()` -> `mover.regroup()`, so a squad spreads on a ring round its post instead of stacking. It is never despawned by the camera; only a dynamic encounter's cleanup frees it. With `tether == null` (Assault, any test that builds the brain alone) it behaves exactly as before. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`. Nothing here was play-tested.

## Assault: route actions (Phase 15)

In an Assault level this ship flies an authored route with its brain suspended (`RouteFollower`); it acts only through cues. Actions: **hijack_pulse**. `HackerFrigateRouteActions`; telegraph (damage cancels it), then darts at eligible rockets in view.
Actions draw no RNG, aim when they fire and release rounds only with the hull inside the shake-free `EnemyWorld.view_rect()`. Parameters and durations come from `describe()`; see [assault_routes.md](../../../../docs/architecture/modules/assault_routes.md) -> *Cues and route actions*. Open Space is unchanged (the brain).

## Difficulty (Phase 16 t6)

`HackerFrigateConfig`'s maps, applied to the private copy (route Hackers stay Normal). Judgement numbers, not play-tested.

| Field | Easy | Normal | Hard | Very Hard |
|---|---|---|---|---|
| `pulse_telegraph` (s, floor 0.6) | 1.17 | 0.9 | 0.765 | 0.72 |
| `pulse_period_min` – `pulse_period_max` (s) | 7.8–10.4 | 6.0–8.0 | 4.8–6.4 | 4.5–6.0 |
| `first_pulse_delay` (s) | 2.6 | 2.0 | 1.6 | 1.5 |
| `pulse_lock_seconds` (s) | 0 | 0 | 0 | 1.0 |

A Very Hard Hacker's pulse ends by locking the player's abilities (the Disruptor hook). The Hacker Disruptor's `.tres` shares the
script and keeps its 1.5 s at every level. `pulse_seconds`, ranges and `max_claims_per_pulse` never move. Registry rule
`hacker_assault_one_pulse` (Normal only: below Normal's cycle a second TELEGRAPH would fit the Assault budget; the one-pulse cap
still holds it). Gate `test_difficulty_specialists_b.gd`.
