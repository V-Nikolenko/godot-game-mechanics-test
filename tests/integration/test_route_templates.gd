extends GutTest
## Route templates (Phase 15 t19, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.20): every `assault/layout/templates/*.tres` is an
## `EnemyRoute` for one family and one entry edge. Intent tests, pure (layouts built off-tree, no enemy scene instantiated, no physics):
##  - each template has an entry edge, a slide range around 0, point 0 on its edge's canonical spawn line (+- 0.5 px) and the shape
##    the plan lists for its family (the roster below is the plan's table, so a missing family fails);
##  - inside a one-spawn fixture layout it lints with zero errors at slide extremes `slide_range.x` and `.y`, left and mirrored;
##  - `LayoutTimelineModel.place()` (the placement rule the converter and the dock share) puts point 0 exactly on a p beyond the
##    slide range and leaves the body at the clamp;
##  - the templates' cues name actions their family really has, and their stop holds fit them.
## Prints only on failure (<= 200 lines).

const DIR := "res://assault/layout/templates/"
const MAX_PRINT_LINES := 200
const SCENES := {
	"fighter": "res://assault/scenes/enemies/fighter/fighter.tscn",
	"drone_dive": "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn",
	"drone_weave": "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn",
	"razor": "res://assault/scenes/enemies/razor_drone/razor_drone.tscn",
	"ram": "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn",
	"sniper": "res://assault/scenes/enemies/sniper/sniper.tscn",
	"gatling": "res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor.tscn",
	"bomber": "res://assault/scenes/enemies/bomber/bomber.tscn",
	"mine_layer": "res://assault/scenes/enemies/mine_layer/mine_layer.tscn",
	"corvette": "res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn",
	"gunship": "res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn",
	"support": "res://assault/scenes/enemies/support_ship/support_ship.tscn",
	"hacker": "res://assault/scenes/enemies/hacker_frigate/hacker_frigate.tscn",
	"carrier": "res://assault/scenes/enemies/carrier/carrier.tscn",
	"tender": "res://assault/scenes/enemies/laser_tender/laser_tender.tscn",
	"twin": "res://assault/scenes/enemies/twin_laser_drone/twin_laser_drone.tscn",
	"ally": "res://assault/scenes/allies/ally_fighter/ally_fighter.tscn",
	"asteroid": "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn",
}
## The plan's table: every template that must exist (file name without `.tres`).
const ROSTER := [
	"fighter_dive_top", "fighter_side_pass_left", "fighter_low_sweep_left", "fighter_rise_bottom",
	"drone_dive_top", "drone_weave_left", "razor_orbit_dash_top", "ram_line_charge_top", "ram_line_charge_left",
	"sniper_corner_shot_top", "gatling_flank_left", "gatling_flank_top", "bomber_cross_top", "mine_layer_cross_left",
	"corvette_arc_top", "gunship_broadside_top", "support_escort_top", "hacker_arc_left", "carrier_hold_top",
	"tender_hold_left", "twin_pair_wall_top", "ally_rise_bottom", "asteroid_fall_top",
]

var _printed := 0


# ── helpers ──────────────────────────────────────────────────────────────────────────────────────────────────────────

func _names() -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(DIR):
		if f.get_extension() == "tres":
			out.append(f.get_basename())
	out.sort()
	return out


func _template(tname: String) -> EnemyRoute:
	return load(DIR + tname + ".tres") as EnemyRoute


## The enemy scene of a template, by the longest family key its name starts with.
func _scene_of(tname: String) -> String:
	var best := ""
	for key: String in SCENES:
		if tname.begins_with(key + "_") and key.length() > best.length():
			best = key
	return SCENES[best] if best != "" else ""


func _edge_suffix(tname: String) -> EnemyRoute.RouteEdge:
	if tname.ends_with("_top"):
		return EnemyRoute.RouteEdge.TOP
	if tname.ends_with("_left"):
		return EnemyRoute.RouteEdge.LEFT
	if tname.ends_with("_bottom"):
		return EnemyRoute.RouteEdge.BOTTOM
	return EnemyRoute.RouteEdge.NONE


