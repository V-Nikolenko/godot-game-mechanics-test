# assault/scenes/player/weapons/weapon_mode.gd
class_name WeaponModeResource
extends Resource

## Value 1 is deliberately unused, so shipped `.tres` files' integer `behavior` fields
## (BEAM=2, SPREAD=3, SNIPER=4) stay valid regardless of which Behavior entries exist.
enum Behavior { STRAIGHT = 0, BEAM = 2, SPREAD = 3, SNIPER = 4 }

@export var id: StringName = &""
@export var display_name: String = ""
@export var icon: Texture2D
@export var behavior: WeaponModeResource.Behavior = WeaponModeResource.Behavior.STRAIGHT

## Projectile scene used by STRAIGHT / SPREAD. Ignored for BEAM.
@export var projectile_scene: PackedScene

## Per-shot range cap in pixels. 0 = no cap (off-screen exits).
@export var range_px: float = 0.0

## Seconds between shots. Ignored for BEAM (continuous while held).
@export_range(0.02, 2.0, 0.01) var fire_interval: float = 0.18

@export var damage: int = 10

## For STRAIGHT/SPREAD: heat per shot. For BEAM: heat per second.
@export_range(0.0, 20.0, 0.1) var heat_per_shot: float = 1.0

## SPREAD only: number of pellets per shot.
@export_range(1, 12) var pellet_count: int = 1

## SPREAD only: total fan width in degrees.
@export_range(0.0, 180.0, 1.0) var pellet_spread_deg: float = 60.0

## BEAM only.
@export_range(0.0, 500.0, 1.0) var beam_dps: float = 30.0


## The mode of [param mode_id] from `modes/<id>.tres`; null for `&""` and when the file does not exist. Loaded by path
## when asked: preloading a `.tres` that uses this script would be a cycle.
static func load_id(mode_id: StringName) -> WeaponModeResource:
	if mode_id == &"":
		return null
	var path := "res://assault/scenes/player/weapons/modes/" + String(mode_id) + ".tres"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as WeaponModeResource
