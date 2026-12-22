# Enemy rework, phase 15: Assault migration to spawn layouts and corridor-constrained AI — completion report

Epic `cmug256uq0059m52wv34kmb52`. Plan: `docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md` (revision 8; reviews in `4-review.md`). Per-task deviations: `docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md` -> *Phase 15 - as built* and the *Phase 15, built in tN* notes. t20b's row-by-row retirement map: `docs/plans/cmxw5vw4w0043pk2xvedjlze6/5-retirement-map.md`.

## What was built

| Task | What shipped | Key files |
|---|---|---|
| t1 | Level 1 AI replay gates retired (gate room, F = 44.6 s) | tests |
| t2 | Route data and math: `EnemyRoute`, `RouteStop`, `RouteCue`, `RouteTimeline` | `assault/scenes/systems/routes/` |
| t3 | `RouteFollower`, `AssaultFrame`, shake-free view rect | `route_follower.gd` |
| t4 | Cues and `RouteActions` base | `route_actions.gd` |
| t5 | Physics-tick level clock, seeded spawns, lasers hit only the player | `wave_manager.gd`, `level_director.gd` |
| t6 | Route spawning: mirror, train, formation, `live_spawn()` | `wave_manager.gd`, `wave_builder.gd` |
| t7 | Layout scenes and `LayoutCompiler` (`@tool`) | `assault/layout/` |
| t8 | `LayoutLint` L1-L13, `LayoutBudget` | `assault/layout/` |
| t9 | Timeline dock and `LayoutTimelineModel` | `addons/assault_layout/` |
| t10 | Asteroids, allies, Bonus Drone on routes | |
| t11-t17 | Route actions per family: fighter / Gatling, drones / ram, sniper, bomber / mine layer / corvette, heavy gunship / hacker / support, twin / tender, carrier | `*_route_actions.gd` |
| t18 | Boss escorts on drawn routes | `reinforcement_bay.gd` |
| t19 | 23 route templates | `assault/layout/templates/` |
| t20a / t20b | Level 1 as a layout; director plays it; old AI gates retired row by row | `level_1_layout.tscn`, `level_1_director.gd` |
| t21 | The three §20 patterns authored | `level_1_layout.tscn`, `test_level1_patterns.gd` |
| t22 | Determinism gate | `test_assault_determinism.gd` |
| t23 | Old mover, movement types, rail fallbacks, level 2 deleted | `test_no_rails.gd` |
| t24 | Explicit `BulletPool` container | `bullet_pool.gd` |
| t25 | Enemy projectile lifetime sweep | `test_enemy_projectile_lifetime_sweep.gd` |
| t26 | Docs and this dossier | CLAUDE.md, assault.md, enemy-roster.md, ENEMY.md files, tests/README.md |

## How it was verified
- Final `bash /agent/verify.sh`: GATE PASS; `scripts/gate-time.sh`: 4034 tests, all passing, GUT `Time` 198.0 s (ceiling 240 s, phase line 237 s), output 455 KB of 1 MiB.
- Gates by name: `test_route_follower`, `test_route_cues`, `test_level_clock`, `test_route_spawning`, `test_layout_compiler`, `test_layout_lint` (sweeps every layout, zero errors), `test_layout_timeline_model`, `test_route_actions_*`, `test_route_templates`, `test_level1_layout_play`, `test_layout_boss_tails`, `test_level1_patterns`, `test_assault_determinism`, `test_no_rails`, `test_bullet_pool_container`, `test_enemy_projectile_lifetime_sweep`.
- The gate cannot see feel, readability or the editor.

## Decisions and course changes
The owner's review of the first plan reversed its direction: Assault is strict, editor-authored routes, not AI under a corridor constraint (revisions 6-8). Assault squad messages, role formations and the corridor AI were dropped for Assault; the brains' Assault code stays, unused (Phase 17 decides). The "no ENEMIES_CLEARED section spawns X" bans became "only if it provably clears". The fighters do not cross during the snipers' second stop as §2.22 worded it (t21). The 8 spill-over rows have no error-level replacement (L12 only warns).

## Numbers
Gate time: start 233.82 s (Phase 14 close); t1 brought it to about 190 s, t20b removed about 20 s, close 198.0 s. Route speeds, holds, the carrier hold at view y 120, fighter lanes at view y 560-580 and the template shapes are judgement starting values.

## Known gaps
- **The editor timeline dock and every editor drawing (frame, ticks, stops, cues, ghost) were never seen by anyone**; only the headless model is tested (`scripts/check-editor-plugin.sh` is a manual smoke).
- **The default routes and all of level 1's routes were never played**: nothing says they feel fair, readable or fun; lint and replays check rules, not play.
- The 379 L9 laser-crossing and 39 L12 warnings in level 1 are not fixed.
- The brains' Assault code is unused by levels but kept.
- Only level 1 exists as a layout.
- A single GUT file that loads `level_1_layout.tscn` before `score_tracker.gd` reports a leak at exit (pre-existing; the full suite is clean).

## Links
Plans: `docs/plans/cmug256uq0059m52wv34kmb52/`, `docs/plans/cmxw5vw4w0043pk2xvedjlze6/`. Epic id `cmug256uq0059m52wv34kmb52`.
