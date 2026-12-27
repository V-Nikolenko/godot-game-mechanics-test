## Hazards against the four heavy hulls: the Heavy Gunship, Carrier, Space Fortress and Dreadnought (Phase 19, docs/plans/cmug2tp2h00abm52wh93kw10d/3-plan.md
## §2.6). Table-driven over the four, in both harnesses; later Phase 19 tasks add rows.
##
## Damage and EMP (t6): a blast or pulse must TOUCH THE HULL (not reach the ship's centre), and the nearest OPEN part pays, once per pulse (the Gunship's
## hull bar for the Gunship, whose parts lie inside its hull). `Hazards.pulse_damage()` asks `hazard_hurt_box(at, radius)`, `EmpPulse` asks `hull_gap(at)`.
## Every ship spawns at rotation 0 (nose local +y) with its own processing off, so it never moves unless a row ticks it.
##
## Mass (t7, §2.7): a well's pull less the ship's resistance, the Carrier driving out of a well, steering round wrecks, keeping station beside one, and the
## overloaded Carrier staying inside its leash circle. Hand-ticked at 1/60; a ship's position is `before + velocity * DT`. Each such row has a control that
## breaks the rule with a probe brain or a mover value. The long travel rows step at 1/30 (`TRAVEL_DT`): half the ticks, the same motion.
##
## Danger zones (t13, §2.13): the Fortress picks its station so a danger lies between it and the player, the Dreadnought orbits to the far side of one. Only
## what `Hazards.dangers_around()` returns counts, so an engine wake never does.
##
## Crushing (t12, §2.12): each hull's `HullCrusher` breaks every solid wreck a ship left that touches its hull, and a PLACED structure only while the
## ship answers `is_ramming()`. Hand-ticked by calling the crusher's own `_physics_process()`; the ghost and Bomber rows run on real physics.
extends GutTest

const HARNESS := preload("res://tests/helpers/enemy_ai_harness.gd")
const DREADNOUGHT := preload("res://tests/helpers/dreadnought_fixture.gd")
const GUNSHIP_SCENE: PackedScene = preload("res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn")
const CARRIER_SCENE: PackedScene = preload("res://assault/scenes/enemies/carrier/carrier.tscn")
const FORTRESS_SCENE: PackedScene = preload("res://assault/scenes/enemies/space_fortress/space_fortress.tscn")
const WAKE_SCENE: PackedScene = preload("res://assault/scenes/hazards/engine_wake/engine_wake.tscn")
const BOMBER_SCENE: PackedScene = preload("res://assault/scenes/enemies/bomber/bomber.tscn")
const SMALL_WRECK: PackedScene = preload("res://assault/scenes/hazards/wreck/wreck_small.tscn")
const EXPLOSIVE_WRECK: PackedScene = preload("res://assault/scenes/hazards/wreck/wreck_explosive.tscn")
const STRUCTURE: PackedScene = preload("res://assault/scenes/hazards/wreck/structure_satellite.tscn")
const CAPITAL_PIECE: PackedScene = preload("res://assault/scenes/hazards/wreck/capital/heavy_gunship.tscn")

const MODES: Array[String] = ["open_space", "assault"]
const SHIPS: Array[StringName] = [&"gunship", &"carrier", &"fortress", &"dreadnought"]
## The distance from the ship's centre to the middle of its bow edge (px).
const BOW := {&"gunship": 72.0, &"carrier": 140.0, &"fortress": 176.0, &"dreadnought": 224.0}
## The part that pays for a blast off the bow, `&""` = the hull. A tie (two parts mirrored about the nose line) goes to the first in the tree.
const BOW_PART := {&"gunship": &"", &"carrier": &"gun_port", &"fortress": &"battery_spread", &"dreadnought": &"torpedo_tube"}
const EMP_FACTOR := {&"gunship": 1.0, &"carrier": 1.0, &"fortress": 0.4, &"dreadnought": 0.4}
const AT := Vector2(640.0, 300.0)
const DT := 1.0 / 60.0
const TRAVEL_DT := 1.0 / 30.0
const _SPEEDUP := 16
## `gravity_well.tscn`'s numbers.
const WELL_PULL := 520.0
const WELL_CORE := 90.0
const WELL_RADIUS := 420.0
## `HazardDrift`'s decay, per second (half-life 0.35 s).
const DRIFT_K := log(2.0) / 0.35
const RESISTANCE := {&"gunship": 0.6, &"carrier": 0.8, &"fortress": 0.95, &"dreadnought": 0.85}
## Hull centre to wreck edge (px) a steering ship keeps: more than the Carrier's half width 88 and the Fortress's radius 176.
const CLEARANCE := {&"carrier": 100.0, &"fortress": 185.0}
const FIXTURE_WRECK: GDScript = preload("res://tests/helpers/fixture_wreck.gd")
const LEASH := 900.0
## A fly-past is over here, 300 px beyond its wreck.
const PAST_X := 700.0
## Far longer than any row: a clock set to this never comes due.
const QUIET := 1.0e6
const _FROZEN_TIME_SCALE := 1e-6

var _roots: Array[Node] = []
var _saved_time_scale: float
var _saved_ticks: int
var _saved_max_steps: int
var _clock_scaled := false
var _idle_frozen := false
var _saved_idle_time_scale := 1.0


## Without the push out of a well.
class NoPushBrain extends CarrierBrain:
	func _push_out() -> void:
		pass


## Without the overloaded hull's promise: it keeps the config's resistance and avoidance.
class NoLeashRuleBrain extends CarrierBrain:
	func _leash_bound() -> bool:
		return false


## Avoidance left on right up to the destination.
class NoStationKeepCarrierBrain extends CarrierBrain:
	func _head_for(point: Vector2, speed: float) -> void:
		mover.arrive(point, speed)


class NoStationKeepFortressBrain extends FortressBrain:
	func _apply_avoidance() -> void:
		mover.hazard_avoidance = config.hazard_avoidance


func after_each() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.NORMAL)
	_restore_clock()
	if _idle_frozen:
		_idle_frozen = false
		Engine.time_scale = _saved_idle_time_scale
	_roots.clear()


func _scale_clock() -> void:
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


# ── Helpers ──────────────────────────────────────────────────────────────────────────────────────

## A fresh harness world; an earlier world of this test leaves the tree first, so its ships are out of group `enemies`.
func _world(mode: String):
	for old in _roots:
		if is_instance_valid(old) and old.is_inside_tree():
			old.get_parent().remove_child(old)
	var h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	_roots.append(h.root)
	h.player.global_position = Vector2(640.0, 2000.0)
	return h


## A live, quiet, unmoving [param kind] at [param pos].
func _spawn(h, kind: StringName, pos: Vector2 = AT) -> BaseEnemy:
	var ship: BaseEnemy
	match kind:
		&"gunship":
			var g := GUNSHIP_SCENE.instantiate() as HeavyGunship
			(g.get_node("Brain") as HeavyGunshipBrain).rng_seed = 1
			ship = g
		&"carrier":
			var c := CARRIER_SCENE.instantiate() as Carrier
			c.config.first_launch_delay = 1.0e6
			c.config.launch_count = 0
			c.config.assault_launch_count = 0
			ship = c
		&"fortress":
			var f := FORTRESS_SCENE.instantiate() as SpaceFortress
			f.config.escort_cap_open_space = 0
			f.config.escort_cap_assault = 0
			ship = f
		&"dreadnought":
			return DREADNOUGHT.spawn(h, {"pos": pos, "bare": true})
	ship.global_position = pos
	h.root.add_child(ship)
	ship.set_physics_process(false)
	return ship


