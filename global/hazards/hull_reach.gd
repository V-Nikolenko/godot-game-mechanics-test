## HullReach — how far a blast or pulse is from a big ship's hull, and which part pays for it (Phase 19 t6,
## docs/plans/cmug2tp2h00abm52wh93kw10d/3-plan.md §2.6). A heavy ship is too big for the centre-distance rule: a mine on the Carrier's bow is
## 160 px from its centre. So `Hazards.pulse_damage()` and `EmpPulse` ask the ship instead, and the four heavies answer with these.
##
## Pure reads: nothing here damages or moves anything.
class_name HullReach
extends RefCounted


## Distance from [param at] to the nearest enabled shape of [param box], 0 inside; INF with no enabled shape. Exact for `CircleShape2D` and
## `RectangleShape2D` under the shape's global transform (no skew; a circle scaled uniformly). Any other shape is measured to its centre.
static func gap(box: HurtBox, at: Vector2) -> float:
	var nearest := INF
	if box == null:
		return nearest
	for child in box.get_children():
		var node := child as CollisionShape2D
		if node == null or node.disabled or node.shape == null:
			continue
		nearest = minf(nearest, _shape_gap(node.shape, node.global_transform, at))
	return nearest


## The live, vulnerable part of [param hull] whose hurtbox has the smallest `gap()` to [param at]; the first in tree order on a tie; null when
## none is open. The part need not be inside the blast: the caller has already asked whether the blast touches the hull.
static func nearest_open_part(hull: ModularHull, at: Vector2) -> EnemyModule:
	var found: EnemyModule = null
	var found_gap := INF
	if hull == null:
		return found
	for part in hull.modules():
		if part.is_destroyed() or not part.is_vulnerable():
			continue
		var d := gap(part.hurt_box, at)
		if d < found_gap:
			found = part
			found_gap = d
	return found


static func _shape_gap(shape: Shape2D, xform: Transform2D, at: Vector2) -> float:
	var local := xform.affine_inverse() * at
	if shape is RectangleShape2D:
		var half := (shape as RectangleShape2D).size * 0.5
		# Per-axis clamping stays exact under rotation and scale: the image of the rectangle is still a rectangle.
		return at.distance_to(xform * local.clamp(-half, half))
	if shape is CircleShape2D:
		var radius := (shape as CircleShape2D).radius * xform.x.length()
		return maxf(at.distance_to(xform.origin) - radius, 0.0)
	return at.distance_to(xform.origin)
