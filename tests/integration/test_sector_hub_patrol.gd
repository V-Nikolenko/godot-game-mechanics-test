## INTENT tests for SectorHub's ambient patrol (docs/plans/cmufs7ek60001nm2x6d0bt2et/3-plan.md
## §2.11; task cmuj4y8s70084p52x8g2hl0tm). Replaces the retired hub-drone characterization test and
## the ambient-spawn pin `test_level1_drone_spawns.gd` used to carry — the old grey hub drone is
## gone, so there is nothing left to characterize; `_spawn_patrol()` is new code and this file
## asserts intent.
##
## Two techniques, for two different things:
## - The **clearance** cases read `sector_hub.tscn` the way every other hub test does —
##   instantiated, never added to the tree (`test_hub_log_placement.gd`'s established pattern) —
##   since they only need real node positions, not `_ready()`'s side effects.
## - The **spawn-behaviour** cases (composition, shared anchors, reproducibility, frame-0
##   perception, the pulse's container) need `_spawn_patrol()` to actually run, so they build a
##   MINIMAL harness instead of the whole scene: a bare `Node2D` running the real `sector_hub.gd`
##   script plus an `EnemyContainer` child, under `enemy_ai_harness.gd`'s `open_space()` root (a
##   fake player in group "player", no `ArenaCamera` — matching the real hub, which has neither a
##   corridor nor an `ArenaCamera`). Loading the full scene (player ship, HUD, three mission
##   triggers) would cost more without proving more; the clearance cases already cover the real
##   node positions those pieces would add.
extends GutTest

const HUB_SCENE: PackedScene = preload("res://open_space/scenes/levels/sector_hub.tscn")
const HUB_SCRIPT := "res://open_space/scenes/levels/sector_hub.gd"
const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")

const SWARM_CONFIG: SwarmDroneConfig = preload(
		"res://assault/scenes/enemies/swarm_drone/swarm_drone_config.tres")
const RAZOR_CONFIG: RazorDroneConfig = preload(
		"res://assault/scenes/enemies/razor_drone/razor_drone_config.tres")

const FIGHTER_CONFIG: FighterConfig = preload(
		"res://assault/scenes/enemies/fighter/fighter_config.tres")
const GATLING_CONFIG: GatlingInterceptorConfig = preload(
		"res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor_config.tres")

const SNIPER_CONFIG: SniperConfig = preload(
		"res://assault/scenes/enemies/sniper/sniper_config.tres")
const BOMBER_CONFIG: BomberConfig = preload(
		"res://assault/scenes/enemies/bomber/bomber_config.tres")
const RAM_CONFIG: RamCorvetteConfig = preload(
		"res://assault/scenes/enemies/ram_corvette/ram_corvette_config.tres")

const CORVETTE_CONFIG: MissileCorvetteConfig = preload(
		"res://assault/scenes/enemies/missile_corvette/missile_corvette_config.tres")
const SUPPORT_CONFIG: SupportShipConfig = preload(
		"res://assault/scenes/enemies/support_ship/support_ship_config.tres")

const MINE_LAYER_CONFIG: MineLayerConfig = preload(
		"res://assault/scenes/enemies/mine_layer/mine_layer_config.tres")

const HACKER_CONFIG: HackerFrigateConfig = preload(
		"res://assault/scenes/enemies/hacker_frigate/hacker_frigate_config.tres")

const HEAVY_CONFIG: HeavyGunshipConfig = preload(
		"res://assault/scenes/enemies/heavy_gunship/heavy_gunship_config.tres")
const CARRIER_CONFIG: CarrierConfig = preload(
		"res://assault/scenes/enemies/carrier/carrier_config.tres")
const FORTRESS_CONFIG: SpaceFortressConfig = preload(
		"res://assault/scenes/enemies/space_fortress/space_fortress_config.tres")
const DREADNOUGHT_CONFIG: DreadnoughtConfig = preload(
		"res://assault/scenes/enemies/dreadnought/dreadnought_config.tres")
## The Space Fortress's ring hull radius (the frozen 384 x 384 hull art / hurtbox, half of it).
const FORTRESS_BODY_RADIUS := 176.0

const DT := 1.0 / 60.0
const _SPEEDUP := 16  # tests/README.md -> Gate time rule 1: tick-paced, 8x -> 16x in Ph12 t1
const PATROL_SEED := 20260928

var _player_spawn: Vector2 = Vector2.ZERO
var _saved_time_scale: float = 1.0
var _saved_ticks: int = 60
var _saved_max_steps: int = 8
var _clock_scaled: bool = false


func after_each() -> void:
	if _clock_scaled:
		_clock_scaled = false
		Engine.time_scale = _saved_time_scale
		Engine.physics_ticks_per_second = _saved_ticks
		Engine.max_physics_steps_per_frame = _saved_max_steps


func before_all() -> void:
	var hub := HUB_SCENE.instantiate()
	_player_spawn = (hub.get_node("PlayerShip") as Node2D).position
	hub.free()


# ── Geometry: §2.11's clearance table, computed from the real scene ────────────────────────────

## Every direct child of `hub` a patrol must stay clear of: every mission trigger (planet or
## station), every pickup, and the player's own spawn point.
func _interactable_points(hub: Node) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for child: Node in hub.get_children():
		if child is MissionTrigger or child is PickupBase:
			points.append((child as Node2D).position)
	var player := hub.get_node_or_null("PlayerShip") as Node2D
	if player != null:
		points.append(player.position)
	return points


## Every interactable `anchor` fails to clear by more than `perceive_radius` once the group's worst
## idle offset is taken off the distance. Empty = the group clears them all.
func _clearance_violations(anchor: Vector2, worst_idle_offset: float, perceive_radius: float,
		points: Array[Vector2], label: String) -> Array[String]:
	var out: Array[String] = []
	for p: Vector2 in points:
		var dist := p.distance_to(anchor)
		var clearance := dist - worst_idle_offset
		if clearance <= perceive_radius:
			out.append("%s anchor %s must clear %s by more than perceive_radius (dist %.1f, clearance %.1f, need > %.1f)"
					% [label, anchor, p, dist, clearance, perceive_radius])
	return out


func _assert_group_clears(anchor: Vector2, worst_idle_offset: float, perceive_radius: float,
		points: Array[Vector2], label: String) -> void:
	var violations := _clearance_violations(anchor, worst_idle_offset, perceive_radius, points, label)
	assert_true(violations.is_empty(), "\n".join(violations))


func test_the_walk_actually_found_interactables_and_the_player_spawn() -> void:
	# Without this, the clearance cases below would pass vacuously if the walk ever broke.
	var hub := HUB_SCENE.instantiate()
	var points := _interactable_points(hub)
	assert_gt(points.size(), 15,
			"expected sector_hub.tscn to place several planets/pickups plus the player spawn")
	hub.free()


func test_swarm_anchor_clears_every_planet_pickup_and_the_player_spawn() -> void:
	var hub := HUB_SCENE.instantiate()
	var anchor := Vector2.RIGHT.rotated(deg_to_rad(float(hub.swarm_anchor_bearing_deg))) \
			* float(hub.patrol_ring_radius)
	var worst_idle_offset := SWARM_CONFIG.idle_radius + SWARM_CONFIG.separation_radius
	_assert_group_clears(anchor, worst_idle_offset, SWARM_CONFIG.perceive_radius,
			_interactable_points(hub), "Swarm")
	hub.free()


func test_razor_anchor_clears_every_planet_pickup_and_the_player_spawn() -> void:
	var hub := HUB_SCENE.instantiate()
	var anchor := Vector2.RIGHT.rotated(deg_to_rad(float(hub.razor_anchor_bearing_deg))) \
			* float(hub.patrol_ring_radius)
	var worst_idle_offset := RAZOR_CONFIG.idle_radius + RAZOR_CONFIG.idle_radius_jitter
	_assert_group_clears(anchor, worst_idle_offset, RAZOR_CONFIG.perceive_radius,
			_interactable_points(hub), "Razor")
	hub.free()


func _shooter_anchor(hub: Node, bearing_deg: float) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(bearing_deg)) * float(hub.shooter_ring_radius)


## Epic plan §2.10: clearance = distance to the nearest interactable − `idle_radius` −
## `perceive_radius`. The bearings and ring are whatever this sweep accepts — never hand-picked.
func test_fighter_anchor_clears_every_planet_pickup_and_the_player_spawn() -> void:
	var hub := HUB_SCENE.instantiate()
	_assert_group_clears(_shooter_anchor(hub, float(hub.fighter_anchor_bearing_deg)),
			FIGHTER_CONFIG.idle_radius, FIGHTER_CONFIG.perceive_radius,
			_interactable_points(hub), "Fighter")
	hub.free()


func test_gatling_anchor_clears_every_planet_pickup_and_the_player_spawn() -> void:
	var hub := HUB_SCENE.instantiate()
	_assert_group_clears(_shooter_anchor(hub, float(hub.gatling_anchor_bearing_deg)),
			GATLING_CONFIG.idle_radius, GATLING_CONFIG.perceive_radius,
			_interactable_points(hub), "Gatling")
	hub.free()


func _specialist_anchor(hub: Node, bearing_deg: float) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(bearing_deg)) * float(hub.specialist_ring_radius)


## Epic plan §2.10 (t20): the Sniper, Bomber and Ram Corvette each clear every mission trigger,
## pickup and the player's spawn by their own `perceive_radius` plus the idle ring, computed on the
## real scene. The ring is whatever this sweep accepts.
func test_sniper_anchor_clears_every_planet_pickup_and_the_player_spawn() -> void:
	var hub := HUB_SCENE.instantiate()
	_assert_group_clears(_specialist_anchor(hub, float(hub.sniper_anchor_bearing_deg)),
			SNIPER_CONFIG.idle_radius, SNIPER_CONFIG.perceive_radius,
			_interactable_points(hub), "Sniper")
	hub.free()


func test_bomber_anchor_clears_every_planet_pickup_and_the_player_spawn() -> void:
	var hub := HUB_SCENE.instantiate()
	_assert_group_clears(_specialist_anchor(hub, float(hub.bomber_anchor_bearing_deg)),
			BOMBER_CONFIG.idle_radius, BOMBER_CONFIG.perceive_radius,
			_interactable_points(hub), "Bomber")
	hub.free()


func test_ram_corvette_anchor_clears_every_planet_pickup_and_the_player_spawn() -> void:
	var hub := HUB_SCENE.instantiate()
	_assert_group_clears(_specialist_anchor(hub, float(hub.ram_anchor_bearing_deg)),
			RAM_CONFIG.idle_radius, RAM_CONFIG.perceive_radius,
			_interactable_points(hub), "Ram Corvette")
	hub.free()


## Epic plan §2.17 (t16): the Missile Corvette's anchor (315 deg on the 1900 ring) clears everything by its own
## idle ring plus its 720 perceive_radius (+417 px with the nearest interactable at 1287 px).
func test_missile_corvette_anchor_clears_every_planet_pickup_and_the_player_spawn() -> void:
	var hub := HUB_SCENE.instantiate()
	assert_eq(float(hub.missile_corvette_ring_radius), 1900.0)
	assert_eq(float(hub.missile_corvette_anchor_bearing_deg), 315.0)
	var points := _interactable_points(hub)
	var anchor := _corvette_anchor(hub)
	_assert_group_clears(anchor, CORVETTE_CONFIG.idle_radius, CORVETTE_CONFIG.perceive_radius,
			points, "Missile Corvette")
	var nearest := INF
	for p: Vector2 in points:
		nearest = minf(nearest, p.distance_to(anchor))
	assert_almost_eq(nearest - CORVETTE_CONFIG.idle_radius - CORVETTE_CONFIG.perceive_radius, 417.0, 2.0,
			"the plan's +417 px margin")
	hub.free()


## The Support Ship shares the Ram's anchor and has the Ram's idle (150) and perceive (600) radii, so the Ram's
## clearance holds for it (+308.7 px).
func test_support_ship_anchor_clears_every_planet_pickup_and_the_player_spawn() -> void:
	var hub := HUB_SCENE.instantiate()
	assert_eq(SUPPORT_CONFIG.idle_radius, RAM_CONFIG.idle_radius, "same idle ring as the Ram")
	assert_eq(SUPPORT_CONFIG.perceive_radius, RAM_CONFIG.perceive_radius, "same perceive radius as the Ram")
	_assert_group_clears(_specialist_anchor(hub, float(hub.ram_anchor_bearing_deg)),
			SUPPORT_CONFIG.idle_radius, SUPPORT_CONFIG.perceive_radius, _interactable_points(hub), "Support Ship")
	hub.free()


func _corvette_anchor(hub: Node) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(float(hub.missile_corvette_anchor_bearing_deg))) \
			* float(hub.missile_corvette_ring_radius)


func _mine_layer_anchor(hub: Node) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(float(hub.mine_layer_anchor_bearing_deg))) \
			* float(hub.mine_layer_ring_radius)


## Epic plan §2.15 (phase 7, t14): the Mine Layer's anchor (-22.5 deg on the 2600 ring, about (2402, -995)) clears every
## mission trigger, pickup and the player's spawn by its own idle ring plus its 650 perceive_radius, margin printed.
func test_mine_layer_anchor_clears_every_planet_pickup_and_the_player_spawn() -> void:
	var hub := HUB_SCENE.instantiate()
	assert_eq(float(hub.mine_layer_ring_radius), 2600.0)
	assert_eq(float(hub.mine_layer_anchor_bearing_deg), -22.5)
	var anchor := _mine_layer_anchor(hub)
	assert_almost_eq(anchor.x, 2402.0, 1.0, "the plan's anchor x")
	assert_almost_eq(anchor.y, -995.0, 1.0, "the plan's anchor y")
	var points := _interactable_points(hub)
	_assert_group_clears(anchor, MINE_LAYER_CONFIG.idle_radius, MINE_LAYER_CONFIG.perceive_radius,
			points, "Mine Layer")
	var nearest := INF
	for p: Vector2 in points:
		nearest = minf(nearest, p.distance_to(anchor))
	var margin := nearest - MINE_LAYER_CONFIG.idle_radius - MINE_LAYER_CONFIG.perceive_radius
	print("Mine Layer ring margin: nearest interactable %.1f px, clears idle + perceive by %.1f px" % [nearest, margin])
	assert_gt(margin, 0.0)
	hub.free()


## Boundary (t20): the clearance check can reject. A pickup dropped just inside the sniper's reach
## is reported; the real scene's points are not.
func test_a_pickup_moved_inside_the_snipers_reach_fails_the_clearance_check() -> void:
	var hub := HUB_SCENE.instantiate()
	var anchor := _specialist_anchor(hub, float(hub.sniper_anchor_bearing_deg))
	var points := _interactable_points(hub)
	assert_true(_clearance_violations(anchor, SNIPER_CONFIG.idle_radius, SNIPER_CONFIG.perceive_radius,
			points, "Sniper").is_empty(), "sanity: the real scene is clear")
	points.append(anchor + Vector2(SNIPER_CONFIG.perceive_radius, 0.0))
	assert_eq(_clearance_violations(anchor, SNIPER_CONFIG.idle_radius, SNIPER_CONFIG.perceive_radius,
			points, "Sniper").size(), 1, "a pickup inside the sniper's reach is caught")
	hub.free()