## The point [param off] px beyond the middle of [param ship]'s bow edge.
func _bow(ship: BaseEnemy, kind: StringName, off: float) -> Vector2:
	return ship.global_position + Vector2(0.0, BOW[kind] + off)


func _hull(ship: BaseEnemy) -> ModularHull:
	return ship.get_node("ModularHull") as ModularHull


## Every health pool of [param ship]: `&""` = the hull's own, then one per part that has one (the Gunship's vents have none).
func _pools(ship: BaseEnemy) -> Dictionary:
	var out := {&"": ship.health.current_health}
	for part in _hull(ship).modules():
		if part.health != null:
			out[part.module_id] = part.health.current_health
	return out


## Pool id -> health lost since [param before], pools that lost nothing left out.
func _lost(ship: BaseEnemy, before: Dictionary) -> Dictionary:
	var out := {}
	var now := _pools(ship)
	for id in before:
		if now[id] != before[id]:
			out[id] = before[id] - now[id]
	return out


func _pulse(at: Vector2, radius: float, damage: int = 25) -> int:
	return Hazards.pulse_damage(get_tree(), at, radius, damage)


func _mine(h, variant: EnemyMine.Variant, at: Vector2) -> EnemyMine:
	var mine := EnemyMineScenes.scene_for(variant).instantiate() as EnemyMine
	mine.placed = true
	mine.hostility = EnemyMine.Hostility.ALL
	mine.position = at
	h.root.add_child(mine)
	return mine


func _wake(h, at: Vector2, group: StringName) -> EngineWake:
	var wake := WAKE_SCENE.instantiate() as EngineWake
	wake.set_owner_group(group)
	h.root.add_child(wake)
	wake.global_position = at
	wake.set_physics_process(false)  # hand-ticked
	return wake


# ── Damage ───────────────────────────────────────────────────────────────────────────────────────

func test_a_pulse_touching_the_bow_costs_one_open_part_one_hit() -> void:
	for mode in MODES:
		var h = _world(mode)
		for kind in SHIPS:
			var ship := _spawn(h, kind)
			var at := _bow(ship, kind, 20.0)
			assert_gt(ship.global_position.distance_to(at), 60.0, "%s: the control, the centre is outside the pulse" % kind)
			var before := _pools(ship)
			assert_eq(_pulse(at, 60.0), 1, "%s %s: one ship hit" % [mode, kind])
			assert_eq(_lost(ship, before), {BOW_PART[kind]: 25}, "%s %s: one hit off one pool" % [mode, kind])
			ship.free()


func test_the_hull_is_hit_at_exactly_the_radius_and_not_one_px_beyond() -> void:
	for mode in MODES:
		var h = _world(mode)
		for kind in SHIPS:
			var ship := _spawn(h, kind)
			var at := _bow(ship, kind, 20.0)
			assert_almost_eq(float(ship.call(&"hull_gap", at)), 20.0, 0.001, "%s: the gap to the bow" % kind)
			assert_eq(float(ship.call(&"hull_gap", ship.global_position)), 0.0, "%s: inside is 0" % kind)
			var before := _pools(ship)
			assert_eq(_pulse(at, 19.0), 0, "%s %s: 1 px short" % [mode, kind])
			assert_eq(_lost(ship, before), {}, "%s %s: nothing lost" % [mode, kind])
			assert_eq(_pulse(at, 20.0), 1, "%s %s: exactly at the radius" % [mode, kind])
			ship.free()


func test_a_locked_core_is_never_picked() -> void:
	for mode in MODES:
		var h = _world(mode)
		for kind: StringName in [&"carrier", &"fortress"]:
			var ship := _spawn(h, kind)
			var core := _hull(ship).module(&"core")
			assert_false(core.is_vulnerable(), "%s: the core starts locked" % kind)
			var at := core.global_position
			var before := _pools(ship)
			assert_eq(_pulse(at, 10.0), 1, "%s %s: another part pays" % [mode, kind])
			var lost := _lost(ship, before)
			assert_eq(lost.size(), 1, "%s %s: one part" % [mode, kind])
			assert_false(lost.has(&"core"), "%s %s: never the locked core" % [mode, kind])
			# Control: the same pulse takes the core once it is open.
			core.set_vulnerable(true)
			before = _pools(ship)
			_pulse(at, 10.0)
			assert_eq(_lost(ship, before), {&"core": 25}, "%s %s: the open core is the nearest" % [mode, kind])
			ship.free()


func test_a_hull_with_every_part_locked_takes_nothing() -> void:
	for mode in MODES:
		var h = _world(mode)
		for kind: StringName in [&"carrier", &"fortress", &"dreadnought"]:
			var ship := _spawn(h, kind)
			for part in _hull(ship).modules():
				part.set_vulnerable(false)
			var before := _pools(ship)
			assert_eq(_pulse(_bow(ship, kind, 20.0), 60.0), 0, "%s %s: nobody is hit" % [mode, kind])
			assert_eq(_lost(ship, before), {}, "%s %s: nothing lost" % [mode, kind])
			ship.free()


func test_a_pulse_on_a_dying_ship_does_nothing() -> void:
	for mode in MODES:
		var h = _world(mode)
		for kind in SHIPS:
			var ship := _spawn(h, kind)
			var at := _bow(ship, kind, 20.0)
			assert_not_null(ship.call(&"hazard_hurt_box", at, 60.0), "%s: the control, alive it answers" % kind)
			if kind == &"gunship":
				ship.health.set_health(0)
			else:
				var core := _hull(ship).module(&"core")
				core.set_vulnerable(true)
				core.hurt_box.received_damage.emit(100000)
				assert_true(bool(ship.call(&"is_dying")), "%s: dying" % kind)
			var before := _pools(ship)
			assert_null(ship.call(&"hazard_hurt_box", at, 60.0), "%s %s: no box while dying" % [mode, kind])
			assert_eq(_pulse(at, 60.0), 0, "%s %s: not counted" % [mode, kind])
			assert_eq(_lost(ship, before), {}, "%s %s: nothing lost" % [mode, kind])
			ship.free()


func test_a_ships_own_wake_never_burns_it_and_another_ships_does() -> void:
	for mode in MODES:
		var h = _world(mode)
		for kind in SHIPS:
			var ship := _spawn(h, kind)
			var at := _bow(ship, kind, 20.0)
			var before := _pools(ship)
			var own := _wake(h, at, ship.call(&"owner_group"))
			for i in 36:  # 0.6 s: one stress pulse
				own._physics_process(DT)
			assert_eq(_lost(ship, before), {}, "%s %s: its own wake" % [mode, kind])
			own.free()
			var other := _wake(h, at, &"some_other_ship")
			for i in 36:
				other._physics_process(DT)
			assert_eq(_lost(ship, before), {BOW_PART[kind]: other.stress_damage}, "%s %s: another ship's wake" % [mode, kind])
			other.free()
			ship.free()


