## Difficulty on the second specialists: Missile Corvette, Support Ship, Mine Layer, Hacker Frigate, Laser Tender, Twin-Laser Drone
## (Phase 16 t6; epic plan docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md §2.8 / §4.6).
##
## NOT characterization: it pins new code. Every row reads the value the entity actually uses (a brain's config, a built pool, a
## rig's drawn wait) or times it in hand-stepped ticks, at the level picked through `difficulty_override` (`set_override()` for the
## spawner-built twin pair); expected numbers are written out by hand, never read from `FACTORS`. The suite runs at Normal (the
## pre-run hook); `after_each` restores it anyway.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const CORVETTE: PackedScene = preload("res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn")
const SUPPORT: PackedScene = preload("res://assault/scenes/enemies/support_ship/support_ship.tscn")
const MINE_LAYER: PackedScene = preload("res://assault/scenes/enemies/mine_layer/mine_layer.tscn")
const HACKER: PackedScene = preload("res://assault/scenes/enemies/hacker_frigate/hacker_frigate.tscn")
const DISRUPTOR: PackedScene = preload("res://assault/scenes/enemies/hacker_disruptor/hacker_disruptor.tscn")
const TENDER: PackedScene = preload("res://assault/scenes/enemies/laser_tender/laser_tender.tscn")
const TWIN: PackedScene = preload("res://assault/scenes/enemies/twin_laser_drone/twin_laser_drone.tscn")
const TWIN_SPAWN: PackedScene = preload("res://assault/scenes/enemies/twin_laser_drone/twin_laser_pair_spawn.tscn")
const INEQUALITIES: GDScript = preload("res://tests/helpers/difficulty_inequalities.gd")

const DT := 1.0 / 60.0
const SEED := 4242
const EASY := EnemyDifficulty.Level.EASY
const NORMAL := EnemyDifficulty.Level.NORMAL
const HARD := EnemyDifficulty.Level.HARD
const VERY_HARD := EnemyDifficulty.Level.VERY_HARD
const ALL_LEVELS: Array[int] = [EASY, NORMAL, HARD, VERY_HARD]
const POOL_KINDS := {
	"DumbPool": EnemyRocket.Kind.DUMB,
	"PursuitPool": EnemyRocket.Kind.PURSUIT,
	"ClusterPool": EnemyRocket.Kind.CLUSTER,
	"WarheadPool": EnemyRocket.Kind.WARHEAD,
}


## The one thing the Disruptor hook asks of the player: `apply_ability_lock()`.
class _LockProbe extends CharacterBody2D:
	var locks: Array[float] = []

	func apply_ability_lock(seconds: float, _source: Node) -> void:
		locks.append(seconds)


func after_each() -> void:
	EnemyDifficulty.set_override(NORMAL)


# --- helpers ---------------------------------------------------------------------------------------------------------------------

## A fresh Open Space world with the player stationary at `player_at`, facing up. Free it with `_close()` before the next one, or
## `TargetInfo.player()` would find the earlier world's player.
func _world(player_at: Vector2):
	var h = HARNESS.open_space()
	add_child(h.root)
	h.player.global_position = player_at
	return h


func _close(h) -> void:
	remove_child(h.root)
	h.root.free()


## A hand-ticked, already-engaged ship at `level` with a seeded brain.
func _ship(h, scene: PackedScene, level: int, at: Vector2) -> BaseEnemy:
	var e := scene.instantiate() as BaseEnemy
	e.difficulty_override = level
	var brain := e.get_node("Brain")
	brain.set(&"start_engaged", true)
	brain.set(&"rng_seed", SEED)
	e.global_position = at
	h.root.add_child(e)
	e.set_physics_process(false)
	return e


func _tick(e: BaseEnemy) -> void:
	var before := e.global_position
	e._physics_process(DT)
	e.global_position = before + e.velocity * DT


## A ship that only has to be built: its values are read, it is never ticked.
func _built(scene: PackedScene, level: int) -> BaseEnemy:
	var e := scene.instantiate() as BaseEnemy
	e.difficulty_override = level
	var container := Node2D.new()
	add_child_autofree(container)
	container.add_child(e)
	e.set_physics_process(false)
	return e


