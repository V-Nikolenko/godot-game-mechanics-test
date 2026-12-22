# Enemy rework, phase 15: Assault migration to spawn layouts and corridor-constrained AI — PRD

## The ask
Phase 15 of 20. Migrate every Assault spawn off the old path movement, retire `EnemyPathMover`, scrap camera-edge despawning in Assault, give every enemy projectile a world-aware lifetime, remove the camera / `WORLD_SCALE` coupling left in Assault, make `BulletPool`'s container explicit, and deliver the §20 Assault patterns (sniper leaves and re-enters with fighters low, carrier you fly under, ram that leads the player). Scope: `ENEMIES_OPEN_SPACE_REWORK_IDEAS.md` §20, §34, §35, §17, §38, §12, §31, §41 Phase 7 and ENEMIES.md Part 1 §7.

**Original idea:** "Analyze the files with ideas, add improvements to it if you have any great ideas, research and create a plan to implement ALL those ideas ..."

**Owner's note on the plan (CHANGES_REQUESTED, verbatim):** "I think I want to have a bit different wave builder. Maybe with an ability to put eveyrhing on the godot ui, with paths to draw and timer setup. I want level to be strict and all enemies to move in strict paths between each paths, so players can replay levels and improve their skills. Dynamic movement is great for open space and you did great job, but for scrolling shooter we need predictability and strict movement rules"

The plan was rewritten around that: 30 tasks (t1-t26 incl. t20a/t20b), titles in the epic's task list.

## Player-facing goal
Assault levels are strict and replayable: the same level and the same player track give the same enemies, shots and timing every run. Open Space keeps the dynamic AI.

## Scope
In: routes, cues and per-family actions, the physics-tick level clock, the layout scenes and compiler, the lint, the editor dock, route templates, level 1 as a layout with the three §20 patterns, a determinism gate, deletion of the old mover, explicit `BulletPool` container, projectile lifetime sweep.
Out: Assault squad messages and role formations (dropped for Assault, kept in Open Space); deleting the brains' unused Assault code (Phase 17); levels other than level 1 (level 2 was deleted); difficulty tiers (Phase 16).

## Constraints
Godot 4.6; view frame 1280x720; route points in view pixels, no `WORLD_SCALE` in new code; gate GUT time <= 240 s; every old gate stays green except those the plan sanctions.

## Open questions at the time
Whether Assault keeps AI (resolved by the owner's note: no, strict routes). Whether a boss may stay on its own logic (yes, `LayoutMotion.OWN`, lint L7 allowlist). How old level-1 gates are replaced (rule by rule, `docs/plans/cmxw5vw4w0043pk2xvedjlze6/5-retirement-map.md`).
