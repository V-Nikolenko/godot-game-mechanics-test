# Wrecks, derelict structures and drifting debris — cover and collision hazards

**Role / threat:** A dead hull or a derelict structure is **cover for both sides**. It is solid for every ship, opaque to
sight lines, and stops shots from the player and from enemies. It is harmless while it sits still and hurts when it
drifts into a ship. Drifting debris is the opposite: no cover at all, but it hurts on touch.

The rules of play (what each kind of cover blocks, who uses cover, the crush) are on
[Wrecks and cover](../../../../docs/game/systems/wrecks_and_cover.md). This file holds the values, the scenes and the traps.

## Scenes

| Scene | Body (circle) | HP | Open Space life | Art (`assault/assets/sprites/wrecks/`) |
|---|---|---|---|---|
| `wreck_small.tscn` | r 13 | 200 | 40 s | `wreck_small.png` (~40 px) |
| `wreck_medium.tscn` | r 25 | 200 | 40 s | `wreck_medium.png` (~72 px) |
| `wreck_large.tscn` | r 40 | 200 | 40 s | `wreck_large.png` (~110 px) |
| `structure_satellite.tscn` | r 28 | 800 | permanent | `structure_satellite.png` (~96 px) |
| `structure_cargo_platform.tscn` | r 55 | 800 | permanent | `structure_cargo_platform.png` (~128 px) |
| `structure_station_module.tscn` | r 45 | 800 | permanent | `structure_station_module.png` (~128 px) |
| `debris_drift.tscn` | contact r 12, no body | — | 30 s | `environment/debris_1..6.png` at 0.5 scale |
| `ram_fragment.tscn` | contact r 10, no body | — | 3 s | the broken Ram plate's own sprite; 200 px/s outward, decel 120, spin 6, contact 12, `source` = the Ram |
| `capital/heavy_gunship.tscn` | r 50 | 500 | 45 s | `capital/heavy_gunship.png` |
| `capital/carrier_bow.tscn`, `carrier_stern.tscn` | r 65 | 500 | 45 s | `capital/carrier_*.png` |
| `capital/dreadnought_bow.tscn`, `_mid`, `_stern` | r 60 | 500 | 45 s | `capital/dreadnought_*.png` |
| `capital/fortress_a.tscn`, `_b`, `_c` | r 65 | 500 | 45 s | `capital/fortress_*.png` |

All six wreck and structure scenes and the nine capital pieces run on `wreck.gd` (`Wreck`). The debris scenes run on `debris_fragment.gd`
(`DebrisFragment`). `WreckScenes.scene_for(size, explosive)` (`wreck_scenes.gd`) maps `WreckScenes.Size` to the three
wreck scenes, and returns `wreck_explosive.tscn` for any size when `explosive` is true. Spawning on death is under
*Wrecks left by a death*, below.

## `Wreck` — behaviour

- **Solid body.** It is a `CharacterBody2D` on layer 1 (`ENVIRONMENT`) with mask 0, in group `wrecks`. Every ship body
  stops on it.
- **Blocks sight lines.** `blocks_line_of_sight()` returns `blocks_los` (true), so `LineOfSight.clear()` stops at it.
  Its `HazardInfo` sets `line_of_sight_blocker` true as well.
- **Shots from both sides stop on it:**
  - The `HurtBox` (layer 512, mask 96) uses the body's own shape. It takes player bullets, player rockets and enemy
    rockets (impact mask 640 includes 512) into `Health`.
  - Enemy rounds stop on the `ContactHitBox` (1024). `EnemyBullet`'s HitBox masks `128 | 1024`, and a 1024 area ends
    a round only when its owner answers `stops_enemy_rounds() == true`. A wreck does; an asteroid does not, so rounds
    still pass asteroids.
  - **The player's Sniper Shot stops on it too and deals its full damage.** `Bullet`'s piercing branch ends on a parent
    answering `stops_piercing() == true` without zeroing the damage.
- **The player's beam:** the mining laser stops at the wreck without hurting it: it stops at the first layer-1 body that does not answer `is_laser_blocking()` with false, and damages only groups `enemies` and `asteroids` (the rule: [projectiles](../../../../docs/game/systems/projectiles.md#the-mining-laser)).
  So **a wreck blocks the beam and cannot be cut by it.** This is intended, because it is cover. Use guns or rockets to
  destroy one.
