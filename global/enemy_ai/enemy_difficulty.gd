@tool
class_name EnemyDifficulty
extends RefCounted
## The enemy difficulty value (Phase 16): which of Easy / Normal / Hard / Very Hard the game is
## running at, and the one table of factors the tuning reads. Static only.
##
## Difficulty changes how enemies behave (decision speed, telegraph length, cooldowns, aim,
## squad coordination, extra branches), never how much damage they take or deal.
##
## The level comes from, in order: an override held in `Engine` metadata (tests and tools), the
## `SettingsState` store found through the tree root, else NORMAL. The override is Engine
## metadata, never a `static var`, so a script reload cannot reset it. The store is found
## through the root, never by the autoload's global name: layout code is `@tool` and runs in the
## editor, where autoloads are not instanced.
##
## Every number in FACTORS is a judgement; none was play-tested.
##
## Below FACTORS: the per-config maps, their merge (`merged_maps()`), their validator (`map_issues()`) and the applier (`apply()`,
## `apply_to_object()`) that `BaseEnemy`'s difficulty seam calls once per enemy (Phase 16 t3;
## docs/architecture/modules/global_enemy_ai.md -> "Enemy difficulty").

## Append-only: the value is saved by name, the bit is used in layout masks.
enum Level { EASY, NORMAL, HARD, VERY_HARD }

const NAMES: Array[StringName] = [&"easy", &"normal", &"hard", &"very_hard"]

## Every level's bit set (bit = 1 << level).
const MASK_ALL := 15

const OVERRIDE_META := &"enemy_difficulty_override"

## Multipliers per category, indexed by Level (Easy, Normal, Hard, Very Hard). The `accuracy`
## category is not a multiplier: it is the TargetInfo knob (x 0.5 on Easy, + 0.15 on Hard and
## Very Hard, clamped 0..1) and is applied by the tuner.
const FACTORS := {
	&"decision": [1.4, 1.0, 0.8, 0.7],
	&"telegraph": [1.3, 1.0, 0.85, 0.8],
	&"cooldown": [1.3, 1.0, 0.8, 0.75],
	&"coordination": [1.5, 1.0, 0.8, 0.8],
	&"lead": [0.6, 1.0, 1.2, 1.2],
	&"spread": [1.3, 1.0, 0.8, 0.8],
	&"guidance": [0.75, 1.0, 1.15, 1.2],
}

## The Open Space `EncounterDirector`'s numbers per level (Phase 16 t9). At NORMAL the director reads its own exports and consts,
## never these. `budget` multiplies `difficulty_budget` and `reinforcement_allowance` (rounded), `interval` the drawn seconds
## between dynamic encounters; `first_dynamic` is seconds.
const DIRECTOR := {
	&"budget": [0.67, 1.0, 1.25, 1.5],
	&"interval": [1.3, 1.0, 0.85, 0.75],
	&"first_dynamic": [60.0, 45.0, 40.0, 35.0],
}

## Each new encounter's `SquadComms` values per level; NORMAL keeps the channel's own defaults.
const COMMS := {
	&"react_cooldown": [4.5, 3.0, 2.4, 2.4],
	&"claim_slots": [1, 2, 2, 2],
}


## The level in force: the override if set, else the saved setting, else NORMAL.
static func current() -> int:
	var forced := override_level()
	if forced >= 0:
		return forced
	var loop := Engine.get_main_loop()
	if not loop is SceneTree:
		return Level.NORMAL
	var root := (loop as SceneTree).root
	if root == null:
		return Level.NORMAL
	var store := root.get_node_or_null(^"SettingsState")
	if store == null or not store.has_method(&"get_difficulty"):
		return Level.NORMAL
	return level_of(store.call(&"get_difficulty"))


## The level of the ship carrying a weapon (Phase 16 t7), found by duck typing (`difficulty_level()`, every `BaseEnemy`; a route ship
## answers NORMAL). NORMAL for no host or a host that does not answer (a test rig).
static func host_level(host: Object) -> int:
	if host == null or not is_instance_valid(host) or not host.has_method(&"difficulty_level"):
		return Level.NORMAL
	return host.call(&"difficulty_level")


