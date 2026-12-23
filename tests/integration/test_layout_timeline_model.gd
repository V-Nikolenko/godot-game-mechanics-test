extends GutTest
## `LayoutTimelineModel` (Phase 15 t9, docs/plans/cmxw5vw3v002rpk2xz4izxc8f/3-plan.md, epic plan §2.10): the logic of the editor
## timeline dock. Ship positions match a real `RouteFollower`; copies, frames, wave order, length; the edits (wave, spawn from a
## template with §2.20's placement, mirror, stop, cue) produce nodes that compile and lint clean; templates, lint lookup, and the
## plugin's source rules. Every row is pure or hand-ticked (no enemy scene is instantiated by the model).

const FIXTURE_ENEMY := "res://tests/helpers/fixture_enemy.tscn"
const FIGHTER := "res://assault/scenes/enemies/fighter/fighter.tscn"
const RAZOR := "res://assault/scenes/enemies/razor_drone/razor_drone.tscn"
const FORWARD_INHERITED := "res://tests/fixtures/layout/fixture_forward_inherited.tscn"
const TEMPLATE := "res://tests/fixtures/layout/fixture_template.tres"
const FIXTURE_DIR := "res://tests/fixtures/layout/"
const SMOKE_LAYOUT := "res://tests/fixtures/layout/editor_smoke_layout.tscn"
const MODEL_SOURCE := "res://assault/layout/layout_timeline_model.gd"
const PLUGIN_DIR := "res://addons/assault_layout/"
const PLUGIN_CFG := "res://addons/assault_layout/plugin.cfg"
const DT := 1.0 / 64.0
const DOWN := [Vector2(640.0, -40.0), Vector2(640.0, 400.0), Vector2(640.0, 800.0)]


class _Plain extends Node2D:
	var sprite_forward_angle: float = PI / 2


# ── builders ─────────────────────────────────────────────────────────────────────────────────────────────────────────

func _layout() -> AssaultLayout:
	var l := AssaultLayout.new()
	l.name = "L"
	autofree(l)
	return l


func _section(layout: AssaultLayout, sname := "s", cleared := false, time := 30.0) -> LayoutSection:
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
	w.name = wname if wname != "" else "W%d" % (section.get_child_count() + 1)
	w.trigger_time = trigger
	section.add_child(w)
	return w


func _curve(points: Array) -> Curve2D:
	var c := Curve2D.new()
	for p: Vector2 in points:
		c.add_point(p)
	return c


func _spawn(wave: LayoutWave, points: Array = DOWN, scene_path := FIXTURE_ENEMY, sname := "X", speed := 240.0) -> LayoutSpawn:
	var sp := LayoutSpawn.new()
	sp.name = sname
	sp.enemy = load(scene_path)
	sp.curve = _curve(points)
	sp.speed = speed
	wave.add_child(sp)
	return sp


func _stop(spawn: Node, point: int, hold: float) -> RouteStopMarker:
	var m := RouteStopMarker.new()
	m.point = point
	m.hold = hold
	spawn.add_child(m)
	return m


func _cue(spawn: Node, action: StringName, time := -1.0, stop := -1, offset := 0.0) -> RouteCueMarker:
	var m := RouteCueMarker.new()
	m.action = action
	m.time = time
	m.stop = stop
	m.offset = offset
	spawn.add_child(m)
	return m


func _route_of(spawn: LayoutSpawn) -> EnemyRoute:
	return LayoutCompiler.route_from_path(spawn)


func _points(route: EnemyRoute) -> Array:
	var out: Array = []
	for i in route.curve.point_count:
		out.append(route.curve.get_point_position(i))
	return out


func _assert_points_near(got: Array, want: Array, why: String, tol := 1e-3) -> void:
	assert_eq(got.size(), want.size(), "%s: point count" % why)
	if got.size() != want.size():
		return
	var worst := 0.0
	for i in got.size():
		worst = maxf(worst, (got[i] as Vector2).distance_to(want[i]))
	assert_lt(worst, tol, "%s: worst %.6f px" % [why, worst])


func _errors(layout: AssaultLayout) -> Array[LintIssue]:
	return LayoutLint.errors(LayoutLint.check(layout))


func _assert_lint_clean(layout: AssaultLayout, why: String) -> void:
	var errs := _errors(layout)
	assert_eq(errs.size(), 0, "%s: %s" % [why, LayoutLint.format(errs, 20)])


func _template() -> EnemyRoute:
	return load(TEMPLATE) as EnemyRoute


func _left_template() -> EnemyRoute:
	var r := EnemyRoute.new()
	r.curve = _curve([Vector2(-360.0, 300.0), Vector2(300.0, 300.0), Vector2(1500.0, 300.0)])
	r.entry_edge = EnemyRoute.RouteEdge.LEFT
	r.slide_range = Vector2(-50.0, 200.0)
	return r


func _descendants(n: Node) -> Array[Node]:
	var out: Array[Node] = []
	for c in n.get_children():
		out.append(c)
		out.append_array(_descendants(c))
	return out


