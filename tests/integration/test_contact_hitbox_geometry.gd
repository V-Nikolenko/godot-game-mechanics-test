## Invariant test: every scene-authored contact `HitBox` describes the same hull as the body it
## sits next to — the same `Shape2D` resource AND the node transform that sizes and places it.
##
## NOT characterization. A contact box that is a different size from the ship the player can see
## is a defect, not a quirk to pin: the gunship's hull is 41.5 px wide and its ram box was once
## built at 18 px, so 62 % of the heaviest ship in the roster passed through the player like a
## ghost.
##
## ── Why this file exists ─────────────────────────────────────────────────────────────────────
##
## A `Shape2D` is a resource; it carries the radius but NOT the `CollisionShape2D.scale` that
## multiplies it at runtime. Ten scenes author a `ContactHitBox` node whose `CollisionShape2D`
## must reference the exact same `SubResource` shape id as the body's `CollisionShape2D`, and copy
## its `scale`, or the entity ends up with a contact box at the *unscaled* radius. This file is
## what keeps a scene edit from getting that wrong.
##
## ── Harness notes ────────────────────────────────────────────────────────────────────────────
##
## The harness is `test_enemy_contact_damage.gd`'s, with one deliberate difference: `_spawn()` and
## `_contact_hitbox()` are typed **`Node2D`**, not `BaseEnemy`. `AllyFighter` is
## `class_name AllyFighter extends CharacterBody2D` (`ally_fighter.gd:1-2`) and is not a
## `BaseEnemy`, so the enemy-typed harness would fail its row with "root is not a BaseEnemy" — a
## failure that looks exactly like the bug under test but is not one. `ally_fighter` must stay in
## the roster regardless: it is the only ally in this family.
##
## Otherwise the same three rules apply as in `test_enemy_contact_damage.gd`: each entity gets a
## throwaway container `Node2D` parent (effects and the bullet pool scribble on `get_parent()`),
## each is added to the tree so `_ready()` runs, and only DIRECT children are searched for the
## `HitBox` (bullets carry their own, under the pool; a modular boss's parts carry theirs, under
## `Modules`).
##
## ── Completeness guard (Enemy rework phase 2, t1) ────────────────────────────────────────────
##
## `ROSTER` is hand-maintained, so a new `BaseEnemy` scene under `assault/scenes/enemies/` would
## silently escape this sweep. `test_every_baseenemy_scene_is_in_the_roster` closes that gap with
## the same directory-sweep shape `test_enemy_hurtbox_geometry.gd`'s guard uses, scoped to
## `BaseEnemy`-rooted scenes only — `ally_fighter` stays in `ROSTER` above for the geometry sweep
## itself, but the guard never requires it, since it lives under `allies/`, not `enemies/`.
extends GutTest