- **Contact: only a moving wreck hurts.** The `ContactHitBox` (layer 1024, damage 10, `CONTACT`) shares the body's
  shape and transform. No ship's hurtbox is larger than its body (gated in `test_wreck.gd`), so a ship that flies into
  a still wreck comes to rest touching it and never reaches the box. The one exception is the Razor Drone, whose
  radius-18 hurtbox reaches 5.5 px past its body: flown into a still wreck it takes the contact damage once. A drifting wreck that runs into a ship overlaps it
  for one physics step, and that step hurts the ship.
- **Arming:** the contact box is born unmonitorable, with its shape disabled. It arms `contact_arm_delay` (0.6 s) after
  entering the tree, so a wreck born where a ship died against the player does not hurt the player at once. Arming
  also switches the shape on: Godot never reports an overlap for an area pair it built while the box was
  unmonitorable, and a freshly enabled shape gets fresh pairs.
- **Yield (the clamp-edge rule).** A drifting wreck never keeps pushing into a ship body (groups `player` and
  `enemies`). Once the ship's hurtbox has registered the hit, or the wreck is `YIELD_DEPTH` (1.5 px) deep along its
  drift, it backs off and holds. It resumes when its next step is clear. This exists because the Assault player
  at the bottom clamp edge is never depenetrated by anything. Without the yield, a wreck would sit on that player for
  the whole crossing.
  - Ships the wreck overlapped on its first tick (a wreck born on a ship) are ignored until they separate.
  - The depth cap is measured along the drift. A near-sideways brush (more than ~79° off the drift) can therefore stop
    the wreck before it hurts.
  - A medium wreck born on the idle Assault player drifts clear of it in about 1.3 s; a large one takes about 1.8 s.
- **Hazard, not enemy.** It registers with `Hazards`, with `kind = &"wreck"`, `radius` = body radius,
  `avoid_weight` 0.6, `velocity` = the drift it applied, and no forces. `try_claim` / `release` / `is_claimed_by`
  delegate to its `HazardInfo`, which gives one cover user at a time (the Sniper, a Fighter, and a nearly dead Heavy Gunship
  behind its emergency boost). It is never in `enemies`, never
  scored, never a homing target and never in the enemy container.

## Lifetime (one owner)

- **Open Space:** it drifts at `drift_velocity` (default zero). At `lifetime − lifetime_fade` (38 s) it calls
  `retire(2.0)`, so it is gone at 40 s. `lifetime` 0 means permanent; every structure uses that. The
  `ProjectileLifetime` is inert here (`max_time` 0): Open Space has no world rect, and its 30 s cap must not cut the
  40 s life.
- **Assault** (`EnemyWorld.arena()` is non-null when the wreck enters the tree): velocity is
  `(drift_velocity.x, assault_drift)`. A wreck always drifts down at 60 px/s, whatever y velocity it inherited.
  `ProjectileLifetime` (world rect plus a 30 s cap) emits `expired`, which calls `retire()`. So a wreck placed outside
  the Assault world rect retires itself at once: a test row must place it inside.
  - **The mode is read once, in `_enter_tree()`.** In an Assault scene a wreck must enter the tree after the
    `ArenaCamera`.
- **`retire(fade := 0.5)`** takes the wreck out of play without it vanishing on screen. It unregisters at once and
  drops any claim. It sets the body's and both areas' layers to 0, and switches monitoring off (deferred). It then fades
  `modulate.a` to 0 and calls `queue_free()`. A retiring wreck takes no damage and never emits `destroyed`. The
  alive cap uses it too (`Wreck._enforce_cap()`, Assault 4 / Open Space 8, oldest first).
- **HP 0:** `ExplosionEffect`, `destroyed(world_position)`, then `queue_free()`. An explosive wreck detonates instead (below).
- **Runtime spawns** use `spawn_into(container, at, rot)`. It is deferred, and the wreck frees itself if the container
  is gone. It sets `spawned = true`, so the cap counts only runtime wrecks and never retires a placed structure.

