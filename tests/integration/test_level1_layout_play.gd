## Level 1 played from its drawn layout (Phase 15 t20b; epic plan docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.21.3, task plan
## docs/plans/cmxw5vw4w0043pk2xvedjlze6/3-plan.md). Intent tests.
##
## 1. `Level1Director._build_sections()` compiles `level_1_layout.tscn` and hands every caller resources no other call shares: the compiler
##    passes the layout's own formation sub-resource through, so the director duplicates it (a caller may write to what it gets).
## 2. Smoke: the real `level_1.tscn` (its `PlayerFighter` swapped for a hurtbox-less group-`player` stub) runs 3 s of deep_space at 16x;
##    route ships spawn and none is AI-driven.
## 3. The camera-pan clear rows, the empirical check of lint L8's pan box: cloud_descent (ENEMIES_CLEARED) replayed from its earliest spawn
##    still alive at the last wave trigger to the last trigger + its `enemies_cleared_timeout`, with the player stub parked at the top of the
##    corridor (camera pan y -380) and at the bottom (+380). The container (ships and their rounds, what `LevelDirector` waits on) empties
##    before the deadline, and every ship that leaves is freed by its own `RouteFollower`'s end rule (`_free_actor()`), never by a camera cull.
##    A death (an enemy rocket hurts other enemies) is counted and printed, not a failure.
##
## Real-physics rows run at 16x: time scale, tick rate and the per-frame step cap scaled together, so a physics step is 1/60 game s. Level time
## here is summed physics delta, never wall time.
extends GutTest

const DIRECTOR_SCRIPT: GDScript = preload("res://assault/scenes/levels/edelia/1/level_1_director.gd")
const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const LEVEL_SCENE := "res://assault/scenes/levels/edelia/1/level_1.tscn"
const LAYOUT := "res://assault/scenes/levels/edelia/1/level_1_layout.tscn"
const SPEEDUP := 16
const SMOKE_SECONDS := 3.0
## The camera's vertical pan limit (`ArenaCamera.V_LIMIT`) and the stub's distance past it, beyond the 30 px deadzone, so the target clamps.
const PARK_PAST := 60.0
## Game seconds the camera gets to reach the parked pan before the first spawn (lerp 12/s: e^-18 of the gap is left).
const SETTLE_SECONDS := 1.5

var _saved_scale := 1.0
var _saved_ticks := 60
var _saved_steps := 8
var _scaled := false


func after_each() -> void:
	if _scaled:
		_scaled = false
		Engine.time_scale = _saved_scale
		Engine.physics_ticks_per_second = _saved_ticks
		Engine.max_physics_steps_per_frame = _saved_steps


func _scale_clock() -> void:
	_saved_scale = Engine.time_scale
	_saved_ticks = Engine.physics_ticks_per_second
	_saved_steps = Engine.max_physics_steps_per_frame
	_scaled = true
	Engine.physics_ticks_per_second = _saved_ticks * SPEEDUP
	Engine.max_physics_steps_per_frame = _saved_steps * SPEEDUP
	Engine.time_scale = _saved_scale * SPEEDUP


# ── 1. Every section build is its own ────────────────────────────────────────────────────────────────────────────────

func _resources_of(sections: Array) -> Dictionary:
	var out := {"formations": [], "others": []}
	for s: LevelSection in sections:
		for w: WaveResource in s.waves:
			out["others"].append(w)
			for e: SpawnEntryResource in w.entries:
				out["others"].append(e)
				if e.route != null:
					out["others"].append(e.route)
				if e.formation != null:
					out["formations"].append(e.formation)
	return out


func test_two_section_builds_share_no_formation() -> void:
	var d: Node = DIRECTOR_SCRIPT.new()
	var a := _resources_of(d.call(&"_build_sections"))
	var b := _resources_of(d.call(&"_build_sections"))
	d.free()
	assert_gte((a["formations"] as Array).size(), 20, "level 1's formations are compared (non-vacuity)")
	var ids := {}
	for r: Resource in a["formations"] + a["others"]:
		ids[r.get_instance_id()] = true
	var shared := 0
	for r: Resource in b["formations"] + b["others"]:
		if ids.has(r.get_instance_id()):
			shared += 1
	assert_eq(shared, 0, "no formation, wave, entry or route object is in both builds")
	# The duplicate is a copy, not a different formation.
	var fa: Resource = a["formations"][0]
	var fb: Resource = b["formations"][0]
	assert_eq(fa.get_script(), fb.get_script(), "the same formation class")
	for p in fa.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			assert_eq(fa.get(p["name"]), fb.get(p["name"]), "the same %s" % p["name"])


# ── 2. Smoke: the real level, 3 s of deep_space at 16x ─────────────────────────────────────────────────────────────────

