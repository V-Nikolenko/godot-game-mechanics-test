## The deterministic level clock (Phase 15 t5, epic plan docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.6; task plan
## docs/plans/cmxw5vw3h002bpk2xtgdc2ddr/3-plan.md). INTENT tests.
##
## Level time advances only on physics ticks: `WaveManager.advance()` from `_physics_process` with delayed spawns as a pending
## list, `LevelDirector` durations and waits on `physics_frame` / physics delta (the ENEMIES_CLEARED wait also waits for
## `pending_count() == 0`), `Level1Director`'s schedule on physics and skipped while paused, `LaserRay.physics_clock` counting
## every phase, level lasers hitting only the player, `WaveManager.level_seed` stamping and `TurretGroup` forwarding, and the
## shake-free `WaveManager.spawn_position()`.
##
## Hand-ticked rows use `DT = 1/64` (exact in binary). Real-physics rows scale `Engine.time_scale`, the tick rate and the step
## cap together (tests/README.md, Gate time rule 1), so a tick stays 1/60 game s; the originals are restored in `after_each`.
## A real-physics row counts ticks with its own `physics_frame` handler; the tree emits `physics_frame` before any node's
## `_physics_process`, so a handler sees, on tick k, what the nodes did on tick k - 1.
extends GutTest

const DIRECTOR_SCRIPT := preload("res://assault/scenes/levels/edelia/1/level_1_director.gd")
const LASER_SCENE: PackedScene = preload("res://assault/scenes/hazards/laser_ray/laser_ray.tscn")
const WALL_SCENE: PackedScene = preload("res://assault/scenes/hazards/laser_ray/laser_wall.tscn")
const ASTEROID_SCENE: PackedScene = preload("res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn")
const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")

const DT := 1.0 / 64.0
const TICK := 1.0 / 60.0

var _saved_scale: float = 1.0
var _saved_ticks: int = 60
var _saved_steps: int = 8
var _scaled: bool = false
## Ticks seen by `_on_tick()` since the last `_count_ticks()`.
var _ticks: int = 0
var _counting: bool = false


func after_each() -> void:
	CameraShake._trauma = 0.0
	for c in get_children():
		if c is CPUParticles2D:  # the death bursts of what the control ray killed (row 11)
			c.free()
	if _counting:
		get_tree().physics_frame.disconnect(_on_tick)
		_counting = false
	if get_tree().paused:
		get_tree().paused = false
	if _scaled:
		_scaled = false
		Engine.time_scale = _saved_scale
		Engine.physics_ticks_per_second = _saved_ticks
		Engine.max_physics_steps_per_frame = _saved_steps


func _scale_clock(speedup: int) -> void:
	if _scaled:
		Engine.time_scale = _saved_scale
		Engine.physics_ticks_per_second = _saved_ticks
		Engine.max_physics_steps_per_frame = _saved_steps
	else:
		_saved_scale = Engine.time_scale
		_saved_ticks = Engine.physics_ticks_per_second
		_saved_steps = Engine.max_physics_steps_per_frame
	_scaled = true
	Engine.physics_ticks_per_second = _saved_ticks * speedup
	Engine.max_physics_steps_per_frame = _saved_steps * speedup
	Engine.time_scale = _saved_scale * speedup


func _count_ticks() -> void:
	_ticks = 0
	if not _counting:
		get_tree().physics_frame.connect(_on_tick)
		_counting = true


func _on_tick() -> void:
	_ticks += 1


## Awaits real physics ticks until `done` is true or `limit` ticks have passed.
func _run_until(done: Callable, limit: int) -> void:
	var start := _ticks
	while not done.call() and _ticks - start < limit:
		await get_tree().physics_frame


# ── fixtures ────────────────────────────────────────────────────────────────────────────────────────────────────────

## A bare `PackedScene` wrapping an empty `Node2D`.
func _blank_ship_scene() -> PackedScene:
	var root := Node2D.new()
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	return packed


## A ship scene whose root has an `rng_seed` property, and a `Brain` child with one too.
func _seeded_ship_scene() -> PackedScene:
	var with_seed := GDScript.new()
	with_seed.source_code = "extends Node2D\nvar rng_seed: int = 0\n"
	with_seed.reload()
	var brain_script := GDScript.new()
	brain_script.source_code = "extends Node\nvar rng_seed: int = 0\n"
	brain_script.reload()
	var root := Node2D.new()
	root.set_script(with_seed)
	var brain := Node.new()
	brain.name = "Brain"
	brain.set_script(brain_script)
	root.add_child(brain)
	brain.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	return packed


