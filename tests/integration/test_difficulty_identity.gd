## "HP identical across difficulties" (Phase 16 t3, epic plan docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md §2.5 / §4.3; task
## plan docs/plans/cmxzvsae600vppk2xiug053oh/3-plan.md), gated on BUILT entities and on the maps themselves.
##
## NOT characterization: an invariant over every enemy and every difficulty map, today's and every later phase's.
##
## 1. **Built-entity identity.** Every `assault/scenes/enemies/<dir>/<dir>.tscn` with a `BaseEnemy` root (a directory sweep, the
##    roster shape of `test_config_instance_isolation.gd`, so a new enemy is covered the day it lands; the four scenes whose `.tscn`
##    reassigns `config` included) is spawned with `difficulty_override` = each level. Every descendant `Health`, `EnemyModule`,
##    `ArmorPlate`, `EnemyShield` and `HitBox`, and every stored config field outside the merged maps, must equal the Normal
##    spawn's. A `BulletPool` is read as its set of distinct (round scene, damage) pairs and never walked into: pools grow at Hard
##    by design (t4 on), and a grown pool must not read as a change.
## 2. **Forbidden fields.** No production map (any `.gd` outside `addons/` and `tests/` declaring a Dictionary-valued
##    `DIFFICULTY_*` map constant) may tag a field matching `FORBIDDEN_FIELDS`, and its `EnemyDifficulty.map_issues()` must be
##    empty. `SettingsState.DIFFICULTY_VALUES` (t1, the saved names: an Array) shares the prefix and is not a map.
extends GutTest

const ENEMY_ROOT := "res://assault/scenes/enemies"
## 28 enemy scenes today; a sweep that finds fewer has broken and passes every assertion vacuously.
const MIN_SCENES := 28
const VARIANT_SCENES: Array[String] = ["hacker_disruptor", "heavy_emplacement", "pulsed_jammer", "sector_jammer"]
const OFF_NORMAL: Array[int] = [EnemyDifficulty.Level.EASY, EnemyDifficulty.Level.HARD, EnemyDifficulty.Level.VERY_HARD]

## Never a difficulty lever or value: the epic plan's "For every task" list, verbatim. `String.match()` whole-name globs: `*` is
## any run of characters, a pattern without `*` is an exact name (so `lock_seconds` does not forbid `pulse_lock_seconds`).
const FORBIDDEN_FIELDS: Array[String] = [
	"max_health", "*health*", "*_hp", "*damage*", "*speed*", "*radius*", "*range*", "shield_*", "repair_*", "lock_seconds",
	"*engage_seconds", "route_*", "*_life", "*lifetime*", "max_time", "warning_time", "threat_cost", "score_*", "counts_*",
	"hazard_*", "wreck_*", "mine_*", "gravity_bomb_*", "pursuit_lead", "pursuit_turn_rate", "stabilise_seconds", "max_live_*",
	"aimed_gap", "forward_gap", "stream_interval", "salvo_gap",
]

const SCAN_SKIP_DIRS: Array[String] = ["addons", "tests", ".godot", ".git", ".import"]
const FIXTURE_DIR := "res://tests/fixtures/difficulty"

var _map_const := RegEx.create_from_string("(?m)^const DIFFICULTY_(LEVERS|VALUES|FLOORS|CEILINGS)(_\\w+)?\\b")
var _auto_name := RegEx.create_from_string("@[^@/]+@[0-9]+")


func after_each() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.NORMAL)


# --- 1. built-entity identity --------------------------------------------------------------------------------------------------

func _roster() -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(ENEMY_ROOT)
	assert_not_null(dir, "cannot open %s" % ENEMY_ROOT)
	if dir == null:
		return found
	for sub in dir.get_directories():
		var path := "%s/%s/%s.tscn" % [ENEMY_ROOT, sub, sub]
		if ResourceLoader.exists(path):
			found.append(path)
	return found


## Spawns into its own throwaway container (`BulletPool` falls back to the grandparent; `ExplosionEffect` parents to the
## actor's parent). Null when the scene's root is not a `BaseEnemy`.
func _spawn(scene: PackedScene, level: int) -> BaseEnemy:
	var node := scene.instantiate()
	var e := node as BaseEnemy
	if e == null:
		node.free()
		return null
	e.difficulty_override = level
	var container := Node2D.new()
	add_child_autofree(container)
	container.add_child(e)
	return e


