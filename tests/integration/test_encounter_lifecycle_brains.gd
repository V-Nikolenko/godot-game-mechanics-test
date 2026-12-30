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
		cfg.first_pulse_delay = 1000.0  # the Hijack Pulse stays off in a movement row (hacker_frigate/ENEMY.md)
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


# ═══════════════════════════════════════════════════════════════════════════════════════════════════
# Phase 14 t7: the collapse (docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.7). A formation that loses its Support Ship (or half its
# combat members) is regrouped by the encounter: every live member with a leash that is noticing, fighting or re-engaging is
# `AnchorIdle.REGROUPING` for 2.5 s on the centroid, then re-engages. Needs the channel: with `comms_enabled` false nothing breaks.
# ═══════════════════════════════════════════════════════════════════════════════════════════════════

const PAIR: GDScript = preload("res://tests/helpers/fighter_reaction_pair.gd")
const REGROUP_LC := AnchorIdle.Lifecycle.REGROUPING
const ENGAGED_LCS := [AnchorIdle.Lifecycle.NOTICING, AnchorIdle.Lifecycle.VISIBLE, AnchorIdle.Lifecycle.FAR, AnchorIdle.Lifecycle.REENGAGE]
const REGROUP_TICKS := 150  # 2.5 s at 1/60


class RBrain extends EnemyBrain:
	var kind: StringName = &""
	var anchor_idle: AnchorIdle

	func comms_kind() -> StringName:
		return kind


## A member with a `Health`, a `died` signal and a `Brain` that answers `comms_kind()` and holds an `AnchorIdle`.
class RStub extends Node2D:
	signal died
	var counts_toward_wave_clear := true
	var health := Health.new()
	var brain := RBrain.new()
	var tether: EncounterTether

	func _init(kind: StringName, at: Vector2) -> void:
		position = at
		health.max_health = 60
		health.current_health = 60
		health.name = "Health"
		add_child(health)
		brain.kind = kind
		brain.name = "Brain"
		add_child(brain)

	func idle() -> AnchorIdle:
		return brain.anchor_idle


var _stub_roots: Array[Node] = []


func after_each() -> void:
	for r: Node in _stub_roots:
		if is_instance_valid(r):
			r.free()
	_stub_roots.clear()


func _rstub(kind: StringName, at: Vector2, tether: EncounterTether, fighting: bool = true) -> RStub:
	var s := RStub.new(kind, at)
	s.tether = tether
	_stub_roots.append(s)
	var idle := AnchorIdle.new(Vector2.ZERO, 450.0, 700.0, 1.0, 170.0)
	idle.apply_tether(tether)
	if fighting:
		idle.force_combat()
	s.brain.anchor_idle = idle
	return s


func _enc(stubs: Array) -> Encounter:
	var enc := Encounter.new(null, Vector2.ZERO)
	enc.comms.record = true
	for s: RStub in stubs:
		enc.add_member(s, s.tether)
	return enc


## One tick of every stub's `AnchorIdle` against [param target], then the encounter's.
func _stub_tick(enc: Encounter, stubs: Array, target: TargetInfo, ticks: int = 1) -> void:
	for _i in ticks:
		for s: RStub in stubs:
			if is_instance_valid(s) and not s.is_queued_for_deletion():
				s.idle().update(DT, s.position, target)
		enc.tick(DT, target)


func _target(at: Vector2, velocity: Vector2 = Vector2.ZERO) -> TargetInfo:
	var t := TargetInfo.new()
	t.has_target = true
	t.position = at
	t.velocity = velocity
	return t


func _stub_world(extra: Array = []) -> Dictionary:
	var tether := _tether(1500.0)
	var sup := _rstub(&"support", Vector2(0.0, 0.0), tether)
	var a := _rstub(&"fighter", Vector2(100.0, 0.0), tether)
	var b := _rstub(&"fighter", Vector2(300.0, 0.0), tether)
	var stubs: Array = [sup, a, b]
	for e: Variant in extra:
		stubs.append(e)
	var enc := _enc(stubs)
	return {"enc": enc, "sup": sup, "a": a, "b": b, "stubs": stubs}


