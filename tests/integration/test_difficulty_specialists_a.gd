## Difficulty on the first specialists: Sniper, Ram Corvette, Bomber (Phase 16 t5; epic plan
## docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md §2.7 / §4.5).
##
## NOT characterization: it pins new code. Every row reads the value the entity actually uses (a brain's config, a built pool) or
## times it in hand-stepped ticks, at the level picked through `difficulty_override`; expected numbers are written out by hand,
## never read from `FACTORS`. The suite runs at Normal (the pre-run hook); `after_each` restores it anyway.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const SNIPER: PackedScene = preload("res://assault/scenes/enemies/sniper/sniper.tscn")
const RAM: PackedScene = preload("res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn")
const BOMBER: PackedScene = preload("res://assault/scenes/enemies/bomber/bomber.tscn")
const INEQUALITIES: GDScript = preload("res://tests/helpers/difficulty_inequalities.gd")

const DT := 1.0 / 60.0
const SEED := 4242
const EASY := EnemyDifficulty.Level.EASY
const NORMAL := EnemyDifficulty.Level.NORMAL
const HARD := EnemyDifficulty.Level.HARD
const VERY_HARD := EnemyDifficulty.Level.VERY_HARD
const ALL_LEVELS: Array[int] = [EASY, NORMAL, HARD, VERY_HARD]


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


## A hand-ticked, already-engaged ship at `level` with a seeded brain. `tweak` runs on it before it enters the tree.
func _ship(h, scene: PackedScene, level: int, at: Vector2, tweak: Callable = Callable()) -> BaseEnemy:
	var e := scene.instantiate() as BaseEnemy
	e.difficulty_override = level
	var brain := e.get_node("Brain")
	brain.set(&"start_engaged", true)
	brain.set(&"rng_seed", SEED)
	if tweak.is_valid():
		tweak.call(e)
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


## `field` of the built ship's private config at each level equals `expected[level]`.
func _assert_per_level(scene: PackedScene, expected: Dictionary) -> void:
	for level in ALL_LEVELS:
		var cfg := _cfg(_built(scene, level))
		for field: StringName in expected:
			var want: Variant = expected[field][level]
			if want is float:
				assert_almost_eq(float(cfg.get(field)), want, 1e-6, "%s at %s" % [field, EnemyDifficulty.NAMES[level]])
			else:
				assert_eq(cfg.get(field), want, "%s at %s" % [field, EnemyDifficulty.NAMES[level]])


func _rule(rule_name: String) -> Dictionary:
	for rule in INEQUALITIES.rules():
		if rule["name"] == rule_name:
			return rule
	return {}


## The rule is registered under exactly `rule_name`, with `levels`, and holds on the built entity at every level of its mask.
func _assert_rule_holds(rule_name: String, levels: int) -> Dictionary:
	var rule := _rule(rule_name)
	assert_false(rule.is_empty(), "%s is registered" % rule_name)
	if rule.is_empty():
		return rule
	assert_eq(rule["levels"], levels, "%s: level mask" % rule_name)
	assert_false(str(rule["reason"]).is_empty(), "%s: has a reason" % rule_name)
	for level in ALL_LEVELS:
		if EnemyDifficulty.bit(level) & int(rule["levels"]) != 0:
			assert_eq(INEQUALITIES.evaluate(rule, _built(load(rule["scene"]), level)), "",
				"%s holds at %s" % [rule_name, EnemyDifficulty.NAMES[level]])
	return rule


# --- Sniper ----------------------------------------------------------------------------------------------------------------------

func test_sniper_config_per_level() -> void:
	_assert_per_level(SNIPER, {
		&"aim_seconds": [1.69, 1.3, 1.105, 1.04],
		&"lock_seconds": [0.5, 0.5, 0.5, 0.5],
		&"break_min": [1.4, 1.0, 0.8, 0.7],
		&"break_cap": [2.8, 2.0, 1.6, 1.4],
		&"settle_cap": [2.1, 1.5, 1.2, 1.05],
		&"relocate_cap": [4.0, 4.0, 4.0, 4.0],
		&"aim_track_rate": [1.2, 2.0, 2.4, 2.4],
		&"decoy_telegraph": [false, false, false, true],
		&"min_bearing_change": [45.0, 45.0, 50.0, 60.0],
		&"random_candidates": [3, 3, 4, 5],
		&"seed_jitter": [15.0, 15.0, 20.0, 25.0],
	})
	assert_eq(SniperConfig.new().settle_cap, SniperBrain.SETTLE_CAP, "the promoted default is the old const")


