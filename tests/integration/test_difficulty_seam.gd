## The difficulty seam, the map merge, the applier and the pool hook (Phase 16 t3), on the two-level fixture under
## `tests/fixtures/difficulty/`. Plan: docs/plans/cmxzvsae600vppk2xiug053oh/3-plan.md (test plan table) after epic plan
## docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md §2.3 / §4.3.
##
## NOT characterization: this pins new code, so it asserts intent. The seam is `BaseEnemy.privatise_config()` +
## `_enter_tree()` (`assault/scenes/enemies/base_enemy.gd`); the merge and the applier are `EnemyDifficulty.merged_maps()` /
## `map_issues()` / `apply()` / `apply_to_object()` (`global/enemy_ai/enemy_difficulty.gd`).
##
## Every row that picks a level restores NORMAL in `after_each` (the suite is a Normal characterisation; the pre-run hook pins it).
## Expected numbers are written out by hand, never read back from `FACTORS`, so a changed factor table fails here on purpose.
extends GutTest

const FIXTURE: PackedScene = preload("res://tests/fixtures/difficulty/difficulty_fixture.tscn")
const VARIANT: PackedScene = preload("res://tests/fixtures/difficulty/difficulty_variant_fixture.tscn")
const FIXTURE_TRES := "res://tests/fixtures/difficulty/difficulty_fixture.tres"
const VARIANT_TRES := "res://tests/fixtures/difficulty/difficulty_fixture_variant.tres"
const BASE_SCRIPT: GDScript = preload("res://tests/fixtures/difficulty/difficulty_fixture_config.gd")
const SUB_SCRIPT: GDScript = preload("res://tests/fixtures/difficulty/difficulty_fixture_sub_config.gd")
const BROKEN_SCRIPT: GDScript = preload("res://tests/fixtures/difficulty/difficulty_broken_map_config.gd")
const SHIP_CONFIG_SCRIPT := "res://global/resources/ship_config.gd"
const INEQUALITIES: GDScript = preload("res://tests/helpers/difficulty_inequalities.gd")

const EASY := EnemyDifficulty.Level.EASY
const NORMAL := EnemyDifficulty.Level.NORMAL
const HARD := EnemyDifficulty.Level.HARD
const VERY_HARD := EnemyDifficulty.Level.VERY_HARD
const ALL_LEVELS: Array[int] = [EASY, NORMAL, HARD, VERY_HARD]


## A child that answers `finish_route` the way a `RouteFollower` does. Not named `Test*` (GUT would collect it).
class _RouteStub extends Node:
	func finish_route(_exit_dir := Vector2.ZERO, _exit_speed := 0.0) -> void:
		pass


func after_each() -> void:
	EnemyDifficulty.set_override(NORMAL)


# --- helpers -------------------------------------------------------------------------------------------------------------------

## A throwaway container per spawn: `BulletPool` falls back to its grandparent and `ExplosionEffect` parents to the actor's parent.
func _container() -> Node2D:
	var c := Node2D.new()
	add_child_autofree(c)
	return c


func _make(scene: PackedScene, override_level: int = -1) -> BaseEnemy:
	var e := scene.instantiate() as BaseEnemy
	e.difficulty_override = override_level
	return e


func _spawn(scene: PackedScene, override_level: int = -1) -> BaseEnemy:
	var e := _make(scene, override_level)
	_container().add_child(e)
	return e


func _cfg(e: Node) -> Resource:
	return e.get(&"config") as Resource


## Script-declared stored fields of a config, name -> value.
func _field_values(cfg: Resource) -> Dictionary:
	var out := {}
	for prop in cfg.get_script().get_script_property_list():
		if prop["usage"] & PROPERTY_USAGE_STORAGE:
			out[prop["name"]] = cfg.get(prop["name"])
	return out


