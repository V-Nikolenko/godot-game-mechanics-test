# Context — t16: Twin-Laser pair and Laser Tender on routes (epic plan §2.17)

## Modules and files involved
| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/enemies/twin_laser_drone/twin_laser_pair.gd` | `TwinLaserPair` rig (RefCounted): owner group, the TWIN `EnemyBeam` as a child of A, death / tree_exiting hooks that break the pair and cancel the beam, `tick()` (Open Space / Assault AI phases), `tick_beam(delta, A)` (endpoints + beam clock) | Reused as is for the route pair: bind, beam, death hooks, `tick_beam`. Its `tick()` is **not** used on a route: `is_intact()` is false for a suspended drone, so `tick()` would break the pair at once |
| `assault/scenes/enemies/twin_laser_drone/twin_laser_drone.gd` / `_brain.gd` | The drone; `pair()` reads `brain.pair`; brain `on_suspended()` / `on_emp_started()` call `pair.release()` | The follower suspends the drone **before** any bind, so `release()` sees no pair; `apply_emp()` on a route ship never reaches the brain (t3 guard) |
| `assault/scenes/enemies/laser_tender/laser_tender.gd` | `launch_pair(points)`: instantiates two drones at `CradleL` / `CradleR`, seeds from the brain rng, collision exceptions, adds them as siblings, binds, `rig.launch()`, `_set_docked(0)`, `launched_by` meta, `enemy_spawned_orphan` | The seam the route launch goes through; Open Space / AI behaviour must stay bit-identical |
| `assault/scenes/projectiles/enemy_beams/enemy_beam.gd`, `twin_beam.tscn` | Owner-ticked beam: `start(tel, active)` (active 0 = hold until `cancel()`), `tick()`, `cancel()` (TELEGRAPH→OFF, ACTIVE→FADE), `set_endpoints()`; twin: telegraph 0.8, active 0 (held), fade 0.15, damage 12, `EnergyHitScan` scan in `tick()` | beam_on = `start()`, beam_off = `cancel()`, ticked from A's action tick |
| `assault/scenes/systems/routes/route_actions.gd`, `route_follower.gd` | Action base / follower: `start/tick/cancel`, `launch_route(name)`, `live_spawn(name)`, `in_view()`, `origin_override`, `wave_manager` | The two new action files extend `RouteActions`; launched drones get a follower with `origin_override` |
| `assault/scenes/systems/wave_manager/wave_manager.gd` | `member_seed(parent, i)`, `stamp_seed(node, value)` | Seed forwarding `hash([tender seed, 0 / 1])` |
| `assault/layout/layout_lint.gd` | L8 tail = max `describe()[action].ordnance_tail` over the entry's cues (`_copies()`, `:600-615`); `ROUTE_PARAMS` already has `route_a` / `route_b`; `NAME_PARAMS` has `partner` | The tender's tail depends on the spawn's launch routes, which a static `describe()` cannot know |

## Existing code to reuse
| Path | What it gives us |
|---|---|
| `TwinLaserPair.bind(a, b, controller)` | owner group (beam never hurts its drones / tender), beam on A, `died` / `tree_exiting` → `_break_for_good()` (beam cancel; freed with A) |
| `TwinLaserPair.tick_beam(delta, A)` | endpoints from the live drones (last positions once gone) + `beam.tick()` |
| `RouteActions.live_spawn()` / `launch_route()` / `in_view()` | partner by full compiled name; compiled launch route; shake-free view |
| `support_ship_route_actions.gd` (t15) | style for a partner-by-name action, `cancel()` snapping visuals because the follower stops ticking actions at route end |
| `WaveManager.member_seed()` / `stamp_seed()` | TurretGroup's seed-forwarding rule (0 = write nothing) |
| `EnemyRoute._copy()` via `translated(Vector2.ZERO)` | a private copy of a launch route to append the beam cues to (shared resource never written) |
| `tests/helpers/enemy_ai_harness.gd`, `test_route_actions_heavy.gd` fixtures, `test_twin_laser_drones.gd::_arm_stub` | Assault harness, `spawn_now()` spawning, hand-ticked followers, a player stub with a 14 px `HurtBox` |

## Conventions that constrain this
- Route actions draw no RNG, act only through cues, release "rounds" only while `in_view()`; `describe()` static (no actor / tree / config instance).
- Open Space twin / tender rows (`test_twin_laser_drones.gd`, `test_laser_tender.gd`) unedited and green: `LaserTender.launch_pair()` stays bit-identical (same rng draw order).
- Launched ships are added synchronously from the physics step (the follower's tick), never from a physics callback.
- New tuning numbers are params with defaults marked *(judgement)*; flat params only.
- Gate time allotment 0.8 s (≤ 1.2 s); hand-ticked rows at dt = 1/64.