## Real placed mines on real physics, a proximity mine 20 px off the bow and an EMP mine 60 px off it (beyond three of the four centres' reach).
## One world per ship: an Assault mine lives only inside the corridor. The ship's own tick is off, so the EMP window left is the whole window.
func test_real_mines_off_the_bow_reach_every_hull() -> void:
	_scale_clock()
	for mode in MODES:
		for kind in SHIPS:
			var h = _world(mode)
			var ship := _spawn(h, kind)
			var near := _mine(h, EnemyMine.Variant.PROXIMITY, _bow(ship, kind, 20.0))
			var far := _mine(h, EnemyMine.Variant.EMP, _bow(ship, kind, 60.0))
			assert_gt(ship.global_position.distance_to(near.position), near.blast_radius, "%s: the control, centre outside the blast" % kind)
			if kind != &"gunship":
				assert_gt(ship.global_position.distance_to(far.position), far.emp_radius, "%s: the control, centre out of EMP reach" % kind)
			var blast := near.blast_damage
			var window := far.emp_seconds * float(EMP_FACTOR[kind])
			var before := _pools(ship)
			await wait_physics_frames(roundi(1.0 * _saved_ticks))  # armed at 0.5 s, then 0.25 s of warning
			assert_eq(_lost(ship, before), {BOW_PART[kind]: blast}, "%s %s: one blast off one pool" % [mode, kind])
			assert_almost_eq(ship.emp_seconds_left(), window, 0.001, "%s %s: the EMP window" % [mode, kind])


# ── Mass (t7) ────────────────────────────────────────────────────────────────────────────────────

## The idle clock frozen until `after_each`: a hand-ticked `move_and_slide()` moves by the idle delta, which would swing a boosting hull off its facing.
func _fresh_idle_delta() -> void:
	if not _idle_frozen:
		_idle_frozen = true
		_saved_idle_time_scale = Engine.time_scale
		Engine.time_scale = _saved_idle_time_scale * _FROZEN_TIME_SCALE
	await get_tree().process_frame


func _well(h, at: Vector2) -> void:
	var f := HazardField.new()
	f.kind = &"gravity_well"
	f.radius = WELL_RADIUS
	f.core_radius = WELL_CORE
	f.pull_force = WELL_PULL
	f.position = at
	h.root.add_child(f)


func _wreck(h, at: Vector2, radius: float) -> void:
	var w: Node2D = FIXTURE_WRECK.new()
	w.info.radius = radius
	w.position = at
	h.root.add_child(w)


func _tick(ship: BaseEnemy, delta: float = DT) -> void:
	var before := ship.global_position
	ship._physics_process(delta)
	ship.global_position = before + ship.velocity * delta


func _mover(ship: BaseEnemy) -> EnemyMover:
	return ship.get_node("EnemyMover") as EnemyMover


## An engaged Carrier at [param pos] (its leash anchor) with silent weapons and hangars; [param probe]: a brain subclass in place of its own.
func _carrier(h, pos: Vector2, probe: Script = null, props: Dictionary = {}) -> Carrier:
	var c := CARRIER_SCENE.instantiate() as Carrier
	if probe != null:
		c.get_node("Brain").set_script(probe)
	(c.get_node("Brain") as CarrierBrain).start_engaged = true
	c.config.first_launch_delay = QUIET
	c.config.launch_count = 0
	c.config.assault_launch_count = 0
	c.config.side_beam_first_delay = QUIET
	c.config.pulse_trigger_range = 0.0
	c.config.ram_first_delay = QUIET
	for key in props:
		c.config.set(key, props[key])
	c.global_position = pos
	c.collision_mask = 0
	h.root.add_child(c)
	c.set_physics_process(false)
	for part in c.modular_hull().modules():
		for mount in part.mounts():
			mount.telegraph_gate = func() -> bool: return false
	for mount: TurretMount in [c.bow_mount(), c.missile_mount(), c.stern_mount()]:
		mount.telegraph_gate = func() -> bool: return false
	return c


## An engaged Fortress at [param pos] (its anchor and station point) with silent batteries.
func _fortress(h, pos: Vector2, probe: Script = null) -> SpaceFortress:
	var f := FORTRESS_SCENE.instantiate() as SpaceFortress
	if probe != null:
		f.get_node("Brain").set_script(probe)
	(f.get_node("Brain") as FortressBrain).start_engaged = true
	f.config.escort_cap_open_space = 0
	f.config.escort_cap_assault = 0
	f.global_position = pos
	f.collision_mask = 0
	h.root.add_child(f)
	f.set_physics_process(false)
	for part in f.modular_hull().modules():
		for mount in part.mounts():
			mount.telegraph_gate = func() -> bool: return false
	return f


func _pull_at(distance: float) -> float:
	var falloff := 1.0 if distance <= WELL_CORE else WELL_CORE / distance
	return WELL_PULL * falloff


func test_a_wells_drift_is_the_pull_less_the_ships_resistance() -> void:
	for mode in MODES:
		for distance: float in [90.0, 150.0, 300.0]:
			for kind: StringName in RESISTANCE:
				var h = _world(mode)
				var ship := _spawn(h, kind)
				var at := AT + Vector2(distance, 0.0)
				_well(h, AT)
				var mover := _mover(ship)
				for i in 150:
					ship.global_position = at
					ship._physics_process(DT)
				var drift := (ship.velocity - mover.own_velocity()).length()
				var resistance: float = RESISTANCE[kind]
				if mode == "assault" and kind == &"carrier":
					resistance = 1.0  # the crossing feels no pull
				var want := _pull_at(distance) * (1.0 - resistance) / DRIFT_K
				assert_almost_eq(drift, want, want * 0.05, "%s %s at %.0f px: drift" % [mode, kind, distance])
				if mode == "assault" and kind in [&"carrier", &"fortress"]:  # the Dreadnought's brain simply does not steer there
					assert_eq(mover.hazard_avoidance, 0.0, "assault %s: no avoidance" % kind)
				ship.free()


## Seconds until the hull is out of the well's reach, or -1; the player 450 px away along [param toward] from where it started. Also the closest it came.
func _escape(engines_lost: int, toward: Vector2, start: float, probe: Script = null) -> Dictionary:
	var h = _world("open_space")
	var c := _carrier(h, AT + Vector2(start, 0.0), probe)
	_well(h, AT)
	h.player.global_position = c.global_position + toward * 450.0
	for i in engines_lost:
		(c.get_node("Modules/" + ["EnginePort", "EngineStarboard"][i]) as EnemyModule).destroy()
	var out := {"seconds": -1.0, "closest": start, "last": start}
	for i in roundi(16.0 / TRAVEL_DT):
		_tick(c, TRAVEL_DT)
		var d := c.global_position.distance_to(AT)
		out.closest = minf(out.closest, d)
		out.last = d
		if d >= WELL_RADIUS:
			out.seconds = (i + 1) * TRAVEL_DT
			break
	c.free()
	return out


func test_the_carrier_pushes_out_of_a_well_while_an_engine_lives() -> void:
	var two := _escape(0, Vector2.LEFT, 100.0)  # the player beyond the well
	assert_between(two.seconds, 0.0, 12.0, "two engines: out within 12 s")
	var one := _escape(1, Vector2.DOWN, 100.0)
	assert_between(one.seconds, 0.0, 16.0, "one engine: out within 16 s")
	var none := _escape(2, Vector2.DOWN, 150.0)
	assert_eq(none.seconds, -1.0, "no engine: it stays in")
	assert_lt(none.last, WELL_CORE, "no engine: dragged into the core")
	var control := _escape(0, Vector2.DOWN, 100.0, NoPushBrain)
	assert_eq(control.seconds, -1.0, "control: without the push out it stays in")
	assert_lt(control.last, WELL_CORE, "control: and ends in the core")