## A container, a current plain `Camera2D` at (640, 360) and a `WaveManager` whose own physics is off (hand-ticked).
func _hand_rig() -> Dictionary:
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
	return {"container": container, "cam": cam, "wm": wm}


## Hand-ticks `wm` `n` times; returns the tick (1-based, counted from `first`) of every spawn.
func _hand_ticks(wm: WaveManager, container: Node, n: int, first: int = 1) -> Array:
	var out: Array = []
	for k in range(first, first + n):
		var before := container.get_child_count()
		wm.advance(DT)
		for _i in container.get_child_count() - before:
			out.append(k)
	return out


# ── 1-3. WaveManager, hand-ticked ───────────────────────────────────────────────────────────────────────────────────

func test_waves_trigger_on_the_tick_their_time_is_reached() -> void:
	var r := _hand_rig()
	var wm: WaveManager = r["wm"]
	wm.register_wave(0.5, [{"ship": {"scene": _blank_ship_scene()}}])
	wm.register_wave(0.75, [{"ship": {"scene": _blank_ship_scene()}}])
	assert_eq(_hand_ticks(wm, r["container"], 64), [32, 48], "0.5 s = tick 32 and 0.75 s = tick 48 at 1/64, not one early or late")


func test_a_delayed_spawn_lands_on_the_tick_trigger_plus_delay_is_reached() -> void:
	var r := _hand_rig()
	var wm: WaveManager = r["wm"]
	wm.register_wave(0.5, [{"ship": {"scene": _blank_ship_scene()}, "delay": 0.25}])
	var spawned := _hand_ticks(wm, r["container"], 32)
	assert_eq(spawned, [], "nothing before the delay")
	assert_eq(wm.pending_count(), 1, "pending from the trigger tick (32)")
	spawned = _hand_ticks(wm, r["container"], 32, 33)
	assert_eq(spawned, [48], "0.5 + 0.25 s = tick 48")
	assert_eq(wm.pending_count(), 0)


## Boundary: the trigger tick overshoots the trigger (0.49 s is reached on tick 32 = 0.5 s); the delay is counted from the
## trigger, not from the tick, so 0.49 + 0.26 = 0.75 s lands on tick 48, not on tick 32 + ceil(0.26 * 64) = 49.
func test_a_delayed_spawn_counts_from_the_trigger_not_from_the_overshooting_tick() -> void:
	var r := _hand_rig()
	var wm: WaveManager = r["wm"]
	wm.register_wave(0.49, [{"ship": {"scene": _blank_ship_scene()}, "delay": 0.26}])
	assert_eq(_hand_ticks(wm, r["container"], 64), [48], "the first tick at which section time reaches 0.75 s")


func test_a_spawn_pending_across_load_section_still_spawns_on_its_tick() -> void:
	var r := _hand_rig()
	var wm: WaveManager = r["wm"]
	wm.register_wave(0.0, [{"ship": {"scene": _blank_ship_scene()}, "delay": 0.5}])
	var spawned := _hand_ticks(wm, r["container"], 10)
	assert_eq(wm.pending_count(), 1, "precondition: triggered on tick 1, pending")
	var none: Array[WaveResource] = []
	wm.load_section(none)
	assert_eq(wm.pending_count(), 1, "load_section() keeps the pending list")
	spawned.append_array(_hand_ticks(wm, r["container"], 30, 11))
	assert_eq(spawned, [32], "still spawns at 0.5 s of level time (tick 32), across the load")
	assert_eq(wm.pending_count(), 0)


# ── 4. Idle frames advance nothing ──────────────────────────────────────────────────────────────────────────────────

func test_no_level_clock_script_has_an_idle_process() -> void:
	for script: Script in [WaveManager as Script, LevelDirector as Script, DIRECTOR_SCRIPT as Script]:
		var names: Array = script.get_script_method_list().map(func(m: Dictionary) -> String: return m["name"])
		assert_false(names.has("_process"), "%s declares no _process" % script.resource_path.get_file())
		assert_true(names.has("_physics_process"), "%s runs on _physics_process" % script.resource_path.get_file())


