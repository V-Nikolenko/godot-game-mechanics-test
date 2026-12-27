## The Carrier's boss ladder `screen` -> `underway` -> `core_exposed` -> `overload` (docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.5, §4.4; Phase 18 t5, task plan
## docs/plans/cmy1juvpr01pgpk2xu3ghukoh/3-plan.md; `overload` with its exhaust: t10, docs/plans/cmy1juvq601q0pk2xbat7tq2b/3-plan.md, its ram in test_carrier_ram.gd).
## Intent tests.
##
## Hand-ticked at 1/60 (`_tick`, the `test_carrier.gd` driver) in both harnesses; the route rows fly a real `WaveManager` spawn through its follower; one row
## runs on real physics at the 16x clock with the carriers' own physics off, so a bullet meets the authored geometry.
##
## Frame: the art is nose-down, so the nose is local +y, port (the hull's left) local +x, the stern local -y.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const SCENE: PackedScene = preload("res://assault/scenes/enemies/carrier/carrier.tscn")
const SHIPPED: CarrierConfig = preload("res://assault/scenes/enemies/carrier/carrier_config.tres")  # read only
const BULLET_SCENE: PackedScene = preload("res://assault/scenes/projectiles/bullets/bullet.tscn")
const Phase := CarrierBrain.Phase
const Door := CarrierHangars.Door
const VERY_HARD := EnemyDifficulty.Level.VERY_HARD

const DT := 1.0 / 60.0
const MODES := ["open_space", "assault"]
const OUTER := ["EnginePort", "EngineStarboard", "GunPort", "GunStarboard", "HangarPort", "HangarStarboard"]
const SHIELDED := [&"engine_port", &"engine_starboard", &"hangar_port", &"hangar_starboard"]
const KEYS := {
	BossPhase.Change.MOVEMENT: &"movement", BossPhase.Change.ATTACKS: &"attacks", BossPhase.Change.VULNERABLE: &"vulnerable",
	BossPhase.Change.ARENA: &"arena", BossPhase.Change.REINFORCEMENTS: &"reinforcements", BossPhase.Change.VISUALS: &"visuals",
}
## The keys each rung really changes where it cannot change them all.
const CROSSING_CHANGES := {
	&"underway": [&"attacks", &"vulnerable"],
	&"core_exposed": [&"arena", &"attacks", &"reinforcements", &"visuals", &"vulnerable"],
	&"overload": [&"arena", &"visuals"],
}
const ROUTE_CHANGES := {
	&"underway": [&"attacks", &"vulnerable"],
	&"core_exposed": [&"attacks", &"visuals", &"vulnerable"],
	&"overload": [&"arena", &"visuals"],
}
const BULLET_DAMAGE := 50
const SHOT := 110.0
const QUIET := 1.0e6
## 40 % of the core's 600 HP.
const OVERLOAD_HP := 240
const _SPEEDUP := 16  # tests/README.md -> Gate time rule 1

var _root: Node
var _saved: Array = []


func after_each() -> void:
	if not _saved.is_empty():
		Engine.time_scale = _saved[0]
		Engine.physics_ticks_per_second = _saved[1]
		Engine.max_physics_steps_per_frame = _saved[2]
		_saved.clear()
	_root = null


func _scale_clock() -> void:
	_saved = [Engine.time_scale, Engine.physics_ticks_per_second, Engine.max_physics_steps_per_frame]
	Engine.time_scale = _saved[0] * _SPEEDUP
	Engine.physics_ticks_per_second = _saved[1] * _SPEEDUP
	Engine.max_physics_steps_per_frame = _saved[2] * _SPEEDUP


# ── Helpers ──────────────────────────────────────────────────────────────────────────────────────

func _world(mode: String):
	if _root != null and is_instance_valid(_root) and _root.is_inside_tree():
		_root.get_parent().remove_child(_root)  # its player and camera leave their groups; it is still freed with the test
	var h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	_root = h.root
	h.player.global_position = Vector2(640.0, 620.0) if h.is_assault else Vector2.ZERO
	return h


## A hand-ticked, engaged carrier whose hangars stay quiet and empty unless [param props] says otherwise.
func _spawn(h, pos: Vector2, props: Dictionary = {}) -> Carrier:
	var c := SCENE.instantiate() as Carrier
	_brain(c).start_engaged = true
	c.config.first_launch_delay = QUIET
	c.config.launch_count = 0
	c.config.assault_launch_count = 0
	for key in props:
		c.config.set(key, props[key])
	c.global_position = pos
	h.root.add_child(c)
	c.set_physics_process(false)
	return c


func _tick(c: Carrier) -> void:
	var before := c.global_position
	c._physics_process(DT)
	c.global_position = before + c.velocity * DT


func _brain(c: Carrier) -> CarrierBrain:
	return c.get_node("Brain") as CarrierBrain


func _part(c: Node, part_name: String) -> EnemyModule:
	return c.get_node("Modules/" + part_name) as EnemyModule


func _wreck(c: Carrier, part_names: Array) -> void:
	for part_name in part_names:
		_part(c, part_name).destroy()


## Every rung [param c] enters from now on.
func _rungs(c: Carrier) -> Array[StringName]:
	var out: Array[StringName] = []
	c.phase_driver().phase_entered.connect(func(_i: int, id: StringName) -> void: out.append(id))
	return out


