## A capital ship's ram: line up, wind up behind a drawn lane, charge down the nose, recover (IDEAS §25). Extracted from the Dreadnought's brain with no behaviour
## change (Phase 18 t8, docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.8; the design's reasons are Phase 12's §2.10), so a second ship can ram by the same rules.
##
##   LINE_UP   the nose turns onto the aim (the target led by `Steering.clamped_lead_time`); aimed -> WIND_UP, not aimed after `line_up_cap` -> IDLE (an abort).
##   WIND_UP   the lane is shown. The nose keeps tracking for `track_fraction` of it, then the line FREEZES: nothing moves it again. A line shorter than
##             `min_length` is called off here (an abort).
##   CHARGE    one `mover.boost` along the frozen line to a fixed end point, a whole number of ticks, so it never passes `length_limit`. The contact box deals `damage`.
##   RECOVER   the punish window: only a clock here, the owner flies it.
##
## The charge always runs along the NOSE; it never follows an aim the nose is not on.
##
## The cycle owns the aim, the step clocks, the freeze, the lane, the boost and the contact damage. The OWNER (a brain) owns when to begin and the cooldowns, its turning,
## its speed in every step but CHARGE, its lights, and its own movement `Phase`, which it sets from `step_changed`. It calls `tick()` once per tick of its own (no other
## clock) and `cancel()` when its brain stops being ticked (EMP, death, a lost engine).
##
## `begin()`, then `tick()` returns the heading the owner must fly this tick. The callables:
##   turn(heading, to, delta) -> Vector2   the ship's own turning, `to` unnormalised
##   length_limit(pos, dir) -> float       how far the hull centre may go along `dir`; an invalid Callable = no boundary
##   clamp_dir(v) -> Vector2               the UNIT direction nearest `v` the ship may charge along; an invalid Callable = any (the aim is then left untouched)
##
## The frozen flag, the aim and the last line stay readable after a cycle ends, until the next `begin()`: "frozen or charging" must also ask `step()`.
class_name RamCycle
extends RefCounted

## Append-only.
enum Step { IDLE, LINE_UP, WIND_UP, CHARGE, RECOVER }

## The last thing a step's entry does: every query already answers for the new step.
signal step_changed(step: int)

## How far ahead of the hull the face point sits (px): only its direction matters.
const FACE_REACH := 10000.0
## The project clock rule: a countdown is over at <= this.
const CLOCK_EPS := 1e-6


## The numbers, written by the owner from its own config before `new()`. No defaults: a field left at 0 shows at once.
class Params:
	var line_up_cap: float
	var aim_tolerance_deg: float
	## The lead time's bounds, s.
	var lead_min: float
	var lead_max: float
	var wind_up_seconds: float
	## The share of the wind-up in which the nose still tracks.
	var track_fraction: float
	## px/s, px past the target, and the longest charge in s.
	var speed: float
	var overshoot: float
	var max_time: float
	## The contact box's damage during CHARGE, and at every other time.
	var damage: int
	var rest_damage: int
	var recover_seconds: float
	## px: a shorter charge is called off when the line freezes. 0 = never.
	var min_length: float = 0.0


var _params: Params
var _mover: EnemyMover
var _lane: RamLane
var _contact_box: HitBox
## Beam x length, px.
var _hull_size: Vector2

var _step: Step = Step.IDLE
## Seconds in the current step.
var _step_time: float = 0.0
var _aim_point: Vector2 = Vector2.ZERO
var _line_frozen: bool = false
var _charge_dir: Vector2 = Vector2.ZERO
var _charge_point: Vector2 = Vector2.ZERO
var _charge_length: float = 0.0
## The world point the charge ends at, so a crawl after the freeze never lengthens it.
var _charge_end: Vector2 = Vector2.ZERO
var _charge_limit: float = INF
var _aborts: int = 0
var _charges: int = 0


func _init(params: Params, mover: EnemyMover, lane: RamLane, contact_box: HitBox, hull_size: Vector2) -> void:
	_params = params
	_mover = mover
	_lane = lane
	_contact_box = contact_box
	_hull_size = hull_size


## Starts lining up. Ignored while a cycle runs.
func begin(pos: Vector2, heading: Vector2) -> void:
	if _step != Step.IDLE:
		return
	_line_frozen = false
	_aim_point = pos + heading * 1000.0
	_enter(Step.LINE_UP)


## One owner tick at [param pos], flying [param heading]. Returns the heading to fly (header).
func tick(delta: float, pos: Vector2, heading: Vector2, target: TargetInfo, turn: Callable, length_limit: Callable = Callable(),
		clamp_dir: Callable = Callable()) -> Vector2:
	_step_time += delta
	match _step:
		Step.LINE_UP:
			return _tick_line_up(delta, pos, heading, target, turn, length_limit, clamp_dir)
		Step.WIND_UP:
			return _tick_wind_up(delta, pos, heading, target, turn, length_limit, clamp_dir)
		Step.CHARGE:
			_tick_charge(pos)
			return _charge_dir
		Step.RECOVER:
			if _step_time >= _params.recover_seconds - CLOCK_EPS:
				_enter(Step.IDLE)
	return heading


## Ends whatever the cycle left running: the boost, the lane, the contact damage (the last two also from IDLE). True when a step was cut short.
func cancel() -> bool:
	if _step == Step.CHARGE and _mover != null and _mover.is_boosting():
		_mover.boost(Vector2.DOWN, 0.0, 0.0)
	_set_contact_damage(_params.rest_damage)
	_hide_lane()
	if _step == Step.IDLE:
		return false
	_enter(Step.IDLE)
	return true


