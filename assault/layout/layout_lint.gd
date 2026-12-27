@tool
class_name LayoutLint
extends RefCounted
## The rules every Assault layout is checked by (Phase 15 t8, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.9): no pop-in or
## pop-out, valid cues, fire only inside the frame, strict motion only, ENEMIES_CLEARED sections that clear in time, a readability
## warning for a path through a lit level laser, density inside the `LayoutBudget`, resolvable names, section time, no EMP
## threat in Assault, well-formed difficulty masks, and no launched ship that would vanish with its launcher. `check()` returns `LintIssue`s; the gate fails on an ERROR (`test_layout_lint.gd` sweeps every
## `*_layout.tscn`) and the editor dock (t9) shows both severities. Static and pure: it works on a freshly instantiated,
## off-tree layout and modifies nothing.
##
## **It never instantiates an enemy scene** (an enemy root script is not `@tool`, so in the editor it is a placeholder): the hull is
## the scene's body `CollisionShape2D` read through `PackedScene.get_state()` (`hull_rect()`), the actions come from
## `RouteActions.describe_scene()`, and a scene's classes from its root script's `get_global_name()` and its bases'.
##
## **Difficulty (Phase 16 t10b).** `check()` takes an `EnemyDifficulty.Level` and lints what the compiler emits at it: a masked-off
## spawn, cue or event does not exist there for any rule (so L11 fails a name param whose spawn is absent at that difficulty). One
## `LayoutBudget` holds for every difficulty. L14 is the one rule about the masks themselves and reports the same at all four. The
## gate sweeps every layout at all four; the editor dock still checks Normal.
##
## **Copies.** A spawn is linted per copy, expanded exactly as `WaveManager` spawns it: each formation slot (route translated by
## the slot offset x `ArenaCamera.WORLD_SCALE`, start + the slot delay) x each train member (start + k x spacing, name `_t<k>`) x
## the mirror (`route.mirrored()`, name `_m`). A copy's section time starts at its wave's trigger + `delay` + those extras.
##
## **The pan box.** The `ArenaCamera` pans its follow offset within x +-100, y +-380 of rest (`LayoutSection.PAN`). At pan p the
## view is `Rect2(p, 1280 x 720)` in at-rest world pixels; a route's frame origin is p (VIEW_AT_SPAWN), (0, p.y) (WORLD_X_VIEW_Y)
## or (0, 0) (WORLD). L2 tests point 0 against the union of the views over the box (`spawn_views()`, exact). L8 / L10's exit
## overrun (`exit_overrun()`) narrows the box to the pans that keep the ship alive past its end, then takes that box's corners:
## the exit time along a fixed ray is a min of a term in p.x alone and one in p.y alone, each linear. L9 uses the box's centre
## and the route's own time (not the exit overrun); L6 tests positions in the route's frame, i.e. against the view at rest.
##
## **The player's EMP stretches lifetimes, and that is accepted.** Each EMP Blast holds every route ship it reaches for up to 5 s
## (cooldown 15 s, plan §2.4), so a route ship can outlive the lifetime L8 and L10 compute, which are exact only for a player who
## never fires it. The AI budgets had the same slack; nothing models it. An ENEMIES_CLEARED section still advances at its timeout.

const RULE_IDS := {
	&"no_enemy": "L0", &"no_points": "L0",
	&"route_shape": "L1", &"no_pop_in": "L2", &"no_pop_out": "L3", &"cue_valid": "L4", &"stop_fits": "L5",
	&"fire_in_frame": "L6", &"strict_only": "L7", &"clears_in_time": "L8", &"laser_crossing": "L9", &"density": "L10",
	&"names": "L11", &"section_time": "L12", &"no_emp_in_assault": "L13", &"difficulty_mask": "L14",
	&"launch_outlives_ship": "L15",
}
## Cue params that name another spawn (§2.16's ward `target`, §2.17's twin `partner`): L11 resolves them. The value is the
## other copy's **full compiled name**, the key `WaveManager.live_spawn()` takes: `<section>/<wave>/<spawn>[_t<k>][_m]`.
const NAME_PARAMS: Array[StringName] = [&"partner", &"target"]
## Cue params that name a `RouteLaunchPath` child of the spawn (§2.18's `route`, §2.17's tender `route_a` / `route_b`): L4.
const ROUTE_PARAMS: Array[StringName] = [&"route", &"route_a", &"route_b"]
## `RouteFollower.min_exit_speed`'s default: the speed (px/s) a route ship keeps at least after its route ends. L8 / L10's exit
## overrun mirrors the runtime with it; `LayoutBudget.min_exit_speed` is L3's authoring rule (they agree at 120 today).
const FOLLOWER_MIN_EXIT_SPEED := 120.0
## `ArenaCamera._PROJECTILE_MARGIN`: `EnemyWorld.projectile_world_rect()` is the world (every view of the pan box) grown by it.
const PROJECTILE_MARGIN := 64.0
## Half of `LaserRay._BEAM_WIDTH` (56): a level laser's lethal strip is its x +- this.
const BEAM_HALF_WIDTH := 28.0
## `LaserRay._TILE`: a ray's beam is `segment_count` x this long, down its local +Y.
const RAY_TILE := 128.0
const EMP_VARIANT := 5  # EnemyMine.Variant.EMP (append-only enum)
const EMP_ZONE_DIR := "res://assault/scenes/hazards/emp_zone/"
const SECTOR_JAMMER_DIR := "res://assault/scenes/enemies/sector_jammer/"
const LASER_RAY_SCRIPT := "res://assault/scenes/hazards/laser_ray/laser_ray.gd"
## A clock comparison's slack (the level clock's own epsilon).
const EPS := 1e-6

static var _hull_cache: Dictionary = {}
static var _class_cache: Dictionary = {}


# --- the checker ---------------------------------------------------------------------------------------------------------------

