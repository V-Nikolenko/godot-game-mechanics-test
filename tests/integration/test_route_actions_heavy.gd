## INTENT tests for Phase 15 t15 (docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.16; task plan
## docs/plans/cmxw5vw4e003fpk2xgtokz0q3/3-plan.md): the Heavy Gunship's `battery` / `cannon` / `rear_missiles`, the Hacker Frigate's
## `hijack_pulse` and the Support Ship's `ward` / `unward` route actions. A battery cue fires only its side's mount and nothing once
## that part is a wreck; the pod keeps the brain's rear-arc rule and draws no random number; the hijack pulse retargets an eligible
## player rocket and damage during its charge cancels it; a ward cue shields the **named route-driven** partner (its shield absorbs a
## real player bullet), lapses when the partner dies, and a missing name is refused; the same start and player trajectory give the
## same launches.
##
## Hand-ticked at dt = 1/64 on the real scenes in an Assault harness (view (0, 0)-(1280, 720), camera physics off), every ship spawned
## through a real `WaveManager` (`spawn_now()`, so the follower's `wave_manager` is production wiring) with its follower's physics
## off. A projected shield ticks on its own `_physics_process`; the ward rows switch that off and tick it by hand once per follower
## tick, so its heartbeat is observable. One row runs real physics at 16x (tests/README.md, Gate time rule 1): the bullet.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const GUNSHIP_PATH := "res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn"
const HACKER_PATH := "res://assault/scenes/enemies/hacker_frigate/hacker_frigate.tscn"
const DISRUPTOR_PATH := "res://assault/scenes/enemies/hacker_disruptor/hacker_disruptor.tscn"
const SUPPORT_PATH := "res://assault/scenes/enemies/support_ship/support_ship.tscn"
const FIGHTER_PATH := "res://assault/scenes/enemies/fighter/fighter.tscn"
const CARRIER_PATH := "res://assault/scenes/enemies/carrier/carrier.tscn"
const HOMING_SCENE: PackedScene = preload("res://assault/scenes/projectiles/missiles/homing/homing_missile.tscn")
const BULLET_SCENE: PackedScene = preload("res://assault/scenes/projectiles/bullets/bullet.tscn")
const HACKER_CONFIG_PATH := "res://assault/scenes/enemies/hacker_frigate/hacker_frigate_config.tres"
const SUPPORT_CONFIG_PATH := "res://assault/scenes/enemies/support_ship/support_ship_config.tres"
const DT := 1.0 / 64.0
const EPS := 1e-6
const SEED := 4242

## The gunship parks here, nose down (rotation 0: port = world +x).
const GS := Vector2(500.0, 200.0)
## Inside both the port battery's arc (rest 0, +-80) and the cannon's (rest 90, +-35): local bearing 67 degrees, 400 px out.
const PORT_SPOT := Vector2(656.3, 568.2)
## The mirror: inside the starboard battery's arc and the cannon's.
const STARBOARD_SPOT := Vector2(343.7, 568.2)
## Behind the hull (off the nose by 180 degrees): the pod's rear arc.
const REAR_SPOT := Vector2(500.0, 20.0)

const _SPEEDUP := 16
var _saved_time_scale: float = 1.0
var _saved_ticks: int = 60
var _saved_max_steps: int = 8
var _clock_scaled: bool = false

var _wm: WaveManager
## Earlier worlds of the running test: freed when the next one is built, so `TargetInfo.player()` (the first `player` in the tree)
## and `SeekingOrdnance.eligible()` see only the current one.
var _roots: Array[Node] = []


class _LockProbe extends CharacterBody2D:
	var calls: Array = []

	func apply_ability_lock(seconds: float, source: Node) -> void:
		calls.append([seconds, source])


func after_each() -> void:
	_restore_clock()
	_roots.clear()


# --- fixtures ------------------------------------------------------------------------------------------------------------

func _world(player_at: Vector2 = Vector2(640.0, 640.0)) -> RefCounted:
	for r in _roots:
		if is_instance_valid(r):
			r.free()
	_roots.clear()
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


## Nearly parked: `at` to `at` + (0, 40) at 1 px/s, facing its travel (down).
func _route(at: Vector2, cues: Array = []) -> EnemyRoute:
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	c.add_point(at)
	c.add_point(at + Vector2(0.0, 40.0))
	r.curve = c
	r.speed = 1.0
	r.cues.assign(cues)
	return r


## One route ship through the test's `WaveManager`; its follower hand-ticked unless `hand_ticked` is false.
func _spawn(path: String, route: EnemyRoute, spawn_name: StringName = &"", hand_ticked := true) -> BaseEnemy:
	var d := {"ship": {"scene": load(path)}, "route": route, "rng_seed": SEED}
	if spawn_name != &"":
		d["spawn_name"] = spawn_name
	var e := _wm.spawn_now(d) as BaseEnemy
	assert_not_null(e, "spawned %s" % path)
	if e != null and hand_ticked:
		_follower(e).set_physics_process(false)
	return e


func _follower(e: Node) -> RouteFollower:
	return e.get_node_or_null(^"RouteFollower") as RouteFollower


func _actions(e: Node) -> RouteActions:
	return _follower(e).actions() as RouteActions