func test_idle_frames_advance_no_level_clock() -> void:
	var r := _hand_rig()
	var wm: WaveManager = r["wm"]
	wm.register_wave(0.0, [{"ship": {"scene": _blank_ship_scene()}}])
	var director := LevelDirector.new()
	director.wave_manager = wm
	add_child_autofree(director)
	var s := LevelSection.new()
	s.end_condition = LevelSection.EndCondition.DURATION
	s.duration = 0.01
	director.add_section(s)
	var after := LevelSection.new()
	after.end_condition = LevelSection.EndCondition.DURATION
	after.duration = 999.0
	director.add_section(after)
	var started: Array = []
	director.section_started.connect(func(i: int, _n: StringName) -> void: started.append(i))
	director.start()
	director.set_physics_process(false)
	## Re-register after start(): load_section() cleared the hand wave.
	wm.register_wave(0.0, [{"ship": {"scene": _blank_ship_scene()}}])
	for node: Node in [wm, director]:
		assert_false(node.is_processing(), "%s is not idle-processed" % node.get_class())
		for _i in 20:
			node.notification(NOTIFICATION_PROCESS)  # what an idle frame sends; a `_process` would run here
	assert_eq((r["container"] as Node).get_child_count(), 0, "no wave triggered on an idle frame")
	assert_eq(started, [0], "no DURATION section ended on an idle frame")
	wm.advance(DT)
	assert_eq((r["container"] as Node).get_child_count(), 1, "control: one physics tick triggers it")


# ── 5. Same spawn ticks at 4x and 16x ───────────────────────────────────────────────────────────────────────────────

## The first tick k at which k summed physics steps of `step` reach `t` (the level clock's `t - sum <= 1e-6` rule).
func _tick_of(t: float, step: float = TICK) -> int:
	var sum := 0.0
	var k := 0
	while t - sum > 1e-6:
		sum += step
		k += 1
	return k


## The spawn ticks of a three-wave section with delays on real physics. The WaveManager runs on its own physics; the section
## is loaded inside tick 0 (a `physics_frame` resume, before any node's `_physics_process`), so the WaveManager's tick 0 is
## section time 1/60 and a spawn on section tick j reads `_ticks` = j - 1.
func _spawn_ticks_on_real_physics(speedup: int) -> Array:
	_scale_clock(speedup)
	var r := _hand_rig()
	var wm: WaveManager = r["wm"]
	var container: Node = r["container"]
	var ticks: Array = []
	container.child_entered_tree.connect(func(_n: Node) -> void: ticks.append(_ticks + 1))
	var scene := _blank_ship_scene()
	wm.set_physics_process(true)
	await get_tree().physics_frame
	_count_ticks()
	var none: Array[WaveResource] = []
	wm.load_section(none)  # resets the section clock it ran with no waves
	wm.register_wave(0.11, [{"ship": {"scene": scene}}, {"ship": {"scene": scene}, "delay": 0.13}])
	wm.register_wave(0.21, [{"ship": {"scene": scene}, "delay": 0.07}])
	wm.register_wave(0.41, [{"ship": {"scene": scene}}])
	await _run_until(func() -> bool: return ticks.size() >= 4, 60)
	wm.set_physics_process(false)
	return ticks


func test_the_same_section_spawns_on_the_same_ticks_at_4x_and_16x() -> void:
	var at4: Array = await _spawn_ticks_on_real_physics(4)
	var at16: Array = await _spawn_ticks_on_real_physics(16)
	var want := [_tick_of(0.11), _tick_of(0.24), _tick_of(0.28), _tick_of(0.41)]
	assert_eq(want, [7, 15, 17, 25], "precondition: the summed-delta ticks of 0.11, 0.11 + 0.13, 0.21 + 0.07 and 0.41 s")
	assert_eq(at4, want, "4x: every wave and delayed spawn on the tick its section time is reached")
	assert_eq(at16, want, "16x: the same ticks")


# ── 6-7. LevelDirector waits ────────────────────────────────────────────────────────────────────────────────────────

## A real-physics director: a WaveManager (own physics on), a camera so it spawns, a gated ENEMIES_CLEARED section and an
## `after` DURATION section with one wave. Returns the rig; `started` gets [index, tick] per section start.
func _director_rig(timeout: float, gated_spawns: Array, after_spawns: Array) -> Dictionary:
	var r := _hand_rig()
	var wm: WaveManager = r["wm"]
	wm.set_physics_process(true)
	var director := LevelDirector.new()
	director.wave_manager = wm
	add_child_autofree(director)
	var gated := LevelSection.new()
	gated.section_name = &"gated"
	gated.end_condition = LevelSection.EndCondition.ENEMIES_CLEARED
	gated.enemies_cleared_timeout = timeout
	gated.waves = _waves(gated_spawns)
	director.add_section(gated)
	var after := LevelSection.new()
	after.section_name = &"after"
	after.end_condition = LevelSection.EndCondition.DURATION
	after.duration = 999.0
	after.waves = _waves(after_spawns)
	director.add_section(after)
	var started: Array = []
	director.section_started.connect(func(i: int, _n: StringName) -> void: started.append([i, _ticks]))
	r["director"] = director
	r["started"] = started
	return r


