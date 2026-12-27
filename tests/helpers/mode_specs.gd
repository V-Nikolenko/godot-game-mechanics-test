## The both-modes table and specs behind `tests/integration/test_mode_compatibility.gd` (Phase 17 t13; epic plan
## docs/plans/cmug256vl006dm52w4lr1k3yt/3-plan.md §2.13).
##
## `SPECS` holds one entry per enemy scene: `{spec, params, kill, phases}`. `spec` names one of the family specs below, `params`
## carry that family's own geometry and `kill` how it dies (omitted = a lethal hit on the root hurtbox). `phases` (omitted = not
## run) is the params of the `phases` spec, one dictionary or an array of them, one per ladder: the Carrier and the Heavy
## Gunship (Phase 18 t16), the Space Fortress and the Dreadnought's two tracks (Phase 20 t14). **A new enemy scene owes an
## entry here**, or the gate fails.
##
## Every spec is `(harness, scene, params) -> PackedStringArray` of problems (empty = passed), run by `run_in_both()` with the
## SAME params in an `EnemyAIHarness.open_space()` and an `assault()` world. **No spec reads `harness.is_assault`**: only the
## constraint differs between the two runs. Everything is hand-ticked.
##
## The "assault" world here is the constrained brain (boss escorts, `OWN` spawns). A level ship flies a route with its brain
## suspended; `route_problems()` covers that half: every routed family has its own route actions.
##
## No `class_name`: test-only, preload it.
extends RefCounted

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")

const ENEMY_ROOT := "res://assault/scenes/enemies"
const BASE_ENEMY: Script = preload("res://assault/scenes/enemies/base_enemy.gd")
const ENEMY_MOVER: Script = preload("res://global/enemy_ai/enemy_mover.gd")

const DT := 1.0 / 60.0

## The shared spec's geometry: spawn, player, and how long it is ticked.
const SHARED_SPAWN := Vector2(640.0, 200.0)
const SHARED_PLAYER := Vector2(640.0, 560.0)
const SHARED_TICKS := 60

const TWIN_PAIR_SPAWN: PackedScene = preload("res://assault/scenes/enemies/twin_laser_drone/twin_laser_pair_spawn.tscn")
const FIGHTER: PackedScene = preload("res://assault/scenes/enemies/fighter/fighter.tscn")
const DEFENSE_TURRET: PackedScene = preload("res://assault/scenes/enemies/defense_turret/defense_turret.tscn")
const POWER_SOURCE: PackedScene = preload("res://assault/scenes/enemies/power_source/power_source.tscn")
const LASER_FENCE: PackedScene = preload("res://assault/scenes/structures/laser_fence/laser_fence.tscn")

const _E := "res://assault/scenes/enemies/"

