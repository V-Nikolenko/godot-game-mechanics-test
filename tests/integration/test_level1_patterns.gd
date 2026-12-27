## INTENT tests for Phase 15 t21 (docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.22): the three §20 Assault patterns as authored in
## `level_1_layout.tscn`. Layout data plus one hand-ticked slice each, in an Assault harness (an `ArenaCamera`, a player stub), the real enemy
## scenes flown by a `RouteFollower` whose physics is off, on the route the real layout compiles to. Phase 18 t15 adds the Carrier's side
## beams and missiles cue (plan docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.15, §4.13) and the damaged Heavy Gunships' walls.
## Phase 20 t13 (plan docs/plans/cmug352ue00egm52wcypbbwit/3-plan.md §2.13) adds one Very Hard cue each for the Carrier and a Heavy Gunship.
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
const CARRIER_ACTIONS := "res://assault/scenes/enemies/carrier/carrier_route_actions.gd"
const CARRIER_BEAM := "res://assault/scenes/enemies/carrier/carrier_side_beam.tscn"
const DEFENSE_TURRET := "res://assault/scenes/enemies/defense_turret/defense_turret.tscn"
const GUNSHIP_ACTIONS := "res://assault/scenes/enemies/heavy_gunship/heavy_gunship_route_actions.gd"
## Side beam cues the Carrier flies per difficulty: Easy drops the port one.
const BEAM_CUES := {EnemyDifficulty.Level.EASY: 1, EnemyDifficulty.Level.NORMAL: 2, EnemyDifficulty.Level.HARD: 2,
		EnemyDifficulty.Level.VERY_HARD: 2}
const JAMMER_CONFIG := "res://assault/scenes/enemies/jamming_structure/jamming_structure_config.tres"
const GUNSHIP := "res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn"
const GUNSHIPS: Array[StringName] = [&"deep_space/W04_3_5s/HeavyGunship", &"cloud_descent/W15_50_0s/HeavyGunship",
		&"cloud_descent/W19_62_0s/HeavyGunship", &"cloud_descent/W19_62_0s/HeavyGunship2"]
## Where the gunship rows park the player (view), and their tick: a cue's window allows for 30 Hz.
const GUNSHIP_PLAYER_Y := 600.0
const GUNSHIP_XS: Array[float] = [100.0, 370.0, 640.0, 910.0, 1180.0]
const GUNSHIP_DT := 1.0 / 32.0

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


# --- the carrier's side beams and missiles (Phase 18 t15) ------------------------------------------------------------------

## The compiled Carrier spawn (Normal's unless `entry` is given) flown with every cue and its launch routes; returns the ship (its follower
## hand-ticked).
func _level_carrier(h: RefCounted, entry: SpawnEntryResource = null) -> Carrier:
	if entry == null:
		entry = _entry(CARRIER_SPAWN)
	var c := (load(CARRIER) as PackedScene).instantiate() as Carrier
	var f := RouteFollower.new()
	f.name = &"RouteFollower"
	f.route = entry.route
	f.anchor = entry.anchor
	f.launch_routes = entry.launch_routes
	c.add_child(f)
	h.root.add_child(c)
	f.set_physics_process(false)
	return c