## Ticks the follower until its route clock reaches `until`; `after` (optional) runs after each tick with the route time.
func _run_to(f: RouteFollower, until: float, after: Callable = Callable()) -> void:
	while until - f.route_time() > EPS:
		f._physics_process(DT)
		if after.is_valid():
			after.call(f.route_time())


func _tick_at(t: float) -> float:
	return ceilf(t / DT - 1e-6) * DT


func _count(fired: Array, part_id: StringName) -> int:
	var n := 0
	for f: Array in fired:
		if f[1] == part_id:
			n += 1
	return n


func _part(g: HeavyGunship, id: StringName) -> EnemyModule:
	return g.modular_hull().module(id)


func _gunship(h: RefCounted, cues: Array, at: Vector2 = GS) -> HeavyGunship:
	var g := _spawn(GUNSHIP_PATH, _route(at, cues)) as HeavyGunship
	assert_almost_eq(g.rotation, 0.0, 1e-4, "precondition: nose down, port = world +x")
	return g


# --- describe -------------------------------------------------------------------------------------------------------------

func test_each_scene_resolves_to_its_actions_file_and_describes_its_actions() -> void:
	var cases := {
		GUNSHIP_PATH: ["res://assault/scenes/enemies/heavy_gunship/heavy_gunship_route_actions.gd", [&"battery", &"cannon", &"rear_missiles"]],
		HACKER_PATH: ["res://assault/scenes/enemies/hacker_frigate/hacker_frigate_route_actions.gd", [&"hijack_pulse"]],
		DISRUPTOR_PATH: ["res://assault/scenes/enemies/hacker_frigate/hacker_frigate_route_actions.gd", [&"hijack_pulse"]],
		SUPPORT_PATH: ["res://assault/scenes/enemies/support_ship/support_ship_route_actions.gd", [&"ward", &"unward"]],
	}
	for path: String in cases:
		var scene := load(path) as PackedScene
		assert_true(RouteActions.script_for_scene(scene) == load(cases[path][0]), "%s -> %s" % [path, cases[path][0]])
		var d := RouteActions.describe_scene(scene)
		for action: StringName in cases[path][1]:
			assert_true(d.has(action), "%s describes %s" % [path, action])
			if d.has(action):
				assert_false(bool(d[action]["needs_stop"]), "%s: no stop needed" % action)
				assert_false(bool(d[action]["ends_route"]), "%s: does not end the route" % action)
	var g := RouteActions.describe_scene(load(GUNSHIP_PATH))
	var hk := RouteActions.describe_scene(load(HACKER_PATH))
	var sp := RouteActions.describe_scene(load(SUPPORT_PATH))
	for a: StringName in [&"battery", &"cannon", &"rear_missiles"]:
		assert_true(bool(g[a]["fires"]), "%s fires" % a)
	assert_true(bool(hk[&"hijack_pulse"]["fires"]))
	assert_false(bool(sp[&"ward"]["fires"]), "a ward releases nothing")
	# Durations from the mount scenes (recomputed) and pinned.
	# The battery's is the wall's (Phase 18 t13), the longer of its two weapons: two bursts of two walls.
	var wall := TurretMount.Variant.BROADSIDE_WALL
	var battery := 2.0 * (float(TurretMountScenes.export_of(wall, &"charge_seconds", 0.0))
			+ float(TurretMountScenes.export_of(wall, &"burst_gap", 0.0)) + 0.1) + float(TurretMountScenes.export_of(wall, &"cooldown_seconds", 0.0))
	assert_almost_eq(float(g[&"battery"]["duration"]), battery, 1e-6)
	assert_almost_eq(float(g[&"battery"]["duration"]), 4.7, 1e-6)
	assert_almost_eq(float(g[&"cannon"]["duration"]), 1.15, 1e-6)
	assert_almost_eq(float(g[&"rear_missiles"]["duration"]), 0.95, 1e-6)
	var hcfg := load(HACKER_CONFIG_PATH) as HackerFrigateConfig
	assert_almost_eq(float(hk[&"hijack_pulse"]["duration"]), hcfg.pulse_telegraph + hcfg.pulse_seconds, 1e-6)
	assert_almost_eq(float(hk[&"hijack_pulse"]["duration"]), 2.5, 1e-6)
	assert_almost_eq(float(sp[&"ward"]["duration"]), (load(SUPPORT_CONFIG_PATH) as SupportShipConfig).route_ward_seconds, 1e-6)
	# Tails: the pod's persistent rockets; bullets and darts go with the ship.
	var rocket_tail := maxf(EnemyRocketScenes.max_time_of(EnemyRocket.Kind.DUMB), EnemyRocketScenes.max_time_of(EnemyRocket.Kind.PURSUIT))
	assert_gt(rocket_tail, 0.0)
	assert_almost_eq(float(g[&"rear_missiles"]["ordnance_tail"]), rocket_tail, 1e-6)
	assert_eq(float(g[&"battery"]["ordnance_tail"]), 0.0)
	assert_eq(float(hk[&"hijack_pulse"]["ordnance_tail"]), 0.0)


# --- Heavy Gunship ---------------------------------------------------------------------------------------------------------

