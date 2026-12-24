extends GutTest
## LayoutLint (Phase 15 t8, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.9): one synthetic layout per rule that trips it,
## the pan-box rows (L2, L8), the L8 (b) structure rows, the L13 rows, the carrier-sized L2 boundary, the L9 warnings, a clean
## fixture and the every-layout sweep. Intent tests. Pure: layouts are built off-tree in code (or loaded from a fixture scene),
## nothing is instantiated from an enemy scene, no physics, no await. Prints only on failure (<= 200 lines).

const FIXTURE_ENEMY := "res://tests/helpers/fixture_enemy.tscn"
const COUNTING_ENEMY := "res://tests/helpers/fixture_counting_enemy.tscn"
const COUNTING_SCRIPT: GDScript = preload("res://tests/helpers/fixture_counting_enemy.gd")
const CLEAN_FIXTURE := "res://tests/helpers/fixture_lint_clean_layout.tscn"
const CARRIER := "res://assault/scenes/enemies/carrier/carrier.tscn"
const TENDER := "res://assault/scenes/enemies/laser_tender/laser_tender.tscn"
const FORTRESS := "res://assault/scenes/enemies/space_fortress/space_fortress.tscn"
const TURRET_GROUP := "res://assault/scenes/structures/turret_group/presets/assault_pair.tscn"
const LASER_FENCE := "res://assault/scenes/structures/laser_fence/laser_fence.tscn"
const JAMMER := "res://assault/scenes/enemies/jamming_structure/jamming_structure.tscn"
const SECTOR_JAMMER := "res://assault/scenes/enemies/sector_jammer/sector_jammer.tscn"
const EMP_ZONE := "res://assault/scenes/hazards/emp_zone/emp_zone.tscn"
const MINE := "res://assault/scenes/projectiles/enemy_ordnance/mine.tscn"
const MINEFIELD := "res://assault/scenes/hazards/minefield/minefield.tscn"
const HEAVY_EMPLACEMENT := "res://assault/scenes/enemies/heavy_emplacement/heavy_emplacement.tscn"
const LEVEL_1_BUDGET := "res://assault/scenes/levels/edelia/1/level_1_budget.tres"
const MAX_PRINT_LINES := 200

## A straight vertical pass at x 640, clean for the fixture enemy (no hull): 40 px above the view to 80 px below it.
const DOWN := [Vector2(640.0, -40.0), Vector2(640.0, 400.0), Vector2(640.0, 800.0)]

var _printed := 0


# ── builders ─────────────────────────────────────────────────────────────────────────────────────────────────────────

func _layout(budget: LayoutBudget = null) -> AssaultLayout:
	var l := AssaultLayout.new()
	l.name = "L"
	l.budget = budget
	autofree(l)
	return l


func _section(layout: AssaultLayout, sname: String, cleared := false, time := 30.0) -> LayoutSection:
	var s := LayoutSection.new()
	s.name = sname
	if cleared:
		s.end_condition = LevelSection.EndCondition.ENEMIES_CLEARED
		s.enemies_cleared_timeout = time
	else:
		s.duration = time
	layout.add_child(s)
	return s


func _wave(section: LayoutSection, trigger := 0.0, wname := "") -> LayoutWave:
	var w := LayoutWave.new()
	w.name = wname if wname != "" else "W%d" % section.get_child_count()
	w.trigger_time = trigger
	section.add_child(w)
	return w


func _spawn(wave: LayoutWave, scene_path: String = FIXTURE_ENEMY, points: Array = DOWN, speed := 240.0,
		sname := "") -> LayoutSpawn:
	var sp := LayoutSpawn.new()
	sp.name = sname if sname != "" else "S%d" % wave.get_child_count()
	sp.enemy = load(scene_path)
	var c := Curve2D.new()
	for p: Vector2 in points:
		c.add_point(p)
	sp.curve = c
	sp.speed = speed
	wave.add_child(sp)
	return sp


func _cue(spawn: LayoutSpawn, action: StringName, time := -1.0, stop := -1, params: Dictionary = {}) -> RouteCueMarker:
	var m := RouteCueMarker.new()
	m.action = action
	m.time = time
	m.stop = stop
	m.params = params
	spawn.add_child(m)
	return m


func _stop(spawn: LayoutSpawn, point: int, hold: float, speed_after := 0.0) -> RouteStopMarker:
	var m := RouteStopMarker.new()
	m.point = point
	m.hold = hold
	m.speed_after = speed_after
	spawn.add_child(m)
	return m


## A one-section, one-wave, one-spawn layout that lints clean (asserted by the baseline row).
func _one(points: Array = DOWN, scene_path: String = FIXTURE_ENEMY, cleared := false, time := 30.0) -> LayoutSpawn:
	var l := _layout()
	return _spawn(_wave(_section(l, "s", cleared, time)), scene_path, points)


func _lint_of(node: Node) -> Array[LintIssue]:
	var n := node
	while n != null and not (n is AssaultLayout):
		n = n.get_parent()
	return LayoutLint.check(n as AssaultLayout)


func _rules(issues: Array[LintIssue], severity: LintIssue.Severity = LintIssue.Severity.ERROR) -> Array:
	var out: Array = []
	for i in issues:
		if i.severity == severity and not out.has(String(i.rule)):
			out.append(String(i.rule))
	out.sort()
	return out


## The issues, printed (capped) only when a row fails.
func _show(issues: Array[LintIssue]) -> String:
	if _printed >= MAX_PRINT_LINES:
		return "(output cap reached)"
	var text := LayoutLint.format(issues, mini(20, MAX_PRINT_LINES - _printed))
	_printed += text.count("\n") + 1
	return text


## `rule` is among the ERRORs; with `only`, it is the only rule.
func _assert_error(node: Node, rule: String, only := true) -> Array[LintIssue]:
	var issues := _lint_of(node)
	var rules := _rules(issues)
	if only:
		assert_eq(rules, [rule], "only %s; got:\n%s" % [rule, _show(issues)])
	else:
		assert_has(rules, rule, "%s among the errors; got:\n%s" % [rule, _show(issues)])
	return issues


func _assert_clean(node: Node, why: String) -> void:
	var issues := _lint_of(node)
	assert_eq(issues.size(), 0, "%s; got:\n%s" % [why, _show(issues)])


# ── 0. Readers and the baseline ──────────────────────────────────────────────────────────────────────────────────────

func test_the_baseline_layout_lints_clean() -> void:
	_assert_clean(_one(), "the builders' baseline is clean, so every failing row changes one thing")


func test_the_carrier_hull_is_its_176_by_280_rectangle() -> void:
	var carrier: PackedScene = load(CARRIER)
	assert_eq(LayoutLint.hull_rect(carrier), Rect2(-88.0, -140.0, 176.0, 280.0))
	assert_eq(LayoutLint.hull_half_extent(carrier, Vector2.UP), 140.0, "half-size along the top edge's normal")
	assert_eq(LayoutLint.hull_half_extent(carrier, Vector2.LEFT), 88.0, "half-size along a side edge's normal")
	assert_eq(LayoutLint.hull_rect(load(FIXTURE_ENEMY)), Rect2(), "no body shape: a point hull")


