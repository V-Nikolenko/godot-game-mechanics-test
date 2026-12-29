# Dreadnought — the hunting boss you dismantle in any order you like

**Role:** Phase 12's boss, the Space Fortress's opposite: a large warship that hunts the player on long arcs instead of holding a point. **Never call it a
"station"** in code, nodes or docs: Open Space already has "Fortuna Space Station" (a `MissionTrigger`). Placed in the Open Space hub (t14, see *Hub placement*) and in no level.
**Fantasy / threat:** an armoured 208 × 448 hull carrying eight breakable modules. The player chooses what to break first (weapons, engines, the shield
generator or the core) with no menu and no weak-point prompt: every part is vulnerable from the start, and the core and engines are only bubbled while the
generator lives.

Plan: `docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md` §2.1 (phase tracks) and §2.6 (this shell); §2.7 movement (t7), §2.8 weapons (t8), §2.9 wake (t9), §2.10
ram (t10), §2.11 bays (t11), §2.12 density (t12), §2.13 art (t13), §2.14 hub (t14). Task plan of the shell: `docs/plans/cmwxe0ee801cpqs2ygkhtpp09/3-plan.md`.

**Built so far:** t6 the shell (hull, parts, the generator's bubble, both phase tracks with their visual consequences, death, EMP, homing, the test fixture, every
roster gate); t7 the movement (the Open Space hunt, jets, leash and return, engine loss, the Assault stadium; task plan `docs/plans/cmwxe0eec01ctqs2ydguzy9tj/3-plan.md`);
t8 the weapons (broadsides, missile fan, torpedo tube, the per-part gate, the extreme-weapons cuts; task plan `docs/plans/cmwxe0eef01cxqs2y4y9uilmo/3-plan.md`);
t9 the engine wake (see *Engine wake*); t10 the critical ram; t11 the breach bays (see *Interceptors from a wrecked weapon*).
t14 the hub placement (see *Hub placement*).
t13 the art (see *Art*); t15 the docs (the checklist is in *Design checklist*).

---

## Stats

