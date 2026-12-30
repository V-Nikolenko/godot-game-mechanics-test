class_name Bomber
extends BaseEnemy

## The Bomber (docs/plans/cmufs7ele0015nm2xvag3vrwc/3-plan.md §2.4, §2.8; task t9-bomber-shell): a
## `BomberBrain` decides and an `EnemyMover` moves it, driven through `BaseEnemy`'s shared brain/mover
## tick, so this script defines no `_physics_process`.
##
## `_ready()` copies the config onto every node that uses it (the `.tres` wins over the scene). It runs
## AFTER its children's `_ready()`, so the brain builds its `EngagementBudget` on its first tick.
##
## `GravityBombPool`, `MinePool` and `PursuitBombPool` are direct children of this root, all with
## `persist_after_owner_death`: `BulletPool` takes its `container` export, else the nearest ancestor in group `projectile_container`, and only
## then its grandparent (pool -> ship -> container), and a
## bomb or mine already dropped must outlive the bomber that dropped it (the pool hands it over when the
## bomber leaves the tree). Their sizes are authored in the scene and gated against
## `EnemyOrdnanceScenes.pool_size_for()` by `tests/integration/test_bomber.gd`; a difficulty with a shorter run period grows
## them (`difficulty_pool_sizes()`).
##
## Routes: a route bomber's brain is suspended and it drops ordnance only on a cue (`BomberRouteActions`:
## `mines`, `gravity_bomb`, `pursuit_bomb`, through `drop()`; Phase 15 t14). Nothing here runs a clock.
##
## `BayOpen` (Phase 17 t5) is the overlay of the two open wing bays, hidden until something drops: `set_bay_open()` is its only
## writer, called by the brain on the way into a run and by the route actions on a cue.
##
## Spawn with b.bomber().at(x, y).

@export var config: BomberConfig = load("res://assault/scenes/enemies/bomber/bomber_config.tres")

@onready var _bomber_brain: BomberBrain = $Brain
@onready var _bomber_mover: EnemyMover = $EnemyMover
@onready var _gravity_pool: BulletPool = $GravityBombPool
@onready var _mine_pool: BulletPool = $MinePool
@onready var _pursuit_pool: BulletPool = $PursuitBombPool
@onready var _bay_open: Sprite2D = $BayOpen


## The pool sizes (node path -> size) [param cfg] needs: mines by `EnemyOrdnanceScenes.pool_size_for()`, each bomb pool one bomb
## per `min_run_period` for as long as a bomb can live (at least 4). At the shipped numbers that is 4 / 10 / 4, the scene's sizes.
## Phase 16 t5: `_on_difficulty_applied()` and t13's pool registry both call it.
static func difficulty_pool_sizes(cfg: BomberConfig) -> Dictionary:
	return {
		"GravityBombPool": _bomb_pool_size(EnemyOrdnanceScenes.GRAVITY_BOMB, cfg),
		"MinePool": EnemyOrdnanceScenes.pool_size_for(EnemyOrdnance.Kind.MINE, cfg),
		"PursuitBombPool": _bomb_pool_size(EnemyOrdnanceScenes.PURSUIT_BOMB, cfg),
	}


static func _bomb_pool_size(bomb: PackedScene, cfg: BomberConfig) -> int:
	var max_time: float = EnemyOrdnanceScenes.export_of(bomb, &"max_time", 0.0, ^"ProjectileLifetime")
	return maxi(4, ceili(max_time / cfg.min_run_period))


## A shorter `min_run_period` (Hard / Very Hard) needs bigger pools; they only grow (`BulletPool` allocates from `pool_size` in its
## `_ready()`, which has not run: this is inside `_enter_tree()`, so the `@onready` refs are null and the pools are reached by path).
func _on_difficulty_applied(_level: int) -> void:
	var sizes := difficulty_pool_sizes(config)
	for path: String in sizes:
		var pool := get_node(path) as BulletPool
		pool.pool_size = maxi(pool.pool_size, sizes[path])


func _ready() -> void:
	super._ready()
	add_to_group("enemies")
	if config:
		_apply_config(config)


func _apply_config(cfg: BomberConfig) -> void:
	health.max_health = cfg.max_health
	health.current_health = cfg.max_health
	score_value = cfg.score_value
	if contact_hit_box:
		contact_hit_box.damage = cfg.collision_damage

	_bomber_mover.max_speed = cfg.max_speed
	_bomber_mover.acceleration = cfg.acceleration
	_bomber_mover.max_turn_rate = cfg.max_turn_rate

	_bomber_brain.config = cfg


## Opens or closes the bay doors: the only writer of `BayOpen.visible`.
func set_bay_open(open: bool) -> void:
	_bay_open.visible = open


func is_bay_open() -> bool:
	return _bay_open.visible


## A route takes the ship over: the doors close; from here only a cue opens them.
func suspend_ai() -> void:
	super.suspend_ai()
	set_bay_open(false)


## Takes ordnance of `kind` from its pool, sets its trigger and blast from the config, and launches it
## from the bomber's position. Null when the pool is exhausted (the pool logs a warning).
func drop(kind: EnemyOrdnance.Kind, dir: Vector2, speed: float, target_point: Vector2) -> EnemyOrdnance:
	var o := _pool_for(kind).acquire(global_position) as EnemyOrdnance
	if o == null:
		return null
	match kind:
		EnemyOrdnance.Kind.GRAVITY_BOMB:
			o.trigger_radius = config.trigger_radius
			o.arm_delay = config.gravity_bomb_arm_delay
			o.warning_time = config.gravity_bomb_fuse
			o.blast_radius = config.gravity_blast_radius
			o.blast_damage = config.gravity_blast_damage
		EnemyOrdnance.Kind.MINE:
			o.trigger_radius = config.trigger_radius
			o.arm_delay = config.mine_arm_delay
			o.eject_time = config.mine_eject_time
			o.warning_time = config.mine_warning
			o.mine_life = config.mine_life
			o.blast_radius = config.mine_blast_radius
			o.blast_damage = config.mine_blast_damage
		EnemyOrdnance.Kind.PURSUIT_BOMB:
			o.trigger_radius = config.pursuit_trigger_radius
			o.steer_window = config.pursuit_steer_window
			o.turn_rate = config.pursuit_turn_rate
			o.steer_lead = config.pursuit_lead
			o.final_speed = config.pursuit_final_speed
			o.blast_radius = config.pursuit_blast_radius
			o.blast_damage = config.pursuit_blast_damage
	o.launch(dir, speed, target_point)
	return o


func _pool_for(kind: EnemyOrdnance.Kind) -> BulletPool:
	match kind:
		EnemyOrdnance.Kind.MINE:
			return _mine_pool
		EnemyOrdnance.Kind.PURSUIT_BOMB:
			return _pursuit_pool
		_:
			return _gravity_pool
