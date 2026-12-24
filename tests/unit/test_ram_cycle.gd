## INTENT tests for `RamCycle` (`global/boss/ram_cycle.gd`): the capital ships' ram, extracted from the Dreadnought's brain in Phase 18 t8
## (docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.8, rows §4.7; docs/plans/cmy1juvq001pspk2xvmo3zfb3/3-plan.md).
##
## A bare rig: a `CharacterBody2D`, an `EnemyMover`, a `RamLane` and a `HitBox`, ticked by hand. dt is 1/64 and the speed 640 px/s, so one charge tick is exactly 10 px
## and every clock lands on its boundary. The rig writes the position from the velocity (a hand-ticked `move_and_slide()` moves by the idle delta). What the Dreadnought
## does with the cycle is `tests/integration/test_dreadnought_ram.gd`'s.
extends GutTest

const Step := RamCycle.Step
const DT := 1.0 / 64.0
const TICK_PX := 10.0
const HULL := Vector2(100.0, 300.0)
const REST := 15
const RAM := 35


class Rig:
	var actor := CharacterBody2D.new()
	var mover := EnemyMover.new()
	var lane := RamLane.new()
	var box := HitBox.new()
	var target := TargetInfo.new()
	var cycle: RamCycle
	var heading := Vector2.DOWN
	## The owner's turning rule (rate 0 = never turns), boundary and cone.
	var turn_rate := 3.0
	var limit := Callable()
	var cone := Callable()
	## px/s the owner moves along the nose while the wind-up runs.
	var crawl := 0.0
	var steps: Array[int] = []
	## Step a tick began in -> how many.
	var ticks := {}

	func _init(params: RamCycle.Params) -> void:
		actor.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
		box.damage = REST
		for child in [mover, lane, box]:
			actor.add_child(child)
		cycle = RamCycle.new(params, mover, lane, box, HULL)
		cycle.step_changed.connect(_on_step)  # a method: a lambda would hold the rig, the rig the cycle, and both would leak
		aim_at(Vector2(0.0, 500.0))

	func _on_step(s: int) -> void:
		steps.append(s)

	func aim_at(p: Vector2, velocity := Vector2.ZERO) -> void:
		target.has_target = true
		target.position = p
		target.velocity = velocity

	func turn(from: Vector2, to: Vector2, delta: float) -> Vector2:
		return Steering.turn_toward(from, to, turn_rate, delta)

	func tick() -> void:
		var before := actor.global_position
		var began := cycle.step()
		ticks[began] = int(ticks.get(began, 0)) + 1
		heading = cycle.tick(DT, before, heading, target, turn, limit, cone)
		mover.request_velocity(heading * crawl if began == RamCycle.Step.WIND_UP else Vector2.ZERO)
		mover.step(DT)
		actor.global_position = before + actor.velocity * DT


func _params() -> RamCycle.Params:
	var p := RamCycle.Params.new()
	p.line_up_cap = 1.0
	p.aim_tolerance_deg = 8.0
	p.lead_min = 0.15
	p.lead_max = 0.6
	p.wind_up_seconds = 1.0
	p.track_fraction = 0.5
	p.speed = 640.0
	p.overshoot = 100.0
	p.max_time = 2.0
	p.damage = RAM
	p.rest_damage = REST
	p.recover_seconds = 0.5
	return p


func _rig(params: RamCycle.Params = null) -> Rig:
	var rig := Rig.new(params if params != null else _params())
	add_child_autofree(rig.actor)
	return rig


## Ticks until the cycle is in [param step] (at most 400 ticks).
func _to_step(rig: Rig, step: int) -> void:
	for i in 400:
		if rig.cycle.step() == step:
			return
		rig.tick()
	fail_test("never reached %s" % Step.keys()[step])


## Ticks until the line freezes; returns the position it froze at (the hull's before that tick's own movement).
func _to_freeze(rig: Rig) -> Vector2:
	for i in 400:
		var before := rig.actor.global_position
		rig.tick()
		if rig.cycle.line_frozen():
			return before
	fail_test("the line never froze")
	return Vector2.INF


# ── The steps ────────────────────────────────────────────────────────────────────────────────────

