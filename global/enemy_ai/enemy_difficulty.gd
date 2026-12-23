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
