## Plan §4.7 rows 1-5, 8-11 (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md): `SpawnPlacement`'s pure
## functions over a hand-built `PlacementContext`. Intent tests; no scene, no tree.
extends GutTest

const AHEAD := SpawnPlacement.RelativeTo.PLAYER_AHEAD
const BEHIND := SpawnPlacement.RelativeTo.PLAYER_BEHIND
const LEFT := SpawnPlacement.RelativeTo.PLAYER_LEFT
const RIGHT := SpawnPlacement.RelativeTo.PLAYER_RIGHT
const ABOVE := SpawnPlacement.RelativeTo.ABOVE
const BELOW := SpawnPlacement.RelativeTo.BELOW
const ANCHOR := SpawnPlacement.RelativeTo.ANCHOR
const OUTSIDE := SpawnPlacement.RelativeTo.OUTSIDE_VIEW
const OBJECTIVE := SpawnPlacement.RelativeTo.OBJECTIVE


func _ctx(velocity := Vector2(300, 0), facing := Vector2.UP) -> PlacementContext:
	var ctx := PlacementContext.new()
	ctx.player = TargetInfo.new()
	ctx.player.has_target = true
	ctx.player.position = Vector2.ZERO
	ctx.player.velocity = velocity
	ctx.player.facing = facing
	return ctx


func _rng(seed_value := 1) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


func _near(a: Vector2, b: Vector2, msg := "") -> void:
	assert_true(a.distance_to(b) < 0.01, "%s expected %s got %s" % [msg, b, a])


# --- row 1: directions ---

func test_ahead_uses_velocity_at_61_and_facing_at_59() -> void:
	_near(SpawnPlacement.point(AHEAD, 1000.0, 0.0, _ctx(Vector2(61, 0), Vector2.DOWN)), Vector2(1000, 0), "61 px/s")
	_near(SpawnPlacement.point(AHEAD, 1000.0, 0.0, _ctx(Vector2(59, 0), Vector2.DOWN)), Vector2(0, 1000), "59 px/s")
	_near(SpawnPlacement.point(AHEAD, 1000.0, 0.0, _ctx(Vector2(60, 0), Vector2.DOWN)), Vector2(1000, 0), "60 px/s")


func test_behind_left_right_are_relative_to_ahead() -> void:
	var ctx := _ctx(Vector2(0, 300))  # ahead = world down
	_near(SpawnPlacement.point(BEHIND, 1000.0, 0.0, ctx), Vector2(0, -1000), "behind")
	_near(SpawnPlacement.point(LEFT, 1000.0, 0.0, ctx), Vector2(1000, 0), "left of a southbound ship is east")
	_near(SpawnPlacement.point(RIGHT, 1000.0, 0.0, ctx), Vector2(-1000, 0), "right of a southbound ship is west")
	var east := _ctx(Vector2(300, 0))
	_near(SpawnPlacement.point(LEFT, 1000.0, 0.0, east), Vector2(0, -1000), "left of eastbound is up")
	_near(SpawnPlacement.point(RIGHT, 1000.0, 0.0, east), Vector2(0, 1000), "right of eastbound is down")


func test_above_and_below_are_world_axes_whatever_the_heading() -> void:
	for v: Vector2 in [Vector2(300, 0), Vector2(0, 300), Vector2(-200, -200), Vector2.ZERO]:
		var ctx := _ctx(v)
		_near(SpawnPlacement.point(ABOVE, 1300.0, 0.0, ctx), Vector2(0, -1300), "above %s" % v)
		_near(SpawnPlacement.point(BELOW, 1300.0, 0.0, ctx), Vector2(0, 1300), "below %s" % v)


func test_angle_offset_rotates_the_direction() -> void:
	_near(SpawnPlacement.point(AHEAD, 1000.0, 90.0, _ctx(Vector2(300, 0))), Vector2(0, 1000))


# --- row 2: anchor and objective ---

func test_anchor_is_measured_from_the_anchor_on_the_players_side() -> void:
	var ctx := _ctx()
	ctx.player.position = Vector2(0, 0)
	ctx.anchor = Vector2(3000, 0)
	_near(SpawnPlacement.point(ANCHOR, 100.0, 0.0, ctx), Vector2(2900, 0))


func test_objective_is_measured_from_the_nearest_objective_toward_the_player() -> void:
	var ctx := _ctx()
	ctx.objectives = [Vector2(0, 2400), Vector2(0, -2000)]
	_near(SpawnPlacement.point(OBJECTIVE, 300.0, 0.0, ctx), Vector2(0, -1700))
	# the exact point (300 px out) is inside the view floor, so a jittered one is used: still the objective rule
	assert_eq(SpawnPlacement.find(OBJECTIVE, 1300.0, 160.0, 0.0, ctx, _rng(), 32).rule, OBJECTIVE)