func test_a_battery_cue_fires_only_its_sides_mount_and_exactly_its_bursts() -> void:
	for side: String in ["port", "starboard"]:
		var h := _world(PORT_SPOT if side == "port" else STARBOARD_SPOT)
		var g := _gunship(h, [_cue(1.5, &"battery", {"side": side})])
		var acts := _actions(g)
		var own := HeavyGunshipBrain.BATTERY_PORT if side == "port" else HeavyGunshipBrain.BATTERY_STARBOARD
		var other := HeavyGunshipBrain.BATTERY_STARBOARD if side == "port" else HeavyGunshipBrain.BATTERY_PORT
		_run_to(_follower(g), 1.5 + 3.92 + 6.0)
		var fired: Array = acts.get(&"fired")
		assert_eq(_count(fired, own), 8, "%s: two bursts of four from its own battery" % side)
		assert_eq(_count(fired, other), 0, "%s: none from the other battery" % side)
		assert_eq(_count(fired, HeavyGunshipBrain.CANNON), 0, "%s: none from the cannon, though the player is in its arc" % side)
		assert_eq(_count(fired, HeavyGunshipBrain.MISSILES), 0, "%s: none from the pod" % side)
		assert_false(acts.call(&"is_active", own), "%s: the cue ended after its bursts (no third over 6 s)" % side)
		if not fired.is_empty():
			assert_gt(float(fired[0][0]) + EPS, 1.5, "%s: nothing before the cue" % side)


func test_a_cannon_cue_at_the_same_spot_fires_from_the_cannon_only() -> void:
	var h := _world(PORT_SPOT)
	# Cued 2 s in: the cannon turns at 0.9 rad/s from a seeded scan offset.
	var g := _gunship(h, [_cue(2.0, &"cannon")])
	_run_to(_follower(g), 2.0 + 1.15 + 1.0)
	var fired: Array = _actions(g).get(&"fired")
	assert_eq(_count(fired, HeavyGunshipBrain.CANNON), 2, "one burst of two Heavy Shells: the cannon could fire at the port spot")
	assert_eq(_count(fired, HeavyGunshipBrain.BATTERY_PORT), 0, "the uncued battery stays silent")
	for f: Array in fired:
		assert_true(f[2] is EnemyBullet)


func test_a_wrecked_battery_refuses_its_cue_and_fires_nothing_after_it_dies() -> void:
	# (a) Wrecked before the cue: refused (a regression guard over `power_down()` too).
	var h := _world(PORT_SPOT)
	var g := _gunship(h, [])
	_part(g, HeavyGunshipBrain.BATTERY_PORT).destroy()
	var acts := _actions(g)
	assert_false(acts.start(&"battery", {"side": "port"}), "a wreck refuses the cue")
	_run_to(_follower(g), 5.0)
	assert_eq(_count(acts.get(&"fired"), HeavyGunshipBrain.BATTERY_PORT), 0)
	# (b) Wrecked mid-window: nothing after the destroy tick.
	var h2 := _world(PORT_SPOT)
	var g2 := _gunship(h2, [_cue(1.5, &"battery", {"side": "port"})])
	var acts2 := _actions(g2)
	var killed_at := [-1.0]
	_run_to(_follower(g2), 1.5 + 3.92 + 1.0, func(t: float) -> void:
		if killed_at[0] < 0.0 and _count(acts2.get(&"fired"), HeavyGunshipBrain.BATTERY_PORT) >= 2:
			_part(g2, HeavyGunshipBrain.BATTERY_PORT).destroy()
			killed_at[0] = t)
	assert_gt(killed_at[0], 0.0, "the battery fired before it died")
	var fired: Array = acts2.get(&"fired")
	assert_eq(_count(fired, HeavyGunshipBrain.BATTERY_PORT), 2, "no round after the destroy tick")
	assert_false(acts2.call(&"is_active", HeavyGunshipBrain.BATTERY_PORT), "the cue ended with its part")


func test_a_battery_cue_out_of_view_fires_nothing() -> void:
	var off := Vector2(500.0, -200.0)
	var h := _world(PORT_SPOT + (off - GS))
	var g := _gunship(h, [_cue(1.5, &"battery", {"side": "port"})], off)
	_run_to(_follower(g), 1.5 + 3.92 + 0.5)
	assert_eq((_actions(g).get(&"fired") as Array).size(), 0, "the hull is above the view: nothing leaves")