## Flies the level's Carrier to the end of its route, with the player in the port gun's arc early in the hold and in the starboard gun's
## after it. `open_core_at` (seconds into the hold, INF = never) wrecks three outer parts then. Returns `cues` (`[action, side, took]` per
## cue fired, in order), `rounds` (gun id -> count), `lit` (gun id -> ticks its beam was lethal), `drones` (launched), `drones_left` (still
## alive when the Carrier's route ended).
func _fly_level_carrier(open_core_at := INF) -> Dictionary:
	var entry := _entry(CARRIER_SPAWN)
	var timeline := RouteTimeline.new(entry.route)
	var hold := timeline.time_at_stop(0)
	var h := _world()
	var c := _level_carrier(h)
	var f := _follower(c)
	var actions = f.actions()
	var out := {"cues": [], "rounds": {}, "lit": {}, "drones": 0, "drones_left": -1}
	var fresh: Array = []
	var drones: Array = []
	c.hangars().launched.connect(func(_id: StringName, children: Array) -> void:
		for child: Node in children:
			_follower(child).set_physics_process(false)
			fresh.append(child))
	f.cue_fired.connect(func(index: int) -> void:
		var cue := entry.route.cues[index]
		var side := String(cue.params.get("side", cue.params.get("hangar", "")))
		var gun := StringName("gun_" + side)
		var took := true
		match cue.action:
			&"battery":
				took = actions.is_active(gun)
			&"bow_cannon":
				took = actions.is_active(&"bow")
			&"missiles":
				took = actions.is_active(&"dorsal")
			&"side_beam":
				took = c.side_beam(gun).phase() == EnemyBeam.Phase.TELEGRAPH
			&"pulse_ring":
				took = c.pulse_ring().phase() == EnergyRing.Phase.TELEGRAPH
		out["cues"].append([cue.action, side, took]))
	var opened := false
	while not c.is_queued_for_deletion() and f.route_time() < timeline.total_time() - DT:
		var held := f.route_time() - hold.x
		h.player.global_position = Vector2(1100.0, 500.0) if held < 5.0 else Vector2(400.0, 560.0)
		if not opened and held >= open_core_at:
			opened = true
			for id: StringName in [&"engine_port", &"engine_starboard", &"hangar_port"]:
				c.modular_hull().module(id).destroy()
		for d: Variant in drones:
			if is_instance_valid(d) and not (d as Node).is_queued_for_deletion():
				_follower(d)._physics_process(DT)
		f._physics_process(DT)
		out["drones"] += fresh.size()
		drones.append_array(fresh)
		fresh.clear()
		for gun: StringName in [&"gun_port", &"gun_starboard"]:
			if c.side_beam(gun).is_lethal():
				out["lit"][gun] = int(out["lit"].get(gun, 0)) + 1
	for shot: Array in actions.fired:
		out["rounds"][shot[1]] = int(out["rounds"].get(shot[1], 0)) + 1
	out["drones_left"] = drones.filter(func(d: Variant) -> bool:
		return is_instance_valid(d) and not (d as Node).is_queued_for_deletion()).size()
	_drop(h)
	return out


func test_every_carrier_cue_fires_in_the_hold_both_batteries_in_full_and_every_drone_is_gone_first() -> void:
	var entry := _entry(CARRIER_SPAWN)
	var hold := entry.route.stops[0].hold
	var timeline := RouteTimeline.new(entry.route)
	var described: Dictionary = (load(CARRIER_ACTIONS) as GDScript).new().describe()
	for cue in entry.route.cues:
		assert_lte(cue.offset + float(described[cue.action]["duration"]), hold, "%s at %.2f ends inside the hold" % [cue.action, cue.offset])
	var got := _fly_level_carrier()
	assert_eq(got["cues"].size(), entry.route.cues.size(), "every cue came up")
	var beams: Array = []
	for row: Array in got["cues"]:
		if row[0] == &"missiles":
			assert_false(row[2], "the missiles wait for the player to open the core")
			continue
		assert_true(row[2], "%s %s was not refused" % [row[0], row[1]])
		if row[0] == &"side_beam":
			beams.append(row[1])
	beams.sort()
	assert_eq(beams, ["port", "starboard"], "one side beam from each flank")
	var full := 2 * int(TurretMountScenes.export_of(TurretMount.Variant.BURST_CANNON, &"burst_count", 0))
	for gun: StringName in [&"gun_port", &"gun_starboard"]:
		assert_eq(got["rounds"].get(gun, 0), full, "%s fired both its bursts" % gun)
		assert_gt(got["lit"].get(gun, 0), int(2.0 / DT), "%s's beam was lit" % gun)
	assert_eq(got["drones"], 4, "two drones from each hangar")
	assert_eq(got["drones_left"], 0, "and every one gone before the Carrier (its route ends at %.1f s)" % timeline.total_time())


func test_the_carriers_missiles_cue_fires_once_the_core_is_open() -> void:
	var got := _fly_level_carrier(10.0)
	var missile_rows: Array = got["cues"].filter(func(row: Array) -> bool: return row[0] == &"missiles")
	assert_eq(missile_rows.size(), 1, "one missiles cue")
	assert_true(missile_rows[0][2], "it starts with the core open")
	assert_gt(got["rounds"].get(&"dorsal", 0), 0, "and the bank launches")


