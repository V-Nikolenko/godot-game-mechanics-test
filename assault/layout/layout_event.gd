@tool
class_name LayoutEvent
extends Node2D
## A level event of a `LayoutSection` (Phase 15 t7, plan §2.8): laser columns, a skill challenge, a bonus drone or the laser
## wall, at a section-relative `trigger_time`. `LayoutCompiler.events()` collects them in the shape of
## `Level1Director.laser_column_schedule()`. Its position in the section frame is where a LASER_WALL is placed (anchor WORLD:
## world = that position).

## Append-only.
enum LayoutEventKind { LASER_COLUMNS, SKILL_CHALLENGE, BONUS_DRONE, LASER_WALL }

const DEFAULT_WALL_PATH := "res://assault/scenes/hazards/laser_ray/laser_wall.tscn"
## The column warning / lethal spans of `level_1_director.gd` (`COLUMN_WARN_SECONDS` / `COLUMN_ACTIVE_SECONDS`), as literals:
## that script has no `class_name`, and preloading it here would load the director's whole tree in the editor. A row of
## `test_layout_compiler.gd` keeps them equal.
const DEFAULT_WARN := 3.0
const DEFAULT_ACTIVE := 4.0

## Section-relative seconds.
@export var trigger_time: float = 0.0
@export var kind: LayoutEventKind = LayoutEventKind.LASER_COLUMNS:
	set(value):
		kind = value
		if kind == LayoutEventKind.LASER_WALL and scene == null and Engine.is_editor_hint():
			scene = load(DEFAULT_WALL_PATH) as PackedScene
		_changed()
## LASER_COLUMNS: the columns' view x (px).
@export var columns: PackedInt32Array = PackedInt32Array()
## LASER_COLUMNS: warning and lethal seconds.
@export var warn: float = DEFAULT_WARN
@export var active: float = DEFAULT_ACTIVE
## SKILL_CHALLENGE.
@export var challenge: SkillChallengeResource
## LASER_WALL: the wall scene (null = `DEFAULT_WALL_PATH`).
@export var scene: PackedScene
## The difficulties this event exists at (Phase 16 t10a; bit = `1 << EnemyDifficulty.Level`, default all four): the compiler drops it
## from a level compiled at a difficulty whose bit is off.
@export_flags("Easy", "Normal", "Hard", "Very Hard") var difficulty_mask: int = EnemyDifficulty.MASK_ALL:
	set(value):
		difficulty_mask = value
		_changed()


## The scene a LASER_WALL places: `scene`, or the default wall.
func wall_scene() -> PackedScene:
	if scene != null:
		return scene
	return load(DEFAULT_WALL_PATH) as PackedScene


func _changed() -> void:
	if Engine.is_editor_hint() and is_inside_tree():
		queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	_draw_overlay()


func _draw_overlay() -> void:
	var label: String = LayoutEventKind.keys()[kind]
	var color := Color(1.0, 0.4, 0.9, 0.9 * AssaultLayout.preview_alpha(self, difficulty_mask))
	draw_arc(Vector2.ZERO, 12.0, 0.0, TAU, 24, color, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(16.0, 4.0), "%s @ %.1f s" % [label, trigger_time], HORIZONTAL_ALIGNMENT_LEFT, -1,
			12, color)
	if kind == LayoutEventKind.LASER_COLUMNS:
		var to_local_xf := LayoutCompiler.frame_transform(self).affine_inverse()
		for x in columns:
			draw_dashed_line(to_local_xf * Vector2(x, 0.0), to_local_xf * Vector2(x, AssaultFrame.VIEW_SIZE.y), color, 2.0, 8.0)
