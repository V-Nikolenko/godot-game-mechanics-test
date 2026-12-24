# Bonus Drone — Rare medal target

**Role:** Fast, fragile, non-shooting flyby worth a big score chunk. Optional reward, not a real threat.
**Fantasy / threat:** A gold prize streaking across the screen — shoot it fast or it's gone. Missing it costs nothing; killing it pays out.

---

## Stats

| Property | Value |
|---|---|
| HP | 1 |
| Damage | 0 (`bonus_drone.tscn` authors no `ContactHitBox` node) |
| Speed | 1120 px/s, set by its spawn route (no config field) |
| Sprite | `assault/assets/sprites/enemies/bonus_drone.png`, 32×32 canvas, 32×26 drawn: a gold cargo capsule between two gold-tipped navy side pods, nose-up (scene turns it by π), no red, no gun, no tint or scale |
| Scene | `bonus_drone.tscn` |
| Config | `bonus_drone_config.tres` |

---

## Behaviour & Movement

- **Movement:** Fully delegated to a `RouteFollower` — no internal physics. `Level1Director._spawn_bonus_drone()` spawns it through `WaveManager.spawn_now()` on a two-point route at 1120 px/s whose `total_time` is exactly 4.0 s, with the follower's `overrun` off (freed at the route end even in view; Phase 15 t10).
- **Attack:** None. Does not shoot and deals no contact damage.
- **Death / scoring:** Dies to a single hit (1 HP). Awards `score_value` 500 but
  `counts_toward_wave_clear = false`, so missing it does NOT block wave-clear bonuses, and
  `counts_as_escape = false`, so missing it does NOT cost the `ScoreTracker` escape-combo penalty
  either — the only two ways a spawn can attach to score, both explicitly opted out.

---

## Config exports

| Export | Default | Meaning |
|---|---|---|
| `max_health` | `1` | One-shot kill. |
| `collision_damage` | `0` | No contact damage (and no contact HitBox is added). |
| `score_value` | `500` | Large bonus payout. |
| `counts_toward_wave_clear` | `false` | Excluded from wave-clear bonus accounting. |
| `counts_as_escape` | `false` | Excluded from `ScoreTracker`'s escape-combo penalty — missing it truly costs nothing. |

(Read the real defaults from `bonus_drone_config.gd` and `bonus_drone_config.tres`.)

---

## Spawn notes

- WaveBuilder method: `b.bonus_drone()` — see `docs/enemy-roster.md`.
- Normally spawned from `level_1_director.gd` via `_spawn_bonus_drone()`, not from wave lists. Standard offsets: `Vector2(-680, 60)` (left-to-right) or `Vector2(680, 60)` (right-to-left), each a 4.0 s route. Level 1's are `BONUS_DRONE` events in `level_1_layout.tscn`.

---

## Files

```
bonus_drone/
├── ENEMY.md            ← this file
├── bonus_drone.tscn
├── bonus_drone.gd
└── bonus_drone_config.gd / .tres
```

---

## Open Space variant

The Bonus Drone stays the route-driven Assault score medal and is untouched by Phase 13. Its Open Space reuse is a separate entity, the brain-driven **Salvage / Emergency Cache Drone** with its own sprite: see [`../salvage_drone/ENEMY.md`](../salvage_drone/ENEMY.md).

---

## Design checklist (IDEAS §43)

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
| 10 | Does killing it change the encounter? | No: it pays `score_value` 500; missing it costs no combo (`test_score_tracker_escape_penalty.gd`). |
| 11 | Works in Open Space without camera coordinates? | It lives and dies there (`test_mode_compatibility.gd`), but nothing spawns it in Open Space. |
| 12 | Same behaviour in Assault, constrained and on a route? | It has no brain: Assault flies it on a route (`test_route_spawning.gd` covers routes), with no cues. |
| 13 | Does its sprite communicate its state? | No states to show (`bonus_drone.tscn` has no `StateLight`). |
| 14 | Armour, shields, weak points? | None: `max_health` 1. |
| 15 | Works alone? | Yes: it is a target, not a threat (`score_value` 500). |
| 16 | Better combined with? | A busy wave, where aiming at it costs attention (spawned by `_spawn_bonus_drone()` outside the wave registry). |
| 17 | Deterministic tests? | `test_base_enemy.gd`, `test_score_tracker_escape_penalty.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** no telegraph, no retreat and no effect on the encounter (accepted: it is an optional score target); no Open Space spawner (accepted: the Salvage Drone is the Open Space reward).
