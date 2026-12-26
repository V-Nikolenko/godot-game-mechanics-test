## INTENT tests for `EnemyMover` (`global/enemy_ai/enemy_mover.gd`) — new code, so these assert
## the contract in docs/plans/cmug33ldn00d3m52wfe1j6fct/3-plan.md, not today's behaviour.
##
## Harness: a plain `CharacterBody2D` actor (floating motion mode) in the tree, with the mover as
## its child; `mover.step(dt)` is called directly, never through engine frames, so every case is
## exact. `dt = 1/64` wherever a duration is summed over steps — 1/64 is exact in binary floating
## point, so an accumulated clock lands on its boundary exactly (1/60 does not: the plan review's
## R3 / the epic review's N7).
extends GutTest

const FIXTURE_ENEMY: PackedScene = preload("res://tests/helpers/fixture_enemy.tscn")

const DT := 1.0 / 60.0
const DT_EXACT := 1.0 / 64.0
const EPS := 0.0001


func _script(source: String) -> GDScript:
	var s := GDScript.new()
	s.source_code = source
	s.reload()
	return s


## A plain actor + mover. `configure` runs on the mover before it enters the tree.
func _rig(configure: Callable = Callable()) -> EnemyMover:
	var actor := CharacterBody2D.new()
	actor.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var mover := EnemyMover.new()
	if configure.is_valid():
		configure.call(mover)
	actor.add_child(mover)
	add_child_autofree(actor)
	return mover


# ── Pass-through and limits ────────────────────────────────────────────────────

func test_unconfigured_mover_is_a_pass_through_and_moves_the_actor() -> void:
	var mover := _rig()
	var start := mover.actor.global_position
	mover.request_velocity(Vector2(120, -30))
	mover.step(DT)
	assert_eq(mover.actor.velocity, Vector2(120, -30))
	assert_ne(mover.actor.global_position, start, "step() must call move_and_slide()")


func test_acceleration_caps_the_velocity_change_per_step() -> void:
	var mover := _rig(func(m: EnemyMover) -> void: m.acceleration = 600.0)
	mover.request_velocity(Vector2(300, 0))
	mover.step(DT)
	assert_almost_eq(mover.actor.velocity.x, 10.0, EPS)
	for _i in 29:
		mover.request_velocity(Vector2(300, 0))
		mover.step(DT)
	assert_almost_eq(mover.actor.velocity.x, 300.0, EPS, "reaches the target after 30 steps, no overshoot")
	mover.request_velocity(Vector2(300, 0))
	mover.step(DT)
	assert_almost_eq(mover.actor.velocity.x, 300.0, EPS)


func test_braking_caps_a_slow_down_separately_from_acceleration() -> void:
	var mover := _rig(func(m: EnemyMover) -> void:
		m.acceleration = 600.0
		m.braking = 1200.0)
	mover.actor.velocity = Vector2(300, 0)
	mover.request_velocity(Vector2.ZERO)
	mover.step(DT)
	assert_almost_eq(mover.actor.velocity.x, 280.0, EPS, "slow-down uses braking (1200/60 = 20)")


## Boundary: braking = 0 means "same as acceleration".
func test_zero_braking_falls_back_to_acceleration() -> void:
	var mover := _rig(func(m: EnemyMover) -> void: m.acceleration = 600.0)
	mover.actor.velocity = Vector2(300, 0)
	mover.request_velocity(Vector2.ZERO)
	mover.step(DT)
	assert_almost_eq(mover.actor.velocity.x, 290.0, EPS)


func test_zero_acceleration_is_instant() -> void:
	var mover := _rig()
	mover.actor.velocity = Vector2(-500, 0)
	mover.request_velocity(Vector2(400, 100))
	mover.step(DT)
	assert_eq(mover.actor.velocity, Vector2(400, 100))


func test_max_speed_truncates_the_request() -> void:
	var mover := _rig(func(m: EnemyMover) -> void: m.max_speed = 100.0)
	mover.request_velocity(Vector2(300, 0))
	mover.step(DT)
	assert_almost_eq(mover.actor.velocity.length(), 100.0, EPS)


func test_nudge_sums_with_the_primary_and_a_second_request_replaces_the_first() -> void:
	var mover := _rig()
	mover.request_velocity(Vector2(999, 999))
	mover.request_velocity(Vector2(100, 0))
	mover.add_nudge(Vector2(0, 20))
	mover.add_nudge(Vector2(0, 5))
	mover.step(DT)
	assert_eq(mover.actor.velocity, Vector2(100, 25))


func test_requests_clear_after_each_step() -> void:
	var mover := _rig()
	mover.request_velocity(Vector2(100, 0))
	mover.add_nudge(Vector2(0, 50))
	mover.step(DT)
	mover.step(DT)
	assert_eq(mover.actor.velocity, Vector2.ZERO, "no request next step → instant stop (no accel limit)")


func test_requests_clear_after_each_step_and_decay_at_braking() -> void:
	var mover := _rig(func(m: EnemyMover) -> void: m.braking = 600.0)
	mover.actor.velocity = Vector2(100, 0)
	mover.step(DT)
	assert_almost_eq(mover.actor.velocity.x, 90.0, EPS)


# ── Constraint ─────────────────────────────────────────────────────────────────

const DOUBLING_CONSTRAINT_SRC := """extends MovementConstraint
func filter(_position: Vector2, desired: Vector2) -> Vector2:
	return desired * 2.0
"""

const PROVIDER_SRC := """extends Node
var constraint_script: GDScript
var made: Array = []
func enemy_movement_constraint():
	var c = constraint_script.new()
	made.append(c)
	return c
"""


