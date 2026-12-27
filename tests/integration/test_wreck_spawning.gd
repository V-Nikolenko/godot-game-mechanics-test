## INTENT tests for wrecks left by destroyed ships (plan §2.9, docs/plans/cmug23om70001m52wqfwclf3l/3-plan.md):
## a mover-driven enemy that dies sometimes leaves a `Wreck` in the level's `HazardContainer` — never in the enemy
## container (which holds an `ENEMIES_CLEARED` section open), never in group `enemies`, drawing its roll from the
## brain's seeded rng and only when there is a container to put the wreck in. The alive cap (Assault 4, Open Space 8)
## retires the oldest wreck, also when several ships die in one frame.
##
## Dual-mode rows run in both harnesses (`use_parameters`). The kill is `health.decrease(...)` outside a physics flush,
## with the enemy's own tick switched off; ONE row (`test_a_real_bullet_kill_leaves_exactly_one_wreck`) runs real physics
## on a scaled clock, because a real kill happens inside the bullet's `area_entered` flush, where adding a body
## synchronously is an engine error (GUT fails the test on one). The level-1 exit guard lives in
## `test_level1_fighter_exit.gd`.
##
## The last section is the four capital ships (Phase 19 plan §2.11): a Heavy Gunship, Carrier, Space Fortress or Dreadnought leaves
## its own broken hull once, the two bosses only when their death sequence ends.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const SWARM_SCENE: PackedScene = preload("res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn")
const BULLET_SCENE: PackedScene = preload("res://assault/scenes/projectiles/bullets/bullet.tscn")

const _MODES := ["open_space", "assault"]
const _CAP := {"open_space": 8, "assault": 4}
const _SPEEDUP: int = 16  # tests/README.md -> Gate time rule 1: the two rows that wait physics frames

## [config path, wreck_chance, wreck_size] — plan §2.9; the four capital ships from Phase 19 plan §2.11.
const _CONFIGS := [
	["res://assault/scenes/enemies/swarm_drone/swarm_drone_config.tres", 0.0, 0],
	["res://assault/scenes/enemies/razor_drone/razor_drone_config.tres", 0.0, 0],
	["res://assault/scenes/enemies/fighter/fighter_config.tres", 0.2, 0],
	["res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor_config.tres", 0.2, 0],
	["res://assault/scenes/enemies/sniper/sniper_config.tres", 0.3, 0],
	["res://assault/scenes/enemies/support_ship/support_ship_config.tres", 0.3, 0],
	["res://assault/scenes/enemies/missile_corvette/missile_corvette_config.tres", 0.5, 1],
	["res://assault/scenes/enemies/ram_corvette/ram_corvette_config.tres", 0.5, 1],
	["res://assault/scenes/enemies/bomber/bomber_config.tres", 0.6, 2],
	["res://assault/scenes/enemies/heavy_gunship/heavy_gunship_config.tres", 0.5, 0],
	["res://assault/scenes/enemies/carrier/carrier_config.tres", 0.75, 0],
	["res://assault/scenes/enemies/space_fortress/space_fortress_config.tres", 1.0, 0],
	["res://assault/scenes/enemies/dreadnought/dreadnought_config.tres", 1.0, 0],
]
## Config file name -> the capital ship's broken hull it leaves (`WreckScenes.capital_pieces()`); every other ship leaves one plain wreck.
const _CAPITAL_KINDS := {
	"heavy_gunship_config": &"heavy_gunship", "carrier_config": &"carrier",
	"space_fortress_config": &"space_fortress", "dreadnought_config": &"dreadnought",
}

var _clock_scaled: bool = false
var _saved_time_scale: float = 1.0
var _saved_ticks: int = 60
var _saved_max_steps: int = 8

var _h
var _hazards: Node2D
var _enemies: Node2D


func after_each() -> void:
	_restore_clock()


## [param cap_steps] leaves `max_physics_steps_per_frame` at its default, so an idle frame stays as short in game time as at 1x.
func _scale_clock(cap_steps: bool = false) -> void:
	if _clock_scaled:
		return
	_saved_time_scale = Engine.time_scale
	_saved_ticks = Engine.physics_ticks_per_second
	_saved_max_steps = Engine.max_physics_steps_per_frame
	_clock_scaled = true
	Engine.physics_ticks_per_second = _saved_ticks * _SPEEDUP
	Engine.max_physics_steps_per_frame = _saved_max_steps if cap_steps else _saved_max_steps * _SPEEDUP
	Engine.time_scale = _saved_time_scale * _SPEEDUP


func _restore_clock() -> void:
	if not _clock_scaled:
		return
	_clock_scaled = false
	Engine.time_scale = _saved_time_scale
	Engine.physics_ticks_per_second = _saved_ticks
	Engine.max_physics_steps_per_frame = _saved_max_steps


