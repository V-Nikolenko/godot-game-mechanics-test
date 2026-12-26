## The Dreadnought's critical ram (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.10; Phase 12 t10): in `critical` with at least one engine the hull lines its nose
## up on the player at the jets rate, draws a lane from the bow, freezes the line, charges along its own nose at 560 px/s with ram damage 35 and then recovers,
## open to punishment. Intent tests; the row numbers of the plan's list are the section headers. Both harnesses unless a row names one.
##
## Spawned through `tests/helpers/dreadnought_fixture.gd` with `ram` true (quiet otherwise: attack caps 0, escort caps 0), physics off and HAND-TICKED
## (`hand_tick`: the position written from the velocity). A boost row starts with `_fresh_idle_delta()` (a hand-ticked `move_and_slide()` moves by the idle delta).
## Row 8(a) is brain-ticked with its own rounds returned to their pools at their own life; row 8(b) is real physics at 16x (tick-paced: Ph12 t1 rule 1).
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const FIXTURE: GDScript = preload("res://tests/helpers/dreadnought_fixture.gd")
const SHIPPED: DreadnoughtConfig = preload("res://assault/scenes/enemies/dreadnought/dreadnought_config.tres")  # read only
const SHIP_SCENE: PackedScene = preload("res://open_space/scenes/entities/player/player_ship.tscn")
const FIGHTER_SCENE: PackedScene = preload("res://assault/scenes/player/player_fighter.tscn")
const BrainPhase := DreadnoughtBrain.Phase
const TurnRequest := DreadnoughtBrain.TurnRequest

const MODES := ["open_space", "assault"]
const DT := 1.0 / 60.0
const HULL_HALF := Vector2(104.0, 224.0)
const AHEAD_DIST := 700.0
const FAR := Vector2(640.0, 6000.0)
const TUBE := &"torpedo_tube"
const RACK := &"missile_rack"
const PORT := &"broadside_port"
const STARBOARD := &"broadside_starboard"
const WEAPONS: Array[StringName] = [TUBE, RACK, PORT, STARBOARD]
const _FROZEN_TIME_SCALE := 1e-6  # `_fresh_idle_delta()`
const _SPEEDUP := 16

var _roots: Array[Node] = []
var _idle_frozen: bool = false
var _saved_idle_time_scale: float = 1.0
var _saved_time_scale: float = 1.0
var _saved_ticks: int = 60
var _saved_max_steps: int = 8
var _clock_scaled: bool = false


class FixtureShip extends Node2D:
	var taken: Array[int] = []
	func _on_damage(d: int) -> void:
		taken.append(d)


func after_each() -> void:
	_thaw_idle_clock()
	_restore_clock()
	_roots.clear()


# ── Helpers ──────────────────────────────────────────────────────────────────────────────────────

func _fresh_idle_delta() -> void:
	if not _idle_frozen:
		_idle_frozen = true
		_saved_idle_time_scale = Engine.time_scale
		Engine.time_scale = _saved_idle_time_scale * _FROZEN_TIME_SCALE
	await get_tree().process_frame


func _thaw_idle_clock() -> void:
	if not _idle_frozen:
		return
	_idle_frozen = false
	Engine.time_scale = _saved_idle_time_scale


func _scale_clock() -> void:
	if _clock_scaled:
		return
	_saved_time_scale = Engine.time_scale
	_saved_ticks = Engine.physics_ticks_per_second
	_saved_max_steps = Engine.max_physics_steps_per_frame
	_clock_scaled = true
	Engine.physics_ticks_per_second = _saved_ticks * _SPEEDUP
	Engine.max_physics_steps_per_frame = _saved_max_steps * _SPEEDUP
	Engine.time_scale = _saved_time_scale * _SPEEDUP


func _restore_clock() -> void:
	if not _clock_scaled:
		return
	_clock_scaled = false
	Engine.time_scale = _saved_time_scale
	Engine.physics_ticks_per_second = _saved_ticks
	Engine.max_physics_steps_per_frame = _saved_max_steps


## A fresh harness world; an earlier world of this test leaves the tree first (its player and camera would still resolve).
func _world(mode: String):
	for old in _roots:
		if is_instance_valid(old) and old.is_inside_tree():
			old.get_parent().remove_child(old)
	var h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	_roots.append(h.root)
	h.player.global_position = FAR
	return h


## A quiet Dreadnought that may ram (`ram_first_delay` shipped unless [param props] writes it).
func _spawn(h, props: Dictionary = {}, opts: Dictionary = {}) -> Dreadnought:
	# BARE (no mounts): every row spawned here asserts nothing about weapons (the loud rows 8 spawn through the fixture directly); tests/README.md -> Gate time.
	var o := {"ram": true, "bare": true, "props": props}
	o.merge(opts, true)
	return FIXTURE.spawn(h, o)


## `critical` through the real damage path (the core below its ratio).
func _critical(d: Dreadnought) -> void:
	FIXTURE.ladder(d, [[Dreadnought.CORE, SHIPPED.critical_core_ratio - 0.05]])


func _phase(d: Dreadnought) -> int:
	return d.brain().phase


func _in_cycle(d: Dreadnought) -> bool:
	var p := _phase(d)
	return p == BrainPhase.LINE_UP or p == BrainPhase.WIND_UP or p == BrainPhase.CHARGE


## The player [param dist] px along the hull's nose.
func _ahead(h, d: Dreadnought, dist: float = AHEAD_DIST) -> void:
	h.player.global_position = d.global_position + d.brain().heading() * dist
	h.player.velocity = Vector2.ZERO