## Every HP / damage / shield number the entity was built with, plus its untuned config fields, by node path.
func _fingerprint(e: BaseEnemy) -> Dictionary:
	var fp := {}
	var cfg: Variant = e.get("config")
	if cfg is Resource and (cfg as Resource).get_script() != null:
		var script := (cfg as Resource).get_script() as Script
		var maps: Dictionary = EnemyDifficulty.merged_maps(script)
		for prop in script.get_script_property_list():
			var field := StringName(prop["name"])
			if not prop["usage"] & PROPERTY_USAGE_STORAGE:
				continue
			if (maps[&"levers"] as Dictionary).has(field) or (maps[&"values"] as Dictionary).has(field):
				continue
			fp["config:%s" % field] = (cfg as Resource).get(field)
	_walk(e, e, fp)
	return fp


func _walk(root: Node, node: Node, fp: Dictionary) -> void:
	for child in node.get_children():
		if child is BulletPool:
			_put(fp, root, child, "BulletPool", _pool_print(child as BulletPool))
			continue
		if child is Health:
			_put(fp, root, child, "Health", [(child as Health).max_health, (child as Health).current_health])
		elif child is EnemyModule:
			_put(fp, root, child, "EnemyModule", [(child as EnemyModule).max_health])
		elif child is ArmorPlate:
			_put(fp, root, child, "ArmorPlate", [(child as ArmorPlate).max_health])
		elif child is EnemyShield:
			var s := child as EnemyShield
			_put(fp, root, child, "EnemyShield", [s.capacity, s.regen_delay, s.regen_seconds, s.reboot_seconds])
		elif child is HitBox:
			_put(fp, root, child, "HitBox", [(child as HitBox).damage])
		_walk(root, child, fp)


## A pool as its sorted distinct "round scene | damage" pairs, whatever its size.
func _pool_print(pool: BulletPool) -> Array:
	var scene_path := pool.bullet_scene.resource_path if pool.bullet_scene != null else "<no scene>"
	var seen := {}
	for round_node in pool.get_children():
		for hit_box in _hit_boxes(round_node):
			seen["%s|%d" % [scene_path, hit_box.damage]] = true
	if seen.is_empty():
		seen["%s|-" % scene_path] = true
	var out := seen.keys()
	out.sort()
	return out


func _hit_boxes(node: Node) -> Array[HitBox]:
	var out: Array[HitBox] = []
	if node is HitBox:
		out.append(node as HitBox)
	for child in node.get_children():
		out.append_array(_hit_boxes(child))
	return out


## Keyed by the path from the root with engine-made `@Type@N` names normalised (their numbers are global counters); a collision
## after normalising gets `#2`, `#3`, ...
func _put(fp: Dictionary, root: Node, node: Node, kind: String, value: Variant) -> void:
	var key := "%s|%s" % [_auto_name.sub(str(root.get_path_to(node)), "@auto@", true), kind]
	var unique := key
	var n := 2
	while fp.has(unique):
		unique = "%s#%d" % [key, n]
		n += 1
	fp[unique] = value


func _diff(a: Dictionary, b: Dictionary) -> Array[String]:
	var keys: Array[String] = []
	for k in a:
		if not b.has(k) or typeof(a[k]) != typeof(b[k]) or a[k] != b[k]:
			keys.append(str(k))
	for k in b:
		if not a.has(k):
			keys.append(str(k))
	keys.sort()
	return keys


func test_every_enemy_keeps_hp_damage_and_untuned_fields() -> void:
	var roster := _roster()
	var names: Array[String] = []
	for path in roster:
		names.append(path.get_file().get_basename())
	for variant in VARIANT_SCENES:
		assert_has(names, variant, "the sweep covers %s, a scene whose .tscn reassigns config" % variant)
	var checked := 0
	for path in roster:
		var scene := load(path) as PackedScene
		var normal := _spawn(scene, EnemyDifficulty.Level.NORMAL)
		if normal == null:
			continue
		checked += 1
		assert_eq(normal.difficulty_level(), EnemyDifficulty.Level.NORMAL, path)
		var base := _fingerprint(normal)
		assert_gt(base.size(), 1, "%s: the fingerprint read nothing" % path)
		for level in OFF_NORMAL:
			var e := _spawn(scene, level)
			assert_eq(e.difficulty_level(), level, "%s spawned at %s" % [path, EnemyDifficulty.NAMES[level]])
			var diff := _diff(base, _fingerprint(e))
			assert_eq(diff.size(), 0, "%s at %s changed HP / damage / untuned fields: %s" % [
					path, EnemyDifficulty.NAMES[level], ", ".join(diff.slice(0, 12))])
	assert_gte(checked, MIN_SCENES, "the sweep found only %d BaseEnemy scenes" % checked)


