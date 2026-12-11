extends GutTest
## Brain migration (Phase 13 t3, plan docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.5 / §4.3): every brain builds its `AnchorIdle` through
## `EnemyBrain.new_anchor_idle()`, the 13 plain-shape families request RETURNING through `return_home()`, and the swarm drone, fighter and
## gatling interceptor accept a tether on a `start_engaged` child (`force_combat()`).
##
## Rows: (2) grace -> search toward `last_known` -> home slot, per family; (3) a leash is never re-entered before home; (4) start_engaged +
## tether; (5) a tether is inert in Assault; (6) an all-default tether changes nothing for the Carrier, Space Fortress, Dreadnought and a twin
## drone. Hand-ticked (`set_physics_process(false)`, the position rewritten from the velocity), never a `Timer`.
##
## No damage clause (§4.3 row 6): nothing wires `notify_damaged` until t5; §4.5 row 11 checks a bespoke member is never connected.

const HARNESS := preload("res://tests/helpers/enemy_ai_harness.gd")
const DREAD := preload("res://tests/helpers/dreadnought_fixture.gd")
const TWIN_SPAWN: PackedScene = preload("res://assault/scenes/enemies/twin_laser_drone/twin_laser_pair_spawn.tscn")
const CARRIER_SCENE: PackedScene = preload("res://assault/scenes/enemies/carrier/carrier.tscn")
const FORTRESS_SCENE: PackedScene = preload("res://assault/scenes/enemies/space_fortress/space_fortress.tscn")

const DT := 1.0 / 60.0
const ANCHOR := Vector2(5000.0, 3000.0)
const GRACE := 2.0
const SEARCH := 5.0
const LEASH := 2000.0
const FAMILIES := [
	"swarm_drone", "razor_drone", "fighter", "gatling_interceptor", "sniper", "bomber", "ram_corvette", "missile_corvette",
	"support_ship", "mine_layer", "laser_tender", "hacker_frigate", "heavy_gunship",
]
## The families a launcher adopts as `start_engaged` children.
const ADOPTED := ["swarm_drone", "fighter", "gatling_interceptor"]


func _tether(leash: float = LEASH) -> EncounterTether:
	var t := EncounterTether.new()
	t.leash_radius = leash
	t.track_grace = GRACE
	t.search_seconds = SEARCH
	return t


func _scene(family: String) -> PackedScene:
	return load("res://assault/scenes/enemies/%s/%s.tscn" % [family, family])


## An instance with the brain's tether, anchor and seed written before `add_child()`; hand-ticked.
func _spawn(h, family: String, tether: EncounterTether, engaged: bool = false, pos: Vector2 = ANCHOR) -> CharacterBody2D:
	var e := _scene(family).instantiate() as CharacterBody2D
	var cfg: Variant = e.get("config")
	if cfg != null and "first_pulse_delay" in cfg:
		cfg.first_pulse_delay = 1000.0  # the Hijack Pulse stays off in a movement row (CLAUDE.md)
	var brain := e.get_node("Brain")
	brain.set("rng_seed", 4242)
	brain.set("patrol_anchor", ANCHOR)
	brain.set("start_engaged", engaged)
	brain.set("tether", tether)
	e.global_position = pos
	h.root.add_child(e)
	e.set_physics_process(false)
	e.collision_mask = 0  # no broadphase between hand ticks
	return e


func _brain(e: Node) -> Node:
	return e.get_node("Brain")


func _idle(e: Node) -> AnchorIdle:
	return _brain(e).get("anchor_idle") as AnchorIdle


func _radius(e: Node, field: String) -> float:
	var b := _brain(e)
	var v: Variant = b.get(field)
	return float(v) if v != null else float(b.get("config").get(field))


func _phases(e: Node) -> Dictionary:
	return _brain(e).get_script().get_script_constant_map()["Phase"]


func _calm(e: Node, phase: int) -> bool:
	return _calm_in(_phases(e), phase)


## IDLE, NOTICING and RETURNING (the Razor Drone names its four idle motions IDLE_*).
func _calm_in(phases: Dictionary, phase: int) -> bool:
	var name: String = phases.find_key(phase)
	return name.begins_with("IDLE") or name == "NOTICING" or name == "RETURNING"