## One shot per level from the same seed: the phases it goes through and the ticks each one lasted.
func _first_shot(level: int) -> Dictionary:
	var h = _world(Vector2(640.0, 560.0))
	var sniper := _ship(h, SNIPER, level, Vector2(640.0, 80.0))
	var brain := sniper.get_node("Brain") as SniperBrain
	var log: Array = []
	var tick := [0]
	brain.phase_changed.connect(func(p: int) -> void: log.append([p, tick[0]]))
	while brain.shots_fired < 1 and tick[0] < int(20.0 / DT):
		tick[0] += 1
		_tick(sniper)
	var fired := brain.shots_fired
	_close(h)
	var phases: Array = []
	var at := {}
	for entry in log:
		phases.append(entry[0])
		if not at.has(entry[0]):
			at[entry[0]] = entry[1]
	return {"fired": fired, "phases": phases, "at": at}


func test_sniper_shows_a_decoy_only_on_very_hard_and_times_aim_and_lock() -> void:
	var aim := [1.69, 1.3, 1.105, 1.04]
	for level in ALL_LEVELS:
		var name := EnemyDifficulty.NAMES[level]
		var shot := _first_shot(level)
		assert_eq(shot.fired, 1, "%s: a shot is fired" % name)
		assert_eq(shot.phases.has(SniperBrain.Phase.DECOY), level == VERY_HARD, "%s: DECOY" % name)
		var at: Dictionary = shot.at
		if not (at.has(SniperBrain.Phase.AIM) and at.has(SniperBrain.Phase.LOCK) and at.has(SniperBrain.Phase.FIRE)):
			fail_test("%s: AIM, LOCK and FIRE were all entered: %s" % [name, shot.phases])
			continue
		if level == VERY_HARD and at.has(SniperBrain.Phase.DECOY):
			assert_lt(at[SniperBrain.Phase.DECOY], at[SniperBrain.Phase.AIM], "the decoy comes before the real line")
		assert_almost_eq((at[SniperBrain.Phase.LOCK] - at[SniperBrain.Phase.AIM]) * DT, aim[level], DT + 1e-6, "%s: AIM" % name)
		assert_almost_eq((at[SniperBrain.Phase.FIRE] - at[SniperBrain.Phase.LOCK]) * DT, 0.5, DT + 1e-6, "%s: LOCK" % name)


## Seconds from the first shot to RELOCATE, with the player kept 300 px from the sniper (inside 0.9 x range), so only `break_cap`
## ends the break.
func _break_length(level: int) -> float:
	var h = _world(Vector2(640.0, 560.0))
	var sniper := _ship(h, SNIPER, level, Vector2(640.0, 80.0))
	var brain := sniper.get_node("Brain") as SniperBrain
	var ticks := 0
	while brain.shots_fired < 1 and ticks < int(20.0 / DT):
		ticks += 1
		_tick(sniper)
	var broke := 0
	while brain.phase == SniperBrain.Phase.BREAK_CONTACT and broke < int(6.0 / DT):
		h.player.global_position = sniper.global_position + Vector2(0.0, 300.0)
		broke += 1
		_tick(sniper)
	assert_eq(brain.shots_fired, 1, "sanity: it fired")
	assert_eq(brain.phase, SniperBrain.Phase.RELOCATE, "the break ends in a relocation")
	_close(h)
	return broke * DT


func test_sniper_leaves_its_firing_point_sooner_on_very_hard() -> void:
	var normal := _break_length(NORMAL)
	var very_hard := _break_length(VERY_HARD)
	assert_almost_eq(normal, 2.0, 2.0 * DT, "Normal: break_cap")
	assert_almost_eq(very_hard, 1.4, 2.0 * DT, "Very Hard: break_cap")
	assert_lt(very_hard, normal)


