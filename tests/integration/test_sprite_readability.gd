## The readability gate (Phase 17 t6; epic plan docs/plans/cmug256vl006dm52w4lr1k3yt/3-plan.md §2.6): no enemy, rocket or mine
## may be drawn so dark that it is lost against space, and every enemy is the size of its class.
##
## NOT characterization: invariants over every enemy, today's and every later phase's.
##
## 1. **Hulls.** Every `BaseEnemy` scene's hull sprite (the first `Sprite2D` / `AnimatedSprite2D` child of the root; later ones
##    are overlays), plus `EXTRA`, has a readable outline on the hub's background and on the cloud deck.
## 2. **Ordnance.** The same for every enemy rocket and mine; a rocket's outline pixels must also pass **on their own**, because
##    an 8 px rocket passes the 2 px rule through its core.
## 3. **Size.** The hull's longest drawn side, times its scale in the scene file, lies in the class of its scene directory.
##
## The rules and numbers are `scripts/lib/sprite_edge.gd`; fix a dark sprite with `scripts/rim-sprite.sh`.
## `PENDING` names what an open task still has to fix. The task that fixes one deletes its line: an entry that already passes,
## or names nothing measured, fails the gate, so the list can only shrink.
##
## Scenes are instantiated and never enter the tree, so nothing a `_ready()` writes is counted (the Bonus Drone's 1.5 scale).
extends GutTest

const EDGE: GDScript = preload("res://scripts/lib/sprite_edge.gd")

const ENEMY_ROOT := "res://assault/scenes/enemies"
const ROCKET_ROOT := "res://assault/scenes/projectiles/enemy_rockets"
const ORDNANCE_ROOT := "res://assault/scenes/projectiles/enemy_ordnance"
const SPRITES := "res://assault/assets/sprites/"

## Sprites that extend a silhouette or stand in for a hull without being the first sprite of an enemy scene.
const EXTRA: Array[String] = [
	"enemies/sniper_barrel.png",
	"enemies/hacker_disruptor_fin.png",
	"enemies/laser_tender_cradle_drone.png",
]

## Scene directory -> [min, max] px, inclusive, no tolerance (the player is 64 x 64).
const SIZE_CLASSES: Dictionary = {
	"swarm_drone": [24, 36],
	# Drawn 22 px on purpose: the weapon is the beam between two of them, so each drone is only an end of it.
	"twin_laser_drone": [22, 36],
	"bonus_drone": [24, 36],
	"razor_drone": [40, 56],
	"fighter": [56, 72],
	"gatling_interceptor": [56, 72],
	"sniper": [48, 64],
	"bomber": [88, 120],
	"ram_corvette": [72, 96],
	"missile_corvette": [80, 112],
	"support_ship": [72, 104],
	"mine_layer": [80, 112],
	"hacker_frigate": [80, 120],
	"hacker_disruptor": [80, 120],
	"laser_tender": [80, 120],
	"heavy_gunship": [112, 160],
	"carrier": [192, 320],
	"dreadnought": [320, 480],
	"space_fortress": [320, 512],
	"defense_turret": [48, 96],
	"heavy_emplacement": [128, 192],
	# Structures and the Salvage Drone: the idea names no size.
	"jamming_structure": [32, 96],
	"sector_jammer": [32, 96],
	"pulsed_jammer": [32, 96],
	"laser_emitter": [32, 96],
	"power_source": [32, 96],
	"shield_generator": [32, 96],
	"salvage_drone": [32, 96],
}

