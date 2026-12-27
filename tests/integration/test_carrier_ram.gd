## The overloaded Carrier's ram (docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.10, §4.8; Phase 18 t10, task plan docs/plans/cmy1juvq601q0pk2xbat7tq2b/3-plan.md):
## with the core at 40 %, in Open Space and with a live engine, it stands still, turns its nose on the player, draws a lane, freezes it, charges to the edge of its leash circle at
## most, and then stands open. Intent tests. The rung itself, its overlay and its exhaust are in test_carrier_phases.gd.
##
## Hand-ticked at 1/60 (the `test_carrier.gd` driver), the idle clock frozen (`_fresh_idle_delta()`): a hand-ticked `move_and_slide()` moves by the idle delta, which would swing a
## boosting hull off its facing. Quiet hangars, and quiet weapons unless a row says "loud". Frame: nose = local +y, port = local +x.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const SCENE: PackedScene = preload("res://assault/scenes/enemies/carrier/carrier.tscn")
const SHIPPED: CarrierConfig = preload("res://assault/scenes/enemies/carrier/carrier_config.tres")  # read only
const INEQUALITIES: GDScript = preload("res://tests/helpers/difficulty_inequalities.gd")
const Phase := CarrierBrain.Phase
const Step := RamCycle.Step
const BeamPhase := EnemyBeam.Phase
const MountPhase := TurretMount.Phase

const DT := 1.0 / 60.0
const QUIET := 1.0e6
const LEASH := 900.0
## The leash's float slack (px).
const SLACK := 0.5
const OVERLOAD_HP := 240
const HULL := Vector2(176.0, 280.0)
const ENGINES := ["EnginePort", "EngineStarboard"]
## Three outer losses that leave both engines alive.
const LOSSES := ["HangarPort", "HangarStarboard", "GunPort"]
const STEPS := [Phase.RAM_LINE_UP, Phase.RAM_WIND_UP, Phase.RAM_CHARGE, Phase.RAM_RECOVER]
const _FROZEN_TIME_SCALE := 1e-6

var _root: Node
var _idle_frozen: bool = false
var _saved_time_scale: float = 1.0
## Rounds fired since the last tick: nothing flies in a hand-ticked row, so each goes back to its pool at once.
var _fired: Array[Node] = []


class Ship extends Node2D:
	var taken: Array[int] = []


func before_each() -> void:
	_idle_frozen = true
	_saved_time_scale = Engine.time_scale
	Engine.time_scale = _saved_time_scale * _FROZEN_TIME_SCALE
	await get_tree().process_frame


func after_each() -> void:
	if _idle_frozen:
		_idle_frozen = false
		Engine.time_scale = _saved_time_scale
	_root = null
	_fired.clear()


# ── Helpers ──────────────────────────────────────────────────────────────────────────────────────

func _world(mode: String = "open_space"):
	if _root != null and is_instance_valid(_root) and _root.is_inside_tree():
		_root.get_parent().remove_child(_root)
	var h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	_root = h.root
	h.player.global_position = Vector2(640.0, 620.0) if h.is_assault else Vector2.ZERO
	return h


## A hand-ticked, engaged carrier; [param loud]: its weapons fire.
func _spawn(h, pos: Vector2, props: Dictionary = {}, loud: bool = false) -> Carrier:
	var c := SCENE.instantiate() as Carrier
	_brain(c).start_engaged = true
	c.config.first_launch_delay = QUIET
	c.config.launch_count = 0
	c.config.assault_launch_count = 0
	if not loud:
		c.config.side_beam_first_delay = QUIET
		c.config.pulse_trigger_range = 0.0
	for key in props:
		c.config.set(key, props[key])
	c.global_position = pos
	h.root.add_child(c)
	c.set_physics_process(false)
	for mount in _mounts(c):
		mount.round_fired.connect(func(p: Node2D) -> void: _fired.append(p))
		if not loud:
			mount.telegraph_gate = func() -> bool: return false
	return c


## Overloads it, [param losses] wrecked first, and ticks once: the brain is in PANIC and the ram's clock runs.
func _overload(c: Carrier, losses: Array = LOSSES) -> void:
	for part_name in losses:
		_part(c, part_name).destroy()
	_part(c, "Core").health.set_health(OVERLOAD_HP)
	assert_eq(c.phase_driver().current_id(), &"overload", "precondition")


func _tick(c: Carrier) -> void:
	var before := c.global_position
	c._physics_process(DT)
	_return_rounds(c)
	c.global_position = before + c.velocity * DT


func _return_rounds(c: Carrier) -> void:
	if _fired.is_empty():
		return
	for pool in c.get_children():
		if pool is BulletPool:
			for round in _fired:
				(pool as BulletPool)._recycle(round)  # ignores a round of another pool
	_fired.clear()


