# Carrier — an armoured capital ship you take apart

**Role:** A capital ship that does not chase the player; it controls space. In Open Space it holds the player at long range with a battery side
turned to them and never strays far from its anchor. In Assault it crosses the corridor top to bottom at a constant speed: a moving arena.
**Fantasy / threat:** The hull is armour that nothing hurts. You destroy it part by part: engines, gun batteries, hangars, and finally the core,
which opens only after three outer parts are wrecks. The fight has four phases: slow behind shield bubbles, then under way with the bubbles gone and a long
beam burning out of its side, then an open core with the missiles and a stern gun awake, then, with the core nearly gone, a burning, cracking ship that turns its nose on you and tries to ram. Losing engines makes it turn slowly and list. Wrecked parts stay on the hull, dark, so the
ship visibly comes apart.

Plan: `docs/plans/cmug23oo90029m52wae4clve0/3-plan.md` §2.6 (Phase 10 t6) and §2.7 (t7, weapons); task plans `docs/plans/cmwafsrb700afqs2yd3qqvvrb/`
(t6), `docs/plans/cmwafsrb900ajqs2yb5jcl5ij/` (t7) and `docs/plans/cmwafsrbc00anqs2y9y0ovll4/` (t8, hangars, §2.8). The multi-part art is in
(t9, see Art below); hub placement in t10 (draw 20, 3400 ring at -112.5 degrees, anchor about (-1301, -3141), footprint = `idle_radius` + `leash_radius`; unengaged it launches nothing, engaged its drones land in its escort container and join its encounter); level 1 in t12.

---

## Stats