func _spawn_provider() -> Node:
	var provider: Node = _script(PROVIDER_SRC).new()
	provider.constraint_script = _script(DOUBLING_CONSTRAINT_SRC)
	provider.add_to_group(EnemyWorld.ARENA_GROUP)
	add_child_autofree(provider)
	return provider


func test_injected_constraint_filters_the_velocity() -> void:
	var doubling: MovementConstraint = _script(DOUBLING_CONSTRAINT_SRC).new()
	var mover := _rig(func(m: EnemyMover) -> void: m.constraint = doubling)
	mover.request_velocity(Vector2(50, 10))
	mover.step(DT)
	assert_eq(mover.actor.velocity, Vector2(100, 20))


func test_auto_without_a_provider_resolves_no_constraint() -> void:
	var mover := _rig()
	assert_null(mover.constraint, "Open Space: no provider, no constraint")


func test_auto_resolves_the_providers_constraint() -> void:
	var provider := _spawn_provider()
	var mover := _rig()
	assert_eq(provider.made.size(), 1)
	assert_same(mover.constraint, provider.made[0])


func test_constraint_mode_none_never_resolves_one_even_with_a_provider() -> void:
	var provider := _spawn_provider()
	var mover := _rig(func(m: EnemyMover) -> void: m.constraint_mode = EnemyMover.ConstraintMode.NONE)
	assert_null(mover.constraint)
	assert_eq(provider.made.size(), 0, "NONE must not even ask the provider")


func test_injected_constraint_wins_over_auto() -> void:
	var provider := _spawn_provider()
	var injected := MovementConstraint.new()
	var mover := _rig(func(m: EnemyMover) -> void: m.constraint = injected)
	assert_same(mover.constraint, injected)
	assert_eq(provider.made.size(), 0)


# ── release_constraint() — the Assault DISENGAGE exit ───────────────────────────

func test_release_constraint_drops_it_and_a_later_outward_velocity_passes_unfiltered() -> void:
	var doubling: MovementConstraint = _script(DOUBLING_CONSTRAINT_SRC).new()
	var mover := _rig(func(m: EnemyMover) -> void: m.constraint = doubling)
	mover.release_constraint()
	assert_null(mover.constraint, "released: no constraint left to filter")
	mover.request_velocity(Vector2(50, 10))
	mover.step(DT)
	assert_eq(mover.actor.velocity, Vector2(50, 10), "unfiltered: the doubling constraint no longer runs")


func test_release_constraint_flags_itself_released() -> void:
	var mover := _rig()
	assert_false(mover.constraint_released())
	mover.release_constraint()
	assert_true(mover.constraint_released())


func test_release_constraint_is_idempotent_and_harmless_with_no_constraint() -> void:
	var mover := _rig()
	mover.release_constraint()
	mover.release_constraint()
	assert_null(mover.constraint)
	assert_true(mover.constraint_released())


# ── Facing ─────────────────────────────────────────────────────────────────────

func test_actor_without_sprite_forward_angle_faces_with_pi_over_2() -> void:
	var mover := _rig()
	assert_null(mover.actor.get(&"sprite_forward_angle"), "sanity: a plain body has no such property")
	mover.request_velocity(Vector2.RIGHT * 100.0)
	mover.step(DT)
	assert_almost_eq(mover.actor.rotation, -PI / 2.0, EPS, "RIGHT.angle() (0) - PI/2")


func test_nose_down_actor_heading_down_has_rotation_zero() -> void:
	var mover := _rig()
	mover.request_velocity(Vector2.DOWN * 100.0)
	mover.step(DT)
	assert_almost_eq(mover.actor.rotation, 0.0, EPS)


func test_sprite_forward_angle_is_read_from_the_actor() -> void:
	var enemy := FIXTURE_ENEMY.instantiate()
	enemy.sprite_forward_angle = -PI / 2.0  # nose-up art
	var brain := enemy.get_node("Brain")
	enemy.remove_child(brain)  # this case drives the mover by hand
	brain.free()
	add_child_autofree(enemy)
	var mover: EnemyMover = enemy.get_node("EnemyMover")
	mover.request_velocity(Vector2.UP * 100.0)
	mover.step(DT)
	assert_almost_eq(enemy.rotation, 0.0, EPS, "UP.angle() (-PI/2) - (-PI/2)")


func test_face_toward_beats_the_velocity_heading() -> void:
	var mover := _rig()
	mover.request_velocity(Vector2.RIGHT * 100.0)
	mover.face_toward(mover.actor.global_position + Vector2.RIGHT * 100.0 + Vector2(0, 500))
	mover.step(DT)
	# After move_and_slide the actor sits ~(1.67, 0) further right; the point is recomputed from the
	# post-move position, so compute the expectation the same way.
	var heading: Vector2 = (Vector2.RIGHT * 100.0 + Vector2(0, 500)) - (mover.actor.global_position)
	assert_almost_eq(mover.actor.rotation, heading.angle() - PI / 2.0, EPS)


## Boundary: no velocity and no face request → rotation untouched (atan2 of zero is not a heading).
func test_zero_heading_leaves_rotation_unchanged() -> void:
	var mover := _rig()
	mover.actor.rotation = 1.234
	mover.step(DT)
	assert_almost_eq(mover.actor.rotation, 1.234, EPS)


func test_turn_lerp_eases_toward_the_target() -> void:
	var mover := _rig(func(m: EnemyMover) -> void: m.turn_lerp = 7.0)
	mover.request_velocity(Vector2.LEFT * 100.0)  # target = PI - PI/2 = PI/2
	mover.step(DT)
	assert_almost_eq(mover.actor.rotation, lerp_angle(0.0, PI / 2.0, DT * 7.0), EPS)