## The mode's row-2 placement: Open Space `AHEAD_DIST` along the nose; Assault 200 px below the lower leg at the hull's x.
func _place_straight(mode: String, h, d: Dreadnought) -> void:
	if mode == "open_space":
		_ahead(h, d)
	else:
		h.player.global_position = Vector2(d.global_position.x, SHIPPED.assault_leg_low_y + 200.0)
		h.player.velocity = Vector2.ZERO


## A ram LINE_UP that needs a 90 degree turn toward [param side] (+1 port, -1 starboard), `ram_first_delay` 0: Open Space the hull heads down and the player
## sits abeam on that side; Assault the hull is hand-placed heading right (a starboard turn) or left (port) and the player is directly below, so the
## clamped aim is straight down. [param dead] lists engines destroyed first (the real ladder). Returns [h, d].
func _turn_setup(mode: String, side: int, dead: Array = [], props: Dictionary = {}) -> Array:
	var h = _world(mode)
	var writes := {"ram_first_delay": 0.0}
	writes.merge(props, true)
	var d := _spawn(h, writes)
	if mode == "assault":
		d.rotation = PI / 2.0 if side > 0 else -PI / 2.0
	var steps: Array = []
	steps.append_array(dead)
	steps.append([Dreadnought.CORE, SHIPPED.critical_core_ratio - 0.05])
	FIXTURE.ladder(d, steps)
	if mode == "open_space":
		h.player.global_position = d.global_position + Vector2(float(side) * AHEAD_DIST, 0.0)
	else:
		h.player.global_position = d.global_position + Vector2(0.0, 340.0)
	return [h, d]


## Hand ticks until [param stop] is true after a tick (or [param seconds] pass); [param each] runs before every tick. Returns the seconds ticked, -1.0 when
## [param stop] never held.
func _until(d: Dreadnought, seconds: float, stop: Callable, each: Callable = Callable()) -> float:
	for i in roundi(seconds / DT):
		if each.is_valid():
			each.call()
		FIXTURE.hand_tick(d, DT)
		if stop.call():
			return float(i + 1) * DT
	return -1.0


## The nose from the hull's `rotation` (local +y), never the brain's heading.
func _nose(d: Dreadnought) -> Vector2:
	return Vector2.DOWN.rotated(d.rotation)


## The hull rectangle's four world corners.
func _corners(d: Dreadnought) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			out.append(d.global_transform * Vector2(sx * HULL_HALF.x, sy * HULL_HALF.y))
	return out


## The signed angle swept by the brain's heading over [param seconds] of LINE_UP ticks (positive = starboard).
func _swept(d: Dreadnought, seconds: float) -> float:
	var total := 0.0
	var prev := d.brain().heading()
	for i in roundi(seconds / DT):
		FIXTURE.hand_tick(d, DT)
		var now := d.brain().heading()
		total += prev.angle_to(now)
		prev = now
	return total


## A part's hurt radius (px) of a player scene: the circle's radius x its node scale, else the shape's half-diagonal.
func _hurt_radius(scene: PackedScene) -> float:
	var p := scene.instantiate()
	var radius := 0.0
	for node in p.find_children("*", "CollisionShape2D", true, false):
		if node.get_parent() is HurtBox:
			var s := (node as CollisionShape2D).shape
			var k: float = (node as CollisionShape2D).scale.x
			radius = maxf(radius, (s as CircleShape2D).radius * k if s is CircleShape2D else s.get_rect().size.length() * 0.5 * k)
	p.free()
	return radius


func _cruise(scene: PackedScene) -> float:
	var p := scene.instantiate()
	var v: float = p.cruise_speed()
	p.free()
	return v


## A player-side HurtBox that records what a touch deals; [param box] enters it through its real `area_entered` path.
func _touch(h, d: Dreadnought) -> int:
	var ship := FixtureShip.new()
	var hb := HurtBox.new()
	hb.name = "HurtBox"
	hb.received_damage.connect(ship._on_damage)
	ship.add_child(hb)
	h.root.add_child(ship)
	hb.area_entered.emit(d.contact_hit_box)
	var dealt: int = ship.taken[0] if not ship.taken.is_empty() else -1
	ship.free()
	return dealt


# ══ 1. The cycle ═════════════════════════════════════════════════════════════════════════════════

func test_no_ram_before_critical(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h, {"ram_first_delay": 0.0})
	var brain := d.brain()
	assert_false(brain.movement_snapshot()[6], "%s: ram_enabled is false before critical" % mode)
	var saw := [false]
	_until(d, 30.0, func() -> bool: return false, func() -> void:
		_place_straight(mode, h, d)
		if _in_cycle(d) or _phase(d) == BrainPhase.RECOVER:
			saw[0] = true)
	assert_false(saw[0], "%s: no LINE_UP, WIND_UP, CHARGE or RECOVER in 30 s of hunting" % mode)
	assert_eq(brain.ram_charges(), 0, "%s: no charge" % mode)