func test_the_fingerprint_sees_a_change() -> void:
	var scene := load("%s/fighter/fighter.tscn" % ENEMY_ROOT) as PackedScene
	var a := _spawn(scene, EnemyDifficulty.Level.NORMAL)
	var b := _spawn(scene, EnemyDifficulty.Level.NORMAL)
	assert_eq(_diff(_fingerprint(a), _fingerprint(b)).size(), 0, "two Normal spawns read the same")
	b.health.max_health += 5
	var cfg := b.get("config") as Resource
	cfg.set(&"collision_damage", int(cfg.get(&"collision_damage")) + 1)
	var diff := _diff(_fingerprint(a), _fingerprint(b))
	assert_eq(diff.size(), 2, "the comparison sees exactly the changed HP and the changed untuned field: %s" % [diff])
	assert_has(diff, "Health|Health")
	assert_has(diff, "config:collision_damage")


# --- 2. forbidden fields -------------------------------------------------------------------------------------------------------

func _forbidden_hits(fields: Array) -> PackedStringArray:
	var hits := PackedStringArray()
	for field in fields:
		for pattern in FORBIDDEN_FIELDS:
			if String(field).match(pattern):
				hits.append("%s matches %s" % [field, pattern])
	return hits


## Every `.gd` under `root` (recursively, skipping `skip`) whose text declares a `DIFFICULTY_*` map-prefixed constant.
func _candidate_scripts(root: String, skip: Array[String]) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(root)
	if dir == null:
		return out
	for sub in dir.get_directories():
		if sub.begins_with(".") or skip.has(sub):
			continue
		out.append_array(_candidate_scripts(root.path_join(sub), skip))
	for file in dir.get_files():
		if file.ends_with(".gd"):
			var path := root.path_join(file)
			if _map_const.search(FileAccess.get_file_as_string(path)) != null:
				out.append(path)
	return out


## True when some script of the chain declares a map-prefixed constant that is a Dictionary: a tunable config or weapon script.
func _declares_a_map(script: Script) -> bool:
	var s := script
	while s != null:
		var consts := s.get_script_constant_map()
		for const_name in consts:
			if _map_const.search("const %s" % const_name) != null and consts[const_name] is Dictionary:
				return true
		s = s.get_base_script()
	return false


func test_no_production_map_tags_a_forbidden_field() -> void:
	for path in _candidate_scripts("res://", SCAN_SKIP_DIRS):
		var script := load(path) as Script
		assert_not_null(script, "%s does not load" % path)
		if script == null or not _declares_a_map(script):
			continue
		var maps: Dictionary = EnemyDifficulty.merged_maps(script)
		var fields: Array = (maps[&"levers"] as Dictionary).keys() + (maps[&"values"] as Dictionary).keys()
		assert_eq(_forbidden_hits(fields), PackedStringArray(), "%s tags a field difficulty must never change" % path)
		assert_eq(EnemyDifficulty.map_issues(script), PackedStringArray(), "%s has malformed difficulty maps" % path)
	# Vacuity guard: the same scanner finds the three fixture configs, and the fixture maps are tunable maps.
	var fixtures := _candidate_scripts(FIXTURE_DIR, [])
	assert_eq(fixtures.size(), 3, "the scanner finds every map-declaring fixture script: %s" % [fixtures])
	for path in fixtures:
		assert_true(_declares_a_map(load(path) as Script), "%s is read as a map-bearing script" % path)


func test_settings_state_names_list_is_not_a_map() -> void:
	var path := "res://global/autoloads/settings_state.gd"
	assert_has(_candidate_scripts("res://global/autoloads", []), path, "its DIFFICULTY_VALUES shares the map prefix")
	var script := load(path) as Script
	assert_false(_declares_a_map(script), "an Array of saved names is not a difficulty map")
	var maps: Dictionary = EnemyDifficulty.merged_maps(script)
	assert_eq((maps[&"values"] as Dictionary).size(), 0, "merged_maps() skips a non-Dictionary constant")


func test_forbidden_patterns_boundaries() -> void:
	assert_eq(FORBIDDEN_FIELDS.size(), 31, "the epic's list, all of it")
	for field in ["max_health", "aimed_speed", "rear_engage_seconds", "mine_warning", "engage_seconds", "salvo_gap"]:
		assert_gt(_forbidden_hits({StringName(field): &"cooldown"}.keys()).size(), 0, "%s must be rejected" % field)
	for field in ["pulse_lock_seconds", "turn_rate", "beam_track_rate", "wind_up_seconds", "fire_cooldown"]:
		assert_eq(_forbidden_hits([StringName(field)]), PackedStringArray(), "%s is allowed" % field)