## "share:<sprite under SPRITES>" or "size:<enemy directory>" -> the task of the epic plan that fixes it.
const PENDING: Dictionary = {
	"share:enemies/fighter.png": "t7",
	"share:enemies/interceptor.png": "t7",
	"share:enemies/sniper.png": "t7",
	"share:enemies/sniper_barrel.png": "t7",
	"share:enemies/support_ship.png": "t7",
	"share:enemies/hacker_frigate.png": "t7",
	"share:enemies/hacker_disruptor_fin.png": "t7",
	"share:enemies/ram_corvette.png": "t7",
	"share:enemies/laser_tender.png": "t7",
	"share:enemies/twin_laser_drone.png": "t7",
	"share:enemies/laser_tender_cradle_drone.png": "t7",
	"share:enemies/sector_jammer.png": "t8",
	"share:enemies/pulsed_jammer.png": "t8",
	"share:enemies/heavy_emplacement_base.png": "t8",
	"share:enemies/shield_generator.png": "t8",
	"share:enemies/carrier/hull.png": "t8",
	"share:enemies/heavy_gunship/hull.png": "t8",
	"share:enemies/dreadnought/dreadnought_hull.png": "t8",
	"share:projectiles/enemy_rocket.png": "t9",
	"share:projectiles/enemy_cluster_rocket.png": "t9",
	"share:projectiles/enemy_submunition.png": "t9",
	"share:projectiles/enemy_warhead.png": "t9",
	"share:projectiles/mines/mine_chain.png": "t9",
	"share:projectiles/mines/mine_emp.png": "t9",
	"share:projectiles/mines/mine_homing.png": "t9",
	"share:projectiles/mines/mine_pulse.png": "t9",
	"share:enemies/drone.png": "t10",
	"share:enemies/missile_corvette.png": "t12",
	"size:bonus_drone": "t10",
	"size:razor_drone": "t11",
	"size:missile_corvette": "t12",
}

## Sweep floors: below these the walk broke and the checks above it would be vacuous (28 / 5 / 6 today).
const MIN_ENEMY_SCENES := 25
const MIN_ROCKET_SCENES := 5
const MIN_MINE_SCENES := 6


## What the sweeps read, built once for the file: `{"enemies": {dir: entry}, "rockets": [...], "mines": [...]}`, an entry being
## `{"scene": String, "texture": Texture2D or null, "side": float}`.
var _roster: Dictionary = {}


func before_all() -> void:
	_roster = {"enemies": {}, "rockets": [], "mines": []}
	for path: String in _scene_files(ENEMY_ROOT):
		var root := (load(path) as PackedScene).instantiate()
		if root is BaseEnemy:
			_roster["enemies"][path.get_base_dir().get_file()] = _entry(path, root)
		root.free()
	for path: String in _scene_files(ROCKET_ROOT):
		var root := (load(path) as PackedScene).instantiate()
		_roster["rockets"].append(_entry(path, root))
		root.free()
	for path: String in _scene_files(ORDNANCE_ROOT):
		var root := (load(path) as PackedScene).instantiate()
		if root is EnemyMine:
			_roster["mines"].append(_entry(path, root))
		root.free()


# --- reading ---------------------------------------------------------------------------------------------------------------------

