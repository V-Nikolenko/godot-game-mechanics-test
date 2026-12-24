## A capital ship's ram lane (Phase 12 t10, docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.10; shared since Phase 18 t8): the telegraph of a ram. A code-drawn
## rectangle the hull's beam wide that runs from the bow along the nose, as long as the coming charge, shown through WIND_UP (and CHARGE, until the hull is past it).
## `RamCycle` writes it (`show_lane`, `hide_lane`); it is a child of the hull, so it turns with the nose, and it owns no collision: the lane is a warning, the
## hurt is the hull's contact box. Read back through `lane_width()` / `lane_length()` / `is_shown()` (the rows pin them).
class_name RamLane
extends Node2D

const FILL := Color(1.0, 0.18, 0.1, 0.16)
const EDGE := Color(1.0, 0.3, 0.15, 0.75)
const EDGE_WIDTH := 3.0

var _width: float = 0.0
var _length: float = 0.0
var _bow_y: float = 0.0
var _shown: bool = false


func _ready() -> void:
	visible = false
	z_index = -1


## Draws a lane [param width] wide and [param length] long starting at local y [param bow_y] along local +y (the nose).
func show_lane(width: float, length: float, bow_y: float) -> void:
	_width = width
	_length = length
	_bow_y = bow_y
	_shown = true
	visible = true
	queue_redraw()


func hide_lane() -> void:
	_shown = false
	visible = false
	_width = 0.0
	_length = 0.0


func is_shown() -> bool:
	return _shown


func lane_width() -> float:
	return _width


func lane_bow_y() -> float:
	return _bow_y


func lane_length() -> float:
	return _length


func _draw() -> void:
	if not _shown:
		return
	var rect := Rect2(-_width * 0.5, _bow_y, _width, _length)
	draw_rect(rect, FILL, true)
	draw_rect(rect, EDGE, false, EDGE_WIDTH)