func test_the_steps_run_in_order_for_their_own_times() -> void:
	assert_eq(Step.keys(), ["IDLE", "LINE_UP", "WIND_UP", "CHARGE", "RECOVER"], "append-only")
	var rig := _rig()
	assert_false(rig.cycle.is_active())
	rig.cycle.begin(Vector2.ZERO, rig.heading)
	assert_eq(rig.steps, [Step.LINE_UP] as Array[int])
	for i in 400:
		if not rig.cycle.is_active():
			break
		rig.tick()
	assert_eq(rig.steps, [Step.LINE_UP, Step.WIND_UP, Step.CHARGE, Step.RECOVER, Step.IDLE] as Array[int])
	# Already aimed: 1 tick of line-up; 1.0 s; (500 to the target + 100 overshoot) / 10 px; 0.5 s.
	assert_eq(rig.ticks, {Step.LINE_UP: 1, Step.WIND_UP: 64, Step.CHARGE: 60, Step.RECOVER: 32})
	assert_eq([rig.cycle.charges(), rig.cycle.aborts()], [1, 0])
	assert_almost_eq(rig.actor.global_position, Vector2(0.0, 600.0), Vector2(0.01, 0.01), "past the target by the overshoot")
	assert_true(rig.cycle.line_frozen(), "the last line stays readable after the cycle")
	assert_eq([rig.cycle.charge_point(), rig.cycle.charge_length()], [Vector2(0.0, 500.0), 600.0])
	rig.tick()
	assert_eq(rig.cycle.step(), Step.IDLE, "nothing restarts by itself")


func test_the_box_hurts_and_the_lane_shows_only_when_they_should() -> void:
	var rig := _rig()
	rig.cycle.begin(Vector2.ZERO, rig.heading)
	var bad: Array[String] = []
	for i in 400:
		var step := rig.cycle.step()
		if step == Step.IDLE:
			break
		if rig.box.damage != (RAM if step == Step.CHARGE else REST):
			bad.append("%s deals %d" % [Step.keys()[step], rig.box.damage])
		if rig.lane.is_shown() != (step == Step.WIND_UP or step == Step.CHARGE):
			bad.append("%s lane %s" % [Step.keys()[step], rig.lane.is_shown()])
		if step == Step.WIND_UP and [rig.lane.lane_width(), rig.lane.lane_bow_y(), rig.lane.lane_length()] != [HULL.x, HULL.y * 0.5, rig.cycle.charge_length()]:
			bad.append("the lane is not the hull's beam from the bow, as long as the charge")
		rig.tick()
	assert_eq(bad, [] as Array[String])
	assert_eq(rig.box.damage, REST)


func test_a_line_up_that_never_aims_gives_up_at_the_cap() -> void:
	var rig := _rig()
	rig.turn_rate = 0.0
	rig.aim_at(Vector2(500.0, 0.0))
	rig.cycle.begin(Vector2.ZERO, rig.heading)
	for i in 63:
		rig.tick()
	assert_eq(rig.cycle.step(), Step.LINE_UP, "one tick before the cap")
	rig.tick()
	assert_eq(rig.steps, [Step.LINE_UP, Step.IDLE] as Array[int], "at the cap")
	assert_eq([rig.cycle.aborts(), rig.cycle.charges()], [1, 0])
	assert_false(rig.lane.is_shown() or rig.mover.is_boosting())


func test_begin_is_ignored_while_a_cycle_runs() -> void:
	var rig := _rig()
	rig.cycle.begin(Vector2.ZERO, rig.heading)
	_to_step(rig, Step.WIND_UP)
	rig.cycle.begin(Vector2.ZERO, rig.heading)
	assert_eq(rig.cycle.step(), Step.WIND_UP)


# ── The aim and the freeze ───────────────────────────────────────────────────────────────────────

func test_the_aim_leads_the_target_and_outlives_it() -> void:
	var rig := _rig()
	rig.turn_rate = 0.0
	rig.cycle.begin(Vector2.ZERO, rig.heading)
	rig.aim_at(Vector2(192.0, 0.0), Vector2(0.0, 100.0))
	rig.tick()
	assert_eq(rig.cycle.aim_point(), rig.target.predicted_position(0.3), "192 px at 640 px/s: 0.3 s ahead, exactly")
	rig.aim_at(Vector2(1000.0, 0.0), Vector2(0.0, 100.0))
	rig.tick()
	assert_eq(rig.cycle.aim_point(), rig.target.predicted_position(0.6), "the lead stops at lead_max")
	rig.aim_at(Vector2(10.0, 0.0), Vector2(0.0, 100.0))
	rig.tick()
	assert_eq(rig.cycle.aim_point(), rig.target.predicted_position(0.15), "and at lead_min")
	var last := rig.cycle.aim_point()
	rig.target.has_target = false
	rig.target.position = Vector2(-300.0, 0.0)
	rig.tick()
	assert_eq(rig.cycle.aim_point(), last, "a lost target: the last aim stands")