func _assert_value(actual: Variant, expected: Variant, what: String) -> void:
	if expected is float:
		assert_almost_eq(float(actual), float(expected), 1e-5, what)
	else:
		assert_eq(actual, expected, what)


## Spawns the fixture once per level and checks every field of `table` ({field: [easy, normal, hard, very_hard]}).
func _assert_table(scene: PackedScene, table: Dictionary, levels: Array[int] = ALL_LEVELS) -> void:
	for level in levels:
		var e := _spawn(scene, level)
		assert_eq(e.difficulty_level(), level, "the spawn resolved the level it was given")
		var cfg := _cfg(e)
		for field: StringName in table:
			_assert_value(cfg.get(field), table[field][level], "%s at %s" % [field, EnemyDifficulty.NAMES[level]])


static func _synthetic_holds(entity: Object) -> String:
	return "" if entity != null else "no entity"


static func _synthetic_broken(_entity: Object) -> String:
	return "fire_cooldown 0.1 is below the 0.2 bound"


# --- the applier on the fixture ----------------------------------------------------------------------------------------------

func test_normal_writes_nothing() -> void:
	var e := _spawn(FIXTURE)
	var shipped := load(FIXTURE_TRES) as Resource
	assert_ne(_cfg(e), shipped, "the copy is private")
	assert_eq(_field_values(_cfg(e)), _field_values(shipped), "at Normal the private copy is value-identical to the shipped .tres")
	assert_eq(e.difficulty_level(), NORMAL)
	assert_eq((e.get(&"applied_levels") as Array).size(), 0, "_on_difficulty_applied is never called at Normal")
	assert_eq((e.get_node("FixturePool") as BulletPool).pool_size, 4, "the pool keeps its scene size")


func test_normal_apply_returns_before_reading_maps() -> void:
	var cfg: Resource = BROKEN_SCRIPT.new()
	var before := _field_values(cfg)
	EnemyDifficulty.apply(cfg, cfg.duplicate(), NORMAL)
	EnemyDifficulty.apply_to_object(cfg, NORMAL)
	assert_push_error_count(0, "Normal returns before reading the broken maps (the same config at Hard raises 10)")
	assert_eq(_field_values(cfg), before, "nothing written at Normal")


func test_each_category_scales_by_its_factor() -> void:
	_assert_table(FIXTURE, {
		&"notice_seconds": [1.4, 1.0, 0.8, 0.7],   # decision
		&"wind_up_seconds": [1.3, 1.0, 0.85, 0.8],  # telegraph
		&"fire_cooldown": [1.3, 1.0, 0.8, 0.75],    # cooldown
		&"sync_wait": [1.5, 1.0, 0.8, 0.8],         # coordination
		&"lead_time": [0.3, 0.5, 0.6, 0.6],         # lead
		&"aim_error_deg": [13.0, 10.0, 8.0, 8.0],   # spread
		&"turn_rate": [1.5, 2.0, 2.3, 2.4],         # guidance
		&"hold_min": [1.4, 1.0, 0.8, 0.7],          # a min / max pair keeps its order
		&"hold_max": [2.8, 2.0, 1.6, 1.4],
	})


func test_accuracy_knob() -> void:
	_assert_table(FIXTURE, {
		&"aim_accuracy": [0.25, 0.5, 0.65, 0.65],
		&"sharp_accuracy": [0.475, 0.95, 1.0, 1.0],
	})


func test_ints_round_and_never_reach_zero() -> void:
	_assert_table(FIXTURE, {
		&"volley_count": [1, 1, 1, 1],   # 0.75 at Very Hard rounds to 1, never 0
		&"pause_ticks": [7, 5, 4, 4],    # 6.5 -> 7, 4.0, 3.75 -> 4
		&"zero_count": [0, 0, 0, 0],     # the >= 1 rule only lifts a shipped >= 1
	})


