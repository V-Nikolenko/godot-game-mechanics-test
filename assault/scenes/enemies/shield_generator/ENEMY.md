# Shield Generator — the dish that wraps a turret group in bubbles

**Role:** A support structure of a turret group. It never moves or fires; while it lives and its group has power, every other member of the group
(turrets, the power source) carries a 360° shield bubble that eats bullets and rockets.
**Fantasy / threat:** A dish tethered to its guns by cyan lines. It is no threat in itself; it makes the position harder to crack. Shoot the dish
(or the reactor behind it) and the bubbles fade within a moment; a beam never cared about them.

> **Build state (Phase 8, t9s).** Built on `TurretGroup` (`assault/scenes/structures/turret_group/`).
> Art built in t15 (see the Sprite row); the hub site (t18) places one (`hub_defense_site.tscn`). Plan: `docs/plans/cmug23ona0015m52w4t1m73bc/3-plan.md` §2.10.5. Test-only preset with a generator:
> `tests/helpers/shielded_site.tscn`.

---

## Stats

| Property | Value |
|---|---|
| HP | 120 (`shield_generator_config.tres`; the `.tscn` Health node is overwritten in `_ready()`) |
| Damage | 0: `ContactProfile` NONE and **no `ContactHitBox`** (the turret / power-source precedent) |
| Speed | none: no mover. In Assault an `AssaultDrift` child scrolls it down at `assault_drift_speed` 60 px/s |
| Body | one `CircleShape2D` r 30 shared by the body (layer 1) and the `HurtBox` (layer 512, mask 65) |
| Sprite | `shield_generator.png` (72 px cyan dish, `Sprite2D`, behind-parent); unpowered, a dark cap is drawn over its lens. The hull is never tinted |
| Scene / config | `shield_generator.tscn` / `shield_generator_config.tres` (flat `ShieldGeneratorConfig`) |
| Score | 80; **`counts_as_escape` false**, so a generator that drifts off the bottom never breaks the combo |

---

## Behaviour

- **Projection.** Each physics tick, through `BaseEnemy._physics_process` -> `ShieldGeneratorBrain.tick()`, while powered: every live `BaseEnemy` member
  of its turret group **except itself and except a laser-fence post** (a member answering duck-typed `is_fence_post()`; a `LaserFence` is not a
  `BaseEnemy` at all) gets an `EnemyShield` named `GeneratorShield`, added as a child of the member and attached to its hurtbox's absorber slot, then
  `sustain(player position)` every tick. The shield is the Support Ship's projected shield (`SupportShipBrain._make_shield`) with `sustain_mode`, but a
  **bubble** (`arc_deg` 360): `capacity` 50, `regen_delay` 3.0, `regen_seconds` 2.0, `reboot_seconds` 5.0, `radius` = the member's body radius + 8.
  The power source is shielded too.
- **A ward is never displaced.** If the member's absorber slot is already held (a Support Ship's ward), the generator skips it and retries next tick;
  once the slot is free it takes it.
- **What a bubble does.** It absorbs bullets and rockets (an absorbed hit consumes a default bullet and never reaches the hull) and takes the hit's
  damage off its points; a break reboots it. **Beams bypass it** (direct emitters, owner choice 7), so a beam turret still hurts a shielded one.
- **Light.** A `StateLight` on the dish lens (`StateLight` child at (0, 0)): SHIELDED (cyan) while it holds a bubble (`PROJECTING`),
  OFF while it shields nothing or is unpowered, and OFF through an EMP window (restored on the first brain tick after it).
