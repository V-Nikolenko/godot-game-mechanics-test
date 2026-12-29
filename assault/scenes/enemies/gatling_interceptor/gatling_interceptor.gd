# assault/scenes/enemies/gatling_interceptor/gatling_interceptor.gd
class_name GatlingInterceptor
extends BaseEnemy

## The Tier 2 suppression gunship (docs/plans/cmufs7ekv000lnm2x7nbswijy/3-plan.md §2.6, §2.8; task
## plan docs/plans/cmulwkar600c1qj2xnqykqsvo/3-plan.md). A `GatlingInterceptorBrain` decides and an
## `EnemyMover` moves it, driven through `BaseEnemy`'s shared brain/mover tick, so this script defines
## no `_physics_process`.
##
## `_ready()` copies the config onto every node that uses it (the `.tres` wins over the scene) and
## builds the stream's `GatlingAttackPattern` per instance from flat config fields, with the brain's
## `rng` (a scene sub-resource would be shared by every Gatling). It runs AFTER its children's
## `_ready()`, so the brain builds its `EngagementBudget` on its first tick.
##
## `StreamPool` is a direct child of this root: `BulletPool` takes its `container` export, else the nearest ancestor in group
## `projectile_container`, and only then its grandparent (pool -> ship -> container). Where no ancestor is in the group (a bare test
## harness) a pool authored under the `AttackController` would put live rounds under the ship and they would move with it.
##
## Route ships (Phase 15 t11): a `RouteFollower` suspends the brain for good and the ship fires only through
## `GatlingRouteActions` (`stream`, rounds from `StreamPool`). The rail fallback stream is gone.
##
## Spawn with b.gatling_interceptor().at(x, y).

@export var config: GatlingInterceptorConfig = preload(
		"res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor_config.tres")

## The squad board, written by `WaveManager` / `SectorHub` before `add_child` (duck-typed through
## `in`). Null = a squad of one. A squad of two or more converges its streams (plan §2.6.1).
var squad: SquadController

@onready var _gatling_brain: GatlingInterceptorBrain = $Brain
@onready var _gatling_mover: EnemyMover = $EnemyMover
@onready var _attack: AttackController = $Attack


func _ready() -> void:
	super._ready()
	add_to_group("enemies")
	if config:
		_apply_config(config)
	if squad != null:
		var target := TargetInfo.player(get_tree())
		if target.has_target:
			squad.update_target(target.position, _gatling_brain.heading_ref(target))
		squad.join(self)


## The brain's shortest time between two stream starts (s), computed from the config fields `GatlingInterceptorBrain.min_window_period()`
## reads (the brain child is not ready when the pool hook runs). Phase 16 t4: keep the two formulas equal (a test pins it).
static func min_window_period_of(cfg: GatlingInterceptorConfig) -> float:
	return cfg.spin_up_seconds + (cfg.stream_rounds_min - 1) * cfg.stream_interval + cfg.cooldown_seconds + cfg.reposition_min


## The scene pool's need on [param cfg], pool node path -> size: the longest stream, alive for its whole range, at most one stream per
## window period (`test_the_stream_pool_covers_the_ai_stream`: 36 at Normal), computed without instancing the round. The hook below and
## t13's pool registry both call it.
static func difficulty_pool_sizes(cfg: GatlingInterceptorConfig) -> Dictionary:
	return {
		"StreamPool": EnemyRounds.pool_size_for(cfg.stream_rounds_max, EnemyRounds.lifetime_of(EnemyRounds.GATLING_STREAM, cfg.round_speed),
				min_window_period_of(cfg)),
	}


## A shorter cooldown / reposition (Hard / Very Hard) shortens the window period and so needs a bigger pool; it only grows. Runs inside
## `_enter_tree()`: reach the pool by path.
func _on_difficulty_applied(_level: int) -> void:
	var sizes := difficulty_pool_sizes(config)
	for path: String in sizes:
		var pool := get_node(path) as BulletPool
		pool.pool_size = maxi(pool.pool_size, sizes[path])


func _apply_config(cfg: GatlingInterceptorConfig) -> void:
	health.max_health = cfg.max_health
	health.current_health = cfg.max_health
	score_value = cfg.score_value
	if contact_hit_box:
		contact_hit_box.damage = cfg.collision_damage

	_gatling_mover.max_speed = cfg.max_speed
	_gatling_mover.acceleration = cfg.acceleration
	_gatling_mover.braking = cfg.braking
	_gatling_mover.max_turn_rate = cfg.turn_rate

	var stream := GatlingAttackPattern.new()
	stream.fire_interval = cfg.stream_interval  # unused while brain-driven: the brain sequences rounds
	stream.bullet_damage = cfg.round_damage
	stream.bullet_speed = cfg.round_speed
	stream.spread_angle = cfg.stream_spread
	stream.aim_at_player = true
	stream.accuracy = cfg.accuracy
	stream.rng = _gatling_brain.rng
	_attack.pattern = stream

	_gatling_brain.config = cfg