## Ticks until [param stop] holds after a tick; [param each] runs before every tick. The ticks it took, or -1.
func _until(c: Carrier, seconds: float, stop: Callable, each: Callable = Callable()) -> int:
	for i in roundi(seconds / DT):
		if each.is_valid():
			each.call()
		_tick(c)
		if stop.call():
			return i + 1
	return -1


func _to_phase(c: Carrier, p: int, seconds: float = 20.0, each: Callable = Callable()) -> int:
	return _until(c, seconds, func() -> bool: return _brain(c).phase == p, each)


func _brain(c: Carrier) -> CarrierBrain:
	return c.get_node("Brain") as CarrierBrain


func _mover(c: Carrier) -> EnemyMover:
	return c.get_node("EnemyMover") as EnemyMover


func _part(c: Node, part_name: String) -> EnemyModule:
	return c.get_node("Modules/" + part_name) as EnemyModule


func _light(c: Carrier) -> int:
	return (c.get_node("StateLight") as StateLight).get_state()


func _mounts(c: Carrier) -> Array[TurretMount]:
	var out: Array[TurretMount] = []
	out.append_array(c.battery_mounts())
	out.append(c.bow_mount())
	out.append(c.missile_mount())
	out.append(c.stern_mount())
	return out


func _beam_on(c: Carrier) -> bool:
	for id: StringName in [&"gun_port", &"gun_starboard"]:
		var p := c.side_beam(id).phase()
		if p == BeamPhase.TELEGRAPH or p == BeamPhase.ACTIVE:
			return true
	return false


func _ring_on(c: Carrier) -> bool:
	var p := c.pulse_ring().phase()
	return p == EnergyRing.Phase.TELEGRAPH or p == EnergyRing.Phase.EXPANDING


func _nose(c: Node2D) -> Vector2:
	return Vector2.DOWN.rotated(c.rotation)


## Whatever a running cycle owns is gone, and the hull stands ([param still]; a cycle that ends by itself retreats on the same tick).
func _assert_clean(c: Carrier, what: String, still: bool = true) -> void:
	assert_false(c.ram().lane().is_shown(), "%s: no lane" % what)
	assert_false(_mover(c).is_boosting(), "%s: no boost" % what)
	assert_eq(c.contact_hit_box.damage, 15, "%s: the resting touch" % what)
	if still:
		assert_eq(c.velocity, Vector2.ZERO, "%s: it stands" % what)


## What a touch of the hull deals to a player's `HurtBox`, through its real `area_entered` path.
func _touch(c: Carrier) -> int:
	var ship := Ship.new()
	var hb := HurtBox.new()
	hb.name = "HurtBox"
	hb.received_damage.connect(func(d: int) -> void: ship.taken.append(d))
	ship.add_child(hb)
	_root.add_child(ship)
	hb.area_entered.emit(c.contact_hit_box)
	var dealt: int = ship.taken[0] if not ship.taken.is_empty() else -1
	ship.free()
	return dealt


# ══ 1. The cycle ═════════════════════════════════════════════════════════════════════════════════

func test_the_cycle_runs_in_order_and_comes_again_after_its_cooldown() -> void:
	var expected := {"ram_first_delay": 0.5, "ram_cooldown": 8.0, "ram_retry_delay": 2.0, "overload_turn_factor": 3.0, "ram_line_up_cap": 5.0, "ram_aim_tolerance_deg": 8.0,
		"ram_wind_up_seconds": 1.2, "ram_track_fraction": 0.4, "ram_speed": 560.0, "ram_max_time": 2.0, "ram_overshoot": 200.0, "ram_min_length": 240.0, "ram_damage": 35,
		"ram_recover_seconds": 2.0}
	for key in expected:
		assert_eq(SHIPPED.get(key), expected[key], "carrier_config.tres %s" % key)
	var h = _world()
	var c := _spawn(h, Vector2(0.0, -700.0))
	var log: Array = []
	var clock := [0]
	_tick(c)  # it starts screening
	_brain(c).phase_changed.connect(func(p: int) -> void: log.append([p, clock[0]]))
	_overload(c)
	_until(c, 25.0, func() -> bool: return log.size() >= 7, func() -> void: clock[0] += 1)
	log.resize(7)  # with the nose already on the player the second line-up is over in its own tick
	assert_eq(log.map(func(e: Array) -> int: return e[0]),
			[Phase.PANIC, Phase.RAM_LINE_UP, Phase.RAM_WIND_UP, Phase.RAM_CHARGE, Phase.RAM_RECOVER, Phase.PANIC, Phase.RAM_LINE_UP])
	var at := log.map(func(e: Array) -> int: return e[1])
	assert_eq(at[1], 30, "the first ram 0.5 s after the overload")
	assert_almost_eq(at[3] - at[2], 72, 1, "a wind-up of 1.2 s")
	assert_almost_eq(at[5] - at[4], 120, 1, "it stands open for 2.0 s")
	assert_almost_eq(at[6] - at[5], 480, 1, "and rams again 8.0 s later")
	assert_eq([c.ram().charges(), c.ram().aborts()], [1, 0])


