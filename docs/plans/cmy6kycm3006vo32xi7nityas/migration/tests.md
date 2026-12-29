# Migration record: tests (t11)

Source: `CLAUDE.md` and `docs/architecture/PROJECT.md` at `1142efbe`. Lines 285-441, 463-473 and 487-520 of `CLAUDE.md`,
and the *Testing* bullet of `PROJECT.md` (lines 346-417, second table).

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 285-287 | **Tests are GUT, in `tests/`** | already there | tests/README.md → tests/ |
| 287-289 | The suite is almost entirely **characterization** | already there | tests/README.md → These are characterization tests |
| 289-294 | `tests/integration/test_resource_uid_integrity.gd`, an invariant | already there | tests/README.md → The exceptions |
| 295-297 | `tests/integration/test_suite_integrity.gd`, which asserts | already there | tests/README.md → The exceptions |
| 298-301 | `tests/integration/test_gut_local_patches.gd` | already there | tests/README.md → The exceptions |
| 302-305 | `tests/integration/test_project_load_integrity.gd` | already there | tests/README.md → The exceptions |
| 306-307 | and the boss family | already there | tests/README.md → The exceptions |
| 308-312 | plus the boss-machinery and fortress gates | merged | tests/README.md → The exceptions; global_combat.md → Boss phase ladder |
| 313 | and the Dreadnought family (Phase 12) | merged | dreadnought/ENEMY.md → Tests; tests/README.md → The exceptions |
| 314 | (the space station's own files were retired | already there | tests/README.md → The exceptions |
| 315-318 | which cover new code and so | already there | tests/README.md → The exceptions |
| 318-320 | `tests/integration/test_module_unlock_sources.gd` is a second | already there | tests/README.md → The exceptions |
| 320-321 | `tests/integration/test_module_list_lock.gd` | already there | tests/README.md → The ship module unlock gate |
| 322-327 | `tests/integration/test_weapon_unlock_sources.gd` is | already there | tests/README.md → The weapon-mode unlock gate |
| 327-331 | Two of its cases go past placement | already there | tests/README.md → The weapon-mode unlock gate |
| 331-332 | It also asserts every mode `.tres` sets | already there | assault.md → GUI |
| 333-339 | `tests/integration/test_enemy_contact_damage.gd` is a third | merged | tests/README.md → The exceptions |
| 340-347 | `tests/integration/test_contact_hitbox_geometry.gd` is a fourth | already there | tests/README.md → The exceptions |
| 348-354 | `tests/integration/test_enemy_hurtbox_geometry.gd` is a fifth | already there | tests/README.md → The exceptions |
| 355-363 | `tests/integration/test_player_bullet_lifetime.gd` is a sixth | already there | tests/README.md → The exceptions; tests/README.md → Coverage today; tests/README.md → House rules |
| 364-366 | `tests/integration/test_level_director_polling.gd` is a seventh | already there | tests/README.md → The exceptions |
| 366 | That last one is the reason it exists | already there | tests/README.md → Traps the boss tests had to work around |
| 367-369 | `SceneTreeTimer` on every early return, and a leak | wrong | `/agent/verify.sh` step 3 greps the GUT output for leaked objects and fails (`GATE FAIL: the GUT run leaked objects at exit`), so a leaking suite does not pass |
| 369-371 | `GATE PASS` on a leaking suite | merged | tests/README.md → Checking for leaks |
| 372-376 | `tests/integration/test_entity_sprite_transparency.gd` is an eighth | already there | tests/README.md → Coverage today |
| 377-380 | `--import` loads no `.tscn` | already there | tests/README.md → Coverage today |
| 380-382 | textures and four of its five roots | merged | tests/README.md → Coverage today |
| 383-390 | `tests/integration/test_sprite_readability.gd` (Phase 17) | merged | tests/README.md → Coverage today |
| 391-398 | `tests/integration/test_config_instance_isolation.gd` is a ninth | merged | tests/README.md → The exceptions; global.md → per-instance config resources |
| 399-404 | `tests/integration/test_signal_emit_arity.gd` is a tenth | already there | tests/README.md → House rules learned the hard way |
| 404-409 | every **self-emit** (`name.emit(...)` | already there | tests/README.md → House rules learned the hard way |
| 410-418 | `tests/integration/test_ship_rotation_single_writer.gd` | already there | tests/README.md → The ship-rotation single-writer gate |
| 419-424 | `tests/integration/test_enemy_mover_single_writer.gd` | already there | tests/README.md → The enemy-mover single-writer gate |
| 425 | fires. A `RouteFollower` is the only override | already there | assault_routes.md → Flying a route |
| 426-433 | `tests/integration/test_collision_layer_names.gd` | moved | tests/README.md → The exceptions; global_combat.md → CollisionLayers |
| 434-441 | `tests/integration/test_enemy_contact_damage.gd::test_every | merged | tests/README.md → The exceptions |
| 463-470 | `tests/integration/test_enemy_bullet_lifetime.gd` is an eighteenth | merged | enemy-roster.md → Enemy Rounds |
| 470-473 | 18 s / 2400 px caps proves the sweep can reject | merged | enemy-roster.md → Enemy Rounds |
| 487-488 | **Every Phase 4 specialist also had an attack-in-budget row** | history | docs/epics-done/cmug256uq0059m52wv34kmb52 (the Sniper and Ram rows retired with the old director) |
| 488-489 | `test_bomber.gd`); what remains of them is | merged | bomber/ENEMY.md → Tests |
| 489 | Level 1's specialists fly routes and attack on cues | already there | assault_levels.md → How to draw a level |
| 489-493 | Behaviour | merged | tests/README.md → These are characterization tests |
| 494 | **Guided rockets go round cover (Phase 19 t5):** | already there | global_enemy_ai.md → Going round cover |
| 494 | and a DUMB rocket or submunition still dies on it | merged | enemy-roster.md → Enemy rockets |
| 494 | `RocketBatteryMount.pick_kind()` (only with | already there | global_enemy_ai.md → Going round cover; missile_corvette/ENEMY.md → Behaviour |
| 494 | A test that counts draws must run | moved | missile_corvette/ENEMY.md → Tests |
| 494 | Gates `tests/unit/test_cover_detour.gd` | already there | global_enemy_ai.md → Going round cover |
| 494 | (launch a ring at once | moved | enemy-roster.md → Enemy rockets |
| 494 | A wreck placed outside the Assault world rect | moved | wreck/HAZARD.md → Lifetime |
| 495-501 | The Phase 5 enemy rockets (`EnemyRocket` | merged | enemy-roster.md → Enemy rockets |
| 502 | `tests/integration/test_missile_corvette.gd` (t7) covers | moved | missile_corvette/ENEMY.md → Tests |
| 502 | t8 adds the fight, hand-ticked in both harnesses | moved | missile_corvette/ENEMY.md → Tests |
| 503 | `tests/integration/test_support_ship.gd` (t10) covers | merged | support_ship/ENEMY.md → Tests |
| 503 | t11 adds the ward rows | merged | support_ship/ENEMY.md → Tests |
| 504-506 | The Phase 5 shield, tow and view gates | merged | global_combat.md → Enemy shields |
| 506-507 | `tests/integration/test_base_enemy.gd` | already there | global_enemy_ai.md → Ally hooks |
| 508 | `tests/unit/test_enemy_world.gd` | moved | global_enemy_ai.md → view_rect(tree) |
| 509 | Their level-1 pins and deadline rows were retired | history | docs/epics-done/cmug256uq0059m52wv34kmb52 |
| 509-510 | `scripts/gate-time.sh` times the three gate steps | already there | tests/README.md → Gate time |
| 511-513 | The Phase 3 behaviour specs for the Fighter | merged | tests/README.md → These are characterization tests |
| 514-516 | A few characterization files also carry | merged | tests/README.md → These are characterization tests |
| 517-520 | **Read [`tests/README.md`](tests/README.md) before writing a | moved | tests/README.md → Before you write a test |

## The *Testing* bullet of `PROJECT.md`

The bullet is deleted. `## Conventions` links to `tests/README.md` instead. One other bullet there pointed at "the
sprite-transparency gate below"; it now links to the guide.

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| P346-417 | GUT 9.7.1, vendored in `addons/gut/`, enabled | merged | tests/README.md → tests/ |
| P346-417 | Tests live in `tests/` and run headless | already there | tests/README.md → tests/ |
| P346-417 | The suite is almost entirely characterization | already there | tests/README.md → These are characterization tests |
| P346-417 | the integrity tests: UID, suite, GUT patches, project load | already there | tests/README.md → The exceptions |
| P346-417 | `test_enemy_contact_damage.gd` and `test_contact_hitbox_geometry.gd` | already there | tests/README.md → The exceptions |
| P346-417 | `test_entity_sprite_transparency.gd` and `test_sprite_readability.gd` | already there | tests/README.md → Coverage today |
| P346-417 | `test_enemy_hurtbox_geometry.gd` and `test_player_bullet_lifetime.gd` | already there | tests/README.md → The exceptions |
| P346-417 | `test_config_instance_isolation.gd` | moved | tests/README.md → The exceptions |
| P346-417 | `test_signal_emit_arity.gd` | already there | tests/README.md → House rules learned the hard way |
| P346-417 | `test_collision_layer_names.gd` | moved | tests/README.md → The exceptions |
| P346-417 | the Phase 17 roster gates | already there | tests/README.md → What a new enemy owes |
| P346-417 | the boss family and `test_enemy_mover_single_writer.gd` | already there | tests/README.md → The exceptions; tests/README.md → The enemy-mover single-writer gate |
| P346-417 | The Phase 4 specialist gates and the intent tests | moved | tests/README.md → These are characterization tests |
| P346-417 | Level 1's spawns are checked by layout lint rules | already there | assault_levels.md → Layout lint |
| P346-417 | Read `tests/README.md` before adding a test | moved | tests/README.md → Before you write a test |

## Statements corrected

The gate fails on leaked objects. These said or suggested that it stays green: `tests/README.md` (the
`_wait_for_child_exit_or_timeout()` paragraph, *The leak trap has a second half*, *Checking for leaks*), the header of
`scripts/check-test-leaks.sh`, and the comments of `tests/unit/test_ship_turn_controller.gd` and
`tests/integration/test_level_1_sequence.gd`.

Corrected on the pages edited, after a check against the code:

- `tests/README.md`: `LevelDirector` waits count physics time, not wall time; all three roster files have a completeness
  guard; structures and the Salvage Drone also have no contact `HitBox`.
- `global.md`: enemy shields are shipped (the old sentence said none was), and more than the Support Ship reads
  `EnemyWorld.view_rect()`.

## Names the `names` command still prints

Each of these facts is in a living document; only the spelling differs.

| Name | Why |
|---|---|
| `Object.get_signal_list()` | how the declared arity can be read; told in the header of `test_signal_emit_arity.gd`, the guide tells the rule |
| `max_distance / the slowest speed any shooter fires it at` | `enemy-roster.md` → *Enemy Rounds* writes it as `max_distance / slowest speed any shooter fires it at` |
| `name.emit(...)` | `tests/README.md` → *House rules* says "self-emitted" signal |
| `tests/**/test_*.gd` | `tests/README.md` → *The exceptions* writes it as a walk of `res://tests` for `test_*.gd` |
| `tests/integration/test_resource_uid_integrity.gd` | `tests/README.md` writes `integration/...` |
| `tests/integration/test_suite_integrity.gd` | `tests/README.md` writes `integration/...` |
| `tests/integration/test_collision_layer_names.gd` | `tests/README.md` writes `integration/...` |
| `tests/integration/test_module_list_lock.gd` | `tests/README.md` writes `integration/...` |
| `tests/integration/test_ship_rotation_single_writer.gd` | `tests/README.md` writes `integration/...` |
| `tests/unit/test_sprite_edge.gd` | `tests/README.md` writes `unit/...` |
| `tests/integration/test_enemy_contact_damage.gd::test_every_baseenemy_scene_is_in_the_roster` | `tests/README.md` names the file and the test apart |
| `tests/integration/test_contact_hitbox_geometry.gd::test_every_baseenemy_scene_is_in_the_roster` | the same |
| `tests/integration/test_enemy_hurtbox_geometry.gd::test_every_enemy_scene_is_in_the_roster` | the same |
