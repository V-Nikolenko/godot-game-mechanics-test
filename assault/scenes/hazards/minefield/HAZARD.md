# Minefield — a placed, visible structure of mines with a warning beacon

**Status:** Implemented

A minefield is a cluster of placed mines marked by a blinking warning buoy; the mines hurt and are set off by enemies as well as by you. Keep out of the field yourself, or lure enemies into it.

**Concepts:** [mines](../../projectiles/enemy_ordnance/mines/MINES.md) · [hazards](../../../../docs/game/systems/hazards.md) · [projectiles](../../../../docs/game/systems/projectiles.md#friendly-fire) · [attack warnings](../../../../docs/game/systems/attack_warnings.md#other-signs) · [Mine Layer](../../enemies/mine_layer/ENEMY.md)

## Design

### Movement

In Open Space the field stands still. In Assault it moves itself down the play-field at a steady pace, so the mines scroll with the level.

### Who it affects

Every mine in the field is hostile to both sides: you set a mine off by coming near it, and so does an enemy ship that has no hazard avoidance or too little of it. A blast hurts everything in its circle. The field does not shoot and holds no enemy.

### Field or contact rule

The field holds mines of the mine family, placed in a ring, a grid, a scatter or by hand in the editor. The kinds are drawn from weights the field carries; with no weights set every mine is a plain proximity mine. A placed mine never fades by itself, whatever life its scene gives a laid mine. What each kind does is on [mines](../../projectiles/enemy_ordnance/mines/MINES.md). A drifting mine in a field only moves back and forth within a short leash of its place and never wanders off.

### Telegraph

A warning buoy blinks over the field and goes dark when the last mine is gone. Each mine then has its own warning when it is set off ([mines](../../projectiles/enemy_ordnance/mines/MINES.md)).

### How it ends

When the last mine is gone the beacon goes dark and the field frees itself a moment later. In Assault the field also leaves once every mine is below the play area, or after a fixed time.

### How it is destroyed

The field itself cannot be shot. A shot defuses a single mine in it, except a chain mine, which blows and sets off its neighbours ([mines](../../projectiles/enemy_ordnance/mines/MINES.md)).

### Enemies at a field

Enemies steer round a field by their own hazard avoidance ([hazards](../../../../docs/game/systems/hazards.md#how-enemies-avoid-hazards)). A ship with strong avoidance never sets a mine off; a weak one can graze it; a ship with none flies straight in, which is the lure. The measured distances are under Implementation › *What enemies do at a field*.

The Mine Layer is the field's mobile counterpart: it lays lines that behave as a field of laid mines ([Mine Layer](../../enemies/mine_layer/ENEMY.md)). In the hub a field is placed beside the battleground so that you can lure enemies into it.

## Stats

Mine values (watch radius, blast, warning, life) are on [mines](../../projectiles/enemy_ordnance/mines/MINES.md#stats).

| Property | Value | Setting |
|---|---|---|
| Pattern | RING by default (`AUTHORED`, `RING`, `GRID`, `SCATTER`) | `pattern` |
| Mines | 9 | `count` |
| Radius (RING, SCATTER) | 200 | `radius` |
| Cell spacing (GRID) | 110 | `spacing` |
| Seed | 0 = the fixed seed 1: an unseeded field is still the same every time | `rng_seed` |
| Variant weights | proximity 1.0; drifting, homing, chain, pulse, EMP 0. All 0 = proximity | `w_proximity`, `w_drifting`, `w_homing`, `w_chain`, `w_pulse`, `w_emp` |
| Hostility | ALL (hurts and is set off by both sides) | `hostility` (`EnemyMine.Hostility`) |
| Drift leash of a drifting mine | 120 | `drift_leash` |
| Assault drift speed | 60 | `assault_drift_speed` |
| Assault longest life | 40 s | `ASSAULT_MAX_LIFE` constant |
| Dark time before it frees itself | 1.0 s | `DARK_TIME` constant |
| Beacon blink | period 1.0 s, alpha 1.0 / 0.35, never painted into the art | `BLINK_PERIOD` constant in `minefield_beacon.gd` |
| Beacon sprite | `minefield_beacon.png`, 32 × 32 | `minefield.tscn` `Beacon/Sprite` |
| Hazard registered by each mine | kind `&"mine"`, radius 140, weight 1.0 | on [mines](../../projectiles/enemy_ordnance/mines/MINES.md#stats) |

The hub's field, set in `sector_hub.tscn`: RING, 9 mines on a 200 px circle, `rng_seed` 7, weights proximity 0.4 / chain 0.3 / drifting 0.15 / EMP 0.15, hostility ALL, at (3300, 560).

## Implementation

### Nodes

`minefield.tscn`, root `Minefield extends Node2D` (`minefield.gd`).

| Node | Role |
|---|---|
| `Mines` (`Node2D`) | Parent of every mine. AUTHORED fields have their `EnemyMine` children here. |
| `Beacon` (`MinefieldBeacon`) | The `minefield_beacon.png` buoy (a `Sprite` child) blinking at 1 Hz (alpha 1.0 / 0.35, never painted in); hidden when the last mine is gone. |

### How it works

- **Every mine the field holds** is `placed = true` with the field's hostility. The field never sets `placed_life`, so every mine keeps 0 and never fizzles, whatever `mine_life` its scene authors (`mine.tscn` authors 8.0 for the Bomber).
- **AUTHORED children are readied before the field**, so the field's `_ready()` sets `placed` / `hostility` on mines whose own `_ready()` already ran; they rely on the mine's deferred `_start_if_placed()` and launch-time mask. A child that is not an `EnemyMine` is a `push_error` and is ignored. Authored drifting mines keep their direction and leash and only get the field's where they have none.
- **Generated mines** draw their variant from the weights with the field's own seeded rng (position first, then variant, then a drift direction for a DRIFTING mine), so a seed builds the same field twice. A DRIFTING mine gets a random direction and `drift_leash`: it ping-pongs within the leash of its place and never wanders off.
- **Patterns:** `RING` (`count` mines on a circle of `radius`), `GRID` (`count` cells filled row by row, `spacing` apart, centred), `SCATTER` (`count` points in a disc of `radius`), `AUTHORED` (the editor-placed children).
- **Dark and gone:** when the last mine is gone the beacon goes dark; the field frees itself `DARK_TIME` later.
- **Open Space:** the field is still. **Assault** (an `assault_arena` provider exists): the field moves itself down at `assault_drift_speed` (the wreck precedent for scrolling), frees itself once every mine is below `EnemyWorld.projectile_world_rect()`, or after `ASSAULT_MAX_LIFE`. It sets `EnemyMine.carry_velocity` on its mines each tick, so the `HazardInfo` velocity is the drift and the avoidance stage leads a carried mine.

### Lifetime

`spawn_into(container, at)` spawns a field at run time (deferred, safe in a physics callback; a freed container frees the field). The mines free themselves; the field frees itself when it is dark for `DARK_TIME`, in Assault when every mine is below the world rect, or after `ASSAULT_MAX_LIFE`.

### How AI avoids it

Every mine reports `kind = &"mine"` to `Hazards` (see [global_hazards.md](../../../../docs/architecture/modules/global_hazards.md#the-hazard-contract)), so ships steer round them by their own avoidance. Unlike a wreck, a mine does not come from a death roll and is placed in the scene, not in the `HazardContainer`. Mines are never in group `enemies` and never scored.

#### What enemies do at a field

Measured (`test_minefield.gd`): avoidance >= 0.8 never sets it off (closest >= 140 px to a mine centre in both modes, a ship that flies *with* the Assault scroll). 0.6 skirts it at 96–130 px and can graze it with a large hull. The 0.5 Ram grazes it at 68–114 px. A ship with avoidance 0 flies straight in: that is the lure.

### Placement

- **Hub:** `sector_hub.tscn` → `TacticalSpace/Minefield` at (3300, 560), beside the battleground so the player can lure enemies in; its numbers are under Stats. Its `ext_resource` carries no hand-typed `uid`. `test_sector_hub_patrol.gd` includes `Minefield` in `_element_radius()` as `radius + (drift_leash if w_drifting > 0) + the PROXIMITY trigger_radius` (200 + 120 + 80 = 400), so the clearance sweep covers it (field to the Mine Layer group 585.6 px, to the Gatling group 775.1 px; a row shows the sweep rejects a field planted on the layer's anchor), and a 60 s hand-ticked row keeps all nine mines placed, ALL, registered and un-fizzled — including the `mine.tscn` ones that author an 8 s life for the Bomber.
- **Assault levels:** none place one. The scene already works in the Assault harness (drift, world-rect cleanup, the 40 s cap) and is proven there.
- **Mine count and hub cost:** about +1.8 ms of script time per frame on the full hub for the Mine Layer, its idle, nine mines and their registrations (headless, no rendering, approximate).

### Files

```text
minefield/
├── HAZARD.md            ← this file
├── minefield.tscn
├── minefield.gd         Minefield
└── minefield_beacon.gd  MinefieldBeacon
```

### Tests

`tests/integration/test_minefield.gd` (pattern geometry, seeds, weights, AUTHORED ready-order boundary, 60 s no-fizzle, drifting leash, beacon, spawn, Assault drift / world-rect / 40 s, and both modes at 8x real physics) and a registry row in `tests/unit/test_hazards.gd`.
