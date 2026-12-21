## INTENT tests for Phase 15 t6 (docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.7): `WaveManager` spawns route entries
## (a `RouteFollower`, mirrored and train copies, formation translation in pixels, per-copy seeds), `spawn_now()`, the
## `live_spawn()` name registry, the pending list of delayed copies, and the `WaveBuilder` route / cue / named / mirrored / train
## helpers. An OWN entry spawns exactly as before (differential rows).
##
## Hand-ticked at dt = 1/64 (the WaveManager's own physics is off) except the ENEMIES_CLEARED row, which runs the real clock at
## 16x (tests/README.md, Gate time rule 1). A plain `Camera2D` at (640, 360) puts view pixel (0, 0) at world (0, 0).
extends GutTest

const FIXTURE_PATH := "res://tests/helpers/fixture_enemy.tscn"
const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const DT := 1.0 / 64.0
const TICK := 1.0 / 60.0
const SPEEDUP := 16

var _b := WaveBuilder.new()
var _container: Node2D
var _cam: Camera2D
var _wm: WaveManager
var _saved_scale: float = 1.0
var _saved_ticks: int = 60
var _saved_steps: int = 8
var _scaled: bool = false


func before_each() -> void:
	_container = Node2D.new()
	add_child_autofree(_container)
	_cam = Camera2D.new()
	add_child_autofree(_cam)
	_cam.global_position = Vector2(640.0, 360.0)
	_cam.make_current()
	_wm = WaveManager.new()
	_wm.enemy_container = _container
	add_child_autofree(_wm)
	_wm.set_physics_process(false)


func after_each() -> void:
	for c in get_children():
		if c is CPUParticles2D:  # the death bursts of what a row killed
			c.free()
	if _scaled:
		_scaled = false
		Engine.time_scale = _saved_scale
		Engine.physics_ticks_per_second = _saved_ticks
		Engine.max_physics_steps_per_frame = _saved_steps


# ── fixtures ────────────────────────────────────────────────────────────────────────────────────────────────────────

func _route(points: Array, speed: float = 10.0) -> EnemyRoute:
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	for p: Vector2 in points:
		c.add_point(p)
	r.curve = c
	r.speed = speed
	return r


## A long slow route, so a hand-ticked row never meets its end.
func _long_route() -> EnemyRoute:
	return _route([Vector2(200.0, 100.0), Vector2(300.0, 5000.0)])


func _cfg(route: EnemyRoute = null) -> WaveBuilder.SpawnConfig:
	var c := WaveBuilder.SpawnConfig.new(FIXTURE_PATH)
	if route != null:
		c.route(route)
	return c


## Loads `entries` as one wave at 0.0 (section 0) on the hand-ticked manager.
func _load(entries: Array) -> WaveResource:
	var w := _b.wave(0.0, entries)
	var waves: Array[WaveResource] = [w]
	_wm.load_section(waves)
	return w


## Hand-ticks `n` times; returns the tick (1-based from `first`) of every spawn, in order.
func _ticks(n: int, first: int = 1) -> Array:
	var out: Array = []
	for k in range(first, first + n):
		var before := _container.get_child_count()
		_wm.advance(DT)
		for _i in _container.get_child_count() - before:
			out.append(k)
	return out


func _follower_of(ship: Node) -> RouteFollower:
	return ship.get_node_or_null("RouteFollower") as RouteFollower


func _names() -> Array:
	var out: Array = []
	for s in _container.get_children():
		out.append(s.get_meta(&"spawn_name", &""))
	return out


# ── 1. A route entry ────────────────────────────────────────────────────────────────────────────────────────────────