## A harness plus a `HazardContainer` (group `hazard_container`) and a separate enemy container.
func _build(mode: String, with_hazard_container: bool = true) -> void:
	_h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(_h.root)
	_enemies = Node2D.new()
	_enemies.name = "EnemyContainer"
	_h.root.add_child(_enemies)
	_hazards = null
	if with_hazard_container:
		_hazards = Node2D.new()
		_hazards.name = "HazardContainer"
		_hazards.add_to_group(Hazards.CONTAINER_GROUP)
		_h.root.add_child(_hazards)


func _drone(at: Vector2, chance: float, seed_value: int = 11, size: int = 0) -> SwarmDrone:
	var d := SWARM_SCENE.instantiate() as SwarmDrone
	d.config.wreck_chance = chance
	d.config.wreck_size = size
	(d.get_node("Brain") as EnemyBrain).rng_seed = seed_value
	d.global_position = at
	_enemies.add_child(d)
	d.set_physics_process(false)
	return d


func _kill(d: BaseEnemy) -> void:
	d.health.decrease(d.health.current_health)


## Lets the deferred `spawn_into` attaches run.
func _flush() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


signal _deferred_flushed


## `_flush()` without the two idle frames (headless Godot sleeps ~6.9 ms in each, tests/README.md -> Gate time): this emit is
## queued behind the deferred attaches, so it resumes the row in the same flush, with them done. Nothing is `queue_free()`d by
## then and no time passes: only for a loop of kills whose assertions read neither.
func _settle() -> void:
	_deferred_flushed.emit.call_deferred()
	await _deferred_flushed


func _wrecks() -> Array[Wreck]:
	var out: Array[Wreck] = []
	if _hazards == null:
		return out
	for c in _hazards.get_children():
		if c is Wreck:
			out.append(c)
	return out


func _alive_wrecks() -> Array[Wreck]:
	var out: Array[Wreck] = []
	for w in _wrecks():
		if not w.is_retiring():
			out.append(w)
	return out


func test_the_shipped_configs_carry_the_plan_chances_and_sizes() -> void:
	for row in _CONFIGS:
		var cfg := load(row[0]) as ShipConfig
		assert_not_null(cfg, row[0])
		assert_almost_eq(cfg.wreck_chance, float(row[1]), 0.0001, "%s wreck_chance" % row[0])
		assert_eq(cfg.wreck_size, int(row[2]), "%s wreck_size" % row[0])
		assert_eq(cfg.capital_wreck, _CAPITAL_KINDS.get((row[0] as String).get_file().get_basename(), &""), "%s capital_wreck" % row[0])


func test_the_defaults_leave_no_wreck() -> void:
	var cfg := ShipConfig.new()
	assert_eq(cfg.wreck_chance, 0.0)
	assert_eq(cfg.wreck_size, 0)
	assert_eq(cfg.capital_wreck, &"")


func _kill_run(mode: String, kills: int, chance: float, seed_value: int) -> Array:
	_build(mode)
	var spawned: Array = []
	_hazards.child_entered_tree.connect(func(n: Node) -> void:
		if n is Wreck:
			spawned.append(n.global_position))
	for i in kills:
		var at := Vector2(100.0 + 40.0 * i, 200.0)
		var d := _drone(at, chance, seed_value + i)
		_kill(d)
		await _settle()
	_h.root.queue_free()
	await get_tree().process_frame
	return spawned


func test_the_same_seed_leaves_the_same_wrecks_over_20_kills(mode: String = use_parameters(_MODES)) -> void:
	var first: Array = await _kill_run(mode, 20, 0.5, 40)
	var second: Array = await _kill_run(mode, 20, 0.5, 40)
	assert_gt(first.size(), 0, "sanity: some of 20 kills at 50 %% leave a wreck")
	assert_lt(first.size(), 20, "sanity: and not every one does")
	assert_eq(first, second, "%s: same seeds, same wrecks at the same places" % mode)
	var other: Array = await _kill_run(mode, 20, 0.5, 9000)
	assert_ne(first, other, "%s: different seeds roll differently" % mode)


func test_chance_zero_leaves_none(mode: String = use_parameters(_MODES)) -> void:
	_build(mode)
	for i in 10:
		_kill(_drone(Vector2(100.0 + 40.0 * i, 200.0), 0.0, 5 + i))
	await _flush()
	assert_eq(_wrecks().size(), 0, "%s: chance 0 never leaves a wreck" % mode)


func test_no_container_leaves_no_wreck_and_draws_no_rng(mode: String = use_parameters(_MODES)) -> void:
	_build(mode, false)
	var dying := _drone(Vector2(300.0, 200.0), 1.0, 77)
	var control := _drone(Vector2(500.0, 200.0), 1.0, 77)
	var dying_rng: RandomNumberGenerator = (dying.get_node("Brain") as EnemyBrain).rng
	_kill(dying)
	await _flush()
	var wrecks := get_tree().get_nodes_in_group(&"wrecks")
	assert_eq(wrecks.size(), 0, "%s: no container, no wreck anywhere" % mode)
	var control_brain := control.get_node("Brain") as EnemyBrain
	assert_eq(dying_rng.randf(), control_brain.rng.randf(),
		"%s: the brain's next randf() equals the control's: the roll was never drawn" % mode)


