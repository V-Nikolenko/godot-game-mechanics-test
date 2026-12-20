## The world a `SpawnPlacement` call reads, filled by the director (the placement functions never touch
## the tree). Raw world px (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.10).
class_name PlacementContext
extends RefCounted

var player: TargetInfo = TargetInfo.new()
## The hub centre; the sector is `sector_radius` round it.
var origin: Vector2 = Vector2.ZERO
var sector_radius: float = 6000.0
## No point may lie closer than this to the player, in every mode.
var view_floor: float = 1200.0
## Every MissionTrigger, PickupBase and the player spawn point of the hub.
var interactables: Array[Vector2] = []
## Group `encounter_objective` positions.
var objectives: Array[Vector2] = []
## OBJECTIVE only resolves round an objective this near the player; otherwise it is PLAYER_AHEAD.
var objective_max_player_distance: float = 2500.0
## The farthest a DYNAMIC / EVENT anchor may lie from the player (passed by the director as `max_from_player`).
var anchor_max_player_distance: float = 2000.0
## The encounter's own anchor, once placed (RelativeTo.ANCHOR is measured from it).
var anchor: Vector2 = Vector2.ZERO
## The anchor of every active encounter, ambient ones included.
var other_anchors: Array[Vector2] = []
var encounter_separation: float = 1200.0
## `HazardInfo`s from `Hazards.around(point, 400)`, gathered by the director.
var hazard_infos: Array = []
var hazard_pad: float = 200.0
