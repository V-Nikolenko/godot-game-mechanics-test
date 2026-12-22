## EnemyMineScenes - the mine family's scenes and pool sizing (the `EnemyRocketScenes` shape).
## See docs/plans/cmug23omu000lm52wu7rak0q5/3-plan.md §2.1.
class_name EnemyMineScenes
extends RefCounted

## The Bomber's mine IS the PROXIMITY variant: the same path, so the same cached `PackedScene` as
## `EnemyOrdnanceScenes.MINE`.
const PROXIMITY: PackedScene = preload("res://assault/scenes/projectiles/enemy_ordnance/mine.tscn")
const DRIFTING: PackedScene = preload("res://assault/scenes/projectiles/enemy_ordnance/mines/drifting_mine.tscn")
const HOMING: PackedScene = preload("res://assault/scenes/projectiles/enemy_ordnance/mines/homing_mine.tscn")
const CHAIN: PackedScene = preload("res://assault/scenes/projectiles/enemy_ordnance/mines/chain_mine.tscn")
const PULSE: PackedScene = preload("res://assault/scenes/projectiles/enemy_ordnance/mines/pulse_mine.tscn")
const EMP: PackedScene = preload("res://assault/scenes/projectiles/enemy_ordnance/mines/emp_mine.tscn")


## The scene for [param variant], or null while that variant's scene is not built yet (so a caller can sweep
## "every built variant").
static func scene_for(variant: EnemyMine.Variant) -> PackedScene:
	match variant:
		EnemyMine.Variant.PROXIMITY:
			return PROXIMITY
		EnemyMine.Variant.DRIFTING:
			return DRIFTING
		EnemyMine.Variant.HOMING:
			return HOMING
		EnemyMine.Variant.CHAIN:
			return CHAIN
		EnemyMine.Variant.PULSE:
			return PULSE
		EnemyMine.Variant.EMP:
			return EMP
	return null


## Pooled mines a layer needs for [param variant], duck-typed on `cfg.max_live_mines` and the flat weights
## `w_<variant>` (missing = 0): PROXIMITY `max_live_mines + 2`; any other variant with weight > 0
## `ceil(max_live_mines * w / sum of weights) + 2`; weight 0 -> 0 (the pool is not built).
static func pool_size_for(variant: EnemyMine.Variant, cfg) -> int:
	var cap := int(cfg.max_live_mines)
	if variant == EnemyMine.Variant.PROXIMITY:
		return cap + 2
	var w := _weight(cfg, variant)
	if w <= 0.0:
		return 0
	var total := 0.0
	for v: int in EnemyMine.Variant.values():
		total += _weight(cfg, v)
	return int(ceil(cap * w / total)) + 2


## `property` as [param variant]'s scene authors it on the node at [param node_path] (the root by default; e.g.
## `^"ProjectileLifetime"` for the backstop), read through `PackedScene.get_state()` without instantiating the
## scene; [param fallback] (pass the script default) when the scene leaves it unset or the variant has no scene.
static func export_of(variant: EnemyMine.Variant, property: StringName, fallback: Variant,
		node_path: NodePath = ^".") -> Variant:
	var scene := scene_for(variant)
	if scene == null:
		return fallback
	# `SceneState` spells a child's path `./Child`.
	var want := String(node_path)
	if want != "." and not want.begins_with("./"):
		want = "./" + want
	var state := scene.get_state()
	for n in state.get_node_count():
		if String(state.get_node_path(n)) != want:
			continue
		for i in state.get_node_property_count(n):
			if state.get_node_property_name(n, i) == property:
				return state.get_node_property_value(n, i)
		return fallback
	return fallback


## The longest a mine of [param variant] can live after its drop, when its dropper sets its life to [param life] and (when
## [param warning] >= 0) its warning blink to [param warning] (Phase 15 t14, a route action's `ordnance_tail`):
## `min(life + max(fizzle_time, warning + D), backstop)`. A mine left alone fizzles at `life` and fades for `fizzle_time`; one
## set off just before `life` warns, and while warning any CHAIN mine (any ship's) may chain it, after which it goes off `D`
## later, `D` being the largest `chain_delay` any mine scene authors (`max_chain_delay()`); a fizzling mine ignores chains.
## Whatever happens, the variant scene's `ProjectileLifetime` backstop ends it. `life <= 0` (never fizzles) is INF. Read
## through `export_of()` (never instantiates), script defaults as the fallback.
static func tail_of(variant: EnemyMine.Variant, life: float, warning := -1.0) -> float:
	if life <= 0.0:
		return INF
	var script := EnemyMine as Script
	var w := warning if warning >= 0.0 \
			else float(export_of(variant, &"warning_time", script.get_property_default_value(&"warning_time")))
	var fizzle := float(export_of(variant, &"fizzle_time", script.get_property_default_value(&"fizzle_time")))
	var tail := life + maxf(fizzle, w + max_chain_delay())
	var backstop := float(export_of(variant, &"max_time", 0.0, ^"ProjectileLifetime"))
	return minf(tail, backstop) if backstop > 0.0 else tail


## The largest `chain_delay` any built mine scene authors (the script default where a scene leaves it unset): how long a
## chained mine of any variant can wait before it goes off.
static func max_chain_delay() -> float:
	var script := EnemyMine as Script
	var d := 0.0
	for v: int in EnemyMine.Variant.values():
		if scene_for(v) != null:
			d = maxf(d, float(export_of(v, &"chain_delay", script.get_property_default_value(&"chain_delay"))))
	return d


static func _weight(cfg, variant: int) -> float:
	var key := "w_" + String(EnemyMine.Variant.keys()[variant]).to_lower()
	if not (key in cfg):
		return 0.0
	return float(cfg.get(key))
