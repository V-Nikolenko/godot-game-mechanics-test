## IDEAS §6.1, "bait it into a carrier escort" (docs/plans/cmug352ue00egm52wcypbbwit/3-plan.md §2.12): a Missile Corvette's guided
## rockets strike the Carrier's own drones through the normal damage path, so a player who lines a drone up between the Corvette and
## themself takes the salvo with it. Intent tests over behaviour that needs no rocket code.
##
## Real physics at the 16x clock. The Carrier launches its port drones (the `test_carrier_hangars.gd::_screen()` setup) and is then frozen
## with them: in Open Space the drones have flown to their screen points on the line to the player; in Assault escorts do not screen, so the
## row places them there. The Corvette is frozen too and only fires, through `fire()`, three Pursuit rockets `salvo_gap` apart. It stands
## 50 px beside the line: in Open Space behind the Carrier (the rockets cross its armoured hull), in Assault level with it (from further out
## its own parts, which lie along the line there, take the rockets first).
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const CARRIER: PackedScene = preload("res://assault/scenes/enemies/carrier/carrier.tscn")
const CORVETTE: PackedScene = preload("res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn")
const SCALED_CLOCK := preload("res://tests/helpers/scaled_clock.gd")  # tests/README.md -> Gate time rule 1

const DT := 1.0 / 60.0
const MODES := ["open_space", "assault"]
const PORT := &"hangar_port"
const ROCKET_DAMAGE := 18
const ROCKETS := 3
## The first drone's screen point is this far from the Carrier on the line to the player, the next one this far across it (px).
const GUARD_DIST := 230.0
const GUARD_SPACING := 28.0
## mode -> how far the Corvette stands from the player, measured along the line (px).
const CORVETTE_ALONG := {"open_space": 1100.0, "assault": 450.0}
const BESIDE := 50.0
const WIDE := 250.0
## The real player fighter's hurtbox radius (px): without one a rocket flies through the harness's bare player.
const PLAYER_HURT_RADIUS := 13.5
## A rocket that ends this close to a ship ended on it (px).
const ENDED_ON := 40.0

var _clock: SCALED_CLOCK


func after_each() -> void:
	if _clock != null:
		_clock.restore()
		_clock = null


func _tick(e: BaseEnemy) -> void:
	var before := e.global_position
	e._physics_process(DT)
	e.global_position = before + e.velocity * DT


## A frozen world: {h, carrier, drones, corvette}. The Corvette stands [param beside] px off the Carrier-to-player line.
func _world(mode: String, beside: float) -> Dictionary:
	var h = HARNESS.open_space() if mode == "open_space" else HARNESS.assault()
	add_child_autofree(h.root)
	var hurt := Area2D.new()
	hurt.collision_layer = CollisionLayers.PLAYER_HURTBOX
	hurt.collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = PLAYER_HURT_RADIUS
	shape.shape = circle
	hurt.add_child(shape)
	h.player.add_child(hurt)

	var carrier := CARRIER.instantiate() as Carrier
	(carrier.get_node("Brain") as CarrierBrain).start_engaged = true
	for pair: Array in [["first_launch_delay", 0.05], ["door_open_seconds", 0.05], ["door_hold_seconds", 0.1], ["starboard_launch_delay", 1.0e6]]:
		carrier.config.set(pair[0], pair[1])
	if h.is_assault:
		h.player.global_position = Vector2(640.0, 620.0)
		carrier.global_position = Vector2(640.0, 60.0)
	else:
		h.player.global_position = Vector2.ZERO
		carrier.global_position = Vector2(800.0, 0.0)
		carrier.rotation = PI  # port side to the player
	h.root.add_child(carrier)
	carrier.set_physics_process(false)
	for i in 30:
		if not carrier.hangars().children_of(PORT).is_empty():
			break
		_tick(carrier)
	var drones: Array[BaseEnemy] = []
	for kid in carrier.hangars().children_of(PORT):
		var d := kid as BaseEnemy
		d.set_physics_process(false)
		d.collision_mask = 0
		drones.append(d)
	assert_eq(drones.size(), 2, "precondition: two escorts launched")

	var toward: Vector2 = (h.player.global_position - carrier.global_position).normalized()
	if h.is_assault:
		for i in drones.size():
			drones[i].global_position = carrier.global_position + toward * GUARD_DIST + toward.orthogonal() * GUARD_SPACING * i
	else:
		for i in 160:  # long enough to reach the screen points
			_tick(carrier)
			for d in drones:
				_tick(d)
		assert_almost_eq(drones[0].global_position.distance_to(carrier.global_position + toward * GUARD_DIST), 0.0, 30.0,
				"precondition: the screen stands on the line")

	var corvette := CORVETTE.instantiate() as MissileCorvette
	corvette.global_position = h.player.global_position - toward * float(CORVETTE_ALONG[mode]) + toward.orthogonal() * beside
	corvette.rotation = (h.player.global_position - corvette.global_position).angle() - PI / 2.0
	h.root.add_child(corvette)
	corvette.set_physics_process(false)
	return {"h": h, "carrier": carrier, "drones": drones, "corvette": corvette}


