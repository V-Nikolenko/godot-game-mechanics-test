## The difficulty roster gate (Phase 16 t13; epic plan docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md §2.16 / §4.14). It is what
## makes a NEW enemy, weapon, pool or inequality answer the difficulty question the day it lands.
##
## NOT characterization: invariants over every enemy and every difficulty map, today's and every later phase's.
##
## 1. Every `ShipConfig` subclass and every enemy scene's config has a difficulty map, or is on `EXEMPT` with a reason; every
##    enemy rocket / gun mount tags its cooldown, telegraph and lead exports.
## 2. Every category reaches a field; `levers` move one way from Easy to Very Hard; telegraphs keep their floors.
## 3. The Phase 7 mine warning rule holds at every difficulty, on the mines actually dropped.
## 4. No pool is smaller at Very Hard than at Normal; `tests/helpers/difficulty_pool_rules.gd` holds each resized family.
## 5. Every rule of `tests/helpers/difficulty_inequalities.gd` holds on its built scene at every level in its mask.
##
## Every check is a function that returns messages, so each has a synthetic case that proves it can fail.
extends GutTest

const INEQUALITIES: GDScript = preload("res://tests/helpers/difficulty_inequalities.gd")
const POOL_RULES: GDScript = preload("res://tests/helpers/difficulty_pool_rules.gd")

const ENEMY_ROOT := "res://assault/scenes/enemies"
const ROCKET_ROOT := "res://assault/scenes/projectiles/enemy_rockets"
const MOUNT_ROOT := "res://assault/scenes/enemies/defense_turret/mounts"
const SHIP_CONFIG: Script = preload("res://global/resources/ship_config.gd")
const FIXTURE: PackedScene = preload("res://tests/fixtures/difficulty/difficulty_fixture.tscn")
const BOMBER: PackedScene = preload("res://assault/scenes/enemies/bomber/bomber.tscn")
const MINE_LAYER: PackedScene = preload("res://assault/scenes/enemies/mine_layer/mine_layer.tscn")
const SNIPER: PackedScene = preload("res://assault/scenes/enemies/sniper/sniper.tscn")
const CORVETTE: PackedScene = preload("res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn")
const FORTRESS: PackedScene = preload("res://assault/scenes/enemies/space_fortress/space_fortress.tscn")
const DREADNOUGHT: PackedScene = preload("res://assault/scenes/enemies/dreadnought/dreadnought.tscn")

const EASY := EnemyDifficulty.Level.EASY
const NORMAL := EnemyDifficulty.Level.NORMAL
const HARD := EnemyDifficulty.Level.HARD
const VERY_HARD := EnemyDifficulty.Level.VERY_HARD
const ALL_LEVELS: Array[int] = [EASY, NORMAL, HARD, VERY_HARD]

## The enemy scenes, loaded once for the file (and held, so the tests after the first do not load them again).
var _scenes: Array[PackedScene] = []

## Config script -> why it has no difficulty map.
const EXEMPT: Dictionary = {
	"res://assault/scenes/enemies/bonus_drone/bonus_drone_config.gd": "a score target: it never attacks",
	"res://assault/scenes/enemies/salvage_drone/salvage_drone_config.gd": "the salvage event's target: it never attacks",
	"res://assault/scenes/enemies/jamming_structure/jamming_structure_config.gd": "its field cycle is a hazard: hazard difficulty is Phase 20",
	"res://assault/scenes/enemies/laser_emitter/laser_emitter_config.gd": "a fence post with no fields of its own: beam difficulty is Phase 20",
	"res://assault/scenes/enemies/power_source/power_source_config.gd": "it has no attack",
	"res://assault/scenes/enemies/shield_generator/shield_generator_config.gd": "it has no attack, and shield numbers are hit points",
}

## A weapon export difficulty must reach: its name says it is a cooldown, a telegraph or a prediction.
const WEAPON_EXPORTS: Array[String] = ["*cooldown*", "*charge*", "*telegraph*", "*lead*"]

## Categories whose value falls (or stays) from Easy to Very Hard; every other one rises.
const FALLING: Array[StringName] = [&"decision", &"telegraph", &"cooldown", &"coordination", &"spread"]

