@tool
class_name LayoutTimelineModel
extends RefCounted
## Everything the editor timeline dock does (Phase 15 t9, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.10), as a plain class
## GUT can test: the sections and waves of an `AssaultLayout`, a section's length, where every ship is at a section time, and the
## edits the dock offers (add a wave, a spawn from a route template, a mirrored spawn, a stop, a cue). The plugin
## (`addons/assault_layout/`) only wires widgets to it and wraps each edit in an `EditorUndoRedoManager` action.
##
## **Editor-safe.** It never instantiates an enemy scene (in the editor an enemy root script is a placeholder): a ship's actions
## come only from `RouteActions.describe_scene()`, its nose angle from `LayoutLint.root_property()` / its root script's default,
## and every position from `RouteTimeline`, never from a live ship.
##
## **Wave order.** `WaveManager` fires waves in list order and `LayoutCompiler` keeps the section's child order, so the model keeps
## a section's `LayoutWave` children sorted by trigger time (`add_wave()`, `set_trigger()`; a tie goes after the existing waves).
##
## **Cache.** Each section's copies (compiled route + timeline) are cached until `invalidate()`; the model's own edits invalidate,
## and the dock invalidates on every undo / redo version change. A caller that edits the layout's nodes directly calls it too.

## §2.20's canonical spawn lines (view px): where point 0 of a TOP / LEFT / BOTTOM template sits.
const CANONICAL_TOP_Y := -440.0
const CANONICAL_LEFT_X := -360.0
const CANONICAL_BOTTOM_Y := 1160.0
const VIEW_SIZE := Vector2(1280.0, 720.0)
const MIRROR_AXIS := 640.0
const TEMPLATE_DIR := "res://assault/layout/templates/"
## A new stop's hold (s) when the dock does not say (judgement).
const DEFAULT_HOLD := 1.0
const EPS := 1e-6

var layout: AssaultLayout

## The difficulty the ships are previewed at (Phase 16 t11, an `EnemyDifficulty.Level`): `alive_at()` leaves out the spawns and cues
## a level compiled at it would not have. View state, not an edit: setting it drops the cache and writes only the layout's unsaved
## `preview_difficulty`, which dims the editor drawing.
var preview_difficulty: int = EnemyDifficulty.Level.NORMAL:
	set(value):
		preview_difficulty = value
		if layout != null:
			layout.preview_difficulty = value
		invalidate()

## section instance id -> Array of copy dictionaries (see `_section_copies()`).
var _cache: Dictionary = {}


func _init(p_layout: AssaultLayout = null) -> void:
	layout = p_layout


## Drops every cached copy (call after editing the layout's nodes directly).
func invalidate() -> void:
	_cache.clear()


# --- reading ---------------------------------------------------------------------------------------------------------------------

func sections() -> Array[LayoutSection]:
	if layout == null:
		var none: Array[LayoutSection] = []
		return none
	return layout.sections()


## The section's waves sorted by trigger time, ties in child order.
func waves(section: LayoutSection) -> Array[LayoutWave]:
	var out: Array[LayoutWave] = []
	if section == null:
		return out
	var indexed: Array = []
	var list := section.waves()
	for i in list.size():
		indexed.append([list[i], i])
	indexed.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0].trigger_time < b[0].trigger_time or (a[0].trigger_time == b[0].trigger_time and a[1] < b[1]))
	for pair: Array in indexed:
		out.append(pair[0])
	return out


## Seconds the dock's slider spans: a DURATION section's `duration`; otherwise the latest wave trigger or spawn route end
## (`LayoutSpawn.alive_window().y`, the last copy's).
func length(section: LayoutSection) -> float:
	if section == null:
		return 0.0
	if section.end_condition == LevelSection.EndCondition.DURATION:
		return maxf(section.duration, 0.0)
	var out := 0.0
	for wave in section.waves():
		out = maxf(out, wave.trigger_time)
		for spawn in wave.spawns():
			out = maxf(out, spawn.alive_window().y)
	return out


