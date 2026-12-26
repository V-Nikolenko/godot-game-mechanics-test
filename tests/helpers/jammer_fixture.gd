## A lit, always-on jammer field built from props, for the rows that ask what ordnance does about one (Phase 19 §2.4). Its info is written as it
## enters the tree and it registers with `Hazards` until it leaves it, so no frame has to run.
extends RefCounted


static func lit(parent: Node, at: Vector2, radius: float) -> HazardField:
	var field := HazardField.new()
	field.kind = &"jammer"
	field.radius = radius
	field.avoid_weight = 0.0
	field.disables_abilities = true
	field.position = at
	parent.add_child(field)
	return field
