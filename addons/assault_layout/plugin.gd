@tool
extends EditorPlugin
## The Assault layout editor plugin (Phase 15 t9, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.10): adds the timeline dock as a
## bottom panel and hands it the edited scene when its root is an `AssaultLayout`. All logic lives in `LayoutTimelineModel`
## (assault/layout/), which GUT tests; this script and the dock only wire widgets to it. No `class_name`: EditorPlugin types do not
## exist in a game or GUT run.
##
## `ASSAULT_LAYOUT_SMOKE=1` (scripts/check-editor-plugin.sh): the first time an `AssaultLayout` is opened, the dock runs its smoke
## pass (`timeline_dock.gd::run_smoke()`) and prints one `ASSAULT_LAYOUT_SMOKE OK ...` line.

## The dock is built from its script (its widgets are made in code): t4's sweep in `test_route_cues.gd` keeps every
## `.instantiate(` out of the editor-side code, the plugin's included.
const TIMELINE_DOCK := preload("res://addons/assault_layout/timeline_dock.gd")
const PANEL_TITLE := "Assault Timeline"

var _dock: Control
var _smoke_pending := false


func _enter_tree() -> void:
	_dock = TIMELINE_DOCK.new()
	_dock.custom_minimum_size = Vector2(0.0, 220.0)
	_dock.set(&"plugin", self)
	add_control_to_bottom_panel(_dock, PANEL_TITLE)
	scene_changed.connect(_on_scene_changed)
	get_undo_redo().version_changed.connect(_on_version_changed)
	_smoke_pending = OS.get_environment("ASSAULT_LAYOUT_SMOKE") == "1"
	# A scene already open when the plugin is enabled: scene_changed will not fire for it.
	_on_scene_changed(EditorInterface.get_edited_scene_root())


func _exit_tree() -> void:
	if scene_changed.is_connected(_on_scene_changed):
		scene_changed.disconnect(_on_scene_changed)
	var ur := get_undo_redo()
	if ur != null and ur.version_changed.is_connected(_on_version_changed):
		ur.version_changed.disconnect(_on_version_changed)
	if _dock != null:
		remove_control_from_bottom_panel(_dock)
		_dock.queue_free()
		_dock = null


func _on_scene_changed(root: Node) -> void:
	if _dock == null:
		return
	var layout := root as AssaultLayout
	_dock.call(&"set_layout", layout)
	if _smoke_pending and layout != null:
		_smoke_pending = false
		_dock.call_deferred(&"run_smoke")


func _on_version_changed() -> void:
	if _dock != null:
		_dock.call(&"mark_dirty")


## Redo of a dock "add": re-adds the node (owners restored). Called through the undo history.
func _attach(parent: Node, node: Node, owner: Node, index: int) -> void:
	LayoutTimelineModel.attach(parent, node, owner, index)
	_on_version_changed()


## Undo of a dock "add": removes the node (the history keeps it).
func _detach(node: Node) -> void:
	LayoutTimelineModel.detach(node)
	_on_version_changed()