func test_max_turn_rate_caps_the_rotation_change_per_step() -> void:
	var mover := _rig(func(m: EnemyMover) -> void: m.max_turn_rate = PI)
	mover.request_velocity(Vector2.LEFT * 100.0)  # target PI/2, far more than PI/60 away
	mover.step(DT)
	assert_almost_eq(mover.actor.rotation, PI / 60.0, EPS)


func test_max_turn_rate_takes_the_short_way_round() -> void:
	var mover := _rig(func(m: EnemyMover) -> void: m.max_turn_rate = PI)
	mover.actor.rotation = 3.0
	mover.request_velocity(Vector2.from_angle(-3.0 + PI / 2.0) * 100.0)  # target -3.0: 0.28 rad the short way
	mover.step(DT)
	assert_almost_eq(mover.actor.rotation, 3.0 + PI / 60.0, EPS)


## Boundary: max_turn_rate = 0 is uncapped (snaps with turn_lerp 0).
func test_zero_max_turn_rate_is_uncapped() -> void:
	var mover := _rig()
	mover.request_velocity(Vector2.LEFT * 100.0)
	mover.step(DT)
	assert_almost_eq(mover.actor.rotation, PI / 2.0, EPS)


# ── Boost and halt ─────────────────────────────────────────────────────────────

func test_boost_overrides_for_its_duration_then_ends() -> void:
	var mover := _rig(func(m: EnemyMover) -> void:
		m.max_speed = 100.0
		m.acceleration = 10.0)
	mover.boost(Vector2.RIGHT * 3.0, 480.0, 0.125)
	for i in 8:
		assert_true(mover.is_boosting(), "boosting on step %d" % (i + 1))
		mover.request_velocity(Vector2(0, 50))
		mover.add_nudge(Vector2(0, 50))
		mover.step(DT_EXACT)
		assert_eq(mover.actor.velocity, Vector2(480, 0), "step %d ignores request, nudge, max_speed, accel" % (i + 1))
	assert_false(mover.is_boosting(), "0.125 s = exactly 8 steps of 1/64")
	mover.request_velocity(Vector2(0, 50))
	mover.step(DT_EXACT)
	assert_ne(mover.actor.velocity, Vector2(480, 0), "step 9 is back under the request and limits")


func test_halt_zeroes_velocity_and_cancels_a_boost() -> void:
	var mover := _rig()
	mover.boost(Vector2.RIGHT, 480.0, 1.0)
	mover.step(DT)
	mover.halt()
	assert_eq(mover.actor.velocity, Vector2.ZERO)
	assert_false(mover.is_boosting())
	mover.step(DT)
	assert_eq(mover.actor.velocity, Vector2.ZERO)


# ── Steering wrappers (review R2): each is Steering.<same> at the actor ────────

func _wrapper_rig() -> EnemyMover:
	var mover := _rig()
	mover.actor.global_position = Vector2(100, 200)
	return mover


func test_seek_wrapper() -> void:
	var mover := _wrapper_rig()
	var expected := Steering.seek(Vector2(100, 200), Vector2(400, 0), 150.0)
	mover.seek(Vector2(400, 0), 150.0)
	mover.step(DT)
	assert_eq(mover.actor.velocity, expected)


func test_arrive_wrapper() -> void:
	var mover := _wrapper_rig()
	var expected := Steering.arrive(Vector2(100, 200), Vector2.ZERO, Vector2(400, 0), 150.0, 0.0)
	mover.arrive(Vector2(400, 0), 150.0)
	mover.step(DT)
	assert_eq(mover.actor.velocity, expected)


## The slowing radius must use the rate the mover actually slows at: braking, not acceleration.
## With limits on, the step also applies its own rate limit, so the expectation is that limit
## applied to Steering.arrive(..., braking). The numbers are chosen so the limit cannot mask a wrong
## rate: v0 = 300 gives a slowing radius of 7.5 px at braking 6000 (target 50 px away is outside it →
## full speed, velocity stays 300) but 75 px at acceleration 600 (inside → desired 200 → brakes to 200).
func test_arrive_wrapper_uses_braking_as_the_slowing_rate() -> void:
	var mover := _rig(func(m: EnemyMover) -> void:
		m.acceleration = 600.0
		m.braking = 6000.0)
	var pos := Vector2(100, 200)
	var target := Vector2(150, 200)
	var v0 := Vector2(300, 0)
	mover.actor.global_position = pos
	mover.actor.velocity = v0
	var desired_braking := Steering.arrive(pos, v0, target, 300.0, 6000.0)
	var desired_accel := Steering.arrive(pos, v0, target, 300.0, 600.0)
	assert_ne(desired_braking, desired_accel, "sanity: the two slowing rates must disagree here")
	var rate := 6000.0 if desired_braking.length() < v0.length() else 600.0
	var expected := v0.move_toward(desired_braking, rate * DT)
	mover.arrive(target, 300.0)
	mover.step(DT)
	assert_almost_eq(mover.actor.velocity.x, expected.x, EPS)
	assert_almost_eq(mover.actor.velocity.y, expected.y, EPS)
	assert_almost_eq(mover.actor.velocity.x, 300.0, EPS)


func test_orbit_wrapper() -> void:
	var mover := _wrapper_rig()
	var expected := Steering.orbit(Vector2(100, 200), Vector2(300, 300), 130.0, 0.7, 350.0)
	mover.orbit(Vector2(300, 300), 130.0, 0.7, 350.0)
	mover.step(DT)
	assert_eq(mover.actor.velocity, expected)


func test_intercept_wrapper() -> void:
	var mover := _wrapper_rig()
	var target := TargetInfo.new()
	target.has_target = true
	target.position = Vector2(500, 500)
	target.velocity = Vector2(-40, 10)
	var expected := Steering.intercept(Vector2(100, 200), target, 200.0, 0.5)
	mover.intercept(target, 200.0, 0.5)
	mover.step(DT)
	assert_eq(mover.actor.velocity, expected)


