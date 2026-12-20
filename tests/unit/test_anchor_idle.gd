## INTENT tests for `AnchorIdle` (`global/enemy_ai/anchor_idle.gd`) — new code, so these assert the
## contract in docs/plans/cmufs7ek60001nm2x6d0bt2et/3-plan.md §2.5, not today's behaviour.
extends GutTest

const State := AnchorIdle.State
const DT := 1.0 / 60.0

const ANCHOR := Vector2(1000.0, 0.0)
const PERCEIVE := 450.0
const LOSE := 700.0
const NOTICE_TIME := 1.0


func _idle() -> AnchorIdle:
	return AnchorIdle.new(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME)


func _target_at(pos: Vector2) -> TargetInfo:
	var t := TargetInfo.new()
	t.has_target = true
	t.position = pos
	return t


func _no_target() -> TargetInfo:
	return TargetInfo.new()


func test_starts_idle() -> void:
	assert_eq(_idle().update(DT, ANCHOR, _no_target()), State.IDLE)


func test_idle_to_noticing_at_perceive_radius() -> void:
	var idle := _idle()
	var target := _target_at(ANCHOR + Vector2(PERCEIVE - 1.0, 0.0))
	assert_eq(idle.update(DT, ANCHOR, target), State.NOTICING)


func test_idle_stays_idle_outside_perceive_radius() -> void:
	var idle := _idle()
	var target := _target_at(ANCHOR + Vector2(PERCEIVE + 50.0, 0.0))
	assert_eq(idle.update(DT, ANCHOR, target), State.IDLE)


func test_noticing_to_combat_after_notice_time() -> void:
	var idle := _idle()
	var target := _target_at(ANCHOR)
	idle.update(DT, ANCHOR, target)  # IDLE -> NOTICING
	var steps := int(NOTICE_TIME / DT)
	for _i in steps - 1:
		assert_eq(idle.update(DT, ANCHOR, target), State.NOTICING, "must not reach COMBAT early")
	assert_eq(idle.update(DT, ANCHOR, target), State.COMBAT)


## Hysteresis: a target whose distance oscillates around 500 px - always above perceive_radius
## (450) but always below lose_radius (700) - must never flip COMBAT back to RETURNING once
## reached, over a full 5 s.
func test_no_flip_while_oscillating_between_perceive_and_lose() -> void:
	var idle := _idle()
	var actor_pos := Vector2.ZERO
	var target_close := _target_at(actor_pos + Vector2(400.0, 0.0))
	idle.update(DT, actor_pos, target_close)  # dip inside perceive_radius -> NOTICING
	var steps := int(NOTICE_TIME / DT) + 1
	var setup_state := State.IDLE
	for _i in steps:
		setup_state = idle.update(DT, actor_pos, target_close)
	assert_eq(setup_state, State.COMBAT, "setup must reach COMBAT before the oscillation starts")

	var elapsed := 0.0
	while elapsed < 5.0:
		var dist := 500.0 + 100.0 * sin(elapsed * 3.0)  # oscillates in [400, 600], never >= 700
		var target := _target_at(actor_pos + Vector2(dist, 0.0))
		var state := idle.update(DT, actor_pos, target)
		assert_eq(state, State.COMBAT, "must not leave COMBAT while within lose_radius")
		elapsed += DT


func test_combat_to_returning_beyond_lose_radius() -> void:
	var idle := _idle()
	var actor_pos := Vector2.ZERO
	idle.force_notice()
	var far := _target_at(actor_pos + Vector2(LOSE + 1.0, 0.0))
	idle.update(0.0, actor_pos, far)  # NOTICING, elapsed 0
	idle.update(NOTICE_TIME, actor_pos, far)  # -> COMBAT
	assert_eq(idle.update(DT, actor_pos, far), State.RETURNING)


func test_returning_to_idle_at_the_anchor() -> void:
	var idle := _idle()
	idle.force_notice()
	idle.update(NOTICE_TIME, ANCHOR, _no_target())  # -> COMBAT
	assert_eq(idle.update(DT, ANCHOR, _no_target()), State.RETURNING, "no target -> leave COMBAT")
	assert_eq(idle.update(DT, ANCHOR, _no_target()), State.IDLE, "already at the anchor")


## RETURNING reaches IDLE on arriving at the idle ring (home_radius), not only when it reaches
## the anchor point itself - a drone returns to its patrol slot on that ring, never to the anchor.
func test_returning_to_idle_at_the_idle_ring() -> void:
	var idle := AnchorIdle.new(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, 170.0)
	idle.force_notice()
	idle.update(NOTICE_TIME, ANCHOR, _no_target())  # -> COMBAT
	assert_eq(idle.update(DT, ANCHOR, _no_target()), State.RETURNING, "no target -> leave COMBAT")
	var ring_pos := ANCHOR + Vector2(150.0, 0.0)  # inside the 170 px idle ring
	assert_eq(idle.update(DT, ring_pos, _no_target()), State.IDLE, "arrived at the idle ring")


## Just outside home_radius, RETURNING stays RETURNING.
func test_returning_stays_returning_outside_the_idle_ring() -> void:
	var idle := AnchorIdle.new(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, 170.0)
	idle.force_notice()
	idle.update(NOTICE_TIME, ANCHOR, _no_target())  # -> COMBAT
	assert_eq(idle.update(DT, ANCHOR, _no_target()), State.RETURNING, "no target -> leave COMBAT")
	var outside_ring := ANCHOR + Vector2(171.0, 0.0)  # just outside the 170 px idle ring
	assert_eq(idle.update(DT, outside_ring, _no_target()), State.RETURNING, "not yet at the idle ring")


