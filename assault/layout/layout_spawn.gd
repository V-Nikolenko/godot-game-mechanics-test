@tool
class_name LayoutSpawn
extends LayoutPath
## One ship (or mirrored pair, train or formation) of a `LayoutWave`, flying the route drawn as this `Path2D`'s curve
## (Phase 15 t7, plan §2.8). Points are view pixels of the section's 1280 x 720 frame: move the node to move the whole path.
## Compiles to a `SpawnEntryResource` named `<section>/<wave node>/<spawn node>`. Children: `RouteStopMarker`,
## `RouteCueMarker` and `RouteLaunchPath` nodes.
##
## In the editor it also draws the mirrored copy and the formation slots (faint), the alive window in section time and a ghost
## of the ship at the layout's `preview_time`. The ghost's texture is read through `PackedScene.get_state()`: an enemy scene is
## never instantiated here (its root script is not `@tool`, so the editor would give a placeholder).

const COLOR_COPY := Color(0.7, 0.7, 1.0, 0.45)
const COLOR_LABEL := Color(1.0, 1.0, 1.0, 0.9)
## Spawns not alive within `preview_time` +- this are drawn faint (unless `show_all_paths`).
const PREVIEW_SLACK := 2.0

static var _ghost_cache: Dictionary = {}

@export var enemy: PackedScene:
	set(value):
		enemy = value
		for c in get_children():
			if c is RouteCueMarker:
				c.notify_property_list_changed()
		_changed()
## Seconds after the wave's trigger.
@export var delay: float = 0.0:
	set(value):
		delay = maxf(value, 0.0)
		_changed()
@export var anchor: AssaultFrame.RouteSpawnAnchor = AssaultFrame.RouteSpawnAnchor.VIEW_AT_SPAWN:
	set(value):
		anchor = value
		_changed()
## ROUTE flies the curve; OWN (bosses and structures, lint L7's allowlist) spawns at point 0 and runs its own Assault logic.
@export var motion: SpawnEntryResource.LayoutMotion = SpawnEntryResource.LayoutMotion.ROUTE:
	set(value):
		motion = value
		_changed()
## Also spawn a copy mirrored about x = 640.
@export var mirror: bool = false:
	set(value):
		mirror = value
		_changed()
@export var train_count: int = 1:
	set(value):
		train_count = maxi(value, 1)
		_changed()
@export var train_spacing: float = 0.0:
	set(value):
		train_spacing = maxf(value, 0.0)
		_changed()
## One copy per slot, each route moved by the slot offset (design units x `ArenaCamera.WORLD_SCALE`) and delayed by its delay.
@export var formation: FormationResource:
	set(value):
		formation = value
		_changed()
## Properties set on the spawned ship (`entity.set(key, value)`).
@export var initial_props: Dictionary = {}
## The difficulties this spawn exists at (Phase 16 t10a; bit = `1 << EnemyDifficulty.Level`, default all four): the compiler drops it
## from a level compiled at a difficulty whose bit is off. A spawn that is not at Normal goes **after** the wave's other spawns, so their seeds do not move.
@export_flags("Easy", "Normal", "Hard", "Very Hard") var difficulty_mask: int = EnemyDifficulty.MASK_ALL:
	set(value):
		difficulty_mask = value
		if Engine.is_editor_hint() and is_inside_tree():
			propagate_call(&"queue_redraw")  # the launch paths dim with the spawn


## The `RouteLaunchPath` children, in order.
func launch_paths() -> Array[RouteLaunchPath]:
	var out: Array[RouteLaunchPath] = []
	for c in get_children():
		if c is RouteLaunchPath:
			out.append(c)
	return out


## (first spawn, last copy's route end) in section seconds: the wave's trigger + `delay` ... + the last train member's and the
## latest formation slot's extra delay + the route's total time. A path with < 2 points has total 0.
func alive_window() -> Vector2:
	var wave := get_parent() as LayoutWave
	var start := (wave.trigger_time if wave != null else 0.0) + delay
	var total := 0.0
	if point_count() >= 2:
		total = RouteTimeline.new(LayoutCompiler.drawable_route(LayoutCompiler.route_from_path(self))).total_time()
	var extra := float(train_count - 1) * train_spacing
	var slot_delay := 0.0
	for slot: Array in LayoutCompiler.formation_offsets(formation):
		slot_delay = maxf(slot_delay, float(slot[1]))
	return Vector2(start, start + extra + slot_delay + total)


