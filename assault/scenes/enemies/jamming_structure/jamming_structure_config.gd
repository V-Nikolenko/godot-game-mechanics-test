## JammingStructureConfig - a jamming tower's flat stats (docs/plans/cmug23onr001pm52w9swwophy/3-plan.md §2.8, Phase 9 t7).
##
## One `.tres` per variant directory (`jamming_structure/` local, `sector_jammer/`, `pulsed_jammer/`); the scene's `Field` (a `HazardField`)
## authors the same values and `JammingStructure._ready()` writes these over it. `counts_as_escape` false, `collision_damage` 0 (contact NONE),
## `wreck_chance` 0 and the hazard fields 0 (no brain, no mover).
class_name JammingStructureConfig
extends ShipConfig

## Phase 20: only the turret bonus is tuned, never the field. Absolute values, Easy / Normal / Hard / Very Hard.
const DIFFICULTY_VALUES := {
	&"link_cooldown_factor": [0.9, 0.75, 0.7, 0.65],
}

@export_group("Assault")
## Downward drift in Assault, px/s (copied onto the `AssaultDrift` child).
@export var assault_drift_speed: float = 60.0

@export_group("Field")
## The jamming field's radius, px: inside it a lit field locks the player's H abilities and K rockets.
@export var field_radius: float = 240.0
## Seconds the lock outlasts leaving the field (or the field going dark).
@export var stabilise_seconds: float = 0.75
## The pulsed cycle, seconds: TELEGRAPH -> ACTIVE -> QUIET on a loop. All 0 = always on.
@export var cycle_telegraph: float = 0.0
@export var cycle_active: float = 0.0
@export var cycle_quiet: float = 0.0

@export_group("Turret link")
## While this tower is lit, a linked turret group's cooldowns are multiplied by this (never below `TurretGroup.LINK_POOL_FACTOR`).
@export var link_cooldown_factor: float = 0.75
## Seconds the linked group is stunned when this tower is killed.
@export var link_shock_seconds: float = 2.0