## A one-wave layout (no budget, a long DURATION section) holding the template's route as a spawn of `scene_path`.
func _layout_with(route: EnemyRoute, scene_path: String) -> AssaultLayout:
	var l := AssaultLayout.new()
	l.name = "L"
	autofree(l)
	var s := LayoutSection.new()
	s.name = "s"
	s.duration = 120.0
	l.add_child(s)
	var w := LayoutWave.new()
	w.name = "W1"
	s.add_child(w)
	LayoutTimelineModel.new(l).add_spawn(w, route, load(scene_path))
	return l


## Errors only, as text (capped across the whole file).
func _errors_text(layout: AssaultLayout) -> String:
	var errs := LayoutLint.errors(LayoutLint.check(layout))
	if errs.is_empty():
		return ""
	if _printed >= MAX_PRINT_LINES:
		return "errors (output cap reached)"
	var text := LayoutLint.format(errs, mini(10, MAX_PRINT_LINES - _printed))
	_printed += text.count("\n") + 1
	return text


## The template slid by `delta` along its entry edge (x for TOP / BOTTOM, y for LEFT), optionally mirrored about 640.
func _slid(tpl: EnemyRoute, delta: float, mirrored: bool) -> EnemyRoute:
	var offset := Vector2(0.0, delta) if tpl.entry_edge == EnemyRoute.RouteEdge.LEFT else Vector2(delta, 0.0)
	var r := tpl.translated(offset)
	return r.mirrored() if mirrored else r


func _point(route: EnemyRoute, i: int) -> Vector2:
	return route.curve.get_point_position(i)


# ── 1. the roster ────────────────────────────────────────────────────────────────────────────────────────────────────

func test_every_planned_template_exists_and_none_is_unlisted() -> void:
	var names := _names()
	for tname in ROSTER:
		assert_true(names.has(tname), "template %s exists" % tname)
	for tname in names:
		assert_true(ROSTER.has(tname), "%s is on the roster (add it, with a family in SCENES)" % tname)
	assert_gte(names.size(), ROSTER.size(), "at least the planned templates were found")


func test_every_template_is_an_enemy_route_with_a_family_scene_and_its_edge_in_the_name() -> void:
	var seen := 0
	for tname in _names():
		var tpl := _template(tname)
		assert_true(tpl is EnemyRoute, "%s is an EnemyRoute" % tname)
		if tpl == null:
			continue
		assert_ne(_scene_of(tname), "", "%s has a family scene in SCENES" % tname)
		assert_eq(tpl.entry_edge, _edge_suffix(tname), "%s: entry_edge matches the name's edge" % tname)
		seen += 1
	assert_gte(seen, ROSTER.size(), "templates were actually checked")


func test_every_family_scene_exists() -> void:
	for key: String in SCENES:
		assert_true(ResourceLoader.exists(SCENES[key]), "%s scene exists" % key)


# ── 2. the contract fields ───────────────────────────────────────────────────────────────────────────────────────────

func test_entry_edge_slide_range_and_canonical_line() -> void:
	var seen := 0
	for tname in _names():
		var tpl := _template(tname)
		assert_ne(tpl.entry_edge, EnemyRoute.RouteEdge.NONE, "%s: entry_edge is set" % tname)
		assert_lte(tpl.slide_range.x, 0.0, "%s: slide_range.x <= 0" % tname)
		assert_gte(tpl.slide_range.y, 0.0, "%s: slide_range.y >= 0" % tname)
		assert_lt(tpl.slide_range.x, tpl.slide_range.y, "%s: the slide range is not empty" % tname)
		assert_gte(tpl.curve.point_count, 2, "%s: a route" % tname)
		assert_true(LayoutTimelineModel.on_canonical_line(tpl), "%s: point 0 %s on its edge's canonical line" % [tname, _point(tpl, 0)])
		var p0 := _point(tpl, 0)
		match tpl.entry_edge:
			EnemyRoute.RouteEdge.TOP:
				assert_almost_eq(p0.y, -440.0, 0.5, "%s: TOP line y -440" % tname)
				assert_almost_eq(p0.x, 400.0, 0.5, "%s: drawn for the left half (x 400)" % tname)
			EnemyRoute.RouteEdge.LEFT:
				assert_almost_eq(p0.x, -360.0, 0.5, "%s: LEFT line x -360" % tname)
			EnemyRoute.RouteEdge.BOTTOM:
				assert_almost_eq(p0.y, 1160.0, 0.5, "%s: BOTTOM line y 1160" % tname)
				assert_almost_eq(p0.x, 400.0, 0.5, "%s: drawn for the left half (x 400)" % tname)
		seen += 1
	assert_gte(seen, ROSTER.size(), "every template was checked")