func _cfg(e: Node) -> Resource:
	return e.get(&"config")


## `field` of the built ship's private config at each level equals `expected[level]`, and its brain reads that very copy.
func _assert_per_level(scene: PackedScene, expected: Dictionary) -> void:
	for level in ALL_LEVELS:
		var e := _built(scene, level)
		var cfg := _cfg(e)
		assert_same(e.get_node("Brain").get(&"config"), cfg, "the brain reads the tuned copy")
		for field: StringName in expected:
			var want: Variant = expected[field][level]
			if want is float:
				assert_almost_eq(float(cfg.get(field)), want, 1e-6, "%s at %s" % [field, EnemyDifficulty.NAMES[level]])
			else:
				assert_eq(cfg.get(field), want, "%s at %s" % [field, EnemyDifficulty.NAMES[level]])


## `fields` are the same at every level as at Normal.
func _assert_frozen(scene: PackedScene, fields: Array[StringName]) -> void:
	var normal := _cfg(_built(scene, NORMAL))
	for level in ALL_LEVELS:
		var cfg := _cfg(_built(scene, level))
		for field in fields:
			assert_not_null(normal.get(field), "%s exists" % field)
			assert_eq(cfg.get(field), normal.get(field), "%s at %s is Normal's" % [field, EnemyDifficulty.NAMES[level]])


## Every `BulletPool` child of the built ship, name -> size.
func _pool_sizes(e: Node) -> Dictionary:
	var out := {}
	for child in e.get_children():
		if child is BulletPool:
			out[String(child.name)] = (child as BulletPool).pool_size
	return out


func _rule(rule_name: String) -> Dictionary:
	for rule in INEQUALITIES.rules():
		if rule["name"] == rule_name:
			return rule
	return {}


## The rule is registered under exactly `rule_name`, for `scene`, with `levels`, and holds on the built entity at every level of
## its mask.
func _assert_rule_holds(rule_name: String, scene: PackedScene, levels: int) -> Dictionary:
	var rule := _rule(rule_name)
	assert_false(rule.is_empty(), "%s is registered" % rule_name)
	if rule.is_empty():
		return rule
	assert_eq(rule["scene"], scene.resource_path, "%s: scene" % rule_name)
	assert_eq(rule["levels"], levels, "%s: level mask" % rule_name)
	assert_false(str(rule["reason"]).is_empty(), "%s: has a reason" % rule_name)
	for level in ALL_LEVELS:
		if EnemyDifficulty.bit(level) & int(rule["levels"]) != 0:
			assert_eq(INEQUALITIES.evaluate(rule, _built(scene, level)), "",
				"%s holds at %s" % [rule_name, EnemyDifficulty.NAMES[level]])
	return rule


# --- Missile Corvette ------------------------------------------------------------------------------------------------------------

func test_corvette_config_per_level() -> void:
	_assert_per_level(CORVETTE, {
		&"salvo_telegraph": [0.91, 0.7, 0.595, 0.56],
		&"salvo_period_min": [5.2, 4.0, 3.2, 3.0],
		&"salvo_period_max": [6.5, 5.0, 4.0, 3.75],
		&"boost_salvo_cooldown": [1.3, 1.0, 0.8, 0.75],
		&"salvo_lead_step": [0.15, 0.25, 0.3, 0.3],
		&"salvo_gap": [0.22, 0.22, 0.22, 0.22],
		&"salvo_count": [3, 3, 3, 3],
		&"warhead_salvo_count": [2, 2, 2, 2],
	})


func test_corvette_pools_at_normal_equal_the_scene() -> void:
	var cfg := load("res://assault/scenes/enemies/missile_corvette/missile_corvette_config.tres") as MissileCorvetteConfig
	var scene_sizes := {"DumbPool": 3, "PursuitPool": 6, "ClusterPool": 3, "WarheadPool": 4}
	assert_eq(MissileCorvette.difficulty_pool_sizes(cfg), scene_sizes)
	for level in [EASY, NORMAL]:
		assert_eq(_pool_sizes(_built(CORVETTE, level)), scene_sizes, "at %s" % EnemyDifficulty.NAMES[level])


