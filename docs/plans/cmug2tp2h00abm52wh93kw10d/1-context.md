# Context: hazards, line of sight and wrecks for the heavy ships and bosses (Phase 19)

Read from the code at `b97d7cbc`, `DECISIONS.md` and the reports of Phases 4–18. "The four" = Heavy Gunship, Carrier, Space Fortress,
Dreadnought. **Measured** marks a number from a throw-away engine probe in a `/tmp` copy (since deleted); everything else is read from code.

## Requirements from the attached documents

From `ENEMIES_OPEN_SPACE_REWORK_IDEAS.md`, limited to this phase's scope.

| # | Requirement (quoted briefly) | Section | State today |
|---|---|---|---|
| R1 | "an enemy that enters the field should also be dragged unless its movement profile explicitly provides resistance" | §3.2.5 | Gunship and Dreadnought are dragged; Carrier and Fortress are not |
| R2 | "heavy enemies can partially resist the pull"; "actually dragged inward" | §6.7 | Same |
| R3 | "staying too close causes damage or hull stress" | §6.7 | Gunship only. The other three take nothing |
| R4 | "A heavy dreadnought partially resists it" (avoidance) | §18.6 | Resistance yes. Its avoidance (0.3) treats a 448 px hull as a point with 60 px of margin |
| R5 | "Do not make hazards universally bad for enemies" (tactical tools) | §18.6 | Nothing for the four |
| R6 | "carriers position escorts between themselves and turrets" | §18.6 | Nothing. No turret in the game targets a Carrier |
| R7 | "Enemies should also respect the jammer when appropriate" | §6.6 | The Corvette swaps to Dumb rockets. The rocket mounts of the four, and the torpedo, do not |
| R8 | Mines act on enemies by the same rule | §6.9 | A big hull sets a placed mine off but is out of its blast |
| R9 | EMP Pulse, Gravity Field | §11.4 | EMP works by hull centre. The slow works on the Gunship and Dreadnought only |
| R10 | "temporary obstacle around a destroyed capital ship" | §6.8 | None: `wreck_chance` 0 on all four |
| R11 | Sniper and boss turrets hold fire when blocked | §28 | Built, but the four ask from the hull's **centre**, not the gun |
| R12 | "Missile ship can still fire because its missiles can curve around obstacles" | §28 | It fires. The missiles do not curve: they hit the obstacle |
| R13 | Support ship needs line of sight | §28 | Repair asks. The shield does not |
| R14 | Art limited to capital wreck remnants, in the faction's readable style | §21–23, scope | Three wreck sprites exist, largest 110 px |
| R15 | One deterministic spec per interaction, run in both harnesses | §40 | Harnesses, specs and helpers exist |