static func set_override(level: int) -> void:
	Engine.set_meta(OVERRIDE_META, level)


static func clear_override() -> void:
	if Engine.has_meta(OVERRIDE_META):
		Engine.remove_meta(OVERRIDE_META)


## The forced level, or -1 when none is set.
static func override_level() -> int:
	return Engine.get_meta(OVERRIDE_META, -1)


## A level's index from its saved name; an unknown name is NORMAL.
static func level_of(level_name: StringName) -> int:
	var i := NAMES.find(level_name)
	return Level.NORMAL if i < 0 else i


static func bit(level: int) -> int:
	return 1 << level


# --- The per-config maps (Phase 16 t3, plan §2.3) -----------------------------------------------------------------------------
#
# A config (or weapon) script tags its tunable fields with constants: DIFFICULTY_LEVERS { field: category },
# DIFFICULTY_VALUES { field: [easy, normal, hard, very_hard] }, DIFFICULTY_FLOORS / DIFFICULTY_CEILINGS { field: number }.
# GDScript 4 rejects a subclass constant named like its parent's, so a subclass adds a suffixed one (DIFFICULTY_LEVERS_BURST_CANNON).
# ShipConfig never declares a map: it would reach every config.

## Map kind -> constant-name prefix. A constant belongs to a kind when its name is the prefix or starts with `<prefix>_`.
const MAP_PREFIXES := {
	&"levers": "DIFFICULTY_LEVERS",
	&"values": "DIFFICULTY_VALUES",
	&"floors": "DIFFICULTY_FLOORS",
	&"ceilings": "DIFFICULTY_CEILINGS",
}

## The TargetInfo accuracy knob's category: not a FACTORS row but a formula (x 0.5 on Easy, + 0.15 on Hard / Very Hard, 0..1).
const ACCURACY := &"accuracy"
const ACCURACY_EASY_FACTOR := 0.5
const ACCURACY_HARD_BONUS := 0.15

## Floors every field of the category keeps (seconds), whatever its own map says; never above the field's shipped value.
const GLOBAL_FLOORS := {
	&"telegraph": 0.25,
	&"decision": 0.1,
}

## Script -> {"maps": the read-only merged maps, "types": {field: Variant.Type}}. A reset only costs a recompute. Not used in the
## editor, where a script reload keeps the Script object and changes its constants.
static var _cache: Dictionary = {}


## The four maps of `script`, merged from the base script to the leaf (a later script wins per field), with StringName field
## keys: `{levers, values, floors, ceilings}`. Read-only and cached: never write to it. Empty maps for a null script.
static func merged_maps(script: Script) -> Dictionary:
	return _entry(script)["maps"]


