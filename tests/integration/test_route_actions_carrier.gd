## INTENT tests for Phase 15 t17 (docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.18; task plan
## docs/plans/cmxw5vw4k003npk2xrkr94z1f/3-plan.md): the Carrier's `launch` / `battery` / `bow_cannon` / `pulse_ring` route actions.
## A launch cue opens a hangar's doors and, exactly `door_open_seconds` later, releases its drones at that hangar's `Mouth`, each on the
## named `RouteLaunchPath` route (mirrored for the starboard hangar), seeded from the carrier's seed; a wrecked hangar launches nothing;
## a battery / bow cue fires only its own part; the pulse ring takes its gap from the cue (no draw) and ends on the route's end; the same
## script gives the same drones, doors, ring and rounds.
##
## Hand-ticked at dt = 1/64 on the real scenes in an Assault harness (view (0, 0)-(1280, 720), camera physics off), the carrier spawned
## through a real `WaveManager` (`spawn_now()`), its follower's physics off; every launched drone's follower is switched off on its
## `launched` signal and hand-ticked from the next tick on. No real physics: rounds stay where they were released.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const CARRIER_PATH := "res://assault/scenes/enemies/carrier/carrier.tscn"
const CONFIG_PATH := "res://assault/scenes/enemies/carrier/carrier_config.tres"
const ACTIONS_PATH := "res://assault/scenes/enemies/carrier/carrier_route_actions.gd"
const DRONE_PATH := "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn"
const DT := 1.0 / 64.0
const EPS := 1e-6
const SEED := 7171
const PORT := CarrierHangars.PORT
const STARBOARD := CarrierHangars.STARBOARD
const ROUTE_NAME := &"Drones"

## The carrier parks here, nose down (rotation 0: port = world +x, the bow at local +y).
const C := Vector2(400.0, 200.0)
## Inside the port battery's arc (rest 0, +-75), 400 px from the gun at C + (64, 40); outside the bow's (rest 90, +-35) and starboard's.
const PORT_SPOT := Vector2(810.4, 440.0)
## Straight below the bow (C + (0, 116)): outside both batteries' arcs.
const BOW_SPOT := Vector2(400.0, 650.0)

var _wm: WaveManager
var _roots: Array[Node] = []
## Per running test: every launched drone, its release tick, its origin (the mouth at release) and the hangar.
var _drones: Array = []
var _fresh: Array = []
var _tick := 0
var _door_log: Array = []  # [tick, id, door]
var _orphans := 0
var _escorts: Array = []  # [escort, boss]


func before_each() -> void:
	_drones.clear()
	_fresh.clear()
	_door_log.clear()
	_tick = 0
	_orphans = 0
	_escorts.clear()
	EventBus.enemy_spawned_orphan.connect(_on_orphan)
	EventBus.boss_escort_spawned.connect(_on_escort)


func after_each() -> void:
	if EventBus.enemy_spawned_orphan.is_connected(_on_orphan):
		EventBus.enemy_spawned_orphan.disconnect(_on_orphan)
	if EventBus.boss_escort_spawned.is_connected(_on_escort):
		EventBus.boss_escort_spawned.disconnect(_on_escort)
	_roots.clear()


func _on_orphan(_n: Node) -> void:
	_orphans += 1


func _on_escort(escort: Node, boss: Node) -> void:
	_escorts.append([escort, boss])


# --- fixtures ------------------------------------------------------------------------------------------------------------

func _world(player_at: Vector2 = Vector2(640.0, 680.0)) -> RefCounted:
	for r in _roots:
		if is_instance_valid(r):
			r.free()
	_roots.clear()
	_drones.clear()
	_fresh.clear()
	_door_log.clear()
	_tick = 0
	var h: RefCounted = HARNESS.assault()
	add_child_autofree(h.root)
	_roots.append(h.root)
	h.player.global_position = player_at
	(h.root.get_node("ArenaCamera") as ArenaCamera).set_physics_process(false)
	_wm = WaveManager.new()
	_wm.enemy_container = h.root
	h.root.add_child(_wm)
	_wm.set_physics_process(false)
	return h


func _cue(time: float, action: StringName, params: Dictionary = {}) -> RouteCue:
	var c := RouteCue.new()
	c.time = time
	c.action = action
	c.params = params
	return c


## `at` to `at` + (0, `length`) at `speed` px/s, facing its travel (down).
func _route(at: Vector2, cues: Array = [], speed := 1.0, length := 40.0) -> EnemyRoute:
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	c.add_point(at)
	c.add_point(at + Vector2(0.0, length))
	r.curve = c
	r.speed = speed
	r.cues.assign(cues)
	return r


