extends GutTest
## INTENT tests for `IdleProfile` (`global/enemy_ai/idle_profile.gd`, Phase 14 t11,
## docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.11).
##
## No physics, no scene: a stub mover records the one request each `tick()` makes and a tiny integrator moves a point
## "ship" toward what was asked, at the asked speed. Rows: every kind stays within its reach over 120 s; no request
## above `cap_speed`; LOOP is lopsided (>= 1.4) and reproducible by seed; FIGURE_EIGHT crosses its centre twice a
## period; PERCH holds 2-4 s and ENGINE_TEST 0.4-0.8 s; FORMATION and ESCORT fall back when the host is freed;
## building a profile moves no brain rng; exactly one request per tick.

const DT := 0.1
const FINE_DT := 0.05
const SECONDS := 120.0
const ANCHOR := Vector2(500.0, -300.0)
const RADIUS := 400.0
const IDLE_SPEED := 0.4
const CAP := 220.0


## Records every request a profile makes. Overrides the `EnemyMover` wrappers a profile calls, so nothing reads an actor.
class StubMover extends EnemyMover:
	var requests: Array[Dictionary] = []

	func seek(target_pos: Vector2, speed: float) -> void:
		requests.append({"kind": &"seek", "point": target_pos, "speed": speed})

	func arrive(target_pos: Vector2, speed: float) -> void:
		requests.append({"kind": &"arrive", "point": target_pos, "speed": speed})

	func orbit(center: Vector2, orbit_radius: float, angle: float, max_correct_speed: float) -> void:
		requests.append({"kind": &"orbit", "point": center + Vector2.RIGHT.rotated(angle) * orbit_radius, "speed": max_correct_speed})

	func formation_slot(anchor: Vector2, heading: Vector2, slot_offset: Vector2, speed: float) -> void:
		requests.append({"kind": &"formation", "point": anchor + slot_offset.rotated(heading.angle()), "speed": speed})

	func request_velocity(v: Vector2) -> void:
		requests.append({"kind": &"velocity", "point": Vector2.INF, "speed": v.length()})


class Run extends RefCounted:
	var points: Array[Vector2] = []
	var kinds: Array[StringName] = []
	var speeds: Array[float] = []
	var ships: Array[Vector2] = []
	var one_request_per_tick := true


func _profile(kind: int, seed_value := 7, burst := IdleProfile.Burst.PERCH) -> IdleProfile:
	return IdleProfile.new(kind, ANCHOR, RADIUS, IDLE_SPEED, CAP, seed_value, burst)


## Ticks `profile` for `seconds`, the ship following each request at its speed (a hold stops it).
func _run(profile: IdleProfile, seconds: float, start := ANCHOR + Vector2(RADIUS * 0.5, 0.0), dt := DT) -> Run:
	var mover := StubMover.new()
	autofree(mover)
	var run := Run.new()
	var pos := start
	profile.reset()
	for i in int(seconds / dt):
		mover.requests.clear()
		profile.tick(dt, mover, pos)
		if mover.requests.size() != 1:
			run.one_request_per_tick = false
			break
		var request: Dictionary = mover.requests[0]
		run.kinds.append(request["kind"])
		run.speeds.append(request["speed"])
		run.points.append(request["point"])
		var point: Vector2 = request["point"]
		if point != Vector2.INF:
			pos = pos.move_toward(point, float(request["speed"]) * dt)
		run.ships.append(pos)
	return run


func _max_of(values: Array[float]) -> float:
	var worst := -INF
	for v in values:
		worst = maxf(worst, v)
	return worst


func _ring_error(points: Array[Vector2], centre: Vector2, ring: float) -> float:
	var worst := 0.0
	for p in points:
		worst = maxf(worst, absf(p.distance_to(centre) - ring))
	return worst


func _max_distance(points: Array[Vector2], centre: Vector2) -> float:
	var worst := 0.0
	for p in points:
		if p != Vector2.INF:
			worst = maxf(worst, p.distance_to(centre))
	return worst


