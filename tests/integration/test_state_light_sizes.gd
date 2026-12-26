## An enemy's warning light is sized to its ship (Phase 17 t4; epic plan docs/plans/cmug256vl006dm52w4lr1k3yt/3-plan.md §2.4).
##
## NOT characterization: an invariant over every `BaseEnemy` scene, today's and every later one. The host `StateLight` (the one not
## under `Modules`; part lights keep their authored scale) takes the scale of its hull's class, the class being the hull's longest
## DRAWN side (used rect × sprite scale). A scene with no host light says why on `NO_LIGHT`.
##
## A light is also SEEN (Phase 20 t5): in every scene under the enemy folders, no `StateLight` (host or part) lies under a sprite drawn
## after it that is opaque at the light's centre, and a part's `Light` comes after its `MountSlots` (the gun heads are built at runtime,
## so the sprite rule cannot see them). Read off the instantiated scene, never added to the tree: tree order, `z_index`,
## `show_behind_parent`. Hidden sprites count (an overlay is shown later).
extends GutTest

const ENEMY_ROOT := "res://assault/scenes/enemies"

## [longest drawn side up to and including, light scale], in px; anything longer takes `LARGE_SCALE`.
const CLASSES: Array = [[40.0, 1.0], [120.0, 1.5]]
const LARGE_SCALE := 2.0
## Alpha from which a texel hides the light behind it.
const OPAQUE_ALPHA := 0.9

## Scene name -> why it has no host light.
const NO_LIGHT: Dictionary = {
	"power_source": "its glow is the cue",
	"bonus_drone": "it never attacks",
	"support_ship": "its projector and tether are the cue",
	"space_fortress": "its parts' lights are the cue",
	"dreadnought": "its parts' lights are the cue",
}


func _class_scale(length: float) -> float:
	for entry: Array in CLASSES:
		if length <= entry[0]:
			return entry[1]
	return LARGE_SCALE


## The first Sprite2D / AnimatedSprite2D child of the root; later ones are overlays.
func _hull(root: Node) -> Node2D:
	for child: Node in root.get_children():
		if child is Sprite2D or child is AnimatedSprite2D:
			return child
	return null


func _drawn_length(root: Node2D) -> float:
	var hull: Node2D = _hull(root)
	if hull == null:
		return 0.0
	var image: Image
	if hull is Sprite2D:
		var sprite := hull as Sprite2D
		image = sprite.texture.get_image()
		if sprite.region_enabled:
			image = image.get_region(Rect2i(sprite.region_rect))
		elif sprite.hframes > 1 or sprite.vframes > 1:
			image = image.get_region(Rect2i(Vector2i.ZERO, Vector2i(sprite.get_rect().size)))
	else:
		var animated := hull as AnimatedSprite2D
		image = animated.sprite_frames.get_frame_texture(animated.animation, animated.frame).get_image()
	var size: Vector2 = Vector2(image.get_used_rect().size) * (hull.scale * root.scale).abs()
	return maxf(size.x, size.y)


func _host_lights(root: Node) -> Array[StateLight]:
	var out: Array[StateLight] = []
	for node: Node in root.find_children("*", "Node2D", true, false):
		if node is StateLight and not str(root.get_path_to(node)).begins_with("Modules/"):
			out.append(node)
	return out


## The light's scale as drawn: its own times every ancestor's, the root's included.
func _effective_scale(light: Node2D, root: Node) -> Vector2:
	var scale := Vector2.ONE
	var node: Node = light
	while true:
		if node is Node2D:
			scale *= (node as Node2D).scale
		if node == root:
			return scale
		node = node.get_parent()
	return scale


func _check(scene_name: String, root: Node2D) -> Array[String]:
	var out: Array[String] = []
	var lights: Array[StateLight] = _host_lights(root)
	if NO_LIGHT.has(scene_name):
		if not lights.is_empty():
			out.append("%s: has a host light but is on NO_LIGHT" % scene_name)
		return out
	if lights.is_empty():
		out.append("%s: no host StateLight and no NO_LIGHT reason" % scene_name)
		return out
	var length: float = _drawn_length(root)
	if length <= 0.0:
		out.append("%s: no drawn hull to size the light by" % scene_name)
		return out
	var expected: float = _class_scale(length)
	for light: StateLight in lights:
		var actual: Vector2 = _effective_scale(light, root)
		if not actual.is_equal_approx(Vector2(expected, expected)):
			out.append("%s: %s is scaled %s, its %.0f px hull wants %.1f"
					% [scene_name, root.get_path_to(light), actual, length, expected])
	return out