func test_a_support_kill_regroups_every_leashed_survivor_on_the_centroid_and_ends_into_reengage() -> void:
	var w := _stub_world()
	var enc: Encounter = w.enc
	var far := _target(Vector2(0.0, -2000.0))
	_stub_tick(enc, w.stubs, far, 5)
	assert_false((w.a as RStub).idle().is_regrouping())
	(w.sup as RStub).died.emit()
	for k: String in ["a", "b"]:
		var idle := (w[k] as RStub).idle()
		assert_eq(idle.lifecycle(), REGROUP_LC, "%s: REGROUPING at once" % k)
		assert_eq(idle.regroup_point, Vector2(200.0, 0.0), "%s: the centroid of the live combat members" % k)
	assert_true(enc.engaged(), "REGROUPING counts as engaged")
	# 2.49 s in: still regrouping; 2.5 s: REENGAGE.
	_stub_tick(enc, w.stubs, far, REGROUP_TICKS - 2)
	assert_eq((w.a as RStub).idle().lifecycle(), REGROUP_LC, "2.48 s")
	_stub_tick(enc, w.stubs, far, 3)
	for k: String in ["a", "b"]:
		assert_eq((w[k] as RStub).idle().lifecycle(), AnchorIdle.Lifecycle.REENGAGE, "%s: back in the fight at 2.5 s" % k)


func test_a_bespoke_member_a_calm_member_and_a_searching_member_are_not_regrouped() -> void:
	var tether := _tether(1500.0)
	var bespoke := _rstub(&"carrier", Vector2(900.0, 0.0), EncounterTether.new())
	var calm := _rstub(&"bomber", Vector2(700.0, 200.0), tether, false)
	var searcher := _rstub(&"sniper", Vector2(-300.0, 0.0), tether)
	var w := _stub_world([bespoke, calm, searcher])
	var enc: Encounter = w.enc
	var near_searcher := _target(Vector2(-300.0, 0.0))
	# Drive the sniper into SEARCHING: the target steps beyond lose_radius past the track grace.
	_stub_tick(enc, w.stubs, near_searcher, 80)
	var gone := _target(Vector2(-300.0, 2500.0))
	_stub_tick(enc, w.stubs, gone, int((GRACE + 0.5) / DT))
	assert_true(searcher.idle().is_searching(), "setup: the sniper searches")
	(w.sup as RStub).died.emit()
	assert_ne(bespoke.idle().lifecycle(), REGROUP_LC, "a bespoke (no leash) member is never ordered")
	assert_eq(calm.idle().lifecycle(), AnchorIdle.Lifecycle.IDLE, "a calm member stays calm")
	assert_eq(searcher.idle().lifecycle(), AnchorIdle.Lifecycle.SEARCHING, "a SEARCHING member stays SEARCHING")


func test_the_boost_sensor_still_posts_while_every_member_regroups() -> void:
	var w := _stub_world()
	var enc: Encounter = w.enc
	_stub_tick(enc, w.stubs, _target(Vector2(0.0, -2000.0)), 5)
	(w.sup as RStub).died.emit()
	_stub_tick(enc, w.stubs, _target(Vector2(0.0, -2000.0), Vector2(700.0, 0.0)), 3)
	assert_true((w.a as RStub).idle().is_regrouping() and (w.b as RStub).idle().is_regrouping())
	assert_true(enc.engaged(), "engaged() is true with nothing but regrouping members")
	assert_true(enc.comms.player_boosting, "the sensor runs because engaged() is true")
	var posts := 0
	for entry: Array in enc.comms.log:
		if entry[1] == "post" and entry[2] == SquadComms.Type.PLAYER_BOOSTING:
			posts += 1
	assert_eq(posts, 1)


