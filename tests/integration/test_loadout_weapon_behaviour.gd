## Where a main weapon sits in the loadout changes nothing about how it fires, and switching away from it leaves
## nothing behind. Both real player ships, hand-ticked.
##
## The lockstep row follows `test_player_ability_lock.gd::test_primary_fire_is_identical_inside_a_lit_field`: one
## awaited idle frame, so `Input.is_action_just_pressed` / `just_released` hold on every tick (the sniper re-arms on
## each), then ship A and ship B are stepped one tick each per iteration. Only A == B is asserted, and that both
## did something.
extends GutTest

const FIGHTER_SCENE := preload("res://assault/scenes/player/player_fighter.tscn")
const SHIP_SCENE := preload("res://open_space/scenes/entities/player/player_ship.tscn")
const LoadoutFixture := preload("res://tests/helpers/loadout_fixture.gd")
const SaveSandbox := preload("res://tests/helpers/save_sandbox.gd")
const MODES: Array[String] = ["assault", "open_space"]
const D: float = 1.0 / 60.0
const AT := Vector2(640.0, 360.0)
const SUBS: Array[StringName] = [&"missile_barrage", &"homing_missile", &""]

var _sandbox := SaveSandbox.new()


func before_all() -> void:
	_sandbox.capture()


func after_all() -> void:
	_sandbox.restore()


func after_each() -> void:
	Input.action_release("shoot")
	LoadoutFixture.pin()
	randomize()


func _player(mode: String, at: Vector2 = AT) -> PlayerBase:
	var box := Node2D.new()
	add_child_autofree(box)
	var p := (SHIP_SCENE if mode == "open_space" else FIGHTER_SCENE).instantiate() as PlayerBase
	box.add_child(p)
	p.set_physics_process(false)
	p.set_process(false)
	p.global_position = at
	p.rotation = 0.0
	p.velocity = Vector2.ZERO
	_weapon_state(p).set_physics_process(false)
	return p


func _free_box(p: PlayerBase) -> void:
	var box := p.get_parent()
	box.get_parent().remove_child(box)
	box.free()


func _weapon_state(p: PlayerBase) -> WeaponState:
	return p.get_node("AttackStateMachine/WeaponState") as WeaponState


func _press_e(p: PlayerBase) -> void:
	(p.get_node("MovementController") as MovementController).action_single_press.emit("cycle_weapon")


## A target the beam can find, logging the damage it receives into [param rec].
func _dummy(parent: Node, at: Vector2, rec: Array, clock: Array) -> void:
	var dummy := Node2D.new()
	var hb := HurtBox.new()
	hb.name = "HurtBox"
	hb.received_damage.connect(func(d: int) -> void: rec.append(["hit", clock[0], d]))
	dummy.add_child(hb)
	dummy.add_to_group(&"enemies")
	parent.add_child(dummy)
	dummy.global_position = at


## Appends every bullet and hit of [param p] to [param rec].
func _record(p: PlayerBase, rec: Array, clock: Array) -> void:
	var ws := _weapon_state(p)
	ws.child_entered_tree.connect(func(n: Node) -> void:
		var bullet := n as Bullet
		if bullet != null:
			rec.append(["shot", clock[0], bullet.damage, bullet.rotation]))
	_dummy(p.get_parent(), ws.weapon_muzzles[0].global_position + Vector2(0, -300), rec, clock)


func test_every_main_fires_the_same_from_slot_1_and_reached_by_e(mode: String = use_parameters(MODES)) -> void:
	await get_tree().process_frame
	for id: StringName in UpgradeState.ALL_IDS:
		var other: StringName = &"spread" if id != &"spread" else &"gatling"
		var clock: Array = [0]
		var logs: Array = [[], []]

		LoadoutFixture.set_loadout([id, &"", &""], SUBS)
		var a := _player(mode)
		## B starts on slot 3 with another weapon and reaches `id` with E. A already holds `id`, so it stays.
		LoadoutFixture.set_loadout([id, &"", other], SUBS, 2)
		var b := _player(mode, AT + Vector2(1200, 0))
		assert_eq(_weapon_state(b).get_active_id(), other, "%s %s: precondition: B starts elsewhere" % [mode, id])
		_press_e(b)
		var ships: Array[PlayerBase] = [a, b]
		for i in 2:
			assert_eq(_weapon_state(ships[i]).get_active_id(), id, "%s %s: ship %d holds it" % [mode, id, i])
			_record(ships[i], logs[i], clock)

		for t in 120:
			clock[0] = t
			if t == 0:
				Input.action_press("shoot")
			elif t == 60:
				Input.action_release("shoot")
			for i in 2:
				seed(t)
				_weapon_state(ships[i])._physics_process(D)
		for i in 2:
			(logs[i] as Array).append(["heat", _weapon_state(ships[i]).heat_component.heat])

		assert_gt((logs[0] as Array).size(), 1, "%s %s: A fired or hit" % [mode, id])
		assert_gt((logs[1] as Array).size(), 1, "%s %s: B fired or hit" % [mode, id])
		assert_eq(logs[1], logs[0], "%s %s: shots, damage and heat are identical" % [mode, id])
		_free_box(a)
		_free_box(b)


func test_switching_away_from_the_firing_laser_removes_its_beams(mode: String = use_parameters(MODES)) -> void:
	LoadoutFixture.set_loadout([&"mining_laser", &"default", &""], SUBS)
	var p := _player(mode)
	var ws := _weapon_state(p)
	Input.action_press("shoot")
	ws._physics_process(D)
	var beams: Array = ws.get_children().filter(func(n: Node) -> bool: return n is PiercingBeam)
	assert_gt(beams.size(), 0, "%s: precondition: the laser is firing" % mode)
	_press_e(p)
	assert_eq(ws.get_active_id(), &"default", "%s: precondition: switched" % mode)
	for beam: Node in beams:
		assert_true(beam.is_queued_for_deletion(), "%s: the beam goes" % mode)


func test_switching_away_from_a_charging_sniper_cancels_the_charge(mode: String = use_parameters(MODES)) -> void:
	await get_tree().process_frame
	LoadoutFixture.set_loadout([&"sniper_shot", &"default", &""], SUBS)
	var p := _player(mode)
	var ws := _weapon_state(p)
	var sniper: SniperBehavior = ws._behaviors[WeaponModeResource.Behavior.SNIPER]
	Input.action_press("shoot")
	ws._physics_process(D)
	assert_true(sniper.is_charging(), "%s: precondition: charging" % mode)
	_press_e(p)
	assert_false(sniper.is_charging(), "%s: cancelled" % mode)


func test_a_switch_clears_the_cooldown(mode: String = use_parameters(MODES)) -> void:
	LoadoutFixture.set_loadout([&"default", &"spread", &""], SUBS)
	var p := _player(mode)
	var ws := _weapon_state(p)
	ws._try_fire_once()
	assert_gt(ws._cooldown, 0.0, "%s: precondition: cooling down" % mode)
	_press_e(p)
	assert_eq(ws._cooldown, 0.0, "%s: the next weapon is ready" % mode)