func test_root_classes_walk_the_script_chain() -> void:
	var fortress := LayoutLint.root_classes(load(FORTRESS))
	assert_eq(fortress[0], &"SpaceFortress", "most derived first")
	assert_has(fortress, &"BaseEnemy")
	assert_has(LayoutLint.root_classes(load(HEAVY_EMPLACEMENT)), &"DefenseTurret", "the emplacement is a DefenseTurret")
	assert_has(LayoutLint.root_classes(load(SECTOR_JAMMER)), &"JammingStructure")


func test_the_lint_constructs_no_enemy() -> void:
	var sp := _one(DOWN, COUNTING_ENEMY)
	_cue(sp, &"burst", 1.0)
	var before: int = COUNTING_SCRIPT.inits
	LayoutLint.check(_layout_root(sp))
	assert_eq(COUNTING_SCRIPT.inits, before, "check() read the scene without constructing it")
	var probe := (load(COUNTING_ENEMY) as PackedScene).instantiate()
	assert_eq(COUNTING_SCRIPT.inits, before + 1, "control: the counter sees an instantiate()")
	probe.free()


func test_the_lint_constants_agree_with_the_runtime() -> void:
	assert_eq(LayoutSection.PAN, Vector2(ArenaCamera.H_LIMIT, ArenaCamera.V_LIMIT), "the pan box is the camera's")
	assert_eq(LayoutLint.PROJECTILE_MARGIN, ArenaCamera._PROJECTILE_MARGIN)
	assert_eq(LayoutLint.BEAM_HALF_WIDTH * 2.0, LaserRay._BEAM_WIDTH)
	assert_eq(LayoutLint.RAY_TILE, LaserRay._TILE)
	assert_eq(LayoutLint.EMP_VARIANT, EnemyMine.Variant.EMP)
	var follower: RouteFollower = autofree(RouteFollower.new())
	assert_eq(LayoutLint.FOLLOWER_MIN_EXIT_SPEED, follower.min_exit_speed, "L8 / L10's overrun uses the follower's exit floor")
	var cam: ArenaCamera = autofree(ArenaCamera.new())
	assert_eq(LayoutLint.world_rect().grow(LayoutLint.PROJECTILE_MARGIN), cam.projectile_world_rect(), "the projectile rect")


func _layout_root(node: Node) -> AssaultLayout:
	var n := node
	while n != null and not (n is AssaultLayout):
		n = n.get_parent()
	return n as AssaultLayout


func test_compile_problems_are_errors() -> void:
	var l := _layout()
	var w := _wave(_section(l, "s"))
	var none := _spawn(w)
	none.enemy = null
	var empty := _spawn(w, FIXTURE_ENEMY, [])
	var rules := _rules(LayoutLint.check(l))
	assert_has(rules, "no_enemy")
	assert_has(rules, "no_points")
	assert_not_null(empty)


# ── L1 route_shape ───────────────────────────────────────────────────────────────────────────────────────────────────

func test_l1_a_route_needs_two_points() -> void:
	_assert_error(_one([Vector2(640.0, -40.0)]), "route_shape")


func test_l1_speed_must_be_positive() -> void:
	var sp := _one()
	sp.speed = 0.0
	_assert_error(sp, "route_shape")


func test_l1_a_speed_zero_route_is_not_swept_against_a_looping_wall() -> void:
	# RouteTimeline clamps speed to 0.001 px/s: a ~1e6 s route. Swept per tick against a ray that never stops it would hang.
	var sp := _one()
	sp.speed = 0.0
	var section := sp.get_parent().get_parent() as LayoutSection
	var ev := LayoutEvent.new()
	ev.kind = LayoutEvent.LayoutEventKind.LASER_WALL
	ev.scene = _looping_wall()
	section.add_child(ev)
	assert_true(LayoutLint.wall_rays(ev.scene)[0]["loop"], "the wall's ray loops")
	var started := Time.get_ticks_msec()
	_assert_error(sp, "route_shape")
	assert_lt(Time.get_ticks_msec() - started, 2000, "the lint returned promptly")


func _looping_wall() -> PackedScene:
	var root := Node2D.new()
	root.name = "LoopWall"
	var ray: Node = (load("res://assault/scenes/hazards/laser_ray/laser_ray.tscn") as PackedScene).instantiate()
	ray.name = "Ray"
	ray.set(&"loop", true)
	ray.position = Vector2(640.0, 0.0)
	root.add_child(ray)
	ray.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps


func test_l1_a_near_zero_speed_or_a_huge_hold_is_not_swept_either() -> void:
	# Both pass "speed > 0" yet last ~1e7 s: too long for L1, so no swept rule may run on them (review A1).
	var slow := _one(ACROSS)
	slow.speed = 0.0001
	var wall := LayoutEvent.new()
	wall.kind = LayoutEvent.LayoutEventKind.LASER_WALL
	wall.scene = _looping_wall()
	(slow.get_parent().get_parent() as LayoutSection).add_child(wall)
	var crawl := _one(ACROSS)
	_stop(crawl, 0, 0.0) if false else null
	var c := crawl.curve
	c.add_point(Vector2(1400.0, 300.0))
	_stop(crawl, 1, 0.0, 0.01)
	var wall2 := LayoutEvent.new()
	wall2.kind = LayoutEvent.LayoutEventKind.LASER_WALL
	wall2.scene = _looping_wall()
	(crawl.get_parent().get_parent() as LayoutSection).add_child(wall2)
	var started := Time.get_ticks_msec()
	_assert_error(slow, "route_shape")
	_assert_error(crawl, "route_shape")
	assert_lt(Time.get_ticks_msec() - started, 2000, "the lint returned promptly")


func test_l1_a_stop_cannot_sit_on_the_first_point() -> void:
	var sp := _one()
	_stop(sp, 0, 1.0)
	_assert_error(sp, "route_shape")


func test_l1_a_route_longer_than_the_limit() -> void:
	var sp := _one()
	_stop(sp, 1, 70.0)
	_assert_error(sp, "route_shape")


# ── L2 no_pop_in ─────────────────────────────────────────────────────────────────────────────────────────────────────

func test_l2_point_zero_inside_the_view() -> void:
	_assert_error(_one([Vector2(640.0, 100.0), Vector2(640.0, 800.0)]), "no_pop_in")


func test_l2_a_carrier_150_px_above_the_top_edge_pops_in_and_160_px_does_not() -> void:
	# 176 x 280: it needs its 140 px half-height + 16 px margin = 156 px above the top edge, not its 165 px half-diagonal.
	var bad := _one([Vector2(640.0, -150.0), Vector2(640.0, 1100.0)], CARRIER)
	var issues := _assert_error(bad, "no_pop_in")
	var good := _one([Vector2(640.0, -160.0), Vector2(640.0, 1100.0)], CARRIER)
	_assert_clean(good, "160 px above clears 140 + 16")
	assert_gt(issues.size(), 0)


