## EnergyHitScan - the static target scan every enemy energy weapon shares (`EnemyBeam`, later `EnergyRing`)
## (docs/plans/cmug23ona0015m52w4t1m73bc/3-plan.md §2.2; task t2).
##
## **Who is hit:** every live node in groups `player`, `allies`, `enemies` and `asteroids` whose hurtbox SHAPE meets the weapon, except the
## weapon's owner set (`is_exempt`: the host and every node in its `owner_group`). Enemy ordnance (rockets, mines) is in none of those groups
## and is never hit.
##
## **How:** `Shape2D.collide()` against each enabled `CollisionShape2D` under the target's hurtbox (`Hazards.hurt_box_of`), with the shape's
## global transform, so circles, rectangles and capsules at any scale and rotation are exact, and no physics step is needed (hand-tickable).
## A hurtbox's `monitoring` is not read: a barrel-roll that switches it off does not dodge a beam, as it never dodged `LaserRay`.
##
## **A capital ship's armour** (Carrier, Space Fortress, Dreadnought; Phase 19 t17) refuses every hit on its root, so such a ship answers
## duck-typed `beam_hurt_boxes() -> Array[HurtBox]` (its open parts, none while dying) and the hit goes to the part the weapon crosses
## (`deliver()`). The ship, not the part, is what is exempted and rate-limited, so a ship's own weapons never touch its parts.
##
## **Damage** is a direct emit (`HurtBox.received_damage.emit`), like every beam in the project: it skips `EnemyShield` absorbers and
## `HurtBox.accepted_damage_types`; the target's own handler decides the rest (a plated Ram refuses it, the player's i-frames and shield apply).
class_name EnergyHitScan
extends RefCounted

const VICTIM_GROUPS: Array[StringName] = [&"player", &"allies", &"enemies", &"asteroids"]


## Every live node in the victim groups, once each, skipping any queued for deletion.
static func candidates(tree: SceneTree) -> Array[Node2D]:
	var out: Array[Node2D] = []
	if tree == null:
		return out
	var seen := {}
	for group in VICTIM_GROUPS:
		for node in tree.get_nodes_in_group(group):
			var target := node as Node2D
			if target == null or seen.has(target) or target.is_queued_for_deletion():
				continue
			seen[target] = true
			out.append(target)
	return out


## True when [param target] belongs to the weapon's owner set: it is [param host], or [param owner_group] is set and it is in that group.
static func is_exempt(target: Node, host: Node, owner_group: StringName) -> bool:
	if target == null:
		return true
	if host != null and target == host:
		return true
	return owner_group != &"" and target.is_in_group(owner_group)


## True when [param band] at [param band_xform] (global) overlaps any enabled hurtbox shape of [param target]. False with no hurtbox.
static func hits_band(band: Shape2D, band_xform: Transform2D, target: Node) -> bool:
	return _box_meets(Hazards.hurt_box_of(target), band, band_xform)


## The radius about [param target]'s position that encloses every enabled hurtbox shape (the farthest corner of each shape's rect from
## the shape's origin, scaled), so an off-centre shape is never under-estimated. 0 with no hurtbox.
static func bounding_radius(target: Node2D) -> float:
	var r := 0.0
	for cs in _box_shapes(Hazards.hurt_box_of(target)):
		r = maxf(r, cs.global_position.distance_to(target.global_position) + _shape_radius(cs))
	return r


## Emits [param damage] on the hurtbox that takes an energy hit on [param target]. False (and nothing emitted) when there is none: no
## hurtbox, or an armoured ship with no open part met (`flash_armour()` is the caller's answer to that).
##
## An ordinary target takes it on its own hurtbox. One that answers `beam_hurt_boxes()` takes it on the offered box nearest [param origin]
## (the emitter, the ring's centre) among those the weapon meets: with [param bands], the boxes one of them overlaps (a beam); with none,
## the boxes whose distance span from [param origin] meets [param reach] = (inner, outer) (a ring).
static func deliver(target: Node, damage: int, bands: Array[Shape2D] = [], xforms: Array[Transform2D] = [],
		origin: Vector2 = Vector2.ZERO, reach: Vector2 = Vector2(0.0, INF)) -> bool:
	var hurt := Hazards.hurt_box_of(target)
	if target != null and target.has_method(&"beam_hurt_boxes"):
		hurt = _part_box(target, bands, xforms, origin, reach)
	if hurt == null:
		return false
	hurt.received_damage.emit(damage)
	return true


## The armour's flash: emits [param damage] on the hurtbox of a [param target] that answers `beam_hurt_boxes()`, whose own rule refuses it.
## Nothing for any other target. A flash is not a hit: the weapon does not count it against the ship.
static func flash_armour(target: Node, damage: int) -> void:
	if target == null or not target.has_method(&"beam_hurt_boxes"):
		return
	var hurt := Hazards.hurt_box_of(target)
	if hurt != null:
		hurt.received_damage.emit(damage)


static func _part_box(target: Node, bands: Array[Shape2D], xforms: Array[Transform2D], origin: Vector2, reach: Vector2) -> HurtBox:
	var found: HurtBox = null
	var found_gap := INF
	for box: HurtBox in target.call(&"beam_hurt_boxes"):
		var gap := ShapeGap.to_box(box, origin)
		if gap >= found_gap:
			continue
		var met := false
		if bands.is_empty():
			# The far side of the box, over-estimated by the circle round it.
			met = gap <= reach.y and origin.distance_to(box.global_position) + _box_radius(box) >= reach.x
		else:
			for i in bands.size():
				if _box_meets(box, bands[i], xforms[i]):
					met = true
					break
		if met:
			found = box
			found_gap = gap
	return found


static func _box_meets(box: HurtBox, band: Shape2D, band_xform: Transform2D) -> bool:
	for cs in _box_shapes(box):
		if band.collide(band_xform, cs.shape, cs.global_transform):
			return true
	return false


## `bounding_radius()` of one hurtbox about its own position.
static func _box_radius(box: HurtBox) -> float:
	var r := 0.0
	for cs in _box_shapes(box):
		r = maxf(r, cs.global_position.distance_to(box.global_position) + _shape_radius(cs))
	return r


## The radius about the shape's origin that encloses it: the farthest corner of its rect, scaled.
static func _shape_radius(cs: CollisionShape2D) -> float:
	var xf := cs.global_transform
	var rect := cs.shape.get_rect()
	var far := 0.0
	for corner: Vector2 in [rect.position, rect.position + Vector2(rect.size.x, 0.0), rect.position + Vector2(0.0, rect.size.y), rect.end]:
		far = maxf(far, corner.length())
	return far * maxf(absf(xf.get_scale().x), absf(xf.get_scale().y))


static func _box_shapes(box: HurtBox) -> Array[CollisionShape2D]:
	var out: Array[CollisionShape2D] = []
	if box == null:
		return out
	for child in box.get_children():
		var cs := child as CollisionShape2D
		if cs != null and not cs.disabled and cs.shape != null:
			out.append(cs)
	return out
