## Every gun on a big ship checks its own line: `TurretMount.line_clear()` casts from the muzzle, not from the hull centre
## (docs/plans/cmug2tp2h00abm52wh93kw10d/3-plan.md §2.2). INTENT tests.
##
## Real physics at 16x in both harnesses. Each ship is hand-ticked once per physics frame and pinned where it was spawned, so
## the rays are real and the geometry does not move. The control of every blocked row is the old rule: the centre ray
## (`EnemyBrain.can_see_player()`) reads clear in the same layout.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const DREADNOUGHT := preload("res://tests/helpers/dreadnought_fixture.gd")
const GUNSHIP_SCENE: PackedScene = preload("res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn")
const CARRIER_SCENE: PackedScene = preload("res://assault/scenes/enemies/carrier/carrier.tscn")
const FORTRESS_SCENE: PackedScene = preload("res://assault/scenes/enemies/space_fortress/space_fortress.tscn")
const WRECK_MEDIUM: PackedScene = preload("res://assault/scenes/hazards/wreck/wreck_medium.tscn")
const FIXTURE_MOUNT: GDScript = preload("res://tests/helpers/fixture_turret_mount.gd")

const MODES := ["open_space", "assault"]
const DT := 1.0 / 60.0
## The ship's spot: inside the Assault view with every mount pivot in it.
const POS := Vector2(640.0, 300.0)
## Ticks a gun is watched: enough to turn onto a still player from any scan offset and finish any telegraph.
const WINDOW := 120
## Clearance the other ray keeps from the wreck's edge, px.
const MARGIN := 5.0
const _SPEEDUP: int = 16

var _saved_time_scale: float = 1.0
var _saved_ticks: int = 60
var _saved_max_steps: int = 8


func before_each() -> void:
	_saved_time_scale = Engine.time_scale
	_saved_ticks = Engine.physics_ticks_per_second
	_saved_max_steps = Engine.max_physics_steps_per_frame
	Engine.physics_ticks_per_second = _saved_ticks * _SPEEDUP
	Engine.max_physics_steps_per_frame = _saved_max_steps * _SPEEDUP
	Engine.time_scale = _saved_time_scale * _SPEEDUP


func after_each() -> void:
	Engine.time_scale = _saved_time_scale
	Engine.physics_ticks_per_second = _saved_ticks
	Engine.max_physics_steps_per_frame = _saved_max_steps


func _world(mode: String):
	var h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	if h.is_assault:
		# The camera stands still: following the player would pan the ship out of view and move the geometry mid-row.
		var camera := h.root.get_node("ArenaCamera") as Node
		camera.set_process(false)
		camera.set_physics_process(false)
	return h


func _wreck(h, at: Vector2) -> Wreck:
	var wreck := WRECK_MEDIUM.instantiate() as Wreck
	h.root.add_child(wreck)
	wreck.global_position = at
	wreck.set_physics_process(false)  # after `add_child`, or `_ready` switches it back on and an Assault wreck drifts
	return wreck


func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


## [param n] physics frames, the ship ticked by hand in each and put back where it was. Stops early once [param done] answers true.
func _run(ship: CharacterBody2D, n: int, done: Callable = Callable()) -> void:
	var at := ship.global_position
	var rot := ship.rotation
	for i in n:
		await get_tree().physics_frame
		ship._physics_process(DT)
		ship.global_position = at
		ship.rotation = rot
		if done.is_valid() and done.call():
			return


## Where [param mount]'s muzzle is once it aims at [param at].
func _aimed_muzzle(mount: TurretMount, at: Vector2) -> Vector2:
	var length := mount.muzzle_position().distance_to(mount.global_position)
	return mount.global_position + mount.global_position.direction_to(at) * length


## A wreck centre on the segment `from`->`to` whose circle stays clear of the segment `other`->`to`.
func _spot(from: Vector2, to: Vector2, other: Vector2, radius: float) -> Vector2:
	var d := radius + 4.0
	while d < from.distance_to(to) - radius:
		var at := from + from.direction_to(to) * d
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at, other, to)) >= radius + MARGIN \
				and at.distance_to(other) >= radius + MARGIN:
			return at
		d += 4.0
	return Vector2.INF


