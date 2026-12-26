# Heavy Emplacement — a big gun platform with two independent cannons

**Role:** The Stationary Defense Turret's heavy sibling: a 128 px platform that carries a beam cannon and a burst cannon at once. Each cannon aims on its
own, so a player who dodges the beam's frozen line is still being tracked by the burst.
**Fantasy / threat:** A fortress gun. The beam is the slow, readable one (it shows its line and never re-aims); the burst keeps leading you. At 1.2 rad/s each
head is slow to swing, so the answer is to break the angle, not to outrun the gun.

> **Build state (Phase 8, t11).** Built on the t6–t8 turret shell; art built in t15. Only the hub site (t18) places it; level 1
> does not. Plan: `docs/plans/cmug23ona0015m52w4t1m73bc/3-plan.md` §2.9.

---

## Stats

| Property | Value |
|---|---|
| HP | 260 (`heavy_emplacement_config.tres`; the `.tscn` Health node is overwritten in `_ready()`) |
| Damage | 0 contact: `ContactProfile` NONE and **no `ContactHitBox`**. Beam 1.2 s lit and burst rounds (8 each) are the mounts' own numbers |
| Speed | none: no `EnemyMover`. In Assault an `AssaultDrift` child scrolls it down at `assault_drift_speed` 60 px/s |
| Body | one `CircleShape2D` r 64 shared by the body (layer 1) and the `HurtBox` (layer 512, mask 65) |
| Sprite | `heavy_emplacement_base.png` (144 px octagonal deck with two sockets; `Base` Sprite2D) plus the turret heads, reused: the beam cannon head at (0, -30) and the burst cannon head at (0, 34). Both go dark and droop when unpowered; the base is never tinted |
| Scene / config | `heavy_emplacement.tscn` / `heavy_emplacement_config.tres` (a `DefenseTurretConfig`; the scene's `config` export points at it) |
| Score | 150; **`counts_as_escape` false** |

---

## Behaviour

- **Same root script and brain as the standard turret** (`DefenseTurret`, `DefenseTurretBrain`, see [the turret's ENEMY.md](../defense_turret/ENEMY.md)).
  Perception, the Assault view gate, power-down, tow refusal and `is_laser_blocking() == false` are all inherited.
- **Two `TurretMountSlot`s under `MountSlots`.** `BeamSlot` holds a `BEAM_CANNON` at (0, −30); `BurstSlot` holds a `BURST_CANNON` at (0, 34). Each slot sets
  `turn_rate_override` 1.2, which the turret copies onto the mount before `setup()` (the standard 2.0 stays on a lone turret). The mounts are built at
  runtime, so the slot is the only authored place to retune one.
- **Independent aim.** Each mount aims from its own pivot at its own aim point and writes only its own `rotation`. A beam cannon freezes its bearing for its
  0.9 s telegraph while the burst cannon keeps turning toward the player.
- **One owner group.** Both mounts, and the turret itself, share the turret's owner group (a turret group's, else `turret_<id>`), so its beam never burns
  its own hull, its other cannon, or a group mate.
- **One `StateLight`**, driven by the brain over both mounts: CHARGING while either is in TELEGRAPH, ARMED while either is tracking or firing, OFF when
  unpowered. `set_powered(false)` (a power source dying) powers both mounts down: the beam is cancelled or fades, the burst stops, both droop to rest.
- **`rocket_clear_radius()`** reads the scene's body radius (64 + 4), so a future rocket mount on a heavy host clears its hull.
- **Not an escape, no wreck** (`counts_as_escape` false, `wreck_chance` 0).

## Spawning

```gdscript
b.heavy_emplacement().at(0, -120)
```

A turret group slot can use `heavy_emplacement.tscn` as a `member_scene`. **Never place it in an `ENEMIES_CLEARED` section** (persistent fire). Placed (t18) in the hub `HubDefenseSite` (slot at (180, 20)); not in level 1.

## Tests

`tests/integration/test_defense_turret.gd` §19 (both harnesses): two mounts and r 64 body, `turn_rate` 1.2 on each, HP / score from its own `.tres`,
independent aim, both weapons firing in one engagement, the beam never hitting its own hull or owner group, `power_down` reaching both, the `WaveBuilder`
entry. Plus its dual-mode case in `test_enemy_dual_mode.gd` and the roster gates (hurtbox geometry, contact geometry, contact damage, `test_wreck.gd`,
`test_base_enemy.gd`).

---

## Design checklist (IDEAS §43)

**Combat verb:** Can you break two firing angles at once?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A 128 × 128 octagonal deck (`heavy_emplacement_base.png`, class 128–192 px, `test_sprite_readability.gd`) carrying a beam head and a burst head. |
| 2 | Preferred combat distance? | The player picks it: it never moves. Both mounts fire inside `fire_range` 700. |
| 3 | Movement signature? | None. The two heads turn separately at `turn_rate_override` 1.2 rad/s (`test_each_heavy_mount_reads_a_turn_rate_of_1_2_and_the_standard_turret_keeps_its_own`). |
| 4 | How does it attack? | A `BEAM_CANNON` and a `BURST_CANNON` at once (`test_both_heavy_weapons_fire_in_one_engagement`). |
| 5 | Player approaches from behind? | No rear: both heads turn all round, slowly, so circling is the counterplay (`turn_rate_override`). |
| 6 | Player boosts away? | Open Space: it drops the player beyond `lose_radius` 1100. Assault: it stops once outside the view. |
| 7 | Fights off-screen? | No: the turret brain's view and distance gates (`perceive_radius` 900). |
| 8 | Retreat or reposition? | None: it is fixed. In Assault `AssaultDrift` scrolls it off at 60. |
| 9 | Distinct telegraph? | The beam draws its line for 0.9 s with its bearing frozen; the burst shows a yellow `StateLight` for `charge_seconds` 0.4. One light covers both mounts. |
| 10 | Does killing it change the encounter? | Yes: two fire lanes close at once, and it pays `score_value` 150. |
| 11 | Works in Open Space without camera coordinates? | Yes: the turret brain perceives by distance (`test_defense_turret.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: the same brain under `AssaultDrift`; no mover, so no route actions (`test_mode_compatibility.gd`). No level places it. |
| 13 | Does its sprite communicate its state? | The `StateLight` and both heads' aim; unpowered, both darken and droop (`test_power_down_reaches_both_heavy_mounts`). |
| 14 | Armour, shields, weak points? | None of its own: `max_health` 260. A `ShieldGenerator` in its group gives it a bubble. |
| 15 | Works alone? | Yes: two weapons on independent aim (`test_the_two_heavy_mounts_aim_independently`). |
| 16 | Better combined with? | The hub defence site's turrets, `PowerSource` and `ShieldGenerator` (`hub_defense_site.tscn`). |
| 17 | Deterministic tests? | `test_defense_turret.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** no rear answer and no retreat (accepted: a fixed structure); one light cannot say which of the two mounts is winding up (accepted: the heads and the beam line do); placed only at the hub defence site (accepted: placement is level design); no damage state on the hull (accepted: a structure does not smoke).