func test_a_roll_draws_exactly_one_value_when_a_container_exists(mode: String = use_parameters(_MODES)) -> void:
	_build(mode)
	var dying := _drone(Vector2(300.0, 200.0), 0.5, 77)
	var control := _drone(Vector2(500.0, 200.0), 0.5, 77)
	var dying_rng: RandomNumberGenerator = (dying.get_node("Brain") as EnemyBrain).rng
	_kill(dying)
	await _flush()
	var control_brain := control.get_node("Brain") as EnemyBrain
	control_brain.rng.randf()
	assert_eq(dying_rng.randf(), control_brain.rng.randf(),
		"%s: one draw per death" % mode)


func test_the_wreck_is_the_hazard_containers_child_never_the_enemies(mode: String = use_parameters(_MODES)) -> void:
	_build(mode)
	var d := _drone(Vector2(300.0, 220.0), 1.0, 3, 1)
	d.velocity = Vector2(80.0, 40.0)
	d.rotation = 0.7
	_kill(d)
	await _flush()
	var wrecks := _wrecks()
	assert_eq(wrecks.size(), 1, "%s: chance 1 leaves one wreck" % mode)
	if wrecks.is_empty():
		return
	var w := wrecks[0]
	assert_eq(w.get_parent(), _hazards, "a child of the hazard container")
	assert_false(w.is_in_group(&"enemies"), "never in group enemies")
	assert_true(w.is_in_group(&"wrecks"))
	for c in _enemies.get_children():
		assert_false(c is Wreck, "never a child of the enemy container")
	assert_lt(w.global_position.distance_to(Vector2(300.0, 220.0)), 3.0, "left where the ship died")
	assert_almost_eq(w.rotation, 0.7, 0.0001, "with its rotation")
	assert_eq(w.drift_velocity, Vector2(20.0, 10.0), "inheriting 25 %% of the ship's velocity")
	assert_eq(w.scene_file_path, "res://assault/scenes/hazards/wreck/wreck_medium.tscn", "of the configured size")


func test_the_cap_retires_the_oldest(mode: String = use_parameters(_MODES)) -> void:
	_build(mode)
	var cap: int = _CAP[mode]
	for i in cap + 2:
		_kill(_drone(Vector2(100.0 + 60.0 * i, 200.0), 1.0, 1 + i))
		await _settle()
	var alive := _alive_wrecks()
	assert_eq(alive.size(), cap, "%s: at most %d alive wrecks" % [mode, cap])
	var retiring := _wrecks().filter(func(w: Wreck) -> bool: return w.is_retiring())
	assert_eq(retiring.size(), 2, "the two oldest are fading, not deleted on screen")
	for w in retiring:
		assert_lt(w.global_position.x, 100.0 + 60.0 * 2, "and they are the first two spawned")


func test_the_cap_holds_when_several_die_in_the_same_frame(mode: String = use_parameters(_MODES)) -> void:
	_build(mode)
	var cap: int = _CAP[mode]
	for i in cap + 3:
		_kill(_drone(Vector2(100.0 + 60.0 * i, 200.0), 1.0, 1 + i))
	await _flush()
	assert_eq(_wrecks().size(), cap + 3, "sanity: every death left one")
	assert_eq(_alive_wrecks().size(), cap, "%s: the cap holds with %d deaths in one frame" % [mode, cap + 3])
	for w in _wrecks():
		if w.is_retiring():
			assert_lt(w.global_position.x, 100.0 + 60.0 * 3, "the retired ones are the oldest")
	# Two deaths in one frame on top of a nearly full container.
	var n := _wrecks().size()
	_kill(_drone(Vector2(900.0, 300.0), 1.0, 500))
	_kill(_drone(Vector2(960.0, 300.0), 1.0, 501))
	await _flush()
	assert_eq(_wrecks().size(), n + 2)
	assert_eq(_alive_wrecks().size(), cap, "%s: still at the cap after two more in one frame" % mode)


func test_a_retired_wreck_fades_and_frees(mode: String = use_parameters(_MODES)) -> void:
	_scale_clock(true)  # `_flush()`'s two idle frames must stay inside the 0.5 s fade
	_build(mode)
	var cap: int = _CAP[mode]
	for i in cap + 1:
		_kill(_drone(Vector2(100.0 + 60.0 * i, 200.0), 1.0, 1 + i))
	await _flush()
	var before := _wrecks().size()
	assert_eq(before, cap + 1)
	for i in 40:
		await get_tree().physics_frame
	assert_eq(_wrecks().size(), cap, "%s: the retired wreck is gone after its fade" % mode)


