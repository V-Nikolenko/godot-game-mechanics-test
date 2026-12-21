## The Sniper's aim line (docs/plans/cmufs7ele0015nm2xvag3vrwc/3-plan.md §2.5 "Telegraph").
##
## It is the sniper's OWN `Node2D` (review C9): the player weapon's `SniperAimVisualizer` is shared and is
## not touched. The line is drawn in global space from the muzzle toward an aim point, extended to
## `max(distance + 300, 900)` px so it reaches past the player when the sniper is off camera. Tracking is a
## dim red line of width 1; a locked one is bright near-white, width 3. The decoy is a dim orange
## line of width 1 (`show_decoy_line()`).
##
## The line is shown by `SniperBrain` (the AI cycle, in Open Space) and by `SniperRouteActions.rail_shot` (a route
## sniper, Phase 15 t13). Nothing in this script writes the ship's `rotation`.
class_name SniperTelegraph
extends Node2D

## The line extends past the aim point by this much, and is never shorter than `MIN_LENGTH` (px).
const EXTEND := 300.0
const MIN_LENGTH := 900.0
const TRACKING_COLOR := Color(1.0, 0.1, 0.1, 0.55)
const TRACKING_WIDTH := 1.0
const LOCKED_COLOR := Color(1.0, 0.96, 0.9, 1.0)
const LOCKED_WIDTH := 3.0
## The decoy line (SniperConfig.decoy_telegraph): dim orange, width 1 - never the lock's colour or width.
const DECOY_COLOR := Color(1.0, 0.55, 0.1, 0.45)
const DECOY_WIDTH := 1.0

## Set by `sniper.gd` in `_ready()`.
var config: SniperConfig = SniperConfig.new()
var muzzle: Marker2D

## Drawing state.
var line_visible: bool = false
var line_locked: bool = false
var line_color: Color = TRACKING_COLOR
var line_width: float = TRACKING_WIDTH
var _aim_point: Vector2 = Vector2.ZERO


## Shows the line toward `aim_point`; `locked` picks the bright, wide look.
func show_line(aim_point: Vector2, locked: bool) -> void:
	_aim_point = aim_point
	line_locked = locked
	line_color = LOCKED_COLOR if locked else TRACKING_COLOR
	line_width = LOCKED_WIDTH if locked else TRACKING_WIDTH
	line_visible = true
	queue_redraw()


## Shows the decoy: a dim orange line toward `aim_point`, which is not where the shot would go.
func show_decoy_line(aim_point: Vector2) -> void:
	_aim_point = aim_point
	line_locked = false
	line_color = DECOY_COLOR
	line_width = DECOY_WIDTH
	line_visible = true
	queue_redraw()


func hide_line() -> void:
	if line_visible:
		line_visible = false
		queue_redraw()


## The two global endpoints the line is drawn between, or an empty array while it is hidden.
func line_points() -> PackedVector2Array:
	if not line_visible or muzzle == null:
		return PackedVector2Array()
	var from := muzzle.global_position
	var to_aim := _aim_point - from
	var dir := to_aim.normalized() if to_aim.length_squared() > 0.000001 else Vector2.DOWN
	var length := maxf(to_aim.length() + EXTEND, MIN_LENGTH)
	return PackedVector2Array([from, from + dir * length])


func _draw() -> void:
	var pts := line_points()
	if pts.is_empty():
		return
	draw_line(to_local(pts[0]), to_local(pts[1]), line_color, line_width)