## Every issue of `layout` as compiled at `difficulty` (an `EnemyDifficulty.Level`), in section order, then the L14 mask issues. A
## layout with no `budget` is checked against `LayoutBudget.new()`, the same budget at every difficulty.
static func check(layout: AssaultLayout, difficulty := EnemyDifficulty.Level.NORMAL) -> Array[LintIssue]:
	var out: Array[LintIssue] = []
	if layout == null:
		return out
	var budget: LayoutBudget = layout.budget if layout.budget != null else LayoutBudget.new()
	var events := LayoutCompiler.events(layout, difficulty)
	var all_names: Dictionary = {}  # copy name -> node path of its first spawn
	for section in layout.sections():
		var copies: Array = []
		var last_trigger := 0.0
		for wave in section.waves():
			last_trigger = maxf(last_trigger, wave.trigger_time)
			for spawn in wave.spawns():
				var compile_issues: Array = []
				var entry := LayoutCompiler.compile_spawn(layout, section, wave, spawn, compile_issues, difficulty)
				for ci: Dictionary in compile_issues:
					out.append(LintIssue.new(LintIssue.Severity.ERROR, ci["rule"], ci["node_path"], ci["message"]))
				if entry == null:
					continue
				var where := layout.get_path_to(spawn)
				var classes := root_classes(entry.ship_scene)
				_check_emp(out, where, entry, classes)
				if entry.motion == SpawnEntryResource.LayoutMotion.OWN:
					_check_own(out, budget, section, where, entry, classes)
					continue
				if entry.route.curve.point_count == 0:
					continue
				# One timeline per route for this spawn (shape, cues and the unshifted copy): it is immutable once built.
				var timeline := _check_shape(out, budget, where, entry.route)
				if timeline == null:
					continue
				for lp in spawn.launch_paths():
					_check_shape(out, budget, layout.get_path_to(lp), entry.launch_routes.get(StringName(lp.name)))
				var spawn_copies := _copies(wave, where, entry, classes, timeline)
				_check_cues(out, budget, where, spawn, entry, spawn_copies, timeline)
				for copy: Dictionary in spawn_copies:
					_check_ends(out, budget, where, copy)
					var name: StringName = copy["name"]
					if not bool(copy["slot_twin"]):
						if all_names.has(name):
							out.append(_err(&"names", where, "spawn name %s is used twice (also %s)" % [name, all_names[name]]))
						else:
							all_names[name] = where
				copies.append_array(spawn_copies)
		_check_clears(out, budget, section, last_trigger, copies)
		_check_lasers(out, budget, events.get(section.resolved_name(), []), copies)
		_check_density(out, budget, section, copies)
		_check_name_params(out, section, copies)
		_check_section_time(out, layout, section, last_trigger, copies)
	_check_event_scenes(out, layout, difficulty)
	_check_masks(out, layout, layout)
	return out


## The ERRORs of `issues`.
static func errors(issues: Array[LintIssue]) -> Array[LintIssue]:
	var out: Array[LintIssue] = []
	for i in issues:
		if i.is_error():
			out.append(i)
	return out


## One issue per line, at most `max_lines` lines (the last says how many were left out).
static func format(issues: Array[LintIssue], max_lines := 200) -> String:
	var lines := PackedStringArray()
	for i in issues.size():
		if lines.size() >= max_lines - 1 and issues.size() > max_lines:
			lines.append("... %d more" % (issues.size() - i))
			break
		lines.append(str(issues[i]))
	return "\n".join(lines)


# --- scene readers (never instantiate) -----------------------------------------------------------------------------------------

## The hull box of `scene`, relative to the ship's centre: the first `CollisionShape2D` child of the root with a shape (the
## runtime end rule's `_body_shape()`), its `shape.get_rect()` x the node's scale x the root's scale, moved by the node's position
## (scaled by the root's); rotation ignored, as at runtime. No such shape: a zero rect at the centre. Read through `get_state()`
## (inherited base scenes walked; a derived scene's value wins). Cached per scene.
static func hull_rect(scene: PackedScene) -> Rect2:
	if scene == null:
		return Rect2()
	var key := _key(scene)
	if _hull_cache.has(key):
		return _hull_cache[key]
	var root_scale: Variant = root_property(scene, &"scale")
	var rs: Vector2 = (root_scale as Vector2).abs() if root_scale is Vector2 else Vector2.ONE
	var out := Rect2()
	for child: StringName in _root_children(scene, &"CollisionShape2D"):
		var shape: Variant = _child_prop(scene, child, &"shape")
		if not (shape is Shape2D):
			continue
		var sc: Variant = _child_prop(scene, child, &"scale")
		var pos: Variant = _child_prop(scene, child, &"position")
		var s: Vector2 = ((sc as Vector2).abs() if sc is Vector2 else Vector2.ONE) * rs
		var p: Vector2 = ((pos as Vector2) if pos is Vector2 else Vector2.ZERO) * rs
		var r := (shape as Shape2D).get_rect()
		out = Rect2(p + r.position * s, r.size * s)
		break
	_hull_cache[key] = out
	return out


## Half the hull box's size along an edge normal (a unit axis vector: (0, -1) for the top edge ...); for a rectangle hull the
## half-size, not a circle around it.
static func hull_half_extent(scene: PackedScene, normal: Vector2) -> float:
	var r := hull_rect(scene)
	return absf(normal.x) * r.size.x * 0.5 + absf(normal.y) * r.size.y * 0.5


## The global class names of `scene`'s root script and every base script (base scenes walked for the script), most derived
## first. Cached per scene.
static func root_classes(scene: PackedScene) -> Array[StringName]:
	var out: Array[StringName] = []
	if scene == null:
		return out
	var key := _key(scene)
	if _class_cache.has(key):
		out.assign(_class_cache[key])
		return out
	var s: Variant = root_property(scene, &"script")
	var script := s as Script
	while script != null:
		var n := script.get_global_name()
		if n != &"":
			out.append(n)
		script = script.get_base_script()
	_class_cache[key] = out.duplicate()
	return out


## Every scene path `scene` is built from: its own and each inherited base scene's (most derived first).
static func scene_paths(scene: PackedScene) -> PackedStringArray:
	var out := PackedStringArray()
	var ps := scene
	var guard := 0
	while ps != null and guard < 16:
		if ps.resource_path != "":
			out.append(ps.resource_path)
		var st := ps.get_state()
		ps = st.get_node_instance(0) if st != null and st.get_node_count() > 0 else null
		guard += 1
	return out


