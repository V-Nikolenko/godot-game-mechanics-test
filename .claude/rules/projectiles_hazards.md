---
paths:
  - "assault/scenes/projectiles/**"
  - "assault/scenes/hazards/**"
  - "assault/scenes/structures/**"
  - "assault/scenes/player/weapons/**"
  - "global/hazards/**"
---

# Projectiles, hazards and structures

Read the document of the thing first: `HAZARD.md` or `STRUCTURE.md` beside it, [BEAMS.md](../../assault/scenes/projectiles/enemy_beams/BEAMS.md)
or [MINES.md](../../assault/scenes/projectiles/enemy_ordnance/mines/MINES.md).

- Every projectile has exactly one owner, a pool or itself:
  [ownership](../../docs/standards/gdscript.md#11-coupling-and-ownership).
- Player bullets are spawned through `WeaponBehavior._launch()`:
  [projectiles](../../docs/architecture/modules/assault.md#projectiles--bullet-pool).
- A target that deflects a shot answers `is_armored()` or `deflects_hit()`:
  [armour](../../docs/architecture/modules/global.md#armour-that-deflects-bullets-but-breaks-to-rockets--armor_querygd-armor_plategd).
- A hazard is sampled by the body and never writes a ship's motion:
  [hazards](../../docs/architecture/modules/global.md#hazards--globalhazards-enemy-rework-phase-6).
- A runtime hazard is attached deferred, through `spawn_into()`:
  [hazards in Assault](../../docs/architecture/modules/assault.md#hazards).
- A beam has one clock, its owner's `tick()`: [owner contract](../../assault/scenes/projectiles/enemy_beams/BEAMS.md#the-owner-contract).