- **A capital hull crushes it.** `crush()` is its normal death whatever its HP (an explosive one detonates);
  a ghost, a retiring or a dead wreck ignores it. The `HullCrusher` (`global/components/hull_crusher.gd`) on the Heavy
  Gunship, Carrier, Space Fortress and Dreadnought calls it for every wreck whose body circle touches the hull hurtbox:
  always for a runtime wreck (`spawned`, another capital ship's pieces included), for a placed structure only while the
  host answers `is_ramming()` (Gunship boost, Carrier / Dreadnought ram charge; the Fortress never). Nothing while the
  host is dying or route-driven. Smaller ships carry no crusher. Rows in `tests/integration/test_heavy_hazards.gd`.

## Wrecks left by a death

`BaseEnemy._maybe_leave_wreck()` runs beside the explosion when a ship dies.

- **It needs three things:** a brain (a ship without one leaves none), a `HazardContainer` (group `hazard_container`; in
  `level_1.tscn` and `sector_hub.tscn`) and a positive `wreck_chance` in the ship's `ShipConfig` (export group Hazards).
  `wreck_size` is 0 small, 1 medium, 2 large. With no container or a chance of 0 **nothing is drawn** from the random numbers.
- **The roll** uses the **brain's seeded rng**, so a seeded fight repeats. The chances and sizes per ship are in the
  roster's [table](../../../../docs/enemy-roster.md#hazard-profile-and-wrecks), not here.
- **The explosive roll** is a second draw from the same rng, made only after a successful wreck roll and only when
  `explosive_wreck_chance` is above 0 (Bomber and Missile Corvette 0.5, all others 0).
- **The wreck inherits 25 %** of the ship's velocity (`WRECK_INHERIT`) and is attached with the deferred `spawn_into()`, because a
  real kill runs inside a bullet's `area_entered` flush.
- **Alive cap:** Assault 4, Open Space 8, enforced in `Wreck._ready()` as each runtime wreck enters its container
  (`Wreck._enforce_cap()`; the oldest by a static sequence number is `retire()`d), so two deaths in one frame cannot slip
  past it. A wreck never enters the enemy container, so `ENEMIES_CLEARED` is unaffected.
- Tests: `tests/integration/test_wreck_spawning.gd`.

## Capital ship pieces and the ghost

The broken hull of a dead capital ship is one to three pieces, **each an ordinary `Wreck`**, so cover, avoidance, sight and drift
rules all hold.

**Who leaves them.** `ShipConfig.capital_wreck` names the kind, `wreck_chance` the chance: `BaseEnemy._maybe_leave_wreck()`
makes its usual single roll on the brain's rng (needs a `HazardContainer`, else nothing is drawn) and calls `spawn_capital()` instead
of leaving one plain wreck, with 25 % of the ship's velocity and no explosive roll. It rolls **at most once** (`Health` re-emits on a
second hit in the same frame).

| ship | `capital_wreck` | chance | when |
|---|---|---|---|
| Heavy Gunship | `&"heavy_gunship"` | 0.5 | at death |
| Carrier | `&"carrier"` | 0.75 | at death |
| Space Fortress | `&"space_fortress"` | 1.0 | `_finish_death()`, at the end of the 2.4 s sequence, on the hull as its spin left it |
| Dreadnought | `&"dreadnought"` | 1.0 | `_finish_death()`, at the end of the sequence |

A boss freed without dying leaves nothing. Destroyed parts on a living hull stay as they are and block nothing. The pieces sit in the
`HazardContainer`, so they never hold an `ENEMIES_CLEARED` section open. In Assault they fall at 60 px/s, so a fighter that stays
where the hull was is run into by the piece behind it, as by any falling wreck.

- **`WreckScenes.capital_pieces(kind)`** gives `{scene, offset, drift}` per piece; offsets are in the ship's frame (nose = +y),
  drift is 8 px/s outward along the offset.

  | kind | pieces and offsets | smallest gap |
  |---|---|---|
  | `&"heavy_gunship"` | one at (0, 0) | – |
  | `&"carrier"` | bow (0, 100), stern (0, -100) | 70 px |
  | `&"dreadnought"` | bow (0, 190), mid (0, 0), stern (0, -190) | 70 px |
  | `&"space_fortress"` | 130 px out: a at 330°, b at 90°, c at 210° | 95 px |

  Every gap is wider than the 64 px player.
- **`WreckScenes.spawn_capital(kind, container, at, rot, velocity) -> Array[Wreck]`** lays them on the turned hull, gives each
  `velocity` plus its outward drift and one new `piece_group`, and attaches them with `spawn_into()`. In Assault only the
  sideways part of the drift applies and every piece falls at 60 px/s.
- **Art:** `assault/assets/sprites/wrecks/capital/`. Each canvas is the diameter of the piece's collision circle, so **the picture
  is the collision** ([art README](../../../assets/sprites/wrecks/README.md)). Gate `tests/integration/test_capital_wreck_sprites.gd`.