## One hand tick: the ship's own tick, then the position written from the velocity.
func _tick(e: CharacterBody2D) -> void:
	var before := e.global_position
	e._physics_process(DT)
	e.global_position = before + e.velocity * DT


func _dir_dot(e: CharacterBody2D, to: Vector2) -> float:
	var d := to - e.global_position
	if e.velocity.length() < 1.0 or d.length() < 1.0:
		return -1.0
	return e.velocity.normalized().dot(d.normalized())


func _run_until(e: CharacterBody2D, max_ticks: int, done: Callable) -> bool:
	for i in max_ticks:
		_tick(e)
		if done.call():
			return true
	return false


## Player 50 px beside the ship and tick until the brain is in a combat phase.
func _engage(h, e: CharacterBody2D) -> bool:
	return _run_until(e, 300, func() -> bool:
		h.player.global_position = e.global_position + Vector2(50.0, 0.0)
		return not _calm(e, int(_brain(e).get("phase"))))


## The plan's row 2: lose the player past `lose_radius`; grace keeps combat, then SEARCHING toward `last_known`, then the anchor slot.
func _lose_search_return(h, e: CharacterBody2D, label: String) -> void:
	var lose := _radius(e, "lose_radius")
	var idle := _idle(e)
	assert_not_null(idle, "%s: an AnchorIdle was built" % label)
	if idle == null:
		return
	var grace_ticks := int(GRACE / DT)
	for i in grace_ticks - 25:
		h.player.global_position = e.global_position + Vector2(lose + 400.0, 0.0)
		_tick(e)
		if _calm(e, int(_brain(e).get("phase"))):
			fail_test("%s: left combat %d ticks into the %d-tick grace" % [label, i, grace_ticks])
			return
	var searching := _run_until(e, 120, func() -> bool:
		h.player.global_position = e.global_position + Vector2(lose + 400.0, 0.0)
		return idle.is_searching())
	assert_true(searching, "%s: searches once the grace is over" % label)
	if not searching:
		return
	var last_known := idle.last_known
	h.player.global_position = ANCHOR + Vector2(-30000.0, 0.0)  # far beyond perceive: nothing re-engages
	var best := -1.0
	var in_returning := false
	for i in 150:
		_tick(e)
		if not idle.is_searching():
			break
		if int(_brain(e).get("phase")) == int(_phases(e)["RETURNING"]):
			in_returning = true
			best = maxf(best, _dir_dot(e, last_known))
	assert_true(in_returning, "%s: the RETURNING phase serves the search" % label)
	assert_gt(best, 0.9, "%s: velocity points at last_known (best dot %.2f)" % [label, best])
	var done := _run_until(e, int(SEARCH / DT) + 60, func() -> bool: return not idle.is_searching())
	assert_true(done, "%s: the search ends after search_seconds" % label)
	best = -1.0
	var slot := idle.return_point()
	for i in 150:
		_tick(e)
		if int(_brain(e).get("phase")) == int(_phases(e)["RETURNING"]):
			best = maxf(best, _dir_dot(e, slot))
	assert_gt(best, 0.9, "%s: then it flies to the anchor slot (best dot %.2f)" % [label, best])
	assert_eq(slot, ANCHOR, "%s: a one-member ring is the anchor itself" % label)


func test_grace_then_search_then_home_slot(family: String = use_parameters(FAMILIES)) -> void:
	var h = HARNESS.open_space()
	add_child_autofree(h.root)
	var e := _spawn(h, family, _tether())
	assert_true(_engage(h, e), "%s: engages a player beside it" % family)
	_lose_search_return(h, e, family)