func test_retreat_from_wrapper() -> void:
	var mover := _wrapper_rig()
	var expected := Steering.retreat_from(Vector2(100, 200), Vector2(0, 0), 120.0)
	mover.retreat_from(Vector2(0, 0), 120.0)
	mover.step(DT)
	assert_eq(mover.actor.velocity, expected)


func test_evade_wrapper() -> void:
	var mover := _wrapper_rig()
	var expected := Steering.evade(Vector2(100, 200), Vector2(0, 0), Vector2(50, 0), 120.0, 0.4)
	mover.evade(Vector2(0, 0), Vector2(50, 0), 120.0, 0.4)
	mover.step(DT)
	assert_eq(mover.actor.velocity, expected)


func test_break_contact_wrapper() -> void:
	var mover := _wrapper_rig()
	var expected := Steering.break_contact(Vector2(100, 200), Vector2(0, 0), Vector2(50, 0), -1.0, 120.0)
	mover.break_contact(Vector2(0, 0), Vector2(50, 0), -1.0, 120.0)
	mover.step(DT)
	assert_eq(mover.actor.velocity, expected)


func test_strafe_wrapper() -> void:
	var mover := _wrapper_rig()
	var expected := Steering.strafe(Vector2(100, 200), Vector2(100, 0), -1.0, 90.0)
	mover.strafe(Vector2(100, 0), -1.0, 90.0)
	mover.step(DT)
	assert_eq(mover.actor.velocity, expected)


func test_hold_position_wrapper() -> void:
	var mover := _wrapper_rig()
	var expected := Steering.hold_position(Vector2(100, 200), Vector2.ZERO, Vector2(300, 200), 10.0, 150.0, 0.0)
	mover.hold_position(Vector2(300, 200), 10.0, 150.0)
	mover.step(DT)
	assert_eq(mover.actor.velocity, expected)


func test_drift_wrapper() -> void:
	var mover := _wrapper_rig()
	var expected := Steering.drift(Vector2(3, 4), 50.0)
	mover.drift(Vector2(3, 4), 50.0)
	mover.step(DT)
	assert_eq(mover.actor.velocity, expected)


func test_spiral_wrapper() -> void:
	var mover := _wrapper_rig()
	var expected := Steering.spiral(Vector2(100, 200), Vector2(300, 300), 130.0, 0.7, -40.0, 350.0)
	mover.spiral(Vector2(300, 300), 130.0, 0.7, -40.0, 350.0)
	mover.step(DT)
	assert_eq(mover.actor.velocity, expected)


func test_formation_slot_wrapper() -> void:
	var mover := _wrapper_rig()
	var expected := Steering.formation_slot(Vector2(100, 200), Vector2.ZERO, Vector2(300, 300), Vector2(0, 1), Vector2(50, 0), 200.0, 0.0)
	mover.formation_slot(Vector2(300, 300), Vector2(0, 1), Vector2(50, 0), 200.0)
	mover.step(DT)
	assert_eq(mover.actor.velocity, expected)


func test_regroup_wrapper() -> void:
	var mover := _wrapper_rig()
	var expected := Steering.regroup(Vector2(100, 200), Vector2.ZERO, Vector2(300, 300), 2, 4, 90.0, 200.0, 0.0)
	mover.regroup(Vector2(300, 300), 2, 4, 90.0, 200.0)
	mover.step(DT)
	assert_eq(mover.actor.velocity, expected)


func test_lead_target_wrapper() -> void:
	var mover := _wrapper_rig()
	var t := TargetInfo.new()
	t.has_target = true
	t.position = Vector2(500, 200)
	t.velocity = Vector2(0, 100)
	var expected := Steering.lead_target(Vector2(100, 200), t, 200.0, 0.4, 0.8)
	mover.lead_target(t, 200.0, 0.4, 0.8)
	mover.step(DT)
	assert_eq(mover.actor.velocity, expected)


# ── Bad parents ────────────────────────────────────────────────────────────────

## Boundary: a mover under a non-CharacterBody2D warns (never errors — load integrity and GUT's
## error tracker allow none) and stays inert.
func test_non_character_body_parent_only_warns_and_stays_inert() -> void:
	var parent := Node2D.new()
	var mover := EnemyMover.new()
	parent.add_child(mover)
	add_child_autofree(parent)
	assert_null(mover.actor)
	mover.request_velocity(Vector2(100, 0))
	mover.step(DT)
	assert_eq(parent.position, Vector2.ZERO)


func test_bare_mover_outside_the_tree_steps_without_crashing() -> void:
	var mover: EnemyMover = autofree(EnemyMover.new())
	mover.request_velocity(Vector2(1, 1))
	mover.step(DT)
	mover.halt()
	assert_null(mover.actor)


# ── Hazards: drift, slow, own_velocity (docs/plans/cmug23om70001m52wqfwclf3l/3-plan.md §2.2) ──

const WELL_PULL := 520.0
const WELL_CORE := 90.0
const WELL_RADIUS := 420.0


## A fixture gravity well (the real `HazardField` script, no scene) at `at`; freed with the test.
func _well(at: Vector2, props: Dictionary = {}) -> HazardField:
	var f := HazardField.new()
	f.kind = &"gravity_well"
	f.radius = WELL_RADIUS
	f.core_radius = WELL_CORE
	f.pull_force = WELL_PULL
	for key in props:
		f.set(key, props[key])
	add_child_autofree(f)
	f.global_position = at
	return f


