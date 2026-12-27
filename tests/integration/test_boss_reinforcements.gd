## Boss reinforcements: `ReinforcementBay`, `BossReinforcements`, `EscortContainer`, `EventBus.boss_escort_spawned` and ScoreTracker's escort
## path (IDEAS §10; Phase 11 §2.2, docs/plans/cmug256so0031m52wbxomst72/3-plan.md; built in t2). Intent tests; row numbers follow the plan.
##
## On `tests/helpers/fixture_boss_host.tscn` (its header lists the parts and bays). Hand-ticked at 1/60 through `BossReinforcements.tick()`
## (the brain's job in a real boss); escorts are real scenes (Swarm Drone, Razor Drone in Assault, Fighter for the second bay) added to the
## tree, but a hand-ticked loop runs inside one frame, so they neither move nor fire while it runs. Rows whose outcome depends on the mode run
## in both `enemy_ai_harness` worlds; the director row (11) runs a real `LevelDirector` on a bare container, as `test_station_assault_section.gd`
## builds it.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const HOST_SCENE: PackedScene = preload("res://tests/helpers/fixture_boss_host.tscn")
const SWARM: PackedScene = preload("res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn")
const RAZOR: PackedScene = preload("res://assault/scenes/enemies/razor_drone/razor_drone.tscn")
const FIGHTER: PackedScene = preload("res://assault/scenes/enemies/fighter/fighter.tscn")

const DT := 1.0 / 60.0
const MODES := ["open_space", "assault"]
const HANGAR := &"hangar"
const SECTOR := &"sector"
const BOOST_SPEED := 300.0
const BOOST_SECONDS := 0.4
## A PERIODIC bay that must stay quiet for a row (s).
const NEVER := 1.0e6
const HOST_AT_OPEN := Vector2(400.0, 0.0)
const HOST_AT_ASSAULT := Vector2(640.0, 200.0)
## Rule 1 (tests/README.md -> Gate time): the director row and the linger row wait on physics time only (the linger `Timer` runs on the physics tick).
const _SPEEDUP := 16

var _clock_scaled: bool = false
var _saved_time_scale: float = 1.0
var _saved_ticks: int = 60
var _saved_max_steps: int = 8


func after_each() -> void:
	if not _clock_scaled:
		return
	_clock_scaled = false
	Engine.time_scale = _saved_time_scale
	Engine.physics_ticks_per_second = _saved_ticks
	Engine.max_physics_steps_per_frame = _saved_max_steps


func _scale_clock() -> void:
	if _clock_scaled:
		return
	_saved_time_scale = Engine.time_scale
	_saved_ticks = Engine.physics_ticks_per_second
	_saved_max_steps = Engine.max_physics_steps_per_frame
	_clock_scaled = true
	Engine.physics_ticks_per_second = _saved_ticks * _SPEEDUP
	Engine.max_physics_steps_per_frame = _saved_max_steps * _SPEEDUP
	Engine.time_scale = _saved_time_scale * _SPEEDUP


# ── Builders ─────────────────────────────────────────────────────────────────────────────────────

func _world(mode: String):
	var h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	return h


## A fixture boss in [param parent]. [param bays]: bay_id -> {property: value} written on that bay before the rig reads it. The hangar
## launches Swarm Drones (Razor Drones in Assault), the sector bay Fighters; both bays stay quiet unless a row says otherwise.
func _host(parent: Node, bays: Dictionary = {}, at: Vector2 = HOST_AT_OPEN) -> BaseEnemy:
	var host := HOST_SCENE.instantiate() as BaseEnemy
	host.position = at
	var hangar := host.get_node("Modules/Hangar/Bay") as ReinforcementBay
	hangar.payload_scene = SWARM
	hangar.assault_payload_scene = RAZOR
	hangar.first_delay = NEVER
	var sector := host.get_node("Modules/Sector/Bay") as ReinforcementBay
	sector.payload_scene = FIGHTER
	for id in bays:
		var bay := hangar if id == HANGAR else sector
		for key in bays[id]:
			bay.set(key, bays[id][key])
	parent.add_child(host)
	return host


func _rig(host: BaseEnemy, live_cap: int = 20, driver: BossPhaseDriver = null, seed: int = 7) -> BossReinforcements:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return BossReinforcements.new(host, host.get_node("ModularHull") as ModularHull, driver, rng,
		StringName("fixture_boss_%d" % host.get_instance_id()), live_cap, BOOST_SPEED, BOOST_SECONDS)


func _part(host: Node, part_name: String) -> EnemyModule:
	return host.get_node("Modules/" + part_name) as EnemyModule


func _light(host: Node, part_name: String) -> StateLight:
	return host.get_node("Modules/%s/Light" % part_name) as StateLight


## Ticks [param r] for [param seconds] (rounded to whole ticks).
func _run(r: BossReinforcements, seconds: float, active: bool = true) -> void:
	for i in _ticks(seconds):
		r.tick(DT, active)


func _ticks(seconds: float) -> int:
	return int(round(seconds / DT))


## Every launch of [param r]: [bay_id, escort count, tick] with the tick read from `clock[0]`.
func _launch_log(r: BossReinforcements, clock: Array[int]) -> Array:
	var log: Array = []
	r.launched.connect(func(id: StringName, escorts: Array) -> void: log.append([id, escorts.size(), clock[0]]))
	return log


func _phase(id: StringName, trigger: BossPhase.Trigger, ids: Array[StringName] = []) -> BossPhase:
	var p := BossPhase.new()
	p.phase_id = id
	p.trigger = trigger
	p.module_ids = ids
	p.changes = BossPhase.Change.MOVEMENT | BossPhase.Change.REINFORCEMENTS
	return p


## A driver on [param host] with START `start` then `later` (entered when part `other` is destroyed), bound.
func _driver(host: BaseEnemy) -> BossPhaseDriver:
	var d := BossPhaseDriver.new()
	d.name = "PhaseDriver"
	var phases: Array[BossPhase] = [_phase(&"start", BossPhase.Trigger.START), _phase(&"later", BossPhase.Trigger.PARTS_DESTROYED, [&"other"])]
	d.phases = phases
	host.add_child(d)
	d.bind(host.get_node("ModularHull") as ModularHull, host.get_node("Health") as Health)
	return d


# ── Row 1: PERIODIC ─────────────────────────────────────────────────────────────────────────────

func test_periodic_launches_at_first_delay_plus_doors_then_every_period() -> void:
	for mode in MODES:
		var h = _world(mode)
		var host := _host(h.root, {HANGAR: {first_delay = 1.0, door_seconds = 0.5, period = 2.0}})
		var r := _rig(host)
		var clock: Array[int] = [0]
		var log := _launch_log(r, clock)
		for i in _ticks(6.0):
			clock[0] = i
			r.tick(DT, true)
		var times: Array = log.map(func(e: Array) -> float: return float(e[2] + 1) * DT)
		assert_eq(times.size(), 3, "%s: launches at 1.5, 3.5 and 5.5 s in 6 s" % mode)
		for k in mini(times.size(), 3):
			assert_almost_eq(times[k], 1.5 + 2.0 * k, DT * 0.5, "%s: launch %d at first_delay + door_seconds + %d periods" % [mode, k, k])
		assert_eq(r.launches(HANGAR), 3, mode)


func test_active_from_phase_holds_a_periodic_bay_until_the_driver_reaches_it() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {HANGAR: {first_delay = 1.0, door_seconds = 0.5, period = 2.0, active_from_phase = &"later"}})
	var driver := _driver(host)
	var r := _rig(host, 20, driver)
	var clock: Array[int] = [0]
	var log := _launch_log(r, clock)
	for i in _ticks(4.0):
		clock[0] = i
		r.tick(DT, true)
	assert_eq(log.size(), 0, "no launch before the boss reaches `later`")
	_part(host, "Other").destroy()
	assert_eq(driver.current_id(), &"later", "precondition: destroying `other` entered `later`")
	var entered := _ticks(4.0)
	for i in range(entered, entered + _ticks(1.6)):
		clock[0] = i
		r.tick(DT, true)
	assert_eq(log.size(), 1, "one launch after the phase is reached")
	if log.size() == 1:
		assert_almost_eq(float(log[0][2] + 1 - entered) * DT, 1.5, DT * 0.5, "first_delay + door_seconds counted from the phase entry")


# ── Row 2: door telegraph ───────────────────────────────────────────────────────────────────────

## [param hold] = open_hold_seconds. Returns per tick [vulnerable, light state, door_open].
func _door_trace(hold: float) -> Dictionary:
	var h = _world("open_space")
	var host := _host(h.root, {HANGAR: {first_delay = 0.5, door_seconds = 0.6, open_hold_seconds = hold, period = NEVER}})
	_light(host, "Hangar").set_state(StateLight.State.SHIELDED)
	var r := _rig(host)
	var clock: Array[int] = [0]
	var log := _launch_log(r, clock)
	var trace: Array = []
	for i in _ticks(2.5):
		clock[0] = i
		r.tick(DT, true)
		trace.append([_part(host, "Hangar").is_vulnerable(), _light(host, "Hangar").get_state(), r.door_open(HANGAR)])
	return {trace = trace, log = log}