func test_three_seconds_of_deep_space_spawn_route_ships_and_none_is_ai_driven() -> void:
	_scale_clock()
	var level := (load(LEVEL_SCENE) as PackedScene).instantiate() as Node2D
	var fighter := level.get_node_or_null("PlayerFighter")
	assert_not_null(fighter, "precondition: level_1.tscn places PlayerFighter")
	var at := Vector2(604.0, 542.0)
	if fighter != null:
		at = (fighter as Node2D).position
		level.remove_child(fighter)
		fighter.free()
	var stub := CharacterBody2D.new()
	stub.name = "Player"
	stub.add_to_group(&"player")
	stub.position = at
	level.add_child(stub)
	add_child(level)
	var container := level.get_node("EnemyContainer")
	var spawned: Array[Node] = []
	container.child_entered_tree.connect(func(n: Node) -> void:
		if n is BaseEnemy:
			spawned.append(n))

	var t := 0.0
	while SMOKE_SECONDS - t > 1e-6:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	await get_tree().physics_frame  # a follower sets its ship up on its own first tick

	assert_not_null(level.get_node_or_null("LaserWallWave"), "the opening wall was spawned from the layout")
	var groups: Array[TurretGroup] = []
	for c in container.get_children():
		if c is TurretGroup:
			groups.append(c)
	var skipped := 0
	var checked := 0
	for c in container.get_children():
		var e := c as BaseEnemy
		if e == null:
			continue
		var member := false
		for g in groups:
			if g.members().has(e):
				member = true
		if member:
			skipped += 1  # OWN-allowlisted structure (lint L7): no route by design
			continue
		checked += 1
		assert_true(e.is_route_driven(), "%s is route-driven" % e.name)
		assert_true(e.is_ai_suspended(), "%s has its AI suspended" % e.name)
	gut.p("smoke: %d BaseEnemy spawned in %.2f s of deep_space; %d in the container checked, %d turret-group members skipped"
			% [spawned.size(), t, checked, skipped])
	assert_gte(spawned.size(), 5, "route ships spawned")
	assert_gte(checked, 3, "route ships alive at the check")

	var hud := get_tree().root.get_node_or_null("HUD")
	if hud != null:
		hud.queue_free()
	level.queue_free()
	await get_tree().physics_frame  # the director's `_wait_tick` emission and the level's frees finish before the test returns
	await get_tree().process_frame


# ── 3. The camera-pan clear rows ───────────────────────────────────────────────────────────────────────────────────────

## The replay of cloud_descent's end: `{ "from", "deadline", "waves": Array[WaveResource], "expected": copies, "dropped": spawns }`.
## S = the route copies whose lint lifetime (start + route and worst exit over the pan box + ordnance tail, `LayoutLint._copies()`) ends
## after the last wave trigger; `from` = the earliest start in S. Every spawn whose start (trigger + delay) lies in [from, deadline) is
## replayed at start - from as a wave of its own (its compiled entry, `spawn_delay` 0; slots, trains and mirrors keep their own offsets);
## a spawn starting before `from` is not replayable, and one whose later copies reach into the window is counted in `dropped`.
func _cloud_descent_tail() -> Dictionary:
	var layout := (load(LAYOUT) as PackedScene).instantiate() as AssaultLayout
	var section: LayoutSection = null
	for s in layout.sections():
		if s.resolved_name() == &"cloud_descent":
			section = s
	var out := {"from": INF, "deadline": 0.0, "waves": [] as Array[WaveResource], "expected": 0, "dropped": 0, "timeout": 0.0}
	if section == null:
		layout.free()
		return out
	var last := 0.0
	for w in section.waves():
		last = maxf(last, w.trigger_time)
	var deadline := last + section.enemies_cleared_timeout
	out["timeout"] = section.enemies_cleared_timeout
	var rows: Array = []  # [base, entry, copies]
	var from := INF
	for w in section.waves():
		for sp in w.spawns():
			var entry := LayoutCompiler.compile_spawn(layout, section, w, sp, [])
			if entry == null or entry.motion == SpawnEntryResource.LayoutMotion.OWN:
				continue
			var copies := LayoutLint._copies(w, layout.get_path_to(sp), entry, LayoutLint.root_classes(entry.ship_scene))
			var base := w.trigger_time + entry.spawn_delay
			rows.append([base, entry, copies])
			for c: Dictionary in copies:
				if float(c["start"]) + float(c["life"]) + float(c["tail"]) > last + 1e-6:
					from = minf(from, float(c["start"]))
	layout.free()
	var kept: Array = []
	var dropped := 0
	for r: Array in rows:
		var base: float = r[0]
		if base >= from - 1e-9 and base < deadline:
			kept.append(r)
		elif base < from:
			for c: Dictionary in r[2]:
				if float(c["start"]) >= from - 1e-9:
					dropped += 1
					break
	kept.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var waves: Array[WaveResource] = []
	var expected := 0
	for r: Array in kept:
		var entry: SpawnEntryResource = r[1]
		entry.spawn_delay = 0.0
		if entry.formation != null:
			entry.formation = entry.formation.duplicate()
		var wave := WaveResource.new()
		wave.trigger_time = float(r[0]) - from
		wave.entries = [entry] as Array[SpawnEntryResource]
		waves.append(wave)
		expected += (r[2] as Array).size()
	out["from"] = from
	out["deadline"] = deadline
	out["waves"] = waves
	out["expected"] = expected
	out["dropped"] = dropped
	return out