## The drones' launch route, relative to the launch point: down and to the hull's port side.
func _launch_route() -> EnemyRoute:
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	c.add_point(Vector2.ZERO)
	c.add_point(Vector2(180.0, 240.0))
	r.curve = c
	r.speed = 150.0
	return r


func _carrier(cues: Array, at: Vector2 = C, speed := 1.0, length := 40.0, extra: Dictionary = {}) -> Carrier:
	var d := {"ship": {"scene": load(CARRIER_PATH)}, "route": _route(at, cues, speed, length), "rng_seed": SEED,
			"launch_routes": {ROUTE_NAME: _launch_route()}}
	d.merge(extra, true)
	var c := _wm.spawn_now(d) as Carrier
	assert_not_null(c, "spawned a carrier")
	if c == null:
		return null
	_follower(c).set_physics_process(false)
	c.hangars().launched.connect(_on_launched.bind(c))
	c.hangars().door_changed.connect(func(id: StringName, door: int) -> void: _door_log.append([_tick, id, door]))
	return c


func _on_launched(id: StringName, children: Array, c: Carrier) -> void:
	for child: Node2D in children:
		var f := _follower(child)
		if f != null:
			f.set_physics_process(false)
		_fresh.append({"drone": child, "tick": _tick, "origin": c.hangars().mouth_position(id), "id": id})


func _follower(e: Node) -> RouteFollower:
	return e.get_node_or_null(^"RouteFollower") as RouteFollower


func _actions(e: Node) -> RouteActions:
	return _follower(e).actions() as RouteActions


## One tick of the world: the carrier's follower, then every drone released before this tick, then this tick's releases join.
func _step(c: Carrier, after: Callable = Callable()) -> void:
	_tick += 1
	if is_instance_valid(c):
		_follower(c)._physics_process(DT)
	for d: Dictionary in _drones:
		var drone: Node2D = d["drone"]
		if is_instance_valid(drone) and _follower(drone) != null:
			_follower(drone)._physics_process(DT)
	_drones.append_array(_fresh)
	_fresh.clear()
	if after.is_valid():
		after.call()


func _run(c: Carrier, ticks: int, after: Callable = Callable()) -> void:
	for i in ticks:
		_step(c, after)


func _door_ticks(id: StringName, door: int) -> Array:
	var out := []
	for e: Array in _door_log:
		if e[1] == id and e[2] == door:
			out.append(e[0])
	return out


func _drones_of(id: StringName) -> Array:
	return _drones.filter(func(d: Dictionary) -> bool: return d["id"] == id)


func _count(fired: Array, part_id: StringName) -> int:
	var n := 0
	for f: Array in fired:
		if f[1] == part_id:
			n += 1
	return n


func _part(c: Carrier, id: StringName) -> EnemyModule:
	return c.modular_hull().module(id)


func _ticks(seconds: float) -> int:
	return int(ceilf(seconds / DT - 1e-6))


func _sample(route: EnemyRoute, t: float) -> Vector2:
	return RouteTimeline.new(route).sample(t).position


# --- describe -------------------------------------------------------------------------------------------------------------

