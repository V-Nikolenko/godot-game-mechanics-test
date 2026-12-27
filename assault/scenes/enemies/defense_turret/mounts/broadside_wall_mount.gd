## BroadsideWallMount - the BROADSIDE_WALL variant of `TurretMount` (docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.13; Phase 18 t13).
##
## A `BurstCannonMount` whose every shot is a wall: `wall_count` Pulse rounds leaving at once, `wall_spacing` apart on the line across the
## aim through the muzzle, all flying the same way. Side-on the wall lies along the hull's flank; at a steep angle it faces the player. A
## player goes round it, not through, and can leave it while it is still warning (gated in `test_turret_mount_variants.gd`, read off this
## scene). It has no `Head` sprite: the part that carries it draws the gun.
##
## Tuning is this scene's exports (`broadside_wall_mount.tscn`); the difficulty shortens the warning as any burst cannon's, down to a floor.
class_name BroadsideWallMount
extends BurstCannonMount

## Phase 20 t9: the warning never gets shorter than the time it takes to leave the wall (rule `broadside_wall_leave` in
## tests/helpers/difficulty_inequalities.gd, 0.475 s).
const DIFFICULTY_FLOORS_BROADSIDE_WALL := {
	&"charge_seconds": 0.5,
}

## Rounds in one wall.
@export var wall_count: int = 5
## Between neighbouring rounds, px.
@export var wall_spacing: float = 28.0


func pool_specs() -> Array[Dictionary]:
	var specs := super.pool_specs()
	specs[0]["size"] = int(specs[0]["size"]) * maxi(wall_count, 1)
	return specs


func _shoot() -> void:
	if aim_error() > deg_to_rad(fire_cone_deg) * 0.5:
		shots_held += 1
		return
	var pool := _pools.get(POOL_NAME) as BulletPool
	var heading := Vector2.RIGHT.rotated(global_rotation)
	var across := heading.orthogonal()
	var count := maxi(wall_count, 1)
	for i in count:
		var offset := (float(i) - float(count - 1) * 0.5) * wall_spacing
		var projectile: EnemyBullet = pool.acquire(muzzle_position() + across * offset) as EnemyBullet if pool != null else null
		if projectile == null:
			shots_refused += 1
			continue
		projectile.speed = round_speed
		projectile.set_direction(heading)
		round_fired.emit(projectile)