## Every defect of `script`'s maps, one line each (empty = clean). Pure: no push_error. The gate's map sweep and t13 call it; every
## defect `apply()` push_errors on is also a line here, so a clean script never errors at runtime.
static func map_issues(script: Script) -> PackedStringArray:
	var issues := PackedStringArray()
	if script == null:
		return issues
	var chain := _chain(script)
	var where := _script_label(script)
	# Constant-level defects, per script of the chain.
	for s in chain:
		var tagged := {}
		var consts := s.get_script_constant_map()
		for const_key: Variant in consts:
			var const_name := String(const_key)
			var kind := _kind_of(const_name)
			if kind == &"":
				continue
			var m: Variant = consts[const_key]
			if not m is Dictionary:
				issues.append("%s: %s is not a Dictionary" % [_script_label(s), const_name])
				continue
			for key: Variant in (m as Dictionary):
				if not (key is String or key is StringName):
					issues.append("%s: %s has a key %s that is not a Dictionary field name" % [_script_label(s), const_name, var_to_str(key)])
					continue
				var tag := "%s/%s" % [kind, key]
				if tagged.has(tag):
					issues.append("%s: %s tagged twice in %s (%s and %s)" % [_script_label(s), key, kind, tagged[tag], const_name])
				else:
					tagged[tag] = const_name
	var entry := _entry(script)
	var maps: Dictionary = entry["maps"]
	var types: Dictionary = entry["types"]
	var levers: Dictionary = maps[&"levers"]
	var values: Dictionary = maps[&"values"]
	var floors: Dictionary = maps[&"floors"]
	var ceilings: Dictionary = maps[&"ceilings"]
	for field: StringName in levers:
		var category: Variant = levers[field]
		if not types.has(field):
			issues.append("%s: lever %s names a missing field" % [where, field])
			continue
		var t: int = types[field]
		if t != TYPE_INT and t != TYPE_FLOAT:
			issues.append("%s: lever %s is not numeric (%s)" % [where, field, type_string(t)])
			continue
		if not _known_category(category):
			issues.append("%s: lever %s has an unknown category %s" % [where, field, var_to_str(category)])
			continue
		if StringName(category) == ACCURACY and t != TYPE_FLOAT:
			issues.append("%s: lever %s puts accuracy on a non-float field" % [where, field])
	for field: StringName in values:
		if not types.has(field):
			issues.append("%s: value %s names a missing field" % [where, field])
			continue
		var t: int = types[field]
		if t != TYPE_BOOL and t != TYPE_INT and t != TYPE_FLOAT:
			issues.append("%s: value %s has an unsupported type (%s)" % [where, field, type_string(t)])
			continue
		var entries: Variant = values[field]
		if not entries is Array or (entries as Array).size() != NAMES.size():
			issues.append("%s: value %s is not an Array of 4" % [where, field])
			continue
		if not _entries_fit(entries, t):
			issues.append("%s: value %s has an entry type that does not fit %s" % [where, field, type_string(t)])
		if levers.has(field):
			issues.append("%s: %s is in both levers and values" % [where, field])
	for bounds_kind: StringName in [&"floors", &"ceilings"]:
		var bounds: Dictionary = maps[bounds_kind]
		for field: StringName in bounds:
			if not levers.has(field):
				var bound_name := "floor" if bounds_kind == &"floors" else "ceiling"
				issues.append("%s: %s on a non-lever %s" % [where, bound_name, field])
				continue
			if not _is_number(bounds[field]):
				issues.append("%s: %s of %s: bound is not a number" % [where, bounds_kind, field])
	# Min / max pairs of levers keep their order only with one category and ordered bounds.
	for field: StringName in levers:
		var partner := _max_partner(field)
		if partner == &"" or not levers.has(partner):
			continue
		var cat_min: Variant = levers[field]
		var cat_max: Variant = levers[partner]
		if not _known_category(cat_min) or not _known_category(cat_max):
			continue
		if StringName(cat_min) != StringName(cat_max):
			issues.append("%s: %s / %s pair categories differ (%s, %s)" % [where, field, partner, cat_min, cat_max])
			continue
		var lo_min := _floor_bound(field, cat_min, floors)
		var lo_max := _floor_bound(partner, cat_max, floors)
		if lo_min > lo_max:
			issues.append("%s: %s / %s pair floors unordered (%s > %s)" % [where, field, partner, lo_min, lo_max])
		var hi_min := _ceiling_bound(field, ceilings)
		var hi_max := _ceiling_bound(partner, ceilings)
		if hi_min > hi_max:
			issues.append("%s: %s / %s pair ceilings unordered (%s > %s)" % [where, field, partner, hi_min, hi_max])
	return issues


## Tunes `config` (an enemy's private copy) for `level` from `shipped` (the shared .tres it was copied from, or a snapshot). Returns
## at once at NORMAL, before reading any map. Plan §2.3 rules 1-6; never writes `shipped`.
static func apply(config: Resource, shipped: Resource, level: int) -> void:
	if level == Level.NORMAL:
		return
	if not _valid_level(level) or config == null or shipped == null:
		return
	_apply(config, shipped, level)


## Tunes a weapon object (a rocket, a mount) for `level`; its current values are taken as shipped, so call it exactly once, on
## freshly reset values. Returns at once at NORMAL.
static func apply_to_object(obj: Object, level: int) -> void:
	if level == Level.NORMAL:
		return
	if not _valid_level(level) or obj == null:
		return
	_apply(obj, obj, level)