func test_sniper_takes_a_more_varied_angle_on_very_hard() -> void:
	var player_at := Vector2(640.0, 560.0)
	var h = _world(player_at)
	var sniper := _ship(h, SNIPER, VERY_HARD, Vector2(640.0, 80.0))
	var brain := sniper.get_node("Brain") as SniperBrain
	var bearings: Array[float] = []
	var ticks := 0
	while bearings.size() < 2 and ticks < int(40.0 / DT):
		ticks += 1
		var before := brain.shots_fired
		_tick(sniper)
		if brain.shots_fired > before:
			# A stationary player's frame is its facing (up), so the bearing is measured independently of the brain.
			bearings.append(Vector2.UP.angle_to(sniper.global_position - player_at))
	assert_eq(bearings.size(), 2, "two shots")
	if bearings.size() == 2:
		assert_gte(rad_to_deg(absf(angle_difference(bearings[0], bearings[1]))), 60.0, "the second point's bearing change")
	assert_eq(brain.last_candidates.size(), SniperBrain.SEED_BEARINGS.size() + 5, "five random candidates beside the seeds")
	_close(h)


## `settle_cap` is the promoted SETTLE_CAP: a sniper that never counts as settled breaks contact after it.
func _settle_length(level: int) -> float:
	var h = _world(Vector2(640.0, 560.0))
	var sniper := _ship(h, SNIPER, level, Vector2(640.0, 80.0),
		func(e: Node) -> void: e.get(&"config").settle_epsilon = -1.0)
	var brain := sniper.get_node("Brain") as SniperBrain
	_tick(sniper)
	brain.enter_phase(SniperBrain.Phase.SETTLE)
	var ticks := 0
	while brain.phase == SniperBrain.Phase.SETTLE and ticks < int(5.0 / DT):
		ticks += 1
		_tick(sniper)
	assert_eq(brain.phase, SniperBrain.Phase.BREAK_CONTACT)
	_close(h)
	return ticks * DT


func test_sniper_settle_cap_drives_the_brain() -> void:
	assert_almost_eq(_settle_length(NORMAL), 1.5, DT + 1e-6)
	assert_almost_eq(_settle_length(VERY_HARD), 1.05, DT + 1e-6)


func test_route_sniper_stays_normal_under_a_very_hard_game() -> void:
	EnemyDifficulty.set_override(VERY_HARD)
	var route := EnemyRoute.new()
	var curve := Curve2D.new()
	curve.add_point(Vector2.ZERO)
	curve.add_point(Vector2(0.0, 100.0))
	route.curve = curve
	route.speed = 100.0
	var follower := RouteFollower.new()
	follower.route = route
	follower.origin_override = Vector2.ZERO
	var sniper := SNIPER.instantiate() as Sniper
	sniper.add_child(follower)
	var container := Node2D.new()
	add_child_autofree(container)
	container.add_child(sniper)
	follower.set_physics_process(false)
	assert_true(sniper.is_route_driven(), "sanity: the route took the ship")
	assert_eq(sniper.difficulty_level(), NORMAL)
	assert_false(sniper.config.decoy_telegraph, "no DECOY")
	assert_almost_eq(sniper.config.aim_seconds, 1.3, 1e-6)
	assert_almost_eq(sniper.config.break_cap, 2.0, 1e-6)
	assert_eq(sniper.config.random_candidates, 3)


func test_sniper_rail_pool_rule() -> void:
	var rule := _assert_rule_holds("sniper_rail_pool", EnemyDifficulty.MASK_ALL)
	if rule.is_empty():
		return
	var sniper := _built(SNIPER, VERY_HARD)
	(sniper.get_node("RailPool") as BulletPool).pool_size = 0
	assert_string_contains(INEQUALITIES.evaluate(rule, sniper), "sniper_rail_pool", "a pool of size 0 is a message")


# --- Ram Corvette ----------------------------------------------------------------------------------------------------------------

func test_ram_config_per_level() -> void:
	_assert_per_level(RAM, {
		&"wind_up_seconds": [0.845, 0.65, 0.625, 0.625],
		&"lead_min": [0.09, 0.15, 0.18, 0.18],
		&"lead_max": [0.6, 0.6, 0.6, 0.6],
		&"windup_track_fraction": [0.6, 0.6, 0.6, 0.6],
		&"windup_track_rate": [0.48, 0.8, 0.96, 0.96],
		&"line_up_cap": [0.7, 0.5, 0.42, 0.42],
		&"stagger_seconds": [0.56, 0.4, 0.32, 0.28],
	})