## Runs a real `RouteFollower` (origin (0, 0)) on a plain actor carrying `forward`, hand-ticked over `route`, and compares the
## actor with `alive_at()` at every tick. Returns the number of ticks compared.
func _follow_and_compare(model: LayoutTimelineModel, section: LayoutSection, route: EnemyRoute, forward: float, why: String) -> int:
	var actor := _Plain.new()
	actor.sprite_forward_angle = forward
	var f := RouteFollower.new()
	f.route = route
	f.origin_override = Vector2.ZERO
	actor.add_child(f)
	add_child_autofree(actor)
	f.set_physics_process(false)
	var n := int(ceil((RouteTimeline.new(route).total_time() - 1e-6) / DT)) - 1
	var worst_p := 0.0
	var worst_r := 0.0
	var ran := 0
	for i in n:
		f._physics_process(DT)
		var alive := model.alive_at(section, f.route_time())
		if alive.size() != 1:
			fail_test("%s: tick %d lists %d ships" % [why, i, alive.size()])
			return ran
		worst_p = maxf(worst_p, (alive[0]["position"] as Vector2).distance_to(actor.global_position))
		worst_r = maxf(worst_r, absf(angle_difference(actor.rotation, float(alive[0]["rotation"]))))
		ran += 1
	assert_lt(worst_p, 0.01, "%s: on the follower's point every tick (worst %.5f px)" % [why, worst_p])
	assert_lt(worst_r, 1e-5, "%s: the follower's rotation every tick (worst %.8f rad)" % [why, worst_r])
	return ran


# ── 1. alive_at() matches a real RouteFollower ───────────────────────────────────────────────────────────────────

func test_alive_at_matches_the_follower_travel_and_fixed_facing() -> void:
	for face: EnemyRoute.RouteFace in [EnemyRoute.RouteFace.TRAVEL, EnemyRoute.RouteFace.FIXED]:
		var l := _layout()
		var sp := _spawn(_wave(_section(l)), [Vector2(300, -60), Vector2(300, 240), Vector2(700, 400), Vector2(1400, 420)])
		sp.curve.set_point_out(1, Vector2(120.0, 60.0))
		sp.curve.set_point_in(2, Vector2(-80.0, -40.0))
		sp.face = face
		sp.face_angle = 0.6
		_stop(sp, 1, 0.5)
		var model := LayoutTimelineModel.new(l)
		var route := _route_of(sp)
		var ran := _follow_and_compare(model, l.sections()[0], route, EnemyMover.DEFAULT_SPRITE_FORWARD_ANGLE,
				"face %d" % face)
		assert_gte(ran, 200, "face %d: enough ticks compared" % face)


func test_alive_at_uses_the_scenes_sprite_forward_angle() -> void:
	var razor: PackedScene = load(RAZOR)
	assert_almost_eq(LayoutTimelineModel.sprite_forward_angle(razor), -PI / 2.0, 1e-6, "razor_drone.tscn sets -PI/2")
	var l := _layout()
	var sp := _spawn(_wave(_section(l)), [Vector2(300, -60), Vector2(500, 300), Vector2(900, 820)], RAZOR)
	var model := LayoutTimelineModel.new(l)
	var ran := _follow_and_compare(model, l.sections()[0], _route_of(sp), -PI / 2.0, "razor forward")
	assert_gte(ran, 150, "enough ticks compared")
	var at := model.alive_at(l.sections()[0], 1.0)
	assert_almost_eq(float(at[0]["rotation"]), float(at[0]["heading"]) + PI / 2.0, 1e-6, "rotation = heading + PI/2")


func test_sprite_forward_angle_from_a_base_scene_and_from_the_script_default() -> void:
	assert_almost_eq(LayoutTimelineModel.sprite_forward_angle(load(FORWARD_INHERITED)), -PI / 2.0, 1e-6,
			"an inherited scene reads its base scene's value")
	assert_almost_eq(LayoutTimelineModel.sprite_forward_angle(load(FIXTURE_ENEMY)), PI / 2.0, 1e-6,
			"no scene value: BaseEnemy's script default")
	var script := GDScript.new()
	script.source_code = "extends Node2D\n@export var sprite_forward_angle: float = 0.25\n"
	script.reload()
	var node := Node2D.new()
	node.set_script(script)
	var scene := PackedScene.new()
	scene.pack(node)
	node.free()
	assert_almost_eq(LayoutTimelineModel.sprite_forward_angle(scene), 0.25, 1e-6, "the root script's own default")
	assert_almost_eq(LayoutTimelineModel.sprite_forward_angle(null), EnemyMover.DEFAULT_SPRITE_FORWARD_ANGLE, 1e-6, "null scene")


# ── 2. copies, frames, OWN ───────────────────────────────────────────────────────────────────────────────────────────

func test_alive_at_lists_train_and_mirror_copies_at_their_start_times() -> void:
	var l := _layout()
	var w := _wave(_section(l), 2.0, "W1")
	var sp := _spawn(w, [Vector2(300, -60), Vector2(300, 820)], FIXTURE_ENEMY, "X", 220.0)
	sp.delay = 0.5
	sp.mirror = true
	sp.train_count = 3
	sp.train_spacing = 0.4
	var model := LayoutTimelineModel.new(l)
	var section := l.sections()[0]
	assert_eq(model.alive_at(section, 2.49).size(), 0, "nothing before trigger + delay")
	var at := model.alive_at(section, 3.5)
	var names: Array = []
	for a: Dictionary in at:
		names.append(String(a["name"]))
	assert_eq(names, ["s/W1/X", "s/W1/X_m", "s/W1/X_t1", "s/W1/X_t1_m", "s/W1/X_t2", "s/W1/X_t2_m"], "every copy, by name")
	var by_name: Dictionary = {}
	for a: Dictionary in at:
		by_name[String(a["name"])] = a
	var tl := RouteTimeline.new(_route_of(sp))
	assert_almost_eq((by_name["s/W1/X"]["position"] as Vector2).y, tl.sample(1.0).position.y, 1e-3, "main at route time 1.0")
	assert_almost_eq((by_name["s/W1/X_t2"]["position"] as Vector2).y, tl.sample(0.2).position.y, 1e-3,
			"member 2 starts 0.8 s later")
	assert_almost_eq((by_name["s/W1/X_m"]["position"] as Vector2).x, 1280.0 - 300.0, 1e-3, "the mirror is at 1280 - x")
	var end := 2.5 + 0.8 + tl.total_time()
	assert_eq(model.alive_at(section, end + 0.01).size(), 0, "nothing after the last member's end")
	assert_eq(model.alive_at(section, end - 0.01).size(), 2, "the last member and its mirror until its end")