## Replays the tail with the stub parked so the camera pans to `pan_sign` x V_LIMIT; returns the run's figures.
func _replay_parked(pan_sign: float) -> Dictionary:
	var tail := _cloud_descent_tail()
	var waves: Array[WaveResource] = tail["waves"]
	var limit: float = float(tail["deadline"]) - float(tail["from"])
	_scale_clock()
	var h: RefCounted = HARNESS.assault()
	add_child(h.root)
	var cam := h.root.get_node("ArenaCamera") as ArenaCamera
	cam.make_current()
	h.player.global_position = Vector2(640.0, 360.0 + pan_sign * (ArenaCamera.V_LIMIT + 30.0 + PARK_PAST))
	var settle := 0.0
	while SETTLE_SECONDS - settle > 1e-6:
		await get_tree().physics_frame
		settle += get_physics_process_delta_time()
	var pan_y := cam.follow_offset().y

	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var wm := WaveManager.new()
	wm.enemy_container = container
	h.root.add_child(wm)
	var stats := {"spawned": 0, "end_rule": 0, "died": 0, "other": [] as Array[String], "measuring": true}
	var on_exit := func(e: BaseEnemy) -> void:
		if not bool(stats["measuring"]):
			return
		if e.was_killed or (e.health != null and e.health.current_health <= 0):
			stats["died"] = int(stats["died"]) + 1
			return
		var f := e.get_node_or_null("RouteFollower") as RouteFollower
		if f != null and bool(f.get("_finished")) and not f.is_physics_processing():
			stats["end_rule"] = int(stats["end_rule"]) + 1
		else:
			(stats["other"] as Array[String]).append("%s at (%.0f, %.0f)" % [e.name, e.global_position.x, e.global_position.y])
	container.child_entered_tree.connect(func(n: Node) -> void:
		var e := n as BaseEnemy
		if e == null:
			return
		stats["spawned"] = int(stats["spawned"]) + 1
		e.tree_exiting.connect(on_exit.bind(e), CONNECT_ONE_SHOT))

	wm.load_section(waves)
	var t := 0.0
	var empty_at := -1.0
	while t < limit + 2.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if int(stats["spawned"]) >= int(tail["expected"]) and wm.pending_count() == 0 and container.get_child_count() == 0:
			empty_at = t
			break
	stats["measuring"] = false
	var out := {"empty_at": empty_at, "limit": limit, "pan_y": pan_y, "expected": int(tail["expected"]),
			"spawned": int(stats["spawned"]), "end_rule": int(stats["end_rule"]), "died": int(stats["died"]),
			"other": stats["other"], "dropped": int(tail["dropped"]), "from": float(tail["from"]), "waves": waves.size()}
	gut.p("cloud_descent tail, pan y %.1f: from %.2f s, %d spawns -> %d ships (dropped %d); empty at %.2f of %.2f s; %d by the end rule, %d died, %d otherwise"
			% [pan_y, out["from"], out["waves"], out["spawned"], out["dropped"], empty_at, limit, out["end_rule"], out["died"],
			(out["other"] as Array).size()])
	h.root.queue_free()
	await get_tree().physics_frame
	await get_tree().process_frame
	return out


func _assert_clears(r: Dictionary, parked: String) -> void:
	assert_almost_eq(float(r["from"]), 62.0, 1e-6, "%s: the earliest spawn still alive at the last trigger (lint)" % parked)
	assert_gte(int(r["waves"]), 10, "%s: the window's spawns are replayed" % parked)
	assert_eq(int(r["dropped"]), 0, "%s: no formation reaches into the window from before it" % parked)
	assert_eq(int(r["spawned"]), int(r["expected"]), "%s: every copy of the replayed spawns appeared" % parked)
	assert_gte(float(r["empty_at"]), 0.0, "%s: the container emptied" % parked)
	assert_lt(float(r["empty_at"]), float(r["limit"]), "%s: empty before the last trigger + the timeout" % parked)
	assert_eq(r["other"], [] as Array[String], "%s: every ship that left was freed by its own follower's end rule (no camera cull)" % parked)
	assert_eq(int(r["end_rule"]) + int(r["died"]), int(r["spawned"]), "%s: each departure is classified" % parked)
	assert_gt(int(r["end_rule"]), int(r["died"]), "%s: most ships leave by the end rule" % parked)