func test_an_enemies_cleared_container_empties_while_wrecks_remain(mode: String = use_parameters(_MODES)) -> void:
	_build(mode)
	var drones: Array[SwarmDrone] = []
	for i in 3:
		drones.append(_drone(Vector2(200.0 + 80.0 * i, 200.0), 1.0, 20 + i))
	for d in drones:
		_kill(d)
	await _flush()
	for c in _enemies.get_children():
		assert_false(c is BaseEnemy or c is Wreck, "%s: no ship or wreck is left in the enemy container" % mode)
	assert_eq(_alive_wrecks().size(), 3, "while the wrecks are still there")


func test_a_real_bullet_kill_leaves_exactly_one_wreck() -> void:
	_scale_clock()
	_build("open_space")
	var d := _drone(Vector2(640.0, 360.0), 1.0, 31)
	d.health.max_health = 1
	d.health.current_health = 1
	var b: Node2D = BULLET_SCENE.instantiate()
	_h.root.add_child(b)
	b.global_position = Vector2(640.0, 420.0)
	b.expired.connect(b.queue_free)
	var frames := 0
	while is_instance_valid(d) and frames < 120:
		await get_tree().physics_frame
		frames += 1
	assert_false(is_instance_valid(d) and not d.is_queued_for_deletion(), "sanity: the bullet killed the drone")
	assert_true(d == null or not is_instance_valid(d) or d.was_killed)
	for i in 3:
		await get_tree().physics_frame
	assert_eq(_wrecks().size(), 1, "exactly one wreck appears within 3 physics frames of the kill")
	for c in _enemies.get_children():
		assert_false(c is Wreck, "never in the enemy container")


# --- explosive share (plan §2.10) ---------------------------------------------------------------

## The explosive flag of every wreck [param kills] deaths leave, in order.
func _explosive_run(mode: String, kills: int, explosive_chance: float, seed_value: int) -> Array:
	_build(mode)
	var mix: Array = []
	_hazards.child_entered_tree.connect(func(n: Node) -> void:
		if n is Wreck:
			mix.append((n as Wreck).explosive))
	for i in kills:
		var d := _drone(Vector2(100.0 + 40.0 * i, 200.0), 1.0, seed_value + i)
		d.config.explosive_wreck_chance = explosive_chance
		_kill(d)
		await _settle()
	_h.root.queue_free()
	await get_tree().process_frame
	return mix


func test_the_explosive_share_is_seeded(mode: String = use_parameters(_MODES)) -> void:
	var first: Array = await _explosive_run(mode, 8, 0.5, 300)
	var second: Array = await _explosive_run(mode, 8, 0.5, 300)
	assert_eq(first.size(), 8, "chance 1: every death leaves a wreck")
	assert_true(first.has(true) and first.has(false), "%s: a mix of both at 50 %%" % mode)
	assert_eq(first, second, "%s: same seeds, same mix" % mode)
	assert_ne(first, await _explosive_run(mode, 8, 0.5, 9000), "%s: other seeds, another mix" % mode)


func test_the_extremes_of_the_explosive_share(mode: String = use_parameters(_MODES)) -> void:
	var none: Array = await _explosive_run(mode, 3, 0.0, 5)
	var all: Array = await _explosive_run(mode, 3, 1.0, 5)
	assert_false(none.has(true), "%s: chance 0 leaves only inert wrecks" % mode)
	assert_false(all.has(false), "%s: chance 1 leaves only explosive ones" % mode)


func test_the_explosive_roll_is_a_second_draw_only_after_a_wreck_and_only_when_configured(mode: String = use_parameters(_MODES)) -> void:
	_build(mode)
	var inert := _drone(Vector2(300.0, 200.0), 1.0, 77)
	var explosive := _drone(Vector2(400.0, 200.0), 1.0, 77)
	explosive.config.explosive_wreck_chance = 0.5
	var none := _drone(Vector2(500.0, 200.0), 0.0, 77)
	none.config.explosive_wreck_chance = 0.5
	var control := _drone(Vector2(600.0, 200.0), 1.0, 77)
	var control_rng: RandomNumberGenerator = (control.get_node("Brain") as EnemyBrain).rng
	var rngs: Array[RandomNumberGenerator] = []
	for e in [inert, explosive, none]:
		rngs.append((e.get_node("Brain") as EnemyBrain).rng)
		_kill(e)
	await _flush()
	control_rng.randf()
	assert_eq(rngs[0].randf(), control_rng.randf(), "%s: no explosive chance, one draw" % mode)
	var control2 := _drone(Vector2(700.0, 200.0), 1.0, 77)
	var rng2: RandomNumberGenerator = (control2.get_node("Brain") as EnemyBrain).rng
	rng2.randf()
	rng2.randf()
	assert_eq(rngs[1].randf(), rng2.randf(), "%s: with one, a second draw follows the wreck roll" % mode)
	var rng3: RandomNumberGenerator = (_drone(Vector2(800.0, 200.0), 1.0, 77).get_node("Brain") as EnemyBrain).rng
	assert_eq(rngs[2].randf(), rng3.randf(), "%s: a failed wreck roll never draws the second value" % mode)