func test_alive_at_lists_one_ship_per_formation_slot_and_never_an_own_spawn() -> void:
	var l := _layout()
	var w := _wave(_section(l), 0.0, "W1")
	var sp := _spawn(w, [Vector2(900, -80), Vector2(900, 840)], FIXTURE_ENEMY, "Vee")
	var v := VFormation.new()
	v.count = 3
	sp.formation = v
	var own := _spawn(w, [Vector2(640, -200)], FIXTURE_ENEMY, "Own")
	own.motion = SpawnEntryResource.LayoutMotion.OWN
	var model := LayoutTimelineModel.new(l)
	var at := model.alive_at(l.sections()[0], 2.0)
	var slots := LayoutCompiler.formation_offsets(v)
	assert_eq(slots.size(), 3, "precondition: 3 slots")
	assert_eq(at.size(), 3, "one entry per slot, the OWN spawn not listed")
	var tl := RouteTimeline.new(_route_of(sp))
	var want: Array = []
	for slot: Array in slots:
		want.append(tl.sample(2.0 - float(slot[1])).position + (slot[0] as Vector2))
	var got: Array = []
	for a: Dictionary in at:
		got.append(a["position"])
		assert_eq(String(a["name"]), "s/W1/Vee", "slots share the compiled name")
	want.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	got.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	_assert_points_near(got, want, "slot positions")


func test_alive_at_positions_are_in_the_section_frame() -> void:
	var plain := _layout()
	var sp0 := _spawn(_wave(_section(plain)), DOWN)
	var moved := _layout()
	var s1 := _section(moved)
	s1.position = Vector2(1600.0, 300.0)
	var w1 := _wave(s1)
	w1.position = Vector2(50.0, 20.0)
	_spawn(w1, DOWN)
	var a := LayoutTimelineModel.new(plain).alive_at(plain.sections()[0], 1.3)
	var b := LayoutTimelineModel.new(moved).alive_at(moved.sections()[0], 1.3)
	assert_eq(a.size(), 1)
	assert_eq(b.size(), 1)
	assert_true(sp0 != null)
	assert_almost_eq((b[0]["position"] as Vector2).distance_to(a[0]["position"] + Vector2(50.0, 20.0)), 0.0, 1e-3,
			"a moved wave moves its points; a moved section does not")


# ── 3. waves, order, length ──────────────────────────────────────────────────────────────────────────────────────────

func _compiled_triggers(l: AssaultLayout) -> Array:
	var out: Array = []
	for w in LayoutCompiler.compile(l)[0].waves:
		out.append(w.trigger_time)
	return out


func test_waves_are_sorted_and_add_wave_keeps_the_child_order_the_game_fires() -> void:
	var l := _layout()
	var s := _section(l)
	_wave(s, 10.0, "A")
	var ev := LayoutEvent.new()
	ev.name = "Ev"
	s.add_child(ev)
	_wave(s, 20.0, "B")
	var model := LayoutTimelineModel.new(l)
	var early := model.add_wave(s, 4.0)
	assert_not_null(early)
	assert_eq(String(early.name), "W1", "first free W<n>")
	assert_eq(early.get_parent(), s)
	assert_eq(early.owner, l, "owned by the scene root so it saves")
	assert_eq(early.get_index(), 0, "inserted before the 10 s wave")
	assert_eq(_compiled_triggers(l), [4.0, 10.0, 20.0], "compiled (= firing) order is trigger order")
	var tie := model.add_wave(s, 10.0)
	assert_eq(String(tie.name), "W2")
	assert_eq(s.get_children().find(tie), s.get_children().find(s.get_node("A")) + 1, "a tie goes after the existing wave")
	assert_eq(_compiled_triggers(l), [4.0, 10.0, 10.0, 20.0])
	var names: Array = []
	for w in model.waves(s):
		names.append(String(w.name))
	assert_eq(names, ["W1", "A", "W2", "B"], "waves() sorted by trigger, ties in child order")
	assert_eq(ev.get_parent(), s, "the event is untouched")


func test_set_trigger_past_a_neighbour_moves_the_wave() -> void:
	var l := _layout()
	var s := _section(l)
	var a := _wave(s, 2.0, "A")
	_wave(s, 5.0, "B")
	_wave(s, 9.0, "C")
	var model := LayoutTimelineModel.new(l)
	model.set_trigger(a, 7.0)
	assert_eq(a.trigger_time, 7.0)
	assert_eq(_compiled_triggers(l), [5.0, 7.0, 9.0], "A now fires between B and C")
	model.set_trigger(a, 30.0)
	assert_eq(a.get_index(), s.get_child_count() - 1, "the latest wave is last")
	model.set_trigger(a, 0.0)
	assert_eq(a.get_index(), 0, "the earliest wave is first")
	assert_eq(_compiled_triggers(l), [0.0, 5.0, 9.0])