## Every ROUTE copy alive at section time `t` (route time `t - start` in [0, total]) at `preview_difficulty`, sorted by name:
## `{ name: StringName, spawn: LayoutSpawn, route: EnemyRoute (the copy's compiled route), position: Vector2 (view px in the section
## frame), heading: float, rotation: float }`.
## `rotation` is the `RouteFollower`'s facing rule with no player: TRAVEL `heading - forward`, FIXED `PI/2 + face_angle - forward`
## (`forward` = `sprite_forward_angle()`); PLAYER facing is approximated by TRAVEL (the follower turns toward the player). OWN spawns
## and spawns that do not compile are not listed.
func alive_at(section: LayoutSection, t: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in _section_copies(section):
		var timeline: RouteTimeline = c["timeline"]
		var rt := t - float(c["start"])
		if rt < -EPS or rt > timeline.total_time() + EPS:
			continue
		var s := timeline.sample(clampf(rt, 0.0, timeline.total_time()))
		var route: EnemyRoute = c["route"]
		var forward: float = c["forward"]
		var rot := s.heading - forward
		if route.face == EnemyRoute.RouteFace.FIXED:
			rot = PI / 2.0 + route.face_angle - forward
		out.append({"name": c["name"], "spawn": c["spawn"], "route": route, "position": s.position, "heading": s.heading,
				"rotation": rot})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["name"]) < String(b["name"]))
	return out


## The scene's `sprite_forward_angle`: the most derived scene that sets it on its root, else its root script's default, else
## `EnemyMover.DEFAULT_SPRITE_FORWARD_ANGLE`. Read through `get_state()`; never instantiated.
static func sprite_forward_angle(scene: PackedScene) -> float:
	if scene == null:
		return EnemyMover.DEFAULT_SPRITE_FORWARD_ANGLE
	var v: Variant = LayoutLint.root_property(scene, &"sprite_forward_angle")
	if v is float or v is int:
		return float(v)
	var script := LayoutLint.root_property(scene, &"script") as Script
	if script != null:
		var d: Variant = script.get_property_default_value(&"sprite_forward_angle")
		if d is float or d is int:
			return float(d)
	return EnemyMover.DEFAULT_SPRITE_FORWARD_ANGLE


## The interior curve point (1 ... n-2) nearest to where the spawn's main ship is at section time `t` (before its start: point 0's
## place; after its end: the last). -1 with fewer than 3 points. The dock's "add stop at nearest point" uses it: Godot's path
## editor does not expose its selected point to plugins.
func point_near(spawn: LayoutSpawn, t: float) -> int:
	if spawn == null or spawn.point_count() < 3:
		return -1
	var route := LayoutCompiler.route_from_path(spawn, Vector2.ZERO, preview_difficulty)
	var timeline := RouteTimeline.new(LayoutCompiler.drawable_route(route))
	var p := timeline.sample(clampf(t - _start_of(spawn), 0.0, timeline.total_time())).position
	var best := -1
	var best_d := INF
	for i in range(1, route.curve.point_count - 1):
		var d := route.curve.get_point_position(i).distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = i
	return best


## The lint of the whole layout, as compiled at `preview_difficulty`.
func lint() -> Array[LintIssue]:
	return LayoutLint.check(layout, preview_difficulty)


## The node an issue names (its path is relative to the layout root), or null.
func node_for(issue: LintIssue) -> Node:
	if issue == null or layout == null or issue.node_path.is_empty():
		return null
	return layout.get_node_or_null(issue.node_path)


## Every `.tres` under `dir` (not recursive) whose resource is an `EnemyRoute`, sorted. A missing dir gives an empty list.
static func templates(dir := TEMPLATE_DIR) -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with("/") or f.get_extension() != "tres":
			continue
		var path := dir.path_join(f)
		if load(path) is EnemyRoute:
			out.append(path)
	out.sort()
	return out


# --- editing -----------------------------------------------------------------------------------------------------------------------