## The two side beams' lit areas with the Carrier parked at its hold point: gun id -> Rect2, read off the real ship and beam scene.
func _level_beam_bands(entry: SpawnEntryResource) -> Dictionary:
	var h := _world()
	var c := (load(CARRIER) as PackedScene).instantiate() as Carrier
	h.root.add_child(c)
	c.set_physics_process(false)
	c.global_position = entry.route.curve.get_point_position(entry.route.stops[0].point)
	var out := {}
	for gun: StringName in [&"gun_port", &"gun_starboard"]:
		var beam := c.side_beam(gun)
		var a := beam.global_position
		var b := a + Vector2.RIGHT.rotated(beam.global_rotation) * beam.length
		out[gun] = Rect2(a, Vector2.ZERO).expand(b).grow_individual(0.0, beam.hit_half_width, 0.0, beam.hit_half_width)
	_drop(h)
	return out


## Where a compiled copy is `age` s after it spawns (at rest camera): on its route, then out along its last heading until it has left the
## view; INF before and after. An OWN spawn (the level's jamming tower, the only kind here) drifts straight down.
func _level_position(timeline: RouteTimeline, at_rest: Vector2, age: float, half: float, drift: float) -> Vector2:
	if age < 0.0:
		return Vector2.INF
	if timeline == null:
		var sinking := at_rest + Vector2(0.0, drift * age)
		return sinking if sinking.y - half < VIEW.end.y else Vector2.INF
	if age <= timeline.total_time():
		return timeline.position_at(age)
	var last := timeline.sample(timeline.total_time())
	var p := last.position + Vector2.from_angle(last.heading) * maxf(timeline.exit_speed(), 120.0) * (age - timeline.total_time())
	return p if VIEW.intersects(Rect2(p - Vector2(half, half), Vector2(half, half) * 2.0)) else Vector2.INF


## The names of the other ships of the Carrier's section that are inside `band` at some instant of `from` ... `to` (section time). A ship
## anchored to the view at its spawn is widened by the camera's horizontal pan (the Carrier's x is world-anchored). A spawn without a route is
## the jamming tower, alone or in its turret group.
func _ships_in_band(section: LevelSection, band: Rect2, from: float, to: float) -> Array[String]:
	var drift := (load(JAMMER_CONFIG) as JammingStructureConfig).assault_drift_speed
	var found: Array[String] = []
	for wave in section.waves:
		for entry: SpawnEntryResource in wave.entries:
			if entry.spawn_name == CARRIER_SPAWN:
				continue
			var own := entry.motion == SpawnEntryResource.LayoutMotion.OWN
			var half := 0.0
			if own and LayoutLint.root_classes(entry.ship_scene).has(&"TurretGroup"):
				half = _group_half(entry.ship_scene)
			else:
				if own:
					assert_true(LayoutLint.root_classes(entry.ship_scene).has(&"JammingStructure"),
							"%s flies no route and only the jamming tower's drift is modelled" % entry.spawn_name)
				var hull := LayoutLint.hull_rect(entry.ship_scene)
				half = maxf(hull.size.x, hull.size.y) * 0.5
			var pan := LayoutSection.PAN.x if entry.anchor == AssaultFrame.RouteSpawnAnchor.VIEW_AT_SPAWN else 0.0
			var wide := band.grow_individual(pan, 0.0, pan, 0.0)
			for copy: Dictionary in LayoutCompiler.copies(entry, wave.trigger_time + entry.spawn_delay):
				if float(copy["start"]) > to:
					continue  # not there yet
				var route: EnemyRoute = copy["route"]
				var timeline: RouteTimeline = null if own else RouteTimeline.new(route)
				var t := maxf(from, float(copy["start"]))
				while t <= to:
					var p := _level_position(timeline, route.curve.get_point_position(0), t - float(copy["start"]), half, drift)
					if p.is_finite() and wide.intersects(Rect2(p - Vector2(half, half), Vector2(half, half) * 2.0)):
						found.append(String(copy["name"]))
						break
					t += 1.0 / 32.0
	return found