func test_l2_a_world_spawn_is_checked_over_the_pan_box() -> void:
	# 200 px above the at-rest view, but inside the view panned 380 px up.
	var pts := [Vector2(640.0, -200.0), Vector2(640.0, 900.0)]
	var world := _one(pts)
	world.anchor = AssaultFrame.RouteSpawnAnchor.WORLD
	_assert_error(world, "no_pop_in")
	var xview := _one(pts)
	xview.anchor = AssaultFrame.RouteSpawnAnchor.WORLD_X_VIEW_Y
	_assert_clean(xview, "WORLD_X_VIEW_Y follows the pan's y: exact")
	var spawn_frame := _one(pts)
	_assert_clean(spawn_frame, "control: VIEW_AT_SPAWN moves with the view, exact in its own frame")


func test_l2_a_world_spawn_is_tested_against_every_pan_not_only_the_corners() -> void:
	# 20 px left of the at-rest view, and outside it at all four corners' y range, but 80 px inside the view panned (-100, 0).
	var w := _one([Vector2(-20.0, 360.0), Vector2(1400.0, 360.0)])
	w.anchor = AssaultFrame.RouteSpawnAnchor.WORLD
	_assert_error(w, "no_pop_in")
	assert_eq(LayoutLint.spawn_views(AssaultFrame.RouteSpawnAnchor.WORLD), Rect2(-100.0, -380.0, 1480.0, 1480.0))
	assert_eq(LayoutLint.spawn_views(AssaultFrame.RouteSpawnAnchor.WORLD_X_VIEW_Y), Rect2(-100.0, 0.0, 1480.0, 720.0))
	assert_eq(LayoutLint.spawn_views(AssaultFrame.RouteSpawnAnchor.VIEW_AT_SPAWN), Rect2(0.0, 0.0, 1280.0, 720.0))


func test_l2_a_world_spawn_above_every_view_is_clean() -> void:
	var w := _one([Vector2(640.0, -400.0), Vector2(640.0, 900.0)])
	w.anchor = AssaultFrame.RouteSpawnAnchor.WORLD
	_assert_clean(w, "20 px above the view panned 380 px up")
	var edge := _one([Vector2(640.0, -390.0), Vector2(640.0, 900.0)])
	edge.anchor = AssaultFrame.RouteSpawnAnchor.WORLD
	_assert_error(edge, "no_pop_in")


func test_l2_a_world_spawn_beside_the_view_is_checked_over_the_horizontal_pan() -> void:
	var pts := [Vector2(-60.0, 300.0), Vector2(1400.0, 300.0)]
	var xview := _one(pts)
	xview.anchor = AssaultFrame.RouteSpawnAnchor.WORLD_X_VIEW_Y
	_assert_error(xview, "no_pop_in", false)


# ── L3 no_pop_out ────────────────────────────────────────────────────────────────────────────────────────────────────

func test_l3_a_route_ending_inside_the_view() -> void:
	_assert_error(_one([Vector2(640.0, -40.0), Vector2(640.0, 400.0)]), "no_pop_out")


func test_l3_a_final_leg_under_the_minimum_exit_speed() -> void:
	var sp := _one()
	_stop(sp, 1, 0.0, 60.0)
	_assert_error(sp, "no_pop_out")


# ── L4 cue_valid ─────────────────────────────────────────────────────────────────────────────────────────────────────

func test_l4_an_unknown_action() -> void:
	var sp := _one()
	_cue(sp, &"nope", 1.0)
	_assert_error(sp, "cue_valid")


func test_l4_an_unknown_param() -> void:
	var sp := _one()
	_cue(sp, &"burst", 1.0, -1, {"zz": 1})
	_assert_error(sp, "cue_valid")


func test_l4_a_route_param_naming_no_launch_path() -> void:
	var sp := _one()
	_cue(sp, &"burst", 1.0, -1, {"route": "Missing"})
	var issues := _assert_error(sp, "cue_valid")
	var found := false
	for i in issues:
		found = found or i.message.contains("Missing")
	assert_true(found, "the missing launch path is named")


func test_l4_a_tender_route_param_naming_no_launch_path() -> void:
	var sp := _one()
	_cue(sp, &"burst", 1.0, -1, {"route_a": "PortPath"})
	var issues := _assert_error(sp, "cue_valid")
	var found := false
	for i in issues:
		found = found or i.message.contains("route_a names launch path 'PortPath'")
	assert_true(found, "route_a is read as a launch path name; got:\n%s" % _show(issues))


func test_l4_a_cue_after_the_route_ends() -> void:
	var sp := _one()
	_cue(sp, &"wait", 10.0)
	_assert_error(sp, "cue_valid")


func test_l4_a_cue_on_a_ship_with_no_actions() -> void:
	var sp := _one(DOWN, "res://assault/scenes/allies/ally_fighter/ally_fighter.tscn")
	_cue(sp, &"wait", 1.0)
	_assert_error(sp, "cue_valid", false)


# ── L5 stop_fits ─────────────────────────────────────────────────────────────────────────────────────────────────────

func test_l5_a_needs_stop_action_off_a_stop() -> void:
	var sp := _one()
	_stop(sp, 1, 6.0)
	_cue(sp, &"long", 0.5)
	_assert_error(sp, "stop_fits")
	var fits := _one()
	_stop(fits, 1, 6.0)
	_cue(fits, &"long", -1.0, 0, {})
	_assert_clean(fits, "control: on the stop, 5 s inside a 6 s hold")


func test_l5_an_ends_route_cue_before_another_cue() -> void:
	var sp := _one()
	_cue(sp, &"finale", 0.5)
	_cue(sp, &"burst", 1.0)
	_assert_error(sp, "stop_fits")


# ── L6 fire_in_frame ─────────────────────────────────────────────────────────────────────────────────────────────────

func test_l6_firing_from_the_frame_edge() -> void:
	var sp := _one([Vector2(10.0, -40.0), Vector2(10.0, 800.0)])
	_cue(sp, &"burst", 1.0)
	_assert_error(sp, "fire_in_frame")
	var mid := _one([Vector2(30.0, -40.0), Vector2(30.0, 800.0)])
	_cue(mid, &"burst", 1.0)
	_assert_clean(mid, "control: the same burst from x 30, 6 px inside the margin")


func test_l6_checks_the_mirrored_copy_too() -> void:
	var sp := _one([Vector2(400.0, -40.0), Vector2(400.0, 300.0), Vector2(1260.0, 300.0), Vector2(1260.0, 800.0)])
	sp.mirror = true
	_cue(sp, &"burst", 1.0)  # (400, 200) and its mirror (880, 200): both fine
	_assert_clean(sp, "both copies fire inside")
	var late := _one([Vector2(400.0, -40.0), Vector2(400.0, 300.0), Vector2(1270.0, 300.0), Vector2(1270.0, 800.0)])
	late.mirror = true
	_cue(late, &"burst", 4.5)  # reaches x 1270 (mirror: x 10) at 5.04 s, inside the 1 s burst
	_assert_error(late, "fire_in_frame")