## One wave at 0.0 per `[trigger, delay]` pair, each spawning one blank ship.
func _waves(spawns: Array) -> Array[WaveResource]:
	var out: Array[WaveResource] = []
	var scene := _blank_ship_scene()
	for pair: Array in spawns:
		var w := WaveResource.new()
		w.trigger_time = pair[0]
		var e := SpawnEntryResource.new()
		e.ship_scene = scene
		e.spawn_delay = pair[1]
		w.entries.append(e)
		out.append(w)
	return out


func test_enemies_cleared_waits_for_a_pending_spawn_to_appear_and_be_freed() -> void:
	_scale_clock(16)
	var r := _director_rig(10.0, [[0.0, 2.0]], [])
	var container: Node2D = r["container"]
	var director: LevelDirector = r["director"]
	var spawned_at := [-1]
	container.child_entered_tree.connect(func(_n: Node) -> void: spawned_at[0] = _ticks)
	await get_tree().physics_frame
	_count_ticks()
	director.start()
	var processing_during_wait := [true]
	await _run_until(func() -> bool: return spawned_at[0] >= 0, 200)
	processing_during_wait[0] = director.is_physics_processing()
	## Loaded inside tick 0 (section time 1/60 on the WaveManager's tick 0): 2.0 s is reached on its tick 119.
	assert_eq(spawned_at[0], _tick_of(2.0) - 1, "the 2.0 s spawn appeared on its tick")
	assert_eq((r["started"] as Array).size(), 1, "the section did not end while the spawn was pending (container empty)")
	assert_false(processing_during_wait[0], "the director's own physics is off during the wait")
	await _run_until(func() -> bool: return _ticks >= spawned_at[0] + 30, 60)
	assert_eq((r["started"] as Array).size(), 1, "nor while the ship lives")
	var freed_at := _ticks
	container.get_child(0).free()
	await _run_until(func() -> bool: return (r["started"] as Array).size() >= 2, 60)
	var started: Array = r["started"]
	assert_eq(started.size(), 2, "the next section started once the ship was gone")
	if started.size() == 2:
		var lag: int = started[1][1] - freed_at
		## The wait sees the exit on the next tick, then settles 0.2 s (12 ticks); `section_started` fires inside the director's
		## physics_frame handler, which runs before this file's tick counter: lag = 12.
		assert_eq(lag, _tick_of(0.2), "after the 0.2 s settle, with the waits ended by physics_frame")


func test_enemies_cleared_still_ends_at_its_physics_timeout_if_the_ship_lives() -> void:
	_scale_clock(16)
	var r := _director_rig(2.1, [[0.0, 2.0]], [])
	var container: Node2D = r["container"]
	var director: LevelDirector = r["director"]
	await get_tree().physics_frame
	_count_ticks()
	director.start()
	await _run_until(func() -> bool: return (r["started"] as Array).size() >= 2, 240)
	var started: Array = r["started"]
	assert_eq(started.size(), 2, "the timeout ended the section")
	if started.size() == 2:
		var t: int = started[1][1]
		## waves_complete inside tick 0; 2.1 s of physics time is used up on tick 126 (the ship spawned on 119 and lives), the
		## 0.2 s settle on tick 138, and `section_started` fires in the director's handler, before this file's counter: 137.
		assert_eq(t, _tick_of(2.1) + _tick_of(0.2) - 1, "the timeout counts physics time and is tick-exact")
		assert_gt(t, 126, "never before 2.1 s")
	await get_tree().process_frame
	assert_eq(container.get_child_count(), 0, "the leftover was freed")


## The section after an ENEMIES_CLEARED section starts on the same physics tick at 4x and 16x (it started on an idle frame
## while `_wait_tick` rode `process_frame`).
func _boundary_first_spawn_tick(speedup: int) -> int:
	_scale_clock(speedup)
	var r := _director_rig(10.0, [[0.0, 0.0]], [[0.1, 0.0]])
	var container: Node2D = r["container"]
	var director: LevelDirector = r["director"]
	var spawns: Array = []
	container.child_entered_tree.connect(func(_n: Node) -> void: spawns.append(_ticks))
	await get_tree().physics_frame
	_count_ticks()
	director.start()
	await _run_until(func() -> bool: return spawns.size() >= 1, 30)
	await _run_until(func() -> bool: return _ticks >= 5, 30)
	assert_false(director.is_physics_processing(), "%dx: the wait runs with the director's own processing off" % speedup)
	container.get_child(0).free()
	await _run_until(func() -> bool: return spawns.size() >= 2, 120)
	return spawns[1] if spawns.size() >= 2 else -1


