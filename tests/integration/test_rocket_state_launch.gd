## What the player's two sub-weapons launch, on both real player ships. The first block is characterization: it was
## written and green BEFORE sub-weapons got ids, so it picks the homing missile only by pressing Q
## (`switch_weapon`) and reads no type or id. Keep it that way: it must stay valid however a sub-weapon is chosen.
##
## A Q press is kept in `LoadoutState`, which outlives the ship, so every new ship here starts from the suite's
## fixed loadout (missile barrage in Sub slot 1, homing missile in slot 2).
##
## Rockets are children of the `RocketState` (a plain Node, so their position is their world position). Nothing
## here awaits a frame, so no rocket moves and the cooldown never runs out between a press and its assertions.
extends GutTest

const FIGHTER_SCENE := preload("res://assault/scenes/player/player_fighter.tscn")
const SHIP_SCENE := preload("res://open_space/scenes/entities/player/player_ship.tscn")
const MENU_SCENE := preload("res://global/ui/player_menu/player_menu.tscn")
const LoadoutFixture := preload("res://tests/helpers/loadout_fixture.gd")
const MODES: Array[String] = ["assault", "open_space"]
const AT := Vector2(600.0, 400.0)
const WARHEAD_OFFSETS: Array[Vector2] = [Vector2(-16, 26), Vector2(0, 36), Vector2(16, 26)]


func after_each() -> void:
	LoadoutFixture.pin()


func _player(mode: String, angle_deg: float = 0.0) -> PlayerBase:
	LoadoutFixture.pin()
	var p := (SHIP_SCENE if mode == "open_space" else FIGHTER_SCENE).instantiate() as PlayerBase
	add_child_autofree(p)
	p.set_physics_process(false)
	p.set_process(false)
	p.global_position = AT
	p.rotation = deg_to_rad(angle_deg)
	return p


func _rocket_state(p: PlayerBase) -> RocketState:
	return p.get_node("AttackStateMachine/WarheadMissileShootingState") as RocketState


## The rockets [param rs] has launched, in launch order.
func _rockets(rs: RocketState) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for child in rs.get_children():
		if child is WarheadMissile or child is homing_missile:
			out.append(child as Node2D)
	return out


func _enemy(at: Vector2) -> Node2D:
	var e := Node2D.new()
	e.add_to_group(&"enemies")
	add_child_autofree(e)
	e.global_position = at
	return e


# --- Characterization: green before and after sub-weapons got ids -----------------------------------------------------


func test_a_fresh_ship_fires_three_warheads_and_starts_the_cooldown(mode: String = use_parameters(MODES)) -> void:
	for angle: float in [0.0, 90.0]:
		var p := _player(mode, angle)
		var rs := _rocket_state(p)
		assert_true(rs.cooldown_timer.is_stopped(), "%s %d deg: precondition: no cooldown" % [mode, angle])
		rs._on_action("special_weapon")
		var rockets := _rockets(rs)
		assert_eq(rockets.size(), 3, "%s %d deg: three rockets" % [mode, angle])
		assert_false(rs.cooldown_timer.is_stopped(), "%s %d deg: the cooldown started" % [mode, angle])
		if rockets.size() != 3:
			continue
		for i in 3:
			assert_true(rockets[i] is WarheadMissile, "%s %d deg: rocket %d is a warhead" % [mode, angle, i])
			var want: Vector2 = AT + WARHEAD_OFFSETS[i].rotated(deg_to_rad(angle))
			assert_almost_eq(rockets[i].global_position, want, Vector2(0.01, 0.01),
					"%s %d deg: rocket %d offset turns with the ship" % [mode, angle, i])
			assert_almost_eq(rockets[i].rotation, p.rotation, 0.0001, "%s %d deg: rocket %d heading" % [mode, angle, i])


func test_after_one_q_press_it_fires_homing_missiles_abreast(mode: String = use_parameters(MODES)) -> void:
	assert_eq(get_tree().get_nodes_in_group(&"enemies").size(), 0, "precondition: no enemy left over")
	for angle: float in [0.0, 90.0]:
		var p := _player(mode, angle)
		var rs := _rocket_state(p)
		rs._on_action("switch_weapon")
		rs._on_action("special_weapon")
		var rockets := _rockets(rs)
		assert_eq(rockets.size(), rs.homing_count, "%s %d deg: homing_count rockets" % [mode, angle])
		assert_false(rs.cooldown_timer.is_stopped(), "%s %d deg: the cooldown started" % [mode, angle])
		for i in rockets.size():
			assert_true(rockets[i] is homing_missile, "%s %d deg: rocket %d is a homing missile" % [mode, angle, i])
			var spread: float = (i - (rs.homing_count - 1) * 0.5) * 7.0
			var want: Vector2 = AT + Vector2(spread, -15).rotated(deg_to_rad(angle))
			assert_almost_eq(rockets[i].global_position, want, Vector2(0.01, 0.01),
					"%s %d deg: rocket %d is 7 px from its neighbour, 15 px ahead" % [mode, angle, i])
			assert_almost_eq(rockets[i].rotation, p.rotation, 0.0001, "%s %d deg: rocket %d heading" % [mode, angle, i])
			assert_null((rockets[i] as homing_missile).locked_target, "%s %d deg: no enemy, no target" % [mode, angle])


func test_homing_targets_alternate_nearest_first(mode: String = use_parameters(MODES)) -> void:
	var far := _enemy(AT + Vector2(0, -600))
	var near := _enemy(AT + Vector2(0, -200))
	var p := _player(mode)
	var rs := _rocket_state(p)
	rs._on_action("switch_weapon")
	rs._on_action("special_weapon")
	var rockets := _rockets(rs)
	assert_eq(rockets.size(), rs.homing_count, "%s: homing_count rockets" % mode)
	for i in rockets.size():
		assert_same((rockets[i] as homing_missile).locked_target, near if i % 2 == 0 else far,
				"%s: rocket %d takes the %s enemy" % [mode, i, "nearer" if i % 2 == 0 else "farther"])


