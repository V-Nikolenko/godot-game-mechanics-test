## INTENT tests for Phase 15 t21 (docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.22): the three §20 Assault patterns as authored in
## `level_1_layout.tscn`. Layout data plus one hand-ticked slice each, in an Assault harness (an `ArenaCamera`, a player stub), the real enemy
## scenes flown by a `RouteFollower` whose physics is off, on the route the real layout compiles to.
##
## - **Sniper + fighters (deep_space 11.0 s / 13.5 s / 14.0 s):** each sniper of the pair fires >= 2 rail rounds, every one released with the
##   hull in the view, and is out of the view between its two stops; the fighters' fire cues lie in the lower corridor (view y >= 480).
## - **Carrier (planet_approach 65.0 s):** the hull intersects the view for its whole hold, its bottom edge is >= 48 px above a player parked
##   at view y 330, a parked player under it takes no contact hit (guns, ring and hangars off in that row: the cues are removed from the
##   copied route), it launches from both hangars and rings during the hold, and it has left before the 98.0 s column set lights.
## - **Ram (7.5 s / 15.5 s):** the charge leads a player moving sideways at 300 px/s and one moving diagonally at (212, 212) px/s.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const LAYOUT := "res://assault/scenes/levels/edelia/1/level_1_layout.tscn"
const SNIPER := "res://assault/scenes/enemies/sniper/sniper.tscn"
const CARRIER := "res://assault/scenes/enemies/carrier/carrier.tscn"
const RAM := "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn"
const DT := 1.0 / 64.0
const VIEW := Rect2(0.0, 0.0, 1280.0, 720.0)
const SNIPERS: Array[StringName] = [&"deep_space/W13_11_0s/Sniper", &"deep_space/W13_11_0s/Sniper2"]
const FIGHTERS: Array[StringName] = [&"deep_space/W15_13_5s/Fighter", &"deep_space/W16_14_0s/Fighter"]
const CARRIER_SPAWN := &"planet_approach/W20_65_0s/Carrier"
const RAMS: Array[StringName] = [&"deep_space/W10_7_5s/RamCorvette", &"deep_space/W17_15_5s/RamCorvette"]
## The player's highest resting line (view y) the carrier's gap is measured from, and the gap (§2.18, §2.22).
const PLAYER_LINE := 330.0
const GAP := 48.0
const STUB_RADIUS := 13.5
const COLUMN_SET_AT := 98.0

var _layout: AssaultLayout = null
## spawn name -> { "entry": SpawnEntryResource, "trigger": the wave's trigger time }
var _entries: Dictionary = {}


func before_all() -> void:
	var scene := load(LAYOUT) as PackedScene
	_layout = scene.instantiate() as AssaultLayout
	for section: LevelSection in LayoutCompiler.compile(_layout, []):
		for wave in section.waves:
			for entry: SpawnEntryResource in wave.entries:
				_entries[entry.spawn_name] = {"entry": entry, "trigger": wave.trigger_time}


func after_all() -> void:
	_entries = {}
	if _layout != null:
		_layout.free()
		_layout = null


# --- fixtures ------------------------------------------------------------------------------------------------------------

func _entry(spawn: StringName) -> SpawnEntryResource:
	assert_true(_entries.has(spawn), "the layout has the spawn %s" % spawn)
	return _entries[spawn]["entry"] if _entries.has(spawn) else null


func _world(player_at := Vector2(640.0, 600.0)) -> RefCounted:
	var h: RefCounted = HARNESS.assault()
	add_child_autofree(h.root)
	h.player.global_position = player_at
	(h.root.get_node("ArenaCamera") as ArenaCamera).set_physics_process(false)
	return h


## Frees a world now: a second player in the `player` group would be the one an action finds first.
func _drop(h: RefCounted) -> void:
	remove_child(h.root)
	h.root.free()


func _ship(h: RefCounted, scene_path: String, route: EnemyRoute) -> BaseEnemy:
	var e := (load(scene_path) as PackedScene).instantiate() as BaseEnemy
	var f := RouteFollower.new()
	f.route = route
	e.add_child(f)
	h.root.add_child(e)
	f.set_physics_process(false)
	return e