func test_the_line_freezes_at_the_fraction_and_never_moves_again() -> void:
	var rig := _rig()
	rig.cycle.begin(Vector2.ZERO, rig.heading)
	_to_step(rig, Step.WIND_UP)
	for i in 31:
		rig.tick()
	assert_false(rig.cycle.line_frozen(), "one tick before wind_up x track_fraction")
	var straight := rig.cycle.charge_dir()
	rig.aim_at(Vector2(100.0, 500.0))
	rig.tick()
	assert_true(rig.cycle.line_frozen(), "on it")
	assert_gt(absf(straight.angle_to(rig.cycle.charge_dir())), 0.01, "until then the line followed the target")
	assert_eq(rig.cycle.charge_dir(), rig.heading, "the line is the nose")
	var line := [rig.cycle.charge_dir(), rig.cycle.charge_point(), rig.cycle.charge_length()]
	rig.aim_at(Vector2(-900.0, -400.0))
	_to_step(rig, Step.CHARGE)
	assert_eq([rig.cycle.charge_dir(), rig.cycle.charge_point(), rig.cycle.charge_length()], line, "the target moved, the line did not")
	_to_step(rig, Step.RECOVER)
	assert_eq(rig.heading, line[0], "the charge ran down the line")
	assert_almost_eq(rig.actor.global_position.angle_to(line[0]), 0.0, 0.001)


func test_a_cone_bends_the_aim_and_snaps_the_nose_at_the_freeze() -> void:
	var params := _params()
	params.aim_tolerance_deg = 40.0
	var rig := _rig(params)
	var limit := deg_to_rad(30.0)
	rig.cone = func(v: Vector2) -> Vector2: return Vector2.DOWN.rotated(clampf(Vector2.DOWN.angle_to(v), -limit, limit))
	rig.turn_rate = 0.0
	rig.heading = Vector2.DOWN.rotated(deg_to_rad(60.0))
	rig.aim_at(rig.heading * 500.0)
	rig.cycle.begin(Vector2.ZERO, rig.heading)
	_to_step(rig, Step.WIND_UP)
	assert_almost_eq(rig.cycle.aim_point(), Vector2.DOWN.rotated(limit) * 500.0, Vector2(0.01, 0.01), "the aim bent into the cone, as far away as before")
	assert_almost_eq(rad_to_deg(Vector2.DOWN.angle_to(rig.heading)), 60.0, 0.01, "the nose is free until the freeze")
	_to_freeze(rig)
	assert_almost_eq(rad_to_deg(Vector2.DOWN.angle_to(rig.heading)), 30.0, 0.01, "then it snaps onto the line")
	assert_almost_eq(rad_to_deg(Vector2.DOWN.angle_to(rig.cycle.charge_dir())), 30.0, 0.01)


# ── The charge's length ──────────────────────────────────────────────────────────────────────────

func test_the_charge_is_whole_ticks_and_never_passes_the_limit(row: Array = use_parameters([
	# limit px, crawl px/s through the wind-up
	[300.0, 64.0], [304.9, 64.0], [300.0, 0.0], [9.0, 0.0],
])) -> void:
	var rig := _rig()
	rig.aim_at(Vector2(0.0, 2000.0))
	rig.crawl = row[1]
	rig.limit = func(_pos: Vector2, _dir: Vector2) -> float: return row[0]
	rig.cycle.begin(Vector2.ZERO, rig.heading)
	var froze_at := _to_freeze(rig)
	assert_eq([rig.cycle.charge_length(), rig.cycle.charge_limit()], [row[0], row[0]])
	_to_step(rig, Step.CHARGE)
	if row[1] > 0.0:
		assert_gt(rig.actor.global_position.y - froze_at.y, 30.0, "CONTROL: the hull crawled on after the freeze")
	_to_step(rig, Step.RECOVER)
	var flown := (rig.actor.global_position - froze_at).dot(rig.cycle.charge_dir())
	assert_lte(flown, row[0] + 0.01, "%s: measured from where the line froze, never past the limit" % [row])
	assert_gt(flown, row[0] - TICK_PX - 0.01, "%s: and at most one tick short of it" % [row])