func test_the_fortress_holds_its_station_in_a_well() -> void:
	for mode in MODES:
		var h = _world(mode)
		var station := Vector2(640.0, 180.0)  # the Assault hold height
		var f := _fortress(h, station)
		_well(h, station + Vector2(90.0, 0.0))
		var tolerance: float = f.config.hold_tolerance
		var furthest := 0.0
		for i in roundi(20.0 / DT):
			_tick(f)
			furthest = maxf(furthest, f.global_position.distance_to(station))
		assert_lt(furthest, tolerance + 5.0, "%s: within its tolerance" % mode)
		assert_gt(furthest, 1.0, "%s: the control, the well did move it" % mode)
		f.free()


## Flies the ship's own mover (the brain is not ticked) past a wreck of [param radius] lying [param offset] px off its line, at [param speed]. The smallest
## distance from the hull centre to the wreck's edge, and the path's end.
func _fly_past(kind: StringName, speed: float, radius: float, offset: float, avoidance: float = -1.0) -> Dictionary:
	var h = _world("open_space")
	var ship := _spawn(h, kind, Vector2.ZERO)
	ship.collision_mask = 0
	var mover := _mover(ship)
	if avoidance >= 0.0:
		mover.hazard_avoidance = avoidance
	var wreck := Vector2(400.0, offset)
	if radius > 0.0:
		_wreck(h, wreck, radius)
	var out := {"clearance": INF, "end": Vector2.ZERO}
	for i in roundi(20.0 / TRAVEL_DT):
		mover.request_velocity(ship.global_position.direction_to(Vector2(1600.0, 0.0)) * speed)
		var before := ship.global_position
		mover.step(TRAVEL_DT)
		ship.global_position = before + ship.velocity * TRAVEL_DT
		out.clearance = minf(out.clearance, ship.global_position.distance_to(wreck) - radius)
		if ship.global_position.x > PAST_X:
			break
	out.end = ship.global_position
	ship.free()
	return out


func test_the_carrier_and_the_fortress_steer_clear_of_a_wreck() -> void:
	# The Carrier's cruise speed, and the Fortress's fastest (`critical_reposition_speed`).
	var speeds := {&"carrier": 70.0, &"fortress": 90.0}
	for kind: StringName in speeds:
		for radius: float in [25.0, 65.0]:
			for offset: float in [0.0, 30.0, 80.0]:
				var run := _fly_past(kind, speeds[kind], radius, offset)
				var what := "%s, wreck r %.0f, %.0f px off the line" % [kind, radius, offset]
				assert_gt(run.clearance, CLEARANCE[kind], "%s: clearance" % what)
				assert_gt(run.end.x, PAST_X, "%s: and it got past" % what)
		var control := _fly_past(kind, speeds[kind], 65.0, 0.0, 0.7)
		assert_lt(control.clearance, CLEARANCE[kind], "%s: control, avoidance 0.7 comes too close" % kind)
		var clear := _fly_past(kind, speeds[kind], 0.0, 0.0)
		var off := _fly_past(kind, speeds[kind], 0.0, 0.0, 0.0)
		assert_eq(clear.end, off.end, "%s: no wreck, the same path bit for bit" % kind)


## A Carrier heading for a fixed destination (`phase`: RETURNING to its anchor, or the PANIC retreat point) from 300 px short of it, a wreck's edge 100 px
## beyond. The distance left after [param seconds].
func _carrier_settles(phase: int, probe: Script = null, seconds: float = 12.0) -> float:
	var h = _world("open_space")
	var c := _carrier(h, Vector2.ZERO, probe)
	var brain := c.get_node("Brain") as CarrierBrain
	var goal := Vector2.ZERO
	if phase == CarrierBrain.Phase.PANIC:
		h.player.global_position = Vector2(-500.0, 0.0)
		for part_name in ["HangarPort", "HangarStarboard", "GunPort"]:
			(c.get_node("Modules/" + part_name) as EnemyModule).destroy()
		goal = Vector2(LEASH, 0.0)
	_tick(c)
	brain.enter_phase(phase)
	c.global_position = goal - Vector2(300.0, 0.0)
	_wreck(h, goal + Vector2(140.0, 0.0), 40.0)
	for i in roundi(seconds / TRAVEL_DT):
		_tick(c, TRAVEL_DT)
	var left := c.global_position.distance_to(goal)
	assert_eq(brain.phase, phase, "precondition: still in its phase")
	c.free()
	return left


func test_the_carrier_settles_at_a_destination_beside_a_wreck() -> void:
	for phase: int in [CarrierBrain.Phase.RETURNING, CarrierBrain.Phase.PANIC]:
		assert_lt(_carrier_settles(phase), 6.0, "phase %d: settled" % phase)
		assert_gt(_carrier_settles(phase, NoStationKeepCarrierBrain), 20.0, "phase %d: control, avoidance left on never settles" % phase)


func _fortress_settles(probe: Script = null) -> float:
	var h = _world("open_space")
	var f := _fortress(h, AT, probe)
	_tick(f)
	f.global_position = AT - Vector2(300.0, 0.0)
	_wreck(h, AT + Vector2(140.0, 0.0), 40.0)
	var worst := 0.0
	for i in roundi(14.0 / TRAVEL_DT):
		_tick(f, TRAVEL_DT)
		if i * TRAVEL_DT > 11.0:
			worst = maxf(worst, f.global_position.distance_to(AT))
	f.free()
	return worst


func test_the_fortress_settles_at_its_station_beside_a_wreck() -> void:
	var tolerance := (load("res://assault/scenes/enemies/space_fortress/space_fortress_config.tres") as SpaceFortressConfig).hold_tolerance
	assert_lt(_fortress_settles(), tolerance + 0.5, "settled within its tolerance")
	assert_gt(_fortress_settles(NoStationKeepFortressBrain), tolerance + 20.0, "control: avoidance left on never settles")


## An overloaded Carrier anchored at the origin, ticked with [param props]; the player and the hazard are the caller's. The farthest the hull got from the
## anchor in [param seconds], and the charges its ram made.
func _overloaded_run(player: Vector2, start: Vector2, seconds: float, hazard: Callable, probe: Script = null, props: Dictionary = {}) -> Dictionary:
	var h = _world("open_space")
	var c := _carrier(h, Vector2.ZERO, probe, props)
	h.player.global_position = player
	for part_name in ["HangarPort", "HangarStarboard", "GunPort"]:
		(c.get_node("Modules/" + part_name) as EnemyModule).destroy()
	(c.get_node("Modules/Core") as EnemyModule).health.set_health(240)
	assert_eq(c.phase_driver().current_id(), &"overload", "precondition")
	_tick(c)
	c.global_position = start
	hazard.call(h)
	var out := {"farthest": start.length(), "charges": 0}
	var charging := false
	for i in roundi(seconds / DT):
		_tick(c)
		out.farthest = maxf(out.farthest, c.global_position.length())
		var now := (c.get_node("Brain") as CarrierBrain).phase == CarrierBrain.Phase.RAM_CHARGE
		if now and not charging:
			out.charges += 1
		charging = now
	c.free()
	return out