func test_scene_for_returns_the_explosive_scene_the_spawner_uses(mode: String = use_parameters(_MODES)) -> void:
	_build(mode)
	var d := _drone(Vector2(300.0, 200.0), 1.0, 1)
	d.config.explosive_wreck_chance = 1.0
	_kill(d)
	await _flush()
	var ws := _wrecks()
	assert_eq(ws.size(), 1)
	assert_true(ws[0].explosive)
	assert_eq(ws[0].scene_file_path, WreckScenes.scene_for(0, true).resource_path)


func test_only_ordnance_carriers_leave_explosive_wrecks() -> void:
	for row in _CONFIGS:
		var cfg := load(row[0]) as ShipConfig
		var carrier: bool = (row[0] as String).contains("bomber") or (row[0] as String).contains("missile_corvette")
		assert_almost_eq(cfg.explosive_wreck_chance, 0.5 if carrier else 0.0, 0.0001, "%s explosive_wreck_chance" % row[0])
	assert_eq(ShipConfig.new().explosive_wreck_chance, 0.0)


# --- a capital ship's pieces (Phase 19 plan §2.10) -----------------------------------------------

const _SMALL_WRECK: PackedScene = preload("res://assault/scenes/hazards/wreck/wreck_small.tscn")
const _PLAYER_WIDTH := 64.0
const _OUTWARD := 8.0

## kind -> piece file name -> offset in the ship's frame (nose = +y).
var _capital := {
	&"heavy_gunship": {"heavy_gunship": Vector2.ZERO},
	&"carrier": {"carrier_bow": Vector2(0, 100), "carrier_stern": Vector2(0, -100)},
	&"dreadnought": {"dreadnought_bow": Vector2(0, 190), "dreadnought_mid": Vector2.ZERO, "dreadnought_stern": Vector2(0, -190)},
	&"space_fortress": {
		"fortress_a": Vector2.from_angle(deg_to_rad(330.0)) * 130.0,
		"fortress_b": Vector2.from_angle(deg_to_rad(90.0)) * 130.0,
		"fortress_c": Vector2.from_angle(deg_to_rad(210.0)) * 130.0,
	},
}


## Spawns [param kind]'s pieces with their own tick switched off from `ready` on, so they stay where they were put.
func _spawn_capital(kind: StringName, at: Vector2, rot: float = 0.0, velocity_: Vector2 = Vector2.ZERO) -> Array[Wreck]:
	var pieces := WreckScenes.spawn_capital(kind, _hazards, at, rot, velocity_)
	for w in pieces:
		w.ready.connect(w.set_physics_process.bind(false))
	return pieces


func _small(at: Vector2) -> Wreck:
	var w := _SMALL_WRECK.instantiate() as Wreck
	w.ready.connect(w.set_physics_process.bind(false))
	w.spawn_into(_hazards, at)
	return w


func _retiring(wrecks: Array[Wreck]) -> int:
	return wrecks.filter(func(w: Wreck) -> bool: return w.is_retiring()).size()


func test_spawn_capital_lays_each_ships_pieces_on_its_turned_hull(mode: String = use_parameters(_MODES)) -> void:
	_build(mode)
	var at := Vector2(640.0, 360.0)
	var rot := 0.7
	var inherited := Vector2(20.0, 10.0)
	var groups: Array[int] = []
	for kind: StringName in _capital:
		var pieces := _spawn_capital(kind, at, rot, inherited)
		assert_eq(pieces.size(), _capital[kind].size(), "%s: piece count" % kind)
		await _flush()
		var names: Array = []
		for w in pieces:
			var piece := w.scene_file_path.get_file().get_basename()
			names.append(piece)
			var offset: Vector2 = _capital[kind].get(piece, Vector2.INF)
			assert_eq(w.get_parent(), _hazards, "%s: in the hazard container" % piece)
			assert_true(w.spawned and w.solid_once_clear, piece)
			assert_almost_eq(w.global_position, at + offset.rotated(rot), Vector2(0.01, 0.01), "%s position" % piece)
			assert_almost_eq(w.rotation, rot, 0.0001, piece)
			assert_almost_eq(w.drift_velocity, inherited + (offset.normalized() * _OUTWARD).rotated(rot), Vector2(0.01, 0.01),
				"%s: the ship's velocity plus 8 px/s outward" % piece)
		names.sort()
		var want: Array = _capital[kind].keys()
		want.sort()
		assert_eq(names, want, "%s: one of each" % kind)
		for i in pieces.size():
			assert_eq(pieces[i].piece_group, pieces[0].piece_group, "%s: one group" % kind)
			for j in range(i + 1, pieces.size()):
				var gap := pieces[i].global_position.distance_to(pieces[j].global_position) - pieces[i].body_radius() - pieces[j].body_radius()
				assert_gte(gap, _PLAYER_WIDTH, "%s: the player fits between pieces %d and %d" % [kind, i, j])
		groups.append(pieces[0].piece_group)
		for w in pieces:
			w.free()
	assert_does_not_have(groups, 0, "a ship's pieces are never ungrouped")
	for i in groups.size():
		assert_eq(groups.count(groups[i]), 1, "a new group per ship")
	assert_eq(WreckScenes.spawn_capital(&"nothing", _hazards, at, 0.0, Vector2.ZERO).size(), 0, "an unknown kind leaves none")
	assert_eq(WreckScenes.capital_pieces(&"nothing").size(), 0)