| Property | Value |
|---|---|
| Hull | rectangle 208 × 448 (`RectangleShape2D`, one sub-resource shared by the body, the root `HurtBox` and the `ContactHitBox`); root body layer 0 / mask 0 (blocks nothing, the mining laser included) |
| Local axes | nose local **+y**, port local **+x**, starboard local −x (the Carrier's convention); `heading()` = `Vector2.DOWN.rotated(rotation)` |
| Hull HP | `core_health` 900 (root `Health`, the death plumbing): no hit ever lowers it; it drops to 0 only when the core dies |
| Contact | 25, `ContactProfile` ARMOR with `shove_speed` 260 |
| Score | 1500, `counts_toward_wave_clear` / `counts_as_escape` true |
| Death wreck | always (`wreck_chance` 1.0): three pieces of hull as cover (`capital_wreck` `dreadnought`) |
| Hazards | `hazard_avoidance` 1.0, `hazard_margin` 60, `avoid_lookahead` 4.0 s (see *Steering round danger*), `hazard_resistance` 0.85 (IDEAS §18.6 "a heavy dreadnought partially resists": 39 px/s of drift 90 px from the hub well's centre), copied onto the mover by `BaseEnemy`; `EnemyMover.hazard_fine_drift` on, or the 0.5 px/s drift snap would cancel a weak pull |
| Mover | `EnemyMover`: `turn_lerp` 0, `acceleration` / `braking` 0, `max_turn_rate` 2.5 (above every brain rate, so the brain's heading turn is the only thing that bends its path), `constraint_mode` AUTO (the Assault corridor filter; a no-op once inside, the stadium lies within it) |
| Death | `death_sequence_duration` 2.4 s, `death_blast_count` 10, `DeathSequence` (`BossDeathSequence`) `blast_spread_radius` 150 |
| EMP | every source's window × `emp_factor` 0.4; a no-op while dying (it still answers, so an EMP Blast never process-disables the wreck) |
| Mines, blasts, EMP reach | measured from the hull, not the centre (`HullReach`, Phase 19); a hazard, mine or wreck blast touching the armour is paid by the nearest open part, one per pulse (a part need not be inside the blast); nothing with every open part gone or while dying; its own wake never burns it |
| Enemy beams and rings | another ship's beam or ring crossing the hull is paid by the open part it crosses (nearest the emitter), one hit per `rehit_interval` or ring; with none crossed the armour only flashes. Its own never touch it (`beam_hurt_boxes()`, Phase 19 t17) |
| Wrecks in its path | `HullCrusher` (Phase 19 t12): the hull breaks any wreck a ship left that touches it, at no cost to itself (an explosive one still blows up); **during the ram's charge** it breaks placed structures too. Not while dying; a ghost piece is left until solid |
| Scene / config | `dreadnought.tscn`, `dreadnought_config.tres` (`DreadnoughtConfig`, flat) |

## Parts (`Modules/*`, `EnemyModule`s; `ModularHull` beside them)

Every part starts vulnerable (no locks), has `Sprite`, `HurtBox` (a rectangle), `HomingPoint` (its centre) and `Light` (`StateLight`; a weapon part's is drawn
after its `MountSlots`, over the gun heads), `hull_share` 0, and lies inside the hull rectangle. The hull itself has no `StateLight`: its parts' lights are the cue. HP comes from the config (written by the root over the scene's values, part `Health` included).

| Part | id | Role | Centre | Hurtbox | HP | Bubble |
|---|---|---|---|---|---|---|
| `TorpedoTube` | `torpedo_tube` | WEAPON | (0, +196) | 40 × 48 | 200 | — |
| `MissileRack` | `missile_rack` | WEAPON | (0, +110) | 56 × 48 | 220 | — |
| `BroadsidePort` | `broadside_port` | WEAPON | (+84, +20) | 40 × 176 | 260 | — |
| `BroadsideStarboard` | `broadside_starboard` | WEAPON | (−84, +20) | 40 × 176 | 260 | — |
| `ShieldGenerator` | `shield_generator` | WEAK_POINT | (0, +30) | 48 × 48 | 160 | (it makes the bubble) |
| `Core` | `core` | CORE | (0, −70) | 72 × 72 | 900 | yes |
| `EnginePort` | `engine_port` | ENGINE | (+56, −192) | 64 × 64 | 240 | yes |
| `EngineStarboard` | `engine_starboard` | ENGINE | (−56, −192) | 64 × 64 | 240 | yes |

Each engine has a `WakePoint` (`Marker2D`) at hull-local (±56, −264), outside the hull, for the engine wake (t9, see *Engine wake*).

**The bubble** is one `ShieldSector` (`global/boss/shield_sector.gd`): generator `shield_generator`, protected core and both engines, from the config
(`shield_capacity` 120, `shield_regen_delay` 3.0 s, `shield_regen_seconds` 4.0 s, `shield_reboot_seconds` 6.0 s, `shield_pad` 10 px over the part's half-diagonal).
The generator's light shows `SHIELDED` (cyan) while it lives. The generator's death bares all three for good, in the same call.

| Target | Gain | Cost |
|---|---|---|
| a weapon | that attack goes silent for good (t8) | interceptors burst out of its wreck (t11) |
| an engine | one: lopsided, can only circle tightly toward the dead side (t7); two: no movement, no wake, no ram | crossing the wake (t9); two dead → `crippled` frenzy |
| the shield generator | the bubble drops on core and both engines | it sits amidships between both broadsides |
| the core | the kill; ≤ 35 % → `critical` | bubbled while the generator lives; `critical` starts the ram (t10) |

## Armour, homing and the duck-typed answers

The hull is armour (the fortress / Carrier rule): `deflects_hit()` / `is_armored()` true, so a player bullet, rocket or asteroid that reaches the hull is
refused (`armor_deflected(damage)`, a white flash, no HP lost) and a projectile flies on to the part behind it. `homing_point(from)` = the nearest live part's
centre (the hull centre once none is left). `is_laser_blocking()`, `can_be_repaired()`, `accepts_ward()` false; tow refused in every brain phase;
`launch_velocity()` = its velocity; `rocket_clear_radius()` = half the hull diagonal + 8 ≈ 254.97 px. Group `enemies` and its owner group
`dreadnought_<instance id>` (its own beams, rings, puffs and escorts never hurt the owner set; its own rockets hurt its parts once armed, see [friendly fire](../../../../docs/game/systems/projectiles.md#friendly-fire)).

## Two phase tracks (plan §2.1)

The destruction order is free, so one ordered ladder cannot express it: two ordinary `BossPhaseDriver` nodes on the root.

| Node | Track | Phases | Declared `changes` |
|---|---|---|---|
| `PhaseDriver` | `&"hull"` | `hunting` START → `critical` (core ≤ `critical_core_ratio` 0.35) | `critical`: MOVEMENT, ATTACKS, VISUALS |
| `EngineDriver` | `&"engines"` | `twin_engines` START → `listing` (1 engine destroyed) → `crippled` (both) | `listing`: MOVEMENT, ARENA, VISUALS; `crippled`: MOVEMENT, ATTACKS, ARENA, VISUALS |

The root connects each driver's `phase_entered` with its track bound and forwards every entry to `DreadnoughtBrain.on_boss_phase(track, phase_id)`, then applies
its visuals; **nothing is applied once dying** (a part killed during the death sequence still steps a track). `BossReinforcements` binds `PhaseDriver`.

Visuals (the shell's part):
- `listing`: `dead_engine_side()` is written (+1 port, −1 starboard) and that side's `ListSmoke/Port` or `ListSmoke/Starboard` sprite shows.
- `crippled`: `dead_engine_side()` back to 0 (both dead); `EmergencyLights` strobes (`visible` toggled every `emergency_strobe_period` 0.2 s from `_process`).
- `critical`: the core `Light` blinks VENTING (orange, an overloading reactor; white is the engines' real ram) / OFF every `core_blink_period` 0.25 s (never over a wreck) and `CriticalOverlay` shows.

The brain's attack cap (`attack_cap()`): `max_concurrent_attacks` 2, `critical_max_concurrent_attacks` 3 once `critical` **or** `crippled` has been entered (a later
entry on the other track never lowers it).

**`phase_snapshot()`** (IDEAS §25 as a gate; phase-driven fields only): `movement` (t7, see *Movement*), `attacks` (t8, see *Weapons*), `arena` (t9, see *Engine wake*);
`vulnerable` is always `[]` (no locks); `reinforcements` is `[activated bay ids, 0]` (constant); `visuals` is `[list smoke side, emergency lights mode,
core light mode, critical overlay]` — the fields the handler set, never a live light.

## Death

Core `destroyed` → root `Health` 0 → latched once: `died`, a harmless corpse (hurtbox monitoring and contact layer off, deferred), `suspend_ai()`, every
mount `power_down()`, `brain.silence()`, `reinforcements.scuttle_all()`, `death_started` (the `BossDeathSequence`), then a `Timer` node frees the escort
container and the hull `death_duration` later (0: in the same call).
As the hull goes it leaves its three wreck pieces (`_maybe_leave_wreck()`); none is solid under a ship (`test_wreck_spawning.gd`).

## Movement (t7, plan §2.7)

The brain keeps one unit heading (authoritative once it has ticked) and each tick turns it toward a wanted direction at **per-side** rates, adds the yaw bias,
then requests `heading × speed + drift` and faces along the heading. The velocity always runs along the nose (plus the listing crab): a ship, never an orbit
anchor sliding the hull sideways. Every number is in the config groups `Movement`, `Engine loss` and `Assault`.
Read `brain.heading()` for where it points, never the hull rotation.

**Open Space hunt.** `patrol_anchor` (default: the spawn) is the hunting zone's centre.
- IDLE / NOTICING: a slow orbit (`idle_speed` 50, `idle_radius` 300) round the anchor; `AnchorIdle` notices the player within `perceive_radius` 1100 of the hull
  and hunts after `notice_time` 0.8 s.
- HUNT: aim at the player's position `hunt_lead` 1.0 s ahead. Beyond `loiter_radius + close_band` (700 + 300) it steers for the tangent point of the 700 px
  circle on its **engaged side** (it closes on a curve, never head-on); inside, it flies that circle's tangent turned toward the player by
  `clamp((d − 700) × radial_gain 0.002, ±0.6)` rad. Clockwise engages starboard, counter-clockwise port. 120 px/s at 0.35 rad/s: a full turn is ≈ 343 px, so
  a 420 px/s player out-circles it (the counterplay).
- The engaged side prefers the side whose broadside lives (both or neither: keep, or *Herding* below), at most one switch per `side_switch_min` 6 s; seeded 50 / 50 at spawn
  (`engaged_side()`, +1 port / −1 starboard). In `listing` it is forced to the dead engine's side at once, even when that broadside is a wreck (its silent side
  then faces the player: the reward for that combination).
- Jets: the player within ±40° of the stern and within 1000 px for 1.5 s, cooldown 8 s ready (counted from each firing) → turn rates × 2.5 for 1.5 s (the
  listing asymmetry and bias kept). `jets_active()`. Never while crippled, never in Assault.
- RETURNING (not engaged: weapons cold, no wake): the player beyond `lose_radius` 1800 of the hull for `lose_seconds` 4 s, or the hull beyond
  `hunt_leash_radius` 1400 of the anchor → home at `return_speed` 90; IDLE again within `idle_radius`. It does not re-notice on the way (a hull that
  re-noticed at the leash edge would flap there). `start_engaged` (the test fixture's default) skips the idle and is never leashed. No player: HUNT flies the
  idle orbit.
- Chases are bounded only by the leash and the lose rule: once engaged it can follow the player into a neighbour's fight (Ph13 / Ph14 own encounters).

**Engine loss changes the path** (`listing` / `crippled`, written in `on_boss_phase()` only; `movement_snapshot()` = `[speed_factor, turn_factor_port,
turn_factor_starboard, yaw_bias, translation_enabled, thruster_turn_rate, ram_enabled]`):

| | twin engines | one engine (`listing`) | none (`crippled`) |
|---|---|---|---|
| speed | × 1 | × `one_engine_speed` 0.65 | 0: HOLD where it stopped |
| turning | 0.35 rad/s both ways | toward the dead side × 1.0, toward the live side × `one_engine_live_turn` 0.5 | thrusters only, `thruster_turn_rate` 0.12 rad/s |
| yaw / crab | — | the heading yaws toward the dead side at 0.05 rad/s; the hull crabs toward it at 18 px/s | — |
| `critical` | speed × 1.15 | speed × 1.15 | thrusters × 1.5 |

With one engine a full turn toward the dead side is ≈ 200 px across, toward the live side ≈ 640 px (radius `sqrt(v² + drift²) / ω`, ratio
`(turn_rate + bias) / (turn_rate × live − bias)` = 3.2). In HOLD the thrusters bring the engaged broadside abeam to the player (the bow once both broadsides
are wrecks); no player: it holds its heading. Crippled during the Assault ENTER finishes the entry first.

**Steering round danger (Phase 19 t8), Open Space only.** In IDLE, NOTICING, HUNT, RETURNING and RECOVER the brain bends the heading it **wants** round wrecks,
wells and other hazards (`EnemyMover.steer_clear()`, looking `avoid_lookahead` 4.0 s ahead) and turns to it at its own rates, so it never slides sideways; the
mover's own avoidance stage is off (`avoid_by_heading`), and the mover remembers which side was chosen, so a jinking player does not make it dither into the
wreck. Only the direction changes, never the speed, and the heading is replaced only when something is in the way (its own exhaust changes nothing). From dead
ahead it keeps hull centre to edge at least 105 px (half its width is 104) past a wreck of r 25 or 65 or a well; listing, at least 55 px. Danger that appears
inside its turning circle cannot be avoided. The ram (LINE_UP, WIND_UP, CHARGE) ignores hazards, so it can be baited into a well; the crippled HOLD cannot
steer and is dragged; Assault does not steer at all.

**Herding (Phase 19 t13), Open Space HUNT only** (`_herd_side()`; RECOVER included; not on Easy, `herds` false, Phase 20 t11). With both broadsides live, or both dead, and a danger reaching within `herd_range` 900 px of
the player, it orbits the way that brings it sooner to the far side of the nearest one, with the player in between, so getting away from the ship means moving
towards the danger. A hull already within `herd_settle_deg` 20° of that point keeps its side; `side_switch_min` still limits switches; `listing` and a single
live broadside still decide. A danger is what `Hazards.dangers_around()` returns (wells, reactor fields, lit anomalies; not wrecks, jammers or any engine wake).
Assault has no orbit to choose.

**Assault: a stadium loop in the top half of the resting view.** ENTER straight down at 140 px/s to the upper leg (y 160), then HUNT flies a counter-clockwise
stadium by pure pursuit (120 px ahead): legs at world y 160 (leftwards, port facing down) and 400 (rightwards, starboard facing down) over x = spawn x ± 380,
ends of radius (400 − 160) / 2 = 120 (derived), 90 px/s at up to 0.9 rad/s; the hull stays within y 152–408. Both legs engage the player below, sides
alternating. No budget, no exit. With one engine the loop direction is kept and the whole loop shifts ≈ 40 px toward the dead side (the crab): the starboard
engine lost puts it ≈ 40 px **outside** the stadium (upper leg ≈ y 122), the port engine lost ≈ 40 px **inside** (legs ≈ y 199 / 361); with the crab zeroed,
the slow live-side end turns would overshoot the legs by ≈ 50 px.

**Known Assault limits (it is in no level; whoever places it must deal with these):**
- **The camera's vertical pan.** "Inside the view" holds only while the camera rests. `ArenaCamera` follows the player (±30 px dead zone, up to 380 px), so a
  low-flying player drags the view down: with the player at y 650 the view top is ≈ y 260, at level 1's player start (y 542) ≈ y 152. The upper leg's hull is
  at y 56–264 (≈ 18–226 when listing outward), so for much of the loop it is partly or wholly above the view and, by the in-view rule, its mounts are silent:
  roughly half the loop is then a quiet climb. The fortress (hold y 180) shares this. The stadium is world-anchored; fitting it to the moving view (or to the
  player's x) is not built. The hand-ticked rows never move the camera (the worst case for density).
- **The spawn x.** The stadium is centred on the spawn x; the hull stays inside `EnemyWorld.projectile_world_rect()` at the leg ends only for a centre x of
  ≈ 440–840 (`.at(x, y)` x ≈ −100…100). Not clamped.

## Weapons (t8, plan §2.8)

`MountSlots` under the four WEAPON parts, built by `ModularHull.build_mounts()` in the root's `_ready()` (pools are root children, so rounds land in the
Dreadnought's parent container), then wired by `DreadnoughtBrain.wire_mounts()`. A part's death UNPOWERS its mounts in the same call: **killing a weapon
silences exactly that attack** (a dead broadside leaves its side safe). Every slot authors `pool_period_factor` 0.45 (= the two cuts below).

| Part | Slots (tick order) | Mount | Arc (slot overrides, bearings local: 0 = port abeam, 90 = bow) | Tuning |
|---|---|---|---|---|
| `broadside_port` | `Bow` (part-local y +60), `Mid`, `Stern` (−60) | HEAVY_CANNON (Heavy Shell 220 px/s, 2 shells 0.35 s apart, 0.7 s charge, range 900) | 40° about port abeam (rest 0) | cooldown `broadside_cooldown_seconds` 3.2, written after the build, only upward from the scene's |
| `broadside_starboard` | same | HEAVY_CANNON | 40° about starboard abeam (rest 180) | same |
| `missile_rack` | `Slot0` | MISSILE_FAN (5 DUMB rockets over 40°, 0.5 s charge, cooldown 6.0, range 900) | 360 | scene |
| `torpedo_tube` | `Slot0` | TORPEDO_TUBE (one energy torpedo, 1.0 s lock glow, cooldown 7.0, range 1100) | **110 (±55°) about the bow** (rest 90) | scene |

**Broadsides (IDEAS §24).** A side ripples: with all three mounts ready the brain's tick order (bow → mid → stern) and the ripple rule give telegraph entries
0, 0.25, 0.5 s and first shells at 0.70, 0.95, 1.20 s; **a side volley is 6 shells**, and a side counts once against the cap. The narrow arcs fire roughly
abeam while the hull's own arc turn walks the lanes across the player. They **hold fire while the jets burn or while the brain's commanded turn exceeds
`broadside_fire_turn_cap` 0.30 rad/s** (a telegraph drops back to TRACK, a burst stops): the hunting orbit commands ≈ 0.17 rad/s and the listing orbit
≈ 0.14 (measured), so the orbit is the broadside's window; jets (0.875) and the Assault U-turns (0.75) are not. **Fairness:** the lane tip at range moves at
most 0.30 × 900 = 270 px/s ≤ 0.8 × the slower player's `cruise_speed()` (fighter 360 → 288; Open Space ship 420 → 336).

**Warning light** (Phase 20 t4): a broadside part's `Light` is yellow (CHARGING) while any of its three mounts is in TELEGRAPH, off otherwise
(`_update_broadside_lights()`, written on a change; a wreck is skipped, its light then belongs to its bay's breach warning). An EMP, a suspension and the death
turn it off. The torpedo tube and the missile rack keep their own lamps; their part lights stay off.

**The torpedo tube is a bow-chaser.** Its 110° arc is centred on the nose, and **every angle and range is measured from the tube's own pivot**, the
`torpedo_tube` part at local (0, +196), 196 px ahead of the hull centre — not from the hull centre (`TurretMount` tests the arc and `fire_range` from the
mount's global position). In a steady orbit the player is abeam (≈ 90° off the nose) and the tube is silent. It fires:
- **Open Space, on the approach curve:** the brain steers for the tangent point of the 700 px loiter circle, so the player sits 700 px off the heading line,
  `f = sqrt(d² − 700²)` ahead of the hull centre at hull distance `d`: from the tube `atan(700 / (f − 196))` off the nose and `sqrt(700² + (f − 196)²)` away.
  In range (≤ 1100 from the tube) from d ≈ 1257 (39.5° off); inside ±55° down to d ≈ 980, but tangent steering ends at `loiter_radius + close_band` = 1000,
  so the window is **d ≈ 1257 → ≈ 1000, ≈ 2.6 s** at the approach's ≈ 97 px/s closing speed: room for its 1.0 s lock.
- whenever the player crosses ahead of the bow; during the ram's LINE_UP (t10); in `crippled` HOLD once no broadside lives (the thrusters then turn the bow on);
  and in **Assault** through the left-end U-turn (heading left → down → right): the bow is within ±55° of a player below the leg end for ≈ 110° of the 180°
  turn, ≈ 2.6 s of the ≈ 4.2 s U-turn.
It fills the broadsides' silences, never a steady stream (7.0 s cooldown: ≤ 0.125 launches/s). The torpedo (§2.4) steers for 3 s (flying straight while inside a lit jammer field, Phase 19), is a second pursuit-bomb scene (`energy_torpedo.tscn`, 120 `Health`, not in `EnemyOrdnanceScenes.scene_for()`), takes three Standard
shots to defuse and lives ≤ 10 s.

**The per-part gate** (`attack_gate_for(part_id)`, bound per mount as `attack_gate_for.bind(id)`; asked only on a mount's TRACK → TELEGRAPH step), in order:
1. **Ram:** nothing in WIND_UP or CHARGE, no fan in LINE_UP (see *The critical ram*).
2. **Own ordnance apart in time:** the rack waits while the tube is committed or an own torpedo flies; the tube while the rack is committed or an own fan rocket
   flies (`live_own_rockets()` / `live_own_torpedoes()`, counted from each mount's `round_fired` to the projectile's `expired`). Why: a fan rocket's HitBox
   (32, mask 128 | 512) sees its own torpedo's HurtBox (512) and detonates on it for its 16 impact damage, and a rocket-side owner skip would not help (the
   torpedo's HurtBox applies the hit on its own). **Turn-taking (t8):** the one refused here *claims the turn* while it keeps asking (every tick it is
   ready); the other is refused meanwhile, and the claim ends when the claimant telegraphs or has not asked for `ordnance_turn_grace` 1.0 s (a claimant asks
   only while aimed inside its ±4° / ±5° cone, which a jinking player's lead point leaves for a few ticks). So the two alternate, parked or moving. Without it, at
   the cut cooldowns the rack's 3.2 s period is shorter than its rocket's 4 s life and the tube's 4.15 s shorter than the torpedo's 10 s, and whichever fired
   first would keep the other silent for good.
3. **Ripple:** a broadside mount waits `broadside_ripple_gap` 0.25 s after its side's last TELEGRAPH entry.
4. **Already committed:** a part with a mount in TELEGRAPH or FIRE may go on (a side counts once).
5. **Cap:** `committed_parts() < attack_cap()` (2; 3 once `critical` or `crippled`). The rack and the tube spend no tick in FIRE, so they are committed only
   through their charges (0.5 s / 1.0 s).

**When it fires** (`_tick_weapons`, after the movement each tick): only while engaged (HUNT … HOLD) with a player (else every mount scans: IDLE, NOTICING,
RETURNING, ENTER); never under EMP; only with that gun's own `TurretMount.line_clear()` (a ray from its muzzle, so one broadside gun can be covered while
the other two fire; physics frame only; the rack and the tube fire past cover); in **Assault only while the mount's
own pivot is inside `EnemyWorld.view_rect()`** (stricter than the fortress's hull-centre test, which a 448 px hull needs: its centre can be in view with
the bow tube outside).

**Extreme weapons:** `crippled` multiplies every live mount's `cooldown_seconds` by `crippled_cooldown_factor` 0.6 once, `critical` by
`critical_cooldown_factor` 0.75 once (0.45 together, either order; a wrecked part's mount is never cut; the mount scenes are never written), and the cap rises to
3. `attacks_snapshot()` = `[cooldown factor, attack cap, broadside_ripple_gap]`.

**Own fire never hits the Dreadnought** (static half; the moving half is t10's): the Heavy Shell's HitBox masks no 512; a DUMB rocket arms only beyond the
root's `rocket_clear_radius()` (half the hull diagonal + 8 = 255 px, past every part's farthest corner); the torpedo's proximity masks only the player (128),
its HurtBox (mask 96) never sees a part or the contact box, and its `ContactBlast` (256) is in no part's or the hull's hurtbox mask. The one own-on-own
collision, a fan rocket on its own torpedo, is what gate rule 2 prevents.

**Difficulty (Phase 16 t8)** (Easy / Normal / Hard / Very Hard): `broadside_cooldown_seconds` 4.16 / 3.2 / 2.56 / 2.4 s (the same
factor as the mounts it is written onto), `ram_wind_up_seconds` 1.56 / 1.2 / 1.02 / **1.0** s (floored: the frozen lane
`wind_up × (1 − ram_track_fraction)` must stay ≥ 0.576 s for the Assault fighter; `ram_track_fraction` is never tuned),
`ram_cooldown` and `jets_cooldown` 10.4 / 8 / 6.4 / 6 s, `ram_lead_min` / `max` and `hunt_lead` × 0.6 / 1 / 1.2 / 1.2,
`herds` (*Herding*) off / on / on / on,
`max_concurrent_attacks` 1 / 2 / 3 / 3, critical 2 / 3 / 4 / 4. The eight mounts and their rockets also follow the
[mount table](../defense_turret/ENEMY.md). **The raised caps have no effect against one player:** the two
broadsides face opposite ways and the rack and tube take turns, so at most two parts (one side + rack or tube) can commit on one
target; only Easy's 1 before `critical` / `crippled` changes what the player meets. Gate `test_difficulty_heavies.gd`.

## Engine wake (t9, plan §2.9)

Each live engine's `WakePoint` lays one `EngineWake` puff (`assault/scenes/hazards/engine_wake/`, [HAZARD.md](../../hazards/engine_wake/HAZARD.md)) every
`wake_spacing` 48 px it travels, in the engaged phases HUNT / LINE_UP / WIND_UP / CHARGE / RECOVER only (never IDLE, NOTICING,
RETURNING, ENTER or HOLD; leaving them drops the spacing, so the next hunt starts afresh). A destroyed engine stops its own wake at once; `crippled` turns it
off; `listing` overburns the survivor (`listing_wake_radius_factor` / `listing_wake_life_factor` 1.3: radius, damage radius and life). A puff takes the
Dreadnought's owner group (`set_owner_group`: it burns the player and other enemies, never its own ships) and goes deferred into `Hazards.container()`; with
no container, or `wake_max_live` 40 of its own puffs alive, the slot is skipped and counted (`wakes_skipped()`; `wakes_spawned()` counts the laid ones). The
puffs live in world space (Assault: they stay put while the camera pans) and spawn behind the stern, outside the hull rectangle. `arena_snapshot()` =
`[wake_enabled, wake_radius_factor, wake_life_factor]`, written in `on_boss_phase()` only (`listing` and `crippled` declare ARENA). The engine `Plume` sprite
is t13's (see *Art*). Risk lever if the hazard count costs gate time: `wake_spacing` 48 → 64.

- **Where it lives (Phase 18 t9):** the spacing, the puffs, the cap and the counters are the shared `WakeTrail` (`global/boss/wake_trail.gd`,
  [global_combat.md](../../../../docs/architecture/modules/global_combat.md) → *Capital-ship exhaust trail*; unit gate `tests/unit/test_wake_trail.gd`).
  `DreadnoughtBrain._tick_wake()` keeps the phases it burns in and the `listing` factors.

## The critical ram (t10, plan §2.10)

In `critical` with at least one engine (`ram_enabled`, `movement_snapshot()[6]`, written on `critical` entry and cleared on `crippled`) the brain runs the Ram
Corvette's cycle: HUNT → LINE_UP → WIND_UP → CHARGE → RECOVER → HUNT. Never in `crippled` (both engines gone: HOLD, the cycle is cancelled at once).

- **Where it lives (Phase 18 t8):** the steps, the aim, the freeze, the lane, the boost and the contact damage are the shared `RamCycle` (`global/boss/ram_cycle.gd`,
  [global_combat.md](../../../../docs/architecture/modules/global_combat.md) → *Capital-ship ram*; unit gate `tests/unit/test_ram_cycle.gd`). `DreadnoughtBrain` keeps the start conditions,
  the timers, the turning, the speed of each step, the Assault dive cone and edge limit, the engine lights, and `phase` (`_on_ram_step()`). It hands the config's ram numbers over once, in `bind()`.
- **Start:** `ram_first_delay` 2.0 s after `critical` entry, `ram_cooldown` 8.0 s after a completed cycle, `ram_retry_delay` 2.0 s after an abort, **and** no own fan
  rocket live and the rack not mid-charge (a rocket must never fly into the charging hull's path; gate rule 1 refuses the rack from LINE_UP to the end of CHARGE).
- **LINE_UP:** the heading turns toward the aim (the player at `Steering.clamped_lead_time`, Assault clamped within `assault_ram_max_from_vertical` 50° of down) at the
  **side rates × `jets_turn_factor` 2.5** (`listing`: ω_dead = rate + bias, ω_live = rate × `one_engine_live_turn` − bias, folded in, no separate bias turn), at speed
  × `ram_line_up_speed_factor` 0.5. `jets_active()` reads true through it (the broadsides hold), without touching the HUNT jets' cooldown. It ends on the first tick
  the nose is within `ram_aim_tolerance_deg` 8° of the aim. **`ram_line_up_cap` 6.5 s:** still not aimed → back to HUNT, `ram_aborts()` +1, no lane, no boost, damage
  unchanged, retry after `ram_retry_delay` (the cooldown is not charged). The cap is 6.5, not the plan's 5.5: the hull crawls at half speed while it turns, so the
  player abeam on a listing hull's *live* side needs 5.68 s measured (the plan sized it from the turn alone, 5.03 s); that long turn is still the way to deny the ram.
- **WIND_UP** 1.2 s, speed × 0.3: a `RamLane` (`global/boss/ram_lane.gd`, a child of the hull: a code-drawn rectangle the hull's 208 px beam wide, from the bow along the nose,
  `charge_length` long) and the engines' lights CHARGING. For the first `ram_track_fraction` 0.4 the heading keeps turning onto the aim; then the line **freezes**
  and the engines' lights turn **white** (COMMIT) on that tick (Phase 20 t4):
  `charge_dir` = the heading at that tick (Assault: clamped into the dive cone, the heading snaps onto it, ≤ 8°), `charge_point` = the aim's projection onto the line.
  Moving the player afterwards changes nothing. The charge always runs along the nose; it never follows an aim the nose is not on.
- **CHARGE:** `mover.boost(charge_dir, ram_speed 560, …)` to a fixed end point `freeze position + charge_dir × charge_length`, `charge_length` = min(distance +
  `ram_overshoot` 300 (Assault `assault_ram_overshoot` 150), `ram_speed × ram_max_time` 2.0, Assault `edge_limit`); the boost is a whole number of ticks, so the
  bow never passes the limit by a tick of travel. The brain holds the heading (`face_toward` along `charge_dir`): on every CHARGE tick the nose is within 1° of
  `charge_dir`. Engines' lights COMMIT; **`contact_hit_box.damage` is `ram_damage` 35 during CHARGE only**, restored to `collision_damage` 25 on exit, EMP, death and HOLD.
  The per-part gate opens nothing in WIND_UP / CHARGE.
- **Assault edge limit:** `edge_limit()` stops the charge so the hull stays `assault_ram_edge_margin` 16 px inside `EnemyWorld.projectile_world_rect()`. It tests the hull's
  **bounding circle** (half-diagonal 247 px), not the corners of the oriented rectangle: RECOVER turns the hull in place and the corners swing out to 247 px (a
  straight-down hull is 224), which the plain 16 px corner margin let out of the rect by 3.5 px. In Assault RECOVER also turns before it moves (speed × the cosine of
  the angle to the pursuit direction, never negative), so the swing happens where the charge stopped.
- **RECOVER** `ram_recover_seconds` 2.0, speed × 0.5, the ordinary hunt guidance: the punish window. An EMP or the death cancels the cycle (`on_emp_started()`,
  `silence()`); losing one engine mid-cycle keeps it.
- API: `ram_aborts()`, `ram_charges()`, `charge_dir()`, `charge_point()`, `charge_length()`, `edge_limit()`, `ram_aim_point()`,
  `ram_line_frozen()`, `ram_lane()`. Fairness: the frozen lane (`wind_up × (1 − track_fraction)` = 0.72 s) outlasts (104 + the player's hurt radius) / its
  `cruise_speed()` + 0.25 s for both player scenes. The ram's own torpedo is overtaken by the charge and hurts nothing (real-physics row).

## Interceptors from a wrecked weapon (t11, plan §2.11)

Each WEAPON part carries a `Bay` (`ReinforcementBay`, trigger `ON_OWN_DESTROYED`, `bay_id` = the part id) with a `Mouth` outside the 208 × 448 hull rectangle on that part's
side: torpedo tube (0, +250) ahead of the bow, missile rack (+130, +110) off the port side, broadsides (±132, +20) abeam. When the part is destroyed the bay breaches once:
the wreck's `Light` goes CHARGING for `door_seconds` 0.8, then 2 Gatling Interceptors (`gatling_interceptor.tscn`, Open Space and Assault alike) come out of the `Mouth`, the
doors stay open 0.6 s, the light returns to OFF and the bay is dead for good (one chance, no retry). The shield generator, engines and core have no bay. Caps: 6 live
escorts in Open Space, 4 in Assault (`escort_cap_open_space` / `escort_cap_assault`), so four weapons killed in one second leave at most the cap alive and the refused
breaches counted in `skipped()`. The brain ticks `BossReinforcements` while engaged; `on_emp_started()` holds it (a breach caught mid-OPENING resumes after the window,
from the start of the door time); the core's death scuttles the live escorts and, because the suspended brain no longer ticks, a breach still queued launches nothing.
Escorts sit in `<name>Escorts`, in the owner group (the wake never burns them), and are announced on `EventBus.boss_escort_spawned` (scored by the Ph11 path, never
`enemy_spawned_orphan`). The measured first round of a launched Assault pair needs no `config_overrides` (inside the 3 s rule). Gate:
`tests/integration/test_dreadnought_reinforcements.gd`.

## Measured Assault density (t12, plan §2.12)

`tests/integration/test_dreadnought_density.gd` (Assault harness only, the Ph11 method): the real, loud boss (escort caps 0) hand-ticked at 1/60 s over the stadium from
the upper leg, the player 250 px below the lower leg at five positions (below centre, left, right, under each leg end), 1 s settle + 10 s counted, in six states reached
through `kill_part` / `ladder` (`hunting`, `listing` port-dead and starboard-dead, `crippled`, `critical`, `critical` + `crippled`). Every mount's `round_fired` is a launch;
each round is returned to its pool at once, so a pool that reports empty is a real failure. Frozen Ph11 bounds, none widened: mean ≤ 13.3 /s, peak ≤ 30 per half-open 2 s
window, committed WEAPON parts ≤ 2 (3 in `critical` / `crippled`) on every tick. **No lever was needed** (`broadside_cooldown_seconds`, `fan_count`,
`crippled_cooldown_factor` are as shipped). Measured worst figures (mean over a 10 s window, peak per 2 s): hunting 1.10 /s (6), listing 1.10 (9), crippled 2.80 (11),
critical 1.10 (6), critical + crippled 3.30 /s (11). The plan's sanity figures (≈ 2.2 /s hunting, ≈ 4 /s critical + crippled) are the continuous-fire case; in the loop the
40° broadside arcs are open only in the leg windows and the hull's turns hold them, so a 10 s window sees one volley and one fan (a 60 s diagnostic run of the hunting
loop gives 1.37 /s over all four weapons: rack every 6.5 s, one broadside volley per ≈ 23 s, the tube three times). All margins are ≥ 3× on the peak, ≥ 4× on the mean.

## Hub placement (t14, plan §2.14)

`open_space/scenes/levels/sector_hub.gd` appends **draw 22** after the fortress (every earlier seed unchanged): `dreadnought_ring_radius` 4800, `dreadnought_anchor_bearing_deg` 135,
anchor about (-3394, 3394), the far south-west. `patrol_anchor` and `rng_seed` are set before `add_child()`; it idles on `AnchorIdle` (not `start_engaged`) in `EnemyContainer`, and its
escorts land in its own `<name>Escorts` container, created on the first launch (frame 0 adds no child). Its reach is `hunt_leash_radius` 1400 + `perceive_radius` 1100 = 2500 px, the
footprint `test_sector_hub_patrol.gd::_patrol_groups()` uses (nearest interactable clears it by 1483 px); the Heavy Gunship and Laser Tender anchors are about 2596 px away, and a new row
asserts every other patrol anchor lies outside that reach, so a player fighting at a neighbour's anchor cannot be noticed by it. **A chase can still drag it into a neighbour's fight**
(once engaged it follows the player up to `lose_radius` 1800 / its leash): an emergent mixed fight, intended; who owns an encounter is Ph13 / Ph14. Pre-approved levers, none needed:
ring 4800-5200, `hunt_leash_radius` 1400 -> 1100, then a bearing of 135 ± 10 degrees only with a ring of at least 5200.

Spawn it in code with `b.dreadnought()` (`WaveBuilder.DREADNOUGHT`). No level places it, and the old text of the module page said that nothing in it was play-tested: its gates are headless tests.

## Brain (`DreadnoughtBrain`)

`enum Phase { IDLE, NOTICING, RETURNING, ENTER, HUNT, LINE_UP, WIND_UP, CHARGE, RECOVER, HOLD }` (append-only; engaged = HUNT … HOLD). `phase` is a **field**
(the epic plan's `phase()` method cannot coexist with it in GDScript, and the every-phase tow sweep writes it). Shell API: `bind(host, hull, reinforcements)`,
`on_boss_phase(track, id)`, `boss_phase(track)`, `attack_cap()`, `attack_gate_for(part_id)` (bound per WEAPON mount by `wire_mounts()`; the five rules under *Weapons*; t6 had
only rules 4–5), `committed_parts()`, `silence()`, `on_emp_started()`, `is_engaged()`, `jets_active()`
(true while the jets burn), `heading()` (the brain's heading once ticked, the rotation before), the three snapshot getters, `accepts_tow()` false; t7 adds `engaged_side()`, `stadium_centre_x()`, the static `turn_asym()` / `port_of()`, the `anchor_idle`
field and the `turn_request` test seam (`TurnRequest { NONE, PORT, STARBOARD, STRAIGHT }`: a fixed full turn, or the heading held); t8 adds `wire_mounts()` (called once
by the root after `build_mounts()`), `live_own_rockets()`, `live_own_torpedoes()`, `commanded_turn_rate()` and `cooldown_factor()`, and fills `attacks_snapshot()`; t9 adds `wakes_spawned()` / `wakes_skipped()` and fills `arena_snapshot()`; t10 adds the ram cycle (LINE_UP … RECOVER, the API under *The critical ram*) and `jets_active()` also reads true through LINE_UP.
`tick()` runs the movement, then the weapons, then the wake, then
the bays. It only requests (`request_velocity`, `face_toward`); it never writes velocity or rotation (a mount writes only its own rotation).

## Art (t13, plan §2.13)

`assault/assets/sprites/enemies/dreadnought/`, every texture at scale 1 and exactly the size of its frozen hurtbox, strictly top-down, nose down (local +y is image
down, port is image right), one palette (ink / dark navy / maroon accents / cool blue edge light; wrecks are charred greys with ember pixels), each under 90 % opaque.
**Hand-drawn through the PixelLab workbench** (`pixelart_workbench draw`, the Ph10 t9 / Ph11 t9 route), not generated: a drawn sprite is exactly as large as its
hurtbox and the hull's sockets are exact.
- `dreadnought_hull.png` 208 × 448: tapered bow, broad stern, an **empty (fully transparent) socket under every part**, so a wreck stump that covers less than its
  intact art lets the silhouette shrink. About 56 % opaque.
- Per part an intact and a `_wreck` stump (`torpedo_tube`, `missile_rack`, `broadside` ×2 mirrored with `flip_h` on the starboard side, `shield_generator`, `core`,
  `engine` ×2 likewise); every stump covers under 75 % of its intact art. Mount heads are not drawn here (each mount variant owns its head).
- `engine_plume.png` 24 × 40 on a `Plume` `Sprite2D` **child of each engine part** (`show_behind_parent`, at (0, −50)); a wrecked engine frees its plume
  (`Dreadnought._on_part_destroyed`). `list_smoke.png` 32 × 48 on `ListSmoke/Port` and `/Starboard` (drawn trailing away from the bow, no rotation),
  `critical_overlay.png` 208 × 448 (`CriticalOverlay/Overlay`, scale 1, translucent cracks and scorch). The `EmergencyLights` still use the fortress `thruster.png`.
- **`DreadnoughtChunk`** (`dreadnought_chunk.gd` / `.tscn`, a `Sprite2D` with `top_level`): when a part is destroyed (never while dying, so never for the core)
  the root adds ONE as its own **child**, deferred (`_throw_chunk.call_deferred(...)`, built in the deferred call so a boss freed first leaves nothing), at the part's
  global position, flung outward from the hull centre at 60–90 px/s with a spin, decelerating (40 px/s²), fading over its last 1.0 s and freeing itself at
  `lifetime` 2.5 s from its own `_process` clock. No collision object, no hazard registration, no group, no damage. Its speed and spin come from a separate
  `RandomNumberGenerator` seeded `rng_seed ^ CHUNK_SEED_SALT`, so losing a part never shifts the brain's own draw sequence. Three chunk textures: `chunk_weapon.png`,
  `chunk_generator.png`, `chunk_engine.png`.
- Gate `tests/integration/test_dreadnought_sprites.gd`; the transparency sweep covers the scene's textures too.

## Design checklist (IDEAS §43)

**Combat verb:** What do you dismantle while it hunts you?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A 208 × 448 tapered slab with a bow tube, a rack, two long broadsides and a stern engine pair; wreck stumps shrink the outline. Drawn 208 × 448 (class 320–480, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | A `loiter_radius` 700 circle (closing from beyond 700 + `close_band` 300), one broadside abeam; broadsides and fan reach 900, the torpedo 1100. |
| 3 | Movement signature? | Long arcs: it closes on a curve and orbits at `cruise_speed` 120 and `turn_rate` 0.35; one engine lists it, none stops it. |
| 4 | How does it attack? | Six-shell rippling broadsides, a 5-rocket fan, a slow torpedo, a burning engine wake, and a ram in `critical` (`ram_speed` 560, `ram_damage` 35). |
| 5 | Player approaches from behind? | `jets_turn_factor` 2.5 for `jets_seconds` 1.5 swings the stern round after `jets_trigger` 1.5 s behind it; the engines lay a wake there. |
| 6 | Player boosts away? | It cannot catch a boost: beyond `lose_radius` 1800 for `lose_seconds` 4, or past `hunt_leash_radius` 1400, it goes home cold. |
| 7 | Fights off-screen? | Open Space: yes, no camera. Assault: each mount is silent while its own pivot is outside the view. |
| 8 | Retreat or reposition? | The leash return, the jets and a side switch at most once per `side_switch_min` 6 s; near a well it orbits to the far side of it (*Herding*, not on Easy); no retreat in Assault. |
| 9 | Distinct telegraph? | A yellow light on a broadside while its guns telegraph, the torpedo's 1.0 s lock lamp, the rack's glow, the ram's `RamLane` with engine lights yellow while the lane tracks and white from the freeze of its line, and the core blinking orange in `critical`. |
| 10 | Does killing it change the encounter? | Per part: a weapon silences its attack and releases two Gatling Interceptors, an engine changes its path, the generator drops the bubble, the core ends it (`test_dreadnought.gd`, `test_dreadnought_reinforcements.gd`) and leaves its broken hull as cover (`test_wreck_spawning.gd`). |
| 11 | Works in Open Space without camera coordinates? | Yes: world space only, the hub's draw 22 (`test_dreadnought_movement.gd`, `test_mode_compatibility.gd`). Turns away from wrecks and wells along its nose (*Steering round danger*). |
| 12 | Same behaviour in Assault, constrained and on a route? | Constrained by its own brain (`OWN` motion, no route): a stadium loop in the resting view and a ram stopped by an edge limit (`test_dreadnought_movement.gd`, `test_dreadnought_ram.gd`); every rung of both tracks is reached by damage in both worlds (`test_mode_compatibility.gd`). |
| 13 | Does its sprite communicate its state? | Yes: wreck stumps and chunks, sparks on a damaged part, list smoke on the dead side, an emergency strobe, critical cracks and the orange core light (`test_dreadnought_sprites.gd`). |
| 14 | Armour, shields, weak points? | An armoured hull refuses all damage; a generator bubble of `shield_capacity` 120 covers the core and engines; no locks and no weak-point prompt. |
| 15 | Works alone? | Yes: a boss. |
| 16 | Better combined with? | The interceptors its wrecked weapons release; no encounter adds allies to it. |
| 17 | Deterministic tests? | Yes: `test_dreadnought.gd`, `test_dreadnought_weapons.gd`, `test_dreadnought_ram.gd`, `test_dreadnought_wake.gd`, `test_dreadnought_density.gd`, `test_dreadnought_movement.gd`, `test_heavy_hazards.gd`, `test_gun_line_of_sight.gd`. Nothing was play-tested. |

**Known gaps:** the raised Hard caps do nothing against one player (a third weapon at once needs wider gun arcs and is not planned); it cannot steer round a danger that appears inside its turning circle, and its ram ignores hazards (both by design); the torpedo passes through a wreck or asteroid (`EnemyOrdnance` collides with neither, as for the Bomber's pursuit bomb), so cover never stops it; the fan is plain by design and dies on cover even at a player well behind it; beside a well or reactor field its herding cannot stop at the far point, so it turns back and forth about every 10 s and its broadsides stay quiet while it does (the plan reviewer's prototype: about half the broadside rounds at a moving player; not re-measured on the built ship); with one engine it clears a wreck only when the wreck is on its path (the prototype: 18-35 px from the hull centre with the wreck 60 px to one side); in Assault its stern piece can fall onto a fighter that stays at the hull's centre; in no level, and in Assault the camera pan can put the upper leg out of view (accepted: placement is level design); an Open Space attack can start outside the view with no warning (accepted: no off-screen marker is in Phase 17's scope).

## Tests

**A row that keeps a wreck inside the hull across physics frames frees or disables its `HullCrusher`**, or the wreck is crushed
([global_hazards.md](../../../../docs/architecture/modules/global_hazards.md) → *Hull crushing*).

**Spawn and test a Dreadnought through `tests/helpers/dreadnought_fixture.gd`.** Behaviour rows run in both harnesses. A movement row spawns with `opts.bare`: every
`MountSlots` is freed before the hull enters the tree, so no gun is built. A bare hull also draws a different random sequence, so a row
about weapons never uses it.

- `tests/helpers/dreadnought_fixture.gd`: `spawn(h, opts)` (seeded, `start_engaged`, physics off unless `physics: true`; `quiet` by default — attack caps 0,
  escort caps 0, `ram_first_delay` 1e6 unless `ram: true`; an unknown `props` key is refused before anything is instantiated), `hand_tick(d, dt)` (the fortress
  position-overwrite tick), `damage_part` / `kill_part` (the real absorb path, a live bubble broken first), `ladder(d, steps)`, `core_ratio_hp(d, ratio)`.
- `tests/integration/test_dreadnought.gd`: scene and config, armour (real bullets, 16×), free order and the bubble, core death, the two tracks (36 % / 35 %
  boundary, the cap), §25 on three pinned paths with a no-change boundary, the blink and strobe, EMP, homing and refusals, builder and fixture.
- `tests/integration/test_dreadnought_movement.gd` (t7): turn radii fitted from positions (twin engines equal; one engine: the config ratio, the radii and the
  crab, both dead sides), crippled HOLD and thrusters (× critical), the Open Space approach on a curve, the 700 ± 150 orbit with the broadside abeam, the side
  switch, the forced listing side, jets, lose / leash / `start_engaged`, the Assault ENTER and two stadium laps (bands, alternating sides, hull corners in the
  projectile rect), the listing loop shift and the isolated end-turn overshoot (with a control), config invariants; and (Phase 19 t8) steering round wrecks and a well from dead ahead (clearance, one side, no sideways slide; controls: the side forgotten, the mover's own stage), a bit-identical path among its own exhaust, listing, crippled drag, the ram and Assault ignoring a wreck. (Phase 19 t13) herding: the danger rows of `tests/integration/test_heavy_hazards.gd`.
- `tests/integration/test_dreadnought_ram.gd` (t10): the cycle in order, the freeze, the nose within 1° on every CHARGE tick and the overshoot, contact damage 25 / 35, no ram without an engine or before `critical`, the engine lights yellow until the freeze and white from it (Phase 20 t4), the LINE_UP rates per side against the config formula, the six Assault dive positions inside the projectile rect, the fairness inequality, own fire (rocket-free cycle, the charge overtaking its torpedo), the §25 `ram_enabled` row, the cap and the abort.
- `tests/integration/test_dreadnought_sprites.gd` (t13): every file's size / corners / opacity, the hull's empty sockets, hull and parts wired at scale 1 at hurtbox size, each part's smaller stump, plumes (children of the engines, freed with a wrecked engine), the smoke and overlay by phase, one deferred chunk per destroyed part (none for the core or while dying, harmless, self-freeing), no Carrier / fortress art left.
- `tests/integration/test_dreadnought_density.gd` (t12): the measured Assault density in six phase states × five player positions against the frozen Ph11 bounds (see *Measured Assault density*).
- `tests/integration/test_dreadnought_incoming_damage_paths.gd`: homing rocket, warhead, asteroid (refused and on a bare part), mining laser (not blocked, burns a
  part, a layer-1 Dreadnought still passes it) and the layer-1 boundary body — the fortress file's mirror.
- Roster / invariant gates: contact damage, contact-hitbox geometry, hurtbox geometry, base enemy, config isolation, boss phase rules (two drivers), explosion
  placement, plus every automatic sweep.
- `tests/integration/test_heavy_hazards.gd` (blasts, EMP, crushing, herding) and `tests/integration/test_gun_line_of_sight.gd` (per-gun sight), Phase 19.
- `tests/integration/test_mode_compatibility.gd`: every rung of the hull and engine tracks reached by damage in both modes (Phase 20 t14).
- The shared pieces built for this ship have their own rows: `tests/integration/test_engine_wake.gd`, the `ON_OWN_DESTROYED`
  rows of `test_boss_reinforcements.gd` and the `MISSILE_FAN` and `TORPEDO_TUBE` rows of `test_turret_mount_variants.gd`.
- `tests/integration/test_dreadnought_reinforcements.gd` (t11, both harnesses, brain-ticked through `hand_tick`): the four bays as authored (trigger, payload, counts, door times, Mouths outside the hull; none on the generator / engines / core), each weapon's death launching 2 Gatling Interceptors at its own Mouth after 0.8 s, the light CHARGING through the breach and OFF after, the cap (4 weapons in 1 s), nothing launched during the death sequence, the core killed mid-breach (scuttle, no launch), an EMP holding a breach, `boss_escort_spawned` and the score path, the owner group, and (Assault, 16×) a launched pair's first round inside 3 s.
- `tests/integration/test_dreadnought_wake.gd` (t9, both harnesses, hand-ticked, bare): puffs every 48 px behind each live engine on its own trail, none inside
  the hull rectangle, none in IDLE / RETURNING / ENTER / HOLD, `listing` one engine's worth at radius, damage radius and life × 1.3, `crippled` none, no container
  -> none and no error (skips counted), the owner group exempt and the player burned for 5, the hull losing no HP, the `wake_max_live` cap, the `arena` snapshot.
- `tests/integration/test_dreadnought_weapons.gd` (t8): the eight mounts as built and bound per part; each weapon part fires while alive (control) and never
  after it dies (both harnesses); the ripple (6 shells bow → mid → stern, mounts aimed with the cap shut first); the whole volley with the rack in TELEGRAPH and
  the cap boundary; the fan; the cap over 60 s (2, then 3); the cooldown cuts (either order, once, a dead part untouched), the slots' factor and the broadside
  cooldown; 30 s of worst-case fire with no pool dry; the jets and turn holds (0.31 / 0.29 boundary) and a telegraph dropping back; fairness; own fire static;
  the `attacks` key per phase; rack / tube separation both orders, the shoot-down release, 60 s of alternation (parked, strafing, jinking; both harnesses)
  and the claim lapsing within its grace; gate rule 1; the rocket
  that does detonate on its own torpedo (real physics, 16×); the per-mount Assault view rule, ENTER and Open Space IDLE silence; the measured orbit firing; each broadside's warning light on exactly its telegraph ticks (Phase 20 t4).