## Fires the salvo at the still player and waits for every rocket to end. Returns {ends, hits, killed}: where each rocket ended
## (&"drone", &"player" or &"other"), and per drone the damage of each hit it took and whether it died killed.
func _salvo(w: Dictionary) -> Dictionary:
	var h = w.h
	var corvette: MissileCorvette = w.corvette
	var drones: Array[BaseEnemy] = w.drones
	var ends: Array[StringName] = []
	var hits: Array = []
	var killed: Array = []
	var spots: Array[Vector2] = []
	for i in drones.size():
		var d := drones[i]
		spots.append(d.global_position)
		var taken: Array[int] = []
		hits.append(taken)
		killed.append(false)
		(d.get_node("HurtBox") as HurtBox).received_damage.connect(func(damage: int) -> void: taken.append(damage))
		d.died.connect(func() -> void: killed[i] = d.was_killed)

	_clock = SCALED_CLOCK.new()
	await get_tree().physics_frame
	var gap := roundi(corvette.config.salvo_gap / DT)
	for k in ROCKETS:
		var rocket := corvette.fire(EnemyRocket.Kind.PURSUIT, h.player.global_position)
		assert_eq(rocket.impact_damage, ROCKET_DAMAGE, "precondition: a Pursuit rocket hits for 18")
		rocket.expired.connect(func() -> void:
			var at := rocket.global_position
			var on := &"other"
			if at.distance_to(h.player.global_position) < ENDED_ON:
				on = &"player"
			elif spots.any(func(p: Vector2) -> bool: return at.distance_to(p) < ENDED_ON):
				on = &"drone"
			ends.append(on), CONNECT_ONE_SHOT)
		for f in gap:
			await get_tree().physics_frame
	for f in 300:
		if ends.size() == ROCKETS:
			break
		await get_tree().physics_frame
	assert_eq(ends.size(), ROCKETS, "precondition: every rocket ended")
	return {"ends": ends, "hits": hits, "killed": killed}


func test_the_corvettes_rockets_strike_the_escort_on_the_line(mode: String = use_parameters(MODES)) -> void:
	var w := _world(mode, BESIDE)
	var r := await _salvo(w)
	var all: Array = r.hits[0] + r.hits[1]
	assert_gt(all.size(), 0, "%s: a drone on the line takes a rocket" % mode)
	for damage: int in all:
		assert_eq(damage, ROCKET_DAMAGE, "%s: through the normal damage path" % mode)
	var doubled := 0
	for i in (r.hits as Array).size():
		if (r.hits[i] as Array).size() < 2:
			continue
		doubled += 1
		assert_true(r.killed[i], "%s: two hits kill drone %d, and it counts as killed" % [mode, i])
	assert_gt(doubled, 0, "%s: a drone took two hits" % mode)
	assert_false((r.ends as Array).has(&"other"), "%s: nothing of the Carrier's stopped a rocket: %s" % [mode, r.ends])


## Control: the drones are what stopped them.
func test_with_no_escort_on_the_line_the_rockets_reach_the_player(mode: String = use_parameters(MODES)) -> void:
	var w := _world(mode, BESIDE)
	for d: BaseEnemy in w.drones:
		d.free()
	(w.drones as Array).clear()
	var r := await _salvo(w)
	assert_eq(r.ends, [&"player", &"player", &"player"] as Array[StringName], mode)


## Control: the bait is positional.
func test_from_250_px_beside_the_line_no_escort_is_hit(mode: String = use_parameters(MODES)) -> void:
	var w := _world(mode, WIDE)
	var r := await _salvo(w)
	assert_eq(r.hits, [[], []], "%s: no escort hit" % mode)
	assert_eq(r.ends, [&"player", &"player", &"player"] as Array[StringName], mode)
