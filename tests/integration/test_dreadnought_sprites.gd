## Phase 12 art (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.13; task t13): the Dreadnought hull, every part's intact art and wreck stump, the engine plumes,
## the list smoke, the critical overlay and the chunks a destroyed part throws off. INTENT tests, no physics.
##
## What a test can say about art: every texture is wired into the scene (the Carrier / fortress stand-ins and their scale hacks are gone), has the size of the
## hurtbox it stands for, is not a painted-in card (corners transparent, 15 % < opaque < 90 %), every part swaps to a wreck stump that is visibly smaller (so the
## silhouette shrinks as parts are lost), and the plumes, the smoke, the overlay and the chunks show at the right time. Whether it *looks* right (strictly top-down,
## one palette, empty sockets where the parts sit) was checked by eye at 2-6x and in composites at in-game layout (DECISIONS.md, Phase 12 t13).
##
## Geometry is frozen: no shape, part position or HomingPoint changes here; `test_dreadnought.gd` and the hurtbox / contact geometry gates read the same scene.
extends GutTest

const ART := "res://assault/assets/sprites/enemies/dreadnought/"
const SCENE_PATH := "res://assault/scenes/enemies/dreadnought/dreadnought.tscn"
const FIXTURE := preload("res://tests/helpers/dreadnought_fixture.gd")
const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const MODES := ["open_space", "assault"]
const MAX_OPAQUE := 0.90
const MIN_OPAQUE := 0.15

## Every part: node -> [intact, wreck, flip_h]. The starboard copies mirror the port art so the outer edge faces outward.
const PARTS := {
	"TorpedoTube": ["torpedo_tube.png", "torpedo_tube_wreck.png", false],
	"MissileRack": ["missile_rack.png", "missile_rack_wreck.png", false],
	"BroadsidePort": ["broadside.png", "broadside_wreck.png", false],
	"BroadsideStarboard": ["broadside.png", "broadside_wreck.png", true],
	"ShieldGenerator": ["shield_generator.png", "shield_generator_wreck.png", false],
	"Core": ["core.png", "core_wreck.png", false],
	"EnginePort": ["engine.png", "engine_wreck.png", false],
	"EngineStarboard": ["engine.png", "engine_wreck.png", true],
}

## Every solid file and its size (§2.6.2 hurtbox sizes; the hull is the 208 x 448 rectangle).
const ALL_ART := {
	"dreadnought_hull.png": Vector2i(208, 448),
	"torpedo_tube.png": Vector2i(40, 48),
	"torpedo_tube_wreck.png": Vector2i(40, 48),
	"missile_rack.png": Vector2i(56, 48),
	"missile_rack_wreck.png": Vector2i(56, 48),
	"broadside.png": Vector2i(40, 176),
	"broadside_wreck.png": Vector2i(40, 176),
	"shield_generator.png": Vector2i(48, 48),
	"shield_generator_wreck.png": Vector2i(48, 48),
	"core.png": Vector2i(72, 72),
	"core_wreck.png": Vector2i(72, 72),
	"engine.png": Vector2i(64, 64),
	"engine_wreck.png": Vector2i(64, 64),
	"engine_plume.png": Vector2i(24, 40),
	"chunk_weapon.png": Vector2i(16, 16),
	"chunk_generator.png": Vector2i(16, 16),
	"chunk_engine.png": Vector2i(16, 16),
}

## Files that are mostly transparent by design: name -> size.
const LIGHT_ART := {
	"critical_overlay.png": Vector2i(208, 448),
	"list_smoke.png": Vector2i(32, 48),
}

const PLUME_ART := "engine_plume.png"
const CHUNK_PARTS := [
	&"torpedo_tube", &"missile_rack", &"broadside_port", &"broadside_starboard", &"shield_generator", &"engine_port", &"engine_starboard",
]


func _image(rel: String) -> Image:
	var tex := load(ART + rel) as Texture2D
	if tex == null:
		return null
	var img := tex.get_image().duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	return img