func test_the_three_edges_each_have_templates() -> void:
	var edges := {}
	for tname in _names():
		edges[_template(tname).entry_edge] = true
	for e in [EnemyRoute.RouteEdge.TOP, EnemyRoute.RouteEdge.LEFT, EnemyRoute.RouteEdge.BOTTOM]:
		assert_true(edges.has(e), "a template enters from edge %d" % e)


# ── 3. lint at the slide extremes, left and mirrored ─────────────────────────────────────────────────────────────────

func test_every_template_lints_clean_at_both_slide_extremes_left_and_mirrored() -> void:
	var runs := 0
	for tname in _names():
		var tpl := _template(tname)
		var scene := _scene_of(tname)
		for delta in [tpl.slide_range.x, 0.0, tpl.slide_range.y]:
			for mirrored in [false, true]:
				var text := _errors_text(_layout_with(_slid(tpl, delta, mirrored), scene))
				assert_eq(text, "", "%s lints clean at slide %.0f%s %s" % [tname, delta, " mirrored" if mirrored else "", text])
				runs += 1
	assert_gte(runs, ROSTER.size() * 6, "every template ran at three slides, left and mirrored")


## The lint is not vacuous for these routes: just past the slide range a template does break a rule (every template whose
## range is bounded by a firing or exit point; a template whose range is only a convention is skipped, and at least half bound).
func test_the_slide_range_is_not_vacuous() -> void:
	var bounded := 0
	var total := 0
	for tname in _names():
		var tpl := _template(tname)
		var scene := _scene_of(tname)
		var broke := false
		for delta in [tpl.slide_range.x - 400.0, tpl.slide_range.y + 400.0]:
			if _errors_text(_layout_with(_slid(tpl, delta, false), scene)) != "":
				broke = true
		total += 1
		if broke:
			bounded += 1
	assert_gte(bounded * 2, total, "at least half the templates are bounded by their slide range (%d of %d)" % [bounded, total])


# ── 4. the placement rule ────────────────────────────────────────────────────────────────────────────────────────────

func test_place_puts_point_zero_on_p_beyond_the_slide_range_and_the_body_at_the_clamp() -> void:
	var checked := 0
	for tname in _names():
		var tpl := _template(tname)
		var scene := _scene_of(tname)
		var left := tpl.entry_edge == EnemyRoute.RouteEdge.LEFT
		var p0 := _point(tpl, 0)
		# Candidate p on the template's own edge line: along the edge at the view's two ends, and just past each slide extreme
		# (a TOP / BOTTOM p right of x 640 is placed on the mirrored template, whose slide range is negated and swapped).
		var along_values: Array[float] = []
		if left:
			for v in [p0.y + tpl.slide_range.y + 80.0, p0.y + tpl.slide_range.x - 80.0, -300.0, 1000.0]:
				along_values.append(v)
		else:
			for v in [0.0, 1280.0, p0.x + tpl.slide_range.y + 80.0, p0.x + tpl.slide_range.x - 80.0,
					880.0 - tpl.slide_range.x + 80.0, 880.0 - tpl.slide_range.y - 80.0]:
				if v >= 0.0 and v <= 1280.0:
					along_values.append(v)
		var found := 0
		for v in along_values:
			var p := Vector2(p0.x, v) if left else Vector2(v, p0.y)
			var base := tpl
			var lo := tpl.slide_range.x
			var hi := tpl.slide_range.y
			if not left and p.x > 640.0:
				base = tpl.mirrored()
				var m_lo := -hi
				hi = -lo
				lo = m_lo
			var along := (p.y - _point(base, 0).y) if left else (p.x - _point(base, 0).x)
			var clamped := clampf(along, lo, hi)
			if is_equal_approx(clamped, along):
				continue
			var placed := LayoutTimelineModel.place(tpl, p)
			assert_eq(_point(placed, 0), p, "%s: point 0 is exactly p %s" % [tname, p])
			var offset := Vector2(0.0, clamped) if left else Vector2(clamped, 0.0)
			var want := _point(base, 1) + offset
			assert_lt(_point(placed, 1).distance_to(want), 0.01, "%s: the body sits at the clamp (%s vs %s)" % [tname, _point(placed, 1), want])
			assert_eq(placed.stops.size(), tpl.stops.size(), "%s: stops carried over" % tname)
			assert_eq(placed.cues.size(), tpl.cues.size(), "%s: cues carried over" % tname)
			# The placed route is a real, lint-clean spawn: only its first leg runs from p.
			assert_eq(_errors_text(_layout_with(placed, scene)), "", "%s placed at %s lints clean" % [tname, p])
			found += 1
			checked += 1
		assert_gt(found, 0, "%s: a p beyond the slide range was found and placed" % tname)
	assert_gte(checked, ROSTER.size(), "every template was placed at least once beyond its range")


