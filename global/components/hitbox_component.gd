class_name HitBox
extends Area2D

enum DamageType { LASER, ROCKET, CONTACT }

@export var damage: int = 1
@export var damage_type: DamageType = DamageType.LASER

## A node this box never hurts, with everything under it (Phase 18: a heavy ship's own rockets). Null (the default) spares nobody.
## The damage is dealt by the target, so `HurtBox._on_area_entered()` reads it through `spares()`; so does the projectile's own handler.
var exempt_host: Node = null


## True when `exempt_host` is alive and [param node] is it or lies under it. A freed host spares nobody.
func spares(node: Node) -> bool:
	if node == null or not is_instance_valid(exempt_host):
		return false
	return node == exempt_host or exempt_host.is_ancestor_of(node)