`ENEMIES.md` describes the game before Phase 1 and adds no requirement here.

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `global/hazards/hazards.gd` | Registry; `accel_at`, `penalty_at`, `jammer_at`, `pulse_damage` | `pulse_damage` tests the ship's **centre** and emits on the **hull** hurtbox only |
| `global/hazards/hazard_info.gd` | One hazard; circle or segment; claims | Cover claims, `line_of_sight_blocker` |
| `global/enemy_ai/enemy_mover.gd` | Slow, avoidance, drift, corridor, facing | Samples hazards at the centre; `boost()` skips avoidance |
| `global/enemy_ai/enemy_brain.gd:362` | `can_see_player()` | Ray from `actor.global_position` |
| `global/enemy_ai/line_of_sight.gd` | `first_blocker()`, `clear()` | Opt-in blockers: group `asteroids` or `blocks_line_of_sight()` |
| `assault/scenes/enemies/base_enemy.gd:460` | `_maybe_leave_wreck()`, called from its own `_on_health_changed()` | The Fortress and Dreadnought override that method and never reach it |
| `assault/scenes/hazards/wreck/` | `Wreck`, `WreckScenes` | Body is one circle, largest r 40; caps 8 / 4; 40 s life, or 60 px/s drift in Assault |
| `assault/scenes/enemies/{carrier,heavy_gunship,space_fortress,dreadnought}/` | The four | `_tick_weapons()` in each brain; death paths; route actions |
| `assault/scenes/enemies/defense_turret/mounts/turret_mount.gd` | Every gun; `fires_past_cover()` | The host passes one `can_fire` for all guns |
| `.../mounts/rocket_battery_mount.gd`, `torpedo_tube_mount.gd` | Rockets, torpedo | `pick_kind()` never asks about a jammer |
| `assault/scenes/projectiles/enemy_rockets/enemy_rocket.gd` | `_steer()` | Aims at the intercept point, blind to obstacles |
| `assault/scenes/enemies/support_ship/support_ship_brain.gd:689–727` | `_line_clear()`, `_tick_shield()` | Only the repair pulse uses the line |
| `assault/scenes/enemies/carrier/carrier_hangars.gd` | Escort launches | Children live in `<carrier>Escorts`, one squad per payload |
| `assault/scenes/projectiles/enemy_beams/energy_hit_scan.gd` | Who a beam or ring hurts | `enemy_parts` is not a victim group |
| `assault/scenes/systems/routes/route_follower.gd` | Flies level ships | Writes position; no hazard, no sight check |

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `ShipConfig` hazard group (`hazard_avoidance`, `hazard_margin`, `hazard_resistance`, `wreck_chance`, `wreck_size`) | The mass and wreck profile. No new system needed for R1, R2 |
| `Wreck.spawn_into()`, `_enforce_cap()`, `retire()`, `_yield()` | Deferred spawn, alive cap, fade, not trapping the player |
| `WreckScenes.scene_for()` | Where capital sizes are added (append only) |
| `HazardInfo.try_claim()` | One ship per piece of cover |
| `SniperBrain._cover_candidates()`, `FighterBrain` COVER, `RamCorvetteBrain._well_station_for()` | Three working patterns for "use a hazard" |
| `FortressBrain.pick_station_point()` | A candidate loop that can take one more score term |
| `EnemyBrain.idle_host`, `BossReinforcements.children_of(bay_id)` | A child already knows its host; a host can list its children |
| `TurretMount.muzzle_position()` | The right start point for a sight ray |
| `EnemyBeam` with `blocked_by_cover` | Hull spokes and the side beam already stop at a wreck |
| `LowHealthSmoke`, `WreckSparks` | A damaged look with no new art |
| `ModularHull.modules()`, group `enemy_parts` | Reaching parts; the player's nova already targets them |
| `tests/helpers/enemy_ai_harness.gd`, `mode_specs.gd`, `dreadnought_fixture.gd` | Both harnesses, per-ship specs, spawning |

## What the four do today

| | Heavy Gunship | Carrier | Space Fortress | Dreadnought |
|---|---|---|---|---|
| Hull, px | 112 × 144 | 176 × 280 | ring, r 176 | 208 × 448 |
| `hazard_avoidance` / `margin` | 1.0 / 90 | 0.5 / 120 (0 while crossing) | 0.0 / 60 | 0.3 / 60 |
| `hazard_resistance` | 0.6 | **1.0** | **1.0** | 0.85 |
| Drift in the hub well at 90 / 150 / 250 px | 105 / 63 / 38 px/s | 0 | 0 | 39 / 24 / 14 px/s |
| Own top speed | 140 | 70 | slow repositioning | 120 |
| A 25-damage hazard pulse at the centre (**measured**) | 25 off the hull | nothing lost | nothing lost | nothing lost |
| 30-damage mine blast 20 px off the bow (**measured**) | not reached | not reached | not reached | not reached |
| EMP mine 60 px off the bow (**measured**) | 2.0 s | not reached | not reached | not reached |
| EMP share taken | all | all (its Assault crossing goes on) | 0.4 | 0.4 |
| Body layer / mask | layer 1 / mask 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Leaves a wreck | no | no | no | no |
| Death | at once | at once, escorts linger 1 s | 2.4 s sequence | 2.4 s sequence |
| Level 1 | flies a route | flies a route | free AI | not placed |

Drift is the terminal speed of `HazardDrift`: `pull × (1 − resistance) / 1.98`, with the well's own falloff.

**Why hazards do no harm to three of them.** Two separate reasons, and fixing one is not enough: their hull hurtbox refuses every hit, and
the distance is measured to the hull's centre. A mine blast has radius 48 px; the Dreadnought's bow is 224 px from its centre. Its placed-mine
trigger, by contrast, uses the hurtbox shape, so the ship **sets the mine off and is untouched**.

Physical contact already works: part hurtboxes have the 1024 bit in their mask, so asteroids and drifting wrecks do damage parts.

## Conventions that constrain this

- **A hazard never writes a ship's motion.** Bodies sample; `EnemyMover` is the only writer. A route ship is moved only by its follower.
- **Committed runs are `mover.boost()`**, which ignores avoidance. There is no other "ignore hazards" switch, by decision.
- **"Has this ship stopped" reads `mover.own_velocity()`**, never `actor.velocity`.
- **Runtime hazards** go through a deferred `spawn_into()` into group `hazard_container`; with no container, nothing spawns and no random
  number is drawn.