func _muzzle_ray(ship: CharacterBody2D, mount: TurretMount, to: Vector2) -> bool:
	var exclude: Array[RID] = [ship.get_rid()]
	return LineOfSight.clear(ship.get_world_2d().direct_space_state, _aimed_muzzle(mount, to), to, exclude)


func _shots(mount: TurretMount) -> Array:
	var fired: Array = []
	mount.round_fired.connect(func(p: Node2D) -> void: fired.append(p))
	return fired


## The two layouts of one gun: blocked by a wreck the old centre ray does not see (nothing leaves, from the first tick), then the
## mirror case, a wreck on the centre line that the muzzle is clear of (it fires). Returns the wreck and both its spots.
func _check_gun(h, ship: CharacterBody2D, mount: TurretMount, brain: EnemyBrain, player: Vector2, label: String) -> Dictionary:
	h.player.global_position = player
	var fired := _shots(mount)
	var radius := 25.0
	var muzzle := _aimed_muzzle(mount, player)
	var in_line := _spot(muzzle, player, ship.global_position, radius)
	var on_centre := _spot(ship.global_position, player, muzzle, radius)
	assert_true(in_line.is_finite() and on_centre.is_finite(), "%s: the layout has both spots" % label)
	var wreck := _wreck(h, in_line)
	assert_almost_eq(wreck.body_radius(), radius, 0.01, "%s: a medium wreck" % label)
	await _settle()
	await get_tree().physics_frame
	assert_true(brain.can_see_player(), "%s: control - the old centre ray reads clear" % label)
	assert_false(_muzzle_ray(ship, mount, player), "%s: the wreck is in the muzzle's way" % label)

	await _run(ship, WINDOW)
	assert_eq(fired.size(), 0, "%s: no round with a wreck in the gun's own way" % label)
	assert_lte(mount.aim_error(), deg_to_rad(mount.fire_cone_deg) * 0.5, "%s: although it is on target" % label)
	assert_eq(mount.cooldown_left(), 0.0, "%s: and its cooldown is over" % label)

	wreck.global_position = on_centre
	await _settle()
	assert_false(brain.can_see_player(), "%s: control - the old centre ray is now blocked" % label)
	assert_true(_muzzle_ray(ship, mount, player), "%s: the muzzle is clear" % label)
	await _run(ship, WINDOW, func() -> bool: return not fired.is_empty())
	assert_gt(fired.size(), 0, "%s: it fires past a wreck that is only in the hull centre's way" % label)
	return {"wreck": wreck, "in_line": in_line, "fired": fired}


# ── The four big ships ──────────────────────────────────────────────────────────────────────────────────────────────