func _changed(before: Dictionary, after: Dictionary) -> Array:
	var out: Array = after.keys().filter(func(k: StringName) -> bool: return before[k] != after[k])
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


## The §25 rule on one real step: what is wrong with the change from [param before] to [param after] when [param want] keys should have moved.
func _step_errors(want: Array, before: Dictionary, after: Dictionary) -> Array:
	var errors: Array = []
	var changed := _changed(before, after)
	if changed.size() < 2:
		errors.append("only %d aspect(s) changed: %s" % [changed.size(), changed])
	if changed != want:
		errors.append("changed %s, wanted %s" % [changed, want])
	return errors


func _declared(phase: BossPhase) -> Array:
	var out: Array = KEYS.keys().filter(func(bit: int) -> bool: return phase.changes & bit != 0).map(func(bit: int) -> StringName: return KEYS[bit])
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


# ══ 1. The ladder ═══════════════════════════════════════════════════════════════════════════════

func test_the_ladder_takes_its_thresholds_from_the_config() -> void:
	var expected := {"screen_speed_factor": 0.5, "underway_count": 2, "underway_battery_factor": 0.85, "shield_capacity": 90, "shield_regen_delay": 3.0,
		"shield_regen_seconds": 2.0, "shield_reboot_seconds": 5.0, "shield_pad": 8.0}
	for key in expected:
		assert_eq(SHIPPED.get(key), expected[key], "carrier_config.tres %s" % key)
	var h = _world("open_space")
	var c := _spawn(h, Vector2(0.0, -775.0))
	var d := c.phase_driver()
	assert_eq(d.phases.map(func(p: BossPhase) -> StringName: return p.phase_id), [&"screen", &"underway", &"core_exposed", &"overload"])
	assert_eq([d.phase(1).count, d.phase(2).count], [2, 3])
	assert_eq(d.current_id(), &"screen", "entered in _ready()")

	var early := _spawn(h, Vector2(600.0, -775.0), {"underway_count": 1, "core_exposure_count": 4})
	var rungs := _rungs(early)
	_wreck(early, ["GunPort"])
	assert_eq(rungs, [&"underway"] as Array[StringName], "a private underway_count of 1")
	_wreck(early, ["GunStarboard", "EnginePort"])
	assert_false(early.is_core_exposed(), "a private core_exposure_count of 4: three losses are not enough")
	_wreck(early, ["EngineStarboard"])
	assert_true(early.is_core_exposed())
	var fresh := SCENE.instantiate() as Carrier
	assert_eq([fresh.phase_driver().phase(1).count, fresh.phase_driver().phase(2).count], [2, 3], "the scene's shared phases were never written")
	fresh.free()


## Every pair of outer parts enters `underway`, and any third part opens the core.
func test_any_two_outer_parts_get_it_underway_and_the_third_opens_the_core() -> void:
	var h = _world("open_space")
	for i in OUTER.size():
		for j in range(i + 1, OUTER.size()):
			var c := _spawn(h, Vector2(0.0, -775.0))
			var rungs := _rungs(c)
			var opened := [0]
			c.core_exposed.connect(func() -> void: opened[0] += 1)
			_wreck(c, [OUTER[i]])
			assert_eq(rungs.size(), 0, "%s alone enters nothing" % OUTER[i])
			_wreck(c, [OUTER[j]])
			assert_eq(rungs, [&"underway"] as Array[StringName], "%s + %s" % [OUTER[i], OUTER[j]])
			assert_false(c.is_core_exposed())
			var third: String = OUTER.filter(func(n: String) -> bool: return n != OUTER[i] and n != OUTER[j])[(i + j) % 4]
			_wreck(c, [third])
			assert_eq(rungs, [&"underway", &"core_exposed"] as Array[StringName], "%s + %s + %s" % [OUTER[i], OUTER[j], third])
			assert_true(c.is_core_exposed(), "exposed in the call")
			assert_false(_part(c, "Core").is_vulnerable(), "unplated only deferred")
			assert_eq(opened[0], 1, "core_exposed once")
			c.free()