func test_the_leash_is_never_re_entered_before_home(family: String = use_parameters(FAMILIES)) -> void:
	var h = HARNESS.open_space()
	add_child_autofree(h.root)
	var e := _spawn(h, family, _tether())
	assert_true(_engage(h, e), "%s: engages" % family)
	e.global_position = ANCHOR + Vector2(LEASH + 100.0, 0.0)
	var returning := int(_phases(e)["RETURNING"])
	var reached := _run_until(e, 400, func() -> bool:
		h.player.global_position = e.global_position + Vector2(50.0, 0.0)
		return int(_brain(e).get("phase")) == returning)
	assert_true(reached, "%s: past the leash it is RETURNING (leaving any committed attack first)" % family)
	assert_true(_idle(e).is_leashed(), "%s: LEASHED" % family)
	var combat_ticks := 0
	for i in 120:
		h.player.global_position = e.global_position + Vector2(50.0, 0.0)  # parked inside perceive_radius all the way
		_tick(e)
		if e.global_position.distance_to(ANCHOR) <= _radius(e, "idle_radius"):
			break
		if not _calm(e, int(_brain(e).get("phase"))):
			combat_ticks += 1
	assert_eq(combat_ticks, 0, "%s: no combat phase before home" % family)
	assert_gt(e.global_position.distance_to(ANCHOR), _radius(e, "idle_radius"), "%s: it did not get home in the window (row is not vacuous)" % family)


func test_start_engaged_with_a_tether_fights_at_once_then_searches_and_returns(family: String = use_parameters(ADOPTED)) -> void:
	var h = HARNESS.open_space()
	add_child_autofree(h.root)
	var e := _spawn(h, family, _tether(), true)
	h.player.global_position = e.global_position + Vector2(50.0, 0.0)
	_tick(e)
	var idle := _idle(e)
	assert_not_null(idle, "%s: a tethered adopted child has an AnchorIdle" % family)
	assert_false(_calm(e, int(_brain(e).get("phase"))), "%s: no IDLE / NOTICING phase on the first tick" % family)
	assert_true(idle.lifecycle() in [AnchorIdle.Lifecycle.VISIBLE, AnchorIdle.Lifecycle.FAR], "%s: COMBAT from the first tick" % family)
	_lose_search_return(h, e, family)


func test_start_engaged_without_a_tether_builds_no_anchor_idle(family: String = use_parameters(ADOPTED)) -> void:
	var h = HARNESS.open_space()
	add_child_autofree(h.root)
	var e := _spawn(h, family, null, true)
	h.player.global_position = e.global_position + Vector2(50.0, 0.0)
	for i in 5:
		_tick(e)
	assert_null(_idle(e), "%s: today's behaviour: start_engaged has no idle helper" % family)


## Phase of [param e] each tick over [param ticks], the player following a fixed script of the tick.
func _sequence(h, e: CharacterBody2D, ticks: int, near: float, far: float, hand: Callable = Callable()) -> Array:
	var seq: Array = []
	for i in ticks:
		h.player.global_position = e.get_meta(&"home") + Vector2(near if i < ticks / 3 else far, 0.0)
		if hand.is_valid():
			hand.call(e)
		else:
			_tick(e)
		seq.append(int(_brain(e).get("phase")))
	return seq


func test_a_tether_is_inert_in_assault(family: String = use_parameters(["swarm_drone", "fighter", "gatling_interceptor"])) -> void:
	var sequences: Array = []
	var tethers: Array = [null, _tether()]
	for t in tethers:
		var h = HARNESS.assault()
		add_child_autofree(h.root)
		var e := _spawn(h, family, t, false, Vector2(640.0, 200.0))
		e.set_meta(&"home", Vector2(640.0, 200.0))
		h.player.global_position = Vector2(640.0, 600.0)
		sequences.append(_sequence(h, e, 300, 400.0, 400.0))
		assert_null(_idle(e), "%s: no AnchorIdle in Assault (tether %s)" % [family, t != null])
		h.root.free()  # at once: a queued world would still answer the "player" group
	assert_eq(sequences[1], sequences[0], "%s: the tethered ship's phase sequence equals the untethered twin's" % family)