# ══ 2. The lane ══════════════════════════════════════════════════════════════════════════════════

func test_the_lane_shows_before_the_hull_moves_and_never_moves_once_frozen() -> void:
	var h = _world()
	var c := _spawn(h, Vector2(0.0, -700.0), {"screen_range_min": 760.0})
	for i in 60:
		_tick(c)
	assert_gt(c.velocity.length(), 20.0, "precondition: it is under way when the core goes critical")
	_overload(c)
	assert_gt(_to_phase(c, Phase.RAM_LINE_UP), 0)
	var stood := c.global_position
	var ram := c.ram()
	var frozen: Array = []
	var shown_before_freeze := false
	for i in 400:
		h.player.global_position += Vector2(400.0, 0.0) * DT * (1.0 if ram.line_frozen() else 0.2)  # it slips aside for good once the line is frozen
		_tick(c)
		if _brain(c).phase == Phase.RAM_WIND_UP:
			assert_true(ram.lane().is_shown(), "the lane shows for the whole wind-up")
			assert_eq([ram.lane().lane_width(), ram.lane().lane_bow_y()], [HULL.x, HULL.y * 0.5], "the hull's beam, from the bow")
			assert_almost_eq(ram.lane().lane_length(), ram.charge_length(), 0.01)
			shown_before_freeze = shown_before_freeze or not ram.line_frozen()
			if ram.line_frozen():
				frozen.append([ram.charge_dir(), ram.charge_length(), c.rotation])
		if _brain(c).phase == Phase.RAM_CHARGE:
			break
		assert_eq(c.global_position, stood, "it stands still until it charges")
	assert_eq(_brain(c).phase, Phase.RAM_CHARGE, "it charges")
	assert_true(shown_before_freeze, "it is drawn before it freezes")
	assert_gte(frozen.size(), 42, "0.72 s of frozen line")
	for e: Array in frozen:
		assert_eq(e, frozen[0], "direction, length and nose stay")
	var worst := 0.0
	var from := stood
	assert_eq(_until(c, 3.0, func() -> bool:
		worst = maxf(worst, absf(_nose(c).angle_to(frozen[0][0]))) if _brain(c).phase == Phase.RAM_CHARGE else worst
		return _brain(c).phase == Phase.RAM_RECOVER) > 0, true)
	var run := c.global_position - from
	assert_almost_eq(run.length(), float(frozen[0][1]), 560.0 * DT + 0.1, "the charge is as long as the lane")
	assert_lt(absf(run.angle_to(frozen[0][0])), 0.001, "and runs along it")
	assert_lt(worst, 0.001, "nose first")


# ══ 3. Contact ═══════════════════════════════════════════════════════════════════════════════════

func test_a_touch_deals_35_only_during_the_charge() -> void:
	var h = _world()
	var c := _spawn(h, Vector2(0.0, -700.0))
	_overload(c)
	assert_eq(_touch(c), 15, "before")
	var dealt := {}
	_until(c, 20.0, func() -> bool:
		dealt[_brain(c).phase] = _touch(c)
		return dealt.has(Phase.RAM_RECOVER) and _brain(c).phase == Phase.PANIC)
	assert_eq(dealt, {Phase.PANIC: 15, Phase.RAM_LINE_UP: 15, Phase.RAM_WIND_UP: 15, Phase.RAM_CHARGE: 35, Phase.RAM_RECOVER: 15})


# ══ 4. The leash ═════════════════════════════════════════════════════════════════════════════════

## Two rams and the retreat between them from [param rel] (hull relative to its anchor) with the player at [param player] (also relative); [param orbit] px/s round the anchor.
## Returns the furthest the hull was from the anchor before and after it was first inside, and the charges' ends.
func _leash_run(rel: Vector2, player: Vector2, orbit: float) -> Dictionary:
	var h = _world()
	var anchor := Vector2(300.0, -200.0)
	var c := _spawn(h, anchor + rel, {"screen_range_min": 1.0, "screen_range_max": 9000.0})
	_brain(c).patrol_anchor = anchor
	h.player.global_position = anchor + player
	_overload(c)
	var out := {"inside": 0.0, "outside": 0.0, "ends": [], "cut": 0}
	var was_inside := [rel.length() <= LEASH]
	var step := [Phase.PANIC]
	_until(c, 50.0, func() -> bool:
		var d := c.global_position.distance_to(anchor)
		was_inside[0] = was_inside[0] or d <= LEASH
		var key := "inside" if was_inside[0] else "outside"
		out[key] = maxf(out[key], d)
		if _brain(c).phase == Phase.RAM_RECOVER and step[0] == Phase.RAM_CHARGE:
			out["ends"].append(d)
			if c.ram().charge_length() >= c.ram().charge_limit() - 0.01:
				out["cut"] += 1
				assert_almost_eq(d, LEASH, 560.0 * DT + 0.1, "a charge the circle cuts short ends on it")
		step[0] = _brain(c).phase
		return out["ends"].size() == 2 and _brain(c).phase == Phase.PANIC,
		func() -> void:
			if orbit > 0.0:
				var r: Vector2 = h.player.global_position - anchor
				h.player.global_position = anchor + r.rotated(orbit * DT / r.length()))
	return out