## The half size of a turret group: its farthest slot on either axis plus a turret's hurtbox radius (`hull_rect()` knows nothing of a group's
## members). The members drift at the tower's speed.
func _group_half(scene: PackedScene) -> float:
	var group := scene.instantiate()
	var reach := 0.0
	for child in group.get_children():
		if child is TurretGroupSlot:
			var at := (child as TurretGroupSlot).position
			reach = maxf(reach, maxf(absf(at.x), absf(at.y)))
	group.free()
	var turret := (load(DEFENSE_TURRET) as PackedScene).instantiate()
	var shape := (turret.get_node("HurtBox/CollisionShape2D") as CollisionShape2D).shape as CircleShape2D
	var half := reach + shape.radius
	turret.free()
	return half


func test_no_other_ship_meets_a_lit_carrier_beam_at_any_difficulty() -> void:
	var bands := _level_beam_bands(_entry(CARRIER_SPAWN))
	var scene := load(CARRIER_BEAM) as PackedScene
	var warn := float(EnemyBeamScenes.export_of_scene(scene, &"telegraph_seconds", 0.0))
	var burns := float(EnemyBeamScenes.export_of_scene(scene, &"active_seconds", 0.0)) \
			+ float(EnemyBeamScenes.export_of_scene(scene, &"fade_seconds", 0.0))
	for difficulty: int in EnemyDifficulty.Level.values():
		var checked := 0
		for section: LevelSection in LayoutCompiler.compile(_layout, [], difficulty):
			for wave in section.waves:
				for entry: SpawnEntryResource in wave.entries:
					if entry.spawn_name != CARRIER_SPAWN:
						continue
					var timeline := RouteTimeline.new(entry.route)
					var spawned := wave.trigger_time + entry.spawn_delay
					for cue in entry.route.cues:
						if cue.action != &"side_beam":
							continue
						checked += 1
						var side := String(cue.params.get("side", "port"))
						var lit := spawned + timeline.cue_time(cue) + warn
						assert_eq(_ships_in_band(section, bands[StringName("gun_" + side)], lit, lit + burns), [] as Array[String],
								"difficulty %d: the %s beam, lit %.2f-%.2f s, cuts no other ship" % [difficulty, side, lit, lit + burns])
					# Control: the same search does find the swarm drones that cross the beams' height 2.6 s into the hold.
					var crossing := spawned + timeline.time_at_stop(0).x + 2.6
					assert_false(_ships_in_band(section, bands[&"gun_starboard"], crossing, crossing + 0.3).is_empty(),
							"difficulty %d: control" % difficulty)
		assert_eq(checked, BEAM_CUES[difficulty], "difficulty %d: every beam cue was checked" % difficulty)


# --- the Very Hard cues (Phase 20 t13) -------------------------------------------------------------------------------------

func _entry_at(spawn: StringName, difficulty: int) -> SpawnEntryResource:
	for section: LevelSection in LayoutCompiler.compile(_layout, [], difficulty):
		for wave in section.waves:
			for entry: SpawnEntryResource in wave.entries:
				if entry.spawn_name == spawn:
					return entry
	return null


## Flies `entry` into its hold and to `until` s of it with the player parked at `spot`; returns the rounds `part` released from `from` s of
## the hold on, and whether the cue at `from` was accepted (false with no such cue).
func _hold_shots(entry: SpawnEntryResource, spot: Vector2, part: StringName, from: float, until: float) -> Array:
	var h := _world(spot)
	var ship: BaseEnemy = _level_carrier(h, entry) if entry.spawn_name == CARRIER_SPAWN else _ship(h, GUNSHIP, entry.route)
	var f := _follower(ship)
	var actions = f.actions()
	var took := [false]
	f.cue_fired.connect(func(index: int) -> void:
		if is_equal_approx(entry.route.cues[index].offset, from):
			took[0] = actions.is_active(part))
	var hold := RouteTimeline.new(entry.route).time_at_stop(0)
	f._physics_process(hold.x)  # the entry in one tick: no cue runs before the hold
	while f.route_time() < hold.x + until and not ship.is_queued_for_deletion():
		f._physics_process(GUNSHIP_DT)
	var rounds := 0
	for shot: Array in actions.fired:
		if shot[1] == part and float(shot[0]) >= hold.x + from:
			rounds += 1
	_drop(h)
	return [rounds, took[0]]


