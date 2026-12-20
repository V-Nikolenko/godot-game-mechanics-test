class_name AssaultFrame
extends RefCounted
## Where a route's view pixels sit in the world (Phase 15 t3, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.4). Static.
##
## A route point is a view pixel: (0, 0) is the top-left of the 1280 x 720 frame the route is anchored to. World =
## `origin(tree, anchor)` + point, fixed once when the ship spawns. The camera's pan is read **without its shake**
## (`ArenaCamera.follow_offset()`), so a ship spawned while the screen shakes is not displaced by it. No `WORLD_SCALE`.

## How a route's frame is placed in the world at spawn. Append-only.
## VIEW_AT_SPAWN: the view the camera shows at the spawn tick (shake excluded). WORLD_X_VIEW_Y: x in world pixels, y in that
## view. WORLD: the world itself, (0, 0).
enum RouteSpawnAnchor { VIEW_AT_SPAWN, WORLD_X_VIEW_Y, WORLD }

const VIEW_SIZE := Vector2(1280.0, 720.0)


static func view_size() -> Vector2:
	return VIEW_SIZE


## The camera a route is anchored to: the Assault `ArenaCamera` (found through `EnemyWorld.arena()`, the one lookup of its
## group), else the root viewport's current `Camera2D` (a few tests use a plain one), else null.
static func camera(tree: SceneTree) -> Camera2D:
	if tree == null:
		return null
	var arena := EnemyWorld.arena(tree)
	if arena is ArenaCamera:
		return arena as ArenaCamera
	return tree.root.get_camera_2d()


static func has_camera(tree: SceneTree) -> bool:
	return camera(tree) != null


## The camera's pan, shake excluded: `follow_offset()` on an `ArenaCamera`, `offset` on any other `Camera2D`.
static func view_offset(cam: Camera2D) -> Vector2:
	if cam is ArenaCamera:
		return (cam as ArenaCamera).follow_offset()
	return cam.offset


## The world position of view pixel (0, 0) for `anchor`; ZERO with no camera (routes are Assault-only).
static func origin(tree: SceneTree, anchor: RouteSpawnAnchor) -> Vector2:
	if anchor == RouteSpawnAnchor.WORLD:
		return Vector2.ZERO
	var cam := camera(tree)
	if cam == null:
		return Vector2.ZERO
	var v := cam.global_position + view_offset(cam) - VIEW_SIZE * 0.5
	if anchor == RouteSpawnAnchor.WORLD_X_VIEW_Y:
		return Vector2(0.0, v.y)
	return v