- **Wreck body = one circle**, so `HazardInfo.radius` is the body radius exactly. No ship hurtbox may be larger than its body, except the
  Razor Drone's.
- **Line of sight is cast on the physics step only**; a hand-ticked row counts it clear.
- **Ordnance that steers fires past cover**, by decision, on the four too.
- **Weapon damage by an enemy never reaches `enemy_parts`** (Phase 10), left open for this phase.
- **`emp_factor` 0.4** on both bosses is an owner choice and stays.
- **Squad messages are facts, never orders** (Phase 14). Escort screening must not add an order to `SquadComms`.
- **Phase 18:** once overloaded, the Carrier never leaves its leash circle. A new mount or random draw needs its own generator.
- **Difficulty:** HP, damage and speed never change with it. Hazard difficulty is Phase 20's.
- **State light language, `phase_snapshot()` keys and enum values are append-only.**
- Art follows `pixel-art-generation`; wrecks are never rimmed.

## Dependencies and blast radius

Tests that pin today's values and will need a deliberate edit:

| Test | Pins |
|---|---|
| `test_enemy_dual_mode.gd` `HAZARD_PROFILES` | Gunship 1.0 / 90 / 0.6, Carrier 0.5 / 120 / 1.0. The two bosses are not in the table |
| `test_carrier.gd:468`, `test_heavy_gunship.gd:286`, `test_space_fortress.gd:727`, `test_dreadnought.gd:196, 242` | Hazard fields and `wreck_chance` 0 |
| `test_carrier.gd` "crossing holds 90 px/s through everything" | A slow field must not change the crossing, ±1 px/s |
| `test_carrier_ram.gd` | The hull never leaves the leash circle: a pull now can move it |
| `test_wreck_spawning.gd`, `test_wreck.gd` | Sizes, caps, "no hurtbox larger than its body" |
| `test_hijack_pulse.gd` | An enemy body does not block sight |
| `test_missile_corvette.gd:1178` | The salvo is launched behind a wreck |
| `test_enemy_rockets.gd` | Dodge rows: a rocket must stay as dodgeable as it is |
| `test_support_ship.gd` | Shield behaviour with a ward |
| `test_boss_death_sequence.gd`, `test_layout_boss_tails.gd` | Timing of a boss's death in an ENEMIES_CLEARED section |
| `test_sector_hub_patrol.gd`, `test_assault_determinism.gd` | Hub clearances and seeds; route ships draw no random numbers |

Callers: `can_see_player()` has nine production callers (the four, Defense Turret, Fighter, Hacker, Laser Tender, Sniper);
`pulse_damage()` has three (`HazardField`, `EnemyMine`, `Wreck`); `EnergyHitScan.candidates()` has two (`EnemyBeam`, `EnergyRing`).
Making a rule change inside a shared function reaches every one of them.

## Risks, edge cases, testing requirements

- **The player often sits on the hull when it dies.** The bodies of three of the four are on layer 0, so the player flies over them. A
  solid wreck born there would trap or eject the player. The existing guards were sized for r 40.
- **Gate time.** GUT closed Phase 18 at 216.8 s; that phase's ceiling was 219 s and the project limit is 240 s. Room must be bought first.
- **A level Gunship or Carrier flies a route**, so no hazard, avoidance or sight rule in a brain applies to it. Only damage, EMP, wrecks and
  projectile rules do.
- **The hub's only well is more than 2,000 px from every heavy's anchor.** Pull rules would be invisible in shipped play without placing
  something, or without a Bomber's Gravity Field.
- Parts killed by a hazard in the same frame as the core; a pulse while a boss is dying; a pulse on a locked core; a part behind a bubble.
- A wreck born inside another wreck, inside a well, at the corridor edge, or with the alive cap full.
- The Dreadnought's ram, the Carrier's charge and the Gunship's boost through a wreck, a well and an asteroid.
- Asteroids block sight but are **not** in the hazard registry, so nothing that reads only `Hazards` sees them.

Testing: hand-ticked rows in both harnesses for profiles, drift and choices; real physics for sight, blasts and wreck bodies; one spec with
the same parameters in both modes; a control for each row (no hazard, no blocker).

## Open questions for the plan

Listed with recommendations at the end of [`2-research.md`](2-research.md).