func test_an_overloaded_carrier_is_not_carried_over_its_leash_circle_by_a_well() -> void:
	await _fresh_idle_delta()
	# It charges out at a player beyond the circle, with a well out there too.
	var well := func(h) -> void: _well(h, Vector2(0.0, -1050.0))
	var held := _overloaded_run(Vector2(0.0, -1100.0), Vector2(0.0, -500.0), 12.0, well, null, {"ram_first_delay": 0.5})
	assert_gt(held.charges, 0, "precondition: it rammed")
	assert_lt(held.farthest, LEASH + 0.5, "never outside the circle")
	var control := _overloaded_run(Vector2(0.0, -1100.0), Vector2(0.0, -500.0), 12.0, well, NoLeashRuleBrain, {"ram_first_delay": 0.5})
	assert_gt(control.farthest, LEASH + 0.5, "control: the pull carries it over")


func test_an_overloaded_carrier_does_not_detour_over_its_leash_circle() -> void:
	await _fresh_idle_delta()
	# From one point near the rim to a retreat point near the rim, a wreck on the chord between them.
	var rim := LEASH - 70.0 * 70.0 / 80.0  # where it retreats to: one stopping distance inside
	var start := Vector2.from_angle(deg_to_rad(-110.0)) * rim
	var retreat := Vector2.from_angle(deg_to_rad(-70.0)) * rim
	var player := -retreat.normalized() * 600.0
	var wreck := func(h) -> void: _wreck(h, Vector2(0.0, -720.0), 65.0)  # inside the chord, so the way round is outward
	var held := _overloaded_run(player, start, 10.0, wreck)
	assert_lt(held.farthest, LEASH + 0.5, "never outside the circle")
	var control := _overloaded_run(player, start, 10.0, wreck, NoLeashRuleBrain)
	assert_gt(control.farthest, LEASH + 0.5, "control: the detour goes over it")


# ── Crushing (t12) ───────────────────────────────────────────────────────────────────────────────

## A wreck from [param scene] lying still at [param at]; [param spawned]: left by a ship (else a placed structure).
func _place(h, scene: PackedScene, at: Vector2, spawned: bool = true) -> Wreck:
	var w := scene.instantiate() as Wreck
	w.spawned = spawned
	w.position = at
	h.root.add_child(w)
	w.set_physics_process(false)
	return w


## One hand tick of [param ship]'s crusher.
func _crush_tick(ship: BaseEnemy) -> void:
	(ship.get_node("HullCrusher") as HullCrusher)._physics_process(DT)


## True when the next crusher tick of [param ship] breaks a placed structure under its centre; the structure is gone afterwards either way.
func _breaks_a_structure(h, ship: BaseEnemy) -> bool:
	var structure := _place(h, STRUCTURE, ship.global_position, false)
	_crush_tick(ship)
	var broken := structure.is_queued_for_deletion()
	structure.free()
	return broken


func test_a_wreck_a_ship_left_is_crushed_where_it_touches_the_hull() -> void:
	for mode in MODES:
		var h = _world(mode)
		for kind in SHIPS:
			var ship := _spawn(h, kind)
			var probe := _place(h, SMALL_WRECK, Vector2(-4000.0, 0.0))
			var r := probe.body_radius()
			probe.free()
			var inside := _place(h, SMALL_WRECK, ship.global_position + Vector2(0.0, 30.0))
			var touching := _place(h, SMALL_WRECK, _bow(ship, kind, r - 1.0))
			var clear := _place(h, SMALL_WRECK, _bow(ship, kind, r + 1.0))
			var broken := [0]
			for w: Wreck in [inside, touching, clear]:
				w.destroyed.connect(func(_at: Vector2) -> void: broken[0] += 1)
			_crush_tick(ship)
			assert_true(inside.is_queued_for_deletion(), "%s %s: inside the hull" % [mode, kind])
			assert_true(touching.is_queued_for_deletion(), "%s %s: touching by 1 px" % [mode, kind])
			assert_false(clear.is_queued_for_deletion(), "%s %s: 1 px clear" % [mode, kind])
			assert_eq(broken[0], 2, "%s %s: its normal death, `destroyed` once each" % [mode, kind])
			assert_eq(ship.health.current_health, ship.health.max_health, "%s %s: the hull is not hurt by it" % [mode, kind])
			for w: Wreck in [inside, touching, clear]:
				w.free()
			ship.free()


func test_a_gunship_boost_breaks_a_placed_structure_and_a_cruise_does_not() -> void:
	for mode in MODES:
		var h = _world(mode)
		var g := _spawn(h, &"gunship")
		assert_false(_breaks_a_structure(h, g), "%s: cruising, the structure stands" % mode)
		# The boost flies the hull into one 60 px off its bow.
		var structure := _place(h, STRUCTURE, _bow(g, &"gunship", 100.0), false)
		_mover(g).boost(Vector2.DOWN, 500.0, 0.6)
		for i in 36:
			if structure.is_queued_for_deletion():
				break
			var before := g.global_position
			_mover(g).step(DT)
			g.global_position = before + g.velocity * DT
			_crush_tick(g)
		assert_true(structure.is_queued_for_deletion(), "%s: boosted into it" % mode)
		g.free()


func test_a_boost_that_is_not_a_ram_leaves_a_placed_structure() -> void:
	for mode in MODES:
		var h = _world(mode)
		for kind: StringName in [&"carrier", &"fortress", &"dreadnought"]:
			var ship := _spawn(h, kind)
			_mover(ship).boost(Vector2.DOWN, 500.0, 0.6)
			assert_false(_breaks_a_structure(h, ship), "%s %s: only a ram breaks it" % [mode, kind])
			ship.free()


func test_a_carriers_ram_charge_breaks_a_placed_structure() -> void:
	var h = _world("open_space")  # the Carrier never rams in Assault: the row above is its Assault answer
	var c := _carrier(h, Vector2.ZERO, null, {"ram_first_delay": 0.1})
	h.player.global_position = Vector2(0.0, -700.0)
	for part_name in ["HangarPort", "HangarStarboard", "GunPort"]:
		(c.get_node("Modules/" + part_name) as EnemyModule).destroy()
	(c.get_node("Modules/Core") as EnemyModule).health.set_health(240)
	var brain := c.get_node("Brain") as CarrierBrain
	var broke_early := false
	var wound_up := false
	for i in roundi(12.0 / DT):
		_tick(c)
		if brain.phase == CarrierBrain.Phase.RAM_CHARGE:
			break
		if brain.phase == CarrierBrain.Phase.RAM_WIND_UP and not wound_up:
			wound_up = true
			broke_early = _breaks_a_structure(h, c)
	assert_true(wound_up, "precondition: it wound up")
	assert_false(broke_early, "not while winding up")
	assert_eq(brain.phase, CarrierBrain.Phase.RAM_CHARGE, "precondition: it charges")
	assert_true(_breaks_a_structure(h, c), "the charge breaks it")