func _follower(e: Node) -> RouteFollower:
	for c in e.get_children():
		if c is RouteFollower:
			return c
	return null


func _actions_of(entry: SpawnEntryResource) -> Array[StringName]:
	var out: Array[StringName] = []
	for c in entry.route.cues:
		out.append(c.action)
	return out


## The shortest distance from [param p] to [param r] (0 inside).
func _rect_gap(r: Rect2, p: Vector2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dy := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return Vector2(dx, dy).length()


## The world rect of a rectangle `CollisionShape2D`.
func _shape_rect(cs: CollisionShape2D) -> Rect2:
	var size := (cs.shape as RectangleShape2D).size
	var t := cs.global_transform
	var pts: Array[Vector2] = [t * (-size * 0.5), t * Vector2(size.x * 0.5, -size.y * 0.5), t * (size * 0.5), t * Vector2(-size.x * 0.5, size.y * 0.5)]
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	return r


func _angle_between(a: Vector2, b: Vector2) -> float:
	return rad_to_deg(absf(a.angle_to(b)))


# --- sniper pair ----------------------------------------------------------------------------------------------------------

func test_the_snipers_leave_past_a_corner_and_come_back_from_the_other() -> void:
	for spawn in SNIPERS:
		var e := _entry(spawn)
		assert_eq(_entries[spawn]["trigger"], 11.0, "%s comes at 11.0 s" % spawn)
		assert_eq(e.route.stops.size(), 2, "%s stops twice" % spawn)
		assert_eq(_actions_of(e).count(&"rail_shot"), 2, "%s has a rail shot at each stop" % spawn)
		var first_stop := e.route.curve.get_point_position(e.route.stops[0].point)
		var second_stop := e.route.curve.get_point_position(e.route.stops[1].point)
		assert_true(VIEW.has_point(first_stop) and VIEW.has_point(second_stop), "both stops are in the view")
		assert_ne(first_stop.x < 640.0, second_stop.x < 640.0, "the second stop is on the other side")


func test_each_sniper_fires_at_least_two_rail_rounds_all_in_view_and_is_out_of_view_between_its_stops() -> void:
	for spawn in SNIPERS:
		var entry := _entry(spawn)
		var h := _world()
		var e := _ship(h, SNIPER, entry.route)
		var f := _follower(e)
		var actions = f.actions()
		var timeline := RouteTimeline.new(entry.route)
		var stop0 := timeline.time_at_stop(0)
		var stop1 := timeline.time_at_stop(1)
		var fired := 0
		var in_view_when_fired := 0
		var away := 0
		var away_ticks := 0
		var stops_out_of_view := 0
		for _i in int((timeline.total_time() + 1.0) / DT):
			if e.is_queued_for_deletion():
				break
			f._physics_process(DT)
			if e.is_queued_for_deletion():
				break
			var t := f.route_time()
			if actions.rounds_fired > fired:
				fired = actions.rounds_fired
				if VIEW.has_point(e.global_position):
					in_view_when_fired += 1
			if t > stop0.y + 0.05 and t < stop1.x - 0.05:
				away_ticks += 1
				if not VIEW.has_point(e.global_position):
					away += 1
			if (t >= stop0.x and t <= stop0.y) or (t >= stop1.x and t <= stop1.y):
				if not VIEW.has_point(e.global_position):
					stops_out_of_view += 1
		assert_gte(fired, 2, "%s fired at least two rail rounds" % spawn)
		assert_eq(in_view_when_fired, fired, "%s released every round with the hull in the view" % spawn)
		assert_eq(stops_out_of_view, 0, "%s is in the view for the whole of both stops" % spawn)
		assert_gt(away_ticks, 100, "%s has a long stretch between its stops" % spawn)
		assert_gt(away, away_ticks / 2, "%s is out of the view for most of it" % spawn)
		_drop(h)


# --- fighters in the lower corridor ----------------------------------------------------------------------------------------

func test_the_fighters_fire_only_from_the_lower_corridor() -> void:
	for spawn in FIGHTERS:
		var entry := _entry(spawn)
		var timeline := RouteTimeline.new(entry.route)
		var fire_cues := 0
		var slot_ys: Array[float] = [0.0]
		for slot: Array in LayoutCompiler.formation_offsets(entry.formation):
			slot_ys.append((slot[0] as Vector2).y * ArenaCamera.WORLD_SCALE)
		for cue in entry.route.cues:
			if cue.action != &"aimed_burst" and cue.action != &"forward_burst":
				continue
			fire_cues += 1
			var at := timeline.position_at(timeline.cue_time(cue))
			assert_true(VIEW.has_point(at), "%s fires in the view" % spawn)
			for dy in slot_ys:
				assert_gte(at.y + dy, 480.0, "%s fires at view y %.0f (slot offset %.0f)" % [spawn, at.y, dy])
		assert_gte(fire_cues, 1, "%s has a fire cue" % spawn)


func test_the_fighters_hold_the_corridor_while_the_sniper_leaves_and_comes_back() -> void:
	var from_left := _entry(FIGHTERS[0]).route.curve.get_point_position(0)
	var from_right := _entry(FIGHTERS[1]).route.curve.get_point_position(0)
	assert_lt(from_left.x, 0.0, "the 13.5 s fighter enters on the left")
	assert_gt(from_right.x, 1280.0, "the 14.0 s five enters on the right")
	var sniper := RouteTimeline.new(_entry(SNIPERS[0]).route)
	var gone_from := 11.0 + sniper.time_at_stop(0).y
	var back_at := 11.0 + sniper.time_at_stop(1).x
	for k in FIGHTERS.size():
		var entry := _entry(FIGHTERS[k])
		var timeline := RouteTimeline.new(entry.route)
		var stop := timeline.time_at_stop(0)
		var trigger := float(_entries[FIGHTERS[k]]["trigger"]) + entry.spawn_delay
		assert_gt(trigger + stop.y, gone_from, "%s holds the corridor after the sniper has left" % FIGHTERS[k])
		assert_lt(trigger + stop.x, back_at, "%s is there before the sniper is back" % FIGHTERS[k])


# --- the carrier you fly under ---------------------------------------------------------------------------------------------

func test_the_carrier_hold_has_two_launches_and_a_ring_and_leaves_before_the_column_set() -> void:
	var entry := _entry(CARRIER_SPAWN)
	assert_eq(entry.anchor, AssaultFrame.RouteSpawnAnchor.WORLD_X_VIEW_Y, "world-anchored in x")
	assert_eq(entry.route.stops.size(), 1)
	var hold := entry.route.stops[0].hold
	var launches: Array[String] = []
	var rings := 0
	for cue in entry.route.cues:
		assert_eq(cue.stop, 0, "every cue hangs on the hold")
		assert_lt(cue.offset, hold, "and starts inside it")
		if cue.action == &"launch":
			launches.append(String(cue.params.get("hangar", "")))
			assert_true(entry.launch_routes.has(StringName(cue.params.get("route", ""))), "the launch names a drawn route")
		elif cue.action == &"pulse_ring":
			rings += 1
	launches.sort()
	assert_eq(launches, ["port", "starboard"], "one launch from each hangar")
	assert_eq(rings, 1, "a pulse ring")
	var gone_at := float(_entries[CARRIER_SPAWN]["trigger"]) + entry.spawn_delay + RouteTimeline.new(entry.route).total_time()
	assert_lt(gone_at, COLUMN_SET_AT, "the carrier has left before the 98.0 s column set (%.1f s)" % gone_at)


## The carrier's route with every cue removed: guns, ring and hangars stay off.
func _quiet_carrier_route(entry: SpawnEntryResource) -> EnemyRoute:
	var r := entry.route.duplicate() as EnemyRoute
	r.cues = [] as Array[RouteCue]
	return r


func test_the_carrier_hull_is_in_the_view_for_the_whole_hold_and_clear_of_a_player_below_it() -> void:
	var route := _quiet_carrier_route(_entry(CARRIER_SPAWN))
	var hold := RouteTimeline.new(route).time_at_stop(0)
	var x := route.curve.get_point_position(route.stops[0].point).x
	var stub := Vector2(x, PLAYER_LINE)
	var h := _world(stub)
	var c := _ship(h, CARRIER, route) as Carrier
	var f := _follower(c)
	var hull := c.get_node("CollisionShape2D") as CollisionShape2D
	var contact := c.get_node("ContactHitBox/CollisionShape2D") as CollisionShape2D
	var in_hold := 0
	var worst_bottom := -INF
	var closest := INF
	var always_visible := true
	for _i in int((hold.y + 1.0) / DT):
		f._physics_process(DT)
		var t := f.route_time()
		if t < hold.x + DT or t > hold.y - DT:
			continue
		in_hold += 1
		var r := _shape_rect(hull)
		always_visible = always_visible and VIEW.intersects(r)
		worst_bottom = maxf(worst_bottom, r.end.y)
		closest = minf(closest, _rect_gap(_shape_rect(contact), stub) - STUB_RADIUS)
	assert_gt(in_hold, int(hold.y - hold.x) * 60, "the whole hold was sampled")
	assert_true(always_visible, "the hull intersects the view for its whole hold")
	assert_lte(worst_bottom, PLAYER_LINE - GAP, "the hull's bottom edge (%.1f) is at least %.0f px above the player line" % [worst_bottom, GAP])
	assert_gte(closest, GAP, "a player parked under it clears its contact box by the gap (%.1f)" % closest)
	# Control: the same measurement does find a player parked inside the hull.
	var inside := _shape_rect(contact).get_center()
	assert_lt(_rect_gap(_shape_rect(contact), inside) - STUB_RADIUS, 0.0, "control: the contact test sees a stub inside the box")
	_drop(h)


# --- the ram that leads ------------------------------------------------------------------------------------------------------

## Ticks until the charge locks; returns the lock data (`{}` if it never did).
func _until_lock(e: BaseEnemy, h: RefCounted) -> Dictionary:
	var f := _follower(e)
	var a := f.actions() as RouteDash
	for _i in int(20.0 / DT):
		f._physics_process(DT)
		if a.locked:
			return {"lock_pos": e.global_position - a.dir * a.speed * DT, "dir": a.dir, "player": h.player.global_position,
					"velocity": h.player.velocity}
	return {}


func test_every_ram_charge_leads_a_sideways_and_a_diagonal_player() -> void:
	for spawn in RAMS:
		var entry := _entry(spawn)
		assert_eq(_actions_of(entry), [&"charge"] as Array[StringName], "%s carries one charge" % spawn)
		for case: Array in [[Vector2(300.0, 0.0), Vector2(500.0, 520.0)], [Vector2(212.0, 212.0), Vector2(500.0, 450.0)]]:
			var h := _world(case[1])
			h.player.velocity = case[0]
			var e := _ship(h, RAM, entry.route)
			var cfg := (e as RamCorvette).config
			var lock := _until_lock(e, h)
			assert_false(lock.is_empty(), "%s locked its charge" % spawn)
			if lock.is_empty():
				_drop(h)
				continue
			var p: Vector2 = lock["player"]
			var distance := (lock["lock_pos"] as Vector2).distance_to(p)
			var lead := Steering.clamped_lead_time(distance, cfg.charge_speed, cfg.lead_min, cfg.lead_max)
			var want := ((p + (lock["velocity"] as Vector2) * lead) - (lock["lock_pos"] as Vector2)).normalized()
			assert_lt(_angle_between(lock["dir"], want), 1.0, "%s aims within 1 degree of the predicted point (%s)" % [spawn, case[0]])
			var plain := (p - (lock["lock_pos"] as Vector2)).normalized()
			assert_gt(_angle_between(want, plain), 2.0, "control: the lead really moves the aim (%s)" % case[0])
			_drop(h)
