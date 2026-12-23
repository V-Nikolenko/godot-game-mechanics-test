# Bonus Drone — Rare medal target

**Role:** Fast, fragile, non-shooting flyby worth a big score chunk. Optional reward, not a real threat.
**Fantasy / threat:** A gold-tinted prize streaking across the screen — shoot it fast or it's gone. Missing it costs nothing; killing it pays out.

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
- Normally spawned from `level_director.gd` via `_spawn_bonus_drone()`, not from wave lists. Standard offsets: `Vector2(-680, 60)` (left-to-right) or `Vector2(680, 60)` (right-to-left), with `free_after(4.0)`.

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