func test_a_second_press_during_the_cooldown_adds_nothing(mode: String = use_parameters(MODES)) -> void:
	var rs := _rocket_state(_player(mode))
	rs._on_action("special_weapon")
	rs._on_action("special_weapon")
	assert_eq(_rockets(rs).size(), 3, "%s: one salvo only" % mode)


func test_two_q_presses_are_back_on_warheads(mode: String = use_parameters(MODES)) -> void:
	var rs := _rocket_state(_player(mode))
	rs._on_action("switch_weapon")
	rs._on_action("switch_weapon")
	rs._on_action("special_weapon")
	var rockets := _rockets(rs)
	assert_eq(rockets.size(), 3, "%s: three rockets" % mode)
	for rocket in rockets:
		assert_true(rocket is WarheadMissile, "%s: warheads again" % mode)


# --- Sub-weapons by id ------------------------------------------------------------------------------------------------


## Every `ability_press_refused` [param p] emits.
func _refusal_log(p: PlayerBase) -> Array:
	var log: Array = []
	p.ability_press_refused.connect(func() -> void: log.append(true))
	return log


func test_an_empty_sub_weapon_launches_nothing_and_starts_no_cooldown(mode: String = use_parameters(MODES)) -> void:
	var rs := _rocket_state(_player(mode))
	rs.select_sub_weapon(&"")
	assert_eq(rs.get_active_id(), &"", "%s: precondition: nothing equipped" % mode)
	var children: int = rs.get_child_count()
	rs._on_action("special_weapon")
	assert_eq(rs.get_child_count(), children, "%s: nothing launched" % mode)
	assert_true(rs.cooldown_timer.is_stopped(), "%s: no cooldown" % mode)


func test_an_empty_sub_weapon_is_no_jammed_refusal(mode: String = use_parameters(MODES)) -> void:
	var p := _player(mode)
	var rs := _rocket_state(p)
	var refusals := _refusal_log(p)
	p.apply_ability_lock(3.0, null)
	assert_true(p.abilities_locked(), "%s: precondition: locked" % mode)
	rs.select_sub_weapon(&"")
	var children: int = rs.get_child_count()
	rs._on_action("special_weapon")
	assert_eq(refusals.size(), 0, "%s: nothing equipped, nothing to refuse" % mode)
	assert_eq(rs.get_child_count(), children, "%s: nothing launched" % mode)
	assert_true(rs.cooldown_timer.is_stopped(), "%s: no cooldown" % mode)
	rs.select_sub_weapon(&"missile_barrage")
	rs._on_action("special_weapon")
	assert_eq(refusals.size(), 1, "%s control: with a sub-weapon equipped the locked press is refused" % mode)


func test_every_catalogue_id_launches_something(mode: String = use_parameters(MODES)) -> void:
	for id: StringName in SubWeaponResource.ALL_IDS:
		var rs := _rocket_state(_player(mode))
		rs.select_sub_weapon(id)
		assert_eq(rs.get_active_id(), id, "%s %s: selected" % [mode, id])
		rs._on_action("special_weapon")
		assert_gt(_rockets(rs).size(), 0, "%s %s: a catalogue entry without a launcher" % [mode, id])


func test_an_unknown_id_is_refused(mode: String = use_parameters(MODES)) -> void:
	var rs := _rocket_state(_player(mode))
	var changed: Array = []
	rs.weapon_changed.connect(func(icon: Texture2D) -> void: changed.append(icon))
	rs.select_sub_weapon(&"nonsense")
	assert_eq(rs.get_active_id(), &"missile_barrage", "%s: the active sub-weapon is unchanged" % mode)
	assert_eq(changed.size(), 0, "%s: and nothing announced" % mode)


func test_the_hud_icon_follows_the_id_and_is_announced(mode: String = use_parameters(MODES)) -> void:
	var rs := _rocket_state(_player(mode))
	var changed: Array = []
	rs.weapon_changed.connect(func(icon: Texture2D) -> void: changed.append(icon))
	rs.select_sub_weapon(&"homing_missile")
	rs.select_sub_weapon(&"")
	assert_eq(changed.size(), 2, "%s: one weapon_changed per change" % mode)
	if changed.size() != 2:
		return
	assert_eq(changed[0], SubWeaponResource.load_id(&"homing_missile").hud_icon, "%s: the homing icon" % mode)
	assert_eq((changed[1] as Texture2D).resource_path,
			"res://assault/assets/gui/weaponselector/icon_empty_slot.png", "%s: the empty slot's picture" % mode)


# --- The ship menu's sub column ---------------------------------------------------------------------------------------


func test_the_ship_menu_lists_the_catalogue_and_picks_by_row() -> void:
	var rs := _rocket_state(_player("assault"))
	var menu: PlayerMenu = MENU_SCENE.instantiate()
	add_child_autofree(menu)
	menu.connect_states(null, rs)
	var frame: WeaponFrame = menu.get_node("ShipLayout/SubWeaponFrame")
	assert_eq(frame.get_count(), SubWeaponResource.ALL_IDS.size(), "one row per catalogue entry")
	for row in SubWeaponResource.ALL_IDS.size():
		menu._cursor_col = 1
		menu._cursor_row = row
		menu._confirm_selection()
		assert_eq(rs.get_active_id(), SubWeaponResource.ALL_IDS[row], "row %d selects its catalogue entry" % row)