func test_length_is_the_duration_or_the_last_route_end() -> void:
	var l := _layout()
	var d := _section(l, "d", false, 42.0)
	_spawn(_wave(d, 1.0), DOWN)
	var c := _section(l, "c", true, 15.0)
	var sp := _spawn(_wave(c, 3.0), DOWN)
	sp.delay = 0.5
	var model := LayoutTimelineModel.new(l)
	assert_eq(model.length(d), 42.0, "DURATION: the duration")
	var total := RouteTimeline.new(_route_of(sp)).total_time()
	assert_almost_eq(model.length(c), 3.5 + total, 1e-6, "ENEMIES_CLEARED: the last route end")
	var empty := _section(l, "e", true)
	_wave(empty, 6.0)
	assert_eq(model.length(empty), 6.0, "no spawns: the last trigger")


# ── 4. add_spawn() from a template, §2.20 placement ──────────────────────────────────────────────────────────────────

func test_add_spawn_from_the_fixture_template() -> void:
	var tpl := _template()
	assert_true(LayoutTimelineModel.on_canonical_line(tpl), "precondition: the template sits on the TOP line")
	var l := _layout()
	var s := _section(l)
	var w := _wave(s, 1.0, "W1")
	w.position = Vector2(30.0, 40.0)
	var model := LayoutTimelineModel.new(l)
	var sp := model.add_spawn(w, tpl, load(FIXTURE_ENEMY))
	assert_not_null(sp)
	assert_eq(String(sp.name), "FixtureEnemy", "named after the enemy scene")
	assert_eq(sp.owner, l)
	var route := _route_of(sp)
	_assert_points_near(_points(route), _points(tpl), "a moved wave still compiles to the template's view points")
	assert_almost_eq(route.curve.get_point_position(0).y, LayoutTimelineModel.CANONICAL_TOP_Y, 0.5, "point 0 on the TOP line")
	assert_eq(sp.stop_markers().size(), 1, "the stop")
	assert_eq(sp.stop_markers()[0].owner, l, "markers owned too")
	assert_eq(route.stops[0].point, 1)
	assert_eq(route.stops[0].hold, 1.2)
	assert_eq(sp.cue_markers().size(), 1, "the cue")
	assert_eq(route.cues[0].action, &"burst")
	assert_eq(route.cues[0].stop, 0)
	assert_eq(route.cues[0].params, {"n": 3})
	sp.cue_markers()[0].params["n"] = 9
	assert_eq(tpl.cues[0].params, {"n": 3}, "params deep-copied, the template untouched")
	assert_eq(sp.speed, tpl.speed)
	_assert_lint_clean(l, "a spawn from the template")
	var second := model.add_spawn(w, tpl, load(FIXTURE_ENEMY))
	assert_eq(String(second.name), "FixtureEnemy2", "unique names")


func test_place_slides_a_top_template_within_its_range_left_and_mirrored() -> void:
	var tpl := _template()  # point 0 (400, -440), body x 400, slide_range (-100, 300)
	var rows := [
		# [p, body x after placement, mirrored]
		[Vector2(350.0, -440.0), 350.0, false],
		[Vector2(50.0, -440.0), 300.0, false],  # clamped at -100
		[Vector2(900.0, -440.0), 900.0, true],  # mirrored body at 880, +20 within (-300, 100)
		[Vector2(1100.0, -440.0), 980.0, true],  # clamped at +100 (an unswapped range would allow +220)
		[Vector2(660.0, -440.0), 660.0, true],  # -220 within the mirrored -300 (an unswapped range clamps at -100)
		[Vector2(500.0, -600.0), 500.0, false],  # off the canonical line: point 0 moves there, the body slides along x only
	]
	for row: Array in rows:
		var p: Vector2 = row[0]
		var r := LayoutTimelineModel.place(tpl, p)
		assert_eq(r.curve.get_point_position(0), p, "point 0 is exactly p for %s" % p)
		assert_almost_eq(r.curve.get_point_position(1).x, float(row[1]), 1e-3, "body x for %s" % p)
		assert_almost_eq(r.curve.get_point_position(1).y, 220.0, 1e-3, "the body never moves across the edge (%s)" % p)
		var l := _layout()
		var sp := LayoutTimelineModel.new(l).add_spawn(_wave(_section(l), 1.0), tpl, load(FIXTURE_ENEMY), p)
		assert_eq(_route_of(sp).curve.get_point_position(0), p, "add_spawn(at) places point 0 on p")
		_assert_lint_clean(l, "placed at %s" % p)
	assert_eq(tpl.curve.get_point_position(1), Vector2(400.0, 220.0), "the template is never modified")


