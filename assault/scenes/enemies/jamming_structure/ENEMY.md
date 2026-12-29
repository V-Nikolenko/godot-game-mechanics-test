# Jamming Structure — the tower that switches the player's abilities off

The rules these effects share (what they stop, who they reach, how long): [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md).

**Role:** A static field structure. It never moves or fires; inside its visible static ring the player's **H abilities and K rockets are
refused** (the Phase 9 ability lock). Movement, Shift boost, dash, warp and the main gun are never affected.
**Fantasy / threat:** An interference tower on the enemy's ground. It does no damage itself; the threat is fighting the ships around it with
half your kit gone, and a linked turret group that fires more often (*Turret link*). Enemy ships fly through its field as if it were empty space, and seeking rockets (yours and theirs) fly straight inside it.
**Counterplay:** shoot it (the main gun always works, even from inside), step out (the lock lifts 0.75 s after you leave), or step out and fire
EMP Blast, which switches the field off for 5 s (from inside the press is refused like every H press). Killing a linked tower also stuns
its turret group for 2 s.

> **Build state (Phase 9, t7).** Three variants share these scripts: `jamming_structure/` (local), `sector_jammer/` and `pulsed_jammer/` (each a
> scene and a config only, the `heavy_emplacement/` precedent). **Art (t12):** `Hull` is a `Sprite2D` per variant (`jamming_structure.png` a triangular 3-emitter tower, `pulsed_jammer.png` a disc with a crown of vanes, `sector_jammer.png` a 4-boom star; 64 / 64 / 96 px), the amber lens is baked in and the `StateLight` sits on it; the field ring stays code-drawn. Gate `tests/integration/test_ph9_sprites.gd` (the art loads and is not an opaque card).
> Placed in the hub (t13): a `SectorJammer` beside `HubDefenseSite` and a `PulsedJammer`, both under `EnemyContainer` and covered by sweep C of `test_sector_hub_patrol.gd`. **Level 1 (t14):** one local jammer in planet_approach's 62.0 s wave, carried into `level_1_layout.tscn`; on Hard and Very Hard that tower is the `jammed_pair` preset's (Phase 20 t13). Plan: `docs/plans/cmug23onr001pm52w9swwophy/3-plan.md` §2.8 / §2.9; task plan
> `docs/plans/cmw5k4yk100aeqs2xwrdu7hwz/3-plan.md`.

---

## Turret link (Phase 20 t2)

A `TurretGroup` may link a tower ([STRUCTURE.md](../../structures/turret_group/STRUCTURE.md) → *Jammer link*): `set_turret_group()` (before or
after `_ready()`; the tower joins the group's `owner_group`, so its beams and rings stop hurting it), `provides_jammer_link()`, `is_link_lit()`
(alive, field ACTIVE, not suppressed).

- **While the link is on** the group's guns cool down faster (`link_cooldown_factor`), and the tower draws one amber-white line (2 px,
  `Color(1.0, 0.92, 0.7, 0.6)`, paler than the reactor's) to every member turret (`link_lines()`). No line while the link is off or the group dark.
- **Killing it** ends the bonus and stuns every member that answers EMP (turrets, emplacements, shield generators; never another tower, never a
  laser fence) for `link_shock_seconds`. A dark group (reactor dead) is not stunned, and the tower goes on jamming the player. A tower that
  drifts out of Assault without dying is only forgotten: no stun.
- A tower with no group behaves exactly as before.

**Linked (Phase 20 t3):** the hub's `SectorJammer` helps `HubDefenseSite` (`jammer_path` in `sector_hub.tscn`; it stays a direct child of
`EnemyContainer`, and as a path link gets no generator bubble), and the `jammed_pair.tscn` turret preset has a local jammer as a member (level 1,
Hard and Very Hard; no reactor, so killing its tower stuns the pair and does not switch it off).

## Variants