func test_a_dreadnoughts_ram_charge_breaks_a_placed_structure() -> void:
	for mode in MODES:
		var h = _world(mode)
		var d: Dreadnought = DREADNOUGHT.spawn(h, {"ram": true, "bare": true, "props": {"ram_first_delay": 0.0}})
		DREADNOUGHT.ladder(d, [[Dreadnought.CORE, d.config.critical_core_ratio - 0.05]])
		var brain := d.brain()
		var broke_early := false
		var wound_up := false
		for i in roundi(12.0 / DT):
			# Ahead of the nose in Open Space; in Assault below the lower leg, the way the charge may dive.
			h.player.global_position = d.global_position + brain.heading() * 700.0 if mode == "open_space" \
					else Vector2(d.global_position.x, d.config.assault_leg_low_y + 200.0)
			DREADNOUGHT.hand_tick(d, DT)
			if brain.phase == DreadnoughtBrain.Phase.CHARGE:
				break
			if brain.phase == DreadnoughtBrain.Phase.WIND_UP and not wound_up:
				wound_up = true
				broke_early = _breaks_a_structure(h, d)
		assert_true(wound_up, "%s: precondition: it wound up" % mode)
		assert_false(broke_early, "%s: not while winding up" % mode)
		assert_eq(brain.phase, DreadnoughtBrain.Phase.CHARGE, "%s: precondition: it charges" % mode)
		assert_true(_breaks_a_structure(h, d), "%s: the charge breaks it" % mode)
		d.free()


func test_a_crushed_explosive_wreck_detonates_once() -> void:
	for mode in MODES:
		var h = _world(mode)
		for kind in SHIPS:
			var ship := _spawn(h, kind)
			var w := _place(h, EXPLOSIVE_WRECK, ship.global_position)
			var blasts := [0]
			w.detonated.connect(func(_at: Vector2) -> void: blasts[0] += 1)
			_crush_tick(ship)
			_crush_tick(ship)
			assert_eq(blasts[0], 1, "%s %s: one blast" % [mode, kind])
			assert_true(w.is_queued_for_deletion(), "%s %s: and gone" % [mode, kind])
			w.free()
			ship.free()


## Real physics: the crushers tick themselves, and a ghost needs the space state to turn solid.
func test_a_ghost_piece_survives_until_it_is_solid() -> void:
	for mode in MODES:
		var h = _world(mode)
		var g := _spawn(h, &"gunship")
		var w := CAPITAL_PIECE.instantiate() as Wreck
		w.spawned = true
		w.position = g.global_position
		h.root.add_child(w)
		await wait_physics_frames(3)
		assert_false(w.is_solid(), "%s: precondition: a ghost under the hull" % mode)
		assert_false(w.is_queued_for_deletion(), "%s: a ghost is not crushed" % mode)
		g.global_position = w.global_position + Vector2(600.0, 0.0)
		await wait_physics_frames(3)
		assert_true(w.is_solid(), "%s: precondition: solid once clear" % mode)
		var broken := [0]
		w.destroyed.connect(func(_at: Vector2) -> void: broken[0] += 1)
		g.global_position = w.global_position
		await wait_physics_frames(2)
		assert_eq(broken[0], 1, "%s: crushed once solid, whatever its HP, by the crusher's own tick" % mode)


func test_a_retiring_wreck_ignores_a_crush() -> void:
	var h = _world("open_space")
	var w := _place(h, SMALL_WRECK, AT)
	var broken := [0]
	w.destroyed.connect(func(_at: Vector2) -> void: broken[0] += 1)
	w.retire()
	w.crush()
	assert_eq(broken[0], 0, "no death")
	assert_false(w.is_queued_for_deletion(), "it keeps its fade")


func test_a_route_driven_or_dying_hull_crushes_nothing() -> void:
	for mode in MODES:
		var h = _world(mode)
		var g := _spawn(h, &"gunship")
		var w := _place(h, SMALL_WRECK, g.global_position)
		g.set_route_driven(true)
		_crush_tick(g)
		assert_false(w.is_queued_for_deletion(), "%s: a route is authored motion" % mode)
		g.set_route_driven(false)
		_crush_tick(g)
		assert_true(w.is_queued_for_deletion(), "%s: the control, off the route it does" % mode)
		w.free()
		g.free()
		for kind: StringName in [&"carrier", &"fortress", &"dreadnought"]:
			var ship := _spawn(h, kind)
			var core := _hull(ship).module(&"core")
			core.set_vulnerable(true)
			core.hurt_box.received_damage.emit(100000)
			assert_true(bool(ship.call(&"is_dying")), "%s: precondition: dying" % kind)
			var under := _place(h, SMALL_WRECK, ship.global_position)
			_crush_tick(ship)
			assert_false(under.is_queued_for_deletion(), "%s %s: a dying hull breaks nothing" % [mode, kind])
			under.free()
			ship.free()


func test_a_small_ship_crushes_nothing() -> void:
	for mode in MODES:
		var h = _world(mode)
		var bomber := BOMBER_SCENE.instantiate() as BaseEnemy
		bomber.global_position = AT
		h.root.add_child(bomber)
		bomber.set_physics_process(false)
		var w := _place(h, SMALL_WRECK, AT)
		await wait_physics_frames(2)
		assert_false(w.is_queued_for_deletion(), "%s: only the four heavy hulls carry a crusher" % mode)
		w.free()
		bomber.free()


# ── Danger zones (t13) ───────────────────────────────────────────────────────────────────────────

## The Fortress's anchor, and the player's place from it, in the pick rows.
const ANCHOR := Vector2(1000.0, 500.0)
const PREY := Vector2(-600.0, 0.0)


## A reactor field: a danger with no pull, so it moves no ship.
func _reactor(h, at: Vector2, radius: float) -> HazardField:
	var f := HazardField.new()
	f.kind = &"reactor_field"
	f.radius = radius
	f.damage_radius = radius
	f.stress_damage = 1
	f.position = at
	h.root.add_child(f)
	return f


## The Fortress's station candidate [param k] round `ANCHOR`; -1 is the anchor itself.
func _station(k: int) -> Vector2:
	return ANCHOR if k < 0 else ANCHOR + Vector2.from_angle(k * TAU / FortressBrain.STATION_CANDIDATES) * 360.0


func _pick_fortress(h) -> FortressBrain:
	var brain := _fortress(h, ANCHOR).get_node("Brain") as FortressBrain
	brain.patrol_anchor = ANCHOR
	return brain


func _picks(brain: FortressBrain, current: int, prey: Vector2, expected: int, what: String) -> void:
	var got := brain.pick_station_point(_station(current), ANCHOR + prey)
	assert_almost_eq(got.distance_to(_station(expected)), 0.0, 0.01, "%s: candidate %d (got %s)" % [what, expected, got - ANCHOR])


func test_the_fortress_picks_as_before_with_no_danger_or_only_exhaust() -> void:
	var h = _world("open_space")
	var brain := _pick_fortress(h)
	# [current candidate, player from the anchor, pick], recorded from the rule before t13.
	var recorded := [
		[-1, Vector2(-1000, 0), 0], [-1, Vector2(1000, 0), 4], [-1, Vector2(0, -1000), 2], [-1, Vector2(0, 1000), 6],
		[-1, Vector2(-700, -700), 1], [-1, Vector2(700, 700), 5], [-1, Vector2(700, -700), 3], [-1, Vector2(-700, 700), 7],
		[0, Vector2(-1000, 0), 1], [4, Vector2(1000, 0), 3], [2, Vector2(0, -1000), 1], [-1, Vector2.ZERO, 0],
	]
	for row in recorded:
		_picks(brain, row[0], row[1], row[2], "no hazard, %s" % [row])
	for k in FortressBrain.STATION_CANDIDATES:
		_wake(h, _station(k), &"another_boss")
		_wake(h, _station(k), brain.actor.call(&"owner_group"))
	for row in recorded:
		_picks(brain, row[0], row[1], row[2], "exhaust only, %s" % [row])


