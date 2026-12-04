## Plan §4.7 rows 6-7 (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md): `SpawnPlacement` against the real
## `sector_hub.tscn` — the `EncounterObjective` marker, and the dynamic equivalent of the hub clearance sweep
## (`test_sector_hub_patrol.gd`). The hub is instantiated and never added to the tree.
extends GutTest

const HUB_SCENE: PackedScene = preload("res://open_space/scenes/levels/sector_hub.tscn")
## The largest dynamic member reach: Carrier idle_radius 220 + perceive_radius 1100.
const MAX_REACH := 1320.0
const DISTANCE := 1300.0
const PLAYER_POSITIONS := 64
const HEADINGS := 8


func _interactable_points(hub: Node) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for child: Node in hub.get_children():
		if child is MissionTrigger or child is PickupBase:
			points.append((child as Node2D).position)
	var player := hub.get_node_or_null("PlayerShip") as Node2D
	if player != null:
		points.append(player.position)
	return points


func _objectives(node: Node, out: Array[Vector2]) -> Array[Vector2]:
	if node.is_in_group(&"encounter_objective"):
		out.append((node as Node2D).position)
	for c: Node in node.get_children():
		_objectives(c, out)
	return out


func test_hub_places_one_objective_marker_in_its_group_outside_the_enemy_container() -> void:
	var hub := HUB_SCENE.instantiate()
	var marks: Array[Node] = []
	for c: Node in hub.get_children():
		if c is EncounterObjective:
			marks.append(c)
	assert_eq(marks.size(), 1)
	var mark := marks[0] as EncounterObjective
	assert_true(mark.is_in_group(&"encounter_objective"), "group authored in the scene file")
	assert_eq(mark.position, Vector2(2520, 1040))
	assert_ne(mark.get_parent().name, &"EnemyContainer")
	assert_eq(_objectives(hub, [] as Array[Vector2]).size(), 1)
	hub.free()


func test_every_accepted_point_clears_every_interactable_and_the_view_floor() -> void:
	var hub := HUB_SCENE.instantiate()
	var ctx := PlacementContext.new()
	ctx.interactables = _interactable_points(hub)
	ctx.objectives = _objectives(hub, [] as Array[Vector2])
	assert_gt(ctx.interactables.size(), 15)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261204
	var accepted := 0
	var failed := 0
	var ahead_requests := 0
	var ahead_fallbacks := 0
	var ahead_angle_sum := 0.0
	for _i in range(PLAYER_POSITIONS):
		var pos := Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(2000.0, 6000.0)
		for h in range(HEADINGS):
			var heading := Vector2.RIGHT.rotated(float(h) * TAU / float(HEADINGS))
			ctx.player = TargetInfo.new()
			ctx.player.has_target = true
			ctx.player.position = pos
			ctx.player.velocity = heading * 300.0
			ctx.player.facing = heading
			ctx.anchor = pos + Vector2.RIGHT.rotated(rng.randf() * TAU) * 1500.0
			for rel: int in SpawnPlacement.RelativeTo.values():
				var r := SpawnPlacement.find(rel, DISTANCE, 160.0, MAX_REACH, ctx, rng)
				if rel == SpawnPlacement.RelativeTo.PLAYER_AHEAD:
					ahead_requests += 1
				if not r.ok:
					failed += 1
					continue
				accepted += 1
				var p: Vector2 = r.point
				assert_gte(p.distance_to(pos), ctx.view_floor, "view floor, rel %d" % rel)
				for i: Vector2 in ctx.interactables:
					assert_gte(p.distance_to(i), MAX_REACH, "interactable %s, rel %d" % [i, rel])
				if rel == SpawnPlacement.RelativeTo.PLAYER_AHEAD and r.fallback:
					ahead_fallbacks += 1
					ahead_angle_sum += absf(rad_to_deg(heading.angle_to(p - pos)))
	assert_gt(accepted, 0)
	var mean_angle := ahead_angle_sum / float(maxi(ahead_fallbacks, 1))
	print("spawn placement hub sweep: %d accepted, %d with no placement; PLAYER_AHEAD fell back %d of %d (%.1f%%), mean %.1f deg from ahead"
			% [accepted, failed, ahead_fallbacks, ahead_requests,
			100.0 * float(ahead_fallbacks) / float(ahead_requests), mean_angle])
	hub.free()