| Variant | Scene | HP | Field radius | Cycle T / A / Q | Stabilisation | Score | Body r | Modes |
|---|---|---|---|---|---|---|---|---|
| local | `jamming_structure/jamming_structure.tscn` | 140 | 240 | always on | 0.75 s | 60 | 28 | both |
| sector | `sector_jammer/sector_jammer.tscn` | 260 | 640 | always on | 1.25 s | 120 | 42 | Open Space only (never in an Assault layout: lint `no_emp_in_assault`, `test_layout_lint.gd`) |
| pulsed | `pulsed_jammer/pulsed_jammer.tscn` | 160 | 300 | 0.8 / 3.0 / 2.5 s | 0.75 s | 80 | 28 | both |

`sector_jammer` and `pulsed_jammer` share these scripts and this file's checklist; each is a scene and a config only. `sector_jammer` is larger and
Open Space only; `pulsed_jammer` cycles its field.

All three: `collision_damage` 0, `counts_as_escape` false, `wreck_chance` 0, `assault_drift_speed` 60.

---

## Stats

| Property | Value |
|---|---|
| Damage | 0: `ContactProfile` NONE and **no `ContactHitBox`** (the Ph8 structure precedent) |
| Speed | none: no brain, no `EnemyMover`. In Assault an `AssaultDrift` child scrolls it down at 60 px/s and frees it below the projectile world rect |
| Body | one `CircleShape2D` shared by the body (layer 1) and the `HurtBox` (layer 512, mask 65) |
| Field | child `Field`: a `HazardField`, kind `&"jammer"`, `avoid_weight` 0, `pull_force` 0, `movement_penalty` 0, `disables_abilities` true; `radius`, `stabilise_seconds` and the cycle are written from the config in `_ready()`, then `restart_cycle()` (the scene authors the same values; a row pins that they match) |
| Scene / config | per variant (table above), one flat `JammingStructureConfig` `.tres` per directory |

---

## Behaviour

- **The field is a hazard sampled by the body** (the Ph6 rule). The player's ability lock reads `Hazards.jammer_at(position)`: a lit field
  (`disables_abilities` is written into the info **only while ACTIVE** and not suppressed) locks; leaving it, the field going QUIET, being
  suppressed or the tower dying starts the `stabilise_seconds` delay. Overlapping fields: the largest stabilisation wins.
- **Pulsed:** TELEGRAPH 0.8 s (the ring flickers, the light blinks yellow) -> ACTIVE 3.0 s (lit) -> QUIET 2.5 s (a faint outline, light dark),
  on a loop. TELEGRAPH and QUIET count as outside.
- **Enemies fight inside it:** `avoid_weight` 0, so `Steering.context_avoid` skips it and an enemy's path is unchanged by it. The spot
  selectors treat it as their own ground too: `SniperBrain._candidate()` / `_inside_other_hazard()` and `FighterBrain._inside_other_hazard()`
  skip a `&"jammer"` info (`JAMMER_KIND`), so a firing or cover point inside a field is kept. **Gap:** nothing keeps a sniper's firing point
  off the tower's own body (r 28 / 42); turrets and emplacements have the same gap today.
- **Seekers fly straight inside a lit field:** an `EnemyRocket` skips `_steer()` there (behind `Hazards.count() > 0`; its guidance clock keeps
  running, so it steers again if it leaves inside its window), and so does the player's homing missile. Only steering is skipped: a Cluster
  rocket's split still aims its fan at the predicted point inside a field. A Missile Corvette whose target stands in
  a lit field turns a Pursuit or Cluster roll into Dumb (`MissileCorvetteBrain._roll_kind`; `force_next_kind` still wins), and so does every
  `RocketBatteryMount` (turrets, the Heavy Gunship, the Carrier, the Dreadnought) with a Pursuit draw (`pick_kind()`, Phase 19; a `kind_override`
  still wins). A pursuit bomb (the Bomber's, the Dreadnought's energy torpedo) holds its heading inside a lit field (`EnemyOrdnance._in_lit_jammer()`).