func test_returning_to_noticing_inside_perceive_radius() -> void:
	var idle := _idle()
	idle.force_notice()
	idle.update(NOTICE_TIME, ANCHOR, _no_target())  # -> COMBAT
	idle.update(DT, ANCHOR, _no_target())  # -> RETURNING
	var target := _target_at(ANCHOR + Vector2(PERCEIVE - 1.0, 0.0))
	assert_eq(idle.update(DT, ANCHOR, target), State.NOTICING)


func test_perceive_greater_or_equal_lose_is_rejected_and_clamped() -> void:
	var idle := AnchorIdle.new(ANCHOR, 500.0, 500.0, NOTICE_TIME)
	assert_push_error("perceive_radius")
	assert_almost_eq(idle.lose_radius, 625.0, 0.001, "clamps to perceive_radius * 1.25")


func test_force_notice_from_idle() -> void:
	var idle := _idle()
	idle.force_notice()
	assert_eq(idle.update(DT, ANCHOR, _no_target()), State.NOTICING)


func test_force_notice_from_returning() -> void:
	var idle := _idle()
	idle.force_notice()
	idle.update(NOTICE_TIME, ANCHOR, _no_target())  # -> COMBAT
	idle.update(DT, ANCHOR, _no_target())  # -> RETURNING
	idle.force_notice()
	assert_eq(idle.update(DT, ANCHOR, _no_target()), State.NOTICING)


func test_hold_combat_keeps_combat_beyond_lose_radius() -> void:
	var idle := _idle()
	idle.hold_combat = true
	var actor_pos := Vector2.ZERO
	idle.force_notice()
	var far := _target_at(actor_pos + Vector2(LOSE + 1.0, 0.0))
	idle.update(NOTICE_TIME, actor_pos, far)  # -> COMBAT
	assert_eq(idle.update(DT, actor_pos, far), State.COMBAT, "hold_combat overrides lose_radius")


func test_clearing_hold_combat_returns_on_next_update() -> void:
	var idle := _idle()
	idle.hold_combat = true
	var actor_pos := Vector2.ZERO
	idle.force_notice()
	var far := _target_at(actor_pos + Vector2(LOSE + 1.0, 0.0))
	idle.update(NOTICE_TIME, actor_pos, far)  # -> COMBAT
	assert_eq(idle.update(DT, actor_pos, far), State.COMBAT, "still held")
	idle.hold_combat = false
	assert_eq(idle.update(DT, actor_pos, far), State.RETURNING)


# ── Phase 13 t2: the opt-in encounter lifecycle (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.3, §4.2) ──
#
# Every lifecycle row hand-ticks at 1/64 s (exact in binary, so a clock summed over ticks lands on its boundary
# exactly: grace 2.0 s = 128 ticks, search 5.0 s = 320, a re-engage notice 0.5 s = 32).

const LIFE := AnchorIdle.Lifecycle
const DT_EXACT := 1.0 / 64.0
const LEASH := 1800.0
const HOME := 170.0
const GRACE := 2.0
const SEARCH := 5.0
const REENGAGE_FACTOR := 0.5

## An actor and target a squad of drones would see in a fight: the target 40 px away, so it is inside perceive_radius.
const FIGHT_ACTOR := Vector2(1000.0, 0.0)


## The reference model of today's four-state machine (written out here, not read from AnchorIdle), for the
## differential row: a no-tether AnchorIdle must agree with it on every tick.
class ReferenceIdle extends RefCounted:
	var anchor: Vector2
	var perceive: float
	var lose: float
	var notice_time: float
	var home: float
	var hold_combat := false
	var state: int = AnchorIdle.State.IDLE
	var elapsed := 0.0

	func _init(p_anchor: Vector2, p_perceive: float, p_lose: float, p_notice: float, p_home: float) -> void:
		anchor = p_anchor
		perceive = p_perceive
		lose = p_lose
		notice_time = p_notice
		home = p_home

	func force_notice() -> void:
		if state == AnchorIdle.State.IDLE or state == AnchorIdle.State.RETURNING:
			state = AnchorIdle.State.NOTICING
			elapsed = 0.0

	func _near(actor_pos: Vector2, target: TargetInfo, radius: float) -> bool:
		return target.has_target and actor_pos.distance_squared_to(target.position) <= radius * radius

	func update(delta: float, actor_pos: Vector2, target: TargetInfo) -> int:
		match state:
			AnchorIdle.State.IDLE:
				if _near(actor_pos, target, perceive):
					state = AnchorIdle.State.NOTICING
					elapsed = 0.0
			AnchorIdle.State.NOTICING:
				elapsed += delta
				if elapsed >= notice_time:
					state = AnchorIdle.State.COMBAT
			AnchorIdle.State.COMBAT:
				if not hold_combat and not _near(actor_pos, target, lose):
					state = AnchorIdle.State.RETURNING
			AnchorIdle.State.RETURNING:
				if _near(actor_pos, target, perceive):
					state = AnchorIdle.State.NOTICING
					elapsed = 0.0
				elif actor_pos.distance_squared_to(anchor) <= home * home:
					state = AnchorIdle.State.IDLE
		return state


func _tether(overrides: Dictionary = {}) -> EncounterTether:
	var t := EncounterTether.new()
	t.leash_radius = LEASH
	t.track_grace = GRACE
	t.search_seconds = SEARCH
	t.reengage_notice_factor = REENGAGE_FACTOR
	for key in overrides:
		t.set(key, overrides[key])
	return t


func _tethered(overrides: Dictionary = {}) -> AnchorIdle:
	var idle := AnchorIdle.new(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, HOME)
	idle.apply_tether(_tether(overrides))
	return idle


## IDLE -> NOTICING -> COMBAT in two ticks (force_notice, then one tick of a full notice time).
func _to_combat(idle: AnchorIdle, actor_pos: Vector2, target: TargetInfo) -> void:
	idle.force_notice()
	idle.update(NOTICE_TIME, actor_pos, target)
	assert_eq(idle.update(DT_EXACT, actor_pos, target), State.COMBAT, "setup must reach COMBAT")