static func _valid_level(level: int) -> bool:
	if level >= 0 and level < NAMES.size():
		return true
	push_error("EnemyDifficulty: level %d is not a Level; nothing tuned" % level)
	return false


static func _apply(target: Object, shipped: Object, level: int) -> void:
	var script := target.get_script() as Script
	if script == null:
		return
	var entry := _entry(script)
	var maps: Dictionary = entry["maps"]
	var types: Dictionary = entry["types"]
	var levers: Dictionary = maps[&"levers"]
	var values: Dictionary = maps[&"values"]
	var where := _script_label(script)
	for field: StringName in values:
		if not types.has(field):
			push_error("EnemyDifficulty: %s value %s names a missing field" % [where, field])
			continue
		var t: int = types[field]
		if t != TYPE_BOOL and t != TYPE_INT and t != TYPE_FLOAT:
			push_error("EnemyDifficulty: %s value %s has an unsupported type" % [where, field])
			continue
		var entries: Variant = values[field]
		if not entries is Array or (entries as Array).size() != NAMES.size():
			push_error("EnemyDifficulty: %s value %s is not an Array of 4" % [where, field])
			continue
		if not _entries_fit(entries, t):
			push_error("EnemyDifficulty: %s value %s has an entry type that does not fit its field" % [where, field])
			continue
		var base: Variant = shipped.get(field)
		if _differs(target.get(field), base):
			continue  # rule 1: written before add_child(); that write wins
		var normal_entry: Variant = (entries as Array)[Level.NORMAL]
		if not _same_value(base, normal_entry, t):
			continue  # rule 2: a variant .tres sharing the script keeps its own value
		target.set(field, _as_type((entries as Array)[level], t))
	var floors: Dictionary = maps[&"floors"]
	var ceilings: Dictionary = maps[&"ceilings"]
	for field: StringName in levers:
		if values.has(field):
			continue  # in both maps: the value applied (map_issues reports it)
		if not types.has(field):
			push_error("EnemyDifficulty: %s lever %s names a missing field" % [where, field])
			continue
		var t: int = types[field]
		if t != TYPE_INT and t != TYPE_FLOAT:
			push_error("EnemyDifficulty: %s lever %s is not numeric" % [where, field])
			continue
		var category: Variant = levers[field]
		if not _known_category(category):
			push_error("EnemyDifficulty: %s lever %s has an unknown category" % [where, field])
			continue
		var cat := StringName(category)
		if cat == ACCURACY and t != TYPE_FLOAT:
			push_error("EnemyDifficulty: %s lever %s puts accuracy on a non-float field" % [where, field])
			continue
		var base: Variant = shipped.get(field)
		if _differs(target.get(field), base):
			continue  # rule 1
		var floor_bound := -INF
		if floors.has(field):
			if _is_number(floors[field]):
				floor_bound = float(floors[field])
			else:
				push_error("EnemyDifficulty: %s floor of %s: bound is not a number; ignored" % [where, field])
		var ceiling_bound := INF
		if ceilings.has(field):
			if _is_number(ceilings[field]):
				ceiling_bound = float(ceilings[field])
			else:
				push_error("EnemyDifficulty: %s ceiling of %s: bound is not a number; ignored" % [where, field])
		var tuned := _tuned(float(base), cat, level, t == TYPE_INT, floor_bound, ceiling_bound)
		if t == TYPE_INT:
			target.set(field, roundi(tuned))
		else:
			target.set(field, tuned)


## Rules 3-5 on one number: scale, round an int (never to 0 from >= 1), then floor / ceiling, each bound kept on the shipped side.
static func _tuned(shipped: float, category: StringName, level: int, is_int: bool, own_floor: float, own_ceiling: float) -> float:
	var v: float
	if category == ACCURACY:
		v = shipped * ACCURACY_EASY_FACTOR if level == Level.EASY else minf(1.0, shipped + ACCURACY_HARD_BONUS)
		v = clampf(v, 0.0, 1.0)
	else:
		v = shipped * float(FACTORS[category][level])
	if is_int:
		var r := roundi(v)
		if shipped >= 1.0 and r < 1:
			r = 1
		v = r
	var lo := own_floor
	if GLOBAL_FLOORS.has(category):
		lo = maxf(lo, float(GLOBAL_FLOORS[category]))
	if lo > -INF:
		lo = minf(lo, shipped)
		if is_int:
			lo = ceilf(lo)
		v = maxf(v, lo)
	if own_ceiling < INF:
		var hi := maxf(own_ceiling, shipped)
		if is_int:
			hi = floorf(hi)
		v = minf(v, hi)
	return v


