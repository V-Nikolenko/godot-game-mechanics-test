# Bonus Drone — rare medal target

**Status:** Implemented

The Bonus Drone is a fast, fragile, unarmed gold drone that streaks across the screen once in a while; it is an optional reward, not a threat. Shoot it before it is gone: killing it pays out, and missing it costs nothing.

**Concepts:** [scoring](../../../../docs/game/systems/scoring.md#base-points) · [enemy routes](../../../../docs/game/systems/enemy_routes.md) · [health and armour](../../../../docs/game/systems/health_and_armour.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md)

## Design

### Behaviour

It flies straight across the screen on a drawn path, from one side to the other, in a little over a second, and is removed at the end of the path even if it is still in view. It never shoots, never hurts you by touch, and has no reaction to you at all. A single hit destroys it.

It is outside the counting that other ships take part in: it does not hold up the bonus for clearing a wave, and missing it does not break your combo. See [scoring](../../../../docs/game/systems/scoring.md#bonus-drones) for what it is worth and how it is counted.

### Telegraphs

None. It never attacks, and it has no state light; its gold art is the only cue that it is a prize and not a threat.

### Counterplay

Shoot it fast. It is worth aiming at only when your attention is free: a busy wave makes it costly.

### Assault and Open Space

- **Assault:** the director spawns it at set moments of Level 1; it is not part of any wave list.
- **Open Space:** nothing spawns it. The Open Space reward of the same kind is the [Salvage Drone](../salvage_drone/ENEMY.md), a separate ship with its own sprite and a brain.

### Difficulty

The level changes nothing about it. The shared rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

## Design checklist

**Combat verb:** Can you hit it before it is gone?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A gold cargo capsule between two gold-tipped navy pods, drawn 32 × 26 (class 24–36 px, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | N/A: it never engages. Any range a shot reaches (no `ContactHitBox`). |
| 3 | Movement signature? | A straight 1120 px/s pass of exactly 4.0 s on a two-point route (`Level1Director._spawn_bonus_drone()`). |
| 4 | How does it attack? | It never does: no `ContactHitBox`, `collision_damage` 0 (`test_the_bonus_drone_resolves_a_profile_without_a_contact_hitbox` in `test_base_enemy.gd`). |
| 5 | Player approaches from behind? | No difference (no brain: `bonus_drone.tscn`). |
| 6 | Player boosts away? | No difference: it follows its route (`RouteFollower`). |
| 7 | Fights off-screen? | N/A: it has no attack; it is freed when its route ends (`test_route_spawning.gd`). |
| 8 | Retreat or reposition? | None: it only leaves (`overrun` false). |
| 9 | Distinct telegraph? | N/A: it never attacks. Its gold art is the only cue (`test_the_bonus_drone_is_gold_by_its_art_and_is_drawn_as_authored` in `test_base_enemy.gd`). |
| 10 | Does killing it change the encounter? | No: it pays its `score_value`; missing it costs no combo (`test_score_tracker_escape_penalty.gd`). |
| 11 | Works in Open Space without camera coordinates? | It lives and dies there (`test_mode_compatibility.gd`), but nothing spawns it in Open Space. |
| 12 | Same behaviour in Assault, constrained and on a route? | It has no brain: Assault flies it on a route (`test_route_spawning.gd` covers routes), with no cues. |
| 13 | Does its sprite communicate its state? | No states to show (`bonus_drone.tscn` has no `StateLight`). |
| 14 | Armour, shields, weak points? | None: `max_health` 1. |
| 15 | Works alone? | Yes: it is a target, not a threat (`score_value` 500). |
| 16 | Better combined with? | A busy wave, where aiming at it costs attention (spawned by `_spawn_bonus_drone()` outside the wave registry). |
| 17 | Deterministic tests? | `test_base_enemy.gd`, `test_score_tracker_escape_penalty.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** no telegraph, no retreat and no effect on the encounter (accepted: it is an optional score target); no Open Space spawner (accepted: the Salvage Drone is the Open Space reward).

## Stats

Every value is read from `bonus_drone_config.tres` (field named in Setting) unless another file is named. Speeds in px/s, times in s.

| Property | Value | Setting |
|---|---|---|
| Hull health | 1: one hit kills | `max_health` |
| Contact damage | 0; the scene authors no `ContactHitBox` node | `collision_damage`; `bonus_drone.tscn` |
| Counts toward wave clear | no | `counts_toward_wave_clear` |
| Counts as an escape | no: missing it costs no combo | `counts_as_escape` |
| Route speed | 1120, set by its spawn route, no config field | `_BONUS_DRONE_SPEED` in `level_1_director.gd` |
| Route length | exactly 4.0 on a two-point route, `overrun` off (freed at the route end even in view) | `_BONUS_DRONE_LIFE` in `level_1_director.gd`; `"overrun": false` |
| Route offsets | (−680, 60) left to right, or (680, 60) right to left | `level_1_director.gd` |
| Body | one circle, r 12, shared by the body and the hurtbox; no contact box | `bonus_drone.tscn` → `CircleShape2D_bd` |
| Sprite | `bonus_drone.png`, 32 × 32 canvas, 32 × 26 drawn: a gold cargo capsule between two gold-tipped navy side pods, nose-up (the scene turns it by π), no red, no gun, no tint or scale | `bonus_drone.tscn` → `Sprite2D` |

Points are on [scoring](../../../../docs/game/systems/scoring.md#base-points).

## Implementation

### Scene

`bonus_drone.tscn` with `bonus_drone.gd` (`BonusDrone`) at the root, configured by the flat `BonusDroneConfig` in `bonus_drone_config.tres`. Children: `Sprite2D`, the root `HurtBox` and `Health`, and a hit-flash `AnimationPlayer`. No brain, no mover, no `StateLight`, no `ContactHitBox` (the contact-damage gate lists it as the `no_hitbox` exception). Group `enemies`.

- **Movement:** fully delegated to a `RouteFollower`; no internal physics. `Level1Director._spawn_bonus_drone()` spawns it through `WaveManager.spawn_now()` on a two-point route whose `total_time` is exactly 4.0 s.
- **Death:** `BaseEnemy` emits `died`. Its two score flags, `counts_toward_wave_clear` and `counts_as_escape`, are the only two ways a spawn can attach to the score, both opted out. The rule is on [scoring](../../../../docs/game/systems/scoring.md#bonus-drones).
- **EMP:** it answers an EMP while it flies a route; one with no route is frozen (`PROCESS_MODE_DISABLED`) by the EMP Blast ([jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md)).

### Route actions

None: it flies its route without cues, and the brain it does not have is never suspended ([enemy routes](../../../../docs/game/systems/enemy_routes.md)).

### Spawning

WaveBuilder method `b.bonus_drone()`, see [enemy roster](../../../../docs/enemy-roster.md). Normally it is spawned from `level_1_director.gd` via `_spawn_bonus_drone()`, not from wave lists, at the standard offsets above, each a 4.0 s route. Level 1's are `BONUS_DRONE` events in `level_1_layout.tscn`; how many there are, and when, is on [scoring](../../../../docs/game/systems/scoring.md#bonus-drones) and [assault levels](../../../../docs/architecture/modules/assault_levels.md).

### Tests

`test_base_enemy.gd` (the missing contact box, the gold art), `test_score_tracker_escape_penalty.gd` (missing it costs no combo), `test_mode_compatibility.gd`, `test_route_spawning.gd` (routes).

### Files

```text
bonus_drone/
├── ENEMY.md
├── bonus_drone.tscn / .gd         BonusDrone
└── bonus_drone_config.gd / .tres  BonusDroneConfig
```