func test_floors_hold_and_never_raise_a_short_value() -> void:
	_assert_table(FIXTURE, {
		&"short_telegraph": [0.39, 0.3, 0.255, 0.25],   # 0.24 at Very Hard -> the global 0.25
		&"tiny_telegraph": [0.26, 0.2, 0.2, 0.2],       # shipped below the global floor: never shortened
		&"quick_notice": [0.168, 0.12, 0.1, 0.1],       # the decision floor 0.1
		&"floored_cooldown": [2.6, 2.0, 1.8, 1.8],      # its own floor 1.8
		&"high_floor_cooldown": [0.65, 0.5, 0.5, 0.5],  # floor 0.8 above shipped 0.5: effective floor 0.5
	})


func test_ceilings_hold_and_never_lower_a_value() -> void:
	_assert_table(FIXTURE, {
		&"capped_lead": [0.6, 1.0, 1.1, 1.1],          # ceiling 1.1
		&"low_ceiling_lead": [0.9, 1.5, 1.5, 1.5],     # ceiling 1.0 below shipped 1.5: effective ceiling 1.5
	})


func test_untagged_and_shipconfig_fields_never_move() -> void:
	var e := _spawn(FIXTURE, VERY_HARD)
	var cfg := _cfg(e)
	var shipped := load(FIXTURE_TRES) as Resource
	for field: StringName in [&"untagged_seconds", &"max_health", &"collision_damage", &"threat_cost", &"score_value",
			&"hazard_margin"]:
		assert_eq(cfg.get(field), shipped.get(field), "%s is never tuned" % field)
	assert_almost_eq(float(cfg.get(&"fire_cooldown")), 0.75, 1e-5, "control: the tagged field did move")


func test_absolute_values_written_at_their_level() -> void:
	_assert_table(FIXTURE, {
		&"decoy_enabled": [false, false, false, true],
		&"extra_lock": [0.0, 0.0, 0.5, 1.0],
	})


func test_absolute_value_skipped_when_shipped_differs() -> void:
	_assert_table(VARIANT, {&"extra_lock": [1.5, 1.5, 1.5, 1.5]})


# --- the merge -----------------------------------------------------------------------------------------------------------------

func test_subclass_suffix_wins() -> void:
	var sub: Dictionary = EnemyDifficulty.merged_maps(SUB_SCRIPT)
	var base: Dictionary = EnemyDifficulty.merged_maps(BASE_SCRIPT)
	assert_eq(sub[&"levers"][&"flank_wait"], &"telegraph", "the leaf's DIFFICULTY_LEVERS_SUB re-categorises flank_wait")
	assert_eq(base[&"levers"][&"flank_wait"], &"coordination", "the base map alone says coordination")
	assert_false((base[&"levers"] as Dictionary).has(&"sub_hold"), "a base script never sees its subclass's map")
	assert_false((sub[&"levers"] as Dictionary).has(&"untagged_seconds"), "DIFFICULTY_LEVERSWEEP (no `_`) is not a map")
	_assert_table(FIXTURE, {&"flank_wait": [1.3, 1.0, 0.85, 0.8]}, [EASY, HARD])   # coordination would give 1.5 / 0.8


func test_subclass_added_field_is_tuned() -> void:
	_assert_table(FIXTURE, {&"sub_hold": [2.8, 2.0, 1.6, 1.4]}, [HARD])


func test_base_only_field_is_still_tuned() -> void:
	var sub: Dictionary = EnemyDifficulty.merged_maps(SUB_SCRIPT)
	assert_eq(sub[&"levers"][&"notice_seconds"], &"decision", "a base-only field survives the merge")
	assert_eq(sub[&"floors"][&"floored_cooldown"], 1.8, "floors merge too")
	assert_eq(sub[&"ceilings"][&"capped_lead"], 1.1, "ceilings merge too")
	assert_eq((sub[&"values"] as Dictionary).size(), 2, "values merge too")
	_assert_table(FIXTURE, {&"notice_seconds": [1.4, 1.0, 0.8, 0.7]}, [HARD])