func test_max_time_caps_the_charge_and_no_boundary_reads_as_infinite() -> void:
	var params := _params()
	params.max_time = 0.5
	var rig := _rig(params)
	rig.aim_at(Vector2(0.0, 2000.0))
	rig.cycle.begin(Vector2.ZERO, rig.heading)
	_to_step(rig, Step.RECOVER)
	assert_eq(rig.cycle.charge_length(), 320.0)
	assert_eq(rig.cycle.charge_limit(), INF)
	assert_almost_eq(rig.actor.global_position.y, 320.0, 0.01)


func test_a_charge_shorter_than_min_length_is_called_off_at_the_freeze(row: Array = use_parameters([
	# min_length, limit, charges
	[240.0, 239.0, false], [240.0, 240.0, true], [0.0, 0.0, true],
])) -> void:
	var params := _params()
	params.min_length = row[0]
	var rig := _rig(params)
	rig.limit = func(_pos: Vector2, _dir: Vector2) -> float: return row[1]
	rig.cycle.begin(Vector2.ZERO, rig.heading)
	_to_freeze(rig)
	if row[2]:
		assert_eq(rig.cycle.step(), Step.WIND_UP, "%s: it goes on" % [row])
		_to_step(rig, Step.RECOVER)
		assert_eq([rig.cycle.charges(), rig.cycle.aborts()], [1, 0])
		return
	assert_eq(rig.steps, [Step.LINE_UP, Step.WIND_UP, Step.IDLE] as Array[int], "%s: over on the freeze tick" % [row])
	assert_eq([rig.cycle.charges(), rig.cycle.aborts()], [0, 1])
	assert_false(rig.lane.is_shown() or rig.mover.is_boosting())
	assert_eq(rig.box.damage, REST)


# ── Cancel ───────────────────────────────────────────────────────────────────────────────────────

func test_cancel_puts_everything_back_from_every_step(step: int = use_parameters([Step.LINE_UP, Step.WIND_UP, Step.CHARGE, Step.RECOVER])) -> void:
	var rig := _rig()
	rig.cycle.begin(Vector2.ZERO, rig.heading)
	_to_step(rig, step)
	if step != Step.LINE_UP:  # already aimed: a tick would leave it
		rig.tick()
	assert_eq(rig.cycle.step(), step)
	if step == Step.CHARGE:
		assert_true(rig.mover.is_boosting() and rig.box.damage == RAM, "CONTROL: the charge is running")
	var frozen := rig.cycle.line_frozen()
	var line := [rig.cycle.charge_dir(), rig.cycle.charge_point(), rig.cycle.charge_length()]
	var at: String = Step.keys()[step]
	assert_true(rig.cycle.cancel(), "%s: something was cancelled" % at)
	assert_eq([rig.cycle.step(), rig.steps[-1]], [Step.IDLE, Step.IDLE], "%s: idle, and it says so" % at)
	assert_eq(rig.box.damage, REST, at)
	assert_false(rig.lane.is_shown(), at)
	assert_false(rig.mover.is_boosting(), at)
	assert_eq(rig.cycle.line_frozen(), frozen, "%s: the flag stays until the next begin" % at)
	assert_eq([rig.cycle.charge_dir(), rig.cycle.charge_point(), rig.cycle.charge_length()], line, "%s: so does the line" % at)
	var said := rig.steps.size()
	assert_false(rig.cycle.cancel(), "%s: nothing left to cancel" % at)
	assert_eq(rig.steps.size(), said, "%s: and no second signal" % at)
	rig.cycle.begin(rig.actor.global_position, rig.heading)
	assert_eq([rig.cycle.step(), rig.cycle.line_frozen()], [Step.LINE_UP, false], "%s: a new cycle starts clean" % at)


func test_a_cycle_with_nothing_to_drive_is_safe() -> void:
	var cycle := RamCycle.new(RamCycle.Params.new(), null, null, null, Vector2.ZERO)
	assert_false(cycle.cancel())
	assert_eq(cycle.tick(DT, Vector2.ZERO, Vector2.RIGHT, TargetInfo.new(), Callable()), Vector2.RIGHT, "IDLE hands the heading back")
	assert_eq([cycle.step(), cycle.is_active(), cycle.line_frozen(), cycle.aborts(), cycle.charges(), cycle.charge_dir(), cycle.charge_point(), cycle.charge_length(),
			cycle.charge_limit(), cycle.aim_point(), cycle.lane()],
			[Step.IDLE, false, false, 0, 0, Vector2.ZERO, Vector2.ZERO, 0.0, INF, Vector2.ZERO, null])
