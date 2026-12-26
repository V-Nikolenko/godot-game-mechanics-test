## The Carrier's hangars: doors, launches, caps, lost guns, emergency deployment, and what becomes of the children (docs/plans/cmug23oo90029m52wae4clve0/3-plan.md
## §2.8, row names H1-H7; since Phase 18 t2 on the shared `BossReinforcements`: docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.2, §4.2). Intent tests.
##
## Hand-ticked at 1/60 (`_tick`: `_physics_process(dt)`, then the position integrated from the velocity, the `test_carrier.gd` driver), in both
## harnesses unless a row says otherwise; several carriers share one world and one loop where a row compares scenarios. The launched children are
## real nodes in the tree, but a hand-ticked loop runs inside one frame, so they neither move nor fire while it runs.
## Placement. Assault: inside the view at y 60, so the view is entered on the first tick. Open Space: engaged, on the 775 px circle round the still
## player at the origin, rotated so the port side (local +x) faces the player: that is the brain's own `desired_nose()` (no turn), inside the
## 600-950 px band (no movement) and beyond the 340 px pulse trigger (no ring). H2 runs on real physics at the 16x clock.
##
## Frame: the art is nose-down, so the nose is local +y, port (the hull's left) local +x, the stern local -y.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const SCENE: PackedScene = preload("res://assault/scenes/enemies/carrier/carrier.tscn")
const SHIPPED: CarrierConfig = preload("res://assault/scenes/enemies/carrier/carrier_config.tres")  # read only
const BULLET_SCENE: PackedScene = preload("res://assault/scenes/projectiles/bullets/bullet.tscn")
const FIXTURE_ENEMY: PackedScene = preload("res://tests/helpers/fixture_enemy.tscn")
const Door := CarrierHangars.Door
const Swarm := SwarmDroneBrain.Phase
const DRONE_SCENE: PackedScene = preload("res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn")
const RingPhase := EnergyRing.Phase

const DT := 1.0 / 60.0
const MODES := ["open_space", "assault"]
const PORT := &"hangar_port"
const STARBOARD := &"hangar_starboard"
const ASSAULT_PLAYER := Vector2(640.0, 620.0)
const ASSAULT_Y := 60.0
const RING_RADIUS := 775.0
const BULLET_DAMAGE := 50
const VICTIM_RADIUS := 14.0
const VICTIM_HP := 1000
## A control victim sits this much further out than the child it guards (px).
const CONTROL_OUT := 20.0
## The drone screen (Phase 19 §2.15): the first guarding drone's point is this far from the carrier's centre on the line to the player (px) ...
const GUARD_DIST := 230.0
## ... and the next ones step this far across the line: 0, +28, -28, +56, ...
const GUARD_SPACING := 28.0
## The screen rows' carrier: the port hangar launches almost at once and shuts again; the starboard hangar's Fighters never come.
const SCREEN_PROPS := {"first_launch_delay": 0.05, "door_open_seconds": 0.05, "door_hold_seconds": 0.1, "starboard_launch_delay": 1.0e6}
## H7: the starboard hangar's delay after the port on that row's private config (s).
const STARBOARD_SOON := 0.5
## No child or control may sit within half a gap plus this of a gap when the band arrives (degrees; the round-2 fix-check note).
const GAP_MARGIN_DEG := 10.0
const _SPEEDUP := 16  # tests/README.md -> Gate time rule 1

var _roots: Array[Node] = []
var _saved_time_scale: float = 1.0
var _saved_ticks: int = 60
var _saved_max_steps: int = 8
var _clock_scaled: bool = false


func after_each() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.NORMAL)
	_restore_clock()
	_roots.clear()


func _scale_clock() -> void:
	if _clock_scaled:
		return
	_saved_time_scale = Engine.time_scale
	_saved_ticks = Engine.physics_ticks_per_second
	_saved_max_steps = Engine.max_physics_steps_per_frame
	_clock_scaled = true
	Engine.physics_ticks_per_second = _saved_ticks * _SPEEDUP
	Engine.max_physics_steps_per_frame = _saved_max_steps * _SPEEDUP
	Engine.time_scale = _saved_time_scale * _SPEEDUP


func _restore_clock() -> void:
	if not _clock_scaled:
		return
	_clock_scaled = false
	Engine.time_scale = _saved_time_scale
	Engine.physics_ticks_per_second = _saved_ticks
	Engine.max_physics_steps_per_frame = _saved_max_steps


# ── Helpers ──────────────────────────────────────────────────────────────────────────────────────

func _world(mode: String):
	var h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	_roots.append(h.root)
	h.player.global_position = ASSAULT_PLAYER if h.is_assault else Vector2.ZERO
	return h


## A carrier: Assault at x [param slot] (px) and y 60; Open Space on the 775 px circle at bearing [param slot] (degrees) from the player, its port
## side to the player. Hand-ticked unless [param physics]. [param props] are written on its private config before it enters the tree.
func _spawn(h, slot: float, props: Dictionary = {}, physics: bool = false) -> Carrier:
	var c := SCENE.instantiate() as Carrier
	(c.get_node("Brain") as CarrierBrain).start_engaged = true
	for key in props:
		c.config.set(key, props[key])
	if h.is_assault:
		c.global_position = Vector2(slot, ASSAULT_Y)
	else:
		var at := Vector2.from_angle(deg_to_rad(slot)) * RING_RADIUS
		c.global_position = at
		c.rotation = (h.player.global_position - at).angle()
	h.root.add_child(c)
	c.set_physics_process(physics)
	return c


func _tick(c: Carrier) -> void:
	if not is_instance_valid(c) or c.is_queued_for_deletion():
		return
	var before := c.global_position
	c._physics_process(DT)
	c.global_position = before + c.velocity * DT


## The time (s) at the end of tick [param i] (0-based).
func _t(i: int) -> float:
	return float(i + 1) * DT


func _ticks(seconds: float) -> int:
	return int(round(seconds / DT))


func _part(c: Node, part_name: String) -> EnemyModule:
	return c.get_node("Modules/" + part_name) as EnemyModule


func _light(c: Node, part_name: String) -> StateLight:
	return c.get_node("Modules/%s/Light" % part_name) as StateLight


func _doors(c: Node, part_name: String) -> CarrierHangarDoors:
	return c.get_node("Modules/%s/Doors" % part_name) as CarrierHangarDoors


## Every door transition and launch of [param c], stamped with the row's clock (`clock[0]` = the current tick index).
class Log extends RefCounted:
	var doors: Array = []      # [module_id, door, tick]
	var launches: Array = []   # [module_id, count, tick]
	var children: Array = []   # [module_id, child, tick, mouth global position, module global position]


func _log(c: Carrier, clock: Array[int]) -> Log:
	var log := Log.new()
	var hg := c.hangars()
	hg.door_changed.connect(func(id: StringName, d: int) -> void: log.doors.append([id, d, clock[0]]))
	hg.launched.connect(func(id: StringName, out: Array) -> void:
		log.launches.append([id, out.size(), clock[0]])
		var part_name := "HangarPort" if id == PORT else "HangarStarboard"
		var part := _part(c, part_name)
		var mouth := (part.get_node("Bay/Mouth") as Node2D).global_position
		for child in out:
			log.children.append([id, child, clock[0], mouth, part.global_position]))
	return log


## The ticks at which hangar [param id] entered door [param d].
func _door_ticks(log: Log, id: StringName, d: int) -> Array:
	var out: Array = []
	for e in log.doors:
		if e[0] == id and e[1] == d:
			out.append(e[2])
	return out


## [tick, count] of each launch of hangar [param id].
func _launches(log: Log, id: StringName) -> Array:
	var out: Array = []
	for e in log.launches:
		if e[0] == id:
			out.append([e[2], e[1]])
	return out


func _children_total(log: Log) -> int:
	var n := 0
	for e in log.launches:
		n += e[1]
	return n


## Exposes the core by wrecking the three named parts (three outer wrecks = `core_exposure_count`, read from the .tres by every row's precondition).
func _wreck(c: Carrier, part_names: Array) -> void:
	for part_name in part_names:
		_part(c, part_name).destroy()


## Force a hangar open (the test hook) and shoot it to death through its own hurtbox.
func _shoot_down_hangar(c: Carrier, id: StringName, part_name: String) -> void:
	c.hangars().force_open(id)
	var part := _part(c, part_name)
	part.hurt_box.received_damage.emit(part.max_health)


func _near_tick(actual: int, expected_seconds: float) -> bool:
	return absi(actual - (_ticks(expected_seconds) - 1)) <= 1


# ══ Config ══════════════════════════════════════════════════════════════════════════════════════

func test_the_shipped_hangar_numbers() -> void:
	var expected := {
		"hangar_port_scene": "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn",
		"hangar_starboard_scene": "res://assault/scenes/enemies/fighter/fighter.tscn",
		"assault_hangar_scene": "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn",
		"launch_count": 2, "assault_launch_count": 2, "door_open_seconds": 0.8, "door_hold_seconds": 2.0, "launch_period": 9.0,
		"hangar_live_cap": 3, "carrier_live_cap": 6, "first_launch_delay": 3.0, "starboard_launch_delay": 4.0, "launch_boost_speed": 300.0,
		"launch_boost_seconds": 0.4, "guard_seconds": 6.0,
	}
	for key in expected:
		assert_eq(SHIPPED.get(key), expected[key], "carrier_config.tres %s" % key)
	assert_eq(CarrierHangars.Door.keys(), ["CLOSED", "OPENING", "LAUNCH", "OPEN"], "the append-only door order")
	assert_eq(SHIPPED.core_exposure_count, 3, "the exposure count the emergency rows wreck three parts for")