func test_enemies_cleared_then_duration_starts_on_the_same_tick_at_4x_and_16x() -> void:
	var at4: int = await _boundary_first_spawn_tick(4)
	var at16: int = await _boundary_first_spawn_tick(16)
	assert_eq(at4, at16, "the same physics tick at 4x and 16x")
	## Freed on tick 5; the wait sees it on tick 6 and settles 12 ticks: the next section loads inside tick 18 (the
	## director's handler, before the WaveManager), whose wave at 0.1 s is reached on section tick 6 = tick 23.
	assert_eq(at4, 5 + _tick_of(0.2) + _tick_of(0.1), "settle + 0.1 s after the free")


# ── 8. A paused tree does not shift the next column ────────────────────────────────────────────────────────────────

## A Level1Director script node outside its `_ready()` (the script is set after the node entered the tree, so neither its
## level boot nor its physics processing runs), with one scheduled event that records the WaveManager's section time.
func _schedule_rig(wm: WaveManager, fired: Array) -> Node:
	var l1 := Node.new()
	add_child_autofree(l1)
	l1.set_script(DIRECTOR_SCRIPT)
	l1.set_physics_process(false)
	l1.set("_section_schedules", {&"s": [{"time": 1.5, "callable": func() -> void: fired.append(wm._time_elapsed)}]})
	l1.set("_current_section_name", &"s")
	return l1


func _run_schedule(pause_after: int) -> float:
	var r := _hand_rig()
	var wm: WaveManager = r["wm"]
	var fired: Array = []
	var l1 := _schedule_rig(wm, fired)
	for k in 200:
		if k == pause_after:
			get_tree().paused = true
			for _i in 128:  # 2 s of director ticks; a paused tree does not tick the WaveManager
				l1.call("_physics_process", DT)
			get_tree().paused = false
		l1.call("_physics_process", DT)
		wm.advance(DT)
		if not fired.is_empty():
			break
	return fired[0] if not fired.is_empty() else -1.0


func test_a_paused_tree_does_not_shift_the_next_column_against_wave_manager_time() -> void:
	var control := _run_schedule(-1)
	var paused := _run_schedule(32)
	assert_almost_eq(control, 1.5 - DT, 1e-9, "control: fires on the director tick 1.5 s is reached, read before that tick's WaveManager advance")
	assert_eq(paused, control, "the same WaveManager section time with a 2 s pause in the middle")


# ── 9-10. LaserRay.physics_clock and lethal_window() ───────────────────────────────────────────────────────────────

## The ticks (counted from the tick `start()` ran in) on which a physics_clock ray became lethal and began dissolving.
func _ray_edges(speedup: int, warn: float, active: float) -> Vector2i:
	_scale_clock(speedup)
	var ray := LASER_SCENE.instantiate() as LaserRay
	ray.auto_start = false
	ray.physics_clock = true
	ray.warn_duration = warn
	ray.active_duration = active
	add_child_autofree(ray)
	await get_tree().physics_frame
	_count_ticks()
	ray.start()
	var lethal := -1
	var dissolving := -1
	while _ticks < 200 and dissolving < 0:
		await get_tree().physics_frame
		## Read at the start of tick _ticks: the ray's state after tick _ticks - 1.
		if lethal < 0 and ray.is_lethal_now():
			lethal = _ticks - 1
		if lethal >= 0 and dissolving < 0 and not ray.is_lethal_now():
			dissolving = _ticks - 1
	return Vector2i(lethal, dissolving)


func test_a_physics_clock_ray_turns_lethal_and_dissolves_on_the_same_ticks_at_4x_and_16x() -> void:
	var at4: Vector2i = await _ray_edges(4, 0.05, 0.1)
	var at16: Vector2i = await _ray_edges(16, 0.05, 0.1)
	var window := LaserRay.lethal_window(0.05, 0.1)
	var want := Vector2i(_tick_of(window.x), _tick_of(window.y))
	assert_gt(want.x, 3 + 6, "precondition: the window is past the warning and a charge-up")
	assert_eq(at4, want, "4x: lethal on the tick warn + increase is used up, dissolving on the tick + active is (lethal_window)")
	assert_eq(at16, want, "16x: the same ticks")


func test_a_default_ray_stays_on_its_timers() -> void:
	var ray := LASER_SCENE.instantiate() as LaserRay
	ray.auto_start = false
	add_child_autofree(ray)
	assert_false(ray.is_physics_processing(), "a default ray has no physics clock running (the race is bit-identical)")
	var lit := LASER_SCENE.instantiate() as LaserRay
	lit.auto_start = false
	lit.physics_clock = true
	add_child_autofree(lit)
	assert_true(lit.is_physics_processing(), "control: a physics_clock ray runs one")