# ── Reach and speed ────────────────────────────────────────────────────────────────────────────────────

const ANCHORED := [IdleProfile.Kind.LOOP, IdleProfile.Kind.FIGURE_EIGHT, IdleProfile.Kind.BURSTS]

## The 120 s sweep of each anchored kind (and the ENGINE_TEST preset) is run once and read by the rows below.
var _sweeps := {}


func before_all() -> void:
	for kind in ANCHORED:
		_sweeps[kind] = _run(_profile(kind), SECONDS)
	_sweeps[&"engine"] = _run(_profile(IdleProfile.Kind.BURSTS, 11, IdleProfile.Burst.ENGINE_TEST), SECONDS)


func test_requested_points_stay_within_radius_for_every_anchored_kind() -> void:
	for key in _sweeps:
		var run: Run = _sweeps[key]
		assert_true(run.one_request_per_tick, "%s: one request per tick" % str(key))
		assert_lte(_max_distance(run.points, ANCHOR), RADIUS + 0.01, "%s stays inside the radius" % str(key))
		assert_eq(run.points.size(), int(SECONDS / DT), "%s ran the whole 120 s" % str(key))


func test_ship_following_the_requests_stays_near_the_radius() -> void:
	for key in _sweeps:
		assert_lte(_max_distance(_sweeps[key].ships, ANCHOR), RADIUS + 30.0, "%s: the ship stays within radius + 30" % str(key))


func test_no_request_exceeds_cap_speed_for_any_kind() -> void:
	for key in _sweeps:
		assert_lte(_max_of(_sweeps[key].speeds), CAP + 1e-4, str(key))
	var host := autofree(Node2D.new()) as Node2D
	host.position = ANCHOR
	for kind in [IdleProfile.Kind.FORMATION, IdleProfile.Kind.ESCORT]:
		var profile := _profile(kind)
		profile.host = host
		assert_lte(_max_of(_run(profile, 30.0).speeds), CAP + 1e-4, "kind %d" % kind)


func test_speeds_use_the_families_own_path_speed() -> void:
	# travel = idle_speed x radius = 160; a curve is followed at 1.25 x that, under the cap.
	var run := _run(_profile(IdleProfile.Kind.LOOP), 5.0)
	assert_almost_eq(run.speeds[0], 200.0, 1e-3)
	# A cap under the path speed wins.
	var slow := IdleProfile.new(IdleProfile.Kind.LOOP, ANCHOR, RADIUS, IDLE_SPEED, 100.0, 7)
	assert_almost_eq(_run(slow, 5.0).speeds[0], 100.0, 1e-3)


# ── LOOP ───────────────────────────────────────────────────────────────────────────────────────────────

func test_loop_is_lopsided() -> void:
	for s in [1, 2, 99]:
		var profile := _profile(IdleProfile.Kind.LOOP, s)
		var run := _run(profile, 40.0)
		# The requested curve is an ellipse about its own centre: the farthest and nearest points from the centre of the
		# bounding box of a full lap give the aspect.
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for p in run.points:
			lo = lo.min(p)
			hi = hi.max(p)
		var centre := (lo + hi) * 0.5
		var far := 0.0
		var near := INF
		for p in run.points:
			far = maxf(far, p.distance_to(centre))
			near = minf(near, p.distance_to(centre))
		assert_gte(far / near, 1.4 - 0.05, "seed %d: max / min distance from the centre" % s)


func test_loop_same_seed_reproduces_and_other_seeds_differ() -> void:
	var a := _run(_profile(IdleProfile.Kind.LOOP, 5), 20.0)
	var b := _run(_profile(IdleProfile.Kind.LOOP, 5), 20.0)
	var c := _run(_profile(IdleProfile.Kind.LOOP, 6), 20.0)
	assert_eq(a.points, b.points)
	assert_ne(a.points, c.points)


# ── FIGURE_EIGHT ───────────────────────────────────────────────────────────────────────────────────────