func test_rear_missiles_fire_their_kind_behind_without_a_draw_and_never_forward() -> void:
	for kind: String in ["DUMB", "PURSUIT"]:
		var h := _world(REAR_SPOT)
		var g := _gunship(h, [_cue(1.5, &"rear_missiles", {"kind": kind})])
		var brain := g.get_node("Brain") as HeavyGunshipBrain
		var state_before := brain.rng.state
		_run_to(_follower(g), 1.5 + 0.95 + 0.5)
		var fired: Array = _actions(g).get(&"fired")
		assert_eq(_count(fired, HeavyGunshipBrain.MISSILES), 2, "%s: one salvo of two" % kind)
		for f: Array in fired:
			assert_eq((f[2] as EnemyRocket).kind, EnemyRocket.Kind.get(kind), "%s: every rocket that kind" % kind)
		assert_eq(brain.rng.state, state_before, "%s: no draw from the brain's rng" % kind)
		var pod := _part(g, HeavyGunshipBrain.MISSILES).mounts()[0]
		assert_eq(int(pod.get(&"kind_override")), -1, "%s: the mount's own draw is back after the cue" % kind)
	# The rear-arc rule: the player ahead of the nose gets nothing.
	var h2 := _world(PORT_SPOT)
	var g2 := _gunship(h2, [_cue(1.5, &"rear_missiles")])
	_run_to(_follower(g2), 1.5 + 0.95 + 0.5)
	assert_eq(_count(_actions(g2).get(&"fired"), HeavyGunshipBrain.MISSILES), 0, "never forward across the hull")
	assert_false(_actions(g2).start(&"rear_missiles", {"kind": "CLUSTER"}), "only DUMB or PURSUIT")
	assert_false(_actions(g2).start(&"battery", {"side": "aft"}), "only port or starboard")


## A regression guard (the brain is never ticked on a route): an OVERHEAT-band hull firing four bursts never vents. Its bursts are walls.
func test_no_heat_and_no_vent_on_a_route() -> void:
	var h := _world(PORT_SPOT)
	var g := _gunship(h, [_cue(1.5, &"battery", {"side": "port", "bursts": 4})])
	g.health.set_health(int(g.health.max_health * 0.5))
	var brain := g.get_node("Brain") as HeavyGunshipBrain
	_run_to(_follower(g), 1.5 + 4.0 * 0.6 + 3.0 * 2.6 + 0.6)
	# Hand-ticked rounds never fly off and expire, so the pool could run dry: a refused round still counts as a shot of the burst.
	var port := _part(g, HeavyGunshipBrain.BATTERY_PORT).mounts()[1]
	assert_eq(_count(_actions(g).get(&"fired"), HeavyGunshipBrain.BATTERY_PORT) + int(port.get(&"shots_refused")), 20, "four walls of five")
	assert_eq(brain.heat, 0)
	assert_ne(brain.phase, HeavyGunshipBrain.Phase.VENT)
	for id: StringName in HeavyGunshipBrain.VENT_PARTS:
		assert_false(_part(g, id).is_vulnerable(), "%s stays shut" % id)


func test_cancel_mid_burst_stops_it_and_turns_the_lights_off() -> void:
	var h := _world(PORT_SPOT)
	var g := _gunship(h, [_cue(1.5, &"battery", {"side": "port"})])
	var acts := _actions(g)
	var cancelled := [false]
	var light := g.get_node("StateLight") as StateLight
	var seen_armed := [false]
	_run_to(_follower(g), 1.5 + 3.0, func(_t: float) -> void:
		if light.get_state() == StateLight.State.ARMED:
			seen_armed[0] = true
		if not cancelled[0] and _count(acts.get(&"fired"), HeavyGunshipBrain.BATTERY_PORT) >= 1:
			acts.cancel()
			cancelled[0] = true)
	assert_true(cancelled[0])
	assert_true(seen_armed[0], "the hull light showed the cue")
	assert_eq(_count(acts.get(&"fired"), HeavyGunshipBrain.BATTERY_PORT), 1, "no round after the cancel")
	assert_eq(light.get_state(), StateLight.State.OFF)
	assert_false(acts.busy())


func test_a_battery_cue_is_deterministic() -> void:
	var runs: Array = []
	for i in 2:
		var h := _world(PORT_SPOT)
		var g := _gunship(h, [_cue(1.5, &"battery", {"side": "port"})])
		var log: Array = []
		var acts := _actions(g)
		_run_to(_follower(g), 1.5 + 3.92 + 0.2, func(_t: float) -> void:
			var fired: Array = acts.get(&"fired")
			for k in range(log.size(), fired.size()):
				var b := fired[k][2] as EnemyBullet
				log.append([snappedf(float(fired[k][0]), 1e-6), b.global_position, b.rotation]))
		runs.append(log)
	assert_eq((runs[0] as Array).size(), 8)
	assert_eq(runs[0], runs[1], "same seed, start and player: same launch ticks, points and directions")


# --- the broadside wall on a route (Phase 18 t13, docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.13 / §4.11) ------------

## Counts every round each of a battery's two mounts releases, from now on: `[slot 0, slot 1]`.
func _battery_counter(g: HeavyGunship, id: StringName) -> Array[int]:
	var n: Array[int] = [0, 0]
	var mounts := _part(g, id).mounts()
	for i in mini(mounts.size(), 2):
		var k := i
		mounts[i].round_fired.connect(func(_p: Node2D) -> void: n[k] += 1)
	return n


## Runs a battery cue placed at 1.5 s to its end (its last burst, or its window: 4.7 s at most), and no further.
func _run_cue(g: HeavyGunship, id: StringName) -> void:
	_run_to(_follower(g), 1.5 + DT)
	assert_true(_actions(g).call(&"is_active", id), "precondition: the cue started")
	while _actions(g).call(&"is_active", id) and _follower(g).route_time() < 1.5 + 4.7 + 0.5:
		_follower(g)._physics_process(DT)