func test_a_route_entry_spawns_at_the_anchored_point_zero_with_a_follower() -> void:
	_cam.offset = Vector2(100.0, 50.0)  # panned: VIEW_AT_SPAWN follows it
	_load([_cfg(_long_route()).at(999.0, 999.0).named(&"a")])
	_ticks(2)
	assert_eq(_container.get_child_count(), 1)
	var ship := _container.get_child(0)
	var want := Vector2(100.0, 50.0) + Vector2(640.0, 360.0) - Vector2(640.0, 360.0) + Vector2(200.0, 100.0)
	assert_eq(ship.global_position, want, "origin (the pan) + point 0; base_offset ignored")
	var f := _follower_of(ship)
	assert_not_null(f, "a RouteFollower child")
	assert_eq(f.origin(), Vector2(100.0, 50.0), "the route is fixed at the spawn tick's view")
	assert_true(f.actor.is_route_driven(), "set up on the spawn tick: the follower awaited the ship's ready")
	assert_null(ship.get_node_or_null("EnemyPathMover"), "never a path mover")
	_cam.offset = Vector2(-300.0, 0.0)
	assert_eq(f.origin(), Vector2(100.0, 50.0), "a later pan does not move it")


func test_a_world_anchored_route_entry_ignores_the_pan() -> void:
	_cam.offset = Vector2(100.0, 50.0)
	var c := _cfg()
	c.route(_long_route(), AssaultFrame.RouteSpawnAnchor.WORLD)
	_load([c])
	_ticks(2)
	assert_eq(_container.get_child(0).global_position, Vector2(200.0, 100.0), "WORLD: view pixels are world pixels")


# ── 2. Mirror and train ─────────────────────────────────────────────────────────────────────────────────────────────

func test_mirror_spawns_a_named_mirrored_copy_on_the_same_tick() -> void:
	_load([_cfg(_long_route()).named(&"a").mirrored()])
	assert_eq(_ticks(2), [1, 1], "both copies on the trigger tick (nothing pending)")
	assert_eq(_wm.pending_count(), 0)
	assert_eq(_names(), [&"a", &"a_m"])
	var original := _container.get_child(0)
	var twin := _container.get_child(1)
	assert_eq(original.global_position, Vector2(200.0, 100.0))
	assert_eq(twin.global_position, Vector2(1080.0, 100.0), "x' = 1280 - x")
	var tr := _follower_of(twin).route
	assert_eq(tr.curve.get_point_position(1), Vector2(980.0, 5000.0), "the whole route is mirrored")
	assert_ne(tr, _follower_of(original).route, "its own route resource")
	assert_eq(_follower_of(original).route.curve.get_point_position(0), Vector2(200.0, 100.0), "the original is untouched")


func test_a_train_spawns_its_members_spacing_apart_on_the_pending_list() -> void:
	_load([_cfg(_long_route()).named(&"t").train(3, 0.5)])
	var spawned := _ticks(1)
	assert_eq(spawned, [1], "the first member on the trigger tick")
	assert_eq(_wm.pending_count(), 2, "the other two are pending")
	spawned.append_array(_ticks(80, 2))
	assert_eq(spawned, [1, 32, 64], "0.5 s = tick 32 and 1.0 s = tick 64 at 1/64")
	assert_eq(_wm.pending_count(), 0)
	assert_eq(_names(), [&"t", &"t_t1", &"t_t2"])
	for ship in _container.get_children():
		assert_eq(ship.global_position, Vector2(200.0, 100.0), "the same route, the same start")
		assert_not_null(_follower_of(ship))


func test_a_train_with_a_mirror_spawns_a_pair_per_member() -> void:
	_load([_cfg(_long_route()).named(&"t").train(2, 0.25).mirrored()])
	var spawned := _ticks(40)
	assert_eq(spawned, [1, 1, 16, 16], "member, mirror, then member 1 and its mirror 0.25 s later")
	assert_eq(_names(), [&"t", &"t_m", &"t_t1", &"t_t1_m"])
	assert_eq(_container.get_child(3).global_position.x, 1080.0)


# ── 3. Formations ───────────────────────────────────────────────────────────────────────────────────────────────────