func test_the_carrier_resolves_to_its_actions_file_and_describes_its_actions() -> void:
	var scene := load(CARRIER_PATH) as PackedScene
	assert_true(RouteActions.script_for_scene(scene) == load(ACTIONS_PATH), "carrier.tscn -> carrier_route_actions.gd")
	var d := RouteActions.describe_scene(scene)
	for action: StringName in [&"launch", &"battery", &"bow_cannon", &"pulse_ring"]:
		assert_true(d.has(action), "describes %s" % action)
		if d.has(action):
			assert_true(bool(d[action]["fires"]), "%s fires" % action)
			assert_false(bool(d[action]["needs_stop"]), "%s: no stop needed" % action)
			assert_false(bool(d[action]["ends_route"]), "%s: does not end the route" % action)
	var cfg := load(CONFIG_PATH) as CarrierConfig
	assert_almost_eq(float(d[&"launch"]["duration"]), cfg.door_open_seconds + float(cfg.assault_launch_count - 1) * 0.5, 1e-6)
	assert_almost_eq(float(d[&"launch"]["duration"]), 1.3, 1e-6)
	var bc := TurretMount.Variant.BURST_CANNON
	var burst := float(TurretMountScenes.export_of(bc, &"charge_seconds", 0.0)) \
			+ float(int(TurretMountScenes.export_of(bc, &"burst_count", 1)) - 1) * float(TurretMountScenes.export_of(bc, &"burst_gap", 0.0))
	assert_almost_eq(float(d[&"battery"]["duration"]),
			2.0 * (burst + 0.1) + float(TurretMountScenes.export_of(bc, &"cooldown_seconds", 0.0)), 1e-6)
	var hc := TurretMount.Variant.HEAVY_CANNON
	var shell := float(TurretMountScenes.export_of(hc, &"charge_seconds", 0.0)) \
			+ float(int(TurretMountScenes.export_of(hc, &"burst_count", 1)) - 1) * float(TurretMountScenes.export_of(hc, &"burst_gap", 0.0))
	assert_almost_eq(float(d[&"bow_cannon"]["duration"]), shell + 0.1, 1e-6)
	var ring_scene := load("res://assault/scenes/enemies/carrier/carrier_pulse_ring.tscn") as PackedScene
	var ring := ring_scene.instantiate() as EnergyRing
	assert_almost_eq(float(d[&"pulse_ring"]["duration"]),
			ring.telegraph_seconds + ring.max_radius / ring.ring_speed + ring.fade_seconds, 1e-6)
	ring.free()
	# L8's tail of a launch: the door telegraph + the last drone's spacing + its route.
	var acts: RefCounted = (load(ACTIONS_PATH) as GDScript).new()
	var lr := _launch_route()
	var total := RouteTimeline.new(lr).total_time()
	assert_almost_eq(float(acts.cue_tail(&"launch", {"route": ROUTE_NAME, "count": 3, "spacing": 0.5}, {ROUTE_NAME: lr})),
			0.8 + 2.0 * 0.5 + total, 1e-6)
	assert_eq(float(acts.cue_tail(&"launch", {"route": &"Missing"}, {ROUTE_NAME: lr})), 0.0, "no route, no tail")
	assert_eq(float(acts.cue_tail(&"battery", {}, {})), 0.0)
	# The core weapons (Phase 18 t7): one salvo of the bank with its rockets as the tail, one stern burst.
	var rb := TurretMount.Variant.ROCKET_BATTERY
	var rp := TurretMount.Variant.RAPID_PULSE
	for row in [[&"missiles", rb, &"salvo_count", &"salvo_gap", EnemyRocketScenes.max_time_of(EnemyRocket.Kind.PURSUIT)],
			[&"stern_gun", rp, &"burst_count", &"burst_gap", 0.0]]:
		assert_true(d.has(row[0]) and bool(d[row[0]]["fires"]), "describes %s" % row[0])
		var window := float(TurretMountScenes.export_of(row[1], &"charge_seconds", 0.0)) + 0.1 \
				+ float(int(TurretMountScenes.export_of(row[1], row[2], 1)) - 1) * float(TurretMountScenes.export_of(row[1], row[3], 0.0))
		assert_almost_eq(float(d[row[0]]["duration"]), window, 1e-6, "%s window" % row[0])
		assert_almost_eq(float(d[row[0]]["ordnance_tail"]), float(row[4]), 1e-6, "%s tail" % row[0])


# --- launch ---------------------------------------------------------------------------------------------------------------

func test_a_port_launch_opens_the_doors_then_releases_its_drones_onto_the_route_from_the_mouth() -> void:
	var h := _world()
	var c := _carrier([_cue(0.5, &"launch", {"hangar": "port", "count": 3, "route": ROUTE_NAME, "spacing": 0.5})], C, 40.0, 300.0)
	assert_almost_eq(c.rotation, 0.0, 1e-4, "precondition: nose down, port = world +x")
	var lr := _launch_route()
	var tracked := [0, 0.0]
	_run(c, _ticks(0.5 + 0.8 + 1.0 + 2.0) + 4, func() -> void:
		for d: Dictionary in _drones:
			var drone: Node2D = d["drone"]
			if _tick > int(d["tick"]) and is_instance_valid(drone) and not _follower(drone).is_exiting():
				var want: Vector2 = d["origin"] + _sample(lr, _follower(drone).route_time())
				tracked[1] = maxf(tracked[1], drone.global_position.distance_to(want))
				tracked[0] += 1)
	assert_lt(tracked[1], 0.01, "every drone sits on its route from the mouth on every tick")
	var opened := _door_ticks(PORT, CarrierHangars.Door.OPENING)
	assert_eq(opened.size(), 1, "one door cycle")
	assert_eq(opened[0], 32, "the doors open on the cue tick (0.5 s)")
	var port := _drones_of(PORT)
	assert_eq(port.size(), 3, "exactly three drones")
	assert_eq(_drones_of(STARBOARD).size(), 0)
	assert_eq(_orphans, 0, "no orphan signal")
	assert_eq(_escorts, port.map(func(d: Dictionary) -> Array: return [d["drone"], c]), "each announced once, as the carrier's escort")
	if port.size() == 3:
		assert_eq(int(port[0]["tick"]) - int(opened[0]), 52, "the first drone 0.8 s (52 ticks) after the doors start opening")
		assert_eq(int(port[1]["tick"]) - int(port[0]["tick"]), 32, "0.5 s apart")
		assert_eq(int(port[2]["tick"]) - int(port[1]["tick"]), 32, "0.5 s apart")
		var mouths: Array = port.map(func(d: Dictionary) -> Vector2: return d["origin"])
		assert_gt((mouths[2] as Vector2).y - (mouths[0] as Vector2).y, 30.0, "each placed at the mouth of its own release tick (the hull moved)")
		for d: Dictionary in port:
			var drone: Node2D = d["drone"]
			assert_true(is_instance_valid(drone))
			assert_eq(_follower(drone).origin(), d["origin"] as Vector2, "the route's origin is the mouth")
			assert_eq(drone.get_parent(), EscortContainer.of(c), "in the carrier's escort container")
			assert_true(drone.is_in_group(c.owner_group()), "in the carrier's owner group")
			assert_true((drone as BaseEnemy).is_route_driven(), "route-driven")
			assert_true((drone as BaseEnemy).is_ai_suspended(), "its brain suspended")
		var closed := _door_ticks(PORT, CarrierHangars.Door.CLOSED)
		assert_eq(closed.size(), 1, "the doors close once")
		if closed.size() == 1:
			assert_eq(int(closed[0]) - int(port[2]["tick"]), 128, "door_hold_seconds after the last drone")
	assert_gt(tracked[0], 3 * 20, "every drone tracked for at least 20 ticks")