## A battery cue fires the weapon the hull's band arms, exactly its burst count (two), and keeps it to its end.
func test_a_route_battery_cue_fires_the_armed_weapon_exactly_its_bursts() -> void:
	# health fraction -> [rounds from the burst slot, rounds from the wall slot]
	for row: Array in [[1.0, [8, 0]], [0.6, [0, 10]], [0.3, [0, 20]]]:
		var h := _world(PORT_SPOT)
		var g := _gunship(h, [_cue(1.5, &"battery", {"side": "port"})])
		var n := _battery_counter(g, HeavyGunshipBrain.BATTERY_PORT)
		if row[0] < 1.0:
			g.health.set_health(int(g.health.max_health * row[0]))
		_run_cue(g, HeavyGunshipBrain.BATTERY_PORT)
		_run_to(_follower(g), _follower(g).route_time() + 0.5)
		assert_eq(n, row[1] as Array[int], "%d %% hull" % int(row[0] * 100.0))
		assert_false(_actions(g).call(&"is_active", HeavyGunshipBrain.BATTERY_PORT), "%d %%: the cue ended after its bursts" % int(row[0] * 100.0))


func test_a_band_change_in_the_middle_of_a_cue_keeps_its_weapon_to_the_end() -> void:
	var h := _world(PORT_SPOT)
	var g := _gunship(h, [_cue(1.5, &"battery", {"side": "port"}), _cue(8.0, &"battery", {"side": "port"})])
	var n := _battery_counter(g, HeavyGunshipBrain.BATTERY_PORT)
	_run_to(_follower(g), 8.0 - DT, func(_t: float) -> void:
		if g.health.current_health == g.health.max_health and n[0] >= 1:
			g.hurt_box.received_damage.emit(int(g.health.max_health * 0.4)))
	assert_eq(n, [8, 0] as Array[int], "the cue that started at full health ends with its bursts")
	_run_to(_follower(g), 8.0 + 4.7 + 0.3)
	assert_eq(n, [8, 10] as Array[int], "the next cue fires the wall")


## Where players fly: a hull parked nose down at view (560, 200), as in level 1, and the player below it. Wherever the healthy hull fires
## its two bursts, a damaged one fires its walls.
func test_from_every_spot_a_healthy_hull_fires_at_a_damaged_one_fires_its_walls() -> void:
	var at := Vector2(560.0, 200.0)
	for spot: Vector2 in [Vector2(160, 560), Vector2(360, 560), Vector2(760, 560), Vector2(960, 560),
			Vector2(160, 650), Vector2(360, 650), Vector2(760, 650), Vector2(960, 650)]:
		var side := "port" if spot.x > at.x else "starboard"
		var id := HeavyGunshipBrain.BATTERY_PORT if side == "port" else HeavyGunshipBrain.BATTERY_STARBOARD
		var totals: Array[int] = []
		for hp: float in [1.0, 0.6, 0.3]:
			var h := _world(spot)
			var g := _gunship(h, [_cue(1.5, &"battery", {"side": side})], at)
			var n := _battery_counter(g, id)
			if hp < 1.0:
				g.health.set_health(int(g.health.max_health * hp))
			_run_cue(g, id)
			totals.append(n[0] + n[1])
		assert_eq(totals, [8, 10, 20] as Array[int], "player at %s" % spot)


# --- Hacker Frigate --------------------------------------------------------------------------------------------------------

func _hacker(path: String, at: Vector2, cue_time: float) -> HackerFrigate:
	var hk := _spawn(path, _route(at, [_cue(cue_time, &"hijack_pulse")])) as HackerFrigate
	for dart in hk.dart_pool().get_children():
		dart.set_physics_process(false)
		(dart.get_node("ProjectileLifetime") as Node).set_physics_process(false)
	return hk


func _hand_rocket(h: RefCounted, at: Vector2) -> homing_missile:
	var r: homing_missile = HOMING_SCENE.instantiate()
	h.root.add_child(r)
	r.global_position = at
	r.set_physics_process(false)
	(r.get_node("ProjectileLifetime") as Node).set_physics_process(false)
	return r


## Ticks the hacker's follower with its live darts ticked by hand after it; records the light per tick.
func _run_hacker(hk: HackerFrigate, until: float, lights: Dictionary = {}, before: Callable = Callable()) -> void:
	var acts := _actions(hk)
	var f := _follower(hk)
	while until - f.route_time() > EPS:
		if before.is_valid():
			before.call(f.route_time() + DT)
		f._physics_process(DT)
		lights[snappedf(f.route_time(), 1e-6)] = hk.state_light().get_state()
		for dart: HijackPulse in acts.call(&"live_darts"):
			dart._physics_process(DT)
			(dart.get_node("ProjectileLifetime") as ProjectileLifetime)._physics_process(DT)