func test_every_host_light_has_its_class_scale() -> void:
	var messages: Array[String] = []
	var swept: Array[String] = []
	for dir: String in DirAccess.get_directories_at(ENEMY_ROOT):
		var path: String = "%s/%s/%s.tscn" % [ENEMY_ROOT, dir, dir]
		if not ResourceLoader.exists(path):
			continue
		var root: Node = (load(path) as PackedScene).instantiate()
		if root is BaseEnemy:
			swept.append(dir)
			messages.append_array(_check(dir, root))
		root.free()
	for scene_name: String in NO_LIGHT.keys():
		assert_has(swept, scene_name, "a listed scene is not an enemy scene")
	assert_gt(swept.size(), NO_LIGHT.size(), "the sweep found enemies")
	assert_eq(messages, [] as Array[String], "\n".join(messages))


func test_the_classes_split_at_40_and_120() -> void:
	assert_eq(_class_scale(40.0), 1.0)
	assert_eq(_class_scale(41.0), 1.5)
	assert_eq(_class_scale(120.0), 1.5)
	assert_eq(_class_scale(121.0), 2.0)


## A 90 px hull (under a half-scale sprite, so the measure must read the scale) with its light left at 1.0.
func _synthetic(light_scale: float) -> Node2D:
	var image := Image.create(200, 200, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(10, 10, 60, 180), Color.WHITE)
	var hull := Sprite2D.new()
	hull.texture = ImageTexture.create_from_image(image)
	hull.scale = Vector2(0.5, 0.5)
	var light := StateLight.new()
	light.scale = Vector2(light_scale, light_scale)
	var root := Node2D.new()
	root.add_child(hull)
	root.add_child(light)
	autofree(root)
	return root


func test_a_wrong_scale_fails() -> void:
	assert_eq(_check("synthetic", _synthetic(1.0)).size(), 1, "a 90 px hull at 1.0 must fail")
	assert_eq(_check("synthetic", _synthetic(1.5)), [] as Array[String])


func test_the_no_light_list_can_only_name_unlit_scenes() -> void:
	assert_eq(_check("bonus_drone", _synthetic(1.5)).size(), 1, "a listed scene with a light must fail")


# ── No light is covered ─────────────────────────────────────────────────────────────────────────

## The node's transform in [param root]'s parent space, composed by hand (the scene is not in the tree).
func _xform(node: Node, root: Node) -> Transform2D:
	var out := Transform2D.IDENTITY
	var at: Node = node
	while at != null:
		if at is Node2D:
			out = (at as Node2D).transform * out
		if at == root:
			break
		at = at.get_parent()
	return out


## Node -> `[effective z, place in the draw order]`: a `show_behind_parent` child is drawn before its parent, every other after it.
func _draw_keys(node: Node, parent_z: int, keys: Dictionary) -> void:
	var z := parent_z
	if node is Node2D:
		var item := node as Node2D
		z = item.z_index + (parent_z if item.z_as_relative else 0)
	var behind: Array[Node] = []
	var front: Array[Node] = []
	for child: Node in node.get_children():
		if child is CanvasItem and (child as CanvasItem).show_behind_parent:
			behind.append(child)
		else:
			front.append(child)
	for child in behind:
		_draw_keys(child, z, keys)
	keys[node] = [z, keys.size()]
	for child in front:
		_draw_keys(child, z, keys)


func _drawn_after(a: Node, b: Node, keys: Dictionary) -> bool:
	var ka: Array = keys[a]
	var kb: Array = keys[b]
	return ka[0] > kb[0] or (ka[0] == kb[0] and ka[1] > kb[1])


## Whether [param sprite] draws an opaque texel at [param local], a point in its own space.
func _opaque_at(sprite: Node2D, local: Vector2) -> bool:
	var texture: Texture2D
	var rect: Rect2
	var base := Vector2.ZERO
	var flip := Vector2i.ZERO
	if sprite is Sprite2D:
		var s := sprite as Sprite2D
		texture = s.texture
		if texture == null:
			return false
		rect = s.get_rect()
		if s.region_enabled:
			base = s.region_rect.position
		base += Vector2(s.frame_coords) * rect.size
		flip = Vector2i(int(s.flip_h), int(s.flip_v))
	else:
		var a := sprite as AnimatedSprite2D
		if a.sprite_frames == null or not a.sprite_frames.has_animation(a.animation):
			return false
		texture = a.sprite_frames.get_frame_texture(a.animation, a.frame)
		if texture == null:
			return false
		var size: Vector2 = texture.get_size()
		rect = Rect2(a.offset - (size * 0.5 if a.centered else Vector2.ZERO), size)
		flip = Vector2i(int(a.flip_h), int(a.flip_v))
	if not rect.has_point(local):
		return false
	var texel := Vector2i((local - rect.position).floor())
	if flip.x == 1:
		texel.x = int(rect.size.x) - 1 - texel.x
	if flip.y == 1:
		texel.y = int(rect.size.y) - 1 - texel.y
	var image: Image = texture.get_image()
	if image.is_compressed():
		image.decompress()
	return image.get_pixelv(Vector2i(base) + texel).a >= OPAQUE_ALPHA