## Spawns one of the four bespoke scenes with [param tether] and returns the node plus its tick callable.
func _bespoke(h, which: String, tether: EncounterTether) -> Array:
	match which:
		"carrier":
			var c := CARRIER_SCENE.instantiate() as Carrier
			c.config.first_launch_delay = 1e6
			c.config.launch_count = 0
			c.config.assault_launch_count = 0
			(c.get_node("Brain") as CarrierBrain).tether = tether
			(c.get_node("Brain") as CarrierBrain).patrol_anchor = ANCHOR
			(c.get_node("Brain") as CarrierBrain).rng_seed = 7  # an unseeded brain randomizes: two runs would never compare
			c.global_position = ANCHOR
			h.root.add_child(c)
			c.set_physics_process(false)
			return [c, Callable(self, "_tick_pos")]
		"space_fortress":
			var f := FORTRESS_SCENE.instantiate() as SpaceFortress
			f.config.escort_cap_open_space = 0
			f.config.escort_cap_assault = 0
			(f.get_node("Brain") as FortressBrain).tether = tether
			(f.get_node("Brain") as FortressBrain).patrol_anchor = ANCHOR
			(f.get_node("Brain") as FortressBrain).rng_seed = 7
			f.global_position = ANCHOR
			h.root.add_child(f)
			f.set_physics_process(false)
			return [f, Callable(self, "_tick_pos")]
		_:
			var d := DREAD.spawn(h, {"pos": ANCHOR, "anchor": ANCHOR, "engaged": false})
			(d.get_node("Brain") as DreadnoughtBrain).tether = tether
			return [d, Callable(self, "_tick_dread")]


func _tick_pos(e: CharacterBody2D) -> void:
	_tick(e)


func _tick_dread(e: CharacterBody2D) -> void:
	DREAD.hand_tick(e as Dreadnought, DT)


func test_an_all_default_tether_changes_nothing_for_a_bespoke_boss(which: String = use_parameters(["carrier", "space_fortress", "dreadnought"])) -> void:
	var results: Array = []
	for t in [null, EncounterTether.new()]:
		var h = HARNESS.open_space()
		add_child_autofree(h.root)
		var made := _bespoke(h, which, t)
		var e := made[0] as CharacterBody2D
		e.set_meta(&"home", ANCHOR)
		var near := _radius(e, "perceive_radius") * 0.5
		var far := _radius(e, "lose_radius") + 600.0
		var seq := _sequence(h, e, 300, near, far, made[1])
		results.append([seq, e.global_position])
		h.root.free()  # at once: a queued world would still answer the "player" group
	assert_eq(results[1][0], results[0][0], "%s: phase sequence over 300 ticks" % which)
	assert_eq(results[1][1], results[0][1], "%s: final position" % which)
	assert_true(results[0][0].size() == 300 and results[0][0].any(func(p: int) -> bool: return not _calm_for(which, p)), "%s: it did fight (row is not vacuous)" % which)


func _calm_for(which: String, p: int) -> bool:
	var script: GDScript = {"carrier": CarrierBrain, "space_fortress": FortressBrain, "dreadnought": DreadnoughtBrain}[which]
	return _calm_in(script.get_script_constant_map()["Phase"], p)


func test_an_all_default_tether_changes_nothing_for_a_twin_drone() -> void:
	var results: Array = []
	for t in [null, EncounterTether.new()]:
		var h = HARNESS.open_space()
		add_child_autofree(h.root)
		var s := TWIN_SPAWN.instantiate() as TwinLaserPairSpawn
		s.rng_seed = 7
		s.position = ANCHOR
		h.root.add_child(s)
		var rig := s.spawn_pair()
		var drones: Array = [rig.drone_a, rig.drone_b]
		for d: CharacterBody2D in drones:
			(d.get_node("Brain") as TwinLaserDroneBrain).start_engaged = false
			(d.get_node("Brain") as TwinLaserDroneBrain).tether = t
			d.set_physics_process(false)
			d.collision_mask = 0
		var seq: Array = []
		for i in 300:
			h.player.global_position = ANCHOR + Vector2(300.0 if i < 100 else 3000.0, 0.0)
			for d: CharacterBody2D in drones:
				_tick(d)
			seq.append(int((rig.drone_a.get_node("Brain") as TwinLaserDroneBrain).phase))
		results.append([seq, rig.drone_a.global_position, rig.drone_b.global_position])
		h.root.free()  # at once: a queued world would still answer the "player" group
	assert_eq(results[1][0], results[0][0], "twin drone: phase sequence over 300 ticks")
	assert_eq(results[1][1], results[0][1], "twin drone A: final position")
	assert_eq(results[1][2], results[0][2], "twin drone B: final position")
	var ph := TwinLaserDroneBrain.Phase
	assert_true(results[0][0].any(func(p: int) -> bool: return p != ph.IDLE), "twin drone: it left IDLE (row is not vacuous)")