func test_the_hijack_pulse_retargets_an_eligible_rocket_after_its_charge() -> void:
	var h := _world()
	var hk := _hacker(HACKER_PATH, Vector2(640.0, 200.0), 0.5)
	var r := _hand_rocket(h, Vector2(640.0, 500.0))
	assert_true(r.can_be_retargeted(), "precondition: eligible")
	var lights := {}
	_run_hacker(hk, 0.5 + 2.5 + 0.1, lights)
	var acts := _actions(hk)
	var fired: Array = acts.get(&"fired")
	assert_eq(fired.size(), 1, "one dart at the one rocket")
	if fired.size() == 1:
		assert_almost_eq(float(fired[0][0]), _tick_at(0.5 + 0.9), 1e-6, "on the first PULSE tick")
		assert_eq(fired[0][2], r)
	assert_true(r.is_retargeted(), "the rocket is hijacked")
	assert_eq(lights.get(snappedf(_tick_at(0.5 + 0.45), 1e-6)), StateLight.State.CHARGING, "CHARGING through the charge")
	assert_eq(lights.get(snappedf(_tick_at(0.5 + 0.9), 1e-6)), StateLight.State.COMMIT, "COMMIT in the window")
	assert_eq(hk.state_light().get_state(), StateLight.State.OFF, "OFF after it")
	assert_eq(hk.tell_kind(), &"", "the tell folded")
	assert_eq(int(acts.call(&"phase")), 0)
	# Out of view: no dart.
	var h2 := _world()
	var hk2 := _hacker(HACKER_PATH, Vector2(640.0, -200.0), 0.5)
	_hand_rocket(h2, Vector2(640.0, 100.0))
	_run_hacker(hk2, 0.5 + 2.5 + 0.1)
	assert_eq((_actions(hk2).get(&"fired") as Array).size(), 0, "the hull is above the view: no dart")


func test_damage_during_the_charge_cancels_the_pulse_but_not_during_the_window() -> void:
	# Hit in TELEGRAPH: no window, no dart.
	var h := _world()
	var hk := _hacker(HACKER_PATH, Vector2(640.0, 200.0), 0.5)
	_hand_rocket(h, Vector2(640.0, 500.0))
	var hit := [false]
	_run_hacker(hk, 3.5, {}, func(t: float) -> void:
		if not hit[0] and t >= 0.8:
			hk.health.decrease(1)
			hit[0] = true)
	var acts := _actions(hk)
	assert_eq(int(acts.get(&"damage_cancels")), 1)
	assert_eq((acts.get(&"fired") as Array).size(), 0, "a cancelled charge fires nothing")
	assert_eq(hk.state_light().get_state(), StateLight.State.OFF)
	assert_eq(hk.tell_kind(), &"")
	# Hit in PULSE: the window goes on.
	var h2 := _world()
	var hk2 := _hacker(HACKER_PATH, Vector2(640.0, 200.0), 0.5)
	var hit2 := [false]
	_run_hacker(hk2, 1.6, {}, func(t: float) -> void:
		if not hit2[0] and t >= 1.5:
			hk2.health.decrease(1)
			hit2[0] = true)
	assert_eq(int(_actions(hk2).call(&"phase")), 2, "still in the window")
	_hand_rocket(h2, Vector2(640.0, 500.0))
	_run_hacker(hk2, 1.7)
	assert_eq((_actions(hk2).get(&"fired") as Array).size(), 1, "it still darts")
	# cancel() (the EMP path) during the charge: no window.
	var h3 := _world()
	var hk3 := _hacker(HACKER_PATH, Vector2(640.0, 200.0), 0.5)
	_hand_rocket(h3, Vector2(640.0, 500.0))
	_run_hacker(hk3, 0.8)
	_actions(hk3).cancel()
	_run_hacker(hk3, 3.5)
	assert_eq((_actions(hk3).get(&"fired") as Array).size(), 0)
	assert_eq(hk3.state_light().get_state(), StateLight.State.OFF)


func test_the_disruptor_locks_the_player_at_the_window_end_on_a_route() -> void:
	for path: String in [DISRUPTOR_PATH, HACKER_PATH]:
		var h := _world()
		h.player.remove_from_group(&"player")
		var probe := _LockProbe.new()
		probe.add_to_group(&"player")
		h.root.add_child(probe)
		probe.global_position = Vector2(640.0, 640.0)
		var hk := _hacker(path, Vector2(640.0, 200.0), 0.5)
		_run_hacker(hk, 0.5 + 2.5 + 0.1)
		if path == DISRUPTOR_PATH:
			assert_eq(probe.calls.size(), 1, "locked once")
			if probe.calls.size() == 1:
				assert_almost_eq(float(probe.calls[0][0]), hk.config.pulse_lock_seconds, 1e-6)
				assert_eq(probe.calls[0][1], hk)
		else:
			assert_eq(probe.calls.size(), 0, "the base Hacker locks nothing")


func test_the_hijack_pulse_is_deterministic() -> void:
	var runs: Array = []
	for i in 2:
		var h := _world()
		var hk := _hacker(HACKER_PATH, Vector2(640.0, 200.0), 0.5)
		var rockets: Array = []
		for x in [520.0, 640.0, 760.0, 900.0]:
			rockets.append(_hand_rocket(h, Vector2(x, 520.0)))
		_run_hacker(hk, 0.5 + 2.5 + 0.1)
		var log: Array = []
		for f: Array in _actions(hk).get(&"fired"):
			log.append([snappedf(float(f[0]), 1e-6), rockets.find(f[2])])
		runs.append(log)
	assert_eq((runs[0] as Array).size(), 3, "capped at max_claims_per_pulse")
	assert_eq(runs[0], runs[1])


