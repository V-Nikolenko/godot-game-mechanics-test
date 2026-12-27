## The static registry of live hazards. A hazard node answers duck-typed `hazard_info() -> HazardInfo`,
## calls `Hazards.register(self)` in `_enter_tree()` and `Hazards.unregister(self)` in `_exit_tree()`.
## Hazards are SAMPLED by the body: nothing here writes a ship's velocity, position or rotation, and no
## physics layer is used (bit 12 stays free). Plan §2.1.
class_name Hazards
extends RefCounted

## No slow ever exceeds this, and slows never stack: the strongest one wins.
const MAX_PENALTY := 0.5
const CONTAINER_GROUP: StringName = &"hazard_container"

static var _nodes: Array = []


static func register(node: Node) -> void:
	if node != null and not _nodes.has(node):
		_nodes.append(node)


static func unregister(node: Node) -> void:
	_nodes.erase(node)


## O(1). Callers gate every query on `count() > 0`.
static func count() -> int:
	return _nodes.size()


## Every info within `info.radius + reach` of [param pos], measured to the info's `closest_point(pos)` (its centre, or
## the nearest point of a wall). Allocates.
static func around(pos: Vector2, reach: float) -> Array:
	var found: Array = []
	for node in _nodes:
		var info := _info(node)
		if info != null and info.contains(pos, reach):
			found.append(info)
	return found


## The `around()` infos that HURT: a pull, a swirl or damage (wells, reactor fields, lit anomalies; never a wreck or a jammer), without any engine wake and
## without any that exempts [param asker] (the test `EnemyMover._avoid()` makes). Exhaust does damage and a puff is laid every 48 px, so with it a
## ship that plays off a danger would follow its own trail. Phase 19 t13: the Space Fortress and Dreadnought choose by these. Allocates.
static func dangers_around(pos: Vector2, reach: float, asker: Node) -> Array:
	var found := around(pos, reach)
	for i in range(found.size() - 1, -1, -1):
		var info: HazardInfo = found[i]
		var hurts := info.pull_force > 0.0 or info.tangential_force != 0.0 or info.damage_per_second > 0.0
		var exempt := info.exempt_group != &"" and asker != null and asker.is_in_group(info.exempt_group)
		if not hurts or exempt or info.kind == &"engine_wake":
			found.remove_at(i)
	return found


## Sum of every field's acceleration at [param pos], px/s².
static func accel_at(pos: Vector2) -> Vector2:
	var total := Vector2.ZERO
	for node in _nodes:
		var info := _info(node)
		if info != null:
			total += info.accel_at(pos)
	return total


## A projectile's heading after one tick in the fields: turned toward `heading * speed + accel_at(pos) * scale *
## delta`, WITHOUT changing the speed the caller then multiplies it by (so every time and distance cap still holds;
## a distance cap from the origin is only reached later on a curved path). Returns [param heading] itself, bit for
## bit, when there is no hazard, no scale, no speed or nothing in reach. Plan §2.7: heavy, guided ordnance opts in
## with `hazard_pull_scale()`; bullets, rounds and mines do not call this.
static func bend_heading(heading: Vector2, speed: float, pos: Vector2, delta: float, scale: float = 1.0) -> Vector2:
	if _nodes.is_empty() or scale <= 0.0 or speed <= 0.0:
		return heading
	var pull := accel_at(pos)
	if pull == Vector2.ZERO:
		return heading
	var velocity := heading * speed + pull * (scale * delta)
	if velocity.length_squared() < 1e-6:
		return heading
	return velocity.normalized()


## The strongest slow at [param pos], capped at `MAX_PENALTY`. Never stacked.
static func penalty_at(pos: Vector2) -> float:
	var strongest := 0.0
	for node in _nodes:
		var info := _info(node)
		if info != null:
			strongest = maxf(strongest, info.penalty_at(pos))
	return minf(strongest, MAX_PENALTY)


## The lit jammer field containing [param pos] (`disables_abilities`), the one with the largest `stabilise_seconds` when
## several overlap (the first on a tie), or null. No allocation. Phase 9: the player's ability lock samples this.
static func jammer_at(pos: Vector2) -> HazardInfo:
	var found: HazardInfo = null
	for node in _nodes:
		var info := _info(node)
		if info == null or not info.disables_abilities or not info.contains(pos):
			continue
		if found == null or info.stabilise_seconds > found.stabilise_seconds:
			found = info
	return found


## The first node in group `hazard_container`, or null.
static func container(tree: SceneTree) -> Node2D:
	if tree == null:
		return null
	return tree.get_first_node_in_group(CONTAINER_GROUP) as Node2D


## The ship's `HurtBox`: its `hurt_box` property when that is one, else the child named `HurtBox`.
static func hurt_box_of(ship: Node) -> HurtBox:
	if ship == null:
		return null
	var prop = ship.get(&"hurt_box")
	if prop is HurtBox:
		return prop
	return ship.get_node_or_null("HurtBox") as HurtBox


## Direct hazard damage (hull stress, an explosive-wreck blast): emits `damage` on the HurtBox of every
## node in groups `enemies` and `player` whose CENTRE is within [param radius] of [param at]. A direct
## emit, so it bypasses `EnemyShield`, and it adds no body, so it is safe inside a physics callback.
## A node in [param exempt_group] is skipped (`&""` = none: the default call is unchanged). Returns how many ships were hit.
##
## A BIG HULL (Phase 19 t6) answers duck-typed `hazard_hurt_box(at, radius) -> HurtBox` instead of the centre test: null (the blast does not
## touch the hull, nothing is open, or it is dying) skips it and does not count. See `HullReach`. The `exempt_group` test on the ship is first.
static func pulse_damage(tree: SceneTree, at: Vector2, radius: float, damage: int, exempt_group: StringName = &"") -> int:
	if tree == null:
		return 0
	var hit := 0
	var seen := {}
	for group in [&"enemies", &"player"]:
		for node in tree.get_nodes_in_group(group):
			var ship := node as Node2D
			if ship == null or seen.has(ship) or ship.is_queued_for_deletion():
				continue
			seen[ship] = true
			if exempt_group != &"" and ship.is_in_group(exempt_group):
				continue
			var box: HurtBox = null
			if ship.has_method(&"hazard_hurt_box"):
				box = ship.hazard_hurt_box(at, radius)
			elif ship.global_position.distance_to(at) <= radius:
				box = hurt_box_of(ship)
			if box == null:
				continue
			box.received_damage.emit(damage)
			hit += 1
	return hit


static func _info(node) -> HazardInfo:
	if not is_instance_valid(node) or not node.has_method(&"hazard_info"):
		return null
	return node.hazard_info() as HazardInfo