const SPECS := {
	_E + "fighter/fighter.tscn": {"spec": &"engages", "params": {
		"pos": Vector2(400, 80), "player": Vector2(640, 360), "seconds": 5.5, "phases": [FighterBrain.Phase.RUN_IN]}},
	_E + "gatling_interceptor/gatling_interceptor.tscn": {"spec": &"engages", "params": {
		"pos": Vector2(640, 60), "player": Vector2(640, 360), "seconds": 4.0,
		"phases": [GatlingInterceptorBrain.Phase.STREAM]}},
	_E + "bomber/bomber.tscn": {"spec": &"engages", "params": {
		"pos": Vector2(100, 60), "player": Vector2(640, 360), "seconds": 4.0, "phases": [BomberBrain.Phase.RUN]}},
	_E + "sniper/sniper.tscn": {"spec": &"engages", "params": {
		"pos": Vector2(640, 80), "player": Vector2(640, 560), "seconds": 8.0, "phases": [SniperBrain.Phase.AIM]}},
	_E + "ram_corvette/ram_corvette.tscn": {"spec": &"engages", "kill": &"plates", "params": {
		"pos": Vector2(200, 120), "player": Vector2(640, 360), "seconds": 3.0, "phases": [RamCorvetteBrain.Phase.WIND_UP]}},
	_E + "swarm_drone/swarm_drone.tscn": {"spec": &"engages", "params": {
		"pos": Vector2(640, 60), "player": Vector2(640, 360), "seconds": 4.0, "phases": [SwarmDroneBrain.Phase.WINDUP]}},
	_E + "razor_drone/razor_drone.tscn": {"spec": &"engages", "params": {
		"pos": Vector2(640, 60), "player": Vector2(640, 360), "seconds": 6.0,
		"phases": [RazorDroneBrain.Phase.WINDUP, RazorDroneBrain.Phase.FEINT_WINDUP]}},
	_E + "missile_corvette/missile_corvette.tscn": {"spec": &"engages", "params": {
		"pos": Vector2(640, 60), "player": Vector2(640, 620), "seconds": 6.0,
		"phases": [MissileCorvetteBrain.Phase.TELEGRAPH]}},
	_E + "mine_layer/mine_layer.tscn": {"spec": &"engages", "params": {
		"pos": Vector2(640, 60), "player": Vector2(640, 360), "seconds": 5.0, "phases": [MineLayerBrain.Phase.LAY]}},
	# 520 px: inside `min_range` 420 they break off first, beyond `pulse_trigger_range` 870 they never start.
	_E + "hacker_frigate/hacker_frigate.tscn": {"spec": &"engages", "params": {
		"pos": Vector2(640, 100), "player": Vector2(640, 620), "seconds": 4.0,
		"phases": [HackerFrigateBrain.Phase.TELEGRAPH]}},
	_E + "hacker_disruptor/hacker_disruptor.tscn": {"spec": &"engages", "params": {
		"pos": Vector2(640, 100), "player": Vector2(640, 620), "seconds": 4.0,
		"phases": [HackerFrigateBrain.Phase.TELEGRAPH]}},
	_E + "laser_tender/laser_tender.tscn": {"spec": &"engages", "params": {
		"pos": Vector2(640, 140), "player": Vector2(640, 600), "seconds": 4.0, "phases": [LaserTenderBrain.Phase.LAUNCH]}},
	_E + "heavy_gunship/heavy_gunship.tscn": {"spec": &"engages", "params": {
		"pos": Vector2(640, -100), "player": Vector2(640, 620), "seconds": 6.0,
		"phases": [HeavyGunshipBrain.Phase.BROADSIDE]},
		"phases": {"pos": Vector2(640, 200), "player": Vector2(640, 620), "steps": [{&"hull": 0.6}, {&"hull": 0.3}]}},
	# The crossing is what the corridor changes: it SCREENs without one and CROSSes with one.
	_E + "carrier/carrier.tscn": {"spec": &"engages", "kill": &"core", "params": {
		"pos": Vector2(640, -140), "player": Vector2(640, 620), "seconds": 2.0,
		"phases": [CarrierBrain.Phase.SCREEN, CarrierBrain.Phase.CROSS]},
		"phases": {"pos": Vector2(640, 200), "player": Vector2(640, 620), "steps": [
			{&"gun_port": 0.0, &"gun_starboard": 0.0}, {&"engine_port": 0.0}, {&"core": 0.4}]}},
	_E + "twin_laser_drone/twin_laser_drone.tscn": {"spec": &"pair", "params": {
		"pos": Vector2(560, 60), "player": Vector2(640, 360), "seconds": 4.0}},
	_E + "support_ship/support_ship.tscn": {"spec": &"wards", "params": {
		"pos": Vector2(640, 560), "ally": Vector2(640, 200), "player": Vector2(640, 760), "seconds": 3.0}},
	_E + "defense_turret/defense_turret.tscn": {"spec": &"aims", "params": {
		"pos": Vector2(640, 300), "player": Vector2(640, 600), "seconds": 3.0}},
	_E + "heavy_emplacement/heavy_emplacement.tscn": {"spec": &"aims", "params": {
		"pos": Vector2(640, 300), "player": Vector2(640, 600), "seconds": 3.0}},
	# Off to a corner: a battery's 100 degree arc does not reach straight down.
	_E + "space_fortress/space_fortress.tscn": {"spec": &"aims", "kill": &"core", "params": {
		"pos": Vector2(640, 200), "player": Vector2(860, 560), "seconds": 6.0},
		"phases": {"pos": Vector2(640, 200), "player": Vector2(640, 620), "steps": [
			{&"battery_spread": 0.0, &"battery_pulse": 0.0}, {&"shield_north": 0.0, &"shield_south": 0.0}, {&"core": 0.4}]}},
	_E + "dreadnought/dreadnought.tscn": {"spec": &"aims", "kill": &"core", "params": {
		"pos": Vector2(640, 200), "player": Vector2(640, 600), "seconds": 6.0},
		# Two tracks, each from a fresh ship: the destruction order is free, so a run damages only what its driver listens to.
		"phases": [
			{"pos": Vector2(640, 200), "player": Vector2(640, 620), "steps": [{&"core": 0.35}]},
			{"driver": &"engine_driver", "pos": Vector2(640, 200), "player": Vector2(640, 620), "steps": [
				{&"engine_port": 0.0}, {&"engine_starboard": 0.0}]}]},
	_E + "power_source/power_source.tscn": {"spec": &"structure", "params": {
		"job": &"powers", "pos": Vector2(640, 300), "player": Vector2(640, 600), "seconds": 1.0}},
	_E + "shield_generator/shield_generator.tscn": {"spec": &"structure", "params": {
		"job": &"shields", "pos": Vector2(640, 300), "player": Vector2(640, 600), "seconds": 1.0}},
	_E + "laser_emitter/laser_emitter.tscn": {"spec": &"structure", "params": {
		"job": &"fence", "pos": Vector2(640, 300), "player": Vector2(640, 600), "seconds": 1.0}},
	_E + "jamming_structure/jamming_structure.tscn": {"spec": &"structure", "params": {
		"job": &"locks", "pos": Vector2(640, 300), "player": Vector2(640, 600), "seconds": 1.5}},
	_E + "sector_jammer/sector_jammer.tscn": {"spec": &"structure", "params": {
		"job": &"locks", "pos": Vector2(640, 300), "player": Vector2(640, 600), "seconds": 1.5}},
	_E + "pulsed_jammer/pulsed_jammer.tscn": {"spec": &"structure", "params": {
		"job": &"locks", "pos": Vector2(640, 300), "player": Vector2(640, 600), "seconds": 1.5}},
	_E + "bonus_drone/bonus_drone.tscn": {"spec": &"target", "params": {
		"pos": Vector2(640, 300), "player": Vector2(640, 360), "seconds": 1.0}},
	_E + "salvage_drone/salvage_drone.tscn": {"spec": &"target", "params": {
		"pos": Vector2(640, 300), "player": Vector2(640, 360), "seconds": 1.0}},
}

