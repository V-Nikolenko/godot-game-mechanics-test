## Difficulty on the small craft: Swarm Drone, Razor Drone, Fighter, Gatling Interceptor (Phase 16 t4; epic plan
## docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md §2.6 / §4.4).
##
## NOT characterization: it pins new code. Every row reads the value the entity actually uses (a built pattern, a brain var, a built
## pool), at the level picked through `difficulty_override`; expected numbers are written out by hand, never read from `FACTORS`.
## The suite runs at Normal (the pre-run hook); `after_each` restores it anyway.
extends GutTest

const FIGHTER: PackedScene = preload("res://assault/scenes/enemies/fighter/fighter.tscn")
const GATLING: PackedScene = preload("res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor.tscn")
const RAZOR: PackedScene = preload("res://assault/scenes/enemies/razor_drone/razor_drone.tscn")
const SWARM: PackedScene = preload("res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn")
const INEQUALITIES: GDScript = preload("res://tests/helpers/difficulty_inequalities.gd")

const EASY := EnemyDifficulty.Level.EASY
const NORMAL := EnemyDifficulty.Level.NORMAL
const HARD := EnemyDifficulty.Level.HARD
const VERY_HARD := EnemyDifficulty.Level.VERY_HARD
const ALL_LEVELS: Array[int] = [EASY, NORMAL, HARD, VERY_HARD]


func after_each() -> void:
	EnemyDifficulty.set_override(NORMAL)


func _spawn(scene: PackedScene, level: int) -> BaseEnemy:
	var e := scene.instantiate() as BaseEnemy
	e.difficulty_override = level
	var container := Node2D.new()
	add_child_autofree(container)
	container.add_child(e)
	return e


func _pattern_of(e: Node, attack_path: String) -> Resource:
	return (e.get_node(attack_path) as AttackController).pattern


## The angle between the pattern's aim at a target crossing the line at [param speed] and the true intercept direction (rad).
func _aim_error(pattern: Resource, shot_speed: float) -> float:
	var target := TargetInfo.new()
	target.has_target = true
	target.position = Vector2(400, 0)
	target.velocity = Vector2(0, 150)
	var from := Vector2.ZERO
	var result := target.intercept(from, shot_speed)
	assert_true(result.ok, "the intercept exists")
	var ideal := (result.point as Vector2 - from).normalized()
	return absf(target.aim_direction(from, shot_speed, pattern.get(&"accuracy")).angle_to(ideal))


# --- accuracy (R8) -------------------------------------------------------------------------------------------------------------

func test_fighter_pattern_accuracy_per_level() -> void:
	var expected := {EASY: 0.35, NORMAL: 0.7, HARD: 0.85, VERY_HARD: 0.85}
	for level in ALL_LEVELS:
		var f := _spawn(FIGHTER, level)
		assert_almost_eq(_pattern_of(f, "AimedAttack").get(&"accuracy"), expected[level], 1e-5, "AimedAttackPattern.accuracy at %s" % EnemyDifficulty.NAMES[level])


func test_fighter_aim_point_is_nearer_the_intercept_on_hard_than_on_easy() -> void:
	var easy := _aim_error(_pattern_of(_spawn(FIGHTER, EASY), "AimedAttack"), 300.0)
	var normal := _aim_error(_pattern_of(_spawn(FIGHTER, NORMAL), "AimedAttack"), 300.0)
	var hard := _aim_error(_pattern_of(_spawn(FIGHTER, HARD), "AimedAttack"), 300.0)
	assert_lt(hard, normal, "Hard aims closer to the intercept than Normal")
	assert_lt(normal, easy, "Normal aims closer than Easy")


func test_gatling_pattern_accuracy_per_level() -> void:
	var expected := {EASY: 0.4, NORMAL: 0.8, HARD: 0.95, VERY_HARD: 0.95}
	for level in ALL_LEVELS:
		var g := _spawn(GATLING, level)
		assert_almost_eq(_pattern_of(g, "Attack").get(&"accuracy"), expected[level], 1e-5, "stream accuracy at %s" % EnemyDifficulty.NAMES[level])


func test_razor_pulse_accuracy_is_promoted_and_rises_on_hard() -> void:
	var expected := {EASY: 0.0, NORMAL: 0.0, HARD: 0.15, VERY_HARD: 0.15}
	for level in ALL_LEVELS:
		var r := _spawn(RAZOR, level)
		assert_almost_eq(_pattern_of(r, "AttackController").get(&"accuracy"), expected[level], 1e-5, "pulse accuracy at %s" % EnemyDifficulty.NAMES[level])
	assert_eq(RazorDroneConfig.new().pulse_accuracy, 0.0, "the promoted default is the old hard-coded value")