func _check_cover(scene_name: String, root: Node) -> Array[String]:
	var out: Array[String] = []
	var keys: Dictionary = {}
	_draw_keys(root, 0, keys)
	var nodes: Array = keys.keys()
	for light: Node in nodes:
		if not light is StateLight:
			continue
		var centre: Vector2 = _xform(light, root).origin
		for node: Node in nodes:
			if not (node is Sprite2D or node is AnimatedSprite2D) or light.is_ancestor_of(node) or not _drawn_after(node, light, keys):
				continue
			if _opaque_at(node as Node2D, _xform(node, root).affine_inverse() * centre):
				out.append("%s: %s is covered by %s" % [scene_name, root.get_path_to(light), root.get_path_to(node)])
		var slots: Node = light.get_parent().get_node_or_null(^"MountSlots")
		if light.name == &"Light" and slots != null and not _drawn_after(light, slots, keys):
			out.append("%s: %s comes before its MountSlots" % [scene_name, root.get_path_to(light)])
	return out


func _scenes_under(path: String) -> Array[String]:
	var out: Array[String] = []
	for file: String in DirAccess.get_files_at(path):
		if file.ends_with(".tscn"):
			out.append("%s/%s" % [path, file])
	for dir: String in DirAccess.get_directories_at(path):
		out.append_array(_scenes_under("%s/%s" % [path, dir]))
	return out


func test_no_light_is_covered_by_art_drawn_after_it() -> void:
	var messages: Array[String] = []
	var lights := 0
	for path: String in _scenes_under(ENEMY_ROOT):
		var root: Node = (load(path) as PackedScene).instantiate()
		lights += root.find_children("*", "Node2D", true, false).filter(func(n: Node) -> bool: return n is StateLight).size()
		messages.append_array(_check_cover(path.get_file().get_basename(), root))
		root.free()
	assert_gt(lights, 20, "the sweep found the lights")
	assert_eq(messages, [] as Array[String], "\n".join(messages))


func _opaque_sprite(at: Vector2 = Vector2.ZERO) -> Sprite2D:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(image)
	sprite.position = at
	return sprite


## The Carrier's hull light stands on the hull art itself, between the core and the stern gun (test_fighter.gd's pattern).
func test_the_carriers_light_sits_on_bare_hull() -> void:
	var carrier: Node = (load("%s/carrier/carrier.tscn" % ENEMY_ROOT) as PackedScene).instantiate()
	var hull := carrier.get_node("Sprite2D") as Sprite2D
	assert_true(_opaque_at(hull, _xform(hull, carrier).affine_inverse() * _xform(carrier.get_node("StateLight"), carrier).origin))
	carrier.free()


func test_a_light_under_an_opaque_later_sibling_fails() -> void:
	var root := Node2D.new()
	autofree(root)
	var light := StateLight.new()
	root.add_child(light)
	var cover := _opaque_sprite()
	root.add_child(cover)
	assert_eq(_check_cover("synthetic", root).size(), 1, "under a later opaque sibling")
	cover.show_behind_parent = true
	assert_eq(_check_cover("synthetic", root), [] as Array[String], "control: drawn behind the root, so before the light")
	cover.show_behind_parent = false
	light.z_index = 1
	assert_eq(_check_cover("synthetic", root), [] as Array[String], "control: the light is raised over it")
	light.z_index = 0
	cover.position = Vector2(40, 0)
	assert_eq(_check_cover("synthetic", root), [] as Array[String], "control: the sprite stands beside the light")


func test_a_light_before_its_mount_slots_fails() -> void:
	var part := Node2D.new()
	autofree(part)
	var light := StateLight.new()
	light.name = "Light"
	part.add_child(light)
	var slots := Node2D.new()
	slots.name = "MountSlots"
	part.add_child(slots)
	assert_eq(_check_cover("synthetic", part).size(), 1, "the gun heads would be drawn over it")
	part.move_child(light, 1)
	assert_eq(_check_cover("synthetic", part), [] as Array[String], "control: after its MountSlots")
