# Context — t17: the Carrier on a route (CarrierRouteActions)

Epic plan: `docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md` §2.18 (with §2.4 follower, §2.5 actions, §2.7 launch routes, §2.8 `RouteLaunchPath`).

## Modules and files involved
| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/enemies/carrier/carrier.gd` | `Carrier` root: armoured hull, 7 parts, builds mounts (`_build_weapons`), ring (`AntiApproachRing`, `pulse_ring()`), hangars (`_build_hangars` → `CarrierHangars`), `world_anchored_x` shift in `_ready()`, Assault free-below check in its own `_physics_process` | The route actor. On a route its `_physics_process` is off (follower suspension), so the free-below check and the brain never run. `world_anchored_x` shifts x in `_ready()`, then the follower overwrites the position (follower setup awaits `ready`) |
| `assault/scenes/enemies/carrier/carrier_brain.gd` | `CarrierBrain`: CROSS in Assault, ticks every mount, the ring (`_try_pulse` with an rng gap) and the hangars (`_tick_hangars`); `on_suspended()` = `_silence_weapons()` (every mount `scan(0)`, ring killed, lights off) | Suspended for a route ship's whole life; `_start()` never runs, so `CarrierHangars.assault` stays false. Nothing ticks the mounts, the ring or the hangars on a route today |
| `assault/scenes/enemies/carrier/carrier_hangars.gd` | `CarrierHangars` (RefCounted): door cycle CLOSED → OPENING (`door_open_seconds` 0.8) → LAUNCH → OPEN (`door_hold_seconds` 2.0) → CLOSED, schedule (Assault once per hangar at 3.0 / 7.0 s), `_spawn` (children at `Mouth`, siblings, owner group, collision exceptions, `launched_by` meta, `EventBus.enemy_spawned_orphan`), wreck stops the cycle (`_on_hangar_destroyed`) | The launch action needs its door cycle and its child bookkeeping, but with a cue-given count, spacing and a per-child builder (route follower, forwarded seed), and no schedule |
| `assault/scenes/enemies/carrier/carrier_hangar_doors.gd` | door art driven by `open_amount` / `broken` | unchanged; driven by `CarrierHangars` |
| `assault/scenes/systems/routes/route_follower.gd` | the route ship's only motion writer; ticks actions; `origin_override`; `launch_routes`; `wave_manager`; cancels actions on route end / tree exit / EMP start; no action tick in exit mode | drones get one each with `origin_override` = the mouth |
| `assault/scenes/systems/routes/route_actions.gd` | base `RouteActions`: `describe()`/`entry()`, `cue_tail()`, `start/tick/cancel/busy`, `in_view()`, `launch_route(name)` | the base class |
| `assault/scenes/enemies/heavy_gunship/heavy_gunship_route_actions.gd` | t15: ticks every mount itself with `can_fire` only for the cued part, bursts counted on COOLDOWN entry, window from mount scene exports, lights | the template for `battery` / `bow_cannon` |
| `assault/scenes/enemies/laser_tender/laser_tender_route_actions.gd` | t16: launch onto named `RouteLaunchPath`s, `origin_override`, `WaveManager.member_seed`, `cue_tail()` from the launch routes | the template for `launch` |
| `assault/scenes/projectiles/enemy_beams/energy_ring.gd` | owner-ticked ring: `setup`, `start(gap_deg)`, `tick`, `cancel` (TELEGRAPH → OFF, EXPANDING → FADE), phases | `pulse_ring` drives it from the action tick |
| `assault/scenes/systems/wave_manager/wave_manager.gd` | `member_seed(parent, index)`, `stamp_seed(node, value)` | seeds forwarded to drones |
| `tests/integration/test_carrier.gd`, `test_carrier_hangars.gd` | carrier AI rows (both harnesses) | sanctioned for rail-fallback deletions only; the carrier has **no** rail fallback (no `rail_*` field, `on_suspended()` only silences), so neither file changes. W9's "rail" case asserts `suspend_ai()` silences the ring — still true on a route |
| `assault/layout/layout_lint.gd` | `ROUTE_PARAMS` already includes `route` (L4); L8 sums `cue_tail()` | the launch's tail must come from `cue_tail()` |

## Existing code to reuse
| Path | What it gives us |
|---|---|
| `CarrierHangars` door cycle, `_set_door`, `_prune`, `_on_hangar_destroyed`, `door_changed` / `launched` signals | door telegraph, wreck rule and child bookkeeping (extended with a cue-ordered launch, schedule path untouched) |
| `HeavyGunshipRouteActions` mount-cue pattern (`window_of`, COOLDOWN burst count, `fired` log, light mapping) | battery / bow cannon (copied shape; the gunship file is not a class) |
| `LaserTenderRouteActions._launch` + `RouteTimeline.total_time()` | launch-route lookup, follower building, seeds, `cue_tail` |
| `EnemyBeamScenes.export_of_scene()` / `TurretMountScenes.export_of()` | static `describe()` durations without instantiating |
| `tests/helpers/enemy_ai_harness.gd` (`HARNESS.assault()`), `WaveManager.spawn_now()` | the hand-ticked Assault rig of `test_route_actions_heavy.gd` / `_twin.gd` |

## Conventions that constrain this
- View pixels, no `WORLD_SCALE`; launch routes relative to the launch point; `mirrored(0.0)` for starboard (port = local +x = world +x at rotation 0, nose-down art).
- No RNG on a route: the ring's gap start is a cue param (default 0), never the brain's rng.
- Rounds released only while `in_view()`; clock rule `x <= 1e-6`; `describe()` static (reads shipped scenes / `.tres` via `load()`, never writes).
- Seeds forwarded `WaveManager.member_seed(carrier seed, launch index)`; carrier seed = its `Brain.rng_seed` (0 = write none).
- Spawning synchronous from the follower's physics tick (the `LaserTender.launch_pair()` rule), children siblings announced with `EventBus.enemy_spawned_orphan`, in the owner group (ring exempts them).
- Open Space and the AI Assault path stay bit-identical (the hangar schedule's code path unchanged when no cue launch runs).
- Gate-time allotment 0.8 s (×1.5 = 1.2 s).
