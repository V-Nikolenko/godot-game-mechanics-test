## A guided projectile's way round cover (docs/plans/cmug2tp2h00abm52wh93kw10d/3-plan.md §2.5). One per projectile life, `reset()` with
## it. It never moves anything: `steer_point()` answers where the projectile should turn towards, and its own turn rate does the rest, so a
## launch too close to a big wreck still hits it.
##
## - **Find.** Two rays run along the flight line, one past each side of the body (one centre ray misses a wreck the body clips), through
##   `LineOfSight.first_blocker()`, every `RECHECK_TICKS` calls while nothing is held.
## - **Hold.** The blocker is kept by instance id and re-read, with no ray, until it is gone, behind, or cleared by the body and
##   `PASS_MARGIN`. Letting go as soon as the thin line is clear turns the projectile back into the edge.
## - **Side.** Chosen when a blocker is first found and remembered for the life, so it never changes sides on one wreck.
## - **Cover still works up close:** a player within `HUG_RANGE` of the blocker's edge is not gone round.
##
## Outside a physics frame, or with no hazard and no asteroid, it answers the goal itself and casts nothing.
class_name CoverDetour
extends RefCounted

## While nothing is held, look every this many calls.
const RECHECK_TICKS := 3
## px each ray runs outside the body.
const RAY_MARGIN := 4.0
## px past the body by which the flight line must clear a held blocker before it is let go.
const PASS_MARGIN := 12.0
## px past the blocker and the body that the point beside it lies.
const CLEARANCE := 24.0
const HUG_RANGE := 90.0

## Rays cast this life.
var rays_cast: int = 0

var _held_id: int = 0
## Blocker instance id -> the side it is passed on (+1 / -1 along the flight line's `orthogonal()`).
var _sides: Dictionary = {}
## Calls left until the next look.
var _wait: int = 0


func reset() -> void:
	rays_cast = 0
	_held_id = 0
	_sides.clear()
	_wait = 0


## The blocker being gone round, or null.
func blocker() -> Node2D:
	if _held_id == 0 or not is_instance_id_valid(_held_id):
		return null
	return instance_from_id(_held_id) as Node2D


## The point to steer at from [param from] for [param goal], for a projectile of radius [param body_radius] after a player at
## [param player_pos].
func steer_point(from: Vector2, goal: Vector2, player_pos: Vector2, body_radius: float, tree: SceneTree,
		space: PhysicsDirectSpaceState2D) -> Vector2:
	var line := goal - from
	if not Engine.is_in_physics_frame() or line.length_squared() < 1e-6:
		return goal
	var held := blocker()
	if held != null and not _in_the_way(held, from, goal, body_radius):
		held = null
	if held == null:
		_held_id = 0
		if not _anything_can_block(tree):
			return goal
		if _wait > 0:
			_wait -= 1
			return goal
		_wait = RECHECK_TICKS - 1
		held = _find(from, goal, body_radius, space)
		if held == null:
			return goal
	var radius := LineOfSight.blocker_radius(held)
	var centre := held.global_position
	if player_pos.distance_to(centre) - radius <= HUG_RANGE:
		return goal
	return centre + line.normalized().orthogonal() * float(_sides[_held_id]) * (radius + CLEARANCE + body_radius)


## A launcher's question (§2.5): would a plain shot from [param from] to [param to] die on cover? False outside a physics frame.
static func shot_is_blocked(tree: SceneTree, space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2,
		exclude: Array[RID] = []) -> bool:
	return Engine.is_in_physics_frame() and _anything_can_block(tree) and not LineOfSight.clear(space, from, to, exclude)


## Every blocker is a registered hazard (a wreck) or an asteroid, so with neither there is nothing to cast for.
static func _anything_can_block(tree: SceneTree) -> bool:
	return Hazards.count() > 0 or tree.get_first_node_in_group(LineOfSight.BLOCKER_GROUP) != null


func _in_the_way(held: Node2D, from: Vector2, goal: Vector2, body_radius: float) -> bool:
	if not LineOfSight.blocks(held):
		return false
	var body := held as CollisionObject2D
	if body != null and body.collision_layer & LineOfSight.BLOCK_MASK == 0:
		return false  # a retiring wreck
	var centre := held.global_position
	if (centre - from).dot(goal - from) <= 0.0:
		return false
	var room := LineOfSight.blocker_radius(held) + body_radius + PASS_MARGIN
	return centre.distance_to(Geometry2D.get_closest_point_to_segment(centre, from, goal)) < room


## The nearer of what the two rays meet, taken as the held blocker; null when both are clear.
func _find(from: Vector2, goal: Vector2, body_radius: float, space: PhysicsDirectSpaceState2D) -> Node2D:
	var across := (goal - from).normalized().orthogonal()
	var found: Node2D = null
	var nearest := INF
	for edge: float in [1.0, -1.0]:
		var shift := across * edge * (body_radius + RAY_MARGIN)
		var hit := LineOfSight.first_blocker(space, from + shift, goal + shift)
		rays_cast += 1
		if hit.is_empty():
			continue
		var distance := (from + shift).distance_to(hit.position)
		if distance < nearest:
			nearest = distance
			found = hit.collider as Node2D
	if found == null:
		return null
	_held_id = found.get_instance_id()
	_wait = 0
	if not _sides.has(_held_id):
		_sides[_held_id] = -1.0 if across.dot(found.global_position - from) > 0.0 else 1.0
	return found