func test_the_hull_never_leaves_its_leash_circle() -> void:
	var cut := 0
	# [the hull from its anchor, the player from it, the player's speed round it]
	for row in [[Vector2.ZERO, Vector2(1300.0, 0.0), 0.0], [Vector2.ZERO, Vector2(400.0, 0.0), 0.0], [Vector2.ZERO, Vector2(1000.0, 0.0), 360.0],
			[Vector2(LEASH, 0.0), Vector2(LEASH - 200.0, 900.0), 0.0], [Vector2(LEASH, 0.0), Vector2(-1200.0, 0.0), 0.0], [Vector2(0.0, -LEASH - 200.0), Vector2(0.0, 1100.0), 0.0]]:
		var got := _leash_run(row[0], row[1], row[2])
		assert_eq(got["ends"].size(), 2, "%s: precondition: two charges" % [row])
		assert_lte(got["inside"], LEASH + SLACK, "%s: inside, it stays inside" % [row])
		assert_lte(got["outside"], (row[0] as Vector2).length() + SLACK, "%s: outside, it only comes nearer" % [row])
		cut += got["cut"]
	assert_gte(cut, 3, "the circle did cut charges short")


## A hull pinned [param length] px inside the circle (negative: outside), the player abeam to port: outward, so the line is that long, or [param inward].
func _pinned_line(length: float, inward: bool = false) -> Array:
	var h = _world()
	var c := _spawn(h, Vector2(LEASH - length, 0.0), {"side_beam_first_delay": 1.0}, true)
	_brain(c).patrol_anchor = Vector2.ZERO
	var side := Vector2(-700.0 if inward else 700.0, 0.0)
	c.rotation = PI if inward else 0.0
	h.player.global_position = c.global_position + side
	var at := c.global_position
	_overload(c, ["HangarPort", "HangarStarboard", "GunStarboard"])
	var rams := false
	var beams := false
	for i in 600:
		_tick(c)
		c.global_position = at
		rams = rams or c.ram().is_active()
		beams = beams or _beam_on(c)
		if rams:
			break
	return [rams, beams]


func test_a_line_under_240_px_is_never_due_and_holds_nothing_back() -> void:
	assert_eq(_pinned_line(239.0), [false, true], "239 px: no line-up in 10 s, and the side beam burns meanwhile")
	assert_true(_pinned_line(241.0)[0], "241 px: it rams")
	assert_eq(_pinned_line(-200.0), [false, true], "outward from outside the circle: never")
	assert_true(_pinned_line(-200.0, true)[0], "from outside back through it: it rams, the far edge is what stops it")


## Called off in the line-up or at the freeze: back to PANIC, and the next try 2.0 s later.
func test_a_ram_that_cannot_be_flown_is_called_off_and_tried_again() -> void:
	# The player steps outward after the line-up began, so the line the freeze would take is short.
	var h = _world()
	var c := _spawn(h, Vector2(800.0, 0.0), {"ram_first_delay": 0.0})
	_brain(c).patrol_anchor = Vector2.ZERO
	c.rotation = -PI / 2.0  # the nose outward
	h.player.global_position = Vector2(800.0, 500.0)
	_overload(c)
	_tick(c)
	assert_eq(_brain(c).phase, Phase.RAM_LINE_UP, "precondition: the line down the circle is long enough")
	h.player.global_position = Vector2(1400.0, 0.0)
	assert_gt(_to_phase(c, Phase.RAM_WIND_UP), 0, "precondition: it got as far as the wind-up")
	assert_gt(_to_phase(c, Phase.PANIC), 0)
	assert_eq([c.ram().charges(), c.ram().aborts()], [0, 1], "refused at the freeze")
	_assert_clean(c, "refused", false)
	h.player.global_position = Vector2(0.0, 0.0)
	assert_almost_eq(_to_phase(c, Phase.RAM_LINE_UP), 120, 1, "again after 2.0 s")

	h = _world()
	c = _spawn(h, Vector2(0.0, 0.0), {"ram_first_delay": 0.0, "ram_line_up_cap": 0.5})
	h.player.global_position = Vector2(0.0, -700.0)  # dead astern
	_overload(c)
	assert_almost_eq(_until(c, 5.0, func() -> bool:
		assert_false(c.ram().lane().is_shown(), "no lane before the aim is found")
		return c.ram().aborts() == 1), 31, 1, "not aimed in 0.5 s")
	_assert_clean(c, "not aimed", false)
	assert_almost_eq(_to_phase(c, Phase.RAM_LINE_UP), 120, 1, "again after 2.0 s")