func test_a_formation_on_a_route_entry_translates_each_slot_route_by_twice_its_offset_and_delays_it() -> void:
	var formation := _b.diagonal_formation(3, 20.0, 10.0, 0.5)
	var slots: Array = formation.compute_slots()
	assert_eq(slots.size(), 3)
	_load([_cfg(_long_route()).formation(formation)])
	var spawned := _ticks(80)
	assert_eq(spawned, [1, 32, 64], "the slot delays 0 / 0.5 / 1.0 s")
	assert_eq(_container.get_child_count(), 3)
	for i in 3:
		var slot: FormationResource.FormationSlot = slots[i]
		var ship := _container.get_child(i)
		var want := Vector2(200.0, 100.0) + slot.offset * ArenaCamera.WORLD_SCALE
		assert_eq(ship.global_position, want, "slot %d lands at point 0 + offset x 2" % i)
		assert_eq(_follower_of(ship).route.curve.get_point_position(1), Vector2(300.0, 5000.0) + slot.offset * ArenaCamera.WORLD_SCALE,
				"the whole route moved, not just its start")
	assert_ne(slots[2].offset, Vector2.ZERO, "precondition: the slots really differ")


# ── 4. Names ────────────────────────────────────────────────────────────────────────────────────────────────────────

func test_live_spawn_finds_a_live_partner_and_forgets_a_dead_one() -> void:
	_load([_cfg(_long_route()).named(&"lead")])
	_ticks(2)
	var ship := _container.get_child(0)
	assert_eq(_wm.live_spawn(&"lead"), ship)
	assert_null(_wm.live_spawn(&"nobody"), "an unknown name")
	ship.queue_free()
	assert_null(_wm.live_spawn(&"lead"), "dying already counts as gone")
	await get_tree().process_frame
	assert_null(_wm.live_spawn(&"lead"), "and freed")


func test_the_name_registry_is_per_section() -> void:
	_load([_cfg(_long_route()).named(&"lead")])
	_ticks(2)
	assert_not_null(_wm.live_spawn(&"lead"))
	var none: Array[WaveResource] = []
	_wm.load_section(none)
	assert_null(_wm.live_spawn(&"lead"), "load_section() starts a new registry")


# ── 5. Seeds ────────────────────────────────────────────────────────────────────────────────────────────────────────

func test_every_copy_is_its_own_seed_slot() -> void:
	_load([_cfg(_long_route()).named(&"t").train(2, 0.25).mirrored()])
	_ticks(40)
	assert_eq(_container.get_child_count(), 4)
	var seen := {}
	for i in 4:
		var brain := _container.get_child(i).get_node("Brain") as EnemyBrain
		assert_eq(brain.rng_seed, WaveManager.spawn_seed(_wm.level_seed, 0, 0, 0, i), "copy %d: hash([level, section, wave, entry, slot])" % i)
		assert_ne(brain.rng_seed, 0)
		seen[brain.rng_seed] = true
	assert_eq(seen.size(), 4, "no two copies share a seed")


func test_an_entry_seed_is_forwarded_per_copy() -> void:
	var w := _b.wave(0.0, [_cfg(_long_route()).mirrored()])
	w.entries[0].rng_seed = 777
	var waves: Array[WaveResource] = [w]
	_wm.load_section(waves)
	_ticks(2)
	assert_eq(_container.get_child_count(), 2)
	for i in 2:
		assert_eq((_container.get_child(i).get_node("Brain") as EnemyBrain).rng_seed, WaveManager.member_seed(777, i))


# ── 6. Launch routes ────────────────────────────────────────────────────────────────────────────────────────────────

func test_launch_routes_reach_the_follower_and_a_mirror_gets_them_mirrored() -> void:
	var w := _b.wave(0.0, [_cfg(_long_route()).mirrored()])
	var launch := _route([Vector2.ZERO, Vector2(120.0, 80.0)])
	w.entries[0].launch_routes = {&"drone": launch}
	var waves: Array[WaveResource] = [w]
	_wm.load_section(waves)
	_ticks(2)
	var a := _follower_of(_container.get_child(0))
	var m := _follower_of(_container.get_child(1))
	assert_eq(a.launch_routes[&"drone"].curve.get_point_position(1), Vector2(120.0, 80.0))
	assert_eq(m.launch_routes[&"drone"].curve.get_point_position(1), Vector2(-120.0, 80.0), "mirrored about the launch point")
	assert_eq(launch.curve.get_point_position(1), Vector2(120.0, 80.0), "the authored route is untouched")