func test_cloud_descent_clears_before_its_timeout_with_the_camera_parked_high() -> void:
	var r: Dictionary = await _replay_parked(-1.0)
	assert_almost_eq(float(r["pan_y"]), -ArenaCamera.V_LIMIT, 0.5, "precondition: the camera pans to the top of the corridor")
	_assert_clears(r, "parked high")


func test_cloud_descent_clears_before_its_timeout_with_the_camera_parked_low() -> void:
	var r: Dictionary = await _replay_parked(1.0)
	assert_almost_eq(float(r["pan_y"]), ArenaCamera.V_LIMIT, 0.5, "precondition: the camera pans to the bottom of the corridor")
	_assert_clears(r, "parked low")


# ── 4. Every Bomber drop is announced (Phase 17 t5, epic plan cmug256vl006dm52w4lr1k3yt §2.5) ────────────────────────────

const BOMBER_SCENE_PATH := "res://assault/scenes/enemies/bomber/bomber.tscn"
const BOMBER_TEMPLATE_PATH := "res://assault/layout/templates/bomber_cross_top.tres"
const BOMBER_DROPS: Array[StringName] = [&"mines", &"gravity_bomb", &"pursuit_bomb"]
## The `bay` cue's lead on the drop it announces (s).
const BAY_LEAD_MIN := 0.3
const BAY_LEAD_MAX := 0.6


## One message per drop cue of `route` with no `bay` cue 0.3-0.6 s before it that keeps the doors open up to the drop.
func _unannounced_drops(route: EnemyRoute, where: String) -> Array[String]:
	var out: Array[String] = []
	var timeline := RouteTimeline.new(route)
	for cue: RouteCue in route.cues:
		if not BOMBER_DROPS.has(cue.action):
			continue
		var drop := timeline.cue_time(cue)
		var announced := false
		for other: RouteCue in route.cues:
			if other.action != &"bay":
				continue
			var at := timeline.cue_time(other)
			var lead := drop - at
			if lead >= BAY_LEAD_MIN - 1e-6 and lead <= BAY_LEAD_MAX + 1e-6 and float(other.params.get("seconds", 0.5)) >= lead - 1e-6:
				announced = true
		if not announced:
			out.append("%s: '%s' at %.2f s has no bay cue %.1f-%.1f s before it" % [where, cue.action, drop, BAY_LEAD_MIN, BAY_LEAD_MAX])
	return out


func test_every_bomber_drop_of_level_1_has_a_bay_cue_ahead_of_it() -> void:
	var layout := (load(LAYOUT) as PackedScene).instantiate() as AssaultLayout
	var bad: Array[String] = []
	var drops := 0
	for difficulty: int in EnemyDifficulty.Level.values():
		for section: LevelSection in LayoutCompiler.compile(layout, [], difficulty):
			for wave: WaveResource in section.waves:
				for entry: SpawnEntryResource in wave.entries:
					if entry.ship_scene == null or entry.ship_scene.resource_path != BOMBER_SCENE_PATH:
						continue
					for cue: RouteCue in entry.route.cues:
						if BOMBER_DROPS.has(cue.action):
							drops += 1
					bad.append_array(_unannounced_drops(entry.route, "difficulty %d, %.1f s" % [difficulty, wave.trigger_time]))
	layout.free()
	assert_gte(drops, 4 * EnemyDifficulty.Level.size(), "level 1's two bombers and their drops were found (non-vacuity)")
	assert_eq(bad, [] as Array[String])
	assert_eq(_unannounced_drops(load(BOMBER_TEMPLATE_PATH) as EnemyRoute, "template"), [] as Array[String])


func test_the_bay_cue_sweep_catches_a_silent_and_a_late_drop() -> void:
	var route := (load(BOMBER_TEMPLATE_PATH) as EnemyRoute).duplicate(true) as EnemyRoute
	var drop := RouteCue.new()
	drop.time = 3.0
	drop.action = &"gravity_bomb"
	var late := RouteCue.new()
	late.time = 2.9
	late.action = &"bay"
	route.cues.assign([drop])
	assert_eq(_unannounced_drops(route, "synthetic").size(), 1, "no bay cue at all")
	route.cues.assign([late, drop])
	assert_eq(_unannounced_drops(route, "synthetic").size(), 1, "a bay cue 0.1 s ahead is too late")