# ══ 5. Engines ═══════════════════════════════════════════════════════════════════════════════════

func test_one_engine_only_slows_the_turn() -> void:
	var rates := []
	for losses in [["HangarPort", "HangarStarboard", "GunPort"], ["EnginePort", "HangarStarboard", "GunPort"]]:
		var h = _world()
		var c := _spawn(h, Vector2.ZERO, {"ram_first_delay": 0.0})
		h.player.global_position = Vector2(700.0, 0.0)
		_overload(c, losses)
		_tick(c)
		assert_eq(_brain(c).phase, Phase.RAM_LINE_UP, "precondition")
		var from := c.rotation
		for i in 30:
			_tick(c)
		rates.append(absf(c.rotation - from) / 0.5)
		assert_gt(_to_phase(c, Phase.RAM_CHARGE), 0, "%s: it still rams" % [losses])
	assert_almost_eq(rates[0], 1.05, 0.01, "three times the usual turn")
	assert_almost_eq(rates[1], 0.525, 0.01, "half of it on one engine")


func test_losing_the_last_engine_ends_the_ram_in_any_step() -> void:
	for step: int in STEPS:
		var h = _world()
		var c := _spawn(h, Vector2(0.0, -700.0))
		_overload(c, ["EnginePort", "HangarPort", "HangarStarboard"])
		assert_gt(_to_phase(c, step), 0, "precondition: %s" % Phase.keys()[step])
		for i in 5:
			_tick(c)
		assert_eq(_brain(c).phase, step, "precondition: still in it")
		_part(c, "EngineStarboard").destroy()
		assert_eq(_brain(c).phase, Phase.PANIC, "%s: over in the call" % Phase.keys()[step])
		_assert_clean(c, Phase.keys()[step])
		var at := c.global_position
		var charges := c.ram().charges()
		for i in 300:
			_tick(c)
		assert_eq([_brain(c).phase, c.ram().charges()], [Phase.PANIC, charges], "%s: and none after it" % Phase.keys()[step])
		assert_eq(c.global_position, at, "%s: it stays put" % Phase.keys()[step])


func test_no_engine_no_ram_in_a_minute() -> void:
	var h = _world()
	var c := _spawn(h, Vector2(0.0, -700.0))
	_overload(c, ENGINES + ["HangarPort"])
	var at := c.global_position
	var seen := {}
	for i in 3600:
		_tick(c)
		seen[_brain(c).phase] = true
	assert_eq(seen.keys(), [Phase.PANIC], "never a ram step")
	assert_eq(c.global_position, at, "it stays put and shoots")


# ══ 6. Ended from outside ════════════════════════════════════════════════════════════════════════

func test_an_emp_ends_the_ram_in_any_step_and_it_comes_again() -> void:
	for step: int in STEPS:
		var h = _world()
		var c := _spawn(h, Vector2(0.0, -700.0))
		_overload(c)
		assert_gt(_to_phase(c, step), 0, "precondition: %s" % Phase.keys()[step])
		for i in 5:
			_tick(c)
		assert_eq(c.contact_hit_box.damage, 35 if step == Phase.RAM_CHARGE else 15, "precondition")
		c.apply_emp(1.0, null)
		assert_eq(_brain(c).phase, Phase.PANIC, Phase.keys()[step])
		_assert_clean(c, "EMP in %s" % Phase.keys()[step])
		var at := c.global_position
		for i in 58:
			_tick(c)
		assert_eq(c.global_position, at, "%s: halted for the window" % Phase.keys()[step])
		var wait := 480 if step == Phase.RAM_RECOVER else 120
		assert_almost_eq(_to_phase(c, Phase.RAM_LINE_UP, 12.0), wait + 2, 2, "%s: the next one after its delay" % Phase.keys()[step])