func _scene_files(root: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(root)
	assert_not_null(dir, "cannot open %s" % root)
	if dir == null:
		return out
	for sub in dir.get_directories():
		out.append_array(_scene_files(root.path_join(sub)))
	for file in dir.get_files():
		if file.get_extension() == "tscn":
			out.append(root.path_join(file))
	return out


func _hull_sprite(root: Node) -> Node2D:
	for child in root.get_children():
		if child is Sprite2D or child is AnimatedSprite2D:
			return child
	return null


func _texture_of(sprite: Node2D) -> Texture2D:
	if sprite is Sprite2D:
		return (sprite as Sprite2D).texture
	var animated := sprite as AnimatedSprite2D
	if animated == null or animated.sprite_frames == null:
		return null
	return animated.sprite_frames.get_frame_texture(animated.animation, animated.frame)


## The hull's texture and its longest drawn side, px, at the scale the scene has.
func _entry(path: String, root: Node) -> Dictionary:
	var sprite := _hull_sprite(root)
	var texture: Texture2D = _texture_of(sprite) if sprite != null else null
	var side := 0.0
	if texture != null:
		var drawn: Vector2 = Vector2(EDGE.drawn_size(texture.get_image())) * sprite.scale.abs() * (root as Node2D).scale.abs()
		side = maxf(drawn.x, drawn.y)
	return {"scene": path, "texture": texture, "side": side}


func _name_of(texture: Texture2D) -> String:
	var atlas := texture as AtlasTexture
	var path := atlas.atlas.resource_path if atlas != null else texture.resource_path
	return path.trim_prefix(SPRITES)


# --- rules -----------------------------------------------------------------------------------------------------------------------

## What is wrong with one sprite's outline; empty = readable. [param own_pixels] adds the rocket rule.
func _share_messages(name: String, img: Image, own_pixels: bool) -> Array[String]:
	var out: Array[String] = []
	var edge: Array[Vector2i] = EDGE.outline(img)
	var reaches: Array[int] = [EDGE.REACH]
	if own_pixels:
		reaches.append(0)
	for reach: int in reaches:
		for background: Array in [["the hub", EDGE.HUB_SPACE], ["the clouds", EDGE.CLOUD]]:
			var share: float = EDGE.share_of(img, edge, background[1], reach)
			if share < EDGE.MIN_SHARE:
				out.append("%s: %.0f%% of its outline reads on %s%s, under %.0f%%" % [
					name, 100.0 * share, background[0], " on its own pixels" if reach == 0 else "", 100.0 * EDGE.MIN_SHARE])
	return out


## What is wrong with one enemy's drawn size; empty = in its class.
func _size_messages(dir: String, side: float) -> Array[String]:
	if not SIZE_CLASSES.has(dir):
		return ["%s: no entry in SIZE_CLASSES" % dir]
	var low := float(SIZE_CLASSES[dir][0])
	var high := float(SIZE_CLASSES[dir][1])
	if side < low or side > high:
		return ["%s: drawn %.1f px, its class is %.0f-%.0f" % [dir, side, low, high]]
	return []


## The failures of [param results] ("key" -> messages) that `pending` does not cover, and every entry of `pending` under
## [param prefix] that passes already or names nothing in the results.
func _judge(results: Dictionary, pending: Dictionary, prefix: String) -> Array[String]:
	var out: Array[String] = []
	for key: String in results:
		if not pending.has(key):
			out.append_array(results[key])
	for key: String in pending:
		if not key.begins_with(prefix):
			continue
		if not results.has(key):
			out.append("PENDING '%s' names nothing that is measured" % key)
		elif results[key].is_empty():
			out.append("PENDING '%s' passes now: delete its line" % key)
	return out


# --- sweeps ----------------------------------------------------------------------------------------------------------------------

func test_every_enemy_hull_rocket_and_mine_can_be_seen() -> void:
	# Name -> [texture, rocket rule]. One texture is measured once, however many scenes draw it.
	var sprites: Dictionary = {}
	var broken: Array[String] = []
	var rows: Array = []
	for dir: String in _roster["enemies"]:
		rows.append([_roster["enemies"][dir], false])
	for entry: Dictionary in _roster["rockets"]:
		rows.append([entry, true])
	for entry: Dictionary in _roster["mines"]:
		rows.append([entry, false])
	for row: Array in rows:
		var texture: Texture2D = row[0]["texture"]
		if texture == null:
			broken.append("%s: its root has no sprite with a texture" % row[0]["scene"])
			continue
		var name := _name_of(texture)
		sprites[name] = [texture, row[1] or (sprites.has(name) and sprites[name][1])]
	for name: String in EXTRA:
		sprites[name] = [load(SPRITES + name), false]

	var results: Dictionary = {}
	for name: String in sprites:
		results["share:" + name] = _share_messages(name, (sprites[name][0] as Texture2D).get_image(), sprites[name][1])

	assert_eq(broken, [] as Array[String], "every enemy, rocket and mine draws a sprite")
	assert_eq(_judge(results, PENDING, "share:"), [] as Array[String],
		"a sprite lost against the background: run scripts/rim-sprite.sh on it (--ordnance for a rocket)")


func test_every_enemy_is_the_size_of_its_class() -> void:
	var results: Dictionary = {}
	for dir: String in _roster["enemies"]:
		results["size:" + dir] = _size_messages(dir, _roster["enemies"][dir]["side"])

	assert_eq(_judge(results, PENDING, "size:"), [] as Array[String], "enemies outside their size class")
	var gone: Array = SIZE_CLASSES.keys().filter(func(dir: String) -> bool: return not _roster["enemies"].has(dir))
	assert_eq(gone, [], "SIZE_CLASSES names a directory with no enemy scene")


func test_the_sweeps_found_the_roster() -> void:
	assert_gte(_roster["enemies"].size(), MIN_ENEMY_SCENES, "the enemy walk collapsed")
	assert_gte(_roster["rockets"].size(), MIN_ROCKET_SCENES, "the rocket walk collapsed")
	assert_gte(_roster["mines"].size(), MIN_MINE_SCENES, "the mine walk collapsed")
	for key: String in PENDING:
		assert_true(key.begins_with("share:") or key.begins_with("size:"), "PENDING '%s' has no rule prefix, so nothing checks it" % key)


# --- the rules can fail ----------------------------------------------------------------------------------------------------------

func _synthetic(outline_color: Color, core: Color) -> Image:
	var img := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(2, 2, 12, 12), outline_color)
	img.fill_rect(Rect2i(3, 3, 10, 10), core)
	return img