## `WaveBuilder` scenes that stand for another enemy: the pair spawn's root is not the drone that flies.
const SPAWNS := {
	_E + "twin_laser_drone/twin_laser_pair_spawn.tscn": _E + "twin_laser_drone/twin_laser_drone.tscn",
}

## `WaveBuilder` enemies with a mover that need no route actions, with the reason.
const ROUTE_EXEMPT := {
	_E + "space_fortress/space_fortress.tscn": "a boss: it keeps its own motion in a level (OWN)",
	_E + "dreadnought/dreadnought.tscn": "a boss: it keeps its own motion in a level (OWN)",
}


# ── The sweep ────────────────────────────────────────────────────────────────────────────────────

## Every scene under [param root] (recursively) whose root is a `BaseEnemy`, sorted.
static func enemy_scenes(root: String = ENEMY_ROOT) -> PackedStringArray:
	var out := PackedStringArray()
	_collect(root, out)
	out.sort()
	return out


static func _collect(dir: String, out: PackedStringArray) -> void:
	for sub in DirAccess.get_directories_at(dir):
		_collect(dir.path_join(sub), out)
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() != "tscn":
			continue
		var path := dir.path_join(file)
		var script := _root_script(load(path) as PackedScene)
		while script != null and script != BASE_ENEMY:
			script = script.get_base_script()
		if script == BASE_ENEMY:
			out.append(path)