func test_two_parts_in_one_call_enter_both_rungs_in_order_and_a_dying_carrier_enters_none(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var c := _spawn(h, Vector2(640.0, 100.0))
	_wreck(c, ["GunPort"])
	_tick(c)
	var rungs := _rungs(c)
	_wreck(c, ["EnginePort", "HangarPort"])  # one tick, no tick between them
	assert_eq(rungs, [&"underway", &"core_exposed"] as Array[StringName], mode)
	assert_true(c.part_shield().is_exposed(), "%s: the bubbles went with the first of them" % mode)
	for mount in c.battery_mounts():
		assert_almost_eq(mount.cooldown_seconds, 2.2 * SHIPPED.panic_battery_factor, 1e-4, "%s: x 0.7 of the original, not on top of 0.85" % mode)

	var dying := _spawn(h, Vector2(640.0, 400.0))
	_wreck(dying, ["GunPort", "GunStarboard"])
	var before := dying.phase_snapshot()
	_part(dying, "Core").destroy()
	_wreck(dying, ["EnginePort"])
	assert_true(dying.is_dying())
	assert_false(dying.is_core_exposed(), "%s: a wreck opens no core" % mode)
	assert_eq(dying.phase_snapshot(), before, "%s: and takes no phase" % mode)


# ══ 2. §25 ══════════════════════════════════════════════════════════════════════════════════════

func test_each_rung_changes_its_aspects_in_the_hub_and_in_the_crossing(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var c := _spawn(h, Vector2(640.0, 100.0) if h.is_assault else Vector2(0.0, -775.0))
	var fresh := c.phase_snapshot()
	assert_eq(fresh.keys(), [&"movement", &"attacks", &"vulnerable", &"arena", &"reinforcements", &"visuals"], "%s: the six keys" % mode)
	_tick(c)
	assert_eq(c.phase_snapshot(), fresh, "%s: the first tick changes nothing" % mode)
	_wreck(c, ["EnginePort"])
	_tick(c)
	assert_eq(c.phase_snapshot(), fresh, "%s: boundary: one lost part is no phase, not even an engine" % mode)
	var before := fresh
	for step in [["HangarPort", 1], ["GunPort", 2], ["Core", 3]]:
		if step[0] == "Core":
			_part(c, "Core").health.set_health(OVERLOAD_HP)
		else:
			_wreck(c, [step[0]])
		var phase := c.phase_driver().phase(step[1])
		var after := c.phase_snapshot()
		assert_eq(c.phase_driver().current_id(), phase.phase_id)
		var want: Array = CROSSING_CHANGES[phase.phase_id] if h.is_assault else _declared(phase)
		assert_eq(_step_errors(want, before, after), [], "%s: %s" % [mode, phase.phase_id])
		for i in 90:  # doors, strobes and PANIC run: cycles inside a phase, not changes of it
			_tick(c)
		assert_eq(c.phase_snapshot(), after, "%s: %s: steady inside the phase" % [mode, phase.phase_id])
		before = after
	# The checker can fail: a one-aspect step, and one more aspect than wanted.
	var weak := before.duplicate(true)
	weak[&"attacks"] = [0.5, true]
	assert_eq(_step_errors([&"attacks"], before, weak).size(), 1, "a single change is rejected")
	assert_eq(_step_errors([&"attacks", &"visuals"], before, weak).size(), 2, "and so is a declared change that did not happen")


func _route_carrier(wm: WaveManager, at: Vector2) -> Carrier:
	var r := EnemyRoute.new()
	r.curve = Curve2D.new()
	r.curve.add_point(at)
	r.curve.add_point(at + Vector2(0.0, 300.0))
	r.speed = 40.0
	var c := wm.spawn_now({"ship": {"scene": SCENE}, "route": r, "rng_seed": 7171}) as Carrier
	(c.get_node("RouteFollower") as RouteFollower).set_physics_process(false)
	return c


func test_on_a_route_each_rung_changes_the_fight_but_not_the_flight() -> void:
	var h = _world("assault")
	(h.root.get_node("ArenaCamera") as ArenaCamera).set_physics_process(false)
	var wm := WaveManager.new()
	wm.enemy_container = h.root
	h.root.add_child(wm)
	wm.set_physics_process(false)
	var c := _route_carrier(wm, Vector2(400.0, 150.0))
	var twin := _route_carrier(wm, Vector2(400.0, 150.0))  # never damaged
	var doors := [0]
	c.hangars().door_changed.connect(func(_id: StringName, _d: int) -> void: doors[0] += 1)
	var before := c.phase_snapshot()
	var rung := {30: ["EnginePort", "HangarPort"], 90: ["GunPort"], 140: []}
	var apart := 0.0
	for i in 200:
		for k: Carrier in [c, twin]:
			(k.get_node("RouteFollower") as RouteFollower)._physics_process(DT)
		apart = maxf(apart, c.global_position.distance_to(twin.global_position) + absf(c.rotation - twin.rotation))
		if i == 1:
			assert_true(c.is_ai_suspended(), "precondition: the brain is suspended")
			assert_eq(c.phase_snapshot(), before, "the first tick changes nothing")
		if rung.has(i):
			_wreck(c, rung[i])
			if i == 140:
				_part(c, "Core").health.set_health(OVERLOAD_HP)
			var id := c.phase_driver().current_id()
			assert_eq(id, {30: &"underway", 90: &"core_exposed", 140: &"overload"}[i])
			var after := c.phase_snapshot()
			assert_eq(_step_errors(ROUTE_CHANGES[id], before, after), [], "route: %s" % id)
			before = after
			assert_eq(c.part_shield().shields().size(), 0, "%s: the bubbles are gone" % id)
			var factor := SHIPPED.underway_battery_factor if i == 30 else SHIPPED.panic_battery_factor
			assert_almost_eq(c.battery_mounts()[1].cooldown_seconds, 2.2 * factor, 1e-4, "%s: the batteries cool down faster" % id)
	assert_gt(c.global_position.y, 250.0, "precondition: it flew")
	assert_eq(apart, 0.0, "damage never moves a route ship")
	assert_eq(doors[0], 0, "and launches nothing nobody cued")
	await get_tree().process_frame
	assert_true(_part(c, "Core").is_vulnerable(), "the core is open")
	assert_eq(_part(c, "Core").sprite.texture, c.core_open_texture, "and shows it")


# ══ 3. The part shields ═════════════════════════════════════════════════════════════════════════

func test_bubbles_sit_on_engines_and_hangars_until_underway(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var c := _spawn(h, Vector2(640.0, 100.0))
	var sector := c.part_shield()
	assert_eq(sector.protected_ids(), SHIELDED, mode)
	assert_null(sector.generator(), "%s: no generator" % mode)
	for part in c.modular_hull().modules():
		assert_eq(part.hurt_box.has_absorber(), SHIELDED.has(part.module_id), "%s: %s" % [mode, part.module_id])
	assert_false((c.get_node("HurtBox") as HurtBox).has_absorber(), "%s: never the hull" % mode)
	var bubble := sector.shield_of(&"engine_port")
	assert_eq([bubble.capacity, bubble.regen_delay, bubble.regen_seconds, bubble.reboot_seconds], [90, 3.0, 2.0, 5.0], "%s: the config's numbers" % mode)
	assert_almost_eq(bubble.radius, Vector2(48.0, 48.0).length() * 0.5 + 8.0, 0.01, mode)

	# A shielded engine can still be killed first; its bubble alone goes.
	_wreck(c, ["EnginePort"])
	assert_eq(sector.shields().size(), 3, "%s: the others keep theirs" % mode)
	var in_the_call: Array = []
	_part(c, "GunPort").destroyed.connect(func(_m: EnemyModule) -> void:
		in_the_call.append([sector.shields().size(), _part(c, "EngineStarboard").hurt_box.has_absorber(), _part(c, "HangarPort").hurt_box.has_absorber()]))
	_wreck(c, ["GunPort"])
	assert_eq(in_the_call, [[0, false, false]], "%s: every bubble is gone in the call that enters underway" % mode)
	await get_tree().process_frame
	for i in 600:
		_tick(c)
		if h.is_assault:
			c.global_position.y = 100.0  # the crossing would end the row
	for part in c.modular_hull().modules():
		assert_false(part.hurt_box.has_absorber(), "%s: %s: none comes back in 10 s" % [mode, part.module_id])
		assert_eq(part.find_children("*", "EnemyShield", false, false).size(), 0, "%s: %s: none is drawn" % [mode, part.module_id])


## A real player bullet from astern at [param target], its range ending 40 px past it.
func _shoot(target: Vector2) -> Dictionary:
	var b := BULLET_SCENE.instantiate() as Bullet
	b.get_node("VisibleOnScreenNotifier2D").free()
	b.range_px = SHOT + 40.0
	var rec := {"done": false, "consumed": false}
	b.expired.connect(func() -> void:
		rec["done"] = true
		rec["consumed"] = b._traveled < b.range_px)
	b.expired.connect(b.queue_free)
	_root.add_child(b)
	b.global_position = target + Vector2.UP * SHOT
	b.rotation = Vector2.UP.angle_to(Vector2.DOWN)
	return rec


func test_bullets_spend_the_bubble_before_the_engine() -> void:
	_scale_clock()
	var h = _world("open_space")
	var a := _spawn(h, Vector2(300.0, 400.0))
	var b := _spawn(h, Vector2(900.0, 400.0))
	_wreck(b, ["HangarPort", "HangarStarboard"])  # underway: its engines are bare
	var engine_a := _part(a, "EnginePort")
	var engine_b := _part(b, "EnginePort")
	var bubble := a.part_shield().shield_of(&"engine_port")
	# [the bubble's points, engine A, engine B] after each round; the second hit breaks the bubble and is absorbed whole.
	for want in [[40, 180, 130], [0, 180, 80], [0, 130, 30]]:
		var shots := [_shoot(engine_a.global_position), _shoot(engine_b.global_position)]
		for i in 30:
			await get_tree().physics_frame
			if shots[0]["done"] and shots[1]["done"]:
				break
		assert_true(shots[0]["consumed"] and shots[1]["consumed"], "both bullets are spent")
		assert_eq([bubble.points(), engine_a.health.current_health, engine_b.health.current_health], want, "bubble, shielded engine, bare engine")


# ══ 4. Speed ════════════════════════════════════════════════════════════════════════════════════

## The speed [param c] settles at within 3 s with the player held [param off] px below it.
func _settled(h, c: Carrier, off: float) -> float:
	for i in 180:
		h.player.global_position = c.global_position + Vector2(0.0, off)
		_tick(c)
	return c.velocity.length()


func test_the_screen_phase_is_slow_inside_the_band_only() -> void:
	# [parts lost, player distance, settled speed]: 400 px is closer than the band, so it backs away; 1200 px is beyond it, so it closes in.
	for row in [[[], 400.0, 35.0], [[], 1200.0, 70.0], [[], 775.0, 0.0], [["EnginePort"], 400.0, 28.0],
			[["HangarPort", "HangarStarboard"], 400.0, 70.0], [["HangarPort", "HangarStarboard"], 775.0, 0.0], [["HangarPort", "EnginePort"], 400.0, 56.0],
			[["HangarPort", "HangarStarboard", "GunPort"], 400.0, 70.0]]:
		var h = _world("open_space")
		var c := _spawn(h, Vector2(0.0, -775.0))
		_wreck(c, row[0])
		assert_almost_eq(_settled(h, c, row[1]), row[2], 0.1, "%s lost, the player %d px off" % [row[0], row[1]])
	# Both rungs in one call while it creeps: PANIC runs at full speed, the slow cap does not stick.
	var hw = _world("open_space")
	var rushed := _spawn(hw, Vector2(0.0, -775.0))
	_wreck(rushed, ["HangarPort"])
	assert_almost_eq(_settled(hw, rushed, 400.0), 35.0, 0.1, "precondition: slow")
	_wreck(rushed, ["HangarStarboard", "GunPort"])
	assert_almost_eq(_settled(hw, rushed, 400.0), 70.0, 0.1, "PANIC from the slow screen")
	# The band's edge, on a hull called back by its leash (inside the band it has no other reason to move).
	for row in [[950.0, 35.0], [951.0, 70.0]]:
		var h = _world("open_space")
		var c := _spawn(h, Vector2(0.0, -row[0]))
		_brain(c).patrol_anchor = Vector2(0.0, -row[0] - SHIPPED.leash_radius - 200.0)
		_tick(c)
		assert_gt(c.velocity.length(), 0.0, "precondition: the leash calls it back")
		assert_eq((c.get_node("EnemyMover") as EnemyMover).max_speed, row[1], "the player at %d px" % row[0])


func test_the_crossing_keeps_its_speed_in_every_rung() -> void:
	var h = _world("assault")
	var c := _spawn(h, Vector2(640.0, -100.0))
	var worst := 0.0
	var losses := {60: "HangarPort", 120: "GunPort", 180: "EnginePort", 240: "EngineStarboard"}
	for i in 330:
		if losses.has(i):
			_wreck(c, [losses[i]])
		var y := c.global_position.y
		_tick(c)
		worst = maxf(worst, absf((c.global_position.y - y) / DT - 90.0))
	assert_eq(c.phase_driver().current_id(), &"core_exposed", "precondition: every rung was entered")
	assert_lte(worst, 0.01, "90 px/s down on every tick")


# ══ 5. Weapons ══════════════════════════════════════════════════════════════════════════════════

## The player stands 460 px off the pinned hull, 45 degrees off the port bow: inside the port battery's arc, beyond the bank's minimum range.
func test_the_bank_waits_for_the_open_core_and_the_batteries_quicken_with_every_rung(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var at := Vector2(500.0, 200.0) if h.is_assault else Vector2.ZERO
	var c := _spawn(h, at)
	var gun: TurretMount = c.battery_mounts()[0]
	var clock := [0]
	var began := [-1]
	var pauses: Array = []
	var rockets := [0]
	c.missile_mount().round_fired.connect(func(_p: Node2D) -> void: rockets[0] += 1)
	gun.phase_changed.connect(func(p: int) -> void:
		if p == TurretMount.Phase.COOLDOWN:
			began[0] = clock[0]
		elif began[0] >= 0:
			pauses.append(clock[0] - began[0])
			began[0] = -1)
	for rung in [[[], 2.2, false], [["HangarPort", "HangarStarboard"], 1.87, false], [["EnginePort"], 1.54, true]]:
		_wreck(c, rung[0])
		began[0] = -1  # a pause that began in the last rung keeps its old length
		pauses.clear()
		for mount in c.battery_mounts():
			assert_almost_eq(mount.cooldown_seconds, rung[1], 1e-4, "%s %s: a battery's cooldown" % [mode, c.phase_driver().current_id()])
		for i in 540:  # 9 s: longer than the bank's 7 s cooldown
			clock[0] += 1
			h.player.global_position = at + Vector2.from_angle(PI / 4.0) * 460.0
			_tick(c)
			c.global_position = at
			c.rotation = 0.0
			if rung[2] and rockets[0] > 0 and not pauses.is_empty():
				break
		assert_false(pauses.is_empty(), "%s: precondition: the battery fired and cooled down" % mode)
		if not pauses.is_empty():
			assert_almost_eq(pauses[0] * DT, rung[1], DT * 1.01, "%s %s: the pause it really takes" % [mode, c.phase_driver().current_id()])
		if rung[2]:
			assert_gt(rockets[0], 0, "%s: the bank wakes with the open core" % mode)
		else:
			assert_eq(rockets[0], 0, "%s %s: the bank is held" % [mode, c.phase_driver().current_id()])


func test_the_battery_factors_multiply_the_difficultys_own_cooldown() -> void:
	var h = _world("open_space")
	var c := SCENE.instantiate() as Carrier
	c.difficulty_override = VERY_HARD
	h.root.add_child(c)
	c.set_physics_process(false)
	var own := c.battery_mounts()[0].cooldown_seconds
	assert_lt(own, 2.2, "precondition: Very Hard cools down faster")
	_wreck(c, ["EnginePort", "HangarPort"])
	assert_almost_eq(c.battery_mounts()[0].cooldown_seconds, own * 0.85, 1e-4)
	_wreck(c, ["HangarStarboard"])
	assert_almost_eq(c.battery_mounts()[0].cooldown_seconds, own * 0.7, 1e-4)


# ══ 6. EMP ══════════════════════════════════════════════════════════════════════════════════════

## The driver hears the third loss inside an EMP window, in which the brain is not ticked: the numbers and the core at once, PANIC and one launch after it.
func test_a_core_opened_inside_an_emp_window_panics_after_it() -> void:
	var h = _world("open_space")
	var c := _spawn(h, Vector2(0.0, -775.0), {"launch_count": 1})
	var opened: Array = []
	c.hangars().door_changed.connect(func(id: StringName, d: int) -> void:
		if d == Door.OPENING:
			opened.append(id))
	_tick(c)
	_wreck(c, ["EnginePort", "HangarStarboard"])
	c.apply_emp(1.0, null)
	for i in 30:
		_tick(c)
	_wreck(c, ["EngineStarboard"])
	await get_tree().process_frame
	assert_true(_part(c, "Core").is_vulnerable(), "the core opens inside the window")
	assert_almost_eq(c.battery_mounts()[0].cooldown_seconds, 1.54, 1e-4, "the batteries are set")
	for i in 20:
		_tick(c)
	assert_true(c.is_emp_disrupted(), "precondition: still inside the window")
	assert_ne(_brain(c).phase, Phase.PANIC, "the brain is not ticked")
	assert_eq(opened, [], "no door moves")
	for i in 120:
		_tick(c)
	assert_eq(_brain(c).phase, Phase.PANIC, "PANIC once it is over")
	assert_eq(opened, [&"hangar_port"], "and the live hangar deploys once")


# ── Wreck sparks (§4.12) ─────────────────────────────────────────────────────────────────────────

func test_a_wrecked_gun_sparks_and_an_intact_gun_or_wrecked_engine_does_not(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var c := _spawn(h, Vector2(560.0, 200.0) if h.is_assault else Vector2(0.0, -560.0))
	var hull := c.modular_hull()
	assert_false((hull.module(&"gun_port").get_node("WreckSparks") as WreckSparks).is_running(), "intact")
	hull.module(&"gun_port").destroy()
	hull.module(&"engine_port").destroy()
	assert_true((hull.module(&"gun_port").get_node("WreckSparks") as WreckSparks).is_running(), "the wrecked gun")
	assert_false((hull.module(&"gun_starboard").get_node("WreckSparks") as WreckSparks).is_running(), "the intact gun")
	assert_null(hull.module(&"engine_port").get_node_or_null("WreckSparks"), "an engine never sparks")


# ══ 9. Weapons that wake with the open core (Phase 18 t7, §2.7, §4.6) ═══════════════════════════════

const CORE_LOSSES := ["EnginePort", "HangarPort", "HangarStarboard"]


## Every round or rocket [param mount] releases from now on, as its global direction.
func _shots(mount: TurretMount) -> Array:
	var out: Array = []
	mount.round_fired.connect(func(_p: Node2D) -> void: out.append(Vector2.RIGHT.rotated(mount.global_rotation)))
	return out


func _tick_at(c: Carrier, at: Vector2) -> void:
	_tick(c)
	c.global_position = at
	c.rotation = 0.0


## The player 540 px astern of the pinned hull: inside the stern gun's arc and beyond the bank's minimum range, out of reach of everything else.
func test_the_missiles_and_the_stern_gun_wake_with_the_open_core(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var at := Vector2(640.0, 640.0) if h.is_assault else Vector2.ZERO
	var c := _spawn(h, at)
	var stern := c.stern_mount()
	assert_eq(stern.get_parent().position, Vector2(0.0, -132.0), "%s: the stern slot" % mode)
	assert_eq(stern.traverse_deg, 60.0, "%s: its arc" % mode)
	var rounds := _shots(stern)
	var rockets := _shots(c.missile_mount())
	for step in [[[], false], [["HangarPort", "HangarStarboard"], false], [["EnginePort"], true]]:
		_wreck(c, step[0])
		var id := c.phase_driver().current_id()
		assert_eq(c.phase_snapshot()[&"attacks"][3], step[1], "%s %s: the snapshot's stern entry" % [mode, id])
		assert_eq([_brain(c).weapon_armed(&"dorsal"), _brain(c).weapon_armed(&"stern")], [step[1], step[1]], "%s %s" % [mode, id])
		for i in 240:
			h.player.global_position = at + Vector2.UP * 540.0
			_tick_at(c, at)
			if step[1] and not rounds.is_empty() and not rockets.is_empty():
				break
		if step[1]:
			assert_gt(rounds.size(), 0, "%s %s: the stern gun fires" % [mode, id])
			assert_gt(rockets.size(), 0, "%s %s: the bank fires" % [mode, id])
		else:
			assert_eq([rounds.size(), rockets.size()], [0, 0], "%s %s: both silent" % [mode, id])


func test_the_stern_gun_fires_only_inside_30_degrees_of_the_stern(mode: String = use_parameters(MODES)) -> void:
	for bearing in [0.0, 25.0, -25.0, 35.0, -35.0]:
		var h = _world(mode)
		var at := Vector2(640.0, 640.0) if h.is_assault else Vector2.ZERO
		var c := _spawn(h, at)
		_wreck(c, CORE_LOSSES)
		var stern := c.stern_mount()
		var rounds := _shots(stern)
		var inside := absf(bearing) < 30.0
		for i in 180:
			h.player.global_position = stern.global_position + Vector2.UP.rotated(deg_to_rad(bearing)) * 400.0
			_tick_at(c, at)
			if inside and not rounds.is_empty():
				break
		assert_eq(not rounds.is_empty(), inside, "%s: a player %.0f degrees off the stern" % [mode, bearing])
		for dir: Vector2 in rounds:
			assert_lte(rad_to_deg(absf(Vector2.UP.angle_to(dir))), 30.0 + stern.fire_cone_deg * 0.5 + 0.01, "%s: it leaves astern" % mode)


## It is one of the attacks the gate counts, and an EMP silences it with the rest.
func test_the_stern_gun_shares_the_attack_gate() -> void:
	var h = _world("open_space")
	var c := _spawn(h, Vector2.ZERO, {"max_concurrent_attacks": 0})
	_wreck(c, CORE_LOSSES)
	var rounds := _shots(c.stern_mount())
	h.player.global_position = Vector2.UP * 400.0
	for i in 90:
		_tick_at(c, Vector2.ZERO)
	assert_eq(rounds.size(), 0, "refused by the cap")
	c.config.max_concurrent_attacks = 1
	for i in 90:
		_tick_at(c, Vector2.ZERO)
		if c.stern_mount().phase() == TurretMount.Phase.TELEGRAPH:
			break
	assert_eq(c.stern_mount().phase(), TurretMount.Phase.TELEGRAPH, "precondition")
	assert_eq(_brain(c).committed_attacks(), 1, "it counts")
	c.apply_emp(1.0, null)
	assert_eq(c.stern_mount().phase(), TurretMount.Phase.SCAN, "an EMP drops its telegraph")


func test_a_dead_port_battery_still_leaves_the_port_side_safe_with_the_core_open(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var at := Vector2(500.0, 360.0) if h.is_assault else Vector2.ZERO
	var c := _spawn(h, at)
	_wreck(c, ["GunPort", "HangarPort", "HangarStarboard"])
	assert_true(c.is_core_exposed(), "precondition")
	var logs: Array = []
	for mount: TurretMount in c.battery_mounts() + [c.bow_mount(), c.missile_mount(), c.stern_mount()]:
		logs.append(_shots(mount))
	for i in 420:
		h.player.global_position = at + Vector2.RIGHT * 400.0
		_tick_at(c, at)
		assert_eq(c.side_beam(&"gun_port").phase(), EnemyBeam.Phase.OFF, "%s: no beam out of the dead side" % mode)
	assert_eq(logs.map(func(l: Array) -> int: return l.size()), [0, 0, 0, 0, 0], "%s: nothing reaches the port side" % mode)


## A mount added after Phase 10 never draws from the ship's shared generator: every later draw (a drone's seed) would move.
func test_the_stern_gun_has_its_own_seeded_generator() -> void:
	var h = _world("open_space")
	var c := SCENE.instantiate() as Carrier
	_brain(c).rng_seed = 99
	h.root.add_child(c)
	c.set_physics_process(false)
	assert_eq(c.bow_mount().rng, _brain(c).rng, "control: the older hull mounts share the brain's")
	assert_ne(c.stern_mount().rng, _brain(c).rng)
	assert_eq(c.stern_mount().rng.seed, 99 ^ Carrier.STERN_SEED_SALT)


# ══ 10. The overload (Phase 18 t10, §2.10, §4.8) ════════════════════════════════════════════════════

## [param c] with an open core and both engines alive unless [param losses] says otherwise, at [param hp] core points.
func _open_core(c: Carrier, hp: int = 600, losses: Array = ["HangarPort", "HangarStarboard", "GunPort"]) -> void:
	_wreck(c, losses)
	_part(c, "Core").health.set_health(hp)


func _overlay(c: Carrier) -> Sprite2D:
	return c.get_node("CriticalOverlay") as Sprite2D


func test_the_core_overloads_at_forty_per_cent_and_never_calms_down() -> void:
	assert_eq(SHIPPED.overload_ratio, 0.4)
	var h = _world("open_space")
	var c := _spawn(h, Vector2(0.0, -775.0))
	_open_core(c)
	await get_tree().process_frame  # the core opens deferred
	var core := _part(c, "Core")
	core.hurt_box.received_damage.emit(359)
	assert_eq([core.health.current_health, c.phase_driver().current_id()], [241, &"core_exposed"], "one point above")
	core.hurt_box.received_damage.emit(1)
	assert_eq([core.health.current_health, c.phase_driver().current_id()], [240, &"overload"], "at it")
	core.health.set_health(600)
	_tick(c)
	assert_eq(c.phase_driver().current_id(), &"overload", "a repair does not undo it")
	assert_true(_overlay(c).visible)

	var early := _spawn(h, Vector2(600.0, -775.0), {"overload_ratio": 0.5})
	_open_core(early, 300)
	assert_eq(early.phase_driver().current_id(), &"overload", "a private ratio of 0.5")
	var fresh := SCENE.instantiate() as Carrier
	assert_eq(fresh.phase_driver().phase(3).health_ratio, 0.4, "the scene's shared phase was never written")
	fresh.free()


func test_the_overload_shows_on_the_hull_and_the_core(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var c := _spawn(h, Vector2(640.0, 100.0) if h.is_assault else Vector2(0.0, -775.0))
	var overlay := _overlay(c)
	assert_eq(overlay.texture.resource_path.get_file(), "critical_overlay.png")
	assert_lt(c.get_node("Sprite2D").get_index(), overlay.get_index(), "over the hull")
	assert_lt(overlay.get_index(), c.get_node("Modules").get_index(), "under the parts")
	var light := _part(c, "Core").get_node("Light") as StateLight
	for hp in [600, OVERLOAD_HP]:
		_open_core(c, hp)
		assert_eq(overlay.visible, hp == OVERLOAD_HP, "%s: core at %d" % [mode, hp])
		var seen := {}
		for i in 40:
			_tick(c)
			seen[light.get_state()] = true
		var live: int = StateLight.State.VENTING if hp == OVERLOAD_HP else StateLight.State.ARMED
		var keys := seen.keys()
		keys.sort()
		assert_eq(keys, [StateLight.State.OFF, live], "%s: the core light at %d" % [mode, hp])


## A hazard container for the puffs; without one they are skipped.
func _hazards(h) -> Node2D:
	var box := Node2D.new()
	box.add_to_group(Hazards.CONTAINER_GROUP)
	h.root.add_child(box)
	return box


## Both live engines burn a puff every 48 px once the core is critical; the ship and what is in its owner group take nothing from them.
func test_the_overloaded_engines_burn_a_trail(mode: String = use_parameters(MODES)) -> void:
	assert_eq([SHIPPED.exhaust_spacing, SHIPPED.exhaust_max_live, SHIPPED.exhaust_radius_factor], [48.0, 24, 0.8])
	var h = _world(mode)
	var box := _hazards(h)
	var c := _spawn(h, Vector2(640.0, 0.0) if h.is_assault else Vector2(0.0, -400.0))
	for part_name in ["EnginePort", "EngineStarboard"]:
		assert_eq((_part(c, part_name).get_node("WakePoint") as Node2D).position, Vector2(0.0, -24.0), "%s: the stern edge" % part_name)
	_open_core(c)
	for i in 120:
		_tick(c)
	await get_tree().process_frame
	assert_eq(box.get_child_count(), 0, "%s: none before the overload" % mode)
	_part(c, "Core").health.set_health(OVERLOAD_HP)
	_brain(c)._ram_left = QUIET  # the trail alone
	# Four puffs of each engine: the point's own path, so a turning hull lays them where the engine went.
	var paths := {"EnginePort": 0.0, "EngineStarboard": 0.0}
	var last := {}
	for i in 400:
		_tick(c)
		for part_name: String in paths:
			var at: Vector2 = _part(c, part_name).get_node("WakePoint").global_position
			if last.has(part_name):
				paths[part_name] += at.distance_to(last[part_name])
			last[part_name] = at
		if paths["EnginePort"] > 200.0 and paths["EngineStarboard"] > 200.0:
			break
	await get_tree().process_frame
	var want := int(paths["EnginePort"] / 48.0) + int(paths["EngineStarboard"] / 48.0)
	assert_gte(want, 8, "%s: precondition: it moved" % mode)
	assert_between(box.get_child_count(), want - 2, want + 1, "%s: one puff per 48 px per engine" % mode)
	var puff := box.get_child(0) as EngineWake
	assert_eq(puff.damage_exempt_group, c.owner_group(), "%s: never its own ship or drones" % mode)
	assert_almost_eq(puff.radius, 32.0, 0.01, "%s: 0.8 of a Dreadnought's" % mode)
	# A wreck stops at once.
	_wreck(c, ["EnginePort", "EngineStarboard"])
	var before := box.get_child_count()
	for i in 120:
		_tick(c)
	await get_tree().process_frame
	assert_eq(box.get_child_count(), before, "%s: no engine, no trail" % mode)


## The route ship: the overlay, and the trail both along the route and in the flight out after its end.
func test_on_a_route_the_overload_trails_exhaust_into_the_exit() -> void:
	var h = _world("assault")
	(h.root.get_node("ArenaCamera") as ArenaCamera).set_physics_process(false)
	var box := _hazards(h)
	var wm := WaveManager.new()
	wm.enemy_container = h.root
	h.root.add_child(wm)
	wm.set_physics_process(false)
	var c := _route_carrier(wm, Vector2(400.0, 150.0))
	var f := c.get_node("RouteFollower") as RouteFollower
	var ended := [false]
	f.route_finished.connect(func() -> void: ended[0] = true)
	f._physics_process(DT)
	_open_core(c, OVERLOAD_HP)
	assert_true(_overlay(c).visible, "the overlay")
	for i in 300:
		f._physics_process(DT)
	await get_tree().process_frame
	var on_route := box.get_child_count()
	assert_between(on_route, 8, 9, "40 px/s for 5 s: four puffs an engine")
	assert_false(ended[0], "precondition: still on the route")
	while not ended[0]:
		f._physics_process(DT)
	await get_tree().process_frame
	var at_end := box.get_child_count()
	for i in 90:
		f._physics_process(DT)
	await get_tree().process_frame
	assert_gt(box.get_child_count(), at_end, "and in the flight out")
	assert_true(c.is_ai_suspended(), "the brain never ran")