- **EMP:** `answers_emp()` is true. `apply_emp(seconds, source)` runs BaseEnemy's window (the blue-white `EmpStatic` overlay,
  `is_emp_disrupted()`) and calls `Field.suppress(seconds)`: the field is quiet for the window (longest wins), the tower stays in physics and
  shootable, and a pulsed field's cycle keeps running underneath. So the player's EMP Blast (5 s, scene-wide, but only pressable from outside a
  lit field), the hub EMP zone and a placed EMP mine switch a jammer off; they never make it untouchable.
- **Assault:** `AssaultDrift` 60 px/s; `world_anchored_x` (default true) removes the camera's pan from x once in `_ready()` (the `TurretGroup`
  rule), so `.at(x, y)` lands at world x `640 + 2·x`.
- **No behaviour beyond that.** Joins `enemies` in `_ready()`, refuses tows (no mover), `is_laser_blocking()` false. Death is BaseEnemy's; the
  `Field` child unregisters in `_exit_tree()`.

## Visuals

- `JammerFieldArt` (child of `Field`, code-drawn): 48 dashed arcs at the radius, 3 px, `Color(1.0, 0.85, 0.55)` alpha 0.35, crawling at
  0.4 rad/s, over a 0.05 alpha fill (LIT); TELEGRAPH flickers the ring between 0.35 and 0.1 every 0.1 s (FLICKER); QUIET or suppressed: a
  1 px outline at alpha 0.08. Never cyan (shield) or violet (boost disruption).
- `StateLight` on the emitter: ARMED (red) while lit, blinking CHARGING (yellow) in TELEGRAPH, OFF when QUIET or suppressed.

---

## Config exports (`JammingStructureConfig`)

| Export | Meaning |
|---|---|
| `max_health`, `score_value`, `counts_as_escape`, `collision_damage`, `wreck_chance` | `ShipConfig` base |
| `assault_drift_speed` | Assault scroll, px/s (copied onto `AssaultDrift`) |
| `field_radius` | Field radius, px |
| `stabilise_seconds` | Seconds the lock outlasts leaving (or the field going dark) |
| `cycle_telegraph` / `cycle_active` / `cycle_quiet` | The pulsed cycle; all 0 = always on |
| `link_cooldown_factor` | 0.75 (all three). A linked group's cooldown multiplier while lit; Easy / Hard / Very Hard 0.9 / 0.7 / 0.65 |
| `link_shock_seconds` | 2.0 (all three). Stun of the linked group when the tower is killed; not tuned by difficulty |

Difficulty moves only `link_cooldown_factor`; the field, its cycle and the HP never move.

---

## Spawn notes

- `WaveBuilder.jammer()` (local), `jammer(&"pulsed")`, `jammer(&"sector")` (Open Space only); `WaveBuilder.JAMMER` / `PULSED_JAMMER` /
  `SECTOR_JAMMER`.
- **Never in an `ENEMIES_CLEARED` section** (it never leaves on its own in Open Space and drifts slowly in Assault): lint `clears_in_time`
  (`test_layout_lint.gd`) rejects it there.
- **In the hub a jammer is a direct child of `EnemyContainer`, never of `TacticalSpace`:** the clearance sweeps of
  `test_sector_hub_patrol.gd` read a `BaseEnemy` in `TacticalSpace` as radius 0 and would skip its field (a row fails one there).

---

## Files

```
jamming_structure/
├── ENEMY.md                          ← this file (all three variants)
├── jamming_structure.tscn / .gd      ← JammingStructure
├── jamming_structure_config.gd / .tres
└── jammer_field_art.gd               ← JammerFieldArt
sector_jammer/  sector_jammer.tscn + sector_jammer_config.tres
pulsed_jammer/  pulsed_jammer.tscn + pulsed_jammer_config.tres
```