func test_the_fortress_keeps_out_of_a_well_and_puts_it_between() -> void:
	var h = _world("open_space")
	var brain := _pick_fortress(h)
	_picks(brain, -1, PREY, 0, "precondition")
	_well(h, _station(0))
	_picks(brain, -1, PREY, 3, "a well on the point it would take")
	h = _world("open_space")
	brain = _pick_fortress(h)
	_reactor(h, _station(1).lerp(ANCHOR + PREY, 0.5), 10.0)
	_picks(brain, -1, PREY, 1, "a danger between it and the player tips a near tie")
	h = _world("open_space")
	brain = _pick_fortress(h)
	_reactor(h, _station(3).lerp(ANCHOR + PREY, 0.5), 10.0)
	_picks(brain, -1, PREY, 0, "but not 500 px of distance")
	brain.config.danger_side_bonus = 700.0
	_picks(brain, -1, PREY, 3, "control: it is on that line, a large enough bonus takes it")
	h = _world("open_space")
	brain = _pick_fortress(h)
	_well(h, ANCHOR)
	_picks(brain, 2, PREY, 2, "every point covered: it stays")


## The Dreadnought's loiter centre in the herding rows.
const QUARRY := Vector2(640.0, 2000.0)


## An engaged Dreadnought `loiter_radius` from the player at `QUARRY`, on [param bearing] (rad) from them.
func _herder(h, bearing: float = -PI / 2.0) -> Dreadnought:
	h.player.global_position = QUARRY
	var d := DREADNOUGHT.spawn(h, {"pos": QUARRY + Vector2.from_angle(bearing) * 700.0, "bare": true})
	d.collision_mask = 0
	return d


## The unsigned angle (deg) from the hull's bearing round the player to the point across them from [param danger].
func _from_opposite(d: Dreadnought, danger: Vector2) -> float:
	return rad_to_deg(absf((d.global_position - QUARRY).angle_to(QUARRY - danger)))


func test_the_dreadnought_orbits_to_put_the_player_between_it_and_a_well() -> void:
	for dead_both in [false, true]:
		var sides: Array[int] = []
		for x: float in [-600.0, 600.0]:
			var h = _world("open_space")
			var d := _herder(h)
			if dead_both:
				DREADNOUGHT.kill_part(d, &"broadside_port")
				DREADNOUGHT.kill_part(d, &"broadside_starboard")
			var shown: Dictionary = d.phase_snapshot()
			_well(h, QUARRY + Vector2(x, 0.0))
			DREADNOUGHT.hand_tick(d, DT)
			sides.append(d.brain().engaged_side())
			var start := _from_opposite(d, QUARRY + Vector2(x, 0.0))
			for i in roundi(10.0 / TRAVEL_DT):
				DREADNOUGHT.hand_tick(d, TRAVEL_DT)
			assert_lt(_from_opposite(d, QUARRY + Vector2(x, 0.0)), start - 20.0, "well at %.0f: it works round to the far side" % x)
			assert_eq(d.phase_snapshot(), shown, "a hazard is not a boss phase")
			d.free()
		assert_eq(sides, [-1, 1] as Array[int], "a well left and right of the player: opposite sides (broadsides dead: %s)" % dead_both)


func test_the_dreadnought_keeps_its_side_when_it_is_there_or_a_broadside_decides() -> void:
	# [degrees short of the far side, whether it switches]
	for row in [[10.0, false], [30.0, true]]:
		var h = _world("open_space")
		var d := _herder(h)
		DREADNOUGHT.hand_tick(d, DT)
		var side := d.brain().engaged_side()
		# A well on the player's left: the far side is bearing 0, and the hull sits on the side of it where herding asks for the other direction.
		d.global_position = QUARRY + Vector2.from_angle(deg_to_rad(-side * row[0])) * 700.0
		_well(h, QUARRY + Vector2(-600.0, 0.0))
		DREADNOUGHT.hand_tick(d, DT)
		assert_eq(d.brain().engaged_side(), -side if row[1] else side, "%.0f degrees from the far side" % row[0])
		d.free()
	var h = _world("open_space")
	var d := _herder(h)
	_well(h, QUARRY + Vector2(600.0, 0.0))
	DREADNOUGHT.hand_tick(d, DT)
	assert_eq(d.brain().engaged_side(), 1, "precondition: the well asks for port")
	DREADNOUGHT.kill_part(d, &"broadside_port")
	for i in roundi(8.0 / TRAVEL_DT):
		DREADNOUGHT.hand_tick(d, TRAVEL_DT)
	assert_eq(d.brain().engaged_side(), -1, "the one live broadside wins over the well")


func test_the_dreadnought_switches_at_most_once_in_side_switch_min() -> void:
	var h = _world("open_space")
	var d := _herder(h)
	var danger := _reactor(h, QUARRY + Vector2(-900.0, 0.0), 90.0)
	DREADNOUGHT.hand_tick(d, DT)
	var side := d.brain().engaged_side()
	var switches: Array[float] = []
	for i in roundi(20.0 / TRAVEL_DT):
		# Across the player from where the hull is now, then a quarter turn to either hand: the preferred direction flips every half second.
		var hand := 1.0 if (i / 15) % 2 == 0 else -1.0
		danger.global_position = QUARRY + (d.global_position - QUARRY).normalized().rotated(hand * PI / 2.0) * 900.0
		DREADNOUGHT.hand_tick(d, TRAVEL_DT)
		if d.brain().engaged_side() != side:
			side = d.brain().engaged_side()
			switches.append(i * TRAVEL_DT)
	assert_gt(switches.size(), 1, "it does switch")
	for i in range(1, switches.size()):
		assert_gte(switches[i] - switches[i - 1], d.config.side_switch_min - TRAVEL_DT, "no sooner than side_switch_min: %s" % [switches])


## 20 s of hunting; positions, headings and sides. [param exhaust]: a hazard container, so its own puffs burn.
func _hunt_record(exhaust: bool) -> Dictionary:
	var h = _world("open_space")
	var container := Node2D.new()
	if exhaust:
		container.add_to_group(Hazards.CONTAINER_GROUP)
	h.root.add_child(container)
	var d := _herder(h)
	var out := {"path": [], "puffs": 0}
	for i in roundi(20.0 / TRAVEL_DT):
		DREADNOUGHT.hand_tick(d, TRAVEL_DT)
		out.path.append([d.global_position, d.brain().heading(), d.brain().engaged_side()])
		if i % 30 == 29:
			await get_tree().process_frame  # the puffs attach deferred
	out.puffs = container.get_child_count()
	d.free()
	return out


