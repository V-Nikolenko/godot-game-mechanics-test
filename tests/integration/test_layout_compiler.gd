## INTENT tests for Phase 15 t7 (docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.8): levels are scenes edited in Godot.
## `AssaultLayout` / `LayoutSection` / `LayoutWave` / `LayoutSpawn` (a `Path2D`) with `RouteStopMarker` / `RouteCueMarker` /
## `RouteLaunchPath` children and `LayoutEvent`s compile through `LayoutCompiler` into the `LevelSection` / `WaveResource` /
## `SpawnEntryResource` data `WaveManager` runs. The cue dropdown is built with no enemy scene instantiated, moved nodes compile
## to offset points, formation and route data scripts are `@tool`.
##
## Mostly pure data on off-tree nodes; the WaveManager row is hand-ticked at dt = 1/64 with a plain `Camera2D` at (640, 360),
## which puts view pixel (0, 0) at world (0, 0).
extends GutTest

const FIXTURE_LAYOUT := "res://tests/helpers/fixture_layout.tscn"
const FIXTURE_ENEMY := "res://tests/helpers/fixture_enemy.tscn"
const VARIANT_LAYOUT := "res://tests/fixtures/layout/difficulty_variant_layout.tscn"
const LEVEL_1_LAYOUT := "res://assault/scenes/levels/edelia/1/level_1_layout.tscn"
const COUNTING_ENEMY := "res://tests/helpers/fixture_counting_enemy.tscn"
const COUNTING_SCRIPT: GDScript = preload("res://tests/helpers/fixture_counting_enemy.gd")
const DIRECTOR_PATH := "res://assault/scenes/levels/edelia/1/level_1_director.gd"
const WALL_PATH := "res://assault/scenes/hazards/laser_ray/laser_wall.tscn"
const DT := 1.0 / 64.0
const GENERIC := ["face_player", "light", "wait"]

const TOOL_SCRIPTS := [
	"res://global/resources/formation/formation_resource.gd",
	"res://global/resources/formation/cluster_formation.gd",
	"res://global/resources/formation/diagonal_formation.gd",
	"res://global/resources/formation/line_formation.gd",
	"res://global/resources/formation/v_formation.gd",
	"res://global/resources/formation/w_formation.gd",
	"res://global/resources/formation/wedge_formation.gd",
	"res://assault/scenes/systems/routes/enemy_route.gd",
	"res://assault/scenes/systems/routes/route_stop.gd",
	"res://assault/scenes/systems/routes/route_cue.gd",
	"res://assault/scenes/systems/routes/route_timeline.gd",
	"res://assault/scenes/systems/routes/route_sample.gd",
]
const LAYOUT_DIR := "res://assault/layout"


# ── fixtures ────────────────────────────────────────────────────────────────────────────────────────────────────────

func _fixture() -> AssaultLayout:
	var layout := (load(FIXTURE_LAYOUT) as PackedScene).instantiate() as AssaultLayout
	autofree(layout)
	return layout


func _curve(points: Array) -> Curve2D:
	var c := Curve2D.new()
	for p: Vector2 in points:
		c.add_point(p)
	return c


## A one-section, one-wave layout with one spawn on `points`, built off-tree. Returns [layout, section, wave, spawn].
func _small(points: Array = [Vector2(100.0, -40.0), Vector2(300.0, 400.0), Vector2(500.0, 900.0)]) -> Array:
	var layout := AssaultLayout.new()
	autofree(layout)
	var section := LayoutSection.new()
	section.name = "S"
	layout.add_child(section)
	var wave := LayoutWave.new()
	wave.name = "W"
	section.add_child(wave)
	var spawn := LayoutSpawn.new()
	spawn.name = "A"
	spawn.enemy = load(FIXTURE_ENEMY)
	spawn.curve = _curve(points)
	wave.add_child(spawn)
	return [layout, section, wave, spawn]


func _entry(layout: AssaultLayout, section := 0, wave := 0, entry := 0) -> SpawnEntryResource:
	var sections := LayoutCompiler.compile(layout)
	return sections[section].waves[wave].entries[entry]


func _points(route: EnemyRoute) -> Array:
	var out: Array = []
	for i in route.curve.point_count:
		out.append(route.curve.get_point_position(i))
	return out


func _assert_points_near(got: Array, want: Array, why: String) -> void:
	assert_eq(got.size(), want.size(), why + ": point count")
	for i in mini(got.size(), want.size()):
		assert_almost_eq(got[i] as Vector2, want[i] as Vector2, Vector2(0.001, 0.001), "%s: point %d" % [why, i])