func test_ship_config_declares_no_map() -> void:
	var ship_config := load(SHIP_CONFIG_SCRIPT) as Script
	var maps: Dictionary = EnemyDifficulty.merged_maps(ship_config)
	for kind: StringName in [&"levers", &"values", &"floors", &"ceilings"]:
		assert_eq((maps[kind] as Dictionary).size(), 0, "ShipConfig has no %s map: it would reach every config" % kind)
	for const_name in ship_config.get_script_constant_map():
		assert_false(String(const_name).begins_with("DIFFICULTY_"), "ShipConfig declares %s" % const_name)


func test_merged_maps_are_cached_and_read_only() -> void:
	var first: Dictionary = EnemyDifficulty.merged_maps(SUB_SCRIPT)
	var second: Dictionary = EnemyDifficulty.merged_maps(SUB_SCRIPT)
	assert_true(is_same(first, second), "cached per Script")
	assert_true(first.is_read_only(), "the merged result is read-only")
	for kind: StringName in [&"levers", &"values", &"floors", &"ceilings"]:
		assert_true((first[kind] as Dictionary).is_read_only(), "the %s map is read-only" % kind)
	var empty: Dictionary = EnemyDifficulty.merged_maps(null)
	assert_eq((empty[&"levers"] as Dictionary).size(), 0, "a null script has empty maps")


func test_apply_to_object_tunes_current_values() -> void:
	var obj: Resource = BASE_SCRIPT.new()
	EnemyDifficulty.apply_to_object(obj, NORMAL)
	assert_eq(obj.get(&"fire_cooldown"), 1.0, "Normal: untouched")
	EnemyDifficulty.apply_to_object(obj, HARD)
	assert_almost_eq(float(obj.get(&"fire_cooldown")), 0.8, 1e-5, "its own values serve as shipped")
	assert_almost_eq(float(obj.get(&"wind_up_seconds")), 0.85, 1e-5)
	assert_eq(obj.get(&"extra_lock"), 0.5, "values apply too")


# --- level resolution ----------------------------------------------------------------------------------------------------------

func test_override_beats_the_global() -> void:
	EnemyDifficulty.set_override(EASY)
	var e := _spawn(FIXTURE, HARD)
	assert_eq(e.difficulty_level(), HARD)
	assert_almost_eq(float(_cfg(e).get(&"fire_cooldown")), 0.8, 1e-5)


func test_the_global_applies_without_override() -> void:
	EnemyDifficulty.set_override(HARD)
	var e := _spawn(FIXTURE)
	assert_eq(e.difficulty_level(), HARD)
	assert_almost_eq(float(_cfg(e).get(&"fire_cooldown")), 0.8, 1e-5)


func test_normal_override_under_a_hard_global() -> void:
	EnemyDifficulty.set_override(HARD)
	var e := _spawn(FIXTURE, NORMAL)
	assert_eq(e.difficulty_level(), NORMAL, "a spawner's Normal stamp beats the game's Hard (t10a)")
	assert_eq(_cfg(e).get(&"fire_cooldown"), 1.0)
	assert_eq((e.get(&"applied_levels") as Array).size(), 0)


func test_finish_route_child_stays_normal() -> void:
	EnemyDifficulty.set_override(HARD)
	for override_level in [-1, HARD]:
		var e := _make(FIXTURE, override_level)
		e.add_child(_RouteStub.new())
		_container().add_child(e)
		assert_eq(e.difficulty_level(), NORMAL, "a route ship is always Normal (override %d)" % override_level)
		assert_eq(_cfg(e).get(&"fire_cooldown"), 1.0)
		assert_eq((e.get(&"applied_levels") as Array).size(), 0)


