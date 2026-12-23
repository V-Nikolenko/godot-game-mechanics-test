## Stand-in for the SettingsState autoload, swapped in at the root for a row that needs the store
## to answer a chosen difficulty without touching the real one (whose setter writes
## user://settings.cfg). `swap_in()` returns a token for `swap_out()`.
extends Node

var value: StringName = &"normal"


func get_difficulty() -> StringName:
	return value


## Replaces the root's "SettingsState" with a fake answering `answer` (or with nothing, when
## `answer` is empty).
static func swap_in(answer: StringName) -> Dictionary:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var real: Node = root.get_node_or_null(^"SettingsState")
	if real != null:
		root.remove_child(real)
	var fake: Node = null
	if answer != &"":
		fake = (load("res://tests/helpers/fake_difficulty_store.gd") as GDScript).new()
		fake.name = "SettingsState"
		fake.value = answer
		root.add_child(fake)
	return {"real": real, "fake": fake}


static func swap_out(token: Dictionary) -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var fake: Node = token["fake"]
	if fake != null:
		root.remove_child(fake)
		fake.free()
	var real: Node = token["real"]
	if real != null:
		root.add_child(real)