## The hook runs in `_enter_tree()` (no `@onready` yet) and before the pools allocate: every idle rocket is there.
func test_corvette_pools_grow_with_the_shorter_salvo_period() -> void:
	for level in [HARD, VERY_HARD]:
		var name := EnemyDifficulty.NAMES[level]
		var corvette := _built(CORVETTE, level) as MissileCorvette
		var sizes := MissileCorvette.difficulty_pool_sizes(corvette.config)
		assert_eq(sizes.size(), POOL_KINDS.size(), "%s: all four pools" % name)
		assert_gt(int(sizes["DumbPool"]), 3, "%s control: the scene's DumbPool is short" % name)
		for pool_name: String in POOL_KINDS:
			var pool := corvette.get_node(pool_name) as BulletPool
			var need := EnemyRocketScenes.pool_size_for(POOL_KINDS[pool_name], corvette.config)
			assert_eq(int(sizes[pool_name]), need, "%s %s: the formula is pool_size_for" % [name, pool_name])
			assert_gte(pool.pool_size, need, "%s %s" % [name, pool_name])
			assert_eq(pool._idle.size(), pool.pool_size, "%s %s: resized before the pool allocated" % [name, pool_name])
	assert_push_error_count(0)
	assert_engine_error_count(0)


## Runs one corvette at `level` against a still player in front of it until `salvos` salvos have ended, its rockets and their
## lifetimes hand-ticked too, so each pool gets its rockets back after their whole life. Returns the telegraph lengths (s, TELEGRAPH
## to the first rocket), the waits (s, a salvo's end to the next TELEGRAPH), each salvo's launched count against its kind's size,
## and the refusals.
func _salvo_run(level: int, salvos: int) -> Dictionary:
	var h = _world(Vector2(640.0, 820.0))
	var corvette := _ship(h, CORVETTE, level, Vector2(640.0, 200.0)) as MissileCorvette
	var brain := corvette.get_node("Brain") as MissileCorvetteBrain
	var out := {"telegraphs": [], "waits": [], "launched": [], "expected": [], "refused": 0, "salvos": 0}
	var flying := {}
	var telegraph_at := -1
	var ended_at := -1
	var was := brain.phase
	var in_salvo := 0
	var tick := 0
	while brain.salvos_fired < salvos and tick < int(30.0 / DT):
		tick += 1
		_tick(corvette)
		for child in h.root.get_children():
			var rocket := child as EnemyRocket
			if rocket == null:
				continue
			var lifetime := rocket.get_node("ProjectileLifetime") as ProjectileLifetime
			# `reset()` switches the lifetime's processing back on at every launch.
			rocket.set_physics_process(false)
			lifetime.set_physics_process(false)
			if not flying.has(rocket):
				flying[rocket] = true
				in_salvo += 1
				if telegraph_at >= 0:
					out.telegraphs.append((tick - telegraph_at) * DT)
					telegraph_at = -1
			rocket._physics_process(DT)
			lifetime._physics_process(DT)
		if brain.phase != was:
			if brain.phase == MissileCorvetteBrain.Phase.TELEGRAPH:
				telegraph_at = tick
				in_salvo = 0
				if ended_at >= 0:
					out.waits.append((tick - ended_at) * DT)
			elif was == MissileCorvetteBrain.Phase.SALVO:
				ended_at = tick
				out.launched.append(in_salvo)
				out.expected.append(brain.salvo_size(brain.salvo_kind))
			was = brain.phase
		# An expired rocket goes back to its pool on a deferred call.
		var recycling := false
		for pool_name: String in POOL_KINDS:
			recycling = recycling or not (corvette.get_node(pool_name) as BulletPool)._expired_pending.is_empty()
		if recycling:
			await get_tree().process_frame
			for rocket: Variant in flying.keys():
				if (rocket as Node).get_parent() != h.root:
					flying.erase(rocket)
	out.refused = corvette.rockets_refused
	out.salvos = brain.salvos_fired
	_close(h)
	return out


