## HullCrusher — a capital hull breaks the wrecks it runs into (Phase 19 t12, docs/plans/cmug2tp2h00abm52wh93kw10d/3-plan.md §2.12). A `Node`
## child of a heavy ship (Heavy Gunship, Carrier, Space Fortress, Dreadnought): those hulls collide with no body, so without it they pass
## through wrecks. Mass wins: a wreck a ship left (`Wreck.spawned`) is always crushed where it touches the host's hull hurtbox; a PLACED
## structure only while the host answers the duck-typed `is_ramming()`. A ghost piece is left until it is solid. The ship takes no damage
## from it (an explosive wreck still detonates). Nothing is crushed while the host is dying or route-driven (a route is authored motion).
##
## Overlap is read from the shapes' transforms (`HullReach`), so it needs no physics state and can be hand-ticked.
class_name HullCrusher
extends Node


func _physics_process(_delta: float) -> void:
	if Hazards.count() == 0:  # every wreck in play is a registered hazard
		return
	var host := get_parent() as BaseEnemy
	if host == null or host.is_route_driven() or host.health.current_health <= 0:
		return
	var ramming: bool = host.has_method(&"is_ramming") and host.call(&"is_ramming")
	for node in get_tree().get_nodes_in_group(Wreck.GROUP):
		var wreck := node as Wreck
		if wreck == null or not (wreck.spawned or ramming):
			continue
		if HullReach.gap(host.hurt_box, wreck.global_position) < wreck.body_radius():
			wreck.crush()