## The families that lay mines. A new enemy with a mine pool must be added here and to the warning rows.
const MINE_DROPPERS: Array[String] = [
	"res://assault/scenes/enemies/bomber/bomber.tscn",
	"res://assault/scenes/enemies/mine_layer/mine_layer.tscn",
]
## The Phase 7 warning rule's crossing player, px/s (test_enemy_mines.gd CROSSING_SPEED).
const CROSSING_SPEED := 440.0

## Epic plan §2.16: the rules that must exist, with the levels they bind at.
const NORMAL_ONLY_RULES: Array[String] = ["gatling_assault_deferral", "ram_assault_deferral", "corvette_assault_deferral"]
const ALL_LEVEL_RULES: Array[String] = [
	"fighter_cover_budget", "ram_worst_case", "ram_post_freeze", "ram_hard_brake", "pursuit_turn_radius", "rocket_launcher_speed",
	"dreadnought_broadside_cooldown", "dreadnought_ram_lane", "sniper_rail_pool", "fortress_ring_fits_period",
	"fortress_spoke_fits_period", "heavy_gunship_emergency_boost", "heavy_gunship_break_window",
]


func after_each() -> void:
	EnemyDifficulty.set_override(NORMAL)


# --- sweeps ----------------------------------------------------------------------------------------------------------------------