func test_a_starboard_launch_flies_the_route_mirrored_from_the_starboard_mouth() -> void:
	var h := _world()
	var c := _carrier([_cue(0.5, &"launch", {"hangar": "starboard", "count": 2, "route": ROUTE_NAME})])
	var lr := _launch_route()
	var checked := [0, 0.0]
	_run(c, _ticks(0.5 + 0.8 + 0.5) + 40, func() -> void:
		for d: Dictionary in _drones:
			var drone: Node2D = d["drone"]
			if _tick > int(d["tick"]) and is_instance_valid(drone) and not _follower(drone).is_exiting():
				var plain := _sample(lr, _follower(drone).route_time())
				var shift: Vector2 = drone.global_position - (d["origin"] as Vector2)
				checked[1] = maxf(checked[1], shift.distance_to(Vector2(-plain.x, plain.y)))
				if plain.x > 1.0:
					checked[0] += 1)
	assert_lt(checked[1], 0.01, "x negated, y unchanged, on every tick")
	var sb := _drones_of(STARBOARD)
	assert_eq(sb.size(), 2)
	assert_eq(_drones_of(PORT).size(), 0)
	for d: Dictionary in sb:
		assert_lt((d["origin"] as Vector2).x, c.global_position.x, "from the starboard mouth (world -x)")
	assert_gt(checked[0], 20, "mirroring observed")


func test_a_wrecked_hangar_launches_nothing() -> void:
	var params := {"hangar": "port", "count": 3, "route": ROUTE_NAME, "spacing": 0.5}
	# (a) Wrecked before the cue: refused, doors stay shut.
	var h := _world()
	var c := _carrier([])
	_run(c, 4)
	_part(c, PORT).destroy()
	assert_false(_actions(c).start(&"launch", params), "a wreck refuses the cue")
	_run(c, _ticks(3.0))
	assert_eq(_drones.size(), 0)
	assert_eq(_door_ticks(PORT, CarrierHangars.Door.OPENING).size(), 0, "no door cycle")
	# (b) Wrecked during OPENING: none.
	h = _world()
	c = _carrier([_cue(0.5, &"launch", params)])
	_run(c, 32 + 20)
	assert_eq(c.hangars().door(PORT), CarrierHangars.Door.OPENING, "precondition: mid-OPENING")
	_part(c, PORT).destroy()
	_run(c, _ticks(3.0))
	assert_eq(_drones.size(), 0, "nothing comes out of a hangar shot down while opening")
	# (c) Wrecked after the first drone: exactly one.
	h = _world()
	c = _carrier([_cue(0.5, &"launch", params)])
	var killed := [false]
	_run(c, _ticks(4.0), func() -> void:
		if not killed[0] and (_drones.size() + _fresh.size()) >= 1:
			_part(c, PORT).destroy()
			killed[0] = true)
	assert_true(killed[0])
	assert_eq(_drones.size(), 1, "nothing more after the wreck")