func test_a_heavy_gunship_battery_holds_and_cuts_its_burst(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var g := GUNSHIP_SCENE.instantiate() as HeavyGunship
	var brain := g.get_node("Brain") as HeavyGunshipBrain
	brain.start_engaged = true
	brain.rng_seed = 1
	g.config.engage_seconds = 1000.0
	g.position = POS
	g.collision_mask = 0
	h.root.add_child(g)
	g.set_physics_process(false)
	var mount: TurretMount = g.get_node("Modules/BatteryPort").mounts()[0]
	var player := mount.global_position + Vector2.from_angle(deg_to_rad(-76.0)) * 500.0
	var seen: Dictionary = await _check_gun(h, g, mount, brain, player, "%s gunship" % mode)

	# A burst already in FIRE stops when the wreck moves into the line.
	var fired: Array = seen["fired"]
	assert_eq(mount.phase(), TurretMount.Phase.FIRE, "%s: the burst is running after its first round" % mode)
	(seen["wreck"] as Wreck).global_position = seen["in_line"]
	var before := fired.size()
	# The body moves in the space on the next physics step; the ship is not ticked until then.
	await get_tree().physics_frame
	await _run(g, 1)
	assert_eq(fired.size(), before, "%s: no round on the tick the line closes" % mode)
	assert_ne(mount.phase(), TurretMount.Phase.FIRE, "%s: the burst is cut" % mode)
	await _run(g, 30)
	assert_eq(fired.size(), before, "%s: and none after it" % mode)


func test_a_carrier_battery_holds_behind_its_own_wreck(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var c := CARRIER_SCENE.instantiate() as Carrier
	var brain := c.get_node("Brain") as CarrierBrain
	brain.start_engaged = true
	brain.rng_seed = 1
	c.config.first_launch_delay = 1.0e6
	c.config.launch_count = 0
	c.config.assault_launch_count = 0
	c.position = POS
	c.collision_mask = 0
	h.root.add_child(c)
	c.set_physics_process(false)
	var mount: TurretMount = c.get_node("Modules/GunPort").mounts()[0]
	var player := mount.global_position + Vector2.from_angle(deg_to_rad(-70.0)) * 500.0
	await _check_gun(h, c, mount, brain, player, "%s carrier" % mode)


func _fortress(h) -> SpaceFortress:
	var f := FORTRESS_SCENE.instantiate() as SpaceFortress
	f.config.escort_cap_open_space = 0
	f.config.escort_cap_assault = 0
	for key in ["spoke_period", "critical_spoke_period", "ring_period", "critical_ring_period", "core_ring_period"]:
		f.config.set(key, 1.0e6)
	var brain := f.get_node("Brain") as FortressBrain
	brain.start_engaged = true
	brain.rng_seed = 1
	f.position = POS
	f.collision_mask = 0
	h.root.add_child(f)
	f.set_physics_process(false)
	return f


func test_a_fortress_battery_holds_behind_its_own_wreck(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var f := _fortress(h)
	var mount: TurretMount = f.part(&"battery_spread").mounts()[0]
	var player := mount.global_position + Vector2.DOWN * 400.0  # inside the spread cannon's 420 px reach
	await _check_gun(h, f, mount, f.get_node("Brain") as EnemyBrain, player, "%s fortress" % mode)


func test_a_dreadnought_broadside_gun_holds_behind_its_own_wreck(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	# Not quiet: a quiet boss closes its attack gate. The turn cap is opened so the hunt's turning never holds a broadside.
	var d: Dreadnought = DREADNOUGHT.spawn(h, {"pos": POS, "quiet": false, "props": {
		"ram_first_delay": 1.0e6, "escort_cap_open_space": 0, "escort_cap_assault": 0, "broadside_fire_turn_cap": 1.0e6}})
	d.collision_mask = 0
	var mount: TurretMount = d.part(&"broadside_port").mounts()[1]
	var player := mount.global_position + Vector2.from_angle(deg_to_rad(-19.0)) * 450.0
	await _check_gun(h, d, mount, d.get_node("Brain") as EnemyBrain, player, "%s dreadnought" % mode)


func test_a_rocket_battery_fires_past_the_wreck(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var f := _fortress(h)
	var mount: TurretMount = f.part(&"battery_missiles").mounts()[0]
	var player := mount.global_position + Vector2.UP * 500.0
	h.player.global_position = player
	var fired := _shots(mount)
	_wreck(h, mount.global_position.lerp(player, 0.3))
	await _settle()
	assert_false(_muzzle_ray(f, mount, player), "%s: the wreck is in the battery's way" % mode)
	await _run(f, WINDOW, func() -> bool: return not fired.is_empty())
	assert_gt(fired.size(), 0, "%s: curving ordnance fires past cover" % mode)


# ── A red hull light means a gun can fire (Phase 20 t5) ─────────────────────────────────────────────────────────────

## One wreck just before the player, where every gun's ray converges. Each of [param mounts] is checked to be blocked by it.
func _wreck_in_every_line(h, ship: CharacterBody2D, mounts: Array[TurretMount], player: Vector2, label: String) -> Wreck:
	h.player.global_position = player
	var wreck := _wreck(h, player + player.direction_to(ship.global_position) * 40.0)
	await _settle()
	for mount in mounts:
		assert_false(_muzzle_ray(ship, mount, player), "%s: precondition: the wreck is in %s's way" % [label, mount.get_path()])
	return wreck


## With every line blocked the guns still track, and the hull light is never red; the wreck gone, it is.
func _check_red(h, ship: CharacterBody2D, mounts: Array[TurretMount], player: Vector2, label: String) -> void:
	var light := ship.get_node("StateLight") as StateLight
	var wreck := await _wreck_in_every_line(h, ship, mounts, player, label)
	var red: Array = [0]
	await _run(ship, 30, func() -> bool:
		red[0] += 1 if light.get_state() == StateLight.State.ARMED else 0
		return false)
	for mount in mounts:
		assert_eq(mount.phase(), TurretMount.Phase.TRACK, "%s: precondition: a blocked gun still tracks" % label)
	assert_eq(red[0], 0, "%s: no red with a wreck in every gun's line" % label)
	wreck.queue_free()
	await _settle()
	await _run(ship, WINDOW, func() -> bool: return light.get_state() == StateLight.State.ARMED)
	assert_eq(light.get_state(), StateLight.State.ARMED, "%s: control: red with the lines clear" % label)


func test_a_heavy_gunships_hull_light_is_red_only_when_a_gun_can_fire(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var g := GUNSHIP_SCENE.instantiate() as HeavyGunship
	var brain := g.get_node("Brain") as HeavyGunshipBrain
	brain.start_engaged = true
	brain.rng_seed = 1
	g.config.engage_seconds = 1000.0
	g.position = POS
	g.collision_mask = 0
	h.root.add_child(g)
	g.set_physics_process(false)
	var mounts: Array[TurretMount] = []
	for id: StringName in HeavyGunshipBrain.GUN_PARTS:
		mounts.append(g.armed_mount(g.modular_hull().module(id)))
	await _check_red(h, g, mounts, POS + Vector2(500.0, 0.0), "%s gunship" % mode)


func test_a_carriers_hull_light_is_red_only_when_a_gun_can_fire(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var c := CARRIER_SCENE.instantiate() as Carrier
	var brain := c.get_node("Brain") as CarrierBrain
	brain.start_engaged = true
	brain.rng_seed = 1
	c.config.first_launch_delay = 1.0e6
	c.config.launch_count = 0
	c.config.assault_launch_count = 0
	c.position = POS
	c.collision_mask = 0
	h.root.add_child(c)
	c.set_physics_process(false)
	var bank: TurretMount = brain.missile_mount()
	var guns: Array[TurretMount] = brain.battery_mounts()
	guns.append_array([brain.bow_mount(), brain.stern_mount()])
	var player := POS + Vector2(500.0, 0.0)
	assert_gt(500.0, c.config.missile_min_range, "%s: precondition: in the bank's range" % mode)
	var all: Array[TurretMount] = guns.duplicate()
	all.append(bank)
	await _check_red(h, c, all, player, "%s carrier" % mode)

	# The bank alone: held in `screen` it lights nothing, though its line is clear.
	assert_false(brain.weapon_armed(CarrierBrain.DORSAL), "%s: precondition: the bank is held" % mode)
	for mount in guns:
		mount.power_down()
	var light := c.get_node("StateLight") as StateLight
	await _run(c, 30)
	assert_eq(bank.phase(), TurretMount.Phase.TRACK, "%s: precondition: the held bank tracks" % mode)
	assert_eq(light.get_state(), StateLight.State.OFF, "%s: a held bank shows no red" % mode)
	brain.on_boss_phase(CarrierBrain.CORE_EXPOSED)
	await _run(c, WINDOW, func() -> bool: return light.get_state() == StateLight.State.ARMED)
	assert_eq(light.get_state(), StateLight.State.ARMED, "%s: control: the armed bank does" % mode)


# ── The mount's own rule, on a fixture mount ────────────────────────────────────────────────────────────────────────

const TARGET_AT := Vector2(1040.0, 300.0)


## A sight blocker that is neither a hazard nor an asteroid, so it does not by itself make the mount cast.
class Blocker extends StaticBody2D:
	func blocks_line_of_sight() -> bool:
		return true


func _fixture(h) -> TurretMount:
	var holder := Node2D.new()
	holder.position = POS
	h.root.add_child(holder)
	var mount := FIXTURE_MOUNT.new() as TurretMount
	mount.rest_bearing_deg = 0.0
	holder.add_child(mount)
	mount.setup(holder, {}, &"g_fixture")
	mount.rotation = 0.0
	h.player.global_position = TARGET_AT
	return mount


func _blocker(h) -> Blocker:
	var body := Blocker.new()
	body.collision_layer = CollisionLayers.ENVIRONMENT
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 25.0
	shape.shape = circle
	body.add_child(shape)
	body.position = POS.lerp(TARGET_AT, 0.5)
	h.root.add_child(body)
	return body


func test_no_ray_is_cast_without_blockers_and_the_first_one_with_them_is_real() -> void:
	var h = _world("open_space")
	var mount := _fixture(h)
	_blocker(h)
	await _settle()
	assert_eq(Hazards.count(), 0, "precondition: no hazard in the world")
	assert_null(get_tree().get_first_node_in_group(LineOfSight.BLOCKER_GROUP), "precondition: no asteroid")
	var target := TargetInfo.of(h.player)
	assert_true(mount.line_clear(target), "no hazard, no asteroid: no ray, even past a body that would stop one")
	h.player.add_to_group(LineOfSight.BLOCKER_GROUP)  # anything in the group makes the mount cast
	assert_false(mount.line_clear(target), "the first answer that matters is a real ray, never a default clear")


func test_the_cached_answer_is_refreshed_when_it_matters_or_goes_stale() -> void:
	var h = _world("open_space")
	var mount := _fixture(h)
	var body := _blocker(h)
	h.player.add_to_group(LineOfSight.BLOCKER_GROUP)
	await _settle()
	var target := TargetInfo.of(h.player)
	var away := body.position + Vector2(0.0, 500.0)

	# TRACK with the cooldown running: the answer is kept for LINE_REFRESH_TICKS.
	mount._phase = TurretMount.Phase.TRACK
	mount._cooldown_left = 100.0
	assert_false(mount.line_clear(target))
	var cast_at := Engine.get_physics_frames()
	body.position = away
	await _settle()
	assert_false(mount.line_clear(target), "kept while it does not matter")
	while Engine.get_physics_frames() - cast_at <= TurretMount.LINE_REFRESH_TICKS:
		await get_tree().physics_frame
	assert_true(mount.line_clear(target), "and cast again once it is old")

	# TELEGRAPH, FIRE, and TRACK about to telegraph cast every time.
	mount._cooldown_left = 0.0
	for phase in [TurretMount.Phase.TELEGRAPH, TurretMount.Phase.FIRE, TurretMount.Phase.TRACK]:
		mount._phase = phase
		mount._aim_point = TARGET_AT
		body.position = POS.lerp(TARGET_AT, 0.5)
		await _settle()
		assert_false(mount.line_clear(target), "phase %d: the line that just closed is seen" % phase)
		body.position = away
		await _settle()
		assert_true(mount.line_clear(target), "phase %d: and the one that just opened" % phase)

	# `scan()` (no target, an EMP, a suspension) puts the answer out of date.
	mount._cooldown_left = 100.0
	body.position = POS.lerp(TARGET_AT, 0.5)
	await _settle()
	mount.scan(DT)
	mount.rotation = 0.0
	assert_false(mount.line_clear(target), "the first answer after a scan is a real ray")


func test_a_tick_outside_the_physics_step_counts_the_line_as_clear() -> void:
	var h = _world("open_space")
	var mount := _fixture(h)
	_blocker(h)
	h.player.add_to_group(LineOfSight.BLOCKER_GROUP)
	await _settle()
	await get_tree().process_frame
	assert_false(Engine.is_in_physics_frame(), "precondition: between physics steps")
	assert_true(mount.line_clear(TargetInfo.of(h.player)))