func test_place_a_left_template_on_both_sides_and_other_edges() -> void:
	var tpl := _left_template()  # body y 300, slide_range (-50, 200)
	var rows := [
		[Vector2(-360.0, 100.0), Vector2(300.0, 250.0)],  # clamped at -50
		[Vector2(-360.0, 420.0), Vector2(300.0, 420.0)],
		[Vector2(1400.0, 250.0), Vector2(980.0, 250.0)],  # RIGHT: mirrored about 640, y range unchanged
		[Vector2(1400.0, 600.0), Vector2(980.0, 500.0)],  # RIGHT, clamped at +200
	]
	for row: Array in rows:
		var r := LayoutTimelineModel.place(tpl, row[0])
		assert_eq(r.curve.get_point_position(0), row[0], "point 0 = p")
		assert_almost_eq(r.curve.get_point_position(1).distance_to(row[1]), 0.0, 1e-3, "body for %s" % row[0])
	var inside := LayoutTimelineModel.place(tpl, Vector2(500.0, 300.0))
	assert_eq(inside.curve.get_point_position(0), Vector2(500.0, 300.0), "a p inside the view moves point 0")
	assert_eq(inside.curve.get_point_position(1), Vector2(300.0, 300.0), "and nothing else")
	var top := LayoutTimelineModel.place(_template(), Vector2(-360.0, 300.0))
	assert_eq(top.curve.get_point_position(0), Vector2(-360.0, 300.0), "a LEFT p on a TOP template moves point 0")
	assert_eq(top.curve.get_point_position(1), Vector2(400.0, 220.0), "the body slides only along its own edge")


# ── 5. mirror() ──────────────────────────────────────────────────────────────────────────────────────────────────────

func test_mirror_makes_a_mirrored_sibling_in_the_section_frame() -> void:
	var l := _layout()
	var w := _wave(_section(l), 1.0, "W1")
	w.position = Vector2(5.0, 7.0)
	var sp := _spawn(w, [Vector2(200, -80), Vector2(400, 300), Vector2(200, 820)], FIXTURE_ENEMY, "Lead")
	sp.position = Vector2(20.0, 10.0)
	sp.curve.set_point_out(0, Vector2(40.0, 30.0))
	sp.curve.set_point_in(1, Vector2(-25.0, -60.0))
	sp.face = EnemyRoute.RouteFace.FIXED
	sp.face_angle = 0.4
	sp.initial_props = {"tint": {"r": 1}}
	_stop(sp, 1, 0.8)
	_cue(sp, &"burst", -1.0, 0, 0.1).params = {"n": 2}
	var lp := RouteLaunchPath.new()
	lp.name = "Drones"
	lp.position = Vector2(3.0, 4.0)
	lp.curve = _curve([Vector2(400, 300), Vector2(600, 200), Vector2(900, -100)])
	sp.add_child(lp)
	var original_curve := sp.curve
	var before := _points(_route_of(sp))
	var model := LayoutTimelineModel.new(l)
	var m := model.mirror(sp)
	assert_not_null(m)
	assert_eq(String(m.name), "LeadM")
	assert_eq(m.get_parent(), w, "a sibling")
	assert_eq(m.get_index(), sp.get_index() + 1, "right after the original")
	assert_eq(m.owner, l)
	for d in _descendants(m):
		assert_eq(d.owner, l, "%s owned" % d.name)
	var want := _route_of(sp).mirrored()
	var got := _route_of(m)
	_assert_points_near(_points(got), _points(want), "points mirrored about 640 in the section frame")
	for i in want.curve.point_count:
		assert_almost_eq(got.curve.get_point_in(i).distance_to(want.curve.get_point_in(i)), 0.0, 1e-3, "handle in %d" % i)
		assert_almost_eq(got.curve.get_point_out(i).distance_to(want.curve.get_point_out(i)), 0.0, 1e-3, "handle out %d" % i)
	assert_almost_eq(m.face_angle, -0.4, 1e-9, "face_angle negated")
	assert_true(m.curve != original_curve, "a fresh curve")
	_assert_points_near(_points(_route_of(sp)), before, "the original is untouched")
	var e0 := LayoutCompiler.compile_spawn(l, l.sections()[0], w, sp, [])
	var e1 := LayoutCompiler.compile_spawn(l, l.sections()[0], w, m, [])
	_assert_points_near(_points(e1.launch_routes[&"Drones"]), _points((e0.launch_routes[&"Drones"] as EnemyRoute).mirrored(0.0)),
			"the launch path mirrored too")
	m.initial_props["tint"]["r"] = 0
	assert_eq(sp.initial_props["tint"]["r"], 1, "initial_props deep-copied")
	m.cue_markers()[0].params["n"] = 7
	assert_eq(sp.cue_markers()[0].params["n"], 2, "cue params deep-copied")
	assert_eq(m.stop_markers().size(), 1, "markers copied")
	_assert_lint_clean(l, "original and mirror")


# ── 6. add_stop() / point_near() ─────────────────────────────────────────────────────────────────────────────────────

func _four_point_spawn(l: AssaultLayout) -> LayoutSpawn:
	return _spawn(_wave(_section(l), 0.0, "W1"),
			[Vector2(300, -60), Vector2(300, 150), Vector2(300, 400), Vector2(300, 820)])


func test_add_stop_upstream_shifts_a_downstream_cue_by_its_hold() -> void:
	var l := _layout()
	var sp := _four_point_spawn(l)
	_stop(sp, 2, 1.0)
	_cue(sp, &"burst", -1.0, 0, 0.1)
	var tl0 := RouteTimeline.new(_route_of(sp))
	var cue_before := tl0.cue_time(_route_of(sp).cues[0])
	var model := LayoutTimelineModel.new(l)
	var m := model.add_stop(sp, 1, 0.7)
	assert_not_null(m)
	assert_eq(m.owner, l)
	assert_eq(sp.stop_markers().size(), 2)
	assert_eq(sp.stop_markers()[1], m, "appended after the existing stop")
	var route := _route_of(sp)
	assert_eq(route.stops[route.cues[0].stop].point, 2, "the cue still names the stop on point 2")
	assert_almost_eq(RouteTimeline.new(route).cue_time(route.cues[0]), cue_before + 0.7, 1e-6, "shifted by the new hold")
	_assert_lint_clean(l, "after add_stop")