func step() -> Step:
	return _step


## Any step but IDLE, RECOVER included.
func is_active() -> bool:
	return _step != Step.IDLE


func line_frozen() -> bool:
	return _line_frozen


## Cycles that ended without a charge by their own rules (never aimed, or too short). A `cancel()` is not one.
func aborts() -> int:
	return _aborts


## Charges begun.
func charges() -> int:
	return _charges


## The planned or frozen line: its direction, the aim's projection onto it, its length (px) and the boundary it was planned against (INF = none).
func charge_dir() -> Vector2:
	return _charge_dir


func charge_point() -> Vector2:
	return _charge_point


func charge_length() -> float:
	return _charge_length


func charge_limit() -> float:
	return _charge_limit


## Where the target was predicted to be on the last tracking tick (inside `clamp_dir`'s cone).
func aim_point() -> Vector2:
	return _aim_point


func lane() -> RamLane:
	return _lane


func _enter(new_step: Step) -> void:
	_step = new_step
	_step_time = 0.0
	step_changed.emit(new_step)


func _abort() -> void:
	_aborts += 1
	_hide_lane()
	_enter(Step.IDLE)


func _tick_line_up(delta: float, pos: Vector2, heading: Vector2, target: TargetInfo, turn: Callable, length_limit: Callable, clamp_dir: Callable) -> Vector2:
	if target.has_target:
		_track(target, pos, clamp_dir)
	var to_aim := _aim_point - pos
	heading = turn.call(heading, to_aim, delta)
	if to_aim.length_squared() > 1.0 and absf(heading.angle_to(to_aim)) <= deg_to_rad(_params.aim_tolerance_deg):
		_line_frozen = false
		_plan_line(pos, heading, length_limit)
		_enter(Step.WIND_UP)
	elif _step_time >= _params.line_up_cap - CLOCK_EPS:
		_abort()
	return heading


func _tick_wind_up(delta: float, pos: Vector2, heading: Vector2, target: TargetInfo, turn: Callable, length_limit: Callable, clamp_dir: Callable) -> Vector2:
	if not _line_frozen:
		if target.has_target:
			_track(target, pos, clamp_dir)
		heading = turn.call(heading, _aim_point - pos, delta)
		if _step_time >= _params.wind_up_seconds * _params.track_fraction - CLOCK_EPS:
			# The nose snaps onto the line, so the two agree through the rest of the wind-up.
			if clamp_dir.is_valid():
				heading = clamp_dir.call(heading)
			_line_frozen = true
			_plan_line(pos, heading, length_limit)
			if _params.min_length > 0.0 and _charge_length < _params.min_length - CLOCK_EPS:
				_abort()
				return heading
		else:
			_plan_line(pos, heading, length_limit)
	if _step_time >= _params.wind_up_seconds - CLOCK_EPS:
		_begin_charge(pos, delta)
	return heading


func _track(target: TargetInfo, pos: Vector2, clamp_dir: Callable) -> void:
	var lead := Steering.clamped_lead_time(pos.distance_to(target.position), _params.speed, _params.lead_min, _params.lead_max)
	var aim := target.predicted_position(lead)
	if clamp_dir.is_valid():
		var to := aim - pos
		var dir: Vector2 = clamp_dir.call(to)
		aim = pos + dir * to.length()
	_aim_point = aim


## Plans a charge from [param pos] along [param dir] and shows its lane: length = min(distance + overshoot, `speed` x `max_time`, the boundary).
func _plan_line(pos: Vector2, dir: Vector2, length_limit: Callable) -> void:
	_charge_dir = dir
	var along := maxf((_aim_point - pos).dot(dir), 0.0)
	_charge_point = pos + dir * along
	_charge_limit = length_limit.call(pos, dir) if length_limit.is_valid() else INF
	_charge_length = minf(minf(along + _params.overshoot, _params.speed * _params.max_time), _charge_limit)
	_charge_end = pos + dir * _charge_length
	if _lane != null:
		_lane.show_lane(_hull_size.x, _charge_length, _hull_size.y * 0.5)


func _begin_charge(pos: Vector2, delta: float) -> void:
	_charges += 1
	var remaining := maxf((_charge_end - pos).dot(_charge_dir), 0.0)
	# Whole ticks only: the mover runs a boost while its clock is still positive, so a plain remaining / speed would carry the hull up to one tick past the
	# boundary. n ticks = floor(remaining / (speed x delta)), held for (n - 0.5) ticks.
	var ticks := floorf(remaining / (_params.speed * delta)) if delta > 0.0 else 0.0
	_mover.boost(_charge_dir, _params.speed, maxf(ticks - 0.5, 0.0) * delta)
	_set_contact_damage(_params.damage)
	_enter(Step.CHARGE)


func _tick_charge(pos: Vector2) -> void:
	_mover.face_toward(pos + _charge_dir * FACE_REACH)
	if _mover.is_boosting():
		return
	_set_contact_damage(_params.rest_damage)
	_hide_lane()
	_enter(Step.RECOVER)


func _set_contact_damage(value: int) -> void:
	if _contact_box != null:
		_contact_box.damage = value


func _hide_lane() -> void:
	if _lane != null:
		_lane.hide_lane()