func test_doors_telegraph_with_the_light_and_open_the_part_for_opening_plus_hold() -> void:
	for hold in [0.0, 0.4]:
		var run := _door_trace(hold)
		var trace: Array = run.trace
		var first := -1
		var open_ticks := 0
		for i in trace.size():
			var on: bool = trace[i][0]
			if on:
				open_ticks += 1
				if first < 0:
					first = i
				assert_eq(trace[i][1], StateLight.State.CHARGING, "hold %.1f: the light is CHARGING while the doors are open (tick %d)" % [hold, i])
				assert_true(trace[i][2], "hold %.1f: door_open() agrees with the part (tick %d)" % [hold, i])
			else:
				assert_eq(trace[i][1], StateLight.State.SHIELDED, "hold %.1f: the light keeps / returns to its earlier state (tick %d)" % [hold, i])
				assert_false(trace[i][2], "hold %.1f: door_open() false while shut (tick %d)" % [hold, i])
		assert_almost_eq(float(first + 1) * DT, 0.5, DT * 0.5, "hold %.1f: the doors open at first_delay" % hold)
		assert_eq(open_ticks, _ticks(0.6 + hold), "hold %.1f: hittable for exactly door_seconds + open_hold_seconds" % hold)
		assert_eq(run.log.size(), 1, "hold %.1f: one launch" % hold)
		if run.log.size() == 1:
			assert_almost_eq(float(run.log[0][2] + 1) * DT, 1.1, DT * 0.5, "hold %.1f: the launch comes at the end of OPENING" % hold)


# ── Row 3: ON_SECTOR_LOSS ───────────────────────────────────────────────────────────────────────

func test_sector_loss_queues_one_launch_per_destroyed_watched_part() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {SECTOR: {door_seconds = 0.5}})
	var r := _rig(host)
	_part(host, "Other").destroy()
	_run(r, 1.0)
	assert_eq(r.launches(SECTOR), 0, "an unwatched part's loss launches nothing")
	_part(host, "WatchA").destroy()
	_run(r, 1.0)
	assert_eq(r.launches(SECTOR), 1, "a watched part's loss launches once")
	assert_eq(r.live_count(), 2, "one launch of `count` 2")

	var host2 := _host(h.root, {SECTOR: {door_seconds = 0.5}}, Vector2(-400.0, 0.0))
	var r2 := _rig(host2)
	_part(host2, "WatchA").destroy()
	_part(host2, "WatchB").destroy()
	assert_eq(r2.pending(SECTOR), 2, "two watched losses queue two launches")
	_run(r2, 0.6)
	assert_eq(r2.launches(SECTOR), 1, "served one door cycle at a time")
	_run(r2, 0.6)
	assert_eq(r2.launches(SECTOR), 2, "then the second")


# ── Row 4: dead bay ─────────────────────────────────────────────────────────────────────────────

func test_a_destroyed_bay_part_drops_its_queue_and_cancels_a_launch_mid_opening() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {SECTOR: {door_seconds = 0.5}})
	var r := _rig(host)
	_part(host, "WatchA").destroy()
	_part(host, "WatchB").destroy()
	_run(r, 0.25)
	assert_eq(r.door(SECTOR), BossReinforcements.Door.OPENING, "precondition: the first launch is mid-OPENING")
	assert_eq(r.pending(SECTOR), 1, "precondition: one more queued")
	_part(host, "Sector").destroy()
	assert_true(r.is_dead(SECTOR), "the bay dies with its part")
	assert_eq(r.pending(SECTOR), 0, "pending launches are dropped")
	assert_false(r.door_open(SECTOR), "the cycle stops")
	_run(r, 2.0)
	assert_eq(r.launches(SECTOR), 0, "nothing comes out of a dead bay, not even the launch that was opening")
	assert_eq(r.live_count(), 0)
	assert_null(EscortContainer.of(host), "no escort container was ever needed")


# ── Row 5: cap ──────────────────────────────────────────────────────────────────────────────────

func test_the_live_cap_clamps_a_launch_and_skips_one_with_no_room() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {HANGAR: {door_seconds = 0.1}})
	var r := _rig(host, 4)
	r.surge(HANGAR, 3)
	_run(r, 0.2)
	assert_eq(r.live_count(), 3, "precondition: 3 alive")
	r.surge(HANGAR, 2)
	_run(r, 0.2)
	assert_eq(r.live_count(), 4, "a count-2 launch with room for 1 spawns 1")
	assert_eq(r.launches(HANGAR), 2)
	r.surge(HANGAR, 2)
	_run(r, 0.2)
	assert_eq(r.live_count(), 4, "at the cap nothing comes out")
	assert_eq(r.skipped(HANGAR), 1, "the launch is skipped and counted")
	assert_eq(r.launches(HANGAR), 2, "a skipped launch is not a launch")
	assert_eq(r.pending(HANGAR), 0, "and it is not kept")


# ── Row 6: the escort container, seeds, groups and the boost ────────────────────────────────────

func test_escorts_land_in_a_lazy_sibling_container_freed_with_the_host() -> void:
	for mode in MODES:
		var h = _world(mode)
		var host := _host(h.root, {HANGAR: {door_seconds = 0.1}}, HOST_AT_ASSAULT if h.is_assault else HOST_AT_OPEN)
		var r := _rig(host)
		var group := StringName("fixture_boss_%d" % host.get_instance_id())
		assert_null(EscortContainer.of(host), "%s: no container before the first launch" % mode)
		r.surge(HANGAR, 2)
		_run(r, 0.2)
		var container := EscortContainer.of(host)
		assert_not_null(container, "%s: created at the first launch" % mode)
		if container == null:
			continue
		assert_eq(container.name, "%sEscorts" % host.name, mode)
		assert_eq(container.get_parent(), host.get_parent(), "%s: a sibling of the host" % mode)
		assert_true(container.is_in_group(EscortContainer.GROUP), mode)
		assert_eq(EscortContainer.ensure(host), container, "%s: ensure() finds the same one" % mode)
		var escorts := r.escorts()
		assert_eq(escorts.size(), 2, mode)
		var mouth := (host.get_node("Modules/Hangar/Bay") as ReinforcementBay).mouth_position()
		var outward := (mouth - host.global_position).normalized()
		for e: BaseEnemy in escorts:
			assert_eq(e.get_parent(), container, "%s: in the escort container, not the host's parent" % mode)
			assert_true(e.is_in_group(group), "%s: in the owner group" % mode)
			var brain := e.get_node("Brain")
			assert_true(brain.get(&"start_engaged"), "%s: start_engaged" % mode)
			assert_ne(int(brain.get(&"rng_seed")), 0, "%s: seeded" % mode)
			assert_lt(e.global_position.distance_to(mouth), BossReinforcements.ESCORT_SPACING, "%s: out of the mouth" % mode)
			var mover := e.get_node("EnemyMover") as EnemyMover
			assert_true(mover.is_boosting(), "%s: boosted" % mode)
			assert_almost_eq((mover.get("_boost_velocity") as Vector2).normalized().dot(outward), 1.0, 1e-4, "%s: outward from the host through the mouth" % mode)
			assert_almost_eq((mover.get("_boost_velocity") as Vector2).length(), BOOST_SPEED, 1e-3, "%s: at the boost speed" % mode)
		host.queue_free()
		await wait_frames(2)
		assert_false(is_instance_valid(container), "%s: the container goes with the host" % mode)
		for e in escorts:
			assert_false(is_instance_valid(e), "%s: and its escorts with it" % mode)


func test_the_same_boss_seed_gives_the_same_escort_seeds() -> void:
	var h = _world("open_space")
	var seeds: Array = []
	for k in 2:
		var host := _host(h.root, {HANGAR: {door_seconds = 0.1}}, Vector2(-400.0 + 800.0 * k, 0.0))
		var r := _rig(host, 20, null, 99)
		r.surge(HANGAR, 3)
		_run(r, 0.2)
		seeds.append(r.escorts().map(func(e: Node) -> int: return int(e.get_node("Brain").get(&"rng_seed"))))
	assert_eq(seeds[0].size(), 3)
	assert_eq(seeds[0], seeds[1], "two bosses with one rng seed launch identically seeded escorts")


# ── Row 7: mode ─────────────────────────────────────────────────────────────────────────────────

func test_assault_launches_its_own_payload_and_honours_the_launch_limit() -> void:
	for mode in MODES:
		var h = _world(mode)
		var host := _host(h.root, {HANGAR: {door_seconds = 0.1, assault_launch_limit = 1}}, HOST_AT_ASSAULT if h.is_assault else HOST_AT_OPEN)
		var r := _rig(host)
		r.surge(HANGAR, 1)
		r.surge(HANGAR, 1)
		_run(r, 0.5)
		var want := RAZOR if h.is_assault else SWARM
		for e: Node in r.escorts():
			assert_eq(e.scene_file_path, want.resource_path, "%s: the mode's payload" % mode)
		assert_eq(r.launches(HANGAR), 1 if h.is_assault else 2, "%s: Assault stops at assault_launch_limit; Open Space ignores it" % mode)


