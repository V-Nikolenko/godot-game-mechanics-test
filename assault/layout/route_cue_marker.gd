@tool
class_name RouteCueMarker
extends Node
## An action marker on the parent path (`LayoutSpawn` or `RouteLaunchPath`), Phase 15 t7, plan §2.8. Compiles to a `RouteCue`.
##
## `action` is a dropdown of the actions the spawn's ship has: `RouteActions.describe_scene(spawn.enemy)`, which reads the enemy
## scene through `PackedScene.get_state()` and never instantiates it (in the editor an enemy root is a placeholder whose methods
## cannot be called). Under a `RouteLaunchPath`, or a spawn with no enemy, the generic actions of every `BaseEnemy` ship.

## Seconds since spawn; used when `stop` < 0.
@export var time: float = -1.0:
	set(value):
		time = value
		_redraw_parent()
## Index of a stop marker of the same path (child order); the cue fires at that stop's arrival + `offset`.
@export var stop: int = -1:
	set(value):
		stop = value
		_redraw_parent()
@export var offset: float = 0.0:
	set(value):
		offset = value
		_redraw_parent()
## The action name (dropdown built in `_validate_property()`).
@export var action: StringName = &"":
	set(value):
		action = value
		_redraw_parent()
## Flat values only (numbers, strings, StringNames, bools). A launched route is named by its `RouteLaunchPath` node name.
@export var params: Dictionary = {}
## The difficulties this cue exists at (Phase 16 t10a; bit = `1 << EnemyDifficulty.Level`, default all four): the compiler drops it
## from a level compiled at a difficulty whose bit is off. A boss bay's route path is always compiled at Normal: no mask there.
@export_flags("Easy", "Normal", "Hard", "Very Hard") var difficulty_mask: int = EnemyDifficulty.MASK_ALL:
	set(value):
		difficulty_mask = value
		_redraw_parent()


func _validate_property(property: Dictionary) -> void:
	if property.name == "action":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(action_names())


## The action names this marker can choose from, sorted.
func action_names() -> PackedStringArray:
	var described: Dictionary = {}
	var path := get_parent()
	if path is LayoutSpawn and (path as LayoutSpawn).enemy != null:
		described = RouteActions.describe_scene((path as LayoutSpawn).enemy)
	if described.is_empty():
		described = RouteActions.new().describe()
	var names := PackedStringArray()
	for k in described:
		names.append(String(k))
	names.sort()
	return names


func to_cue() -> RouteCue:
	var c := RouteCue.new()
	c.time = time
	c.stop = stop
	c.offset = offset
	c.action = action
	c.params = params.duplicate(true)
	return c


func _redraw_parent() -> void:
	if Engine.is_editor_hint() and get_parent() is CanvasItem:
		(get_parent() as CanvasItem).queue_redraw()