# --- the fighter's and the Gatling's tuned numbers reach what the brain reads ----------------------------------------------------

func test_fighter_brain_reads_tuned_timings_and_leads() -> void:
	var easy := (_spawn(FIGHTER, EASY).get_node("Brain") as FighterBrain).config
	var hard := (_spawn(FIGHTER, HARD).get_node("Brain") as FighterBrain).config
	var vh := (_spawn(FIGHTER, VERY_HARD).get_node("Brain") as FighterBrain).config
	assert_almost_eq(easy.min_burst_period, 1.56, 1e-5)
	assert_almost_eq(hard.min_burst_period, 0.96, 1e-5)
	assert_almost_eq(vh.min_burst_period, 0.9, 1e-5)
	assert_almost_eq(easy.aim_lead_max, 0.48, 1e-5, "lead x 0.6 on Easy")
	assert_almost_eq(hard.aim_lead_max, 0.96, 1e-5, "lead x 1.2 on Hard")
	assert_almost_eq(easy.reaction_lead, 0.72, 1e-5)
	assert_almost_eq(vh.cover_hold, 0.84, 1e-5, "decision x 0.7 on Very Hard")
	assert_almost_eq(easy.burst_telegraph, 0.39, 1e-5, "telegraph x 1.3 on Easy")
	assert_almost_eq(vh.burst_telegraph, 0.25, 1e-5, "0.3 x 0.8 = 0.24 would undercut the 0.25 s floor, which a shipped 0.3 may not be pushed below: 0.25")
	assert_true(easy.aim_lead_min <= easy.aim_lead_max and hard.aim_lead_min <= hard.aim_lead_max, "the lead window keeps its order")


func test_gatling_brain_reads_tuned_numbers() -> void:
	var easy := (_spawn(GATLING, EASY).get_node("Brain") as GatlingInterceptorBrain).config
	var vh := (_spawn(GATLING, VERY_HARD).get_node("Brain") as GatlingInterceptorBrain).config
	assert_almost_eq(easy.spin_up_seconds, 0.325, 1e-5)
	assert_almost_eq(vh.spin_up_seconds, 0.25, 1e-5, "the 0.25 s telegraph floor holds")
	assert_almost_eq(easy.sync_wait_max, 1.125, 1e-5)
	assert_almost_eq(vh.cooldown_seconds, 0.3, 1e-5)
	assert_almost_eq(vh.reposition_min, 0.75, 1e-5)
	assert_almost_eq(vh.convergence_lead_max, 0.96, 1e-5)
	assert_almost_eq(easy.stream_spread, 0.065, 1e-5)
	assert_true(vh.reposition_min <= vh.reposition_max and easy.aim_lead_min <= easy.aim_lead_max, "ordered pairs stay ordered")


# --- Razor ---------------------------------------------------------------------------------------------------------------------

func test_razor_brain_carries_the_tuned_chances_and_wind_up() -> void:
	var expected := {EASY: [0.15, 0.2], NORMAL: [0.35, 0.35], HARD: [0.45, 0.45], VERY_HARD: [0.6, 0.5]}
	for level in ALL_LEVELS:
		var b := _spawn(RAZOR, level).get_node("Brain") as RazorDroneBrain
		assert_almost_eq(b.fake_chance, expected[level][0], 1e-5, "fake_chance at %s" % EnemyDifficulty.NAMES[level])
		assert_almost_eq(b.reverse_chance, expected[level][1], 1e-5, "reverse_chance at %s" % EnemyDifficulty.NAMES[level])
	assert_almost_eq((_spawn(RAZOR, EASY).get_node("Brain") as RazorDroneBrain).windup_seconds, 0.65, 1e-5)
	assert_almost_eq((_spawn(RAZOR, VERY_HARD).get_node("Brain") as RazorDroneBrain).windup_seconds, 0.4, 1e-5)
	assert_almost_eq((_spawn(RAZOR, HARD).get_node("Brain") as RazorDroneBrain).dash_prediction_time, 0.24, 1e-5)


## Fake dashes before the first real one, summed over a fixed seed set, through the brain's own `_roll()`.
func _fakes_before_first_real(level: int) -> int:
	var b := _spawn(RAZOR, level).get_node("Brain") as RazorDroneBrain
	var fakes := 0
	for seed_value in range(1, 41):
		b.rng.seed = seed_value
		b._reverse_barred = false
		for _guard in 100:
			b._roll()
			if b._pending == &"real":
				break
			if b._pending == &"fake":
				fakes += 1
	return fakes