# ── Row 8: inactive ─────────────────────────────────────────────────────────────────────────────

func test_inactive_freezes_the_periodic_clock() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {HANGAR: {first_delay = 1.0, door_seconds = 0.5, period = NEVER}})
	var r := _rig(host)
	var clock: Array[int] = [0]
	var log := _launch_log(r, clock)
	var i := 0
	for k in _ticks(0.5):
		clock[0] = i
		r.tick(DT, true)
		i += 1
	for k in _ticks(2.0):
		clock[0] = i
		r.tick(DT, false)
		i += 1
	assert_eq(log.size(), 0, "no launch while inactive")
	for k in _ticks(1.5):
		clock[0] = i
		r.tick(DT, true)
		i += 1
	assert_eq(log.size(), 1)
	if log.size() == 1:
		assert_almost_eq(float(log[0][2] + 1) * DT, 3.5, DT * 0.5, "the 2 s inactive did not count: 1.5 s of active time + 2 s")


func test_inactive_closes_open_doors_and_holds_a_launch_that_was_opening() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {HANGAR: {door_seconds = 0.5, open_hold_seconds = 1.0}})
	var r := _rig(host)
	_light(host, "Hangar").set_state(StateLight.State.ARMED)
	r.surge(HANGAR, 1)
	_run(r, 0.6)
	assert_eq(r.door(HANGAR), BossReinforcements.Door.OPEN, "precondition: launched, doors held open")
	r.tick(DT, false)
	assert_false(r.door_open(HANGAR), "inactive closes an open door")
	assert_false(_part(host, "Hangar").is_vulnerable(), "and locks the part")
	assert_eq(_light(host, "Hangar").get_state(), StateLight.State.ARMED, "and restores the light")

	r.surge(HANGAR, 1)
	_run(r, 0.2)
	assert_eq(r.door(HANGAR), BossReinforcements.Door.OPENING, "precondition: opening")
	r.tick(DT, false)
	assert_false(r.door_open(HANGAR), "inactive closes OPENING doors")
	assert_eq(r.pending(HANGAR), 1, "and holds the launch")
	_run(r, 1.0, false)
	assert_eq(r.launches(HANGAR), 1, "nothing launches while inactive")
	_run(r, 0.6)
	assert_eq(r.launches(HANGAR), 2, "the held launch comes out once active again")


# ── Row 9: surge ────────────────────────────────────────────────────────────────────────────────

func test_surge_queues_count_and_a_dead_bay_ignores_it() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {HANGAR: {door_seconds = 0.1}})
	var r := _rig(host)
	r.surge(HANGAR, 3)
	assert_eq(r.pending(HANGAR), 1)
	_run(r, 0.2)
	assert_eq(r.live_count(), 3, "a surge of 3 puts out 3")
	_part(host, "Hangar").destroy()
	r.surge(HANGAR, 3)
	assert_eq(r.pending(HANGAR), 0, "a dead bay ignores a surge")
	_run(r, 0.5)
	assert_eq(r.launches(HANGAR), 1)


# ── Row 10: ScoreTracker ────────────────────────────────────────────────────────────────────────

func test_score_tracker_pays_an_escort_kill_and_nothing_else() -> void:
	var h = _world("assault")
	var tracker := ScoreTracker.new()
	add_child_autofree(tracker)
	tracker.start_tracking()
	tracker.set_process(false)  # an undecayed-combo assertion (test_score_tracker_escape_penalty.gd)
	tracker.set("_combo", 2.0)
	var step: float = tracker.score_config.combo_step

	var host := _host(h.root, {HANGAR: {door_seconds = 0.1}}, HOST_AT_ASSAULT)
	var r := _rig(host)
	r.surge(HANGAR, 3)
	_run(r, 0.2)
	var escorts := r.escorts()
	assert_eq(escorts.size(), 3, "precondition")
	var value: int = (escorts[0] as BaseEnemy).score_value
	assert_gt(value, 0, "precondition: the payload is worth something")

	(escorts[0] as BaseEnemy).health.set_health(0)
	assert_eq(tracker.get_total_score(), int(floor(value * 2.0)), "a kill pays score_value x combo")
	assert_almost_eq(float(tracker.get("_combo")), 2.0 + step, 1e-6, "and steps the combo")
	assert_true((tracker.get("_wave_state") as Dictionary).is_empty(), "no wave tally")

	escorts[1].queue_free()
	await wait_frames(2)
	assert_almost_eq(float(tracker.get("_combo")), 2.0 + step, 1e-6, "freeing an unkilled escort costs no combo")

	host.set(&"dying", true)
	(escorts[2] as BaseEnemy).health.set_health(0)
	assert_eq(tracker.get_total_score(), int(floor(value * 2.0)), "a kill after the boss is dying pays nothing")
	assert_eq(tracker.get_breakdown()["wave_clear"], 0, "the wave-clear bonus is never touched")


# ── Row 11: a real ENEMIES_CLEARED section ──────────────────────────────────────────────────────

func test_an_enemies_cleared_section_waits_on_the_host_only() -> void:
	_scale_clock()
	var h = _world("open_space")
	var container := Node2D.new()
	h.root.add_child(container)
	var wave_manager := WaveManager.new()
	wave_manager.enemy_container = container
	add_child_autofree(wave_manager)
	var director := LevelDirector.new()
	director.wave_manager = wave_manager
	add_child_autofree(director)
	var started: Array = []
	director.section_started.connect(func(index: int, _n: StringName) -> void: started.append(index))
	var gated := LevelSection.new()
	gated.section_name = &"gated"
	gated.end_condition = LevelSection.EndCondition.ENEMIES_CLEARED
	gated.enemies_cleared_timeout = 30.0
	director.add_section(gated)
	var after := LevelSection.new()
	after.section_name = &"after"
	after.end_condition = LevelSection.EndCondition.DURATION
	after.duration = 999.0
	director.add_section(after)

	var host := _host(container, {HANGAR: {door_seconds = 0.1}})
	var r := _rig(host)
	r.surge(HANGAR, 3)
	_run(r, 0.2)
	var escort_box := EscortContainer.of(host)
	assert_eq(r.live_count(), 3, "precondition: host + 3 escorts")
	assert_eq(container.get_child_count(), 2, "the section sees the host and one escort container")

	director.start()
	wave_manager.waves_complete.emit()
	await wait_frames(10)
	assert_eq(started.size(), 1, "the section waits while the host lives")

	host.queue_free()
	await wait_until(func() -> bool: return started.size() == 2, 3.0)
	assert_eq(started.size(), 2, "freeing the host frees the escort container and the section advances")
	assert_false(is_instance_valid(escort_box), "the escort container went with the host")


# ── Row 12: no orphan signal ────────────────────────────────────────────────────────────────────

func test_a_bay_launch_never_emits_the_orphan_signal() -> void:
	var h = _world("assault")
	var orphans: Array = []
	var escorts: Array = []
	var on_orphan := func(e: Node) -> void: orphans.append(e)
	var on_escort := func(e: Node, b: Node) -> void: escorts.append([e, b])
	EventBus.enemy_spawned_orphan.connect(on_orphan)
	EventBus.boss_escort_spawned.connect(on_escort)
	var host := _host(h.root, {HANGAR: {door_seconds = 0.1}, SECTOR: {door_seconds = 0.1}}, HOST_AT_ASSAULT)
	var r := _rig(host)
	r.surge(HANGAR, 2)
	_part(host, "WatchA").destroy()
	_run(r, 0.5)
	EventBus.enemy_spawned_orphan.disconnect(on_orphan)
	EventBus.boss_escort_spawned.disconnect(on_escort)
	assert_eq(r.live_count(), 4, "precondition: both bays launched")
	assert_eq(orphans.size(), 0, "no enemy_spawned_orphan")
	assert_eq(escorts.size(), 4, "one boss_escort_spawned per escort")
	for pair in escorts:
		assert_eq(pair[1], host, "with the boss")
		assert_true(r.escorts().has(pair[0]))


# ── Row 13: squads ──────────────────────────────────────────────────────────────────────────────

func test_one_squad_per_payload_scene_for_the_boss_life() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {HANGAR: {door_seconds = 0.1}, SECTOR: {door_seconds = 0.1, count = 1}})
	var r := _rig(host)
	r.surge(HANGAR, 1)
	_run(r, 0.2)
	r.surge(HANGAR, 1)
	_run(r, 0.2)
	_part(host, "WatchA").destroy()
	_run(r, 0.2)
	_part(host, "WatchB").destroy()
	_run(r, 0.2)
	var swarm: Array = r.escorts().filter(func(e: Node) -> bool: return e.scene_file_path == SWARM.resource_path)
	var fighters: Array = r.escorts().filter(func(e: Node) -> bool: return e.scene_file_path == FIGHTER.resource_path)
	assert_eq(swarm.size(), 2, "precondition: two swarm launches")
	assert_eq(fighters.size(), 2, "precondition: two fighter launches")
	assert_not_null(swarm[0].get(&"squad"))
	assert_eq(swarm[0].get(&"squad"), swarm[1].get(&"squad"), "two launches of one payload share one SquadController")
	assert_eq(fighters[0].get(&"squad"), fighters[1].get(&"squad"), "the second payload's launches share theirs")
	assert_ne(swarm[0].get(&"squad"), fighters[0].get(&"squad"), "a second payload scene gets its own")