func test_real_route_follower_stays_normal() -> void:
	EnemyDifficulty.set_override(HARD)
	var route := EnemyRoute.new()
	var curve := Curve2D.new()
	curve.add_point(Vector2.ZERO)
	curve.add_point(Vector2(0.0, 100.0))
	route.curve = curve
	route.speed = 100.0
	var follower := RouteFollower.new()
	follower.route = route
	follower.origin_override = Vector2.ZERO   # no camera in this harness
	var e := _make(FIXTURE, HARD)
	e.add_child(follower)
	_container().add_child(e)
	follower.set_physics_process(false)
	assert_true(e.is_route_driven(), "the real follower took the ship")
	assert_eq(e.difficulty_level(), NORMAL, "found by finish_route, before the override and the global")
	assert_eq(_cfg(e).get(&"fire_cooldown"), 1.0)
	assert_eq((e.get(&"applied_levels") as Array).size(), 0)


func test_pre_add_child_write_survives() -> void:
	var e := _make(FIXTURE, HARD)
	_cfg(e).set(&"fire_cooldown", 5.0)
	_container().add_child(e)
	assert_eq(_cfg(e).get(&"fire_cooldown"), 5.0, "a spawner's write before add_child() wins (rule 1)")
	assert_almost_eq(float(_cfg(e).get(&"wind_up_seconds")), 0.85, 1e-5, "control: an unwritten field is tuned")


func test_reparent_does_not_reapply() -> void:
	var e := _spawn(FIXTURE, HARD)
	e.reparent(_container())
	assert_almost_eq(float(_cfg(e).get(&"fire_cooldown")), 0.8, 1e-5, "not 0.64: applied once")
	var applied := e.get(&"applied_levels") as Array
	assert_eq(applied.size(), 1)
	assert_eq(applied[0], HARD)


func test_shared_tres_unchanged_after_very_hard() -> void:
	var e := _spawn(FIXTURE, VERY_HARD)
	assert_almost_eq(float(_cfg(e).get(&"fire_cooldown")), 0.75, 1e-5, "control: the copy was tuned")
	var shared := load(FIXTURE_TRES) as Resource
	var from_disk := ResourceLoader.load(FIXTURE_TRES, "", ResourceLoader.CACHE_MODE_IGNORE) as Resource
	assert_eq(_field_values(shared), _field_values(from_disk), "the cached shared .tres still holds the file's values")
	assert_eq(shared.get(&"fire_cooldown"), 1.0)
	assert_eq(shared.get(&"wind_up_seconds"), 1.0)
	assert_eq(shared.get(&"decoy_enabled"), false)
	assert_eq(shared.get(&"extra_lock"), 0.0)


func test_difficulty_level_reports_the_applied_level() -> void:
	var e := _make(FIXTURE, VERY_HARD)
	assert_eq(e.difficulty_level(), NORMAL, "NORMAL until the first _enter_tree()")
	_container().add_child(e)
	assert_eq(e.difficulty_level(), VERY_HARD)


func test_out_of_range_override_is_normal() -> void:
	var e := _spawn(FIXTURE, 7)
	assert_push_error("difficulty_override")
	assert_eq(e.difficulty_level(), NORMAL)
	assert_eq(_cfg(e).get(&"fire_cooldown"), 1.0)
	assert_eq((e.get(&"applied_levels") as Array).size(), 0)


# --- the shipped capture -------------------------------------------------------------------------------------------------------

func test_variant_scene_capture() -> void:
	var hard := _spawn(VARIANT, HARD)
	assert_almost_eq(float(_cfg(hard).get(&"fire_cooldown")), 1.6, 1e-5,
			"2.0 x 0.8: the .tscn's variant .tres was captured as shipped (the script default would leave 2.0 by rule 1)")
	assert_eq((hard.get(&"_shipped_config") as Resource).resource_path, VARIANT_TRES)
	var normal := _spawn(VARIANT, NORMAL)
	assert_eq(_cfg(normal).get(&"fire_cooldown"), 2.0)
	var base := _spawn(FIXTURE, HARD)
	assert_almost_eq(float(_cfg(base).get(&"fire_cooldown")), 0.8, 1e-5, "control: the base fixture")