func test_the_eleven_distinct_patrol_anchors_are_well_apart_and_the_support_shares_the_rams() -> void:
	var hub := HUB_SCENE.instantiate()
	var anchors: Array[Vector2] = [
		Vector2.RIGHT.rotated(deg_to_rad(float(hub.swarm_anchor_bearing_deg))) * float(hub.patrol_ring_radius),
		Vector2.RIGHT.rotated(deg_to_rad(float(hub.razor_anchor_bearing_deg))) * float(hub.patrol_ring_radius),
		_shooter_anchor(hub, float(hub.fighter_anchor_bearing_deg)),
		_shooter_anchor(hub, float(hub.gatling_anchor_bearing_deg)),
		_specialist_anchor(hub, float(hub.sniper_anchor_bearing_deg)),
		_specialist_anchor(hub, float(hub.bomber_anchor_bearing_deg)),
		_specialist_anchor(hub, float(hub.ram_anchor_bearing_deg)),
		_corvette_anchor(hub),
		_mine_layer_anchor(hub),
		_tender_anchor(hub),
		_twin_anchor(hub),
	]
	assert_eq(anchors.size(), 11)
	for i: int in anchors.size():
		for j: int in range(i + 1, anchors.size()):
			assert_gt(anchors[i].distance_to(anchors[j]), 1000.0,
					"patrol anchors %d and %d must not sit on top of each other" % [i, j])
	hub.free()
	var built := _spawn_hub(PATROL_SEED)
	var extras := _missile_and_support(built.container)
	assert_eq((extras.support.get_node("Brain") as SupportShipBrain).patrol_anchor, anchors[6],
			"the support's anchor equals the ram's")
	assert_eq((extras.corvette.get_node("Brain") as MissileCorvetteBrain).patrol_anchor, anchors[7])
	assert_eq((_mine_layers(built.container)[0].get_node("Brain") as MineLayerBrain).patrol_anchor, anchors[8])
	assert_almost_eq(anchors[8].distance_to(anchors[7]), 1114.0, 2.0, "the layer's nearest anchor is the corvette's, 1114 px")
	assert_eq((_laser_tenders(built.container)[0].get_node("Brain") as LaserTenderBrain).patrol_anchor, anchors[9])
	for d: TwinLaserDrone in _twin_drones(built.container):
		assert_eq((d.get_node("Brain") as TwinLaserDroneBrain).patrol_anchor, anchors[10], "both drones share the pair's anchor")
	assert_almost_eq(anchors[9].distance_to(anchors[4]), 1218.0, 2.0, "the tender's nearest anchor is the Sniper's, 1218 px")
	assert_almost_eq(anchors[10].distance_to(anchors[6]), 1218.0, 2.0, "the pair's nearest anchor is the Ram's, 1218 px")


# ── No reference to the retired ambient hub drone remains anywhere in the project ──────────────

const _SKIPPED_DIRS: Array[String] = ["addons", ".godot", ".git", ".import", ".claude"]
## Built by concatenation, never as a contiguous literal — this file is itself scanned by the sweep
## below, and writing the retired class/file name out in full here would trip it on itself.
const _PATROL_TERMS := ["Patrol" + "Drone", "patrol" + "_drone"]


func _collect_files(dir_path: String, extensions: Array[String]) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		var full := dir_path.path_join(entry)
		if dir.current_is_dir():
			if not (entry.begins_with(".") or _SKIPPED_DIRS.has(entry)):
				found.append_array(_collect_files(full, extensions))
		else:
			for ext: String in extensions:
				if entry.ends_with("." + ext):
					found.append(full)
					break
		entry = dir.get_next()
	dir.list_dir_end()
	return found


## N12: scoped to `.gd`/`.tscn`/`.tres` — `docs/**/*.md` legitimately names the retired enemy.
func test_no_reference_to_the_retired_ambient_drone_remains_in_gd_tscn_or_tres() -> void:
	var files := _collect_files("res://", ["gd", "tscn", "tres"])
	assert_gt(files.size(), 100, "sanity: the sweep found real project files")
	var offenders: Array[String] = []
	for file_path: String in files:
		var text := FileAccess.get_file_as_string(file_path)
		for term: String in _PATROL_TERMS:
			if text.contains(term):
				offenders.append("%s (%s)" % [file_path, term])
				break
	assert_true(offenders.is_empty(),
			"a reference to the retired ambient hub drone's class/file name remains in: %s"
			% ", ".join(offenders))


# ── Spawn behaviour: a minimal harness runs the real sector_hub.gd script ──────────────────────

## A bare `Node2D` running the real `sector_hub.gd` script, with an `EnemyContainer` child (the
## only structural piece `_spawn_patrol()` needs), under an `enemy_ai_harness.gd` `open_space()`
## root — a fake player in group "player", no `ArenaCamera`. `patrol_seed` (and optionally
## `squad_size`) are set before the node enters the tree, since `_ready()` is what spawns the
## patrol. Every spawned drone's automatic physics is switched off immediately so callers can
## hand-tick it (tests/README.md: "keep _physics_process out of the tree and call it by hand").
func _spawn_hub(patrol_seed: int, squad_size: int = -1, player_pos: Vector2 = Vector2.ZERO,
		engage_new: bool = false, with_space: bool = false) -> Dictionary:
	var h: RefCounted = HARNESS.open_space()
	h.player.global_position = player_pos
	var hub := Node2D.new()
	hub.set_script(load(HUB_SCRIPT))
	var container := Node2D.new()
	container.name = "EnemyContainer"
	hub.add_child(container)
	hub.set("patrol_seed", patrol_seed)
	if engage_new:
		# `start_engaged` is read in the brain's `_start()`, so it is set as each ship enters the container.
		container.child_entered_tree.connect(func(c: Node) -> void:
			var brain = c.get_node_or_null("Brain")
			if brain != null and "start_engaged" in brain:
				brain.start_engaged = true)
	if squad_size >= 0:
		hub.set("squad_size", squad_size)
	h.root.add_child(hub)
	if with_space:
		# A copy of the real hub's TacticalSpace, so `Hazards.count() > 0` while the patrol runs.
		var donor := HUB_SCENE.instantiate()
		h.root.add_child(donor.get_node("TacticalSpace").duplicate())
		donor.free()
	add_child_autofree(h.root)
	for c: Node in container.get_children():
		c.set_physics_process(false)
	return {"h": h, "hub": hub, "container": container}


func _tick(drone: BaseEnemy, dt: float = DT) -> void:
	var before := drone.global_position
	drone._physics_process(dt)
	drone.global_position = before + drone.velocity * dt


func _tick_all(drones: Array, dt: float = DT) -> void:
	for d in drones:
		if is_instance_valid(d):
			_tick(d, dt)


func _swarm_and_razor(container: Node2D) -> Dictionary:
	var swarms: Array[SwarmDrone] = []
	var razor: RazorDrone = null
	for c: Node in container.get_children():
		if c is SwarmDrone:
			swarms.append(c)
		elif c is RazorDrone:
			razor = c
	return {"swarms": swarms, "razor": razor}


func _shooters(container: Node2D) -> Dictionary:
	var fighters: Array[Fighter] = []
	var gatlings: Array[GatlingInterceptor] = []
	for c: Node in container.get_children():
		if c is Fighter:
			fighters.append(c)
		elif c is GatlingInterceptor:
			gatlings.append(c)
	return {"fighters": fighters, "gatlings": gatlings}


func _specialists(container: Node2D) -> Dictionary:
	var snipers: Array[Sniper] = []
	var bombers: Array[Bomber] = []
	var rams: Array[RamCorvette] = []
	for c: Node in container.get_children():
		if c is Sniper:
			snipers.append(c)
		elif c is Bomber:
			bombers.append(c)
		elif c is RamCorvette:
			rams.append(c)
	return {"snipers": snipers, "bombers": bombers, "rams": rams}


func _missile_and_support(container: Node2D) -> Dictionary:
	var out := {"corvette": null, "support": null}
	for c: Node in container.get_children():
		if c is MissileCorvette:
			out.corvette = c
		elif c is SupportShip:
			out.support = c
	return out


func _mine_layers(container: Node2D) -> Array[MineLayer]:
	var out: Array[MineLayer] = []
	for c: Node in container.get_children():
		if c is MineLayer:
			out.append(c)
	return out


func test_spawns_one_swarm_squad_and_one_razor_drone() -> void:
	var built := _spawn_hub(PATROL_SEED)
	var container: Node2D = built.container
	var found := _swarm_and_razor(container)
	var swarms: Array = found.swarms
	assert_eq(swarms.size(), 4, "the default squad_size Swarm Drones spawned")
	assert_not_null(found.razor, "exactly one Razor Drone spawned")
	var shooters := _shooters(container)
	var fighters: Array = shooters.fighters
	var gatlings: Array = shooters.gatlings
	assert_eq(fighters.size(), 2, "a fighter squad of 2 spawned")
	assert_eq(gatlings.size(), 2, "a Gatling squad of 2 spawned")
	var specialists := _specialists(container)
	assert_eq((specialists.snipers as Array).size(), 1, "one Sniper spawned")
	assert_eq((specialists.bombers as Array).size(), 1, "one Bomber spawned")
	assert_eq((specialists.rams as Array).size(), 1, "one Ram Corvette spawned")
	var extras := _missile_and_support(container)
	assert_not_null(extras.corvette, "one Missile Corvette spawned")
	assert_not_null(extras.support, "one Support Ship spawned")
	assert_eq(_mine_layers(container).size(), 1, "one Mine Layer spawned")
	assert_eq(_laser_tenders(container).size(), 1, "one Laser Tender spawned")
	assert_eq(_twin_drones(container).size(), 2, "one Twin-Laser Drone pair spawned")
	# The twin pair's spawner is still a child, queued for deletion, until the frame ends: count the live children.
	assert_eq(_live_children(container).size(), swarms.size() + 1 + fighters.size() + gatlings.size() + 3 + 2 + 1 + 1 + 2 + 1 + 2 + 1 + 1,
			"nothing but the sixteen groups spawned into EnemyContainer (the Heavy Gunship, the Carrier, the Space Fortress and the Dreadnought last)")

	var f_squad: SquadController = (fighters[0] as Fighter).squad if not fighters.is_empty() else null
	var g_squad: SquadController = (gatlings[0] as GatlingInterceptor).squad if not gatlings.is_empty() else null
	assert_not_null(f_squad, "the fighters share a SquadController")
	assert_not_null(g_squad, "the Gatlings share a SquadController")
	assert_ne(f_squad, g_squad, "the two shooter groups are separate squads")
	for f: Fighter in fighters:
		assert_eq(f.squad, f_squad, "every fighter shares one SquadController")
	for g: GatlingInterceptor in gatlings:
		assert_eq(g.squad, g_squad, "every Gatling shares one SquadController")
	if f_squad != null:
		assert_eq(f_squad.member_count(), 2, "both fighters joined the board")
	if g_squad != null:
		assert_eq(g_squad.member_count(), 2, "both Gatlings joined the board")

	var squad: SquadController = (swarms[0] as SwarmDrone).squad if not swarms.is_empty() else null
	assert_not_null(squad, "the Swarm squad shares a SquadController")
	for d: SwarmDrone in swarms:
		assert_eq(d.squad, squad, "every Swarm member shares the same SquadController")
	if squad != null:
		assert_eq(squad.member_count(), swarms.size(), "every spawned member joined the board")


func test_squad_size_is_configurable() -> void:
	var built := _spawn_hub(PATROL_SEED, 2)
	var found := _swarm_and_razor(built.container)
	assert_eq((found.swarms as Array).size(), 2, "squad_size drives the spawned count")
	var shooters := _shooters(built.container)
	assert_eq((shooters.fighters as Array).size(), 2, "squad_size drives the Swarm squad only")
	assert_eq((shooters.gatlings as Array).size(), 2, "squad_size drives the Swarm squad only")


func test_every_member_carries_its_groups_shared_patrol_anchor() -> void:
	var built := _spawn_hub(PATROL_SEED)
	var hub: Node2D = built.hub
	var swarm_anchor := Vector2.RIGHT.rotated(deg_to_rad(float(hub.swarm_anchor_bearing_deg))) \
			* float(hub.patrol_ring_radius)
	var razor_anchor := Vector2.RIGHT.rotated(deg_to_rad(float(hub.razor_anchor_bearing_deg))) \
			* float(hub.patrol_ring_radius)
	var found := _swarm_and_razor(built.container)
	for d: SwarmDrone in found.swarms:
		assert_eq((d.get_node("Brain") as SwarmDroneBrain).patrol_anchor, swarm_anchor,
				"every Swarm member shares the squad's patrol_anchor")
	var razor: RazorDrone = found.razor
	assert_not_null(razor, "sanity: a Razor Drone spawned")
	if razor != null:
		assert_eq((razor.get_node("Brain") as RazorDroneBrain).patrol_anchor, razor_anchor,
				"the Razor patrols its own anchor")


func test_shooters_carry_their_groups_shared_patrol_anchor() -> void:
	var built := _spawn_hub(PATROL_SEED)
	var hub: Node2D = built.hub
	var shooters := _shooters(built.container)
	var f_anchor := _shooter_anchor(hub, float(hub.fighter_anchor_bearing_deg))
	var g_anchor := _shooter_anchor(hub, float(hub.gatling_anchor_bearing_deg))
	assert_eq((shooters.fighters as Array).size(), 2, "sanity: the fighters spawned")
	assert_eq((shooters.gatlings as Array).size(), 2, "sanity: the Gatlings spawned")
	for f: Fighter in shooters.fighters:
		assert_eq((f.get_node("Brain") as FighterBrain).patrol_anchor, f_anchor,
				"every fighter shares the squad's patrol_anchor")
		assert_eq(f.global_position, f_anchor, "a fighter spawns on its anchor")
	for g: GatlingInterceptor in shooters.gatlings:
		assert_eq((g.get_node("Brain") as GatlingInterceptorBrain).patrol_anchor, g_anchor,
				"every Gatling shares the squad's patrol_anchor")
		assert_eq(g.global_position, g_anchor, "a Gatling spawns on its anchor")


func test_specialists_carry_their_patrol_anchor_and_spawn_on_it() -> void:
	var built := _spawn_hub(PATROL_SEED)
	var hub: Node2D = built.hub
	var specialists := _specialists(built.container)
	assert_eq(float(hub.sniper_anchor_bearing_deg), 135.0)
	assert_eq(float(hub.bomber_anchor_bearing_deg), 45.0)
	assert_eq(float(hub.ram_anchor_bearing_deg), 225.0)
	var sniper: Sniper = (specialists.snipers as Array[Sniper])[0]
	var bomber: Bomber = (specialists.bombers as Array[Bomber])[0]
	var ram: RamCorvette = (specialists.rams as Array[RamCorvette])[0]
	var sniper_anchor := _specialist_anchor(hub, 135.0)
	var bomber_anchor := _specialist_anchor(hub, 45.0)
	var ram_anchor := _specialist_anchor(hub, 225.0)
	assert_eq((sniper.get_node("Brain") as SniperBrain).patrol_anchor, sniper_anchor)
	assert_eq((bomber.get_node("Brain") as BomberBrain).patrol_anchor, bomber_anchor)
	assert_eq((ram.get_node("Brain") as RamCorvetteBrain).patrol_anchor, ram_anchor)
	assert_eq(sniper.global_position, sniper_anchor, "the Sniper spawns on its anchor")
	assert_eq(bomber.global_position, bomber_anchor, "the Bomber spawns on its anchor")
	assert_eq(ram.global_position, ram_anchor, "the Ram Corvette spawns on its anchor")


func test_the_mine_layer_carries_its_patrol_anchor_and_spawns_on_it() -> void:
	var built := _spawn_hub(PATROL_SEED)
	var layers := _mine_layers(built.container)
	assert_eq(layers.size(), 1)
	var anchor := _mine_layer_anchor(built.hub)
	assert_eq((layers[0].get_node("Brain") as MineLayerBrain).patrol_anchor, anchor)
	assert_eq(layers[0].global_position, anchor, "the Mine Layer spawns on its anchor")