## One hand-integrated step: position follows the velocity the mover wrote, exactly.
func _advance(mover: EnemyMover, request: Vector2, dt: float = DT_EXACT) -> void:
	var before := mover.actor.global_position
	mover.request_velocity(request)
	mover.step(dt)
	mover.actor.global_position = before + mover.actor.velocity * dt


func _scripted_request(i: int) -> Vector2:
	return Vector2(200.0 * cos(i * 0.1), 150.0 * sin(i * 0.13))


func _configure_kind(m: EnemyMover, kind: String) -> void:
	if kind == "accel" or kind == "avoid":
		m.acceleration = 600.0
		m.braking = 900.0
		m.max_speed = 250.0
	elif kind == "assault" or kind == "avoid_assault":
		m.constraint = AssaultCorridorConstraint.new()
		m.max_speed = 400.0
	if kind.begins_with("avoid"):
		_avoider(m)


## `kind`'s mover run for 120 ticks from (640, 360); returns every tick's velocity, rotation and
## position as bytes (`var_to_bytes` tells -0.0 from +0.0, `==` does not).
func _record(kind: String, request: Variant = null) -> PackedByteArray:
	var mover := _rig(func(m: EnemyMover) -> void: _configure_kind(m, kind))
	mover.actor.global_position = Vector2(640.0, 360.0)
	if kind == "boost":
		mover.boost(request if request is Vector2 else Vector2(1.0, 0.3), 400.0, 100.0)
	var log: Array = []
	for i in 120:
		var req: Vector2 = request if request is Vector2 else _scripted_request(i)
		if kind.ends_with("assault"):
			req = Vector2(400.0, 120.0) if request == null else req
		_advance(mover, req)
		log.append([mover.actor.velocity, mover.actor.rotation, mover.actor.global_position])
	return var_to_bytes(log)


func test_no_hazard_is_bit_identical_with_a_far_well_for_every_mover_kind() -> void:
	for kind in ["instant", "accel", "boost", "assault"]:
		assert_eq(Hazards.count(), 0, "sanity: the registry is empty for the recorded run")
		var recorded := _record(kind)
		var well := _well(Vector2(640.0, 360.0 - 2000.0))
		var with_well := _record(kind)
		well.free()
		assert_eq(with_well, recorded, "%s: a well 2000 px away changes nothing, bit for bit" % kind)


## The -0.0 case. A plain request already loses its -0.0 to `_primary + _nudge`; a boost keeps it
## (`dir.normalized() * speed` of -Vector2(200, 0) is (-speed, -0.0)), and adding a zero drift would
## make it +0.0 and flip the facing by 2π. (`move_and_slide()` rewrites `actor.velocity` to +0.0 either
## way, so the rotation, which is computed from the mover's own `v`, is what discriminates.)
func test_negative_zero_request_is_untouched_with_no_hazard_and_with_a_far_well() -> void:
	var want := -Vector2(200.0, 0.0)
	for kind in ["instant", "accel", "boost", "assault"]:
		var recorded := _record(kind, want)
		var well := _well(Vector2(640.0, 360.0 - 2000.0))
		var with_well := _record(kind, want)
		well.free()
		assert_eq(with_well, recorded, "%s: -0.0 survives a far well" % kind)

	var mover := _rig()
	mover.boost(want, 300.0, 100.0)
	_advance(mover, Vector2.ZERO)
	assert_almost_eq(mover.actor.rotation, -1.5 * PI, 0.00001, "the facing is angle() of (-300, -0.0): -π, not +π")
	var well2 := _well(Vector2(0.0, -2000.0))
	var mover2 := _rig()
	mover2.boost(want, 300.0, 100.0)
	_advance(mover2, Vector2.ZERO)
	assert_almost_eq(mover2.actor.rotation, -1.5 * PI, 0.00001)
	well2.free()


func test_a_well_drags_an_idle_mover_inward() -> void:
	_well(Vector2.ZERO)
	var mover := _rig()
	mover.actor.global_position = Vector2(200.0, 0.0)
	for _i in 30:
		_advance(mover, Vector2.ZERO)
	assert_lt(mover.actor.velocity.x, -50.0, "pulled toward the centre (-x)")
	assert_almost_eq(mover.actor.velocity.y, 0.0, 0.001)
	assert_lt(mover.actor.global_position.x, 200.0)


## Terminal drift is linear in (1 - resistance); over the first quarter second the position has barely
## moved, so the field is effectively constant.
func test_resistance_one_half_drifts_about_half_as_fast() -> void:
	_well(Vector2.ZERO)
	var speeds: Array[float] = []
	for res in [0.0, 0.5]:
		var mover := _rig(func(m: EnemyMover) -> void: m.hazard_resistance = res)
		mover.actor.global_position = Vector2(300.0, 0.0)
		for _i in 16:
			_advance(mover, Vector2.ZERO)
		speeds.append(mover.actor.velocity.length())
	assert_gt(speeds[0], 20.0, "sanity: the unresisting mover is pulled")
	assert_almost_eq(speeds[1] / speeds[0], 0.5, 0.05)


func test_full_resistance_feels_no_pull() -> void:
	_well(Vector2.ZERO)
	var mover := _rig(func(m: EnemyMover) -> void: m.hazard_resistance = 1.0)
	mover.actor.global_position = Vector2(200.0, 0.0)
	for _i in 30:
		_advance(mover, Vector2.ZERO)
	assert_eq(mover.actor.velocity, Vector2.ZERO)