func test_a_gun_lost_on_a_route_never_blocks_that_sides_launch_cue_nor_launches_by_itself() -> void:
	var cue := _cue(1.0, &"launch", {"hangar": "port", "count": 2, "route": ROUTE_NAME, "spacing": 0.5})
	for cued: bool in [true, false]:
		var h := _world()
		var c := _carrier([cue] if cued else [])
		_run(c, 20)
		_part(c, CarrierBrain.GUN_PORT).destroy()
		assert_eq(c.hangars().launcher().pending(PORT), 1, "precondition: the lost gun queued a launch")
		_run(c, _ticks(6.0))
		if cued:
			assert_eq(_door_ticks(PORT, CarrierHangars.Door.OPENING), [64], "the cue opens the doors on its own tick, once")
			assert_eq(_drones.size(), 2, "its drones come out, and only they")
			assert_eq(_drones.map(func(d: Dictionary) -> int: return d["tick"]), [64 + 52, 64 + 52 + 32], "on the cue's own times")
		else:
			assert_eq(_door_log.size(), 0, "without a cue no door moves")
			assert_eq(_drones.size(), 0, "and nothing comes out")
		assert_eq(c.hangars().launcher().pending(PORT), 1, "the queued launch never opens on a route")


func test_a_carrier_killed_on_a_route_takes_its_cued_drones_with_it() -> void:
	var h := _world()
	var c := _carrier([_cue(0.1, &"launch", {"hangar": "port", "count": 2, "route": ROUTE_NAME, "spacing": 0.2})])
	_run(c, _ticks(0.1 + 0.8 + 0.2) + 4)
	assert_eq(_drones.size(), 2, "precondition: both are out")
	_part(c, &"core").destroy()
	assert_true(c.is_dying())
	for d: Dictionary in _drones:
		assert_true((d["drone"] as BaseEnemy).was_killed, "a cued drone dies with its carrier")


func test_a_launch_is_refused_without_a_route_for_an_unknown_or_busy_hangar_or_out_of_view() -> void:
	var h := _world()
	var c := _carrier([])
	_run(c, 2)
	var acts := _actions(c)
	assert_false(acts.start(&"launch", {"hangar": "port", "route": &"Nope"}), "a missing route name")
	assert_false(acts.start(&"launch", {"hangar": "aft", "route": ROUTE_NAME}), "an unknown hangar")
	assert_false(acts.start(&"launch", {"hangar": "port", "route": ROUTE_NAME, "count": 0}), "no drones")
	assert_false(acts.start(&"launch", {"hangar": "port", "route": ROUTE_NAME, "spacing": -1.0}), "a negative spacing")
	assert_true(acts.start(&"launch", {"hangar": "port", "route": ROUTE_NAME, "count": 1}))
	_run(c, 10)
	assert_false(acts.start(&"launch", {"hangar": "port", "route": ROUTE_NAME}), "busy: the door cycle still runs")
	assert_true(acts.start(&"launch", {"hangar": "starboard", "route": ROUTE_NAME, "count": 1}), "the other hangar is free")
	_run(c, _ticks(4.0))
	assert_eq(_drones.size(), 2, "one per accepted cue")
	# Above the view: refused.
	h = _world()
	c = _carrier([], Vector2(400.0, -300.0))
	_run(c, 2)
	assert_false(_actions(c).start(&"launch", {"hangar": "port", "route": ROUTE_NAME}), "out of view")
	_run(c, _ticks(2.0))
	assert_eq(_drones.size(), 0)


func test_drone_seeds_come_from_the_carrier_seed_in_release_order() -> void:
	var h := _world()
	var c := _carrier([
		_cue(0.5, &"launch", {"hangar": "port", "count": 2, "route": ROUTE_NAME}),
		_cue(0.6, &"launch", {"hangar": "starboard", "count": 2, "route": ROUTE_NAME}),
	])
	var carrier_seed: int = (c.get_node("Brain") as EnemyBrain).rng_seed
	assert_ne(carrier_seed, 0, "precondition: spawn_now stamped the carrier")
	_run(c, _ticks(0.6 + 0.8 + 0.5) + 4)
	assert_eq(_drones.size(), 4)
	var seen := {}
	for k in _drones.size():
		var s: int = (_drones[k]["drone"].get_node("Brain") as EnemyBrain).rng_seed
		assert_eq(s, WaveManager.member_seed(carrier_seed, k), "drone %d: member_seed(carrier, %d)" % [k, k])
		seen[s] = true
	assert_eq(seen.size(), 4, "all distinct")
	assert_eq(_drones_of(PORT).size(), 2)
	assert_eq(_drones_of(STARBOARD).size(), 2)
	# Seed 0 (written on the carrier's brain after spawn; the action reads it at release): nothing written.
	var fresh := (load(DRONE_PATH) as PackedScene).instantiate()
	var default_seed: int = (fresh.get_node("Brain") as EnemyBrain).rng_seed
	fresh.free()
	h = _world()
	c = _carrier([_cue(0.5, &"launch", {"hangar": "port", "count": 2, "route": ROUTE_NAME})])
	(c.get_node("Brain") as EnemyBrain).rng_seed = 0
	_run(c, _ticks(0.5 + 0.8 + 0.5) + 4)
	assert_eq(_drones.size(), 2)
	for d: Dictionary in _drones:
		assert_eq((d["drone"].get_node("Brain") as EnemyBrain).rng_seed, default_seed, "carrier seed 0: the scene's default kept")