| Property | Value |
|---|---|
| Hull HP | 600 (`config.max_health`, equal to the core's). Damage never lowers it: it drops to 0 only when the core dies |
| Contact | 15, `ContactProfile` ARMOR with `shove_speed` 220 (one shove on touch) |
| Score | 600, `counts_as_escape` true |
| Death wreck | `wreck_chance` 0.75: a bow and a stern piece of hull as cover (`capital_wreck` `carrier`) |
| Body | one 176 × 280 `RectangleShape2D` shared by the body, the root `HurtBox` and the `ContactHitBox`; body layer 0 / mask 0 (it ploughs through, and the player can fly onto it) |
| Speed (Open Space) | `max_speed` 70, `acceleration` / `braking` 40, `max_turn_rate` 0.35 rad/s |
| Speed (Assault) | a constant `assault_cross_speed` 90 px/s down; `assault_max_speed` 110 on the mover |
| Hazards | avoidance 1.0, margin 140, resistance 0.8, `hazard_fine_drift` on (a well drags it at 53 px/s at its core). Resistance 1.0 and avoidance 0 in Assault, and while the ram is armed with a live engine; no avoidance within 250 px of a fixed destination (*Hazards and wells* below) |
| Mines, blasts, EMP reach | measured from the hull, not the centre (`HullReach`, Phase 19); a hazard, mine or wreck blast touching the armour is paid by the nearest open part, one per pulse (a part need not be inside the blast); nothing with every open part gone or while dying; its own exhaust never burns it |
| Enemy beams and rings | another ship's beam or ring crossing the hull is paid by the open part it crosses (nearest the emitter), one hit per `rehit_interval` or ring; with none crossed the armour only flashes. Its own never touch it (`beam_hurt_boxes()`, Phase 19 t17) |
| Wrecks in its path | `HullCrusher` (Phase 19 t12): the hull breaks any wreck a ship left that touches it (its own dead escorts' included, so none sits in it blinding its guns), at no cost to itself (an explosive one still blows up); **during the ram's charge** it breaks placed structures too (never in Assault, where it has no ram). Not on a route or while dying; a ghost piece is left until solid |
| Scene / config | `carrier.tscn`, `carrier_config.tres` (`CarrierConfig`, flat) |

## Parts (`Modules/*`, `EnemyModule`s; `ModularHull` beside them)

Nose-down art: the nose is local +y, so **port (the hull's left) is local +x**, the stern local −y. Every part hurtbox stays within x ±100 px of the
centre (pinned by `test_carrier.gd`). No two part hurtboxes overlap.

| Part | id | Role | HP | Centre, hurtbox | Starts |
|---|---|---|---|---|---|
| `EnginePort` / `EngineStarboard` | `engine_port` / `engine_starboard` | ENGINE | 180 | (±56, −116), 48 × 48 | open; `Light` = `CarrierEnginePlume` (code-drawn, goes out with the engine); `WakePoint` (0, −24): where the overloaded exhaust is laid |
| `GunPort` / `GunStarboard` | `gun_port` / `gun_starboard` | WEAPON | 160 | (±64, 40), 48 × 48 | open; one BURST_CANNON each (`MountSlots/Slot0`, rest 0° / 180°, traverse 150° to its own side) and one side beam (`BeamSlot/SideBeam`, `BeamSlot/Emitter` the lens; Phase 18 t6) |
| `HangarPort` / `HangarStarboard` | `hangar_port` / `hangar_starboard` | HANGAR | 220 | (±60, −56), 64 × 56 | locked: hittable only while its doors are open (t8, below) |
| `Core` | `core` | CORE | 600 | (0, 0), 56 × 56 | locked until exposure |

**Wreck sparks.** A destroyed gun part throws short orange-white bursts (`WreckSparks`) for as long as the hull lives; engines and hangars do not
(`test_carrier_phases.gd`, `test_wreck_sparks.gd`).

**The armoured hull.** `deflects_hit()` and `is_armored()` always answer true, so every player projectile crossing the hull overlaps it without
being consumed and reaches whichever part it meets. `_on_received_damage` refuses every hit (white flash, `armor_deflected(damage)`), so bullets,
rockets, the beam, the nova and a level laser never lower the hull bar. `homing_point(from)` is the nearest live *vulnerable* part's centre, else
the hull centre.

**The core.** When `core_exposure_count` (3) outer parts (any mix of engines, guns and hangars) are wrecks, the core's lock lifts, deferred, so the
next physics frame sees it open; its plating art opens (`core_open_texture`), `core_exposed` fires and the brain enters PANIC on its next tick.
Until then any hit on the core pings and does nothing. **The core's death is the carrier's:** it sets the hull bar to 0, which runs the normal
`BaseEnemy` death; every wreck goes with the hull.

## Phase ladder (Phase 18 t5, plan `docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md` §2.5)

`PhaseDriver` (a `BossPhaseDriver` child of the root) counts lost outer parts; `Carrier._on_phase_entered()` applies each rung inside the hit that caused it, in
the hub, in the crossing and on a route alike. It is **not** the brain's movement `Phase` below. The counts come from the config.
`CarrierBrain.on_boss_phase()` writes only numbers and flags, because it also runs while the brain is suspended or EMP'd.

| Rung | Enters at | Shields | Core | Side battery cooldown | Missile bank | Movement and the rest |
|---|---|---|---|---|---|---|
| `screen` | start | a bubble on each engine and hangar | locked | 2.2 s | **held**, and the stern gun | Open Space: half speed (`screen_speed_factor` 0.5) while the player is within `screen_range_max` |
| `underway` | `underway_count` 2 outer parts lost | **all gone, for good** | locked | × `underway_battery_factor` 0.85 = 1.87 s | held | full speed; **the side beam is armed** |
| `core_exposed` | `core_exposure_count` 3 | gone | **open** | × `panic_battery_factor` 0.7 = 1.54 s (of the original) | **armed**, and the stern gun | PANIC, pulse cooldown × 0.5, the emergency launch, the core light strobes |
| `overload` | core at or below `overload_ratio` 0.4 (240 of 600 HP) | gone | open | × 0.7 | armed | `CriticalOverlay`, a burning exhaust, the core light strobes **orange**; Open Space: **the ram** (*Overload*, below) |

- **The bubbles** (`part_shield()`, a `ShieldSector` without a generator; `shield_capacity` 90, refill after 3.0 s in 2.0 s, 5.0 s down after a break, drawn
  `shield_pad` 8 px outside the part). They eat bullets and rockets; the player's beam and nova bypass them (the shipped rule). They lock nothing: an engine can be shot
  out first. A hangar's bubble counts only while its doors are open (closed, the hangar is armoured). The guns, the core and the hull have none.
- **The side beam** wakes in `underway` and stays (*Side beam*, below). On a route no rung arms it: only a cue lights it.
- **Where the slow `screen` shows:** the ship stands still inside its band anyway, so 35 px/s is seen while it backs away from a player closer than 600 px or comes back
  inside its leash. From beyond the band it closes at the full 70 px/s.
- **Assault:** the crossing stays at 90 px/s in every rung. **On a route** the shields, the core, the plating, the battery cooldown and the armed flag apply; no rung
  moves the ship or launches anything uncued.
- `phase_snapshot()` holds the six IDEAS §25 aspects from what the rung set, never from which parts live or a cycle inside a phase. Changed per rung: hub, everything
  it declares; crossing, attacks + vulnerable, then those plus arena, reinforcements and visuals, then arena + visuals; route, attacks + vulnerable, then those plus visuals, then arena + visuals.
- Gates `tests/integration/test_carrier_phases.gd`, `tests/integration/test_boss_phase_rules.gd`. Every number is a first guess, not play-tested.

---

## Behaviour (`CarrierBrain`, `enum Phase`, append-only)

```
Open Space hub: CRUISE ──perceive──▶ NOTICING ──▶ SCREEN   beyond lose_radius ──▶ RETURNING ──▶ CRUISE
Open Space engaged: SCREEN (IDLE while no player is in the tree)
Assault: CROSS (its whole life)
Core exposed (either mode, any phase): PANIC, for good
Overloaded, Open Space: PANIC ──▶ RAM_LINE_UP ──▶ RAM_WIND_UP ──▶ RAM_CHARGE ──▶ RAM_RECOVER ──▶ PANIC
```

- **SCREEN:** holds the player in a band of 600–950 px. It closes only from beyond the band and opens only from inside it, by arriving at the band's
  middle on the line to the player. That point is clamped into the `leash_radius` 900 disc round `patrol_anchor`, so it never strays further.
  It turns the nearer live gun battery's side to the player, or its bow (the heavy cannon) with no battery left.
- **PANIC (Open Space):** backs away to the far side of its anchor from the player, on the leash circle: the leash wins. Same facing. Overloaded, its retreat point lies one stopping distance (61 px) inside the circle, and with no engine left it stays put.
- **Engines (module death changes movement):** one engine lost: turn rate × 0.5, speed × 0.8, and the hull **lists**. While it holds a heading it
  sags toward the dead side at `list_rate` 0.06 rad/s until 10° off (`list_hold_deg`), then turns back at the scaled rate. Both lost: turn rate ×
  0.15, speed × 0.4, no list.
- **CROSS (Assault):** a constant `assault_cross_speed` 90 px/s straight down, nose-down and never rotated, whatever the engines, PANIC or a slow
  field (the mover's limits are keyed by the mode: `assault_max_speed` 110, acceleration / braking 0, avoidance 0, resistance 1.0). It sways sideways to keep the
  player inside a live battery's arc, at most `assault_sway_speed` 30 px/s × 1 / 0.5 / 0.1 for 2 / 1 / 0 engines, leashed to ±30 px of its
  spawn x. **An EMP does not stop it:** `on_emp_started()` commits a `mover.boost` down at the crossing speed for the window
  (`BaseEnemy.emp_seconds_left()`); a second EMP that extends the window re-commits it (`Carrier.apply_emp` → `on_emp_refreshed()`). The root
  frees the hull once its top edge is below the projectile world rect, so its Assault life is fixed by spawn y and speed: ≈ 20.6 s worst case
  from design y −260. **No budget, no DISENGAGE.**
- **Never towed** (`accepts_tow()` false), **never repaired**, **never warded** (`accepts_ward()` false: `SupportShipBrain.is_candidate()` skips
  it, since a shield on an armoured hull would never absorb). It answers EMP (AI-driven).

## Hazards and wells (Phase 19 t7, epic plan `docs/plans/cmug2tp2h00abm52wh93kw10d/3-plan.md` §2.7)

`CarrierBrain._apply_hazard_profile()` is the one writer of the mover's three hazard fields.

- **Open Space:** it is pulled and slowed at 0.2 of the full effect and steers round any danger, keeping its hull centre at least 100 px from a wreck's edge
  (its half width is 88).
- **Out of a well:** in every Open Space phase but the four ram steps, `_push_out()` replaces the phase's own movement with a run straight out of the pull at
  the engines' whole speed (not the `screen` rung's half). From 100 px off the hub well's centre it is out in about 9 s with two engines and 13 s with one.
  With none it cannot beat the pull and is dragged to the centre: trapping a crippled Carrier in a well is the reward.
- **A fixed destination** (the PANIC retreat point, the anchor when RETURNING): no avoidance within `STATION_KEEP` 250 px of it, or it would circle a wreck
  that stands there instead of settling.
- **The leash promise:** while the ram is armed and an engine lives it feels no pull and avoids nothing, so no well or detour takes it over its leash circle.
  Before the overload a well may carry it past; it comes back once out of the field.
- **Assault:** resistance 1.0 and avoidance 0: the crossing stays 90 px/s. A route ship feels none of this.

Gate `tests/integration/test_heavy_hazards.gd`.

## Weapons (t7, §2.7)

The brain ticks every weapon after its movement, in every phase that fights (Open Space SCREEN / PANIC, Assault always). **In Assault nothing
fires, and no pulse starts, while the hull centre is outside the view** (the Ph8 turret rule). Each gun needs its own line of
sight, a ray from its muzzle (`TurretMount.line_clear()`, on the physics step); the bank fires past cover, and its guided rockets go round a wreck or asteroid (`CoverDetour`, Phase 19; not on Easy, Phase 20 t11).

| Weapon | Where | Mount | Rule |
|---|---|---|---|
| Side batteries | `Modules/GunPort` / `GunStarboard` `MountSlots/Slot0` | BURST_CANNON (`burst_cannon_mount.tscn`: 4 Pulse rounds, cooldown 2.2 s, range 700) | traverse **150°** centred on its own side: **a dead battery leaves its side safe** (the other can never aim across) |
| Bow heavy cannon | `HullMounts/Bow` (0, 116) | HEAVY_CANNON (2 Heavy Shells, 220 px/s, charge 0.7 s, cooldown 3.2 s, range 900) | traverse **70°** forward; a hull system, silent only when the carrier dies |
| Missile bank | `HullMounts/Dorsal` (0, 64) | ROCKET_BATTERY, written by the root: `cooldown_seconds` = `missile_cooldown` 7.0, `pursuit_chance` = `missile_pursuit_chance` 1.0 (PURSUIT only; a chance and not an order, so Dumb at a player in a lit jammer, `pick_kind()`, Phase 19) | **held until the core opens** (`core_exposed`); 360°; only at a player beyond `missile_min_range` **450** px of the hull centre. Its rockets persist after the carrier and pass through its own hull and parts (`rockets_pass_through()`, Phase 18; `test_enemy_rockets.gd`) |
| Stern gun | `HullMounts/Stern` (0, −132) | RAPID_PULSE (`rapid_pulse_mount.tscn`: 10 Pulse rounds 0.07 s apart at 340 px/s, charge 0.3 s, cooldown 2.6 s, range 760) | **held until the core opens** (its head already turns); rest 270°, traverse **60°**, so only a player within 30° of dead astern; a hull system. It draws from **its own generator** (`Brain.rng_seed ^ Carrier.STERN_SEED_SALT`): a mount draws twice at setup, and from the brain's generator that would move every drone's seed (Phase 18) |
| Side beams | `Modules/GunPort` / `GunStarboard` `BeamSlot/SideBeam` | `carrier_side_beam.tscn` (inherited `beam.tscn`), owned and ticked by `CarrierBrain` | *Side beam*, below. **A dead gun leaves its side safe from this too** |
| Anti-approach pulse | `AntiApproachRing` (`carrier_pulse_ring.tscn`, inherited `energy_ring.tscn`) at the hull centre | owned and ticked by `CarrierBrain` | starts when the player is strictly inside `pulse_trigger_range` **340** px, at most every `pulse_cooldown` **5.0** s counted from each start. Ring: telegraph 1.0 s, 360 px/s to `max_radius` 420, band 24, two 50° gaps turning 30°/s, 14 damage |

Pools are root children built by `ModularHull.build_mounts()` (module slots: `PulsePool_0` / `_1`) and then `TurretMountBuilder.build()` over
`HullMounts` with the running index (`PulsePool_2`, `DumbPool_3` / `PursuitPool_3`, `PulsePool_4`).

**The attack gate (Phase 18 t6).** `CarrierBrain.attack_gate_for(part_id)` is every mount's `telegraph_gate`, bound per part (`gun_port`, `gun_starboard`, `bow`, `dorsal`, `stern`).
**A new Carrier mount must be bound to it** (`bind_weapons()` binds them). At most
`max_concurrent_attacks` **2** of the mounts and the side beam warn or fire at once; the pulse ring does not count. A battery also waits while its own side's beam warns or is lit, and
for one that is due and held back only by that battery or by the cap (`_beam_waiting`), so the battery cannot starve the beam. A beam that is held back by
anything else (out of its arc, too low in the crossing) never silences a gun. What has started always finishes.

**The ring's victims** are `EnergyHitScan`'s: the player, allies, asteroids and enemies, except the carrier itself and its owner group
(`owner_group()`, which the launched children join, so it passes them). Parts are not victims of their own: they are reached through their
ship, and the carrier is exempt, so the ring cannot hurt its own hull or parts. It **does** hurt another enemy it sweeps (Ph8 friendly
fire, owner choice 8), another armoured capital ship on one of its open parts (`beam_hurt_boxes()`, Phase 19 t17).

**`core_exposed`** sets, in the hit itself: each side battery's `cooldown_seconds` × `panic_battery_factor` 0.7 (2.2 → 1.54 s; the bow and the bank keep
theirs), the pulse cooldown × `panic_pulse_factor` 0.5 (2.5 s; a ring lasts 2.32 s) and the bank and the stern gun armed (`CarrierBrain.weapon_armed(id)`). The brain's next tick enters **PANIC** and orders the emergency
deployment (every live hangar launches once more after its door warning, below). Assault: the crossing is unchanged.

**Lights (§2.9):** the hull `StateLight` is CHARGING (yellow) while any mount, a side beam or the ring telegraphs, ARMED (red) while a mount fires, or tracks or
cools down with a shot it may take (its arc and range are not asked), a beam is lit or the band expands, else OFF. A gun with a wreck in its line, out of the view, the bank inside
`missile_min_range` and the bank and stern gun before the core opens do not count (`CarrierBrain._can_fire`, the `can_fire` last given to each mount); in PANIC it strobes (0.25 s, ARMED / OFF) but never hides a telegraph. `Modules/Core/Light` (a
`StateLight`) flashes red on the same strobe in PANIC, orange (VENTING) once overloaded. A ram is yellow while it takes aim and white from the freeze to the end of the charge, over everything else.
The hull light stands at (0, -64), on bare hull between the core and the stern gun, and comes after `Modules` in the tree, so no part covers it.

**An EMP or a suspension (a route)** silences everything at once: every mount `scan(0.0)` (a telegraph never lands), the ring ends (a telegraph goes OFF, an
expanding band is cancelled and its fade finished on the spot, since the brain is not ticked through the window), the side beams go out the same way, lights OFF.
**Death** ends the ring and the beams in the same call (`died` → `cancel_pulse()`, `cancel_side_beams()`, `cancel_ram()`).

## Side beam (Phase 18 t6, plan `docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md` §2.6, task plan `docs/plans/cmy1juvpu01pkpk2xo1qwdpm2/3-plan.md`)

From `underway` on, the gun on the player's side burns a beam straight out of the flank: a 1.2 s yellow warning line on the exact path (`side_beam_telegraph`, by difficulty), 2.5 s lit, 0.15 s fade, 900 px long (the last 24 px
do not hurt), 24 px wide where it hurts, 14 damage at most every 0.55 s. It hurts the player, allies, asteroids and other enemies; never the hull, its parts or its drones. It stops at cover
and is a `&"laser_wall"` hazard to the AI while it warns or is lit.

Only a tick moves a beam, so **every way the brain stops ticking calls `cancel_side_beams()`**, a new one included.

- **Clock:** the first `side_beam_first_delay` 1.0 s after getting underway, then every `side_beam_period` 9.0 s from start to start, counted while the ship fights. A beam that may not start
  waits, due, and starts on the first tick it may. One clock for both sides: **never both at once**.
- **Side:** the live gun on the player's side of the hull; with that gun dead, the other one.
- **Open Space:** only at a player within `side_beam_arc_deg` 20° of that side's normal and `side_beam_range` 1000 px of the hull centre.
- **Assault crossing:** only with the hull centre in view and the gun still at least `assault_side_beam_floor` 240 px above the view's bottom edge when the beam goes out, so the falling
  bar never pins the player. That is the hull centre at view y 0–107 on Normal, about 1.2 s: one beam per crossing at most, and only if two parts died above the view. No shipped Carrier flies the crossing (level 1's has a route).
- **It turns slowly while it burns:** `side_beam_turn_cap` 0.25 rad/s, so the tip moves at most 0.25 × 964 + 70 = 311 px/s, below the slower player's 360. At the normal 0.35 it would be 407.
- **The hull is the aim.** The beam lies 40 px nose-ward of the hull centre, so while one warns or is lit the hull turns until the beam's **line** passes through the player (`_beam_nose()`), not just its side's normal:
  a player who stands still is hit, one who keeps moving outruns it. This wins over the list of a hull that lost one engine; the sag resumes when the beam is out.
- **The answer (Very Hard only, Open Space; Phase 20 t8).** Cross to the other side while a beam is lit and be there when it goes out, and that side's beam starts as soon as it may: the player within its arc and
  range, the full warning (1.0 s at Very Hard), the usual turn-taking with its battery and the attack cap. It waits only while you stay on that side; cross back and it is forgotten. An ordinary beam that comes due
  first starts instead. **One answer per ordinary beam**, and the period then counts from the answer. The crossing itself never touches the clock
  (`CarrierBrain._watch_crossing()` never writes `_beam_left`), so coming back early gains the Carrier nothing. An EMP, a ram,
  losing the fight or that gun drops it. A route ship never answers. Below Very Hard, crossing over is safe until the next beam.
- **Counterplay:** shoot that gun away. The beam goes out in the same call, whatever it was doing, its lens disappears, and that side stays safe. An EMP puts it out too (that turn is lost).
- Gate `tests/integration/test_carrier_side_beam.gd` (both harnesses, the route cue, fairness read from the scene and the config). Every number is a first guess, not play-tested.

## Overload and the final ram (Phase 18 t10, plan `docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md` §2.10, task plan `docs/plans/cmy1juvq601q0pk2xbat7tq2b/3-plan.md`)

At 40 % of its core the ship goes critical, in every context: orange cracks over the hull (`CriticalOverlay`), and each **live** engine lays an `EngineWake` puff every `exhaust_spacing` 48 px it travels (`exhaust_max_live` 24, radius
× 0.8 = 32 px; it never hurts the ship or its drones). The root ticks that trail, on a route too, through the flight out at its end.

**In Open Space, with a live engine, it also rams.** The shared `RamCycle` ([global_combat.md](../../../../docs/architecture/modules/global_combat.md) → *Capital-ship ram*):

| Step | What happens |
|---|---|
| wait | the first ram `ram_first_delay` 0.5 s after the overload, the next `ram_cooldown` 8.0 s after a recovery, `ram_retry_delay` 2.0 s after one called off or cut short |
| `RAM_LINE_UP` | it stops dead and turns its nose on you at `overload_turn_factor` 3 × its turn rate (1.05 rad/s; half with one engine). Not within 8° after 5.0 s: called off. Yellow light |
| `RAM_WIND_UP` | 1.2 s with a lane drawn from the bow, 176 px wide, as long as the charge. The nose tracks for the first 0.48 s, then the line freezes and the light turns **white** for 0.72 s: leaving the lane takes at most 0.55 s |
| `RAM_CHARGE` | 560 px/s along the lane, to 200 px past you, at most 2.0 s. The touch deals `ram_damage` 35 instead of 15 |
| `RAM_RECOVER` | 2.0 s (by difficulty) standing still, a side to you: the moment to finish the core |

- **The ram steps are panic too.** To ask whether the ship is panicking, call `CarrierBrain._panicking()`, never `phase == Phase.PANIC`, which is
  false in the four `RAM_*` phases. The ram's own clock does compare with `PANIC`, on purpose.
- **It stands still in every step but the charge** (`mover.halt()`): the frozen lane must not slide, and at `braking` 40 a 560 px/s charge would
  coast 3.9 km.
- **It never leaves its leash circle.** The charge ends dead on the circle (900 px round `patrol_anchor`) at the latest, so the hub's planets and pickups stay clear. A line under `ram_min_length` 240 px is not flown, and while the line to you is that short no ram is due at all.
- **Due means it could happen now.** With both engines dead, in the crossing and on a route no ram is ever due, and the side beams and batteries keep firing.
- **Weapons:** a due ram waits until a burning side beam, a bank salvo and a pulse ring are over; none of the three starts meanwhile, nor a beam or ring until the end of `RAM_RECOVER`. No mount starts charging in wind-up and charge. A burst already running finishes.
- **Counterplay:** step out of the lane once the light is white. An EMP, or shooting out the last engine, ends the ram in the same call: no lane, no boost, contact 15, the hull still.
- Circling it close at about its own turn rate can keep it lining up for the whole 5 s; no pulse ring starts in that time.
- Gates `tests/integration/test_carrier_ram.gd`, `tests/integration/test_carrier_phases.gd` (section 10), `tests/helpers/difficulty_inequalities.gd` (`carrier_ram_lane`). Every number is a first guess, not play-tested.

**Bullet density (Phase 18 t7).** `tests/integration/test_carrier_density.gd` pins the hull in the Assault view with its hangars live and counts every round,
rocket and beam in each rung at four player spots, against the bosses' frozen bounds (mean ≤ 13.3 /s, any 2 s ≤ 30). Measured worst mean / 2 s peak: `screen`
2.2 / 6, `underway` 2.0 / 7, `core_exposed` 2.6 / 10. `overload` adds no weapon in Assault, so it is not measured apart.

**Difficulty (Phase 16 t7).** The batteries, the bow cannon and the stern gun follow the mount table
([defense turret](../defense_turret/ENEMY.md) → *Difficulty: the gun mounts*). The bank's cooldown is the config's, written over the
builder's, so `missile_cooldown` carries the difficulty itself (9.1 / 7.0 / 5.6 / 5.25 s); its telegraph and lead are the mount's.

**Difficulty (Phase 16 t8)** (Easy / Normal / Hard / Very Hard): `pulse_cooldown` 6.5 / 5 / 4 / 3.75 s, `launch_period` 11.7 / 9 /
7.2 / 6.75 s, `side_beam_period` 11.7 / 9 / 7.2 / 6.75 s (floor 4.0, above the beam's own 3.7 s: `carrier_side_beam_fits_period`), `max_concurrent_attacks` 1 / 2 / 3 / 3, `ram_cooldown` 10.4 / 8 / 6.4 / 6 s, `ram_wind_up_seconds` 1.56 / 1.2 / 1.02 / 1.0 s (floor 1.0: `carrier_ram_lane`), `first_launch_delay` 3.9 / 3 / 2.4 / 2.25 s, `door_open_seconds` 1.04 / 0.8 / 0.68 / 0.64 s (floor 0.6). Launch
counts, live caps and `starboard_launch_delay` never move; a route Carrier stays Normal. Gate `test_difficulty_heavies.gd`.

**Difficulty (Phase 20 t7): longer warnings and openings on Easy, better aim on Hard.**

| Field | Easy / Normal / Hard / Very Hard | What it changes |
|---|---|---|
| `side_beam_telegraph` | 1.56 / 1.2 / 1.02 / 1.0 s (floor 1.0) | the side beam's warning line. `CarrierBrain` hands it to `EnemyBeam.start()` and the Assault floor rule counts it (on Easy a beam starts only with the hull centre at view y 0–74, against 0–107). The scene keeps 1.2 s, which a route cue uses |
| `ram_lead_min` / `ram_lead_max` | 0.09–0.36 / 0.15–0.6 / 0.18–0.72 / 0.18–0.72 s | how far ahead of you the ram aims |
| `ram_recover_seconds` | 2.6 / 2.0 / 1.7 / 1.6 s | the standstill after a charge |
| `guard_seconds` | 3 / 6 / 7 / 8 s | how long a launched drone screens the ship |
| `side_beam_answer` (Phase 20 t8) | off / off / off / on | a Very Hard branch: the other side's beam answers a player who crosses over (*Side beam*, above) |

The bank's rockets are tuned like any enemy rocket, so on Easy they do not go round cover (`EnemyRocket.goes_round_cover`, Phase 20 t11): a
wreck always stops them.

Shields, phase thresholds, the turn cap, the beam's arc and range, the exhaust and the live caps are not tuned. Rules `carrier_side_beam_fits_period` (now reading the config's warning) and
`carrier_side_beam_leave` (warning ≥ 0.25 s + (12 + 20.1) px / 360 px/s = 0.34 s: time to step off the line). Gates `test_difficulty_heavies.gd`, `test_carrier_side_beam.gd`, `test_carrier_hangars.gd`.

## Art (t9, §2.10)

Top-down, nose-down, no side faces; faction palette (dark navy hull, maroon / red trim, cool blue edge lights). Source:
`assault/assets/sprites/enemies/carrier/`, natural size (every `Sprite` has scale 1). The hull has empty sockets for every part, the bow cannon housing and
the dorsal missile bank, so a wreck reads as damage to a part.

| Texture | Size | Used by |
|---|---|---|
| `hull.png` | 192 × 288 | root `Sprite2D` (covers the 176 × 280 body); chamfered stern, flank notches, tapering bow |
| `engine.png` / `engine_wreck.png` | 48 × 48 | `EnginePort` / `EngineStarboard` (nozzle on the stern edge, where the code-drawn plume starts) |
| `gun.png` / `gun_wreck.png` | 48 × 48 | `GunPort` / `GunStarboard` (octagonal housing; the turret head is code-drawn) |
| `hangar_closed.png` | 64 × 56 | `HangarPort` / `HangarStarboard` `intact_texture`: two door leaves shut on a seam. The starboard module has `Sprite.flip_h` |
| `hangar_open.png` | 64 × 56 | `Doors.open_texture`: the bay open, leaves retracted, launch slot on the outer flank. Drawn over the closed art with alpha = `open_amount`; the starboard `Doors` has `scale.x` −1 |
| `hangar_wreck.png` | 64 × 56 | `wreck_texture`: torn, skewed doors hanging open over a burnt bay |
| `core_plated.png` / `core_exposed.png` / `core_wreck.png` | 64 × 64 | `Core` `intact_texture`; `Carrier.core_open_texture` (the plating peeled open on a glowing reactor); `wreck_texture` |
| `critical_overlay.png` | 192 × 288 | `CriticalOverlay`, orange cracks between the hull and the parts, shown from `overload` on |
| `beam_emitter.png` | 24 × 40 | `BeamSlot/Emitter`, the side beam's lens on each gun's outer edge, hidden with a wrecked gun. The starboard slot is turned by a half turn, so its `flip_v` gives the mirror image |

So a hangar has three door states (closed / open / wreck) and the core three plating states (plated / exposed / wreck), all as textures. Every part texture is
≤ 90 % fully opaque and has transparent corners: `tests/integration/test_ph10_sprites.gd`, and `test_entity_sprite_transparency.gd` (widened in t9 to every
`Texture2D`-valued node property, so module, door and core exports are measured too). No shape, part position or `HomingPoint` changed.

## Hangars (Phase 10 t8, §2.8; on the shared boss launcher since Phase 18 t2)

`CarrierHangars` (`carrier_hangars.gd`, a `RefCounted` built by the root, held and ticked by the brain after the weapons) is a **front with no launch
logic**: it writes the config onto the two hangars' `Bay`s, builds one `BossReinforcements` over them (`hangars().launcher()`), turns its door states into the
four below and draws the doors. Timing, room, seeds and spawning are the launcher's
([global_combat.md](../../../../docs/architecture/modules/global_combat.md) → *Boss reinforcements*). Each hangar module carries `Doors` (`CarrierHangarDoors`: its
`open_texture` is the open-bay art over the closed hangar sprite; code-drawn leaves when it is null), `Light` (a `StateLight`) and `Bay` (a `ReinforcementBay`
whose id is the part's `module_id`) with its `Mouth` (a `Marker2D` 48 px outboard: hull x ±108). The scene authors only what is not tuning: `opens_part`,
`wait_for_room`, `finish_cycle`, `outward_from_part`, `assault_launch_limit` 1 and `watch_ids` (the gun on the same side).

**The door cycle** (`CarrierHangars.Door { CLOSED, OPENING, LAUNCH, OPEN }`, append-only): CLOSED → OPENING (`door_open_seconds` 0.8: the doors slide
apart, the light turns CHARGING yellow and **the hangar becomes hittable**, owner choice 4) → LAUNCH (the children come out, inside one tick) →
OPEN (`door_hold_seconds` 2.0, still hittable) → CLOSED (sealed, light OFF). A shot at a closed hangar flies on and pings it.

| | Open Space | Assault |
|---|---|---|
| Schedule clock | runs while fighting (SCREEN / PANIC with a player) | runs from the hull centre's first tick inside the view |
| First OPENING | port at `first_launch_delay` 3.0 s, starboard `starboard_launch_delay` 4.0 s later (7.0 s) | the same |
| Then | each hangar every `launch_period` 9.0 s from its previous OPENING, **only with room**: fewer than `hangar_live_cap` 3 live children of its own and `carrier_live_cap` 6 of the carrier. A hangar at its cap keeps its doors shut until a child is gone | **one launch per hangar per life** |
| Payload | `launch_count` 2 (clamped to the room): port `hangar_port_scene` swarm drones, starboard `hangar_starboard_scene` fighters | `assault_launch_count` 2 swarm drones (`assault_hangar_scene`) from each: 4 in all |

**A lost gun** makes the hangar on its own side launch once more (`loss_count` = one normal launch), after the door warning. With no room under the caps, that
hangar wrecked, or (Assault) its one launch spent, nothing comes. On a route the launch waits for ever and never blocks that hangar's `launch` cue.

**Children** are the carrier's **escorts**. They come out at the hangar's `Mouth`, 28 px apart along the hull axis: brain `rng_seed` from the carrier
brain's rng, `start_engaged` true, one `SquadController` per payload scene, a collision exception both ways, in the owner group (the pulse ring passes
them), pushed outward by `mover.boost(outward, launch_boost_speed 300, launch_boost_seconds 0.4)`. They live in `<carrier>Escorts` (a sibling of the
hull) and are announced once on `EventBus.boss_escort_spawned`, never on `enemy_spawned_orphan`. They pay kill score and combo only: no wave tally and no
penalty when one gets away. **They die with the carrier, unpaid** (`Carrier.is_dying()` is true before the scuttle; the container lingers 1.0 s so their
explosions are seen), and a carrier that leaves takes them with it. "Live" = valid and not queued for deletion.

**The screen (Phase 19 §2.15, Open Space).** A launched swarm drone (the port hangar; the starboard Fighters never) first places itself between the
carrier and you and takes your fire for up to `guard_seconds` 6.0 (3 on Easy, 8 on Very Hard) from the launch, then attacks ([swarm drone](../swarm_drone/ENEMY.md) → *Screening
its Carrier*). `CarrierHangars` gives the order to every child whose brain has `guard()`, only while `Carrier.guard_wanted()`: Open Space, the brain in
SCREEN, not dying, not on a route and the **missile bank not armed**. From `core_exposed` the bank fires along the same line and its rockets spare the
hull but not the drones, so the screen belongs to `screen` and `underway`: the guarding drones break off the tick the core opens and the emergency
deployment attacks at once. `Carrier.guard_index(child)` is a drone's place in the line, in launch order. Never in Assault: the crossing closes at
90 px/s, so its drones are beside you before a screen could form. The carrier's own rounds only hit players and its beams and ring spare its owner
group, so they pass the screen.

**A destroyed hangar never launches again**, whatever its doors were doing or it had queued: its doors hang open and broken, its light stays OFF. Killed
mid-OPENING, nothing comes out.

**Emergency deployment** (PANIC entry, once): every live hangar launches once more, **after the same 0.8 s door warning**, with room under the caps; one in
its hold shuts first. Left alone: a wreck, a hangar already OPENING, a hangar with a launch queued (when the third lost part is a gun, the launch of the
hangar beside it *is* its emergency launch), and an Assault hangar that already launched.

An EMP freezes the hangars with the brain (an open door stays open and hittable through the window).

## On an Assault route

A route suspends the brain for the carrier's life, and the brain is what ticks the mounts, the ring and the hangars, so
`carrier_route_actions.gd` **ticks all of them (the side beams too) itself** on the follower's tick, every tick: the hangars with the schedule off
(`CarrierHangars.tick(delta, false)`: on a route a hangar opens only on a cue), the ring (its only clock there), and every mount with the
player as target, `can_fire` only for a gun with a running cue and only while the hull is inside the shake-free view. Actions:

| Action | Default | Described duration |
|---|---|---|
| `launch(hangar, count, route, spacing)` | `port`, 2 (`assault_launch_count`), no route, 0.5 s *(judgement)* | 0.8 + (2 − 1) × 0.5 = 1.3 s |
| `battery(side, bursts)` | `port`, 2 bursts (BURST_CANNON) | 2 × (0.76 + 0.1) + 2.2 = 3.92 s |
| `bow_cannon(bursts)` | 1 burst (HEAVY_CANNON, `HullMounts/Bow`) | 1.05 + 0.1 = 1.15 s |
| `pulse_ring(gap_deg)` | gap 0° | 1.0 + 420 / 360 + 0.15 ≈ 2.32 s |
| `side_beam(side)` | `port` | 1.2 + 2.5 + 0.15 = 3.85 s |
| `missiles(bursts)` | 1 salvo (ROCKET_BATTERY, `HullMounts/Dorsal`) | 0.85 + 0.1 = 0.95 s; ordnance tail = the PURSUIT rocket's `max_time` |
| `stern_gun(bursts)` | 1 burst (RAPID_PULSE, `HullMounts/Stern`) | 0.93 + 0.1 = 1.03 s |

- **`missiles` / `stern_gun`** (Phase 18 t7) are **refused until the core is open**: the author places the cue, the player's damage decides whether it happens.
  Every rocket is PURSUIT (`RocketBatteryMount.kind_override`, no draw). The bank keeps the brain's minimum range: while the player is within
  `missile_min_range` 450 px of the hull centre a cue launches nothing. A route hull hangs nose-down, so its stern points up the screen.

- **`launch`**: the hangar's doors open (hittable, yellow light) on the cue tick and exactly `door_open_seconds` (0.8 s, 52 ticks at 64 Hz)
  later the first of `count` swarm drones (`assault_hangar_scene`) comes out of its `Mouth`, the others `spacing` s apart, through
  `CarrierHangars.cue_launch()`. Each drone flies the spawn's `RouteLaunchPath` named by `route` (its points relative to the launch point) from
  the mouth's world position on **its own** release tick (`RouteFollower.origin_override`); **the starboard hangar flies it mirrored**
  (`mirrored(0.0)`). Seeds `WaveManager.member_seed(carrier Brain.rng_seed, k)`, k counting every drone this carrier released (seed 0 writes
  none). The doors never close while drones are still to come and close `door_hold_seconds` (2.0 s) after the last. **Refused**: an unknown
  hangar, `count` ≤ 0, `spacing` < 0, a missing route name, a **wrecked hangar**, a hangar whose door cycle still runs (the described duration
  excludes the 2.0 s hold: space launches on one hangar by hand) or a hull out of view; a drone whose release tick finds the hull out of view is
  skipped. A hangar wrecked mid-cycle releases nothing more. A cue launch draws nothing, boosts nothing and ignores the caps. The drones are escorts like
  any other: they die with the carrier and **vanish when it leaves**, so draw their route to end before the carrier's does. The layout lint (L15) fails a Carrier whose route ends before a `launch` cue's tail does: the cue's tail is the 0.8 s door time, plus (count − 1) × spacing, plus the total time of the launch route (`cue_tail()`). A Laser Tender's drones are not escorts and do not vanish with it.
- **Guns** follow the Heavy Gunship's rule: a cue ends after its bursts (counted on the mount entering COOLDOWN) or its window
  `bursts × (burst + 0.1) + (bursts − 1) × cooldown`; the mount's traverse, range and cone still apply; one cue per part; a wreck refuses.
- **`pulse_ring`**: one ring from the hull centre, its first gap at the cue's `gap_deg` (never a draw); refused out of view or while a ring runs.
- **`side_beam`** (Phase 18 t6): that gun's beam, in **any** phase; no phase lights one uncued. It burns where the hull points, so draw no turn under it. **Refused**: an unknown side, a wreck, a
  hull out of view, a beam still running on either side, or that side's `battery` cue running; `battery` is refused while its side's beam runs. `setup()` clears the mounts' attack gate: the cue is the gate.
- `cancel()` (route end, an EMP's start, leaving the tree) silences every mount, **ends the ring and the side beams at once** and seals every cue-opened hangar
  (closed, not hittable, nothing more comes out). Only the hull `StateLight` is driven; the hangar lights stay `CarrierHangars`'. It is red
  for any cued gun that tracks, fires or cools, without asking whether it may shoot (a bank cued at a player within 450 px lights it and
  launches nothing).
- **Anchor:** author a carrier spawn with `WORLD_X_VIEW_Y` (x in world pixels, y in the view): the follower places the hull after its
  `_ready()`, so `world_anchored_x` is overwritten and harmless.
- **A mirrored carrier copy** (`mirror` on its spawn) gets mirrored launch routes but unchanged cue params on an unflipped hull, so its drones
  would cross the hull: author a second carrier spawn instead.
- Draws no random numbers; writes no motion.
- Gate `tests/integration/test_route_actions_carrier.gd`.

## Spawn notes

- `b.carrier().at(x, y)` (`WaveBuilder.CARRIER`) in code. **Never in an `ENEMIES_CLEARED` section.** In Assault a wave spawn is
  **world-anchored in x** (`world_anchored_x`, the turret-group rule), so `.at(x, y)` lands at world x `640 + 2·x` whatever the camera's pan. In a
  level it is a route spawn of an `AssaultLayout`.
- **Level 1** (`assault/scenes/levels/edelia/1/level_1_layout.tscn`): one Carrier in Planet Approach's 65.0 s wave on a drawn `WORLD_X_VIEW_Y`
  route (90 px/s, a 13 s hold, then 130 px/s). Cues, in seconds into the hold: port `battery` 0.5, port `launch` 1.5, starboard `side_beam`
  1.9, starboard `battery` 5.9, starboard `launch` 6.5, port `side_beam` 8.7, `bow_cannon` 9.0, `pulse_ring` 10.5, `missiles` 11.0 (each
  `launch` is 2 drones onto its `Drones` launch path). **By difficulty (Phase 20 t13):** Easy has no port `side_beam`; Very Hard adds a one-burst
  port `battery` at 6.7, while the starboard battery is firing. It is gone before the 98.0 s laser columns. The beams lie at view y 160, beside the hull:
  a warning not to climb past it. Their times are clean windows measured against the other ships' routes at all four difficulties (starboard
  starts 1.84–2.14 or from 8.62, port 2.14–2.44 or from 7.10): **retime a neighbouring wave and `test_level1_patterns.gd` fails**. `missiles` is refused
  until the player has opened the core, and spares one who has climbed within 450 px of the hull centre. No `stern_gun` cue: the hull hangs
  nose-down, so its stern points off the top of the view. Gate `tests/integration/test_level1_patterns.gd`.

## Design checklist (IDEAS §43)

**Combat verb:** Which part do you take apart first?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A 192 × 288 capital hull with sockets for two engines, two guns, two hangars and a core; drawn 185 × 288 (class 192–320, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | Long: holds the player in `screen_range_min` 600 – `screen_range_max` 950, never further than `leash_radius` 900 from its anchor. |
| 3 | Movement signature? | A slow gun platform (`max_speed` 70, `max_turn_rate` 0.35) that lists when an engine dies, steers wide of wrecks and hazards and heaves itself out of a gravity well unless both engines are gone; in Assault a constant `assault_cross_speed` 90 crossing. Overloaded, in Open Space, it stops, turns three times as fast and charges at `ram_speed` 560. |
| 4 | How does it attack? | Two side batteries (faster in each phase), from `underway` a 900 px beam out of the side facing you (`side_beam_period` 9), at most `max_concurrent_attacks` 2 attacks at once (1 on Easy, 3 from Hard), a bow Heavy Cannon, once the core is open a dorsal rocket bank beyond `missile_min_range` 450 and a stern gun, an anti-approach pulse ring inside `pulse_trigger_range` 340, launched drones and fighters (the drones screen it first), and once overloaded a ram for `ram_damage` 35 and a burning exhaust. |
| 5 | Player approaches from behind? | The stern is the soft side until the core opens. Then a stern gun answers a player within 30° of dead astern and the bank covers 360° beyond 450 px; the ring covers close range in every phase; the batteries never reach behind (150° on their own side) (`test_carrier_phases.gd`). |
| 6 | Player boosts away? | It does not chase: it closes only from beyond the band and goes home past `lose_radius` 1800 (`carrier_config.tres`). |
| 7 | Fights off-screen? | Open Space: the guns need sight, not a camera. Assault: nothing fires while the hull centre is outside the view; its schedule launches start once it has been in view. |
| 8 | Retreat or reposition? | In the `screen` phase it backs off at half speed; two lost parts free it (`underway_count`). PANIC (core exposed) backs to the far side of its anchor, fires faster and deploys its hangars once more; in Assault it only crosses, with no budget or exit. Between rams it goes back to the far side, so the next charge crosses the middle. |
| 9 | Distinct telegraph? | Yellow hull light for a gun, beam or ring charge, a warning line on the side beam's exact path (1.2 s on Normal), the ring's own telegraph, hangar doors sliding for `door_open_seconds` 0.8 with a yellow light (yellow there means doors opening or open), and a red strobe in PANIC. The ram draws its whole lane for its wind-up (1.2 s on Normal) and turns the light white when the line is frozen (`test_carrier_ram.gd`). |
| 10 | Does killing it change the encounter? | Per part: a dead battery leaves its side safe, from its beam too, and makes the hangar beside it launch once, a dead hangar never launches, a dead engine slows and lists it; the core is the kill and takes every live drone with it (`test_carrier.gd`, `test_carrier_hangars.gd`), and three deaths in four leave two pieces of hull as cover (`test_wreck_spawning.gd`). |
| 11 | Works in Open Space without camera coordinates? | Yes: world space round `patrol_anchor`, hub draw 20 on `AnchorIdle` (`test_carrier.gd`, `test_mode_compatibility.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the brain crosses the corridor; on a route the `launch`, `battery`, `bow_cannon`, `pulse_ring`, `side_beam`, `missiles` and `stern_gun` cues drive the same parts (`test_route_actions_carrier.gd`, `test_carrier_side_beam.gd`). Every ladder step reached by damage changes at least two things the same way in both worlds (the `phases` spec of `test_mode_compatibility.gd`). |
| 13 | Does its sprite communicate its state? | Yes for parts: three hangar door states, three core plating states, engine plumes that go out, wrecks (`test_ph10_sprites.gd`), sparking gun wrecks (`test_wreck_sparks.gd`), and cyan bubbles on engines and hangars that vanish when it gets underway (`test_carrier_phases.gd`). The hull itself cracks orange in the overload, and shows no damage before it. |
| 14 | Armour, shields, weak points? | An armoured hull refuses all damage; engines and hangars carry a `shield_capacity` 90 bubble until two outer parts are lost; the hangars are hittable only while open; the core is locked until `core_exposure_count` 3 outer parts are wrecks. |
| 15 | Works alone? | Yes: its own guns, ring and hangars need no ally. |
| 16 | Better combined with? | Its own drones, which shield it before they attack (`test_carrier_hangars.gd`); Fighters and a Support Ship (`convoy`), a Sniper (`carrier_sniper`), a Support Ship and swarm (`carrier_escort`), a Missile Corvette (`carrier_missiles`); it is also the `strike_group` reinforcement. |
| 17 | Deterministic tests? | Yes: `test_carrier.gd`, `test_carrier_phases.gd`, `test_carrier_side_beam.gd`, `test_carrier_hangars.gd`, `test_route_actions_carrier.gd`, `test_carrier_density.gd`, `test_carrier_ram.gd`, `test_difficulty_heavies.gd`, `test_heavy_hazards.gd`, `test_gun_line_of_sight.gd`. Nothing was play-tested. |

**Known gaps:** level 1's beam times were measured with the camera still vertically (its ±380 px follow moves ships spawned at different
moments relative to each other, so a fast-moving player can still see a beam cut a level ship); before the overload the hull never looks damaged (accepted: it is built from parts, which show their own damage); the exhaust reaches its 24-puff cap partway through a long charge, so the far end of the trail thins out; nobody has seen how the dead stop at the end of a charge looks; within 250 px of its retreat point or way home it flies into a wreck that stands there; nobody has seen it fight its way out of a well; with no engine left a well keeps it (meant as the reward, not checked for farming); before the overload a well may carry it past its leash circle (it comes back by itself); in Assault the stern piece of its wreck can fall onto a fighter that stays at the hull's centre (it harms nobody: a ghost until clear); with you closer than about 510 px its drones give almost no screen, and nobody has seen the screen in play; nobody has played the Very Hard answering beam (a scripted player met it about 6 times a minute boosting across at 600 px, never cruising there, so it may rarely be seen at long range); an Open Space attack can start outside the view with no warning (accepted: no off-screen marker is in Phase 17's scope).

## Tests

The gate files are listed under [Files](#files). Rules for a new test:

- `test_carrier.gd`'s `_spawn` keeps the hangars quiet (`first_launch_delay` 1e6, launch counts 0), because a launch instantiates two ships. A row
  about launches gives its own values.
- A row that stands at the ship's side from `underway` on meets a side beam. If it needs none, write `side_beam_first_delay = 1e6`.
- A row that lowers the core to 240 HP in Open Space meets a ram. If it needs none, write `ram_first_delay = 1e6`.
- A row that keeps a wreck inside the hull across physics frames frees or disables its `HullCrusher`, or the wreck is crushed
  ([global_hazards.md](../../../../docs/architecture/modules/global_hazards.md) → *Hull crushing*).

## Files

```
carrier/
├── ENEMY.md                    ← this file
├── carrier.tscn / .gd          (Carrier extends BaseEnemy)
├── carrier_brain.gd            (CarrierBrain)
├── carrier_route_actions.gd    (its route actions: launch, battery, bow_cannon, pulse_ring, side_beam, missiles, stern_gun; Phase 15 t17, Phase 18)
├── carrier_engine_plume.gd     (CarrierEnginePlume: the code-drawn engine flame, each engine's Light)
├── carrier_pulse_ring.tscn     (the anti-approach ring: an inherited energy_ring.tscn, exports only)
├── carrier_side_beam.tscn      (the side beam: an inherited beam.tscn, exports only; one on each gun part)
├── carrier_hangars.gd          (CarrierHangars: the hangars' front over BossReinforcements, door states and art)
├── carrier_hangar_doors.gd     (CarrierHangarDoors: the doors, the open-bay art crossfaded over the closed sprite)
└── carrier_config.gd / .tres   (CarrierConfig)
```

Gates: `tests/integration/test_carrier.gd`, `tests/integration/test_carrier_phases.gd` (the phase ladder), `tests/integration/test_carrier_side_beam.gd` (the side beam and the attack gate), `tests/integration/test_carrier_ram.gd` (the final ram), `tests/integration/test_carrier_density.gd` (bullet density), `tests/integration/test_carrier_hangars.gd` (the hangars), `tests/integration/test_route_actions_carrier.gd` (on a route), `tests/integration/test_level1_patterns.gd` (level 1), `tests/integration/test_mode_compatibility.gd` (both modes, the ladder included), `tests/integration/test_heavy_hazards.gd` and `tests/integration/test_gun_line_of_sight.gd` (Phase 19).

## Squad reactions (Phase 14 t8, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.8)

Open Space only; with `comms == null` (Assault, a scene-placed carrier) the hangars are exactly the ones above. `CarrierBrain._read_comms()` runs once per tick before the hangars tick.

- **A living support** (`comms.support_alive`, channel state refreshed by `Encounter` every tick): the brain calls `CarrierHangars.set_support(alive)` each tick; while true, each opening sets the
  next due time `launch_period x supported_launch_scale` (config, 0.6: 9 s -> 5.4 s) after it, and both live caps rise by `supported_cap_bonus` (config, 1: 3 -> 4 per hangar, 6 -> 7).
  A period already set is not recomputed. Never called (no channel), the hangars are today's.
- **FORMATION_BROKEN:** read in SCREEN or PANIC, `CarrierHangars.pull_forward()` gives the earliest-due live, closed hangar that may launch `due = min(due, clock)` once; its 0.8 s door telegraph still runs and the caps
  still apply, so it opens within a tick and launches 0.8 s later. A destroyed hangar never launches. Read in any other phase the message is dropped (it never fires when SCREEN begins), and
  a carrier handed the channel after the break (the reinforcement carrier) reads no history, so its first launch stays at `first_launch_delay`.
- Gate: `tests/integration/test_carrier_hangars.gd` (rows after "Phase 14 t8"). Nothing here was play-tested.

## Its escorts can be baited (Phase 20, epic plan `docs/plans/cmug352ue00egm52wcypbbwit/3-plan.md` §2.12)

A Missile Corvette's rockets pass this ship's armoured hull, detonate on its parts and shields, and hurt its drones like any other enemy (Pursuit 18,
Dumb 16; a drone has 30 HP). So a player who lines a drone up between the Corvette and themself takes the salvo with it. The screen is the natural
moment in Open Space; escorts do not screen in Assault, where a Corvette that stands off along the hull's length hits its parts first. Its own
bank's rockets pass through the ship only (`rockets_pass_through()`), not through its drones (read from the code, not tested). The `carrier_missiles`
encounter (a Carrier and a Corvette, threat 21, never on Easy) is where the two meet. Gate `tests/integration/test_escort_bait.gd`.

## Idle escort and docking (Phase 14 t13, plan `docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md` §2.12 / §2.13)

The carrier is the idle host of its hangar children in Open Space: `EncounterDirector._adopt()` sets each adopted child's `EnemyBrain.idle_host` because the carrier answers duck-typed `dock_point(member)`. The children circle it while idle and, every 3-5 laps, one at a time, fly a dock leg to a live hangar's `Mouth`. The API: `dock_point(member)` (the claimed hangar's mouth while it lives, else the live hangar nearest the member; `Vector2.INF` with none), `dock_outward(member)` (hangar centre -> mouth), `dock_claim(member) -> bool` (one holder; a freed or queued holder counts as none), `dock_release(member)`, `docked_member()`; `CarrierHangars.nearest_live_hangar()` / `is_live()` / `mouth_position()` / `mouth_outward()` never offer a destroyed hangar. **Docking frees nothing and changes no launch count or cap: Ph10 t8's "children never dock" (are never taken back) stands.** Gate `tests/integration/test_idle_escort.gd`. Nothing in it was play-tested.

## Assault: route actions

In a mission this ship flies a drawn route and acts only on cues ([enemy routes](../../../../docs/game/systems/enemy_routes.md)); in the Open Space hub the brain runs. Actions: **launch, battery, bow_cannon, pulse_ring, side_beam, missiles, stern_gun**. `carrier_route_actions.gd`; `launch` opens a hangar door and releases drones onto a named `RouteLaunchPath`.

Each action's parameters and durations are in the sections above and in `describe()` ([code](../../../../docs/architecture/modules/assault_routes.md#cues-and-route-actions)).