func test_drift_persists_through_a_boost() -> void:
	_well(Vector2.ZERO)
	var mover := _rig()
	mover.actor.global_position = Vector2(200.0, 0.0)
	mover.boost(Vector2.RIGHT, 300.0, 100.0)
	_advance(mover, Vector2.ZERO)
	assert_lt(mover.actor.velocity.x, 300.0 - 1.0, "the boost is dragged by the well")
	assert_gt(mover.actor.velocity.x, 0.0, "but it is still a boost")
	assert_almost_eq(mover.actor.velocity.y, 0.0, 0.001)


func test_halt_clears_the_drift() -> void:
	var well := _well(Vector2.ZERO)
	var mover := _rig()
	mover.actor.global_position = Vector2(200.0, 0.0)
	for _i in 20:
		_advance(mover, Vector2.ZERO)
	assert_ne(mover.own_velocity(), mover.actor.velocity, "sanity: a drift is in play")
	mover.halt()
	assert_eq(mover.actor.velocity, Vector2.ZERO)
	assert_eq(mover.own_velocity(), Vector2.ZERO)
	well.free()
	_advance(mover, Vector2(100.0, 0.0))
	assert_eq(mover.actor.velocity, Vector2(100.0, 0.0), "no leftover drift is added once the hazard is gone")


func test_own_velocity_equals_actor_velocity_with_no_drift() -> void:
	var mover := _rig()
	_advance(mover, Vector2(80.0, -30.0))
	assert_eq(var_to_bytes(mover.own_velocity()), var_to_bytes(mover.actor.velocity))
	var bare: EnemyMover = autofree(EnemyMover.new())
	assert_eq(bare.own_velocity(), Vector2.ZERO, "inert mover: zero, no crash")


func test_own_velocity_excludes_the_drift() -> void:
	_well(Vector2.ZERO)
	var mover := _rig()
	mover.actor.global_position = Vector2(200.0, 0.0)
	for _i in 20:
		_advance(mover, Vector2(0.0, 50.0))
	assert_ne(mover.actor.velocity.x, 0.0, "sanity: the actor is being dragged")
	assert_almost_eq(mover.own_velocity().x, 0.0, 0.001)
	assert_almost_eq(mover.own_velocity().y, 50.0, 0.001)


## `arrive()` reads the ship's own velocity, so a drifting ship still brakes onto its point.
func test_steering_wrappers_read_own_velocity() -> void:
	_well(Vector2.ZERO)
	var mover := _rig(func(m: EnemyMover) -> void: m.acceleration = 600.0)
	mover.actor.global_position = Vector2(200.0, 0.0)
	for _i in 20:
		_advance(mover, Vector2.ZERO)
	assert_ne(mover._vel(), mover.actor.velocity)
	assert_eq(mover._vel(), mover.own_velocity())


func test_a_slow_field_scales_top_speed_by_the_unresisted_share() -> void:
	var field := HazardField.new()
	field.kind = &"gravity_field"
	field.radius = 500.0
	field.movement_penalty = 0.4
	add_child_autofree(field)
	for res in [0.0, 0.5]:
		var factor: float = 1.0 - 0.4 * (1.0 - res)
		var plain := _rig(func(m: EnemyMover) -> void: m.hazard_resistance = res)
		_advance(plain, Vector2(200.0, 0.0))
		assert_almost_eq(plain.actor.velocity.x, 200.0 * factor, 0.001, "resistance %s: request scaled" % res)
		var boosted := _rig(func(m: EnemyMover) -> void: m.hazard_resistance = res)
		boosted.boost(Vector2.RIGHT, 400.0, 10.0)
		_advance(boosted, Vector2.ZERO)
		assert_almost_eq(boosted.actor.velocity.x, 400.0 * factor, 0.001, "resistance %s: boost scaled" % res)
		assert_eq(boosted.max_speed, 0.0, "max_speed itself is never written")


func test_a_corridor_bounds_a_pulled_mover_because_the_filter_runs_last() -> void:
	var constraint := AssaultCorridorConstraint.new()
	var rect := constraint.inner_rect()
	_well(Vector2(rect.end.x + 300.0, rect.get_center().y))
	var mover := _rig(func(m: EnemyMover) -> void: m.constraint = constraint)
	mover.actor.global_position = Vector2(rect.end.x - 10.0, rect.get_center().y)
	var worst := 0.0
	for _i in 640:
		_advance(mover, Vector2.ZERO)
		worst = maxf(worst, mover.actor.global_position.x - rect.end.x)
	assert_gt(worst, 0.0, "sanity: the well did pull it out of the visible rect")
	assert_lt(worst, constraint.hard_band, "but never past the corridor's hard band")


func test_a_mover_with_no_actor_ignores_hazards() -> void:
	_well(Vector2.ZERO)
	var mover: EnemyMover = autofree(EnemyMover.new())
	mover.request_velocity(Vector2(1.0, 1.0))
	mover.step(DT)
	assert_eq(mover.own_velocity(), Vector2.ZERO)


# ── Avoidance: the context-steering stage (docs/plans/cmug23om70001m52wqfwclf3l/3-plan.md §2.4) ──

## A duck-typed wreck (the real `Wreck` is a later task): blocks line of sight and can be claimed.
const FIXTURE_WRECK: GDScript = preload("res://tests/helpers/fixture_wreck.gd")


## A pull-free, slow-free obstacle: the real `HazardField` with only `avoid_weight` (1.0), so a row isolates
## the avoidance stage from the drift.
func _obstacle(at: Vector2, radius: float) -> HazardField:
	return _well(at, {"radius": radius, "core_radius": 10.0, "pull_force": 0.0})


func _wreck(at: Vector2, radius: float) -> Node2D:
	var w: Node2D = FIXTURE_WRECK.new()
	w.info.radius = radius
	add_child_autofree(w)
	w.global_position = at
	return w


func _avoider(m: EnemyMover) -> void:
	m.hazard_avoidance = 1.0
	m.hazard_margin = 60.0