# ── Row 14: escort flags ────────────────────────────────────────────────────────────────────────

func test_escort_wave_flags_are_the_configs_own() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {HANGAR: {door_seconds = 0.1}, SECTOR: {door_seconds = 0.1, count = 1}})
	var r := _rig(host)
	r.surge(HANGAR, 1)
	_part(host, "WatchA").destroy()
	_run(r, 0.2)
	assert_eq(r.live_count(), 2, "precondition")
	for e: BaseEnemy in r.escorts():
		var cfg: ShipConfig = e.get(&"config")
		assert_eq(e.counts_toward_wave_clear, cfg.counts_toward_wave_clear, "%s: counts_toward_wave_clear untouched" % e.name)
		assert_eq(e.counts_as_escape, cfg.counts_as_escape, "%s: counts_as_escape untouched" % e.name)


# ── Rows 12-20: ON_OWN_DESTROYED (Phase 12 §2.2, built in t2) ───────────────────────────────────
# A deliberate, opt-in change to the Ph11 convention "a bay stops with its part": the bay runs one door cycle on the wreck, launches once from its
# `Mouth`, then dies for good. One chance, no retry. Every other trigger is the rows above, unchanged.

const OWN := ReinforcementBay.Trigger.ON_OWN_DESTROYED


func _breach_host(parent: Node, extra: Dictionary = {}, at: Vector2 = HOST_AT_OPEN) -> BaseEnemy:
	var props := {trigger = OWN, door_seconds = 0.5, count = 2}
	props.merge(extra, true)
	return _host(parent, {SECTOR: props}, at)


func test_a_breach_launches_count_escorts_at_the_wrecks_mouth_then_the_bay_is_dead() -> void:
	for mode in MODES:
		var h = _world(mode)
		var host := _breach_host(h.root, {}, HOST_AT_OPEN if mode == "open_space" else HOST_AT_ASSAULT)
		var r := _rig(host)
		var announced: Array = []
		var on_escort := func(escort: Node, boss: Node) -> void: announced.append([escort, boss])
		EventBus.boss_escort_spawned.connect(on_escort)
		var clock: Array[int] = [0]
		var log := _launch_log(r, clock)
		_run(r, 1.0)
		assert_eq(r.launches(SECTOR), 0, "%s: nothing launches while the part lives" % mode)
		_part(host, "Sector").destroy()
		assert_true(r.is_breaching(SECTOR), "%s: the loss starts a breach" % mode)
		assert_false(r.is_dead(SECTOR), "%s: a breaching bay is not dead" % mode)
		_run(r, 0.4)
		assert_eq(r.launches(SECTOR), 0, "%s: the doors take door_seconds" % mode)
		assert_true(r.is_breaching(SECTOR), mode)
		_run(r, 0.2)
		EventBus.boss_escort_spawned.disconnect(on_escort)
		assert_eq(r.launches(SECTOR), 1, "%s: one launch" % mode)
		assert_eq(log.size(), 1, mode)
		var escorts := r.escorts()
		assert_eq(escorts.size(), 2, "%s: count escorts" % mode)
		assert_eq(announced.size(), 2, "%s: each announced on boss_escort_spawned" % mode)
		var mouth := (host.get_node("Modules/Sector/Bay") as ReinforcementBay).mouth_position()
		for e: Node2D in escorts:
			assert_lt(e.global_position.distance_to(mouth), 2.0 * BossReinforcements.ESCORT_SPACING, "%s: out of the wreck's mouth" % mode)
		assert_true(r.is_dead(SECTOR), "%s: dead for good after the launch" % mode)
		assert_false(r.is_breaching(SECTOR), "%s: no longer breaching" % mode)
		r.surge(SECTOR, 2)
		_run(r, 2.0)
		assert_eq(r.launches(SECTOR), 1, "%s: never launches again" % mode)


func test_the_wreck_light_is_charging_while_the_doors_open_and_off_after() -> void:
	var h = _world("open_space")
	var host := _breach_host(h.root, {open_hold_seconds = 0.3})
	var r := _rig(host)
	var light := _light(host, "Sector")
	_part(host, "Sector").destroy()
	assert_eq(light.get_state(), StateLight.State.OFF, "precondition: the wreck's light is out")
	_run(r, 0.25)
	assert_eq(r.door(SECTOR), BossReinforcements.Door.OPENING, "precondition: mid-OPENING")
	assert_eq(light.get_state(), StateLight.State.CHARGING, "CHARGING during OPENING")
	_run(r, 0.4)
	assert_eq(r.door(SECTOR), BossReinforcements.Door.OPEN, "precondition: held open")
	assert_false(r.is_dead(SECTOR), "still breaching while the doors are held open")
	_run(r, 0.4)
	assert_eq(r.door(SECTOR), BossReinforcements.Door.CLOSED)
	assert_eq(light.get_state(), StateLight.State.OFF, "OFF after the doors close")
	assert_true(r.is_dead(SECTOR))


func test_a_breach_with_no_room_under_the_cap_launches_nothing_and_the_bay_dies() -> void:
	var h = _world("open_space")
	var host := _breach_host(h.root)
	var r := _rig(host, 2)
	r.surge(HANGAR, 2)
	_run(r, 1.0)
	assert_eq(r.live_count(), 2, "precondition: at the cap")
	_part(host, "Sector").destroy()
	_run(r, 1.0)
	assert_eq(r.live_count(), 2, "nothing more launched")
	assert_eq(r.launches(SECTOR), 0)
	assert_eq(r.skipped(SECTOR), 1, "the refused breach is counted")
	assert_true(r.is_dead(SECTOR), "one chance, no retry")
	assert_false(r.is_breaching(SECTOR))


func test_a_breach_past_the_assault_limit_launches_nothing_and_the_bay_dies() -> void:
	var h = _world("assault")
	var host := _breach_host(h.root, {assault_launch_limit = 0}, HOST_AT_ASSAULT)
	var r := _rig(host)
	_part(host, "Sector").destroy()
	_run(r, 1.5)
	assert_eq(r.launches(SECTOR), 0, "the Assault limit is reached")
	assert_eq(r.live_count(), 0)
	assert_true(r.is_dead(SECTOR), "dead, no retry")
	assert_false(r.is_breaching(SECTOR))


func test_an_emp_hold_mid_opening_delays_the_breach_until_active_returns() -> void:
	var h = _world("open_space")
	var host := _breach_host(h.root)
	var r := _rig(host)
	_part(host, "Sector").destroy()
	_run(r, 0.25)
	assert_eq(r.door(SECTOR), BossReinforcements.Door.OPENING, "precondition: mid-OPENING")
	_run(r, 2.0, false)
	assert_eq(r.launches(SECTOR), 0, "held while inactive")
	assert_true(r.is_breaching(SECTOR), "the breach survives the hold")
	assert_false(r.is_dead(SECTOR))
	assert_false(r.door_open(SECTOR), "the doors closed under the hold")
	_run(r, 0.6)
	assert_eq(r.launches(SECTOR), 1, "launches once active again")
	assert_eq(r.live_count(), 2)
	assert_true(r.is_dead(SECTOR))


func test_a_host_that_stops_ticking_mid_breach_never_launches() -> void:
	var h = _world("open_space")
	var host := _breach_host(h.root)
	var r := _rig(host)
	_part(host, "Sector").destroy()
	_run(r, 0.25)
	# The host's death: it stops ticking its rig (and scuttles), so a queued breach has nobody to launch it.
	r.scuttle_all()
	assert_eq(r.launches(SECTOR), 0, "nothing ever launches")
	assert_eq(r.live_count(), 0)
	assert_null(EscortContainer.of(host), "no escort container was needed")


func test_a_non_breach_trigger_is_killed_in_the_same_call_as_before() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {SECTOR: {door_seconds = 0.5}})
	var r := _rig(host)
	_part(host, "WatchA").destroy()
	assert_eq(r.pending(SECTOR), 1, "precondition: a queued launch")
	_part(host, "Sector").destroy()
	assert_true(r.is_dead(SECTOR), "dead in the same call")
	assert_false(r.is_breaching(SECTOR), "never breaching")
	assert_eq(r.pending(SECTOR), 0)
	_run(r, 2.0)
	assert_eq(r.launches(SECTOR), 0)


func test_surge_on_a_breaching_bay_returns_zero() -> void:
	var h = _world("open_space")
	var host := _breach_host(h.root)
	var r := _rig(host)
	_part(host, "Sector").destroy()
	assert_eq(r.surge(SECTOR, 3), 0, "a breaching bay takes no surge")
	assert_eq(r.pending(SECTOR), 1, "and queues nothing: only the breach itself waits")
	_run(r, 1.0)
	assert_eq(r.live_count(), 2, "only the breach's own count came out")