## The root node's script, read without instantiating (walking an inherited base scene when the root has none of its own).
static func _root_script(scene: PackedScene) -> Script:
	var state := scene.get_state() if scene != null else null
	while state != null:
		for i in state.get_node_property_count(0):
			if state.get_node_property_name(0, i) == &"script":
				return state.get_node_property_value(0, i) as Script
		state = state.get_base_scene_state()
	return null


## Enemy scenes with no entry, and entries for no enemy scene.
static func table_problems(scenes: PackedStringArray, specs: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for path in scenes:
		if not specs.has(path):
			out.append("%s: no entry in tests/helpers/mode_specs.gd SPECS" % path)
	for path: String in specs:
		if not scenes.has(path):
			out.append("%s: stale SPECS entry, no such enemy scene" % path)
	return out


# ── Routed families ──────────────────────────────────────────────────────────────────────────────

## The scene constants of `WaveBuilder`, resolved through `SPAWNS`.
static func wave_builder_scenes() -> PackedStringArray:
	var out := PackedStringArray()
	var constants := (WaveBuilder as GDScript).get_script_constant_map()
	for key: StringName in constants:
		var value: Variant = constants[key]
		if value is String and (value as String).ends_with(".tscn"):
			out.append(SPAWNS.get(value, value))
	return out


static func has_mover(scene: PackedScene) -> bool:
	var state := scene.get_state()
	while state != null:
		for n in state.get_node_count():
			for i in state.get_node_property_count(n):
				if state.get_node_property_name(n, i) == &"script" and state.get_node_property_value(n, i) == ENEMY_MOVER:
					return true
		state = state.get_base_scene_state()
	return false


## Mobile scenes among [param paths] with only the base `RouteActions` (a level ship of theirs could do nothing but fly), and
## exemptions that no longer apply.
static func route_problems(paths: PackedStringArray, exempt: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var needing := PackedStringArray()
	for path in paths:
		var scene := load(path) as PackedScene
		if not has_mover(scene):
			continue
		var actions := RouteActions.script_for_scene(scene)
		if actions != null and actions.resource_path != RouteActions.BASE_ACTIONS_PATH:
			continue
		needing.append(path)
		if not exempt.has(path):
			out.append("%s: a mover-driven enemy in WaveBuilder with no route actions of its family" % path)
	for path: String in exempt:
		if not needing.has(path):
			out.append("%s: stale ROUTE_EXEMPT entry (%s)" % [path, exempt[path]])
		elif String(exempt[path]).is_empty():
			out.append("%s: ROUTE_EXEMPT entry without a reason" % path)
	return out


# ── Running a spec in both worlds ────────────────────────────────────────────────────────────────

## Runs [param spec] once per world, each in a fresh harness under [param test] that is freed before the next is built (two
## players in one tree, or a first world's hazards, would contaminate the second). Problems are prefixed with the world.
static func run_in_both(test: Node, spec: Callable) -> PackedStringArray:
	var out := PackedStringArray()
	for h in [HARNESS.open_space(), HARNESS.assault()]:
		test.add_child(h.root)
		var problems: PackedStringArray = await spec.call(h)
		for p in problems:
			out.append("[%s] %s" % [h.label, p])
		# Let deferred work (queued frees, a kill's deferred calls) run while the world still exists.
		await test.get_tree().process_frame
		h.root.free()
	return out


## The shared spec, the family spec of [param entry] and, where it has `phases`, each of its ladder runs: each in both worlds.
static func run_entry(test: Node, scene: PackedScene, entry: Dictionary) -> PackedStringArray:
	var kill: StringName = entry.get("kill", &"hull")
	var out := await run_in_both(test, func(h): return await shared(h, scene, kill))
	var family := Callable(load("res://tests/helpers/mode_specs.gd"), entry["spec"])
	out.append_array(await run_in_both(test, func(h): return await family.call(h, scene, entry["params"])))
	for run: Dictionary in phase_runs(entry):
		out.append_array(await run_in_both(test, func(h): return await phases(h, scene, run)))
	return out


## The `phases` runs of [param entry]: none, the one dictionary, or each of an array.
static func phase_runs(entry: Dictionary) -> Array:
	var runs: Variant = entry.get("phases", [])
	return runs if runs is Array else [runs]


# ── The shared spec ──────────────────────────────────────────────────────────────────────────────

## Spawns, lives for one second without freeing itself or going non-finite, and dies exactly once to a lethal hit.
static func shared(h, scene: PackedScene, kill: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	h.player.global_position = SHARED_PLAYER
	var enemy := scene.instantiate() as BaseEnemy
	_add(h, enemy, SHARED_SPAWN)
	var deaths := [0]
	enemy.died.connect(func() -> void: deaths[0] += 1)
	if not enemy.is_in_group(&"enemies"):
		out.append("not in group `enemies`")
	for i in SHARED_TICKS:
		_tick(enemy)
		if enemy.is_queued_for_deletion():
			out.append("freed itself after %d ticks" % (i + 1))
			return out
		if not (enemy.global_position.is_finite() and is_finite(enemy.global_rotation) and enemy.velocity.is_finite()):
			out.append("position, rotation or velocity not finite after %d ticks" % (i + 1))
			return out
	if deaths[0] != 0:
		out.append("`died` emitted before anything hit it")
	await _kill(h, enemy, kill)
	if deaths[0] != 1:
		out.append("`died` emitted %d times for one lethal hit, expected once" % deaths[0])
	return out


static func _kill(h, enemy: BaseEnemy, kill: StringName) -> void:
	match kill:
		&"core":
			# A boss holds its wreck for `death_duration`; the sequence is not under test here.
			if "death_duration" in enemy:
				enemy.set("death_duration", 0.0)
			(enemy.call(&"modular_hull") as ModularHull).module(&"core").destroy()
			return
		&"plates":
			for plate: ArmorPlate in enemy.get_node("Plates").get_children():
				var rocket := HitBox.new()
				rocket.damage_type = HitBox.DamageType.ROCKET
				rocket.damage = 9999
				h.root.add_child(rocket)
				plate._on_hurt_box_area_entered(rocket)
				rocket.free()
			await h.root.get_tree().process_frame  # the hull is exposed deferred
	enemy.hurt_box.received_damage.emit(enemy.health.max_health)


# ── The family specs ─────────────────────────────────────────────────────────────────────────────

## With `start_engaged`, the brain enters one of `phases` within `seconds` - and `seconds` fits the Assault engagement budget.
static func engages(h, scene: PackedScene, params: Dictionary) -> PackedStringArray:
	h.player.global_position = params["player"]
	var enemy := scene.instantiate() as BaseEnemy
	var brain := enemy.get_node("Brain") as EnemyBrain
	brain.set("start_engaged", true)
	brain.rng_seed = 9
	_add(h, enemy, params["pos"])
	var budget: Variant = brain.get("engage_seconds")
	if budget == null:
		var config: Variant = enemy.get("config")
		budget = config.get("engage_seconds") if config != null else null
	if budget != null and params["seconds"] >= float(budget):
		return PackedStringArray(["`seconds` %.1f is not inside the engagement budget %.1f" % [params["seconds"], budget]])
	for i in _ticks(params):
		_tick(enemy)
		if int(brain.get("phase")) in params["phases"]:
			return PackedStringArray()
		if enemy.is_queued_for_deletion():
			return PackedStringArray(["freed itself after %d ticks, before phase %s" % [i + 1, params["phases"]]])
	return PackedStringArray(["never entered phase %s in %.1f s (in phase %d)" %
			[params["phases"], params["seconds"], brain.get("phase")]])


## A `TwinLaserPairSpawn` pair of [param scene] reaches the rig's TELEGRAPH.
static func pair(h, scene: PackedScene, params: Dictionary) -> PackedStringArray:
	h.player.global_position = params["player"]
	var spawn := TWIN_PAIR_SPAWN.instantiate() as TwinLaserPairSpawn
	spawn.rng_seed = 3
	spawn.position = params["pos"]
	h.root.add_child(spawn)
	var rig := spawn.spawn_pair()
	var drones: Array[BaseEnemy] = [rig.drone_a as BaseEnemy, rig.drone_b as BaseEnemy]
	for d in drones:
		if d.scene_file_path != scene.resource_path:
			return PackedStringArray(["the pair spawn built %s" % d.scene_file_path])
		d.get_node("Brain").set("start_engaged", true)
		d.set_physics_process(false)
		d.set_process(false)
		d.collision_mask = 0  # no physics step between hand ticks: the broadphase would keep each body at its spawn point
	for _i in _ticks(params):
		for d in drones:
			_tick(d)
		if rig.phase == TwinLaserPair.Phase.TELEGRAPH:
			return PackedStringArray()
	return PackedStringArray(["the rig never telegraphed in %.1f s (phase %d)" % [params["seconds"], rig.phase]])


## With a Fighter beside it, the ship takes the Fighter as its ward.
static func wards(h, scene: PackedScene, params: Dictionary) -> PackedStringArray:
	h.player.global_position = params["player"]
	var ally := FIGHTER.instantiate() as BaseEnemy
	_add(h, ally, params["ally"])
	var enemy := scene.instantiate() as BaseEnemy
	var brain := enemy.get_node("Brain") as EnemyBrain
	brain.set("start_engaged", true)
	brain.rng_seed = 9
	_add(h, enemy, params["pos"])
	for _i in _ticks(params):
		_tick(enemy)
		if brain.get("ward") == ally:
			return PackedStringArray()
	return PackedStringArray(["never took the Fighter beside it as its ward in %.1f s" % params["seconds"]])


## A weapon mount reaches TELEGRAPH or FIRE, aimed at the player.
static func aims(h, scene: PackedScene, params: Dictionary) -> PackedStringArray:
	h.player.global_position = params["player"]
	var enemy := scene.instantiate() as BaseEnemy
	var brain := enemy.get_node("Brain") as EnemyBrain
	brain.set("start_engaged", true)
	brain.rng_seed = 9
	_add(h, enemy, params["pos"])
	var mounts := enemy.find_children("*", "Node2D", true, false).filter(func(n: Node) -> bool: return n is TurretMount)
	if mounts.is_empty():
		return PackedStringArray(["has no turret mounts"])
	for _i in _ticks(params):
		_tick(enemy)
		for mount: TurretMount in mounts:
			if mount.phase() in [TurretMount.Phase.TELEGRAPH, TurretMount.Phase.FIRE] and mount.aim_error() < deg_to_rad(10.0):
				return PackedStringArray()
	var phases := mounts.map(func(m: TurretMount) -> int: return m.phase())
	return PackedStringArray(["no mount telegraphed or fired at the player in %.1f s (mount phases %s)" %
			[params["seconds"], phases]])


## A static structure does its `job` on a group or a field.
static func structure(h, scene: PackedScene, params: Dictionary) -> PackedStringArray:
	h.player.global_position = params["player"]
	match params["job"]:
		&"powers":
			return _powers(h, scene, params)
		&"shields":
			return _shields(h, scene, params)
		&"fence":
			return _holds_a_fence(h, scene, params)
		&"locks":
			return _locks(h, scene, params)
	return PackedStringArray(["unknown structure job %s" % params["job"]])


## A turret group of one Defense Turret and [param member_scene]: `[group, turret, member]`, members hand-ticked.
static func _group(h, member_scene: PackedScene, params: Dictionary) -> Array:
	var group := TurretGroup.new()
	for spec: Array in [[DEFENSE_TURRET, Vector2(-100.0, 0.0)], [member_scene, Vector2(100.0, 0.0)]]:
		var slot := TurretGroupSlot.new()
		slot.member_scene = spec[0]
		slot.position = spec[1]
		group.add_child(slot)
	group.position = params["pos"]
	h.root.add_child(group)
	group.spawn_members()
	group.set_physics_process(false)
	for m: BaseEnemy in group.members():
		_hand_ticked(m)
	return [group, group.members()[0], group.members()[1]]


static func _tick_group(built: Array, params: Dictionary) -> void:
	for _i in _ticks(params):
		built[0].tick(DT)
		_tick(built[1])
		_tick(built[2])


## It powers its group: the turret is up while it lives and dark once it is killed.
static func _powers(h, scene: PackedScene, params: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var built := _group(h, scene, params)
	var group := built[0] as TurretGroup
	var turret := built[1] as DefenseTurret
	_tick_group(built, params)
	if not group.is_powered() or turret.mounts()[0].phase() == TurretMount.Phase.UNPOWERED:
		out.append("its group's turret is not powered while it lives")
	(built[2] as BaseEnemy).hurt_box.received_damage.emit((built[2] as BaseEnemy).health.max_health)
	if group.is_powered() or turret.mounts()[0].phase() != TurretMount.Phase.UNPOWERED:
		out.append("killing it did not darken its group's turret")
	return out


## It puts a bubble on its group's turret.
static func _shields(h, scene: PackedScene, params: Dictionary) -> PackedStringArray:
	var built := _group(h, scene, params)
	_tick_group(built, params)
	for child in (built[1] as Node).get_children():
		if child is EnemyShield and (child as EnemyShield).is_up():
			return PackedStringArray()
	return PackedStringArray(["its group's turret has no shield bubble after %.1f s" % params["seconds"]])


## It is a post of a laser fence whose beam it holds up: lit while it lives, down once it is killed.
static func _holds_a_fence(h, scene: PackedScene, params: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var fence := LASER_FENCE.instantiate() as LaserFence
	fence.position = params["pos"]
	h.root.add_child(fence)
	fence.set_physics_process(false)
	var post := fence.post_a() as BaseEnemy
	if post.scene_file_path != scene.resource_path:
		return PackedStringArray(["the laser fence's post is %s" % post.scene_file_path])
	for _i in _ticks(params):
		fence.step(DT)
	if not fence.is_lit():
		out.append("its fence is not lit after %.1f s" % params["seconds"])
	post.hurt_box.received_damage.emit(post.health.max_health)
	if fence.is_lit():
		out.append("killing the post did not drop the beam")
	return out


## Its field locks abilities where it stands.
static func _locks(h, scene: PackedScene, params: Dictionary) -> PackedStringArray:
	var jammer := scene.instantiate() as JammingStructure
	_add(h, jammer, params["pos"])
	jammer.field().set_physics_process(false)
	for _i in _ticks(params):
		_tick(jammer)
		jammer.field()._physics_process(DT)
		if Hazards.jammer_at(jammer.global_position) != null:
			return PackedStringArray()
	return PackedStringArray(["no jammer field at its position in %.1f s" % params["seconds"]])


## A reward target: touching it never hurts, it dies to exactly its config HP and carries its config score.
static func target(h, scene: PackedScene, params: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	h.player.global_position = params["player"]
	var enemy := scene.instantiate() as BaseEnemy
	_add(h, enemy, params["pos"])
	for _i in _ticks(params):
		_tick(enemy)
	if enemy.contact_hit_box != null and enemy.contact_hit_box.damage != 0:
		out.append("its contact box deals %d damage" % enemy.contact_hit_box.damage)
	var config := enemy.get("config") as ShipConfig
	if enemy.health.max_health != config.max_health:
		out.append("max health %d, config %d" % [enemy.health.max_health, config.max_health])
	if enemy.score_value != config.score_value:
		out.append("score value %d, config %d" % [enemy.score_value, config.score_value])
	var deaths := [0]
	enemy.died.connect(func() -> void: deaths[0] += 1)
	if config.max_health > 1:
		enemy.hurt_box.received_damage.emit(config.max_health - 1)
		if deaths[0] != 0:
			out.append("died to less than its config HP")
	enemy.hurt_box.received_damage.emit(1)
	if deaths[0] != 1:
		out.append("did not die to exactly its config HP (%d)" % config.max_health)
	return out


# ── The boss ladder ──────────────────────────────────────────────────────────────────────────────

## Ticks before and after each step: the brain acts on a rung a tick late.
const PHASE_SETTLE_TICKS := 6


## IDEAS §25 / §40: every rung of one of the ship's ladders, reached by damage, changes at least two `phase_snapshot()` keys.
## `params.driver` names the root method that returns the ladder's `BossPhaseDriver` (omitted = `phase_driver`). `params.steps`
## holds one step per rung after the first, each `{target: health ratio}`: the target is `&"hull"` or a part's `module_id`, and
## the hit brings it down to that ratio (0.0 = a wreck).
static func phases(h, scene: PackedScene, params: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	h.player.global_position = params["player"]
	var enemy := scene.instantiate() as BaseEnemy
	var brain := enemy.get_node("Brain") as EnemyBrain
	brain.set("start_engaged", true)
	brain.rng_seed = 9
	_add(h, enemy, params["pos"])
	var driver_name: StringName = params.get("driver", &"phase_driver")
	if not enemy.has_method(driver_name):
		return PackedStringArray(["no driver method `%s` on the root" % driver_name])
	var driver := enemy.call(driver_name) as BossPhaseDriver
	var steps: Array = params["steps"]
	if steps.size() != driver.phases.size() - 1:
		out.append("%d step(s) for the %d rungs after the first" % [steps.size(), driver.phases.size() - 1])
	await _settle(h, enemy)
	for i in steps.size():
		var before: Dictionary = enemy.call(&"phase_snapshot")
		await _settle(h, enemy)
		if enemy.call(&"phase_snapshot") != before:
			out.append("step %d: the snapshot moved with no damage" % (i + 1))
			before = enemy.call(&"phase_snapshot")
		var index := driver.current_index()
		for target: StringName in steps[i]:
			_damage_to(enemy, target, steps[i][target])
		await _settle(h, enemy)
		if driver.current_index() != index + 1:
			out.append("step %d %s: entered %d rung(s), expected 1" % [i + 1, steps[i], driver.current_index() - index])
		var problem := step_problem(before, enemy.call(&"phase_snapshot"))
		if not problem.is_empty():
			out.append("step %d %s: %s" % [i + 1, steps[i], problem])
	return out


## Empty when at least two snapshot keys differ, else what did.
static func step_problem(before: Dictionary, after: Dictionary) -> String:
	var changed := after.keys().filter(func(k: StringName) -> bool: return before.get(k) != after[k])
	return "" if changed.size() >= 2 else "%d snapshot key(s) changed %s, expected at least 2" % [changed.size(), changed]


## One hit on the hull's or a part's hurtbox that leaves it at [param ratio] of its maximum.
static func _damage_to(enemy: BaseEnemy, target: StringName, ratio: float) -> void:
	var health := enemy.health
	var hurt_box := enemy.hurt_box
	if target != &"hull":
		var part := (enemy.call(&"modular_hull") as ModularHull).module(target)
		health = part.health
		hurt_box = part.hurt_box
	hurt_box.received_damage.emit(health.current_health - int(floor(ratio * health.max_health)))


## A few hand ticks, with a process frame for what a rung defers (a part unlocking, a plating swap).
static func _settle(h, enemy: BaseEnemy) -> void:
	for _i in PHASE_SETTLE_TICKS:
		_tick(enemy)
	await h.root.get_tree().process_frame
	for _i in PHASE_SETTLE_TICKS:
		_tick(enemy)


# ── Hand ticking ─────────────────────────────────────────────────────────────────────────────────

static func _ticks(params: Dictionary) -> int:
	return int(ceil(float(params["seconds"]) / DT))


static func _add(h, enemy: BaseEnemy, at: Vector2) -> void:
	enemy.position = at
	h.root.add_child(enemy)
	_hand_ticked(enemy)


static func _hand_ticked(enemy: BaseEnemy) -> void:
	enemy.set_physics_process(false)
	enemy.set_process(false)


## One hand tick. `move_and_slide()` moves by the engine's delta, not ours, so the position is re-derived from the velocity
## (`test_enemy_dual_mode.gd::_tick()`).
static func _tick(enemy: BaseEnemy) -> void:
	var before := enemy.global_position
	enemy._physics_process(DT)
	enemy.global_position = before + enemy.velocity * DT