## The source's first line that is not blank and not a comment.
static func _first_code_line(source: String) -> String:
	for line in source.split("\n"):
		var t := line.strip_edges()
		if t == "" or t.begins_with("#"):
			continue
		return t
	return ""


func _gd_files(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.ends_with(".gd"):
			out.append(dir_path.path_join(f))
	for d in dir.get_directories():
		out.append_array(_gd_files(dir_path.path_join(d)))
	return out


# ── 1. The fixture scene compiles exactly ───────────────────────────────────────────────────────────────────────────

func test_sections_waves_and_entries_compile_exactly() -> void:
	var sections := LayoutCompiler.compile(_fixture())
	assert_eq(sections.size(), 2)
	var opening := sections[0]
	assert_eq(opening.section_name, &"opening")
	assert_eq(opening.end_condition, LevelSection.EndCondition.DURATION)
	assert_eq(opening.duration, 20.0)
	assert_eq(opening.transition_in_duration, 1.5)
	assert_eq(opening.waves.size(), 2)
	assert_eq(opening.waves[0].trigger_time, 2.0)
	assert_eq(opening.waves[1].trigger_time, 6.0)
	var cleared := sections[1]
	assert_eq(cleared.section_name, &"Cleared", "an empty section_name falls back to the node name")
	assert_eq(cleared.end_condition, LevelSection.EndCondition.ENEMIES_CLEARED)
	assert_eq(cleared.enemies_cleared_timeout, 12.0)
	assert_eq(cleared.waves[0].trigger_time, 1.0)

	var lead := opening.waves[0].entries[0]
	assert_eq(lead.ship_scene, load(FIXTURE_ENEMY))
	assert_eq(lead.spawn_delay, 0.5)
	assert_eq(lead.spawn_name, &"opening/W1/Lead", "<section>/<wave node>/<spawn node>")
	assert_eq(cleared.waves[0].entries[0].spawn_name, &"Cleared/W1/Pair")
	assert_true(lead.is_route_entry())
	var r := lead.route
	assert_eq(r.speed, 200.0)
	assert_eq(r.face, EnemyRoute.RouteFace.FIXED)
	assert_eq(r.face_angle, 0.25)
	assert_false(r.ease_legs)
	_assert_points_near(_points(r), [Vector2(200, -60), Vector2(200, 300), Vector2(600, 300), Vector2(900, 800)], "the drawn curve")
	assert_eq(r.curve.get_point_in(2), Vector2(-40, 0), "handles kept")
	assert_eq(r.curve.get_point_out(2), Vector2(40, 0))
	assert_eq(r.stops.size(), 1)
	assert_eq(r.stops[0].point, 1)
	assert_eq(r.stops[0].hold, 1.2)
	assert_eq(r.stops[0].speed_after, 300.0)
	assert_eq(r.cues.size(), 2)
	assert_eq([r.cues[0].stop, r.cues[0].offset, r.cues[0].action, r.cues[0].params], [0, 0.2, &"burst", {"n": 3}])
	assert_eq([r.cues[1].time, r.cues[1].stop, r.cues[1].action], [4.0, -1, &"wait"])
	assert_eq(r.cues[1].params, {"route": "PortDrones"})


func test_section_background_and_route_ease_pass_through() -> void:
	var parts := _small()
	var section: LayoutSection = parts[1]
	var phase := BackgroundPhase.new()
	section.background_phase = phase
	section.transition_in_duration = 3.25
	(parts[3] as LayoutSpawn).ease_legs = true
	var compiled := LayoutCompiler.compile(parts[0])
	assert_eq(compiled[0].background_phase, phase)
	assert_eq(compiled[0].transition_in_duration, 3.25)
	assert_eq(compiled[0].section_name, &"S")
	assert_true(compiled[0].waves[0].entries[0].route.ease_legs)


func test_compiled_cue_params_are_a_deep_copy() -> void:
	var layout := _fixture()
	var r := _entry(layout).route
	r.cues[0].params["n"] = 99
	var marker := layout.get_node("Opening/W1/Lead/Fire") as RouteCueMarker
	assert_eq(marker.params, {"n": 3}, "editing the compiled cue leaves the marker untouched")


# ── 2. Launch paths ─────────────────────────────────────────────────────────────────────────────────────────────────

func test_a_launch_path_compiles_relative_to_its_launch_point() -> void:
	var entry := _entry(_fixture())
	assert_eq(entry.launch_routes.size(), 1)
	assert_true(entry.launch_routes.has(&"PortDrones"), "keyed by the node name")
	var lr: EnemyRoute = entry.launch_routes[&"PortDrones"]
	_assert_points_near(_points(lr), [Vector2.ZERO, Vector2(0, 200), Vector2(-200, 600)], "point 0 at (0, 0)")
	assert_eq(lr.speed, 320.0)
	assert_eq(lr.stops.size(), 1, "its own stop marker")
	assert_eq(lr.stops[0].hold, 0.5)
	assert_eq(lr.cues.size(), 0, "the spawn's cues are not the launch path's")


func test_compiled_sections_spawn_route_ships_through_wave_manager_and_resolve_the_launch_route() -> void:
	var container := Node2D.new()
	add_child_autofree(container)
	var cam := Camera2D.new()
	add_child_autofree(cam)
	cam.global_position = Vector2(640.0, 360.0)
	cam.make_current()
	var wm := WaveManager.new()
	wm.enemy_container = container
	add_child_autofree(wm)
	wm.set_physics_process(false)

	var sections := LayoutCompiler.compile(_fixture())
	wm.load_section(sections[0].waves)
	var ticks_to_spawn := 0
	while container.get_child_count() == 0 and ticks_to_spawn < 400:
		wm.advance(DT)
		ticks_to_spawn += 1
	assert_eq(container.get_child_count(), 1, "the lead spawned")
	assert_eq(ticks_to_spawn, 160, "trigger 2.0 s + delay 0.5 s = 160 ticks at 1/64")
	var ship := container.get_child(0)
	assert_eq(ship.global_position, Vector2(200.0, -60.0), "at origin + point 0")
	var follower := ship.get_node_or_null("RouteFollower") as RouteFollower
	assert_not_null(follower, "a route ship")
	assert_eq(ship.get_meta(&"spawn_name", &""), &"opening/W1/Lead")
	var cue: RouteCue = follower.route.cues[1]
	var named := StringName(cue.params["route"])
	var lr: EnemyRoute = follower.actions().launch_route(named)
	assert_not_null(lr, "the cue's launch route resolves on the spawned ship")
	if lr != null:
		_assert_points_near(_points(lr), [Vector2.ZERO, Vector2(0, 200), Vector2(-200, 600)], "the compiled launch route")


# ── 3. The cue dropdown ─────────────────────────────────────────────────────────────────────────────────────────────

func test_the_cue_enum_lists_the_enemys_actions_without_instantiating_it() -> void:
	var spawn := LayoutSpawn.new()
	autofree(spawn)
	spawn.enemy = load(COUNTING_ENEMY)
	var marker := RouteCueMarker.new()
	spawn.add_child(marker)
	var before: int = COUNTING_SCRIPT.inits
	var names := marker.action_names()
	var prop: Dictionary = {}
	for p in marker.get_property_list():
		if p.name == "action":
			prop = p
	assert_eq(COUNTING_SCRIPT.inits, before, "no enemy was constructed")
	assert_eq(Array(names), ["burst", "face_player", "finale", "light", "long", "wait"], "the fixture's actions, sorted")
	assert_eq(prop.get("hint"), PROPERTY_HINT_ENUM)
	assert_eq(prop.get("hint_string"), "burst,face_player,finale,light,long,wait")
	# Control: the counter does count a construction.
	var probe := (load(COUNTING_ENEMY) as PackedScene).instantiate()
	assert_eq(COUNTING_SCRIPT.inits, before + 1, "the counter sees an instantiate()")
	probe.free()


func test_the_cue_enum_under_a_launch_path_or_with_no_enemy_is_the_generic_set() -> void:
	var lp := RouteLaunchPath.new()
	autofree(lp)
	var m1 := RouteCueMarker.new()
	lp.add_child(m1)
	assert_eq(Array(m1.action_names()), GENERIC)
	var spawn := LayoutSpawn.new()
	autofree(spawn)
	var m2 := RouteCueMarker.new()
	spawn.add_child(m2)
	assert_eq(Array(m2.action_names()), GENERIC, "a spawn with no enemy")


# ── 4. Frames ───────────────────────────────────────────────────────────────────────────────────────────────────────

func test_a_moved_spawn_compiles_to_offset_points() -> void:
	var parts := _small()
	var base := _points(_entry(parts[0]).route)
	(parts[3] as LayoutSpawn).position = Vector2(37.0, -12.0)
	var moved := _points(_entry(parts[0]).route)
	var want: Array = []
	for p: Vector2 in base:
		want.append(p + Vector2(37.0, -12.0))
	_assert_points_near(moved, want, "moved by the node's offset")
	(parts[2] as LayoutWave).position = Vector2(-7.0, 5.0)
	want.clear()
	for p: Vector2 in base:
		want.append(p + Vector2(30.0, -7.0))
	_assert_points_near(_points(_entry(parts[0]).route), want, "a moved wave adds its offset too")


func test_a_moved_section_compiles_to_the_same_points() -> void:
	var parts := _small()
	var base := _points(_entry(parts[0]).route)
	(parts[1] as LayoutSection).position = Vector2(1600.0, 240.0)
	_assert_points_near(_points(_entry(parts[0]).route), base, "the section frame moves with the section")


func test_a_rotated_spawn_rotates_points_and_handles() -> void:
	var parts := _small([Vector2(100.0, 0.0), Vector2(200.0, 0.0)])
	var spawn: LayoutSpawn = parts[3]
	spawn.curve.set_point_out(0, Vector2(10.0, 0.0))
	spawn.rotation = PI * 0.5
	var r := _entry(parts[0]).route
	_assert_points_near(_points(r), [Vector2(0.0, 100.0), Vector2(0.0, 200.0)], "rotated about the node origin")
	assert_almost_eq(r.curve.get_point_out(0), Vector2(0.0, 10.0), Vector2(0.001, 0.001), "a handle rotates, never translates")


func test_on_tree_the_frame_transform_matches_the_global_transforms() -> void:
	var parts := _small()
	var layout: AssaultLayout = parts[0]
	var section: LayoutSection = parts[1]
	var spawn: LayoutSpawn = parts[3]
	layout.position = Vector2(11.0, 13.0)
	section.position = Vector2(1600.0, -50.0)
	(parts[2] as LayoutWave).position = Vector2(3.0, 4.0)
	spawn.position = Vector2(-20.0, 70.0)
	spawn.rotation = 0.3
	add_child(layout)
	var want := section.global_transform.affine_inverse() * spawn.global_transform
	var got := LayoutCompiler.frame_transform(spawn)
	assert_almost_eq(got.origin, want.origin, Vector2(0.001, 0.001))
	assert_almost_eq(got.x, want.x, Vector2(0.0001, 0.0001))
	assert_almost_eq(got.y, want.y, Vector2(0.0001, 0.0001))
	remove_child(layout)


# ── 5. Pass-through fields ──────────────────────────────────────────────────────────────────────────────────────────

func test_mirror_train_formation_anchor_motion_and_props_pass_through() -> void:
	var pair := LayoutCompiler.compile(_fixture())[1].waves[0].entries[0]
	assert_true(pair.mirror)
	assert_eq(pair.train_count, 2)
	assert_eq(pair.train_spacing, 0.75)
	assert_eq(pair.anchor, AssaultFrame.RouteSpawnAnchor.WORLD)
	var parts := _small()
	var spawn: LayoutSpawn = parts[3]
	var formation := VFormation.new()
	spawn.formation = formation
	spawn.motion = SpawnEntryResource.LayoutMotion.OWN
	spawn.initial_props = {"direction": 1.0, "nested": {"a": 1}}
	var e := _entry(parts[0])
	assert_eq(e.formation, formation)
	assert_eq(e.motion, SpawnEntryResource.LayoutMotion.OWN)
	assert_false(e.is_route_entry(), "OWN: placed by base_offset, own logic")
	assert_eq(e.initial_props, {"direction": 1.0, "nested": {"a": 1}})
	e.initial_props["nested"]["a"] = 2
	assert_eq(spawn.initial_props["nested"]["a"], 1, "a deep copy")
	assert_false(_entry(_fixture()).mirror, "a plain spawn has no mirror")
	assert_eq(_entry(_fixture()).train_count, 1)


func test_base_offset_is_point_zero_in_design_units() -> void:
	assert_eq(_entry(_fixture()).base_offset, (Vector2(200.0, -60.0) - Vector2(640.0, 360.0)) / ArenaCamera.WORLD_SCALE)
	assert_eq(_entry(_fixture()).base_offset, Vector2(-220.0, -210.0))


# ── 6. Events ───────────────────────────────────────────────────────────────────────────────────────────────────────

func test_events_compile_to_the_column_schedule_shape_sorted_by_time() -> void:
	var ev := LayoutCompiler.events(_fixture())
	assert_eq(ev.keys(), [&"opening", &"Cleared"])
	var rows: Array = ev[&"opening"]
	assert_eq(rows.size(), 2)
	assert_eq(rows[0]["time"], 3.0, "sorted by time, not child order")
	assert_eq(rows[0]["columns"], [640])
	assert_eq(rows[1]["time"], 8.0)
	assert_eq(rows[1]["columns"], [256, 768])
	assert_typeof(rows[1]["columns"], TYPE_ARRAY, "an Array like laser_column_schedule()")
	assert_typeof(rows[1]["columns"][0], TYPE_INT)
	assert_eq(rows[1]["kind"], LayoutEvent.LayoutEventKind.LASER_COLUMNS)
	assert_eq([rows[1]["warn"], rows[1]["active"]], [3.0, 4.0])
	assert_null(rows[1]["scene"])


func test_a_laser_wall_event_compiles_with_its_scene_and_position() -> void:
	var rows: Array = LayoutCompiler.events(_fixture())[&"Cleared"]
	assert_eq(rows.size(), 1)
	var wall: Dictionary = rows[0]
	assert_eq(wall["kind"], LayoutEvent.LayoutEventKind.LASER_WALL)
	assert_eq(wall["scene"], load(WALL_PATH), "the default wall scene")
	assert_eq(wall["position"], Vector2(640.0, 40.0), "its point in the section frame (the section sits at x 1600)")
	# An explicit scene wins.
	var parts := _small()
	var event := LayoutEvent.new()
	event.kind = LayoutEvent.LayoutEventKind.LASER_WALL
	var other := load("res://assault/scenes/hazards/laser_ray/laser_ray.tscn") as PackedScene
	event.scene = other
	event.position = Vector2(10.0, 20.0)
	(parts[1] as LayoutSection).add_child(event)
	var r2: Array = LayoutCompiler.events(parts[0])[&"S"]
	assert_eq(r2[0]["scene"], other)
	assert_eq(r2[0]["position"], Vector2(10.0, 20.0))


func test_layout_event_defaults_equal_the_directors_column_spans() -> void:
	var consts := (load(DIRECTOR_PATH) as GDScript).get_script_constant_map()
	assert_true(consts.has("COLUMN_WARN_SECONDS") and consts.has("COLUMN_ACTIVE_SECONDS"), "precondition")
	assert_eq(LayoutEvent.DEFAULT_WARN, consts.get("COLUMN_WARN_SECONDS"))
	assert_eq(LayoutEvent.DEFAULT_ACTIVE, consts.get("COLUMN_ACTIVE_SECONDS"))
	var e := LayoutEvent.new()
	autofree(e)
	assert_eq([e.warn, e.active], [LayoutEvent.DEFAULT_WARN, LayoutEvent.DEFAULT_ACTIVE])


# ── 7. @tool source check ───────────────────────────────────────────────────────────────────────────────────────────

func test_formation_route_data_and_layout_scripts_are_tool_scripts() -> void:
	var files: Array[String] = []
	for p: String in TOOL_SCRIPTS:
		files.append(p)
	var layout_files := _gd_files(LAYOUT_DIR)
	assert_gte(layout_files.size(), 10, "every assault/layout script is swept")
	files.append_array(layout_files)
	for path in files:
		var src := FileAccess.get_file_as_string(path)
		assert_ne(src, "", "%s readable" % path)
		assert_eq(_first_code_line(src), "@tool", "%s starts with @tool" % path)
	# The check can fail.
	assert_ne(_first_code_line("## doc\nclass_name X\nextends Resource\n@tool\n"), "@tool", "a late @tool is rejected")
	assert_eq(_first_code_line("# c\n\n@tool\nextends Node\n"), "@tool")


# ── 8. Boundaries ───────────────────────────────────────────────────────────────────────────────────────────────────

func test_an_empty_wave_compiles_to_an_empty_wave_resource() -> void:
	var w := LayoutCompiler.compile(_fixture())[0].waves[1]
	assert_eq(w.trigger_time, 6.0)
	assert_eq(w.entries.size(), 0)


func test_a_spawn_with_no_enemy_is_skipped_and_reported() -> void:
	var parts := _small()
	var bare := LayoutSpawn.new()
	bare.name = "Bare"
	bare.curve = _curve([Vector2(0, -50), Vector2(0, 800)])
	(parts[2] as LayoutWave).add_child(bare)
	var issues: Array = []
	var sections := LayoutCompiler.compile(parts[0], issues)
	assert_eq(sections[0].waves[0].entries.size(), 1, "the other spawn still compiles")
	assert_eq(sections[0].waves[0].entries[0].spawn_name, &"S/W/A")
	assert_eq(issues.size(), 1)
	assert_eq(issues[0]["rule"], &"no_enemy")
	assert_eq(issues[0]["node_path"], NodePath("S/W/Bare"), "relative to the layout root")


func test_a_spawn_with_no_points_compiles_without_an_error() -> void:
	var parts := _small()
	var spawn: LayoutSpawn = parts[3]
	spawn.curve = Curve2D.new()
	var issues: Array = []
	var e: SpawnEntryResource = LayoutCompiler.compile(parts[0], issues)[0].waves[0].entries[0]
	assert_eq(e.base_offset, Vector2.ZERO)
	assert_eq(e.route.curve.point_count, 0)
	assert_eq(issues.size(), 1)
	assert_eq(issues[0]["rule"], &"no_points")
	assert_eq(spawn.alive_window(), Vector2.ZERO, "trigger 0 + delay 0, total 0")
	spawn.curve = null
	issues.clear()
	e = LayoutCompiler.compile(parts[0], issues)[0].waves[0].entries[0]
	assert_eq(e.route.curve.point_count, 0, "a null curve compiles to an empty one")
	assert_eq(issues[0]["rule"], &"no_points")
	assert_eq(spawn.alive_window(), Vector2.ZERO)


# ── 9. Drawing helpers ──────────────────────────────────────────────────────────────────────────────────────────────

func test_alive_window_spans_spawn_to_the_last_copys_route_end() -> void:
	var layout := _fixture()
	var lead := layout.get_node("Opening/W1/Lead") as LayoutSpawn
	var total := RouteTimeline.new(_entry(layout).route).total_time()
	assert_gt(total, 1.2, "precondition: a real route with its hold")
	var w := lead.alive_window()
	assert_almost_eq(w.x, 2.5, 1e-6, "trigger 2.0 + delay 0.5")
	assert_almost_eq(w.y, 2.5 + total, 1e-4)
	var pair := layout.get_node("Cleared/W1/Pair") as LayoutSpawn
	var pair_total := RouteTimeline.new(_curve_route(pair)).total_time()
	assert_almost_eq(pair.alive_window(), Vector2(1.0, 1.0 + 0.75 + pair_total), Vector2(1e-4, 1e-4), "the train's last member")
	var parts := _small()
	var spawn: LayoutSpawn = parts[3]
	var formation := DiagonalFormation.new()
	formation.count = 3
	formation.stagger_delay = 0.4
	spawn.formation = formation
	var t3 := RouteTimeline.new(_curve_route(spawn)).total_time()
	assert_almost_eq(spawn.alive_window().y, 0.8 + t3, 1e-4, "the latest slot's delay")


func _curve_route(spawn: LayoutSpawn) -> EnemyRoute:
	return LayoutCompiler.route_from_path(spawn)


func test_formation_offsets_are_slot_offsets_times_world_scale() -> void:
	var formation := DiagonalFormation.new()
	formation.count = 3
	formation.step_x = 20.0
	formation.step_y = 10.0
	formation.stagger_delay = 0.5
	var slots: Array = formation.compute_slots()
	var got := LayoutCompiler.formation_offsets(formation)
	assert_eq(got.size(), 3)
	for i in 3:
		assert_eq(got[i][0], (slots[i] as FormationResource.FormationSlot).offset * 2.0, "slot %d x WORLD_SCALE (2)" % i)
		assert_eq(got[i][1], (slots[i] as FormationResource.FormationSlot).delay)
	assert_ne(got[2][0], Vector2.ZERO, "precondition: the slots differ")
	assert_eq(LayoutCompiler.formation_offsets(null), [])


func test_drawable_route_drops_invalid_stops_but_the_compiled_route_keeps_them() -> void:
	var parts := _small()
	var spawn: LayoutSpawn = parts[3]
	for point in [0, 1, 2]:  # 0 and 2 (the last point) are invalid stops
		var m := RouteStopMarker.new()
		m.point = point
		m.hold = 0.5
		spawn.add_child(m)
	var cue := RouteCueMarker.new()
	cue.stop = 1  # the stop on point 1
	cue.action = &"wait"
	spawn.add_child(cue)
	var compiled := _entry(parts[0]).route
	assert_eq(compiled.stops.size(), 3, "the compiled route keeps every stop (t8's lint reports the bad ones)")
	var drawable := LayoutCompiler.drawable_route(compiled)
	assert_eq(drawable.stops.size(), 1)
	assert_eq(drawable.stops[0].point, 1)
	assert_eq(drawable.cues[0].stop, 0, "the cue follows its stop to its new index")
	var timeline := RouteTimeline.new(drawable)  # no engine error: nothing invalid left
	assert_almost_eq(timeline.cue_time(drawable.cues[0]), timeline.time_at_stop(0).x, 1e-6)
	assert_eq(compiled.stops.size(), 3, "the compiled route is untouched")


func test_ghost_texture_reads_the_enemy_sprite_without_instantiating() -> void:
	var tex := LayoutSpawn.ghost_texture(load("res://assault/scenes/enemies/fighter/fighter.tscn"))
	assert_not_null(tex, "the fighter's sprite")
	assert_true(tex is Texture2D)
	assert_null(LayoutSpawn.ghost_texture(null))
	var before: int = COUNTING_SCRIPT.inits
	LayoutSpawn.ghost_texture(load(COUNTING_ENEMY))
	assert_eq(COUNTING_SCRIPT.inits, before, "read through get_state()")


# ── 10. Difficulty masks (Phase 16 t10a, epic plan docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md §2.12, §4.10) ──────────

func _variant() -> AssaultLayout:
	var layout := (load(VARIANT_LAYOUT) as PackedScene).instantiate() as AssaultLayout
	autofree(layout)
	return layout


static func _names(sections: Array) -> Array:
	var out: Array = []
	for e: SpawnEntryResource in sections[0].waves[0].entries:
		out.append(String(e.spawn_name).get_file())
	return out


## Everything a compiled route holds, as plain values.
static func _route_row(r: EnemyRoute) -> Array:
	if r == null:
		return []
	var out: Array = [r.speed, r.face, r.face_angle, r.ease_legs]
	for i in r.curve.point_count:
		out.append([r.curve.get_point_position(i), r.curve.get_point_in(i), r.curve.get_point_out(i)])
	for st in r.stops:
		out.append(["stop", st.point, st.hold])
	for cue in r.cues:
		out.append(["cue", cue.time, cue.stop, cue.offset, cue.action, cue.params])
	return out


## Everything compiled sections hold, as plain values (two compiles compare equal when they are the same level).
static func _sections_row(sections: Array) -> Array:
	var out: Array = []
	for s: LevelSection in sections:
		var waves: Array = []
		for w: WaveResource in s.waves:
			var entries: Array = []
			for e: SpawnEntryResource in w.entries:
				var launches: Array = []
				for key in e.launch_routes:
					launches.append([key, _route_row(e.launch_routes[key])])
				var formation: Array = []
				if e.formation != null:
					for slot: FormationResource.FormationSlot in e.formation.compute_slots():
						formation.append([slot.offset, slot.delay])
				entries.append([e.ship_scene.resource_path, e.spawn_delay, e.base_offset, e.seed_index, e.motion, e.anchor,
						e.spawn_name, e.mirror, e.train_count, e.train_spacing, e.initial_props, formation, _route_row(e.route),
						launches])
			waves.append([w.trigger_time, entries])
		out.append([s.section_name, s.end_condition, s.duration, s.enemies_cleared_timeout, s.transition_in_duration, waves])
	return out


func test_every_layout_node_defaults_to_every_difficulty() -> void:
	for node: Node in [LayoutSpawn.new(), RouteCueMarker.new(), LayoutEvent.new()]:
		autofree(node)
		assert_eq(node.get(&"difficulty_mask"), EnemyDifficulty.MASK_ALL, "%s" % node.get_script().get_global_name())
	assert_eq(SpawnEntryResource.new().seed_index, -1, "a hand-built entry keeps its list position")


func test_level_1_compiles_at_normal_exactly_as_with_no_difficulty() -> void:
	var layout := (load(LEVEL_1_LAYOUT) as PackedScene).instantiate() as AssaultLayout
	autofree(layout)
	var plain := LayoutCompiler.compile(layout)
	var normal := LayoutCompiler.compile(layout, [], EnemyDifficulty.Level.NORMAL)
	assert_eq(_sections_row(normal), _sections_row(plain), "no argument is Normal")
	assert_eq(LayoutCompiler.events(layout, EnemyDifficulty.Level.NORMAL), LayoutCompiler.events(layout))
	# Normal seeds never move: today's seed of an entry is its list position in the wave.
	var checked := 0
	var moved := 0
	for s: LevelSection in normal:
		for w: WaveResource in s.waves:
			for i in w.entries.size():
				checked += 1
				if w.entries[i].seed_index != i:
					moved += 1
	assert_gt(checked, 30, "non-vacuity: level 1's entries are checked")
	assert_eq(moved, 0, "every Normal entry's seed_index is its list position")


func test_the_variant_fixture_drops_exactly_the_masked_nodes_per_difficulty() -> void:
	var want := {
		EnemyDifficulty.Level.EASY: {"names": ["Own", "Gunner"], "cues": 1, "events": 0},
		EnemyDifficulty.Level.NORMAL: {"names": ["Own", "Gunner"], "cues": 0, "events": 1},
		EnemyDifficulty.Level.HARD: {"names": ["Own", "Gunner"], "cues": 0, "events": 1},
		EnemyDifficulty.Level.VERY_HARD: {"names": ["VeryHardExtra", "Own", "Gunner"], "cues": 0, "events": 1},
	}
	var layout := _variant()
	for level: int in want:
		var issues: Array = []
		var sections := LayoutCompiler.compile(layout, issues, level)
		var at := "at difficulty %d" % level
		assert_eq(issues, [], at)
		assert_eq(_names(sections), want[level]["names"], at)
		var entries: Array = sections[0].waves[0].entries
		assert_eq((entries[entries.size() - 1] as SpawnEntryResource).route.cues.size(), want[level]["cues"], "the gunner's cues " + at)
		assert_eq((entries[entries.size() - 1] as SpawnEntryResource).route.stops.size(), 1, "stops are never masked " + at)
		var rows: Array = LayoutCompiler.events(layout, level)[&"main"]
		assert_eq(rows.size(), want[level]["events"], "events " + at)


func test_seed_index_is_the_unfiltered_position_at_every_difficulty() -> void:
	var layout := _variant()
	for level in EnemyDifficulty.Level.values():
		var by_name := {}
		for e: SpawnEntryResource in LayoutCompiler.compile(layout, [], level)[0].waves[0].entries:
			by_name[String(e.spawn_name).get_file()] = e.seed_index
		assert_eq(by_name.get("Own"), 1, "the ship after the masked spawn, at difficulty %d" % level)
		assert_eq(by_name.get("Gunner"), 2)
		if level == EnemyDifficulty.Level.VERY_HARD:
			assert_eq(by_name.get("VeryHardExtra"), 0)


## Boundary: a spawn with no enemy was never in the list, so it takes no seed index; a mask of 0 drops at every difficulty.
func test_seed_index_skips_a_spawn_with_no_enemy_and_an_empty_mask_drops_everywhere() -> void:
	var parts := _small()
	var bare := LayoutSpawn.new()
	bare.name = "Bare"
	(parts[2] as LayoutWave).add_child(bare)
	(parts[2] as LayoutWave).move_child(bare, 0)
	var nowhere := LayoutSpawn.new()
	nowhere.name = "Nowhere"
	nowhere.enemy = load(FIXTURE_ENEMY)
	nowhere.curve = _curve([Vector2(0, -50), Vector2(0, 800)])
	nowhere.difficulty_mask = 0
	(parts[2] as LayoutWave).add_child(nowhere)
	(parts[2] as LayoutWave).move_child(nowhere, 1)
	for level in EnemyDifficulty.Level.values():
		var entries: Array = LayoutCompiler.compile(parts[0], [], level)[0].waves[0].entries
		assert_eq(entries.size(), 1, "difficulty %d" % level)
		assert_eq(entries[0].seed_index, 1, "after the empty-mask spawn, not counting the one with no enemy")


func test_route_from_path_drops_a_masked_cue() -> void:
	var gunner := _variant().get_node("Main/W1/Gunner") as LayoutSpawn
	assert_eq(LayoutCompiler.route_from_path(gunner).cues.size(), 0, "no argument is Normal")
	assert_eq(LayoutCompiler.route_from_path(gunner, Vector2.ZERO, EnemyDifficulty.Level.NORMAL).cues.size(), 0)
	var easy := LayoutCompiler.route_from_path(gunner, Vector2.ZERO, EnemyDifficulty.Level.EASY)
	assert_eq(easy.cues.size(), 1, "the Easy-only cue")
	assert_eq(easy.cues[0].action, &"aimed_burst")


func test_a_launch_paths_cues_are_masked_by_the_compiled_difficulty() -> void:
	var parts := _small()
	var launch := RouteLaunchPath.new()
	launch.name = "Drones"
	launch.curve = _curve([Vector2(0, 0), Vector2(0, 400)])
	(parts[3] as LayoutSpawn).add_child(launch)
	var cue := RouteCueMarker.new()
	cue.time = 0.5
	cue.action = &"wait"
	cue.difficulty_mask = EnemyDifficulty.bit(EnemyDifficulty.Level.HARD)
	launch.add_child(cue)
	for level in EnemyDifficulty.Level.values():
		var e: SpawnEntryResource = LayoutCompiler.compile(parts[0], [], level)[0].waves[0].entries[0]
		assert_eq(e.launch_routes[&"Drones"].cues.size(), 1 if level == EnemyDifficulty.Level.HARD else 0, "difficulty %d" % level)