## The pass-through rule for an AVOIDING mover: a well 2000 px away is registered (so the stage runs and
## queries the registry) but out of reach, and every tick is bit-identical to the empty-registry run.
func test_an_avoiding_mover_is_bit_identical_with_no_hazard_in_reach() -> void:
	for kind in ["avoid", "avoid_assault"]:
		var recorded := _record(kind)
		var well := _well(Vector2(640.0, 360.0 - 2000.0))
		var with_well := _record(kind)
		well.free()
		assert_eq(with_well, recorded, "%s: a well out of reach changes nothing, bit for bit" % kind)


func test_an_unconfigured_mover_never_avoids() -> void:
	_obstacle(Vector2(150.0, 0.0), 100.0)
	var mover := _rig()
	assert_eq(mover.hazard_avoidance, 0.0, "sanity: the default")
	_advance(mover, Vector2(300.0, 0.0))
	assert_eq(mover.actor.velocity, Vector2(300.0, 0.0), "straight at it: the request passes untouched")


## Committed runs ignore hazards (R6.8): a boost is never steered, so it can be baited.
func test_boosting_flies_straight_through_and_the_same_request_unboosted_bends_round() -> void:
	var centre := Vector2(300.0, 0.0)
	_obstacle(centre, 100.0)
	var boosted := _rig(_avoider)
	boosted.boost(Vector2.RIGHT, 300.0, 100.0)
	var plain := _rig(_avoider)
	var boost_min := INF
	var plain_min := INF
	var boost_straight := true
	for _i in 100:  # 1.56 s at 300 px/s: 470 px, through the obstacle's centre
		_advance(boosted, Vector2.ZERO)
		_advance(plain, Vector2(300.0, 0.0))
		boost_straight = boost_straight and boosted.actor.velocity == Vector2(300.0, 0.0)
		boost_min = minf(boost_min, boosted.actor.global_position.distance_to(centre))
		plain_min = minf(plain_min, plain.actor.global_position.distance_to(centre))
	assert_true(boost_straight, "the boost is never steered")
	assert_lt(boost_min, 5.0, "it flies through the centre")
	assert_gt(plain_min, 100.0, "the same heading unboosted goes round, never inside the radius")


## The ship's own cover is its destination: a line-of-sight blocker claimed by the mover's actor is dropped.
## Anything else is still avoided — the same wreck unclaimed or claimed by another node, and a well, which is
## never dropped even when the actor holds its claim (the Ram's ticket).
func test_a_los_blocker_claimed_by_the_actor_is_dropped_and_nothing_else_is() -> void:
	var request := Vector2(300.0, 0.0)
	var wreck := _wreck(Vector2(150.0, 0.0), 60.0)
	var other: Node = autofree(Node.new())

	var unclaimed := _rig(_avoider)
	_advance(unclaimed, request)
	assert_ne(unclaimed.actor.velocity, request, "unclaimed: avoided")

	var own := _rig(_avoider)
	assert_true(wreck.info.try_claim(own.actor))
	_advance(own, request)
	assert_eq(own.actor.velocity, request, "claimed by its own actor: ignored, straight on")
	wreck.info.release(own.actor)

	var others := _rig(_avoider)
	assert_true(wreck.info.try_claim(other))
	_advance(others, request)
	assert_ne(others.actor.velocity, request, "claimed by another node: avoided")
	wreck.info.release(other)
	wreck.free()

	var well := _obstacle(Vector2(150.0, 0.0), 60.0)
	var holder := _rig(_avoider)
	assert_true(well.try_claim(holder.actor))
	_advance(holder, request)
	assert_ne(holder.actor.velocity, request, "a well is never dropped, claimed or not")


## Phase 19 t8 (the Dreadnought): with `avoid_by_heading` the brain bends its own heading through `steer_clear()`; `step()` neither bends the request
## nor forgets the side chosen (a boost does).
func test_avoid_by_heading_leaves_the_request_and_keeps_the_side_until_a_boost() -> void:
	var request := Vector2(120.0, 0.0)
	var obstacle := _obstacle(Vector2(300.0, 0.0), 100.0)
	var mover := _rig(func(m: EnemyMover) -> void:
		_avoider(m)
		m.avoid_by_heading = true)
	assert_eq(mover.steer_clear(request, Steering.CONTEXT_LOOKAHEAD), request, "control: out of the ordinary lookahead's reach")
	var out := mover.steer_clear(request, 4.0)
	assert_ne(out, request, "a long lookahead bends it")
	_advance(mover, request)
	assert_eq(mover.actor.velocity, request, "step() does not bend it")
	assert_eq(mover._avoid_prev, out.normalized(), "and keeps the side chosen")
	mover.boost(Vector2.RIGHT, 100.0, DT_EXACT)
	_advance(mover, request)
	assert_eq(mover._avoid_prev, Vector2.ZERO, "a boost clears it")
	mover.steer_clear(request, 4.0)
	obstacle.free()
	assert_eq(mover.steer_clear(request, 4.0), request, "no hazard: the request itself")
	assert_eq(mover._avoid_prev, Vector2.ZERO, "and no memory")


## A registered laser wall (Phase 8 §2.6), duck-typed: an `EnemyBeam`'s own registration is the endpoint-beam task's.
class FixtureWall extends Node2D:
	var info := HazardInfo.new()

	func hazard_info() -> HazardInfo:
		info.position = global_position
		return info

	func _enter_tree() -> void:
		Hazards.register(self)

	func _exit_tree() -> void:
		Hazards.unregister(self)