- **Lapse.** No more `sustain()` — the generator died, or `set_powered(false)` (the group's power source died; same call) — and each bubble lapses
  after its `heartbeat` 0.3 s, then fades 0.3 s and frees (every bubble lapses within heartbeat + fade, 0.6 s). The generator survives a power loss, dark and shooting-gallery-destructible.
- **Tethers.** One cyan `Line2D` (`top_level`, width 2, the Support Ship's tether colour) to every member it shields, refreshed every tick; a dead
  member loses its line at once; all go when the group goes dark. `tethers()` returns them (refreshed).
- **Lone generator** (no group) shields nothing. Fence posts are never shielded, so "shoot a post to drop the fence" stays cheap inside a defended site.
- **Owner group.** `set_turret_group(group)`, before `add_child`, joins the group's `owner_group`, so the group's own beams and rings spare it. Alone it is
  `&"shield_generator_<instance id>"`. Joins `enemies` in `_ready()`, refuses tows (no mover), `is_laser_blocking()` false.

---

## Config exports

| Export | Default | Meaning |
|---|---|---|
| `max_health` | 120 | HP |
| `collision_damage` | 0 | No contact damage |
| `score_value` | 80 | Kill score |
| `counts_as_escape` | false | Drifting out of Assault never costs the combo |
| `wreck_chance` | 0 | Leaves no wreck (Phase 19 declined wreckage of structures: they already explode) |
| `shield_capacity` | 50 | Points of each bubble |
| `shield_regen_delay` / `shield_regen_seconds` / `shield_reboot_seconds` | 3.0 / 2.0 / 5.0 | Bubble refill and reboot |
| `shield_radius_margin` | 8 | Bubble radius = member body radius + this |
| `assault_drift_speed` | 60 | Assault scroll, px/s (copied onto `AssaultDrift`) |

---

## Spawn notes

- Not spawned on its own: it is a member of a turret group preset (`TurretGroupSlot.member_scene`). The hub site (t18) places one in `hub_defense_site.tscn`; the other preset with a generator is the test-only `tests/helpers/shielded_site.tscn`.
- **Never in an `ENEMIES_CLEARED` section** (its group fires persistently).
- Gate: `tests/integration/test_turret_group.gd` §13 (both harnesses; the bullet row on real physics at 8×), the generator case in
  `test_enemy_dual_mode.gd`, and the roster files (plan §2.19).

---

## Files

```
shield_generator/
├── ENEMY.md                       ← this file
├── shield_generator.tscn
├── shield_generator.gd
├── shield_generator_brain.gd
└── shield_generator_config.gd / .tres
```

---

## Design checklist (IDEAS §43)

**Combat verb:** Do you kill the shield before you fight the guns?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A 68 × 68 dish with a bright cyan lens (`shield_generator.png`, class 32–96 px, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | N/A: it never moves or fires (no mount, no mover: `shield_generator.tscn`). |
| 3 | Movement signature? | None: no mover. In Assault it drifts at `assault_drift_speed` 60. |
| 4 | How does it attack? | It does not attack: it shields the other members of its group (`test_a_generator_sustains_a_bubble_on_every_powered_member_but_itself`). |
| 5 | Player approaches from behind? | No rear: the bubbles are 360° (`arc_deg` 360). |
| 6 | Player boosts away? | Nothing: it only serves its group (`sustain()` ignores the player's speed). |
| 7 | Fights off-screen? | No attack; while powered it sustains bubbles wherever the camera is (`sustain()`). |
| 8 | Retreat or reposition? | None (no `EnemyMover`). |
| 9 | Distinct telegraph? | Cyan tethers to each shielded member and a cyan (SHIELDED) `StateLight` while it holds a bubble (`test_a_generator_is_cyan_while_it_holds_a_bubble_and_dark_once_powered_down`). |
| 10 | Does killing it change the encounter? | Yes: every bubble lapses (`test_killing_the_generator_lapses_every_bubble_within_heartbeat_plus_fade`). |
| 11 | Works in Open Space without camera coordinates? | Yes: group membership, no camera (`test_turret_group.gd`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: it drifts with its group under `AssaultDrift`; no mover, so no route actions (`test_mode_compatibility.gd`). |
| 13 | Does its sprite communicate its state? | The light goes off when it shields nothing, is unpowered or is EMP'd; unpowered, a dark cap covers the lens (`test_an_emp_darkens_a_generator_and_the_first_tick_after_it_relights`). |
| 14 | Armour, shields, weak points? | None on itself (`max_health` 120). Its bubbles hold `shield_capacity` 50; beams pass through them (`test_a_beam_ignores_the_bubble`). |
| 15 | Works alone? | No: alone it shields nothing (`test_a_lone_generator_and_a_fence_post_get_no_bubble`). |
| 16 | Better combined with? | Turrets and a `PowerSource` in one group (`hub_defense_site.tscn`). |
| 17 | Deterministic tests? | `test_turret_group.gd`, `test_mode_compatibility.gd`. |

**Known gaps:** no attack, no answer to a fleeing player and nothing alone (accepted: a support structure); the baked lens stays cyan while it shields nothing but still has power (accepted: the light and the tethers say it); no damage state (accepted: a structure does not smoke); placed only at the hub defence site (accepted).
