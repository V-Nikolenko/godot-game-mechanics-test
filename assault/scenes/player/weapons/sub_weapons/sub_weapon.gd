# assault/scenes/player/weapons/sub_weapons/sub_weapon.gd
## One sub-weapon as data: its id, names and icons. How it fires stays in `RocketState`, which picks its launcher
## by `id`, so a new entry here needs an arm there (`test_rocket_state_launch.gd` fails one without).
## The catalogue is `ALL_IDS`; each id has `<id>.tres` beside this script.
class_name SubWeaponResource
extends Resource

const ALL_IDS: Array[StringName] = [&"missile_barrage", &"homing_missile"]
const _DIR := "res://assault/scenes/player/weapons/sub_weapons/"

@export var id: StringName = &""
@export var display_name: String = ""
## 67×67, for the ship menu.
@export var icon: Texture2D
## 32×32, for the HUD chip.
@export var hud_icon: Texture2D


## The catalogue entry of [param sub_id]; null for `&""` and for an id not in `ALL_IDS`. Loaded by path when asked:
## preloading a `.tres` that uses this script would be a cycle.
static func load_id(sub_id: StringName) -> SubWeaponResource:
	if not sub_id in ALL_IDS:
		return null
	return load(_DIR + String(sub_id) + ".tres") as SubWeaponResource