static func _entry(script: Script) -> Dictionary:
	if script != null and _cache.has(script):
		return _cache[script]
	var maps := {}
	for kind: StringName in MAP_PREFIXES:
		maps[kind] = {}
	var types := {}
	if script != null:
		for s in _chain(script):
			var consts := s.get_script_constant_map()
			for const_key: Variant in consts:
				var const_name := String(const_key)
				var kind := _kind_of(const_name)
				if kind == &"":
					continue
				var m: Variant = consts[const_key]
				if not m is Dictionary:
					continue  # reported by map_issues()
				var into: Dictionary = maps[kind]
				for key: Variant in (m as Dictionary):
					if key is String or key is StringName:
						into[StringName(key)] = (m as Dictionary)[key]
		for prop in script.get_script_property_list():
			if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
				types[StringName(prop["name"])] = prop["type"]
	for kind: StringName in maps:
		(maps[kind] as Dictionary).make_read_only()
	maps.make_read_only()
	var entry := {"maps": maps, "types": types}
	if script != null and not Engine.is_editor_hint():
		_cache[script] = entry
	return entry


## The inheritance chain, base script first.
static func _chain(script: Script) -> Array[Script]:
	var chain: Array[Script] = []
	var s := script
	while s != null:
		chain.push_front(s)
		s = s.get_base_script()
	return chain


static func _kind_of(const_name: String) -> StringName:
	for kind: StringName in MAP_PREFIXES:
		var prefix: String = MAP_PREFIXES[kind]
		if const_name == prefix or const_name.begins_with(prefix + "_"):
			return kind
	return &""


static func _known_category(category: Variant) -> bool:
	if not (category is String or category is StringName):
		return false
	var c := StringName(category)
	return c == ACCURACY or FACTORS.has(c)


static func _is_number(v: Variant) -> bool:
	return v is int or v is float


static func _entries_fit(entries: Array, t: int) -> bool:
	for e: Variant in entries:
		match t:
			TYPE_BOOL:
				if not e is bool:
					return false
			TYPE_INT:
				if not e is int:
					return false
			_:
				if not _is_number(e):
					return false
	return true


## True when two field values differ; never compares across types (a script error in Godot 4).
static func _differs(a: Variant, b: Variant) -> bool:
	return typeof(a) != typeof(b) or a != b


static func _same_value(shipped_value: Variant, entry: Variant, t: int) -> bool:
	if t == TYPE_FLOAT:
		return _is_number(shipped_value) and is_equal_approx(float(shipped_value), float(entry))
	return typeof(shipped_value) == typeof(entry) and shipped_value == entry


static func _as_type(v: Variant, t: int) -> Variant:
	match t:
		TYPE_BOOL:
			return bool(v)
		TYPE_INT:
			return int(v)
		_:
			return float(v)


static func _max_partner(field: StringName) -> StringName:
	var f := String(field)
	if f.ends_with("_min"):
		return StringName(f.trim_suffix("_min") + "_max")
	if f.begins_with("min_"):
		return StringName("max_" + f.trim_prefix("min_"))
	return &""


static func _floor_bound(field: StringName, category: Variant, floors: Dictionary) -> float:
	var lo := -INF
	var c := StringName(category)
	if GLOBAL_FLOORS.has(c):
		lo = float(GLOBAL_FLOORS[c])
	if floors.has(field) and _is_number(floors[field]):
		lo = maxf(lo, float(floors[field]))
	return lo


static func _ceiling_bound(field: StringName, ceilings: Dictionary) -> float:
	if ceilings.has(field) and _is_number(ceilings[field]):
		return float(ceilings[field])
	return INF


static func _script_label(script: Script) -> String:
	return script.resource_path if script.resource_path != "" else str(script)