# ── L7 strict_only ───────────────────────────────────────────────────────────────────────────────────────────────────

func test_l7_an_own_spawn_off_the_allowlist() -> void:
	var sp := _one()
	sp.motion = SpawnEntryResource.LayoutMotion.OWN
	_assert_error(sp, "strict_only")
	var fortress := _one(DOWN, FORTRESS)
	fortress.motion = SpawnEntryResource.LayoutMotion.OWN
	_assert_clean(fortress, "control: the fortress is on the allowlist")


# ── L8 clears_in_time ────────────────────────────────────────────────────────────────────────────────────────────────

func test_l8_a_route_ship_that_outlives_the_timeout() -> void:
	_assert_error(_one(DOWN, FIXTURE_ENEMY, true, 2.0), "clears_in_time")
	_assert_clean(_one(DOWN, FIXTURE_ENEMY, true, 10.0), "control: 3.5 s of route + 3.1 s of worst exit fits 10 s")


func test_l8_the_exit_overrun_is_taken_at_the_worst_pan() -> void:
	# Ends at y 740 heading down at 120 px/s: at rest the projectile rect's bottom (1164) is 424 px away (3.53 s); spawned with
	# the camera panned 380 px up, the end is at world y 360, 804 px away (6.70 s). Route 780 px / 120 = 6.5 s.
	var pts := [Vector2(640.0, -40.0), Vector2(640.0, 740.0)]
	var tl := RouteTimeline.new(_route(pts, 120.0))
	assert_almost_eq(LayoutLint.exit_overrun(tl, Rect2(), AssaultFrame.RouteSpawnAnchor.WORLD), 424.0 / 120.0, 1e-6,
			"a WORLD route's end does not move with the pan")
	assert_almost_eq(LayoutLint.exit_overrun(tl, Rect2(), AssaultFrame.RouteSpawnAnchor.VIEW_AT_SPAWN), 804.0 / 120.0,
			1e-6, "worst over the pan box")
	# 6.5 + 3.53 = 10.03 s fits 12 s at rest; 6.5 + 6.70 = 13.2 s does not.
	var sp := _one(pts, FIXTURE_ENEMY, true, 12.0)
	sp.speed = 120.0
	_assert_error(sp, "clears_in_time")
	var roomy := _one(pts, FIXTURE_ENEMY, true, 14.0)
	roomy.speed = 120.0
	_assert_clean(roomy, "control: 14 s covers the worst pan")


func test_l8_the_worst_pan_can_lie_inside_the_box() -> void:
	# Ends at (640, -400) heading down. Spawned at pan y < 20 the end is above every view (freed at once); at pan y 20 it is at
	# world y -380, the top of the views, 1544 px from the projectile rect's bottom: the worst, inside the box (review A2).
	var tl := RouteTimeline.new(_route([Vector2(640.0, -600.0), Vector2(640.0, -400.0)], 120.0))
	assert_almost_eq(LayoutLint.exit_overrun(tl, Rect2(), AssaultFrame.RouteSpawnAnchor.VIEW_AT_SPAWN), 1544.0 / 120.0, 1e-6)
	assert_almost_eq(LayoutLint.exit_overrun(tl, Rect2(), AssaultFrame.RouteSpawnAnchor.WORLD_X_VIEW_Y), 1544.0 / 120.0, 1e-6)
	assert_eq(LayoutLint.exit_overrun(tl, Rect2(), AssaultFrame.RouteSpawnAnchor.WORLD), 0.0, "a WORLD end above the views")
	# A hull reaches the views from further out: a 40 x 40 box centred 15 px above them still meets them (its bottom edge 5 px
	# inside), and the centre is inside the projectile rect (64 px), so the follower keeps it; a point hull there is freed at once.
	# (A hull taller than 2 x 64 px never widens the kept set: past 64 px the centre has left the projectile rect, and the
	# follower frees on that too.)
	var hull := Rect2(-20.0, -20.0, 40.0, 40.0)
	var tl2 := RouteTimeline.new(_route([Vector2(640.0, -600.0), Vector2(640.0, -395.0)], 120.0))
	assert_almost_eq(LayoutLint.exit_overrun(tl2, hull, AssaultFrame.RouteSpawnAnchor.WORLD), (1164.0 + 395.0) / 120.0, 1e-3,
			"a centre at y -395 has its hull's bottom edge 5 px inside the views at -380")
	assert_eq(LayoutLint.exit_overrun(tl2, Rect2(), AssaultFrame.RouteSpawnAnchor.WORLD), 0.0, "control: a point hull is freed")
	var carrier := LayoutLint.hull_rect(load(CARRIER))
	var tl3 := RouteTimeline.new(_route([Vector2(640.0, -700.0), Vector2(640.0, -519.0)], 120.0))
	assert_eq(LayoutLint.exit_overrun(tl3, carrier, AssaultFrame.RouteSpawnAnchor.WORLD), 0.0,
			"a carrier centre at y -519 meets the views but is beyond the projectile rect (-444): freed, as the follower does")


func test_l8_an_end_off_every_view_has_no_overrun() -> void:
	var tl := RouteTimeline.new(_route([Vector2(640.0, 300.0), Vector2(640.0, 1180.0)], 240.0))
	assert_eq(LayoutLint.exit_overrun(tl, Rect2(), AssaultFrame.RouteSpawnAnchor.WORLD), 0.0,
			"below y 1100 at every pan: freed on the end tick")


func test_l8_an_ends_route_cue_counts_its_own_exit() -> void:
	# Down, then off to the left: the natural end (-40, 300) is 4.25 s of route + 224 px / 240 = 0.93 s of exit (from world
	# x 60 at the worst pan) = 5.18 s. `finale` at 1.4 s ends the route at (640, 296) heading down: 1.4 s + 1248 px / 240 (from
	# world y -84 at the worst pan) = 6.6 s.
	var pts := [Vector2(640.0, -40.0), Vector2(640.0, 300.0), Vector2(-40.0, 300.0)]
	var plain := _one(pts, FIXTURE_ENEMY, true, 5.5)
	_assert_clean(plain, "control: the natural end fits 5.5 s")
	var ended := _one(pts, FIXTURE_ENEMY, true, 5.5)
	_cue(ended, &"finale", 1.4)
	_assert_error(ended, "clears_in_time")


func test_l8_never_ending_ordnance() -> void:
	var sp := _one(DOWN, FIXTURE_ENEMY, true, 60.0)
	_stop(sp, 1, 6.0)
	_cue(sp, &"long", -1.0, 0)
	_assert_error(sp, "clears_in_time")


func test_l8_b_a_turret_group_in_an_enemies_cleared_section() -> void:
	_assert_own_cleared(TURRET_GROUP, true)


func test_l8_b_a_laser_fence_in_an_enemies_cleared_section() -> void:
	_assert_own_cleared(LASER_FENCE, true)


func test_l8_b_a_jammer_in_an_enemies_cleared_section() -> void:
	_assert_own_cleared(JAMMER, true)