## A COMBAT member whose target then steps beyond `lose_radius` and stays there until it is SEARCHING.
func _to_searching(idle: AnchorIdle, actor_pos: Vector2, far: TargetInfo) -> void:
	_to_combat(idle, actor_pos, _target_at(actor_pos + Vector2(40.0, 0.0)))
	for _i in int(GRACE / DT_EXACT) + 2:
		idle.update(DT_EXACT, actor_pos, far)
	assert_true(idle.is_searching(), "setup must reach SEARCHING")


func _far_target() -> TargetInfo:
	return _target_at(ANCHOR + Vector2(LOSE + 100.0, 0.0))


## Row 1: differential, bit-identical default.
func test_untethered_idle_agrees_with_the_reference_model_tick_for_tick() -> void:
	for seed_value in [11, 2027, 90210]:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var idle := AnchorIdle.new(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, HOME)
		var model := ReferenceIdle.new(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME, HOME)
		var actor_pos := ANCHOR + Vector2(300.0, 0.0)
		var phase := rng.randf() * TAU
		var has_target := true
		var seen := {}
		for tick in 4000:
			actor_pos += (ANCHOR - actor_pos) * 0.01 + Vector2(rng.randf_range(-10.0, 10.0), rng.randf_range(-10.0, 10.0))
			phase += 0.01 + rng.randf() * 0.01
			var offset := 600.0 + 500.0 * sin(phase)
			var target := _target_at(actor_pos + Vector2.RIGHT.rotated(rng.randf() * TAU) * offset)
			if rng.randf() < 0.004:
				has_target = not has_target
			target.has_target = has_target
			if rng.randf() < 0.01:
				var hold := rng.randf() < 0.5
				idle.hold_combat = hold
				model.hold_combat = hold
			if rng.randf() < 0.01:
				idle.force_notice()
				model.force_notice()
			var got := idle.update(DT, actor_pos, target)
			var want := model.update(DT, actor_pos, target)
			seen[want] = true
			if got != want:
				fail_test("seed %d tick %d: AnchorIdle %d, reference %d" % [seed_value, tick, got, want])
				return
		for s in [State.IDLE, State.NOTICING, State.COMBAT, State.RETURNING]:
			assert_true(seen.has(s), "seed %d never visited state %d, so the differential is vacuous" % [seed_value, s])


## No tether: the lifecycle view is the four-state view, with COMBAT split by distance only.
func test_untethered_lifecycle_view_maps_the_four_states() -> void:
	var idle := _idle()
	assert_eq(idle.lifecycle(), LIFE.IDLE)
	idle.force_notice()
	idle.update(DT, ANCHOR, _no_target())
	assert_eq(idle.lifecycle(), LIFE.NOTICING)
	var near := _target_at(ANCHOR + Vector2(PERCEIVE - 10.0, 0.0))
	idle.update(NOTICE_TIME, ANCHOR, near)
	assert_eq(idle.lifecycle(), LIFE.VISIBLE, "COMBAT with the target inside perceive_radius")
	idle.update(DT, ANCHOR, _target_at(ANCHOR + Vector2(PERCEIVE + 100.0, 0.0)))
	assert_eq(idle.lifecycle(), LIFE.FAR, "COMBAT in the hysteresis band")
	idle.update(DT, ANCHOR, _far_target())
	assert_eq(idle.lifecycle(), LIFE.RETURNING)
	assert_false(idle.is_searching())
	assert_false(idle.is_leashed())
	assert_eq(idle.return_point(), ANCHOR, "no tether: the return point is the anchor itself")


# ── Row 2: track grace ──

func test_far_grace_keeps_combat_then_searches_where_it_last_saw_the_target() -> void:
	var idle := _tethered()
	_to_combat(idle, FIGHT_ACTOR, _target_at(FIGHT_ACTOR + Vector2(40.0, 0.0)))
	assert_eq(idle.lifecycle(), LIFE.VISIBLE)
	var far := _far_target()
	var combat_ticks := 0
	while combat_ticks < 400 and idle.update(DT_EXACT, FIGHT_ACTOR, far) == State.COMBAT:
		combat_ticks += 1
		assert_eq(idle.lifecycle(), LIFE.FAR, "pursuing inside the grace is FAR")
	assert_between(combat_ticks, int(GRACE / DT_EXACT) - 2, int(GRACE / DT_EXACT), "COMBAT for the grace, give or take one tick")
	assert_true(idle.is_searching())
	assert_eq(idle.lifecycle(), LIFE.SEARCHING)
	assert_eq(idle.last_known, far.position, "searches where the target was on the tick the grace ran out")


func test_target_back_inside_lose_radius_cancels_the_grace() -> void:
	var idle := _tethered()
	_to_combat(idle, FIGHT_ACTOR, _target_at(FIGHT_ACTOR + Vector2(40.0, 0.0)))
	var far := _far_target()
	for _i in 100:  # 1.56 s of a 2.0 s grace
		assert_eq(idle.update(DT_EXACT, FIGHT_ACTOR, far), State.COMBAT)
	var band := _target_at(ANCHOR + Vector2(PERCEIVE + 50.0, 0.0))  # inside lose_radius, beyond perceive_radius
	for _i in 5:
		assert_eq(idle.update(DT_EXACT, FIGHT_ACTOR, band), State.COMBAT)
	assert_eq(idle.lifecycle(), LIFE.FAR, "the hysteresis band is FAR")
	for _i in 100:  # 100 more far ticks would end a grace that had not restarted (200 > 128)
		assert_eq(idle.update(DT_EXACT, FIGHT_ACTOR, far), State.COMBAT, "the grace restarted from zero")
	assert_false(idle.is_searching())
	var near := _target_at(FIGHT_ACTOR + Vector2(40.0, 0.0))
	idle.update(DT_EXACT, FIGHT_ACTOR, near)
	assert_eq(idle.lifecycle(), LIFE.VISIBLE)