func test_corvette_telegraph_and_salvo_period_at_hard() -> void:
	var run: Dictionary = await _salvo_run(HARD, 2)
	assert_eq(run.salvos, 2, "two salvos")
	assert_eq(run.telegraphs.size(), 2)
	for t: float in run.telegraphs:
		assert_almost_eq(t, 0.595, DT + 1e-6, "TELEGRAPH at Hard")
	assert_eq(run.waits.size(), 1)
	for wait: float in run.waits:
		assert_between(wait, 4.0 * 0.8 - 1e-6, 5.0 * 0.8 + DT + 1e-6, "salvo period at Hard")


func test_corvette_fires_three_full_salvos_at_very_hard() -> void:
	var run: Dictionary = await _salvo_run(VERY_HARD, 3)
	assert_eq(run.salvos, 3, "three salvos")
	assert_eq(run.refused, 0, "no acquire() came back empty")
	assert_eq(run.launched, run.expected, "every salvo launched its full count")


func test_corvette_assault_deferral_rule() -> void:
	var rule := _assert_rule_holds("corvette_assault_deferral", CORVETTE, EnemyDifficulty.bit(NORMAL))
	if rule.is_empty():
		return
	# Why it is Normal only: Easy's longer telegraph makes the window 1.35 s; Assault corvettes are route ships (always Normal).
	var easy := _built(CORVETTE, EASY)
	assert_almost_eq((easy.get_node("Brain") as MissileCorvetteBrain).attack_window(), 1.35, 1e-6)
	assert_string_contains(INEQUALITIES.evaluate(rule, easy), "corvette_assault_deferral")
	assert_string_contains(str(rule["reason"]), "route ship")


# --- Support Ship ----------------------------------------------------------------------------------------------------------------

func test_support_ship_config_per_level() -> void:
	_assert_per_level(SUPPORT, {
		&"min_ward_seconds": [2.8, 2.0, 1.6, 1.4],
		&"no_ward_grace": [2.1, 1.5, 1.2, 1.05],
		&"escort_cooldown": [7.8, 6.0, 4.8, 4.5],
	})


func test_support_ship_repair_and_shield_never_move() -> void:
	_assert_frozen(SUPPORT, [&"repair_period", &"repair_fraction", &"repair_budget", &"shield_capacity", &"shield_regen_delay",
		&"shield_regen_seconds", &"shield_reboot_seconds", &"damaged_ward_hold"])


# --- Mine Layer ------------------------------------------------------------------------------------------------------------------

func test_mine_layer_config_per_level() -> void:
	_assert_per_level(MINE_LAYER, {
		&"pass_period_min": [6.5, 5.0, 4.0, 3.75],
		&"pass_period_max": [9.1, 7.0, 5.6, 5.25],
		&"tail_drop_cooldown": [3.25, 2.5, 2.0, 1.875],
		&"lead_horizon": [1.8, 3.0, 3.6, 3.6],
		&"approach_max_seconds": [8.4, 6.0, 4.8, 4.2],
	})


func test_mine_layer_mines_caps_and_pools_never_move() -> void:
	_assert_frozen(MINE_LAYER, [&"mine_arm_delay", &"mine_eject_speed", &"mine_eject_time", &"assault_mine_life",
		&"open_space_mine_life", &"open_space_mine_backstop", &"max_live_mines", &"assault_max_live_mines", &"w_proximity",
		&"w_chain", &"w_pulse", &"w_homing", &"w_drifting", &"w_emp", &"mines_per_pass", &"break_seconds"])
	var normal := _pool_sizes(_built(MINE_LAYER, NORMAL))
	assert_false(normal.is_empty(), "sanity: it has pools")
	for level in ALL_LEVELS:
		assert_eq(_pool_sizes(_built(MINE_LAYER, level)), normal, "pools at %s" % EnemyDifficulty.NAMES[level])


## The wait REPOSITION draws is the tuned one: the same seed gives Normal's draw scaled.
func test_mine_layer_waits_less_between_passes_on_hard() -> void:
	var drawn := {}
	for level in [NORMAL, HARD]:
		var h = _world(Vector2(640.0, 800.0))
		var layer := _ship(h, MINE_LAYER, level, Vector2(640.0, 200.0))
		var brain := layer.get_node("Brain") as MineLayerBrain
		_tick(layer)
		brain.enter_phase(MineLayerBrain.Phase.REPOSITION)
		drawn[level] = brain._reposition_time
		_close(h)
	assert_between(drawn[NORMAL], 5.0, 7.0)
	assert_almost_eq(drawn[HARD], drawn[NORMAL] * 0.8, 1e-5)


