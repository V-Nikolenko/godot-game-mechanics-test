---
paths:
  - "assault/layout/**"
  - "assault/scenes/levels/**"
  - "assault/scenes/systems/**"
  - "addons/assault_layout/**"
---

# Levels, layouts and routes

Read [How to draw a level](../../docs/architecture/modules/assault_levels.md#how-to-draw-a-level) first.

- `@tool` code never instantiates an enemy scene: [scenes](../../docs/standards/gdscript.md#2-scenes-and-folders).
- Level time runs on physics ticks only: [the level clock](../../docs/architecture/modules/assault_levels.md#the-level-clock).
- Wave and spawn offsets are design units; routes and layouts are view pixels:
  [data](../../docs/standards/gdscript.md#6-data-in-resources).
- A spawn for only some difficulties goes last in its wave, or Normal seeds move:
  [variants](../../docs/architecture/modules/assault_levels.md#difficulty-variants).
- A new spawner of ships with brains seeds them and is listed in the determinism test:
  [the level clock](../../docs/architecture/modules/assault_levels.md#the-level-clock).
- After a layout change, run `test_layout_lint.gd`:
  [lint](../../docs/architecture/modules/assault_levels.md#layout-lint).