func test_add_stop_downstream_leaves_an_upstream_cue_alone_and_rejects_bad_points() -> void:
	var l := _layout()
	var sp := _four_point_spawn(l)
	_stop(sp, 1, 1.0)
	_cue(sp, &"burst", -1.0, 0, 0.1)
	var cue_before := RouteTimeline.new(_route_of(sp)).cue_time(_route_of(sp).cues[0])
	var model := LayoutTimelineModel.new(l)
	assert_not_null(model.add_stop(sp, 2, 0.5))
	var route := _route_of(sp)
	assert_eq(route.stops[route.cues[0].stop].point, 1, "the cue still names the stop on point 1")
	assert_almost_eq(RouteTimeline.new(route).cue_time(route.cues[0]), cue_before, 1e-9, "unchanged")
	var count := sp.get_child_count()
	assert_null(model.add_stop(sp, 0), "not on point 0")
	assert_null(model.add_stop(sp, 3), "not on the last point")
	assert_null(model.add_stop(sp, 2), "not twice on one point")
	assert_null(model.add_stop(sp, 7), "not out of range")
	assert_eq(sp.get_child_count(), count, "nothing added by a refused stop")


func test_point_near_is_the_nearest_interior_point_at_that_time() -> void:
	var l := _layout()
	var sp := _four_point_spawn(l)  # 240 px/s: point 1 at 0.875 s, point 2 at ~1.917 s
	sp.delay = 1.0
	var model := LayoutTimelineModel.new(l)
	assert_eq(model.point_near(sp, 0.0), 1, "before the start: nearest to point 0 among interior points")
	assert_eq(model.point_near(sp, 1.9), 1, "route time 0.9: near point 1")
	assert_eq(model.point_near(sp, 2.8), 2, "route time 1.8: near point 2")
	assert_eq(model.point_near(sp, 99.0), 2, "after the end: the last interior point")
	var two := _spawn(_wave(_section(_layout())), [Vector2(0, -60), Vector2(0, 800)])
	assert_eq(model.point_near(two, 1.0), -1, "no interior point")


# ── 7. add_cue() ─────────────────────────────────────────────────────────────────────────────────────────────────────

func test_add_cue_is_stop_relative_in_a_hold_and_timed_on_a_leg() -> void:
	var l := _layout()
	var sp := LayoutTimelineModel.new(l).add_spawn(_wave(_section(l), 2.0, "W1"), _template(), load(FIXTURE_ENEMY))
	var model := LayoutTimelineModel.new(l)
	var tl := RouteTimeline.new(_route_of(sp))
	var hold := tl.time_at_stop(0)
	var in_hold := model.add_cue(sp, 2.0 + hold.x + 0.5)
	assert_not_null(in_hold)
	assert_eq(in_hold.owner, l)
	assert_eq(in_hold.action, &"wait", "default action")
	assert_eq(in_hold.stop, 0, "stop-relative")
	assert_almost_eq(in_hold.offset, 0.5, 1e-6)
	var on_leg := model.add_cue(sp, 2.0 + 1.0, &"face_player")
	assert_not_null(on_leg)
	assert_eq(on_leg.stop, -1)
	assert_almost_eq(on_leg.time, 1.0, 1e-6, "route time")
	assert_eq(on_leg.action, &"face_player", "an explicit action")
	var count := sp.get_child_count()
	assert_null(model.add_cue(sp, 1.0), "before the ship exists")
	assert_null(model.add_cue(sp, 2.0 + tl.total_time() + 0.1), "after its route")
	assert_null(model.add_cue(sp, 3.0, &"no_such_action"), "an action the ship does not have")
	assert_eq(sp.get_child_count(), count, "nothing added by a refused cue")
	var route := _route_of(sp)
	var times: Array = []
	for c in route.cues:
		times.append(RouteTimeline.new(route).cue_time(c))
	assert_true(times.has(1.0), "the leg cue resolves at 1.0")
	_assert_lint_clean(l, "after add_cue")


# ── 8. attach / detach / node_for / templates ────────────────────────────────────────────────────────────────────────

func test_detach_then_attach_reowns_every_descendant_and_compiles_the_same() -> void:
	var l := _layout()
	var w := _wave(_section(l), 1.0, "W1")
	var model := LayoutTimelineModel.new(l)
	var sp := model.add_spawn(w, _template(), load(FIXTURE_ENEMY))
	var before := LayoutCompiler.compile(l)
	LayoutTimelineModel.detach(sp)
	assert_null(sp.get_parent(), "detached")
	assert_eq(LayoutCompiler.compile(l)[0].waves[0].entries.size(), 0, "gone from the compiled wave")
	LayoutTimelineModel.attach(w, sp, l, 0)
	assert_eq(sp.get_parent(), w)
	assert_eq(sp.owner, l)
	var owned := 0
	for d in _descendants(sp):
		assert_eq(d.owner, l, "%s re-owned" % d.name)
		owned += 1
	assert_eq(owned, 2, "the stop and the cue")
	var after := LayoutCompiler.compile(l)
	var a: SpawnEntryResource = before[0].waves[0].entries[0]
	var b: SpawnEntryResource = after[0].waves[0].entries[0]
	assert_eq(b.spawn_name, a.spawn_name)
	_assert_points_near(_points(b.route), _points(a.route), "same route")
	assert_eq(b.route.cues.size(), a.route.cues.size())


