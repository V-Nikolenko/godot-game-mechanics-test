@tool
class_name LayoutWave
extends Node2D
## One wave of a `LayoutSection` (Phase 15 t7, plan §2.8): a trigger time and its `LayoutSpawn` children. Compiles to a
## `WaveResource`. Its position only moves its spawns on the canvas (their route points follow, see `LayoutCompiler`).

## Section-relative seconds.
@export var trigger_time: float = 0.0:
	set(value):
		trigger_time = maxf(value, 0.0)
		if Engine.is_editor_hint() and is_inside_tree():
			propagate_call(&"queue_redraw")


func spawns() -> Array[LayoutSpawn]:
	var out: Array[LayoutSpawn] = []
	for c in get_children():
		if c is LayoutSpawn:
			out.append(c)
	return out