## `scene`: the entity to instantiate. `no_hitbox`: expected to carry no contact HitBox at all.
const ROSTER: Array[Dictionary] = [
	{
		"name": "ally_fighter",
		"scene": "res://assault/scenes/allies/ally_fighter/ally_fighter.tscn",
	},
	{
		"name": "bomber",
		"scene": "res://assault/scenes/enemies/bomber/bomber.tscn",
	},
	{
		"name": "missile_corvette",
		"scene": "res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn",
	},
	{
		"name": "support_ship",
		"scene": "res://assault/scenes/enemies/support_ship/support_ship.tscn",
	},
	{
		"name": "mine_layer",
		"scene": "res://assault/scenes/enemies/mine_layer/mine_layer.tscn",
	},
	{
		"name": "defense_turret",
		"scene": "res://assault/scenes/enemies/defense_turret/defense_turret.tscn",
		"no_hitbox": true,
	},
	{
		"name": "power_source",
		"scene": "res://assault/scenes/enemies/power_source/power_source.tscn",
		"no_hitbox": true,
	},
	{
		"name": "shield_generator",
		"scene": "res://assault/scenes/enemies/shield_generator/shield_generator.tscn",
		"no_hitbox": true,
	},
	{
		"name": "laser_emitter",
		"scene": "res://assault/scenes/enemies/laser_emitter/laser_emitter.tscn",
		"no_hitbox": true,
	},
	{
		"name": "heavy_emplacement",
		"scene": "res://assault/scenes/enemies/heavy_emplacement/heavy_emplacement.tscn",
		"no_hitbox": true,
	},
	{
		"name": "twin_laser_drone",
		"scene": "res://assault/scenes/enemies/twin_laser_drone/twin_laser_drone.tscn",
	},
	{
		"name": "laser_tender",
		"scene": "res://assault/scenes/enemies/laser_tender/laser_tender.tscn",
	},
	{
		"name": "hacker_frigate",
		"scene": "res://assault/scenes/enemies/hacker_frigate/hacker_frigate.tscn",
	},
	{
		"name": "hacker_disruptor",
		"scene": "res://assault/scenes/enemies/hacker_disruptor/hacker_disruptor.tscn",
	},
	{
		"name": "jamming_structure",
		"scene": "res://assault/scenes/enemies/jamming_structure/jamming_structure.tscn",
		"no_hitbox": true,
	},
	{
		"name": "sector_jammer",
		"scene": "res://assault/scenes/enemies/sector_jammer/sector_jammer.tscn",
		"no_hitbox": true,
	},
	{
		"name": "pulsed_jammer",
		"scene": "res://assault/scenes/enemies/pulsed_jammer/pulsed_jammer.tscn",
		"no_hitbox": true,
	},
	{
		"name": "bonus_drone",
		"scene": "res://assault/scenes/enemies/bonus_drone/bonus_drone.tscn",
		"no_hitbox": true,
	},
	{
		"name": "salvage_drone",
		"scene": "res://assault/scenes/enemies/salvage_drone/salvage_drone.tscn",
		"no_hitbox": true,
	},
	{
		"name": "razor_drone",
		"scene": "res://assault/scenes/enemies/razor_drone/razor_drone.tscn",
	},
	{
		"name": "heavy_gunship",
		"scene": "res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn",
	},
	{
		"name": "carrier",
		"scene": "res://assault/scenes/enemies/carrier/carrier.tscn",
	},
	{
		"name": "space_fortress",
		"scene": "res://assault/scenes/enemies/space_fortress/space_fortress.tscn",
	},
	{
		"name": "dreadnought",
		"scene": "res://assault/scenes/enemies/dreadnought/dreadnought.tscn",
	},
	{
		"name": "gatling_interceptor",
		"scene": "res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor.tscn",
	},
	{
		"name": "fighter",
		"scene": "res://assault/scenes/enemies/fighter/fighter.tscn",
	},
	{
		"name": "ram_corvette",
		"scene": "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn",
	},
	{
		"name": "sniper",
		"scene": "res://assault/scenes/enemies/sniper/sniper.tscn",
	},
	{
		"name": "swarm_drone",
		"scene": "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn",
	},
	# Not enemies, but the same shared-shape rule (phase 6 plan §2.8); `debris_drift.tscn` has no body, so it is not here.
	{
		"name": "wreck_small",
		"scene": "res://assault/scenes/hazards/wreck/wreck_small.tscn",
	},
	{
		"name": "wreck_medium",
		"scene": "res://assault/scenes/hazards/wreck/wreck_medium.tscn",
	},
	{
		"name": "wreck_large",
		"scene": "res://assault/scenes/hazards/wreck/wreck_large.tscn",
	},
	{
		"name": "wreck_explosive",
		"scene": "res://assault/scenes/hazards/wreck/wreck_explosive.tscn",
	},
	{
		"name": "structure_satellite",
		"scene": "res://assault/scenes/hazards/wreck/structure_satellite.tscn",
	},
	{
		"name": "structure_cargo_platform",
		"scene": "res://assault/scenes/hazards/wreck/structure_cargo_platform.tscn",
	},
	{
		"name": "structure_station_module",
		"scene": "res://assault/scenes/hazards/wreck/structure_station_module.tscn",
	},
	{
		"name": "capital_heavy_gunship",
		"scene": "res://assault/scenes/hazards/wreck/capital/heavy_gunship.tscn",
	},
	{
		"name": "capital_carrier_bow",
		"scene": "res://assault/scenes/hazards/wreck/capital/carrier_bow.tscn",
	},
	{
		"name": "capital_carrier_stern",
		"scene": "res://assault/scenes/hazards/wreck/capital/carrier_stern.tscn",
	},
	{
		"name": "capital_dreadnought_bow",
		"scene": "res://assault/scenes/hazards/wreck/capital/dreadnought_bow.tscn",
	},
	{
		"name": "capital_dreadnought_mid",
		"scene": "res://assault/scenes/hazards/wreck/capital/dreadnought_mid.tscn",
	},
	{
		"name": "capital_dreadnought_stern",
		"scene": "res://assault/scenes/hazards/wreck/capital/dreadnought_stern.tscn",
	},
	{
		"name": "capital_fortress_a",
		"scene": "res://assault/scenes/hazards/wreck/capital/fortress_a.tscn",
	},
	{
		"name": "capital_fortress_b",
		"scene": "res://assault/scenes/hazards/wreck/capital/fortress_b.tscn",
	},
	{
		"name": "capital_fortress_c",
		"scene": "res://assault/scenes/hazards/wreck/capital/fortress_c.tscn",
	},
]