# --- rules -----------------------------------------------------------------------------------------------------------------------

## L1: >= 2 points, speed > 0, every stop on points 1 ... n-2, total <= `max_route_seconds`. Returns the route's timeline; null
## when the route cannot be timed (< 2 points, no speed) or is too long: the other route rules then skip it, so no swept rule runs
## on a ~1e7 s route.
static func _check_shape(out: Array[LintIssue], budget: LayoutBudget, where: NodePath, route: EnemyRoute) -> RouteTimeline:
	if route == null:
		return null
	var n := route.curve.point_count if route.curve != null else 0
	if n < 2:
		out.append(_err(&"route_shape", where, "a route needs at least 2 points (has %d)" % n))
		return null
	if route.speed <= 0.0:
		out.append(_err(&"route_shape", where, "route speed %.1f px/s is not > 0" % route.speed))
		return null
	for i in route.stops.size():
		var st := route.stops[i]
		if st != null and (st.point < 1 or st.point > n - 2):
			out.append(_err(&"route_shape", where, "stop %d is on point %d; stops go on points 1 ... %d" % [i, st.point, n - 2]))
	var timeline := RouteTimeline.new(LayoutCompiler.drawable_route(route))
	var total := timeline.total_time()
	if total > budget.max_route_seconds + EPS:
		# Not expanded either: a near-zero speed or a huge hold lasts up to ~1e7 s, which a swept rule would never finish.
		out.append(_err(&"route_shape", where, "route lasts %.2f s, over the %.1f s limit" % [total, budget.max_route_seconds]))
		return null
	return timeline


## L2 and L3 for one copy.
static func _check_ends(out: Array[LintIssue], budget: LayoutBudget, where: NodePath, copy: Dictionary) -> void:
	var route: EnemyRoute = copy["route"]
	var hull: Rect2 = copy["hull"]
	var name: StringName = copy["name"]
	var p0 := route.curve.get_point_position(0)
	var anchor: AssaultFrame.RouteSpawnAnchor = copy["anchor"]
	var sep := separation(p0, hull, spawn_views(anchor))
	if sep < budget.edge_margin - EPS:
		out.append(_err(&"no_pop_in", where, "%s appears %.1f px outside the view (needs >= %.1f beyond its hull)%s"
				% [name, sep, budget.edge_margin, "" if anchor == AssaultFrame.RouteSpawnAnchor.VIEW_AT_SPAWN else " at the worst camera pan"]))
	var timeline: RouteTimeline = copy["timeline"]
	var pn := route.curve.get_point_position(route.curve.point_count - 1)
	var end_sep := separation(pn, hull, Rect2(Vector2.ZERO, AssaultFrame.VIEW_SIZE))
	if end_sep < budget.edge_margin - EPS:
		out.append(_err(&"no_pop_out", where, "%s ends %.1f px outside the view (needs >= %.1f beyond its hull)"
				% [name, end_sep, budget.edge_margin]))
	if timeline.exit_speed() < budget.min_exit_speed - EPS:
		out.append(_err(&"no_pop_out", where, "%s leaves at %.1f px/s, under the %.1f px/s minimum"
				% [name, timeline.exit_speed(), budget.min_exit_speed]))


## L4, L5, L6 and L15 for one spawn's cues (L6 and L15 per copy).
static func _check_cues(out: Array[LintIssue], budget: LayoutBudget, where: NodePath, spawn: LayoutSpawn,
		entry: SpawnEntryResource, copies: Array, timeline: RouteTimeline) -> void:
	var cues := entry.route.cues
	if cues.is_empty():
		return
	var script := RouteActions.script_for_scene(entry.ship_scene)
	var actions: RouteActions = script.new() if script != null else null
	var described := actions.describe() if actions != null else {}
	var total := timeline.total_time()
	var launch_names: Dictionary = {}
	for lp in spawn.launch_paths():
		launch_names[String(lp.name)] = true
	var times: Array[float] = []
	var valid: Array[bool] = []
	for cue in cues:
		var at := timeline.cue_time(cue) if cue != null else -1.0
		times.append(at)
		valid.append(_cue_valid(out, where, cue, at, total, described, launch_names))
	for i in cues.size():
		if not valid[i]:
			continue
		var cue := cues[i]
		var info: Dictionary = described[cue.action]
		var at := times[i]
		var duration := float(info.get("duration", 0.0))
		if bool(info.get("needs_stop", false)):
			var fits := false
			for si in entry.route.stops.size():
				var span := timeline.time_at_stop(si)
				if span.x >= 0.0 and at >= span.x - EPS and at + duration <= span.y + EPS:
					fits = true
					break
			if not fits:
				out.append(_err(&"stop_fits", where, "cue %d '%s' (%.2f-%.2f s) must run inside one stop's hold"
						% [i, cue.action, at, at + duration]))
		if bool(info.get("ends_route", false)):
			for j in cues.size():
				if j != i and times[j] >= 0.0 and (times[j] > at + EPS or (absf(times[j] - at) <= EPS and j > i)):
					out.append(_err(&"stop_fits", where, "cue %d '%s' ends the route before cue %d '%s' fires"
							% [i, cue.action, j, cues[j].action]))
					break
		if actions.children_die_with_ship(cue.action):
			_check_launch_outlives(out, where, i, cue, actions.cue_tail(cue.action, cue.params, entry.launch_routes), copies)
		if bool(info.get("fires", false)):
			var frame := Rect2(Vector2.ZERO, AssaultFrame.VIEW_SIZE).grow(-budget.fire_margin)
			for copy: Dictionary in copies:
				var tl: RouteTimeline = copy["timeline"]
				var t_end := minf(at + duration, tl.total_time())
				var t := at
				while true:
					var pos := tl.position_at(t)
					if not frame.has_point(pos):
						out.append(_err(&"fire_in_frame", where, "%s fires cue %d '%s' at %.2f s from %s, outside the frame less %.0f px"
								% [copy["name"], i, cue.action, t, pos.round(), budget.fire_margin]))
						break
					if t >= t_end - EPS:
						break
					t = minf(t + budget.sweep_step, t_end)