func test_a_calm_mates_notice_does_not_touch_a_regrouping_member() -> void:
	var tether := _tether(1500.0)
	var calm := _rstub(&"bomber", Vector2(900.0, 0.0), tether, false)
	var calm2 := _rstub(&"bomber", Vector2(900.0, 300.0), tether, false)
	var w := _stub_world([calm, calm2])
	var enc: Encounter = w.enc
	var far := _target(Vector2(0.0, -2500.0))
	_stub_tick(enc, w.stubs, far, 5)
	(w.sup as RStub).died.emit()
	_stub_tick(enc, w.stubs, far, 10)
	# The player appears beside the first calm bomber: it notices, and the unit re-engage pulls its calm mate in.
	_stub_tick(enc, w.stubs, _target(Vector2(900.0, 100.0)), 3)
	assert_eq(calm.idle().lifecycle(), AnchorIdle.Lifecycle.NOTICING, "setup: the calm member noticed")
	assert_eq(calm2.idle().lifecycle(), AnchorIdle.Lifecycle.NOTICING, "control: its calm mate was pulled in")
	assert_true((w.a as RStub).idle().is_regrouping(), "a regrouping member is not 'calm': untouched")
	assert_true((w.b as RStub).idle().is_regrouping())


func test_a_regroup_has_no_effect_without_a_formation_break() -> void:
	var w := _stub_world()
	var enc: Encounter = w.enc
	_stub_tick(enc, w.stubs, _target(Vector2(0.0, -2000.0)), 200)
	for s: RStub in w.stubs:
		assert_ne(s.idle().lifecycle(), REGROUP_LC, "differential: nothing calls regroup() unless the formation breaks")


# ── Real ships through a real director (hand-ticked) ──

## A scout + fighter + support encounter spawned by `EncounterDirector.spawn_at()` 400 px from a still player, every ship hand-ticked.
func _scout_world(comms: bool) -> Dictionary:
	var h = HARNESS.open_space()
	add_child(h.root)
	_stub_roots.append(h.root)
	h.player.global_position = Vector2(3000.0, 0.0)
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var director := EncounterDirector.new()
	director.manual_tick = true
	director.dynamic_enabled = false
	director.encounter_seed = 7
	director.comms_enabled = comms
	h.root.add_child(director)
	director.setup(container, h.root)
	var def := EncounterDefinition.new()
	def.id = &"scout_fighter_support"
	def.kind = EncounterDefinition.Kind.DYNAMIC
	for path: String in [EncounterCatalog.SWARM_DRONE, EncounterCatalog.FIGHTER, EncounterCatalog.SUPPORT_SHIP]:
		var entry := EncounterEntry.new(load(path) as PackedScene, 1, &"", -1)
		entry.relative_to = SpawnPlacement.RelativeTo.ANCHOR
		entry.distance = 160.0
		entry.spread_deg = EncounterCatalog.ANCHOR_ENTRY_SPREAD_DEG
		def.entries.append(entry)
	def.leash_radius = EncounterCatalog.leash_for(def.scenes())
	def.track_grace = EncounterCatalog.TRACK_GRACE
	def.search_seconds = EncounterCatalog.SEARCH_SECONDS
	def.engage_on_spawn = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var enc := director.spawn_at(def, Vector2(3400.0, 0.0), rng)
	var ships: Array[CharacterBody2D] = []
	var support: CharacterBody2D = null
	for m: Node2D in enc.live_members():
		m.set_physics_process(false)
		(m as CollisionObject2D).collision_mask = 0
		ships.append(m as CharacterBody2D)
		if (m.get_node("Brain") as EnemyBrain).comms_kind() == &"support":
			support = m as CharacterBody2D
	return {"h": h, "director": director, "enc": enc, "ships": ships, "support": support}


