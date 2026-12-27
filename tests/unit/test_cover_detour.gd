## `CoverDetour` (global/enemy_ai/cover_detour.gd), the guided rocket's way round cover (Phase 19 §2.5). Intent tests; the flights
## themselves are in tests/integration/test_enemy_rockets.gd.
extends GutTest

const WRECK_MEDIUM: PackedScene = preload("res://assault/scenes/hazards/wreck/wreck_medium.tscn")
const ASTEROID_SCENE: PackedScene = preload("res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn")
const SWARM_DRONE_PATH := "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn"
const CARRIER_PATH := "res://assault/scenes/enemies/carrier/carrier.tscn"
const BODY := 6.0
const FROM := Vector2(-300, 0)
const GOAL := Vector2(300, 0)
const SCALED_CLOCK := preload("res://tests/helpers/scaled_clock.gd")  # tests/README.md -> Gate time rule 1

var _world: Node2D
var _clock: SCALED_CLOCK


func after_each() -> void:
	_clock.restore()


func before_each() -> void:
	_clock = SCALED_CLOCK.new()
	_world = Node2D.new()
	add_child_autofree(_world)


## A still wreck of r 25 at [param at], known to the physics server.
func _wreck(at: Vector2) -> Wreck:
	var wreck := WRECK_MEDIUM.instantiate() as Wreck
	_world.add_child(wreck)
	wreck.set_physics_process(false)
	wreck.global_position = at
	return wreck


## Returns inside a physics frame, with everything added so far in the physics space.
func _settle() -> void:
	await wait_physics_frames(2)
	await get_tree().physics_frame


func _steer(d: CoverDetour, from: Vector2 = FROM, goal: Vector2 = GOAL, player: Vector2 = GOAL) -> Vector2:
	return d.steer_point(from, goal, player, BODY, get_tree(), _world.get_world_2d().direct_space_state)


func test_it_aims_beside_the_blocker_with_room_for_the_body() -> void:
	var wreck := _wreck(Vector2(0, 8))
	await _settle()
	var d := CoverDetour.new()
	var point := _steer(d)
	assert_eq(d.blocker(), wreck)
	assert_almost_eq(point.x, 0.0, 0.01, "abreast of the centre")
	assert_almost_eq(point.y, 8.0 - (25.0 + CoverDetour.CLEARANCE + BODY), 0.01, "on the side the line already favours")


func test_with_nothing_that_can_block_it_keeps_the_goal_and_casts_no_ray() -> void:
	await _settle()
	var d := CoverDetour.new()
	assert_eq(_steer(d), GOAL)
	assert_eq(d.rays_cast, 0)


## Phase 20: baiting a rocket into an escort (test_escort_bait.gd) rests on this. A far wreck makes it cast its rays at all, and the same
## wreck moved onto the line is the control.
func test_it_never_steers_round_a_ship(path: String = use_parameters([SWARM_DRONE_PATH, CARRIER_PATH])) -> void:
	var wreck := _wreck(Vector2(0, 500))
	var ship := (load(path) as PackedScene).instantiate() as BaseEnemy
	_world.add_child(ship)
	ship.set_physics_process(false)
	ship.global_position = Vector2.ZERO
	await _settle()
	var d := CoverDetour.new()
	for i in CoverDetour.RECHECK_TICKS + 1:
		assert_eq(_steer(d), GOAL, "%s: the aim is unchanged" % path.get_file())
	assert_null(d.blocker())
	assert_gt(d.rays_cast, 0, "precondition: it did look")
	ship.free()
	wreck.global_position = Vector2.ZERO
	await _settle()
	d.reset()
	assert_ne(_steer(d), GOAL, "control: a wreck in the same place is gone round")


func test_outside_a_physics_frame_it_keeps_the_goal_and_casts_no_ray() -> void:
	_wreck(Vector2.ZERO)
	await _settle()
	await get_tree().process_frame
	assert_false(Engine.is_in_physics_frame(), "precondition")
	var d := CoverDetour.new()
	assert_eq(_steer(d), GOAL)
	assert_eq(d.rays_cast, 0)


func test_it_finds_a_blocker_the_centre_ray_misses_but_the_body_would_clip() -> void:
	var wreck := _wreck(Vector2(0, 30))  # its edge 5 px off the centre line, inside the 6 px body
	await _settle()
	assert_true(LineOfSight.clear(_world.get_world_2d().direct_space_state, FROM, GOAL), "precondition: the thin line is clear")
	var d := CoverDetour.new()
	assert_ne(_steer(d), GOAL)
	assert_eq(d.blocker(), wreck)