func test_critical_runs_line_up_wind_up_charge_recover_in_order(mode: String = use_parameters(MODES)) -> void:
	await _fresh_idle_delta()
	var built := _turn_setup(mode, -1, [], {"ram_first_delay": SHIPPED.ram_first_delay})
	var h = built[0]
	var d: Dreadnought = built[1]
	var brain := d.brain()
	var tol := deg_to_rad(SHIPPED.ram_aim_tolerance_deg)
	var seq: Array[int] = []
	var t_wind_up := [-1.0]
	var t := [0.0]
	var bad: Array[String] = []
	var prev := [d.global_position, _phase(d)]
	var each := func() -> void:
		prev[0] = d.global_position
		prev[1] = _phase(d)
		t[0] += DT
	var stop := func() -> bool:
		var p := _phase(d)
		if seq.is_empty() or seq[-1] != p:
			seq.append(p)
		var was: int = prev[1]
		var before: Vector2 = prev[0]
		var angle: float = absf(brain.heading().angle_to(brain.ram_aim_point() - before))
		if was == BrainPhase.LINE_UP and p == BrainPhase.LINE_UP and angle <= tol - deg_to_rad(0.3):
			bad.append("t=%.2f still LINE_UP within tolerance (%.1f deg)" % [t[0], rad_to_deg(angle)])
		if was == BrainPhase.LINE_UP and p == BrainPhase.WIND_UP:
			t_wind_up[0] = t[0]
			if angle > tol + deg_to_rad(0.3):
				bad.append("WIND_UP began %.1f deg off the aim" % rad_to_deg(angle))
		return seq.size() >= 6
	_until(d, 30.0, stop, each)
	assert_eq(seq, [BrainPhase.HUNT, BrainPhase.LINE_UP, BrainPhase.WIND_UP, BrainPhase.CHARGE, BrainPhase.RECOVER, BrainPhase.HUNT],
			"%s: the cycle runs in order" % mode)
	assert_gte(t_wind_up[0], SHIPPED.ram_first_delay - DT, "%s: the first WIND_UP is no earlier than ram_first_delay after critical" % mode)
	assert_eq(bad, [] as Array[String], "%s: LINE_UP ends on the first tick the nose is within the tolerance" % mode)
	assert_eq(brain.ram_aborts(), 0)
	assert_eq(brain.ram_charges(), 1)


# ══ 2. The freeze, the nose and the overshoot ════════════════════════════════════════════════════

func test_the_line_freezes_the_charge_runs_down_the_nose_and_overshoots(mode: String = use_parameters(MODES)) -> void:
	await _fresh_idle_delta()
	var h = _world(mode)
	var d := _spawn(h, {"ram_first_delay": 0.3})
	_critical(d)
	var brain := d.brain()
	var frozen_dir := [Vector2.ZERO]
	var frozen_pos := [Vector2.ZERO]
	var nose_err := [0.0]
	var crossed := [false]
	var lane_bad: Array[String] = []
	var charge_ticks := [0]
	var stop := func() -> bool:
		if brain.ram_line_frozen() and frozen_dir[0] == Vector2.ZERO:
			frozen_dir[0] = brain.charge_dir()
			frozen_pos[0] = d.global_position
		if frozen_dir[0] != Vector2.ZERO and not brain.charge_dir().is_equal_approx(frozen_dir[0]):
			lane_bad.append("charge_dir moved after the freeze")
		var lane := brain.ram_lane()
		if _phase(d) == BrainPhase.WIND_UP:
			if not lane.is_shown() or not is_equal_approx(lane.lane_width(), HULL_HALF.x * 2.0) \
					or not is_equal_approx(lane.lane_length(), brain.charge_length()) or not is_equal_approx(lane.lane_bow_y(), HULL_HALF.y):
				lane_bad.append("lane %s w %.1f l %.1f bow %.1f vs charge %.1f" % [lane.is_shown(), lane.lane_width(), lane.lane_length(), lane.lane_bow_y(), brain.charge_length()])
		if _phase(d) == BrainPhase.CHARGE:
			charge_ticks[0] += 1
			nose_err[0] = maxf(nose_err[0], absf(_nose(d).angle_to(brain.charge_dir())))
			if (d.global_position - brain.charge_point()).dot(brain.charge_dir()) >= 0.0:
				crossed[0] = true
		return _phase(d) == BrainPhase.RECOVER
	var each := func() -> void:
		if not brain.ram_line_frozen():
			_place_straight(mode, h, d)
		else:
			# Moving the player after the freeze must not move the line.
			h.player.global_position = d.global_position + Vector2(900.0, 100.0)
	var took := _until(d, 20.0, stop, each)
	assert_gt(took, 0.0, "%s: the charge ran and RECOVER began" % mode)
	assert_gt(frozen_dir[0].length(), 0.5, "%s: the line froze" % mode)
	assert_eq(lane_bad, [] as Array[String], "%s: the lane is the beam wide from the bow along the line, its length the charge length; the line never moves" % mode)
	assert_gt(charge_ticks[0], 10, "%s: a real charge" % mode)
	assert_lt(rad_to_deg(nose_err[0]), 1.0, "%s: on every CHARGE tick the nose is within 1 degree of charge_dir (%.3f)" % [mode, rad_to_deg(nose_err[0])])
	assert_true(crossed[0], "%s: the hull centre passed charge_point" % mode)
	var overshoot := SHIPPED.ram_overshoot if mode == "open_space" else SHIPPED.assault_ram_overshoot
	var beyond := (d.global_position - brain.charge_point()).dot(brain.charge_dir())
	assert_gte(beyond, overshoot - 50.0, "%s: it stopped %.0f px beyond charge_point (overshoot %.0f - 50)" % [mode, beyond, overshoot])
	assert_lt(brain.charge_length(), SHIPPED.ram_speed * SHIPPED.ram_max_time, "%s: the time cap did not bind" % mode)
	if mode == "assault":
		assert_lt(brain.charge_length(), brain.edge_limit(), "assault: nor did the edge limit")