## Grace without a search: after the grace it is an ordinary RETURNING. Search without a grace: SEARCHING at once.
func test_grace_without_search_returns_and_search_without_grace_searches_at_once() -> void:
	var idle := _tethered({"search_seconds": 0.0})
	_to_combat(idle, FIGHT_ACTOR, _target_at(FIGHT_ACTOR + Vector2(40.0, 0.0)))
	for _i in int(GRACE / DT_EXACT):  # the 128th far tick ends the grace; one more would reach home (the actor sits at the anchor)
		idle.update(DT_EXACT, FIGHT_ACTOR, _far_target())
	assert_eq(idle.lifecycle(), LIFE.RETURNING)
	assert_false(idle.is_searching())

	var quick := _tethered({"track_grace": 0.0})
	_to_combat(quick, FIGHT_ACTOR, _target_at(FIGHT_ACTOR + Vector2(40.0, 0.0)))
	assert_eq(quick.update(DT_EXACT, FIGHT_ACTOR, _far_target()), State.RETURNING)
	assert_true(quick.is_searching())


## A target that vanished (the player died) leaves no position to search: straight home, grace or not.
func test_no_target_goes_straight_home() -> void:
	var idle := _tethered()
	_to_combat(idle, FIGHT_ACTOR, _target_at(FIGHT_ACTOR + Vector2(40.0, 0.0)))
	assert_eq(idle.update(DT_EXACT, FIGHT_ACTOR, _no_target()), State.RETURNING)
	assert_false(idle.is_searching())
	assert_eq(idle.lifecycle(), LIFE.RETURNING)


# ── Row 3: SEARCHING ──

func test_searching_reports_returning_and_heads_for_the_last_known_position() -> void:
	var idle := _tethered()
	var far := _far_target()
	_to_searching(idle, FIGHT_ACTOR, far)
	assert_eq(idle.update(DT_EXACT, FIGHT_ACTOR, far), State.RETURNING)
	assert_eq(idle.return_point(), idle.last_known)


func test_searching_reengages_when_the_target_comes_within_perceive_radius() -> void:
	var idle := _tethered()
	_to_searching(idle, FIGHT_ACTOR, _far_target())
	var near := _target_at(FIGHT_ACTOR + Vector2(PERCEIVE - 10.0, 0.0))
	assert_eq(idle.update(DT_EXACT, FIGHT_ACTOR, near), State.NOTICING)
	assert_eq(idle.lifecycle(), LIFE.REENGAGE)
	var half_notice_ticks := int(NOTICE_TIME * REENGAGE_FACTOR / DT_EXACT)  # 32
	for _i in half_notice_ticks - 1:
		assert_eq(idle.update(DT_EXACT, FIGHT_ACTOR, near), State.NOTICING, "still noticing")
	assert_eq(idle.update(DT_EXACT, FIGHT_ACTOR, near), State.COMBAT, "COMBAT after notice_time x 0.5, not the full second")


func test_search_ends_after_search_seconds_and_goes_home_to_its_slot() -> void:
	var idle := _tethered({"slot_index": 1, "slot_count": 4})
	_to_combat(idle, FIGHT_ACTOR, _target_at(FIGHT_ACTOR + Vector2(40.0, 0.0)))
	var far := _far_target()
	var guard := 0
	while not idle.is_searching() and guard < 400:
		idle.update(DT_EXACT, FIGHT_ACTOR, far)
		guard += 1
	var searching_ticks := 0
	while idle.is_searching() and searching_ticks < 1000:
		idle.update(DT_EXACT, FIGHT_ACTOR, _no_target())
		searching_ticks += 1
	assert_between(searching_ticks, int(SEARCH / DT_EXACT) - 1, int(SEARCH / DT_EXACT) + 1, "searches for search_seconds")
	assert_eq(idle.lifecycle(), LIFE.RETURNING, "then an ordinary return")
	assert_eq(idle.return_point(), ANCHOR + Steering.ring_slot(1, 4, idle.slot_spacing), "to its own slot on the ring round the anchor")


# ── Row 4: the leash ──

func test_leash_overrides_hold_combat_and_ignores_perceive_and_force_notice_on_the_way_home() -> void:
	var idle := _tethered()
	idle.hold_combat = true
	var beyond := ANCHOR + Vector2(LEASH + 10.0, 0.0)
	var target := _target_at(beyond + Vector2(30.0, 0.0))
	_to_combat(idle, ANCHOR, target)
	assert_eq(idle.update(DT_EXACT, beyond, target), State.RETURNING, "beyond the leash with hold_combat true")
	assert_true(idle.is_leashed())
	assert_eq(idle.lifecycle(), LIFE.LEASHED)
	idle.force_notice()
	assert_eq(idle.update(DT_EXACT, beyond, target), State.RETURNING, "force_notice() is ignored while leashed")
	assert_eq(idle.lifecycle(), LIFE.LEASHED)
	var inside_leash := ANCHOR + Vector2(LEASH - 200.0, 0.0)  # inside the leash, far from home
	assert_eq(idle.update(DT_EXACT, inside_leash, _target_at(inside_leash)), State.RETURNING, "a target inside perceive_radius is ignored too")
	assert_true(idle.is_leashed(), "back inside the leash circle is not home")
	assert_eq(idle.update(DT_EXACT, ANCHOR + Vector2(HOME - 5.0, 0.0), _no_target()), State.IDLE, "home ends it")
	assert_false(idle.is_leashed())
	assert_eq(idle.lifecycle(), LIFE.IDLE)