Tests: `tests/integration/test_jamming_structure.gd`, `tests/integration/test_jammer_link.gd` (the turret link), the jammer rows of `test_emp_blast_module.gd`, `test_missile_corvette.gd` (the downgrade)
and `tests/unit/test_hazard_field.gd` (`suppress`).

---

## Design checklist (IDEAS §43)

**Combat verb:** Do you fight on without abilities, or stop to kill the tower?

| # | Question | Answer |
|---|---|---|
| 1 | Unique silhouette? | A triangular three-emitter tower, drawn 54 × 48; the sector jammer is a four-boom star (71 × 74), the pulsed one a vaned disc (56 × 56) (class 32–96 px, `test_sprite_readability.gd`). |
| 2 | Preferred combat distance? | N/A: it never moves or fires. It matters inside `field_radius` 240 (sector 640, pulsed 300). |
| 3 | Movement signature? | None: no mover. In Assault it drifts at `assault_drift_speed` 60. |
| 4 | How does it attack? | It does not damage: its `Field` refuses H abilities and K rockets (`test_a_real_ship_inside_is_locked_and_unlocks_0_75_s_after_the_jammer_is_shot_dead`), and a linked turret group cools down faster (`link_cooldown_factor`, `test_jammer_link.gd`). |
| 5 | Player approaches from behind? | No rear: the field is a circle (`field_radius`). |
| 6 | Player boosts away? | Leaving the field ends the lock `stabilise_seconds` 0.75 later (sector 1.25). |
| 7 | Fights off-screen? | No attack to carry off-screen; the field is a world-space circle that stays on while the tower lives (`Field`). |
| 8 | Retreat or reposition? | None (no `EnemyMover`). |
| 9 | Distinct telegraph? | The dashed field ring is always visible. A linked tower also draws lines to the guns it helps. The pulsed tower flickers it and blinks yellow for `cycle_telegraph` 0.8 s; the two always-on towers give no "about to" warning. |
| 10 | Does killing it change the encounter? | Yes: your abilities return, Missile Corvettes and seeking rockets in the field steer again (`test_jamming_structure.gd`), and a linked turret group loses its bonus and is stunned (`link_shock_seconds`, `test_jammer_link.gd`). |
| 11 | Works in Open Space without camera coordinates? | Yes: a world-space radius (`test_open_space_neither_drifts_nor_shifts_x`). |
| 12 | Same behaviour in Assault, constrained and on a route? | Yes: it drifts, world-anchored in x (`test_assault_drift_is_60_px_s_and_frees_below_the_world_rect_and_x_is_world_anchored`). No brain or route. The sector jammer is Open Space only (`no_emp_in_assault`, `test_layout_lint.gd`). |
| 13 | Does its sprite communicate its state? | The `StateLight` is red while lit, yellow in the pulsed warning, off when quiet or EMP'd; the ring follows it (`test_the_ring_alpha_per_look`). A linked tower's lines show while the link is on. The hull never changes. |
| 14 | Armour, shields, weak points? | None: `max_health` 140 (sector 260, pulsed 160). EMP suppresses the field but leaves it shootable (`test_an_emp_suppresses_the_field_for_its_window_and_the_tower_stays_tangible`). |
| 15 | Works alone? | It is no threat alone. It only has the `Field`. |
| 16 | Better combined with? | A turret group it is linked to (faster guns, `test_jammer_link.gd`) and any ships that punish a player without dodging tools; enemy paths ignore the field (`test_a_fighters_path_through_a_jammer_field_is_unchanged`). |
| 17 | Deterministic tests? | `test_jamming_structure.gd`, `test_jammer_link.gd`, `test_mode_compatibility.gd`, `test_ph9_sprites.gd`. |

**Known gaps:** it has no attack, movement or retreat and is no threat alone (accepted: it is a support field); the always-on towers have no "about to" cue (accepted: the field is already drawn); no damage state on the hull (accepted: a structure does not smoke); a sniper may pick a firing point on the tower's body (Phase 19).