func test_l8_b_the_fortress_may_hold_an_enemies_cleared_section() -> void:
	_assert_own_cleared(FORTRESS, false)


func _assert_own_cleared(scene_path: String, fails: bool) -> void:
	var sp := _one(DOWN, scene_path, true, 10.0)
	sp.motion = SpawnEntryResource.LayoutMotion.OWN
	if fails:
		_assert_error(sp, "clears_in_time")
	else:
		_assert_clean(sp, "the fortress passes L7 and L8 (b)")
	var dur := _one(DOWN, scene_path)
	dur.motion = SpawnEntryResource.LayoutMotion.OWN
	_assert_clean(dur, "control: the same OWN spawn in a DURATION section")


# ── L9 laser_crossing (WARNING only) ─────────────────────────────────────────────────────────────────────────────────

const ACROSS := [Vector2(-40.0, 300.0), Vector2(1320.0, 300.0)]


func _column(section: LayoutSection, at: float, x: int) -> LayoutEvent:
	var ev := LayoutEvent.new()
	ev.kind = LayoutEvent.LayoutEventKind.LASER_COLUMNS
	ev.trigger_time = at
	ev.columns = PackedInt32Array([x])
	section.add_child(ev)
	return ev


func test_l9_crossing_a_column_in_its_charge_up_is_a_warning_not_an_error() -> void:
	var sp := _one(ACROSS)
	var section := sp.get_parent().get_parent() as LayoutSection
	var ev := _column(section, 1.0, 640)
	# The ship reaches x 640 at 680 / 240 = 2.83 s: after the column appears, before it turns lethal.
	assert_lt(680.0 / 240.0, ev.trigger_time + LaserRay.lethal_window(ev.warn, ev.active).x, "the crossing is in the charge-up")
	var issues := _lint_of(sp)
	assert_eq(_rules(issues), [], "no ERROR; got:\n%s" % _show(issues))
	assert_eq(_rules(issues, LintIssue.Severity.WARNING), ["laser_crossing"], _show(issues))


func test_l9_crossing_a_laser_wall_ray_is_a_warning_not_an_error() -> void:
	# The default wall's Laser3 sits at x 196 (strip 168 ... 224) with the event at the frame's origin.
	var sp := _one([Vector2(196.0, -40.0), Vector2(196.0, 800.0)])
	var section := sp.get_parent().get_parent() as LayoutSection
	var ev := LayoutEvent.new()
	ev.kind = LayoutEvent.LayoutEventKind.LASER_WALL
	ev.trigger_time = 0.0
	section.add_child(ev)
	var issues := _lint_of(sp)
	assert_eq(_rules(issues), [], "no ERROR; got:\n%s" % _show(issues))
	var warned: Array = []
	for i in issues:
		if i.rule == &"laser_crossing":
			warned.append(i.message)
	assert_eq(warned.size(), 1, _show(issues))
	assert_true(warned.size() == 1 and String(warned[0]).contains("Laser3"), "the ray is named: %s" % [warned])


func test_l9_no_warning_after_the_columns_window() -> void:
	var l := _layout()
	var section := _section(l, "s")
	var ev := _column(section, 0.0, 640)
	var after := LaserRay.lethal_window(ev.warn, ev.active).y
	_spawn(_wave(section, after + 0.5), FIXTURE_ENEMY, ACROSS)
	_assert_clean(l, "the column dissolved before the ship arrives")
	var l2 := _layout()
	var s2 := _section(l2, "s")
	_column(s2, 0.0, 300)
	_spawn(_wave(s2, 0.0), FIXTURE_ENEMY, [Vector2(640.0, -40.0), Vector2(640.0, 800.0)])
	_assert_clean(l2, "a route that never reaches the column's x")


func test_wall_rays_reads_the_default_wall() -> void:
	var rays := LayoutLint.wall_rays(load(LayoutEvent.DEFAULT_WALL_PATH))
	assert_eq(rays.size(), 12, "12 rays")
	assert_eq(rays[3]["name"], &"Laser3")
	assert_eq(rays[3]["position"], Vector2(196.0, 0.0))
	assert_eq(rays[3]["warn"], 3.0, "set on the wall")
	assert_eq(rays[3]["active"], 4.0, "the script default")
	assert_eq(rays[3]["segments"], 12)
	assert_false(rays[3]["loop"])


# ── L10 density ──────────────────────────────────────────────────────────────────────────────────────────────────────

func _density_layout(ceiling: Variant) -> AssaultLayout:
	var b := LayoutBudget.new()
	b.class_groups = {&"fixtures": [&"BaseEnemy"]}
	if ceiling != null:
		b.peak = {&"s": {&"fixtures": ceiling}}
	var l := _layout(b)
	var w := _wave(_section(l, "s"))
	_spawn(w, FIXTURE_ENEMY, DOWN, 240.0, "A")
	_spawn(w, FIXTURE_ENEMY, [Vector2(300.0, -40.0), Vector2(300.0, 800.0)], 240.0, "B")
	return l


func test_l10_two_ships_alive_over_a_ceiling_of_one() -> void:
	_assert_error(_density_layout(1), "density")
	_assert_clean(_density_layout(2), "a ceiling of 2")
	_assert_clean(_density_layout(null), "a section the budget does not list")


func test_l10_lifetimes_are_half_open() -> void:
	assert_eq(LayoutLint.peak_concurrency([Vector2(0, 2), Vector2(2, 4)]).x, 1.0, "one ends as the next starts")
	assert_eq(LayoutLint.peak_concurrency([Vector2(0, 2), Vector2(1, 4), Vector2(1.5, 1.8)]).x, 3.0)


func test_l10_budget_groups_and_ceilings() -> void:
	var b := LayoutBudget.new()
	assert_eq(b.group_of([&"Fighter", &"BaseEnemy"]), &"fighters")
	assert_eq(b.group_of([&"Carrier"]), &"heavies")
	assert_eq(b.group_of([&"SpaceFortress"]), &"", "a boss is not counted")
	b.peak = {&"deep_space": {&"fighters": 20.0}}
	assert_eq(b.ceiling(&"deep_space", &"fighters"), 20.0)
	assert_eq(b.ceiling(&"deep_space", &"heavies"), 0.0, "a group a listed section leaves out: none allowed")
	assert_eq(b.ceiling(&"other", &"fighters"), INF, "a section not listed is not checked")


# ── L11 names ────────────────────────────────────────────────────────────────────────────────────────────────────────

func test_l11_two_sections_with_one_name() -> void:
	var l := _layout()
	var a := _section(l, "A")
	a.section_name = &"same"
	_spawn(_wave(a, 0.0, "W"), FIXTURE_ENEMY, DOWN, 240.0, "X")
	var b := _section(l, "B")
	b.section_name = &"same"
	_spawn(_wave(b, 0.0, "W"), FIXTURE_ENEMY, DOWN, 240.0, "X")
	_assert_error(l, "names")