## The ghost texture of an enemy scene: the first `Sprite2D.texture`, or the first frame of the first `AnimatedSprite2D`
## animation, in its node table (an inherited base scene walked). Read through `get_state()`, never instantiated. Cached.
static func ghost_texture(scene: PackedScene) -> Texture2D:
	if scene == null:
		return null
	var key := scene.resource_path if scene.resource_path != "" else str(scene.get_instance_id())
	if _ghost_cache.has(key):
		return _ghost_cache[key]
	var found: Texture2D = null
	var state := scene.get_state()
	while state != null and found == null:
		for i in state.get_node_count():
			found = _texture_of(state, i)
			if found != null:
				break
		state = state.get_base_scene_state()
	_ghost_cache[key] = found
	return found


static func _texture_of(state: SceneState, i: int) -> Texture2D:
	var type := state.get_node_type(i)
	for p in state.get_node_property_count(i):
		var pname := state.get_node_property_name(i, p)
		var value: Variant = state.get_node_property_value(i, p)
		if type == "Sprite2D" and pname == &"texture" and value is Texture2D:
			return value
		if type == "AnimatedSprite2D" and pname == &"sprite_frames" and value is SpriteFrames:
			var frames := value as SpriteFrames
			for anim in frames.get_animation_names():
				if frames.get_frame_count(anim) > 0:
					return frames.get_frame_texture(anim, 0)
	return null


# --- editor drawing ---------------------------------------------------------------------------------------------------------

func _draw_overlay() -> void:
	if point_count() < 2:
		return
	var layout := _layout()
	var window := alive_window()
	var preview := layout.preview_time if layout != null else 0.0
	var in_section := layout == null or _section_index() == layout.preview_section
	var lit := (layout != null and layout.show_all_paths) or (in_section
			and window.x - PREVIEW_SLACK <= preview and preview <= window.y + PREVIEW_SLACK)
	var masked := AssaultLayout.preview_alpha(self, difficulty_mask)
	var alpha := (1.0 if lit else FAINT) * masked
	var route := LayoutCompiler.route_from_path(self)
	for copy: Dictionary in _copies(route):
		if copy["main"]:
			continue
		_draw_route_line(copy["route"], LayoutPath._a(COLOR_COPY, alpha))
	_draw_timing(alpha)
	draw_string(ThemeDB.fallback_font, curve.get_point_position(0) + Vector2(10.0, -10.0),
			"%s  %.1f–%.1f s" % [name, window.x, window.y], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, LayoutPath._a(COLOR_LABEL, alpha))
	if in_section:
		_draw_ghosts(route, preview, masked)


## Every copy the runtime spawns: { "route": frame-space route, "start": section time it spawns, "main": the drawn one }.
## Formation slots move by offset x WORLD_SCALE (`LayoutCompiler.formation_offsets()`, `WaveManager._expand_formation()`).
func _copies(route: EnemyRoute) -> Array:
	var wave := get_parent() as LayoutWave
	var base := (wave.trigger_time if wave != null else 0.0) + delay
	var out: Array = []
	for c: Dictionary in LayoutCompiler.expand_copies(route, formation, train_count, train_spacing, mirror, base, StringName(name)):
		# The drawn curve is the main copy only when slot 0 sits on it (no offset).
		out.append({"route": c["route"], "start": c["start"], "main": bool(c["main"]) and c["offset"] == Vector2.ZERO})
	return out


func _draw_ghosts(route: EnemyRoute, preview: float, alpha: float) -> void:
	var tex := ghost_texture(enemy)
	var to_local_xf := LayoutCompiler.frame_transform(self).affine_inverse()
	for copy: Dictionary in _copies(route):
		var timeline := RouteTimeline.new(LayoutCompiler.drawable_route(copy["route"]))
		var rt := preview - float(copy["start"])
		if rt < 0.0 or rt > timeline.total_time():
			continue
		var s := timeline.sample(rt)
		var p := to_local_xf * s.position
		# Editor approximation of the hull's rotation: nose-down art (the old rail convention).
		var rot := 0.0
		match face:
			EnemyRoute.RouteFace.TRAVEL:
				rot = s.heading - PI * 0.5
			EnemyRoute.RouteFace.FIXED:
				rot = (copy["route"] as EnemyRoute).face_angle
		if tex == null:
			draw_circle(p, 10.0, Color(1, 1, 1, 0.5 * alpha))
			continue
		draw_set_transform(p, rot, Vector2.ONE)
		draw_texture(tex, -tex.get_size() * 0.5, Color(1, 1, 1, 0.55 * alpha))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _layout() -> AssaultLayout:
	var n := get_parent()
	while n != null:
		if n is AssaultLayout:
			return n
		n = n.get_parent()
	return null


func _section_index() -> int:
	var section := LayoutCompiler.section_of(self)
	var layout := _layout()
	if section == null or layout == null:
		return -1
	return layout.sections().find(section)