## A new `LayoutWave` `W<n>` (first free n) at trigger `t`, inserted among the section's waves in trigger order (after every wave
## with trigger <= t) and owned by the scene root.
func add_wave(section: LayoutSection, t: float) -> LayoutWave:
	if section == null:
		return null
	var wave := LayoutWave.new()
	wave.trigger_time = maxf(t, 0.0)
	wave.name = _free_name(section, "W", 1)
	attach(section, wave, _scene_owner(), sorted_index(section, wave, wave.trigger_time))
	invalidate()
	return wave


## The child index `wave` must have in `section` for its trigger to be `t` and the waves to stay in trigger order: right after the
## last other wave with trigger <= t, else right before the first other wave (children that are not waves keep their places).
func sorted_index(section: LayoutSection, wave: LayoutWave, t: float) -> int:
	var others: Array[Node] = []
	for c in section.get_children():
		if c != wave:
			others.append(c)
	var last_le := -1
	var first_wave := -1
	for i in others.size():
		var w := others[i] as LayoutWave
		if w == null:
			continue
		if first_wave < 0:
			first_wave = i
		if w.trigger_time <= t:
			last_le = i
	if last_le >= 0:
		return last_le + 1
	if first_wave >= 0:
		return first_wave
	return others.size()


## Sets `wave.trigger_time` and moves it to its sorted place (see `sorted_index()`).
func set_trigger(wave: LayoutWave, t: float) -> void:
	if wave == null:
		return
	var section := wave.get_parent() as LayoutSection
	wave.trigger_time = maxf(t, 0.0)
	if section != null:
		section.move_child(wave, sorted_index(section, wave, wave.trigger_time))
	invalidate()


## A new `LayoutSpawn` in `wave` flying `template`: its curve holds the template's points in the section frame (the spawn's
## transform undoes the wave's, so a moved wave still compiles to the template's view points), with the template's speed and
## facing, a `RouteStopMarker` per stop and a `RouteCueMarker` per cue. With a finite `at` the §2.20 placement rule moves it first
## (`place()`); otherwise point 0 stays on the template's canonical edge line. Named after the enemy scene's file.
func add_spawn(wave: LayoutWave, template: EnemyRoute, enemy: PackedScene = null, at := Vector2.INF) -> LayoutSpawn:
	if wave == null or template == null or template.curve == null:
		return null
	var route := place(template, at) if at.is_finite() else template
	var spawn := LayoutSpawn.new()
	var base := "Spawn"
	if enemy != null and enemy.resource_path != "":
		base = enemy.resource_path.get_file().get_basename().to_pascal_case()
	spawn.name = _free_name(wave, base, 1, true)
	spawn.enemy = enemy
	spawn.transform = LayoutCompiler.frame_transform(wave).affine_inverse()
	var c := Curve2D.new()
	c.bake_interval = route.curve.bake_interval
	for i in route.curve.point_count:
		c.add_point(route.curve.get_point_position(i), route.curve.get_point_in(i), route.curve.get_point_out(i))
	spawn.curve = c
	spawn.speed = route.speed
	spawn.face = route.face
	spawn.face_angle = route.face_angle
	spawn.ease_legs = route.ease_legs
	var k := 0
	for st in route.stops:
		if st == null:
			continue
		var m := RouteStopMarker.new()
		m.name = "Stop%d" % k if k > 0 else "Stop"
		m.point = st.point
		m.hold = st.hold
		m.speed_after = st.speed_after
		spawn.add_child(m)
		k += 1
	k = 0
	for cue in route.cues:
		if cue == null:
			continue
		var m := RouteCueMarker.new()
		m.name = "Cue%d" % k if k > 0 else "Cue"
		m.time = cue.time
		m.stop = cue.stop
		m.offset = cue.offset
		m.action = cue.action
		m.params = cue.params.duplicate(true)
		spawn.add_child(m)
		k += 1
	attach(wave, spawn, _scene_owner())
	invalidate()
	return spawn