func test_the_template_resource_is_never_modified_by_placing_it() -> void:
	var tpl := _template("fighter_dive_top")
	var before := _point(tpl, 1)
	LayoutTimelineModel.place(tpl, Vector2(1000.0, -300.0))
	LayoutTimelineModel.place(tpl, Vector2(100.0, -500.0))
	assert_eq(_point(tpl, 0), Vector2(400.0, -440.0), "point 0 untouched")
	assert_eq(_point(tpl, 1), before, "the body untouched")


# ── 5. cues and holds come from the families ─────────────────────────────────────────────────────────────────────────

func test_every_cue_names_an_action_its_family_has_and_fits_its_stop() -> void:
	var cues := 0
	for tname in _names():
		var tpl := _template(tname)
		var actions := RouteActions.describe_scene(load(_scene_of(tname)))
		var timeline := RouteTimeline.new(tpl)
		for cue in tpl.cues:
			assert_true(actions.has(cue.action), "%s: the family has the action %s" % [tname, cue.action])
			if not actions.has(cue.action):
				continue
			var info: Dictionary = actions[cue.action]
			if cue.stop >= 0:
				var stop := tpl.stops[cue.stop]
				var begin := cue.offset
				if info.get("needs_stop", false):
					assert_lte(begin + float(info["duration"]), stop.hold + 1e-6, "%s: %s fits its stop's hold" % [tname, cue.action])
			assert_gte(timeline.cue_time(cue), 0.0, "%s: the cue resolves" % tname)
			assert_lte(timeline.cue_time(cue), timeline.total_time(), "%s: the cue fires before the route ends" % tname)
			cues += 1
	assert_gte(cues, 20, "templates carry cues")


## The sniper template follows plan §20: two stops, each at least aim + lock + 0.4 s, a `rail_shot` at each, one upper corner
## then the other.
func test_the_sniper_template_shoots_from_both_upper_corners() -> void:
	var tpl := _template("sniper_corner_shot_top")
	assert_eq(tpl.stops.size(), 2, "two stops")
	var cfg := load("res://assault/scenes/enemies/sniper/sniper_config.tres")
	for st in tpl.stops:
		assert_gte(st.hold, cfg.aim_seconds + cfg.lock_seconds + 0.4 - 1e-6, "a stop holds the whole shot plus 0.4 s")
	assert_eq(tpl.cues.size(), 2)
	assert_eq(tpl.cues[0].action, &"rail_shot")
	assert_eq(tpl.cues[1].action, &"rail_shot")
	assert_lt(_point(tpl, tpl.stops[0].point).x, 640.0, "the first shot is from the left upper corner")
	assert_gt(_point(tpl, tpl.stops[1].point).x, 640.0, "the second from the right")


## The fighter templates cover the lower corridor (§20): a sweep whose firing stop sits low on the screen.
func test_the_low_sweep_fires_from_the_lower_corridor() -> void:
	var tpl := _template("fighter_low_sweep_left")
	var stop_y := _point(tpl, tpl.stops[0].point).y
	assert_gte(stop_y, 540.0, "the stop is in the lower corridor (y %.0f)" % stop_y)
	assert_eq(tpl.cues[0].action, &"aimed_burst")