func test_unsaved_substitute_serves_as_shipped() -> void:
	var e := _make(FIXTURE, HARD)
	var substitute: Resource = SUB_SCRIPT.new()
	substitute.set(&"fire_cooldown", 3.0)
	e.set(&"config", substitute)
	_container().add_child(e)
	assert_almost_eq(float(_cfg(e).get(&"fire_cooldown")), 2.4, 1e-5,
			"3.0 x 0.8: an unsaved config's own values are shipped (a stale capture of the .tres would leave 3.0)")


func test_privatise_config_keeps_writes_on_a_variant_scene() -> void:
	var e := _make(VARIANT, HARD)
	e.privatise_config()
	_cfg(e).set(&"fire_cooldown", 5.0)
	_container().add_child(e)
	assert_eq(_cfg(e).get(&"fire_cooldown"), 5.0, "privatise_config() captured the variant, so the write survives")
	assert_almost_eq(float(_cfg(e).get(&"wind_up_seconds")), 0.85, 1e-5)
	# The recorded caveat: a copy made behind the seam's back makes the written value the shipped one.
	var c := _make(VARIANT, HARD)
	ShipConfig.privatise(c)
	_cfg(c).set(&"fire_cooldown", 5.0)
	_container().add_child(c)
	assert_almost_eq(float(_cfg(c).get(&"fire_cooldown")), 4.0, 1e-5, "ShipConfig.privatise(enemy): 5.0 x 0.8")


# --- the pool hook -------------------------------------------------------------------------------------------------------------

func test_pool_hook_sizes_and_never_shrinks() -> void:
	var expected := {EASY: 4, NORMAL: 4, HARD: 5, VERY_HARD: 5}   # formula ceil(3.5 / cooldown): 3, 4, 5, 5; never below 4
	for level: int in expected:
		var e := _spawn(FIXTURE, level)
		var pool := e.get_node("FixturePool") as BulletPool
		var size: int = expected[level]
		assert_eq(pool.pool_size, size, "pool_size at %s" % EnemyDifficulty.NAMES[level])
		assert_eq(pool.get_child_count(), size, "the pool built %d rounds at %s" % [size, EnemyDifficulty.NAMES[level]])
		for i in size:
			assert_not_null(pool.acquire(Vector2.ZERO), "round %d of %d at %s" % [i + 1, size, EnemyDifficulty.NAMES[level]])
		var applied := e.get(&"applied_levels") as Array
		if level == NORMAL:
			assert_eq(applied.size(), 0, "never called at Normal")
		else:
			assert_eq(applied.size(), 1, "called once at %s" % EnemyDifficulty.NAMES[level])
			assert_eq(applied[0], level)


# --- the inequality registry ---------------------------------------------------------------------------------------------------

## t3 pinned the registry empty; t4 registered the first rules (edit logged in DECISIONS Phase 16 t4), so this row now pins the shape.
func test_inequality_registry_is_a_typed_list_of_complete_rules() -> void:
	var rules: Array[Dictionary] = INEQUALITIES.rules()
	assert_true(rules.is_typed())
	for rule in rules:
		for key in ["name", "scene", "levels", "check", "reason"]:
			assert_true(rule.has(key), "%s has %s" % [rule.get("name"), key])


func test_evaluate_holding_rule() -> void:
	var rule := {"name": "synthetic_holds", "scene": "res://tests/fixtures/difficulty/difficulty_fixture.tscn",
			"levels": EnemyDifficulty.MASK_ALL, "check": Callable(get_script(), &"_synthetic_holds"), "reason": "t3 row"}
	var probe := Node.new()
	assert_eq(INEQUALITIES.evaluate(rule, probe), "")
	probe.free()