func test_a_breach_before_the_bays_phase_is_dropped_and_the_bay_dies() -> void:
	var h = _world("open_space")
	var host := _breach_host(h.root, {active_from_phase = &"later"})
	var driver := _driver(host)
	var r := _rig(host, 20, driver)
	_part(host, "Sector").destroy()
	assert_true(r.is_dead(SECTOR), "a loss before activation is dropped")
	assert_false(r.is_breaching(SECTOR))
	_part(host, "Other").destroy()
	assert_eq(driver.current_id(), &"later", "precondition: the phase is reached afterwards")
	_run(r, 2.0)
	assert_eq(r.launches(SECTOR), 0, "and nothing launches later")


# ── Hangar options (Phase 18 t1, docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.1 / §4.1) ─────
# What the Carrier's hangars need of the launcher, all opt-in: every row above runs with the defaults and is unchanged. Rows whose outcome depends on
# the mode (Assault limit, a level route's inactive launcher) run in both harnesses.

const OPENING := BossReinforcements.Door.OPENING
const OPEN := BossReinforcements.Door.OPEN
const CLOSED := BossReinforcements.Door.CLOSED


func _at(h) -> Vector2:
	return HOST_AT_ASSAULT if h.is_assault else HOST_AT_OPEN


## A PERIODIC hangar that waits for room: first at 0.5 s, then every 2 s, 0.1 s of doors, 1 escort per launch.
func _waiting(extra: Dictionary = {}) -> Dictionary:
	var props := {first_delay = 0.5, period = 2.0, door_seconds = 0.1, count = 1, assault_count = 1, wait_for_room = true}
	props.merge(extra, true)
	return props


## Ticks [param r] until the doors of [param id] leave CLOSED, at most [param seconds]. Returns the ticks it took, or -1.
func _until_open(r: BossReinforcements, id: StringName, seconds: float) -> int:
	for i in _ticks(seconds):
		r.tick(DT, true)
		if r.door(id) != CLOSED:
			return i + 1
	return -1


## Builds plain Swarm Drones for a cue; [0] counts the calls, [1] lists the mouths it was given. [param skip]: this call (0-based) returns null.
func _maker(calls: Array, skip: int = -1) -> Callable:
	return func(mouth: Vector2) -> Node2D:
		calls.append(mouth)
		return null if calls.size() - 1 == skip else SWARM.instantiate() as Node2D


func test_wait_for_room_keeps_the_doors_shut_at_the_cap_and_opens_the_tick_after_an_escort_is_gone() -> void:
	for mode in MODES:
		var h = _world(mode)
		var host := _host(h.root, {HANGAR: _waiting()}, _at(h))
		var r := _rig(host, 1)
		_run(r, 0.7)
		assert_eq(r.live_count(), 1, "%s: precondition: at the cap" % mode)
		var opened: Array = []
		r.door_changed.connect(func(_id: StringName, open: bool) -> void: opened.append(open))
		_run(r, 6.0)
		assert_eq(opened, [], "%s: the doors stay shut at the cap" % mode)
		assert_eq([r.skipped(HANGAR), r.pending(HANGAR)], [0, 0], "%s: nothing skipped, nothing queued" % mode)
		(r.escorts()[0] as Node).queue_free()
		r.tick(DT, true)
		assert_eq(r.door(HANGAR), OPENING, "%s: the doors open on the tick after the escort is gone" % mode)
		_run(r, 0.2)
		assert_eq(r.launches(HANGAR), 2, mode)

	# Control: the default bay skips at the cap and keeps its beat (due at 0.5, 2.5, 4.5, 6.5 s).
	var h2 = _world("open_space")
	var plain := _host(h2.root, {HANGAR: _waiting({wait_for_room = false})})
	var r2 := _rig(plain, 1)
	_run(r2, 6.0)
	assert_eq([r2.launches(HANGAR), r2.skipped(HANGAR)], [1, 2], "control: skipped at 2.5 and 4.5 s")
	(r2.escorts()[0] as Node).queue_free()
	r2.tick(DT, true)
	assert_eq(r2.door(HANGAR), CLOSED, "control: room alone opens nothing before the next beat")


func test_the_next_due_is_the_opening_plus_a_period_whatever_opened_the_doors() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {HANGAR: _waiting({watch_ids = [&"watch_a"] as Array[StringName], loss_count = 2})})
	var r := _rig(host)
	assert_almost_eq(r.due(HANGAR), 0.5, 1e-6, "the first due is first_delay")
	assert_eq(_until_open(r, HANGAR, 1.0), _ticks(0.5), "opened by the clock")
	assert_almost_eq(r.due(HANGAR), 2.5, 1e-4, "due = that opening + period")
	_run(r, 1.0)
	r.surge(HANGAR, 1)
	r.tick(DT, true)
	assert_eq(r.door(HANGAR), OPENING, "precondition: the surge opens")
	assert_almost_eq(r.due(HANGAR), r.clock(HANGAR) + 2.0, 1e-6, "a surge moves due to its own opening + period")
	_run(r, 1.0)
	_part(host, "WatchA").destroy()
	r.tick(DT, true)
	assert_eq(r.door(HANGAR), OPENING, "precondition: the loss launch opens")
	assert_almost_eq(r.due(HANGAR), r.clock(HANGAR) + 2.0, 1e-6, "and so does a loss launch")
	assert_eq(_until_open(r, HANGAR, 0.1), 1, "sanity: still open")
	_run(r, 0.2)
	assert_eq(_until_open(r, HANGAR, 3.0) + _ticks(0.2) + 1, _ticks(2.0), "the clock's next opening comes exactly a period later")


func test_set_tempo_scales_only_openings_after_it_and_lifts_both_caps() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {HANGAR: _waiting({live_cap = 1})})
	var r := _rig(host, 1)
	_run(r, 0.7)
	assert_almost_eq(r.due(HANGAR), 2.5, 1e-4, "precondition")
	r.set_tempo(0.5, 1)
	assert_almost_eq(r.due(HANGAR), 2.5, 1e-4, "a due already set does not move")
	_run(r, 2.0)
	assert_eq(r.live_count(), 2, "the bonus lifts the total cap and the bay's own cap by 1")
	assert_almost_eq(r.due(HANGAR), 3.5, 1e-4, "the next opening waits half a period")
	_run(r, 2.0)
	assert_eq(r.live_count(), 2, "and not by more than 1")
	r.set_tempo(1.0, 0)
	(r.escorts()[0] as Node).queue_free()
	_run(r, 0.5)
	assert_eq(r.door(HANGAR), CLOSED, "bonus gone: one escort is a full bay again")
	assert_eq(r.live_count(), 1)


func test_a_bays_own_cap_under_a_larger_total_and_the_total_over_two_bays() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {HANGAR: _waiting({live_cap = 2, count = 3}), SECTOR: _waiting({trigger = ReinforcementBay.Trigger.PERIODIC, count = 3})})
	var r := _rig(host, 3)
	_run(r, 0.7)
	assert_eq(r.children_of(HANGAR).size(), 2, "live_cap 2 clamps a launch of 3")
	assert_eq(r.children_of(SECTOR).size(), 1, "the total cap 3 leaves the other bay 1")
	assert_eq(r.live_count(), 3)
	_run(r, 4.0)
	assert_eq(r.live_count(), 3, "both wait")
	assert_eq(r.skipped(HANGAR) + r.skipped(SECTOR), 0)
	r.children_of(SECTOR)[0].queue_free()
	_run(r, 0.3)
	assert_eq([r.children_of(HANGAR).size(), r.children_of(SECTOR).size()], [2, 1], "the full bay does not take the room; the other one does")


func test_finish_cycle_lets_a_cycle_under_way_run_out_while_inactive() -> void:
	for mode in MODES:
		var h = _world(mode)
		var host := _host(h.root, {HANGAR: _waiting({door_seconds = 0.5, open_hold_seconds = 0.4, finish_cycle = true})}, _at(h))
		var r := _rig(host)
		_run(r, 0.7)
		assert_eq(r.door(HANGAR), OPENING, "%s: precondition: mid-OPENING" % mode)
		var clock := r.clock(HANGAR)
		_run(r, 0.4, false)
		assert_eq(r.launches(HANGAR), 1, "%s: the launch still comes out" % mode)
		assert_eq(r.door(HANGAR), OPEN, "%s: and the doors hold" % mode)
		_run(r, 0.4, false)
		assert_eq(r.door(HANGAR), CLOSED, "%s: then close" % mode)
		r.surge(HANGAR, 1)
		_run(r, 5.0, false)
		assert_eq([r.launches(HANGAR), r.pending(HANGAR)], [1, 1], "%s: nothing new opens while inactive, not even a queued launch" % mode)
		assert_eq(r.clock(HANGAR), clock, "%s: the clock stood still" % mode)

		var plain := _host(h.root, {HANGAR: _waiting({door_seconds = 0.5})}, _at(h) + Vector2(0.0, 200.0))
		var r2 := _rig(plain)
		_run(r2, 0.7)
		r2.tick(DT, false)
		assert_eq([r2.door(HANGAR), r2.pending(HANGAR)], [CLOSED, 1], "%s: control: closed and back in the queue" % mode)


