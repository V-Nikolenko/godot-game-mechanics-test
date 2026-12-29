---
paths:
  - "assault/scenes/enemies/**"
  - "global/enemy_ai/**"
  - "global/boss/**"
---

# Enemies and bosses

Read the `ENEMY.md` beside the scene first; shared AI is in [global_enemy_ai.md](../../docs/architecture/modules/global_enemy_ai.md), boss parts in [global_combat.md](../../docs/architecture/modules/global_combat.md).

Rules of play: [enemy behaviour](../../docs/game/systems/enemy_behaviour.md), [squads](../../docs/game/systems/squads.md), [boss phases](../../docs/game/systems/boss_phases.md), [destructible parts](../../docs/game/systems/destructible_parts.md), [health and armour](../../docs/game/systems/health_and_armour.md), [difficulty](../../docs/game/systems/difficulty.md).

- A new enemy scene owes several entries: [What a new enemy owes](../../tests/README.md#what-a-new-enemy-owes).
- Only `EnemyMover` moves a brain-driven ship; a brain requests:
  [coupling](../../docs/standards/gdscript.md#11-coupling-and-ownership).
- A brain acts only in its `tick()`, on the physics step: [Enemy AI](../../docs/architecture/modules/global_enemy_ai.md#enemy-ai).
- A changed behaviour or number also goes into the `ENEMY.md`: [homes](../../docs/standards/documentation.md#1-before-you-write).
- On a variant scene, a test calls `privatise_config()` before it writes a config field:
  [difficulty in tests](../../tests/README.md#difficulty-in-tests).
- A ship whose mines or rockets outlive it stays out of `ENEMIES_CLEARED` sections:
  [quick rules](../../docs/enemy-roster.md#quick-rules).