## [fully opaque fraction, visible (alpha > 0) fraction].
func _coverage(img: Image) -> Array[float]:
	var bytes := img.get_data()
	var n := bytes.size() / 4
	var opaque := 0
	var visible := 0
	for i in range(3, bytes.size(), 4):
		if bytes[i] == 255:
			opaque += 1
		if bytes[i] > 0:
			visible += 1
	return [float(opaque) / float(maxi(n, 1)), float(visible) / float(maxi(n, 1))]


func _assert_corners_clear(img: Image, rel: String) -> void:
	var w := img.get_width() - 1
	var h := img.get_height() - 1
	for corner in [Vector2i(0, 0), Vector2i(w, 0), Vector2i(0, h), Vector2i(w, h)]:
		assert_eq(img.get_pixelv(corner).a, 0.0, "%s: transparent corner %s (no painted-in card)" % [rel, corner])


## A Dreadnought in a fresh harness world (the world is freed with the test, the boss with it). The behaviour rows run in both modes (IDEAS §40).
## One read-only boss for the wiring rows (no row of the rows that use it changes it).
var _shared_root: Node2D
var _shared: Dreadnought


func before_all() -> void:
	var h = HARNESS.open_space()
	_shared_root = h.root
	add_child(_shared_root)
	_shared = FIXTURE.spawn(h, {"bare": true})


func after_all() -> void:
	_shared_root.free()


func _spawn(mode: String = "open_space") -> Dreadnought:
	var h = HARNESS.assault() if mode == "assault" else HARNESS.open_space()
	add_child_autofree(h.root)
	return FIXTURE.spawn(h, {"bare": true})


func _part(d: Dreadnought, node: String) -> EnemyModule:
	return d.get_node("Modules/%s" % node) as EnemyModule


func _sprite(p: EnemyModule) -> Sprite2D:
	return p.get_node("Sprite") as Sprite2D


func _chunks(d: Dreadnought) -> Array[DreadnoughtChunk]:
	var out: Array[DreadnoughtChunk] = []
	for child in d.get_children():
		if child is DreadnoughtChunk:
			out.append(child)
	return out


# ── 1. Every file ────────────────────────────────────────────────────────────────────────────────

func test_every_dreadnought_texture_exists_has_its_size_and_is_card_free(rel: String = use_parameters(ALL_ART.keys())) -> void:
	var img := _image(rel)
	assert_not_null(img, "%s must exist and import" % rel)
	if img == null:
		return
	assert_eq(img.get_size(), ALL_ART[rel], "%s: the size plan §2.13 / §2.6.2 gives" % rel)
	_assert_corners_clear(img, rel)
	var cover := _coverage(img)
	assert_lt(cover[0], MAX_OPAQUE, "%s: at most 90%% fully opaque" % rel)
	assert_gt(cover[0], MIN_OPAQUE, "%s: not an empty image" % rel)
	assert_gt(img.get_pixel(img.get_width() / 2, img.get_height() / 2).a, 0.0, "%s: something is drawn at its centre" % rel)


## The overlay lies over the hull in `critical` and the smoke trails an engine: both are translucent, never a card.
func test_the_light_art_is_translucent_and_sized(rel: String = use_parameters(LIGHT_ART.keys())) -> void:
	var img := _image(rel)
	assert_not_null(img, "%s must exist and import" % rel)
	if img == null:
		return
	assert_eq(img.get_size(), LIGHT_ART[rel], "%s: size" % rel)
	_assert_corners_clear(img, rel)
	var cover := _coverage(img)
	assert_gt(cover[1], 0.01, "%s: something is drawn" % rel)
	assert_lt(cover[1], 0.60, "%s: most of the canvas stays clear" % rel)
	assert_lt(cover[0], 0.20, "%s: at most 20%% fully opaque" % rel)


