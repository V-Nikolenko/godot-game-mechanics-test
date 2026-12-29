class_name Fighter
extends BaseEnemy

## The gun-armed Tier 1 fighter (docs/plans/cmufs7ekv000lnm2x7nbswijy/3-plan.md §2.4; task
## t8a-fighter-shell). It replaces the legacy Light Assault Ship: a `FighterBrain` decides and an
## `EnemyMover` moves it, driven through `BaseEnemy`'s shared brain/mover tick, so this script
## defines no `_physics_process`.
##
## `_ready()` copies the config onto every node that uses it (the `.tres` wins over the scene) and
## builds the two attack patterns per instance from flat config fields (a scene sub-resource would be
## shared by every fighter). It runs AFTER its children's `_ready()`, so the brain builds its
## `EngagementBudget` on its first tick.
##
## Both bullet pools are direct children of this root: `BulletPool` takes its `container` export, else the nearest ancestor in group
## `projectile_container`, and only then its grandparent (pool -> ship -> container). Where no ancestor is in the group (a bare test
## harness) a pool authored under an `AttackController` would put live bullets under the ship and they would move with it.
##
## Route ships (Phase 15 t11): a `RouteFollower` suspends the brain for good and the ship fires only through
## `FighterRouteActions` (`aimed_burst` / `forward_burst`, rounds from `AimedPool` / `ForwardPool`). The rail fallback weapon is gone.
##
## Spawn with b.fighter().at(x, y).

@export var config: FighterConfig = load("res://assault/scenes/enemies/fighter/fighter_config.tres")

## The squad board, written by `WaveManager` / `SectorHub` before `add_child` (duck-typed through
## `in`). Null = a squad of one. The brain reads its role every tick (epic §2.5).
## Every write is handed to the brain, which reads it from there (`FighterBrain.squad_written()`), and moves
## `FighterBrain.roster_epoch`, so every fighter's cached `_mates()` scans again (Phase 14 t1, tests/README.md rule 4).
var squad: SquadController:
	set(value):
		squad = value
		FighterBrain.roster_epoch += 1
		if is_instance_valid(_fighter_brain):
			_fighter_brain.squad_written(value)

@onready var _fighter_brain: FighterBrain = $Brain
@onready var _fighter_mover: EnemyMover = $EnemyMover
@onready var _aimed_attack: AttackController = $AimedAttack
@onready var _forward_attack: AttackController = $ForwardAttack


func _ready() -> void:
	super._ready()
	add_to_group("enemies")
	FighterBrain.roster_epoch += 1  # it is in `enemies` now: every cached `_mates()` scans again
	_fighter_brain.squad_written(squad)
	if config:
		_apply_config(config)
	if squad != null:
		var target := TargetInfo.player(get_tree())
		if target.has_target:
			squad.update_target(target.position, _fighter_brain.heading_ref(target))
		squad.join(self)


## The scene pools' need on [param cfg], pool node path -> size: the AI burst cadence the existing pool rows pin
## (`EnemyRounds.pool_size_for(max_burst, round lifetime, min_burst_period)`), computed without instancing a round. At Normal these are
## 20 / 7, under the scene's 20 / 8. Phase 16 t4: `_on_difficulty_applied()` and t13's pool registry both call it.
static func difficulty_pool_sizes(cfg: FighterConfig) -> Dictionary:
	return {
		"AimedPool": EnemyRounds.pool_size_for(cfg.aimed_max, EnemyRounds.lifetime_of(EnemyRounds.PULSE, cfg.aimed_speed), cfg.min_burst_period),
		"ForwardPool": EnemyRounds.pool_size_for(cfg.forward_max, EnemyRounds.lifetime_of(EnemyRounds.SCATTER, cfg.forward_speed), cfg.min_burst_period),
	}


## A shorter `min_burst_period` (Hard / Very Hard) needs bigger pools; they only grow (`BulletPool` allocates from `pool_size` in its
## `_ready()`, which has not run: this is inside `_enter_tree()`, so the `@onready` refs are null and the pools are reached by path).
func _on_difficulty_applied(_level: int) -> void:
	var sizes := difficulty_pool_sizes(config)
	for path: String in sizes:
		var pool := get_node(path) as BulletPool
		pool.pool_size = maxi(pool.pool_size, sizes[path])


func _apply_config(cfg: FighterConfig) -> void:
	health.max_health = cfg.max_health
	health.current_health = cfg.max_health
	score_value = cfg.score_value
	if contact_hit_box:
		contact_hit_box.damage = cfg.collision_damage

	_fighter_mover.max_speed = cfg.max_speed
	_fighter_mover.acceleration = cfg.acceleration
	_fighter_mover.braking = cfg.braking
	_fighter_mover.max_turn_rate = cfg.turn_rate

	var aimed := AimedAttackPattern.new()
	aimed.bullet_damage = cfg.aimed_damage
	aimed.bullet_speed = cfg.aimed_speed
	aimed.aim_at_player = true
	aimed.accuracy = cfg.aimed_accuracy
	aimed.spread_angle = cfg.aimed_spread
	aimed.rng = _fighter_brain.rng
	_aimed_attack.pattern = aimed

	var forward := AimedAttackPattern.new()
	forward.bullet_damage = cfg.forward_damage
	forward.bullet_speed = cfg.forward_speed
	forward.aim_at_player = false
	forward.spread_angle = cfg.forward_spread
	forward.rng = _fighter_brain.rng
	_forward_attack.pattern = forward

	_fighter_brain.config = cfg