func test_launch_boundaries_long_spacing_a_single_drone_and_a_cancel_while_opening() -> void:
	# Spacing 2.5 s (> the 2.0 s hold): three drones, the doors never close in between and close 2.0 s after the last.
	var h := _world()
	var c := _carrier([_cue(0.5, &"launch", {"hangar": "port", "count": 3, "route": ROUTE_NAME, "spacing": 2.5})], C, 1.0, 40.0)
	_run(c, _ticks(0.5 + 0.8 + 5.0 + 2.0) + 4)
	var port := _drones_of(PORT)
	assert_eq(port.size(), 3, "three drones at a spacing longer than the hold")
	var closed := _door_ticks(PORT, CarrierHangars.Door.CLOSED)
	assert_eq(closed.size(), 1, "closed once")
	if port.size() == 3 and closed.size() == 1:
		assert_eq(int(port[1]["tick"]) - int(port[0]["tick"]), 160)
		assert_eq(int(port[2]["tick"]) - int(port[1]["tick"]), 160)
		assert_eq(int(closed[0]) - int(port[2]["tick"]), 128, "door_hold_seconds after the last")
	# Count 1.
	h = _world()
	c = _carrier([_cue(0.5, &"launch", {"hangar": "port", "count": 1, "route": ROUTE_NAME})])
	_run(c, _ticks(0.5 + 0.8 + 2.0) + 4)
	assert_eq(_drones.size(), 1)
	closed = _door_ticks(PORT, CarrierHangars.Door.CLOSED)
	assert_eq(closed.size(), 1)
	if _drones.size() == 1 and closed.size() == 1:
		assert_eq(int(closed[0]) - int(_drones[0]["tick"]), 128)
	# An EMP while opening seals the hangar at once; nothing comes out and the brain's rng is never drawn.
	h = _world()
	c = _carrier([_cue(0.5, &"launch", {"hangar": "port", "count": 2, "route": ROUTE_NAME})])
	var brain := c.get_node("Brain") as EnemyBrain
	var state := brain.rng.state
	_run(c, 32 + 10)
	assert_eq(c.hangars().door(PORT), CarrierHangars.Door.OPENING, "precondition: opening")
	assert_true(_part(c, PORT).is_vulnerable(), "precondition: the open hangar is hittable")
	c.apply_emp(0.5, null)
	_step(c)
	assert_eq(c.hangars().door(PORT), CarrierHangars.Door.CLOSED, "sealed on the EMP's first tick")
	assert_false(_part(c, PORT).is_vulnerable(), "not hittable")
	assert_false(c.hangars().is_cue_cycle(PORT))
	_run(c, _ticks(2.0))
	assert_eq(_drones.size(), 0, "no drone after the cancel")
	assert_eq(brain.rng.state, state, "a cue cycle never draws the carrier's rng")


func test_the_hangar_is_closed_on_the_tick_the_route_finishes_mid_hold() -> void:
	var h := _world()
	# 40 px at 40 px/s: the route ends 1.0 s in; the drone comes out at 0.1 + 0.8 s, the doors would hold to 2.9 s.
	var c := _carrier([_cue(0.1, &"launch", {"hangar": "port", "count": 1, "route": ROUTE_NAME})], C, 40.0, 40.0)
	var at_finish := [-1]
	_follower(c).route_finished.connect(func() -> void: at_finish[0] = c.hangars().door(PORT))
	_run(c, _ticks(1.0) + 2)
	assert_eq(_drones.size(), 1, "precondition: the drone came out before the end")
	assert_eq(at_finish[0], CarrierHangars.Door.CLOSED, "closed on the finishing tick")
	assert_false(_part(c, PORT).is_vulnerable())


# --- guns ------------------------------------------------------------------------------------------------------------------

func test_a_battery_cue_fires_only_the_port_battery() -> void:
	var h := _world(PORT_SPOT)
	var c := _carrier([_cue(1.0, &"battery", {"side": "port"})])
	_run(c, _ticks(1.0 + 4.0 + 2.0))
	var fired: Array = _actions(c).get(&"fired")
	assert_gt(_count(fired, CarrierBrain.GUN_PORT), 0, "the port battery fired")
	assert_eq(_count(fired, CarrierBrain.GUN_STARBOARD), 0)
	assert_eq(_count(fired, &"bow"), 0)
	for f: Array in fired:
		assert_gt(float(f[0]) + EPS, 1.0, "nothing before the cue")
	assert_false(_actions(c).call(&"is_active", CarrierBrain.GUN_PORT), "the cue ended")
	assert_false(_actions(c).start(&"battery", {"side": "aft"}), "only port or starboard")


