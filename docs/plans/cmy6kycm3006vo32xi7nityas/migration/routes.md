# Migration record: enemy routes, cues and the level clock (t8)

Source: `CLAUDE.md` at commit `1142efbe`. `CLAUDE.md` itself is not edited by this task. Phase numbers, task keys and owner-choice
numbers inside a passage are history: the dossier `docs/epics-done/cmug256uq0059m52wv34kmb52/` has them.

## Route ships and cues

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 255 | **Assault route ships (Phase 15 t3):** | already there | assault_routes.md → Flying a route |
| 255 | `ArenaCamera.enemy_view_rect()` excludes camera shake | already there | assault.md → Enemy AI in Assault; assault_routes.md → Flying a route |
| 255 | **Cues (t4):** a route ship acts only | already there | assault_routes.md → Cues and route actions |

## The level clock

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 256 | **Assault level time runs on physics ticks | already there | assault_levels.md → The level clock |
| 256 | Level lasers set `LaserRay.physics_clock` | already there | assault.md → Hazards; assault_levels.md → The level clock |
| 256 | Every wave spawn is stamped before | already there | assault_levels.md → Spawning |
| 256 | A test awaiting a director wait | already there | tests/README.md → House rules |

## The old mover, route spawns, things that are not enemies

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 257 | **The old path mover is deleted | already there | assault_levels.md → The old path mover is gone |
| 258 | **Waves spawn route ships (Phase 15 t6).** | already there | assault_routes.md → Route spawning |
| 259 | **Asteroids, allies and the Bonus Drone fly routes | already there | assault_routes.md → Asteroids, allies and the Bonus Drone |

## Boss escorts must fire soon after launch

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 474-477 | `tests/integration/test_fortress_reinforcements.gd | merged | space_fortress/ENEMY.md → Reinforcements |
| 477-479 | gate. A route | already there | assault_routes.md → Cues and route actions |

## Ships on cue

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 480 | **Dashes and charges on a route | already there | assault_routes.md → Cues and route actions; ram_corvette/ENEMY.md → Route charge; swarm_drone/ENEMY.md → Route dash |
| 481 | **Ordnance on cue (Phase 15 t14):** | merged | assault_routes.md → Cues and route actions; bomber/ENEMY.md → Behaviour |
| 482 | **Heavy hulls on cue (Phase 15 t15):** | already there | assault_routes.md → Cues and route actions; heavy_gunship/ENEMY.md → On an Assault route; hacker_frigate/ENEMY.md → On an Assault route |
| 483 | **Twin pairs and the tender on cue | already there | assault_routes.md → Cues and route actions; twin_laser_drone/ENEMY.md → On an Assault route; laser_tender/ENEMY.md → On an Assault route |
| 483 | **`laser_tender.gd` names neither | moved | assault_routes.md → Three script cycles stay open; laser_tender/ENEMY.md → On an Assault route |
| 483 | Lint L8 sums `RouteActions.cue_tail | already there | assault_routes.md → Cues and route actions |
| 484 | **The Carrier on cue (Phase 15 t17):** | already there | assault_routes.md → Cues and route actions; carrier/ENEMY.md → On an Assault route |
| 484 | **`carrier_hangars.gd` / `carrier.gd` name neither | moved | assault_routes.md → Three script cycles stay open |
| 484 | Carrier spawns use `WORLD_X_VIEW_Y` | already there | carrier/ENEMY.md → On an Assault route |
| 485 | **Boss escorts on routes (Phase 15 t18):** | already there | global_combat.md → Boss reinforcements; space_fortress/ENEMY.md → Reinforcements |

## The determinism test

| Lines | Begins with | Fate | Home |
|---|---|---|---|
| 486 | **Determinism gate (Phase 15 t22):** | moved | assault_levels.md → The level clock |
| 486 | A new spawner of brained members | moved | assault_levels.md → The level clock |

## Added on the way

`assault/scenes/enemies/space_fortress/ENEMY.md` → *Reinforcements* said the north bay's `config_overrides` make the Assault
fighter pair fire early. The Assault escorts fly routes, so the overrides do nothing there. The bullet now says so.

## Names the `names` command still prints

| Name | Why |
|---|---|
| `.at().move(straight())` | line 259: deleted builder calls; `assault.md` writes `.at(x, y).move(straight(speed, angle))` |
| `.cue()`, `.cue_at_stop()`, `.route()`, `.train()` | line 258: written with their parameters, `.cue(action, time, params)` and so on |
| `AssaultFrame.origin()` | line 255: written as `AssaultFrame.origin(anchor)` and as `origin(tree, anchor)` under `AssaultFrame` |
| `BaseEnemy.step_emp()` | line 255: written as `BaseEnemy.step_emp(delta)` |
| `BigAsteroid.rng_seed` | line 259: written as `BigAsteroid` gained `rng_seed` |
| `LaserTenderRouteActions.launch_pair(route_a, route_b, beam_on, beam_off)` | line 483: the same signature, wrapped over two lines in `assault.md` |
| `ReinforcementBay.assault_routes` | line 485: written as `assault_routes` under `ReinforcementBay` in `global_combat.md` |
| `RouteActions.start()` | line 255: written as `RouteActions.start(action, params)` |
| `SupportShip.project_shield()` | line 482: written as `SupportShip.project_shield(ward, arc)` |
| `WaveBuilder.straight_route(speed_units, angle, at_x, at_y)` | line 259: written with the default values |
| `WaveManager.advance()` | line 256: written as `WaveManager.advance(delta)` |
| `WaveManager.member_seed()` | line 256: written as `WaveManager.member_seed(its seed, member index)` |
| `WaveManager.spawn_position()` | line 256: written as `WaveManager.spawn_position(tree, offset)` |
| `assault/scenes/systems/routes/route_actions.gd` | line 255: written as `routes/route_actions.gd` |
| `cannon()` | line 482: written as `cannon(bursts 1)` |
| `offset x 2` | line 258: written as `slot.offset x ArenaCamera.WORLD_SCALE` |
| `spawn_now(dict, wave_index)` | line 258: written as `spawn_now(spawn, wave_index := -1)` |
| `tests/integration/test_fortress_reinforcements.gd::test_assault_escorts_fire_soon_after_launch` | lines 474-477: the file and the test are named separately in `space_fortress/ENEMY.md` |