func test_leash_catches_noticing_searching_and_reengage_but_not_an_ordinary_return() -> void:
	var beyond := ANCHOR + Vector2(LEASH + 10.0, 0.0)
	var noticing := _tethered()
	noticing.force_notice()
	noticing.update(DT_EXACT, ANCHOR, _no_target())
	noticing.update(DT_EXACT, beyond, _no_target())
	assert_true(noticing.is_leashed(), "NOTICING")

	var searching := _tethered()
	_to_searching(searching, FIGHT_ACTOR, _far_target())
	searching.update(DT_EXACT, beyond, _no_target())
	assert_true(searching.is_leashed(), "SEARCHING")

	var reengaging := _tethered()
	_to_searching(reengaging, FIGHT_ACTOR, _far_target())
	reengaging.force_notice()
	assert_eq(reengaging.lifecycle(), LIFE.REENGAGE)
	reengaging.update(DT_EXACT, beyond, _no_target())
	assert_true(reengaging.is_leashed(), "REENGAGE")

	var returning := _tethered({"search_seconds": 0.0, "track_grace": 0.0})
	_to_combat(returning, FIGHT_ACTOR, _target_at(FIGHT_ACTOR))
	returning.update(DT_EXACT, FIGHT_ACTOR, _far_target())
	assert_eq(returning.lifecycle(), LIFE.RETURNING)
	returning.update(DT_EXACT, beyond, _no_target())
	assert_false(returning.is_leashed(), "an ordinary return is already going home")


## The flap boundary: a target parked 0.95 x leash out and the actor driven across the leash circle both ways
## must leave one LEASHED entry and one LEASHED -> IDLE transition, with no COMBAT / NOTICING in between.
func test_flap_boundary_gives_exactly_one_leashed_entry_and_one_exit() -> void:
	var idle := _tethered()
	var target := _target_at(ANCHOR + Vector2(LEASH * 0.95, 0.0))
	var start := ANCHOR + Vector2(LEASH - 50.0, 0.0)
	_to_combat(idle, start, target)
	var trace := [idle.lifecycle()]
	for i in 200:
		var x := LEASH + (50.0 if i % 2 == 0 else -50.0)
		idle.update(DT_EXACT, ANCHOR + Vector2(x, 0.0), target)
		trace.append(idle.lifecycle())
	idle.update(DT_EXACT, ANCHOR + Vector2(HOME - 20.0, 0.0), target)  # the actor is home now
	trace.append(idle.lifecycle())
	var collapsed := []
	for step in trace:
		if collapsed.is_empty() or collapsed[-1] != step:
			collapsed.append(step)
	assert_eq(collapsed, [LIFE.VISIBLE, LIFE.LEASHED, LIFE.IDLE], "VISIBLE, one LEASHED run, IDLE: no COMBAT or NOTICING between")
	assert_eq(trace.count(LIFE.IDLE), 1, "one LEASHED -> IDLE transition, at the home step")


# ── Row 5: damage and force_notice ──

func test_notify_damaged_is_honoured_only_inside_three_quarters_of_the_leash() -> void:
	var idle := _tethered()
	idle.order_return()  # IDLE: no-op
	_to_combat(idle, FIGHT_ACTOR, _target_at(FIGHT_ACTOR))
	idle.order_return()
	assert_true(idle.is_leashed())
	idle.notify_damaged(ANCHOR + Vector2(LEASH * 0.8, 0.0))
	assert_true(idle.is_leashed(), "hit at 0.8 x leash: ignored")
	idle.notify_damaged(ANCHOR + Vector2(LEASH * 0.7, 0.0))
	assert_false(idle.is_leashed())
	assert_eq(idle.lifecycle(), LIFE.REENGAGE, "hit at 0.7 x leash: re-engage")
	assert_eq(idle.update(DT_EXACT, ANCHOR + Vector2(LEASH * 0.7, 0.0), _no_target()), State.NOTICING)


func test_notify_damaged_from_searching_and_from_returning() -> void:
	var searching := _tethered()
	_to_searching(searching, FIGHT_ACTOR, _far_target())
	searching.notify_damaged(FIGHT_ACTOR)
	assert_eq(searching.lifecycle(), LIFE.REENGAGE, "SEARCHING")
	assert_false(searching.is_searching())

	var no_leash := _tethered({"leash_radius": 0.0, "search_seconds": 0.0, "track_grace": 0.0})
	_to_combat(no_leash, FIGHT_ACTOR, _target_at(FIGHT_ACTOR))
	no_leash.update(DT_EXACT, FIGHT_ACTOR, _far_target())
	assert_eq(no_leash.lifecycle(), LIFE.RETURNING)
	no_leash.notify_damaged(ANCHOR + Vector2(5000.0, 0.0))
	assert_eq(no_leash.lifecycle(), LIFE.REENGAGE, "leash_radius 0: any distance, from RETURNING")


func test_notify_damaged_is_ignored_in_idle_noticing_and_combat() -> void:
	var idle := _tethered()
	idle.notify_damaged(ANCHOR)
	assert_eq(idle.lifecycle(), LIFE.IDLE)
	idle.force_notice()
	idle.notify_damaged(ANCHOR)
	assert_eq(idle.lifecycle(), LIFE.NOTICING, "a plain NOTICING stays plain")
	idle.update(NOTICE_TIME, ANCHOR, _no_target())
	idle.notify_damaged(ANCHOR)
	assert_eq(idle.lifecycle(), LIFE.FAR, "COMBAT untouched (no target: FAR)")


