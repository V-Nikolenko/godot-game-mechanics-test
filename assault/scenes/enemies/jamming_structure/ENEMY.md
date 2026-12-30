# Jamming Structure — the tower that switches the player's abilities off

**Status:** Implemented

The Jamming Structure is a static field tower that never moves or fires: inside its visible ring your abilities and rockets are refused, while movement, boost, dash, warp and the main gun are never affected. Shoot it (the main gun always works, even from inside), step out of the ring, or step out and fire an EMP Blast to switch the field off for a while.

**Concepts:** [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md) · [hazards](../../../../docs/game/systems/hazards.md) · [difficulty](../../../../docs/game/systems/difficulty.md) · [encounters](../../../../docs/game/systems/encounters.md) · [turret group](../../structures/turret_group/STRUCTURE.md) · [scoring](../../../../docs/game/systems/scoring.md#base-points)

**On this page:** [Design](#design) · [Design checklist](#design-checklist) · [Variants](#variants) · [Stats](#stats) · [Implementation](#implementation)

## Design

### Behaviour

An interference tower on the enemy's ground. It does no damage itself; the threat is fighting the ships around it with half your kit gone, and a linked turret group that fires more often. What the lock refuses, what it never touches and how long it lasts after you leave are on [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md); the field is a [hazard](../../../../docs/game/systems/hazards.md) the player's body samples. The lock lifts a short moment after you leave the field, going dark or the tower dying; where fields overlap, the longest delay wins.

- **The pulsed tower** cycles its field: a warning, a lit stretch, a quiet stretch, on a loop. The warning and the quiet stretch count as outside.
- **Enemy ships fly through the field** as if it were empty space: its path avoidance is zero, and the spots where a sniper or fighter picks a firing or cover point treat it as their own ground too. Seeking rockets, yours and theirs, fly straight inside a lit field; Missile Corvettes and rocket batteries whose target stands in one lose their guidance rolls, and a pursuit bomb holds its heading ([jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md)).
- **EMP** suppresses the field for the window and the tower stays shootable; the player's EMP Blast can only be pressed from outside a lit field.
- **The turret link.** A turret group may link a tower. While the link is on, the group's guns cool down faster and the tower draws one amber-white line to every member turret; there is no line while the link is off or the group is dark. Killing a linked tower ends the bonus and stuns every member that answers EMP (turrets, emplacements, shield generators; never another tower, never a laser fence). A dark group (reactor dead) is not stunned, and the tower goes on jamming you. A tower that drifts out of Assault without dying is only forgotten: no stun. A tower with no group behaves exactly as before. The group's side of the link is on [turret group](../../structures/turret_group/STRUCTURE.md); the player-facing rule is on [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md).

### Telegraphs

The field is a dashed ring that is always visible, crawling slowly; the pulsed tower flickers it and blinks its light yellow before it lights. The light shows the state: red while the field is lit, yellow in the pulsed warning, off when quiet or suppressed ([attack warnings](../../../../docs/game/systems/attack_warnings.md)). The two always-on towers give no "about to" warning. A linked tower's lines show while the link is on. The ring is never the colour of a shield or of a boost disruption.

### Counterplay

Shoot it: the main gun always works, even from inside. Step out and the lock lifts shortly after; step out and fire EMP Blast to switch it off for a while. Killing a linked tower also stuns its turret group for a short time.

### Assault and Open Space

In Assault the tower scrolls down slowly and is freed below the world; it is anchored to world x so it sits where it was placed whatever the camera pans. The sector variant exists in Open Space only. In Open Space it stays where it is placed.

### Difficulty

The level changes only how much faster a linked turret group fires; the field, its cycle and the health never move. The shared rule is on [difficulty](../../../../docs/game/systems/difficulty.md).

## Design checklist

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

**Known gaps:** it has no attack, movement or retreat and is no threat alone (accepted: it is a support field); the always-on towers have no "about to" cue (accepted: the field is already drawn); no damage state on the hull (accepted: a structure does not smoke); a sniper may pick a firing point on the tower's body (not solved); a jammer authored as a group slot beside a shield generator gets a bubble ("Not solved" on [turret group](../../structures/turret_group/STRUCTURE.md)).

## Variants

`sector_jammer` (`assault/scenes/enemies/sector_jammer/`) is the large tower for the Open Space hub: a much bigger field, more health, a longer lock delay, and never in an Assault layout.

`pulsed_jammer` (`assault/scenes/enemies/pulsed_jammer/`) cycles its field through a warning, a lit stretch and a quiet stretch, so crossing it is a timing choice; it is slightly larger than the local tower and works in both modes.

Both share this tower's scripts and checklist; each is a scene and a config only. The values of all three are in the table under Stats.

## Stats

| Property | Local (`jamming_structure/`) | Sector (`sector_jammer/`) | Pulsed (`pulsed_jammer/`) | Setting |
|---|---|---|---|---|
| Health | 140 | 260 | 160 | `max_health` |
| Field radius | 240 | 640 | 300 | `field_radius` |
| Lock delay after leaving | 0.75 s | 1.25 s | 0.75 s | `stabilise_seconds` |
| Cycle: warning / lit / quiet | always on (0 / 0 / 0) | always on (0 / 0 / 0) | 0.8 / 3.0 / 2.5 s | `cycle_telegraph`, `cycle_active`, `cycle_quiet` |
| Body circle radius | 28 | 42 | 28 | `CircleShape2D` in the scene |
| Art | 64 px triangular 3-emitter tower | 96 px 4-boom star | 64 px disc with a crown of vanes | `Hull` `Sprite2D` (`jamming_structure.png`, `sector_jammer.png`, `pulsed_jammer.png`) |
| Threat cost | 3 | 5 | 3 | `threat_cost` |
| Modes | both | Open Space only | both | lint `no_emp_in_assault` (`test_layout_lint.gd`) |

Shared by all three:

| Property | Value | Setting |
|---|---|---|
| Contact damage | 0: `ContactProfile` NONE and **no `ContactHitBox`** | `collision_damage` |
| Escape | never counts as an escape; counts toward wave clear | `counts_as_escape` false, `counts_toward_wave_clear` true |
| Wreck | never leaves one | `wreck_chance` 0 |
| Speed | none: no brain, no `EnemyMover`; in Assault an `AssaultDrift` child scrolls it down | `assault_drift_speed` 60 px/s |
| Hurt box | layer 512, mask 65, sharing the body circle | `HurtBox` |
| Field | kind `&"jammer"`, `avoid_weight` 0, `pull_force` 0, `movement_penalty` 0, `disables_abilities` true | `Field` (`HazardField`) |
| Link shock | 2.0 s: the stun of the linked group when the tower is killed | `link_shock_seconds` |
| Link line | 2 px wide, colour (1.0, 0.92, 0.7, 0.6), paler than the reactor's | `LINK_LINE_WIDTH`, `LINK_LINE_COLOR` in `jamming_structure.gd` |
| Field ring | 48 dashes, 3 px wide, colour (1.0, 0.85, 0.55); alpha 0.35 lit, 0.1 flickering in the warning (every 0.1 s), 0.08 as a 1 px outline when quiet or suppressed; a 0.05 fill when lit; crawls at 0.4 rad/s | `jammer_field_art.gd`: `DASHES`, `DASH_WIDTH`, `RING_COLOR`, `LIT_ALPHA`, `FLICKER_LOW_ALPHA`, `FLICKER_PERIOD`, `QUIET_ALPHA`, `FILL_ALPHA`, `CRAWL_SPEED` |

**By difficulty** (`DIFFICULTY_VALUES` in `jamming_structure_config.gd`; the field, its cycle and the health never move):

| Property | Easy | Normal | Hard | Very Hard | Setting |
|---|---|---|---|---|---|
| Linked group's cooldown factor | 0.9 | 0.75 | 0.7 | 0.65 | `link_cooldown_factor` |

## Implementation

### Scene

`jamming_structure.tscn` with `jamming_structure.gd` (`JammingStructure`) at the root, configured by one flat `JammingStructureConfig` `.tres` per directory. Children: the body `CollisionShape2D` (layer 1), the `HurtBox`, the `Hull` `Sprite2D` per variant (the amber lens is baked into the art), the `StateLight` on the lens, the `AssaultDrift`, and the `Field` (a `HazardField`) with the code-drawn `JammerFieldArt` as its `Art` child. `radius`, `stabilise_seconds` and the cycle are written from the config in `_ready()`, then `restart_cycle()` (the scene authors the same values; a row pins that they match). Joins `enemies` in `_ready()`, refuses tows (no mover), `is_laser_blocking()` false. Death is BaseEnemy's; the `Field` child unregisters in `_exit_tree()`. Gate `tests/integration/test_ph9_sprites.gd` (the art loads and is not an opaque card).

### The field

- **A hazard sampled by the body.** The player's ability lock reads `Hazards.jammer_at(position)`: a lit field (`disables_abilities` is written into the info **only while ACTIVE** and not suppressed) locks; leaving it, the field going QUIET, being suppressed or the tower dying starts the `stabilise_seconds` delay. Overlapping fields: the largest stabilisation wins.
- **Pulsed cycle:** TELEGRAPH (the ring flickers, the light blinks yellow) -> ACTIVE (lit) -> QUIET (a faint outline, light dark), on a loop. TELEGRAPH and QUIET count as outside.
- **Enemies fight inside it:** `avoid_weight` 0, so `Steering.context_avoid` skips it and an enemy's path is unchanged by it. `SniperBrain._candidate()` / `_inside_other_hazard()` and `FighterBrain._inside_other_hazard()` skip a `&"jammer"` info (`JAMMER_KIND`), so a firing or cover point inside a field is kept.
- **Seekers:** an `EnemyRocket` skips `_steer()` inside a lit field (behind `Hazards.count() > 0`; its guidance clock keeps running, so it steers again if it leaves inside its window), and so does the player's homing missile. A Missile Corvette whose target stands in a lit field turns a Pursuit or Cluster roll into Dumb (`MissileCorvetteBrain._roll_kind`; `force_next_kind` still wins), and so does every `RocketBatteryMount` with a Pursuit draw (`pick_kind()`; a `kind_override` still wins). A pursuit bomb holds its heading (`EnemyOrdnance._in_lit_jammer()`). The rule is on [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md).
- **EMP:** `answers_emp()` is true. `apply_emp(seconds, source)` runs BaseEnemy's window (the blue-white `EmpStatic` overlay, `is_emp_disrupted()`) and calls `Field.suppress(seconds)`: the field is quiet for the window (longest wins), the tower stays in physics and shootable, and a pulsed field's cycle keeps running underneath.
- **Assault:** `AssaultDrift` at `assault_drift_speed`; `world_anchored_x` (default true) removes the camera's pan from x once in `_ready()` (the `TurretGroup` rule), so `.at(x, y)` lands at world x `640 + 2·x`.

### Weapons

None.

### The turret link

A `TurretGroup` may link a tower ([turret group](../../structures/turret_group/STRUCTURE.md)): `set_turret_group()` (before or after `_ready()`; the tower joins the group's `owner_group`, so its beams and rings stop hurting it), `provides_jammer_link()`, `is_link_lit()` (alive, field ACTIVE, not suppressed), `link_lines()`.

- **Linked in the hub:** the `SectorJammer` helps `HubDefenseSite` (`jammer_path` in `sector_hub.tscn`; it stays a direct child of `EnemyContainer`, and as a path link gets no generator bubble).
- **Linked in level 1:** the `jammed_pair.tscn` turret preset has a local jammer as a member (Hard and Very Hard; no reactor, so killing its tower stuns the pair and does not switch it off).
- Linked turrets size their pools for `LINK_POOL_FACTOR` 0.65 (the smallest factor).

### Encounter use

A static structure with no brain: it posts and answers nothing. The hub places its two variants as sites, not patrols: `SectorJammer` at (2260, 980) and `PulsedJammer` at (2900, 0), both under `EnemyContainer` ([placed sites](../../../../docs/architecture/modules/open_space.md#placed-sites)).

### Spawning

- `WaveBuilder.jammer()` (local), `jammer(&"pulsed")`, `jammer(&"sector")` (Open Space only); `WaveBuilder.JAMMER` / `PULSED_JAMMER` / `SECTOR_JAMMER`.
- **Never in an `ENEMIES_CLEARED` section** (it never leaves on its own in Open Space and drifts slowly in Assault): lint `clears_in_time` (`test_layout_lint.gd`) rejects it there. The sector jammer is never in an Assault layout (lint `no_emp_in_assault`, `test_layout_lint.gd`), and so never in `ENEMIES_CLEARED`.
- **Level 1:** one local jammer in planet_approach's 62.0 s wave, carried into `level_1_layout.tscn`, at world x 480 after the Hacker has gone ([assault levels](../../../../docs/architecture/modules/assault_levels.md)); on Hard and Very Hard that tower is the `jammed_pair` preset's.
- **In the hub a jammer is a direct child of `EnemyContainer`, never of `TacticalSpace`:** the clearance sweeps of `test_sector_hub_patrol.gd` read a `BaseEnemy` in `TacticalSpace` as radius 0 and would skip its field (a row fails one there). Sweep C of that test covers both hub jammers.

### Tests

`tests/integration/test_jamming_structure.gd`, `tests/integration/test_jammer_link.gd` (the turret link), the jammer rows of `test_emp_blast_module.gd`, `test_missile_corvette.gd` (the downgrade), `tests/unit/test_hazard_field.gd` (`suppress`), `test_ph9_sprites.gd` (the art) and `test_sector_hub_patrol.gd` (the hub sweeps).

### Files

```text
jamming_structure/
├── ENEMY.md                          this file (all three variants)
├── jamming_structure.tscn / .gd      JammingStructure
├── jamming_structure_config.gd / .tres
└── jammer_field_art.gd               JammerFieldArt
sector_jammer/  sector_jammer.tscn + sector_jammer_config.tres
pulsed_jammer/  pulsed_jammer.tscn + pulsed_jammer_config.tres
```