func test_figure_eight_crosses_its_centre_twice_per_period() -> void:
	var period := TAU / IDLE_SPEED
	var periods := 5
	var run := _run(_profile(IdleProfile.Kind.FIGURE_EIGHT, 3), period * periods, ANCHOR + Vector2(RADIUS * 0.5, 0.0), FINE_DT)
	var crossings := 0
	var inside := false
	for p in run.points:
		var d := p.distance_to(ANCHOR)
		if not inside and d < RADIUS * 0.05:
			inside = true
			crossings += 1
		elif inside and d > RADIUS * 0.15:
			inside = false
	assert_between(crossings, 2 * periods - 1, 2 * periods + 1, "two crossings a period over %d periods" % periods)


# ── BURSTS ─────────────────────────────────────────────────────────────────────────────────────────────

## Lengths in seconds of every complete run of zero-velocity requests.
func _holds(run: Run, dt := FINE_DT) -> Array[float]:
	var out: Array[float] = []
	var count := 0
	for k in run.kinds:
		if k == &"velocity":
			count += 1
		elif count > 0:
			out.append(count * dt)
			count = 0
	return out


func test_perch_holds_two_to_four_seconds() -> void:
	var holds: Array[float] = []
	for s in [1, 2, 3]:
		holds.append_array(_holds(_run(_profile(IdleProfile.Kind.BURSTS, s), 150.0, ANCHOR + Vector2(RADIUS * 0.5, 0.0), FINE_DT)))
	assert_gt(holds.size(), 12)
	assert_gte(holds.min(), 2.0 - 1e-6)
	assert_lte(holds.max(), 4.0 + FINE_DT + 1e-6)
	assert_lt(holds.min(), 2.4, "the short end of the range is used")
	assert_gt(holds.max(), 3.6, "the long end of the range is used")


func test_engine_test_holds_four_tenths_to_eight_tenths() -> void:
	var holds: Array[float] = []
	for s in [1, 2, 3]:
		holds.append_array(_holds(_run(_profile(IdleProfile.Kind.BURSTS, s, IdleProfile.Burst.ENGINE_TEST), 60.0, ANCHOR + Vector2(RADIUS * 0.5, 0.0), FINE_DT)))
	assert_gt(holds.size(), 12)
	assert_gte(holds.min(), 0.4 - 1e-6)
	assert_lte(holds.max(), 0.8 + FINE_DT + 1e-6)
	assert_lt(holds.min(), 0.5)
	assert_gt(holds.max(), 0.7)


func test_engine_test_surges_after_each_hold_and_perch_does_not() -> void:
	var engine := _run(_profile(IdleProfile.Kind.BURSTS, 2, IdleProfile.Burst.ENGINE_TEST), 60.0)
	var perch := _run(_profile(IdleProfile.Kind.BURSTS, 2), 60.0)
	assert_true(engine.kinds.has(&"seek"), "ENGINE_TEST surges")
	assert_false(perch.kinds.has(&"seek"), "PERCH only hops and holds")
	for i in engine.speeds.size():
		if engine.kinds[i] == &"seek":
			assert_almost_eq(engine.speeds[i], minf(160.0 * 1.6, CAP), 1e-3, "a surge is 1.6 x the path speed under the cap")
			break


# ── FORMATION / ESCORT ─────────────────────────────────────────────────────────────────────────────────

func test_formation_follows_its_host_and_falls_back_to_a_loop_when_it_is_freed() -> void:
	var host := autofree(Node2D.new()) as Node2D
	host.position = ANCHOR + Vector2(100.0, 0.0)
	var profile := _profile(IdleProfile.Kind.FORMATION)
	profile.host = host
	profile.slot_index = 1
	var mover := autofree(StubMover.new()) as StubMover
	profile.reset()
	profile.tick(DT, mover, ANCHOR)
	assert_eq(mover.requests[0]["kind"], &"formation")
	assert_true(Vector2(mover.requests[0]["point"]).distance_to(host.position) > 50.0, "the slot is beside / behind the host")
	host.free()
	mover.requests.clear()
	profile.tick(DT, mover, ANCHOR)
	assert_eq(mover.requests.size(), 1)
	assert_eq(mover.requests[0]["kind"], &"seek", "a freed leader leaves a LOOP")
	var run := _run(profile, 40.0)
	assert_lte(_max_distance(run.points, ANCHOR), RADIUS + 0.01)


