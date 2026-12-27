## HullReach — how far a blast or pulse is from a big ship's hull, and which part pays for it (Phase 19 t6,
## docs/plans/cmug2tp2h00abm52wh93kw10d/3-plan.md §2.6). A heavy ship is too big for the centre-distance rule: a mine on the Carrier's bow is
## 160 px from its centre. So `Hazards.pulse_damage()` and `EmpPulse` ask the ship instead, and the four heavies answer with these.
##
## Pure reads: nothing here damages or moves anything.
class_name HullReach
extends RefCounted


## `ShapeGap.to_box()`: distance from [param at] to the nearest enabled shape of [param box], 0 inside; INF with none.
static func gap(box: HurtBox, at: Vector2) -> float:
	return ShapeGap.to_box(box, at)


## The live, vulnerable part of [param hull] whose hurtbox has the smallest `gap()` to [param at]; the first in tree order on a tie; null when
## none is open. The part need not be inside the blast: the caller has already asked whether the blast touches the hull.
static func nearest_open_part(hull: ModularHull, at: Vector2) -> EnemyModule:
	var found: EnemyModule = null
	var found_gap := INF
	for part in open_parts(hull):
		var d := gap(part.hurt_box, at)
		if d < found_gap:
			found = part
			found_gap = d
	return found


## The parts of [param hull] that can be damaged now (live and vulnerable, with a hurtbox), in tree order.
static func open_parts(hull: ModularHull) -> Array[EnemyModule]:
	var out: Array[EnemyModule] = []
	if hull == null:
		return out
	for part in hull.modules():
		if not part.is_destroyed() and part.is_vulnerable() and part.hurt_box != null:
			out.append(part)
	return out


## The hurtboxes of `open_parts()`: what an enemy beam or ring crossing [param hull] can damage (`beam_hurt_boxes()`, Phase 19 t17).
static func open_hurt_boxes(hull: ModularHull) -> Array[HurtBox]:
	var out: Array[HurtBox] = []
	for part in open_parts(hull):
		out.append(part.hurt_box)
	return out