func _brain_seeds(container: Node2D) -> Array[int]:
	var seeds: Array[int] = []
	for c: Node in container.get_children():
		var brain := c.get_node_or_null("Brain") as EnemyBrain
		if brain != null:  # the twin pair's spawner has none (it is queued for deletion once the pair is out)
			seeds.append(int(brain.rng_seed))
	return seeds


func test_a_fixed_patrol_seed_reproduces_the_same_brain_seeds() -> void:
	var a := _spawn_hub(PATROL_SEED)
	var b := _spawn_hub(PATROL_SEED)
	assert_eq(_brain_seeds(a.container), _brain_seeds(b.container),
			"a fixed patrol_seed must derive identical per-drone rng seeds every run")


## The specialists are appended AFTER the four existing groups' draws (t20): the nine draws the
## swarm, razor, fighter and Gatling already consumed are exactly what a bare RNG gives, and the
## specialists take draws 10-12 in sniper, bomber, ram order.
func test_the_existing_groups_seeds_are_unchanged_by_the_specialists() -> void:
	var built := _spawn_hub(PATROL_SEED)
	var expected := _expected_seeds()
	var seeds := _brain_seeds(built.container)
	assert_eq(seeds.slice(0, 12), expected.slice(0, 12), "the existing 12 draws keep their seeds")
	assert_eq(seeds.slice(12, 14), expected.slice(12, 14), "the corvette takes draw 13 and the support draw 14")
	assert_eq(seeds.slice(14, 15), expected.slice(14, 15), "the Mine Layer takes draw 15, after every earlier seed")
	# Phase 8 (t18): the Laser Tender takes draw 16; the twin pair's spawner draw 17, which seeds drone A, and drone B draw 17 + 1.
	assert_eq(seeds.slice(15, 18), expected.slice(15, 18), "the tender takes draw 16, drone A draw 17 and drone B draw 17 + 1")
	# Phase 9 (t13): the Hacker Frigate takes draw 18, after every earlier seed; it is the last brain in the container.
	assert_eq(seeds.slice(18), expected.slice(18), "the Hacker takes draw 18, after every earlier seed")
	# Phase 10 (t10): the Heavy Gunship takes draw 19 and the Carrier draw 20, the last two brains in the container.
	assert_eq(seeds.slice(19, 21), expected.slice(19, 21), "the Heavy Gunship takes draw 19 and the Carrier draw 20, after every earlier seed")
	# Phase 11 (t13): the Space Fortress takes draw 21, the last brain in the container.
	assert_eq(seeds.slice(21, 22), expected.slice(21, 22), "the Space Fortress takes draw 21, after every earlier seed")
	# Phase 12 (t14): the Dreadnought takes draw 22, the last brain in the container.
	assert_eq(seeds.slice(22), expected.slice(22), "the Dreadnought takes draw 22, after every earlier seed")
	assert_eq(seeds.size(), 23, "twenty-three brains: the 17 draws, drone B, the Hacker, the Heavy Gunship, the Carrier, the Space Fortress and the Dreadnought")
	var tenders := _laser_tenders(built.container)
	var drones := _twin_drones(built.container)
	if tenders.size() == 1 and drones.size() == 2:
		assert_eq((tenders[0].get_node("Brain") as EnemyBrain).rng_seed, expected[15], "draw 16 is the tender's")
		assert_eq((drones[0].get_node("Brain") as EnemyBrain).rng_seed, expected[16], "draw 17 is drone A's")
		assert_eq((drones[1].get_node("Brain") as EnemyBrain).rng_seed, expected[16] + 1, "drone B's is draw 17 + 1")


## The seeds a bare RNG on `PATROL_SEED` gives the twenty-two draws, with drone B's (draw 17 + 1) after draw 17 and draws 18-22 last: the order `_brain_seeds()` reads them
## in (the tender, then drones A and B after the queued spawner, then the Hacker, the Heavy Gunship, the Carrier, the Space Fortress and the Dreadnought).
func _expected_seeds() -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = PATROL_SEED
	var draws: Array[int] = []
	for i: int in 22:
		var s := rng.randi()
		draws.append(s if s != 0 else 1)
	var expected: Array[int] = draws.slice(0, 17)
	expected.append(draws[16] + 1)
	expected.append(draws[17])
	expected.append(draws[18])
	expected.append(draws[19])
	expected.append(draws[20])
	expected.append(draws[21])
	return expected


## Run with and without the tactical space (plan §2.16): its hazards are in the registry for the second case.
func test_nobody_perceives_the_player_at_frame_0(with_space: bool = use_parameters([false, true])) -> void:
	var built := _spawn_hub(PATROL_SEED, -1, _player_spawn, false, with_space)
	assert_eq(Hazards.count() > 0, with_space, "the space is registered exactly when it was added")
	var found := _swarm_and_razor(built.container)
	var swarms: Array = found.swarms
	var all_drones: Array = []
	all_drones.append_array(swarms)
	if found.razor != null:
		all_drones.append(found.razor)
	var shooters := _shooters(built.container)
	all_drones.append_array(shooters.fighters)
	all_drones.append_array(shooters.gatlings)
	var specialists := _specialists(built.container)
	all_drones.append_array(specialists.snipers)
	all_drones.append_array(specialists.bombers)
	all_drones.append_array(specialists.rams)
	var extras := _missile_and_support(built.container)
	all_drones.append(extras.corvette)
	all_drones.append(extras.support)
	var mine_layers := _mine_layers(built.container)
	all_drones.append_array(mine_layers)
	var tenders := _laser_tenders(built.container)
	var twins := _twin_drones(built.container)
	all_drones.append_array(tenders)
	all_drones.append_array(twins)  # container order: drone A, the pair's leader, ticks first
	assert_gt(all_drones.size(), 1, "sanity: something spawned")
	_tick_all(all_drones)
	assert_eq(mine_layers.size(), 1, "sanity: the Mine Layer spawned")
	assert_eq(tenders.size(), 1, "sanity: the Laser Tender spawned")
	assert_eq(twins.size(), 2, "sanity: the twin pair spawned")
	for lt: LaserTender in tenders:
		assert_eq((lt.get_node("Brain") as LaserTenderBrain).phase, LaserTenderBrain.Phase.IDLE,
				"a Laser Tender must not notice the player on its first tick")
	for td: TwinLaserDrone in twins:
		assert_eq((td.get_node("Brain") as TwinLaserDroneBrain).phase, TwinLaserDroneBrain.Phase.IDLE,
				"a Twin-Laser Drone must not notice the player on its first tick")
	for ml: MineLayer in mine_layers:
		assert_eq((ml.get_node("Brain") as MineLayerBrain).phase, MineLayerBrain.Phase.IDLE,
				"a Mine Layer must not notice the player on its first tick")
	assert_eq((extras.corvette.get_node("Brain") as MissileCorvetteBrain).phase, MissileCorvetteBrain.Phase.IDLE,
			"a Missile Corvette must not notice the player on its first tick")
	assert_eq((extras.support.get_node("Brain") as SupportShipBrain).phase, SupportShipBrain.Phase.IDLE,
			"a Support Ship must not notice the player on its first tick")
	for sn: Sniper in specialists.snipers:
		assert_eq((sn.get_node("Brain") as SniperBrain).phase, SniperBrain.Phase.IDLE,
				"a Sniper must not notice the player on its first tick")
	for bo: Bomber in specialists.bombers:
		assert_eq((bo.get_node("Brain") as BomberBrain).phase, BomberBrain.Phase.IDLE,
				"a Bomber must not notice the player on its first tick")
	for rc: RamCorvette in specialists.rams:
		assert_eq((rc.get_node("Brain") as RamCorvetteBrain).phase, RamCorvetteBrain.Phase.IDLE,
				"a Ram Corvette must not notice the player on its first tick")
	for f: Fighter in shooters.fighters:
		assert_eq((f.get_node("Brain") as FighterBrain).phase, FighterBrain.Phase.IDLE,
				"a fighter must not notice the player on its first tick")
	for g: GatlingInterceptor in shooters.gatlings:
		assert_eq((g.get_node("Brain") as GatlingInterceptorBrain).phase, GatlingInterceptorBrain.Phase.IDLE,
				"a Gatling must not notice the player on its first tick")
	for d: SwarmDrone in swarms:
		assert_eq((d.get_node("Brain") as SwarmDroneBrain).phase, SwarmDroneBrain.Phase.IDLE,
				"a Swarm member must not notice the player on its first tick")
	var razor: RazorDrone = found.razor
	if razor != null:
		assert_eq((razor.get_node("Brain") as RazorDroneBrain).phase,
				RazorDroneBrain.Phase.IDLE_ORBIT,
				"the Razor must not notice the player on its first tick")


## D4: `BulletPool._container = get_parent().get_parent()` — a Razor spawned as a direct child of
## `EnemyContainer` (as `_spawn_patrol()` does) must therefore land its pulse there too.
## `start_engaged = true` and a forced DASH bypass the hub idle on purpose: this case is only about
## the container wiring, not about idle-to-combat behaviour (already covered above).
func test_a_razor_pulse_bullets_parent_is_the_enemy_container() -> void:
	var built := _spawn_hub(PATROL_SEED, -1, _player_spawn)
	var razor: RazorDrone = _swarm_and_razor(built.container).razor
	assert_not_null(razor, "sanity: a Razor Drone spawned")
	if razor == null:
		return
	var brain := razor.get_node("Brain") as RazorDroneBrain
	brain.start_engaged = true
	brain.enter_phase(RazorDroneBrain.Phase.DASH)
	# Stop the instant the miss fires its pulse (OVERSHOOT's entry), rather than looking for the
	# brain to still be reading OVERSHOOT afterwards — DASH -> OVERSHOOT -> RETURN -> ORBIT can all
	# land within one _tick_phase() cascade (up to 4 transitions per tick), so a loop that waits for
	# `phase == OVERSHOOT` can step right over it.
	var guard := 0
	while brain.pulses_fired == 0 and guard < 200:
		_tick(razor)
		guard += 1
	assert_eq(brain.pulses_fired, 1, "sanity: a miss fires exactly one pulse")
	var container: Node2D = built.container
	var bullets: Array[Node] = container.get_children().filter(func(c: Node) -> bool: return c is EnemyBullet)
	assert_eq(bullets.size(), 1, "the pulse's parent is EnemyContainer (D4 grandparent rule)")


## Plan §2.10: pools resolve to `EnemyContainer` (pool → ship → container). A fighter's Pulse and a
## Gatling's stream round, fired from the hub-spawned ships, must land there too.
func test_a_fighter_pulse_and_a_gatling_round_land_in_the_enemy_container() -> void:
	var built := _spawn_hub(PATROL_SEED, -1, _player_spawn)
	var container: Node2D = built.container
	var shooters := _shooters(container)
	var fighters: Array = shooters.fighters
	var gatlings: Array = shooters.gatlings
	assert_false(fighters.is_empty(), "sanity: a fighter spawned")
	assert_false(gatlings.is_empty(), "sanity: a Gatling spawned")
	if fighters.is_empty() or gatlings.is_empty():
		return
	var before := container.get_children().filter(func(c: Node) -> bool: return c is EnemyBullet).size()
	((fighters[0] as Fighter).get_node("AimedAttack") as AttackController).fire_now()
	var after_pulse := container.get_children().filter(func(c: Node) -> bool: return c is EnemyBullet).size()
	assert_gt(after_pulse, before, "the fighter's Pulse is parented to EnemyContainer")
	((gatlings[0] as GatlingInterceptor).get_node("Attack") as AttackController).fire_now()
	var after_stream := container.get_children().filter(func(c: Node) -> bool: return c is EnemyBullet).size()
	assert_gt(after_stream, after_pulse, "the Gatling's stream round is parented to EnemyContainer")


## Plan §2.10: ordnance dropped in the hub lands in `EnemyContainer` (the pool's grandparent) and
## outlives the bomber that dropped it — there is no world rect in Open Space to free it.
func test_a_hub_bombers_mine_lands_in_the_enemy_container() -> void:
	var built := _spawn_hub(PATROL_SEED, -1, _player_spawn)
	var container: Node2D = built.container
	var bomber: Bomber = (_specialists(container).bombers as Array[Bomber])[0]
	var before := container.get_children().filter(func(c: Node) -> bool: return c is EnemyOrdnance).size()
	var mine := bomber.drop(EnemyOrdnance.Kind.MINE, Vector2.DOWN, 0.0, bomber.global_position)
	assert_not_null(mine, "the pool handed out a mine")
	if mine == null:
		return
	assert_eq(mine.get_parent(), container, "the mine's parent is EnemyContainer")
	var after := container.get_children().filter(func(c: Node) -> bool: return c is EnemyOrdnance).size()
	assert_eq(after, before + 1, "exactly one ordnance joined the container")


## Plan §2.15 (t14): a mine the hub's Mine Layer lays lands in `EnemyContainer` (pool -> ship -> container) and stays
## there in real physics at 16x. The engaged layer is hand-ticked until its own cycle lays one; the container, the
## persistence rule (no fizzle in Open Space) and registration are then read after real frames.
func test_a_hub_mine_layers_mine_lands_in_the_enemy_container() -> void:
	var built := _spawn_hub(PATROL_SEED, -1, Vector2.ZERO, true)
	var container: Node2D = built.container
	var layer: MineLayer = _mine_layers(container)[0]
	(built.h.player as Node2D).global_position = layer.global_position + Vector2(500.0, 0.0)
	var guard := 0
	var mine: EnemyMine = null
	while mine == null and guard < 3000:
		_tick(layer)
		for c: Node in container.get_children():
			if c is EnemyMine:
				mine = c
				break
		guard += 1
	assert_not_null(mine, "the engaged hub layer laid a mine of its own accord")
	if mine == null:
		return
	assert_eq(mine.get_parent(), container, "the mine's parent is EnemyContainer")
	assert_eq(mine.mine_life, 0.0, "an Open Space mine never fizzles")
	_saved_time_scale = Engine.time_scale
	_saved_ticks = Engine.physics_ticks_per_second
	_saved_max_steps = Engine.max_physics_steps_per_frame
	_clock_scaled = true
	Engine.physics_ticks_per_second = _saved_ticks * _SPEEDUP
	Engine.max_physics_steps_per_frame = _saved_max_steps * _SPEEDUP
	Engine.time_scale = _saved_time_scale * _SPEEDUP
	for i: int in 30:
		await get_tree().physics_frame
	assert_true(is_instance_valid(mine), "the mine is still live after 30 real physics frames")
	if is_instance_valid(mine):
		assert_eq(mine.get_parent(), container, "and still in EnemyContainer")
		assert_false(mine.is_fizzling())


