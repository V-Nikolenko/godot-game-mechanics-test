# Laser Emitter — a destructible laser fence post

**Role:** One of the two posts of a [laser fence](../../structures/laser_fence/STRUCTURE.md). It never moves or fires on its own; the fence draws its
beam between two of them. Shooting one drops the whole fence.
**Fantasy / threat:** A pylon with a red lens. The wall between two pylons is lethal, but each pylon is a cheap target: the answer to a fence is the
post, not the gap.

> **Build state (Phase 8, t10).** Built with `LaserFence`; art built in t15. The hub site (t18) places a fence (`hub_barrier.tscn`); level 1 (t19) places none. Plan: `docs/plans/cmug23ona0015m52w4t1m73bc/3-plan.md` §2.11.

---

## Stats

| Property | Value |
|---|---|
| HP | 140 (`laser_emitter_config.tres`; the `.tscn` Health node is overwritten in `_ready()`) |
| Damage | 0: `ContactProfile` NONE and **no `ContactHitBox`** (the power source / turret precedent) |
| Speed | none: no brain, no `EnemyMover`, no `AssaultDrift` of its own — the fence's `AssaultDrift` carries both posts in Assault |
| Body | one `CircleShape2D` r 18 shared by the body (layer 1) and the `HurtBox` (layer 512, mask 65) |
| Sprite | `laser_emitter.png` (40 px post with a red lens, `Sprite2D`); its state light is the `StateLight` |
| Scene / config | `laser_emitter.tscn` / `laser_emitter_config.tres` (flat `LaserEmitterConfig`, no extra fields) |
| Score | 40; **`counts_as_escape` false**, so a post that drifts off the bottom never breaks the combo |

---

## Behaviour

- **No behaviour of its own.** It has no brain. It joins group `enemies` in `_ready()`, refuses tows (no mover) and answers `is_laser_blocking()` false,
  so the player's mining beam treats it as a target.
- **`is_fence_post() -> true`.** A `ShieldGenerator` skips anything that answers it, and a fence is not a `BaseEnemy` member of its group anyway, so a
  post is **never shielded**, even inside a defended site: shooting a post stays the cheap counterplay.
- **Owned by its fence.** The fence adds both posts to its owner group (a turret group's, else its own `laser_fence_<id>`), so the fence's beam never
  hurts them, and drives the post's `StateLight` (CHARGING while the fence warns, ARMED while it burns, OFF otherwise or when dark).
- **Death.** `died` is emitted before the explosion, so the fence collapses its beam in the same call. The explosion particles spawn into the post's
  parent — the fence — which is why the fence lingers after its last post.

---

## Design checklist (IDEAS §43)

**Combat verb:** Do you shoot the post, or fly round the beam?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A 36 × 36 post with a red lens (`laser_emitter.png`, class 32–96 px, `test_sprite_readability.gd`), always one of a pair. |
| 2 | Preferred combat distance? | N/A: it never moves or fires on its own (`laser_emitter.tscn` has no mount). |
| 3 | Movement signature? | None: no brain, no mover. The fence's `AssaultDrift` carries it. |
| 4 | How does it attack? | The `LaserFence` draws a `twin_beam.tscn` beam between two posts (`test_the_fence_is_two_posts_and_a_twin_beam_with_fence_overrides`). |
| 5 | Player approaches from behind? | No rear: a post can be shot from any side (one circle `HurtBox`). |
| 6 | Player boosts away? | The fence is fixed; leaving it is safe (`drift_speed` 60 is its only motion). |
| 7 | Fights off-screen? | A fence keeps burning and hurting whether or not the camera sees it (`LaserFence.step()`). |
| 8 | Retreat or reposition? | None (no `EnemyMover`). |
| 9 | Distinct telegraph? | The beam's 0.9 s warning line with both lights yellow, red while it burns; a CYCLE fence repeats it every `off_seconds` 2.5 (`test_a_cycle_fence_flashes_off_telegraph_on`). |
| 10 | Does killing it change the encounter? | Yes: one dead post drops the fence for good (`test_killing_one_post_collapses_the_beam_within_one_tick_and_it_never_relights`). |
| 11 | Works in Open Space without camera coordinates? | Yes: the fence reads the posts' global positions (`test_open_space_the_fence_stays_where_it_was_put`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the fence drifts and is world-anchored in x (`test_assault_drift_carries_both_posts_and_the_hazard_velocity_reads_it`); no mover, so no route actions. |
| 13 | Does its sprite communicate its state? | The `StateLight`: yellow, red, off when dark (`test_a_static_fence_lights_after_its_telegraph_and_stays_lit_for_30_seconds`). |
| 14 | Armour, shields, weak points? | The post is the fence's weak point: `max_health` 140, never shielded (`is_fence_post()`). |
| 15 | Works alone? | No: a lone post has no beam (`PostA` / `PostB`). |
| 16 | Better combined with? | A defence site: the hub barrier (`hub_barrier.tscn`) is a turret group member. |
| 17 | Deterministic tests? | `test_laser_fence.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** a post does nothing alone, and the fence can be walked away from (accepted: a fixed barrier); a surviving post looks the same as a working one apart from its light (accepted); no damage state (accepted: a structure does not smoke); no level places a fence (accepted: placement is level design).
