@tool
class_name LayoutCompiler
extends RefCounted
## Turns an `AssaultLayout` scene into level data (Phase 15 t7, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.8): sections,
## waves and spawn entries `WaveManager` runs, and the per-section event lists. Static and pure: it works on a freshly
## instantiated, off-tree layout, keeps no node and modifies none, and never instantiates an enemy scene.
##
## **Frames.** A route's points are view pixels of its section's 1280 x 720 frame: a point's coordinates in the section node's
## space. `frame_transform()` composes the local transforms from a node up to its `LayoutSection` (off-tree too, where
## `get_global_transform()` is an error), so moving a path's node moves the whole path and moving a section moves nothing.

const VIEW_CENTRE := Vector2(640.0, 360.0)


## Whether a node carrying `mask` (`difficulty_mask`) exists at `difficulty` (an `EnemyDifficulty.Level`).
static func in_mask(mask: int, difficulty: int) -> bool:
	return mask & EnemyDifficulty.bit(difficulty) != 0


## Every section of `layout`. Problems that are not a crash (a spawn with no enemy, a path with no points) are appended to
## `issues` as `{ "rule": StringName, "node_path": NodePath (relative to the layout root), "message": String }`; t8's lint
## reports them. A spawn with no enemy is skipped.
##
## `difficulty` (Phase 16 t10a): a `LayoutSpawn` or `RouteCueMarker` whose `difficulty_mask` lacks it is left out. Every entry's
## `seed_index` is its position in the wave as if nothing were masked, so a dropped spawn moves no other spawn's seed. Sections and
## waves are never dropped.
static func compile(layout: AssaultLayout, issues: Array = [], difficulty := EnemyDifficulty.Level.NORMAL) -> Array[LevelSection]:
	var out: Array[LevelSection] = []
	if layout == null:
		return out
	for section in layout.sections():
		out.append(_compile_section(layout, section, issues, difficulty))
	return out


## `{ section_name: [ { "time", "kind", "columns", "warn", "active", "challenge", "scene", "position" } ] }`, each list sorted
## by time (stable). `columns` is an Array of ints (the shape of `Level1Director.laser_column_schedule()`); `position` is the
## event's point in its section frame (a LASER_WALL is placed there, anchor WORLD); `scene` is the LASER_WALL scene (else null).
## An event whose `difficulty_mask` lacks `difficulty` is left out.
static func events(layout: AssaultLayout, difficulty := EnemyDifficulty.Level.NORMAL) -> Dictionary:
	var out: Dictionary = {}
	if layout == null:
		return out
	for section in layout.sections():
		var rows: Array = []
		for ev in _events_under(section):
			if not in_mask(ev.difficulty_mask, difficulty):
				continue
			var columns: Array = []
			for x in ev.columns:
				columns.append(int(x))
			rows.append({
				"time": ev.trigger_time,
				"kind": ev.kind,
				"columns": columns,
				"warn": ev.warn,
				"active": ev.active,
				"challenge": ev.challenge,
				"scene": ev.wall_scene() if ev.kind == LayoutEvent.LayoutEventKind.LASER_WALL else null,
				"position": frame_transform(ev).origin,
			})
		# Stable sort by time: index as the tie-break.
		var indexed: Array = []
		for i in rows.size():
			indexed.append([rows[i], i])
		indexed.sort_custom(func(a: Array, b: Array) -> bool:
			return a[0]["time"] < b[0]["time"] or (a[0]["time"] == b[0]["time"] and a[1] < b[1]))
		var sorted: Array = []
		for pair: Array in indexed:
			sorted.append(pair[0])
		out[section.resolved_name()] = sorted
	return out


## One `Path2D` (a `LayoutSpawn`, a `RouteLaunchPath`, a boss bay's route path) and its `RouteStopMarker` / `RouteCueMarker`
## children as an `EnemyRoute`: each point (handles through the basis only) in its section frame, minus `relative_to`. With no
## `LayoutSection` ancestor the path's own local points are used. Speed and facing come from a `LayoutPath`; a plain `Path2D`
## keeps the `EnemyRoute` defaults. A null path or curve gives an empty curve. A cue marker whose `difficulty_mask` lacks
## `difficulty` is left out (a cue names a stop by index and stops are never masked, so the other cues are unaffected).
static func route_from_path(path: Path2D, relative_to := Vector2.ZERO, difficulty := EnemyDifficulty.Level.NORMAL) -> EnemyRoute:
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	r.curve = c
	if path == null:
		return r
	var xf := frame_transform(path)
	if path.curve != null:
		c.bake_interval = path.curve.bake_interval
		for i in path.curve.point_count:
			c.add_point(xf * path.curve.get_point_position(i) - relative_to,
					xf.basis_xform(path.curve.get_point_in(i)), xf.basis_xform(path.curve.get_point_out(i)))
	if path is LayoutPath:
		var lp := path as LayoutPath
		r.speed = lp.speed
		r.face = lp.face
		r.face_angle = lp.face_angle
		r.ease_legs = lp.ease_legs
	var stops: Array[RouteStop] = []
	var cues: Array[RouteCue] = []
	for child in path.get_children():
		if child is RouteStopMarker:
			stops.append((child as RouteStopMarker).to_stop())
		elif child is RouteCueMarker and in_mask((child as RouteCueMarker).difficulty_mask, difficulty):
			cues.append((child as RouteCueMarker).to_cue())
	r.stops = stops
	r.cues = cues
	return r


