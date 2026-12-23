## DefenseProfile — per-enemy data for what a HurtBox accepts, replacing the hardcoded mask
## `BaseEnemy` used to write for every enemy alike.
##
## `mask()` folds the `accepts_*` flags into a `CollisionLayers` bitmask. `apply_to(hurt_box)`
## writes that mask (and `accepted_damage_types`) onto a real `HurtBox`.
##
## A node, not a `Resource`: the flags are runtime
## state that must be per-instance. A shared `Resource` would leak one enemy's changed flags
## to every other enemy of its type, the exact trap `ShipConfig.privatise()` exists to avoid.
class_name DefenseProfile
extends Node

@export var accepts_player_bullets: bool = true
@export var accepts_player_rockets: bool = true
@export var accepts_environment: bool = true
@export var accepts_hazard_contact: bool = true

## Empty means "all damage types accepted" — see `HurtBox.accepted_damage_types`.
@export var accepted_damage_types: Array[HitBox.DamageType] = []


func mask() -> int:
	var m := 0
	if accepts_player_bullets:
		m |= CollisionLayers.PLAYER_HITBOX
	if accepts_player_rockets:
		m |= CollisionLayers.PLAYER_ROCKETS
	if accepts_environment:
		m |= CollisionLayers.ENVIRONMENT
	if accepts_hazard_contact:
		m |= CollisionLayers.HAZARD_CONTACT
	return m


func apply_to(hurt_box: HurtBox) -> void:
	hurt_box.collision_mask = mask()
	hurt_box.accepted_damage_types = accepted_damage_types