# ── 7. OWN entries spawn as before ──────────────────────────────────────────────────────────────────────────────────

func test_an_entry_with_no_route_spawns_exactly_as_today() -> void:
	_cam.offset = Vector2(100.0, 50.0)
	_load([_cfg().at(30.0, -20.0)])
	_ticks(2)
	var ship := _container.get_child(0)
	assert_eq(ship.global_position, WaveManager.spawn_position(get_tree(), Vector2(30.0, -20.0)), "camera + pan + offset x 2")
	assert_eq(ship.global_position, Vector2(640.0 + 100.0 + 60.0, 360.0 + 50.0 - 40.0))
	assert_null(_follower_of(ship), "no follower")


func test_an_own_entry_keeps_its_route_unused() -> void:
	_cam.offset = Vector2(100.0, 50.0)
	var w := _b.wave(0.0, [_cfg(_long_route()).at(30.0, -20.0)])
	w.entries[0].motion = SpawnEntryResource.LayoutMotion.OWN
	var waves: Array[WaveResource] = [w]
	_wm.load_section(waves)
	_ticks(2)
	var ship := _container.get_child(0)
	assert_eq(ship.global_position, WaveManager.spawn_position(get_tree(), Vector2(30.0, -20.0)), "placed at base_offset")
	assert_null(_follower_of(ship), "OWN: no follower")
	assert_false(ship.is_route_driven())


func test_builder_defaults_leave_an_entry_untouched() -> void:
	var e := _b._config_to_entry(_cfg().at(1.0, 2.0))
	assert_null(e.route)
	assert_false(e.is_route_entry())
	assert_eq(e.train_count, 1)
	assert_false(e.mirror)
	assert_eq(e.spawn_name, &"")


# ── 8. spawn_now() ──────────────────────────────────────────────────────────────────────────────────────────────────

func test_spawn_now_spawns_one_entry_at_once_and_announces_it() -> void:
	watch_signals(_wm)
	var scene := load(FIXTURE_PATH) as PackedScene
	var plain := _wm.spawn_now({"ship": {"scene": scene}, "offset": Vector2(10.0, 20.0)})
	assert_not_null(plain)
	assert_eq(plain.global_position, WaveManager.spawn_position(get_tree(), Vector2(10.0, 20.0)))
	assert_null(_follower_of(plain))
	var routed := _wm.spawn_now({"ship": {"scene": scene}, "route": _long_route(), "spawn_name": &"x"}, 3)
	assert_not_null(routed)
	assert_eq(routed.global_position, Vector2(200.0, 100.0))
	assert_not_null(_follower_of(routed))
	assert_eq(_wm.live_spawn(&"x"), routed)
	assert_signal_emit_count(_wm, "enemy_spawned", 2)
	assert_signal_emitted_with_parameters(_wm, "enemy_spawned", [routed, 3], 1)
	var s1 := (plain.get_node("Brain") as EnemyBrain).rng_seed
	var s2 := (routed.get_node("Brain") as EnemyBrain).rng_seed
	assert_true(s1 != 0 and s2 != 0 and s1 != s2, "derived and distinct per call")


func test_spawn_now_without_a_camera_returns_null() -> void:
	_cam.queue_free()
	await get_tree().process_frame
	_cam = null
	var got := _wm.spawn_now({"ship": {"scene": load(FIXTURE_PATH)}})
	assert_null(got)


# ── 9. Builder ──────────────────────────────────────────────────────────────────────────────────────────────────────