func test_lethal_window_matches_the_ray_s_own_sprite_frames() -> void:
	var ray := LASER_SCENE.instantiate()
	var frames: SpriteFrames = (ray.get_node(^"BeamSprite") as AnimatedSprite2D).sprite_frames
	var len := {}
	for pair in [["init", &"laser_init"], ["increase", &"laser_increase"]]:
		var total := 0.0
		for i in frames.get_frame_count(pair[1]):
			total += frames.get_frame_duration(pair[1], i)
		len[pair[0]] = total / frames.get_animation_speed(pair[1])
	ray.free()
	assert_gt(float(len["increase"]), 0.1, "precondition: the charge-up has a length")
	var warned := LaserRay.lethal_window(3.0, 4.0)
	assert_almost_eq(warned.x, 3.0 + float(len["increase"]), 1e-6, "warn > 0: lethal at warn + increase")
	assert_almost_eq(warned.y, 3.0 + float(len["increase"]) + 4.0, 1e-6, "for the active span")
	var bare := LaserRay.lethal_window(0.0, 0.5)
	assert_almost_eq(bare.x, float(len["init"]) + float(len["increase"]), 1e-6, "warn 0: INIT plays in its place")
	assert_almost_eq(bare.y - bare.x, 0.5, 1e-6)


func test_every_laser_wall_ray_runs_on_the_physics_clock_and_hits_only_the_player() -> void:
	var state := WALL_SCENE.get_state()
	var rays := 0
	for n in state.get_node_count():
		if n == 0 or not String(state.get_node_name(n)).begins_with("Laser"):
			continue
		rays += 1
		var props := {}
		for p in state.get_node_property_count(n):
			props[state.get_node_property_name(n, p)] = state.get_node_property_value(n, p)
		assert_eq(props.get(&"physics_clock", false), true, "%s: physics_clock" % state.get_node_name(n))
		assert_eq(props.get(&"hit_mask_override", 0), CollisionLayers.PLAYER_HURTBOX, "%s: hits the player hurtbox only" % state.get_node_name(n))
	assert_eq(rays, 12, "all 12 rays of laser_wall.tscn were checked")


# ── 11. Level lasers hit only the player ───────────────────────────────────────────────────────────────────────────

## A bare `HurtBox` on `layer` at `at`, counting its hits into `hits[key]`.
func _hurtbox(at: Vector2, layer: int, hits: Dictionary, key: String) -> HurtBox:
	var hb := HurtBox.new()
	hb.collision_layer = layer
	hb.collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0
	shape.shape = circle
	hb.add_child(shape)
	add_child_autofree(hb)
	hb.global_position = at
	hits[key] = 0
	hb.received_damage.connect(func(_d: int) -> void: hits[key] = int(hits[key]) + 1)
	return hb


## Three targets in a vertical beam at `x`: a player hurtbox (128), a fixture enemy hurtbox (512) and a real big asteroid.
func _targets(x: float, hits: Dictionary, tag: String) -> Node2D:
	_hurtbox(Vector2(x, 100.0), CollisionLayers.PLAYER_HURTBOX, hits, tag + "_player")
	_hurtbox(Vector2(x, 250.0), CollisionLayers.ENEMY_HURTBOX, hits, tag + "_enemy")
	var rock := ASTEROID_SCENE.instantiate() as Node2D
	rock.get_node("EnemyPathMover").free()  # no rail: it stands still in the beam
	rock.global_position = Vector2(x, 420.0)
	add_child_autofree(rock)
	hits[tag + "_rock"] = 0
	(rock.get_node("HurtBox") as HurtBox).received_damage.connect(func(_d: int) -> void: hits[tag + "_rock"] = int(hits[tag + "_rock"]) + 1)
	return rock