func test_a_dark_hull_fails() -> void:
	var dark := Color8(20, 24, 40)
	assert_eq(_share_messages("dark", _synthetic(dark, dark), false).size(), 1, "lost on the hub, clear on the clouds")
	assert_eq(_share_messages("rimmed", _synthetic(EDGE.RIM_HULL, dark), false), [] as Array[String])


func test_a_rocket_that_reads_only_through_its_core_fails() -> void:
	var img := _synthetic(Color8(20, 24, 40), Color.WHITE)
	assert_eq(_share_messages("core", img, false).filter(func(m: String) -> bool: return m.contains("the hub")), [],
		"as a hull the bright core within 2 px is enough on the hub")
	var as_rocket := _share_messages("core", img, true)
	assert_eq(as_rocket.filter(func(m: String) -> bool: return m.contains("the hub") and m.contains("own pixels")).size(), 1,
		"as a rocket its dark outline fails on its own: %s" % [as_rocket])


func test_the_size_rule_has_no_tolerance() -> void:
	assert_eq(_size_messages("razor_drone", 40.0), [] as Array[String])
	assert_eq(_size_messages("razor_drone", 56.0), [] as Array[String])
	assert_eq(_size_messages("razor_drone", 39.0).size(), 1, "a 39 px hull in a 40-56 class fails")
	assert_eq(_size_messages("razor_drone", 56.5).size(), 1)
	assert_eq(_size_messages("a_new_enemy", 48.0).size(), 1, "a scene without a class fails")


func test_the_size_counts_the_scale_in_the_scene() -> void:
	var root := Node2D.new()
	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(_synthetic(Color.WHITE, Color.WHITE))
	sprite.scale = Vector2(-1.5, 2.0)
	root.add_child(sprite)
	assert_almost_eq(float(_entry("synthetic", root)["side"]), 24.0, 0.001, "12 drawn px times the larger scale")
	root.free()


func test_the_pending_list_can_only_shrink() -> void:
	var results := {"share:dark.png": ["dark.png: unreadable"] as Array[String], "share:fixed.png": [] as Array[String]}
	assert_eq(_judge(results, {"share:dark.png": "t0"}, "share:"), [] as Array[String], "a listed failure is waited for")
	assert_eq(_judge(results, {}, "share:"), ["dark.png: unreadable"] as Array[String], "an unlisted failure fails")
	assert_eq(_judge(results, {"share:dark.png": "t0", "share:fixed.png": "t0"}, "share:").size(), 1, "a passing entry fails")
	assert_eq(_judge(results, {"share:dark.png": "t0", "share:gone.png": "t0"}, "share:").size(), 1, "a stale name fails")
	assert_eq(_judge(results, {"share:dark.png": "t0", "size:razor_drone": "t0"}, "share:"), [] as Array[String],
		"the other rule's entries are not this one's to judge")