func test_razor_feints_more_often_the_harder_the_level() -> void:
	var easy := _fakes_before_first_real(EASY)
	var normal := _fakes_before_first_real(NORMAL)
	var very_hard := _fakes_before_first_real(VERY_HARD)
	assert_lt(easy, normal, "Easy feints less than Normal over the seed set (%d vs %d)" % [easy, normal])
	assert_lt(normal, very_hard, "Very Hard feints more than Normal (%d vs %d)" % [normal, very_hard])


# --- Swarm ---------------------------------------------------------------------------------------------------------------------

func test_swarm_lead_window_and_rear_deadline() -> void:
	var easy := _spawn(SWARM, EASY).get_node("Brain") as SwarmDroneBrain
	var normal := _spawn(SWARM, NORMAL).get_node("Brain") as SwarmDroneBrain
	var hard := _spawn(SWARM, HARD).get_node("Brain") as SwarmDroneBrain
	assert_almost_eq(easy.lead_time_min, 0.24, 1e-5, "x 0.6 on Easy")
	assert_almost_eq(easy.lead_time_max, 0.48, 1e-5)
	assert_almost_eq(normal.lead_time_min, 0.4, 1e-5)
	assert_almost_eq(hard.lead_time_max, 0.96, 1e-5, "x 1.2 on Hard")
	assert_almost_eq(easy.boost_lead, 0.36, 1e-5, "the promoted boost lead is tuned too")
	assert_almost_eq(easy.windup_seconds, 0.52, 1e-5)
	assert_almost_eq(hard.windup_seconds, 0.34, 1e-5)
	assert_eq(easy.rear_engage_seconds, normal.rear_engage_seconds, "an engagement deadline is not a difficulty lever")
	assert_eq(hard.rear_engage_seconds, normal.rear_engage_seconds)


# --- promotions keep their consts ----------------------------------------------------------------------------------------------

func test_promoted_fields_default_to_their_consts() -> void:
	var f := FighterConfig.new()
	assert_eq(f.aim_lead_min, FighterBrain.LEAD_MIN)
	assert_eq(f.aim_lead_max, FighterBrain.LEAD_MAX)
	assert_eq(f.reaction_lead, FighterBrain.REACTION_LEAD)
	var g := GatlingInterceptorConfig.new()
	assert_eq(g.aim_lead_min, GatlingInterceptorBrain.LEAD_MIN)
	assert_eq(g.aim_lead_max, GatlingInterceptorBrain.LEAD_MAX)
	assert_eq(g.convergence_lead_min, GatlingInterceptorBrain.CONVERGENCE_LEAD_MIN)
	assert_eq(g.convergence_lead_max, GatlingInterceptorBrain.CONVERGENCE_LEAD_MAX)
	assert_eq(SwarmDroneConfig.new().boost_lead, SwarmDroneBrain.SWARM_BOOST_LEAD)
	assert_eq(RazorDroneConfig.new().pulse_accuracy, 0.0)


func test_every_tagged_field_is_clean_to_the_map_validator() -> void:
	for script: GDScript in [FighterConfig, GatlingInterceptorConfig, RazorDroneConfig, SwarmDroneConfig]:
		var cfg: Resource = script.new()
		var issues := EnemyDifficulty.map_issues(cfg.get_script())
		assert_eq(issues.size(), 0, "%s maps are valid: %s" % [script.get_global_name(), issues])


# --- pools ---------------------------------------------------------------------------------------------------------------------

func _pool(e: Node, path: String) -> int:
	return (e.get_node(path) as BulletPool).pool_size


func test_fighter_pools_cover_the_tuned_period_at_very_hard() -> void:
	var f := _spawn(FIGHTER, VERY_HARD)
	var need := Fighter.difficulty_pool_sizes(f.config)
	assert_eq(need["AimedPool"], 30, "5 rounds x ceil(4.67 s / 0.9 s)")
	assert_eq(need["ForwardPool"], 14, "7 rounds x ceil(1.07 s / 0.9 s)")
	assert_gte(_pool(f, "AimedPool"), need["AimedPool"])
	assert_gte(_pool(f, "ForwardPool"), need["ForwardPool"])
	# Control: the scene's own sizes are short of that need, so the resize is what makes the rows pass.
	var scene_sizes := FIGHTER.instantiate()
	assert_lt(_pool(scene_sizes, "AimedPool"), need["AimedPool"], "control: the scene's AimedPool is short")
	assert_lt(_pool(scene_sizes, "ForwardPool"), need["ForwardPool"], "control: the scene's ForwardPool is short")
	scene_sizes.free()


func test_fighter_pools_keep_their_scene_sizes_at_easy_and_normal() -> void:
	for level in [EASY, NORMAL]:
		var f := _spawn(FIGHTER, level)
		assert_eq(_pool(f, "AimedPool"), 20, "AimedPool at %s" % EnemyDifficulty.NAMES[level])
		assert_eq(_pool(f, "ForwardPool"), 8, "ForwardPool at %s" % EnemyDifficulty.NAMES[level])