func test_loss_count_queues_one_launch_per_watched_loss_on_a_periodic_bay() -> void:
	var h = _world("open_space")
	var watch: Array[StringName] = [&"watch_a", &"watch_b"]
	var host := _host(h.root, {HANGAR: _waiting({first_delay = NEVER, watch_ids = watch, loss_count = 3, count = 1})})
	var r := _rig(host)
	_part(host, "Other").destroy()
	assert_eq(r.pending(HANGAR), 0, "an unwatched loss queues nothing")
	_part(host, "WatchA").destroy()
	assert_eq(r.pending(HANGAR), 1, "a watched one queues one launch")
	_run(r, 0.3)
	assert_eq(r.children_of(HANGAR).size(), 3, "of loss_count escorts, not count")
	_part(host, "Hangar").destroy()
	_part(host, "WatchB").destroy()
	assert_eq(r.pending(HANGAR), 0, "none after the bay's own part died")
	_run(r, 1.0)
	assert_eq(r.launches(HANGAR), 1)

	var off := _host(h.root, {HANGAR: _waiting({first_delay = NEVER, watch_ids = watch})}, Vector2(-400.0, 0.0))
	var r2 := _rig(off)
	_part(off, "WatchA").destroy()
	assert_eq(r2.pending(HANGAR), 0, "control: loss_count 0 (the default) watches nothing")

	var both := _host(h.root, {SECTOR: {loss_count = 1}}, Vector2(-400.0, 400.0))
	var r3 := _rig(both)
	_part(both, "WatchA").destroy()
	assert_eq(r3.pending(SECTOR), 2, "on an ON_SECTOR_LOSS bay it is a launch on top of the trigger's own")

	var late := _host(h.root, {HANGAR: _waiting({watch_ids = watch, loss_count = 1, active_from_phase = &"later"})}, Vector2(400.0, 400.0))
	var r4 := _rig(late, 20, _driver(late))
	_part(late, "WatchA").destroy()
	assert_eq(r4.pending(HANGAR), 0, "a loss before the bay's phase queues nothing, like every trigger")


func test_a_loss_during_a_breach_adds_no_second_launch() -> void:
	var h = _world("open_space")
	var host := _breach_host(h.root, {loss_count = 2})
	var r := _rig(host)
	_part(host, "Sector").destroy()
	_part(host, "WatchA").destroy()
	assert_eq(r.pending(SECTOR), 1, "only the breach waits")
	assert_false(r.cue_launch(SECTOR, 1, 0.0, _maker([])), "and a breaching wreck takes no cue")
	_run(r, 3.0)
	assert_eq([r.launches(SECTOR), r.live_count()], [1, 2], "one chance, its own count")
	assert_true(r.is_dead(SECTOR))


func test_a_destroyed_hangar_launches_nothing_more_whatever_state_its_doors_were_in() -> void:
	var h = _world("open_space")
	var states := ["closed", "opening", "queued", "cue_opening", "cue_between"]
	for k in states.size():
		var state: String = states[k]
		var host := _host(h.root, {HANGAR: _waiting({door_seconds = 0.5, open_hold_seconds = 0.5})}, Vector2(0.0, 300.0 * k))
		var r := _rig(host)
		var calls: Array = []
		match state:
			"closed":
				_run(r, 0.4)
				assert_eq(r.door(HANGAR), CLOSED, "precondition: due next, still shut")
			"opening":
				_run(r, 0.9)
				assert_eq(r.door(HANGAR), OPENING, "precondition")
			"queued":
				r.surge(HANGAR, 1)
				assert_eq(r.pending(HANGAR), 1, "precondition")
			"cue_opening":
				assert_true(r.cue_launch(HANGAR, 2, 0.5, _maker(calls)))
				_run(r, 0.5)
				assert_eq([r.door(HANGAR), calls.size()], [OPENING, 0], "precondition: the tick before the first child")
			"cue_between":
				assert_true(r.cue_launch(HANGAR, 3, 0.5, _maker(calls)))
				_run(r, 0.7)
				assert_eq([r.door(HANGAR), calls.size()], [OPEN, 1], "precondition: one child out, two to come")
		var out := r.live_count()
		_part(host, "Hangar").destroy()
		assert_true(r.is_dead(HANGAR), state)
		assert_false(r.is_cue_cycle(HANGAR), "%s: a wreck runs no cue" % state)
		assert_false(r.cue_launch(HANGAR, 1, 0.0, _maker(calls)), "%s: a wreck takes no cue" % state)
		r.hold_open(HANGAR)
		assert_eq(r.pull_forward(), &"", "%s: nor a pull" % state)
		_run(r, 5.0)
		assert_eq(r.live_count(), out, "%s: nothing more comes out" % state)
		assert_eq(calls.size(), out, "%s: nothing more is built" % state)
		assert_eq(r.door(HANGAR), CLOSED, state)
		assert_eq(_light(host, "Hangar").get_state(), StateLight.State.OFF, "%s: the wreck's light stays out" % state)


func test_a_cue_child_whose_own_building_ends_the_cue_is_freed_unseen() -> void:
	var h = _world("open_space")
	for how in ["part destroyed", "bay sealed"]:
		var host := _host(h.root, {HANGAR: _waiting({first_delay = NEVER, open_hold_seconds = 0.5})}, Vector2(400.0, 0.0 if how == "bay sealed" else 300.0))
		var r := _rig(host)
		var made: Array = []
		var announced: Array = []
		var on_escort := func(e: Node, _b: Node) -> void: announced.append(e)
		EventBus.boss_escort_spawned.connect(on_escort)
		var make := func(_mouth: Vector2) -> Node2D:
			made.append(SWARM.instantiate())
			if how == "bay sealed":
				r.seal_cue_bays()
			else:
				_part(host, "Hangar").destroy()
			return made[0]
		assert_true(r.cue_launch(HANGAR, 3, 0.0, make))
		_run(r, 2.0)
		EventBus.boss_escort_spawned.disconnect(on_escort)
		assert_eq(made.size(), 1, "%s: no further child is built" % how)
		assert_false(is_instance_valid(made[0]), "%s: the one just built is freed, not leaked" % how)
		assert_eq([announced.size(), r.live_count(), r.launches(HANGAR)], [0, 0, 0], "%s: and never announced or counted" % how)
		assert_eq([r.door(HANGAR), r.is_cue_cycle(HANGAR), r.is_dead(HANGAR)], [CLOSED, false, how == "part destroyed"], "%s: what the callback did stands" % how)
		if how == "bay sealed":
			assert_false(_part(host, "Hangar").is_vulnerable(), "locked again")


func test_a_part_lost_mid_cue_on_a_breach_bay_still_breaches_normally() -> void:
	var h = _world("open_space")
	for ticks_in in [0.3, 0.7]:
		var host := _breach_host(h.root, {payload_scene = FIGHTER, open_hold_seconds = 0.5}, Vector2(400.0, 1000.0 * ticks_in))
		var r := _rig(host)
		var calls: Array = []
		assert_true(r.cue_launch(SECTOR, 3, 0.4, _maker(calls)))
		_run(r, ticks_in)
		var out := calls.size()
		assert_eq(out, 0 if ticks_in < 0.5 else 1, "precondition: mid-OPENING, then between two children")
		_part(host, "Sector").destroy()
		assert_eq([r.is_breaching(SECTOR), r.is_cue_cycle(SECTOR)], [true, false], "the breach replaces the cue")
		_run(r, 3.0)
		assert_eq(calls.size(), out, "no cue child comes out of the wreck")
		var fighters := r.children_of(SECTOR).filter(func(e: Node) -> bool: return e.scene_file_path == FIGHTER.resource_path)
		assert_eq(fighters.size(), 2, "the breach's own count of its own payload")
		assert_true(r.is_dead(SECTOR))


func test_the_launch_after_a_cue_is_a_normal_one() -> void:
	var h = _world("open_space")
	for sealed in [false, true]:
		var host := _host(h.root, {HANGAR: _waiting({first_delay = NEVER, payload_scene = FIGHTER, count = 2})}, Vector2(400.0, 300.0 if sealed else 0.0))
		var r := _rig(host)
		var calls: Array = []
		assert_true(r.cue_launch(HANGAR, 2, 0.5, _maker(calls)))
		_run(r, 0.3)
		assert_eq(calls.size(), 1, "precondition: one out, one to come")
		if sealed:
			r.seal_cue_bays()
			assert_eq([r.door(HANGAR), r.is_cue_cycle(HANGAR)], [CLOSED, false], "sealed between two children")
		else:
			_run(r, 1.0)
		var out := calls.size()
		assert_eq(out, 1 if sealed else 2)
		r.surge(HANGAR, 2)
		_run(r, 1.0)
		assert_eq(calls.size(), out, "sealed %s: no more cue children" % sealed)
		var fighters := r.children_of(HANGAR).filter(func(e: Node) -> bool: return e.scene_file_path == FIGHTER.resource_path)
		assert_eq(fighters.size(), 2, "sealed %s: the payload, at the surge's count" % sealed)
		assert_eq(r.launches(HANGAR), 2, "sealed %s: one cue, one surge" % sealed)