## A natural charge from 300 px: the WIND_UP's length and the part of it after the aim froze, both in ticks.
func _wind_up(level: int) -> Dictionary:
	var h = _world(Vector2(640.0, 450.0))
	var ram := _ship(h, RAM, level, Vector2(640.0, 150.0))
	var brain := ram.get_node("Brain") as RamCorvetteBrain
	var ticks := 0
	while brain.phase != RamCorvetteBrain.Phase.WIND_UP and ticks < int(5.0 / DT):
		ticks += 1
		_tick(ram)
	var wound := 0
	var frozen_at := -1
	while brain.phase == RamCorvetteBrain.Phase.WIND_UP and wound < int(3.0 / DT):
		wound += 1
		_tick(ram)
		if brain.aim_frozen and frozen_at < 0:
			frozen_at = wound
	var charged := brain.phase == RamCorvetteBrain.Phase.CHARGE
	_close(h)
	return {"charged": charged, "length": wound * DT, "after_freeze": (wound - frozen_at) * DT if frozen_at >= 0 else 0.0}


func test_ram_wind_up_and_post_freeze_window_in_ticks() -> void:
	var expected := [0.845, 0.65, 0.625, 0.625]
	for level in ALL_LEVELS:
		var name := EnemyDifficulty.NAMES[level]
		var w := _wind_up(level)
		assert_true(w.charged, "%s: WIND_UP ends in CHARGE" % name)
		assert_almost_eq(w.length, expected[level], DT + 1e-6, "%s: wind-up" % name)
		assert_gte(w.after_freeze, 0.25 - 1e-6, "%s: the post-freeze dodge window" % name)
		var cfg := _cfg(_built(RAM, level)) as RamCorvetteConfig
		assert_gte(cfg.wind_up_seconds * (1.0 - cfg.windup_track_fraction), 0.25 - 1e-6, "%s: window by config" % name)


func test_ram_rules_hold_and_reject() -> void:
	var worst := _assert_rule_holds("ram_worst_case", EnemyDifficulty.MASK_ALL)
	var freeze := _assert_rule_holds("ram_post_freeze", EnemyDifficulty.MASK_ALL)
	var brake := _assert_rule_holds("ram_hard_brake", EnemyDifficulty.MASK_ALL)
	var deferral := _assert_rule_holds("ram_assault_deferral", EnemyDifficulty.bit(NORMAL))
	if worst.is_empty() or freeze.is_empty() or brake.is_empty() or deferral.is_empty():
		return
	# Each is a real bound: the value the design refused makes it speak.
	for broken in [[worst, &"lead_max", 0.72], [freeze, &"windup_track_fraction", 0.8], [brake, &"line_up_cap", 0.4]]:
		var ram := _built(RAM, NORMAL)
		ram.get(&"config").set(broken[1], broken[2])
		assert_string_contains(INEQUALITIES.evaluate(broken[0], ram), broken[0]["name"], "%s = %s" % [broken[1], broken[2]])
	# Why the deferral bound is Normal only: Easy's longer wind-up exceeds it, and Assault Rams are route ships (always Normal).
	assert_string_contains(INEQUALITIES.evaluate(deferral, _built(RAM, EASY)), "ram_assault_deferral")
	assert_string_contains(str(deferral["reason"]), "route ship")


# --- Bomber ----------------------------------------------------------------------------------------------------------------------

func test_bomber_config_per_level_and_ordnance_is_untouched() -> void:
	_assert_per_level(BOMBER, {
		&"replan_interval": [0.35, 0.25, 0.2, 0.175],
		&"approach_cap": [8.4, 6.0, 4.8, 4.2],
		&"reposition_min": [1.4, 1.0, 0.8, 0.7],
		&"reposition_max": [2.52, 1.8, 1.44, 1.26],
		&"min_run_period": [5.6, 4.0, 3.2, 2.8],
		&"lead_factor": [0.36, 0.6, 0.72, 0.72],
		&"horizon": [0.72, 1.2, 1.44, 1.44],
		&"mine_warning": [0.25, 0.25, 0.25, 0.25],
		&"mine_arm_delay": [0.5, 0.5, 0.5, 0.5],
		&"gravity_bomb_fuse": [1.0, 1.0, 1.0, 1.0],
		&"gravity_bomb_arm_delay": [0.3, 0.3, 0.3, 0.3],
		&"pursuit_lead": [0.6, 0.6, 0.6, 0.6],
		&"pursuit_turn_rate": [1.2, 1.2, 1.2, 1.2],
	})