func test_node_for_resolves_a_lint_issue() -> void:
	var l := _layout()
	var w := _wave(_section(l), 0.0, "W1")
	var bad := _spawn(w, [Vector2(640, -40)], FIXTURE_ENEMY, "Lonely")
	var model := LayoutTimelineModel.new(l)
	var issues := model.lint()
	assert_gt(issues.size(), 0, "precondition: a one-point route is an error")
	var found := 0
	for i in issues:
		if model.node_for(i) == bad:
			found += 1
	assert_gt(found, 0, "an issue points at the spawn")
	assert_null(model.node_for(null))


func test_templates_lists_route_resources_only() -> void:
	var list := LayoutTimelineModel.templates(FIXTURE_DIR)
	assert_true(list.has(TEMPLATE), "the fixture template")
	assert_false(list.has(FIXTURE_DIR + "not_a_route.tres"), "not a non-route resource")
	assert_true(FileAccess.file_exists(FIXTURE_DIR + "not_a_route.tres"), "precondition: the non-route file exists")
	assert_eq(LayoutTimelineModel.templates(FIXTURE_DIR + "no_such_dir/").size(), 0, "a missing dir: empty")


# ── 9. the editor fixture and source rules ───────────────────────────────────────────────────────────────────────────

func test_the_editor_smoke_layout_lints_clean_and_offers_the_fighters_actions() -> void:
	var l: AssaultLayout = (load(SMOKE_LAYOUT) as PackedScene).instantiate()
	autofree(l)
	_assert_lint_clean(l, "the smoke fixture")
	var fighter := l.get_node("Opening/W1/Fighter") as LayoutSpawn
	assert_eq(fighter.enemy.resource_path, FIGHTER, "a real fighter.tscn spawn")
	var names := fighter.cue_markers()[0].action_names()
	assert_true(names.has("aimed_burst"), "the cue enum lists the fighter's actions: %s" % names)
	var vee := l.get_node("Opening/W1/Vee") as LayoutSpawn
	assert_not_null(vee.formation, "a formation spawn")
	assert_eq(LayoutTimelineModel.new(l).alive_at(l.sections()[0], 3.0).size(), 4, "fighter + 3 slots alive at 3 s")