func test_gatling_stream_pool_covers_the_tuned_period_at_very_hard() -> void:
	var g := _spawn(GATLING, VERY_HARD)
	var brain := g.get_node("Brain") as GatlingInterceptorBrain
	var need: int = GatlingInterceptor.difficulty_pool_sizes(g.config)["StreamPool"]
	assert_eq(need, 48, "12 rounds x ceil(5.83 s / 1.93 s)")
	assert_gte(_pool(g, "StreamPool"), need)
	assert_almost_eq(GatlingInterceptor.min_window_period_of(g.config), brain.min_window_period(), 1e-6, "the static period is the brain's")
	var scene := GATLING.instantiate()
	assert_lt(_pool(scene, "StreamPool"), need, "control: the scene's StreamPool is short")
	scene.free()
	for level in [EASY, NORMAL]:
		assert_eq(_pool(_spawn(GATLING, level), "StreamPool"), 36, "the scene size at %s" % EnemyDifficulty.NAMES[level])


func test_static_pool_formulas_equal_the_existing_rows_at_normal() -> void:
	var f := Fighter.difficulty_pool_sizes(load("res://assault/scenes/enemies/fighter/fighter_config.tres"))
	assert_eq(f["AimedPool"], 20, "test_fighter.gd:276")
	assert_eq(f["ForwardPool"], 7)
	var g := GatlingInterceptor.difficulty_pool_sizes(load("res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor_config.tres"))
	assert_eq(g["StreamPool"], 36, "test_gatling_interceptor.gd:208")
	# Without instancing: the lifetime comes off the round's scene state and equals what an instance reports.
	for pair in [[EnemyRounds.PULSE, 300.0], [EnemyRounds.SCATTER, 420.0], [EnemyRounds.GATLING_STREAM, 240.0]]:
		var bullet := (pair[0] as PackedScene).instantiate()
		var instanced: float = (bullet.get_node("ProjectileLifetime") as ProjectileLifetime).max_distance / pair[1]
		bullet.free()
		assert_almost_eq(EnemyRounds.lifetime_of(pair[0], pair[1]), instanced, 1e-6)


# --- the registry --------------------------------------------------------------------------------------------------------------

func _rule(rule_name: String) -> Dictionary:
	for rule in INEQUALITIES.rules():
		if rule["name"] == rule_name:
			return rule
	return {}


func test_fighter_cover_budget_is_registered_for_all_levels_and_holds_on_the_built_ship() -> void:
	var rule := _rule("fighter_cover_budget")
	assert_false(rule.is_empty(), "registered under exactly that name")
	assert_eq(rule["levels"], EnemyDifficulty.MASK_ALL)
	for level in ALL_LEVELS:
		var f := _spawn(load(rule["scene"]), level)
		assert_eq(INEQUALITIES.evaluate(rule, f), "", "holds at %s" % EnemyDifficulty.NAMES[level])
	# Boundary: a budget one tick short of the need is a message.
	var f2 := _spawn(FIGHTER, NORMAL)
	f2.config.cover_min_budget = f2.config.cover_pass_reserve + f2.config.cover_hold - 0.01
	assert_ne(INEQUALITIES.evaluate(rule, f2), "", "the rule is a real bound")


func test_gatling_assault_deferral_is_registered_normal_only_and_is_a_real_bound() -> void:
	var rule := _rule("gatling_assault_deferral")
	assert_false(rule.is_empty(), "registered under exactly that name")
	assert_eq(rule["levels"], EnemyDifficulty.bit(NORMAL), "NORMAL only")
	assert_false(str(rule["reason"]).is_empty())
	assert_string_contains(str(rule["reason"]), "route ship")
	for level in ALL_LEVELS:
		if EnemyDifficulty.bit(level) & int(rule["levels"]) != 0:
			assert_eq(INEQUALITIES.evaluate(rule, _spawn(load(rule["scene"]), level)), "", "holds at %s" % EnemyDifficulty.NAMES[level])
	# By hand at Easy (outside the mask): the window is 2.53 s, over the bound, so the rule returns a message.
	var message: String = INEQUALITIES.evaluate(rule, _spawn(GATLING, EASY))
	assert_string_contains(message, "gatling_assault_deferral")
	assert_string_contains(message, "2.53")
	# Hard and Very Hard have shorter windows and would hold, so the NORMAL-only mask is about Easy alone.
	assert_eq(INEQUALITIES.evaluate(rule, _spawn(GATLING, HARD)), "")