## Plan §2.17: a hub corvette's rocket is parented to `EnemyContainer` (pool -> ship -> container) in real physics at
## 16x, with the player held in front of its nose so its own cycle fires.
func test_a_hub_corvettes_rocket_lands_in_the_enemy_container() -> void:
	var built := _spawn_hub(PATROL_SEED, -1, Vector2.ZERO, true)
	var container: Node2D = built.container
	var corvette: MissileCorvette = _missile_and_support(container).corvette
	assert_not_null(corvette, "sanity: a Missile Corvette spawned")
	if corvette == null:
		return
	(built.h.player as Node2D).global_position = corvette.global_position + Vector2(CORVETTE_CONFIG.preferred_range, 0.0)
	corvette.set_physics_process(true)
	_saved_time_scale = Engine.time_scale
	_saved_ticks = Engine.physics_ticks_per_second
	_saved_max_steps = Engine.max_physics_steps_per_frame
	_clock_scaled = true
	Engine.physics_ticks_per_second = _saved_ticks * _SPEEDUP
	Engine.max_physics_steps_per_frame = _saved_max_steps * _SPEEDUP
	Engine.time_scale = _saved_time_scale * _SPEEDUP
	var rocket: EnemyRocket = null
	var elapsed := 0.0
	while rocket == null and elapsed < 20.0:
		await get_tree().physics_frame
		elapsed += DT  # the step stays 1/60 game-second
		for c: Node in container.get_children():
			if c is EnemyRocket:
				rocket = c
				break
	assert_not_null(rocket, "the engaged hub corvette fired within 20 game-seconds")
	if rocket != null:
		assert_eq(rocket.get_parent(), container, "the rocket's parent is EnemyContainer")


## Plan §2.17 (§37 Support + Ram made possible): the hub Support Ship, engaged beside the hub Ram on the shared anchor,
## selects the Ram as its ward and is supporting once in `beam_range`.
func test_an_engaged_hub_support_selects_the_hub_ram_as_its_ward() -> void:
	var built := _spawn_hub(PATROL_SEED, -1, Vector2.ZERO, true)
	var extras := _missile_and_support(built.container)
	var support: SupportShip = extras.support
	var ram: RamCorvette = (_specialists(built.container).rams as Array[RamCorvette])[0]
	var brain := support.get_node("Brain") as SupportShipBrain
	var changes: Array[Node] = []
	brain.ward_changed.connect(func(w: Node) -> void: changes.append(w))
	assert_true(ram.is_ai_driven(), "sanity: the hub Ram is AI-driven (a candidate)")
	_tick(support)
	assert_eq(changes, [ram] as Array[Node], "ward_changed(ram) fired, once, and for nobody else")
	assert_eq(brain.ward, ram)
	assert_eq(brain.phase, SupportShipBrain.Phase.FOLLOW)
	var guard := 0
	while not brain.is_supporting() and guard < 600:
		_tick(support)
		guard += 1
	assert_true(brain.is_supporting(), "supporting once within beam_range of the Ram")
	assert_lte(support.global_position.distance_to(ram.global_position), SUPPORT_CONFIG.beam_range)


# ── Phase 6 (plan §2.16, t18): the hub's one tactical space ────────────────────────────────────
# A well, an anomaly, a cover line of three derelict structures and a few still debris pieces, laid out as scene
# nodes (no rng draws, so every patrol seed above is unchanged). Every element is checked against every patrol group
# and every interactable by a sweep on the real scene — the positions are whatever the sweep accepts.

## A patrol group's anchor and the numbers the clearance rule needs: `[anchor, worst idle offset, perceive_radius]`.
func _patrol_groups(hub: Node) -> Dictionary:
	var ram_anchor := _specialist_anchor(hub, float(hub.ram_anchor_bearing_deg))
	return {
		"Swarm": [Vector2.RIGHT.rotated(deg_to_rad(float(hub.swarm_anchor_bearing_deg))) * float(hub.patrol_ring_radius),
				SWARM_CONFIG.idle_radius + SWARM_CONFIG.separation_radius, SWARM_CONFIG.perceive_radius],
		"Razor": [Vector2.RIGHT.rotated(deg_to_rad(float(hub.razor_anchor_bearing_deg))) * float(hub.patrol_ring_radius),
				RAZOR_CONFIG.idle_radius + RAZOR_CONFIG.idle_radius_jitter, RAZOR_CONFIG.perceive_radius],
		"Fighter": [_shooter_anchor(hub, float(hub.fighter_anchor_bearing_deg)),
				FIGHTER_CONFIG.idle_radius, FIGHTER_CONFIG.perceive_radius],
		"Gatling": [_shooter_anchor(hub, float(hub.gatling_anchor_bearing_deg)),
				GATLING_CONFIG.idle_radius, GATLING_CONFIG.perceive_radius],
		"Sniper": [_specialist_anchor(hub, float(hub.sniper_anchor_bearing_deg)),
				SNIPER_CONFIG.idle_radius, SNIPER_CONFIG.perceive_radius],
		"Bomber": [_specialist_anchor(hub, float(hub.bomber_anchor_bearing_deg)),
				BOMBER_CONFIG.idle_radius, BOMBER_CONFIG.perceive_radius],
		"Ram": [ram_anchor, RAM_CONFIG.idle_radius, RAM_CONFIG.perceive_radius],
		"Missile Corvette": [_corvette_anchor(hub), CORVETTE_CONFIG.idle_radius, CORVETTE_CONFIG.perceive_radius],
		"Support": [ram_anchor, SUPPORT_CONFIG.idle_radius, SUPPORT_CONFIG.perceive_radius],
		"Mine Layer": [_mine_layer_anchor(hub), MINE_LAYER_CONFIG.idle_radius, MINE_LAYER_CONFIG.perceive_radius],
		"Laser Tender": [_tender_anchor(hub), TENDER_CONFIG.idle_radius, TENDER_CONFIG.perceive_radius],
		"Twin Pair": [_twin_anchor(hub), _twin_idle_offset(), TWIN_CONFIG.perceive_radius],
		"Hacker": [_hacker_anchor(hub), HACKER_CONFIG.idle_radius, HACKER_CONFIG.perceive_radius],
		"Heavy Gunship": [_heavy_anchor(hub), HEAVY_CONFIG.idle_radius, HEAVY_CONFIG.perceive_radius],
		# The carrier's SCREEN / PANIC leash is part of its footprint: it can sit `leash_radius` from the anchor while holding the player off.
		"Carrier": [_carrier_anchor(hub), CARRIER_CONFIG.idle_radius + CARRIER_CONFIG.leash_radius, CARRIER_CONFIG.perceive_radius],
		# The fortress's idle offset is its whole combat zone plus its body: a station point lies on 0.6 x zone_radius, the hull reaches 176 px past it.
		"Space Fortress": [_fortress_anchor(hub), FORTRESS_CONFIG.zone_radius + FORTRESS_BODY_RADIUS, FORTRESS_CONFIG.perceive_radius],
		# A hunter's reach is its leash: it can sit `hunt_leash_radius` from the anchor and still notice the player `perceive_radius` from its hull.
		"Dreadnought": [_dreadnought_anchor(hub), DREADNOUGHT_CONFIG.hunt_leash_radius, DREADNOUGHT_CONFIG.perceive_radius],
	}


## World radius of one element of the space, read from the un-instantiated-in-tree scene (a `Wreck`'s `@onready` shape
## is not resolved before it enters the tree, so its body circle is read directly).
func _element_radius(node: Node) -> float:
	if node is Minefield:
		# `Minefield` has no `trigger_radius` of its own: read it from the proximity mine scene. A placed drifting mine can
		# wander `drift_leash` from its ring point. The hub field is 200 + 120 + 80 = 400 px.
		var f := node as Minefield
		return f.radius + (f.drift_leash if f.w_drifting > 0.0 else 0.0) \
				+ float(EnemyMineScenes.export_of(EnemyMine.Variant.PROXIMITY, &"trigger_radius", 80.0))
	if node is EmpZone:
		# A `Node2D` parent of a `HazardField`: without this branch the sweep would read a placed zone as radius 0.
		return (node as EmpZone).radius()
	if node is HazardField:
		return (node as HazardField).radius
	if node is DebrisFragment:
		return (node as DebrisFragment).contact_radius()
	if node is Wreck:
		var shape_node := node.get_node("CollisionShape2D") as CollisionShape2D
		return (shape_node.shape as CircleShape2D).radius * absf(shape_node.scale.x * (node as Node2D).scale.x)
	return 0.0


## `[position, radius, name]` for every element of the space (the space itself sits at the hub origin).
func _space_elements(hub: Node) -> Array:
	var space := hub.get_node("TacticalSpace") as Node2D
	var out: Array = []
	for child: Node in space.get_children():
		out.append([space.position + (child as Node2D).position, _element_radius(child), String(child.name)])
	return out


func _space_clearance_violations(hub: Node, elements: Array) -> Array[String]:
	var out: Array[String] = []
	var groups := _patrol_groups(hub)
	for e: Array in elements:
		for label: String in groups:
			var g: Array = groups[label]
			var clearance: float = (g[0] as Vector2).distance_to(e[0]) - float(e[1]) - float(g[1]) - float(g[2])
			if clearance <= 100.0:
				out.append("%s anchor does not clear %s by > 100 px past its idle ring + perceive_radius (%.1f)"
						% [label, e[2], clearance])
	var points := _interactable_points(hub)
	for e: Array in elements:
		for p: Vector2 in points:
			var clearance: float = p.distance_to(e[0]) - float(e[1])
			if clearance <= 300.0:
				out.append("%s is only %.1f px from %s (needs > 300)" % [e[2], clearance, p])
	return out


func test_the_tactical_space_has_the_planned_parts() -> void:
	var hub := HUB_SCENE.instantiate()
	var space := hub.get_node("TacticalSpace") as Node2D
	var wells: Array[Node2D] = []
	var anomalies: Array[Node2D] = []
	var structures: Array[Node2D] = []
	var debris: Array[Node2D] = []
	for child: Node in space.get_children():
		if child is HazardField and (child as HazardField).kind == &"gravity_well":
			wells.append(child)
		elif child is HazardField and (child as HazardField).kind == &"anomaly":
			anomalies.append(child)
		elif child is Wreck:
			structures.append(child)
		elif child is DebrisFragment:
			debris.append(child)
	assert_eq(wells.size(), 1, "one gravity well")
	assert_eq(anomalies.size(), 1, "one energy anomaly")
	assert_eq(structures.size(), 3, "three placed structures")
	assert_between(debris.size(), 2, 3, "two or three debris pieces")
	if wells.size() == 1 and anomalies.size() == 1:
		var well := space.position + wells[0].position
		assert_between(well.distance_to(space.position + anomalies[0].position), 650.0, 750.0, "anomaly 650-750 px from the well")
		var toward_hub := (-well).normalized()
		for s: Node2D in structures:
			var offset := space.position + s.position - well
			assert_between(offset.length(), 450.0, 550.0, "%s sits 450-550 px from the well" % s.name)
			assert_gt(offset.normalized().dot(toward_hub), 0.8, "%s is on the hub side of the well" % s.name)
	for s: Node2D in structures:
		assert_eq((s as Wreck).lifetime, 0.0, "%s is permanent" % s.name)
		assert_eq((s as Wreck).drift_velocity, Vector2.ZERO, "%s does not drift" % s.name)
	hub.free()


func test_the_tactical_space_is_centred_on_the_planned_bearing_and_ring() -> void:
	var hub := HUB_SCENE.instantiate()
	var well: Vector2 = _space_elements(hub).filter(func(e: Array) -> bool: return e[1] == 420.0)[0][0]
	assert_almost_eq(rad_to_deg(well.angle()), 22.5, 1.0, "bearing 22.5 deg")
	assert_almost_eq(well.length(), 3200.0, 5.0, "on the 3200 px ring")
	hub.free()


func test_every_element_of_the_tactical_space_clears_every_patrol_and_interactable() -> void:
	var hub := HUB_SCENE.instantiate()
	var elements := _space_elements(hub)
	assert_gte(elements.size(), 7, "sanity: the sweep found the whole space")
	var violations := _space_clearance_violations(hub, elements)
	assert_true(violations.is_empty(), "\n".join(violations))
	hub.free()


## Boundary: the sweep can reject. A pickup-sized point moved next to the well, and an element pushed onto the
## Gatling's anchor, are both reported.
func test_the_space_clearance_sweep_can_reject() -> void:
	var hub := HUB_SCENE.instantiate()
	var elements := _space_elements(hub)
	var gatling: Vector2 = (_patrol_groups(hub)["Gatling"] as Array)[0]
	elements.append([gatling + Vector2(0.0, 400.0), 420.0, "Planted"])
	var violations := _space_clearance_violations(hub, elements)
	assert_gt(violations.size(), 0, "a well planted 400 px from the Gatling's anchor is caught")
	assert_true(violations.any(func(v: String) -> bool: return v.begins_with("Gatling") and v.contains("Planted")))
	hub.free()


func test_every_placed_debris_piece_has_speed_zero_and_no_lifetime() -> void:
	var hub := HUB_SCENE.instantiate()
	var found := 0
	for child: Node in hub.get_node("TacticalSpace").get_children():
		if child is DebrisFragment:
			found += 1
			assert_eq((child as DebrisFragment).speed, 0.0, "%s must not drift away" % child.name)
			assert_eq((child as DebrisFragment).lifetime, 0.0, "%s is permanent" % child.name)
	assert_between(found, 2, 3)
	hub.free()


## The space gives a real Sniper a reason to hide: on each structure, a Sniper on the hub side and the player on the far
## side are refused a line by the real physics, and a same-side control gets one.
func test_the_space_has_a_sight_line_blocker_that_refuses_a_real_sniper_a_line() -> void:
	var h: RefCounted = HARNESS.open_space()
	add_child_autofree(h.root)
	var donor := HUB_SCENE.instantiate()
	var space := donor.get_node("TacticalSpace").duplicate() as Node2D
	donor.free()
	h.root.add_child(space)
	var well := Vector2.ZERO
	for child: Node in space.get_children():
		if child is HazardField and (child as HazardField).kind == &"gravity_well":
			well = (child as Node2D).global_position
	var sniper := load("res://assault/scenes/enemies/sniper/sniper.tscn").instantiate() as Sniper
	sniper.set_physics_process(false)
	h.root.add_child(sniper)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_gt(Hazards.count(), 0, "the space registers its hazards")
	var blockers := 0
	for child: Node in space.get_children():
		if not (child is Wreck):
			continue
		blockers += 1
		var s := child as Wreck
		var out_dir := (s.global_position - well).normalized()
		var reach := _element_radius(s) + 80.0
		sniper.global_position = s.global_position - out_dir * reach
		h.player.global_position = s.global_position + out_dir * reach
		assert_false((sniper.get_node("Brain") as EnemyBrain).can_see_player(),
				"%s stands between the Sniper and the player" % s.name)
		h.player.global_position = sniper.global_position - out_dir * 300.0
		assert_true((sniper.get_node("Brain") as EnemyBrain).can_see_player(),
				"control: the same-side line past %s is clear" % s.name)
	assert_eq(blockers, 3, "all three structures were exercised")


## While the space exists every patrol row stays what it was: the same fifteen seeds and the same composition (the
## frame-0 row above is parameterised over with / without the space).
func test_with_the_space_present_the_patrol_seeds_and_composition_are_unchanged() -> void:
	var built := _spawn_hub(PATROL_SEED, -1, _player_spawn, false, true)
	assert_gt(Hazards.count(), 0, "sanity: the tactical space is registered")
	assert_eq(_brain_seeds(built.container), _expected_seeds(), "the space draws nothing from the patrol rng")
	var found := _swarm_and_razor(built.container)
	assert_eq((found.swarms as Array).size(), 4)
	assert_eq(_live_children(built.container).size(), 23, "nothing but the sixteen patrol groups spawned (the Heavy Gunship, the Carrier, the Space Fortress and the Dreadnought last)")


# ── Phase 7 (plan §2.15, t14): the Mine Layer's patrol and the placed minefield ────────────────