func test_builder_route_cue_named_mirrored_train_fill_the_entry_without_touching_the_shared_route() -> void:
	var r := _long_route()
	var e := _b._config_to_entry(_cfg().route(r, AssaultFrame.RouteSpawnAnchor.WORLD_X_VIEW_Y).cue(&"burst", 1.5, {"n": 3})
			.cue_at_stop(&"burst", 0, 0.25).named(&"n").mirrored().train(3, 0.5))
	assert_true(e.is_route_entry())
	assert_eq(e.anchor, AssaultFrame.RouteSpawnAnchor.WORLD_X_VIEW_Y)
	assert_eq(e.spawn_name, &"n")
	assert_true(e.mirror)
	assert_eq(e.train_count, 3)
	assert_eq(e.train_spacing, 0.5)
	assert_eq(e.route.cues.size(), 2)
	assert_eq(e.route.cues[0].time, 1.5)
	assert_eq(e.route.cues[0].params, {"n": 3})
	assert_eq(e.route.cues[1].stop, 0)
	assert_eq(e.route.cues[1].offset, 0.25)
	assert_eq(r.cues.size(), 0, "the shared route is not written")
	assert_ne(e.route, r)


# ── 10. Scoring ─────────────────────────────────────────────────────────────────────────────────────────────────────

func _tracker() -> ScoreTracker:
	var t := ScoreTracker.new()
	t.wave_manager = _wm
	add_child_autofree(t)
	t.start_tracking()
	t.set_process(false)  # the frame-based combo decay and survival ticks off
	return t


func _kill(ship: Node) -> void:
	(ship as BaseEnemy).health.decrease((ship as BaseEnemy).health.max_health)


func _scored(route: EnemyRoute) -> WaveBuilder.SpawnConfig:
	return _cfg(route).prop("score_value", 100)


func test_a_killed_route_ship_pays_its_score_and_counts_as_a_kill() -> void:
	var t := _tracker()
	_load([_scored(_long_route())])
	_ticks(2)
	_kill(_container.get_child(0))
	assert_eq(t.get_total_score() - t.get_breakdown()["wave_clear"], 100, "its score_value at combo 1.0")
	assert_eq(t.get_breakdown()["kills"], 100)


func test_a_route_ship_freed_unkilled_is_an_escape() -> void:
	var t := _tracker()
	t.set("_combo", 4.0)
	_load([_scored(_long_route())])
	_ticks(2)
	var ship := _container.get_child(0)
	ship.queue_free()
	await get_tree().process_frame
	assert_almost_eq(float(t.get("_combo")), 3.0, 0.001, "4.0 x 0.75, as for a rail")
	assert_eq(t.get_total_score(), 0)


func test_the_end_rule_frees_a_route_ship_off_view_and_that_is_an_escape() -> void:
	var h: RefCounted = HARNESS.assault()
	add_child_autofree(h.root)
	var wm := WaveManager.new()
	var container := Node2D.new()
	h.root.add_child(container)
	wm.enemy_container = container
	h.root.add_child(wm)
	wm.set_physics_process(false)
	var t := ScoreTracker.new()
	t.wave_manager = wm
	add_child_autofree(t)
	t.start_tracking()
	t.set_process(false)
	t.set("_combo", 4.0)
	var off := _route([Vector2(-600.0, -600.0)])  # one point, far outside the view: done on its first tick
	var w := _b.wave(0.0, [_scored(off)])
	var waves: Array[WaveResource] = [w]
	wm.load_section(waves)
	wm.advance(DT)
	assert_eq(container.get_child_count(), 1)
	await wait_physics_frames(3)
	assert_eq(container.get_child_count(), 0, "the follower's end rule freed it")
	assert_almost_eq(float(t.get("_combo")), 3.0, 0.001, "an unkilled end is an escape")


func test_a_ship_that_does_not_count_as_an_escape_costs_no_combo() -> void:
	var t := _tracker()
	t.set("_combo", 4.0)
	_load([_scored(_long_route()).prop("counts_as_escape", false)])
	_ticks(2)
	_container.get_child(0).queue_free()
	await get_tree().process_frame
	assert_almost_eq(float(t.get("_combo")), 4.0, 0.001, "the bonus drone's rule holds on a route")


