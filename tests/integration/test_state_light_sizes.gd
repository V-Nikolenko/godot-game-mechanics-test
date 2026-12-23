## An enemy's warning light is sized to its ship (Phase 17 t4; epic plan docs/plans/cmug256vl006dm52w4lr1k3yt/3-plan.md §2.4).
##
## NOT characterization: an invariant over every `BaseEnemy` scene, today's and every later one. The host `StateLight` (the one not
## under `Modules`; part lights keep their authored scale) takes the scale of its hull's class, the class being the hull's longest
## DRAWN side (used rect × sprite scale). A scene with no host light says why on `NO_LIGHT`.
extends GutTest

const ENEMY_ROOT := "res://assault/scenes/enemies"

## [longest drawn side up to and including, light scale], in px; anything longer takes `LARGE_SCALE`.
const CLASSES: Array = [[40.0, 1.0], [120.0, 1.5]]
const LARGE_SCALE := 2.0

## Scene name -> why it has no host light.
const NO_LIGHT: Dictionary = {
	"power_source": "its glow is the cue",
	"bonus_drone": "it never attacks",
	"support_ship": "its projector and tether are the cue",
}

## Scene name -> the drawn length it is measured against instead of today's art. The Razor Drone's redraw (t11) deletes its entry.
const DRAWN_OVERRIDE: Dictionary = {
	"razor_drone": 46.0,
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
	var length: float = DRAWN_OVERRIDE.get(scene_name, _drawn_length(root))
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
	for scene_name: String in NO_LIGHT.keys() + DRAWN_OVERRIDE.keys():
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
