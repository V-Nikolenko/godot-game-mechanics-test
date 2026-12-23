@tool
class_name AssaultLayout
extends Node2D
## The root of an Assault level drawn in the editor (Phase 15 t7, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.8).
##
## AssaultLayout -> LayoutSection (one per level section, each drawn at its own place on the canvas) -> LayoutWave (a trigger
## time) -> LayoutSpawn (a `Path2D`: the route, drawn with Godot's path tool) with RouteStopMarker / RouteCueMarker /
## RouteLaunchPath children; LayoutEvent nodes sit anywhere under a section. `LayoutCompiler.compile()` turns the scene into
## the `LevelSection` data `WaveManager` runs; nothing here runs at runtime. The preview exports only steer the editor drawing.

## Alpha multiplier of a drawn spawn, cue or event that does not exist at `preview_difficulty` (judgement).
const MASKED_ALPHA := 0.3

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

## The difficulty the editor previews (Phase 16 t11; an `EnemyDifficulty.Level`, set by the timeline dock): the drawing dims what a
## level compiled at it would not have. View state, **not exported**: it is never saved and changing it is not an edit.
var preview_difficulty: int = EnemyDifficulty.Level.NORMAL:
	set(value):
		preview_difficulty = value
		_redraw_all()


## 1.0 when something carrying `mask` (`difficulty_mask`) exists at the `preview_difficulty` of the layout above `node`, else
## `MASKED_ALPHA`. With no layout above (a boss bay's route path): Normal, the difficulty it is compiled at.
static func preview_alpha(node: Node, mask: int) -> float:
	var level: int = EnemyDifficulty.Level.NORMAL
	var n := node
	while n != null:
		# Duck-typed: a script naming its own `class_name` leaks at exit.
		if &"preview_difficulty" in n:
			level = n.get(&"preview_difficulty")
			break
		n = n.get_parent()
	return 1.0 if mask & EnemyDifficulty.bit(level) != 0 else MASKED_ALPHA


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