## L15 for one cue whose launched ships go with their launcher: cue time + their tail <= each copy's route total.
static func _check_launch_outlives(out: Array[LintIssue], where: NodePath, index: int, cue: RouteCue, tail: float,
		copies: Array) -> void:
	for copy: Dictionary in copies:
		var tl: RouteTimeline = copy["timeline"]
		var over := tl.cue_time(cue) + tail - tl.total_time()
		if over > EPS:
			out.append(_err(&"launch_outlives_ship", where, "%s leaves %.2f s before the ships of cue %d '%s' are done; they would vanish with it"
					% [copy["name"], over, index, cue.action]))


static func _cue_valid(out: Array[LintIssue], where: NodePath, cue: RouteCue, at: float, total: float, described: Dictionary,
		launch_names: Dictionary) -> bool:
	if cue == null:
		return false
	if not described.has(cue.action):
		out.append(_err(&"cue_valid", where, "the ship has no action '%s'%s" % [cue.action,
				"" if not described.is_empty() else " (it has no route actions)"]))
		return false
	var known: Dictionary = (described[cue.action] as Dictionary).get("params", {})
	var ok := true
	for key in cue.params:
		if not known.has(key) and not known.has(StringName(key)) and not known.has(String(key)):
			out.append(_err(&"cue_valid", where, "action '%s' has no param '%s'" % [cue.action, key]))
			ok = false
	for key in ROUTE_PARAMS:
		var route_name: Variant = cue.params.get(key, cue.params.get(String(key), null))
		if route_name != null and not launch_names.has(String(route_name)):
			out.append(_err(&"cue_valid", where, "action '%s' %s names launch path '%s', which is not a child of the spawn"
					% [cue.action, key, route_name]))
			ok = false
	if at < 0.0 or at >= total - EPS:
		out.append(_err(&"cue_valid", where, "action '%s' resolves at %.2f s, outside the route's 0 ... %.2f s"
				% [cue.action, at, total]))
		ok = false
	return ok


## L7 and L8 (b).
static func _check_own(out: Array[LintIssue], budget: LayoutBudget, section: LayoutSection, where: NodePath,
		entry: SpawnEntryResource, classes: Array[StringName]) -> void:
	if not _any_in(classes, budget.own_allowlist):
		out.append(_err(&"strict_only", where, "%s may not spawn with motion OWN (classes %s; allowed: %s)"
				% [_scene_name(entry.ship_scene), classes, budget.own_allowlist]))
	if section.end_condition == LevelSection.EndCondition.ENEMIES_CLEARED \
			and not _any_in(classes, budget.cleared_own_allowlist):
		out.append(_err(&"clears_in_time", where, "%s spawns with motion OWN in ENEMIES_CLEARED section %s: it has no route end and holds the section to its timeout"
				% [_scene_name(entry.ship_scene), section.resolved_name()]))


## L8 (a): every route copy of an ENEMIES_CLEARED section is gone by the last wave's trigger + the timeout.
static func _check_clears(out: Array[LintIssue], budget: LayoutBudget, section: LayoutSection, last_trigger: float,
		copies: Array) -> void:
	if section.end_condition != LevelSection.EndCondition.ENEMIES_CLEARED:
		return
	var deadline := last_trigger + section.enemies_cleared_timeout
	for copy: Dictionary in copies:
		var tail := float(copy["tail"])
		if is_inf(tail):
			out.append(_err(&"clears_in_time", copy["where"], "%s has ordnance that never ends in ENEMIES_CLEARED section %s"
					% [copy["name"], section.resolved_name()]))
			continue
		var gone := float(copy["start"]) + float(copy["life"]) + tail
		if gone > deadline + EPS:
			out.append(_err(&"clears_in_time", copy["where"], "%s is gone at %.2f s (spawn %.2f + route and exit %.2f + ordnance %.2f), after the %.2f s deadline (last trigger %.2f + timeout %.2f)"
					% [copy["name"], gone, copy["start"], copy["life"], tail, deadline, last_trigger,
					section.enemies_cleared_timeout]))


## L9 (WARNING): a route copy's hull crosses a level laser's strip while it warns or is lit, at the pan box's centre.
static func _check_lasers(out: Array[LintIssue], budget: LayoutBudget, rows: Array, copies: Array) -> void:
	var strips: Array = []  # [Rect2 strip in the frame, window start, window end, label]
	for row: Dictionary in rows:
		var t0 := float(row["time"])
		match int(row["kind"]):
			LayoutEvent.LayoutEventKind.LASER_COLUMNS:
				var end := t0 + LaserRay.lethal_window(float(row["warn"]), float(row["active"])).y
				if float(row["active"]) <= 0.0:
					end = INF
				for x in row["columns"]:
					strips.append([Rect2(float(x) - BEAM_HALF_WIDTH, -1e9, BEAM_HALF_WIDTH * 2.0, 2e9), t0, end,
							"laser column x %d at %.1f s" % [int(x), t0]])
			LayoutEvent.LayoutEventKind.LASER_WALL:
				var origin: Vector2 = row["position"]
				for ray: Dictionary in wall_rays(row["scene"]):
					var p: Vector2 = origin + ray["position"]
					var w := LaserRay.lethal_window(float(ray["warn"]), float(ray["active"]))
					var end := t0 + w.y
					if bool(ray["loop"]) or float(ray["active"]) <= 0.0:
						end = INF
					strips.append([Rect2(p.x - BEAM_HALF_WIDTH, p.y, BEAM_HALF_WIDTH * 2.0, RAY_TILE * float(ray["segments"])),
							t0, end, "laser wall ray %s at %.1f s" % [ray["name"], t0]])
	if strips.is_empty():
		return
	for copy: Dictionary in copies:
		var tl: RouteTimeline = copy["timeline"]
		var start := float(copy["start"])
		var total := tl.total_time()
		var hull: Rect2 = copy["hull"]
		# The pre-reject (Phase 15 t20a, gate-time rule 4: bit-identical): every position the sweep below can sample lies in
		# `reach`, so a strip that meets neither the hull box swept over it nor `reach` itself (the zero-size hull's `has_point`
		# branch) cannot be hit and is skipped. Skipping only those keeps every warning, its order and its first time.
		var reach := route_reach(copy["route"] as EnemyRoute)
		var hit_box := Rect2(reach.position + hull.position, reach.size + hull.size)
		for s: Array in strips:
			var strip: Rect2 = s[0]
			if not strip.intersects(hit_box, true) and not strip.intersects(reach, true):
				continue
			var a := maxf(0.0, float(s[1]) - start)
			var b := minf(total, float(s[2]) - start)
			if a > b:
				continue
			var t := a
			while true:
				var c := tl.position_at(t)
				var box := Rect2(c + hull.position, hull.size)
				if strip.intersects(box, true) or (hull.size == Vector2.ZERO and strip.has_point(c)):
					out.append(LintIssue.new(LintIssue.Severity.WARNING, &"laser_crossing", copy["where"],
							"%s crosses the %s at %.2f s section time (harmless: level lasers hit only the player)"
							% [copy["name"], s[3], start + t]))
					break
				if t >= b - EPS:
					break
				t = minf(t + budget.sweep_step, b)