## Top-level directories only — see `test_enemy_hurtbox_geometry.gd`'s `_ENEMY_DIRS` for why.
const _ENEMY_ROOT := "res://assault/scenes/enemies"


## Typed `Node2D`, not `BaseEnemy` — see the harness note in the file header.
func _spawn(entry: Dictionary) -> Node2D:
	var container := Node2D.new()
	add_child_autofree(container)
	var scene: PackedScene = load(entry["scene"]) as PackedScene
	assert_not_null(scene, "%s: scene failed to load" % entry["name"])
	var entity := scene.instantiate() as Node2D
	assert_not_null(entity, "%s: root is not a Node2D" % entry["name"])
	container.add_child(entity)
	return entity


## Direct children only — see the harness note in the file header.
func _contact_hitbox(entity: Node2D) -> HitBox:
	for child in entity.get_children():
		var hb := child as HitBox
		if hb != null:
			return hb
	return null


## The `CollisionShape2D` the scene author drew to describe the hull. All four call sites read it
## by this exact name (`get_node_or_null("CollisionShape2D")`).
func _body_shape_node(entity: Node2D) -> CollisionShape2D:
	return entity.get_node_or_null("CollisionShape2D") as CollisionShape2D


func test_every_contact_hitbox_matches_its_body_shape() -> void:
	for entry in ROSTER:
		if entry.get("no_hitbox", false):
			continue
		var entity := _spawn(entry)
		var body := _body_shape_node(entity)
		assert_not_null(body, "%s: has no body CollisionShape2D" % entry["name"])
		var hb := _contact_hitbox(entity)
		assert_not_null(hb, "%s: has no contact HitBox as a direct child" % entry["name"])
		if body == null or hb == null:
			continue

		var shape_nodes: Array[CollisionShape2D] = []
		for child in hb.get_children():
			var cs := child as CollisionShape2D
			if cs != null:
				shape_nodes.append(cs)
		assert_eq(
			shape_nodes.size(),
			1,
			"%s: contact HitBox must have exactly one CollisionShape2D child" % entry["name"]
		)
		if shape_nodes.size() != 1:
			continue

		assert_eq(
			shape_nodes[0].shape,
			body.shape,
			"%s: contact HitBox must use the body's own Shape2D resource" % entry["name"]
		)
		assert_eq(
			shape_nodes[0].transform,
			body.transform,
			(
				"%s: contact HitBox must carry the body's transform — a Shape2D alone drops the "
				+ "scale that sizes it, making the ram box smaller than the visible hull"
			) % entry["name"]
		)