# ══ 3. Contact damage ════════════════════════════════════════════════════════════════════════════

func test_contact_damage_is_35_only_during_the_charge(mode: String = use_parameters(MODES)) -> void:
	await _fresh_idle_delta()
	var built := _turn_setup(mode, -1)
	var h = built[0]
	var d: Dreadnought = built[1]
	var seen := {}
	var stop := func() -> bool:
		var p := _phase(d)
		if not seen.has(p):
			seen[p] = _touch(h, d)
		return seen.has(BrainPhase.RECOVER) and _phase(d) == BrainPhase.HUNT
	_until(d, 30.0, stop)
	assert_eq(seen.get(BrainPhase.HUNT), SHIPPED.collision_damage, "%s: hunting touch is %d" % [mode, SHIPPED.collision_damage])
	assert_eq(seen.get(BrainPhase.LINE_UP), SHIPPED.collision_damage, "%s: LINE_UP" % mode)
	assert_eq(seen.get(BrainPhase.WIND_UP), SHIPPED.collision_damage, "%s: WIND_UP" % mode)
	assert_eq(seen.get(BrainPhase.CHARGE), SHIPPED.ram_damage, "%s: CHARGE deals the ram damage" % mode)
	assert_eq(seen.get(BrainPhase.RECOVER), SHIPPED.collision_damage, "%s: RECOVER" % mode)
	assert_eq(SHIPPED.ram_damage, 35)
	assert_eq(SHIPPED.collision_damage, 25)
	assert_eq(d.contact_hit_box.damage, SHIPPED.collision_damage, "%s: restored after the cycle" % mode)


# ══ 4. No ram without an engine ══════════════════════════════════════════════════════════════════

func test_critical_with_both_engines_dead_never_rams(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h, {"ram_first_delay": 0.0})
	FIXTURE.ladder(d, [Dreadnought.ENGINE_PORT, Dreadnought.ENGINE_STARBOARD, [Dreadnought.CORE, SHIPPED.critical_core_ratio - 0.05]])
	assert_false(d.brain().movement_snapshot()[6], "%s: ram_enabled false" % mode)
	var saw := [false]
	_until(d, 20.0, func() -> bool: return false, func() -> void:
		_place_straight(mode, h, d)
		if _in_cycle(d):
			saw[0] = true)
	assert_false(saw[0], "%s: no ram in 20 s" % mode)
	assert_eq(d.brain().ram_charges(), 0)
	assert_eq(_phase(d), BrainPhase.HOLD)


func test_both_engines_lost_mid_wind_up_cancel_the_cycle(mode: String = use_parameters(MODES)) -> void:
	await _fresh_idle_delta()
	var built := _turn_setup(mode, -1)
	var h = built[0]
	var d: Dreadnought = built[1]
	var brain := d.brain()
	assert_gt(_until(d, 10.0, func() -> bool: return _phase(d) == BrainPhase.WIND_UP), 0.0, "%s: reached WIND_UP" % mode)
	assert_true(brain.ram_lane().is_shown())
	FIXTURE.ladder(d, [Dreadnought.ENGINE_PORT, Dreadnought.ENGINE_STARBOARD])
	FIXTURE.hand_tick(d, DT)
	assert_eq(_phase(d), BrainPhase.HOLD, "%s: HOLD at once" % mode)
	assert_false(brain.ram_lane().is_shown(), "%s: the lane is gone" % mode)
	assert_eq(d.contact_hit_box.damage, SHIPPED.collision_damage)
	assert_false(d.get_node("EnemyMover").is_boosting(), "%s: no boost" % mode)
	_until(d, 5.0, func() -> bool: return false)
	assert_eq(brain.ram_charges(), 0, "%s: nothing charged" % mode)
	assert_eq(_phase(d), BrainPhase.HOLD)


func test_one_engine_lost_mid_cycle_keeps_the_cycle(mode: String = use_parameters(MODES)) -> void:
	await _fresh_idle_delta()
	var built := _turn_setup(mode, -1)
	var d: Dreadnought = built[1]
	assert_gt(_until(d, 10.0, func() -> bool: return _phase(d) == BrainPhase.WIND_UP), 0.0)
	FIXTURE.kill_part(d, Dreadnought.ENGINE_PORT)
	assert_gt(_until(d, 5.0, func() -> bool: return _phase(d) == BrainPhase.CHARGE), 0.0, "%s: the charge still came" % mode)


func test_an_emp_cancels_a_charge_in_flight(mode: String = use_parameters(MODES)) -> void:
	await _fresh_idle_delta()
	var built := _turn_setup(mode, -1)
	var d: Dreadnought = built[1]
	assert_gt(_until(d, 12.0, func() -> bool: return _phase(d) == BrainPhase.CHARGE), 0.0)
	assert_eq(d.contact_hit_box.damage, SHIPPED.ram_damage)
	d.apply_emp(1.0, null)
	assert_eq(_phase(d), BrainPhase.HUNT, "%s: back to HUNT" % mode)
	assert_eq(d.contact_hit_box.damage, SHIPPED.collision_damage, "%s: the 35 is gone" % mode)
	assert_false(d.get_node("EnemyMover").is_boosting(), "%s: the boost is gone" % mode)
	assert_false(d.brain().ram_lane().is_shown())