## L10: peak concurrent route copies per class group, for every section the budget lists.
static func _check_density(out: Array[LintIssue], budget: LayoutBudget, section: LayoutSection, copies: Array) -> void:
	var sname := section.resolved_name()
	var by_group: Dictionary = {}
	for copy: Dictionary in copies:
		var g := budget.group_of(copy["classes"])
		if g == &"":
			continue
		if not by_group.has(g):
			by_group[g] = []
		var start := float(copy["start"])
		(by_group[g] as Array).append(Vector2(start, start + float(copy["life"])))
	for g: StringName in by_group:
		var ceiling := budget.ceiling(sname, g)
		if is_inf(ceiling):
			continue
		var peak := peak_concurrency(by_group[g])
		if float(peak.x) > ceiling + EPS:
			out.append(_err(&"density", NodePath(String(section.name)), "%d %s alive at once in section %s at %.2f s, over the ceiling %.1f"
					% [int(peak.x), g, sname, peak.y, ceiling]))


## (peak count, first time reached) of half-open lifetimes [x, y).
static func peak_concurrency(lives: Array) -> Vector2:
	var points: Array = []
	for life: Vector2 in lives:
		if life.y <= life.x:
			continue
		points.append([life.x, 1])
		points.append([life.y, -1])
	points.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var live := 0
	var best := Vector2(0.0, 0.0)
	for p: Array in points:
		live += int(p[1])
		if live > best.x:
			best = Vector2(live, p[0])
	return best


## L11 (b): a `partner` / `target` cue param names a copy of the same section alive at the cue's section time, by its full
## compiled name (`opening/W1/Lead`, `opening/W1/Lead_m` ...: the `WaveManager.live_spawn()` key).
static func _check_name_params(out: Array[LintIssue], section: LayoutSection, copies: Array) -> void:
	for copy: Dictionary in copies:
		if not bool(copy["main"]):
			continue
		var route: EnemyRoute = copy["route"]
		var tl: RouteTimeline = copy["timeline"]
		for cue in route.cues:
			if cue == null:
				continue
			for key in NAME_PARAMS:
				var v: Variant = cue.params.get(key, cue.params.get(String(key), null))
				if v == null:
					continue
				var at := float(copy["start"]) + tl.cue_time(cue)
				var wanted := String(v)
				var found := false
				var alive := false
				for other: Dictionary in copies:
					var n := String(other["name"])
					if n == wanted:
						found = true
						if at >= float(other["start"]) - EPS and at <= float(other["start"]) + float(other["total"]) + EPS:
							alive = true
				if not found:
					out.append(_err(&"names", copy["where"], "cue '%s' %s names '%s', which no spawn of section %s is called"
							% [cue.action, key, wanted, section.resolved_name()]))
				elif not alive:
					out.append(_err(&"names", copy["where"], "cue '%s' %s names '%s', which is not alive at %.2f s"
							% [cue.action, key, wanted, at]))


## L12 (WARNING): a DURATION section's waves and ships fit its duration.
static func _check_section_time(out: Array[LintIssue], layout: AssaultLayout, section: LayoutSection, last_trigger: float,
		copies: Array) -> void:
	if section.end_condition != LevelSection.EndCondition.DURATION:
		return
	var where := layout.get_path_to(section)
	if last_trigger > section.duration + EPS:
		out.append(LintIssue.new(LintIssue.Severity.WARNING, &"section_time", where,
				"the last wave triggers at %.2f s, after the section's %.2f s" % [last_trigger, section.duration]))
	for copy: Dictionary in copies:
		var end := float(copy["start"]) + float(copy["total"])
		if end > section.duration + EPS:
			out.append(LintIssue.new(LintIssue.Severity.WARNING, &"section_time", copy["where"],
					"%s is still on its route at %.2f s, after the section's %.2f s" % [copy["name"], end, section.duration]))


## L13 for one spawn: no EMP zone, sector jammer, EMP mine, EMP-laying minefield or EMP `lay` cue.
static func _check_emp(out: Array[LintIssue], where: NodePath, entry: SpawnEntryResource, classes: Array[StringName]) -> void:
	var why := emp_threat(entry.ship_scene, entry.initial_props)
	if why != "":
		out.append(_err(&"no_emp_in_assault", where, why))
	for cue in entry.route.cues:
		if cue != null and cue.action == &"lay" and _is_emp_variant(cue.params.get("variant", cue.params.get(&"variant", null))):
			out.append(_err(&"no_emp_in_assault", where, "a 'lay' cue lays EMP mines"))


static func _check_event_scenes(out: Array[LintIssue], layout: AssaultLayout, difficulty: int) -> void:
	for section in layout.sections():
		for ev in _events_under(section):
			if ev.kind != LayoutEvent.LayoutEventKind.LASER_WALL or not LayoutCompiler.in_mask(ev.difficulty_mask, difficulty):
				continue
			var why := emp_threat(ev.wall_scene(), {})
			if why != "":
				out.append(_err(&"no_emp_in_assault", layout.get_path_to(ev), why))