## The hub's own `TacticalSpace/Minefield`, a copy placed in a bare Open Space world with its processing off, for
## hand-ticking. Its position is the real one.
func _hub_field() -> Minefield:
	var h: RefCounted = HARNESS.open_space()
	add_child_autofree(h.root)
	var donor := HUB_SCENE.instantiate()
	var field := donor.get_node("TacticalSpace/Minefield").duplicate() as Minefield
	field.position = (donor.get_node("TacticalSpace") as Node2D).position + (donor.get_node("TacticalSpace/Minefield") as Node2D).position
	donor.free()
	field.process_mode = Node.PROCESS_MODE_DISABLED
	h.root.add_child(field)
	return field


func test_the_hub_field_is_the_planned_ring_with_the_planned_weights() -> void:
	var hub := HUB_SCENE.instantiate()
	var field := hub.get_node("TacticalSpace/Minefield") as Minefield
	var space := hub.get_node("TacticalSpace") as Node2D
	assert_not_null(field, "the hub places a Minefield under TacticalSpace")
	assert_eq(space.position + field.position, Vector2(3300.0, 560.0), "at (3300, 560)")
	assert_eq(field.pattern, Minefield.Pattern.RING)
	assert_eq(field.count, 9)
	assert_eq(field.radius, 200.0)
	assert_eq(field.rng_seed, 7, "seed-stable")
	assert_eq(field.hostility, EnemyMine.Hostility.ALL)
	assert_eq([field.w_proximity, field.w_chain, field.w_drifting, field.w_emp, field.w_homing, field.w_pulse],
			[0.4, 0.3, 0.15, 0.15, 0.0, 0.0])
	assert_almost_eq(_element_radius(field), 400.0, 0.01, "radius 200 + drift leash 120 + proximity trigger 80")
	hub.free()


## The sweep covers the field (it is an element of the space), and the plan's computed clearances hold.
func test_the_field_clears_the_mine_layer_and_gatling_groups_by_the_planned_margins() -> void:
	var hub := HUB_SCENE.instantiate()
	var found := false
	for e: Array in _space_elements(hub):
		if e[2] != "Minefield":
			continue
		found = true
		var groups := _patrol_groups(hub)
		var layer: Array = groups["Mine Layer"]
		var gatling: Array = groups["Gatling"]
		var to_layer: float = (layer[0] as Vector2).distance_to(e[0]) - float(e[1]) - float(layer[1]) - float(layer[2])
		var to_gatling: float = (gatling[0] as Vector2).distance_to(e[0]) - float(e[1]) - float(gatling[1]) - float(gatling[2])
		print("Minefield clearance: Mine Layer %.1f px, Gatling %.1f px" % [to_layer, to_gatling])
		assert_almost_eq(to_layer, 586.0, 3.0, "plan: 1796 - 400 - 810")
		assert_almost_eq(to_gatling, 775.0, 3.0, "plan: Gatling 775 px")
		assert_eq(float(e[1]), 400.0)
	assert_true(found, "the sweep's element list includes the Minefield")
	hub.free()


## Boundary: the sweep rejects a field pushed onto the Mine Layer's anchor.
func test_the_space_clearance_sweep_rejects_a_minefield_on_the_mine_layers_anchor() -> void:
	var hub := HUB_SCENE.instantiate()
	var elements := _space_elements(hub)
	elements.append([_mine_layer_anchor(hub) + Vector2(0.0, 500.0), 400.0, "PlantedField"])
	var violations := _space_clearance_violations(hub, elements)
	assert_true(violations.any(func(v: String) -> bool: return v.begins_with("Mine Layer") and v.contains("PlantedField")))
	hub.free()


## Plan §2.15: every hub field mine (PROXIMITY ones built from `mine.tscn` with its authored 8.0 s life included) is
## still live, placed, ALL and registered 60 s after load. Hand-ticked.
func test_every_hub_field_mine_is_still_live_60_seconds_after_load() -> void:
	var field := _hub_field()
	await wait_process_frames(1)
	var mines := field.mines()
	assert_eq(mines.size(), 9, "the ring laid its nine mines")
	var proximity := 0
	for m: EnemyMine in mines:
		if m.variant == EnemyMine.Variant.PROXIMITY:
			proximity += 1
	assert_gt(proximity, 0, "the field holds mine.tscn mines (authored life 8.0)")
	assert_eq(EnemyMineScenes.export_of(EnemyMine.Variant.PROXIMITY, &"mine_life", 0.0), 8.0, "precondition")
	for i: int in 3600:
		for m: EnemyMine in mines:
			m._physics_process(DT)
		field._physics_process(DT)
	assert_true(is_instance_valid(field), "the field is still there")
	for m: EnemyMine in mines:
		assert_true(is_instance_valid(m), "a field mine freed itself")
		if not is_instance_valid(m):
			continue
		assert_eq(m.hostility, EnemyMine.Hostility.ALL)
		assert_true(m.placed)
		assert_false(m.is_fizzling(), "no field mine fizzles")
		var registered := false
		for info: HazardInfo in Hazards.around(m.global_position, 1.0):
			registered = registered or info.source == m
		assert_true(registered, "still registered as a hazard")


# ── Phase 8 (plan §2.17, t18): a Laser Tender, a twin-drone pair and the defended derelict site ────────────────────────
# Draws 16 and 17 are appended after the Mine Layer, so every earlier seed is unchanged. The site is a scene node under
# `EnemyContainer` (a `TurretGroup` preset): it draws nothing from the patrol rng, and `_spawn_hub()`'s bare script never
# places it, so every spawn row above sees only the patrol. Sweep A keeps the site's fire reach off the player's safe
# places; sweep B keeps every patrol's idle ring off the site's structures.

const TENDER_CONFIG: LaserTenderConfig = preload("res://assault/scenes/enemies/laser_tender/laser_tender_config.tres")
const TWIN_CONFIG: TwinLaserDroneConfig = preload(
		"res://assault/scenes/enemies/twin_laser_drone/twin_laser_drone_config.tres")
const SITE_SCENE_PATH := "res://assault/scenes/structures/turret_group/presets/hub_defense_site.tscn"
const GENERATOR_SCENE_PATH := "res://assault/scenes/enemies/shield_generator/shield_generator.tscn"
const POWER_SCENE_PATH := "res://assault/scenes/enemies/power_source/power_source.tscn"
const TURRET_SCENE_PATH := "res://assault/scenes/enemies/defense_turret/defense_turret.tscn"
const HEAVY_SCENE_PATH := "res://assault/scenes/enemies/heavy_emplacement/heavy_emplacement.tscn"
## Sweep A's margin: the interactable margin the TacticalSpace sweep uses (`_space_clearance_violations`).
const SITE_POINT_MARGIN := 300.0
## Sweep B's margin past the site's footprint (plan §2.17).
const SITE_FOOTPRINT_MARGIN := 100.0
## Smallest gap between two site bodies, or a site body and a derelict, px.
const SITE_BODY_GAP := 30.0


func _tender_anchor(hub: Node) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(float(hub.laser_tender_anchor_bearing_deg))) * float(hub.laser_tender_ring_radius)


func _twin_anchor(hub: Node) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(float(hub.twin_pair_anchor_bearing_deg))) * float(hub.twin_pair_ring_radius)


## A twin pair's worst idle offset: the drones spawn `rig_length / 2` either side of the anchor, then circle it at `idle_radius`
## within `slot_tolerance`.
func _twin_idle_offset() -> float:
	return maxf(TWIN_CONFIG.idle_radius + TWIN_CONFIG.slot_tolerance, TWIN_CONFIG.rig_length * 0.5)


func _laser_tenders(container: Node2D) -> Array[LaserTender]:
	var out: Array[LaserTender] = []
	for c: Node in container.get_children():
		if c is LaserTender:
			out.append(c)
	return out


func _twin_drones(container: Node2D) -> Array[TwinLaserDrone]:
	var out: Array[TwinLaserDrone] = []
	for c: Node in container.get_children():
		if c is TwinLaserDrone:
			out.append(c)
	return out


func _live_children(container: Node2D) -> Array[Node]:
	return container.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())


func _nearest_margin(anchor: Vector2, idle: float, perceive: float, points: Array[Vector2]) -> float:
	var nearest := INF
	for p: Vector2 in points:
		nearest = minf(nearest, p.distance_to(anchor))
	return nearest - idle - perceive


func test_laser_tender_anchor_clears_every_planet_pickup_and_the_player_spawn() -> void:
	var hub := HUB_SCENE.instantiate()
	assert_eq(float(hub.laser_tender_ring_radius), 2600.0)
	assert_eq(float(hub.laser_tender_anchor_bearing_deg), 112.5)
	var anchor := _tender_anchor(hub)
	var points := _interactable_points(hub)
	_assert_group_clears(anchor, TENDER_CONFIG.idle_radius, TENDER_CONFIG.perceive_radius, points, "Laser Tender")
	print("Laser Tender ring margin: %.1f px" % _nearest_margin(anchor, TENDER_CONFIG.idle_radius, TENDER_CONFIG.perceive_radius, points))
	hub.free()


func test_twin_pair_anchor_clears_every_planet_pickup_and_the_player_spawn() -> void:
	var hub := HUB_SCENE.instantiate()
	assert_eq(float(hub.twin_pair_ring_radius), 2600.0)
	assert_eq(float(hub.twin_pair_anchor_bearing_deg), -157.5)
	var anchor := _twin_anchor(hub)
	var points := _interactable_points(hub)
	_assert_group_clears(anchor, _twin_idle_offset(), TWIN_CONFIG.perceive_radius, points, "Twin Pair")
	print("Twin pair ring margin: %.1f px" % _nearest_margin(anchor, _twin_idle_offset(), TWIN_CONFIG.perceive_radius, points))
	hub.free()


func test_the_tender_and_the_pair_spawn_bound_on_their_anchors() -> void:
	var built := _spawn_hub(PATROL_SEED)
	var container: Node2D = built.container
	var tenders := _laser_tenders(container)
	var drones := _twin_drones(container)
	assert_eq(tenders.size(), 1, "one Laser Tender")
	assert_eq(drones.size(), 2, "two Twin-Laser Drones")
	if tenders.size() != 1 or drones.size() != 2:
		return
	var tender_anchor := _tender_anchor(built.hub)
	var twin_anchor := _twin_anchor(built.hub)
	assert_eq((tenders[0].get_node("Brain") as LaserTenderBrain).patrol_anchor, tender_anchor)
	assert_eq(tenders[0].global_position, tender_anchor, "the tender spawns on its anchor")
	var rig := drones[0].pair()
	assert_not_null(rig, "the drones are bound")
	assert_eq(drones[1].pair(), rig, "as one TwinLaserPair")
	assert_null(rig.controller if rig != null else null, "a standalone pair: no tender controls it")
	for d: TwinLaserDrone in drones:
		assert_eq((d.get_node("Brain") as TwinLaserDroneBrain).patrol_anchor, twin_anchor, "both drones share the pair's anchor")
	assert_almost_eq(drones[0].global_position.distance_to(drones[1].global_position), TWIN_CONFIG.rig_length, 0.01,
			"spawned rig_length apart, centred on the anchor")
	assert_almost_eq((drones[0].global_position + drones[1].global_position) * 0.5, twin_anchor, Vector2(0.01, 0.01))
	assert_eq(_live_children(container).size(), 16 + 3 + 1 + 2 + 1, "the sixteen draws before, the tender, the two drones, the Hacker, the Heavy Gunship, the Carrier, the Space Fortress and the Dreadnought")


# ── The defended derelict site ─────────────────────────────────────────────────────────────────────────────────────

## Every `TurretGroup` and `LaserFence` child of the hub's `EnemyContainer` (the site sweeps' subjects).
func _hub_sites(hub: Node) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for c: Node in hub.get_node("EnemyContainer").get_children():
		if c is TurretGroup or c is LaserFence:
			out.append(c)
	return out


## The body circle radius of an off-tree member root (its root `CollisionShape2D`, times the node scales).
func _body_radius(root: Node) -> float:
	var shape_node := root.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null or not (shape_node.shape is CircleShape2D):
		return 0.0
	return (shape_node.shape as CircleShape2D).radius * absf(shape_node.scale.x * (root as Node2D).scale.x)


## A fence's posts' separation and post body radius, read off-tree.
func _fence_geometry(fence: LaserFence) -> Dictionary:
	var a := fence.get_node("PostA") as Node2D
	var b := fence.get_node("PostB") as Node2D
	return {"a": a.position, "b": b.position, "half": a.position.distance_to(b.position) * 0.5, "post_radius": _body_radius(a)}


## A fence's fire reach from its own origin: half its post separation + the beam's drawn half width + its hazard pad (plan §2.17).
func _fence_reach(fence: LaserFence) -> float:
	var beam := fence.get_node("Beam")
	return float(_fence_geometry(fence)["half"]) + float(beam.get(&"draw_half_width")) + float(beam.get(&"hazard_pad"))


## The reach of one member root from its own origin that is not a mount's: a fence's beam, else the config's `perceive_radius` (0 for the
## generator, the source and the posts: their configs have none). Mount reaches come from `TurretGroup.mount_reaches()`.
func _member_reach(root: Node) -> float:
	if root is LaserFence:
		return _fence_reach(root as LaserFence)
	var cfg: Variant = root.get(&"config")
	if cfg is Resource and &"perceive_radius" in cfg:
		return float(cfg.get(&"perceive_radius"))
	return 0.0


## The site's structural extent of one member root from its own origin: body radius, or for a fence its half length + a post's radius.
func _member_extent(root: Node) -> float:
	if root is LaserFence:
		var geo := _fence_geometry(root as LaserFence)
		return float(geo["half"]) + float(geo["post_radius"])
	return _body_radius(root)


## `[origin, reach, footprint, label]` for one site: a group's reach is the max over its slots of |offset| + max(the member's
## `perceive_radius`, its mounts' reach) (the mounts read through `TurretGroup.mount_reaches()`, which honours a slot's `variant`, measured
## from each mount); its footprint the max over its slots of |offset| + the member's extent, + `SITE_FOOTPRINT_MARGIN`. A standalone fence is
## one slot at 0.
func _site_extent(site: Node2D) -> Array:
	var reach := 0.0
	var footprint := 0.0
	if site is LaserFence:
		reach = _fence_reach(site as LaserFence)
		footprint = _member_extent(site)
	else:
		for child: Node in site.get_children():
			var slot := child as TurretGroupSlot
			if slot == null or slot.member_scene == null:
				continue
			var root := slot.member_scene.instantiate()
			reach = maxf(reach, slot.position.length() + _member_reach(root))
			footprint = maxf(footprint, slot.position.length() + _member_extent(root))
			root.free()
		for m: Dictionary in (site as TurretGroup).mount_reaches():
			reach = maxf(reach, (m["position"] as Vector2).length() + float(m["reach"]))
	return [site.position, reach, footprint + SITE_FOOTPRINT_MARGIN, String(site.name)]


## Sweep A: every interactable a site's fire reach does not clear by more than `SITE_POINT_MARGIN`.
func _site_reach_violations(hub: Node) -> Array[String]:
	var out: Array[String] = []
	var points := _interactable_points(hub)
	for site: Node2D in _hub_sites(hub):
		var e := _site_extent(site)
		for p: Vector2 in points:
			var clearance: float = p.distance_to(e[0]) - float(e[1])
			if clearance <= SITE_POINT_MARGIN:
				out.append("%s's fire reach (%.0f px) is only %.1f px from %s (needs > %.0f)" % [e[3], e[1], clearance, p, SITE_POINT_MARGIN])
	return out


