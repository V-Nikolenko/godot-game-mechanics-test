## EnemyOrdnanceScenes - the ordnance family's scenes and pool sizing (the `EnemyRounds` shape).
## See docs/plans/cmufs7ele0015nm2xvag3vrwc/3-plan.md §2.3.
class_name EnemyOrdnanceScenes
extends RefCounted

const GRAVITY_BOMB: PackedScene = \
		preload("res://assault/scenes/projectiles/enemy_ordnance/gravity_bomb.tscn")
const MINE: PackedScene = \
		preload("res://assault/scenes/projectiles/enemy_ordnance/mine.tscn")
const PURSUIT_BOMB: PackedScene = \
		preload("res://assault/scenes/projectiles/enemy_ordnance/pursuit_bomb.tscn")


## The Dreadnought's energy torpedo (Phase 12 t4): a second PURSUIT_BOMB scene, so it is a named const and not in `scene_for()` (keyed by `Kind`).
const ENERGY_TORPEDO: PackedScene = \
		preload("res://assault/scenes/projectiles/enemy_ordnance/energy_torpedo.tscn")


static func scene_for(kind: EnemyOrdnance.Kind) -> PackedScene:
	match kind:
		EnemyOrdnance.Kind.MINE:
			return MINE
		EnemyOrdnance.Kind.PURSUIT_BOMB:
			return PURSUIT_BOMB
		_:
			return GRAVITY_BOMB


## `property` as [param scene] authors it on the node at [param node_path] (the root by default; e.g.
## `^"ProjectileLifetime"` for the backstop), read through `PackedScene.get_state()` without instantiating the scene;
## [param fallback] when the scene leaves it unset (the `EnemyMineScenes.export_of()` shape; Phase 15 t14).
static func export_of(scene: PackedScene, property: StringName, fallback: Variant, node_path: NodePath = ^".") -> Variant:
	if scene == null:
		return fallback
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


## Pooled ordnance a Bomber needs so a run never starves its pool while the previous run's mines are
## still on the field. Mines: `max_mines_per_run` per run, each alive `mine_life`, one run no more
## often than every `min_run_period`. Bombs: four. `cfg` is a `BomberConfig` (any object with those
## fields).
static func pool_size_for(kind: EnemyOrdnance.Kind, cfg) -> int:
	if kind == EnemyOrdnance.Kind.MINE:
		return int(cfg.max_mines_per_run) * int(ceil(float(cfg.mine_life) / float(cfg.min_run_period)))
	return 4