func test_exhaust_herds_the_dreadnought_nowhere() -> void:
	var clean: Dictionary = await _hunt_record(false)
	var burning: Dictionary = await _hunt_record(true)
	assert_gt(burning.puffs, 20, "precondition: its own puffs are alive")
	assert_eq(var_to_bytes(burning.path), var_to_bytes(clean.path), "today's choices, bit for bit")
	for side: float in [-1.0, 1.0]:
		var h = _world("open_space")
		var d := _herder(h)
		DREADNOUGHT.hand_tick(d, DT)
		var seeded := d.brain().engaged_side()
		var at := QUARRY + Vector2(side * 600.0, 0.0)
		_wake(h, at, &"another_boss")
		DREADNOUGHT.hand_tick(d, DT)
		assert_eq(d.brain().engaged_side(), seeded, "another boss's exhaust at %.0f" % (side * 600.0))
		_reactor(h, at, 40.0)
		DREADNOUGHT.hand_tick(d, DT)
		assert_eq(d.brain().engaged_side(), -1 if side < 0.0 else 1, "control: a danger there does herd")
		d.free()


func test_neither_choice_exists_in_assault() -> void:
	for x: float in [-600.0, 600.0]:
		var h = _world("assault")
		var d := _herder(h)
		DREADNOUGHT.hand_tick(d, DT)
		var side := d.brain().engaged_side()
		_well(h, QUARRY + Vector2(x, 0.0))
		for i in roundi(5.0 / TRAVEL_DT):
			DREADNOUGHT.hand_tick(d, TRAVEL_DT)
		assert_eq(d.brain().engaged_side(), side, "well at %.0f: the side held" % x)
		d.free()
	var h = _world("assault")
	var f := _fortress(h, Vector2(640.0, 180.0))
	_well(h, Vector2(640.0, 540.0))
	(f.get_node("Brain") as FortressBrain).on_boss_phase(&"core_exposed")
	for i in roundi(5.0 / TRAVEL_DT):
		_tick(f, TRAVEL_DT)
	assert_eq((f.get_node("Brain") as FortressBrain).station_point(), Vector2(640.0, 180.0), "the Fortress bobs, it picks no station")


# ── Difficulty (Phase 20 t11): how eagerly they use the danger zones ─────────────────────────────

## Open Space (Assault holds no station). Candidate 0 is the farthest from the player; 1 is 68 px nearer to them and 2 is 260 px nearer, so
## a danger on either one's line to the player is taken only by a fortress whose bonus covers the difference.
func test_difficulty_decides_how_far_the_fortress_goes_to_put_a_danger_between() -> void:
	var bonus := [0.0, 250.0, 350.0, 450.0]
	for level in EnemyDifficulty.NAMES.size():
		EnemyDifficulty.set_override(level)
		var at: StringName = EnemyDifficulty.NAMES[level]
		# [candidate with a danger on its line to the player, the pick]
		for row in [[1, 0 if level == EnemyDifficulty.Level.EASY else 1], [2, 0 if level <= EnemyDifficulty.Level.NORMAL else 2]]:
			var h = _world("open_space")
			var brain := _pick_fortress(h)
			assert_eq(brain.config.danger_side_bonus, bonus[level], "danger_side_bonus at %s" % at)
			_reactor(h, _station(row[0]).lerp(ANCHOR + PREY, 0.5), 10.0)
			_picks(brain, -1, PREY, row[1], "%s: a danger behind candidate %d" % [at, row[0]])
		var h = _world("open_space")
		var brain := _pick_fortress(h)
		_well(h, _station(0))
		_picks(brain, -1, PREY, 3, "%s: a point inside a danger is refused at every level" % at)


## Open Space: the herding rows' layout. On Easy the well changes nothing; Normal up is the control, one side per hand.
func test_on_easy_the_dreadnought_does_not_drive_the_player_towards_a_well() -> void:
	for level in EnemyDifficulty.NAMES.size():
		EnemyDifficulty.set_override(level)
		var at: StringName = EnemyDifficulty.NAMES[level]
		var before: Array[int] = []
		var after: Array[int] = []
		for x: float in [-600.0, 600.0]:
			var h = _world("open_space")
			var d := _herder(h)
			assert_eq(d.config.get(&"herds"), level != EnemyDifficulty.Level.EASY, "herds at %s" % at)
			DREADNOUGHT.hand_tick(d, DT)
			before.append(d.brain().engaged_side())
			_well(h, QUARRY + Vector2(x, 0.0))
			DREADNOUGHT.hand_tick(d, DT)
			after.append(d.brain().engaged_side())
			d.free()
		var herded: Array[int] = [-1, 1]
		assert_eq(after, before if level == EnemyDifficulty.Level.EASY else herded, "%s: the sides with a well left and right of the player" % at)


# ── EMP ──────────────────────────────────────────────────────────────────────────────────────────

func test_an_emp_reaches_the_hull_at_exactly_the_radius_and_not_one_px_beyond() -> void:
	for mode in MODES:
		var h = _world(mode)
		for kind in SHIPS:
			var ship := _spawn(h, kind)
			var at := _bow(ship, kind, 20.0)
			assert_eq(EmpPulse.emit(get_tree(), at, 19.0, 2.0, null, EmpPulse.TARGET_ENEMIES), 0, "%s %s: 1 px short" % [mode, kind])
			assert_eq(EmpPulse.emit(get_tree(), at, 20.0, 2.0, null, EmpPulse.TARGET_ENEMIES), 1, "%s %s: at the radius" % [mode, kind])
			ship.free()


# ── HullReach ────────────────────────────────────────────────────────────────────────────────────

## A hurtbox with one [param shape], placed and turned as given.
func _box(shape: Shape2D, at: Vector2, turn: float = 0.0, by: Vector2 = Vector2.ONE) -> HurtBox:
	var box := HurtBox.new()
	var node := CollisionShape2D.new()
	node.shape = shape
	box.add_child(node)
	add_child_autofree(box)
	box.position = at
	box.rotation = turn
	box.scale = by
	box.force_update_transform()
	return box


func test_hull_reach_measures_a_turned_and_scaled_rectangle() -> void:
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40.0, 20.0)
	# Scaled to 80 x 40, then turned a quarter: 40 wide, 80 tall.
	var box := _box(rect, Vector2(100.0, 100.0), PI / 2.0, Vector2(2.0, 2.0))
	assert_eq(HullReach.gap(box, Vector2(100.0, 100.0)), 0.0, "the centre")
	assert_almost_eq(HullReach.gap(box, Vector2(119.0, 139.0)), 0.0, 0.001, "inside, near a corner")
	assert_almost_eq(HullReach.gap(box, Vector2(100.0, 150.0)), 10.0, 0.001, "past the long side's end")
	assert_almost_eq(HullReach.gap(box, Vector2(130.0, 100.0)), 10.0, 0.001, "past the short side's end")
	assert_almost_eq(HullReach.gap(box, Vector2(123.0, 144.0)), 5.0, 0.001, "off a corner")


func test_hull_reach_measures_a_scaled_circle_and_skips_a_disabled_shape() -> void:
	var circle := CircleShape2D.new()
	circle.radius = 10.0
	var box := _box(circle, Vector2(100.0, 0.0), 0.3, Vector2(3.0, 3.0))
	assert_almost_eq(HullReach.gap(box, Vector2(150.0, 0.0)), 20.0, 0.001, "beyond the scaled radius")
	assert_eq(HullReach.gap(box, Vector2(120.0, 0.0)), 0.0, "inside")
	(box.get_child(0) as CollisionShape2D).disabled = true
	assert_eq(HullReach.gap(box, Vector2(100.0, 0.0)), INF, "no enabled shape: out of every reach")