func test_a_surge_and_a_loss_launch_on_a_full_waiting_bay_are_skipped() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {HANGAR: _waiting({live_cap = 1, watch_ids = [&"watch_a"] as Array[StringName], loss_count = 2})})
	var r := _rig(host)
	_run(r, 0.7)
	assert_eq(r.children_of(HANGAR).size(), 1, "precondition: the bay is full")
	var due := r.due(HANGAR)
	r.surge(HANGAR, 2)
	_run(r, 0.1)
	assert_eq([r.skipped(HANGAR), r.pending(HANGAR), r.door(HANGAR)], [1, 0, CLOSED], "the surge is skipped, the doors stay shut")
	_part(host, "WatchA").destroy()
	_run(r, 0.1)
	assert_eq([r.skipped(HANGAR), r.pending(HANGAR), r.door(HANGAR)], [2, 0, CLOSED], "and so is the loss launch")
	assert_eq(r.due(HANGAR), due, "a skipped launch does not move due")


func test_a_cue_is_refused_only_by_moving_doors_not_by_a_queued_launch() -> void:
	for mode in MODES:
		var h = _world(mode)
		var host := _host(h.root, {HANGAR: _waiting({first_delay = NEVER, open_hold_seconds = 0.3})}, _at(h))
		var r := _rig(host)
		var calls: Array = []
		r.surge(HANGAR, 1)
		_run(r, 1.0, false)
		assert_eq([r.pending(HANGAR), r.door(HANGAR)], [1, CLOSED], "%s: precondition: a launch queued behind an inactive launcher" % mode)
		assert_false(r.cue_launch(&"nowhere", 1, 0.0, _maker(calls)), "%s: unknown bay" % mode)
		assert_false(r.cue_launch(HANGAR, 0, 0.0, _maker(calls)), "%s: count 0" % mode)
		assert_eq(r.door(HANGAR), CLOSED, "%s: a refusal opens nothing" % mode)
		assert_true(r.cue_launch(HANGAR, 1, 0.0, _maker(calls)), "%s: the queue does not make the bay busy" % mode)
		assert_true(r.is_cue_cycle(HANGAR), mode)
		assert_false(r.cue_launch(HANGAR, 1, 0.0, _maker(calls)), "%s: refused while OPENING" % mode)
		_run(r, 0.2, false)
		assert_eq([r.door(HANGAR), calls.size()], [OPEN, 1], "%s: the cue runs on an inactive launcher" % mode)
		assert_false(r.cue_launch(HANGAR, 1, 0.0, _maker(calls)), "%s: refused while OPEN" % mode)
		_run(r, 1.0, false)
		assert_eq([r.door(HANGAR), r.is_cue_cycle(HANGAR)], [CLOSED, false], "%s: the cue's cycle is over" % mode)
		assert_eq([r.live_count(), r.pending(HANGAR)], [1, 1], "%s: the queued launch still waits behind it" % mode)


## Release ticks, counted from the cue's own tick: the launcher's tick right after the call does not advance the doors.
func test_cue_children_come_out_spaced_and_the_doors_hold_after_the_last() -> void:
	# spacing -> ticks between two children
	for row in [[0.0, 1], [0.5, 30], [3.0, 180]]:
		var h = _world("open_space")
		var host := _host(h.root, {HANGAR: _waiting({first_delay = NEVER, door_seconds = 0.5, open_hold_seconds = 1.0})})
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var r := BossReinforcements.new(host, host.get_node("ModularHull") as ModularHull, null, rng, &"cue_group", 20, BOOST_SPEED, BOOST_SECONDS)
		var state := rng.state
		var calls: Array = []
		var at: Array[int] = []
		var closed := [-1]
		var tick := [0]
		r.launched.connect(func(id: StringName, out: Array) -> void:
			assert_eq([id, out.size()], [HANGAR, 1], "each child is announced by `launched` on its own")
			at.append(tick[0]))
		r.door_changed.connect(func(_id: StringName, open: bool) -> void:
			if not open:
				closed[0] = tick[0])
		assert_true(r.cue_launch(HANGAR, 3, row[0], _maker(calls)))
		for i in _ticks(9.0):
			tick[0] = i
			r.tick(DT, true)
		var first := _ticks(0.5)
		var gap: int = row[1]
		assert_eq(at, [first, first + gap, first + 2 * gap] as Array[int], "spacing %.1f: door_seconds after the cue's tick, then spaced" % row[0])
		assert_eq(closed[0], first + 2 * gap + _ticks(1.0), "spacing %.1f: open_hold_seconds after the last, never closed in between" % row[0])
		assert_eq(rng.state, state, "spacing %.1f: no random draw" % row[0])
		assert_eq(r.launches(HANGAR), 1, "one cue cycle is one launch")


func test_a_cue_child_gets_an_escorts_place_but_not_its_orders() -> void:
	for mode in MODES:
		var h = _world(mode)
		# Everything a cue ignores: both caps full, the Assault limit reached, a payload that is not what comes out.
		var host := _host(h.root, {HANGAR: _waiting({first_delay = NEVER, live_cap = 0, assault_launch_limit = 0, payload_scene = FIGHTER})}, _at(h))
		var r := _rig(host, 0)
		var due := r.due(HANGAR)
		var announced: Array = []
		var orphans: Array = []
		var on_escort := func(e: Node, b: Node) -> void: announced.append([e, b])
		var on_orphan := func(e: Node) -> void: orphans.append(e)
		EventBus.boss_escort_spawned.connect(on_escort)
		EventBus.enemy_spawned_orphan.connect(on_orphan)
		var calls: Array = []
		assert_true(r.cue_launch(HANGAR, 3, 0.0, _maker(calls, 1)), mode)
		_run(r, 0.5)
		EventBus.boss_escort_spawned.disconnect(on_escort)
		EventBus.enemy_spawned_orphan.disconnect(on_orphan)
		assert_eq(calls.size(), 3, "%s: a null child still uses up its turn" % mode)
		var kids := r.children_of(HANGAR)
		assert_eq(kids.size(), 2, "%s: two of three came out" % mode)
		assert_eq(orphans.size(), 0, "%s: never an orphan" % mode)
		assert_eq(announced.size(), 2, "%s: each announced once as a boss escort" % mode)
		assert_eq(r.due(HANGAR), due, "%s: a cue leaves due alone" % mode)
		var mouth := (host.get_node("Modules/Hangar/Bay") as ReinforcementBay).mouth_position()
		for i in kids.size():
			var kid := kids[i] as BaseEnemy
			assert_eq(kid.scene_file_path, SWARM.resource_path, "%s: the caller's ship, not the payload" % mode)
			assert_eq(kid.get_parent(), EscortContainer.of(host), "%s: in the escort container" % mode)
			assert_lt(kid.global_position.distance_to(mouth), 0.01, "%s: at the mouth" % mode)
			assert_eq(calls[0], mouth, "%s: the builder is told the mouth" % mode)
			assert_true(kid.is_in_group(StringName("fixture_boss_%d" % host.get_instance_id())), "%s: in the owner group" % mode)
			assert_true(kid.get_collision_exceptions().has(host) and host.get_collision_exceptions().has(kid), "%s: exceptions both ways" % mode)
			assert_eq(announced[i], [kid, host], mode)
			assert_false(kid.get_node("Brain").get(&"start_engaged"), "%s: start_engaged is the caller's" % mode)
			assert_eq(int(kid.get_node("Brain").get(&"rng_seed")), 0, "%s: so is the seed" % mode)
			assert_null(kid.get(&"squad"), "%s: and the squad" % mode)
			assert_false((kid.get_node("EnemyMover") as EnemyMover).is_boosting(), "%s: and any push" % mode)


func test_seal_cue_bays_shuts_a_cue_mid_opening_and_leaves_other_cycles_alone() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {HANGAR: _waiting({first_delay = NEVER, door_seconds = 0.5}), SECTOR: {door_seconds = 0.5}})
	_light(host, "Hangar").set_state(StateLight.State.SHIELDED)
	var r := _rig(host)
	var calls: Array = []
	r.surge(SECTOR, 1)
	assert_true(r.cue_launch(HANGAR, 2, 0.1, _maker(calls)))
	_run(r, 0.3)
	assert_true(_part(host, "Hangar").is_vulnerable(), "precondition: a cue opens the part like any launch")
	assert_eq(_light(host, "Hangar").get_state(), StateLight.State.CHARGING, "precondition: and lights it")
	r.seal_cue_bays()
	assert_eq([r.door(HANGAR), r.is_cue_cycle(HANGAR)], [CLOSED, false], "shut at once")
	assert_false(_part(host, "Hangar").is_vulnerable(), "locked again")
	assert_eq(_light(host, "Hangar").get_state(), StateLight.State.SHIELDED, "the light is back to what it showed")
	assert_eq(r.door(SECTOR), OPENING, "a launch that is not a cue is not touched")
	_run(r, 2.0)
	assert_eq(calls.size(), 0, "nothing comes out")
	assert_eq([r.launches(HANGAR), r.launches(SECTOR)], [0, 1])
	assert_true(r.cue_launch(HANGAR, 1, 0.0, _maker(calls)), "the bay takes the next cue")


