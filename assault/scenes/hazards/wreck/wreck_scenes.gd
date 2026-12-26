## The wreck scene for a dying ship's size (plan §2.8, §2.10), and the broken-hull pieces of a capital ship (Phase 19).
## Static; `BaseEnemy._maybe_leave_wreck()` calls `scene_for()` from the death hook.
class_name WreckScenes
extends RefCounted

enum Size { SMALL, MEDIUM, LARGE }

const _INERT: Array[PackedScene] = [
	preload("res://assault/scenes/hazards/wreck/wreck_small.tscn"),
	preload("res://assault/scenes/hazards/wreck/wreck_medium.tscn"),
	preload("res://assault/scenes/hazards/wreck/wreck_large.tscn"),
]
## One explosive wreck for every size.
const _EXPLOSIVE: PackedScene = preload("res://assault/scenes/hazards/wreck/wreck_explosive.tscn")

## Open Space drift of a piece away from the ship's centre, px/s.
const CAPITAL_DRIFT := 8.0
## Ship kind -> its pieces as [scene, offset in the ship's own frame (nose = +y)]. Every gap is wider than the player.
## The Fortress's sit 130 px out at 330, 90 and 210 degrees, the sectors their art was cut from.
const _CAPITAL := {
	&"heavy_gunship": [
		[preload("res://assault/scenes/hazards/wreck/capital/heavy_gunship.tscn"), Vector2.ZERO],
	],
	&"carrier": [
		[preload("res://assault/scenes/hazards/wreck/capital/carrier_bow.tscn"), Vector2(0, 100)],
		[preload("res://assault/scenes/hazards/wreck/capital/carrier_stern.tscn"), Vector2(0, -100)],
	],
	&"dreadnought": [
		[preload("res://assault/scenes/hazards/wreck/capital/dreadnought_bow.tscn"), Vector2(0, 190)],
		[preload("res://assault/scenes/hazards/wreck/capital/dreadnought_mid.tscn"), Vector2.ZERO],
		[preload("res://assault/scenes/hazards/wreck/capital/dreadnought_stern.tscn"), Vector2(0, -190)],
	],
	&"space_fortress": [
		[preload("res://assault/scenes/hazards/wreck/capital/fortress_a.tscn"), Vector2(112.5833, -65.0)],
		[preload("res://assault/scenes/hazards/wreck/capital/fortress_b.tscn"), Vector2(0, 130)],
		[preload("res://assault/scenes/hazards/wreck/capital/fortress_c.tscn"), Vector2(-112.5833, -65.0)],
	],
}

## The last `Wreck.piece_group` handed out, one per dead ship.
static var _last_group: int = 0


## The scene for [param size] (a `Size`), or null for an unknown size. [param explosive] returns the explosive wreck.
static func scene_for(size: int, explosive: bool) -> PackedScene:
	if size < 0 or size >= _INERT.size():
		return null
	return _EXPLOSIVE if explosive else _INERT[size]


## The pieces of a dead ship of [param kind], each `{scene, offset, drift}` in the ship's own frame; empty for an unknown kind.
static func capital_pieces(kind: StringName) -> Array[Dictionary]:
	var pieces: Array[Dictionary] = []
	for row: Array in _CAPITAL.get(kind, []):
		var offset: Vector2 = row[1]
		pieces.append({"scene": row[0], "offset": offset, "drift": offset.normalized() * CAPITAL_DRIFT})
	return pieces


## Leaves [param kind]'s broken hull in [param container], laid out around [param at] turned by [param rot], every piece
## with the inherited [param velocity] plus its own outward drift, all in one new `piece_group`. Attached deferred
## (`Wreck.spawn_into()`), so it is safe inside a physics callback. Returns the pieces; none for an unknown kind.
static func spawn_capital(kind: StringName, container: Node, at: Vector2, rot: float, velocity: Vector2) -> Array[Wreck]:
	var wrecks: Array[Wreck] = []
	var pieces := capital_pieces(kind)
	if pieces.is_empty():
		return wrecks
	_last_group += 1
	for piece in pieces:
		var wreck := (piece["scene"] as PackedScene).instantiate() as Wreck
		wreck.piece_group = _last_group
		wreck.drift_velocity = velocity + (piece["drift"] as Vector2).rotated(rot)
		wreck.spawn_into(container, at + (piece["offset"] as Vector2).rotated(rot), rot)
		wrecks.append(wreck)
	return wrecks