func test_l11_a_name_param_must_name_a_live_spawn() -> void:
	var l := _layout()
	var w := _wave(_section(l, "s"), 0.0, "W")
	var sp := _spawn(w, FIXTURE_ENEMY, DOWN, 240.0, "Lead")
	_cue(sp, &"wait", 1.0, -1, {"target": "s/W/Ghost"})
	var issues := _assert_error(l, "names", false)  # `wait` has no `target` param: cue_valid too
	var l2 := _layout()
	var s2 := _section(l2, "s")
	var lead := _spawn(_wave(s2, 0.0, "W"), FIXTURE_ENEMY, DOWN, 240.0, "Lead")
	_spawn(_wave(s2, 2.0, "Late"), FIXTURE_ENEMY, DOWN, 240.0, "Ward")
	_cue(lead, &"wait", 1.0, -1, {"target": "s/Late/Ward"})  # Ward spawns at 2.0 s, the cue fires at 1.0 s
	var late := LayoutLint.check(l2)
	var not_alive := false
	for i in late:
		not_alive = not_alive or (i.rule == &"names" and i.message.contains("not alive"))
	assert_true(not_alive, "a spawn not yet alive at the cue; got:\n%s" % _show(late))
	assert_gt(issues.size(), 0)


func test_l11_a_mirror_copy_name_cannot_collide_with_a_sibling() -> void:
	var l := _layout()
	var w := _wave(_section(l, "s"), 0.0, "W")
	var x := _spawn(w, FIXTURE_ENEMY, DOWN, 240.0, "X")
	x.mirror = true
	_spawn(w, FIXTURE_ENEMY, [Vector2(300.0, -40.0), Vector2(300.0, 800.0)], 240.0, "X_m")
	var issues := _assert_error(l, "names")
	var named := false
	for i in issues:
		named = named or i.message.contains("s/W/X_m")
	assert_true(named, _show(issues))
	var ok := _layout()
	var w2 := _wave(_section(ok, "s"), 0.0, "W")
	var y := _spawn(w2, FIXTURE_ENEMY, DOWN, 240.0, "X")
	y.mirror = true
	y.train_count = 2
	y.train_spacing = 0.5
	_assert_clean(ok, "control: X, X_m, X_t1, X_t1_m are distinct")


# ── L12 section_time (WARNING only) ──────────────────────────────────────────────────────────────────────────────────

func test_l12_waves_and_ships_past_a_duration_section_warn() -> void:
	var l := _layout()
	var s := _section(l, "s", false, 5.0)
	_spawn(_wave(s, 6.0), FIXTURE_ENEMY)
	var issues := LayoutLint.check(l)
	assert_eq(_rules(issues), [], "no ERROR; got:\n%s" % _show(issues))
	var n := 0
	for i in issues:
		if i.rule == &"section_time":
			n += 1
	assert_eq(n, 2, "a late wave and a ship past the end; got:\n%s" % _show(issues))


# ── L13 no_emp_in_assault ────────────────────────────────────────────────────────────────────────────────────────────

func test_l13_an_emp_zone() -> void:
	var sp := _one(DOWN, EMP_ZONE)
	sp.motion = SpawnEntryResource.LayoutMotion.OWN
	_assert_error(sp, "no_emp_in_assault", false)


func test_l13_a_sector_jammer() -> void:
	var sp := _one(DOWN, SECTOR_JAMMER)
	sp.motion = SpawnEntryResource.LayoutMotion.OWN
	_assert_error(sp, "no_emp_in_assault")
	var local := _one(DOWN, JAMMER)
	local.motion = SpawnEntryResource.LayoutMotion.OWN
	_assert_clean(local, "control: a local jammer is no EMP threat")


func test_l13_an_emp_variant_mine() -> void:
	var sp := _one(DOWN, MINE)
	sp.initial_props = {"variant": EnemyMine.Variant.EMP}
	_assert_error(sp, "no_emp_in_assault", false)
	var plain := _one(DOWN, MINE)
	var issues := _lint_of(plain)
	assert_does_not_have(_rules(issues), "no_emp_in_assault", "control: a proximity mine")
	var emp_scene := _one(DOWN, "res://assault/scenes/projectiles/enemy_ordnance/mines/emp_mine.tscn")
	_assert_error(emp_scene, "no_emp_in_assault", false)


func test_l13_an_emp_laying_minefield() -> void:
	var sp := _one(DOWN, MINEFIELD)
	sp.initial_props = {"w_emp": 0.5}
	_assert_error(sp, "no_emp_in_assault", false)
	var plain := _one(DOWN, MINEFIELD)
	assert_does_not_have(_rules(_lint_of(plain)), "no_emp_in_assault", "control: the default minefield (w_emp 0)")


func test_l13_an_emp_lay_cue() -> void:
	var sp := _one()
	_cue(sp, &"lay", 1.0, -1, {"variant": "EMP"})
	_assert_error(sp, "no_emp_in_assault", false)
	var int_variant := _one()
	_cue(int_variant, &"lay", 1.0, -1, {"variant": 5})
	_assert_error(int_variant, "no_emp_in_assault", false)


# ── Per difficulty (Phase 16 t10b) and L14 difficulty_mask ───────────────────────────────────────────────────────────

const TWIN_DRONE := "res://assault/scenes/enemies/twin_laser_drone/twin_laser_drone.tscn"


## One `[marker node, its layout]` per kind of node that carries a mask; each layout lints clean while the mask is left alone.
func _maskable() -> Dictionary:
	var spawn := _one()
	var cue_spawn := _one()
	var cue := _cue(cue_spawn, &"wait", 1.0)
	var bay_spawn := _one()
	var path := RouteLaunchPath.new()
	path.name = "Bay"
	bay_spawn.add_child(path)
	var bay_cue := RouteCueMarker.new()
	bay_cue.action = &"wait"
	bay_cue.time = 1.0
	path.add_child(bay_cue)
	var path_curve := Curve2D.new()
	for p: Vector2 in DOWN:
		path_curve.add_point(p)
	path.curve = path_curve
	var event_spawn := _one()
	var event := _column(event_spawn.get_parent().get_parent() as LayoutSection, 0.0, 300)
	return {
		"spawn": [spawn, _layout_root(spawn)],
		"cue": [cue, _layout_root(cue)],
		"launch path cue": [bay_cue, _layout_root(bay_cue)],
		"event": [event, _layout_root(event)],
	}


func test_l14_a_mask_with_no_difficulty_or_a_bit_above_3_is_an_error_at_every_difficulty() -> void:
	# 31 has all four difficulties and a stray bit: only the "bit above 3" half of the rule catches it.
	for mask: int in [0, 16, 31]:
		var rows := _maskable()
		for kind: String in rows:
			var node: Node = rows[kind][0]
			var l: AssaultLayout = rows[kind][1]
			node.set(&"difficulty_mask", mask)
			for level: int in EnemyDifficulty.Level.values():
				var issues := LayoutLint.check(l, level)
				var why := "%s mask %d at %s; got:\n%s" % [kind, mask, EnemyDifficulty.NAMES[level], _show(issues)]
				assert_eq(issues.size(), 1, why)
				if issues.size() == 1:
					assert_eq(issues[0].rule, &"difficulty_mask", why)
					assert_true(issues[0].is_error(), why)
					assert_eq(issues[0].node_path, l.get_path_to(node), why)
	assert_eq(LayoutLint.RULE_IDS[&"difficulty_mask"], "L14")