func test_level_lasers_hurt_the_player_and_never_an_enemy_or_an_asteroid() -> void:
	_scale_clock(16)
	var hits := {}
	## A director column, through the director's own spawner (a script node whose parent is this test, the "level").
	var l1 := Node.new()
	add_child_autofree(l1)
	l1.set_script(DIRECTOR_SCRIPT)
	l1.set_physics_process(false)
	var before := get_child_count()
	l1.call("_spawn_laser_columns", [200], 0.0, 0.5)
	var column := get_child(before) as LaserRay
	assert_not_null(column, "precondition: the column was spawned into the level")
	assert_true(column.physics_clock, "the director's column runs on the physics clock")
	assert_eq(column.hit_mask_override, CollisionLayers.PLAYER_HURTBOX, "the director's column hits the player hurtbox only")
	var rocks: Array = [_targets(200.0, hits, "column")]
	## Laser0 of the shipped opening wall, its 3 s warning shortened so the row stays short (the mask is what is under test).
	var wall := WALL_SCENE.instantiate() as Node2D
	var ray0 := wall.get_node("Laser0") as LaserRay
	assert_true(ray0.physics_clock, "laser_wall.tscn's rays run on the physics clock")
	assert_eq(ray0.hit_mask_override, CollisionLayers.PLAYER_HURTBOX, "laser_wall.tscn's rays hit the player hurtbox only")
	ray0.warn_duration = 0.0
	ray0.active_duration = 0.5
	wall.position = Vector2(600.0 - ray0.position.x, -380.0)
	add_child_autofree(wall)
	rocks.append(_targets(600.0, hits, "wall"))
	## Control: a default ray (the race's) still hurts the enemy fixture.
	var plain := LASER_SCENE.instantiate() as LaserRay
	plain.warn_duration = 0.0
	plain.active_duration = 0.5
	plain.position = Vector2(420.0, -380.0)
	add_child_autofree(plain)
	rocks.append(_targets(420.0, hits, "plain"))
	_count_ticks()
	await _run_until(func() -> bool: return int(hits["column_player"]) > 0 and int(hits["wall_player"]) > 0 and int(hits["plain_enemy"]) > 0, 120)
	await _run_until(func() -> bool: return false, 10)  # a few re-hit ticks more
	assert_gt(int(hits["column_player"]), 0, "a director column hurts the player hurtbox")
	assert_gt(int(hits["wall_player"]), 0, "a laser_wall.tscn ray hurts the player hurtbox")
	assert_eq(int(hits["column_enemy"]), 0, "a director column never hurts an enemy hurtbox (layer 512)")
	assert_eq(int(hits["wall_enemy"]), 0, "nor does a wall ray")
	assert_eq(int(hits["column_rock"]), 0, "a director column never hurts a big asteroid")
	assert_eq(int(hits["wall_rock"]), 0, "nor does a wall ray")
	assert_gt(int(hits["plain_enemy"]), 0, "control: a default ray hurts the enemy fixture")
	assert_gt(int(hits["plain_rock"]), 0, "control: and the asteroid (the targets do stand in a beam)")
	for i in 2:
		var rock := rocks[i] as Node2D
		assert_true(is_instance_valid(rock) and absf(rock.global_position.x - [200.0, 600.0][i]) < 20.0, "the asteroid stood in the beam")
	if is_instance_valid(column):
		column.free()


# ── 12-13. Seeds ───────────────────────────────────────────────────────────────────────────────────────────────────

func test_spawn_seeds_are_stable_differ_per_slot_and_are_never_zero() -> void:
	var a := WaveManager.spawn_seed(0x5EED15, 0, 2, 1, 0)
	assert_eq(a, WaveManager.spawn_seed(0x5EED15, 0, 2, 1, 0), "stable")
	assert_eq(a, hash([0x5EED15, 0, 2, 1, 0]) & 0x7FFFFFFF, "the §2.6 formula")
	var seen := {}
	for slot in 8:
		seen[WaveManager.spawn_seed(0x5EED15, 0, 2, 1, slot)] = true
	assert_eq(seen.size(), 8, "differs per slot")
	for s: int in seen:
		assert_ne(s, 0, "never 0 (0 = randomize)")
	assert_ne(WaveManager.member_seed(a, 0), WaveManager.member_seed(a, 1), "the forwarding rule differs per member")


func test_a_wave_spawn_is_stamped_with_its_seed_before_it_enters_the_tree() -> void:
	var seeds: Array = []
	for run in 2:
		var r := _hand_rig()
		var wm: WaveManager = r["wm"]
		var scene := _seeded_ship_scene()
		var at_enter: Array = []
		(r["container"] as Node).child_entered_tree.connect(func(n: Node) -> void:
				at_enter.append([n.get("rng_seed"), n.get_node("Brain").get("rng_seed")]))
		wm.register_wave(0.0, [{"ship": {"scene": scene}}, {"ship": {"scene": scene}, "formation": _two_slot_formation()}])
		wm.advance(DT)
		assert_eq(at_enter.size(), 3, "run %d: three spawns" % run)
		seeds.append(at_enter)
	assert_eq(seeds[0], seeds[1], "the same level seed gives the same seeds")
	var flat: Array = (seeds[0] as Array).map(func(p: Array) -> int: return p[0])
	assert_eq((seeds[0][0] as Array)[0], (seeds[0][0] as Array)[1], "the root and its Brain get the same seed")
	assert_eq(flat[0], WaveManager.spawn_seed(0x5EED15, 0, 0, 0, 0), "entry 0 slot 0")
	assert_eq(flat[1], WaveManager.spawn_seed(0x5EED15, 0, 0, 1, 0), "entry 1 slot 0")
	assert_eq(flat[2], WaveManager.spawn_seed(0x5EED15, 0, 0, 1, 1), "entry 1 slot 1")
	assert_ne(flat[1], flat[2], "slots differ")


