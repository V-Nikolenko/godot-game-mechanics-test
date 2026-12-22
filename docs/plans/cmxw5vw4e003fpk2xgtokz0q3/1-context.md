# Context — t15: Heavy Gunship batteries, the Hacker's hijack pulse and the Support Ship's ward work on cue

Epic plan: `docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md` §2.5 (cues, t4), §2.7 (route spawning, `live_spawn()`, t6) and §2.16
(this task). This file only maps the code.

## Modules and files involved
| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/systems/routes/route_actions.gd` | `RouteActions` base: `describe()` / `entry()`, `start` / `tick` / `cancel` / `busy`, `player()`, `aim_point()`, `in_view()`, `_state_light()`; `script_for_script()` finds `<root basename>_route_actions.gd` | three new subclass files; a `live_spawn()` helper is added here |
| `assault/scenes/systems/routes/route_follower.gd` | ticks actions after firing cues, every route tick (not while exiting, not during an EMP window); `cancel()` on route end, `tree_exiting`, EMP start | timing on `follower.route_time()`; needs a reference to the spawning `WaveManager` for `live_spawn()` |
| `assault/scenes/systems/wave_manager/wave_manager.gd` `_spawn_ship()` :385-430 | builds the `RouteFollower` for a route entry before `add_child`; `live_spawn(name)` :350 (weak map, `tree_exited` prune) | sets the follower's new `wave_manager` field |
| `assault/scenes/enemies/heavy_gunship/heavy_gunship.gd` | root: `ModularHull.build_mounts(self, brain.rng, owner_group, brain.attack_gate)`, cannon `EnemyShield` | mounts share the brain's (seeded) rng; gun gates are the brain's `attack_gate_open` |
| `heavy_gunship_brain.gd` | `_tick_weapons()` :642 (`mount.tick(delta, target, can_fire)` per gun / missile mount, `in_view` gate), `missile_gate_open()` (needs EMERGENCY: false on a route), `_update_hull_phase()` :417 (private), `_update_light()` :757, `on_suspended()` (scan(0), lights off) | the route action ticks the mounts itself; the missile gate must be replaced on a route |
| `heavy_gunship.tscn` | parts `BatteryPort` / `BatteryStarboard` (BURST_CANNON, traverse 160, rest 0 / 180), `Cannon` (HEAVY_CANNON 6, traverse 70), `Missiles` (ROCKET_BATTERY 2, 360) | `describe()` reads slot `variant` via `get_state()` |
| `assault/scenes/enemies/defense_turret/mounts/turret_mount.gd` | cycle SCAN/TRACK/TELEGRAPH/FIRE/COOLDOWN/UNPOWERED; `tick()` with a target always aims (TRACK); `can_fire` false never starts a telegraph and stops a FIRE; `telegraph_gate` | the action passes `can_fire` per mount |
| `burst_cannon_mount.tscn` / `heavy_cannon_mount.tscn` / `rocket_battery_mount.tscn` | charge 0.4 / 0.7 / 0.5, burst 4×0.12 / 2×0.35 / salvo 2×0.35, cooldown 2.2 / 3.2 / 5.5 | durations |
| `rocket_battery_mount.gd` `pick_kind()` | one `rng.randf()` per rocket (PURSUIT 1/3) | the only RNG a route gunship would draw |
| `assault/scenes/enemies/hacker_frigate/hacker_frigate.gd` | `fire_dart(rocket)`, `set_dish_open()`, `show_charge()`, `show_pulse()`, `clear_tell()`, `lock_player_abilities()`, `state_light()` (`Dish/StateLight`) | the pulse's seams already live on the root |
| `hacker_frigate_brain.gd` :446-575 | TELEGRAPH (`pulse_telegraph`, light CHARGING, dish/ring) → PULSE (`pulse_seconds`, light COMMIT, ripples, `_fire_darts()` every tick: `SeekingOrdnance.eligible(tree, at, hijack_range)`, not already darted, LOS on the physics step, ≤ `max_claims_per_pulse`), `_end_pulse` lock hook; damage cancels TELEGRAPH (`Health.amount_changed`) | copied into the action |
| `assault/scenes/enemies/support_ship/support_ship.gd` | `set_projector_open()`, `show_tether()`, `hide_tether()`, `fold_projector()` | visual seams on the root |
| `support_ship_brain.gd` :662-775 | `_tick_support` (unfold over `projector_unfold_seconds`, shield once open), `_make_shield()` / `_hull_radius()` (brain-only), `is_candidate()` refuses `not is_ai_driven()` (:389), `_ward_still_valid()` (:477) | shield construction is factored to the root |
| `global/components/enemy_shield.gd` | `attach(hurt_box)` (false while another absorber holds the slot), `sustain(threat)` heartbeat 0.3 s on its own `_physics_process`, `lapsed` | sustained shield |
| `assault/layout/layout_lint.gd` :462 | L11: `partner` / `target` cue params name a live copy | the ward param is `target` |

## Existing code to reuse
| Path | What it gives us |
|---|---|
| `missile_corvette_route_actions.gd`, `sniper_route_actions.gd` | subclass shape: static `describe()` from the shipped `.tres` via `load()`, timing on `route_time()`, `_end()` idempotent, light handling |
| `tests/integration/test_route_actions_ordnance.gd` | harness (`enemy_ai_harness.gd` Assault, camera physics off, `RouteFollower` hand-ticked at 1/64), `_run_to()`, recorder |
| `tests/integration/test_route_spawning.gd` | a `WaveManager` with physics off, `spawn_now({"ship": {"scene": …}, "route": …, "spawn_name": …})` |
| `EnemyBeamScenes.export_of_scene()` / `TurretMountScenes.export_of()` | mount exports without instantiating |
| `EnemyRocketScenes.max_time_of(kind)` | rocket tail |

## Conventions that constrain this
- Actions aim at the player when they fire, release only while `in_view()`, draw no RNG, `describe()` is static.
- Open Space behaviour and its rows unchanged (the support seam must be bit-identical for the brain).
- No rail fallback exists in any of the three roots (checked: no `rail_*` field, no `_process` clock); §2.16's "delete their rail
  fallbacks" and the sanctioned test edits therefore have nothing to act on. The `test_heavy_gunship.gd` "railed heavy fires nothing"
  row asserts suspension, not a fallback, and stays.
- Gate time allotment 0.8 s (× 1.5 ceiling).