func test_l14_all_four_or_one_difficulty_is_legal() -> void:
	for mask: int in [EnemyDifficulty.MASK_ALL, EnemyDifficulty.bit(EnemyDifficulty.Level.HARD)]:
		var rows := _maskable()
		for kind: String in rows:
			(rows[kind][0] as Node).set(&"difficulty_mask", mask)
			for level: int in EnemyDifficulty.Level.values():
				var issues := LayoutLint.check(rows[kind][1], level)
				assert_eq(issues.size(), 0, "%s mask %d at %s:\n%s" % [kind, mask, EnemyDifficulty.NAMES[level], _show(issues)])


func test_l11_a_partner_masked_out_at_easy_fails_at_easy_only() -> void:
	var l := _layout()
	var w := _wave(_section(l, "s"), 0.0, "W")
	var lead := _spawn(w, TWIN_DRONE, [Vector2(640.0, -100.0), Vector2(640.0, 900.0)], 240.0, "Lead")
	var ward := _spawn(w, TWIN_DRONE, [Vector2(400.0, -100.0), Vector2(400.0, 900.0)], 240.0, "Ward")
	ward.difficulty_mask = EnemyDifficulty.MASK_ALL & ~EnemyDifficulty.bit(EnemyDifficulty.Level.EASY)
	_cue(lead, &"beam_on", 1.0, -1, {"partner": "s/W/Ward"})
	var normal := LayoutLint.check(l)
	assert_eq(normal.size(), 0, "the default difficulty is Normal, where the partner exists:\n%s" % _show(normal))
	var easy := LayoutLint.check(l, EnemyDifficulty.Level.EASY)
	assert_eq(_rules(easy), ["names"], _show(easy))
	assert_true(easy.size() == 1 and easy[0].message.contains("s/W/Ward"), _show(easy))


func test_l10_a_very_hard_only_spawn_counts_against_the_same_budget() -> void:
	var l := _density_layout(2)
	var w := l.sections()[0].waves()[0]
	var extra := _spawn(w, FIXTURE_ENEMY, [Vector2(900.0, -40.0), Vector2(900.0, 800.0)], 240.0, "C")
	extra.difficulty_mask = EnemyDifficulty.bit(EnemyDifficulty.Level.VERY_HARD)
	for level: int in [EnemyDifficulty.Level.EASY, EnemyDifficulty.Level.NORMAL, EnemyDifficulty.Level.HARD]:
		var issues := LayoutLint.check(l, level)
		assert_eq(issues.size(), 0, "two ships at %s:\n%s" % [EnemyDifficulty.NAMES[level], _show(issues)])
	var very_hard := LayoutLint.check(l, EnemyDifficulty.Level.VERY_HARD)
	assert_eq(_rules(very_hard), ["density"], "three ships against the one ceiling of 2:\n%s" % _show(very_hard))


func test_a_masked_off_emp_wall_is_skipped() -> void:
	var sp := _one()
	var section := sp.get_parent().get_parent() as LayoutSection
	var ev := LayoutEvent.new()
	ev.kind = LayoutEvent.LayoutEventKind.LASER_WALL
	ev.scene = load(EMP_ZONE)  # not a wall: only there so the event-scene rule has something to refuse
	ev.difficulty_mask = EnemyDifficulty.bit(EnemyDifficulty.Level.HARD)
	section.add_child(ev)
	var l := _layout_root(sp)
	assert_eq(_rules(LayoutLint.check(l, EnemyDifficulty.Level.HARD)), ["no_emp_in_assault"])
	var normal := LayoutLint.check(l)
	assert_eq(normal.size(), 0, "the event does not exist at Normal:\n%s" % _show(normal))


# ── L15 launch_outlives_ship (Phase 18 t3) ──────────────────────────────────────────────────────────────────────────

## A `RouteLaunchPath` child of `spawn`, a straight drop of `length` px at `speed` px/s from the launch point.
func _launch_path(spawn: LayoutSpawn, pname: String, length: float, speed: float) -> void:
	var path := RouteLaunchPath.new()
	path.name = pname
	var c := Curve2D.new()
	c.add_point(Vector2.ZERO)
	c.add_point(Vector2(0.0, length))
	path.curve = c
	path.speed = speed
	spawn.add_child(path)


## A carrier on an 8 s straight pass whose port launch at `at` s outlives the cue by 6.3 s (doors 0.8 + spacing 0.5 + a 5 s
## launch route), so a cue at 1.7 s is the last one whose drones are done with when the carrier's route ends.
func _carrier_launching(at: float) -> LayoutSpawn:
	var sp := _one([Vector2(640.0, -200.0), Vector2(640.0, 1000.0)], CARRIER)
	sp.speed = 150.0
	_launch_path(sp, "Drones", 1500.0, 300.0)
	_cue(sp, &"launch", at, -1, {"route": "Drones"})
	return sp


func test_l15_a_carrier_leaving_half_a_second_too_early_is_an_error() -> void:
	var issues := _assert_error(_carrier_launching(2.2), "launch_outlives_ship")
	assert_eq(LayoutLint.RULE_IDS.get(&"launch_outlives_ship", ""), "L15")
	for i in issues:
		if i.rule == &"launch_outlives_ship":
			assert_string_contains(i.message, "0.50 s", "the message says how much too early")


func test_l15_a_carrier_leaving_in_time_is_clean() -> void:
	_assert_clean(_carrier_launching(1.69), "the drones' tail ends inside the carrier's route")


func test_l15_checks_every_copy() -> void:
	var sp := _carrier_launching(2.2)
	sp.train_count = 2
	sp.train_spacing = 1.0
	var names: Array[String] = []
	for i in _lint_of(sp):
		if i.rule == &"launch_outlives_ship":
			names.append(i.message.get_slice(" ", 0))
	assert_eq(names.size(), 2, "one error per copy: %s" % [names])


func test_l15_the_laser_tenders_drones_outlive_it_and_are_not_checked() -> void:
	var sp := _one(DOWN, TENDER)
	_launch_path(sp, "A", 3000.0, 300.0)
	_launch_path(sp, "B", 3000.0, 300.0)
	_cue(sp, &"launch_pair", 1.0, -1, {"route_a": "A", "route_b": "B"})
	var issues := _lint_of(sp)
	assert_does_not_have(_rules(issues), "launch_outlives_ship", _show(issues))
	# The control: its tail does run past its route, so only the action's answer keeps the rule off.
	var scene: PackedScene = load(TENDER)
	var actions: RouteActions = RouteActions.script_for_scene(scene).new()
	var entry := LayoutCompiler.compile(_layout_root(sp), [])[0].waves[0].entries[0]
	assert_gt(actions.cue_tail(&"launch_pair", entry.route.cues[0].params, entry.launch_routes),
			RouteTimeline.new(entry.route).total_time(), "a 10 s launch route on a 3.5 s tender")


