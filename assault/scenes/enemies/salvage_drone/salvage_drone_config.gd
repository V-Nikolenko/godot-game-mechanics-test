## SalvageDroneConfig — the Salvage / Emergency Cache Drone (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.13).
## A world-event reward object: it never fights, never counts toward clearance and is never budgeted (`threat_cost` 0).
## Flat on purpose (`ShipConfig.privatise()` duplicates shallowly): the payout list is one `PackedStringArray`.
class_name SalvageDroneConfig
extends ShipConfig

@export_group("Movement")
@export var acceleration: float = 1200.0
@export var max_turn_rate: float = 8.0
## Flight speed while fleeing, and the faster burst after an interrupted escape (px/s). Below the player's 420 cruise.
@export var flee_speed: float = 370.0
@export var burst_speed: float = 520.0
@export var burst_seconds: float = 1.5
## Fleeing steers back toward the spawn beyond this distance from it (px).
@export var roam_radius: float = 1500.0

@export_group("Idle")
## Drifts on a ring of `idle_radius` round its spawn at `idle_speed` (px/s) until the player is within `perceive_radius`
## or hits it. Named like every family's fields so `EncounterCatalog.reach_of()` reads its placement reach.
@export var idle_speed: float = 60.0
@export var idle_radius: float = 80.0
@export var perceive_radius: float = 700.0
## Never noticed for this long (s) and beyond `idle_warp_distance` of the player: warps out quietly.
@export var idle_life: float = 60.0
@export var idle_warp_distance: float = 1200.0

@export_group("Escape")
## After this long fleeing (s) it telegraphs for `escape_telegraph` and warps out. Damage during the telegraph cancels it,
## the drone bursts, and the next telegraph comes `interrupt_reset` later.
@export var escape_after: float = 18.0
@export var escape_telegraph: float = 2.0
@export var interrupt_reset: float = 6.0

@export_group("Payout")
## Scenes under `global/pickups/scenes/`; `payout_min..payout_max` of them are drawn (with repeats) on a kill.
@export var payout_scenes: PackedStringArray = PackedStringArray([
	"res://global/pickups/scenes/health_tank_pickup.tscn",
	"res://global/pickups/scenes/armor_tank_pickup.tscn",
	"res://global/pickups/scenes/temporary_shield_up_pickup.tscn",
	"res://global/pickups/scenes/temporary_damage_up_pickup.tscn",
	"res://global/pickups/scenes/temporary_health_up_pickup.tscn",
])
@export var payout_min: int = 1
@export var payout_max: int = 2