func test_a_mirrored_pair_is_two_ships_in_the_wave_tally_and_the_clear_bonus_pays_once() -> void:
	var t := _tracker()
	_load([_scored(_long_route()).mirrored()])
	_ticks(2)
	assert_eq(_container.get_child_count(), 2)
	_kill(_container.get_child(0))
	assert_eq(t.get_breakdown()["wave_clear"], 0, "one of two alive: no bonus")
	_kill(_container.get_child(1))
	var cfg: ScoreConfig = t.score_config
	var want := int(200.0 * (cfg.wave_clear_base_multiplier + cfg.wave_clear_per_enemy_bonus * 2.0))
	assert_gt(want, 0, "precondition: the bonus is worth something")
	assert_eq(t.get_breakdown()["wave_clear"], want, "once, for two ships")
	assert_eq(t.get_breakdown()["kills"], 100 + int(100 * (1.0 + cfg.combo_step)), "two separate kills, the second at the stepped combo")


func test_a_train_of_three_is_three_ships_in_the_tally() -> void:
	var t := _tracker()
	_load([_scored(_long_route()).train(3, 0.25)])
	_ticks(40)  # 0.25 s spacing: members at ticks 1, 16, 32
	assert_eq(_container.get_child_count(), 3)
	_kill(_container.get_child(0))
	_kill(_container.get_child(1))
	assert_eq(t.get_breakdown()["wave_clear"], 0, "killing all but one does not pay")
	_kill(_container.get_child(2))
	var cfg: ScoreConfig = t.score_config
	var want := int(300.0 * (cfg.wave_clear_base_multiplier + cfg.wave_clear_per_enemy_bonus * 3.0))
	assert_eq(t.get_breakdown()["wave_clear"], want, "one bonus for three")


# ── 11. Pending copies hold an ENEMIES_CLEARED section ──────────────────────────────────────────────────────────────

func test_a_train_in_an_enemies_cleared_section_holds_it_until_the_third_member_spawned() -> void:
	_saved_scale = Engine.time_scale
	_saved_ticks = Engine.physics_ticks_per_second
	_saved_steps = Engine.max_physics_steps_per_frame
	_scaled = true
	Engine.physics_ticks_per_second = _saved_ticks * SPEEDUP
	Engine.max_physics_steps_per_frame = _saved_steps * SPEEDUP
	Engine.time_scale = _saved_scale * SPEEDUP

	var blank := Node2D.new()
	var packed := PackedScene.new()
	packed.pack(blank)
	blank.free()
	var e := SpawnEntryResource.new()
	e.ship_scene = packed
	e.route = _long_route()
	e.train_count = 3
	e.train_spacing = 1.0
	var w := WaveResource.new()
	w.trigger_time = 0.0
	w.entries.append(e)
	var gated := LevelSection.new()
	gated.end_condition = LevelSection.EndCondition.ENEMIES_CLEARED
	gated.enemies_cleared_timeout = 30.0
	gated.waves = [w] as Array[WaveResource]
	var after := LevelSection.new()
	after.end_condition = LevelSection.EndCondition.DURATION
	after.duration = 999.0
	var director := LevelDirector.new()
	director.wave_manager = _wm
	add_child_autofree(director)
	director.add_section(gated)
	director.add_section(after)
	var started: Array = []
	director.section_started.connect(func(i: int, _n: StringName) -> void: started.append(i))
	_wm.set_physics_process(true)
	director.start()

	## Every member is freed the frame it appears, so the container is empty whenever it is polled.
	var spawned := 0
	var pending_after: Array = []
	var started_when: Array = []
	for _i in 600:
		await get_tree().physics_frame
		if _container.get_child_count() > 0:
			spawned += _container.get_child_count()
			started_when.append(started.size())
			for c in _container.get_children():
				c.free()
			pending_after.append(_wm.pending_count())
			if spawned >= 3:
				break
	assert_eq(spawned, 3, "all three members spawned")
	assert_eq(pending_after, [2, 1, 0], "a train of 3 counts down pending_count()")
	assert_eq(started_when, [1, 1, 1], "the section had not ended when any member, the third included, spawned")
	for _i in 120:
		if started.size() >= 2:
			break
		await get_tree().physics_frame
	assert_eq(started.size(), 2, "control: it ends once the train is spent and the container is empty")