func test_l15_only_the_carriers_launch_says_its_children_die_with_the_ship() -> void:
	var carrier: RouteActions = RouteActions.script_for_scene(load(CARRIER)).new()
	var tender: RouteActions = RouteActions.script_for_scene(load(TENDER)).new()
	assert_true(carrier.children_die_with_ship(&"launch"))
	assert_false(carrier.children_die_with_ship(&"pulse_ring"), "the carrier's other actions launch nothing")
	assert_false(tender.children_die_with_ship(&"launch_pair"))
	assert_false(RouteActions.new().children_die_with_ship(&"launch"), "false by default")


# ── The clean fixture and the sweep ──────────────────────────────────────────────────────────────────────────────────

func test_the_clean_fixture_has_no_issue_of_any_severity() -> void:
	var l := (load(CLEAN_FIXTURE) as PackedScene).instantiate() as AssaultLayout
	autofree(l)
	var spawns := 0
	for s in l.sections():
		for w in s.waves():
			spawns += w.spawns().size()
	assert_gte(spawns, 3, "the fixture is not empty")
	var issues := LayoutLint.check(l)
	assert_eq(issues.size(), 0, _show(issues))


func test_every_layout_lints_with_zero_errors() -> void:
	var paths: Array[String] = []
	_find_layouts("res://assault", paths)
	paths.append(CLEAN_FIXTURE)
	# Since t20b level 1 plays from its layout, so the sweep must find it (a vacuous-pass guard: the fixture alone would pass).
	assert_has(paths, "res://assault/scenes/levels/edelia/1/level_1_layout.tscn", "the sweep finds level 1's layout")
	for p in paths:
		var l := (load(p) as PackedScene).instantiate() as AssaultLayout
		assert_not_null(l, "%s is an AssaultLayout" % p)
		if l == null:
			continue
		for level: int in EnemyDifficulty.Level.values():
			var errs := LayoutLint.errors(LayoutLint.check(l, level))
			assert_eq(errs.size(), 0, "%s at %s:\n%s" % [p, EnemyDifficulty.NAMES[level], _show(errs)])
		l.free()


func _find_layouts(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for f in dir.get_files():
		if f.ends_with("_layout.tscn"):
			out.append(dir_path.path_join(f))
	for d in dir.get_directories():
		_find_layouts(dir_path.path_join(d), out)


# ── level_1_budget.tres ──────────────────────────────────────────────────────────────────────────────────────────────

## The frozen legacy peaks (deep_space, planet_approach, cloud_descent) and the approved multipliers, as the budget's comments
## name them. Cross-checked against the source test files while they exist (t20b retires some of them).
const LEGACY := {
	&"fighters": [[10, 10, 8], 2.0, "res://tests/integration/test_level1_fighter_spawns.gd", "_LEGACY_PEAK_FIGHTERS"],
	&"specialists": [[5, 3, 4], 2.5, "res://tests/integration/test_level1_specialist_spawns.gd", "_LEGACY_PEAK_SPECIALISTS"],
	&"drones": [[14, 6, 5], 2.5, "res://tests/integration/test_level1_drone_spawns.gd", "_EXPECTED_LEGACY_PEAKS"],
	&"heavies": [[1, 1, 3], 1.0, "res://tests/integration/test_level1_heavy_spawns.gd", "_LEGACY_PEAK_HEAVIES"],
}
const SECTIONS := [&"deep_space", &"planet_approach", &"cloud_descent"]


func test_level_1_budget_is_the_legacy_peaks_times_the_approved_multipliers() -> void:
	var b := load(LEVEL_1_BUDGET) as LayoutBudget
	assert_not_null(b, "level_1_budget.tres loads as a LayoutBudget")
	if b == null:
		return
	var checked := 0
	var expected := 0
	for group: StringName in LEGACY:
		var row: Array = LEGACY[group]
		for i in SECTIONS.size():
			assert_eq(b.ceiling(SECTIONS[i], group), float(row[0][i]) * float(row[1]), "%s in %s" % [group, SECTIONS[i]])
		# The cross-check reads the source file's text (compiling those suites here would cost ~0.8 s of gate time); it is
		# skipped once t20b retires the file or its constant.
		var frozen := _frozen_constant(row[2], row[3])
		for i in SECTIONS.size():
			if frozen.is_empty() or (group == &"heavies" and SECTIONS[i] == &"planet_approach"):
				continue  # no legacy heavy in planet_approach: its 1 is the Phase 10 t12 carrier (DECISIONS Phase 15 t8)
			assert_eq(int(frozen.get(String(SECTIONS[i]), -1)), int(row[0][i]), "%s.%s[%s]" % [row[2].get_file(), row[3], SECTIONS[i]])
			checked += 1
		if not frozen.is_empty():
			expected += 3 - (1 if group == &"heavies" else 0)
	assert_eq(checked, expected, "every literal cross-checked against a source still present")
	if FileAccess.file_exists(LEGACY[&"fighters"][2]):
		assert_gt(checked, 0, "the cross-check ran while the sources exist")
	for none_here: StringName in [&"asteroid_belt", &"station_assault"]:
		for group: StringName in LEGACY:
			assert_eq(b.ceiling(none_here, group), 0.0, "the legacy 'none here' rule: no %s in %s" % [group, none_here])
	assert_eq(Array(b.cleared_own_allowlist), [&"SpaceFortress"])


## `{ section: int }` of a `const NAME: Dictionary = { &"section": N, ... }` in `path`'s source; empty when the file or the
## constant is gone.
func _frozen_constant(path: String, const_name: String) -> Dictionary:
	var out: Dictionary = {}
	if not FileAccess.file_exists(path):
		return out
	var text := FileAccess.get_file_as_string(path)
	var at := text.find("const %s" % const_name)
	if at < 0:
		return out
	var block := text.substr(at, text.find("}", at) - at)
	var re := RegEx.create_from_string("&\"(\\w+)\":\\s*(\\d+)")
	for m in re.search_all(block):
		out[m.get_string(1)] = int(m.get_string(2))
	return out


# ── format ───────────────────────────────────────────────────────────────────────────────────────────────────────────

func test_format_caps_its_lines() -> void:
	var many: Array[LintIssue] = []
	for i in 250:
		many.append(LintIssue.new(LintIssue.Severity.ERROR, &"no_pop_in", NodePath("s/W/S%d" % i), "x"))
	var text := LayoutLint.format(many, 200)
	assert_eq(text.count("\n") + 1, 200, "at most 200 lines")
	assert_true(text.ends_with("... 51 more"), text.get_slice("\n", 199))
	assert_eq(str(many[0]), "ERROR L2 no_pop_in s/W/S0: x")


func _route(points: Array, speed: float) -> EnemyRoute:
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	for p: Vector2 in points:
		c.add_point(p)
	r.curve = c
	r.speed = speed
	return r