func test_evaluate_broken_rule() -> void:
	var rule := {"name": "synthetic_broken", "scene": "res://tests/fixtures/difficulty/difficulty_fixture.tscn",
			"levels": EnemyDifficulty.MASK_ALL, "check": Callable(get_script(), &"_synthetic_broken"), "reason": "t3 row"}
	var probe := Node.new()
	var message: String = INEQUALITIES.evaluate(rule, probe)
	probe.free()
	assert_string_contains(message, "synthetic_broken")
	assert_string_contains(message, "below the 0.2 bound")


func test_evaluate_rejects_a_lambda() -> void:
	var rule := {"name": "synthetic_lambda", "check": func(_e: Object) -> String: return ""}
	var probe := Node.new()
	assert_string_contains(INEQUALITIES.evaluate(rule, probe), "lambda")
	assert_string_contains(INEQUALITIES.evaluate({"name": "no_check"}, probe), "no valid check")
	probe.free()


# --- map validation (boundaries) -----------------------------------------------------------------------------------------------

func test_fixture_maps_are_clean() -> void:
	assert_eq(EnemyDifficulty.map_issues(BASE_SCRIPT), PackedStringArray(), "the base fixture's maps are clean")
	assert_eq(EnemyDifficulty.map_issues(SUB_SCRIPT), PackedStringArray(), "the leaf's merged maps are clean")


func test_broken_map_is_reported() -> void:
	var issues := EnemyDifficulty.map_issues(BROKEN_SCRIPT)
	var planted := [
		["not a Dictionary", "DIFFICULTY_CEILINGS_BAD"],
		["tagged twice", "dup_field"],
		["missing field", "no_such_field"],
		["not numeric", "bool_lever"],
		["unknown category", "sneeze_period"],
		["accuracy on a non-float", "int_accuracy"],
		["missing field", "no_such_value"],
		["not an Array of 4", "short_values"],
		["unsupported type", "label"],
		["entry type", "flag_values"],
		["in both levers and values", "both_field"],
		["floor on a non-lever", "untuned"],
		["bound is not a number", "ok_period"],
		["bound is not a number", "ok_lead"],
		["pair categories differ", "spread_min"],
		["pair floors unordered", "gap_min"],
		["pair ceilings unordered", "lead_min"],
	]
	assert_eq(issues.size(), planted.size(), "one line per planted defect:\n" + "\n".join(issues))
	for defect: Array in planted:
		var hits := 0
		for line in issues:
			if line.contains(defect[0]) and line.contains(defect[1]):
				hits += 1
		assert_eq(hits, 1, "exactly one '%s' line for %s" % [defect[0], defect[1]])


func test_broken_map_push_errors_at_runtime() -> void:
	var cfg: Resource = BROKEN_SCRIPT.new()
	EnemyDifficulty.apply(cfg, cfg.duplicate(), HARD)
	for field in ["no_such_value", "short_values", "label", "flag_values", "no_such_field", "bool_lever", "sneeze_period",
			"int_accuracy", "ok_period", "ok_lead"]:
		assert_push_error(field)
	assert_push_error_count(10, "exactly the runtime-guard rows of the plan's table")
	assert_almost_eq(float(cfg.get(&"clean_period")), 0.8, 1e-5, "the flawless lever is still tuned")
	assert_almost_eq(float(cfg.get(&"ok_period")), 0.8, 1e-5, "a bad floor is ignored, the field still scaled")
	assert_almost_eq(float(cfg.get(&"ok_lead")), 1.2, 1e-5, "a bad ceiling is ignored, the field still scaled")
	assert_almost_eq(float(cfg.get(&"dup_field")), 0.8, 1e-5, "tagged twice, tuned once")
	assert_almost_eq(float(cfg.get(&"both_field")), 0.5, 1e-5, "in both maps: the value applied")
	assert_eq(cfg.get(&"bool_lever"), false, "a bool lever is never written")
