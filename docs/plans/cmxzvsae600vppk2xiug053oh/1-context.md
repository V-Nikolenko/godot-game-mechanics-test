# Context — Phase 16 t3: the difficulty seam, the map merge, the applier and the identity sweep

Epic plan: `docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md` §2.3, §2.4, §2.5, §4.3, §5, §8 (approved, revision 5). This task is
`large`, so it gets its own plan and review; the design is the epic plan's, this directory only pins how it is built.

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/enemies/base_enemy.gd:79-84` | `_init()` and `_enter_tree()` both call `ShipConfig.privatise(self)`. No subclass overrides either (grep of `assault/scenes/enemies/**/*.gd`: only `fighter_brain.gd` and `carrier_hangars.gd` define `_enter_tree` / `_init`, neither a `BaseEnemy`). | The seam lands here: shipped capture, level resolution, one apply, `_on_difficulty_applied`. |
| `global/resources/ship_config.gd` | `ShipConfig` (max_health, collision_damage, scoring, threat_cost, hazard / wreck fields) and `static privatise(node, property)`: duplicates when `resource_path` is non-empty, idempotent. Own constant map is empty (probed). | Must stay unchanged (also serves `AllyFighter`, `ScoreTracker`); must never declare a `DIFFICULTY_*` map. |
| `global/enemy_ai/enemy_difficulty.gd` (t1) | `Level`, `NAMES`, `MASK_ALL`, `current()`, overrides in `Engine` meta, `level_of()`, `bit()`, `FACTORS` (decision, telegraph, cooldown, coordination, lead, spread, guidance). `@tool`, static only. | t3 adds `merged_maps()`, `apply()`, `apply_to_object()` (+ a pure `map_issues()` for the sweeps). |
| `assault/scenes/enemies/{hacker_disruptor,heavy_emplacement,pulsed_jammer,sector_jammer}/*.tscn` | Their root nodes assign `config = ExtResource(<variant .tres>)` (lines 56 / 60), applied by `instantiate()` **after** `_init()` ran with the script default. | The shipped capture must follow the variant `.tres`, not the script default. |
| `assault/scenes/systems/routes/route_follower.gd:135` | `RouteFollower.finish_route()`; `_ready()` push_errors with no route, and with no camera unless `origin_override` is finite (`:170`). Spawn sites add it before `add_child()` (`wave_manager.gd:407-417`, `laser_tender.gd:149-152`, `boss_reinforcements.gd:356-359`, `carrier_route_actions.gd:335-340`). | Route ships resolve NORMAL by `has_method(&"finish_route")`; the real-follower row needs a route and a finite `origin_override`. |
| `global/components/bullet_pool.gd:47-70` | `pool_size` export, allocates in `_ready()`; container = export, else nearest `CONTAINER_GROUP` ancestor, else grandparent. | The pool hook must write `pool_size` before the pool's `_ready()`. |
| `global/components/{health_component,enemy_module,armor_plate,enemy_shield,hitbox_component}.gd` | `Health.max_health/current_health`; `EnemyModule.max_health` + its `health`; `ArmorPlate.max_health` + `Health` child; `EnemyShield.capacity/regen_delay/regen_seconds/reboot_seconds`; `HitBox.damage`. | What the built-entity identity sweep reads. |
| `tests/integration/test_config_instance_isolation.gd` | Directory sweep of `<dir>/<dir>.tscn` + one `*config*.tres`; private copy value-identical to the shipped `.tres`. | Must stay green unedited; its roster shape is reused by the identity sweep. |
| `tests/helpers/fixture_enemy.tscn` | Minimal `BaseEnemy` scene (HurtBox, Health, HitFlashAnimationPlayer, mover, brain). | Template for the difficulty fixture scenes (they need no brain). |
| `tests/integration/test_route_follower.gd:100-160` | `_route(points)` / `_follower(route)` builders. | Pattern for the real-`RouteFollower` row. |
| `tests/helpers/fake_difficulty_store.gd`, `tests/hooks/pre_run_difficulty.gd`, `.gutconfig.json` (t1) | Suite pinned to NORMAL through the override. | Every row that sets another level restores `set_override(NORMAL)` in `after_each`. |
| `tests/integration/test_project_load_integrity.gd` | Loads every `.gd/.tscn/.tres` outside `addons/` (tests included) and fails on any engine error / warning; checks `can_instantiate()`. | New scripts and fixture resources must load warning-free. |

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `ShipConfig.privatise()` | The duplicate itself; the seam wraps it, never changes it. |
| `EnemyDifficulty.FACTORS`, `Level`, `current()`, `set_override()` | The factor table and the global level. |
| `RouteActions.script_for_script()` (`route_actions.gd:39-50`) | Falls back to the base actions script for any `BaseEnemy` subclass, so a fixture enemy can carry a real follower without its own actions file. |
| `test_config_instance_isolation.gd::_sweep()` / `_config_fields()` | Roster sweep shape and "stored script properties" helper. |
| GUT 9.7.1 `assert_push_error` / `assert_push_error_count` | Consumes an expected `push_error` (GUT fails a test on an unexpected one: `failure_error_types` default includes `push_error`). |

## Probed engine facts (Godot 4.6, `godot --headless -s` probe)

- `Script.get_script_property_list()` includes inherited script properties (`fighter_config.gd` lists `max_health`).
- `get_script_constant_map()` returns a script's own constants only; `ShipConfig`'s is empty.
- `Callable(script, &"static_func").call(x)` calls a static method; `is_custom()` is false for it and true for a lambda.
- A `Dictionary` keyed by `StringName` answers `has("x")` for a `String` key; keys are still normalised to `StringName` on merge.
- Spawning all 28 enemy scenes four times each (instantiate + `add_child` + `free`, scenes already loaded) takes ≈ 0.21 s; the
  Fortress and Dreadnought are ≈ 10 ms each per spawn.

## Conventions that constrain this

- Normal is identity, bit for bit: nothing written, pools untouched, no new rng draw. The existing suite is the Normal characterisation.
- `base_enemy.gd` never names `RouteFollower` (script-cycle leak at exit, Phase 15 rule).
- Signals declared with their arguments (none added here); no per-frame prints.
- Never hand-type a `uid://`; fixture `.tscn` / `.tres` reference resources by path only.
- Test fixtures carry no `class_name` (a test-only global class would join project-wide class sweeps such as
  `test_player_bullet_lifetime.gd`'s `WeaponBehavior` enumeration).
- Default GDScript warnings: no `:=` inference from a `Variant`.
- GUT ≤ 240 s, this task ≤ 2.0 s, gate output < 1 MiB; `scripts/check-test-leaks.sh` after anything that awaits.