func test_the_cap_counts_a_ship_as_one_and_retires_its_pieces_together(mode: String = use_parameters(_MODES)) -> void:
	_build(mode)
	var cap: int = _CAP[mode]
	var old: Array[Wreck] = []
	for i in cap - 1:
		old.append(_small(Vector2(100.0 + 60.0 * i, 200.0)))
	var ship := _spawn_capital(&"dreadnought", Vector2(900.0, 360.0))
	await _flush()
	assert_eq(_retiring(old) + _retiring(ship), 0, "%s: %d wrecks and a 3-piece ship are exactly the cap" % [mode, cap - 1])
	var newer: Array[Wreck] = [_small(Vector2(100.0, 500.0))]
	await _flush()
	assert_true(old[0].is_retiring(), "%s: one more retires the oldest entry" % mode)
	assert_eq(_retiring(old) + _retiring(ship) + _retiring(newer), 1, "%s: and only that" % mode)
	for i in cap - 2:
		newer.append(_small(Vector2(160.0 + 60.0 * i, 500.0)))
	await _flush()
	assert_eq(_retiring(old), cap - 1, "%s: every older small wreck has gone" % mode)
	assert_eq(_retiring(ship), 0, "%s: the ship, now oldest, is still whole" % mode)
	newer.append(_small(Vector2(100.0, 600.0)))
	await _flush()
	assert_eq(_retiring(ship), 3, "%s: its three pieces leave together" % mode)
	assert_eq(_retiring(newer), 0, mode)


func test_spawn_capital_into_a_freed_container_leaves_no_orphan() -> void:
	var c := Node2D.new()
	add_child(c)
	var pieces := WreckScenes.spawn_capital(&"carrier", c, Vector2.ZERO, 0.0, Vector2.ZERO)
	assert_eq(pieces.size(), 2)
	c.free()
	await _flush()
	for i in pieces.size():
		assert_false(is_instance_valid(pieces[i]), "piece %d freed itself" % i)


# --- the four leave their wrecks (Phase 19 plan §2.11) ------------------------------------------

const DREADNOUGHT := preload("res://tests/helpers/dreadnought_fixture.gd")
const GUNSHIP_SCENE: PackedScene = preload("res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn")
const CARRIER_SCENE: PackedScene = preload("res://assault/scenes/enemies/carrier/carrier.tscn")
const FORTRESS_SCENE: PackedScene = preload("res://assault/scenes/enemies/space_fortress/space_fortress.tscn")
const SHIP_SCENE: PackedScene = preload("res://open_space/scenes/entities/player/player_ship.tscn")
const FIGHTER_SCENE: PackedScene = preload("res://assault/scenes/player/player_fighter.tscn")

const _CAPITALS: Array[StringName] = [&"heavy_gunship", &"carrier", &"space_fortress", &"dreadnought"]
## These two die over a sequence and are freed (and leave their wrecks) at its end.
const _BOSSES: Array[StringName] = [&"space_fortress", &"dreadnought"]
const _AT := Vector2(640.0, 360.0)


## Frees the world, so the next one's `HazardContainer` is the only one `Hazards.container()` can find.
func _drop_world() -> void:
	_h.root.queue_free()
	await get_tree().process_frame


## A live, quiet, unmoving capital ship in the enemy container. [param chance] < 0 keeps the shipped one.
func _capital_ship(kind: StringName, chance: float = 1.0, at: Vector2 = _AT) -> BaseEnemy:
	var ship: BaseEnemy
	match kind:
		&"heavy_gunship":
			var g := GUNSHIP_SCENE.instantiate() as HeavyGunship
			(g.get_node("Brain") as HeavyGunshipBrain).rng_seed = 11
			ship = g
		&"carrier":
			var c := CARRIER_SCENE.instantiate() as Carrier
			c.config.first_launch_delay = 1.0e6
			c.config.launch_count = 0
			c.config.assault_launch_count = 0
			(c.get_node("Brain") as EnemyBrain).rng_seed = 11
			ship = c
		&"space_fortress":
			var f := FORTRESS_SCENE.instantiate() as SpaceFortress
			f.config.escort_cap_open_space = 0
			f.config.escort_cap_assault = 0
			(f.get_node("Brain") as EnemyBrain).rng_seed = 11
			ship = f
		&"dreadnought":
			ship = DREADNOUGHT.spawn({"root": _enemies}, {"pos": at, "bare": true})
	if chance >= 0.0:
		ship.config.wreck_chance = chance
	if kind != &"dreadnought":
		ship.global_position = at
		_enemies.add_child(ship)
		ship.set_physics_process(false)
	return ship


