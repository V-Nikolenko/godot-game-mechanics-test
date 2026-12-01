# Context — Ph12 t6 Dreadnought shell (task cmwxe0ee801cpqs2ygkhtpp09)

The design is the epic's approved plan `docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md` (§2.1, §2.6, §2.15, §2.16 and *For every task*). This file records only
what the code gives the task, read @ `18e2d57`.

## Modules and files involved
| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/enemies/space_fortress/space_fortress.gd` / `.tscn` | Ph11 armoured boss shell | The template for the root: armour (`_on_received_damage` → `armor_deflected` + flash), core `destroyed` → `health.set_health(0)`, death latch + `Timer` node, `_make_corpse_harmless`, `_finish_death` (escort container freed), EMP scaling incl. while dying, `world_anchored_x`, owner group, `_apply_config` writing part `max_health` **and** part `Health`, `_process` core blink, `phase_snapshot()` from phase-driven fields |
| `assault/scenes/enemies/space_fortress/fortress_brain.gd` | Ph11 brain | Brain shell shape: `config` var written by the root, `bind(hull, reinforcements)`, `on_emp_started()` scans mounts + `reinforcements.tick(0, false)`, `silence()`, `accepts_tow()` false, snapshot getters |
| `assault/scenes/enemies/carrier/carrier.tscn` | Ph10 armoured heavy | Same local axes (nose +y, port +x); placeholder art (hull 192 × 288, gun / engine 48², core 64²) |
| `assault/scenes/enemies/base_enemy.gd` | Every enemy's root | `$Health`, `$HurtBox`, `$HitFlashAnimationPlayer`, `ContactHitBox` by name; brain / mover found **by type**; config privatised in `_init` / `_enter_tree`; `hazard_avoidance` / `hazard_margin` / `hazard_resistance` copied from the config onto the mover in `_ready()` (so the mover values live in the config) |
| `global/components/enemy_module.gd`, `modular_hull.gd` | Parts / coordinator | Part `Health` written from its export in its own `_ready()` (before the root's); `destroy()`; `homing_point()`; `ModularHull.build_mounts(host, rng, group, gate, index)` |
| `global/boss/boss_phase.gd`, `boss_phase_driver.gd` | Ladder | `bind(hull, health)` enters phase 0 synchronously; `phase_entered(index, id)`; HEALTH rule `current <= ratio * max + 1e-6`; `validate(hull)` (≥ 2 declared changes after index 0) |
| `global/boss/shield_sector.gd` | Generator bubbles | `ShieldSector.new(generator, protected, {capacity, regen_delay, regen_seconds, reboot_seconds, radius_pad})`; bubble radius = hurtbox half-diagonal + pad; generator death frees all in the same call |
| `global/components/enemy_shield.gd`, `hurtbox_component.gd` | Bubble absorb path | Absorb only through `HurtBox.area_entered` (a HitBox); the breaking hit is absorbed whole; a direct `received_damage.emit` bypasses the bubble |
| `global/boss/boss_reinforcements.gd` | Bays | `new(host, hull, driver, rng, owner_group, cap, boost_speed, boost_seconds)`; no `Bay` nodes in t6 (t11), so it holds nothing; `scuttle_all()` |
| `global/boss/boss_death_sequence.gd` | Death spectacle | Host contract `death_started` + `death_duration` + `config.death_blast_count` read in its own `_ready()` |
| `assault/scenes/systems/wave_builder.gd` | Builders | add `DREADNOUGHT` / `dreadnought()` beside `space_fortress()` |

## Existing code to reuse
| Path | What it gives us |
|---|---|
| `tests/integration/test_space_fortress.gd` | `_shoot()` bullet record (consumed vs range-ended), `_hit()` (a HitBox delivered through `area_entered`: the absorb path), `_changed()` / `_assert_declared_changes()`, death / EMP / config / builder rows |
| `tests/integration/test_fortress_incoming_damage_paths.gd` | The file t6 mirrors: 16× clock (Ph12 t1 moved it from 8×; tick-paced), `BeamDriver`, homing / warhead / asteroid / laser rows and the layer-1 boundary |
| `tests/helpers/enemy_ai_harness.gd` | Both harnesses (`open_space()` / `assault()`) |
| `tests/integration/test_boss_phase_rules.gd` | Already walks every driver of every instantiated boss scene; gains "dreadnought found with two drivers" |
| Roster gates (`test_enemy_contact_damage.gd`, `test_contact_hitbox_geometry.gd`, `test_enemy_hurtbox_geometry.gd`, `test_base_enemy.gd`) | Hand `ROSTER`s with a directory completeness guard: a new `<dir>/<dir>.tscn` with a `BaseEnemy` root fails them until listed |
| `test_config_instance_isolation.gd` `ConfigProbe` | Identity of the private copy from inside a child's `_ready()` (the fortress row) |
| Carrier / fortress PNGs | Placeholders until t13 |

## Conventions that constrain this
Root layer 0 / mask 0; contact layer 256 / mask 128; hurtbox 512 / 1121; part hurtbox 512 / 1120. Flat config, `.tres` wins over the scene. Brain only requests (single-writer
gate). Signals declare what they emit. No `Timer` / `create_timer` in the brain; the root's death `Timer` node is the precedent. Never "station". No typed UIDs. Node names follow
the project, not the plan's shorthand: hull sprite `Sprite2D` (the hit-flash animation track path) and mover `EnemyMover` (the plan's "Sprite (hull)" / "Mover").
