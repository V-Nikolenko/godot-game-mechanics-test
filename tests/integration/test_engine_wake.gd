## INTENT tests for `EngineWake` (`assault/scenes/hazards/engine_wake/`), Phase 12 plan §2.5: a 3 s stress puff whose damage radius is
## its drawn radius, harmless in its last 0.5 s, that never hurts its owner group.
##
## Hand-ticked: `_physics_process()` is called directly with an exact delta (1/64 is exact in binary), so every clock lands on its boundary.
extends GutTest

const SCENE: PackedScene = preload("res://assault/scenes/hazards/engine_wake/engine_wake.tscn")
const DT := 1.0 / 64.0


## A ship stand-in: a group member with a child HurtBox that counts what it receives.
class FixtureShip extends Node2D:
	var taken: Array[int] = []
	func _on_damage(d: int) -> void:
		taken.append(d)


func _ship(at: Vector2, group: StringName) -> FixtureShip:
	var s := FixtureShip.new()
	var hb := HurtBox.new()
	hb.name = "HurtBox"
	hb.received_damage.connect(s._on_damage)
	s.add_child(hb)
	s.add_to_group(group)
	add_child_autofree(s)
	s.global_position = at
	return s


func _wake(at: Vector2 = Vector2.ZERO) -> EngineWake:
	var w := SCENE.instantiate() as EngineWake
	w.set_physics_process(false)
	add_child_autofree(w)
	w.global_position = at
	return w


func _tick(w: EngineWake, seconds: float) -> void:
	for i in int(round(seconds / DT)):
		if is_instance_valid(w) and not w.is_queued_for_deletion():
			w._physics_process(DT)


func test_scene_numbers() -> void:
	var w := _wake()
	assert_true(w is HazardField)
	assert_eq(w.kind, &"engine_wake")
	assert_eq(w.radius, 40.0)
	assert_eq(w.core_radius, 0.0)
	assert_eq(w.damage_radius, 40.0, "damage radius = the drawn radius")
	assert_eq(w.stress_damage, 5)
	assert_eq(w.stress_period, 0.5)
	assert_eq(w.duration, 3.0)
	assert_eq(w.pull_force, 0.0)
	assert_eq(w.movement_penalty, 0.0)
	assert_eq(w.avoid_weight, 0.6)
	assert_eq(w.damage_cutoff, 0.5)
	assert_eq(w.hazard_info().kind, &"engine_wake")


func test_a_player_at_30_px_takes_5_per_half_second() -> void:
	var p := _ship(Vector2(30, 0), &"player")
	var w := _wake()
	_tick(w, 0.5)
	assert_eq(p.taken, [5])
	_tick(w, 1.0)
	assert_eq(p.taken, [5, 5, 5])


func test_a_player_at_45_px_takes_nothing() -> void:
	var p := _ship(Vector2(45, 0), &"player")
	var w := _wake()
	_tick(w, 2.5)
	assert_eq(p.taken, [])


func test_no_stress_after_duration_minus_cutoff_and_freed_at_duration() -> void:
	var p := _ship(Vector2(10, 0), &"player")
	var w := _wake()
	_tick(w, 2.5)
	assert_eq(p.taken.size(), 4, "four pulses (0.5 .. 2.0 s) while the puff is drawn bright")
	_tick(w, 0.4)
	assert_eq(p.taken.size(), 4, "nothing in the fade window")
	assert_false(w.is_queued_for_deletion())
	_tick(w, 0.1)
	assert_true(w.is_queued_for_deletion(), "freed at duration")
	assert_eq(p.taken.size(), 4)


func test_an_enemy_in_the_exempt_group_is_not_hit_and_another_enemy_is() -> void:
	var own := _ship(Vector2(10, 0), &"enemies")
	own.add_to_group(&"dread_1")
	var other := _ship(Vector2(-10, 0), &"enemies")
	var w := SCENE.instantiate() as EngineWake
	w.set_physics_process(false)
	w.set_owner_group(&"dread_1")
	add_child_autofree(w)
	_tick(w, 0.5)
	assert_eq(own.taken, [])
	assert_eq(other.taken, [5])
	assert_eq(w.hazard_info().exempt_group, &"dread_1")


func test_default_wake_hurts_everyone_it_reaches() -> void:
	var a := _ship(Vector2(10, 0), &"enemies")
	var w := _wake()
	_tick(w, 0.5)
	assert_eq(a.taken, [5])
	assert_eq(w.hazard_info().exempt_group, &"")


func test_drawn_ring_radius_equals_damage_radius_scaled_too() -> void:
	var w := _wake()
	assert_eq(w.drawn_radius(), w.damage_radius)
	var s := SCENE.instantiate() as EngineWake
	s.set_scale_factors(1.5, 2.0)
	add_child_autofree(s)
	assert_eq(s.radius, 60.0)
	assert_eq(s.damage_radius, 60.0)
	assert_eq(s.drawn_radius(), s.damage_radius)
	assert_eq(s.duration, 6.0)
	assert_eq(s.hazard_info().radius, 60.0)
	var p := _ship(Vector2(55, 0), &"player")
	s.set_physics_process(false)
	_tick(s, 0.5)
	assert_eq(p.taken, [5], "a 55 px player is inside the scaled puff")


func test_fade_alpha_is_one_until_the_cutoff_then_linear_to_zero() -> void:
	var w := _wake()
	w.set_physics_process(false)
	assert_eq(w.fade_alpha(), 1.0)
	_tick(w, 2.5)
	assert_eq(w.fade_alpha(), 1.0)
	_tick(w, 0.25)
	assert_almost_eq(w.fade_alpha(), 0.5, 1e-6)


func test_a_mover_in_the_owner_group_does_not_avoid_it_and_another_does() -> void:
	var w := SCENE.instantiate() as EngineWake
	w.set_physics_process(false)
	w.set_owner_group(&"dread_1")
	add_child_autofree(w)
	w.global_position = Vector2(150.0, 0.0)
	var request := Vector2(300.0, 0.0)
	var own := _mover(&"dread_1")
	var other := _mover(&"dread_2")
	own.request_velocity(request)
	own.step(DT)
	assert_eq(own.actor.velocity, request, "owner group: not avoided")
	other.request_velocity(request)
	other.step(DT)
	assert_ne(other.actor.velocity, request, "another ship: avoids it")


func _mover(group: StringName) -> EnemyMover:
	var actor := CharacterBody2D.new()
	actor.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	actor.add_to_group(group)
	var m := EnemyMover.new()
	m.hazard_avoidance = 1.0
	m.hazard_margin = 60.0
	actor.add_child(m)
	add_child_autofree(actor)
	return m


func test_spawn_into_adds_it_deferred_and_freed_after_its_life() -> void:
	var c := Node2D.new()
	add_child_autofree(c)
	var w := SCENE.instantiate() as EngineWake
	w.spawn_into(c, Vector2(7, 9))
	assert_eq(c.get_child_count(), 0)
	await get_tree().process_frame
	assert_eq(c.get_child_count(), 1)
	assert_eq(w.global_position, Vector2(7, 9))