## L14 for every node under `node` that carries a `difficulty_mask` (cue markers under a `RouteLaunchPath` included): it names at
## least one of the four difficulties and no bit above them.
static func _check_masks(out: Array[LintIssue], layout: AssaultLayout, node: Node) -> void:
	for c in node.get_children():
		if c is LayoutSpawn or c is RouteCueMarker or c is LayoutEvent:
			var mask: int = c.get(&"difficulty_mask")
			if mask & EnemyDifficulty.MASK_ALL == 0 or mask & ~EnemyDifficulty.MASK_ALL != 0:
				out.append(_err(&"difficulty_mask", layout.get_path_to(c),
						"difficulty_mask %d must name at least one difficulty and no bit above Very Hard (1 ... %d)"
						% [mask, EnemyDifficulty.MASK_ALL]))
		_check_masks(out, layout, c)


## Why `scene` (with `props` set on it) is an EMP threat, or "".
static func emp_threat(scene: PackedScene, props: Dictionary) -> String:
	if scene == null:
		return ""
	var classes := root_classes(scene)
	var paths := scene_paths(scene)
	for p in paths:
		if p.begins_with(EMP_ZONE_DIR):
			return "%s is an EMP zone" % _scene_name(scene)
		if p.begins_with(SECTOR_JAMMER_DIR):
			return "%s is a sector jammer" % _scene_name(scene)
	if classes.has(&"EmpZone"):
		return "%s is an EMP zone" % _scene_name(scene)
	if classes.has(&"EnemyMine"):
		var v: Variant = props.get("variant", props.get(&"variant", root_property(scene, &"variant")))
		if _is_emp_variant(v):
			return "%s is an EMP mine" % _scene_name(scene)
	if classes.has(&"Minefield"):
		var w: Variant = props.get("w_emp", props.get(&"w_emp", root_property(scene, &"w_emp")))
		if w != null and float(w) > 0.0:
			return "%s lays EMP mines (w_emp %.2f)" % [_scene_name(scene), float(w)]
		for child: Dictionary in _instanced_children(scene):
			var cv: Variant = child["props"].get(&"variant", null)
			if cv == null and child["scene"] != null:
				cv = root_property(child["scene"], &"variant")
			if _is_emp_variant(cv):
				return "%s places an EMP mine (%s)" % [_scene_name(scene), child["name"]]
	return ""


## The `LaserRay`s a laser wall scene places, read through `get_state()`: { name, position, warn, active, segments, loop }. A
## value the wall does not set comes from the ray's scene, then from `laser_ray.gd`'s defaults.
static func wall_rays(scene: PackedScene) -> Array:
	var out: Array = []
	if scene == null:
		return out
	var defaults: Dictionary = {}
	var ray_script := load(LASER_RAY_SCRIPT) as Script
	for prop in [&"warn_duration", &"active_duration", &"segment_count", &"loop"]:
		defaults[prop] = ray_script.get_property_default_value(prop) if ray_script != null else null
	var candidates: Array = _instanced_children(scene)
	if root_classes(scene).has(&"LaserRay"):
		candidates = [{"name": &".", "props": {}, "scene": scene}]
	for child: Dictionary in candidates:
		var cs: PackedScene = child["scene"]
		if cs == null or not root_classes(cs).has(&"LaserRay"):
			continue
		var props: Dictionary = child["props"]
		var lookup := func(prop: StringName, fallback: Variant) -> Variant:
			if props.has(prop):
				return props[prop]
			var v: Variant = root_property(cs, prop)
			if v != null:
				return v
			return defaults.get(prop, fallback) if defaults.get(prop) != null else fallback
		out.append({
			"name": child["name"],
			"position": props.get(&"position", Vector2.ZERO),
			"warn": float(lookup.call(&"warn_duration", 0.0)),
			"active": float(lookup.call(&"active_duration", 4.0)),
			"segments": int(lookup.call(&"segment_count", 12)),
			"loop": bool(lookup.call(&"loop", false)),
		})
	return out


# --- copies --------------------------------------------------------------------------------------------------------------------

## Every copy `WaveManager` spawns of one ROUTE entry: { name, where, route, timeline, start, total, overrun, tail, hull, classes,
## anchor, main, slot_twin }. `slot_twin` marks a formation slot after the first (they share the compiled name at runtime).
## `entry_timeline` (optional) is the timeline of `entry.route`, reused by every copy that flies that very route.
static func _copies(wave: LayoutWave, where: NodePath, entry: SpawnEntryResource, classes: Array[StringName],
		entry_timeline: RouteTimeline = null) -> Array:
	var base := wave.trigger_time + entry.spawn_delay
	var hull := hull_rect(entry.ship_scene)
	var actions_script := RouteActions.script_for_scene(entry.ship_scene)
	var actions: RouteActions = actions_script.new() if actions_script != null else null
	var described := actions.describe() if actions != null else {}
	var tail := 0.0
	var enders: Array = []  # [cue, action duration]
	for cue in entry.route.cues:
		if cue != null and described.has(cue.action):
			var info: Dictionary = described[cue.action]
			# `cue_tail()` (Phase 15 t16): the static `ordnance_tail` unless a launcher's ships fly the spawn's launch routes.
			tail = maxf(tail, actions.cue_tail(cue.action, cue.params, entry.launch_routes))
			if bool(info.get("ends_route", false)):
				enders.append([cue, float(info.get("duration", 0.0))])
	var out: Array = []
	for c: Dictionary in LayoutCompiler.copies(entry, base):
		var route: EnemyRoute = c["route"]
		var timeline := entry_timeline if entry_timeline != null and route == entry.route else null
		out.append(_copy(String(c["name"]), where, route, float(c["start"]), hull, classes, entry.anchor, tail, enders,
				bool(c["main"]), bool(c["slot_twin"]), timeline))
	return out


