# Race track pieces

The boost pad and the lethal hazards (wall, asteroid, laser), placed as children of
`Track/RaceTrack` (negative Y) so they scroll with the world. The rules of the race, such as
what a lethal hazard does to a ship, what a pad gives and how a laser is crossed, are on
[the race page](../../../../docs/game/systems/race.md); this file holds the pieces. How the
code works: [assault.md → Race sub-mode](../../../../docs/architecture/modules/assault.md#race-sub-mode).

---

## The hazard contract

Every lethal hazard joins group **`race_hazards`** and implements (duck-typed):

| Method | Meaning |
|---|---|
| `danger_rect() -> Rect2` | World-space lethal rectangle. |
| `is_lethal_now() -> bool` | Whether contact kills right now (walls/asteroids: true until destroyed; lasers: only while the beam is active). |

Lasers add timing accessors the AI uses: `is_safe_to_cross()` (true only in the dark gap),
`is_full_width()` (a horizontal across-lane timing gate vs a vertical lateral band).

`core/hazard_system.gd` (`HazardSystem`, one per race level) polls every ship in
`["player","racers"]` against every lethal hazard each `_physics_process`. On overlap
(`danger_rect().grow(6)` contains the ship): **player →** `RaceDirector.fail_race()`
(the level restarts after a delay); **AI →** `RaceShip.apply_lethal_hazard()` (explode +
`queue_free`, unregistered from standings). The kill **bypasses shields**. The same hazards
feed `sensors.race_hazard_ahead()` / `sensors.safe_x()`, which drive the pre-FSM dodge reflex
in `race_ship.gd`. What this means in play:
[the race page](../../../../docs/game/systems/race.md#what-destroys-a-ship-at-once).

---

## RaceWall — breakable partial wall

**Role:** Lethal bar that blocks part of the lane; weave around it, or shoot a rocket to
clear it.
**Threat:** Instant kill on contact. Narrower than the lane, so a gap always exists —
deadly only if you fly into it (or get lunged into it by a boost pad: a
[trapped pad](../../../../docs/game/systems/race.md#trapped-pads)).

| Property | Value |
|---|---|
| HP | 60 (rockets only) |
| Damage | lethal one-shot (via `HazardSystem`) |
| Footprint | `wall_size` = 256 × 65 px (partial; lane is ~1024 wide) |
| Sprite | `assault/assets/sprites/racers/race_track/walls/wall_1.png` (256×65) |
| Scene / script | `race_wall.tscn` / `race_wall.gd` (`class_name RaceWall`, `Node2D`) |

- **Break:** `HurtBox` (Area2D, layer 512 / mask 32, `accepted_damage_types = [ROCKET=1]`) →
  `Health.decrease` → at 0 HP: explosion, leaves `race_hazards`, frees after 0.7 s. Player
  **missiles** (warhead/homing, `damage_type 1`) break it; bullets (`damage_type 0`) do not.
- **No physics body** — ships pass through visually and die via the central poll (no bounce).

### Exports

| Export | Default | Meaning |
|---|---|---|
| `wall_size` | `Vector2(256, 65)` | Lethal/visual footprint; keep narrower than the lane. |
| `health_amount` | `60` | Rocket damage to break (≈1–2 warheads). |

---

## RaceAsteroid — static track asteroid

**Role:** Point hazard dropped on the track; dodge it or rocket it.
**Threat:** Instant kill on contact; small footprint, easy to thread but punishing to clip.

| Property | Value |
|---|---|
| HP | 100 (`AsteroidBase` default; rockets only) |
| Damage | lethal one-shot (via `HazardSystem`) |
| Footprint | `danger_size` = 56 × 56 px |
| Sprite | `assault/assets/sprites/environment/big_asteroid_tileset.png` (random 64×64 tile) |
| Scene / script | `race_asteroid.tscn` / `race_asteroid.gd` (`class_name RaceAsteroid extends AsteroidBase`) |

- Extends `AsteroidBase` for visuals + rocket-break (same `HurtBox` 512/32, ROCKET-only).
- **Static on track:** `set_physics_process(false)` (no drift/path movement) and the root
  `CharacterBody2D` is `collision_layer = 0` (no physical bounce); the per-asteroid
  `ContactHitBox` is disabled (lethal contact is handled centrally, shield-bypassing).
- `is_lethal_now()` = `not was_killed`.

### Exports

| Export | Default | Meaning |
|---|---|---|
| `danger_size` | `Vector2(56, 56)` | Lethal footprint (≈ the visible asteroid). |

(Inherited `AsteroidBase` exports — `health_amount`, `contact_damage`, `tileset_texture`,
etc. — still apply; `one_shot_speed_threshold` is unused here since contact is central.)

---

## RaceLaser — pulsing laser (timing gate / lateral band)

**Role:** A telegraphed beam that periodically becomes lethal. Read the warning and either
boost through before it fires or wait it out, then cross.
**Threat:** Indestructible. No gaps — you cannot dodge a horizontal beam laterally; you
**time** it. The stages and the safe gap are on
[the race page](../../../../docs/game/systems/race.md#lasers).

| Property | Value |
|---|---|
| Scene | `race_laser.tscn` — an **inherited scene of** `assault/scenes/hazards/laser_ray/laser_ray.tscn` (reuses its `giant_lasser` textures + animation) |
| Script | `laser_ray.gd` (`class_name LaserRay`), shared with the assault laser |
| Damage | lethal one-shot while active (via `HazardSystem`) |
| Cycle | WARN (telegraph) → ACTIVE (lethal) → OFF (dark, safe), repeating |

- **Race mode** is enabled by exports on `laser_ray.gd` (default off → assault behaviour
  unchanged): `race_hazard = true` (join `race_hazards`, expose the contract, leave the
  built-in HurtBox `HitZone` disabled so `HazardSystem` does the shield-bypass kill) and
  `loop = true` (re-fire after `off_duration` instead of dissolving once).
- **Orientation** is set by the node's `rotation` (the laser aims its beam): ≈±90° =
  **horizontal** full-width timing gate (`is_full_width()` true); ≈0° = **vertical** lateral
  band, dodged via the normal `safe_x` reflex. `segment_count` × 128 px sets beam length.

### Key exports

| Export | Default (race) | Meaning |
|---|---|---|
| `warn_duration` | `1.1` | Telegraph seconds before the beam becomes lethal. |
| `active_duration` | `1.2` | Seconds the beam is lethal. |
| `off_duration` | `1.8` | Dark/safe seconds between pulses (the only cross window). |
| `segment_count` | `8` | Beam length in 128 px tiles. |

---

## DashPanel — boost pad

**Role:** A strip between two side frames. Crossing its middle raises the ship's top speed
and leaps it forward; clipping a frame hurts. What a pad gives and how the speed economy
works is on [the race page](../../../../docs/game/systems/race.md#boost-pads).
**Threat:** The two frames (15 hull, a sideways push), not the strip. A pad with a wall or
rock placed ahead of it is a [trapped pad](../../../../docs/game/systems/race.md#trapped-pads).

| Property | Value |
|---|---|
| Scene / script | `dash_panel.tscn` / `dash_panel.gd` (`class_name DashPanel`, `Node2D`) |
| Group | `dash_panels` |
| Nodes it reads | `PadBoostCollision` (the strip, scaled 2.88 × 1), `WallL/FrameCollisionL`, `WallR/FrameCollisionR`, `PadArrows` (animations `idle_active` / `use`) |
| Signals | `body_boosted(ship, participant)`, `body_wall_hit(ship, participant, push_dir, damage, pushback)` |

- **Detection is a geometric poll**, not physics areas: each tick the pad tests every ship in
  `player` and `racers` against its collision shapes. The effects are external:
  `RaceLevelConfig` connects both signals (`participant.cross_panel()` and
  `WallImpact.resolve()`).
- **A ship inside the strip is immune to the frames.** The frame test is widened by
  `WALL_MARGIN` (20 px), because the player is a physics body that stops one body radius
  outside the frame.
- **The pad serves one ship, then is off for everyone:** a boost sets `_disabled` to
  `disabled_duration`, and no ship boosts until it has run out (the arrows play `use`, then
  `idle_active` again).
- **A pad does not process while it is above the screen** (`global_position.y < -cull_margin`),
  for every ship, including a rival standing on it. A pad that has scrolled past the bottom is
  not removed: trailing racers still cross it.
- **Frame damage** goes through the ship's `HurtBox`, so a shield charge takes it first.
  `wall_pushback` is the sideways nudge of an AI ship; the player always gets the fixed
  knockback of `WallImpact`.

### Exports

| Export | Default | Meaning |
|---|---|---|
| `disabled_duration` | `2.0` | Seconds the pad is dead for every ship after one boost. |
| `retrigger_cooldown` | `1.2` | Seconds before the same ship can boost again. |
| `wall_damage` | `15` | Hull per frame hit. |
| `wall_pushback` | `60.0` | Sideways nudge of an AI ship per frame hit, px. |
| `wall_hit_cooldown` | `0.6` | Seconds before the same ship can clip this pad's frames again. |
| `cull_margin` | `160.0` | How far above the screen the pad stops working, px. |

**Keep `disabled_duration` longer than `retrigger_cooldown`.** The script comment gives the
reason: every ship's personal cooldown must have run out before the pad switches on again, or
one ship would be held back while another is not.

### Authoring a trap

A trapped pad is not a node: it is a wall or a rock placed within `RaceParticipant.panel_lunge`
(650) **ahead** of a pad, within 150 px of the pad's X. `sensors.panel_is_trapped()` finds it
and `sensors.nearest_panel_ahead()` skips it, so the rivals' pad-seekers refuse the pad. Lasers
do not count. `race_level_1.tscn` has one: `TrapPanel` with `TrapWall`.

---

## Files

```
race/track/
├── RACE_HAZARDS.md      ← this file
├── race_wall.gd / .tscn
├── race_asteroid.gd / .tscn
├── race_laser.tscn       (inherits assault hazards/laser_ray; race_hazard + loop)
├── dash_panel.gd / .tscn (boost pad + frame hits; "trapped" when a wall is placed ahead)
├── mine.gd, obstacle.gd, finish_line.gd  (obstacle.tscn is placed in no level)
core/
├── hazard_system.gd      (central lethal-contact poll)
└── sensors.gd            (race_hazard_ahead / safe_x / blocking_laser_ahead / panel_is_trapped)
```