## §2.20's placement of a template on a spawn point `p` (view px): the edge is chosen from p (LEFT x < 0, RIGHT x > 1280, TOP y < 0,
## BOTTOM y > 720; inside the view: none). RIGHT mirrors the template about x 640 first and then slides like LEFT; a TOP / BOTTOM p
## right of 640 mirrors too (templates are drawn for the left half). When p's edge is the template's own, the whole body slides
## along the edge (x for TOP / BOTTOM, y for LEFT) by p - point 0, clamped to `slide_range` (negated and swapped for a mirrored x
## slide); it never crosses the edge. Point 0 is then replaced by p. A p with no edge, or another edge, only replaces point 0.
static func place(template: EnemyRoute, p: Vector2) -> EnemyRoute:
	var edge := edge_of(p)
	var r := template
	var axis_x := true
	var own_edge := false
	match edge:
		&"left":
			own_edge = template.entry_edge == EnemyRoute.RouteEdge.LEFT
			axis_x = false
		&"right":
			own_edge = template.entry_edge == EnemyRoute.RouteEdge.LEFT
			axis_x = false
			if own_edge:
				r = template.mirrored(MIRROR_AXIS)
		&"top", &"bottom":
			var want := EnemyRoute.RouteEdge.TOP if edge == &"top" else EnemyRoute.RouteEdge.BOTTOM
			own_edge = template.entry_edge == want
			if own_edge and p.x > MIRROR_AXIS:
				r = template.mirrored(MIRROR_AXIS)
	if r.curve == null or r.curve.point_count == 0:
		return r.translated(Vector2.ZERO)
	if own_edge:
		var p0 := r.curve.get_point_position(0)
		var lo := template.slide_range.x
		var hi := template.slide_range.y
		var delta := 0.0
		if axis_x:
			if r != template:
				# Mirrored about x 640: a slide of d on the template is -d on the copy.
				var m_lo := -hi
				hi = -lo
				lo = m_lo
			delta = clampf(p.x - p0.x, lo, hi)
			r = r.translated(Vector2(delta, 0.0))
		else:
			delta = clampf(p.y - p0.y, lo, hi)
			r = r.translated(Vector2(0.0, delta))
	return r.with_point(0, p)


## The screen edge a view point lies beyond: &"left", &"right", &"top", &"bottom", or &"" inside the view.
static func edge_of(p: Vector2) -> StringName:
	if p.x < 0.0:
		return &"left"
	if p.x > VIEW_SIZE.x:
		return &"right"
	if p.y < 0.0:
		return &"top"
	if p.y > VIEW_SIZE.y:
		return &"bottom"
	return &""


## Point 0 of `route` lies on its `entry_edge`'s canonical line (± 0.5 px). NONE: false.
static func on_canonical_line(route: EnemyRoute) -> bool:
	if route == null or route.curve == null or route.curve.point_count == 0:
		return false
	var p0 := route.curve.get_point_position(0)
	match route.entry_edge:
		EnemyRoute.RouteEdge.TOP:
			return absf(p0.y - CANONICAL_TOP_Y) <= 0.5
		EnemyRoute.RouteEdge.LEFT:
			return absf(p0.x - CANONICAL_LEFT_X) <= 0.5
		EnemyRoute.RouteEdge.BOTTOM:
			return absf(p0.y - CANONICAL_BOTTOM_Y) <= 0.5
	return false