## Sweep B: every patrol group whose idle ring does not clear a site's footprint.
func _site_footprint_violations(hub: Node, groups: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for site: Node2D in _hub_sites(hub):
		var e := _site_extent(site)
		for label: String in groups:
			var g: Array = groups[label]
			var clearance: float = (g[0] as Vector2).distance_to(e[0]) - float(g[1])
			if clearance <= float(e[2]):
				out.append("%s's idle ring reaches within %.1f px of %s (footprint %.1f)" % [label, clearance, e[3], e[2]])
	return out


func test_hub_defense_site_reach_clears_spawn_triggers_and_pickups() -> void:
	var hub := HUB_SCENE.instantiate()
	var sites := _hub_sites(hub)
	assert_gte(sites.size(), 1, "sanity: the sweep found the site")
	for site: Node2D in sites:
		var e := _site_extent(site)
		var nearest := INF
		for p: Vector2 in _interactable_points(hub):
			nearest = minf(nearest, p.distance_to(e[0]) - float(e[1]))
		print("%s: fire reach %.1f px, nearest interactable clears it by %.1f px" % [e[3], e[1], nearest])
	var site := sites[0] as TurretGroup
	if site != null:
		var lance := site.get_node("LanceTurret") as TurretGroupSlot
		assert_almost_eq(float(_site_extent(site)[1]), lance.position.length() + TurretMountScenes.reach_of(TurretMount.Variant.LANCE), 0.01,
				"the lance turret sets the site's reach")
		assert_almost_eq(float(_site_extent(site)[1]), 1360.0, 0.5, "the plan's 1360 px (260 + 1100)")
	var violations := _site_reach_violations(hub)
	assert_true(violations.is_empty(), "\n".join(violations))
	hub.free()


## Boundary: sweep A can reject. A real `MissionTrigger` placed 1000 px from the site origin, inside its reach, is reported.
func test_a_mission_trigger_inside_the_sites_reach_fails_sweep_a() -> void:
	var hub := HUB_SCENE.instantiate()
	assert_true(_site_reach_violations(hub).is_empty(), "sanity: the real scene is clear")
	var site := _hub_sites(hub)[0]
	var trigger := MissionTrigger.new()
	trigger.name = "PlantedTrigger"
	trigger.position = site.position + Vector2(-1000.0, 0.0)
	hub.add_child(trigger)
	var violations := _site_reach_violations(hub)
	assert_eq(violations.size(), 1, "the planted trigger, and nothing else, is caught")
	hub.free()


func test_hub_patrols_clear_the_defense_site() -> void:
	var hub := HUB_SCENE.instantiate()
	var groups := _patrol_groups(hub)
	assert_eq(groups.size(), 17, "every patrol group, the tender, the pair, the Hacker, the Heavy Gunship, the Carrier, the Space Fortress and the Dreadnought included")
	var sites := _hub_sites(hub)
	assert_gte(sites.size(), 1, "sanity: the sweep found the site")
	for site: Node2D in sites:
		var e := _site_extent(site)
		assert_lt(float(e[2]), 500.0, "%s's footprint (%.1f px) is the plan's ~400 px, not its fire reach" % [e[3], e[2]])
		var tightest := INF
		var who := ""
		for label: String in groups:
			var g: Array = groups[label]
			var c: float = (g[0] as Vector2).distance_to(e[0]) - float(g[1]) - float(e[2])
			if c < tightest:
				tightest = c
				who = label
		print("%s: footprint %.1f px; tightest patrol %s clears it by %.1f px" % [e[3], e[2], who, tightest])
	var violations := _site_footprint_violations(hub, groups)
	assert_true(violations.is_empty(), "\n".join(violations))
	hub.free()


## Boundary: sweep B can reject. A patrol anchored on the site origin is reported.
func test_a_patrol_anchored_on_the_site_fails_sweep_b() -> void:
	var hub := HUB_SCENE.instantiate()
	var groups := _patrol_groups(hub)
	assert_true(_site_footprint_violations(hub, groups).is_empty(), "sanity: the real scene is clear")
	var site := _hub_sites(hub)[0]
	groups["Planted"] = [site.position, 150.0, 600.0]
	var violations := _site_footprint_violations(hub, groups)
	assert_eq(violations.size(), 1)
	assert_true(violations.any(func(v: String) -> bool: return v.begins_with("Planted")))
	hub.free()


func test_the_hub_places_the_defense_site_under_the_enemy_container() -> void:
	var hub := HUB_SCENE.instantiate()
	var groups := (hub.get_node("EnemyContainer").get_children() as Array).filter(func(c: Node) -> bool: return c is TurretGroup)
	assert_eq(groups.size(), 1, "exactly one turret group in the hub")
	if groups.size() == 1:
		var site := groups[0] as TurretGroup
		assert_eq(site.scene_file_path, SITE_SCENE_PATH)
		assert_eq(site.position, Vector2(2520.0, 1040.0), "guarding the TacticalSpace derelicts (plan §2.17)")
		assert_eq(site.coverage_radius, 450.0)
		assert_eq(site.coverage_holes().size(), 0, "it meets the coverage rule at 450 px")
	hub.free()


## The preset's slots, read off-tree: the heavy emplacement, a sweep / rocket / lance turret, a generator, a power source and a CYCLE
## laser fence whose posts are about 300 px apart.
func test_the_site_preset_has_the_planned_members() -> void:
	var site := (load(SITE_SCENE_PATH) as PackedScene).instantiate() as TurretGroup
	var scenes: Dictionary = {}
	var turret_variants: Array[int] = []
	var fences: Array[LaserFence] = []
	for child: Node in site.get_children():
		var slot := child as TurretGroupSlot
		if slot == null:
			continue
		var path := slot.member_scene.resource_path
		scenes[path] = int(scenes.get(path, 0)) + 1
		if path == TURRET_SCENE_PATH:
			turret_variants.append(slot.variant)
		var root := slot.member_scene.instantiate()
		if root is LaserFence:
			fences.append(root)
		else:
			root.free()
	turret_variants.sort()
	assert_eq(int(scenes.get(HEAVY_SCENE_PATH, 0)), 1, "one heavy emplacement")
	assert_eq(turret_variants, [int(TurretMount.Variant.SWEEP_BEAM), int(TurretMount.Variant.ROCKET_BATTERY), int(TurretMount.Variant.LANCE)],
			"a sweep, a rocket battery and a lance turret")
	assert_eq(int(scenes.get(GENERATOR_SCENE_PATH, 0)), 1, "one shield generator")
	assert_eq(int(scenes.get(POWER_SCENE_PATH, 0)), 1, "one power source")
	assert_eq(fences.size(), 1, "one laser fence")
	for f: LaserFence in fences:
		assert_eq(f.mode, LaserFence.Mode.CYCLE, "a temporary barrier")
		assert_almost_eq(float(_fence_geometry(f)["half"]) * 2.0, 300.0, 2.0, "posts about 300 px apart")
		f.free()
	assert_eq(site.get_child_count(), 7)
	site.free()


## The site's bodies in hub coordinates: `[centre, radius, name]` for every member (both fence posts), plus the barrier segment.
func _site_bodies(site: TurretGroup) -> Dictionary:
	var bodies: Array = []
	var segment: Array = []
	for child: Node in site.get_children():
		var slot := child as TurretGroupSlot
		if slot == null:
			continue
		var root := slot.member_scene.instantiate()
		var at := site.position + slot.position
		if root is LaserFence:
			var geo := _fence_geometry(root as LaserFence)
			bodies.append([at + (geo["a"] as Vector2), float(geo["post_radius"]), "%s/PostA" % slot.name])
			bodies.append([at + (geo["b"] as Vector2), float(geo["post_radius"]), "%s/PostB" % slot.name])
			segment = [at + (geo["a"] as Vector2), at + (geo["b"] as Vector2), float(root.get_node("Beam").get(&"draw_half_width"))]
		else:
			bodies.append([at, _body_radius(root), String(slot.name)])
		root.free()
	return {"bodies": bodies, "segment": segment}


func _derelicts(hub: Node) -> Array:
	return _space_elements(hub).filter(func(e: Array) -> bool:
		return hub.get_node("TacticalSpace").get_node(NodePath(e[2])) is Wreck)


## Every pair of site bodies and derelicts too close together, and every body the barrier's drawn beam would touch.
func _site_geometry_violations(hub: Node, site: TurretGroup) -> Array[String]:
	var out: Array[String] = []
	var found := _site_bodies(site)
	var bodies: Array = found.bodies
	var derelicts := _derelicts(hub)
	var all: Array = bodies + derelicts
	for i: int in all.size():
		for j: int in range(i + 1, all.size()):
			if i >= bodies.size():
				continue  # two derelicts: TacticalSpace's own business
			var gap: float = (all[i][0] as Vector2).distance_to(all[j][0]) - float(all[i][1]) - float(all[j][1])
			if gap < SITE_BODY_GAP:
				out.append("%s and %s are %.1f px apart (need >= %.0f)" % [all[i][2], all[j][2], gap, SITE_BODY_GAP])
	# The moved members sit inside the gravity well's pull (harmless: no mover), but never under its stress pulse.
	var space := hub.get_node("TacticalSpace") as Node2D
	for child: Node in space.get_children():
		if child is HazardField and (child as HazardField).kind == &"gravity_well":
			var well := space.position + (child as Node2D).position
			var damage_radius := float(child.get(&"damage_radius"))
			for b: Array in bodies:
				var gap: float = (b[0] as Vector2).distance_to(well) - float(b[1]) - damage_radius
				if gap <= 0.0:
					out.append("%s is inside the gravity well's damage_radius (%.1f px)" % [b[2], gap])
	var seg: Array = found.segment
	if not seg.is_empty():
		for e: Array in all:
			if String(e[2]).contains("/Post"):
				continue
			var p := Geometry2D.get_closest_point_to_segment(e[0], seg[0], seg[1])
			var gap: float = p.distance_to(e[0]) - float(e[1])
			if gap <= float(seg[2]):
				out.append("the barrier passes %.1f px from %s (need > %.0f)" % [gap, e[2], seg[2]])
	return out


func test_the_site_bodies_clear_each_other_and_the_derelicts() -> void:
	var hub := HUB_SCENE.instantiate()
	var site := _hub_sites(hub)[0] as TurretGroup
	assert_eq(_derelicts(hub).size(), 3, "sanity: the three derelicts")
	var violations := _site_geometry_violations(hub, site)
	assert_true(violations.is_empty(), "\n".join(violations))
	hub.free()


## Boundary: the plan's first offset for the heavy emplacement, the site origin, sits inside the cargo platform and is reported.
func test_a_heavy_emplacement_on_the_site_origin_fails_the_geometry_check() -> void:
	var hub := HUB_SCENE.instantiate()
	var site := _hub_sites(hub)[0] as TurretGroup
	(site.get_node("HeavyEmplacement") as Node2D).position = Vector2.ZERO
	var violations := _site_geometry_violations(hub, site)
	assert_true(violations.any(func(v: String) -> bool: return v.begins_with("HeavyEmplacement and StructureCargoPlatform")),
			"\n".join(violations))
	hub.free()


## The site spawned into an Open Space container (the hub's `EnemyContainer` stand-in), ticks off: `[group, members, container]`.
func _spawn_site() -> Array:
	var h: RefCounted = HARNESS.open_space()
	add_child_autofree(h.root)
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var site := (load(SITE_SCENE_PATH) as PackedScene).instantiate() as TurretGroup
	site.position = Vector2(2520.0, 1040.0)
	container.add_child(site)
	site.spawn_members()
	site.set_physics_process(false)
	var members := site.members()
	for m: Node2D in members:
		m.set_physics_process(false)
	return [site, members, container]


func _enemy_shield_of(m: Node) -> EnemyShield:
	for c: Node in m.get_children():
		if c is EnemyShield:
			return c
	return null


func test_the_site_spawns_powered_members_into_the_container_shielded_except_the_fence_posts() -> void:
	var spawned := _spawn_site()
	var site: TurretGroup = spawned[0]
	var members: Array = spawned[1]
	var container: Node2D = spawned[2]
	assert_eq(members.size(), 7, "every slot spawned")
	assert_true(site.is_powered(), "the group is powered")
	var generator: ShieldGenerator = null
	var fence: LaserFence = null
	for m: Node2D in members:
		assert_eq(m.get_parent(), container, "%s is a sibling of the group in EnemyContainer" % m.name)
		if m.has_method("is_powered"):
			assert_true(bool(m.call("is_powered")), "%s is powered" % m.name)
		if m is LaserFence:
			fence = m
			for post: LaserEmitter in (m as LaserFence).posts():
				assert_true(post.is_in_group(site.owner_group), "fence post %s is in the group's owner set" % post.name)
		else:
			assert_true(m.is_in_group(site.owner_group), "%s is in the group's owner set" % m.name)
			assert_true(m.is_in_group("enemies"), "%s is an enemy" % m.name)
		if m is ShieldGenerator:
			generator = m
		if m is PowerSource:
			assert_true((m as PowerSource).provides_power(), "the source powers the group")
	assert_not_null(generator, "the site has a generator")
	assert_not_null(fence, "the site has a laser fence")
	if generator == null or fence == null:
		return
	# One generator tick, then each bubble's own tick (the `test_turret_group.gd` `_gen_step` shape).
	site.tick(DT)
	generator._physics_process(DT)
	for m: Node2D in members:
		var s := _enemy_shield_of(m)
		if s != null:
			s._tick(DT)
	var shielded := 0
	for m: Node2D in members:
		if m is LaserFence or m == generator:
			continue
		var s := _enemy_shield_of(m)
		assert_not_null(s, "%s carries a bubble" % m.name)
		if s != null:
			shielded += 1
			assert_true(s.is_up(), "%s's bubble is up" % m.name)
			assert_true((m as BaseEnemy).hurt_box.has_absorber(), "%s's bubble sits in its hurtbox's absorber slot" % m.name)
	assert_eq(shielded, 5, "the heavy emplacement, three turrets and the power source")
	assert_null(_enemy_shield_of(generator), "the generator does not shield itself")
	for post: LaserEmitter in fence.posts():
		assert_null(_enemy_shield_of(post), "fence post %s is never shielded" % post.name)
		assert_false(post.hurt_box.has_absorber(), "and holds no absorber")
	assert_eq(generator.tethers().size(), 5, "one tether per shielded member")


# ── Phase 9 (plan §2.16, t13): the Hacker, the sector and pulsed jammers and the EMP zone ──────────────────────────────
#
# Draw 18 is the Hacker on the 2600 ring at 67.5 deg; the Hacker is one more `_patrol_groups()` entry, so every sweep above covers it. The
# sector jammer stands beside `HubDefenseSite` and the pulsed jammer beside the Ph6 / Ph7 hazards, both under `EnemyContainer` like every
# enemy (a jammer in `TacticalSpace` would read as radius 0 to the sweep). Sweep C keeps every jammer's field, plus a margin, off the spawn,
# the triggers and the pickups: the player is never jammed while arriving or dwelling at a planet.

## Sweep C's margin past a jammer's field, px (the interactable margin of the TacticalSpace sweep).
const JAMMER_POINT_MARGIN := 300.0
## The EMP zone keeps this edge-to-edge distance from each jammer field.
const ZONE_JAMMER_GAP := 500.0


func _hacker_anchor(hub: Node) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(float(hub.hacker_anchor_bearing_deg))) * float(hub.hacker_ring_radius)


## `[position, field radius, name]` of every `JammingStructure` child of the hub's `EnemyContainer` (any variant); the field radius
## is read from its `Field` child, whose scene value a row of `test_jamming_structure.gd` pins to the config.
func _hub_jammers(hub: Node) -> Array:
	var container := hub.get_node("EnemyContainer") as Node2D
	var out: Array = []
	for child: Node in container.get_children():
		if child is JammingStructure:
			out.append([container.position + (child as Node2D).position, (child.get_node("Field") as HazardField).radius,
					String(child.name)])
	return out


