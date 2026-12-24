# Context

Task t8 of epic `cmug2hsil009dm52w5pl4ohvk` (Phase 18). The design is the epic plan's §2.8 and its test rows §4.7, both approved. This directory
settles what they leave open: the exact signatures, who writes what, and how "no behaviour change" is proven.

## Modules and files involved

| Path | What it does | Why it matters here |
|---|---|---|
| `assault/scenes/enemies/dreadnought/dreadnought_brain.gd` | 1149 lines; the ram is lines 130-145 and 845-1087, plus hooks in `bind()`, `_update_phase()`, `_tick_movement()`, `on_emp_started()`, `silence()`, `_enter_hold()` | The cycle moves out, the queries stay as forwards |
| `assault/scenes/enemies/dreadnought/ram_lane.gd` (+ `.uid`) | `RamLane`, the code-drawn telegraph | Moves to `global/boss/` with `git mv`; only its header comment changes. No scene or script names its path (class name only) |
| `global/enemy_ai/enemy_mover.gd` | `boost()`, `is_boosting()` | The charge. Not touched |
| `global/enemy_ai/steering.gd`, `target_info.gd` | `clamped_lead_time()`, `predicted_position()` | The aim. Not touched |
| `assault/scenes/enemies/dreadnought/dreadnought.gd` | `_ready()` writes `config`, `assault`, then `bind()`; `hull_size()`, `contact_hit_box` | Not touched. Order proves params, contact box and mover are all known in `bind()` |

Read by tests: `phase` (a plain field that four suites **write** from outside), `ram_aborts/charges/lane/aim_point/line_frozen`, `charge_dir/point/length`,
`edge_limit`, `heading`, `movement_snapshot()[6]`, `contact_hit_box.damage`, `EnemyMover.is_boosting()`. No test reads a private ram field.

## Existing code to reuse

| Path | What it gives us |
|---|---|
| `global/boss/shield_sector.gd` | The shape of a `RefCounted` helper the host builds and owns, in this folder |
| `tests/unit/test_enemy_mover.gd` `_rig()` | A bare `CharacterBody2D` + `EnemyMover`, stepped by hand |
| `tests/helpers/dreadnought_fixture.gd`, `enemy_ai_harness.gd` | The differential run's world and hand tick |

The Ram Corvette and `RouteDash` have their own charges (a dash along a locked direction, no hull turning, no boundary, no lane from a bow). They are not merged:
the epic plan is about the two capital ships only.

## Conventions that constrain this

- A brain only requests motion; the cycle calls `mover.boost()` / `mover.face_toward()` and writes no `velocity` / `rotation`.
- No timer: the owner's tick is the clock, over at `x <= 1e-6`.
- Floating-point identity: the same operations in the same order. Open Space must not go through `(aim - pos) + pos` or a normalise / re-multiply.
- `ram_cycle.gd` never names its own class (a self-reference can leak at exit).