func test_a_bow_cue_fires_only_the_bow() -> void:
	var h := _world(BOW_SPOT)
	var c := _carrier([_cue(1.0, &"bow_cannon")])
	_run(c, _ticks(1.0 + 3.0))
	var fired: Array = _actions(c).get(&"fired")
	assert_gt(_count(fired, &"bow"), 0, "the bow fired")
	assert_eq(_count(fired, CarrierBrain.GUN_PORT) + _count(fired, CarrierBrain.GUN_STARBOARD), 0)


func test_no_cue_fires_and_no_ring_starts_out_of_view() -> void:
	var off := Vector2(400.0, -300.0)
	var h := _world(PORT_SPOT + (off - C))
	var c := _carrier([_cue(0.5, &"battery", {"side": "port"}), _cue(0.6, &"pulse_ring")], off)
	_run(c, _ticks(0.5 + 4.0 + 2.0))
	assert_eq((_actions(c).get(&"fired") as Array).size(), 0, "above the view: nothing leaves")
	assert_eq(c.pulse_ring().phase(), EnergyRing.Phase.OFF, "no ring")


func test_a_wrecked_battery_refuses_its_cue() -> void:
	var h := _world(PORT_SPOT)
	var c := _carrier([])
	_run(c, 2)
	_part(c, CarrierBrain.GUN_PORT).destroy()
	assert_false(_actions(c).start(&"battery", {"side": "port"}))
	_run(c, _ticks(4.0))
	assert_eq(_count(_actions(c).get(&"fired"), CarrierBrain.GUN_PORT), 0)


# --- ring -----------------------------------------------------------------------------------------------------------------

func test_the_ring_takes_its_gap_from_the_cue_and_is_ticked_by_the_action() -> void:
	for gap: float in [0.0, 30.0]:
		var h := _world()
		var c := _carrier([])
		var brain := c.get_node("Brain") as EnemyBrain
		var state := brain.rng.state
		_run(c, 2)
		var ring := c.pulse_ring()
		assert_true(_actions(c).start(&"pulse_ring", {"gap_deg": gap}))
		assert_eq(ring.phase(), EnergyRing.Phase.TELEGRAPH, "telegraph on the start")
		assert_almost_eq(ring.gap_center_deg(0), gap, 1e-6, "the gap is the cue's, never a draw")
		assert_false(_actions(c).start(&"pulse_ring", {}), "refused while a ring runs")
		var expanding := [-1]
		_run(c, _ticks(ring.telegraph_seconds) + 4, func() -> void:
			if expanding[0] < 0 and ring.phase() == EnergyRing.Phase.EXPANDING:
				expanding[0] = _tick)
		assert_eq(expanding[0], 2 + _ticks(ring.telegraph_seconds), "EXPANDING after the telegraph, on the action's clock")
		assert_eq(brain.rng.state, state, "no draw from the brain's rng")


func test_the_ring_ends_on_the_routes_end() -> void:
	var h := _world()
	# The route ends at 2.0 s; the ring starts at 0.05 s and is EXPANDING at the end (telegraph 1.0 s, 420 px at 360 px/s).
	var c := _carrier([_cue(0.05, &"pulse_ring")], C, 20.0, 40.0)
	var ring := c.pulse_ring()
	var at_finish := [-1, -1]
	_follower(c).route_finished.connect(func() -> void:
		at_finish[0] = ring.phase()
		at_finish[1] = _tick)
	var before := [-1]
	_run(c, _ticks(2.0) + 2, func() -> void:
		if at_finish[1] < 0:
			before[0] = ring.phase())
	assert_gt(at_finish[1], 0, "the route finished")
	assert_eq(before[0], EnergyRing.Phase.EXPANDING, "precondition: expanding on the tick before")
	assert_eq(at_finish[0], EnergyRing.Phase.OFF, "the ring is over on the finishing tick")


# --- the weapons of the open core (Phase 18 t7) ---------------------------------------------------------------------------

func _open_core(c: Carrier) -> void:
	for id: StringName in [&"engine_port", &"hangar_port", &"hangar_starboard"]:
		_part(c, id).destroy()