## `node`'s transform in its `LayoutSection`'s space (identity at the section; the composed local transforms of every
## `Node2D` from `node` up to it). With no section ancestor: identity. Works off-tree.
static func frame_transform(node: Node) -> Transform2D:
	var section := section_of(node)
	if section == null:
		return Transform2D.IDENTITY
	var xf := Transform2D.IDENTITY
	var n := node
	while n != null and n != section:
		if n is Node2D:
			xf = (n as Node2D).transform * xf
		n = n.get_parent()
	return xf


## The nearest `LayoutSection` at or above `node`, or null.
static func section_of(node: Node) -> LayoutSection:
	var n := node
	while n != null:
		if n is LayoutSection:
			return n
		n = n.get_parent()
	return null


## `[pixel offset, delay]` per slot of `formation` (none for null): the slot offset (design units) x `ArenaCamera.WORLD_SCALE`,
## exactly as `WaveManager._expand_formation()` translates a route entry's slots (plan §2.7). The editor drawing and the alive
## window use it.
static func formation_offsets(formation: FormationResource) -> Array:
	var out: Array = []
	if formation == null:
		return out
	for slot: FormationResource.FormationSlot in formation.compute_slots():
		out.append([slot.offset * ArenaCamera.WORLD_SCALE, slot.delay])
	return out


## Every copy `WaveManager` spawns of one ROUTE entry, the one expansion the lint (t8), the editor drawing and the timeline model
## (t9) share, exactly as `WaveManager._expand_formation()` then `_expand_copies()` fan it out: each formation slot (route
## translated by `formation_offsets()`, start + the slot delay), then each train member k (start + k x `train_spacing`, name
## `_t<k>`), each followed by its mirror when `mirror` is set (`route.mirrored()`, name `_m`). One entry per copy:
## `{ name: StringName, route: EnemyRoute, start: float (base_time + extras), offset: Vector2 (the slot's px offset), main: bool
## (slot 0, member 0, not the mirror), slot_twin: bool (a slot after the first: it shares the compiled name at runtime) }`.
static func copies(entry: SpawnEntryResource, base_time: float) -> Array:
	return expand_copies(entry.route, entry.formation, entry.train_count, entry.train_spacing, entry.mirror, base_time,
			entry.spawn_name)


## `copies()` from the fields themselves (a `LayoutSpawn` draws its copies without compiling an entry).
static func expand_copies(route: EnemyRoute, formation: FormationResource, train_count: int, train_spacing: float, mirror: bool,
		base_time: float, spawn_name: StringName) -> Array:
	var slots: Array = formation_offsets(formation)
	if slots.is_empty():
		slots = [[Vector2.ZERO, 0.0]]
	var out: Array = []
	for si in slots.size():
		var offset: Vector2 = slots[si][0]
		var slot_route := route.translated(offset) if offset != Vector2.ZERO else route
		for k in maxi(train_count, 1):
			var start := base_time + float(slots[si][1]) + float(k) * train_spacing
			var name := String(spawn_name) + ("_t%d" % k if k > 0 else "")
			out.append({"name": StringName(name), "route": slot_route, "start": start, "offset": offset,
					"main": si == 0 and k == 0, "slot_twin": si > 0})
			if mirror:
				out.append({"name": StringName(name + "_m"), "route": slot_route.mirrored(), "start": start, "offset": offset,
						"main": false, "slot_twin": si > 0})
	return out