## Kills [param ship] twice in one frame: `Health` re-emits on every later hit, and the hull must still be left only once.
## A boss with [param at_once] skips its sequence.
func _kill_capital(ship: BaseEnemy, at_once: bool = true) -> void:
	if at_once and &"death_duration" in ship:
		ship.set(&"death_duration", 0.0)
	ship.health.set_health(0)
	ship.health.set_health(0)


## Every wreck from here on stands still from `ready`, so it is read where it was laid out.
func _still_wrecks() -> void:
	_hazards.child_entered_tree.connect(func(n: Node) -> void:
		if n is Wreck:
			n.ready.connect(n.set_physics_process.bind(false)))


func _assert_hull_of(kind: StringName, at: Vector2, rot: float, what: String) -> void:
	var pieces := WreckScenes.capital_pieces(kind)
	var wrecks := _wrecks()
	assert_eq(wrecks.size(), pieces.size(), "%s: its pieces, once" % what)
	if wrecks.size() != pieces.size():
		return
	for i in pieces.size():
		var w := wrecks[i]
		assert_eq(w.scene_file_path, (pieces[i]["scene"] as PackedScene).resource_path, what)
		assert_almost_eq(w.global_position, at + (pieces[i]["offset"] as Vector2).rotated(rot), Vector2(0.01, 0.01), "%s: on the hull" % what)
		assert_almost_eq(w.rotation, rot, 0.0001, what)
		assert_eq(w.piece_group, wrecks[0].piece_group, "%s: one ship, one group" % what)
		assert_ne(w.piece_group, 0, what)
	for c in _enemies.get_children():
		assert_false(c is Wreck, "%s: never in the enemy container" % what)


func test_a_capital_ship_leaves_its_broken_hull_once(mode: String = use_parameters(_MODES)) -> void:
	for kind in _CAPITALS:
		_build(mode)
		_still_wrecks()
		var ship := _capital_ship(kind)
		ship.rotation = 0.5
		_kill_capital(ship)
		await _flush()
		_assert_hull_of(kind, _AT, 0.5, "%s %s" % [mode, kind])
		await _drop_world()


func test_a_boss_leaves_its_hull_at_the_end_of_the_death_sequence(mode: String = use_parameters(_MODES)) -> void:
	_scale_clock()
	for kind in _BOSSES:
		_build(mode)
		_still_wrecks()
		var ship := _capital_ship(kind)
		ship.set(&"death_duration", 100.0)
		_kill_capital(ship, false)
		await _flush()
		assert_eq(_wrecks().size(), 0, "%s %s: nothing while it is still exploding" % [mode, kind])
		var last := [0.0]  # the dying hull spins (`BossDeathSequence`): the pieces lie on it as it ends
		ship.tree_exiting.connect(func() -> void: last[0] = ship.rotation)
		(ship.get(&"_death_timer") as Timer).start(0.05)
		await ship.tree_exited
		await _flush()
		_assert_hull_of(kind, _AT, last[0], "%s %s" % [mode, kind])
		await _drop_world()

		_build(mode)
		_capital_ship(kind).queue_free()
		await _flush()
		assert_eq(_wrecks().size(), 0, "%s %s: freed without dying, nothing is left" % [mode, kind])
		await _drop_world()


func test_a_capital_ship_rolls_once_and_only_with_somewhere_to_put_the_hull(mode: String = use_parameters(_MODES)) -> void:
	for kind in _CAPITALS:
		# [chance (-1 = shipped), has a container, draws]
		for row: Array in [[0.0, true, 0], [-1.0, false, 0], [-1.0, true, 1]]:
			var what := "%s %s chance %s container %s" % [mode, kind, row[0], row[1]]
			_build(mode, row[1])
			var ship := _capital_ship(kind, row[0])
			var rng := (ship.get_node("Brain") as EnemyBrain).rng
			var expected := RandomNumberGenerator.new()
			expected.state = rng.state
			for i in int(row[2]):
				expected.randf()
			_kill_capital(ship)
			assert_eq(rng.state, expected.state, "%s: %d draw(s)" % [what, row[2]])
			await _flush()
			if row[2] == 0:
				assert_eq(get_tree().get_nodes_in_group(&"wrecks").size(), 0, "%s: none" % what)
			await _drop_world()


