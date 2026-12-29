---
paths:
  - "assault/scenes/projectiles/**"
  - "assault/scenes/hazards/**"
  - "assault/scenes/structures/**"
  - "assault/scenes/player/weapons/**"
  - "global/hazards/**"
---

# Projectiles, hazards and structures

Who can hit whom and what can be shot down: [projectiles](../../docs/game/systems/projectiles.md). Enemy rounds and rockets:
[ROUNDS.md](../../assault/scenes/projectiles/enemy_bullet/ROUNDS.md), [ROCKETS.md](../../assault/scenes/projectiles/enemy_rockets/ROCKETS.md).

Read the document of the thing first: `HAZARD.md` or `STRUCTURE.md` beside it, [BEAMS.md](../../assault/scenes/projectiles/enemy_beams/BEAMS.md)
or [MINES.md](../../assault/scenes/projectiles/enemy_ordnance/mines/MINES.md).

- Every projectile has exactly one owner, a pool or itself:
  [ownership](../../docs/standards/gdscript.md#11-coupling-and-ownership).
- Player bullets are spawned through `WeaponBehavior._launch()`:
  [projectiles](../../docs/architecture/modules/assault.md#projectiles--bullet-pool).
- A target that deflects a shot answers `is_armored()` or `deflects_hit()`:
  [armour](../../docs/architecture/modules/global_combat.md#armour).
- A hazard is sampled by the body and never writes a ship's motion:
  [hazards](../../docs/architecture/modules/global_hazards.md#the-hazard-contract).
- A runtime hazard is attached deferred, through `spawn_into()`:
  [the hazard contract](../../docs/architecture/modules/global_hazards.md#the-hazard-contract).
- A beam has one clock, its owner's `tick()`: [owner contract](../../assault/scenes/projectiles/enemy_beams/BEAMS.md#the-owner-contract).
