@tool
class_name AssaultLayout
extends Node2D
## The root of an Assault level drawn in the editor (Phase 15 t7, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.8).
##
## AssaultLayout -> LayoutSection (one per level section, each drawn at its own place on the canvas) -> LayoutWave (a trigger
## time) -> LayoutSpawn (a `Path2D`: the route, drawn with Godot's path tool) with RouteStopMarker / RouteCueMarker /
## RouteLaunchPath children; LayoutEvent nodes sit anywhere under a section. `LayoutCompiler.compile()` turns the scene into
## the `LevelSection` data `WaveManager` runs; nothing here runs at runtime. The preview exports only steer the editor drawing.

@export var level_name: String = ""
@export var level_seed: int = 0
## Lint limits (t8).
@export var budget: LayoutBudget

@export_group("Editor preview")
## Section time (s) the editor draws each ship's ghost at, in the section `preview_section`.
@export var preview_time: float = 0.0:
	set(value):
		preview_time = maxf(value, 0.0)
		_redraw_all()
## Index (among the LayoutSection children) of the section `preview_time` applies to; other sections are drawn faint.
@export var preview_section: int = 0:
	set(value):
		preview_section = value
		_redraw_all()
## Draw every path at full strength, alive at `preview_time` or not.
@export var show_all_paths: bool = false:
	set(value):
		show_all_paths = value
		_redraw_all()


## The LayoutSection children, in order.
func sections() -> Array[LayoutSection]:
	var out: Array[LayoutSection] = []
	for c in get_children():
		if c is LayoutSection:
			out.append(c)
	return out


func _redraw_all() -> void:
	if Engine.is_editor_hint() and is_inside_tree():
		propagate_call(&"queue_redraw")