func test_a_suspension_or_the_players_death_ends_it_cleanly() -> void:
	for step: int in STEPS:
		var what: String = Phase.keys()[step]
		var h = _world()
		var c := _spawn(h, Vector2(0.0, -700.0))
		_overload(c)
		_to_phase(c, step)
		c.suspend_ai()
		_assert_clean(c, "suspended in %s" % what)

		h = _world()
		c = _spawn(h, Vector2(0.0, -700.0))
		_overload(c)
		_to_phase(c, step)
		h.player.remove_from_group(&"player")
		var charging := step != Phase.RAM_LINE_UP
		assert_gt(_to_phase(c, Phase.PANIC), 0, "%s: the target gone, the cycle runs out" % what)
		_assert_clean(c, "no target in %s" % what)
		assert_lte(c.ram().charges(), 1)
		if charging:
			assert_eq(c.ram().charges(), 1, "%s: on its last aim" % what)
		assert_eq(_to_phase(c, Phase.RAM_LINE_UP, 9.0), -1, "%s: and none begins without one" % what)


func test_a_killing_blow_from_above_forty_per_cent_starts_no_ram() -> void:
	var h = _world()
	var c := _spawn(h, Vector2(0.0, -700.0), {"ram_first_delay": 0.0})
	for part_name in LOSSES:
		_part(c, part_name).destroy()
	await get_tree().process_frame
	_tick(c)
	var steps: Array = []
	c.ram().step_changed.connect(func(s: int) -> void: steps.append(s))
	_part(c, "Core").hurt_box.received_damage.emit(600)
	assert_true(c.is_dying() and c.is_queued_for_deletion(), "precondition: dead")
	assert_eq(steps, [], "no cycle")
	assert_false(c.ram().lane().is_shown())

	# And one that dies in the charge deals no more ram damage in its last frame.
	c = _spawn(h, Vector2(0.0, -700.0))
	_overload(c)
	_to_phase(c, Phase.RAM_CHARGE)
	_part(c, "Core").destroy()
	assert_eq(c.contact_hit_box.damage, 15, "killed in the charge")


# ══ 7. Its own weapons ═══════════════════════════════════════════════════════════════════════════

## A minute of everything live. The player stands off a flank between rams, so beams bear, and 200 px off the stopped hull in RECOVER, inside the pulse's range.
func test_nothing_starts_in_wind_up_or_charge_and_no_beam_or_ring_in_the_recovery() -> void:
	var h = _world()
	var c := _spawn(h, Vector2(0.0, -700.0), {}, true)
	_brain(c).patrol_anchor = Vector2.ZERO
	var began := {}
	var bad: Array = []
	var note := func(what: String, held: Array) -> void:
		began[what] = int(began.get(what, 0)) + 1
		if held.has(_brain(c).phase):
			bad.append("%s in %s" % [what, Phase.keys()[_brain(c).phase]])
	var busy := [Phase.RAM_WIND_UP, Phase.RAM_CHARGE]
	for mount in _mounts(c):
		var bank := mount == c.missile_mount()
		mount.phase_changed.connect(func(p: int) -> void:
			if p == MountPhase.TELEGRAPH:
				note.call("salvo" if bank else "burst", busy + [Phase.RAM_LINE_UP] if bank else busy))
		if bank:
			mount.round_fired.connect(func(_r: Node2D) -> void: note.call("rocket", STEPS.slice(0, 3)))
	for id: StringName in [&"gun_port", &"gun_starboard"]:
		c.side_beam(id).phase_changed.connect(func(p: int) -> void:
			if p == BeamPhase.TELEGRAPH:
				note.call("beam", STEPS))
	c.pulse_ring().phase_changed.connect(func(p: int) -> void:
		if p == EnergyRing.Phase.TELEGRAPH:
			note.call("ring", STEPS))
	_overload(c, ["HangarPort", "HangarStarboard", "GunStarboard"])
	var lit_in_ram := 0
	var side := Vector2.RIGHT
	for i in 3600:
		match _brain(c).phase:
			Phase.PANIC:
				# Half of the time on the port beam's angle, half of it beside the hull.
				side = Vector2.RIGHT.rotated(c.rotation) * (700.0 if i % 480 < 330 else 200.0)
			Phase.RAM_RECOVER:
				side = _nose(c).rotated(-PI / 2.0) * 200.0
		h.player.global_position = c.global_position + side
		_tick(c)
		if _brain(c).phase in STEPS and (_beam_on(c) or _ring_on(c)):
			lit_in_ram += 1
	assert_eq(bad, [], "nothing began where it is held")
	assert_eq(lit_in_ram, 0, "and no beam or ring was still running")
	assert_gt(c.ram().charges(), 2, "precondition: it rammed")
	for what in ["salvo", "rocket", "burst", "beam", "ring"]:
		assert_gt(int(began.get(what, 0)), 0, "precondition: a %s did begin between rams" % what)