- **`solid_once_clear`** (export, default false; true on the nine). Such a wreck is born a **ghost**: body layer 0, hurtbox shape
  disabled, contact box off, `blocks_line_of_sight()` / `stops_enemy_rounds()` / `stops_piercing()` false, alpha 0.55, no damage
  taken, no yield. It still drifts, ages and registers as a hazard, so ships steer round it, but `line_of_sight_blocker` is false,
  so nothing claims it as cover. Each physics tick it looks for a ship body (`player` / `enemies`) within 8 px of its own
  (`CLEAR_MARGIN`); with none it turns **solid for good**, and `contact_arm_delay` counts from that moment. `is_solid()` answers.
- **The alive cap counts a ship as one.** Wrecks of one `piece_group` are one entry, as old as the oldest piece, and retire
  together. `piece_group` 0 is a wreck of its own.

## The explosive wreck

`wreck_explosive.tscn` is a `Wreck` with `explosive = true` (r 25, HP 20, a `StateLight` held at CHARGING, a `Glow`
overlay). Bombers and Missile Corvettes leave one in half of their wrecks (`ShipConfig.explosive_wreck_chance` 0.5),
for every wreck size. It is still cover until it goes off.

- **Goes off** when its HP reaches 0 (any shot), or **1.0 s after** a ship's hurtbox first overlaps its armed contact
  box (the light blinks CHARGING / COMMIT and the glow animates while the fuse burns). A stationary explosive wreck
  that a ship only bumps never fuses: the hurtbox does not reach the box (see Contact above). A retiring wreck never
  fuses.
- **`_detonate()`** is idempotent (`_detonated`) and does, in order: the explosion effect; the blast
  `Hazards.pulse_damage(tree, position, 110, 25)`, which hurts the player and every enemy whose **centre** is within
  110 px (**both sides**: environmental blasts hurt everyone), is deflected by a plated Ram, is not absorbed by an
  `EnemyShield` and does not touch asteroids or other wrecks (no chain); a `ReactorField` through the deferred
  `spawn_into` (none without a `hazard_container`); the `detonated(world_position)` signal; `queue_free()`.
  No blast area is created, so it is safe inside a physics callback.

## `DebrisFragment` — behaviour

- An `Area2D` with no body, so it is **not cover**. Ships fly into it, and sight lines and shots pass it. Its
  `ContactHitBox` (1024, damage 8) hurts any ship whose hurtbox it touches, **whatever its own speed**: no body stops
  the ship first.
- It moves itself: `speed` falls by `deceleration`·dt, it travels along `direction` (never along its rotation), and its
  sprite turns at `spin`. `configure(rng)` picks the texture, a speed in `[speed_min, speed_max]` (20–40 px/s) and a
  direction from the caller's seeded rng.
- An optional `source` plus `source_clear_radius` keeps the contact box disarmed until the fragment's centre is farther
  than that from a still-valid source. A freed source arms it at once. The Ram plate's fragment uses this.
- Hazard `kind = &"debris"`, `avoid_weight` 0.4, no LOS blocking. `lifetime` (30 s; 0 = permanent) drives
  `ProjectileLifetime`, which also ends it on leaving the Assault world rect, via `expired → queue_free`.

## Files

```
wreck/
├── HAZARD.md                       ← this file
├── wreck.gd                        ← Wreck: cover, contact, yield, lifetime, retire, spawn_into
├── wreck_small.tscn / wreck_medium.tscn / wreck_large.tscn
├── wreck_explosive.tscn            ← explosive wreck (one scene for every size)
├── structure_satellite.tscn / structure_cargo_platform.tscn / structure_station_module.tscn
├── capital/*.tscn                  ← the nine capital ship pieces (`solid_once_clear`)
├── debris_fragment.gd              ← DebrisFragment
├── debris_drift.tscn
└── wreck_scenes.gd                 ← WreckScenes.scene_for(), capital_pieces(), spawn_capital()
```

Tests: `tests/integration/test_wreck.gd`, which uses real physics on the 16× clock for the collision rows (and holds the ghost
rows); `test_wreck_spawning.gd` holds the `spawn_capital()`, group-cap and four-ships-leave-their-hulls rows. The six scenes and the nine pieces are also in
the rosters of `test_enemy_hurtbox_geometry.gd` and `test_contact_hitbox_geometry.gd`.
`test_entity_sprite_transparency.gd` sweeps `assault/scenes/hazards/` itself.

Before a test row places a wreck, read the two wreck traps in [tests/README.md](../../../../tests/README.md) →
*Traps the boss tests had to work around* (a heavy hull crushes it; it drifts unless stopped after `add_child()`).
