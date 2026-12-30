# Hacker Frigate — the electronic-warfare frigate that keeps out of your nose

**Status:** Implemented

The Hacker Frigate hangs back at medium-long range on a lopsided arc, slides out of your nose and off your flight line, and breaks off hard when rushed; its only weapon is the hijack pulse, a visible charge followed by a window in which control darts fly from its hull to your homing rockets and turn them back on you. Hit it while it charges (any damage cancels the pulse), hold your homing rockets while it pulses, kill it (its darts vanish and its claimed rockets fizzle), or chase it down.

**Concepts:** [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md) · [encounters](../../../../docs/game/systems/encounters.md) · [squads](../../../../docs/game/systems/squads.md) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md) · [projectiles](../../../../docs/game/systems/projectiles.md) · [hazards](../../../../docs/game/systems/hazards.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Variants](#variants) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Behaviour

The frigate is a support threat that is hard to pin down: it is never where the gun is pointing, and it punishes lazy rocket spam. Alone it threatens only a player who fires homing rockets.

- **Hold the arc.** It orbits you at a medium-long range, drifting slowly nearer and farther. The arc is lopsided: it circles faster one way than the other and reverses direction from time to time. Its nose always faces you. It has no approach step: the orbit closes a far start at full speed.
- **Stay out of the easy angles.** It keeps out of two cones round you, the one in front of your nose and the one along your flight line. While its bearing lies inside one, the arc is forced toward the cone's nearer edge and it draws no reversal. It does not out-turn a player who keeps turning: it slides out of a nose that stopped, the short way. A player faster than it simply outruns it.
- **Break off.** When you come inside its minimum range it breaks away, after a short rearm since the last break-off. In Open Space it makes committed boost bursts away from you, to one side; the burst out-runs a rusher at a slow cruise and loses to your cruise speed. In Assault it cannot boost (the view clamp is a target clamp a boost would bypass), so it makes a plain full-speed request toward a point ahead along the same line, clamped into view. It ends once it is far enough away or after a time cap, then rearms.
- **Pulse.** From the arc, once its cooldown has run out and you are within the trigger range and in sight, it starts the hijack pulse (below). The arc goes on through the charge and the pulse, and neither can be towed.
- **EMP.** It answers [EMP](../../../../docs/game/systems/jamming_and_emp.md): it halts, its brain is not ticked for the window, and it stays shootable. A burst in progress ends with the halt, and a break-off re-issues one after the window. An EMP also cancels a charge and ends a pulse at once, without the ability lock, each with a fresh cooldown; darts already flying finish.

### The Hijack Pulse

- **When.** From the arc (after the arc's request, never on the tick a break-off began), once the pulse cooldown has run out, you are within the trigger range (inclusive) and in sight, and in Assault no pulse has gone yet in this life. The cooldown counts down in every phase: a short first delay at the start (and again when the frigate notices you), then a random period after every pulse or cancel. Sight is blocked only by asteroids and wrecks, never by an enemy body, so hiding the frigate behind other enemies does not work ([wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md)). It is cast only on the physics step; a hand-ticked test counts the line as clear.
- **The charge.** Yellow light, the dish unfolding, a ring of yellow dashes closing round the hull. **Any damage cancels it** (a decrease of health; a repair does not), and so do an EMP, a lost player and the Assault time budget running out (straight to leaving). A cancel draws a fresh cooldown.
- **The pulse.** White light, the dish open, a white-amber ripple from the dish at a steady beat for the whole window. Every tick a dart goes to each of your homing rockets in reach (nearest first; only rockets that can still be claimed: not already claimed, not done, not inside a lit jammer) that no live dart is already after and that is in sight, until the pulse has used up its darts. **The cap counts darts**: a dart that misses still used its slot. Rockets already in flight are picked up on the first tick, rockets launched during the window on the tick after they appear. Warheads are never eligible; primary fire is never touched.
- **The dart.** A small white-amber diamond with a short fading trail that carries no damage and has no collision. It leaves the hull centre, homes exactly on its rocket, and when it reaches the rocket it turns the rocket back on you and is gone. The rocket draws the tether, not the dart. A rocket that was freed or refuses, or a freed frigate, ends the dart unclaimed. A dart has a short life and range, so a rocket far out and receding fast outruns it. What a claimed rocket does and how it ends is on [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md#hijacked-rockets).
- **The end.** A fresh cooldown, then the arc again (or leaving, when the Assault budget ran out during the window). If the lock is set (the Disruptor always, the frigate on Very Hard), a finished pulse also locks your abilities while you are within the trigger range and in sight. The lock comes at the end, not the start, so it never stops you launching into your own hijack.
- **Killing it** frees its darts and fizzles every rocket it claimed.

### Telegraphs

The charge is a yellow light, an unfolding dish and a closing ring of dashes; the pulse is white throughout, with ripples from the dish. White for the whole pulse means "the pulse is out", a recorded exception to white meaning a frozen aim ([attack warnings](../../../../docs/game/systems/attack_warnings.md)). Its first warning is also posted to nearby squads ([squads](../../../../docs/game/systems/squads.md)).

### Counterplay

Hit it while it charges: any damage cancels the pulse. Hold your homing rockets while it pulses (the straight Missiles Barrage cannot be claimed), shoot a claimed rocket down with one bullet, turn out of its way, or lure it into another enemy. Kill the frigate and every rocket it claimed fizzles. A player at cruise speed outruns both its burst and its follow speed, so closing in is the counterplay too. Measured against the hijack tuning, a still or strafing player's salvo fired at the Hacker is claimed heading away and fizzles before it can come back; the blast lands on a player whose claimed rockets were already heading back from close range, or who flies after their own rockets.

### Assault and Open Space

- **Open Space:** it idles on a ring round a post, notices you inside its sight radius and starts the arc. It fights by distance alone, with no camera.
- **Assault:** every target point is clamped into view. It has a time budget; when it runs out the frigate leaves the screen: a charge is cancelled at once, a pulse finishes its window (the lock still fires), then it leaves. Only one pulse a life, in Assault ([enemy behaviour](../../../../docs/game/systems/enemy_behaviour.md)). It is never placed in a section that waits for the enemies to be cleared.
- **On a route:** a mission's Hacker flies a drawn route with its brain suspended and pulses only on a cue ([enemy routes](../../../../docs/game/systems/enemy_routes.md)). It has no trigger-range check, no per-life cap and no cooldown draw: the cue decides.

### Difficulty

The level shortens its charge (to a floor), its cooldowns and its first delay; the window, ranges and number of darts never move. On Very Hard a finished pulse also locks your abilities. A route Hacker plays as Normal. The values per level are in the second Stats table; the shared rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

## Design checklist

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

**Known gaps:** alone it is no threat to a player who fires no homing rockets (accepted: it is a support specialist by design); a player at cruise speed outruns both its burst and its follow speed (accepted: closing in is the counterplay); a still player who fires at it loses the salvo but is not hit (accepted here; the hijack tuning is the owner's); line of sight ignores enemy bodies, so a Hacker cannot hide behind other enemies (accepted); in the hub it is only an ambient ship, in no dynamic encounter (accepted); the Disruptor variant is placed nowhere (owner's decision); its values are judgement starting values, not play-tested.

## Variants

`hacker_disruptor` (`assault/scenes/enemies/hacker_disruptor/`) is this frigate with its own config and a fin (`Accent` sprite): more health, a higher `threat_cost` and a lock at every level, so a finished pulse also locks the player's abilities. Its question is "Can you interrupt it before your abilities lock?" It is built and tested (`test_hijack_pulse.gd`, `test_mode_compatibility.gd`) and placed nowhere: the owner decides where it goes. The checklist above holds for it otherwise. Its `.tres` shares the script and keeps its 1.5 s at every level (see the difficulty table below). **Test trap:** the Disruptor's `.tscn` reassigns `config` after `_init()`, so a test must call `privatise_config()` before it writes a config field ([difficulty in tests](../../../../tests/README.md#difficulty-in-tests)).

## Stats

| Property | Value | Setting |
|---|---|---|
| Health | 120 | `max_health` in `hacker_frigate_config.tres` |
| Contact damage | 15 (no gun: the pulse deals no damage itself) | `ContactHitBox.damage`, `collision_damage` |
| Speed | 230 | `max_speed` |
| Acceleration | 700 (the Support Ship's; a wrong-way orbit stops in 0.31 s) | `acceleration` |
| Turn rate | 1.4 | `max_turn_rate` |
| Body | one circle, radius 40, shared by the body (layer 1 / mask 1), the `HurtBox` (512 / 65) and the `ContactHitBox` (256 / 0) | `CircleShape2D_hf` in `hacker_frigate.tscn` |
| Held range | 720 (Open Space) / 520 (Assault), drifting ± 90 with a period of 6–9 s | `preferred_range`, `assault_preferred_range`, `range_drift`, `DRIFT_PERIOD_MIN/MAX` in `hacker_frigate_brain.gd` |
| Arc speed | 0.18 rad/s clockwise, 0.30 rad/s counter-clockwise | `orbit_speed_cw`, `orbit_speed_ccw` |
| Reversal | every 3–6 s | `reversal_min`, `reversal_max` |
| Nose cone / route cone | ± 30° / ± 25° (route cone only above 80 px/s) | `nose_cone_deg`, `route_cone_deg`, `route_min_speed` |
| Cone escape | 0.30 rad/s | `cone_escape_speed` |
| Break-off | inside 420; rearm 1.0 s; burst 360 px/s for 0.8 s; lateral weight 0.25; ends beyond 540 (`min_range` + 120) or after 3.0 s | `min_range`, `break_rearm_seconds`, `break_speed`, `break_burst_seconds`, `break_lateral_weight`, `break_exit_margin`, `break_max_seconds` |
| View clamp | 60 + 8 px pad inside the view | `view_margin`, `VIEW_CLAMP_PAD` |
| Assault time budget | 9.0 s; exit speed 300 | `engage_seconds`, `exit_speed` |
| Hub idle | sees 760, loses 1600, notices after 0.35 s; ring radius 160 at 0.45 rad/s ccw (0.27 cw) | `perceive_radius`, `lose_radius`, `notice_time`, `idle_radius`, `idle_speed` |
| Hazards | avoidance 0.7, margin 80, resistance 0.4 (the corvette's) | `hazard_avoidance`, `hazard_margin`, `hazard_resistance` |
| Wreck | chance 0.4, size 1 | `wreck_chance`, `wreck_size` |
| Threat cost | 6 | `threat_cost` |
| Dish | a `Node2D` at (0, -8); folded at scale 0.6, unfolds to 1.0 through the charge and stays open in the pulse | `DISH_FOLDED_SCALE` in `hacker_frigate.gd` |
| Light | CHARGING (yellow) in the charge, COMMIT (white) in the pulse, OFF otherwise; scale 1.5 | `Dish/StateLight` |
| Darts | pool of 4, not kept after the owner dies | `DartPool` (`pool_size`) |
| Hull art | `hacker_frigate.png`, 96 × 96, nose-down, about 36 px wide; steel-blue edge light; the dish lens is unlit slate, so only the `StateLight` shines (no baked cyan, which reads as a shield) | `Hull`, `Dish/Antenna` (`hacker_dish.png`, 32 × 32) |
| Disruptor | health 130, lock 1.5 s, `threat_cost` 7 (everything else as the frigate) | `hacker_disruptor_config.tres`: `max_health`, `pulse_lock_seconds`, `threat_cost` |
| Disruptor fin | `hacker_disruptor_fin.png`, 32 × 32 at (14, -6), turned 90° | `Accent` in `hacker_disruptor.tscn` |

**The hijack pulse**

| Property | Value | Setting |
|---|---|---|
| Trigger range | 870: the player's distance for the charge and the lock hook (`preferred_range` + `range_drift` + 60, so the whole held band of both modes is inside) | `pulse_trigger_range` |
| Claim reach | 650 round the hull | `hijack_range` |
| Darts per pulse | 3 | `max_claims_per_pulse` |
| Charge | 0.9 s | `pulse_telegraph` (floor 0.6) |
| Window | 1.6 s | `pulse_seconds` |
| Cooldown after a pulse or a cancel | 6.0–8.0 s | `pulse_period_min`, `pulse_period_max` |
| First delay | 2.0 s at the start and on noticing | `first_pulse_delay` |
| Pulses per life in Assault | 1: the only value that can bind (the earliest second charge, 2.0 + 0.9 + 1.6 + 6.0 = 10.5 s, is past the 9.0 s budget) | `assault_pulses_per_life` |
| Lock | 0.0 (the frigate; 1.0 on Very Hard), 1.5 (the Disruptor) | `pulse_lock_seconds` |
| Dart speed | 900 px/s | `speed` in `hijack_pulse.gd` |
| Dart claim radius | 16 px | `claim_radius` in `hijack_pulse.gd` |
| Dart lifetime | 1.6 s / 1400 px (1400 / 900 = 1.56 s fits) | `ProjectileLifetime` in `hijack_pulse.tscn` |
| Charge ring | 6 dashes closing from r 60 to 40, colour (1.0, 0.85, 0.2, 0.9) | `CHARGE_DASHES`, `CHARGE_RING_FROM/TO`, `CHARGE_COLOR` |
| Ripple | one every 0.4 s, growing from r 12 to 92 | `RIPPLE_PERIOD`, `RIPPLE_FROM/TO` |
| Hijacked rocket | 380 px/s, 1.6 rad/s, 2.5 s, 18 damage | on [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md#stats) only |

**By difficulty** (`DIFFICULTY_LEVERS`, `DIFFICULTY_VALUES` and `DIFFICULTY_FLOORS` in `hacker_frigate_config.gd`; a route Hacker stays Normal; judgement values, not play-tested):

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Charge (s, floor 0.6) | 1.17 | 0.9 | 0.765 | 0.72 | `pulse_telegraph` |
| Cooldown (s) | 7.8–10.4 | 6.0–8.0 | 4.8–6.4 | 4.5–6.0 | `pulse_period_min` – `pulse_period_max` |
| First delay (s) | 2.6 | 2.0 | 1.6 | 1.5 | `first_pulse_delay` |
| Lock after a pulse (s) | 0 | 0 | 0 | 1.0 | `pulse_lock_seconds` |

A Very Hard Hacker's pulse ends by locking the player's abilities (the Disruptor hook). The Hacker Disruptor's `.tres` shares the script and keeps its 1.5 s at every level. `pulse_seconds`, ranges and `max_claims_per_pulse` never move. Registry rule `hacker_assault_one_pulse` (Normal only: below Normal's cycle a second charge would fit the Assault budget; the one-pulse cap still holds it). Gate `test_difficulty_specialists_b.gd`. The same lock values are the Hacker's part of the [lock table](../../../../docs/game/systems/jamming_and_emp.md#stats) on the jamming page, and the white pulse (1.6 s) is the Hacker's part of the [warning table](../../../../docs/game/systems/attack_warnings.md#stats).

## Implementation

### Scene

`hacker_frigate.tscn` with `hacker_frigate.gd` (`HackerFrigate`) at the root, configured by the flat `HackerFrigateConfig` in `hacker_frigate_config.tres`. Children: the `CollisionShape2D`, the root `HurtBox` and `ContactHitBox` (`ContactProfile` COLLISION), `Health`, a `HitFlashAnimationPlayer` (the hit flash animates `Hull:self_modulate`), an `EnemyMover`, the `Brain`, the `Hull` sprite, the `Dish` with its `Antenna` sprite and the `StateLight`, and the `DartPool`. The frigate's charge ring and ripples are drawn in code by the root (`_draw()`); the dish unfolds from `DISH_FOLDED_SCALE` to full scale. The state shows on a part, never on the hull.

### Brain and phases

`HackerFrigateBrain.Phase { HOLD_ARC, TELEGRAPH, PULSE, BREAK_OFF, DISENGAGE, IDLE, NOTICING, RETURNING }` (append-only), `signal phase_changed(new_phase: int)`. `enter_phase()` is the one transition (and the test seam).

- **HOLD_ARC** (composed from the Missile Corvette's; copied, not inherited). It orbits the player at `held_range()` plus a slow `sin` drift. `orbit_dir` +1 (clockwise on screen, the bearing angle growing) runs at `orbit_speed_cw`, -1 at `orbit_speed_ccw`, and the direction reverses every `reversal_min`..`reversal_max` (from the brain's rng). The motion is the corvette's target-angle pattern (`_orbit_angle += dir · speed · dt`, then `Steering.orbit` toward that point at up to `max_speed`); there is no APPROACH. The nose faces the player.
- **Bearing penalty.** Two cones round the player, read from `TargetInfo` and from the config **every tick**: the nose cone round its facing, then the route cone round its velocity. While its bearing lies inside one, the arc is forced toward that cone's **nearer edge** (on the centre line it keeps its direction) at `cone_escape_speed`, and no reversal is drawn. `in_cone` / `cone_kind` report it. It slides out of a nose that stopped in about 1.3–1.7 s.
- **BREAK_OFF** (entered from HOLD_ARC inside `min_range` once `break_rearm_seconds` have passed since the last one; the first move is made on the entry tick). **Open Space:** committed `mover.boost` bursts at `break_speed` for `break_burst_seconds` along `Steering.break_contact(..., break_lateral_weight)` (side from the rng on entry), re-issued at each burst's end. Against a closing threat `break_contact` doubles the lateral share, so the radial part is 360 / √1.25 ≈ 322 px/s: it out-runs a 300 px/s rusher and loses to the player's 420 px/s cruise. **Assault:** no boost; a `max_speed` request toward a point 230 px ahead along the same line, clamped into view. It ends beyond `min_range + break_exit_margin` or after `break_max_seconds`, then the rearm. The brain posts `REPOSITION` on entering it.
- **TELEGRAPH / PULSE:** the hijack pulse, see below. The arc goes on through both, both refuse a tow, and BREAK_OFF waits for the first HOLD_ARC tick after them.
- **EMP:** the `BaseEnemy` default. `on_emp_started()` cancels a TELEGRAPH and ends a PULSE at once, without the lock hook, each with a fresh cooldown; darts already flying finish.
- **Assault.** Every target point goes through `_clamp_into_view()`: `EnemyWorld.view_rect().grow(-(view_margin + VIEW_CLAMP_PAD))`. The 8 px pad keeps the hull itself inside `grow(-60)`: `Steering.orbit`'s 60 px/s correction floor makes a body parked on its point wobble ±2.6 px. `view_clamp_bound` reports whether the last clamp moved its point. An `EngagementBudget(engage_seconds)`; at expiry **DISENGAGE** (the corvette's exit: release the corridor, `exit_speed`, curve toward the nearest edge of the projectile world rect at `min(max_turn_rate, acceleration / exit_speed)`, free once strictly outside). A TELEGRAPH is cancelled on the expiry tick; a PULSE finishes its window (the lock hook still fires), then DISENGAGE. **Measured exit:** worst 5.67 s over `corridor_starts()` at [230, 10] px/s (2166 runs, 0 capped). Never in an ENEMIES_CLEARED section (lint `clears_in_time`, `test_layout_lint.gd`).
- **Hub idle.** Open Space, not `start_engaged`: an `AnchorIdle` round `patrol_anchor` (`perceive_radius`, `lose_radius`, `notice_time`, `home_radius` = `idle_radius`) runs ahead of the phase dispatch and never interrupts a TELEGRAPH / PULSE. **IDLE:** a ring of `idle_radius` round the anchor, lopsided like its arc: `idle_speed` the ccw way, `idle_speed` · 0.18 / 0.30 = 0.27 the cw way. **NOTICING:** stop, face the player; after `notice_time` -> HOLD_ARC. **RETURNING:** beyond `lose_radius`: `arrive` at the anchor, then IDLE.

**Build the exit probe calls only through `tests/helpers/ph9_exit_keys.gd`** (`hacker_exit()`, with the static `prepare_probe` as the hook, never a lambda: the probe's memo keys on the Callable). A source sweep in `test_hacker_frigate.gd` fails a hand-built call.

### Weapons

**The hijack pulse.** The only weapon, fired by this frigate and its Disruptor (the same root script) and nothing else.

- **Trigger** (`HackerFrigateBrain._tick_hold_arc`): the cooldown (`pulse_cooldown`) counts down in every phase, with `first_pulse_delay` at the start and in NOTICING, then `pulse_period_min..max` from the brain's rng after every PULSE or cancel. In Assault fewer than `assault_pulses_per_life` pulses must have gone. Line of sight is `LineOfSight.clear`: only asteroids and wrecks block it, never an enemy body ([wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md)); it is cast only on the physics step (`Engine.is_in_physics_frame()`), and a hand-ticked test counts the line as clear (the `LaserTenderBrain` precedent).
- **TELEGRAPH** (`pulse_telegraph`): light CHARGING, `show_charge(f)`, the dish unfolding. **Any damage cancels it** (`watch_health`: a decrease of `Health.current_health`), and so do an EMP, a lost player and the Assault budget's expiry.
- **PULSE** (`pulse_seconds`, entered on TELEGRAPH's last tick): light COMMIT, `show_pulse(t)`. Every tick (ticks 0..95) `_fire_darts()` sends a dart to each rocket in `SeekingOrdnance.eligible(tree, hull, hijack_range)` (nearest first; claimable only) that no live dart is already after and that is in sight, while `claims_this_pulse` is under `max_claims_per_pulse`. An exhausted pool ends the pass.
- **The dart** (`HijackPulse`, `assault/scenes/projectiles/hijack_pulse/`): a `Node2D` with **no collision areas**, launched from the hull centre (not the dish) by `HackerFrigate.fire_dart()`, homing exactly on its rocket at `speed`; within `claim_radius` it calls `rocket.retarget(player, -1.0, hacker)` (the rocket's own `hijack_seconds` window) and expires on the same tick. A freed / refusing rocket or a freed Hacker ends it unclaimed; a `ProjectileLifetime` (1.6 s / 1400 px / the Assault world rect) is the backstop, so a rocket 650 px out receding at 500 px/s outruns it (the dart expires 23 px short on tick 94). Code-drawn: a 6 px diamond and a 3-dot fading trail. It is pooled by `DartPool` (`BulletPool`, no `persist_after_owner_death`), so killing the frigate frees its darts, and a claimed rocket fizzles the tick after its source is freed. One bullet shoots a claimed rocket down ([projectiles](../../../../docs/game/systems/projectiles.md)); `EventBus.player_ordnance_hijacked` is emitted and nothing connects to it. The code contract of the claim is in [global hazards](../../../../docs/architecture/modules/global_hazards.md#the-hazard-contract).
- **PULSE end:** a fresh cooldown, then HOLD_ARC (DISENGAGE when the budget ran out during the window). **The Disruptor hook:** if `pulse_lock_seconds > 0` and the player is within `pulse_trigger_range` and in sight, `HackerFrigate.lock_player_abilities(pulse_lock_seconds)` calls the player's `apply_ability_lock(seconds, hacker)` (duck-typed on `players[0]` of group `player`; a player without it, the harness stub, is left alone). It is 0.0 on the base config and 1.0 on Very Hard, so the frigate locks only there; the Disruptor sets 1.5.

### Route actions

`hacker_frigate_route_actions.gd` (it declares no class; shared by the Disruptor, same root script) accepts one action, `hijack_pulse()`; it is the only thing a route Hacker does ([enemy routes](../../../../docs/game/systems/enemy_routes.md), [code](../../../../docs/architecture/modules/assault_routes.md#cues-and-route-actions)). TELEGRAPH `pulse_telegraph` (dish light CHARGING, dish and charge ring), **cancelled by any health decrease** (as the brain); PULSE `pulse_seconds` (COMMIT, ripples) with a dart pass every tick: `HackerFrigate.fire_dart()` at each eligible rocket within `hijack_range` not already darted, in sight on the physics step, up to `max_claims_per_pulse`, **only with the hull in view**; at its end the Disruptor hook (`pulse_lock_seconds` > 0, player within `pulse_trigger_range` and in sight). No trigger-range check to start, no per-life cap and no cooldown draw (the cue decides; no rng). `cancel()` folds the tell; darts in flight finish. Described duration 2.5 s, `ordnance_tail` 0 (the `DartPool` does not persist past the ship). Gate `tests/integration/test_route_actions_heavy.gd`.

### Encounter use

In the Open Space hub this ship is a member of an `Encounter` (`open_space/systems/encounters/`), and its brain builds its idle through `EnemyBrain.new_anchor_idle()`. The tether, track grace, search, leash and regroup slot are the shared rules of [encounters](../../../../docs/game/systems/encounters.md); with `tether == null` (Assault, any test that builds the brain alone) it behaves as without them. Gates: `tests/integration/test_encounter_lifecycle_brains.gd`, `test_encounter.gd`.

- **Posts:** `TARGET_MARKED` at TELEGRAPH (claims 2) and `REPOSITION` at BREAK_OFF ([squads](../../../../docs/game/systems/squads.md#what-each-message-does)). It answers no message.
- **Patrol:** the patrol `hacker` (2600 ring, bearing 67.5°, sees 760, loses 1600, leash 2400, threat 6) is on the hub map ([open space](../../../../docs/architecture/modules/open_space.md#patrols)) and the tables of [encounters](../../../../docs/game/systems/encounters.md). The sector hub draws one Hacker (draw 18) at about (995, 2402), clear of every trigger, pickup and the spawn by +1081 px past idle + perceive and ≥ 1520 px from the sector jammer (`idle_radius` + `preferred_range` + `field_radius`); the jammers are in [placed sites](../../../../docs/architecture/modules/open_space.md#placed-sites), and the clearance figures in [the hub clearance check](../../../../tests/README.md#the-hub-clearance-check).

### Spawning

`WaveBuilder.hacker_frigate()`. Level 1 has one Hacker, a route spawn in `planet_approach`'s 42.0 s wave (`PlanetApproach/W12_42_0s/HackerFrigate`) with a `hijack_pulse` cue at its stop; its drawn route ends about 11 s after it appears ([assault levels](../../../../docs/architecture/modules/assault_levels.md)).

### Tests

`tests/integration/test_hacker_frigate.gd` (both harnesses): structure and config, holds range, the lopsided arcs (hull bearing rate) and reversals over 4 seeds, the nose and route cone rows with their controls, the 360 px/s outrun, the 300 px/s rusher and the 420 px/s chase (with controls), the Assault break-off and life inside `view_rect().grow(-60)` (the life row with its real pulse), the measured exit and its memo / hook / source-sweep rows, hub idle and notice at 760 px, the tow refusal of TELEGRAPH / PULSE, the budget expiry in TELEGRAPH and suspension. `tests/integration/test_hijack_pulse.gd` (both harnesses; the line-of-sight and real-blast rows on real physics at 8x): the dart and pool structure, launch from the hull centre and the claim tick, refused / freed / jammed rockets, in-flight and newly launched claims, the receding-rocket limit, the cap, no darts outside PULSE, the 869 / 871 px trigger and 649 / 651 px claim reach, the cadence, the Disruptor hook (1.0 s test config: 60 ticks), the jammer, line of sight (an enemy body never blocks, a wreck does; a bullet cancels the charge), source death, the tell, warheads, primary fire bit-identical, one pulse per Assault life, EMP, fairness on both real player scenes and the arc through the window. `test_enemy_bullet_lifetime.gd` has the dart's row. `test_ph9_sprites.gd` gates the art. Roster gates: `test_enemy_contact_damage.gd`, `test_contact_hitbox_geometry.gd`, `test_enemy_hurtbox_geometry.gd`, `test_base_enemy.gd` (tow table: TELEGRAPH / PULSE refuse), `test_enemy_dual_mode.gd` (hazard profile, closes to its range in both modes), `test_sector_hub_patrol.gd` (hub sweeps), plus the automatic sweeps.

**Test seams:** `force_orbit_direction(dir)` (±1; a cone still overrides it while inside), `orbit_speed(dir)`, `held_range()`, `in_cone`, `cone_kind`, `view_clamp_bound`, `break_offs`, `start_engaged`, `patrol_anchor`. The pulse (read-only): `pulse_cooldown`, `pulses_fired`, `telegraphs`, `telegraph_cancels`, `darts_fired`, `claims_this_pulse`, `live_darts()`; on the ship `dart_pool()`, `dish_open()`, `tell_kind()`, `charge_ring_radius()`, `ripple_count()`. **A long movement row must switch the pulse off** (`first_pulse_delay = 1000`, as `test_hacker_frigate.gd::_spawn()` does).

**Measured threat of the hijack** (with the hijack tuning of [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md#stats): 380 px/s, 1.6 rad/s, 2.5 s, armed at 0.25 s and 60 px). A salvo that a still or strafing player fires at the Hacker is claimed heading away and fizzles before it can come back: closest approach ≈ 236–241 px (Open Space) and ≈ 161–166 px (Assault), no blast. The blast lands on a player whose claimed rockets were already heading back at them from ≥ 225 px (rockets locked on an enemy behind the player as they pass the Hacker), or who flies after their own rockets (sometimes: it hangs on a few degrees and tens of px). A player moving off the line at cruise speed and turning dodges a claimed salvo heading at them (closest ≈ 235 px Open Space, ≈ 150 px Assault); a still one takes one 18-point blast (the 0.5 s i-frames refuse the other two). The owner decides the hijack tuning.

**Measured cone exits** (GUT: warm-up 2.0 s in a forced direction, cones 0, reversals held, `range_drift` 0; then the cone axis snapped to the bearing ± 10°). Seconds to leave the cone through the near edge (first snap / re-snap 3.5 s after the exit):

| Case | Nose, 720 px (bound 2.2) | Nose, 520 px Assault (bound 1.9) | Route, 100 px/s player (bound 1.8) | Control (cone 0): still inside at the bound; exits at |
|---|---|---|---|---|
| 0.18 rad/s, far way | 1.55 / 1.70 | 1.55 / 1.63 | 1.25 / 1.18 | nose 3.88 (far edge); route 3.27 |
| 0.30 rad/s, far way | 1.70 / 1.55 | 1.63 / 1.55 | 1.60 / 1.10 | nose 2.33 (far edge); route 1.85 |
| 0.18 rad/s, near way | 1.27 / 1.27 | 1.27 / 1.27 | 0.88 / 1.03 | — |

Far-way time ≤ 0.43 s in every case (bound 0.5). The tightest margins: the route 0.30 rad/s control (1.85 s against 1.8) and its far-way time (0.43 s).

### Files

```text
hacker_frigate/
├── ENEMY.md                          this file (with the Disruptor and the hijack pulse)
├── hacker_frigate.tscn / .gd         HackerFrigate: the root, the dish and the tells
├── hacker_frigate_brain.gd           HackerFrigateBrain
├── hacker_frigate_config.gd / .tres  HackerFrigateConfig
└── hacker_frigate_route_actions.gd   the hijack_pulse route action
hacker_disruptor/                     hacker_disruptor.tscn + hacker_disruptor_config.tres
../projectiles/hijack_pulse/          hijack_pulse.gd / .tscn: the dart
```