## Phase 20 t4: white = the aim is frozen, so the engines turn white on the tick the line freezes, not when the charge starts.
func test_the_engine_lights_are_yellow_until_the_line_freezes_and_white_from_it(mode: String = use_parameters(MODES)) -> void:
	await _fresh_idle_delta()
	var built := _turn_setup(mode, -1)
	var d: Dreadnought = built[1]
	var log: Array = []
	_until(d, 12.0, func() -> bool:
		var lights: Array = [Dreadnought.ENGINE_PORT, Dreadnought.ENGINE_STARBOARD].map(
				func(id: StringName) -> int: return (d.part(id).get_node("Light") as StateLight).get_state())
		log.append([_phase(d), d.brain().ram_line_frozen(), lights])
		return _phase(d) == BrainPhase.RECOVER)
	var bad: Array[String] = []
	var tracking := 0
	var frozen := 0
	for entry: Array in log:
		var want: int = StateLight.State.OFF
		if entry[0] == BrainPhase.WIND_UP:
			want = StateLight.State.COMMIT if entry[1] else StateLight.State.CHARGING
			tracking += 0 if entry[1] else 1
			frozen += 1 if entry[1] else 0
		elif entry[0] == BrainPhase.CHARGE:
			want = StateLight.State.COMMIT
		if entry[2] != [want, want]:
			bad.append("phase %d frozen %s: %s, wants %d" % [entry[0], entry[1], entry[2], want])
	assert_eq(bad, [] as Array[String], "%s: yellow while it tracks, white from the freeze" % mode)
	assert_gt(tracking, 0, "%s: sanity: wind-up ticks before the freeze" % mode)
	assert_gt(frozen, 0, "%s: sanity: wind-up ticks after it" % mode)


# ══ 5. One engine: the LINE_UP rates per side ════════════════════════════════════════════════════

func test_one_engine_line_up_turns_at_the_side_rates_times_the_jets_factor(params = use_parameters([
		["open_space", &"engine_port"], ["open_space", &"engine_starboard"], ["assault", &"engine_port"], ["assault", &"engine_starboard"]])) -> void:
	var mode: String = params[0]
	var dead: StringName = params[1]
	var dead_side := 1 if dead == &"engine_port" else -1
	await _fresh_idle_delta()
	var rate := SHIPPED.turn_rate if mode == "open_space" else SHIPPED.assault_turn_rate
	var omega_dead := rate + SHIPPED.one_engine_yaw_bias
	var omega_live := rate * SHIPPED.one_engine_live_turn - SHIPPED.one_engine_yaw_bias
	var measured := {}
	for side in [dead_side, -dead_side]:
		var built := _turn_setup(mode, side, [dead])
		var d: Dreadnought = built[1]
		assert_eq(d.dead_engine_side(), dead_side, "precondition: listing, dead side %d" % dead_side)
		var swept := _swept(d, 0.5)
		# Positive = starboard (the angle increasing); a port turn sweeps negative.
		var towards := -swept if side > 0 else swept
		assert_gt(towards, 0.0, "%s: the nose turned toward side %d" % [mode, side])
		var expected := (omega_dead if side == dead_side else omega_live) * SHIPPED.jets_turn_factor
		assert_almost_eq(towards / 0.5, expected, expected * 0.05, "%s: the %s-side LINE_UP rate is omega x %.1f" % [mode, "dead" if side == dead_side else "live", SHIPPED.jets_turn_factor])
		measured[side == dead_side] = towards / 0.5
		assert_eq(_phase(d), BrainPhase.LINE_UP, "%s: still lining up after 0.5 s" % mode)
		var rest := _until(d, SHIPPED.ram_line_up_cap + 0.5, func() -> bool: return _phase(d) == BrainPhase.WIND_UP)
		assert_gt(rest, 0.0, "%s: side %d reached WIND_UP before the cap" % [mode, side])
		assert_eq(d.brain().ram_aborts(), 0, "%s: no abort" % mode)
	var ratio: float = measured[true] / measured[false]
	var want := omega_dead / omega_live
	assert_almost_eq(ratio, want, want * 0.10, "%s: rate_dead / rate_live %.3f equals the config formula %.3f" % [mode, ratio, want])
	assert_gt(ratio, 1.0)


# ══ 6. Assault: the dive stays in the world ══════════════════════════════════════════════════════

func _rect_ok(d: Dreadnought, rect: Rect2) -> bool:
	for c in _corners(d):
		if not rect.grow(0.01).has_point(c):
			return false
	return true