func test_missiles_and_stern_gun_are_refused_until_the_core_is_open() -> void:
	var h := _world(Vector2(750.0, 600.0))
	var c := _carrier([], Vector2(750.0, 120.0))
	_run(c, 4)
	var acts := _actions(c)
	assert_false(acts.start(&"missiles", {}), "plated: no missiles")
	assert_false(acts.start(&"stern_gun", {}), "plated: no stern gun")
	_run(c, _ticks(1.0))
	assert_eq((acts.get(&"fired") as Array).size(), 0, "and nothing fires")
	_open_core(c)
	var brain := c.get_node("Brain") as CarrierBrain
	var state := brain.rng.state
	assert_true(acts.start(&"missiles", {}), "accepted with the core open")
	assert_false(acts.start(&"missiles", {}), "one cue per gun at a time")
	assert_true(acts.start(&"stern_gun", {}))
	_run(c, _ticks(1.5))
	var rockets := (acts.get(&"fired") as Array).filter(func(f: Array) -> bool: return f[1] == &"dorsal")
	assert_eq(rockets.size(), 2, "one salvo of two")
	for f: Array in rockets:
		assert_eq((f[2] as EnemyRocket).kind, EnemyRocket.Kind.PURSUIT)
	assert_eq(brain.rng.state, state, "with no draw")
	assert_eq(_count(acts.get(&"fired"), &"stern"), 0, "the player is ahead of the bow: nothing from the stern")
	assert_false(acts.call(&"is_active", &"dorsal"), "the cue ended with its salvo")


func test_the_missiles_cue_keeps_the_banks_minimum_range() -> void:
	for row in [[Vector2(750.0, 600.0), 2], [Vector2(750.0, 330.0), 0]]:
		var h := _world(row[0])
		var c := _carrier([], Vector2(750.0, 120.0))
		_open_core(c)
		_run(c, 30)  # the bank turns onto the player
		assert_true(_actions(c).start(&"missiles", {}))
		_run(c, _ticks(1.5))
		assert_eq(_count(_actions(c).get(&"fired"), &"dorsal"), row[1], "player at %s" % row[0])


func test_a_stern_gun_cue_fires_one_burst_astern() -> void:
	var h := _world(Vector2(640.0, 60.0))
	var c := _carrier([], Vector2(640.0, 500.0))
	_open_core(c)
	_run(c, 30)
	assert_true(_actions(c).start(&"stern_gun", {}))
	_run(c, _ticks(2.5))
	var fired: Array = _actions(c).get(&"fired")
	var burst := int(c.stern_mount().get(&"burst_count"))
	assert_eq([_count(fired, &"stern"), fired.size()], [burst, burst], "one burst, from the stern only")


# --- anchor ---------------------------------------------------------------------------------------------------------------

func test_a_world_x_view_y_carrier_lands_at_route_x_and_pan_y_plus_route_y() -> void:
	var h := _world()
	(h.root.get_node("ArenaCamera") as ArenaCamera).offset = Vector2(60.0, -120.0)
	var c := _carrier([], C, 1.0, 40.0, {"anchor": AssaultFrame.RouteSpawnAnchor.WORLD_X_VIEW_Y})
	_step(c)
	assert_almost_eq(c.global_position.x, C.x, 0.01, "world x = route x (the pan's x ignored)")
	assert_almost_eq(c.global_position.y, -120.0 + C.y + DT, 0.01, "y = pan y + route y (one tick at 1 px/s)")


# --- determinism ----------------------------------------------------------------------------------------------------------

func test_the_same_script_gives_the_same_drones_doors_ring_and_rounds() -> void:
	var runs: Array = []
	for i in 2:
		var h := _world(PORT_SPOT)
		var c := _carrier([
			_cue(0.5, &"launch", {"hangar": "port", "count": 2, "route": ROUTE_NAME}),
			_cue(0.8, &"battery", {"side": "port"}),
			_cue(1.0, &"pulse_ring", {"gap_deg": 15.0}),
		], C, 20.0, 200.0)
		var acts := _actions(c)
		var log: Array = []
		_run(c, _ticks(5.0), func() -> void:
			var row: Array = [_tick, c.hangars().door(PORT), c.pulse_ring().phase(), c.pulse_ring().radius()]
			for d: Dictionary in _drones:
				var drone: Node2D = d["drone"]
				row.append(drone.global_position if is_instance_valid(drone) else Vector2.INF)
			var fired: Array = acts.get(&"fired")
			row.append(fired.size())
			if not fired.is_empty():
				var last: Array = fired[fired.size() - 1]
				row.append([last[0], last[1], (last[2] as Node2D).global_position if is_instance_valid(last[2]) else Vector2.INF])
			log.append(row))
		assert_eq(_drones.size(), 2, "run %d: two drones" % i)
		assert_gt((acts.get(&"fired") as Array).size(), 0, "run %d: rounds fired" % i)
		runs.append(log)
	assert_eq(runs[0].size(), runs[1].size())
	var same := true
	for k in runs[0].size():
		if str(runs[0][k]) != str(runs[1][k]):
			same = false
			gut.p("first difference at row %d: %s vs %s" % [k, str(runs[0][k]), str(runs[1][k])])
			break
	assert_true(same, "identical runs")