func _source(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func test_source_rules_model_and_plugin() -> void:
	var model_src := _source(MODEL_SOURCE)
	assert_true(model_src.begins_with("@tool"), "the model is @tool")
	var model_code := PackedStringArray()
	for raw in model_src.split("\n"):
		model_code.append(raw.substr(0, raw.find("#")) if raw.find("#") >= 0 else raw)
	assert_false("\n".join(model_code).contains("instantiate("), "the model never instantiates a scene")
	var files := 0
	var instantiate_lines: Array = []
	for f in DirAccess.get_files_at(PLUGIN_DIR):
		if f.get_extension() != "gd":
			continue
		files += 1
		var src := _source(PLUGIN_DIR + f)
		assert_true(src.begins_with("@tool"), "%s is @tool" % f)
		assert_false(src.begins_with("class_name") or src.contains("\nclass_name"), "%s declares no class_name (EditorPlugin types do not exist in a game run)" % f)
		for raw in src.split("\n"):
			var line: String = raw.substr(0, raw.find("#")) if raw.find("#") >= 0 else raw
			if line.contains("instantiate("):
				instantiate_lines.append("%s: %s" % [f, line.strip_edges()])
	assert_gte(files, 2, "plugin.gd and the dock script")
	assert_eq(instantiate_lines.size(), 0, "no instantiate() (the dock is built from its script): %s" % [instantiate_lines])
	assert_true(_source(PLUGIN_DIR + "plugin.gd").contains("TIMELINE_DOCK.new()"), "the dock is built from its script")
	assert_true(FileAccess.file_exists(PLUGIN_CFG), "plugin.cfg")
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://project.godot"), OK)
	var enabled: PackedStringArray = cfg.get_value("editor_plugins", "enabled", PackedStringArray())
	assert_true(enabled.has(PLUGIN_CFG), "the plugin is enabled in project.godot")


# ── 10. the preview difficulty (Phase 16 t11, plan §4.12) ────────────────────────────────────────────────────────────

func _alive_names(model: LayoutTimelineModel, section: LayoutSection, t: float) -> Array:
	var out: Array = []
	for a: Dictionary in model.alive_at(section, t):
		out.append(String(a["name"]).get_file())
	return out


func test_alive_at_omits_a_spawn_masked_out_at_the_preview_difficulty() -> void:
	var l := _layout()
	var w := _wave(_section(l), 0.0, "W1")
	_spawn(w, DOWN, FIXTURE_ENEMY, "All")
	_spawn(w, DOWN, FIXTURE_ENEMY, "NotEasy").difficulty_mask = 14
	_spawn(w, DOWN, FIXTURE_ENEMY, "VeryHardOnly").difficulty_mask = 8
	var model := LayoutTimelineModel.new(l)
	var s := l.sections()[0]
	assert_eq(model.preview_difficulty, EnemyDifficulty.Level.NORMAL, "a new model previews Normal")
	assert_eq(_alive_names(model, s, 1.0), ["All", "NotEasy"], "Normal")
	model.preview_difficulty = EnemyDifficulty.Level.EASY  # the copies are cached: changing the preview rebuilds them
	assert_eq(_alive_names(model, s, 1.0), ["All"], "Easy omits the spawn Normal reports")
	model.preview_difficulty = EnemyDifficulty.Level.VERY_HARD
	assert_eq(_alive_names(model, s, 1.0), ["All", "NotEasy", "VeryHardOnly"], "Very Hard")
	model.preview_difficulty = EnemyDifficulty.Level.NORMAL
	assert_eq(_alive_names(model, s, 1.0), ["All", "NotEasy"], "back to Normal")


func test_a_cue_masked_out_at_the_preview_difficulty_is_absent_from_its_route() -> void:
	var l := _layout()
	var sp := _spawn(_wave(_section(l), 0.0, "W1"))
	_cue(sp, &"wait", 0.5)
	_cue(sp, &"face_player", 1.0).difficulty_mask = 14
	var model := LayoutTimelineModel.new(l)
	var actions := func() -> Array:
		var out: Array = []
		for c: RouteCue in (model.alive_at(l.sections()[0], 0.2)[0]["route"] as EnemyRoute).cues:
			out.append(c.action)
		return out
	assert_eq(actions.call(), [&"wait", &"face_player"], "Normal flies both cues")
	model.preview_difficulty = EnemyDifficulty.Level.EASY
	assert_eq(actions.call(), [&"wait"], "Easy does not have the masked cue")


func test_changing_the_preview_is_view_state_only() -> void:
	var l := _layout()
	var sp := _spawn(_wave(_section(l), 0.0, "W1"))
	sp.owner = l
	sp.get_parent().owner = l
	l.sections()[0].owner = l
	var model := LayoutTimelineModel.new(l)
	model.preview_difficulty = EnemyDifficulty.Level.EASY
	assert_eq(l.preview_difficulty, EnemyDifficulty.Level.EASY, "the editor drawing reads it off the layout")
	var listed := false
	for p in l.get_property_list():
		if p["name"] == "preview_difficulty":
			listed = true
			assert_eq(int(p["usage"]) & PROPERTY_USAGE_STORAGE, 0, "never saved into the scene")
	assert_true(listed, "precondition: the property exists")
	var packed := PackedScene.new()
	assert_eq(packed.pack(l), OK)
	var again := packed.instantiate() as AssaultLayout
	autofree(again)
	assert_eq(again.preview_difficulty, EnemyDifficulty.Level.NORMAL, "a saved layout reopens at Normal")
	var dock := _source(PLUGIN_DIR + "timeline_dock.gd")
	var from := dock.find("func _on_difficulty_selected(")
	assert_gt(from, -1, "the dock has a difficulty dropdown handler")
	var body := dock.substr(from, dock.find("\nfunc ", from + 1) - from)
	assert_true(body.contains("preview_difficulty"), "bound to the model's preview")
	for banned: String in ["create_action", "get_undo_redo", "_commit_add", "mark_scene_as_unsaved"]:
		assert_false(body.contains(banned), "changing the preview is not an edit (%s)" % banned)


func test_the_editor_drawing_dims_what_the_preview_difficulty_lacks() -> void:
	var l := _layout()
	var s := _section(l)
	var sp := _spawn(_wave(s, 0.0, "W1"))
	sp.difficulty_mask = 14
	var cue := _cue(sp, &"wait", 0.5)
	cue.difficulty_mask = 8
	var lp := RouteLaunchPath.new()
	lp.name = "Drones"
	lp.curve = _curve(DOWN)
	sp.add_child(lp)
	var ev := LayoutEvent.new()
	ev.difficulty_mask = 14
	s.add_child(ev)
	assert_eq(AssaultLayout.preview_alpha(sp, sp.difficulty_mask), 1.0, "at Normal the spawn exists")
	assert_eq(AssaultLayout.preview_alpha(cue, cue.difficulty_mask), AssaultLayout.MASKED_ALPHA, "a Very Hard cue does not")
	l.preview_difficulty = EnemyDifficulty.Level.EASY
	assert_eq(AssaultLayout.preview_alpha(sp, sp.difficulty_mask), AssaultLayout.MASKED_ALPHA, "Easy dims the spawn")
	assert_eq(AssaultLayout.preview_alpha(ev, ev.difficulty_mask), AssaultLayout.MASKED_ALPHA, "and the event")
	assert_eq(sp.timing_route().cues.size(), 1, "a masked cue is still drawn (dimmed), not dropped")
	# The drawing itself runs (it only fires from `_draw()` in the editor): call it from each node's `draw` signal.
	add_child(l)
	var drawn: Array = []
	for n: CanvasItem in [sp, lp, ev]:
		n.draw.connect(func() -> void:
			n.call(&"_draw_overlay")
			drawn.append(n))
		n.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	remove_child(l)
	assert_eq(drawn.size(), 3, "spawn, launch path and event drew without an error")


func test_the_lint_list_is_the_preview_difficultys() -> void:
	var l := _layout()
	var bad := _spawn(_wave(_section(l), 0.0, "W1"), [Vector2(640, -40)], FIXTURE_ENEMY, "EasyOnly")
	bad.difficulty_mask = 1  # a one-point route: an error, but only where the spawn exists
	var model := LayoutTimelineModel.new(l)
	var about_it := func() -> int:
		return model.lint().filter(func(i: LintIssue) -> bool: return model.node_for(i) == bad).size()
	assert_eq(about_it.call(), 0, "Normal does not have the spawn")
	model.preview_difficulty = EnemyDifficulty.Level.EASY
	assert_gt(about_it.call(), 0, "Easy does")