func test_mine_layer_lead_cycle_rule() -> void:
	var rule := _assert_rule_holds("mine_layer_lead_cycle", MINE_LAYER, EnemyDifficulty.MASK_ALL)
	if rule.is_empty():
		return
	var layer := _built(MINE_LAYER, HARD)
	layer.get(&"config").set(&"lose_radius", 700.0)
	assert_string_contains(INEQUALITIES.evaluate(rule, layer), "mine_layer_lead_cycle")


# --- Hacker Frigate --------------------------------------------------------------------------------------------------------------

func test_hacker_config_per_level() -> void:
	_assert_per_level(HACKER, {
		&"pulse_telegraph": [1.17, 0.9, 0.765, 0.72],
		&"pulse_period_min": [7.8, 6.0, 4.8, 4.5],
		&"pulse_period_max": [10.4, 8.0, 6.4, 6.0],
		&"first_pulse_delay": [2.6, 2.0, 1.6, 1.5],
		&"pulse_lock_seconds": [0.0, 0.0, 0.0, 1.0],
		&"pulse_seconds": [1.6, 1.6, 1.6, 1.6],
	})


## Regression: the Disruptor's variant .tres shares the script, and its 1.5 s is not the Normal entry, so it keeps it.
func test_disruptor_keeps_its_lock_at_every_level() -> void:
	for level in ALL_LEVELS:
		var cfg := _cfg(_built(DISRUPTOR, level)) as HackerFrigateConfig
		assert_almost_eq(cfg.pulse_lock_seconds, 1.5, 1e-6, "at %s" % EnemyDifficulty.NAMES[level])


## One whole pulse from a fresh spawn: the locks the player got, and the PULSE's end.
func _one_pulse(level: int) -> Dictionary:
	var h = _world(Vector2(640.0, 800.0))
	h.player.remove_from_group(&"player")
	var probe := _LockProbe.new()
	probe.add_to_group(&"player")
	probe.position = Vector2(640.0, 800.0)
	h.root.add_child(probe)
	var hacker := _ship(h, HACKER, level, Vector2(640.0, 200.0))
	var brain := hacker.get_node("Brain") as HackerFrigateBrain
	var ticks := 0
	while ticks < int(10.0 / DT) and not (brain.pulses_fired == 1 and brain.phase != HackerFrigateBrain.Phase.PULSE):
		ticks += 1
		_tick(hacker)
	var out := {"ended": brain.pulses_fired == 1 and brain.phase != HackerFrigateBrain.Phase.PULSE, "locks": probe.locks.duplicate()}
	_close(h)
	return out


func test_only_a_very_hard_hacker_pulse_locks_abilities() -> void:
	for level in [NORMAL, HARD, VERY_HARD]:
		var name := EnemyDifficulty.NAMES[level]
		var run := _one_pulse(level)
		assert_true(run.ended, "%s: a pulse ran to its end" % name)
		var want: Array[float] = []
		if level == VERY_HARD:
			want.append(1.0)
		assert_eq(run.locks, want, "%s: ability locks" % name)


func test_hacker_assault_one_pulse_rule() -> void:
	var rule := _assert_rule_holds("hacker_assault_one_pulse", HACKER, EnemyDifficulty.bit(NORMAL))
	if rule.is_empty():
		return
	# Normal only: Hard's shorter cycle would fit a second TELEGRAPH in the budget; the per-life cap (1) still holds it.
	assert_string_contains(INEQUALITIES.evaluate(rule, _built(HACKER, HARD)), "hacker_assault_one_pulse")
	assert_string_contains(str(rule["reason"]), "route ship")
	assert_eq((_cfg(_built(HACKER, VERY_HARD)) as HackerFrigateConfig).assault_pulses_per_life, 1)


# --- Laser Tender ----------------------------------------------------------------------------------------------------------------