## A two-slot formation with no stagger.
func _two_slot_formation() -> FormationResource:
	var f: FormationResource = WaveBuilder.new().line_formation(2, 40.0)
	f.set(&"stagger_delay", 0.0)
	return f


## Spawns `TURRET_GROUP_ASSAULT_PAIR` through a real WaveManager with `level_seed`; returns every member mount's
## [scan offset, scan dir] in slot order, and the members' brain seeds.
func _turret_scan(level_seed: int, group_seed_override: int = -1) -> Dictionary:
	var h = HARNESS.assault()
	add_child_autofree(h.root)
	(h.root.get_node("ArenaCamera") as ArenaCamera).set_physics_process(false)
	var container := Node2D.new()
	h.root.add_child(container)
	var wm := WaveManager.new()
	wm.enemy_container = container
	wm.level_seed = level_seed
	h.root.add_child(wm)
	wm.set_physics_process(false)
	var spawn := {"ship": {"scene": load(WaveBuilder.TURRET_GROUP_ASSAULT_PAIR)}, "offset": Vector2(0.0, -100.0)}
	if group_seed_override >= 0:
		spawn["on_spawned"] = func(e: Node) -> void: e.set("rng_seed", group_seed_override)
	wm.register_wave(0.0, [spawn])
	wm.advance(DT)
	var group: TurretGroup = null
	for c in container.get_children():
		if c is TurretGroup:
			group = c
	group.spawn_members()
	var scan: Array = []
	var brain_seeds: Array = []
	for m in group.members():
		if m is DefenseTurret:
			brain_seeds.append(int(m.get_node("Brain").get("rng_seed")))
			for mount: TurretMount in (m as DefenseTurret).mounts():
				scan.append([mount._scan_offset, mount._scan_dir])
	var group_seed := group.rng_seed
	h.root.free()
	return {"scan": scan, "brain_seeds": brain_seeds, "group_seed": group_seed}


func test_turret_group_members_scan_the_same_from_the_same_level_seed() -> void:
	var a := _turret_scan(0x5EED15)
	var b := _turret_scan(0x5EED15)
	var c := _turret_scan(0x1234)
	assert_gt((a["scan"] as Array).size(), 1, "precondition: the members have mounts")
	assert_ne(int(a["group_seed"]), 0, "the wave stamped the group")
	assert_eq(a["scan"], b["scan"], "identical mount scan offsets and directions from the same level seed")
	assert_ne(a["scan"], c["scan"], "a different level seed gives different ones")
	var zero := _turret_scan(0x5EED15, 0)
	assert_eq(int(zero["group_seed"]), 0, "precondition: a group with rng_seed 0")
	for s: int in zero["brain_seeds"]:
		assert_eq(s, 0, "a group with rng_seed 0 writes no member seed (Open Space, the hub: today's behaviour)")
	assert_eq((zero["brain_seeds"] as Array).size(), 2, "precondition: two turret members")


# ── 14. spawn_position() ───────────────────────────────────────────────────────────────────────────────────────────

func test_spawn_position_ignores_camera_shake() -> void:
	var h = HARNESS.assault()
	add_child_autofree(h.root)
	var cam := h.root.get_node("ArenaCamera") as ArenaCamera
	cam.set_physics_process(false)
	h.player.global_position = Vector2(900.0, 650.0)
	CameraShake.add(1.0)
	cam._physics_process(1.0 / 60.0)
	assert_gt(cam.offset.distance_to(cam.follow_offset()), 1e-3, "precondition: the camera shook")
	var design := Vector2(-60.0, -200.0)
	var want := cam.global_position + cam.follow_offset() + design * ArenaCamera.WORLD_SCALE
	assert_eq(WaveManager.spawn_position(get_tree(), design), want, "the pan without the shake")
	var anchored := WaveManager.spawn_position(get_tree(), design, true)
	assert_eq(anchored, Vector2(cam.global_position.x + design.x * 2.0, want.y), "world_anchored_x drops the x pan")


func test_spawn_position_on_a_plain_camera_uses_its_offset() -> void:
	var r := _hand_rig()
	var cam: Camera2D = r["cam"]
	cam.offset = Vector2(30.0, -80.0)
	assert_eq(WaveManager.spawn_position(get_tree(), Vector2(10.0, 20.0)), Vector2(640.0 + 30.0 + 20.0, 360.0 - 80.0 + 40.0))