## Asked directly, one tick each, with the beam's and the ring's clocks at 0 and the player where both bear: a ram that is due behind a salvo, and every step.
func test_a_due_ram_and_every_step_hold_the_beam_the_ring_and_the_bank() -> void:
	for what: String in ["free", "due"] + STEPS.map(func(p: int) -> String: return Phase.keys()[p]):
		var h = _world()
		var c := _spawn(h, Vector2.ZERO, {"pulse_trigger_range": SHIPPED.pulse_trigger_range})
		c.rotation = 0.0
		h.player.global_position = Vector2(0.0, 700.0)
		_overload(c, ["HangarPort", "HangarStarboard", "GunStarboard"])
		if what == "free" or what == "due":
			_tick(c)
			if what == "due":
				_brain(c)._ram_left = 0.0
				c.missile_mount().telegraph_gate = Callable()
				_brain(c)._ram_armed = false
				assert_gt(_until(c, 6.0, func() -> bool: return c.missile_mount().phase() == MountPhase.TELEGRAPH), 0, "precondition: a salvo")
				_brain(c)._ram_armed = true
		else:
			assert_gt(_to_phase(c, Phase[what]), 0, "precondition")
		_brain(c)._beam_left = 0.0
		_brain(c)._pulse_left = 0.0
		h.player.global_position = c.global_position + Vector2(200.0, 0.0).rotated(c.rotation)
		_tick(c)
		var free := what == "free"
		assert_eq([_beam_on(c), _ring_on(c)], [free, free], "%s: beam and ring" % what)
		assert_eq(_brain(c).attack_gate_for(CarrierBrain.DORSAL), free or what == "RAM_RECOVER", "%s: the bank" % what)
		assert_eq(_brain(c).attack_gate_for(CarrierBrain.BOW), what != "RAM_WIND_UP" and what != "RAM_CHARGE", "%s: the bow" % what)


## Whatever burns when the ram falls due is waited out, for beam, salvo and ring alike; the line-up starts on the next tick.
func test_a_ram_waits_for_the_beam_the_salvo_and_the_ring() -> void:
	for what in ["beam", "salvo", "ring"]:
		var h = _world()
		var c := _spawn(h, Vector2.ZERO, {"ram_first_delay": 0.6 if what != "salvo" else QUIET})
		h.player.global_position = Vector2(700.0, 0.0)
		_overload(c, ["HangarPort", "HangarStarboard", "GunStarboard"])
		var on: Callable
		match what:
			"beam":
				on = _beam_on.bind(c)
				c.side_beam(&"gun_port").start()
			"salvo":
				on = func() -> bool: return c.missile_mount().phase() in [MountPhase.TELEGRAPH, MountPhase.FIRE]
				c.missile_mount().telegraph_gate = Callable()
				assert_gt(_until(c, 6.0, on), 0, "precondition: the salvo began first")
				c.missile_mount().telegraph_gate = func() -> bool: return false
				_brain(c)._ram_left = DT * 2.0
			"ring":
				on = _ring_on.bind(c)
				c.pulse_ring().start(0.0)
		var fastest := 0.0
		var waited := 0
		var lit := 0
		for i in 600:
			h.player.global_position = c.global_position + Vector2(700.0, 0.0).rotated(float(i) * 0.02)  # round it, so it wants to turn
			var was: bool = on.call()
			var burning: bool = what == "beam" and c.side_beam(&"gun_port").phase() == BeamPhase.ACTIVE
			var from := c.rotation
			_tick(c)
			if burning and c.side_beam(&"gun_port").phase() == BeamPhase.ACTIVE:
				lit += 1
				fastest = maxf(fastest, absf(angle_difference(from, c.rotation)) / DT)
			if _brain(c).phase != Phase.PANIC:
				assert_false(was, "%s: not while it runs" % what)
				break
			if _brain(c)._ram_left <= 0.0:
				waited += 1
		assert_eq(_brain(c).phase, Phase.RAM_LINE_UP, "%s: then it lines up" % what)
		assert_gt(waited, 5, "%s: precondition: it was due and waited" % what)
		if what == "beam":
			assert_gt(lit, 120, "precondition: the beam burned out")
			assert_lte(fastest, 0.25 + 1e-4, "the turn keeps the lit beam's cap")


# ══ 8. Where no ram comes, everything keeps firing ═══════════════════════════════════════════════

## [param pin]: the hull's place is written back every tick. The player stands on the port beam's angle for 30 s.
func _side_fire(mode: String, losses: Array, pin: Vector2) -> Array:
	var h = _world(mode)
	var c := _spawn(h, pin, {}, true)
	var bursts := [0]
	(c.modular_hull().mounts_of(&"gun_port")[0] as TurretMount).phase_changed.connect(func(p: int) -> void: bursts[0] += int(p == MountPhase.FIRE))
	var beams := [0]
	c.side_beam(&"gun_port").phase_changed.connect(func(p: int) -> void: beams[0] += int(p == BeamPhase.TELEGRAPH))
	_overload(c, losses)
	var early := [0, 0]
	var seen := {}
	for i in 1800:
		h.player.global_position = pin + Vector2(400.0, 0.0)
		_tick(c)
		c.global_position = pin
		c.rotation = 0.0
		seen[_brain(c).phase] = true
		if i == 899:
			early = [beams[0], bursts[0]]
	return [seen.keys(), early[0] > 0 and beams[0] > early[0], early[1] > 0 and bursts[0] > early[1], c.ram().charges()]