func test_tender_config_per_level() -> void:
	_assert_per_level(TENDER, {
		&"launch_telegraph": [0.78, 0.6, 0.51, 0.48],
		&"rearm_seconds": [9.1, 7.0, 5.6, 5.25],
		&"lead_time_max": [0.9, 1.5, 1.8, 1.8],
		&"notice_time": [0.49, 0.35, 0.28, 0.245],
		&"launch_speed": [520.0, 520.0, 520.0, 520.0],
	})


## Seconds from LAUNCH to the launch itself.
func _launch_delay(level: int) -> float:
	var h = _world(Vector2(640.0, 800.0))
	var tender := _ship(h, TENDER, level, Vector2(640.0, 150.0))
	tender.collision_mask = 0
	var brain := tender.get_node("Brain") as LaserTenderBrain
	var tick := [0]
	var at := [-1, -1]
	brain.phase_changed.connect(func(p: int) -> void:
		if p == LaserTenderBrain.Phase.LAUNCH and at[0] < 0:
			at[0] = tick[0])
	brain.launched.connect(func(_rig: TwinLaserPair) -> void: at[1] = tick[0])
	while at[1] < 0 and tick[0] < int(5.0 / DT):
		tick[0] += 1
		_tick(tender)
	assert_true(at[0] >= 0 and at[1] >= 0, "it charged and launched")
	_close(h)
	return (at[1] - at[0]) * DT


func test_tender_launch_telegraph_is_shorter_on_hard() -> void:
	assert_almost_eq(_launch_delay(NORMAL), 0.6, DT + 1e-6)
	assert_almost_eq(_launch_delay(HARD), 0.51, DT + 1e-6)


# --- Twin-Laser Drone ------------------------------------------------------------------------------------------------------------

func test_twin_drone_config_per_level() -> void:
	_assert_per_level(TWIN, {
		&"attack_period_min": [5.2, 4.0, 3.2, 3.0],
		&"attack_period_max": [7.8, 6.0, 4.8, 4.5],
		&"notice_time": [0.49, 0.35, 0.28, 0.245],
		&"advance_speed": [240.0, 240.0, 240.0, 240.0],
	})


## The WAIT a spawned, bound pair draws between attacks, and how long its rig really stays in it.
func _wait(level: int) -> Dictionary:
	EnemyDifficulty.set_override(level)
	var h = _world(Vector2(640.0, 800.0))
	var spawn := TWIN_SPAWN.instantiate() as TwinLaserPairSpawn
	spawn.rng_seed = SEED
	spawn.position = Vector2(640.0, 540.0)
	h.root.add_child(spawn)
	var rig := spawn.spawn_pair()
	for d: Node2D in [rig.drone_a, rig.drone_b]:
		d.set_physics_process(false)
	rig._enter(TwinLaserPair.Phase.WAIT)
	var drawn := rig.wait_seconds
	var ticks := 0
	while rig.phase == TwinLaserPair.Phase.WAIT and ticks < int(10.0 / DT):
		ticks += 1
		rig.tick(DT, rig.drone_a)
	_close(h)
	return {"drawn": drawn, "waited": ticks * DT}


func test_twin_pair_waits_less_between_attacks_on_hard() -> void:
	var normal := _wait(NORMAL)
	var hard := _wait(HARD)
	assert_between(normal.drawn, 4.0, 6.0)
	assert_almost_eq(hard.drawn, normal.drawn * 0.8, 1e-5)
	assert_almost_eq(hard.waited, hard.drawn, DT + 1e-6, "the rig sits that long")


# --- the maps --------------------------------------------------------------------------------------------------------------------

func test_the_six_maps_are_clean_to_the_validator() -> void:
	for script: GDScript in [MissileCorvetteConfig, SupportShipConfig, MineLayerConfig, HackerFrigateConfig, LaserTenderConfig,
			TwinLaserDroneConfig]:
		assert_false((EnemyDifficulty.merged_maps(script)["levers"] as Dictionary).is_empty(), "%s is mapped" % script.get_global_name())
		var issues := EnemyDifficulty.map_issues(script)
		assert_eq(issues.size(), 0, "%s: %s" % [script.get_global_name(), issues])
