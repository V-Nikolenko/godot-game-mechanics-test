# Context — t5: encounter director owns the hub patrols

Epic plan: `docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md` §2.6–§2.9, tests §4.5 (approved). This task builds the
`open_space/systems/encounters/` data + runtime layer on top of what t1–t4 and t7 already shipped.

## Modules and files involved
| Path | What it does | Why it matters here |
|---|---|---|
| `open_space/scenes/levels/sector_hub.gd` | spawns the 17 ambient groups with 22 `_next_seed()` draws off `patrol_seed` | migrated: delegates to the director; every export stays |
| `global/enemy_ai/anchor_idle.gd` | lifecycle (t2): `lifecycle()`, `is_leashed()`, `order_return()`, `notify_damaged()`, `force_notice()`, `force_combat()`, `hold_home` | the only API encounters drive members through |
| `global/enemy_ai/encounter_tether.gd` | per-member numbers (t2) | built only by `EncounterCatalog.tether_for()` |
| `global/enemy_ai/enemy_brain.gd` | `tether`, `new_anchor_idle()`, `return_home()` (t2/t3) | the director writes `brain.tether` before the first tick |
| 17 `*_brain.gd` | all name the helper `anchor_idle`, build it lazily in `_start()` / `_setup()` | duck-typed `brain.get("anchor_idle")` |
| `assault/scenes/enemies/twin_laser_drone/twin_laser_pair_spawn.gd` | `spawn_pair()` adds two drones as siblings, emits `EventBus.enemy_spawned_orphan` per drone after `add_child` | capture route 1 |
| `global/components/health_component.gd` | `amount_changed(current_health)` on every `set_health` (no-ops too) | damage wiring keeps a last value; decrease only |
| `global/components/modular_hull.gd` | forwards `hull_share` of part hits to the root `Health` | part hits reach the wiring |
| `open_space/systems/encounters/spawn_placement.gd`, `placement_context.gd`, `encounter_objective.gd` | t7 placement | already present; `EncounterEntry.relative_to` defaults to `SpawnPlacement.RelativeTo.ANCHOR` |
| `tests/integration/test_sector_hub_patrol.gd` | seeds / anchors / frame-0 / clearance sweeps; `_spawn_hub()` builds a bare Node2D with the hub script + `EnemyContainer` | must stay green unedited; `_patrol_groups(hub)` feeds the roster row |

## Existing code to reuse
| Path | What it gives us |
|---|---|
| `SectorHub._spawn_*` / `_next_seed` | the exact spawn order and seeding to reproduce |
| `SquadController.new()` + `node.squad = ` before `add_child()` | squad sharing |
| `tests/helpers/enemy_ai_harness.gd` | `open_space()` / `assault()` worlds with a fake player |
| `tests/integration/test_encounter_lifecycle_brains.gd` | how a tethered brain is hand-ticked (free worlds with `free()`) |
| `EnemyWorld.arena(tree)` | Assault detection for `tick()` |

## Conventions that constrain this
- Raw world px, Open Space only; director inert in Assault.
- Ships flat in `EnemyContainer`; membership is a registry; the director is a child of the hub.
- Single writer: no velocity / rotation / `move_and_slide()` from encounters.
- Accumulated delta only, seeded rng, verbose-gated prints, signal arity declared.
- Never hand-type `uid://`; new `.gd` files get their `.uid` from `--import`.
- Swarm / razor roots copy `lose_radius` / `perceive_radius` / `idle_radius` from their config into the brain in `_ready()`, so the config wins (read it first off-tree); the
  fortress has `home_radius`, no `idle_radius`.