func test_assault_dive_cone_and_the_hull_stays_inside_the_projectile_rect(params = use_parameters([
		["below centre", Vector2(640.0, 600.0)], ["left", Vector2(150.0, 560.0)], ["right", Vector2(1130.0, 560.0)],
		["under the left leg end", Vector2(260.0, 640.0)], ["under the right leg end", Vector2(1020.0, 640.0)],
		["the lowest", Vector2(640.0, 1080.0)]])) -> void:
	await _fresh_idle_delta()
	var label: String = params[0]
	var h = _world("assault")
	h.player.global_position = params[1]
	var d := _spawn(h, {"ram_first_delay": 0.2})
	_critical(d)
	var brain := d.brain()
	var rect := EnemyWorld.projectile_world_rect(get_tree())
	var outside: Array[String] = []
	var max_from_vertical := [0.0]
	var bow_gap := [INF]
	var started := [false]
	var stop := func() -> bool:
		if _phase(d) != BrainPhase.HUNT or brain.ram_charges() > 0:
			started[0] = true
		if started[0] and not _rect_ok(d, rect):
			outside.append("phase %d at %s" % [_phase(d), d.global_position])
		if _phase(d) == BrainPhase.CHARGE:
			max_from_vertical[0] = maxf(max_from_vertical[0], absf(rad_to_deg(Vector2.DOWN.angle_to(brain.charge_dir()))))
		if _phase(d) == BrainPhase.RECOVER:
			for c in _corners(d):
				bow_gap[0] = minf(bow_gap[0], minf(rect.end.y - c.y, minf(rect.end.x - c.x, c.x - rect.position.x)))
		return brain.ram_charges() > 0 and _phase(d) == BrainPhase.HUNT
	assert_gt(_until(d, 25.0, stop), 0.0, "%s: a cycle ran" % label)
	assert_eq(outside, [] as Array[String], "%s: the hull's four corners stayed inside projectile_world_rect from LINE_UP to the end of RECOVER" % label)
	assert_lte(max_from_vertical[0], SHIPPED.assault_ram_max_from_vertical + 0.5, "%s: the dive is within %.0f degrees of down (%.1f)" % [label, SHIPPED.assault_ram_max_from_vertical, max_from_vertical[0]])
	if label == "the lowest":
		assert_almost_eq(brain.charge_length(), brain.edge_limit(), 0.01, "the edge limit bound from the lowest position")
		assert_lt(brain.edge_limit(), SHIPPED.ram_speed * SHIPPED.ram_max_time)


func test_assault_the_bow_stops_the_margin_inside_the_rect_from_the_lowest_position() -> void:
	await _fresh_idle_delta()
	var h = _world("assault")
	h.player.global_position = Vector2(640.0, 1080.0)
	var d := _spawn(h, {"ram_first_delay": 0.2})
	_critical(d)
	var rect := EnemyWorld.projectile_world_rect(get_tree())
	var deepest := [-INF]
	var stop := func() -> bool:
		if _phase(d) == BrainPhase.CHARGE:
			for c in _corners(d):
				deepest[0] = maxf(deepest[0], c.y)
		return _phase(d) == BrainPhase.RECOVER
	assert_gt(_until(d, 25.0, stop), 0.0)
	assert_lte(deepest[0], rect.end.y - SHIPPED.assault_ram_edge_margin + 0.01, "the bow never passed %d px inside the rect (deepest %.1f of %.1f)" % [SHIPPED.assault_ram_edge_margin, deepest[0], rect.end.y])
	assert_gt(deepest[0], rect.end.y - SHIPPED.assault_ram_edge_margin - 45.0, "and it did run to the limit (not a vacuous stop)")


# ══ 7. Fairness and the lane ═════════════════════════════════════════════════════════════════════

func test_the_lane_leaves_time_to_step_out_at_each_players_cruise_speed() -> void:
	var window := SHIPPED.ram_wind_up_seconds * (1.0 - SHIPPED.ram_track_fraction)
	for scene in [FIGHTER_SCENE, SHIP_SCENE]:
		var need := (HULL_HALF.x + _hurt_radius(scene)) / _cruise(scene) + 0.25
		assert_gte(window, need, "%s: %.2f s of frozen lane >= %.2f s to clear it" % [scene.resource_path.get_file(), window, need])


# ══ 8. Own fire never hits it while it moves ═════════════════════════════════════════════════════

func _life(round_node: Node) -> float:
	if round_node is EnemyRocket:
		return (round_node as EnemyRocket).max_time
	var lifetime := round_node.get_node_or_null(^"ProjectileLifetime")
	return float(lifetime.max_time) if lifetime != null else 18.0


## Every own rocket / torpedo in flight with the sim time it expires at (the weapons rows' record); launches counted per part.
func _watch(d: Dreadnought) -> Dictionary:
	var rec := {"t": 0.0, "live": {}, "fired": {RACK: 0, TUBE: 0}}
	for id in [RACK, TUBE]:
		for mount in d.modular_hull().mounts_of(id):
			mount.round_fired.connect(func(r: Node2D) -> void:
				rec["fired"][id] += 1
				rec["live"][r] = rec["t"] + _life(r)
				r.connect(&"expired", func() -> void: rec["live"].erase(r), CONNECT_ONE_SHOT))
	return rec


func _expire(d: Dreadnought, rec: Dictionary) -> void:
	var live: Dictionary = rec["live"]
	for r in live.keys():
		if not live.has(r) or rec["t"] < float(live[r]):
			continue
		live.erase(r)
		if not is_instance_valid(r):
			continue
		r.expired.emit()
		for child in d.get_children():
			if child is BulletPool:
				(child as BulletPool)._recycle(r)


