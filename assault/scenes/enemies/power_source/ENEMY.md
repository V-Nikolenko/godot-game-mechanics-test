# Power Source — the reactor a turret group runs on

**Role:** The weak point of a turret group. It never moves or fires; it powers every turret of its group, and destroying it turns all of them dark
and harmless at once, for good.
**Fantasy / threat:** A reactor tied to its guns by amber power lines. It is no threat in itself; the threat is the crossing fire of the turrets
around it. You get through by finding a lane to the reactor.

> **Build state (Phase 8, t9).** Built with `TurretGroup` (`assault/scenes/structures/turret_group/`).
> Art built in t15 (top-down sprites, see the Sprite row); the hub site (t18) and level 1 (t19, `assault_pair`) place groups. Plan: `docs/plans/cmug23ona0015m52w4t1m73bc/3-plan.md` §2.10.2; task plan
> `docs/plans/cmvqw0vnl0183qs2xbphzonu7/3-plan.md`.

---

## Stats

| Property | Value |
|---|---|
| HP | 150 (`power_source_config.tres`; the `.tscn` Health node is overwritten in `_ready()`) |
| Damage | 0: `ContactProfile` NONE and **no `ContactHitBox`** (the Bonus Drone / turret precedent) |
| Speed | none: no brain, no `EnemyMover`. In Assault an `AssaultDrift` child scrolls it down at `assault_drift_speed` 60 px/s |
| Body | one `CircleShape2D` r 34 shared by the body (layer 1) and the `HurtBox` (layer 512, mask 65) |
| Sprite | `power_source.png` (80 px reactor housing, `Sprite2D`, behind-parent) plus `power_source_glow.png` (the `Glow` child: additive, hidden when its group goes dark, on which a dark core cap is drawn over the baked core). The hull is never tinted |
| Scene / config | `power_source.tscn` / `power_source_config.tres` (flat `PowerSourceConfig`) |
| Score | 80; **`counts_as_escape` false**, so a source that drifts off the bottom never breaks the combo |

---

## Behaviour

- **No behaviour of its own.** It has no brain: it does not aim, perceive or fire. It joins group `enemies` in `_ready()`, refuses tows (no mover)
  and answers `is_laser_blocking()` false, so the player's mining beam treats it as a target.
- **Power.** `provides_power()` is true. The `TurretGroup` that spawns it registers it with `add_power_provider()`. When it dies (`died`), the group
  calls `set_powered(false)` on every live member **in the same call** if no other provider is left; the turrets go UNPOWERED (beams cancelled or
  faded, bursts stopped, lights OFF, heads drooped) and never restart in this phase. They stay destructible and still score. A source that leaves without
  dying (drifted out of Assault) does not darken its group.
- **Owner group.** `set_turret_group(group)`, before `add_child`, joins the group's `owner_group`, so the group's own beams and pulse rings never hurt
  it. Alone it is `&"power_source_<instance id>"`.
- **Power lines.** While its group is powered, it draws one amber `Line2D` (code-built, `top_level`, width 3) from itself to every live member that is
  not itself a provider, refreshed every frame; the lines go when the group goes dark or a member dies. `power_lines()` returns them (refreshed).
- **No state light, on purpose.** It never attacks, so there is nothing to telegraph: its amber glow and the power lines are its cue.

---

## Config exports

| Export | Default | Meaning |
|---|---|---|
| `max_health` | 150 | HP |
| `collision_damage` | 0 | No contact damage |
| `score_value` | 80 | Kill score |
| `counts_as_escape` | false | Drifting out of Assault never costs the combo |
| `wreck_chance` | 0 | Leaves no wreck (Phase 19 declined wreckage of structures: they already explode) |
| `assault_drift_speed` | 60 | Assault scroll, px/s (copied onto `AssaultDrift`) |

---

## Spawn notes

- Not spawned on its own: it is a member of a turret group preset (`TurretGroupSlot.member_scene`), e.g. `assault_pair.tscn`, spawned with
  `b.turret_group(WaveBuilder.TURRET_GROUP_ASSAULT_PAIR)` — see `docs/enemy-roster.md`.
- **Never in an `ENEMIES_CLEARED` section** (its group fires persistently).

---

## Files

```
power_source/
├── ENEMY.md                 ← this file
├── power_source.tscn
├── power_source.gd
└── power_source_config.gd / .tres
```

---

## Design checklist (IDEAS §43)

**Combat verb:** Can you find a lane to the reactor?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A 70 × 70 reactor housing with an amber glow (`power_source.png`, class 32–96 px, `test_sprite_readability.gd`) and amber power lines. |
| 2 | Preferred combat distance? | N/A: it never moves or fires (no mount, no mover: `power_source.tscn`). |
| 3 | Movement signature? | None: no brain, no mover. In Assault it drifts at `assault_drift_speed` 60. |
| 4 | How does it attack? | It does not attack: it powers its group's turrets (`provides_power()`). |
| 5 | Player approaches from behind? | No rear: it has no facing (`power_source.tscn`). |
| 6 | Player boosts away? | Nothing: it only serves its group (`add_power_provider()`). |
| 7 | Fights off-screen? | No attack; it powers its group wherever the camera is (`add_power_provider()`). |
| 8 | Retreat or reposition? | None (no `EnemyMover`). |
| 9 | Distinct telegraph? | N/A: it never attacks. The amber `power_lines()` show what it feeds (`test_the_power_source_draws_a_line_to_each_powered_turret`). |
| 10 | Does killing it change the encounter? | Yes: every member goes dark in the same call (`test_killing_the_power_source_shuts_every_member_down_in_the_same_call`). |
| 11 | Works in Open Space without camera coordinates? | Yes: group membership, no camera (`test_turret_group.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: it drifts with its group; no mover, so no route actions (`test_mode_compatibility.gd`). A source that drifts out does not darken its group (`test_assault_a_group_drifting_out_never_costs_the_combo_and_a_drifted_source_does_not_darken`). |
| 13 | Does its sprite communicate its state? | The glow is its only state. It is destroyed before its dark state can be seen on itself (the `Glow` node). |
| 14 | Armour, shields, weak points? | It is the group's weak point: `max_health` 150. A `ShieldGenerator` may bubble it. |
| 15 | Works alone? | No: alone it does nothing (no `ContactHitBox`, no mount). |
| 16 | Better combined with? | Turret groups, with a `ShieldGenerator` in front of it (`assault_pair.tscn`, `hub_defense_site.tscn`). |
| 17 | Deterministic tests? | `test_turret_group.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** no attack, telegraph or retreat and nothing alone (accepted: it is a weak point, not a fighter); its dark state is never seen on itself (accepted: the darkened turrets are the feedback); no damage state (accepted: a structure does not smoke).
