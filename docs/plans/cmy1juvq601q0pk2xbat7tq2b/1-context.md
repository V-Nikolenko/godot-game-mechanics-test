# Context — the Carrier's overload and final ram (Phase 18 t10)

Epic design: `docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md` §2.10 (this task), §2.5, §2.6, §2.8, §2.9; rows §4.8.

## Modules and files involved
| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/enemies/carrier/carrier.gd` | root: parts, ladder consequences, snapshot | gains the rung's consequences: overlay, exhaust trail, ram lane node |
| `.../carrier_brain.gd` | movement `Phase`, weapons, beams, gate, lights | gains the ram: clock, due rule, cycle, turn rate, weapon holds, lights |
| `.../carrier_config.gd` / `.tres`, `carrier.tscn` | numbers, scene | ram / exhaust fields, `WakePoint` x2, `CriticalOverlay`, `BossPhase_overload` |
| `global/boss/ram_cycle.gd`, `ram_lane.gd`, `wake_trail.gd` | shared pieces of t8 / t9 | used as they are; not changed |
| `assault/scenes/systems/routes/route_follower.gd` | flies a route ship | calls the actor's duck-typed `route_tick(delta)` every tick, the exit flight included; the ship's own `_physics_process` is OFF there |
| `tests/integration/test_carrier.gd`, `test_carrier_phases.gd` | existing gates | `Phase.keys()` list; ladder rows |
| `tests/helpers/difficulty_inequalities.gd`, `test_difficulty_heavies.gd` | difficulty rules / table | the lane rule, two new tagged fields |

## Existing code to reuse
| Path | What it gives us |
|---|---|
| `RamCycle` | aim, line-up, freeze, `min_length` abort, whole-tick boost, contact damage; `cancel()` |
| `WakeTrail` | puffs per spacing, live cap, dead-engine stop, owner-group exemption |
| `DreadnoughtBrain._on_ram_step()` / `_cancel_ram_cycle()` | the model for phase mirroring and cooldowns |
| `Steering.turn_toward()` | the symmetric turn |
| `EnemyMover.halt()` | the sanctioned dead stop for a brain (`test_enemy_mover_single_writer.gd` header) |
| `test_dreadnought_ram.gd` | row shapes, `_fresh_idle_delta()`, `_touch()` |

## Facts found in the code that shape the design
1. **A boost does not stop by itself here.** `EnemyMover.step()` brakes from the current velocity at `braking`. The Dreadnought's mover has no limits (instant); the Carrier's
   is 40 px/s²: after a 560 px/s boost it would coast about 3.9 km, far out of its leash.
2. `CarrierBrain.tick()` re-enters `Phase.PANIC` whenever the core is exposed and `phase != PANIC`, and five other places compare with `Phase.PANIC`. All must count the RAM_* phases as panic.
3. PANIC still moves at up to 70 px/s when a ram falls due; braking takes 1.75 s, longer than the 0.48 s before the line freezes, so the frozen lane would slide.
4. On a route neither the brain nor the root is ticked; `route_tick()` is.
5. The anti-approach ring is a child of the hull and grows to r 420: carried along a charge it would hit a player who stepped out of the lane.
6. The missile bank telegraphs before its salvo, so a gate at wind-up alone does not stop a rocket launched in the wind-up.
7. `BaseEnemy.apply_emp()` already halts the mover before `on_emp_started()`; losing the last engine mid-charge halts nothing.

## Conventions that constrain this
Flat config; thresholds through `own_phase()`; plain writes only in damage callbacks; owner tick is the only clock (`x <= 1e-6`); route = no movement, no uncued action; no shared
generator draws added (the ram and the trail draw none); difficulty tags only `ram_cooldown` and `ram_wind_up_seconds`.