func test_it_looks_every_third_call_and_not_at_all_while_it_holds_a_blocker() -> void:
	var wreck := _wreck(Vector2(0, 500))
	await _settle()
	var d := CoverDetour.new()
	for i in 7:
		_steer(d)
	assert_eq(d.rays_cast, 6, "two rays on calls 1, 4 and 7")
	wreck.global_position = Vector2.ZERO
	await _settle()
	for i in 3:  # the look at call 10 finds it
		_steer(d)
	var cast := d.rays_cast
	assert_eq(d.blocker(), wreck, "precondition: held")
	for i in 10:
		_steer(d)
	assert_eq(d.rays_cast, cast, "no ray while one is held")


func test_the_side_stays_the_same_for_one_blocker_also_after_letting_it_go() -> void:
	var wreck := _wreck(Vector2.ZERO)
	await _settle()
	var d := CoverDetour.new()
	var side := signf(_steer(d, Vector2(-300, -5)).y)
	assert_eq(side, -1.0, "passing above")
	assert_eq(signf(_steer(d, Vector2(-300, 20)).y), side, "held: a line that now favours the other side changes nothing")
	var past := Vector2(100, 0)
	assert_eq(_steer(d, past), GOAL, "behind the missile")
	assert_null(d.blocker(), "so let go")
	var again := Vector2.ZERO
	for i in CoverDetour.RECHECK_TICKS:  # the next look is at most this many calls away
		again = _steer(d, Vector2(-300, 20))
	assert_eq(d.blocker(), wreck, "found again")
	assert_eq(signf(again.y), side, "and passed on the same side")
	d.reset()
	assert_eq(signf(_steer(d, Vector2(-300, 20)).y), -side, "a new life chooses afresh")


func test_it_lets_go_only_once_the_line_clears_by_the_body_and_the_margin() -> void:
	var wreck := _wreck(Vector2.ZERO)
	await _settle()
	var d := CoverDetour.new()
	_steer(d)
	var room := 25.0 + BODY + CoverDetour.PASS_MARGIN
	assert_ne(_steer(d, Vector2(-300, room - 3.0), Vector2(300, room - 3.0)), Vector2(300, room - 3.0), "still too close")
	assert_eq(d.blocker(), wreck)
	assert_eq(_steer(d, Vector2(-300, room + 3.0), Vector2(300, room + 3.0)), Vector2(300, room + 3.0))
	assert_null(d.blocker())


func test_it_lets_go_of_a_wreck_that_stops_blocking() -> void:
	var wreck := _wreck(Vector2.ZERO)
	await _settle()
	var d := CoverDetour.new()
	_steer(d)
	assert_eq(d.blocker(), wreck, "precondition")
	wreck.retire()
	assert_eq(_steer(d), GOAL, "a fading wreck is no cover")
	assert_null(d.blocker())


func test_a_player_hugging_the_blocker_is_not_gone_round() -> void:
	_wreck(Vector2.ZERO)
	await _settle()
	var d := CoverDetour.new()
	var close := Vector2(25.0 + CoverDetour.HUG_RANGE - 1.0, 0)
	assert_eq(_steer(d, FROM, close, close), close)
	var clear_of_it := Vector2(25.0 + CoverDetour.HUG_RANGE + 1.0, 0)
	assert_ne(_steer(d, FROM, clear_of_it, clear_of_it), clear_of_it, "control")


func test_blocker_radius_reads_the_hazard_then_the_circle_then_40() -> void:
	var wreck := _wreck(Vector2.ZERO)
	assert_almost_eq(LineOfSight.blocker_radius(wreck), 25.0, 0.01)
	var rock: Node2D = ASTEROID_SCENE.instantiate()
	rock.scale = Vector2(2, 2)
	_world.add_child(rock)
	var shape := rock.get_node("CollisionShape2D") as CollisionShape2D
	assert_almost_eq(LineOfSight.blocker_radius(rock), (shape.shape as CircleShape2D).radius * shape.global_scale.x, 0.01)
	var bare := StaticBody2D.new()
	_world.add_child(bare)
	assert_eq(LineOfSight.blocker_radius(bare), 40.0)
