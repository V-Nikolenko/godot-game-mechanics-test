# EMP Zone — the neutral pulse area

**Status:** Implemented

The EMP zone is a placed, neutral area that arms with a shrinking ring and then pulses an EMP on everyone inside it: you, enemies and seeking rockets alike. It hurts nothing; leave before the ring closes, or lure enemies into it.

**Concepts:** [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md) · [hazards](../../../../docs/game/systems/hazards.md) · [attack warnings](../../../../docs/game/systems/attack_warnings.md)

## Design

### Movement

None: the zone stands where it is placed.

### Who it affects

Everyone inside the area: the player, every enemy that answers EMP, and seeking rockets of both sides. Enemies that do not answer EMP (most structures) are ignored. It is not an enemy and it does no damage. What an EMP does to each of them is on [jamming and EMP](../../../../docs/game/systems/jamming_and_emp.md).

### Field or contact rule

Once per cycle the zone fires one EMP on everything within its reach, measured to the centre of the thing. Your abilities are locked and your boost refused, an answering enemy halts and cannot attack but stays shootable, and the guidance of seeking rockets is jammed.

### Telegraph

A dim thin ring marks the area while it is quiet. As the pulse arms, a ring contracts from the full radius inward with a brightening glow: the time it takes to close is the counterplay, since you can leave before it closes. At the pulse a ring expands from the centre. A small beacon marks the centre.

### How it ends

It is permanent: it lasts as long as it stands in its scene, and freeing it frees its footprint.

### How it is destroyed

It cannot be shot or destroyed.

### Enemies at a zone

Enemies steer round it while it arms or pulses, and stop steering round it while it is quiet ([hazards](../../../../docs/game/systems/hazards.md#how-enemies-avoid-hazards)).

## Stats

| Property | Value | Setting |
|---|---|---|
| Radius | 260 px: the pulse reach (centre-distance `<=`), the avoidance footprint and the drawn ring | `Field.radius` in `emp_zone.tscn` |
| Field kind | `&"emp_zone"` | `Field.kind` |
| Avoidance weight | 0.6 while TELEGRAPH or ACTIVE, 0 while QUIET | `Field.avoid_weight` (the `HazardField` rule) |
| Cycle | arm 1.0 s / pulse 0.25 s / quiet 4.75 s: one pulse per 6 s, on the TELEGRAPH → ACTIVE edge | `cycle_telegraph`, `cycle_active`, `cycle_quiet` |
| EMP length | 2.0 s: the lock and boost refusal on the player; the halt and no-attack window on an answering enemy | `emp_seconds` in `emp_zone.gd` |
| Pull, swirl, penalty, stress, `disables_abilities` | none: the lock comes from the EMP itself | — |
| Armed ring | contracts from the radius to 0.6 · the radius | `ARMED_SCALE` in `emp_zone_art.gd` |
| Quiet ring colour | (0.65, 0.88, 1.0, 0.22) | `QUIET_COLOR` |
| Beacon | `emp_zone_beacon.png`, 32 × 32, neutral grey / blue-white | `Beacon` `Sprite2D` in `emp_zone.tscn` |

## Implementation

### Nodes

`emp_zone.tscn` — `EmpZone` (`emp_zone.gd`, a plain `Node2D`) + a `Beacon` `Sprite2D` + a child `Field` (a `HazardField`) + `Field/Art` (`emp_zone_art.gd`, `EmpZoneArt`, code-drawn). The rings stay code-drawn; the beacon sprite is the only art file (gate `test_ph9_sprites.gd`).

### How it works

- **Composition, not a `HazardField` subclass** (the jammer's shape). `EmpZone` connects `Field.phase_changed`; on each change TO ACTIVE it makes exactly one `EmpPulse.emit(tree, global_position, radius, emp_seconds, self, TARGET_ALL)`. The field registers itself in its own `_enter_tree()` and unregisters in `_exit_tree()`, so freeing the zone frees the footprint.
- **TARGET_ALL** = the player (`apply_emp`: ability lock + boost refusal, `emp_changed`), every `enemies` node that answers `answers_emp()` (halted, brain not ticked, still shootable), and seeking rockets of both sides (guidance jammed). Enemies that do not answer (most structures) are ignored.
- **Look (`EmpZoneArt`).** QUIET a dim 1 px ring at `radius`; TELEGRAPH a ring contracting from `radius` to 0.6 · `radius` with brightening alpha; ACTIVE an `EmpRing` expanding from the centre.

### Lifetime

Scene-placed only. Never spawned at runtime, and never in an Assault level (lint `no_emp_in_assault`, `test_layout_lint.gd`).

### How AI avoids it

The field registers a footprint with `avoid_weight` 0.6 while it arms or pulses and 0 while quiet, so enemies steer round it only then.

### Placement

The hub places one `EmpZone` in `TacticalSpace` at (3100, 2300), radius 260; it keeps ≥ 500 px (edge to edge) from both jammer fields ([placed sites](../../../../docs/architecture/modules/open_space.md#placed-sites)). The hub sweep reads it as radius 260 through `test_sector_hub_patrol.gd::_element_radius()`: **a hazard placed in `TacticalSpace` must be readable by that function, or the sweep sees radius 0** ([the hub clearance check](../../../../tests/README.md#the-hub-clearance-check)).

### Files

```text
emp_zone/
├── HAZARD.md        this file
├── emp_zone.tscn    EmpZone + Beacon + Field + Art
├── emp_zone.gd      EmpZone: the one pulse per ACTIVE edge
└── emp_zone_art.gd  EmpZoneArt: the rings
```

### Tests

`tests/integration/test_emp_zone.gd` (both harnesses for the enemy rows, both real player scenes for the lock row): the scene and its numbers, the hub sweep helper reading the zone as 260, the player at the edge and one pixel outside, an enemy inside (still shootable), a homing rocket losing guidance, exactly one pulse per cycle, the avoid weight per phase, a Fighter bending round a zone, freeing the zone unregistering its field, and a jammer inside going quiet for the pulse. The `_element_radius()` sweep is also run by `test_sector_hub_patrol.gd`.
