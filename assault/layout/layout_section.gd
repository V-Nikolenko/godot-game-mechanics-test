@tool
class_name LayoutSection
extends Node2D
## One section of an `AssaultLayout` (Phase 15 t7, plan §2.8). Compiles to a `LevelSection`; its `LayoutWave` children are the
## waves (child order), and every `LayoutEvent` under it is one of its events. Each section is drawn at its own place on the
## canvas (e.g. x = 0, 1600, 3200 ...): its local (0, 0) is the top-left of the 1280 x 720 view frame, so a route's view
## pixels are its points in this node's space. The editor draws the frame (solid) and the camera's pan range (dashed).

const PAN := Vector2(100.0, 380.0)
const COLOR_FRAME := Color(1.0, 1.0, 1.0, 0.8)
const COLOR_PAN := Color(0.6, 0.6, 0.6, 0.6)

## Empty = the node name.
@export var section_name: StringName = &"":
	set(value):
		section_name = value
		_changed()
@export var end_condition: LevelSection.EndCondition = LevelSection.EndCondition.DURATION
## Seconds before advancing (DURATION only).
@export var duration: float = 30.0
## ENEMIES_CLEARED safety net (s).
@export var enemies_cleared_timeout: float = 10.0
@export var background_phase: BackgroundPhase
@export var transition_in_duration: float = 2.0


## `section_name`, or the node name when it is empty.
func resolved_name() -> StringName:
	return section_name if section_name != &"" else StringName(name)


func waves() -> Array[LayoutWave]:
	var out: Array[LayoutWave] = []
	for c in get_children():
		if c is LayoutWave:
			out.append(c)
	return out


func _changed() -> void:
	if Engine.is_editor_hint() and is_inside_tree():
		queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var view := AssaultFrame.VIEW_SIZE
	draw_rect(Rect2(Vector2.ZERO, view), COLOR_FRAME, false, 2.0)
	var pan := Rect2(-PAN, view + PAN * 2.0)
	var corners := [pan.position, Vector2(pan.end.x, pan.position.y), pan.end, Vector2(pan.position.x, pan.end.y)]
	for i in 4:
		draw_dashed_line(corners[i], corners[(i + 1) % 4], COLOR_PAN, 1.5, 12.0)
	draw_string(ThemeDB.fallback_font, Vector2(8.0, -10.0), String(resolved_name()), HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
			COLOR_FRAME)
