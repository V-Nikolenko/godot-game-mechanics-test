## ShapeGap — how far a point is from a `HurtBox`'s shapes (`HullReach.gap()`'s maths, Phase 19 t6 / t17).
##
## A leaf on purpose: the enemy energy weapons read it, and they must not name `HullReach`, which names `ModularHull` and so, through the
## turret mounts, the weapons themselves (a script cycle fails the import with "Parse Error: Busy").
class_name ShapeGap
extends RefCounted


## Distance from [param at] to the nearest enabled shape of [param box], 0 inside; INF with no enabled shape. Exact for `CircleShape2D` and
## `RectangleShape2D` under the shape's global transform (no skew; a circle scaled uniformly). Any other shape is measured to its centre.
static func to_box(box: HurtBox, at: Vector2) -> float:
	var nearest := INF
	if box == null:
		return nearest
	for child in box.get_children():
		var node := child as CollisionShape2D
		if node == null or node.disabled or node.shape == null:
			continue
		nearest = minf(nearest, _shape_gap(node.shape, node.global_transform, at))
	return nearest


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