# ══ H1. The door telegraph and the hittable window ══════════════════════════════════════════════

func test_the_doors_open_before_the_children_come_out(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var c := _spawn(h, 640.0 if h.is_assault else 0.0)
	var clock: Array[int] = [0]
	var log := _log(c, clock)
	var port := _part(c, "HangarPort")
	var light := _light(c, "HangarPort")
	var doors := _doors(c, "HangarPort")
	var vulnerable: Array[bool] = []
	var lights: Array[int] = []
	var opens: Array[float] = []
	var lives: Array[int] = []
	for i in _ticks(SHIPPED.first_launch_delay + SHIPPED.door_open_seconds + SHIPPED.door_hold_seconds + 0.5):
		clock[0] = i
		_tick(c)
		vulnerable.append(port.is_vulnerable())
		lights.append(light.get_state())
		opens.append(doors.open_amount)
		lives.append(c.hangars().live_count())
	var opening: Array = _door_ticks(log, PORT, Door.OPENING)
	var closed: Array = _door_ticks(log, PORT, Door.CLOSED)
	var fired: Array = _launches(log, PORT)
	assert_eq(opening.size(), 1, "%s: one port OPENING" % mode)
	assert_eq(fired.size(), 1, "%s: one port launch" % mode)
	assert_eq(closed.size(), 1, "%s: the doors close once" % mode)
	if opening.size() != 1 or fired.size() != 1 or closed.size() != 1:
		return
	var o: int = opening[0]
	var l: int = fired[0][0]
	var cl: int = closed[0]
	assert_eq(log.doors.filter(func(e: Array) -> bool: return e[0] == PORT), [[PORT, Door.OPENING, o], [PORT, Door.LAUNCH, l], [PORT, Door.OPEN, l], [PORT, Door.CLOSED, cl]],
			"%s: every door state is reported once, LAUNCH and OPEN on the launch tick" % mode)
	assert_true(_near_tick(o, SHIPPED.first_launch_delay), "%s: OPENING at first_launch_delay (tick %d)" % [mode, o])
	assert_true(absi(l - o - _ticks(SHIPPED.door_open_seconds)) <= 1, "%s: the children come out door_open_seconds after the doors open (%d -> %d)" % [mode, o, l])
	assert_true(absi(cl - l - _ticks(SHIPPED.door_hold_seconds)) <= 1, "%s: and the doors close door_hold_seconds later (%d -> %d)" % [mode, l, cl])
	assert_eq(fired[0][1], SHIPPED.assault_launch_count if h.is_assault else SHIPPED.launch_count, "%s: two children" % mode)
	assert_eq(lives[o], 0, "%s: no child exists while the doors open" % mode)
	assert_eq(lives[l - 1], 0, "%s: none on the tick before the launch" % mode)
	for i in vulnerable.size():
		var window := i >= o and i < cl
		if vulnerable[i] != window:
			fail_test("%s: tick %d: the port hangar is hittable exactly from OPENING to the end of OPEN (window %d..%d)" % [mode, i, o, cl])
			return
		if (lights[i] == StateLight.State.CHARGING) != window:
			fail_test("%s: tick %d: the hangar light is yellow exactly while the doors are open" % [mode, i])
			return
	assert_eq(opens[o - 1], 0.0, "%s: the doors are shut before" % mode)
	for i in range(o + 1, l):
		if opens[i] <= opens[i - 1]:
			fail_test("%s: the doors slide open through OPENING (tick %d)" % [mode, i])
			return
	assert_eq(opens[l], 1.0, "%s: wide open at the launch" % mode)
	assert_lt(opens[opens.size() - 1], 1.0, "%s: closing again after OPEN" % mode)
	for e in log.children:
		var child: Node2D = e[1]
		assert_lte(child.global_position.distance_to(e[3]), BossReinforcements.ESCORT_SPACING, "%s: a child appears at the port mouth" % mode)
		var mover := child.get_node("EnemyMover") as EnemyMover
		var outward: Vector2 = (e[3] - e[4]).normalized()
		assert_true(mover.is_boosting(), "%s: pushed out by a committed boost" % mode)
		assert_almost_eq(mover._boost_velocity.normalized().dot(outward), 1.0, 1e-3, "%s: outward, away from the hull" % mode)
		assert_almost_eq(mover._boost_velocity.length(), SHIPPED.launch_boost_speed, 1e-3, "%s: at launch_boost_speed" % mode)


# ══ H2. Hittable only while open (real physics) ═════════════════════════════════════════════════

## A real player bullet at [param target] from [param shot] px out along [param from_dir], its range ending [param beyond] px past the target; the
## record's `consumed` is true when it expired on a hit (range left), false at its range (it flew on). The `test_carrier.gd` probe.
func _shoot(target: Vector2, from_dir: Vector2, beyond: float, shot: float) -> Dictionary:
	var b := BULLET_SCENE.instantiate() as Bullet
	var notifier := b.get_node_or_null("VisibleOnScreenNotifier2D")
	if notifier != null:
		b.remove_child(notifier)
		notifier.free()
	b.range_px = shot + beyond
	var rec := {"done": false, "consumed": false}
	b.expired.connect(func() -> void:
		rec["done"] = true
		rec["consumed"] = b._traveled < b.range_px)
	b.expired.connect(b.queue_free)
	_roots[0].add_child(b)
	b.global_position = target + from_dir * shot
	b.rotation = Vector2.UP.angle_to(-from_dir)
	return rec


func _await_until(cond: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await get_tree().physics_frame
	return cond.call()


## One shot at the port hangar from outboard (the carrier's port side), its range ending 40 px past the hangar centre: inside the hangar, short of
## the core and the starboard hangar. Waits for it to end.
func _shot_at_port(c: Carrier) -> Dictionary:
	var port := _part(c, "HangarPort")
	var out := Vector2.RIGHT.rotated(c.rotation)
	var rec := _shoot(port.global_position, out, 40.0, 300.0)
	await _await_until(func() -> bool: return rec["done"], 240)
	return rec


## Since Phase 18 t5 the hangar has a bubble until `underway`: closed, it absorbs nothing (the hangar is armoured); open, it takes the shot first.
func test_a_hangar_takes_a_bullet_only_while_its_doors_are_open() -> void:
	_scale_clock()
	var h = _world("open_space")
	# The private door time leaves room for two shots inside OPENING.
	var c := _spawn(h, 0.0, {"launch_count": 0, "first_launch_delay": 1.0, "door_open_seconds": 2.0}, true)
	var bubble := c.part_shield().shield_of(PORT)
	var port := _part(c, "HangarPort")
	var hg := c.hangars()
	var hp := port.max_health
	await get_tree().physics_frame
	var before: Dictionary = await _shot_at_port(c)
	assert_true(before["done"] and not before["consumed"], "CLOSED: the bullet flies on")
	assert_eq(port.health.current_health, hp, "CLOSED: no damage")
	assert_eq(bubble.points(), SHIPPED.shield_capacity, "CLOSED: nor does its bubble take any")
	assert_true(await _await_until(func() -> bool: return hg.door(PORT) == Door.OPENING, 600), "precondition: the doors open")
	var shielded: Dictionary = await _shot_at_port(c)
	assert_true(shielded["done"] and shielded["consumed"], "OPENING, shielded: the bullet is consumed")
	assert_eq([port.health.current_health, bubble.points()], [hp, SHIPPED.shield_capacity - BULLET_DAMAGE], "OPENING, shielded: the bubble takes it")
	c.part_shield().collapse()
	var opening: Dictionary = await _shot_at_port(c)
	assert_eq(hg.door(PORT), Door.OPENING, "precondition: the shot landed inside OPENING")
	assert_true(opening["done"] and opening["consumed"], "OPENING: the bullet is consumed")
	assert_eq(port.health.current_health, hp - BULLET_DAMAGE, "OPENING: the hangar takes it")
	assert_true(await _await_until(func() -> bool: return hg.door(PORT) == Door.OPEN, 120), "precondition: OPEN")
	var open: Dictionary = await _shot_at_port(c)
	assert_eq(hg.door(PORT), Door.OPEN, "precondition: the shot landed inside OPEN")
	assert_true(open["done"] and open["consumed"], "OPEN: the bullet is consumed")
	assert_eq(port.health.current_health, hp - 2 * BULLET_DAMAGE, "OPEN: the hangar takes it")
	assert_eq(hg.live_count(), 0, "precondition: launch_count 0 put no child on the line")
	assert_true(await _await_until(func() -> bool: return hg.door(PORT) == Door.CLOSED, 240), "precondition: CLOSED again")
	var after: Dictionary = await _shot_at_port(c)
	assert_true(after["done"] and not after["consumed"], "CLOSED again: the bullet flies on")
	assert_eq(port.health.current_health, hp - 2 * BULLET_DAMAGE, "CLOSED again: no damage")


# ══ H3. Open Space: the period and the caps over 60 s ═══════════════════════════════════════════

func test_open_space_launches_on_its_period_under_its_caps() -> void:
	var h = _world("open_space")
	var c := _spawn(h, 0.0)
	var hg := c.hangars()
	var clock: Array[int] = [0]
	var log := _log(c, clock)
	var freed_at := _ticks(30.0) - 1
	var cap_breach := ""
	for i in _ticks(60.0):
		clock[0] = i
		if i == freed_at:
			var kids := hg.children_of(PORT)
			assert_eq(kids.size(), SHIPPED.hangar_live_cap, "precondition: the port hangar holds its cap at 30 s")
			for k in 2:
				kids[k].queue_free()
		_tick(c)
		var p := hg.children_of(PORT).size()
		var s := hg.children_of(STARBOARD).size()
		if cap_breach.is_empty() and (p > SHIPPED.hangar_live_cap or s > SHIPPED.hangar_live_cap or hg.live_count() > SHIPPED.carrier_live_cap):
			cap_breach = "tick %d: %d / %d / %d live" % [i, p, s, hg.live_count()]
	assert_eq(cap_breach, "", "never more than hangar_live_cap per hangar or carrier_live_cap in all")
	for id in [PORT, STARBOARD]:
		var opens := _door_ticks(log, id, Door.OPENING)
		for k in range(1, opens.size()):
			assert_gte(opens[k] - opens[k - 1], _ticks(SHIPPED.launch_period) - 1, "%s: OPENINGs at least launch_period apart" % id)
	var port := _launches(log, PORT)
	var star := _launches(log, STARBOARD)
	var t0 := SHIPPED.first_launch_delay + SHIPPED.door_open_seconds
	assert_eq(port.size(), 3, "port: 3.8 s, 12.8 s, then capped until two of its children go, then 30.8 s: %s" % [port])
	assert_eq(star.size(), 2, "starboard: 7.8 s and 16.8 s, then capped: %s" % [star])
	if port.size() == 3 and star.size() == 2:
		assert_true(_near_tick(port[0][0], t0) and port[0][1] == 2, "port 2 at 3.8 s")
		assert_true(_near_tick(port[1][0], t0 + SHIPPED.launch_period) and port[1][1] == 1, "port 1 at 12.8 s (clamped to its cap)")
		assert_true(absi(port[2][0] - freed_at - _ticks(SHIPPED.door_open_seconds)) <= 1 and port[2][1] == 2, "port 2 again, the tick after two were freed + the telegraph")
		var st := t0 + SHIPPED.starboard_launch_delay
		assert_true(_near_tick(star[0][0], st) and star[0][1] == 2, "starboard 2 at 7.8 s")
		assert_true(_near_tick(star[1][0], st + SHIPPED.launch_period) and star[1][1] == 1, "starboard 1 at 16.8 s")
	# Boundary: a hangar at its cap keeps its doors shut (no OPENING between the 12.0 s one and the free).
	for o in _door_ticks(log, PORT, Door.OPENING):
		assert_false(o > _ticks(SHIPPED.first_launch_delay + SHIPPED.launch_period) and o < freed_at, "the port doors never open while it holds its cap (tick %d)" % o)
	assert_eq(hg.children_of(PORT).size(), 3, "the port hangar ends at its cap")
	assert_eq(hg.live_count(), SHIPPED.carrier_live_cap, "the carrier ends at its cap")


func test_the_carriers_total_cap_holds_below_the_sum_of_its_hangars_caps() -> void:
	var h = _world("open_space")
	var c := _spawn(h, 0.0, {"carrier_live_cap": 3})
	for i in _ticks(20.0):
		_tick(c)
	assert_eq([c.hangars().children_of(PORT).size(), c.hangars().children_of(STARBOARD).size()], [2, 1], "the port's two, then one more of the starboard's")


## The carrier loses the player (Open Space) with the port doors opening: that launch still comes and the doors shut again; the clock stands still.
func test_a_door_cycle_under_way_runs_to_its_end_when_the_schedule_stops() -> void:
	var h = _world("open_space")
	var hg := _spawn(h, 0.0).hangars()
	for i in _ticks(SHIPPED.first_launch_delay) + 5:
		hg.tick(DT, true)
	assert_eq(hg.door(PORT), Door.OPENING, "precondition: the port doors are opening")
	var clock := hg.clock()
	for i in _ticks(SHIPPED.door_open_seconds):
		hg.tick(DT, false)
	assert_eq(hg.door(PORT), Door.OPEN)
	assert_eq(hg.children_of(PORT).size(), SHIPPED.launch_count, "its children come out")
	for i in _ticks(SHIPPED.launch_period * 2.0):
		hg.tick(DT, false)
	assert_eq(hg.door(PORT), Door.CLOSED, "and the doors shut")
	assert_eq([hg.launches(PORT), hg.launches(STARBOARD)], [1, 0], "nothing new opens")
	assert_eq(hg.clock(), clock, "the schedule's clock stands still")


# ══ H4. Open Space: a destroyed hangar stops launching ══════════════════════════════════════════

## The hulls stand 740 px off instead of 775, so the port battery (range 700 px) reaches the player: its rounds prove the ship still fights.
func test_a_destroyed_hangar_never_launches_again_in_open_space() -> void:
	var h = _world("open_space")
	var a := _spawn(h, 0.0)    # HangarPort destroyed at 1.0 s, CLOSED
	var b := _spawn(h, 120.0)  # both destroyed at 1.0 s
	var c := _spawn(h, 240.0)  # HangarPort destroyed at 3.4 s, mid-OPENING
	var cars: Array[Carrier] = [a, b, c]
	var clock: Array[int] = [0]
	var logs: Array = cars.map(func(k: Carrier) -> Log: return _log(k, clock))
	for k in cars:
		k.global_position = k.global_position.normalized() * 740.0
	var rounds: Array = cars.map(func(k: Carrier) -> Array[int]:
		var n: Array[int] = [0]
		k.battery_mounts()[0].round_fired.connect(func(_p: Node2D) -> void: n[0] += 1)
		return n)
	var early := _ticks(1.0) - 1
	var mid := _ticks(3.4) - 1
	var light_lit_after := -1
	for i in _ticks(40.0):
		clock[0] = i
		if i == early:
			_part(a, "HangarPort").destroy()
			_part(b, "HangarPort").destroy()
			_part(b, "HangarStarboard").destroy()
		if i == mid:
			assert_eq(c.hangars().door(PORT), Door.OPENING, "precondition: carrier C's port doors are opening at 3.4 s")
			_part(c, "HangarPort").destroy()
		for k in cars:
			_tick(k)
		if i > mid and light_lit_after < 0 and _light(c, "HangarPort").get_state() != StateLight.State.OFF:
			light_lit_after = i
	# (a) one destroyed while closed.
	assert_gt(logs[0].launches.size(), 0, "A: the starboard hangar still launches")
	for e in logs[0].launches:
		assert_eq(e[0], STARBOARD, "A: every launch came out of the starboard hangar")
	assert_eq(a.hangars().children_of(PORT).size(), 0, "A: no port child")
	# (b) both destroyed.
	assert_eq(logs[1].launches.size(), 0, "B: no launch at all")
	assert_eq(b.hangars().live_count(), 0, "B: no child ever")
	for k in 2:
		var car: Carrier = cars[k]
		assert_eq((car.get_node("Brain") as CarrierBrain).phase, CarrierBrain.Phase.SCREEN, "%s: still screening" % ["A", "B"][k])
		assert_gt(rounds[k][0], 0, "%s: and fighting (the port battery fired)" % ["A", "B"][k])
	# (c) destroyed mid-OPENING.
	assert_eq(_launches(logs[2], PORT).size(), 0, "C: killed mid-OPENING, the port never launches")
	assert_eq(c.hangars().door(PORT), Door.OPENING, "C: its cycle stopped where it was")
	assert_true(_doors(c, "HangarPort").broken and _doors(c, "HangarPort").open_amount == 1.0, "C: its doors hang open, broken")
	assert_eq(light_lit_after, -1, "C: the wreck's light stays OFF on every later tick")
	var star := _launches(logs[2], STARBOARD)
	assert_eq(star.size(), 2, "C: the starboard launches as normal (7.8 s, 16.8 s): %s" % [star])
	if star.size() == 2:
		assert_true(star[0][1] == 2 and star[1][1] == 1, "C: 2 then 1 (its cap)")


# ══ H5. Assault: one launch per hangar, and a destroyed one never launches ══════════════════════

func test_assault_launches_once_per_hangar_and_never_from_a_wreck() -> void:
	var h = _world("assault")
	var a := _spawn(h, 250.0)   # port forced open and shot at 2.0 s
	var b := _spawn(h, 640.0)   # both at 2.0 s
	var c := _spawn(h, 1030.0)  # undisturbed
	var cars: Array[Carrier] = [a, b, c]
	var clock: Array[int] = [0]
	var logs: Array = cars.map(func(k: Carrier) -> Log: return _log(k, clock))
	var at := _ticks(2.0) - 1
	var most := 0
	for i in _ticks(16.0):
		clock[0] = i
		if i == at:
			_shoot_down_hangar(a, PORT, "HangarPort")
			_shoot_down_hangar(b, PORT, "HangarPort")
			_shoot_down_hangar(b, STARBOARD, "HangarStarboard")
		var alive := false
		for k in cars:
			if is_instance_valid(k) and not k.is_queued_for_deletion():
				alive = true
				_tick(k)
		most = maxi(most, _children_total(logs[2]))
		if not alive:
			break
	assert_true(_part(a, "HangarPort").is_destroyed() if is_instance_valid(a) else true, "precondition: A's port hangar was shot down")
	# (a)
	assert_eq(_launches(logs[0], PORT).size(), 0, "A: no port launch at 3.0 s or ever")
	var a_star := _door_ticks(logs[0], STARBOARD, Door.OPENING)
	assert_eq(a_star.size(), 1, "A: the starboard opens once")
	if a_star.size() == 1:
		assert_true(_near_tick(a_star[0], SHIPPED.first_launch_delay + SHIPPED.starboard_launch_delay), "A: at 7.0 s")
	assert_eq(_children_total(logs[0]), SHIPPED.assault_launch_count, "A: 2 children in all")
	# (b)
	assert_eq(logs[1].launches.size(), 0, "B: no child in the whole crossing")
	# (c)
	var cp := _launches(logs[2], PORT)
	var cs := _launches(logs[2], STARBOARD)
	assert_eq(cp.size(), 1, "C: exactly one port launch")
	assert_eq(cs.size(), 1, "C: exactly one starboard launch")
	if cp.size() == 1 and cs.size() == 1:
		assert_true(_near_tick(cp[0][0], SHIPPED.first_launch_delay + SHIPPED.door_open_seconds), "C: port at 3.8 s")
		assert_true(_near_tick(cs[0][0], SHIPPED.first_launch_delay + SHIPPED.starboard_launch_delay + SHIPPED.door_open_seconds), "C: starboard at 7.8 s")
	assert_eq(_children_total(logs[2]), 2 * SHIPPED.assault_launch_count, "C: 4 children")
	assert_eq(most, 2 * SHIPPED.assault_launch_count, "C: never more")
	for e in logs[2].children:
		assert_eq((e[1] as Node).scene_file_path, SHIPPED.assault_hangar_scene, "C: swarm drones only in Assault")


# ══ H4b. A wreck launches nothing, whatever its doors were doing (Phase 18 §4.2) ════════════════

func test_a_wrecked_hangar_launches_nothing_from_any_door_state(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	# Per carrier: the door state its port hangar dies in. "last": closed, with the starboard already a wreck.
	var cases := ["closed", "opening", "queued", "last"]
	var cars: Array[Carrier] = []
	for k in cases.size():
		cars.append(_spawn(h, 160.0 + 320.0 * k if h.is_assault else 90.0 * k))
	var clock: Array[int] = [0]
	var logs: Array = cars.map(func(k: Carrier) -> Log: return _log(k, clock))
	var early := _ticks(1.0) - 1
	var mid := _ticks(3.4) - 1
	for i in _ticks(13.0):
		clock[0] = i
		if i == early:
			_part(cars[0], "HangarPort").destroy()
			_part(cars[3], "HangarStarboard").destroy()
			_part(cars[3], "HangarPort").destroy()
			cars[2].hangars().force_open(PORT)
			assert_eq(cars[2].hangars().launcher().surge(PORT, 2), 2, "%s: precondition: a launch waits behind the open doors" % mode)
		if i == early + 5:
			assert_eq(cars[2].hangars().launcher().pending(PORT), 1, "%s: precondition: still queued" % mode)
			_part(cars[2], "HangarPort").destroy()
		if i == mid:
			assert_eq(cars[1].hangars().door(PORT), Door.OPENING, "%s: precondition: mid-OPENING" % mode)
			_part(cars[1], "HangarPort").destroy()
		if i == mid + 10:
			for c in cars:
				_part(c, "GunPort").destroy()  # the gun beside the wreck: no launch from it either
		for c in cars:
			_tick(c)
	for k in cars.size():
		var who := "%s, port lost while %s" % [mode, cases[k]]
		assert_true(cars[k].hangars().launcher().is_dead(PORT), "%s: the bay is dead" % who)
		assert_eq(_launches(logs[k], PORT).size(), 0, "%s: it never launches" % who)
		assert_eq(cars[k].hangars().children_of(PORT).size(), 0, "%s: no child" % who)
		if cases[k] == "last":
			assert_eq(cars[k].hangars().live_count(), 0, "%s: the carrier launches nothing at all" % who)
		else:
			assert_gt(_launches(logs[k], STARBOARD).size(), 0, "%s: the other hangar still launches" % who)


# ══ H5b. A lost gun makes the hangar on its side launch (Phase 18 §2.2) ═════════════════════════

func test_a_lost_gun_makes_its_sides_hangar_launch_once(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var quiet := {"first_launch_delay": 1.0e6}  # no schedule before the gun's launch
	var a := _spawn(h, 250.0 if h.is_assault else 0.0, quiet)     # the port gun
	var b := _spawn(h, 640.0 if h.is_assault else 120.0, quiet)   # the starboard gun
	var c := _spawn(h, 1030.0 if h.is_assault else 240.0, quiet)  # an engine: no hangar answers it
	var cars: Array[Carrier] = [a, b, c]
	var clock: Array[int] = [0]
	var logs: Array = cars.map(func(k: Carrier) -> Log: return _log(k, clock))
	var at := _ticks(0.5) - 1
	for i in _ticks(6.0 if h.is_assault else SHIPPED.launch_period):  # the launch also restarts the hangar's period: the next opening is at 9.5 s
		clock[0] = i
		if i == at:
			_part(a, "GunPort").destroy()
			_part(b, "GunStarboard").destroy()
			_part(c, "EnginePort").destroy()
		for k in cars:
			_tick(k)
	var kids := SHIPPED.assault_launch_count if h.is_assault else SHIPPED.launch_count
	for row in [[0, PORT, STARBOARD], [1, STARBOARD, PORT]]:
		var log: Log = logs[row[0]]
		assert_eq(_door_ticks(log, row[1], Door.OPENING), [at], "%s: the doors beside the lost gun open at once, once" % mode)
		assert_eq(_launches(log, row[1]), [[at + _ticks(SHIPPED.door_open_seconds), kids]], "%s: one full launch, after the door warning" % mode)
		assert_true(_door_ticks(log, row[2], Door.OPENING).is_empty(), "%s: the other side does not answer" % mode)
	assert_true(logs[2].doors.is_empty(), "%s: an engine is watched by no hangar" % mode)


func test_a_lost_guns_launch_with_no_room_is_skipped() -> void:
	var h = _world("open_space")
	var c := _spawn(h, 0.0, {"hangar_live_cap": 2, "launch_period": 1.0e6})
	var clock: Array[int] = [0]
	var log := _log(c, clock)
	var at := _ticks(6.5) - 1  # the first launch is out (3.8 s) and the doors shut again (5.8 s)
	for i in _ticks(9.0):
		clock[0] = i
		if i == at:
			assert_eq(c.hangars().children_of(PORT).size(), 2, "precondition: the hangar is full")
			_part(c, "GunPort").destroy()
		if i == at + 30:
			c.hangars().children_of(PORT)[0].queue_free()  # room now: the skipped launch does not come back
		_tick(c)
	assert_eq(_door_ticks(log, PORT, Door.OPENING).size(), 1, "the doors never opened for it")
	assert_eq(_launches(log, PORT).size(), 1)
	assert_eq(c.hangars().launcher().pending(PORT), 0, "and nothing is left queued")


# ══ H6. Emergency deployment ════════════════════════════════════════════════════════════════════

## One emergency launch of hangar [param id]: the doors open on tick [param at], [param kids] come out `door_open_seconds` later, and that is all.
func _assert_deployed(log: Log, id: StringName, at: int, kids: int, who: String) -> void:
	assert_eq(_door_ticks(log, id, Door.OPENING), [at], "%s %s: the doors open on the PANIC tick, once" % [who, id])
	assert_eq(_launches(log, id), [[at + _ticks(SHIPPED.door_open_seconds), kids]], "%s %s: one payload, after the door warning" % [who, id])


func test_panic_deploys_every_live_hangar_after_its_door_warning(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var slots := [160.0, 480.0, 800.0, 1120.0] if h.is_assault else [0.0, 180.0]
	var cars: Array[Carrier] = []
	for s in slots:
		cars.append(_spawn(h, s))
	var clock: Array[int] = [0]
	var logs: Array = cars.map(func(k: Carrier) -> Log: return _log(k, clock))
	var panic_tick: Array = cars.map(func(_k: Carrier) -> int: return -1)
	for k in cars.size():
		var idx := k
		(cars[k].get_node("Brain") as CarrierBrain).phase_changed.connect(func(p: int) -> void:
			if p == CarrierBrain.Phase.PANIC:
				panic_tick[idx] = clock[0])
	var early := _ticks(1.0) - 1
	var mid := _ticks(3.4) - 1
	var late := _ticks(6.0) - 1
	for i in _ticks(9.0):  # less than a launch_period after the first PANIC: a second opening of its own is not due yet
		clock[0] = i
		if i == early:
			_wreck(cars[0], ["EnginePort", "EngineStarboard", "GunPort"])         # (a) both hangars live, a gun the third loss
			_wreck(cars[1], ["HangarPort", "EnginePort", "EngineStarboard"])      # (b) the port destroyed
		if h.is_assault and i == mid:
			assert_eq(cars[3].hangars().door(PORT), Door.OPENING, "precondition: D's port doors are opening")
			_wreck(cars[3], ["EnginePort", "EngineStarboard", "GunStarboard"])    # (d) mid-OPENING
		if h.is_assault and i == late:
			assert_eq(cars[2].hangars().launches(PORT), 1, "precondition: C's port launched at 3.8 s")
			_wreck(cars[2], ["EnginePort", "EngineStarboard", "GunPort"])         # (c) the port already launched
		for k in cars:
			_tick(k)
	var kids := SHIPPED.assault_launch_count if h.is_assault else SHIPPED.launch_count
	# (a) The port answers its lost gun, the starboard the emergency: one launch each, and no second one before the period (Open Space) or ever (Assault).
	assert_eq(panic_tick[0], early, "%s A: PANIC on the first tick after exposure" % mode)
	_assert_deployed(logs[0], PORT, early, kids, "%s A" % mode)
	_assert_deployed(logs[0], STARBOARD, early, kids, "%s A" % mode)
	# (b)
	assert_eq(_launches(logs[1], PORT).size(), 0, "%s B: the destroyed port deploys nothing" % mode)
	_assert_deployed(logs[1], STARBOARD, panic_tick[1], kids, "%s B" % mode)
	if not h.is_assault:
		return
	# (c)
	assert_eq(panic_tick[2], late, "C: PANIC after the port's launch")
	assert_eq(_launches(logs[2], PORT).size(), 1, "C: a hangar that already launched stays shut, its lost gun included")
	_assert_deployed(logs[2], STARBOARD, late, kids, "C")
	# (d)
	assert_eq(panic_tick[3], mid, "D: PANIC while the port doors open")
	var opened: int = _door_ticks(logs[3], PORT, Door.OPENING)[0]
	assert_eq(_launches(logs[3], PORT), [[opened + _ticks(SHIPPED.door_open_seconds), kids]], "D: the port finishes its own launch, no second one")
	_assert_deployed(logs[3], STARBOARD, mid, kids, "D")


## Boundaries: a hangar in its hold deploys once the doors have shut; one still OPENING gets no second launch; a suspended brain (a route) deploys nothing.
func test_an_emergency_waits_for_open_doors_and_leaves_an_opening_hangar_and_a_route_alone() -> void:
	var h = _world("open_space")
	var held := _spawn(h, 0.0, {"first_launch_delay": 1.0e6})
	var opening := _spawn(h, 120.0)
	var routed := _spawn(h, 240.0, {"first_launch_delay": 1.0e6})
	routed.suspend_ai()
	var cars: Array[Carrier] = [held, opening, routed]
	var clock: Array[int] = [0]
	var logs: Array = cars.map(func(k: Carrier) -> Log: return _log(k, clock))
	for i in _ticks(8.0):
		clock[0] = i
		if i == 30:
			held.hangars().force_open(PORT)
			held.hangars().emergency_deploy()
			routed.hangars().emergency_deploy()
			for id in [PORT, STARBOARD]:
				assert_eq(routed.hangars().launcher().pending(id), 0, "a suspended carrier queues nothing")
		if i == 200:
			assert_eq(opening.hangars().door(PORT), Door.OPENING, "precondition: the port doors are opening")
			opening.hangars().emergency_deploy()
			assert_eq(opening.hangars().launcher().pending(PORT), 0, "a hangar on its way to a launch gets no second one")
			assert_eq(opening.hangars().launcher().pending(STARBOARD), 1)
		for k in cars:
			_tick(k)
	var shut: Array = _door_ticks(logs[0], PORT, Door.CLOSED)
	var reopened: Array = _door_ticks(logs[0], PORT, Door.OPENING)
	assert_gt(shut.size(), 0, "the held doors shut")
	if shut.size() > 0:
		assert_eq(reopened, [shut[0] + 1], "and open again for the emergency launch")
	assert_eq(_launches(logs[0], PORT).size(), 1)
	assert_eq(_launches(logs[1], PORT).size(), 1, "the opening hangar launched once")
	assert_true(logs[2].doors.is_empty(), "the suspended carrier's doors never moved")


# ══ H7. The children ════════════════════════════════════════════════════════════════════════════

func _victim(h, at: Vector2) -> BaseEnemy:
	var e := FIXTURE_ENEMY.instantiate() as BaseEnemy
	var cs := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = VICTIM_RADIUS
	cs.shape = circle
	e.get_node("HurtBox").add_child(cs)
	e.add_to_group(&"enemies")
	var health := e.get_node("Health") as Health
	health.max_health = VICTIM_HP
	health.current_health = VICTIM_HP
	h.root.add_child(e)
	e.set_physics_process(false)
	e.global_position = at
	return e


## A gap start (degrees) for which no bearing of [param targets] ([bearing rad, distance px]) lies within half a gap + `GAP_MARGIN_DEG` of a gap
## centre when the band arrives (the ring's own telegraph, speed and spin), or NAN.
func _clear_gap_start(ring: EnergyRing, targets: Array) -> float:
	var step := 360.0 / float(maxi(ring.gap_count, 1))
	for g in range(0, 360, 5):
		var ok := true
		for t in targets:
			var at_clock: float = ring.telegraph_seconds + float(t[1]) / ring.ring_speed
			for k in ring.gap_count:
				var centre := deg_to_rad(float(g) + step * k + ring.gap_spin_deg * at_clock)
				if absf(rad_to_deg(angle_difference(centre, float(t[0])))) <= ring.gap_deg * 0.5 + GAP_MARGIN_DEG:
					ok = false
		if ok:
			return float(g)
	return NAN


func test_children_are_the_carriers_escorts_and_its_ring_passes_them(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	# The starboard follows the port by 0.5 s here (its private config), so in Assault both launches come out within 45 px of descent and every child
	# is well inside the ring's 420 px reach when it is started below.
	if h.is_assault:
		h.player.global_position = Vector2(1240.0, 700.0)  # beyond pulse_trigger_range all along the descent: the row starts the only ring
	var c := _spawn(h, 640.0 if h.is_assault else 0.0, {"starboard_launch_delay": STARBOARD_SOON})
	var announced := {}
	var orphans: Array = []
	var spy := func(e: Node, boss: Node) -> void: announced[e] = announced.get(e, []) + [boss]
	var orphan_spy := func(e: Node) -> void: orphans.append(e)
	EventBus.boss_escort_spawned.connect(spy)
	EventBus.enemy_spawned_orphan.connect(orphan_spy)
	var clock: Array[int] = [0]
	var log := _log(c, clock)
	for i in _ticks(SHIPPED.first_launch_delay + STARBOARD_SOON + SHIPPED.door_open_seconds + 0.1):
		clock[0] = i
		_tick(c)
	EventBus.boss_escort_spawned.disconnect(spy)
	EventBus.enemy_spawned_orphan.disconnect(orphan_spy)
	var kids: Array[Node2D] = []
	for e in log.children:
		kids.append(e[1])
	assert_eq(kids.size(), 2 * SHIPPED.launch_count, "%s: precondition: both hangars launched" % mode)
	var squads := {}
	for e in log.children:
		var child: Node2D = e[1]
		var id: StringName = e[0]
		assert_eq(child.get_parent(), EscortContainer.of(c), "%s: a child lives in the carrier's escort container" % mode)
		assert_eq(announced.get(child, []), [c], "%s: announced exactly once, as this carrier's escort" % mode)
		assert_false(child.has_meta(EncounterDirector.LAUNCHED_BY_META), "%s: the announcement names the launcher, no meta does" % mode)
		assert_true(child.is_in_group(c.owner_group()), "%s: in the carrier's owner group" % mode)
		var brain := child.get_node("Brain") as EnemyBrain
		assert_ne(brain.rng_seed, 0, "%s: seeded from the carrier's rng" % mode)
		assert_true(brain.get(&"start_engaged"), "%s: engaged from launch" % mode)
		assert_true((child as PhysicsBody2D).get_collision_exceptions().has(c), "%s: a collision exception with the carrier" % mode)
		var squad: SquadController = child.get(&"squad")
		assert_not_null(squad, "%s: in a squad" % mode)
		squads[id] = squads.get(id, []) + [squad]
	assert_eq(announced.size(), kids.size(), "%s: nothing else announced" % mode)
	assert_eq(orphans.size(), 0, "%s: and nothing on enemy_spawned_orphan" % mode)
	assert_eq(EscortContainer.of(c).get_parent(), c.get_parent(), "%s: the container is the carrier's sibling" % mode)
	for id in squads:
		assert_eq(squads[id][0], squads[id][1], "%s: a launch shares its payload's squad (%s)" % [mode, id])
	if h.is_assault:
		assert_eq(squads[PORT][0], squads[STARBOARD][0], "assault: one payload kind, one squad")
	else:
		assert_ne(squads[PORT][0], squads[STARBOARD][0], "open_space: drones and fighters fly in their own squads")

	# The ring passes its children: one control outside the owner group beside each child, every one hurt.
	var centre := c.global_position
	var controls: Array[BaseEnemy] = []
	var targets: Array = []
	for kid in kids:
		var off := kid.global_position - centre
		controls.append(_victim(h, centre + off.normalized() * (off.length() + CONTROL_OUT)))
		targets.append([off.angle(), off.length()])
		targets.append([off.angle(), off.length() + CONTROL_OUT])
	var ring := c.pulse_ring()
	assert_eq(ring.phase(), RingPhase.OFF, "%s: precondition: no ring of the carrier's own is running" % mode)
	var gap := _clear_gap_start(ring, targets)
	assert_false(is_nan(gap), "%s: precondition: a gap start clear of every child and control" % mode)
	var hp: Array = kids.map(func(k: Node2D) -> int: return (k.get_node("Health") as Health).current_health)
	ring.start(gap)
	var reached: Array[bool] = []
	reached.resize(kids.size())
	reached.fill(false)
	for i in _ticks(4.0):
		ring.tick(DT)
		for k in kids.size():
			if not reached[k] and ring.phase() == RingPhase.EXPANDING and ring.radius() >= float(targets[2 * k][1]):
				reached[k] = true
				assert_false(ring.in_gap(float(targets[2 * k][0])), "%s: child %d is not in a gap when the band reaches it" % [mode, k])
		if ring.phase() == RingPhase.OFF:
			break
	for k in kids.size():
		assert_true(reached[k], "%s: the band passed child %d" % [mode, k])
		assert_eq((kids[k].get_node("Health") as Health).current_health, hp[k], "%s: the ring passes child %d" % [mode, k])
		assert_eq((controls[k].get_node("Health") as Health).current_health, VICTIM_HP - ring.damage, "%s: and hurts the control beside it" % mode)


## [param c] ticked until both its hangars have launched ([param h]'s player far enough for no ring).
func _launch_both(c: Carrier) -> Array[BaseEnemy]:
	for i in _ticks(SHIPPED.first_launch_delay + STARBOARD_SOON + SHIPPED.door_open_seconds + 0.1):
		_tick(c)
	var kids: Array[BaseEnemy] = []
	for id in [PORT, STARBOARD]:
		for kid in c.hangars().children_of(id):
			kids.append(kid as BaseEnemy)
	return kids


func test_a_killed_carrier_takes_its_children_with_it_and_their_explosions_outlive_it(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var c := _spawn(h, 640.0 if h.is_assault else 0.0, {"starboard_launch_delay": STARBOARD_SOON})
	var kids := _launch_both(c)
	assert_eq(kids.size(), 4, "%s: precondition: four children" % mode)
	var box := EscortContainer.of(c)
	var dying_seen: Array[bool] = []
	for kid in kids:
		kid.died.connect(func() -> void: dying_seen.append(c.is_dying()))
	assert_false(c.is_dying(), "%s: a live carrier is not dying" % mode)
	_part(c, "Core").destroy()
	assert_true(c.is_dying())
	assert_eq(dying_seen, [true, true, true, true] as Array[bool], "%s: every child died with it, once, and the carrier already answered is_dying()" % mode)
	for kid in kids:
		assert_true(kid.was_killed, "%s: killed (its explosion plays), not just removed" % mode)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(c), "%s: the carrier is gone" % mode)
	assert_true(is_instance_valid(box) and box.is_inside_tree(), "%s: the container with the explosions is still there" % mode)
	_scale_clock()
	await wait_physics_frames(_ticks(Carrier.ESCORT_LINGER) + 5)
	assert_false(is_instance_valid(box), "%s: and gone after ESCORT_LINGER" % mode)


func test_a_carrier_that_leaves_takes_its_children_with_it_unkilled(mode: String = use_parameters(MODES)) -> void:
	var h = _world(mode)
	var c := _spawn(h, 640.0 if h.is_assault else 0.0, {"starboard_launch_delay": STARBOARD_SOON})
	var kids := _launch_both(c)
	assert_eq(kids.size(), 4, "%s: precondition" % mode)
	var deaths: Array = []
	for kid in kids:
		kid.died.connect(func() -> void: deaths.append(kid))
	c.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(c))
	for kid in kids:
		assert_false(is_instance_valid(kid), "%s: a child goes with its carrier" % mode)
	assert_eq(deaths.size(), 0, "%s: without dying" % mode)


## Assault, a real `ScoreTracker` that also watches the carrier (as a wave ship is watched).
func test_a_child_pays_its_kill_score_and_nothing_when_it_leaves_or_dies_with_the_carrier() -> void:
	var h = _world("assault")
	var c := _spawn(h, 640.0, {"starboard_launch_delay": STARBOARD_SOON, "assault_launch_count": 3})
	var tracker := ScoreTracker.new()
	add_child_autofree(tracker)
	tracker.start_tracking()
	tracker.set_process(false)
	tracker._on_enemy_spawned(c, -1)
	var kids := _launch_both(c)
	assert_eq(kids.size(), 6, "precondition: six children")
	var value := kids[0].score_value
	assert_gt(value, 0, "precondition: a drone is worth something")
	tracker.set("_combo", 2.0)
	kids[0].health.set_health(0)
	assert_eq(tracker.get_total_score(), value * 2, "shot down: score_value x combo")
	assert_eq(int(tracker.get_breakdown()["kills"]), value * 2, "as a kill")
	var before := tracker.get_total_score()
	var combo: float = tracker.get("_combo")
	for kid in [kids[1], kids[2]]:
		kid.get_parent().remove_child(kid)
		kid.free()
	assert_eq(tracker.get_total_score(), before, "a drone that leaves costs nothing")
	assert_eq(tracker.get("_combo"), combo, "and keeps the combo")
	assert_eq(c.hangars().live_count(), 3, "precondition: three children alive")
	tracker.set("_combo", 2.0)
	before = tracker.get_breakdown()["kills"]
	_part(c, "Core").destroy()
	assert_eq(c.hangars().live_count(), 0, "they died with it")
	assert_eq(int(tracker.get_breakdown()["kills"]) - before, c.score_value * 2, "the carrier's own score and nothing for them")


# ══ Phase 14 t8: the support ship and a broken formation (plan cmug256ua004pm52wdvir9jd0 §2.8) ══════════════════════════════════════════════

## A carrier handed [param ch] (null = today's) before its first tick; Open Space, engaged, [param slot] degrees round the still player.
func _comms_carrier(h, slot: float, ch: SquadComms) -> Carrier:
	var c := _spawn(h, slot)
	(c.get_node("Brain") as CarrierBrain).comms = ch
	return c


## One hand tick of every carrier in [param run] (`[carrier, channel, log]`), then every channel flushes once (the `Encounter.tick()` order).
func _tick_all(run: Array) -> void:
	for r in run:
		_tick(r[0])
	for r in run:
		if r[1] != null:
			(r[1] as SquadComms).flush(DT)


func _break(ch: SquadComms) -> void:
	ch.post(SquadComms.Type.FORMATION_BROKEN, null, &"", Vector2.ZERO)


func test_the_supported_config_numbers_are_authored() -> void:
	assert_eq(SHIPPED.supported_launch_scale, 0.6)
	assert_eq(SHIPPED.supported_cap_bonus, 1)


func test_a_living_support_shortens_the_launch_period_and_lifts_the_caps() -> void:
	var h = _world("open_space")
	var clock: Array[int] = [0]
	var run: Array = []
	for slot in [0.0, 120.0, 240.0]:
		var ch := SquadComms.new()
		ch.support_alive = slot != 120.0
		var c := _comms_carrier(h, slot, ch)
		run.append([c, ch, _log(c, clock)])
	var third_dropped := false
	for i in _ticks(13.0):
		clock[0] = i
		_tick_all(run)
		if not third_dropped and not _door_ticks(run[2][2], PORT, Door.OPENING).is_empty():
			(run[2][1] as SquadComms).support_alive = false
			third_dropped = true
	var up: Array = _door_ticks(run[0][2], PORT, Door.OPENING)
	var down: Array = _door_ticks(run[1][2], PORT, Door.OPENING)
	var toggled: Array = _door_ticks(run[2][2], PORT, Door.OPENING)
	assert_true(_near_tick(up[0], SHIPPED.first_launch_delay), "support alive: the first OPENING is not shortened (%s)" % [up])
	assert_eq(up.size(), 2, "support alive: a second launch")
	assert_lte(absi((up[1] - up[0]) - _ticks(SHIPPED.launch_period * SHIPPED.supported_launch_scale)), 1, "the second OPENING 0.6 x 9 s = 5.4 s after the first")
	assert_gte((up[1] - up[0]) * DT, 5.4 - 1e-4, "never before 5.4 s (boundary)")
	assert_eq(_launches(run[0][2], PORT).map(func(l: Array) -> int: return l[1]), [2, 2], "supported: two launches of two")
	assert_eq((run[0][0] as Carrier).hangars().children_of(PORT).size(), 4, "supported: 4 children of one hangar (cap 3 + 1)")
	assert_eq(down.size(), 2, "support not alive: a second OPENING by 13 s")
	assert_lte(absi((down[1] - down[0]) - _ticks(SHIPPED.launch_period)), 1, "support not alive: 9 s, as before")
	assert_lte(absi(down[0] - up[0]), 1, "the first OPENING is the same either way")
	assert_eq(toggled.size(), 2, "the support dying after the first OPENING changes nothing already due")
	assert_eq((run[1][0] as Carrier).hangars().children_of(PORT).size(), 3, "unsupported: the second launch is clamped to the cap room (1): 3 children")


func test_a_broken_formation_opens_the_next_hangar_within_a_tick_and_the_door_telegraph() -> void:
	var h = _world("open_space")
	var clock: Array[int] = [0]
	var run: Array = []
	for slot in [0.0, 60.0, 120.0, 180.0, 240.0, 300.0]:
		var ch: SquadComms = null if slot == 60.0 else SquadComms.new()
		var c := _comms_carrier(h, slot, ch)
		run.append([c, ch, _log(c, clock)])
	_part(run[4][0], "HangarPort").destroy()  # c5: the port hangar is gone before the break
	var break_tick := 30
	for i in _ticks(4.0):
		clock[0] = i
		_tick_all(run)
		if i == break_tick:
			_break(run[0][1])
			_break(run[3][1])
			_break(run[4][1])
		if i == 60:
			_break(run[3][1])  # c4: a second break while the port is mid-cycle pulls the STARBOARD hangar
	var pulled: Array = _door_ticks(run[0][2], PORT, Door.OPENING)
	assert_false(pulled.is_empty(), "the break opened the port hangar")
	assert_lte(pulled[0], break_tick + 3, "within a tick (+ the flush) of the message, not at 3.0 s")
	var launch: Array = _launches(run[0][2], PORT)
	assert_false(launch.is_empty(), "and it launched")
	assert_lte(launch[0][0] - pulled[0], _ticks(SHIPPED.door_open_seconds) + 1, "after the 0.8 s door telegraph, no sooner")
	assert_gte(launch[0][0] - pulled[0], _ticks(SHIPPED.door_open_seconds) - 1)
	assert_eq(launch[0][1], 2, "a normal launch of two (the caps still apply)")
	assert_true(_door_ticks(run[2][2], PORT, Door.OPENING).is_empty() or _door_ticks(run[2][2], PORT, Door.OPENING)[0] > 150, "control (quiet channel): no early opening")
	assert_eq(_door_ticks(run[1][2], PORT, Door.OPENING), _door_ticks(run[2][2], PORT, Door.OPENING), "differential: null and a quiet channel log the same")
	assert_eq(_launches(run[1][2], STARBOARD), _launches(run[2][2], STARBOARD))
	# A destroyed hangar never launches on it: the starboard one is pulled instead.
	assert_true(_door_ticks(run[4][2], PORT, Door.OPENING).is_empty(), "the destroyed hangar opens no door")
	assert_true(_launches(run[4][2], PORT).is_empty(), "and launches nothing")
	var star: Array = _door_ticks(run[4][2], STARBOARD, Door.OPENING)
	assert_false(star.is_empty(), "the starboard hangar answers the break")
	assert_lte(star[0], break_tick + 3, "within a tick")
	# The second break, with the port mid-cycle: the starboard hangar.
	var star_second: Array = _door_ticks(run[3][2], STARBOARD, Door.OPENING)
	assert_false(star_second.is_empty(), "c4: the next hangar opens")
	assert_lte(star_second[0], 60 + 3, "c4: within a tick of the second break")
	assert_lt(_door_ticks(run[3][2], PORT, Door.OPENING).size(), 2, "the port was not asked twice")


func test_a_carrier_handed_the_channel_after_the_break_does_not_pull_a_hangar_forward() -> void:
	var h = _world("open_space")
	var clock: Array[int] = [0]
	var ch := SquadComms.new()
	_break(ch)
	ch.flush(DT)  # live in the inbox, the way the reinforcement carrier meets it
	var ch2 := SquadComms.new()
	_break(ch2)  # still in the outbox
	var late := _comms_carrier(h, 0.0, ch)
	var late_outbox := _comms_carrier(h, 120.0, ch2)
	var early := _comms_carrier(h, 240.0, SquadComms.new())  # on the channel before the break
	var run: Array = [[late, ch, _log(late, clock)], [late_outbox, ch2, _log(late_outbox, clock)], [early, early.get_node("Brain").comms, _log(early, clock)]]
	for i in _ticks(3.3):
		clock[0] = i
		_tick_all(run)
		if i == 30:
			_break(run[2][1])
	var first: Array = _door_ticks(run[0][2], PORT, Door.OPENING)
	assert_false(first.is_empty(), "the late carrier launches on its own schedule")
	assert_true(_near_tick(first[0], SHIPPED.first_launch_delay), "at first_launch_delay, not at once")
	assert_true(_near_tick(_door_ticks(run[1][2], PORT, Door.OPENING)[0], SHIPPED.first_launch_delay), "a break still in the outbox is no history either")
	assert_lte(_door_ticks(run[2][2], PORT, Door.OPENING)[0], 33, "control: the carrier on the channel before the break is pulled forward")


func test_a_break_read_outside_screen_or_panic_pulls_nothing_forward_when_screen_begins() -> void:
	var h = _world("open_space")
	var clock: Array[int] = [0]
	var run: Array = []
	for slot in [0.0, 120.0]:
		var ch := SquadComms.new()
		var c := _comms_carrier(h, slot, ch)
		c.get_node("Brain").enter_phase(CarrierBrain.Phase.CRUISE)
		run.append([c, ch, _log(c, clock)])
	var screen_at := 20
	for i in _ticks(3.6):
		clock[0] = i
		_tick_all(run)
		if i == 4:
			_break(run[0][1])  # read in CRUISE (tick 5): dropped
		if i == screen_at - 1:
			for r in run:
				(r[0].get_node("Brain") as CarrierBrain).enter_phase(CarrierBrain.Phase.SCREEN)
		if i == screen_at + 30:
			_break(run[1][1])  # control: read in SCREEN
	var dropped: Array = _door_ticks(run[0][2], PORT, Door.OPENING)
	assert_false(dropped.is_empty(), "the clock runs in SCREEN, so the port opens on its own schedule")
	assert_gte(dropped[0], screen_at + _ticks(SHIPPED.first_launch_delay) - 3, "a break read in CRUISE is dropped: first_launch_delay after SCREEN began")
	var pulled: Array = _door_ticks(run[1][2], PORT, Door.OPENING)
	assert_lte(pulled[0], screen_at + 30 + 3, "control: the same break read in SCREEN pulls the port forward")


# ══ The drone screen (Phase 19 §2.15) ═══════════════════════════════════════════════════════════
# In Open Space the port hangar's swarm drones first hold the line between the carrier and the player (`SwarmDroneBrain.Phase.GUARD`).

## A guard host that is not a carrier: the two questions a guarding drone asks its host.
class GuardHost extends Node2D:
	var wanted := true
	func guard_wanted() -> bool:
		return wanted
	func guard_index(_child: Node) -> int:
		return 0


## A carrier [param dist] px from the still player at the origin, its port side to it ([param far]: its starboard side), ticked until the port
## hangar has launched. From then on the drones are ticked by hand (`_screen_tick()`). Returns [carrier, drones].
func _screen(h, props: Dictionary = {}, far: bool = false, dist: float = 800.0) -> Array:
	var p := SCREEN_PROPS.duplicate()
	p.merge(props, true)
	var c := _spawn(h, 640.0 if h.is_assault else 0.0, p)
	if not h.is_assault:
		c.global_position = Vector2(dist, 0.0)
		c.rotation = 0.0 if far else PI
	for i in 30:
		if not c.hangars().children_of(PORT).is_empty():
			break
		_tick(c)
	return [c, _hold_drones(c)]


## The port hangar's children, ticked only by hand from now on and solid to nothing (a stale broadphase between hand ticks).
func _hold_drones(c: Carrier) -> Array[BaseEnemy]:
	var out: Array[BaseEnemy] = []
	for kid in c.hangars().children_of(PORT):
		var d := kid as BaseEnemy
		d.set_physics_process(false)
		d.collision_mask = 0
		out.append(d)
	return out


func _tick_ship(e: BaseEnemy) -> void:
	if not is_instance_valid(e) or e.is_queued_for_deletion():
		return
	var before := e.global_position
	e._physics_process(DT)
	e.global_position = before + e.velocity * DT


## One tick of the carrier and of each live drone.
func _screen_tick(c: Carrier, drones: Array[BaseEnemy]) -> void:
	_tick(c)
	for d in drones:
		_tick_ship(d)


func _screen_for(seconds: float, c: Carrier, drones: Array[BaseEnemy]) -> void:
	for i in _ticks(seconds):
		_screen_tick(c, drones)


func _drone_brain(d: Node) -> SwarmDroneBrain:
	return d.get_node("Brain") as SwarmDroneBrain


func _phases(drones: Array[BaseEnemy]) -> Array:
	return drones.map(func(d: BaseEnemy) -> int: return _drone_brain(d).phase)


## The [param index]-th guard point of [param c] against [param h]'s player.
func _guard_point(c: Carrier, h, index: int) -> Vector2:
	var line: Vector2 = (h.player.global_position - c.global_position).normalized()
	var across: float = [0.0, GUARD_SPACING, -GUARD_SPACING, 2.0 * GUARD_SPACING][index]
	return c.global_position + line * GUARD_DIST + line.orthogonal() * across


func _assert_on_points(c: Carrier, h, drones: Array[BaseEnemy], within: float, who: String) -> void:
	for i in drones.size():
		var d: float = drones[i].global_position.distance_to(_guard_point(c, h, i))
		assert_lte(d, within, "%s: drone %d is %.1f px from its point (%.0f allowed)" % [who, i, d, within])


func test_the_port_drones_take_the_line_between_the_carrier_and_the_player(far: bool = use_parameters([false, true])) -> void:
	var h = _world("open_space")
	var r := _screen(h, {}, far)
	var c: Carrier = r[0]
	var drones: Array[BaseEnemy] = r[1]
	var who := "from the far side" if far else "from the near side"
	assert_eq(drones.size(), 2, "%s: precondition: two drones" % who)
	assert_eq(_phases(drones), [Swarm.GUARD, Swarm.GUARD], "%s: told to guard as they come out" % who)
	assert_eq([c.guard_index(drones[0]), c.guard_index(drones[1])], [0, 1], "%s: in launch order" % who)
	_screen_for(3.8 if far else 1.6, c, drones)
	_assert_on_points(c, h, drones, 30.0, who)
	_screen_for(1.0, c, drones)
	_assert_on_points(c, h, drones, 5.0, who + ", a second later")
	for d in drones:
		var nose := Vector2.RIGHT.rotated(d.rotation + EnemyMover.sprite_forward_angle_of(d))
		assert_gt(nose.dot((h.player.global_position - d.global_position).normalized()), 0.99, "%s: facing the player" % who)
		assert_eq((d.get_node("StateLight") as StateLight).get_state(), StateLight.State.OFF, "%s: no telegraph: it is not attacking" % who)


func test_guarding_drones_follow_a_circling_player() -> void:
	var h = _world("open_space")
	var r := _screen(h)
	var c: Carrier = r[0]
	var drones: Array[BaseEnemy] = r[1]
	_screen_for(1.6, c, drones)
	var worst := 0.0
	var angle := PI  # the player, seen from the carrier
	for i in _ticks(3.0):
		angle += 400.0 / 800.0 * DT
		h.player.global_position = c.global_position + Vector2.from_angle(angle) * 800.0
		h.player.velocity = Vector2.from_angle(angle + PI / 2.0) * 400.0
		_screen_tick(c, drones)
		for k in drones.size():
			worst = maxf(worst, drones[k].global_position.distance_to(_guard_point(c, h, k)))
	assert_eq(_phases(drones), [Swarm.GUARD, Swarm.GUARD], "precondition: still guarding")
	assert_lte(worst, 40.0, "within 40 px of their points all the way (worst %.1f)" % worst)


## Real physics for the bullet: one fired from the player's side along the line, its range ending 80 px short of the carrier's centre (inside the
## hull, short of nothing that could stop it with the hangar doors shut again).
func test_a_guarding_drone_stops_a_real_bullet_fired_at_the_carrier(guard_seconds: float = use_parameters([6.0, 0.0])) -> void:
	var h = _world("open_space")
	var r := _screen(h, {"guard_seconds": guard_seconds})
	var c: Carrier = r[0]
	var drones: Array[BaseEnemy] = r[1]
	_screen_for(2.6, c, drones)
	assert_eq(c.hangars().door(PORT), Door.CLOSED, "precondition: the port doors are shut again")
	if guard_seconds == 0.0:
		for d in drones:
			assert_ne(_drone_brain(d).phase, Swarm.GUARD, "precondition: no guard")
			assert_gt(d.global_position.distance_to(c.global_position), 400.0, "precondition: the drone has left for the player")
	var line: Vector2 = (h.player.global_position - c.global_position).normalized()
	_scale_clock()
	await get_tree().physics_frame
	var rec := _shoot(c.global_position, line, -80.0, 400.0)
	assert_true(await _await_until(func() -> bool: return rec["done"], 240), "precondition: the shot ended")
	var hp: Array = drones.map(func(d: BaseEnemy) -> int: return d.health.current_health)
	if guard_seconds > 0.0:
		assert_true(rec["consumed"], "the screen stops the bullet")
		assert_eq(hp[0], 0, "the drone on the line took it")
		assert_gt(hp[1], 0, "and only that one")
	else:
		assert_false(rec["consumed"], "control: with no guard the bullet reaches the carrier's hull")
		assert_gt(hp.min(), 0, "control: no drone was in its way")


func test_a_dead_drones_place_on_the_line_is_taken_by_the_next() -> void:
	var h = _world("open_space")
	var r := _screen(h)
	var c: Carrier = r[0]
	var drones: Array[BaseEnemy] = r[1]
	_screen_for(2.6, c, drones)
	assert_gt(drones[1].global_position.distance_to(_guard_point(c, h, 0)), 20.0, "precondition: the second drone is beside the line")
	drones[0].health.set_health(0)
	assert_eq(c.guard_index(drones[1]), 0, "the second is first now")
	_screen_for(1.0, c, drones)
	assert_lte(drones[1].global_position.distance_to(_guard_point(c, h, 0)), 5.0, "and closes the centre")


func test_the_guard_ends_after_guard_seconds_from_the_launch() -> void:
	var h = _world("open_space")
	var r := _screen(h)
	var c: Carrier = r[0]
	var drones: Array[BaseEnemy] = r[1]
	_screen_for(SHIPPED.guard_seconds - DT, c, drones)
	assert_eq(_phases(drones), [Swarm.GUARD, Swarm.GUARD], "still guarding a tick before")
	_screen_tick(c, drones)
	for d in drones:
		assert_ne(_drone_brain(d).phase, Swarm.GUARD, "over at guard_seconds: the ordinary attack")


## Phase 20 t7: the screen is 3 s on Easy (6 on Normal, the row above).
func test_the_screen_is_shorter_on_easy() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.EASY)
	var h = _world("open_space")
	var r := _screen(h)
	var c: Carrier = r[0]
	var drones: Array[BaseEnemy] = r[1]
	_screen_for(3.0 - DT, c, drones)
	assert_eq(_phases(drones), [Swarm.GUARD, Swarm.GUARD], "still guarding a tick before 3 s")
	_screen_tick(c, drones)
	for d in drones:
		assert_ne(_drone_brain(d).phase, Swarm.GUARD, "over at 3 s")


## Each ends one drone's guard; the other keeps guarding.
func test_damage_or_a_close_player_ends_one_drones_guard() -> void:
	var h = _world("open_space")
	var r := _screen(h)
	var c: Carrier = r[0]
	var drones: Array[BaseEnemy] = r[1]
	_screen_for(2.0, c, drones)
	drones[0].health.decrease(1)
	_screen_tick(c, drones)
	assert_eq(_drone_brain(drones[0]).phase, Swarm.APPROACH if drones[0].global_position.distance_to(h.player.global_position) > 360.0 else Swarm.CLOSE_IN,
			"a hurt drone attacks")
	assert_eq(_drone_brain(drones[1]).phase, Swarm.GUARD, "its mate does not")
	# A player inside 200 px of the second drone, seen from the side away from the first.
	var away := (drones[1].global_position - drones[0].global_position).normalized()
	h.player.global_position = drones[1].global_position + away * 205.0
	_screen_tick(c, drones)
	assert_eq(_drone_brain(drones[1]).phase, Swarm.GUARD, "boundary: 205 px is not close")
	h.player.global_position = drones[1].global_position + (h.player.global_position - drones[1].global_position).normalized() * 198.0
	_screen_tick(c, drones)
	assert_ne(_drone_brain(drones[1]).phase, Swarm.GUARD, "within 200 px it stops screening and fights")


func test_the_guard_ends_when_its_host_is_gone_or_wants_none() -> void:
	var h = _world("open_space")
	var hosts: Array[GuardHost] = []
	var drones: Array[BaseEnemy] = []
	for k in 3:
		var host := GuardHost.new()
		h.root.add_child(host)
		host.global_position = Vector2(800.0, 300.0 * k)
		var d := DRONE_SCENE.instantiate() as BaseEnemy
		_drone_brain(d).start_engaged = true
		d.global_position = host.global_position
		h.root.add_child(d)
		d.set_physics_process(false)
		d.collision_mask = 0
		_drone_brain(d).guard(host, 0.0 if k == 2 else SHIPPED.guard_seconds)
		_tick_ship(d)
		hosts.append(host)
		drones.append(d)
	assert_eq(_phases(drones), [Swarm.GUARD, Swarm.GUARD, Swarm.APPROACH], "boundary: a guard of 0 s is none")
	hosts[0].wanted = false
	hosts[1].free()
	_tick_ship(drones[0])
	_tick_ship(drones[1])
	assert_eq(_phases(drones), [Swarm.APPROACH, Swarm.APPROACH, Swarm.APPROACH], "no wish, no host: no guard")


## `core_exposed` arms the missile bank, which fires along the same line: from then on no screen.
func test_the_open_core_ends_the_guard_and_later_drones_attack_at_once() -> void:
	var h = _world("open_space")
	var r := _screen(h)
	var c: Carrier = r[0]
	var drones: Array[BaseEnemy] = r[1]
	_screen_for(2.0, c, drones)
	assert_eq(_phases(drones), [Swarm.GUARD, Swarm.GUARD], "precondition")
	assert_true(c.guard_wanted(), "precondition")
	_wreck(c, ["EnginePort", "EngineStarboard", "GunPort"])
	assert_false(c.guard_wanted())
	for d in drones:
		_tick_ship(d)
		assert_ne(_drone_brain(d).phase, Swarm.GUARD, "out of the guard on its next tick")
	for i in _ticks(0.5):  # the emergency deployment
		_tick(c)
	var later := _hold_drones(c).filter(func(d: BaseEnemy) -> bool: return not drones.has(d))
	assert_gt(later.size(), 0, "precondition: a launch after the core opened")
	for d: BaseEnemy in later:
		_tick_ship(d)
		assert_ne(_drone_brain(d).phase, Swarm.GUARD, "and it gives no guard")


## The hub: an adopted drone has an `EncounterTether` and idles round its carrier, farther from the player than it can lose them.
func test_an_adopted_drone_far_from_the_player_stays_on_guard_and_then_attacks() -> void:
	var h = _world("open_space")
	var r := _screen(h, {"guard_seconds": 2.0}, false, 775.0)
	var c: Carrier = r[0]
	var d: BaseEnemy = (r[1] as Array[BaseEnemy])[0]
	var brain := _drone_brain(d)
	brain.tether = EncounterTether.new()  # no track grace: the player is lost the tick they are beyond lose_radius
	brain.idle_host = c
	assert_gt(d.global_position.distance_to(h.player.global_position), brain.lose_radius, "precondition: beyond its lose radius")
	for i in _ticks(2.0) - 1:
		_screen_tick(c, [d])
		if brain.phase != Swarm.GUARD:
			fail_test("left the guard on tick %d for phase %d" % [i, brain.phase])
			return
	var attacked := false
	for i in _ticks(6.0):
		_screen_tick(c, [d])
		if brain.phase == Swarm.WINDUP:
			attacked = true
			break
	assert_true(attacked, "after the guard it attacks")


func test_only_an_engaged_open_space_carrier_wants_a_guard() -> void:
	var h = _world("open_space")
	var c := _spawn(h, 0.0)
	_tick(c)
	assert_true(c.guard_wanted(), "screening the player")
	(c.get_node("Brain") as CarrierBrain).enter_phase(CarrierBrain.Phase.CRUISE)
	assert_false(c.guard_wanted(), "not while it cruises")
	(c.get_node("Brain") as CarrierBrain).enter_phase(CarrierBrain.Phase.SCREEN)
	c.set_route_driven(true)
	assert_false(c.guard_wanted(), "not on a route")
	c.set_route_driven(false)
	_part(c, "Core").destroy()
	assert_false(c.guard_wanted(), "not while dying")


## Assault: the crossing carrier closes on the player, so its drones attack as they always did.
func test_assault_drones_never_guard() -> void:
	var h = _world("assault")
	var r := _screen(h)
	var c: Carrier = r[0]
	var drones: Array[BaseEnemy] = r[1]
	assert_eq(drones.size(), 2, "precondition: two drones")
	assert_false(c.guard_wanted())
	for i in _ticks(1.0):
		_screen_tick(c, drones)
		for d in drones:
			if is_instance_valid(d) and _drone_brain(d).phase == Swarm.GUARD:
				fail_test("a drone guarded in Assault (tick %d)" % i)
				return
	assert_eq(c.guard_index(drones[0]), -1, "none was told to")