func _scout_step(w: Dictionary) -> void:
	for s: CharacterBody2D in w.ships:
		if is_instance_valid(s) and not s.is_queued_for_deletion():
			_tick(s)
	(w.director as EncounterDirector).tick(DT)


func _lcs(w: Dictionary) -> Array:
	var out: Array = []
	for s: CharacterBody2D in w.ships:
		if is_instance_valid(s) and not s.is_queued_for_deletion():
			out.append(_idle(s).lifecycle())
	return out


func _kill(ship: CharacterBody2D) -> void:
	var hp: Health = (ship as BaseEnemy).health
	hp.decrease(hp.current_health)


## Ticks until every ship is noticing / fighting (and at least a second has passed), then kills the support and returns what followed.
func _scout_run(comms: bool, ticks_after: int) -> Dictionary:
	var w := _scout_world(comms)
	var ok := false
	for i in 240:
		_scout_step(w)
		if i > 60 and _lcs(w).all(func(lc: int) -> bool: return lc in ENGAGED_LCS):
			ok = true
			break
	var out := {"engaged_before": ok, "n_before": w.ships.size(), "regroup_ticks": 0, "ever_regrouping": false, "first_tick_all": false,
		"centroid": Vector2.ZERO, "points": [], "d_start": 0.0, "d_mid": 0.0, "back_tick": -1, "engaged_during": true}
	var survivors: Array[CharacterBody2D] = []
	for s: CharacterBody2D in w.ships:
		if s != w.support:
			survivors.append(s)
	var c := Vector2.ZERO
	for s in survivors:
		c += s.global_position
	out.centroid = c / float(survivors.size())
	out.d_start = _mean_slot_dist(survivors, out.centroid)
	_kill(w.support)
	for i in ticks_after:
		_scout_step(w)
		var lcs: Array = []
		for s in survivors:
			lcs.append(_idle(s).lifecycle())
		if i == 0:
			out.first_tick_all = lcs.all(func(lc: int) -> bool: return lc == REGROUP_LC)
			for s in survivors:
				out.points.append(_idle(s).regroup_point)
		if lcs.any(func(lc: int) -> bool: return lc == REGROUP_LC):
			out.ever_regrouping = true
			out.regroup_ticks += 1
			if not (w.enc as Encounter).engaged():
				out.engaged_during = false
		elif out.back_tick < 0 and out.ever_regrouping:
			out.back_tick = i
			out.back_lcs = lcs
		if i == 100:
			out.d_mid = _mean_slot_dist(survivors, out.centroid)
	_free_world(w.h)
	return out


## Mean distance of each ship to its own regroup slot about [param around] (`Steering.ring_slot()`; the centroid itself for a ring of one).
func _mean_slot_dist(ships: Array, around: Vector2) -> float:
	var sum := 0.0
	for s: CharacterBody2D in ships:
		var idle := _idle(s)
		sum += s.global_position.distance_to(around + Steering.ring_slot(idle.slot_index, idle.slot_count, idle.slot_spacing))
	return sum / float(ships.size())


func _free_world(h) -> void:
	if h.root.get_parent() != null:
		h.root.get_parent().remove_child(h.root)
	_stub_roots.erase(h.root)
	h.root.free()


func test_a_support_kill_regroups_a_scout_fighter_support_encounter_and_it_re_engages() -> void:
	var run := _scout_run(true, 190)
	assert_true(run.engaged_before, "setup: every member is noticing / fighting when the support dies")
	assert_true(run.first_tick_all, "every survivor is REGROUPING on the next tick")
	for p: Vector2 in run.points:
		assert_eq(p, run.centroid, "each regroups on the centroid of the survivors")
	assert_true(run.engaged_during, "engaged() stays true throughout")
	assert_between(run.regroup_ticks, REGROUP_TICKS - 2, REGROUP_TICKS + 2, "REGROUPING lasts 2.5 s")
	assert_gte(run.back_tick, 0, "it ended")
	for lc: int in run.back_lcs:
		assert_eq(lc, AnchorIdle.Lifecycle.REENGAGE, "back in the fight")
	assert_lt(run.d_mid, run.d_start, "they flew toward their slots on the centroid (mean distance %.0f -> %.0f px)" % [run.d_start, run.d_mid])