## Sweep C: every jammer keeps `field_radius + JAMMER_POINT_MARGIN` clear of every interactable point.
func _jammer_clearance_violations(hub: Node, jammers: Array) -> Array[String]:
	var out: Array[String] = []
	for j: Array in jammers:
		for p: Vector2 in _interactable_points(hub):
			var clearance: float = p.distance_to(j[0]) - float(j[1])
			if clearance <= JAMMER_POINT_MARGIN:
				out.append("jammer %s field is only %.1f px from %s (needs > %.0f)" % [j[2], clearance, p, JAMMER_POINT_MARGIN])
	return out


func test_the_hacker_takes_draw_18_on_the_2600_ring_at_67_5_degrees() -> void:
	var hub := HUB_SCENE.instantiate()
	assert_eq(float(hub.hacker_ring_radius), 2600.0)
	assert_eq(float(hub.hacker_anchor_bearing_deg), 67.5)
	var anchor := _hacker_anchor(hub)
	assert_almost_eq(anchor.x, 995.0, 1.0, "the plan's anchor x")
	assert_almost_eq(anchor.y, 2402.0, 1.0, "the plan's anchor y")
	hub.free()
	var built := _spawn_hub(PATROL_SEED)
	var hackers: Array[HackerFrigate] = []
	for c: Node in built.container.get_children():
		if c is HackerFrigate:
			hackers.append(c)
	assert_eq(hackers.size(), 1, "one Hacker Frigate")
	if hackers.size() != 1:
		return
	var brain := hackers[0].get_node("Brain") as HackerFrigateBrain
	assert_eq(brain.patrol_anchor, _hacker_anchor(built.hub), "it carries its patrol anchor")
	assert_eq(hackers[0].global_position, _hacker_anchor(built.hub), "and spawns on it")
	assert_eq(brain.rng_seed, _expected_seeds()[18], "it takes draw 18")
	assert_false(brain.start_engaged, "it idles on patrol")


func test_hacker_anchor_clears_every_planet_pickup_and_the_player_spawn() -> void:
	var hub := HUB_SCENE.instantiate()
	var anchor := _hacker_anchor(hub)
	var points := _interactable_points(hub)
	_assert_group_clears(anchor, HACKER_CONFIG.idle_radius, HACKER_CONFIG.perceive_radius, points, "Hacker")
	print("Hacker ring margin: %.1f px" % _nearest_margin(anchor, HACKER_CONFIG.idle_radius, HACKER_CONFIG.perceive_radius, points))
	hub.free()


func test_the_hacker_anchor_is_well_apart_from_every_other_patrol_anchor() -> void:
	var hub := HUB_SCENE.instantiate()
	var hacker := _hacker_anchor(hub)
	var groups := _patrol_groups(hub)
	for label: String in groups:
		if label == "Hacker":
			continue
		assert_gt((groups[label][0] as Vector2).distance_to(hacker), 1000.0, "the Hacker's anchor is clear of %s's" % label)
	hub.free()


func test_the_hub_places_a_sector_jammer_and_a_pulsed_jammer_under_the_enemy_container() -> void:
	var hub := HUB_SCENE.instantiate()
	var jammers := _hub_jammers(hub)
	assert_eq(jammers.size(), 2, "a sector jammer and a pulsed jammer")
	var by_name := {}
	for j: Array in jammers:
		by_name[j[2]] = j
	assert_true(by_name.has("SectorJammer") and by_name.has("PulsedJammer"), "both variants are placed: %s" % [by_name.keys()])
	if by_name.has("SectorJammer"):
		assert_eq(float(by_name["SectorJammer"][1]), 640.0, "the sector jammer's field radius is 640")
	if by_name.has("PulsedJammer"):
		assert_eq(float(by_name["PulsedJammer"][1]), 300.0, "the pulsed jammer's field radius is 300")
		var field := hub.get_node("EnemyContainer/PulsedJammer/Field") as HazardField
		assert_gt(field.cycle_active, 0.0, "the pulsed jammer cycles")
	hub.free()


## Sweep C: no jammer's field comes within `JAMMER_POINT_MARGIN` of the spawn, a trigger or a pickup.
func test_every_hub_jammer_keeps_its_field_and_a_margin_clear_of_the_spawn_triggers_and_pickups() -> void:
	var hub := HUB_SCENE.instantiate()
	var jammers := _hub_jammers(hub)
	assert_gt(jammers.size(), 0, "sanity: sweep C found the jammers")
	var violations := _jammer_clearance_violations(hub, jammers)
	assert_true(violations.is_empty(), "\n".join(violations))
	hub.free()


## Boundary: sweep C can reject. A synthetic jammer moved inside the margin of the player's spawn is reported (the real ones are not).
func test_a_jammer_moved_inside_the_margin_fails_sweep_c() -> void:
	var hub := HUB_SCENE.instantiate()
	var jammers := _hub_jammers(hub)
	assert_true(_jammer_clearance_violations(hub, jammers).is_empty(), "sanity: the real scene is clear")
	jammers.append([_player_spawn + Vector2(240.0 + JAMMER_POINT_MARGIN, 0.0), 240.0, "Planted"])
	var violations := _jammer_clearance_violations(hub, jammers)
	assert_gt(violations.size(), 0, "a local jammer whose field edge is only 300 px from the spawn is caught")
	assert_true(violations.all(func(v: String) -> bool: return v.contains("Planted")), "and only the planted one")
	hub.free()


## A jammer placed in `TacticalSpace` would read as radius 0 to the radius-aware sweeps there, and dodge them.
func test_no_jamming_structure_sits_in_the_tactical_space() -> void:
	var hub := HUB_SCENE.instantiate()
	for child: Node in hub.get_node("TacticalSpace").get_children():
		assert_false(child is JammingStructure, "%s is a jammer: place it under EnemyContainer, where sweep C reads it" % child.name)
	hub.free()


func test_the_hub_places_an_emp_zone_in_the_tactical_space_and_the_sweep_reads_its_radius() -> void:
	var hub := HUB_SCENE.instantiate()
	var zones: Array = _space_elements(hub).filter(func(e: Array) -> bool: return e[2] == "EmpZone")
	assert_eq(zones.size(), 1, "one EMP zone")
	if zones.size() == 1:
		assert_eq(float(zones[0][1]), 260.0, "the Ph6 sweep reads the zone's radius, not 0")
	hub.free()


## The EMP zone is edge to edge `ZONE_JAMMER_GAP` from both jammer fields (a lit field would otherwise sit on the pulse it cannot survive).
func test_the_emp_zone_keeps_its_distance_from_both_jammer_fields() -> void:
	var hub := HUB_SCENE.instantiate()
	var zone: Array = _space_elements(hub).filter(func(e: Array) -> bool: return e[2] == "EmpZone")[0]
	for j: Array in _hub_jammers(hub):
		var gap: float = (zone[0] as Vector2).distance_to(j[0]) - float(zone[1]) - float(j[1])
		assert_gte(gap, ZONE_JAMMER_GAP, "the zone is %.1f px from the %s's field (needs >= %.0f)" % [gap, j[2], ZONE_JAMMER_GAP])
	hub.free()


## The Hacker stays out of both jammer fields while it holds range: its idle ring, its held range and the field radius do not overlap.
func test_the_hacker_anchor_clears_both_jammers() -> void:
	var hub := HUB_SCENE.instantiate()
	var anchor := _hacker_anchor(hub)
	for j: Array in _hub_jammers(hub):
		var need := HACKER_CONFIG.idle_radius + HACKER_CONFIG.preferred_range + float(j[1])
		var dist := anchor.distance_to(j[0])
		assert_gte(dist, need, "the Hacker's anchor is %.1f px from the %s (needs >= %.1f)" % [dist, j[2], need])
	hub.free()


## The sector jammer's field covers the site's turrets (R9.7): at least two of its defence turrets stand inside it.
func test_the_sector_jammer_field_covers_at_least_two_site_turrets() -> void:
	var hub := HUB_SCENE.instantiate()
	var jammer := hub.get_node("EnemyContainer/SectorJammer") as Node2D
	var radius := (jammer.get_node("Field") as HazardField).radius
	var site := hub.get_node("EnemyContainer/HubDefenseSite") as Node2D
	var covered := 0
	var turrets := 0
	for slot: Node in site.get_children():
		if slot is Marker2D and "member_scene" in slot and (slot.member_scene as PackedScene).resource_path == TURRET_SCENE_PATH:
			turrets += 1
			if (site.position + (slot as Node2D).position).distance_to(jammer.position) <= radius:
				covered += 1
	assert_gte(turrets, 2, "sanity: the walk found the site's turret slots")
	assert_gte(covered, 2, "the sector jammer's r %.0f field covers %d of %d site turrets" % [radius, covered, turrets])
	hub.free()


# ── Phase 10 (plan §2.14, t10): a Heavy Gunship and a Carrier patrol the hub ────────────────────────────────────────────────
#
# Draw 19 is the Heavy Gunship on the 2600 ring at 157.5 deg, draw 20 the Carrier on a 3400 ring at -112.5 deg. Both are `_patrol_groups()` entries (the
# carrier's footprint includes its 900 px leash), so the spawn / trigger / pickup rows, the TacticalSpace, minefield, A / B and C sweeps above cover them.
# Pre-approved levers if a sweep fails: the gunship to -67.5 deg on the 2600 ring (22.5 is unusable), the carrier's ring radius within 3200-3800.


func _heavy_anchor(hub: Node) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(float(hub.heavy_gunship_anchor_bearing_deg))) * float(hub.heavy_gunship_ring_radius)


func _carrier_anchor(hub: Node) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(float(hub.carrier_anchor_bearing_deg))) * float(hub.carrier_ring_radius)


func _heavy_gunships(container: Node2D) -> Array[HeavyGunship]:
	var out: Array[HeavyGunship] = []
	for c: Node in container.get_children():
		if c is HeavyGunship:
			out.append(c)
	return out


func _carriers(container: Node2D) -> Array[Carrier]:
	var out: Array[Carrier] = []
	for c: Node in container.get_children():
		if c is Carrier:
			out.append(c)
	return out


func test_the_heavy_gunship_and_the_carrier_take_draws_19_and_20_on_their_rings() -> void:
	var hub := HUB_SCENE.instantiate()
	assert_eq(float(hub.heavy_gunship_ring_radius), 2600.0)
	assert_eq(float(hub.heavy_gunship_anchor_bearing_deg), 157.5)
	assert_eq(float(hub.carrier_ring_radius), 3400.0)
	assert_eq(float(hub.carrier_anchor_bearing_deg), -112.5)
	var heavy := _heavy_anchor(hub)
	assert_almost_eq(heavy.x, -2402.0, 1.0, "the plan's gunship anchor x")
	assert_almost_eq(heavy.y, 995.0, 1.0, "the plan's gunship anchor y")
	var carrier := _carrier_anchor(hub)
	assert_almost_eq(carrier.x, -1301.0, 1.0, "the plan's carrier anchor x")
	assert_almost_eq(carrier.y, -3141.0, 1.0, "the plan's carrier anchor y")
	hub.free()
	var built := _spawn_hub(PATROL_SEED)
	var heavies := _heavy_gunships(built.container)
	var carriers := _carriers(built.container)
	assert_eq(heavies.size(), 1, "one Heavy Gunship")
	assert_eq(carriers.size(), 1, "one Carrier")
	if heavies.size() != 1 or carriers.size() != 1:
		return
	var expected := _expected_seeds()
	var heavy_brain := heavies[0].get_node("Brain") as HeavyGunshipBrain
	var carrier_brain := carriers[0].get_node("Brain") as CarrierBrain
	assert_eq(heavy_brain.patrol_anchor, _heavy_anchor(built.hub), "the gunship carries its patrol anchor")
	assert_eq(heavies[0].global_position, _heavy_anchor(built.hub), "and spawns on it")
	assert_eq(heavy_brain.rng_seed, expected[19], "it takes draw 19")
	assert_false(heavy_brain.start_engaged, "it idles on patrol")
	assert_eq(carrier_brain.patrol_anchor, _carrier_anchor(built.hub), "the carrier carries its patrol anchor")
	assert_eq(carriers[0].global_position, _carrier_anchor(built.hub), "and spawns on it")
	assert_eq(carrier_brain.rng_seed, expected[20], "it takes draw 20")
	assert_false(carrier_brain.start_engaged, "it idles on patrol")


func test_heavy_gunship_anchor_clears_every_planet_pickup_and_the_player_spawn() -> void:
	var hub := HUB_SCENE.instantiate()
	var points := _interactable_points(hub)
	_assert_group_clears(_heavy_anchor(hub), HEAVY_CONFIG.idle_radius, HEAVY_CONFIG.perceive_radius, points, "Heavy Gunship")
	hub.free()


func test_carrier_anchor_clears_every_planet_pickup_and_the_player_spawn_with_its_leash() -> void:
	var hub := HUB_SCENE.instantiate()
	var points := _interactable_points(hub)
	var footprint := CARRIER_CONFIG.idle_radius + CARRIER_CONFIG.leash_radius
	assert_gt(footprint, 1000.0, "sanity: the leash is part of the footprint")
	_assert_group_clears(_carrier_anchor(hub), footprint, CARRIER_CONFIG.perceive_radius, points, "Carrier")
	print("Carrier ring margin: %.1f px" % _nearest_margin(_carrier_anchor(hub), footprint, CARRIER_CONFIG.perceive_radius, points))
	hub.free()


func test_the_heavy_gunship_and_the_carrier_are_well_apart_from_every_other_patrol_anchor() -> void:
	var hub := HUB_SCENE.instantiate()
	var groups := _patrol_groups(hub)
	for mine: String in ["Heavy Gunship", "Carrier"]:
		var anchor: Vector2 = groups[mine][0]
		for label: String in groups:
			if label == mine:
				continue
			assert_gt((groups[label][0] as Vector2).distance_to(anchor), 1000.0, "%s's anchor is clear of %s's" % [mine, label])
	hub.free()


## Hand-ticks the hub's carrier with the player at `anchor + player_offset` until its first launch or `seconds`. The log holds every launch and the time of the first.
func _hub_carrier_run(player_offset: Vector2, seconds: float) -> Dictionary:
	var built := _spawn_hub(PATROL_SEED)
	var carrier := _carriers(built.container)[0]
	built.h.player.global_position = _carrier_anchor(built.hub) + player_offset
	var log := {"launches": [], "first_at": -1.0, "built": built, "carrier": carrier}
	var clock := [0.0]
	carrier.hangars().launched.connect(func(id: StringName, out: Array) -> void:
		log.launches.append([id, out.size()])
		if log.first_at < 0.0:
			log.first_at = clock[0])
	for i: int in int(round(seconds / DT)):
		clock[0] = float(i + 1) * DT
		_tick(carrier)
		if log.first_at >= 0.0:
			break
	return log


func test_an_unengaged_hub_carrier_launches_nothing_in_30_seconds() -> void:
	var run := _hub_carrier_run(Vector2(3000.0, 0.0), 30.0)
	assert_eq(run.launches.size(), 0, "nothing launched with the player 3000 px away")
	var carrier: Carrier = run.carrier
	assert_eq((carrier.get_node("Brain") as CarrierBrain).phase, CarrierBrain.Phase.CRUISE, "still idling")
	assert_eq(_live_children(run.built.container).size(), 23, "no escort joined the container")