# --- Support Ship ----------------------------------------------------------------------------------------------------------

const WARD_AT := Vector2(640.0, 300.0)
const SUPPORT_AT := Vector2(640.0, 150.0)


## The named route Fighter and a route support cued to ward it at `cue_time`.
func _ward_pair(params: Dictionary, cue_time := 0.2, hand_ticked := true) -> Array:
	var partner := _spawn(FIGHTER_PATH, _route(WARD_AT), &"ward_me", hand_ticked)
	var p := {"target": "ward_me"}
	p.merge(params, true)
	var sup := _spawn(SUPPORT_PATH, _route(SUPPORT_AT, [_cue(cue_time, &"ward", p)]), &"sup", hand_ticked) as SupportShip
	return [partner, sup]


## Ticks the support's follower and then, by hand, every projected shield on `partner`.
func _run_support(sup: SupportShip, partner: Node, until: float, after: Callable = Callable()) -> void:
	_run_to(_follower(sup), until, func(t: float) -> void:
		_tick_shields(partner)
		if after.is_valid():
			after.call(t))


func _tick_shields(partner: Variant) -> void:
	if not is_instance_valid(partner):
		return
	for c in (partner as Node).get_children():
		if c is EnemyShield:
			c.set_physics_process(false)
			(c as EnemyShield)._physics_process(DT)


func _projected(partner: Node) -> EnemyShield:
	return partner.get_node_or_null(^"ProjectedShield") as EnemyShield


func test_a_ward_cue_shields_the_named_route_driven_partner_and_sustains_it() -> void:
	var h := _world()
	var pair := _ward_pair({"seconds": 3.0})
	var partner := pair[0] as BaseEnemy
	var sup := pair[1] as SupportShip
	assert_true(partner.is_route_driven(), "precondition: a route ship")
	assert_false(partner.is_ai_driven(), "precondition: the brain's ward filter would refuse it")
	var cfg := sup.config
	_run_support(sup, partner, 0.2 + cfg.projector_unfold_seconds + 2.0 * DT)
	var s := _projected(partner)
	assert_not_null(s, "the shield is up once the dish is open")
	if s == null:
		return
	assert_true(partner.hurt_box.has_absorber(), "in the partner's absorber slot")
	assert_true(sup.tether.visible, "the tether is drawn")
	assert_almost_eq(s.arc_deg, cfg.assault_shield_arc_deg, 1e-6)
	var lapses := [0]
	s.lapsed.connect(func() -> void: lapses[0] += 1)
	_run_support(sup, partner, 2.6)
	assert_eq(lapses[0], 0, "sustained for 2 s, far past its 0.3 s heartbeat")
	assert_true(_actions(sup).busy())
	# Negative control: no more sustain -> it lapses within its heartbeat + a tick.
	_actions(sup).cancel()
	for i in int(ceilf((s.heartbeat + DT) / DT)) + 1:
		_tick_shields(partner)
	assert_eq(lapses[0], 1, "unsustained, it lapses")
	assert_false(sup.tether.visible)
	assert_almost_eq(sup.projector.scale.y, 0.0, 1e-4, "cancel folds the dish")


func test_a_ward_lapses_out_of_range_and_is_reprojected_back_in_range() -> void:
	var h := _world()
	var pair := _ward_pair({"seconds": 10.0})
	var partner := pair[0] as BaseEnemy
	var sup := pair[1] as SupportShip
	_run_support(sup, partner, 1.0)
	var first := _projected(partner)
	assert_not_null(first)
	var lapses := [0]
	if first != null:
		first.lapsed.connect(func() -> void: lapses[0] += 1)
	partner.global_position = Vector2(640.0, 700.0)  # 550 px off: beyond beam_range 380 (its follower is not ticked)
	_run_support(sup, partner, 1.5)
	assert_eq(lapses[0], 1, "out of range it is no longer sustained")
	assert_false(sup.tether.visible, "no tether out of range")
	assert_null(_actions(sup).call(&"shield"), "the action dropped its lapsed shield")
	partner.global_position = WARD_AT
	_run_support(sup, partner, 2.2)
	var second := _actions(sup).call(&"shield") as EnemyShield
	assert_not_null(second, "back in range: projected again")
	assert_ne(second, first, "a new shield")
	if second != null:
		assert_eq(second.get_parent(), partner, "on the partner")
		assert_true(partner.hurt_box.has_absorber(), "in its absorber slot")