func test_the_comms_off_twin_never_regroups() -> void:
	var run := _scout_run(false, 180)  # kill + 3.0 s
	assert_true(run.engaged_before, "setup: the same encounter, the same state at the kill")
	assert_false(run.ever_regrouping, "no member's lifecycle() is REGROUPING from the kill to kill + 3.0 s (the §42 replay's A10 control)")


## A ram in CHARGE finishes the charge before it turns to RETURNING; the regroup it was ordered into then still leads it home.
func test_a_ram_in_charge_finishes_the_charge_before_regrouping() -> void:
	var h = HARNESS.open_space()
	add_child_autofree(h.root)
	var e := _spawn(h, "ram_corvette", _tether())
	var brain := _brain(e) as RamCorvetteBrain
	h.player.global_position = ANCHOR + Vector2(600.0, 0.0)
	assert_true(_run_until(e, 900, func() -> bool: return brain.phase == RamCorvetteBrain.Phase.CHARGE), "setup: the ram reaches CHARGE")
	var idle := _idle(e)
	var point := ANCHOR + Vector2(-400.0, 0.0)
	idle.regroup(point, 6.0)
	assert_true(idle.is_regrouping(), "ordered mid-charge")
	var charge_ticks := 0
	var returned := false
	for _i in 600:
		_tick(e)
		if brain.phase == RamCorvetteBrain.Phase.CHARGE:
			charge_ticks += 1
		elif brain.phase == RamCorvetteBrain.Phase.RETURNING:
			returned = true
			break
		else:
			assert_ne(brain.phase, RamCorvetteBrain.Phase.RETURNING)
	assert_gt(charge_ticks, 0, "the charge went on after the order")
	assert_true(returned, "then RETURNING served the regroup")
	var best := -1.0
	for _i in 120:  # the charge's momentum is braked first
		_tick(e)
		best = maxf(best, _dir_dot(e, point))
	assert_gt(best, 0.5, "and it flies toward the regroup point (best dot %.2f)" % best)


# ── A regrouping fighter keeps its stored reaction (plan §2.7, the regrouping-fighter row) ──

const BOOST_AT := 3.0
const R := SquadController.Role
const K := FighterBrain.PassKind