func test_pull_forward_brings_the_earliest_waiting_bay_with_room_up_to_the_clock() -> void:
	var h = _world("open_space")
	var periodic := ReinforcementBay.Trigger.PERIODIC
	var host := _host(h.root, {HANGAR: _waiting({first_delay = 9.0, live_cap = 1}), SECTOR: _waiting({trigger = periodic, first_delay = 6.0})})
	var r := _rig(host)
	_run(r, 1.0)
	assert_eq(r.pull_forward(), SECTOR, "the earliest due")
	assert_almost_eq(r.due(SECTOR), r.clock(SECTOR), 1e-6)
	assert_almost_eq(r.due(HANGAR), 9.0, 1e-6, "one bay per call")
	r.tick(DT, true)
	assert_eq(r.door(SECTOR), OPENING, "it opens on the next tick, with its usual telegraph")
	assert_eq(r.pull_forward(), HANGAR, "a bay with moving doors is passed over")
	_run(r, 0.3)
	assert_eq(r.children_of(HANGAR).size(), 1, "precondition: the hangar is full now")
	assert_eq(r.pull_forward(), SECTOR, "a full bay is passed over, though it is due first or at the same time")

	var plain := _host(h.root, {HANGAR: _waiting({wait_for_room = false})}, Vector2(-400.0, 0.0))
	assert_eq(_rig(plain).pull_forward(), &"", "only a waiting bay can be pulled")
	var spent := _host(h.root, {HANGAR: _waiting({live_cap = 0})}, Vector2(-400.0, 400.0))
	assert_eq(_rig(spent).pull_forward(), &"", "none with room: nothing")


func test_the_assault_limit_stops_a_waiting_bay_and_its_pull() -> void:
	for mode in MODES:
		var h = _world(mode)
		var host := _host(h.root, {HANGAR: _waiting({assault_launch_limit = 1})}, _at(h))
		var r := _rig(host)
		_run(r, 5.0)
		assert_eq(r.launches(HANGAR), 1 if h.is_assault else 3, "%s: one launch per Assault life, every period in Open Space" % mode)
		assert_eq(r.pull_forward(), &"" if h.is_assault else HANGAR, "%s: a spent bay is not pulled" % mode)
		assert_eq(r.skipped(HANGAR), 0, mode)


func test_outward_from_part_launches_sideways_off_the_hulls_axis() -> void:
	var h = _world("open_space")
	for from_part in [false, true]:
		var host := _host(h.root, {HANGAR: {outward_from_part = from_part, door_seconds = 0.1}}, Vector2(400.0, 0.0))
		var bay := host.get_node("Modules/Hangar/Bay") as ReinforcementBay
		# The part sits at (-80, 0), its mouth 40 px above it.
		var want := Vector2(0.0, -1.0) if from_part else Vector2(-80.0, -40.0).normalized()
		assert_almost_eq(bay.launch_direction(), want, Vector2(1e-5, 1e-5), "outward_from_part %s" % from_part)
		var r := _rig(host)
		r.surge(HANGAR, 1)
		_run(r, 0.2)
		var pushed: Vector2 = (r.escorts()[0].get_node("EnemyMover") as EnemyMover).get("_boost_velocity")
		assert_almost_eq(pushed.normalized(), want, Vector2(1e-5, 1e-5), "and the escort is pushed that way")


func test_hold_open_and_door_progress() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {HANGAR: _waiting({door_seconds = 0.5, open_hold_seconds = 0.4})})
	var r := _rig(host)
	assert_eq([r.door_progress(HANGAR), r.door_progress(&"nowhere")], [0.0, 0.0], "shut")
	r.hold_open(HANGAR)
	assert_eq([r.door(HANGAR), r.door_progress(HANGAR)], [OPEN, 1.0], "open at once")
	assert_true(_part(host, "Hangar").is_vulnerable(), "and hittable")
	_run(r, 0.3)
	r.hold_open(HANGAR)
	_run(r, 0.3)
	assert_eq(r.door(HANGAR), OPEN, "a second call restarts the hold")
	_run(r, 0.1)
	assert_eq(r.door(HANGAR), CLOSED, "for open_hold_seconds")
	assert_false(_part(host, "Hangar").is_vulnerable())
	assert_eq([r.launches(HANGAR), r.skipped(HANGAR), r.live_count()], [0, 0, 0], "no launch")
	assert_almost_eq(r.due(HANGAR), 0.5, 1e-6, "the schedule is not touched")
	# The clock is past due now: the doors open by themselves.
	assert_gt(_until_open(r, HANGAR, 0.2), 0, "precondition")
	_run(r, 0.25)
	assert_almost_eq(r.door_progress(HANGAR), 0.5, 1e-3, "half way through OPENING")
	r.hold_open(HANGAR)
	assert_eq(r.door(HANGAR), OPENING, "hold_open() never eats a launch that is on its way")


func test_doors_without_a_door_time_still_launch_only_for_a_launch() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {HANGAR: _waiting({door_seconds = 0.0, open_hold_seconds = 0.2})})
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var r := BossReinforcements.new(host, host.get_node("ModularHull") as ModularHull, null, rng, &"zero_group", 20, BOOST_SPEED, BOOST_SECONDS)
	var state := rng.state
	r.hold_open(HANGAR)
	assert_eq([r.live_count(), r.launches(HANGAR), r.skipped(HANGAR)], [0, 0, 0], "hold_open() launches nothing")
	_run(r, 0.3)
	var calls: Array = []
	assert_true(r.cue_launch(HANGAR, 1, 0.0, _maker(calls)))
	assert_eq(calls.size(), 0, "a cue never releases inside the call")
	r.tick(DT, true)
	r.tick(DT, true)
	assert_eq(calls.size(), 1, "but on the first tick that moves the doors")
	assert_eq(rng.state, state, "neither draws")
	assert_almost_eq(r.due(HANGAR), 0.5, 1e-6, "neither moves due")


func test_linger_keeps_the_escort_container_past_the_host() -> void:
	_scale_clock()
	var h = _world("open_space")
	var boxes: Array = []
	for lingers in [true, false]:
		var host := _host(h.root, {HANGAR: {door_seconds = 0.1}}, Vector2(400.0, 0.0 if lingers else 400.0))
		EscortContainer.linger(host, 0.2)
		assert_null(EscortContainer.of(host), "no container yet: linger() makes none")
		var r := _rig(host)
		r.surge(HANGAR, 1)
		_run(r, 0.2)
		var box := EscortContainer.of(host)
		if lingers:
			EscortContainer.linger(host, 5.0)
			EscortContainer.linger(host, 0.2)
			EscortContainer.linger(host, 0.0)
		await wait_physics_frames(20)
		assert_true(is_instance_valid(box), "the time runs from the host's end, not from the call")
		host.queue_free()
		await wait_physics_frames(3)
		boxes.append(box)
		assert_eq(is_instance_valid(box), lingers, "outlives the host only with linger()")
	var next := _host(h.root, {HANGAR: {door_seconds = 0.1}}, Vector2(400.0, -400.0))
	assert_null(EscortContainer.of(next), "a lingering container belongs to nobody else")
	await wait_physics_frames(15)
	assert_false(is_instance_valid(boxes[0]), "and goes when its time is up (0.2 s, the last time given)")


func test_a_lingering_container_goes_with_the_level() -> void:
	var h = _world("open_space")
	var host := _host(h.root, {HANGAR: {door_seconds = 0.1}})
	var r := _rig(host)
	r.surge(HANGAR, 1)
	_run(r, 0.2)
	var box := EscortContainer.of(host)
	EscortContainer.linger(host, 60.0)
	h.root.remove_child(box)
	h.root.remove_child(host)
	host.free()
	await wait_physics_frames(3)
	assert_false(is_instance_valid(box), "outside the tree its timer cannot run: freed at once")


func test_a_lingering_container_survives_no_teardown_order_with_an_error() -> void:
	# The whole level freed with both in it: the container leaves the tree before the host does.
	var level := Node2D.new()
	add_child(level)
	var host := _host(level, {HANGAR: {door_seconds = 0.1}})
	var r := _rig(host)
	r.surge(HANGAR, 1)
	_run(r, 0.2)
	var box := EscortContainer.of(host)
	EscortContainer.linger(host, 60.0)
	level.queue_free()
	await wait_physics_frames(3)
	assert_false(is_instance_valid(box), "gone with the level")

	# The container freed first (both shipped bosses free theirs in `_finish_death()`), then the host.
	var h = _world("open_space")
	var host2 := _host(h.root, {HANGAR: {door_seconds = 0.1}})
	var r2 := _rig(host2)
	r2.surge(HANGAR, 1)
	_run(r2, 0.2)
	EscortContainer.linger(host2, 60.0)
	EscortContainer.of(host2).free()
	host2.queue_free()
	await wait_physics_frames(3)
	assert_false(is_instance_valid(host2))
	assert_engine_error_count(0, "neither order raises an engine error")
	assert_push_error_count(0)