func test_the_very_hard_cues_are_accepted_fire_and_end_inside_their_holds() -> void:
	var cases := [
		[CARRIER_SPAWN, CARRIER_ACTIONS, &"gun_port", &"battery", 6.7, 1180.0],
		[GUNSHIPS[2], GUNSHIP_ACTIONS, &"cannon", &"cannon", 2.6, 370.0],
	]
	for case: Array in cases:
		var spawn: StringName = case[0]
		var part: StringName = case[2]
		var from: float = case[4]
		var normal := _entry(spawn)
		var very_hard := _entry_at(spawn, EnemyDifficulty.Level.VERY_HARD)
		var added := very_hard.route.cues.filter(func(c: RouteCue) -> bool: return is_equal_approx(c.offset, from))
		assert_eq(added.size(), 1, "%s has one Very Hard cue at %.1f s" % [spawn, from])
		assert_eq(very_hard.route.cues.size(), normal.route.cues.size() + 1, "%s: and no other" % spawn)
		if added.size() != 1:
			continue
		assert_eq((added[0] as RouteCue).action, case[3])
		var long: float = (load(case[1]) as GDScript).cue_duration(part, int((added[0] as RouteCue).params.get("bursts", 1)))
		assert_lte(from + long, very_hard.route.stops[0].hold, "%s ends inside the hold" % spawn)
		var spot := Vector2(case[5], GUNSHIP_PLAYER_Y)
		var got := _hold_shots(very_hard, spot, part, from, from + long)
		assert_true(got[1], "%s accepts it" % spawn)
		assert_gt(got[0], 0, "%s fires %s at a player at x %.0f" % [spawn, part, spot.x])
		assert_eq(_hold_shots(normal, spot, part, from, from + long)[0], 0, "control: %s does not at Normal" % spawn)


# --- the gunships still fire once damaged ----------------------------------------------------------------------------------

## Flies `entry`'s Heavy Gunship, at `health` of its hull, through its hold with the player at `spot`; returns the rounds its batteries
## released as `[burst mounts, wall mounts]`.
func _gunship_rounds(entry: SpawnEntryResource, spot: Vector2, health: float) -> Array[int]:
	var h := _world(spot)
	var g := _ship(h, GUNSHIP, entry.route) as HeavyGunship
	var n: Array[int] = [0, 0]
	for id: StringName in [HeavyGunshipBrain.BATTERY_PORT, HeavyGunshipBrain.BATTERY_STARBOARD]:
		var mounts := g.modular_hull().module(id).mounts()
		for slot in 2:
			var k := slot
			mounts[slot].round_fired.connect(func(_p: Node2D) -> void: n[k] += 1)
	if health < 1.0:
		g.health.set_health(int(g.health.max_health * health))
	var f := _follower(g)
	var hold := RouteTimeline.new(entry.route).time_at_stop(0)
	f._physics_process(hold.x)  # the entry in one tick: no cue runs before the hold
	while f.route_time() < hold.y and not g.is_queued_for_deletion():
		f._physics_process(GUNSHIP_DT)
	_drop(h)
	return n


func test_every_level_gunship_that_fires_on_a_player_healthy_still_fires_its_walls_damaged() -> void:
	var wall := int(TurretMountScenes.export_of(TurretMount.Variant.BROADSIDE_WALL, &"wall_count", 0))
	for spawn in GUNSHIPS:
		var entry := _entry(spawn)
		var spots := 0
		for x: float in GUNSHIP_XS:
			var spot := Vector2(x, GUNSHIP_PLAYER_Y)
			var healthy := _gunship_rounds(entry, spot, 1.0)
			if healthy[0] == 0:
				continue
			spots += 1
			var damaged := _gunship_rounds(entry, spot, 0.6)
			assert_gte(damaged[1], wall, "%s fires a wall at %s at 60 %% hull (healthy: %d rounds)" % [spawn, spot, healthy[0]])
		assert_gte(spots, 2, "%s has at least two spots its healthy hull fires on" % spawn)
