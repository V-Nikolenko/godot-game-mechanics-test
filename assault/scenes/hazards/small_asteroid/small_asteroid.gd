class_name SmallAsteroid
extends AsteroidBase

## Direction & speed assigned by BigAsteroid when this shard was spawned from
## a split. When non-zero, this drives movement directly (no move_and_slide).
## Wave-spawned small asteroids leave this at zero and let a RouteFollower
## drive their position.
var drift_velocity: Vector2 = Vector2.ZERO

func _physics_process(delta: float) -> void:
	super(delta)
	if drift_velocity.length_squared() > 0.01:
		# Direct position update bypasses move_and_slide entirely so split
		# shards reliably keep moving regardless of physics layer quirks.
		global_position += drift_velocity * delta
	else:
		# Legacy / fallback — still useful if something sets velocity instead.
		move_and_slide()
	_check_off_screen()

## A split fragment (its own `drift_velocity`, never a route ship) is freed when its centre leaves the world the projectiles live
## in (`EnemyWorld.projectile_world_rect()`), not by a camera cull. With no Assault arena there is no rect and it keeps flying.
func _check_off_screen() -> void:
	if EnemyWorld.has_projectile_world_rect(get_tree()) and not EnemyWorld.projectile_world_rect(get_tree()).has_point(global_position):
		queue_free()