func test_objective_with_none_resolves_as_player_ahead() -> void:
	var ctx := _ctx(Vector2(300, 0))
	_near(SpawnPlacement.point(OBJECTIVE, 1300.0, 0.0, ctx), Vector2(1300, 0))
	var r := SpawnPlacement.find(OBJECTIVE, 1300.0, 0.0, 0.0, ctx, _rng())
	assert_true(r.ok)
	assert_eq(r.rule, AHEAD)
	assert_false(r.fallback)


# --- row 8: the 2500 px objective bound ---

func test_objective_bound_2499_and_2501() -> void:
	for case: Array in [[2400.0, OBJECTIVE], [2499.0, OBJECTIVE], [2501.0, AHEAD], [2600.0, AHEAD]]:
		var ctx := _ctx(Vector2(300, 0))
		ctx.objectives = [Vector2(0, case[0])]
		var r := SpawnPlacement.find(OBJECTIVE, 1300.0, 160.0, 0.0, ctx, _rng(), 32)
		assert_eq(r.rule, case[1], "objective at %s px" % case[0])
	var far := _ctx(Vector2(300, 0))
	far.objectives = [Vector2(0, 2600)]
	_near(SpawnPlacement.point(OBJECTIVE, 1300.0, 0.0, far), Vector2(1300, 0), "same distance, ahead")


# --- row 3: is_valid ---

func test_view_floor_boundary() -> void:
	var ctx := _ctx()
	assert_false(SpawnPlacement.is_valid(Vector2(ctx.view_floor - 1.0, 0), 0.0, ctx))
	assert_true(SpawnPlacement.is_valid(Vector2(ctx.view_floor + 1.0, 0), 0.0, ctx))


func test_view_floor_applies_to_anchor_and_objective_requests() -> void:
	var ctx := _ctx()
	ctx.anchor = Vector2(1500, 0)
	var r := SpawnPlacement.find(ANCHOR, 100.0, 0.0, 0.0, ctx, _rng())
	assert_true(r.ok)
	assert_gte((r.point as Vector2).distance_to(ctx.player.position), ctx.view_floor)


func test_sector_radius_rejects() -> void:
	var ctx := _ctx()
	ctx.origin = Vector2(5000, 0)
	assert_true(SpawnPlacement.is_valid(Vector2(5000 + 5999, 0), 0.0, ctx))
	assert_false(SpawnPlacement.is_valid(Vector2(5000 + 6001, 0), 0.0, ctx))


func test_interactable_reach_boundary() -> void:
	var ctx := _ctx()
	ctx.interactables = [Vector2(3000, 0)]
	assert_false(SpawnPlacement.is_valid(Vector2(3000 - 1319, 0), 1320.0, ctx))
	assert_true(SpawnPlacement.is_valid(Vector2(3000 - 1321, 0), 1320.0, ctx))


func test_other_anchor_separation_1199_and_1201() -> void:
	var ctx := _ctx()
	ctx.other_anchors = [Vector2(4000, 0)]
	assert_false(SpawnPlacement.is_valid(Vector2(4000 - 1199, 0), 0.0, ctx))
	assert_true(SpawnPlacement.is_valid(Vector2(4000 - 1201, 0), 0.0, ctx))


func test_hazard_footprint_plus_pad_rejects() -> void:
	var ctx := _ctx()
	var info := HazardInfo.new()
	info.position = Vector2(3000, 0)
	info.radius = 100.0
	ctx.hazard_infos = [info]
	assert_false(SpawnPlacement.is_valid(Vector2(3000 - 299, 0), 0.0, ctx))
	assert_true(SpawnPlacement.is_valid(Vector2(3000 - 301, 0), 0.0, ctx))


# --- row 10: anchor bound ---

func test_max_from_player_2001_rejected_2000_accepted_zero_is_unbounded() -> void:
	var ctx := _ctx()
	assert_false(SpawnPlacement.is_valid(Vector2(2001, 0), 0.0, ctx, 2000.0))
	assert_true(SpawnPlacement.is_valid(Vector2(2000, 0), 0.0, ctx, 2000.0))
	assert_true(SpawnPlacement.is_valid(Vector2(5000, 0), 0.0, ctx, 0.0))


func test_objective_anchor_lands_1200_to_2000_from_the_player_on_32_seeds() -> void:
	for objective_distance: float in [2400.0, 1500.0]:
		for s in range(32):
			var ctx := _ctx(Vector2(300, 0))
			ctx.objectives = [Vector2(0, objective_distance).rotated(float(s) * 0.37)]
			var r := SpawnPlacement.find(OBJECTIVE, 1300.0, 160.0, 400.0, ctx, _rng(s + 1), 8,
					ctx.anchor_max_player_distance)
			assert_true(r.ok, "seed %d at %.0f" % [s, objective_distance])
			var d := (r.point as Vector2).distance_to(ctx.player.position)
			assert_between(d, 1200.0, 2000.0, "seed %d at %.0f" % [s, objective_distance])