## The hull has an empty socket under every part, so a wrecked part leaves a smaller silhouette; the hull alone is under three quarters opaque.
func test_the_hull_has_an_empty_socket_under_every_part() -> void:
	var hull := _image("dreadnought_hull.png")
	assert_not_null(hull)
	if hull == null:
		return
	var d := _shared
	for node: String in PARTS.keys():
		var p := _part(d, node)
		var centre := Vector2i(Vector2(104, 224) + p.position)
		assert_eq(hull.get_pixelv(centre).a, 0.0, "%s: its socket centre %s is empty in the hull art" % [node, centre])
	assert_lt(_coverage(hull)[0], 0.75, "a hull full of sockets is well under three quarters opaque")


# ── 2. Wiring ────────────────────────────────────────────────────────────────────────────────────

func test_the_hull_is_wired_and_covers_its_body() -> void:
	var d := _shared
	var sprite := d.get_node("Sprite2D") as Sprite2D
	assert_eq(sprite.texture.resource_path, ART + "dreadnought_hull.png", "hull texture")
	assert_eq(sprite.scale, Vector2.ONE, "art is authored at its natural size")
	assert_almost_eq(sprite.rotation, 0.0, 1e-6, "the sprite is not turned")
	assert_not_null(sprite.material, "the hit-flash material stays on the hull")
	var body := (d.get_node("CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
	assert_eq(sprite.texture.get_size() * sprite.scale, body.size, "the hull art is exactly the body rectangle")


func test_every_part_is_wired() -> void:
	for node: String in PARTS.keys():
		_assert_part_wired(_shared, node)


func _assert_part_wired(d: Dreadnought, node: String) -> void:
	var row: Array = PARTS[node]
	var p := _part(d, node)
	var sprite := _sprite(p)
	assert_eq(p.intact_texture.resource_path, ART + row[0], "%s intact_texture" % node)
	assert_not_null(p.wreck_texture, "%s has a wreck texture" % node)
	if p.wreck_texture == null:
		return
	assert_eq(p.wreck_texture.resource_path, ART + row[1], "%s wreck_texture" % node)
	assert_ne(p.wreck_texture, p.intact_texture, "%s: intact and wreck differ" % node)
	assert_eq(sprite.texture, p.intact_texture, "%s shows its intact art" % node)
	assert_eq(sprite.scale, Vector2.ONE, "%s: natural size" % node)
	assert_eq(sprite.flip_h, row[2], "%s: only the starboard copies mirror" % node)
	assert_false(sprite.flip_v, "%s: never flipped end for end" % node)
	var shape := (p.get_node("HurtBox/CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
	assert_eq(Vector2i(p.intact_texture.get_size()), Vector2i(shape.size), "%s: the art is its hurtbox's size" % node)
	assert_eq(Vector2i(p.wreck_texture.get_size()), Vector2i(shape.size), "%s: the wreck too" % node)


## 2b. Each part swaps to its stump when destroyed, and the stump covers visibly less than the intact art: the silhouette shrinks.
func test_a_destroyed_part_swaps_to_a_smaller_stump() -> void:
	var d := _spawn()
	# The core last: its death is the boss's.
	var nodes: Array = PARTS.keys()
	nodes.erase("Core")
	nodes.append("Core")
	for node: String in nodes:
		var p := _part(d, node)
		var intact_opaque := _coverage(_image(PARTS[node][0]))[1]
		var stump_opaque := _coverage(_image(PARTS[node][1]))[1]
		assert_lt(stump_opaque, intact_opaque * 0.75, "%s: the stump covers well under the intact art (%.2f vs %.2f)" % [node, stump_opaque, intact_opaque])
		p.destroy()
		assert_eq(_sprite(p).texture, p.wreck_texture, "%s shows its stump" % node)
		assert_eq(p.visual_state(), EnemyModule.VisualState.WRECK, node)


func test_the_four_weapon_parts_and_the_two_engines_have_distinct_art() -> void:
	var d := _shared
	var intact := {}
	var wreck := {}
	for node: String in ["TorpedoTube", "MissileRack", "BroadsidePort", "ShieldGenerator", "Core", "EnginePort"]:
		var p := _part(d, node)
		intact[p.intact_texture] = true
		wreck[p.wreck_texture] = true
	assert_eq(intact.size(), 6, "each kind of part has its own intact art: the player reads which part is which")
	assert_eq(wreck.size(), 6, "and its own stump")
	var port := _part(d, "BroadsidePort")
	var starboard := _part(d, "BroadsideStarboard")
	assert_eq(port.intact_texture, starboard.intact_texture, "the broadsides share one texture, the starboard one mirrored")


# ── 3. Plumes ────────────────────────────────────────────────────────────────────────────────────

func test_the_plumes_are_children_of_the_engines_behind_the_stern() -> void:
	for node: String in ["EnginePort", "EngineStarboard"]:
		_assert_plume(_part(_shared, node), node)


func _assert_plume(engine: EnemyModule, node: String) -> void:
	var plume := engine.get_node_or_null("Plume") as Sprite2D
	assert_not_null(plume, "%s owns a Plume" % node)
	if plume == null:
		return
	assert_eq(plume.texture.resource_path, ART + PLUME_ART, "plume texture")
	assert_eq(plume.scale, Vector2.ONE, "natural size")
	assert_almost_eq(plume.rotation, 0.0, 1e-6, "the art already points away from the bow")
	var stern_edge := -((engine.get_node("HurtBox/CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D).size.y / 2.0
	assert_lt(plume.position.y + plume.texture.get_size().y / 2.0, stern_edge + 8.0, "the plume lies behind the stern edge (it may overlap the nozzle by a few pixels)")
	assert_lt(absf(plume.position.x), 1.0, "centred on the nozzle")
	assert_true(plume.show_behind_parent, "drawn behind the engine art")
	assert_true(plume.visible, "burning from the start")


## A wrecked engine burns no more: the plume goes with the engine (and is freed with it when the boss is).
func test_a_wrecked_engine_loses_its_plume_and_the_other_keeps_it(mode: String = use_parameters(MODES)) -> void:
	var d := _spawn(mode)
	var port := _part(d, "EnginePort")
	var starboard := _part(d, "EngineStarboard")
	var port_plume := port.get_node("Plume") as Node
	var starboard_plume := starboard.get_node("Plume") as Node
	port.destroy()
	assert_true(port_plume.is_queued_for_deletion() or not (port_plume as CanvasItem).visible, "the port plume is gone with its engine")
	assert_false(starboard_plume.is_queued_for_deletion(), "the starboard engine still burns")
	assert_true((starboard_plume as CanvasItem).visible)
	await get_tree().process_frame
	assert_null(port.get_node_or_null("Plume"), "freed, not merely hidden")
	var boss_plume := starboard_plume
	d.free()
	assert_false(is_instance_valid(boss_plume), "a plume dies with its boss")


# ── 4. List smoke and critical overlay ───────────────────────────────────────────────────────────

func test_the_smoke_and_the_overlay_are_wired_and_hidden_until_their_phase() -> void:
	var d := _shared
	for side: String in ["Port", "Starboard"]:
		var s := d.get_node("ListSmoke/%s" % side) as Sprite2D
		assert_eq(s.texture.resource_path, ART + "list_smoke.png", "%s smoke texture" % side)
		assert_eq(s.scale, Vector2.ONE, "%s smoke: natural size" % side)
		assert_almost_eq(s.rotation, 0.0, 1e-6, "%s smoke: the art already trails away from the bow" % side)
		assert_false(s.visible, "%s smoke starts hidden" % side)
		assert_lt(s.position.y, -224.0, "%s smoke sits behind the stern" % side)
	assert_gt(d.get_node("ListSmoke/Port").position.x, 0.0, "port smoke on the port (+x) side")
	assert_lt(d.get_node("ListSmoke/Starboard").position.x, 0.0, "starboard smoke on the starboard (-x) side")
	var overlay_root := d.get_node("CriticalOverlay") as CanvasItem
	assert_false(overlay_root.visible, "the overlay starts hidden")
	var overlay := d.get_node("CriticalOverlay/Overlay") as Sprite2D
	assert_eq(overlay.texture.resource_path, ART + "critical_overlay.png", "overlay texture")
	assert_eq(overlay.scale, Vector2.ONE, "natural size")
	assert_eq(overlay.position, Vector2.ZERO, "centred on the hull")
	assert_eq(overlay.texture.get_size(), (d.get_node("Sprite2D") as Sprite2D).texture.get_size(), "the hull's canvas")


func test_the_smoke_and_overlay_show_with_their_phases(mode: String = use_parameters(MODES)) -> void:
	var d := _spawn(mode)
	FIXTURE.kill_part(d, Dreadnought.ENGINE_PORT)
	assert_true((d.get_node("ListSmoke/Port") as CanvasItem).visible, "listing to port shows the port smoke")
	assert_false((d.get_node("ListSmoke/Starboard") as CanvasItem).visible, "and not the starboard one")
	assert_false((d.get_node("CriticalOverlay") as CanvasItem).visible, "no overlay yet")
	FIXTURE.ladder(d, [[Dreadnought.CORE, 0.30]])
	assert_true((d.get_node("CriticalOverlay") as CanvasItem).visible, "the overlay shows in critical")
	assert_true((d.get_node("CriticalOverlay/Overlay") as CanvasItem).is_visible_in_tree(), "and is drawn")


# ── 5. Chunks ────────────────────────────────────────────────────────────────────────────────────

func test_a_destroyed_part_throws_one_chunk_deferred(mode: String = use_parameters(MODES)) -> void:
	var d := _spawn(mode)
	var at := {}
	for id in CHUNK_PARTS:
		at[id] = d.part(id).global_position
		d.part(id).destroy()
	assert_eq(_chunks(d).size(), 0, "deferred: never added inside the physics callback that destroyed the part")
	await get_tree().process_frame
	var chunks := _chunks(d)
	assert_eq(chunks.size(), CHUNK_PARTS.size(), "exactly one chunk per destroyed part")
	var used := {}
	for id in CHUNK_PARTS:
		# The chunk that starts on this part (parts are 40+ px apart; a frame of drift is a pixel).
		var found: DreadnoughtChunk = null
		for c in chunks:
			if c.global_position.distance_to(at[id]) < 4.0:
				found = c
		assert_not_null(found, "%s: a chunk starts on its part" % id)
		if found == null:
			continue
		assert_false(used.has(found), "%s: its own chunk" % id)
		used[found] = true
		assert_true(found.top_level, "%s: top level, so the hull's turning never carries it" % id)
		assert_not_null(found.texture, "%s: its own chunk texture" % id)
		var away: Vector2 = (at[id] - d.global_position).normalized()
		assert_gt(found.velocity.normalized().dot(away), 0.99, "%s: flung outward from the hull centre" % id)
		assert_between(found.velocity.length(), 59.0, 90.0, "%s: 60-90 px/s at launch (a frame of deceleration at most)" % id)
		assert_ne(found.spin, 0.0, "%s: it tumbles" % id)


func test_each_kind_of_part_has_its_own_chunk_art(mode: String = use_parameters(MODES)) -> void:
	var d := _spawn(mode)
	var textures := {}
	for id in CHUNK_PARTS:
		d.part(id).destroy()
	await get_tree().process_frame
	for c in _chunks(d):
		textures[c.texture.resource_path] = true
	assert_eq(textures.size(), 3, "weapon, generator and engine chunks")
	for rel in ["chunk_weapon.png", "chunk_generator.png", "chunk_engine.png"]:
		assert_true(textures.has(ART + rel), "%s is used" % rel)


func test_the_core_and_a_dying_boss_throw_no_chunk(mode: String = use_parameters(MODES)) -> void:
	var d := _spawn(mode)
	d.death_duration = 10.0
	d.part(Dreadnought.CORE).destroy()
	assert_true(d.is_dying(), "the core's death is the boss's")
	d.part(Dreadnought.BROADSIDE_PORT).destroy()
	await get_tree().process_frame
	assert_eq(_chunks(d).size(), 0, "no chunk for the core, none for a part lost while dying")


func test_a_chunk_is_harmless_and_frees_itself_after_its_lifetime(mode: String = use_parameters(MODES)) -> void:
	var d := _spawn(mode)
	d.part(Dreadnought.BROADSIDE_PORT).destroy()
	await get_tree().process_frame
	var c := _chunks(d)[0]
	assert_eq(c.lifetime, 2.5, "lives 2.5 s")
	var before := Hazards.count()
	for n in c.find_children("*", "CollisionObject2D", true, false):
		fail_test("a chunk has no collision object: %s" % n)
	assert_true(c.get_class() == "Sprite2D" or c.is_class("Sprite2D"), "the root is a plain sprite")
	assert_eq(c.get_child_count(), 0, "no children at all")
	assert_eq(Hazards.count(), before, "it never registers a hazard")
	var groups := c.get_groups().filter(func(g: StringName) -> bool: return not String(g).begins_with("_"))
	assert_eq(groups.size(), 0, "in no game group (no damage, nothing targets it)")
	# Decelerates, fades over its last second, frees after the lifetime.
	var v0 := c.velocity.length()
	c._process(1.0)
	assert_lt(c.velocity.length(), v0, "decelerating")
	assert_eq(c.modulate.a, 1.0, "fully opaque until the last second")
	c._process(1.0)
	assert_between(c.modulate.a, 0.3, 0.7, "fading over its last second (t = 2.0 of 2.5)")
	assert_false(c.is_queued_for_deletion(), "still alive at 2.0 s")
	c._process(0.6)
	assert_true(c.is_queued_for_deletion(), "freed after the lifetime")
	await get_tree().process_frame
	assert_eq(_chunks(d).size(), 0, "gone")


func test_chunks_are_freed_with_the_boss(mode: String = use_parameters(MODES)) -> void:
	var d := _spawn(mode)
	d.part(Dreadnought.MISSILE_RACK).destroy()
	await get_tree().process_frame
	var c := _chunks(d)[0]
	d.free()
	assert_false(is_instance_valid(c), "one owner: the boss")


# ── 6. No stand-ins ──────────────────────────────────────────────────────────────────────────────

## Reads the scene file's own `SceneState`, never a live instance. The Carrier / fortress art the earlier tasks borrowed is all gone but the emergency lights.
func test_no_other_ships_art_in_the_scene() -> void:
	var state := (load(SCENE_PATH) as PackedScene).get_state()
	var paths := {}
	for i in state.get_node_count():
		for j in state.get_node_property_count(i):
			var value: Variant = state.get_node_property_value(i, j)
			if value is Texture2D:
				paths[(value as Texture2D).resource_path] = String(state.get_node_path(i))
	for path: String in paths:
		if path.begins_with("res://assault/assets/sprites/enemies/carrier/"):
			fail_test("%s (on %s) is the Carrier's art" % [path, paths[path]])
		if path.begins_with("res://assault/assets/sprites/enemies/space_fortress/") and not path.ends_with("thruster.png"):
			fail_test("%s (on %s) is the fortress's art" % [path, paths[path]])
	assert_true(paths.has(ART + "dreadnought_hull.png"), "the hull is found")
	for node: String in PARTS.keys():
		assert_true(paths.has(ART + PARTS[node][0]), "%s intact art is found" % node)
		assert_true(paths.has(ART + PARTS[node][1]), "%s wreck art is found" % node)
	for rel in [PLUME_ART, "list_smoke.png", "critical_overlay.png"]:
		assert_true(paths.has(ART + rel), "%s is found" % rel)