func test_force_notice_from_searching_enters_reengage_and_from_leashed_does_nothing() -> void:
	var idle := _tethered()
	_to_searching(idle, FIGHT_ACTOR, _far_target())
	idle.force_notice()
	assert_eq(idle.lifecycle(), LIFE.REENGAGE)
	var ticks := 0
	while idle.update(DT_EXACT, FIGHT_ACTOR, _no_target()) == State.NOTICING and ticks < 100:
		ticks += 1
	assert_eq(ticks, int(NOTICE_TIME * REENGAGE_FACTOR / DT_EXACT) - 1, "COMBAT after notice_time x 0.5")

	var leashed := _tethered()
	_to_combat(leashed, FIGHT_ACTOR, _target_at(FIGHT_ACTOR))
	leashed.order_return()
	leashed.force_notice()
	assert_eq(leashed.lifecycle(), LIFE.LEASHED)

	var plain := _tethered({"search_seconds": 0.0, "track_grace": 0.0})
	_to_combat(plain, FIGHT_ACTOR, _target_at(FIGHT_ACTOR))
	plain.update(DT_EXACT, FIGHT_ACTOR, _far_target())  # RETURNING
	plain.force_notice()
	assert_eq(plain.lifecycle(), LIFE.NOTICING, "from RETURNING: a plain NOTICING as today")


## The review's N-row: a unit leash order, then damage, must not re-leash a member that never crosses the leash again.
func test_order_return_then_damage_is_not_releashed_until_the_leash_is_crossed_again() -> void:
	var idle := _tethered()
	var held := ANCHOR + Vector2(LEASH * 0.7, 0.0)
	var target := _target_at(held + Vector2(100.0, 0.0))  # inside perceive_radius
	_to_combat(idle, held, target)
	idle.order_return()
	assert_true(idle.is_leashed())
	idle.notify_damaged(held)
	for i in 60:
		idle.update(DT_EXACT, held, target)
		assert_false(idle.is_leashed(), "tick %d" % i)
	assert_eq(idle.lifecycle(), LIFE.VISIBLE)
	idle.update(DT_EXACT, ANCHOR + Vector2(LEASH + 5.0, 0.0), target)
	assert_true(idle.is_leashed(), "only crossing the leash circle again re-leashes")


# ── Row 6: last_known ──

func test_last_known_beyond_ninety_percent_of_the_leash_is_pulled_onto_that_circle() -> void:
	var idle := _tethered()
	var target := _target_at(ANCHOR + Vector2(2500.0, 0.0))  # beyond the 1800 leash, beyond lose_radius of the actor
	_to_combat(idle, FIGHT_ACTOR, _target_at(FIGHT_ACTOR + Vector2(40.0, 0.0)))
	for _i in int(GRACE / DT_EXACT) + 1:
		idle.update(DT_EXACT, FIGHT_ACTOR, target)
	assert_true(idle.is_searching())
	assert_almost_eq(idle.last_known.distance_to(ANCHOR), LEASH * 0.9, 0.01)
	assert_almost_eq(idle.last_known.y, 0.0, 0.01, "pulled along the line from the anchor, direction kept")
	assert_gt(idle.last_known.x, ANCHOR.x)


func test_last_known_is_not_clamped_without_a_leash() -> void:
	var idle := _tethered({"leash_radius": 0.0})
	var target := _target_at(ANCHOR + Vector2(2500.0, 0.0))
	_to_combat(idle, FIGHT_ACTOR, _target_at(FIGHT_ACTOR + Vector2(40.0, 0.0)))
	for _i in int(GRACE / DT_EXACT) + 1:
		idle.update(DT_EXACT, FIGHT_ACTOR, target)
	assert_eq(idle.last_known, target.position)


func test_a_target_inside_the_no_search_disc_gets_no_grace_and_no_search() -> void:
	var center := Vector2(-5000.0, 0.0)
	var idle := _tethered({"no_search_center": center, "no_search_radius": 1000.0})
	_to_combat(idle, FIGHT_ACTOR, _target_at(FIGHT_ACTOR + Vector2(40.0, 0.0)))
	assert_eq(idle.update(DT_EXACT, FIGHT_ACTOR, _target_at(center + Vector2(100.0, 0.0))), State.RETURNING, "no grace")
	assert_false(idle.is_searching(), "no search: an ordinary return")
	assert_eq(idle.lifecycle(), LIFE.RETURNING)

	var control := _tethered({"no_search_center": center, "no_search_radius": 1000.0})
	_to_combat(control, FIGHT_ACTOR, _target_at(FIGHT_ACTOR + Vector2(40.0, 0.0)))
	assert_eq(control.update(DT_EXACT, FIGHT_ACTOR, _target_at(center + Vector2(1001.0, 0.0))), State.COMBAT, "just outside the disc: the grace runs")


# ── Row 7: inbound ──

func test_inbound_member_keeps_combat_beyond_lose_radius_until_the_target_first_comes_within_it() -> void:
	var idle := _idle()
	idle.engage_inbound()
	var far := _target_at(ANCHOR + Vector2(1400.0, 0.0))
	assert_eq(idle.update(DT_EXACT, ANCHOR, far), State.NOTICING)
	for _i in 100:
		idle.update(DT_EXACT, ANCHOR, far)
	assert_eq(idle.update(DT_EXACT, ANCHOR, far), State.COMBAT, "inbound: not dropped on lose_radius")
	var inside := _target_at(ANCHOR + Vector2(LOSE - 50.0, 0.0))
	assert_eq(idle.update(DT_EXACT, ANCHOR, inside), State.COMBAT)
	assert_eq(idle.update(DT_EXACT, ANCHOR, far), State.RETURNING, "inbound ended when the target first came inside lose_radius")


func test_inbound_ends_after_twenty_seconds_even_if_the_target_never_comes() -> void:
	var idle := _idle()
	idle.engage_inbound()
	var away := ANCHOR + Vector2(300.0, 0.0)  # not home (home_radius 8), so a RETURNING stays RETURNING
	var far := _target_at(ANCHOR + Vector2(1400.0, 0.0))
	for _i in int(19.9 / DT_EXACT):  # 1273 ticks = 19.89 s
		assert_ne(idle.update(DT_EXACT, away, far), State.RETURNING, "still inbound at 19.9 s")
	for _i in 14:  # up to 1287 ticks = 20.1 s
		idle.update(DT_EXACT, away, far)
	assert_eq(idle.update(DT_EXACT, away, far), State.RETURNING, "no longer inbound at 20.1 s")