## A copy of `route` with every stop outside points 1 ... n-2 dropped, so the editor drawing can build a `RouteTimeline` on
## every redraw without its error on an invalid stop. Cues on a dropped stop are kept (they resolve to -1 and are not drawn).
## The compiled route keeps every stop (t8's lint reports the bad one).
static func drawable_route(route: EnemyRoute) -> EnemyRoute:
	var r := route.translated(Vector2.ZERO)
	var n := r.curve.point_count if r.curve != null else 0
	var stops: Array[RouteStop] = []
	for st in route.stops:
		if st != null and st.point >= 1 and st.point <= n - 2:
			stops.append(st.duplicate())
	r.stops = stops
	# A cue that named a dropped stop by index would now name another one: point it at nothing instead.
	var keep: Dictionary = {}
	var kept := 0
	for i in route.stops.size():
		var st := route.stops[i]
		if st != null and st.point >= 1 and st.point <= n - 2:
			keep[i] = kept
			kept += 1
	for cue in r.cues:
		if cue != null and cue.stop >= 0:
			cue.stop = keep.get(cue.stop, route.stops.size() + 1000)
	return r


# --- internals ------------------------------------------------------------------------------------------------------------------

static func _compile_section(layout: AssaultLayout, section: LayoutSection, issues: Array, difficulty: int) -> LevelSection:
	var ls := LevelSection.new()
	ls.section_name = section.resolved_name()
	ls.end_condition = section.end_condition
	ls.duration = section.duration
	ls.enemies_cleared_timeout = section.enemies_cleared_timeout
	ls.background_phase = section.background_phase
	ls.transition_in_duration = section.transition_in_duration
	var waves: Array[WaveResource] = []
	for wave in section.waves():
		var wr := WaveResource.new()
		wr.trigger_time = wave.trigger_time
		var entries: Array[SpawnEntryResource] = []
		var unfiltered := 0  # this spawn's position among the wave's compilable spawns, masked or not
		for spawn in wave.spawns():
			var entry := compile_spawn(layout, section, wave, spawn, issues, difficulty)
			if entry != null:
				entry.seed_index = unfiltered
				entries.append(entry)
			if spawn.enemy != null:
				unfiltered += 1
		wr.entries = entries
		waves.append(wr)
	ls.waves = waves
	return ls


## One `LayoutSpawn` as a `SpawnEntryResource` (null, with a `no_enemy` issue, when it has no enemy; null with no issue when its
## `difficulty_mask` lacks `difficulty`). Public for `LayoutLint` (t8), which lints the compiled entry while keeping the spawn
## node for its issue paths. `seed_index` is left at -1: only `compile()` knows the spawn's position in its wave.
static func compile_spawn(layout: AssaultLayout, section: LayoutSection, wave: LayoutWave, spawn: LayoutSpawn,
		issues: Array, difficulty := EnemyDifficulty.Level.NORMAL) -> SpawnEntryResource:
	var where := layout.get_path_to(spawn)
	if spawn.enemy == null:
		issues.append({"rule": &"no_enemy", "node_path": where, "message": "spawn %s has no enemy scene; skipped" % where})
		return null
	if not in_mask(spawn.difficulty_mask, difficulty):
		return null
	var e := SpawnEntryResource.new()
	e.ship_scene = spawn.enemy
	e.spawn_delay = spawn.delay
	e.route = route_from_path(spawn, Vector2.ZERO, difficulty)
	e.anchor = spawn.anchor
	e.motion = spawn.motion
	e.spawn_name = StringName("%s/%s/%s" % [section.resolved_name(), wave.name, spawn.name])
	e.mirror = spawn.mirror
	e.train_count = spawn.train_count
	e.train_spacing = spawn.train_spacing
	e.formation = spawn.formation
	e.initial_props = spawn.initial_props.duplicate(true)
	var launch: Dictionary = {}
	for lp in spawn.launch_paths():
		var start := Vector2.ZERO
		if lp.point_count() > 0:
			start = frame_transform(lp) * lp.curve.get_point_position(0)
		launch[StringName(lp.name)] = route_from_path(lp, start, difficulty)
	e.launch_routes = launch
	if e.route.curve.point_count > 0:
		# Design units for any old reader and for an OWN spawn, which WaveManager places by `base_offset` (plan §2.7): the view
		# centre is design (0, 0). Exact for VIEW_AT_SPAWN.
		e.base_offset = (e.route.curve.get_point_position(0) - VIEW_CENTRE) / ArenaCamera.WORLD_SCALE
	else:
		issues.append({"rule": &"no_points", "node_path": where, "message": "spawn %s has no route points" % where})
	return e


static func _events_under(node: Node) -> Array[LayoutEvent]:
	var out: Array[LayoutEvent] = []
	for c in node.get_children():
		if c is LayoutEvent:
			out.append(c)
		out.append_array(_events_under(c))
	return out
