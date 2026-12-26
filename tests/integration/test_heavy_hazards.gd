## Hazards against the four heavy hulls: the Heavy Gunship, Carrier, Space Fortress and Dreadnought (Phase 19, docs/plans/cmug2tp2h00abm52wh93kw10d/3-plan.md
## §2.6). Table-driven over the four, in both harnesses; later Phase 19 tasks add rows.
##
## Damage and EMP (t6): a blast or pulse must TOUCH THE HULL (not reach the ship's centre), and the nearest OPEN part pays, once per pulse (the Gunship's
## hull bar for the Gunship, whose parts lie inside its hull). `Hazards.pulse_damage()` asks `hazard_hurt_box(at, radius)`, `EmpPulse` asks `hull_gap(at)`.
## Every ship spawns at rotation 0 (nose local +y) with its own processing off, so it never moves.
extends GutTest

const HARNESS := preload("res://tests/helpers/enemy_ai_harness.gd")
const DREADNOUGHT := preload("res://tests/helpers/dreadnought_fixture.gd")
const GUNSHIP_SCENE: PackedScene = preload("res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn")
const CARRIER_SCENE: PackedScene = preload("res://assault/scenes/enemies/carrier/carrier.tscn")
const FORTRESS_SCENE: PackedScene = preload("res://assault/scenes/enemies/space_fortress/space_fortress.tscn")
const WAKE_SCENE: PackedScene = preload("res://assault/scenes/hazards/engine_wake/engine_wake.tscn")

const MODES: Array[String] = ["open_space", "assault"]
const SHIPS: Array[StringName] = [&"gunship", &"carrier", &"fortress", &"dreadnought"]
## The distance from the ship's centre to the middle of its bow edge (px).
const BOW := {&"gunship": 72.0, &"carrier": 140.0, &"fortress": 176.0, &"dreadnought": 224.0}
## The part that pays for a blast off the bow, `&""` = the hull. A tie (two parts mirrored about the nose line) goes to the first in the tree.
const BOW_PART := {&"gunship": &"", &"carrier": &"gun_port", &"fortress": &"battery_spread", &"dreadnought": &"torpedo_tube"}
const EMP_FACTOR := {&"gunship": 1.0, &"carrier": 1.0, &"fortress": 0.4, &"dreadnought": 0.4}
const AT := Vector2(640.0, 300.0)
const DT := 1.0 / 60.0
const _SPEEDUP := 16

var _roots: Array[Node] = []
var _saved_time_scale: float
var _saved_ticks: int
var _saved_max_steps: int
var _clock_scaled := false


func after_each() -> void:
	_restore_clock()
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