## A 1000 px twin-beam footprint (radius 38, weight 0.5) across the path 150 px ahead, from (150, -880) to (150, 120):
## its midpoint is 409 px off the origin, beyond a circle's reach, so only its closest point puts it in `around()`.
func _laser_wall(exempt: StringName) -> FixtureWall:
	var wall := FixtureWall.new()
	wall.info.kind = &"laser_wall"
	wall.info.radius = 38.0
	wall.info.avoid_weight = 0.5
	wall.info.segment_half = Vector2(0.0, 500.0)
	wall.info.exempt_group = exempt
	add_child_autofree(wall)
	wall.global_position = Vector2(150.0, -380.0)
	return wall


## Phase 8 §2.6: a wall's own pair never avoids it. An actor in its `exempt_group` gets the request back bit for bit; an
## actor in another group, or in none, is steered round it (found through the closest point).
func test_an_actor_in_the_exempt_group_ignores_the_wall_and_every_other_actor_avoids_it() -> void:
	var wall := _laser_wall(&"pair_a")
	var request := Vector2(300.0, 0.0)
	assert_gt(wall.global_position.length(), wall.info.radius + 60.0 + request.length() * Steering.CONTEXT_LOOKAHEAD,
			"sanity: the midpoint is beyond the avoidance stage's reach")

	var own := _rig(_avoider)
	own.actor.add_to_group(&"pair_a")
	_advance(own, request)
	assert_eq(var_to_bytes(own.actor.velocity), var_to_bytes(request), "its own pair's wall: not avoided, bit for bit")

	var other := _rig(_avoider)
	other.actor.add_to_group(&"pair_b")
	_advance(other, request)
	assert_ne(other.actor.velocity, request, "another pair's wall: avoided")

	var loner := _rig(_avoider)
	_advance(loner, request)
	assert_ne(loner.actor.velocity, request, "in no group: avoided")


## The exempt drop takes that wall and nothing else (the own-claim row's "and nothing else is"): with its pair's wall and
## a circle obstacle both in the way, the exempt actor is steered exactly as by the circle alone, while an actor outside
## the pair is steered by both (the control that makes the bit-identity able to fail).
func test_the_exempt_drop_drops_only_the_exempt_wall() -> void:
	var request := Vector2(300.0, 0.0)
	var wall := _laser_wall(&"pair_a")
	_obstacle(Vector2(120.0, 40.0), 50.0)
	var own := _rig(_avoider)
	own.actor.add_to_group(&"pair_a")
	_advance(own, request)
	var outsider := _rig(_avoider)
	_advance(outsider, request)
	wall.free()
	var circle_only := _rig(_avoider)
	circle_only.actor.add_to_group(&"pair_a")
	_advance(circle_only, request)
	assert_ne(circle_only.actor.velocity, request, "sanity: the circle alone steers")
	assert_eq(var_to_bytes(own.actor.velocity), var_to_bytes(circle_only.actor.velocity),
			"its pair's wall dropped, the circle kept: exactly as by the circle alone")
	assert_ne(outsider.actor.velocity, circle_only.actor.velocity, "control: outside the pair the wall still counts")


## The corridor runs after the stage: one step of a constrained mover equals a fresh (entered) corridor's
## `filter()` of the same mover's unconstrained velocity.
func test_the_corridor_filters_after_the_stage() -> void:
	var probe := AssaultCorridorConstraint.new()
	var rect := probe.inner_rect()
	var inside := rect.get_center()
	var at := Vector2(rect.end.x + 40.0, rect.get_center().y)  # in the soft band
	_obstacle(at + Vector2(-150.0, 0.0), 100.0)
	var request := Vector2(-300.0, 0.0)  # straight at the obstacle, back into the corridor

	var free_mover := _rig(_avoider)
	free_mover.actor.global_position = at
	_advance(free_mover, request)
	var avoided := free_mover.actor.velocity
	assert_ne(avoided, request, "sanity: the stage steered")

	var held := _rig(func(m: EnemyMover) -> void:
		_avoider(m)
		m.constraint = AssaultCorridorConstraint.new())
	held.actor.global_position = inside
	_advance(held, Vector2.ZERO)  # latch `entered`, as a real spawn has by now
	held.actor.global_position = at
	_advance(held, request)
	probe.filter(inside, Vector2.ZERO)
	assert_eq(held.actor.velocity, probe.filter(at, avoided), "filter(stage output), exactly")
	assert_ne(held.actor.velocity, avoided, "sanity: the corridor did change it")


func test_boost_halt_and_an_empty_registry_clear_the_avoidance_memory() -> void:
	var obstacle := _obstacle(Vector2(200.0, 0.0), 100.0)
	var mover := _rig(_avoider)
	_advance(mover, Vector2(300.0, 0.0))
	assert_ne(mover._avoid_prev, Vector2.ZERO, "sanity: the stage remembered a heading")
	mover.boost(Vector2.UP, 300.0, 0.1)
	_advance(mover, Vector2.ZERO)
	assert_eq(mover._avoid_prev, Vector2.ZERO, "a boost step forgets it")
	while mover.is_boosting():
		_advance(mover, Vector2.ZERO)
	_advance(mover, Vector2(300.0, 0.0))
	_advance(mover, Vector2(300.0, 0.0))
	assert_ne(mover._avoid_prev, Vector2.ZERO)
	mover.halt()
	assert_eq(mover._avoid_prev, Vector2.ZERO, "halt() forgets it")
	_advance(mover, Vector2(300.0, 0.0))
	assert_ne(mover._avoid_prev, Vector2.ZERO)
	obstacle.free()
	assert_eq(Hazards.count(), 0, "sanity: the last hazard has left the registry")
	_advance(mover, Vector2(300.0, 0.0))
	assert_eq(mover._avoid_prev, Vector2.ZERO, "the skipped stage forgets it too, so no stale bias comes back")