## `life` (s after spawn) is when the ship is gone at the latest: the route's end + its exit overrun, or, when an `ends_route`
## cue may finish the route early (the action can also be refused, so both count), that cue's time (or its time + the action's
## duration) + the overrun from there.
static func _copy(name: String, where: NodePath, route: EnemyRoute, start: float, hull: Rect2, classes: Array[StringName],
		anchor: AssaultFrame.RouteSpawnAnchor, tail: float, enders: Array, main: bool, slot_twin: bool,
		timeline: RouteTimeline = null) -> Dictionary:
	if timeline == null:
		timeline = RouteTimeline.new(LayoutCompiler.drawable_route(route))
	var total := timeline.total_time()
	var overrun := exit_overrun(timeline, hull, anchor)
	var life := total + overrun
	for pair: Array in enders:
		var at := timeline.cue_time(pair[0] as RouteCue)
		if at < 0.0 or at >= total:
			continue
		# The action may finish the route when it starts or only when it ends.
		for end_at in [at, minf(at + float(pair[1]), total)]:
			life = maxf(life, end_at + exit_overrun(timeline, hull, anchor, end_at))
	return {
		"name": StringName(name), "where": where, "route": route, "timeline": timeline, "start": start,
		"total": total, "overrun": overrun, "life": life,
		"tail": tail, "hull": hull, "classes": classes, "anchor": anchor, "main": main, "slot_twin": slot_twin,
	}


# --- geometry --------------------------------------------------------------------------------------------------------------------

## The route's frame origin, in at-rest world pixels, for a ship spawned at camera pan `pan`.
static func frame_origin(pan: Vector2, anchor: AssaultFrame.RouteSpawnAnchor) -> Vector2:
	match anchor:
		AssaultFrame.RouteSpawnAnchor.WORLD_X_VIEW_Y:
			return Vector2(0.0, pan.y)
		AssaultFrame.RouteSpawnAnchor.WORLD:
			return Vector2.ZERO
	return pan


## The view at camera pan `pan`, in the route's own frame.
static func frame_view(pan: Vector2, anchor: AssaultFrame.RouteSpawnAnchor) -> Rect2:
	return Rect2(pan - frame_origin(pan, anchor), AssaultFrame.VIEW_SIZE)


## L2's exact test region: every view the ship may appear into, in the route's own frame, over the whole pan box (the union of
## `frame_view()` for every pan): VIEW_AT_SPAWN (0, 0, 1280, 720) (the view and the route move together); WORLD_X_VIEW_Y
## (-100, 0, 1480, 720); WORLD (-100, -380, 1480, 1480). Outside it by the margin = outside the view at every pan.
static func spawn_views(anchor: AssaultFrame.RouteSpawnAnchor) -> Rect2:
	var lo := frame_view(-LayoutSection.PAN, anchor)
	var hi := frame_view(LayoutSection.PAN, anchor)
	return lo.merge(hi)


## Every view of the pan box together, in at-rest world pixels: x -100 ... 1380, y -380 ... 1100.
static func world_rect() -> Rect2:
	return Rect2(-LayoutSection.PAN, AssaultFrame.VIEW_SIZE + LayoutSection.PAN * 2.0)


## A box holding every position `RouteTimeline.sample()` can return for `route`: the box of its points and absolute handles
## (`point + in`, `point + out`), grown by g = max(1, s / 8 + 0.5) px. Why it holds: a sample is point 0 or
## `Curve2D.sample_baked(offset, true)`, a uniform Catmull-Rom over the baked points, which leaves the box of two neighbouring
## baked points by at most their spacing / 8 per axis; the baked points lie on the Bezier, inside its control hull (this box);
## `Curve2D` bisects a segment while a chord exceeds `bake_interval`, but at most 10 levels deep, so the spacing is at most
## s = max(`bake_interval`, 3 x the longest control-polygon leg / 1024) (|B'| <= 3 x that leg). The 0.5 px covers float32 error
## (measured: never used). The task plan docs/plans/cmxw5vw4t003zpk2xbly13hr3/3-plan.md -> *Gate time* has the derivation.
static func route_reach(route: EnemyRoute) -> Rect2:
	var c := route.curve if route != null else null
	if c == null or c.point_count == 0:
		return Rect2()
	var box := Rect2(c.get_point_position(0), Vector2.ZERO)
	var longest := 0.0
	for i in c.point_count:
		var p := c.get_point_position(i)
		box = box.expand(p).expand(p + c.get_point_in(i)).expand(p + c.get_point_out(i))
		if i + 1 < c.point_count:
			var q := c.get_point_position(i + 1)
			longest = maxf(longest, maxf(c.get_point_out(i).length(), c.get_point_in(i + 1).length()))
			longest = maxf(longest, ((q + c.get_point_in(i + 1)) - (p + c.get_point_out(i))).length())
	var s := maxf(c.bake_interval, 3.0 * longest / 1024.0)
	return box.grow(maxf(1.0, s / 8.0 + 0.5))


## How far (px) the hull box at `centre` lies outside `view`: the largest gap along an edge normal (<= 0 when it overlaps).
static func separation(centre: Vector2, hull: Rect2, view: Rect2) -> float:
	var b := Rect2(centre + hull.position, hull.size)
	return maxf(maxf(view.position.x - b.end.x, b.position.x - view.end.x), maxf(view.position.y - b.end.y, b.position.y - view.end.y))