## The ceiling binds on a value the lead factor would carry past 1.0 (the shipped 0.6 never reaches it).
func test_bomber_lead_factor_has_a_ceiling_of_one() -> void:
	var shipped := BomberConfig.new()
	shipped.lead_factor = 0.9
	var cfg := shipped.duplicate() as BomberConfig
	EnemyDifficulty.apply(cfg, shipped, HARD)
	assert_almost_eq(cfg.lead_factor, 1.0, 1e-6)
	assert_lte((_cfg(_built(BOMBER, HARD)) as BomberConfig).lead_factor, 1.0)


## How far along a moving player's path the bomber's run is aimed. The wall's own (undamped) lead is made of mine timings, which
## no difficulty touches; the damped aim point of a gravity / pursuit run is what `lead_factor` and `horizon` move.
func _lead_along(level: int) -> float:
	var player_at := Vector2(640.0, 400.0)
	var h = _world(player_at)
	h.player.velocity = Vector2(100.0, 0.0)
	var bomber := _ship(h, BOMBER, level, Vector2(640.0, 100.0),
		func(e: Node) -> void: e.get(&"config").choice_jitter = 0.0)
	var brain := bomber.get_node("Brain") as BomberBrain
	_tick(bomber)
	assert_eq(brain.ordnance_kind, EnemyOrdnance.Kind.GRAVITY_BOMB, "sanity: a slow, close player")
	var along := brain.predicted_drop_point().x - player_at.x
	_close(h)
	return along


func test_bomber_predicts_further_ahead_on_hard_than_on_easy() -> void:
	var easy := _lead_along(EASY)
	var normal := _lead_along(NORMAL)
	var hard := _lead_along(HARD)
	assert_gt(easy, 0.0, "it leads at all")
	assert_gt(normal, easy)
	assert_gt(hard, normal)


func _pool(e: Node, path: String) -> BulletPool:
	return e.get_node(path) as BulletPool


func test_bomber_pools_at_normal_equal_the_scene() -> void:
	var cfg := load("res://assault/scenes/enemies/bomber/bomber_config.tres") as BomberConfig
	assert_eq(Bomber.difficulty_pool_sizes(cfg), {"GravityBombPool": 4, "MinePool": 10, "PursuitBombPool": 4})
	for level in [EASY, NORMAL]:
		var bomber := _built(BOMBER, level)
		assert_eq(_pool(bomber, "GravityBombPool").pool_size, 4, "gravity at %s" % EnemyDifficulty.NAMES[level])
		assert_eq(_pool(bomber, "MinePool").pool_size, 10, "mines at %s" % EnemyDifficulty.NAMES[level])
		assert_eq(_pool(bomber, "PursuitBombPool").pool_size, 4, "pursuit at %s" % EnemyDifficulty.NAMES[level])


func test_bomber_pools_grow_with_the_shorter_run_period() -> void:
	for level in [HARD, VERY_HARD]:
		var name := EnemyDifficulty.NAMES[level]
		var bomber := _built(BOMBER, level) as Bomber
		var cfg := bomber.config
		var mines := _pool(bomber, "MinePool")
		var mine_need := EnemyOrdnanceScenes.pool_size_for(EnemyOrdnance.Kind.MINE, cfg)
		assert_gt(mine_need, 10, "%s control: the scene's MinePool is short" % name)
		assert_gte(mines.pool_size, mine_need, "%s: mines" % name)
		assert_eq(mines._idle.size(), mines.pool_size, "%s: resized before the pool allocated" % name)
		var gravity := _pool(bomber, "GravityBombPool")
		var gravity_need := ceili(16.0 / cfg.min_run_period)
		assert_gt(gravity_need, 4, "%s control: the scene's GravityBombPool is short" % name)
		assert_gte(gravity.pool_size, gravity_need, "%s: gravity bombs" % name)
		assert_eq(gravity._idle.size(), gravity.pool_size, "%s: allocated" % name)
		assert_gte(_pool(bomber, "PursuitBombPool").pool_size, ceili(10.0 / cfg.min_run_period), "%s: pursuit bombs" % name)


func test_the_three_maps_are_clean_to_the_validator() -> void:
	for script: GDScript in [SniperConfig, RamCorvetteConfig, BomberConfig]:
		assert_false((EnemyDifficulty.merged_maps(script)["levers"] as Dictionary).is_empty(), "%s is mapped" % script.get_global_name())
		var issues := EnemyDifficulty.map_issues(script)
		assert_eq(issues.size(), 0, "%s: %s" % [script.get_global_name(), issues])
