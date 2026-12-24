# Context - the Carrier's phase ladder (Phase 18 t5)

Epic plan: `docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md`, *For every task*, §2.5, §4.4. Research is the epic's.

## Modules and files involved
| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/enemies/carrier/carrier.gd` | the root; `_on_module_destroyed()` counts outer wrecks and opens the core | the count goes to the driver, the consequence to `_on_phase_entered()` |
| `carrier_brain.gd` | movement `Phase`, weapons, PANIC effects (`_on_panic_entered`: battery ×0.7, pulse, deploy) | gets `on_boss_phase(id)`; the numbers move from the PANIC tick to the phase entry, because a route never ticks the brain |
| `carrier_hangars.gd` | front over `BossReinforcements`; `driver` argument is null today | receives the driver |
| `carrier_route_actions.gd` | ticks mounts, ring, hangars on a route | unchanged: it reads the mounts' `cooldown_seconds` live and ticks the bank with `can_fire` false |
| `carrier.tscn`, `carrier_config.gd/.tres` | scene, flat tuning | ladder sub-resources, nine new fields |
| `global/boss/shield_sector.gd` | generator-fed bubbles (Fortress, Dreadnought) | standalone mode + `collapse()` |

## Existing code to reuse
| Path | What it gives us |
|---|---|
| `global/boss/boss_phase_driver.gd`, `boss_phase.gd` | the ladder, `own_phase()`, one `phase_entered` per rung in order, `validate()` |
| `dreadnought.gd` | the host pattern: connect, `own_phase()`, `bind()` last; `phase_snapshot()`; ignored once dying |
| `EnemyShield` | the bubble; absorbs nothing while the part `is_armored()` (a closed hangar) |
| `test_space_fortress.gd::_assert_declared_changes` | the shape of the snapshot row |
| `test_route_actions_carrier.gd` | how to fly a route Carrier through a real `WaveManager` |

## Conventions that constrain this
- The driver fires inside the damage callback: flags and plain numbers only, area changes deferred. Freeing a bubble's absorber slot is a plain variable write (the generator-death path does it today).
- `ModularHull.module_destroyed` listeners run in connection order: brain (engines), launcher (lost gun queues a launch), then the driver, bound last. So a lost gun that exposes the core has already queued its hangar's launch.
- The mover's `max_speed` is written by `CarrierBrain._apply_limits()` only; `EnemyMover` brakes smoothly to a lower cap.
- Battery range is 700 px; `test_carrier_hangars.gd` places its hull at 775 px (gun 711 px off), where only the bank reached.
- Direct damage emitters (beam, nova, `received_damage.emit()` in tests) bypass a bubble.
