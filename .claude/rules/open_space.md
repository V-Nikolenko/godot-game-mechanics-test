---
paths:
  - "open_space/**"
---

# Open Space

Read [the hub and its encounters](../../docs/architecture/modules/open_space.md#33-enemies-in-the-hub)
(section 3.3) first; the rules of play are in [encounters](../../docs/game/systems/encounters.md), [squads](../../docs/game/systems/squads.md) and [enemy behaviour](../../docs/game/systems/enemy_behaviour.md).

- Only `EncounterDirector` cleanup removes a living enemy (the Salvage Drone also warps itself out); never cull by camera or
  distance: [cleanup and respawn](../../docs/architecture/modules/open_space.md#cleanup-and-respawn).
- Ships stay flat in `EnemyContainer`; an encounter is only a registry:
  [the encounter director](../../docs/architecture/modules/open_space.md#the-encounter-director).
- `ShipTurnController` is the only writer of the ship's `rotation`:
  [steering](../../docs/architecture/modules/open_space.md#321-steering--shipturncontroller).
- One line in the project reads the mouse; keep it that way:
  [steering](../../docs/architecture/modules/open_space.md#321-steering--shipturncontroller).
- A new object in the hub needs `test_sector_hub_patrol.gd`:
  [adding to the hub](../../docs/architecture/modules/open_space.md#adding-something-to-the-hub).