func test_with_no_engine_and_in_the_crossing_beams_and_batteries_keep_firing() -> void:
	assert_eq(_side_fire("open_space", ENGINES + ["HangarPort"], Vector2.ZERO), [[Phase.PANIC], true, true, 0], "no engine: both halves of the 30 s see a beam and a burst")
	assert_eq(_side_fire("assault", ["HangarPort", "HangarStarboard", "GunStarboard"], Vector2(500.0, 60.0)), [[Phase.PANIC], true, true, 0], "the crossing, engines alive")


func test_the_crossing_and_a_route_never_ram() -> void:
	var h = _world("assault")
	var c := _spawn(h, Vector2(640.0, 0.0))
	_overload(c)
	var worst := 0.0
	for i in 480:
		var y := c.global_position.y
		_tick(c)
		worst = maxf(worst, absf((c.global_position.y - y) / DT - 90.0))
		assert_false(c.ram().is_active(), "no cycle in the crossing")
	assert_lt(worst, 0.01, "90 px/s to the end")

	h = _world("assault")
	(h.root.get_node("ArenaCamera") as ArenaCamera).set_physics_process(false)
	var wm := WaveManager.new()
	wm.enemy_container = h.root
	h.root.add_child(wm)
	wm.set_physics_process(false)
	var r := EnemyRoute.new()
	r.curve = Curve2D.new()
	r.curve.add_point(Vector2(400.0, 150.0))
	r.curve.add_point(Vector2(400.0, 450.0))
	r.speed = 40.0
	var routed := wm.spawn_now({"ship": {"scene": SCENE}, "route": r, "rng_seed": 7171}) as Carrier
	var f := routed.get_node("RouteFollower") as RouteFollower
	f.set_physics_process(false)
	f._physics_process(DT)
	_overload(routed)
	var from := routed.global_position
	for i in 240:
		f._physics_process(DT)
	assert_almost_eq(routed.global_position.y - from.y, 160.0, 0.5, "it flies its route at 40 px/s")
	assert_false(routed.ram().is_active() or routed.ram().lane().is_shown(), "and never rams on it")
	assert_eq(routed.contact_hit_box.damage, 15)


# ══ 9. The light ═════════════════════════════════════════════════════════════════════════════════

func test_the_hull_is_white_exactly_from_the_freeze_to_the_end_of_the_charge() -> void:
	var h = _world()
	var c := _spawn(h, Vector2(0.0, -700.0))
	_overload(c)
	var seen := {}
	_until(c, 20.0, func() -> bool:
		var p := _brain(c).phase
		var locked: bool = p == Phase.RAM_CHARGE or (p == Phase.RAM_WIND_UP and c.ram().line_frozen())
		assert_eq(_light(c) == StateLight.State.COMMIT, locked, "%s: white means the line is frozen" % Phase.keys()[p])
		if p == Phase.RAM_LINE_UP or (p == Phase.RAM_WIND_UP and not locked):
			assert_eq(_light(c), StateLight.State.CHARGING, "yellow while it takes aim")
		seen[p] = true
		return seen.has(Phase.RAM_RECOVER) and p == Phase.PANIC)
	assert_eq(seen.size(), 5, "precondition: the whole cycle")


# ══ 10. Fairness ═════════════════════════════════════════════════════════════════════════════════

func test_the_frozen_lane_leaves_both_player_ships_time_to_step_out_at_every_difficulty() -> void:
	var rule: Dictionary = {}
	for r: Dictionary in INEQUALITIES.rules():
		if r["name"] == "carrier_ram_lane":
			rule = r
	assert_false(rule.is_empty(), "registered")
	for level in [EnemyDifficulty.Level.EASY, EnemyDifficulty.Level.NORMAL, EnemyDifficulty.Level.HARD, EnemyDifficulty.Level.VERY_HARD]:
		var h = _world()
		var c := SCENE.instantiate() as Carrier
		c.difficulty_override = level
		h.root.add_child(c)
		c.set_physics_process(false)
		assert_eq(INEQUALITIES.evaluate(rule, c), "", "at %s" % EnemyDifficulty.NAMES[level])
		if level == EnemyDifficulty.Level.NORMAL:
			c.config.ram_wind_up_seconds = 0.8
			assert_ne(INEQUALITIES.evaluate(rule, c), "", "a wind-up of 0.8 s is rejected")