## A mirrored sibling of `spawn` (`<name>M`, `<name>M2`, …): its curve and every `RouteLaunchPath` child's curve mirrored about
## x 640 in the section frame (points and handles; fresh `Curve2D`s), `face_angle` negated, `initial_props` and cue `params`
## deep-copied. A formation's slot offsets are not mirrored (the resource is shared; the runtime `mirror` flag mirrors slots).
func mirror(spawn: LayoutSpawn) -> LayoutSpawn:
	if spawn == null or spawn.get_parent() == null:
		return null
	var copy := spawn.duplicate() as LayoutSpawn
	copy.name = _free_name(spawn.get_parent(), String(spawn.name) + "M", 1, true)
	copy.initial_props = spawn.initial_props.duplicate(true)
	# duplicate() keeps the original's transform, so the copy's frame transform equals the original's.
	var parent_xf := LayoutCompiler.frame_transform(spawn.get_parent())
	_mirror_path(copy, parent_xf * spawn.transform)
	copy.face_angle = -spawn.face_angle
	for i in spawn.get_child_count():
		var src := spawn.get_child(i)
		var dst := copy.get_child(i)
		if src is RouteLaunchPath and dst is RouteLaunchPath:
			_mirror_path(dst as Path2D, parent_xf * spawn.transform * (src as Node2D).transform)
			(dst as RouteLaunchPath).face_angle = -(src as RouteLaunchPath).face_angle
		elif src is RouteCueMarker and dst is RouteCueMarker:
			(dst as RouteCueMarker).params = (src as RouteCueMarker).params.duplicate(true)
	attach(spawn.get_parent(), copy, _scene_owner(), spawn.get_index() + 1)
	invalidate()
	return copy


## A `RouteStopMarker` on curve point `point` holding `hold` s, appended after the spawn's last stop marker so every existing stop
## index (a cue's `stop`) still names the same stop. Null (nothing added) when `point` is not interior (1 ... n-2) or already
## holds a stop.
func add_stop(spawn: LayoutSpawn, point: int, hold := DEFAULT_HOLD) -> RouteStopMarker:
	if spawn == null or point < 1 or point > spawn.point_count() - 2:
		return null
	var last := -1
	for m in spawn.stop_markers():
		if m.point == point:
			return null
		last = m.get_index()
	var marker := RouteStopMarker.new()
	marker.name = _free_name(spawn, "Stop", 1, true)
	marker.point = point
	marker.hold = maxf(hold, 0.0)
	attach(spawn, marker, _scene_owner(), last + 1 if last >= 0 else -1)
	invalidate()
	return marker


## A `RouteCueMarker` at section time `t` on the spawn's main ship: route time `t - start` (null outside [0, total)). Inside a
## stop's hold it is stop-relative (`stop`, `offset` from arrival), so it stays on the stop when legs change; else `time`. `action`
## empty: `wait` when the ship has it, else the first of its actions. An action the ship does not have: null.
func add_cue(spawn: LayoutSpawn, t: float, action := &"") -> RouteCueMarker:
	if spawn == null or spawn.point_count() < 2:
		return null
	var route := LayoutCompiler.route_from_path(spawn, Vector2.ZERO, preview_difficulty)
	var timeline := RouteTimeline.new(LayoutCompiler.drawable_route(route))
	var rt := t - _start_of(spawn)
	if rt < -EPS or rt >= timeline.total_time():
		return null
	rt = maxf(rt, 0.0)
	var described := RouteActions.describe_scene(spawn.enemy) if spawn.enemy != null else {}
	if described.is_empty():
		described = RouteActions.new().describe()
	if action == &"":
		if described.has(&"wait"):
			action = &"wait"
		else:
			var names := PackedStringArray()
			for k in described:
				names.append(String(k))
			names.sort()
			action = StringName(names[0]) if not names.is_empty() else &""
	if not described.has(action):
		return null
	var marker := RouteCueMarker.new()
	marker.name = _free_name(spawn, "Cue", 1, true)
	marker.action = action
	var stops := spawn.stop_markers()
	var at_stop := -1
	for i in stops.size():
		var window := timeline.time_at_stop(i)
		if window.x >= 0.0 and rt >= window.x - EPS and rt <= window.y + EPS:
			at_stop = i
			break
	if at_stop >= 0:
		marker.stop = at_stop
		marker.offset = maxf(rt - timeline.time_at_stop(at_stop).x, 0.0)
		marker.time = -1.0
	else:
		marker.time = rt
	attach(spawn, marker, _scene_owner())
	invalidate()
	return marker