func test_engage_inbound_is_ignored_outside_idle() -> void:
	var idle := _idle()
	idle.force_notice()
	idle.update(NOTICE_TIME, ANCHOR, _no_target())  # COMBAT
	idle.engage_inbound()
	assert_eq(idle.update(DT_EXACT, ANCHOR, _no_target()), State.RETURNING, "COMBAT was not made inbound")


func test_the_leash_still_applies_to_an_inbound_member() -> void:
	var idle := _tethered()
	idle.engage_inbound()
	idle.update(DT_EXACT, ANCHOR, _no_target())  # NOTICING
	idle.update(DT_EXACT, ANCHOR + Vector2(LEASH + 20.0, 0.0), _no_target())
	assert_true(idle.is_leashed())


# ── Row 8: force_combat, order_return ──

func test_force_combat_from_idle_and_order_return_without_a_leash_is_a_no_op() -> void:
	var idle := _idle()
	idle.force_combat()
	assert_eq(idle.update(DT_EXACT, ANCHOR, _target_at(ANCHOR)), State.COMBAT)
	idle.order_return()
	assert_false(idle.is_leashed())
	assert_eq(idle.update(DT_EXACT, ANCHOR, _target_at(ANCHOR)), State.COMBAT, "order_return() with no leash does nothing")


func test_force_combat_clears_searching_and_leashed() -> void:
	var idle := _tethered()
	_to_searching(idle, FIGHT_ACTOR, _far_target())
	idle.force_combat()
	assert_false(idle.is_searching())
	assert_eq(idle.update(DT_EXACT, FIGHT_ACTOR, _target_at(FIGHT_ACTOR)), State.COMBAT)
	idle.order_return()
	assert_true(idle.is_leashed())
	idle.force_combat()
	assert_false(idle.is_leashed())


# ── Row 10: hold_home ──

func test_hold_home_keeps_an_idle_member_idle_and_deaf_to_force_notice() -> void:
	var idle := _tethered()
	idle.hold_home = true
	var target := _target_at(ANCHOR + Vector2(100.0, 0.0))  # inside perceive_radius
	for _i in 300:
		assert_eq(idle.update(DT_EXACT, ANCHOR, target), State.IDLE)
	idle.force_notice()
	assert_eq(idle.update(DT_EXACT, ANCHOR, target), State.IDLE, "force_notice() ignored while held")
	idle.notify_damaged(ANCHOR)
	assert_eq(idle.update(DT_EXACT, ANCHOR, target), State.IDLE, "a hit does not lift it")
	idle.order_return()
	assert_eq(idle.update(DT_EXACT, ANCHOR, target), State.IDLE, "order_return() from IDLE is a no-op")
	idle.hold_home = false
	assert_eq(idle.update(DT_EXACT, ANCHOR, target), State.NOTICING, "clearing it notices on the next tick")


func test_order_return_and_damage_from_idle_are_no_ops_without_hold_home() -> void:
	var idle := _tethered()
	assert_false(idle.hold_home, "default false")
	idle.order_return()
	idle.notify_damaged(ANCHOR)
	assert_eq(idle.update(DT_EXACT, ANCHOR, _no_target()), State.IDLE)
	assert_false(AnchorIdle.new(ANCHOR, PERCEIVE, LOSE, NOTICE_TIME).hold_home, "an untethered idle has hold_home false")


# ── Phase 14 t7: REGROUPING (docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.7) ──

const REGROUP_POINT := Vector2(1200.0, 300.0)
const REGROUP_SECONDS := 2.5


func _combat_idle() -> AnchorIdle:
	var idle := _tethered()
	_to_combat(idle, FIGHT_ACTOR, _target_at(FIGHT_ACTOR + Vector2(40.0, 0.0)))
	return idle


func test_regroup_reports_returning_state_and_its_own_lifecycle() -> void:
	var idle := _combat_idle()
	idle.regroup(REGROUP_POINT, REGROUP_SECONDS)
	assert_true(idle.is_regrouping())
	assert_eq(idle.regroup_point, REGROUP_POINT)
	assert_eq(idle.lifecycle(), LIFE.REGROUPING, "its own value, never RETURNING (the fighter's reaction slot rests on it)")
	assert_ne(idle.lifecycle(), LIFE.RETURNING)
	assert_eq(idle.update(DT_EXACT, FIGHT_ACTOR, _target_at(FIGHT_ACTOR + Vector2(40.0, 0.0))), State.RETURNING)
	assert_eq(LIFE.REGROUPING, LIFE.LEASHED + 1, "appended after the Phase 13 values")


func test_a_player_inside_perceive_radius_does_not_end_a_regroup() -> void:
	var idle := _combat_idle()
	idle.regroup(REGROUP_POINT, REGROUP_SECONDS)
	var near := _target_at(FIGHT_ACTOR + Vector2(40.0, 0.0))
	for _i in 100:
		assert_eq(idle.update(DT_EXACT, FIGHT_ACTOR, near), State.RETURNING)
		assert_eq(idle.lifecycle(), LIFE.REGROUPING, "no perceive while regrouping")