## A fighter pair + a Support Ship from a real director. The harness player boosts H x 700 px/s for 1.0 s (H perpendicular to player -> pair)
## once the encounter is engaged and then HOLDS STILL for the rest of the run; the support is killed 0.5 s after the boost ends. Stops at the
## LEAD's first non-breach RUN_IN latch after the kill (or at 60 s).
func _regroup_fighter_run(comms: bool) -> Dictionary:
	var pair = PAIR.make(self, 0, comms, true)
	var squad: SquadController = pair.fighters[0].squad
	var lead := 0 if squad.role_of(pair.fighters[0]) == R.LEAD else 1
	var mate_role: int = squad.role_of(pair.fighters[1 - lead])
	var out := {"lead": lead, "mate_role": mate_role, "kill_t": -1.0, "lc_at_kill": -1, "kind_at_kill": -2, "flown_at_kill": 0,
		"regroup_next_tick": false, "mate_regroup_next_tick": false, "kept_in_regroup": true, "kept_in_reengage": true, "regroup_ticks": 0,
		"reengage_ticks": 0, "latch": {}, "support_regrouped": false}
	var boost_start := -1.0
	var h := Vector2.UP
	var killed := false
	var after_kill := 0
	while pair.t < 60.0:
		var v := Vector2.ZERO
		if boost_start < 0.0 and pair.t >= BOOST_AT and pair.encounter.engaged():
			boost_start = pair.t
			var to_pair: Vector2 = pair.centroid() - pair.player.global_position
			h = to_pair.normalized().rotated(PI / 2.0) if to_pair.length() > 1.0 else Vector2.UP
		if boost_start >= 0.0 and pair.t < boost_start + 1.0 - 1e-6:
			v = h * 700.0
		pair.step(v)
		if not killed and boost_start >= 0.0 and pair.t >= boost_start + 1.5 - 1e-6:
			killed = true
			var b: FighterBrain = pair.brain(lead)
			out.kill_t = pair.t
			out.lc_at_kill = pair.lifecycle(lead)
			out.kind_at_kill = b._reaction_kind
			out.flown_at_kill = b.reactions_flown
			_kill(pair.others[0])
			continue
		if not killed:
			continue
		after_kill += 1
		var lc_lead: int = pair.lifecycle(lead)
		var b: FighterBrain = pair.brain(lead)
		if after_kill == 1:
			out.regroup_next_tick = lc_lead == REGROUP_LC
			out.mate_regroup_next_tick = pair.lifecycle(1 - lead) == REGROUP_LC
		if lc_lead == REGROUP_LC:
			out.regroup_ticks += 1
			out.kept_in_regroup = out.kept_in_regroup and b._reaction_kind >= 0
		elif lc_lead == AnchorIdle.Lifecycle.REENGAGE:
			out.reengage_ticks += 1
			out.kept_in_reengage = out.kept_in_reengage and b._reaction_kind >= 0
		var c: Array = (pair.traces[lead].latches as Array).filter(func(l: Dictionary) -> bool: return l.t > out.kill_t and not l.breach)
		if not c.is_empty():
			out.latch = c[0]
			break
	pair.free_world()
	return out


func test_a_regrouping_lead_keeps_its_reaction_and_flies_it_after_reengage() -> void:
	var on := _regroup_fighter_run(true)
	assert_true(on.lc_at_kill in ENGAGED_LCS, "precondition: the LEAD is not searching when the support dies (is %d)" % on.lc_at_kill)
	assert_gte(on.kind_at_kill, 0, "precondition: the LEAD holds an unspent reaction when the support dies")
	assert_true(on.regroup_next_tick, "the LEAD is REGROUPING on the next tick")
	assert_true(on.mate_regroup_next_tick, "so is its mate")
	assert_between(on.regroup_ticks, REGROUP_TICKS - 2, REGROUP_TICKS + 2, "for 2.5 s")
	assert_true(on.kept_in_regroup, "_reaction_kind is kept through the regroup (lifecycle() is not RETURNING)")
	assert_gt(on.reengage_ticks, 0, "REENGAGE followed")
	assert_true(on.kept_in_reengage, "and through the REENGAGE")
	assert_false((on.latch as Dictionary).is_empty(), "the LEAD flew a non-breach latch")
	if (on.latch as Dictionary).is_empty():
		return
	var opposite: int = K.FLANK_RIGHT if on.mate_role == R.FLANK_LEFT else K.FLANK_LEFT
	assert_eq(on.latch.kind, opposite, "it flies the flank opposite its mate")
	assert_eq(on.latch.flown, on.flown_at_kill + 1, "reactions_flown +1")


func test_the_comms_off_control_flies_frontal_and_never_regroups() -> void:
	var off := _regroup_fighter_run(false)
	assert_true(off.lc_at_kill in ENGAGED_LCS, "precondition: the LEAD is not searching when the support dies (is %d)" % off.lc_at_kill)
	assert_eq(off.regroup_ticks, 0, "no regroup")
	assert_false(off.regroup_next_tick)
	assert_false((off.latch as Dictionary).is_empty(), "the LEAD flew a non-breach latch")
	if not (off.latch as Dictionary).is_empty():
		assert_eq(off.latch.kind, K.FRONTAL, "control: FRONTAL")