## The worst time (s) a route ship keeps flying after its route ends at route time `at` (default: its natural end), by the
## `RouteFollower` end rule, over every spawn pan of the box: from that point along its heading at max(the leg's speed there, or
## `exit_speed()` at the end or in a hold, `FOLLOWER_MIN_EXIT_SPEED`), the time until the centre leaves the projectile rect (the
## box of every view grown by `PROJECTILE_MARGIN`): the bound when the view follows the ship. A spawn pan that puts the hull off
## every view (freed at once) or the centre outside the projectile rect gives 0, so the pans are first narrowed, per axis, to
## those that do neither (a box); the worst is at a corner of that box, which may lie inside the pan box (review A2: the five
## fixed pans under-reported an end just above the views by up to ~6 s). 0 when no pan keeps the ship.
static func exit_overrun(timeline: RouteTimeline, hull: Rect2, anchor: AssaultFrame.RouteSpawnAnchor, at := -1.0) -> float:
	var total := timeline.total_time()
	var t := total if at < 0.0 else minf(at, total)
	var s := timeline.sample(t)
	var end := s.position
	var dir := Vector2.from_angle(s.heading)
	var leg_speed := s.speed if not s.done and s.speed > 0.0 else timeline.exit_speed()
	var speed := maxf(leg_speed, FOLLOWER_MIN_EXIT_SPEED)
	var views := world_rect()
	var proj := views.grow(PROJECTILE_MARGIN)
	# The centres from which the ship is not freed at once: its hull meets some view and its centre is inside the projectile rect.
	var keep := Rect2(views.position - hull.end, views.size + hull.size).intersection(proj)
	var lo := Vector2.ZERO
	var hi := Vector2.ZERO
	for axis in 2:
		# The spawn pans (on this axis) that put the end there; a frame origin that ignores the pan on an axis is fixed.
		var moves := anchor == AssaultFrame.RouteSpawnAnchor.VIEW_AT_SPAWN \
				or (axis == 1 and anchor == AssaultFrame.RouteSpawnAnchor.WORLD_X_VIEW_Y)
		var a := keep.position[axis] - end[axis]
		var b := keep.end[axis] - end[axis]
		if moves:
			lo[axis] = maxf(a, -LayoutSection.PAN[axis])
			hi[axis] = minf(b, LayoutSection.PAN[axis])
		elif a <= 0.0 and 0.0 <= b:
			lo[axis] = 0.0
			hi[axis] = 0.0
		else:
			return 0.0
		if lo[axis] > hi[axis]:
			return 0.0
	# Inside that box the exit time is a min of a linear term in p.x and one in p.y: a corner of the box attains its maximum.
	var worst := 0.0
	for corner in [lo, hi, Vector2(lo.x, hi.y), Vector2(hi.x, lo.y)]:
		var world_at: Vector2 = (Vector2(corner.x, corner.y) if anchor == AssaultFrame.RouteSpawnAnchor.VIEW_AT_SPAWN
				else Vector2(0.0, corner.y) if anchor == AssaultFrame.RouteSpawnAnchor.WORLD_X_VIEW_Y else Vector2.ZERO) + end
		worst = maxf(worst, ray_exit_distance(world_at, dir, proj) / speed)
	return worst


## Distance along unit `dir` from `from` until it leaves `rect` (0 when outside already).
static func ray_exit_distance(from: Vector2, dir: Vector2, rect: Rect2) -> float:
	if not rect.has_point(from):
		return 0.0
	var d := INF
	if dir.x > 1e-9:
		d = minf(d, (rect.end.x - from.x) / dir.x)
	elif dir.x < -1e-9:
		d = minf(d, (from.x - rect.position.x) / -dir.x)
	if dir.y > 1e-9:
		d = minf(d, (rect.end.y - from.y) / dir.y)
	elif dir.y < -1e-9:
		d = minf(d, (from.y - rect.position.y) / -dir.y)
	return 0.0 if is_inf(d) else maxf(d, 0.0)


# --- internals -----------------------------------------------------------------------------------------------------------------

static func _err(rule: StringName, where: NodePath, message: String) -> LintIssue:
	return LintIssue.new(LintIssue.Severity.ERROR, rule, where, message)


static func _any_in(classes: Array[StringName], allow: Array[StringName]) -> bool:
	for c in classes:
		if allow.has(c):
			return true
	return false


static func _is_emp_variant(v: Variant) -> bool:
	if v == null:
		return false
	if v is int or v is float:
		return int(v) == EMP_VARIANT
	return String(v).to_upper() == "EMP"


static func _scene_name(scene: PackedScene) -> String:
	return scene.resource_path.get_file() if scene != null and scene.resource_path != "" else "<scene>"


static func _key(scene: PackedScene) -> String:
	return scene.resource_path if scene.resource_path != "" else "id:%d" % scene.get_instance_id()


## The states of `scene` and each inherited base scene, most derived first.
static func _states(scene: PackedScene) -> Array[SceneState]:
	var out: Array[SceneState] = []
	var ps := scene
	var guard := 0
	while ps != null and guard < 16:
		var st := ps.get_state()
		if st == null or st.get_node_count() == 0:
			break
		out.append(st)
		ps = st.get_node_instance(0)
		guard += 1
	return out


## A property of the root node: the most derived scene that sets it wins; null when none does.
static func root_property(scene: PackedScene, prop: StringName) -> Variant:
	for st in _states(scene):
		for i in st.get_node_property_count(0):
			if st.get_node_property_name(0, i) == prop:
				return st.get_node_property_value(0, i)
	return null


## The names of the root's direct children of `type`, base scene order first.
static func _root_children(scene: PackedScene, type: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var states := _states(scene)
	for si in range(states.size() - 1, -1, -1):
		var st := states[si]
		for i in range(1, st.get_node_count()):
			if st.get_node_path(i, true) != NodePath(".") or st.get_node_type(i) != type:
				continue
			var n := st.get_node_name(i)
			if not out.has(n):
				out.append(n)
	return out


## A property of the root's direct child `child`: the most derived scene that sets it wins.
static func _child_prop(scene: PackedScene, child: StringName, prop: StringName) -> Variant:
	for st in _states(scene):
		for i in range(1, st.get_node_count()):
			if st.get_node_name(i) != child or st.get_node_path(i, true) != NodePath("."):
				continue
			for p in st.get_node_property_count(i):
				if st.get_node_property_name(i, p) == prop:
					return st.get_node_property_value(i, p)
	return null


## The root's direct children that instance a scene: { name, props: { prop: value } set on the instance, scene }.
static func _instanced_children(scene: PackedScene) -> Array:
	var out: Array = []
	var st := scene.get_state()
	if st == null:
		return out
	for i in range(1, st.get_node_count()):
		if st.get_node_path(i, true) != NodePath("."):
			continue
		var inst := st.get_node_instance(i)
		if inst == null:
			continue
		var props: Dictionary = {}
		for p in st.get_node_property_count(i):
			props[st.get_node_property_name(i, p)] = st.get_node_property_value(i, p)
		out.append({"name": st.get_node_name(i), "props": props, "scene": inst})
	return out


static func _events_under(node: Node) -> Array[LayoutEvent]:
	var out: Array[LayoutEvent] = []
	for c in node.get_children():
		if c is LayoutEvent:
			out.append(c)
		out.append_array(_events_under(c))
	return out