func test_a_regroup_ends_at_its_seconds_into_reengage() -> void:
	var idle := _combat_idle()
	idle.regroup(REGROUP_POINT, REGROUP_SECONDS)
	var near := _target_at(FIGHT_ACTOR + Vector2(40.0, 0.0))
	var ticks := int(REGROUP_SECONDS / DT_EXACT)  # 160
	for _i in ticks - 1:  # 2.484 s
		idle.update(DT_EXACT, FIGHT_ACTOR, near)
	assert_true(idle.is_regrouping(), "still regrouping at 2.49 s")
	assert_eq(idle.update(DT_EXACT, FIGHT_ACTOR, near), State.NOTICING, "ends on the tick that reaches 2.5 s")
	assert_false(idle.is_regrouping())
	assert_eq(idle.lifecycle(), LIFE.REENGAGE, "the shortened notice")
	var half_notice_ticks := int(NOTICE_TIME * REENGAGE_FACTOR / DT_EXACT)
	for _i in half_notice_ticks - 1:
		assert_eq(idle.update(DT_EXACT, FIGHT_ACTOR, near), State.NOTICING)
	assert_eq(idle.update(DT_EXACT, FIGHT_ACTOR, near), State.COMBAT)


func test_regroup_is_allowed_from_noticing_visible_far_and_reengage() -> void:
	var noticing := _tethered()
	noticing.force_notice()
	assert_eq(noticing.lifecycle(), LIFE.NOTICING)
	noticing.regroup(REGROUP_POINT, REGROUP_SECONDS)
	assert_eq(noticing.lifecycle(), LIFE.REGROUPING, "from NOTICING")

	var visible := _combat_idle()
	assert_eq(visible.lifecycle(), LIFE.VISIBLE)
	visible.regroup(REGROUP_POINT, REGROUP_SECONDS)
	assert_eq(visible.lifecycle(), LIFE.REGROUPING, "from VISIBLE")

	var far := _tethered()
	_to_combat(far, FIGHT_ACTOR, _target_at(FIGHT_ACTOR + Vector2(40.0, 0.0)))
	far.update(DT_EXACT, FIGHT_ACTOR, _far_target())  # beyond lose_radius, inside the track grace
	assert_eq(far.lifecycle(), LIFE.FAR)
	far.regroup(REGROUP_POINT, REGROUP_SECONDS)
	assert_eq(far.lifecycle(), LIFE.REGROUPING, "from FAR")

	var reengage := _tethered()
	_to_searching(reengage, FIGHT_ACTOR, _far_target())
	reengage.update(DT_EXACT, FIGHT_ACTOR, _target_at(FIGHT_ACTOR + Vector2(PERCEIVE - 10.0, 0.0)))
	assert_eq(reengage.lifecycle(), LIFE.REENGAGE)
	reengage.regroup(REGROUP_POINT, REGROUP_SECONDS)
	assert_eq(reengage.lifecycle(), LIFE.REGROUPING, "from REENGAGE")


func test_regroup_is_a_no_op_from_idle_returning_searching_and_leashed() -> void:
	var idle := _tethered()
	idle.regroup(REGROUP_POINT, REGROUP_SECONDS)
	assert_false(idle.is_regrouping(), "IDLE")
	assert_eq(idle.lifecycle(), LIFE.IDLE)

	var returning := _tethered()
	var far := _far_target()
	_to_searching(returning, FIGHT_ACTOR, far)
	var away := ANCHOR + Vector2(600.0, 0.0)  # outside home_radius, so the return is not over
	for _i in int(SEARCH / DT_EXACT) + 2:  # the search ends into an ordinary return
		returning.update(DT_EXACT, away, _no_target())
	assert_eq(returning.lifecycle(), LIFE.RETURNING, "setup: an ordinary return")
	returning.regroup(REGROUP_POINT, REGROUP_SECONDS)
	assert_false(returning.is_regrouping(), "RETURNING")

	var searching := _tethered()
	_to_searching(searching, FIGHT_ACTOR, _far_target())
	searching.regroup(REGROUP_POINT, REGROUP_SECONDS)
	assert_false(searching.is_regrouping(), "SEARCHING")
	assert_eq(searching.lifecycle(), LIFE.SEARCHING)

	var leashed := _combat_idle()
	leashed.order_return()
	assert_eq(leashed.lifecycle(), LIFE.LEASHED)
	leashed.regroup(REGROUP_POINT, REGROUP_SECONDS)
	assert_false(leashed.is_regrouping(), "LEASHED")
	assert_eq(leashed.lifecycle(), LIFE.LEASHED)


func test_beyond_the_leash_a_regrouping_member_is_leashed() -> void:
	var idle := _combat_idle()
	idle.regroup(REGROUP_POINT, REGROUP_SECONDS)
	var beyond := ANCHOR + Vector2(LEASH + 20.0, 0.0)
	assert_eq(idle.update(DT_EXACT, beyond, _no_target()), State.RETURNING)
	assert_true(idle.is_leashed())
	assert_false(idle.is_regrouping(), "the leash clears the regroup")
	assert_eq(idle.lifecycle(), LIFE.LEASHED)


func test_force_notice_and_damage_leave_a_regroup_alone() -> void:
	var idle := _combat_idle()
	idle.regroup(REGROUP_POINT, REGROUP_SECONDS)
	idle.force_notice()
	assert_eq(idle.lifecycle(), LIFE.REGROUPING, "force_notice() is a no-op")
	idle.notify_damaged(FIGHT_ACTOR)
	assert_eq(idle.lifecycle(), LIFE.REGROUPING, "notify_damaged() is a no-op")
	idle.order_return()
	assert_eq(idle.lifecycle(), LIFE.LEASHED, "the unit leash still sends it home")
	assert_false(idle.is_regrouping())


func test_a_regroup_counts_only_ticked_time() -> void:
	var idle := _combat_idle()
	idle.regroup(REGROUP_POINT, REGROUP_SECONDS)
	idle.force_notice()
	idle.notify_damaged(FIGHT_ACTOR)
	assert_true(idle.is_regrouping(), "no wall-clock: nothing ends it between ticks")
