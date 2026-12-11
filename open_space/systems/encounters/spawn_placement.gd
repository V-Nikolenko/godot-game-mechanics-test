## Semantic spawn positions (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.10): a point is asked for
## as a `RelativeTo` direction and a distance, never as camera coordinates. Pure static functions over a
## `PlacementContext` and a caller-owned rng; nothing here reads the tree, so every case is unit-testable.
class_name SpawnPlacement
extends RefCounted

## Append-only.
enum RelativeTo { PLAYER_AHEAD, PLAYER_BEHIND, PLAYER_LEFT, PLAYER_RIGHT, ABOVE, BELOW, ANCHOR, OUTSIDE_VIEW, OBJECTIVE }

## At or above this speed the player's velocity is "ahead"; below it the facing is (IDEAS §5.6).
const AHEAD_MIN_SPEED := 60.0
const JITTER_DISTANCE_MAX := 1.25
## The fallback bearings in the order they are tried: nearest the requested direction first (k x 45 degrees).
const FALLBACK_STEPS: Array[int] = [0, 1, 2, 3, 4]


## The player's course: velocity at `AHEAD_MIN_SPEED` and above, else the facing.
static func ahead(ctx: PlacementContext) -> Vector2:
	var v := ctx.player.velocity
	if v.length() >= AHEAD_MIN_SPEED:
		return v.normalized()
	if ctx.player.facing.length_squared() > 0.0:
		return ctx.player.facing.normalized()
	return Vector2.UP


## The nearest objective within `objective_max_player_distance` of the player, or null (as a flag: `ok`).
static func _nearest_objective(ctx: PlacementContext) -> Dictionary:
	var best := INF
	var found := {"ok": false, "point": Vector2.ZERO}
	for o: Vector2 in ctx.objectives:
		var d := o.distance_to(ctx.player.position)
		if d <= ctx.objective_max_player_distance and d < best:
			best = d
			found = {"ok": true, "point": o}
	return found


## The rule that is actually used, the centre the distance is measured from and the base direction.
static func _resolve(rel: int, ctx: PlacementContext) -> Dictionary:
	var player_pos := ctx.player.position
	match rel:
		RelativeTo.PLAYER_BEHIND:
			return {"rule": rel, "centre": player_pos, "dir": -ahead(ctx)}
		RelativeTo.PLAYER_LEFT:
			return {"rule": rel, "centre": player_pos, "dir": ahead(ctx).rotated(-PI / 2.0)}
		RelativeTo.PLAYER_RIGHT:
			return {"rule": rel, "centre": player_pos, "dir": ahead(ctx).rotated(PI / 2.0)}
		RelativeTo.ABOVE:
			return {"rule": rel, "centre": player_pos, "dir": Vector2.UP}
		RelativeTo.BELOW:
			return {"rule": rel, "centre": player_pos, "dir": Vector2.DOWN}
		RelativeTo.OUTSIDE_VIEW:
			return {"rule": rel, "centre": player_pos, "dir": ahead(ctx)}
		RelativeTo.ANCHOR:
			return {"rule": rel, "centre": ctx.anchor, "dir": _toward_player(ctx.anchor, ctx)}
		RelativeTo.OBJECTIVE:
			var obj := _nearest_objective(ctx)
			if obj.ok:
				return {"rule": rel, "centre": obj.point, "dir": _toward_player(obj.point, ctx)}
			return {"rule": RelativeTo.PLAYER_AHEAD, "centre": player_pos, "dir": ahead(ctx)}
	return {"rule": RelativeTo.PLAYER_AHEAD, "centre": player_pos, "dir": ahead(ctx)}


static func _toward_player(from: Vector2, ctx: PlacementContext) -> Vector2:
	var d := ctx.player.position - from
	if d.length_squared() < 0.000001:
		return ahead(ctx)
	return d.normalized()


## The raw point: the centre (player, anchor or nearest objective in reach) plus the base direction rotated by
## `angle_offset_deg`, times `distance`. Not validated.
static func point(rel: int, distance: float, angle_offset_deg: float, ctx: PlacementContext) -> Vector2:
	var r := _resolve(rel, ctx)
	return r.centre + (r.dir as Vector2).rotated(deg_to_rad(angle_offset_deg)) * distance


## True when `p` may hold an encounter member (or, with `max_from_player`, an anchor) whose reach is `reach`.
static func is_valid(p: Vector2, reach: float, ctx: PlacementContext, max_from_player := 0.0) -> bool:
	var from_player := p.distance_to(ctx.player.position)
	if from_player < ctx.view_floor:
		return false
	if max_from_player > 0.0 and from_player > max_from_player:
		return false
	if p.distance_to(ctx.origin) > ctx.sector_radius:
		return false
	for i: Vector2 in ctx.interactables:
		if p.distance_to(i) < reach:
			return false
	for a: Vector2 in ctx.other_anchors:
		if p.distance_to(a) < ctx.encounter_separation:
			return false
	for info: HazardInfo in ctx.hazard_infos:
		if info.contains(p, ctx.hazard_pad):
			return false
	return true


## Finds a valid point: the exact one, then `tries - 1` jittered ones (offset +-`spread_deg`/2, distance x[1, 1.25]),
## then the OUTSIDE_VIEW fallback at the same distance round the player on the 8 bearings, nearest the requested
## direction first (0, +-45, +-90, +-135, 180; one `rng.randf() < 0.5` draw per +- pair). Returns
## `{ok, point, fallback, rule}`; `rule` is the `RelativeTo` actually used (PLAYER_AHEAD for an OBJECTIVE with no
## objective in reach, OUTSIDE_VIEW on the fallback). `ok` false means everything was blocked: the caller defers.
static func find(rel: int, distance: float, spread_deg: float, reach: float, ctx: PlacementContext,
		rng: RandomNumberGenerator, tries := 8, max_from_player := 0.0) -> Dictionary:
	var resolved := _resolve(rel, ctx)
	var rule: int = resolved.rule
	var exact := point(rel, distance, 0.0, ctx)
	if is_valid(exact, reach, ctx, max_from_player):
		return {"ok": true, "point": exact, "fallback": false, "rule": rule}
	for _i in range(maxi(tries - 1, 0)):
		var offset := rng.randf_range(-spread_deg * 0.5, spread_deg * 0.5)
		var scale := rng.randf_range(1.0, JITTER_DISTANCE_MAX)
		var candidate := point(rel, distance * scale, offset, ctx)
		if is_valid(candidate, reach, ctx, max_from_player):
			return {"ok": true, "point": candidate, "fallback": false, "rule": rule}
	var base_dir := exact - ctx.player.position
	base_dir = ahead(ctx) if base_dir.length_squared() < 0.000001 else base_dir.normalized()
	for k in FALLBACK_STEPS:
		var steps: Array[float] = [float(k) * 45.0]
		if k > 0 and k < 4:
			steps = [float(k) * 45.0, -float(k) * 45.0]
			if rng.randf() < 0.5:
				steps.reverse()
		for deg: float in steps:
			var p := ctx.player.position + base_dir.rotated(deg_to_rad(deg)) * distance
			if is_valid(p, reach, ctx, max_from_player):
				return {"ok": true, "point": p, "fallback": true, "rule": RelativeTo.OUTSIDE_VIEW}
	if OS.is_stdout_verbose():
		print("SpawnPlacement.find: no valid point for rule %d at %.0f px" % [rule, distance])
	return {"ok": false, "point": Vector2.ZERO, "fallback": false, "rule": rule}