## Guard against this file quietly becoming a test of nothing. Four of the roster's entities
## author their body at `scale = 1`, where the assertion above passes even unfixed. If the scaled
## scenes were ever re-authored at true size the sweep would still be green while asserting
## nothing. Mirrors the vacuity guard in `test_enemy_contact_damage.gd`.
func test_the_roster_contains_a_scaled_body_or_this_file_is_vacuous() -> void:
	var scaled: Array[String] = []
	for entry in ROSTER:
		var entity := _spawn(entry)
		var body := _body_shape_node(entity)
		if body != null and body.transform != Transform2D.IDENTITY:
			scaled.append(entry["name"])
	assert_gt(
		scaled.size(),
		0,
		"no roster entity has a non-identity body transform, so the geometry sweep asserts nothing"
	)


## The one case the transform-copy design genuinely cannot represent: a non-uniform scale on a
## circle has no equivalent shape, so the physics server would silently produce a hull that is not
## the one the author drew. No scene uses one today; this makes that a gate failure rather than a
## mystery bug.
func test_no_body_collision_shape_uses_non_uniform_scale() -> void:
	for entry in ROSTER:
		var entity := _spawn(entry)
		var body := _body_shape_node(entity)
		if body == null:
			continue
		assert_almost_eq(
			body.scale.x,
			body.scale.y,
			0.0001,
			(
				"%s: body CollisionShape2D has a non-uniform scale, which a copied transform "
				+ "cannot faithfully reproduce on every Shape2D type"
			) % entry["name"]
		)


## The deliberate exception must survive the refactor: `bonus_drone` overrides the helper to add
## nothing at all, which is the correct realisation of its `collision_damage = 0`.
func test_bonus_drone_still_has_no_contact_hitbox() -> void:
	for entry in ROSTER:
		if not entry.get("no_hitbox", false):
			continue
		var entity := _spawn(entry)
		assert_null(
			_contact_hitbox(entity),
			"%s: is declared contact-harmless but carries a HitBox" % entry["name"]
		)


## A ram deals CONTACT damage, not LASER — leaving `damage_type` unauthored on a `ContactHitBox`
## node would fall back to the `HitBox` default (`LASER`), silently typing every ram in the game
## as laser fire. Harmless only because the player's `HurtBox` accepts every damage type; the
## moment anything filters on damage type, a laser-immune target would also become ram-immune for
## no visible reason.
func test_every_contact_hitbox_is_typed_as_contact_damage() -> void:
	for entry in ROSTER:
		if entry.get("no_hitbox", false):
			continue
		var entity := _spawn(entry)
		var hb := _contact_hitbox(entity)
		assert_not_null(hb, "%s: has no contact HitBox as a direct child" % entry["name"])
		if hb == null:
			continue
		assert_eq(
			hb.damage_type,
			HitBox.DamageType.CONTACT,
			"%s: contact HitBox must be typed CONTACT, not the HitBox default of LASER" % entry["name"]
		)


# ── Completeness guard ────────────────────────────────────────────────────────

## Every `<dir>/<dir>.tscn` under `assault/scenes/enemies` whose root is a `BaseEnemy` must be in
## `ROSTER`, or its contact HitBox geometry could drift from its body collider unnoticed. Same
## sweep shape as `test_enemy_hurtbox_geometry.gd:317-336`, scoped to `BaseEnemy` roots only.
func test_every_baseenemy_scene_is_in_the_roster() -> void:
	var rostered: Array[String] = []
	for entry in ROSTER:
		rostered.append(entry["scene"])
	var dir := DirAccess.open(_ENEMY_ROOT)
	assert_not_null(dir, "cannot open %s" % _ENEMY_ROOT)
	if dir == null:
		return
	for sub in dir.get_directories():
		var scene_path := "%s/%s/%s.tscn" % [_ENEMY_ROOT, sub, sub]
		if not ResourceLoader.exists(scene_path):
			continue
		var scene: PackedScene = load(scene_path) as PackedScene
		var probe: Node = scene.instantiate()
		var is_base_enemy: bool = probe is BaseEnemy
		probe.free()
		if not is_base_enemy:
			continue
		assert_true(
			rostered.has(scene_path),
			(
				"%s has a BaseEnemy root but is not in this file's ROSTER, so its contact HitBox "
				+ "geometry is unchecked. Add it."
			) % scene_path
		)
