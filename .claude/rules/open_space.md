---
paths:
  - "open_space/**"
---

# Open Space

Read [the hub and its encounters](../../docs/architecture/modules/open_space.md#33-ambient-patrol--swarm-drone-squad-razor-drone-fighter-pair-gatling-pair-sniper-bomber-ram-corvette-missile-corvette-support-ship-mine-layer-laser-tender-twin-laser-drone-pair-and-the-defended-derelict-site)
(section 3.3) first.

- Only `EncounterDirector` cleanup removes a living enemy (the Salvage Drone also warps itself out); never cull by camera or
  distance: [section 3.3](../../docs/architecture/modules/open_space.md#33-ambient-patrol--swarm-drone-squad-razor-drone-fighter-pair-gatling-pair-sniper-bomber-ram-corvette-missile-corvette-support-ship-mine-layer-laser-tender-twin-laser-drone-pair-and-the-defended-derelict-site).
- Ships stay flat in `EnemyContainer`; an encounter is only a registry:
  [section 3.3](../../docs/architecture/modules/open_space.md#33-ambient-patrol--swarm-drone-squad-razor-drone-fighter-pair-gatling-pair-sniper-bomber-ram-corvette-missile-corvette-support-ship-mine-layer-laser-tender-twin-laser-drone-pair-and-the-defended-derelict-site).
- `ShipTurnController` is the only writer of the ship's `rotation`:
  [steering](../../docs/architecture/modules/open_space.md#321-steering--shipturncontroller).
- One line in the project reads the mouse; keep it that way:
  [steering](../../docs/architecture/modules/open_space.md#321-steering--shipturncontroller).
- A new object in the hub needs `test_sector_hub_patrol.gd`:
  [adding to the hub](../../docs/architecture/modules/open_space.md#33-ambient-patrol--swarm-drone-squad-razor-drone-fighter-pair-gatling-pair-sniper-bomber-ram-corvette-missile-corvette-support-ship-mine-layer-laser-tender-twin-laser-drone-pair-and-the-defended-derelict-site).