## The hull appears around a player without moving or hurting them, and they can fly straight out of it. Only the first
## quarter second is spent standing still: in Assault every piece falls at 60 px/s, so the one behind the Carrier or the
## Dreadnought comes down on a fighter that stays put, as any falling wreck does.
func test_a_player_at_the_hulls_centre_is_neither_moved_nor_hurt(mode: String = use_parameters(_MODES)) -> void:
	_scale_clock()
	for kind in _CAPITALS:
		var what := "%s %s" % [mode, kind]
		_build(mode)
		_h.player.remove_from_group(&"player")
		var received: Array[int] = []
		var player: PlayerBase = (SHIP_SCENE if mode == "open_space" else FIGHTER_SCENE).instantiate()
		_h.root.add_child(player)
		player.set_physics_process(false)
		player.set_process(false)
		player.shield_component.set_all_zero()
		(player.get_node("HurtBox") as HurtBox).received_damage.connect(func(n: int) -> void: received.append(n))
		player.global_position = _AT
		await get_tree().physics_frame  # a ghost looks for ships in the physics space, which learns the player's place on a step
		await get_tree().physics_frame
		_kill_capital(_capital_ship(kind))
		await get_tree().physics_frame  # one step for the pieces to attach (`_flush()` would run many on this clock)
		for i in 15:
			await get_tree().physics_frame
			player.velocity = Vector2.ZERO
			player.move_and_slide()  # what would push it out of a solid piece
		assert_eq(_wrecks().size(), WreckScenes.capital_pieces(kind).size(), "%s: sanity: the hull is there" % what)
		assert_eq(player.global_position, _AT, "%s: not moved" % what)
		# The Fortress's pieces stand in a Y, so its way out is up between the two upper ones.
		var out := Vector2.UP if kind == &"space_fortress" else Vector2.RIGHT
		for i in 30:
			await get_tree().physics_frame
			player.velocity = out * 600.0
			player.move_and_slide()
		assert_almost_eq(player.global_position, _AT + out * 300.0, Vector2(0.5, 0.5), "%s: flew straight out" % what)
		assert_eq(received, [] as Array[int], "%s: not hurt" % what)
		await _drop_world()


func test_a_dead_fortresss_hull_does_not_hold_its_section_open(mode: String = use_parameters(_MODES)) -> void:
	_scale_clock()
	_build(mode)
	var waves := WaveManager.new()
	waves.enemy_container = _enemies
	_h.root.add_child(waves)
	var director := LevelDirector.new()
	director.wave_manager = waves
	_h.root.add_child(director)
	var cleared := LevelSection.new()
	cleared.end_condition = LevelSection.EndCondition.ENEMIES_CLEARED
	cleared.enemies_cleared_timeout = 30.0
	director.add_section(cleared)
	var after := LevelSection.new()
	after.duration = 1000.0
	director.add_section(after)
	var started: Array[int] = []
	director.section_started.connect(func(index: int, _n: StringName) -> void: started.append(index))

	var fortress := _capital_ship(&"space_fortress")
	fortress.set(&"death_duration", 0.1)
	director.start()
	waves.waves_complete.emit()
	_kill_capital(fortress, false)
	for i in 120:
		if started.size() > 1:
			break
		await get_tree().physics_frame
	assert_eq(started, [0, 1] as Array[int], "%s: cleared within 2 s of a 30 s net" % mode)
	assert_eq(_alive_wrecks().size(), 3, "%s: with its hull still there" % mode)
	assert_eq(_enemies.get_child_count(), 0, mode)
	await get_tree().physics_frame  # let the tick that resumed the director finish before it is freed


# ── A ship dies only once (Phase 20 t6, plan cmug352ue00egm52wcypbbwit §2.6) ────────────────────────────────────────

const ENEMY_FIGHTER_SCENE: PackedScene = preload("res://assault/scenes/enemies/fighter/fighter.tscn")


## A still fighter that always leaves a wreck.
func _doomed_fighter() -> BaseEnemy:
	var ship := ENEMY_FIGHTER_SCENE.instantiate() as BaseEnemy
	ship.config.wreck_chance = 1.0
	(ship.get_node("Brain") as EnemyBrain).rng_seed = 11
	ship.global_position = _AT
	_enemies.add_child(ship)
	ship.set_physics_process(false)
	return ship


## [times `died` fired, wrecks left] after two lethal hits in one frame. [param latch_off] undoes `BaseEnemy`'s death latch between them.
func _die_twice(ship: BaseEnemy, latch_off: bool = false) -> Array:
	var deaths := [0]
	ship.died.connect(func() -> void: deaths[0] += 1)
	if &"death_duration" in ship:
		ship.set(&"death_duration", 0.0)
	ship.health.decrease(ship.health.max_health)
	if latch_off:
		ship._death_run = false
	ship.health.decrease(ship.health.max_health)
	await _flush()
	return [deaths[0], _wrecks().size()]


func test_two_lethal_hits_in_one_frame_are_one_death(mode: String = use_parameters(_MODES)) -> void:
	for kind: StringName in [&"fighter", &"carrier", &"dreadnought"]:
		_build(mode)
		_still_wrecks()
		var ship := _doomed_fighter() if kind == &"fighter" else _capital_ship(kind)
		var wrecks := 1 if kind == &"fighter" else WreckScenes.capital_pieces(kind).size()
		assert_eq(await _die_twice(ship), [1, wrecks], "%s %s: [deaths, wrecks]" % [mode, kind])
		await _drop_world()
	_build(mode)
	_still_wrecks()
	assert_eq(await _die_twice(_doomed_fighter(), true), [2, 2], "%s control: with the latch off the fighter dies twice" % mode)