func test_a_ward_ends_when_its_partner_dies_its_time_runs_out_or_on_unward() -> void:
	# Partner killed.
	var h := _world()
	var pair := _ward_pair({"seconds": 10.0})
	var partner := pair[0] as BaseEnemy
	var sup := pair[1] as SupportShip
	_run_support(sup, partner, 1.0)
	assert_not_null(_projected(partner))
	partner.health.decrease(partner.health.current_health)
	_run_support(sup, partner, 1.0 + 2.0 * DT)
	var acts := _actions(sup)
	assert_false(acts.busy(), "the ward ended with its partner")
	assert_null(acts.call(&"ward"))
	assert_null(acts.call(&"shield"), "nothing sustained")
	assert_false(sup.tether.visible)
	# Time runs out.
	var h2 := _world()
	var pair2 := _ward_pair({"seconds": 1.0})
	var p2 := pair2[0] as BaseEnemy
	var sup2 := pair2[1] as SupportShip
	_run_support(sup2, p2, 1.1)
	var s2 := _projected(p2)
	assert_not_null(s2)
	var lapses := [0]
	if s2 != null:
		s2.lapsed.connect(func() -> void: lapses[0] += 1)
	_run_support(sup2, p2, 1.2 + 0.3 + 2.0 * DT)
	assert_false(_actions(sup2).busy(), "ended after its seconds")
	assert_eq(lapses[0], 1, "the shield lapsed on its heartbeat")
	# unward.
	var h3 := _world()
	var pair3 := _ward_pair({"seconds": 10.0})
	var sup3 := pair3[1] as SupportShip
	_run_support(sup3, pair3[0], 1.0)
	assert_true(_actions(sup3).start(&"unward", {}), "unward ends a running ward")
	assert_false(_actions(sup3).busy())
	assert_false(_actions(sup3).start(&"unward", {}), "and is refused with none running")


func test_a_ward_cue_is_refused_for_a_missing_or_unfit_partner_and_never_displaces_an_absorber() -> void:
	var h := _world()
	var pair := _ward_pair({"seconds": 10.0}, 100.0)  # its own cue far away
	var partner := pair[0] as BaseEnemy
	var sup := pair[1] as SupportShip
	var other_support := _spawn(SUPPORT_PATH, _route(Vector2(400.0, 150.0)), &"sup2")
	var carrier := _spawn(CARRIER_PATH, _route(Vector2(900.0, 200.0)), &"carrier")
	var acts := _actions(sup)
	assert_false(acts.start(&"ward", {"target": "nobody"}), "a missing name is refused")
	assert_false(acts.start(&"ward", {}), "no target is refused")
	assert_false(acts.start(&"ward", {"target": "sup"}), "itself is refused")
	assert_false(acts.start(&"ward", {"target": "sup2"}), "another support is refused")
	if carrier != null:
		assert_false(acts.start(&"ward", {"target": "carrier"}), "an armoured Carrier (accepts_ward false) is refused")
	assert_true(acts.start(&"ward", {"target": "ward_me"}), "the fighter is accepted")
	assert_false(acts.start(&"ward", {"target": "ward_me"}), "a second ward while busy is refused")
	acts.cancel()
	# A dead partner is refused (`live_spawn()` drops a dying ship).
	var victim := _spawn(FIGHTER_PATH, _route(Vector2(800.0, 300.0)), &"victim")
	victim.health.decrease(victim.health.current_health)
	assert_false(acts.start(&"ward", {"target": "victim"}), "a dead partner is refused")
	assert_not_null(other_support)
	# Never displaces: the partner's slot already held.
	var held := EnemyShield.new()
	partner.add_child(held)
	assert_true(held.attach(partner.hurt_box))
	held.set_physics_process(false)
	assert_true(acts.start(&"ward", {"target": "ward_me"}))
	_run_to(_follower(sup), 1.0)
	assert_null(_projected(partner), "no ProjectedShield over another absorber")
	assert_true(partner.hurt_box.has_absorber())
	assert_true(sup.tether.visible, "the tether still shows")


func test_a_warded_route_partner_absorbs_a_real_player_bullet() -> void:
	var h := _world()
	_scale_clock()
	var pair := _ward_pair({"seconds": 4.0}, 0.1, false)
	var partner := pair[0] as BaseEnemy
	var sup := pair[1] as SupportShip
	for i in 60:  # wait for the shield (0.1 + 0.4 s unfold), at most 1 s of physics
		if _projected(partner) != null:
			break
		await wait_physics_frames(1)
	var s := _projected(partner)
	assert_not_null(s, "the shield went up on real physics")
	if s == null:
		return
	var hp := partner.health.current_health
	var absorbed := [0]
	partner.hurt_box.hit_absorbed.connect(func(_a = null, _b = null) -> void: absorbed[0] += 1)
	var points := s.points()
	# From below (the player's side, where the shield faces), nose up.
	var b: Node2D = BULLET_SCENE.instantiate()
	h.root.add_child(b)
	b.global_position = partner.global_position + Vector2(0.0, 140.0)
	b.rotation = 0.0
	if b.has_signal("expired"):
		b.expired.connect(b.queue_free)
	await wait_physics_frames(20)
	assert_eq(absorbed[0], 1, "the projected shield took the hit")
	assert_eq(partner.health.current_health, hp, "the partner's hull took nothing")
	assert_lt(s.points() if is_instance_valid(s) else 0, points, "the shield paid for it")
	assert_true(_actions(sup).busy())


# --- clock --------------------------------------------------------------------------------------------------------------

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


func _restore_clock() -> void:
	if not _clock_scaled:
		return
	_clock_scaled = false
	Engine.time_scale = _saved_time_scale
	Engine.physics_ticks_per_second = _saved_ticks
	Engine.max_physics_steps_per_frame = _saved_max_steps