## Adds `node` under `parent` (at child `index`, or last when < 0) and sets `owner` on it and every descendant (a node removed from
## the tree loses its owner, and `duplicate()` leaves the copies' children unowned). The plugin's redo calls it.
static func attach(parent: Node, node: Node, owner: Node, index := -1) -> void:
	if parent == null or node == null:
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	# An off-tree remove keeps the owners; an owner outside the new subtree would be inconsistent on re-adding.
	_unown(node, node)
	parent.add_child(node, true)
	if index >= 0 and index < parent.get_child_count():
		parent.move_child(node, index)
	if owner != null:
		_own(node, owner)


## Removes `node` from its parent (it is not freed: the undo history keeps it). The plugin's undo calls it.
static func detach(node: Node) -> void:
	if node != null and node.get_parent() != null:
		node.get_parent().remove_child(node)


# --- internals ----------------------------------------------------------------------------------------------------------------------

## Every ROUTE copy of `section` (cached): `{ name, spawn, route, timeline, start, forward }`.
func _section_copies(section: LayoutSection) -> Array:
	if section == null or layout == null:
		return []
	var key := section.get_instance_id()
	if _cache.has(key):
		return _cache[key]
	var out: Array = []
	for wave in section.waves():
		for spawn in wave.spawns():
			var issues: Array = []
			var entry := LayoutCompiler.compile_spawn(layout, section, wave, spawn, issues, preview_difficulty)
			if entry == null or entry.motion != SpawnEntryResource.LayoutMotion.ROUTE or entry.route.curve.point_count < 2:
				continue
			var forward := sprite_forward_angle(entry.ship_scene)
			for c: Dictionary in LayoutCompiler.copies(entry, wave.trigger_time + entry.spawn_delay):
				out.append({
					"name": c["name"], "spawn": spawn, "route": c["route"], "start": c["start"], "forward": forward,
					"timeline": RouteTimeline.new(LayoutCompiler.drawable_route(c["route"])),
				})
	_cache[key] = out
	return out


## Section time the spawn's main ship appears.
func _start_of(spawn: LayoutSpawn) -> float:
	var wave := spawn.get_parent() as LayoutWave
	return (wave.trigger_time if wave != null else 0.0) + spawn.delay


func _scene_owner() -> Node:
	if layout == null:
		return null
	return layout.owner if layout.owner != null else layout


## `base` (when `bare_first` and free), else `base<n>` from `start`, unique among `parent`'s children.
static func _free_name(parent: Node, base: String, start: int, bare_first := false) -> String:
	if bare_first and parent.get_node_or_null(NodePath(base)) == null:
		return base
	var n := maxi(start, 1)
	if bare_first and n < 2:
		n = 2
	while parent.get_node_or_null(NodePath("%s%d" % [base, n])) != null:
		n += 1
	return "%s%d" % [base, n]


## Mirrors `path`'s curve about x 640 of the section frame; `frame_xf` maps the path's local space to the section frame.
static func _mirror_path(path: Path2D, frame_xf: Transform2D) -> void:
	if path.curve == null:
		return
	var inv := frame_xf.affine_inverse()
	var c := Curve2D.new()
	c.bake_interval = path.curve.bake_interval
	for i in path.curve.point_count:
		var p := frame_xf * path.curve.get_point_position(i)
		var hi := frame_xf.basis_xform(path.curve.get_point_in(i))
		var ho := frame_xf.basis_xform(path.curve.get_point_out(i))
		var mp := Vector2(2.0 * MIRROR_AXIS - p.x, p.y)
		c.add_point(inv * mp, inv.basis_xform(Vector2(-hi.x, hi.y)), inv.basis_xform(Vector2(-ho.x, ho.y)))
	path.curve = c


static func _unown(node: Node, root: Node) -> void:
	if node.owner != null and node.owner != root and not root.is_ancestor_of(node.owner):
		node.owner = null
	for c in node.get_children():
		_unown(c, root)


static func _own(node: Node, owner: Node) -> void:
	if node != owner:
		node.owner = owner
	for c in node.get_children():
		_own(c, owner)