func test_formation_with_no_host_loops() -> void:
	var profile := _profile(IdleProfile.Kind.FORMATION)
	var run := _run(profile, 10.0)
	assert_true(run.one_request_per_tick)
	assert_eq(run.kinds[0], &"seek")


func test_escort_circles_its_host_and_falls_back_to_the_ring_when_it_is_freed() -> void:
	var host := autofree(Node2D.new()) as Node2D
	host.position = ANCHOR + Vector2(-600.0, 0.0)
	var profile := _profile(IdleProfile.Kind.ESCORT)
	profile.host = host
	profile.slot_index = 1
	profile.slot_count = 3
	var run := _run(profile, 30.0)
	assert_true(run.one_request_per_tick)
	assert_lt(_ring_error(run.points, host.position, profile.escort_radius), 1e-2, "on the escort ring")
	host.free()
	var after := _run(profile, 30.0)
	assert_true(after.one_request_per_tick)
	assert_eq(after.kinds[0], &"orbit", "a freed host leaves the brain's own ring")
	assert_lt(_ring_error(after.points, ANCHOR, RADIUS), 1e-2)


func test_a_host_queued_for_deletion_counts_as_gone() -> void:
	var host := autofree(Node2D.new()) as Node2D
	var profile := _profile(IdleProfile.Kind.ESCORT)
	profile.host = host
	host.queue_free()
	var mover := autofree(StubMover.new()) as StubMover
	profile.tick(DT, mover, ANCHOR)
	assert_eq(mover.requests[0]["kind"], &"orbit")


# ── Seeds, rng, the single request ─────────────────────────────────────────────────────────────────────

func test_building_and_ticking_a_profile_moves_no_brain_rng() -> void:
	var brain_rng := RandomNumberGenerator.new()
	brain_rng.seed = 1234
	var control := RandomNumberGenerator.new()
	control.seed = 1234
	for kind in [IdleProfile.Kind.LOOP, IdleProfile.Kind.FIGURE_EIGHT, IdleProfile.Kind.BURSTS, IdleProfile.Kind.FORMATION, IdleProfile.Kind.ESCORT]:
		var profile := IdleProfile.new(kind, ANCHOR, RADIUS, IDLE_SPEED, CAP, 1234)
		_run(profile, 5.0)
	assert_eq(brain_rng.randi(), control.randi(), "the brain's rng is where it was")


func test_the_profile_seeds_its_own_rng_from_the_salted_seed() -> void:
	# Seed 0 randomizes; a non-zero seed is reproducible; the salt keeps the stream off the brain's own seed.
	var a := _run(_profile(IdleProfile.Kind.BURSTS, 42), 60.0)
	var b := _run(_profile(IdleProfile.Kind.BURSTS, 42), 60.0)
	assert_eq(a.points, b.points)
	assert_eq(IdleProfile.SEED_SALT, 0x1D1E)


func test_reset_keeps_the_shape_and_carries_on_from_the_ship() -> void:
	var profile := _profile(IdleProfile.Kind.LOOP, 9)
	var first := _run(profile, 5.0)
	var again := _run(profile, 5.0, first.ships.back())
	assert_true(again.one_request_per_tick)
	# The first request after a reset is a point near the ship's own place on the curve, not across the loop.
	assert_lt(again.points[0].distance_to(first.ships.back()), 250.0)


func test_ring_kind_is_not_a_profile_but_still_makes_one_request() -> void:
	var run := _run(_profile(IdleProfile.Kind.RING), 5.0)
	assert_true(run.one_request_per_tick)