func _files(root: String, extension: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(root)
	assert_not_null(dir, "cannot open %s" % root)
	if dir == null:
		return out
	for sub in dir.get_directories():
		out.append_array(_files(root.path_join(sub), extension))
	for file in dir.get_files():
		if file.get_extension() == extension:
			out.append(root.path_join(file))
	return out


func _inherits(script: Script, base: Script) -> bool:
	var s := script
	while s != null:
		if s == base:
			return true
		s = s.get_base_script()
	return false


## Every `ShipConfig` subclass script under the enemy directory.
func _config_scripts() -> Array[Script]:
	var out: Array[Script] = []
	for path in _files(ENEMY_ROOT, "gd"):
		var script := load(path) as Script
		if script != null and script != SHIP_CONFIG and _inherits(script, SHIP_CONFIG):
			out.append(script)
	return out


## Every `TurretMount` / `EnemyRocket` script: by class name wherever it lives (the class list says who descends from whom, so
## nothing else is loaded), and by directory, with or without a class name.
func _weapon_scripts() -> Array[Script]:
	var classes := {}
	for entry in ProjectSettings.get_global_class_list():
		classes[String(entry["class"])] = entry
	var paths := {}
	for path in _files(MOUNT_ROOT, "gd") + _files(ROCKET_ROOT, "gd"):
		paths[path] = true
	for entry: Dictionary in classes.values():
		var name_ := String(entry["class"])
		while classes.has(name_) and name_ != "TurretMount" and name_ != "EnemyRocket":
			name_ = String(classes[name_]["base"])
		if name_ == "TurretMount" or name_ == "EnemyRocket":
			paths[String(entry["path"])] = true
	var out: Array[Script] = []
	for path: String in paths:
		var script := load(path) as Script
		if script != null and (_inherits(script, TurretMount) or _inherits(script, EnemyRocket)):
			out.append(script)
	return out


## The builder's own exclusion (`TurretMountBuilder.build()`): beam and ring mounts are not tuned.
func _is_excluded_mount(script: Script) -> bool:
	return _inherits(script, BeamTurretMount) or _inherits(script, PulseRingMount)


## Every scene under the enemy directory whose root is a `BaseEnemy`.
func _enemy_scenes() -> Array[PackedScene]:
	if _scenes.is_empty():
		for path in _files(ENEMY_ROOT, "tscn"):
			var scene := load(path) as PackedScene
			var node := scene.instantiate()
			if node is BaseEnemy:
				_scenes.append(scene)
			node.free()
	return _scenes


## A built, never-ticked enemy at `level`, alone in a container (pools fall back to the grandparent). `props` are written on its
## private config before it enters the tree, so the applier leaves them alone.
func _spawn(scene: PackedScene, level: int, props: Dictionary = {}) -> BaseEnemy:
	var container := Node2D.new()
	add_child_autofree(container)
	var e := scene.instantiate() as BaseEnemy
	e.difficulty_override = level
	for field: StringName in props:
		(e.get(&"config") as Resource).set(field, props[field])
	container.add_child(e)
	e.set_physics_process(false)
	return e


func _field_names(script: Script) -> Array[StringName]:
	var out: Array[StringName] = []
	for prop in script.get_script_property_list():
		if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and prop["usage"] & PROPERTY_USAGE_STORAGE:
			out.append(StringName(prop["name"]))
	return out


# --- completeness ----------------------------------------------------------------------------------------------------------------

func _config_issue(script: Script) -> String:
	if script == null:
		return "no config script"
	var maps: Dictionary = EnemyDifficulty.merged_maps(script)
	var mapped := not (maps[&"levers"] as Dictionary).is_empty() or not (maps[&"values"] as Dictionary).is_empty()
	var path := script.resource_path
	if EXEMPT.has(path):
		return "%s is on EXEMPT but has a map" % path if mapped else ""
	return "" if mapped else "%s has no difficulty map and no EXEMPT reason" % path


func _weapon_issues(script: Script) -> PackedStringArray:
	var out := PackedStringArray()
	var maps: Dictionary = EnemyDifficulty.merged_maps(script)
	for field in _field_names(script):
		for pattern in WEAPON_EXPORTS:
			if not String(field).match(pattern):
				continue
			if not (maps[&"levers"] as Dictionary).has(field) and not (maps[&"values"] as Dictionary).has(field):
				out.append("%s: export %s is in no difficulty map" % [script.resource_path, field])
			break
	return out


func test_every_enemy_config_has_a_map_or_a_reason_not_to() -> void:
	var scripts := _config_scripts()
	assert_gte(scripts.size(), 23, "the sweep found the configs")
	var paths: Array[String] = []
	for script in scripts:
		paths.append(script.resource_path)
		assert_eq(_config_issue(script), "")
	for path: String in EXEMPT:
		assert_has(paths, path, "EXEMPT names a config that exists")
		assert_false(String(EXEMPT[path]).is_empty(), "%s: an exemption needs a reason" % path)
	# A config that is not a subclass (or none at all) would slip past the script sweep: ask every enemy scene too.
	var scenes := _enemy_scenes()
	assert_gte(scenes.size(), 28, "the sweep found the enemy scenes")
	for scene in scenes:
		var node := scene.instantiate()
		var config: Variant = node.get(&"config")
		var script: Script = (config as Resource).get_script() if config is Resource else null
		assert_eq(_config_issue(script), "", scene.resource_path)
		node.free()
	# ShipConfig itself never declares a map: it would reach every config.
	for const_name: String in SHIP_CONFIG.get_script_constant_map():
		assert_false(const_name.begins_with("DIFFICULTY_"), "ShipConfig declares %s" % const_name)


func test_a_config_with_no_map_and_no_exemption_fails() -> void:
	assert_string_contains(_config_issue(SHIP_CONFIG), "no difficulty map")


func test_every_gun_mount_and_rocket_tags_its_timing_exports() -> void:
	var tuned: Array[String] = []
	var excluded: Array[String] = []
	for script in _weapon_scripts():
		var file := script.resource_path.get_file()
		if _is_excluded_mount(script):
			excluded.append(file)
			continue
		tuned.append(file)
		assert_eq(_weapon_issues(script), PackedStringArray())
	tuned.sort()
	excluded.sort()
	for file: String in ["enemy_rocket.gd", "turret_mount.gd", "burst_cannon_mount.gd", "rocket_battery_mount.gd", "torpedo_tube_mount.gd"]:
		assert_has(tuned, file)
	assert_eq(excluded, ["beam_turret_mount.gd", "pulse_ring_mount.gd", "sweep_beam_mount.gd"], "only beams and rings are left out")


func test_an_untagged_weapon_cooldown_fails() -> void:
	var script := GDScript.new()
	script.source_code = "extends TurretMount\n@export var rearm_cooldown_seconds: float = 1.0\n"
	assert_eq(script.reload(), OK)
	var issues := _weapon_issues(script)
	assert_eq(issues.size(), 1, "the inherited exports are tagged, the new one is not: %s" % [issues])
	assert_string_contains(" ".join(issues), "rearm_cooldown_seconds")


# --- category reach, direction, order and floors ---------------------------------------------------------------------------------

## Every (shipped object, four tuned copies) pair: each enemy config .tres (a script with none contributes its defaults), each
## rocket scene and each tuned mount scene, through the real applier. Each entry: {name, script, shipped, at: Array[Object]}.
func _tuned_subjects() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen := {}
	for path in _files(ENEMY_ROOT, "tres"):
		var res := load(path) as Resource
		if res == null or res.get_script() == null or not _inherits(res.get_script(), SHIP_CONFIG):
			continue
		seen[res.get_script()] = true
		out.append(_tuned_resource(path.get_file(), res))
	for script in _config_scripts():
		if not seen.has(script):
			out.append(_tuned_resource(script.resource_path.get_file(), script.new()))
	var scenes: Array[PackedScene] = []
	for path in _files(ROCKET_ROOT, "tscn"):
		scenes.append(load(path) as PackedScene)
	for variant: int in TurretMount.Variant.values():
		var scene := TurretMountScenes.scene_for(variant)
		if scene != null:
			scenes.append(scene)
	for scene in scenes:
		var copies: Array[Object] = []
		for level in ALL_LEVELS:
			var obj: Node = autofree(scene.instantiate())
			if not _is_excluded_mount(obj.get_script()):
				EnemyDifficulty.apply_to_object(obj, level)
				copies.append(obj)
		if not copies.is_empty():
			out.append({"name": scene.resource_path.get_file(), "script": copies[NORMAL].get_script(),
					"shipped": copies[NORMAL], "at": copies})
	return out


func _tuned_resource(subject: String, shipped: Resource) -> Dictionary:
	var copies: Array[Object] = []
	for level in ALL_LEVELS:
		var copy := shipped.duplicate()
		EnemyDifficulty.apply(copy, shipped, level)
		copies.append(copy)
	return {"name": subject, "script": shipped.get_script(), "shipped": shipped, "at": copies}


func _series(subject: Dictionary, field: StringName) -> Array[float]:
	var out: Array[float] = []
	for obj: Object in subject["at"]:
		out.append(float(obj.get(field)))
	return out


## `levers` only: `values` are absolute and many rise with difficulty on purpose. `series_of` is field -> the four values.
func _direction_issues(subject: String, levers: Dictionary, series_of: Callable) -> PackedStringArray:
	var out := PackedStringArray()
	for field: StringName in levers:
		var series: Array[float] = series_of.call(field)
		var sign_ := -1.0 if FALLING.has(StringName(levers[field])) else 1.0
		for level: int in [NORMAL, HARD, VERY_HARD]:
			if (series[level] - series[level - 1]) * sign_ < -1e-6:
				out.append("%s: %s (%s) goes the wrong way: %s" % [subject, field, levers[field], series])
				break
	return out


## `*_min <= *_max` (and `min_* <= max_*`) at every level, for levers and values alike.
func _order_issues(subject: String, fields: Array, names: Array[StringName], series_of: Callable) -> PackedStringArray:
	var out := PackedStringArray()
	for field: StringName in fields:
		var text := String(field)
		var low := &""
		var high := &""
		for side: Array in [["_min", "_max"], ["_max", "_min"]]:
			if text.ends_with(side[0]):
				var partner := StringName(text.trim_suffix(side[0]) + String(side[1]))
				if names.has(partner):
					low = field if side[0] == "_min" else partner
					high = partner if side[0] == "_min" else field
		if text.begins_with("min_") and names.has(StringName("max_" + text.trim_prefix("min_"))):
			low = field
			high = StringName("max_" + text.trim_prefix("min_"))
		if low == &"":
			continue
		var lows: Array[float] = series_of.call(low)
		var highs: Array[float] = series_of.call(high)
		for level in ALL_LEVELS:
			if lows[level] > highs[level] + 1e-6:
				out.append("%s: %s %.3f > %s %.3f at %s" % [subject, low, lows[level], high, highs[level], EnemyDifficulty.NAMES[level]])
	return out


## A telegraph never drops under min(shipped, max(0.25 s, its own floor)).
func _floor_issues(subject: String, maps: Dictionary, shipped: Object, series_of: Callable) -> PackedStringArray:
	var out := PackedStringArray()
	var levers: Dictionary = maps[&"levers"]
	for field: StringName in levers:
		if StringName(levers[field]) != &"telegraph":
			continue
		var floor_at := minf(float(shipped.get(field)), maxf(0.25, float((maps[&"floors"] as Dictionary).get(field, 0.0))))
		var series: Array[float] = series_of.call(field)
		for level in ALL_LEVELS:
			if series[level] < floor_at - 1e-6:
				out.append("%s: %s %.3f s is under its %.3f s floor at %s" % [subject, field, series[level], floor_at, EnemyDifficulty.NAMES[level]])
	return out


func test_every_lever_moves_one_way_stays_ordered_and_keeps_its_telegraph_floor() -> void:
	var levers_read := 0
	for subject in _tuned_subjects():
		var script: Script = subject["script"]
		var maps: Dictionary = EnemyDifficulty.merged_maps(script)
		var levers: Dictionary = maps[&"levers"]
		var series_of := func(field: StringName) -> Array[float]: return _series(subject, field)
		levers_read += levers.size()
		assert_eq(_direction_issues(subject["name"], levers, series_of), PackedStringArray())
		var tagged: Array = levers.keys() + (maps[&"values"] as Dictionary).keys()
		assert_eq(_order_issues(subject["name"], tagged, _field_names(script), series_of), PackedStringArray())
		assert_eq(_floor_issues(subject["name"], maps, subject["shipped"], series_of), PackedStringArray())
	assert_gt(levers_read, 80, "the sweep read the maps")


func test_the_direction_order_and_floor_checks_can_fail() -> void:
	var series := func(values: Array[float]) -> Callable:
		return func(_field: StringName) -> Array[float]: return values
	var bumpy: Array[float] = [1.3, 1.0, 1.2, 0.8]
	assert_eq(_direction_issues("synthetic", {&"wait": &"cooldown"}, series.call(bumpy)).size(), 1, "a cooldown that rises on Hard")
	assert_eq(_direction_issues("synthetic", {&"lead": &"lead"}, series.call(bumpy)).size(), 1, "a lead that falls on Normal")
	# A `values` map may rise: only levers are checked.
	var rising: Array[float] = [1.0, 2.0, 3.0, 4.0]
	assert_eq(_direction_issues("synthetic", {}, series.call(rising)), PackedStringArray())
	assert_eq(_direction_issues("synthetic", {&"wait": &"cooldown"}, series.call(rising)).size(), 1, "control: as a lever it fails")

	var pair := func(field: StringName) -> Array[float]:
		var lows: Array[float] = [1.0, 1.0, 1.0, 2.5]
		var highs: Array[float] = [2.0, 2.0, 2.0, 2.0]
		return lows if String(field).contains("min") else highs
	var names: Array[StringName] = [&"wait_min", &"wait_max", &"min_gap", &"max_gap"]
	assert_eq(_order_issues("synthetic", [&"wait_max"], names, pair).size(), 1, "wait_min passes wait_max at Very Hard")
	assert_eq(_order_issues("synthetic", [&"min_gap"], names, pair).size(), 1, "min_gap passes max_gap at Very Hard")

	var shipped := SniperConfig.new()
	var short: Array[float] = [1.3, 1.3, 1.1, 0.9]
	var maps := {&"levers": {&"aim_seconds": &"telegraph"}, &"floors": {&"aim_seconds": 1.0}}
	assert_eq(_floor_issues("synthetic", maps, shipped, series.call(short)).size(), 1, "0.9 s is under the 1.0 s floor")


func test_the_sniper_lock_never_shortens() -> void:
	for level in ALL_LEVELS:
		assert_eq((_spawn(SNIPER, level).get(&"config") as SniperConfig).lock_seconds, 0.5, EnemyDifficulty.NAMES[level])


func _missing_categories(used: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for category: StringName in EnemyDifficulty.FACTORS.keys() + [EnemyDifficulty.ACCURACY]:
		if not used.has(category):
			out.append(category)
	return out


func test_every_category_reaches_a_field() -> void:
	var used: Array = []
	var guidance: Array[String] = []
	for script in _config_scripts() + _weapon_scripts():
		var levers: Dictionary = EnemyDifficulty.merged_maps(script)[&"levers"]
		for field: StringName in levers:
			used.append(StringName(levers[field]))
			if StringName(levers[field]) == &"guidance":
				guidance.append("%s:%s" % [script.resource_path.get_file(), field])
	assert_eq(_missing_categories(used), [] as Array[StringName])
	assert_eq(guidance, ["enemy_rocket.gd:turn_rate"] as Array[String], "guidance steers rockets and nothing else")
	assert_eq(_missing_categories(used.filter(func(c: StringName) -> bool: return c != &"spread")), [&"spread"] as Array[StringName],
			"control: a category no field uses is reported")


# --- the mine warning rule -------------------------------------------------------------------------------------------------------

## The Phase 7 rule on a mine as it was dropped: (trigger + effect) / warning >= 440 + its own speed.
func _warning_issue(mine: EnemyOrdnance) -> String:
	var effect := mine.blast_radius
	var own := 0.0
	var proximity := mine as EnemyMine
	if proximity != null:
		if mine.blast_damage <= 0:
			effect = proximity.emp_radius
		if proximity.variant == EnemyMine.Variant.HOMING:
			own = proximity.home_speed
		elif proximity.variant == EnemyMine.Variant.DRIFTING:
			own = proximity.drift_speed
	var reach := (mine.trigger_radius + effect) / mine.warning_time
	if reach >= CROSSING_SPEED + own:
		return ""
	return "(%.0f + %.0f) / %.3f = %.0f px/s is under %.0f" % [mine.trigger_radius, effect, mine.warning_time, reach, CROSSING_SPEED + own]


func _bomber_mine(level: int, props: Dictionary = {}) -> EnemyOrdnance:
	var bomber := _spawn(BOMBER, level, props) as Bomber
	var mine := bomber.drop(EnemyOrdnance.Kind.MINE, Vector2.DOWN, 0.0, Vector2.ZERO)
	assert_not_null(mine, "the bomber dropped a mine")
	mine.process_mode = Node.PROCESS_MODE_DISABLED
	assert_eq(mine.warning_time, bomber.config.mine_warning, "the drop writes the warning from the private config")
	return mine


func test_every_dropped_mine_passes_the_warning_rule_at_every_difficulty() -> void:
	for level in ALL_LEVELS:
		var at: StringName = EnemyDifficulty.NAMES[level]
		assert_eq(_warning_issue(_bomber_mine(level)), "", "bomber at %s" % at)
		var layer := _spawn(MINE_LAYER, level) as MineLayer
		var dropped := 0
		for variant: int in EnemyMine.Variant.values():
			if layer.get_node_or_null(String(EnemyMine.Variant.keys()[variant]).capitalize() + "Pool") == null:
				continue
			var mine := layer.drop_mine(variant, Vector2(0.0, 100.0))
			assert_not_null(mine, "the layer dropped variant %d" % variant)
			if mine == null:
				continue
			mine.process_mode = Node.PROCESS_MODE_DISABLED
			dropped += 1
			assert_eq(mine.variant, variant)
			assert_eq(_warning_issue(mine), "", "mine layer %s at %s" % [EnemyMine.Variant.keys()[variant], at])
		assert_gte(dropped, 2, "the layer's pools were swept")


func test_a_warning_that_grew_on_easy_fails_the_rule() -> void:
	var shipped := (_spawn(BOMBER, NORMAL).get(&"config") as BomberConfig).mine_warning
	var eased: float = shipped * float(EnemyDifficulty.FACTORS[&"telegraph"][EASY])
	assert_ne(_warning_issue(_bomber_mine(EASY, {&"mine_warning": eased})), "", "a %.3f s warning catches a crossing player" % eased)


# --- pools -----------------------------------------------------------------------------------------------------------------------

## Every `BulletPool` the built enemy holds, scene-authored and code-built, as node path -> pool.
func _pools(node: Node, root: Node, out: Dictionary) -> Dictionary:
	for child in node.get_children():
		if child is BulletPool:
			out[String(root.get_path_to(child))] = child
		else:
			_pools(child, root, out)
	return out


func _shrunk(normal: Dictionary, hardest: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for path: String in normal:
		if not hardest.has(path):
			out.append("%s is missing" % path)
		elif hardest[path] < normal[path]:
			out.append("%s holds %d, %d at Normal" % [path, hardest[path], normal[path]])
	return out


func _sizes(pools: Dictionary) -> Dictionary:
	var out := {}
	for path: String in pools:
		out[path] = (pools[path] as BulletPool).pool_size
	return out


## The scene-authored pools of `e` (those its .tscn declares) that neither `POOL_RULES.rules()` nor `POOL_EXEMPT` accounts for,
## when its config tags a `cooldown` or `decision` field.
func _unaccounted_pools(scene_path: String, e: BaseEnemy) -> Array[String]:
	var out: Array[String] = []
	var levers: Dictionary = EnemyDifficulty.merged_maps((e.get(&"config") as Resource).get_script())[&"levers"]
	if not levers.values().has(&"cooldown") and not levers.values().has(&"decision"):
		return out
	var registered: Array[String] = []
	for rule in POOL_RULES.rules():
		if rule["scene"] == scene_path:
			registered.append(rule["pool"])
	var pools := _pools(e, e, {})
	for path: String in pools:
		# A node a .tscn declares (inherited scenes included) has an owner; a pool built in code has none.
		if (pools[path] as Node).owner == null:
			continue
		if not registered.has(path) and not POOL_RULES.POOL_EXEMPT.has("%s::%s" % [scene_path, path]):
			out.append(path)
	return out


func test_no_pool_shrinks_and_every_tuned_family_is_registered_or_exempt() -> void:
	var seen := {}
	var droppers: Array[String] = []
	for scene in _enemy_scenes():
		var path := scene.resource_path
		var hardest := _spawn(scene, VERY_HARD)
		var pools := _pools(hardest, hardest, {})
		if pools.is_empty():
			continue
		assert_eq(_shrunk(_sizes(_pools_at(scene, NORMAL)), _sizes(pools)), PackedStringArray(), "%s at very_hard" % path)
		assert_eq(_unaccounted_pools(path, hardest), [] as Array[String],
				"%s: register these pools in difficulty_pool_rules.gd or give a POOL_EXEMPT reason" % path)
		for pool_path: String in pools:
			seen["%s::%s" % [path, pool_path]] = true
			var round_scene := (pools[pool_path] as BulletPool).bullet_scene
			var probe: Node = autofree(round_scene.instantiate())
			var lays_mines := probe is EnemyOrdnance and (probe as EnemyOrdnance).kind == EnemyOrdnance.Kind.MINE
			if lays_mines and not droppers.has(path):
				droppers.append(path)
	droppers.sort()
	assert_eq(droppers, MINE_DROPPERS, "every family with a mine pool is in the warning rows")
	for key: String in POOL_RULES.POOL_EXEMPT:
		assert_true(seen.has(key), "POOL_EXEMPT names a pool that exists: %s" % key)
		assert_false(String(POOL_RULES.POOL_EXEMPT[key]).is_empty(), "%s needs a reason" % key)


func _pools_at(scene: PackedScene, level: int) -> Dictionary:
	var e := _spawn(scene, level)
	return _pools(e, e, {})


func test_every_registered_pool_holds_its_formula_at_very_hard() -> void:
	var built := {}  # scene path -> the enemy at Very Hard
	var needs_growth := 0
	for rule in POOL_RULES.rules():
		var path: String = rule["scene"]
		if not built.has(path):
			built[path] = _spawn(load(path), VERY_HARD)
			var registered: Array = POOL_RULES.rules().filter(func(r: Dictionary) -> bool: return r["scene"] == path) \
					.map(func(r: Dictionary) -> String: return r["pool"])
			var formula: Array = (rule["sizes"] as Callable).call(built[path].get(&"config")).keys()
			registered.sort()
			formula.sort()
			assert_eq(registered, formula, "%s: one row per pool the formula sizes" % path)
		var e: BaseEnemy = built[path]
		var need: int = (rule["sizes"] as Callable).call(e.get(&"config"))[rule["pool"]]
		var pool := e.get_node_or_null(rule["pool"]) as BulletPool
		assert_not_null(pool, "%s has no %s" % [path, rule["pool"]])
		if pool == null:
			continue
		assert_gte(pool.pool_size, need, "%s %s at very_hard" % [path, rule["pool"]])
		if need > (_pools_at(load(path), NORMAL)[rule["pool"]] as BulletPool).pool_size:
			needs_growth += 1
	assert_gt(needs_growth, 0, "control: some Normal pools would be too small at Very Hard")


func test_the_pool_checks_can_fail() -> void:
	assert_eq(_shrunk({"A": 4, "B": 2}, {"A": 3}).size(), 2, "a smaller pool and a missing one are both reported")
	# The fixture enemy has a cooldown-tagged config and a scene pool, and is in neither list.
	var e := _spawn(FIXTURE, VERY_HARD)
	assert_eq(_unaccounted_pools(FIXTURE.resource_path, e), ["FixturePool"] as Array[String])


# --- the fairness inequalities ---------------------------------------------------------------------------------------------------

## Every rule on its scene built at every level in its mask (one spawn per scene and level); the messages of those that fail.
func _sweep(rules: Array[Dictionary]) -> PackedStringArray:
	var out := PackedStringArray()
	var built := {}
	for rule in rules:
		for level in ALL_LEVELS:
			if int(rule["levels"]) & EnemyDifficulty.bit(level) == 0:
				continue
			var key := "%s@%d" % [rule["scene"], level]
			if not built.has(key):
				built[key] = _spawn(load(rule["scene"]), level)
			var message: String = INEQUALITIES.evaluate(rule, built[key])
			if message != "":
				out.append("%s: %s" % [EnemyDifficulty.NAMES[level], message])
	return out


func _rules_by_name() -> Dictionary:
	var out := {}
	for rule in INEQUALITIES.rules():
		assert_false(out.has(rule["name"]), "one rule named %s" % rule["name"])
		out[rule["name"]] = rule
	return out


func test_the_named_rules_exist_with_their_levels() -> void:
	var rules := _rules_by_name()
	for rule_name: String in ALL_LEVEL_RULES + NORMAL_ONLY_RULES:
		assert_has(rules, rule_name)
		if not rules.has(rule_name):
			continue
		var mask := EnemyDifficulty.bit(NORMAL) if NORMAL_ONLY_RULES.has(rule_name) else EnemyDifficulty.MASK_ALL
		assert_eq(rules[rule_name]["levels"], mask, rule_name)
	for rule_name: String in rules:
		assert_ne(int(rules[rule_name]["levels"]) & EnemyDifficulty.MASK_ALL, 0, "%s binds somewhere" % rule_name)


func test_every_inequality_holds_at_every_level_in_its_mask() -> void:
	assert_eq(_sweep(INEQUALITIES.rules()), PackedStringArray())


static func _check_fixture_cooldown(entity: Object) -> String:
	var seconds := float((entity.get(&"config") as Resource).get(&"fire_cooldown"))
	return "" if seconds >= 0.9 else "fire_cooldown %.3f s is under 0.9 s" % seconds


static func _fixture_rules() -> Array[Dictionary]:
	return [{"name": "fixture_cooldown", "scene": "res://tests/fixtures/difficulty/difficulty_fixture.tscn",
			"levels": EnemyDifficulty.MASK_ALL, "check": _check_fixture_cooldown, "reason": "synthetic"}]


func test_a_rule_broken_off_normal_is_reported_at_that_level_only() -> void:
	var messages := _sweep(_fixture_rules())
	assert_eq(messages.size(), 2, "%s" % [messages])
	assert_string_contains(" ".join(messages), "hard: fixture_cooldown")
	for message in messages:
		assert_false(message.begins_with("normal") or message.begins_with("easy"), message)


func test_the_rules_fail_with_their_ceiling_or_floor_removed() -> void:
	var rules := _rules_by_name()
	var turn_factor := float(EnemyDifficulty.FACTORS[&"guidance"][HARD])
	var tight := _spawn(CORVETTE, NORMAL) as MissileCorvette
	for rocket in tight.get_node(^"PursuitPool").get_children():
		var authored := rocket.get(&"_authored") as Dictionary
		authored[&"turn_rate"] = float(authored[&"turn_rate"]) * turn_factor  # 1.84 rad/s: a 239 px radius
	assert_string_contains(INEQUALITIES.evaluate(rules["pursuit_turn_radius"], tight), "radius")

	var telegraph := float(EnemyDifficulty.FACTORS[&"telegraph"][VERY_HARD])
	var cooldown := float(EnemyDifficulty.FACTORS[&"cooldown"][VERY_HARD])
	var wind_up := (_spawn(DREADNOUGHT, NORMAL).get(&"config") as DreadnoughtConfig).ram_wind_up_seconds * telegraph  # 0.96
	var rammer := _spawn(DREADNOUGHT, VERY_HARD, {&"ram_wind_up_seconds": wind_up})
	assert_string_contains(INEQUALITIES.evaluate(rules["dreadnought_ram_lane"], rammer), "frozen lane")

	var period := (_spawn(FORTRESS, NORMAL).get(&"config") as SpaceFortressConfig).critical_ring_period * cooldown  # 2.625
	var ringer := _spawn(FORTRESS, VERY_HARD, {&"critical_ring_period": period})
	assert_string_contains(INEQUALITIES.evaluate(rules["fortress_ring_fits_period"], ringer), "critical_ring_period")