# --- row 4 and 5: find ---

func test_find_returns_the_exact_point_when_valid() -> void:
	var r := SpawnPlacement.find(AHEAD, 1300.0, 90.0, 0.0, _ctx(), _rng())
	assert_true(r.ok)
	assert_false(r.fallback)
	assert_eq(r.rule, AHEAD)
	_near(r.point, Vector2(1300, 0))


func test_find_jitters_when_the_exact_point_is_blocked() -> void:
	var ctx := _ctx()
	ctx.interactables = [Vector2(1300, 0)]
	var r := SpawnPlacement.find(AHEAD, 1300.0, 160.0, 200.0, ctx, _rng(), 64)
	assert_true(r.ok)
	assert_false(r.fallback)
	assert_gte((r.point as Vector2).distance_to(Vector2(1300, 0)), 200.0)


func test_find_falls_back_outside_view_when_the_whole_cone_is_blocked() -> void:
	var ctx := _ctx()
	ctx.other_anchors = [Vector2(1500, 0)]  # blocks every ahead candidate within 1200 px
	var r := SpawnPlacement.find(AHEAD, 1300.0, 20.0, 0.0, ctx, _rng())
	assert_true(r.ok)
	assert_true(r.fallback)
	assert_eq(r.rule, OUTSIDE)


func test_find_fails_without_ever_placing_in_view() -> void:
	var ctx := _ctx()
	var blockers: Array[Vector2] = []
	for i in range(8):
		blockers.append(Vector2(1300, 0).rotated(float(i) * PI / 4.0))
	ctx.other_anchors = blockers
	ctx.encounter_separation = 1000.0
	var r := SpawnPlacement.find(AHEAD, 1300.0, 90.0, 0.0, ctx, _rng())
	assert_false(r.ok)
	assert_false(r.fallback)
	# and a request under the view floor never succeeds
	var near := SpawnPlacement.find(AHEAD, 400.0, 90.0, 0.0, _ctx(), _rng(), 16)
	assert_false(near.ok)


func test_find_is_deterministic_per_seed() -> void:
	var ctx := _ctx()
	ctx.interactables = [Vector2(1300, 0)]
	for s in range(8):
		var a := SpawnPlacement.find(AHEAD, 1300.0, 160.0, 400.0, ctx, _rng(s), 8)
		var b := SpawnPlacement.find(AHEAD, 1300.0, 160.0, 400.0, ctx, _rng(s), 8)
		assert_eq(a.point, b.point)
		assert_eq(a.fallback, b.fallback)


# --- row 11: fallback order ---

## Blocks the whole ahead cone (and everything within 1200 px of ahead) with `other_anchors` at ahead, then the
## bearings in `blocked_deg`.
func _fallback_ctx(blocked_deg: Array) -> PlacementContext:
	var ctx := _ctx()
	ctx.encounter_separation = 600.0
	var blockers: Array[Vector2] = [Vector2(1300, 0)]
	for d: float in blocked_deg:
		blockers.append(Vector2(1300, 0).rotated(deg_to_rad(d)))
	ctx.other_anchors = blockers
	return ctx


func _angle_from_ahead(p: Vector2) -> float:
	return absf(rad_to_deg(Vector2(1, 0).angle_to(p)))


func test_fallback_prefers_plus_or_minus_45_and_the_side_is_fixed_per_seed() -> void:
	var sides := {}
	for s in range(16):
		var r := SpawnPlacement.find(AHEAD, 1300.0, 10.0, 0.0, _fallback_ctx([]), _rng(s))
		assert_true(r.fallback)
		assert_almost_eq(_angle_from_ahead(r.point), 45.0, 0.01, "seed %d" % s)
		var again := SpawnPlacement.find(AHEAD, 1300.0, 10.0, 0.0, _fallback_ctx([]), _rng(s))
		assert_eq(again.point, r.point)
		sides[signf(Vector2(1, 0).angle_to(r.point))] = true
	assert_eq(sides.size(), 2, "both sides occur across seeds")


func test_fallback_goes_to_90_when_45_is_blocked() -> void:
	for s in range(8):
		var r := SpawnPlacement.find(AHEAD, 1300.0, 10.0, 0.0, _fallback_ctx([45.0, -45.0]), _rng(s))
		assert_true(r.fallback)
		assert_almost_eq(_angle_from_ahead(r.point), 90.0, 0.01)


func test_fallback_goes_behind_only_when_everything_else_is_blocked() -> void:
	var r := SpawnPlacement.find(AHEAD, 1300.0, 10.0, 0.0,
			_fallback_ctx([45.0, -45.0, 90.0, -90.0, 135.0, -135.0]), _rng())
	assert_true(r.fallback)
	_near(r.point, Vector2(-1300, 0))
