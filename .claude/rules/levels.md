---
paths:
  - "assault/layout/**"
  - "assault/scenes/levels/**"
  - "assault/scenes/systems/**"
  - "addons/assault_layout/**"
---

# Levels, layouts and routes

Read [Levels are layouts](../../docs/architecture/modules/assault.md#levels-are-layouts--how-to-draw-one-phase-15-close) first.

- `@tool` code never instantiates an enemy scene: [scenes](../../docs/standards/gdscript.md#2-scenes-and-folders).
- Level time runs on physics ticks only: [the level clock](../../docs/architecture/modules/assault.md#the-level-clock-phase-15-t5).
- Wave and spawn offsets are design units; routes and layouts are view pixels:
  [data](../../docs/standards/gdscript.md#6-data-in-resources).
- A spawn for only some difficulties goes last in its wave, or Normal seeds move:
  [variants](../../docs/architecture/modules/assault.md#difficulty-variants-of-a-layout-and-the-mission-difficulty-phase-16-t10a).
- A new spawner of ships with brains seeds them and is listed in the determinism test:
  [the level clock](../../docs/architecture/modules/assault.md#the-level-clock-phase-15-t5).
- After a layout change, run `test_layout_lint.gd`:
  [lint](../../docs/architecture/modules/assault.md#layout-lint--layoutlint-lintissue-layoutbudget-phase-15-t8).