func test_a_minute_of_critical_fire_never_flies_a_rocket_through_the_ram(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d: Dreadnought = FIXTURE.spawn(h, {"quiet": false, "props": {"escort_cap_open_space": 0, "escort_cap_assault": 0}})
	_critical(d)
	var brain := d.brain()
	var rec := _watch(d)
	var with_rocket := [0]
	var in_cycle_ticks := [0]
	var each := func() -> void:
		rec["t"] += DT
		_expire(d, rec)
		if mode == "open_space":
			h.player.global_position = d.global_position + brain.heading() * AHEAD_DIST
		else:
			h.player.global_position = Vector2(d.global_position.x, SHIPPED.assault_leg_low_y + 250.0)
		h.player.velocity = Vector2.ZERO
	var stop := func() -> bool:
		if _in_cycle(d):
			in_cycle_ticks[0] += 1
			if brain.live_own_rockets() > 0:
				with_rocket[0] += 1
		return false
	_until(d, 30.0, stop, each)
	assert_eq(with_rocket[0], 0, "%s: on no tick of LINE_UP / WIND_UP / CHARGE is an own rocket live" % mode)
	assert_gt(brain.ram_charges(), 0, "%s: the ram ran (not vacuous)" % mode)
	assert_gt(rec["fired"][RACK], 0, "%s: and the rack fired" % mode)
	assert_gt(in_cycle_ticks[0], 0)


func test_a_fan_just_before_the_delay_runs_out_postpones_the_line_up(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d: Dreadnought = FIXTURE.spawn(h, {"quiet": false, "props": {"escort_cap_open_space": 0, "escort_cap_assault": 0, "ram_first_delay": 1.2}})
	for id in [TUBE, PORT, STARBOARD]:
		FIXTURE.kill_part(d, id)
	_critical(d)
	var brain := d.brain()
	var rec := _watch(d)
	var line_up_at := [-1.0]
	var last_expired := [-1.0]
	for mount in d.modular_hull().mounts_of(RACK):
		mount.round_fired.connect(func(r: Node2D) -> void:
			r.connect(&"expired", func() -> void: last_expired[0] = rec["t"], CONNECT_ONE_SHOT))
	var each := func() -> void:
		rec["t"] += DT
		_expire(d, rec)
		if mode == "open_space":
			h.player.global_position = d.global_position + brain.heading() * AHEAD_DIST
		else:
			h.player.global_position = Vector2(d.global_position.x, SHIPPED.assault_leg_low_y + 250.0)
	var stop := func() -> bool:
		# A nose already on the aim passes LINE_UP within the one tick: the cycle is what is watched.
		if line_up_at[0] < 0.0 and _in_cycle(d):
			line_up_at[0] = rec["t"]
			return true
		return false
	_until(d, 20.0, stop, each)
	assert_gt(rec["fired"][RACK], 0, "%s: the rack fired a fan before the delay ran out" % mode)
	assert_gt(line_up_at[0], 0.0, "%s: the LINE_UP came" % mode)
	assert_gt(line_up_at[0], 1.2 + 1.0, "%s: later than ram_first_delay (%.2f s)" % [mode, line_up_at[0]])
	assert_gte(line_up_at[0] + DT, last_expired[0], "%s: not before the last rocket expired (%.2f vs %.2f)" % [mode, line_up_at[0], last_expired[0]])
	assert_eq(brain.live_own_rockets(), 0)


func test_the_charge_overtakes_its_own_torpedo_and_nothing_is_hurt() -> void:
	var h = _world("open_space")
	h.player.global_position = Vector2(640.0, 6000.0)
	var d: Dreadnought = FIXTURE.spawn(h, {"quiet": false, "physics": true, "props": {
			"escort_cap_open_space": 0, "escort_cap_assault": 0, "ram_first_delay": 2.0}})
	d.brain().turn_request = TurnRequest.STRAIGHT
	_critical(d)
	h.player.global_position = d.to_global(Vector2(0.0, AHEAD_DIST))
	var hp := {}
	for p in d.modular_hull().modules():
		hp[p.module_id] = p.health.current_health
	var torpedo := [null]
	var launch_t := [-1.0]
	var wind_up_t := [-1.0]
	var hp0 := [0]
	var tube: TurretMount = d.modular_hull().mounts_of(TUBE)[0]
	# The rack would telegraph first (the tube's head is still swinging onto the bow): park it, so the tube is the weapon that wants the lane.
	(d.modular_hull().mounts_of(RACK)[0] as TurretMount)._cooldown_left = 30.0
	tube.round_fired.connect(func(r: Node2D) -> void:
		if torpedo[0] == null:
			torpedo[0] = r
			launch_t[0] = 0.0
			hp0[0] = (r.get_node("Health") as Health).current_health)
	var brain := d.brain()
	var overlapped := [false]
	var t := 0.0
	_scale_clock()
	while t < 6.0 and not (brain.ram_charges() > 0 and _phase(d) == BrainPhase.RECOVER and overlapped[0]):
		await get_tree().physics_frame
		t += 1.0 / float(Engine.physics_ticks_per_second) * Engine.time_scale
		if torpedo[0] != null and launch_t[0] >= 0.0 and wind_up_t[0] < 0.0 and _phase(d) == BrainPhase.WIND_UP:
			wind_up_t[0] = t
		if torpedo[0] != null and launch_t[0] == 0.0:
			launch_t[0] = t
		if torpedo[0] != null and is_instance_valid(torpedo[0]) and torpedo[0].visible:
			var local: Vector2 = d.to_local((torpedo[0] as Node2D).global_position)
			if absf(local.x) <= HULL_HALF.x and absf(local.y) <= HULL_HALF.y:
				overlapped[0] = true
	assert_not_null(torpedo[0], "the tube fired a torpedo through the normal gate flow")
	assert_gt(brain.ram_charges(), 0, "the ram charged")
	assert_true(overlapped[0], "the hull rectangle overlapped its own torpedo on some tick (not vacuous)")
	assert_lte(wind_up_t[0] - launch_t[0], 1.5, "WIND_UP began within 1.5 s of the launch (%.2f s)" % (wind_up_t[0] - launch_t[0]))
	for p in d.modular_hull().modules():
		assert_gte(p.health.current_health, hp[p.module_id], "%s lost no HP" % p.module_id)
		assert_eq(p.health.current_health, hp[p.module_id], "%s HP unchanged" % p.module_id)
	if is_instance_valid(torpedo[0]):
		assert_eq((torpedo[0].get_node("Health") as Health).current_health, hp0[0], "the torpedo's Health is unchanged")


# ══ 9. The §25 row ═══════════════════════════════════════════════════════════════════════════════

func test_critical_changes_movement_including_ram_enabled(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var d := _spawn(h)
	var before := d.phase_snapshot()
	_critical(d)
	var after := d.phase_snapshot()
	assert_ne(before[&"movement"], after[&"movement"], "%s: movement differs" % mode)
	assert_false(before[&"movement"][6])
	assert_true(after[&"movement"][6], "%s: ram_enabled is the new bit" % mode)
	var h2 = _world(mode)
	var d2 := _spawn(h2)
	FIXTURE.ladder(d2, [Dreadnought.ENGINE_PORT, Dreadnought.ENGINE_STARBOARD])
	var crippled := d2.phase_snapshot()
	FIXTURE.ladder(d2, [[Dreadnought.CORE, SHIPPED.critical_core_ratio - 0.05]])
	var both := d2.phase_snapshot()
	assert_false(both[&"movement"][6], "%s: crippled then critical never enables the ram" % mode)
	var changed := 0
	for key in both:
		if both[key] != crippled[key]:
			changed += 1
	assert_gte(changed, 2, "%s: the crippled-then-critical path still changes at least two aspects" % mode)


# ══ 10. The cap and the abort ════════════════════════════════════════════════════════════════════

func test_the_line_up_cap_is_sized_from_the_config(mode: String = use_parameters(MODES)) -> void:
	var rate := SHIPPED.turn_rate if mode == "open_space" else SHIPPED.assault_turn_rate
	var omega_live := rate * SHIPPED.one_engine_live_turn - SHIPPED.one_engine_yaw_bias
	assert_gt(omega_live, 0.0)
	var need := (PI / 2.0) / (omega_live * SHIPPED.jets_turn_factor) + 0.25
	assert_gte(SHIPPED.ram_line_up_cap, need, "%s: ram_line_up_cap %.2f >= %.2f" % [mode, SHIPPED.ram_line_up_cap, need])
	assert_lt(SHIPPED.assault_turn_rate * SHIPPED.jets_turn_factor * (1.0 + SHIPPED.one_engine_yaw_bias), 2.5 + 0.2, "the fastest LINE_UP rate stays near the mover's turn cap")


func test_an_unaimed_line_up_aborts_at_the_cap_and_retries_later(mode: String = use_parameters(MODES)) -> void:
	await _fresh_idle_delta()
	var built := _turn_setup(mode, -1, [], {"ram_line_up_cap": 0.5})
	var d: Dreadnought = built[1]
	var brain := d.brain()
	var lane_seen := [false]
	var boosted := [false]
	var damage_bad := [false]
	var mover := d.get_node("EnemyMover") as EnemyMover
	var t := [0.0]
	var abort_at := [-1.0]
	var next_line_up := [-1.0]
	var each := func() -> void:
		t[0] += DT
	var stop := func() -> bool:
		if brain.ram_lane().is_shown():
			lane_seen[0] = true
		if mover.is_boosting():
			boosted[0] = true
		if d.contact_hit_box.damage != SHIPPED.collision_damage:
			damage_bad[0] = true
		if abort_at[0] < 0.0 and brain.ram_aborts() == 1:
			abort_at[0] = t[0]
		if abort_at[0] >= 0.0 and next_line_up[0] < 0.0 and _phase(d) == BrainPhase.LINE_UP:
			next_line_up[0] = t[0]
		return next_line_up[0] >= 0.0
	_until(d, 10.0, stop, each)
	assert_gt(abort_at[0], 0.0, "%s: the cap ran out not aimed: ram_aborts() 1" % mode)
	assert_almost_eq(abort_at[0], 0.5, 2.0 * DT, "%s: at the 0.5 s cap" % mode)
	assert_false(lane_seen[0], "%s: no lane was ever drawn" % mode)
	assert_false(boosted[0], "%s: no boost ran" % mode)
	assert_false(damage_bad[0], "%s: the contact damage stayed %d" % [mode, SHIPPED.collision_damage])
	assert_eq(brain.ram_charges(), 0)
	assert_gt(next_line_up[0], 0.0, "%s: it lined up again" % mode)
	assert_gte(next_line_up[0] - abort_at[0], SHIPPED.ram_retry_delay - DT, "%s: no earlier than ram_retry_delay after the abort (%.2f s)" % [mode, next_line_up[0] - abort_at[0]])


func test_the_shipped_cap_reaches_wind_up_from_the_same_setup(mode: String = use_parameters(MODES)) -> void:
	await _fresh_idle_delta()
	var built := _turn_setup(mode, -1)
	var d: Dreadnought = built[1]
	assert_gt(_until(d, 6.0, func() -> bool: return _phase(d) == BrainPhase.WIND_UP), 0.0, "%s: WIND_UP reached" % mode)
	assert_eq(d.brain().ram_aborts(), 0, "%s: with the shipped cap ram_aborts() stays 0" % mode)