## The control: the player inside the 1100 px perceive radius. It notices, then launches within `notice_time` + `door_open_seconds` + one `launch_period`.
func test_a_hub_carrier_with_the_player_inside_its_perceive_radius_launches_escorts_into_its_encounter() -> void:
	var run := _hub_carrier_run(Vector2(CARRIER_CONFIG.perceive_radius * 0.7, 0.0), 30.0)
	var limit := CARRIER_CONFIG.notice_time + CARRIER_CONFIG.door_open_seconds + CARRIER_CONFIG.launch_period
	assert_gte(run.first_at, 0.0, "a launch happened")
	assert_lte(run.first_at, limit + 0.1, "within notice_time + door_open_seconds + one launch_period (%.1f s)" % limit)
	var container: Node2D = run.built.container
	var carrier: Carrier = run.carrier
	assert_eq(carrier.get_parent(), container)
	var box := EscortContainer.of(carrier)
	assert_not_null(box, "the escorts have their own container")
	assert_eq(box.get_parent(), container, "inside the EnemyContainer")
	var escorts := carrier.hangars().launcher().escorts()
	assert_eq(escorts.size(), CARRIER_CONFIG.launch_count, "one launch of escorts")
	var director := run.built.hub.find_children("*", "EncounterDirector", true, false)[0] as EncounterDirector
	for e: Node2D in escorts:
		assert_true(e.is_in_group(carrier.owner_group()), "in the carrier's owner group")
		assert_eq(director.encounter_of(e), director.encounter_of(carrier), "a member of the carrier's encounter")
		assert_eq(e.get_node("Brain").get("idle_host"), carrier, "that docks on it")


# ── Phase 11 (plan §2.13, t13): the Space Fortress patrols the hub in its own combat zone ──────────────────────────────────
#
# Draw 21 is the Space Fortress on a 4200 ring at -45 deg, about (2970, -2970). Its `_patrol_groups()` footprint is its combat zone (`zone_radius`) plus its
# body radius, so every sweep above covers it. Pre-approved levers if a sweep fails: ring 3800-4600, bearing -45 +- 22.5 deg; anything else stops the task.


func _fortress_anchor(hub: Node) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(float(hub.fortress_anchor_bearing_deg))) * float(hub.fortress_ring_radius)


func _fortresses(container: Node2D) -> Array[SpaceFortress]:
	var out: Array[SpaceFortress] = []
	for c: Node in container.get_children():
		if c is SpaceFortress:
			out.append(c)
	return out


func test_the_space_fortress_takes_draw_21_on_its_ring() -> void:
	var hub := HUB_SCENE.instantiate()
	assert_eq(float(hub.fortress_ring_radius), 4200.0)
	assert_eq(float(hub.fortress_anchor_bearing_deg), -45.0)
	var anchor := _fortress_anchor(hub)
	assert_almost_eq(anchor.x, 2970.0, 1.0, "the plan's fortress anchor x")
	assert_almost_eq(anchor.y, -2970.0, 1.0, "the plan's fortress anchor y")
	hub.free()
	var built := _spawn_hub(PATROL_SEED)
	var fortresses := _fortresses(built.container)
	assert_eq(fortresses.size(), 1, "one Space Fortress")
	if fortresses.size() != 1:
		return
	var brain := fortresses[0].get_node("Brain") as FortressBrain
	assert_eq(brain.patrol_anchor, _fortress_anchor(built.hub), "the fortress carries its patrol anchor (its combat zone's centre)")
	assert_eq(fortresses[0].global_position, _fortress_anchor(built.hub), "and spawns on it")
	assert_eq(brain.rng_seed, _expected_seeds()[21], "it takes draw 21")
	assert_false(brain.start_engaged, "it idles on AnchorIdle")
	assert_false(brain.is_engaged(), "nothing fires and no bay runs at frame 0")


func test_space_fortress_zone_clears_every_planet_pickup_and_the_player_spawn() -> void:
	var hub := HUB_SCENE.instantiate()
	var points := _interactable_points(hub)
	var footprint := FORTRESS_CONFIG.zone_radius + FORTRESS_BODY_RADIUS
	_assert_group_clears(_fortress_anchor(hub), footprint, FORTRESS_CONFIG.perceive_radius, points, "Space Fortress")
	print("Space Fortress ring margin: %.1f px" % _nearest_margin(_fortress_anchor(hub), footprint, FORTRESS_CONFIG.perceive_radius, points))
	hub.free()


func test_the_space_fortress_is_well_apart_from_every_other_patrol_anchor() -> void:
	var hub := HUB_SCENE.instantiate()
	var groups := _patrol_groups(hub)
	var anchor: Vector2 = groups["Space Fortress"][0]
	for label: String in groups:
		if label == "Space Fortress":
			continue
		assert_gt((groups[label][0] as Vector2).distance_to(anchor), 1000.0, "the fortress's anchor is clear of %s's" % label)
	hub.free()


# ── Phase 12 (plan §2.14, t14): the Dreadnought hunts its own zone at the far south-west ───────────────────────────────────
#
# Draw 22 is the Dreadnought on a 4800 ring at 135 deg, about (-3394, 3394). Its `_patrol_groups()` footprint is its leash (`hunt_leash_radius`) plus
# `perceive_radius` (a hunter's reach), so every sweep above covers it. Pre-approved levers if a sweep fails, in order, each keeping both rows green: ring
# 4800-5200, `hunt_leash_radius` 1400 -> 1100, then a bearing of 135 +- 10 deg only together with a ring of at least 5200; anything else stops the task.
# A chase can still drag it into a neighbour's fight once engaged (it follows the player up to `lose_radius` / its leash): intended, Ph13 / Ph14 own encounters.


func _dreadnought_anchor(hub: Node) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(float(hub.dreadnought_anchor_bearing_deg))) * float(hub.dreadnought_ring_radius)


func _dreadnoughts(container: Node2D) -> Array[Dreadnought]:
	var out: Array[Dreadnought] = []
	for c: Node in container.get_children():
		if c is Dreadnought:
			out.append(c)
	return out


func test_the_dreadnought_takes_draw_22_on_its_ring() -> void:
	var hub := HUB_SCENE.instantiate()
	assert_eq(float(hub.dreadnought_ring_radius), 4800.0)
	assert_eq(float(hub.dreadnought_anchor_bearing_deg), 135.0)
	var anchor := _dreadnought_anchor(hub)
	assert_almost_eq(anchor.x, -3394.0, 1.0, "the plan's Dreadnought anchor x")
	assert_almost_eq(anchor.y, 3394.0, 1.0, "the plan's Dreadnought anchor y")
	hub.free()
	var built := _spawn_hub(PATROL_SEED)
	var ships := _dreadnoughts(built.container)
	assert_eq(ships.size(), 1, "one Dreadnought")
	if ships.size() != 1:
		return
	var brain := ships[0].get_node("Brain") as DreadnoughtBrain
	assert_eq(brain.patrol_anchor, _dreadnought_anchor(built.hub), "it carries its patrol anchor")
	assert_eq(ships[0].global_position, _dreadnought_anchor(built.hub), "and spawns on it")
	assert_eq(brain.rng_seed, _expected_seeds()[22], "it takes draw 22")
	assert_false(brain.start_engaged, "it idles on AnchorIdle")
	assert_false(brain.is_engaged(), "nothing fires and no bay runs at frame 0")


func test_dreadnought_hunting_zone_clears_every_planet_pickup_and_the_player_spawn() -> void:
	var hub := HUB_SCENE.instantiate()
	var points := _interactable_points(hub)
	_assert_group_clears(_dreadnought_anchor(hub), DREADNOUGHT_CONFIG.hunt_leash_radius, DREADNOUGHT_CONFIG.perceive_radius, points, "Dreadnought")
	print("Dreadnought ring margin: %.1f px" % _nearest_margin(_dreadnought_anchor(hub), DREADNOUGHT_CONFIG.hunt_leash_radius, DREADNOUGHT_CONFIG.perceive_radius, points))
	hub.free()


## Every other patrol anchor lies outside the Dreadnought's reach (leash + perceive, read from its config), so a player fighting at a neighbour's anchor
## cannot be noticed by it. The Heavy Gunship and the Laser Tender are the closest, about 2596 px away against a reach of 2500.
func test_every_other_patrol_anchor_lies_outside_the_dreadnoughts_reach() -> void:
	var hub := HUB_SCENE.instantiate()
	var groups := _patrol_groups(hub)
	var anchor: Vector2 = groups["Dreadnought"][0]
	var reach := DREADNOUGHT_CONFIG.hunt_leash_radius + DREADNOUGHT_CONFIG.perceive_radius
	for label: String in groups:
		if label == "Dreadnought":
			continue
		assert_gt((groups[label][0] as Vector2).distance_to(anchor), reach, "%s's anchor is outside the Dreadnought's %.0f px reach" % [label, reach])
	hub.free()


# ── Phase 19 (plan §2.16, t16): the Heavy Gunship's ground ────────────────────────────────────────────────────────────
#
# `HeavyGround`, beside `TacticalSpace`, is a second gravity well and one permanent derelict near the Heavy Gunship's anchor, so the hazard and cover
# behaviour of the heavy ships can be met in play. Scene nodes, no rng draw. The sweep applies the `TacticalSpace` rules with one named exception:
# the Heavy Gunship clears it by its idle ring + 100 px only (no `perceive_radius`), because this is its ground.

const GROUND_OWNER := "Heavy Gunship"


## `[position, radius, name]` for every element of `HeavyGround`.
func _ground_elements(hub: Node) -> Array:
	var ground := hub.get_node_or_null("HeavyGround") as Node2D
	var out: Array = []
	if ground == null:
		return out
	for child: Node in ground.get_children():
		out.append([ground.position + (child as Node2D).position, _element_radius(child), String(child.name)])
	return out


func _ground_clearance_violations(hub: Node, elements: Array) -> Array[String]:
	var out: Array[String] = []
	var groups := _patrol_groups(hub)
	for e: Array in elements:
		for label: String in groups:
			var g: Array = groups[label]
			var perceive := 0.0 if label == GROUND_OWNER else float(g[2])
			var clearance: float = (g[0] as Vector2).distance_to(e[0]) - float(e[1]) - float(g[1]) - perceive
			if clearance <= 100.0:
				out.append("%s anchor does not clear %s by > 100 px past its reach (%.1f)" % [label, e[2], clearance])
	var points := _interactable_points(hub)
	for e: Array in elements:
		for p: Vector2 in points:
			var clearance: float = p.distance_to(e[0]) - float(e[1])
			if clearance <= 300.0:
				out.append("%s is only %.1f px from %s (needs > 300)" % [e[2], clearance, p])
	return out


func test_the_heavy_ground_is_a_well_and_a_derelict_that_clear_every_other_patrol_and_interactable() -> void:
	var hub := HUB_SCENE.instantiate()
	var ground := hub.get_node_or_null("HeavyGround") as Node2D
	assert_not_null(ground, "the hub has a HeavyGround node")
	if ground == null:
		hub.free()
		return
	var wells: Array[HazardField] = []
	var derelicts: Array[Wreck] = []
	for child: Node in ground.get_children():
		if child is HazardField and (child as HazardField).kind == &"gravity_well":
			wells.append(child)
		elif child is Wreck:
			derelicts.append(child)
	assert_eq([ground.get_child_count(), wells.size(), derelicts.size()], [2, 1, 1], "one gravity well and one derelict, nothing else")
	for d: Wreck in derelicts:
		assert_eq(d.lifetime, 0.0, "the derelict is permanent")
		assert_eq(d.drift_velocity, Vector2.ZERO, "the derelict does not drift")
		assert_gte(_element_radius(d), HEAVY_CONFIG.cover_min_radius, "big enough for the Heavy Gunship to hide behind")
	var elements := _ground_elements(hub)
	for e: Array in elements:
		assert_gt(float(e[1]), 0.0, "%s has a footprint the sweep reads" % e[2])
		assert_lt(_heavy_anchor(hub).distance_to(e[0]), HEAVY_CONFIG.perceive_radius, "%s is on the Heavy Gunship's ground" % e[2])
	var violations := _ground_clearance_violations(hub, elements)
	assert_true(violations.is_empty(), "\n".join(violations))
	hub.free()


## Boundary: the sweep can reject, another patrol and the gunship's own narrower rule both.
func test_the_heavy_ground_sweep_can_reject() -> void:
	var hub := HUB_SCENE.instantiate()
	var on_pair := _ground_clearance_violations(hub, [[_twin_anchor(hub), 420.0, "PlantedWell"]])
	assert_true(on_pair.any(func(v: String) -> bool: return v.begins_with("Twin Pair")), "a well moved onto the twin pair is caught")
	var on_owner := _ground_clearance_violations(hub,
			[[_heavy_anchor(hub) + Vector2(0.0, 420.0 + HEAVY_CONFIG.idle_radius), 420.0, "PlantedWell"]])
	assert_true(on_owner.any(func(v: String) -> bool: return v.begins_with(GROUND_OWNER)),
			"the exception drops perceive_radius only: a field on the Heavy Gunship's idle ring is still caught")
	hub.free()


## The closest the idle hub gunship's centre comes to `HeavyGround`'s well over [param seconds], with the whole ground copied into the harness
## and the well moved to [param well_at] (`Vector2.INF` = where the scene puts it). `flown` is the path length.
func _idle_gunship_near_the_well(seconds: float, well_at: Vector2 = Vector2.INF) -> Dictionary:
	var built := _spawn_hub(PATROL_SEED)
	var donor := HUB_SCENE.instantiate()
	var ground := donor.get_node("HeavyGround").duplicate() as Node2D
	donor.free()
	var well: HazardField = null
	for child: Node in ground.get_children():
		if child is HazardField:
			well = child
	if well_at != Vector2.INF:
		well.position = well_at - ground.position
	built.h.root.add_child(ground)
	var gunship := _heavy_gunships(built.container)[0]
	var out := {"closest": INF, "flown": 0.0, "radius": well.radius, "built": built, "gunship": gunship}
	var step := 1.0 / 30.0
	for i: int in int(round(seconds / step)):
		var before := gunship.global_position
		_tick(gunship, step)
		out.flown += before.distance_to(gunship.global_position)
		out.closest = minf(out.closest, gunship.global_position.distance_to(well.global_position))
	return out


func test_the_idle_heavy_gunship_circles_for_60_seconds_without_entering_the_field() -> void:
	var run := _idle_gunship_near_the_well(60.0)
	assert_eq((run.gunship.get_node("Brain") as HeavyGunshipBrain).phase, HeavyGunshipBrain.Phase.IDLE, "still patrolling")
	assert_gt(run.flown, TAU * HEAVY_CONFIG.idle_radius, "it flew more than one lap")
	assert_gt(run.closest, run.radius, "and never entered the well's field (closest %.0f px)" % run.closest)


## Control for the row above: with the well on the gunship's anchor the same measure reports it inside.
func test_the_idle_gunship_measure_reports_a_well_on_its_anchor_as_entered() -> void:
	var hub := HUB_SCENE.instantiate()
	var anchor := _heavy_anchor(hub)
	hub.free()
	var run := _idle_gunship_near_the_well(1.0, anchor)
	assert_lt(run.closest, run.radius, "inside the field")


## `HeavyGround` draws nothing: the director's seeds and composition are what they were with it in the world.
func test_with_the_heavy_ground_present_the_patrol_seeds_and_composition_are_unchanged() -> void:
	var run := _idle_gunship_near_the_well(1.0)
	var container: Node2D = run.built.container
	assert_gt(Hazards.count(), 0, "sanity: the ground is registered")
	assert_eq(_brain_seeds(container), _expected_seeds(), "the ground draws nothing from the patrol rng")
	assert_eq(_live_children(container).size(), 23, "nothing but the sixteen patrol groups spawned")
