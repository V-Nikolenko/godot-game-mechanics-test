## E (`cycle_weapon`) steps the Main slots and Q (`switch_weapon`) the Sub slots of `LoadoutState`, on both real
## player ships, and the HUD follows. Firing itself is `test_loadout_weapon_behaviour.gd`, sub-weapon launches
## `test_rocket_state_launch.gd`.
##
## A press is the ship's own `MovementController.action_single_press`: reading it from `Input` would need real frames.
extends GutTest

const FIGHTER_SCENE := preload("res://assault/scenes/player/player_fighter.tscn")
const SHIP_SCENE := preload("res://open_space/scenes/entities/player/player_ship.tscn")
const HUD_SCENES: Dictionary = {
	"assault": preload("res://assault/scenes/gui/hud.tscn"),
	"open_space": preload("res://open_space/scenes/gui/hud.tscn"),
}
const LoadoutFixture := preload("res://tests/helpers/loadout_fixture.gd")
const SaveSandbox := preload("res://tests/helpers/save_sandbox.gd")
const MODES: Array[String] = ["assault", "open_space"]
const D: float = 1.0 / 60.0
const AT := Vector2(600.0, 400.0)
const EMPTY_ICON_PATH := "res://assault/assets/gui/weaponselector/icon_empty_slot.png"
const NONE: Array[StringName] = [&"", &"", &""]
const SUBS: Array[StringName] = [&"missile_barrage", &"homing_missile", &""]

var _sandbox := SaveSandbox.new()
var _saved_unlocked: Dictionary = {}
var _box: Node2D = null


func before_all() -> void:
	_sandbox.capture()
	_saved_unlocked = UpgradeState._unlocked.duplicate()


func after_all() -> void:
	UpgradeState._unlocked = _saved_unlocked
	_sandbox.restore()


func before_each() -> void:
	for id: StringName in UpgradeState.ALL_IDS:
		UpgradeState._unlocked[id] = true


func after_each() -> void:
	Input.action_release("shoot")
	LoadoutFixture.pin()


# --- Helpers ----------------------------------------------------------------------------------------------------------


## A real player alone in its own box, physics off. A previous one is freed, so a HUD finds this one.
func _player(mode: String) -> PlayerBase:
	_free_box()
	_box = Node2D.new()
	add_child_autofree(_box)
	var p := (SHIP_SCENE if mode == "open_space" else FIGHTER_SCENE).instantiate() as PlayerBase
	_box.add_child(p)
	p.set_physics_process(false)
	p.set_process(false)
	p.global_position = AT
	_weapon_state(p).set_physics_process(false)
	return p


func _free_box() -> void:
	if is_instance_valid(_box):
		_box.get_parent().remove_child(_box)
		_box.free()


func _weapon_state(p: PlayerBase) -> WeaponState:
	return p.get_node("AttackStateMachine/WeaponState") as WeaponState


func _rocket_state(p: PlayerBase) -> RocketState:
	return p.get_node("AttackStateMachine/WarheadMissileShootingState") as RocketState


func _press(p: PlayerBase, action: String) -> void:
	(p.get_node("MovementController") as MovementController).action_single_press.emit(action)


## A HUD of [param mode] over the player in the tree, past the frame it and its chip wait for.
func _hud(mode: String) -> CanvasLayer:
	var hud := (HUD_SCENES[mode] as PackedScene).instantiate() as CanvasLayer
	add_child_autofree(hud)
	await get_tree().process_frame
	await get_tree().process_frame
	return hud


func _chip_text(hud: CanvasLayer) -> String:
	return (hud.get_node("WeaponChip/HBox/Label") as Label).text


func _chip_icon(hud: CanvasLayer) -> Texture2D:
	return (hud.get_node("WeaponChip/HBox/Icon") as TextureRect).texture


func _sub_icon(hud: CanvasLayer) -> Texture2D:
	return (hud.get_node("WeaponContainer/WeaponIcon") as TextureRect).texture


func _mode(id: StringName) -> WeaponModeResource:
	return load("res://assault/scenes/player/weapons/modes/%s.tres" % id) as WeaponModeResource


## Every mode `weapon_changed` announces from now on, by id (`&""` for none).
func _main_log(p: PlayerBase) -> Array:
	var log: Array = []
	_weapon_state(p).weapon_changed.connect(func(mode: WeaponModeResource) -> void:
		log.append(&"" if mode == null else mode.id))
	return log


func _sub_log(p: PlayerBase) -> Array:
	var log: Array = []
	_rocket_state(p).weapon_changed.connect(func(icon: Texture2D) -> void: log.append(icon))
	return log


# --- Start ------------------------------------------------------------------------------------------------------------


func test_a_new_ship_starts_on_the_loadouts_active_weapons(mode: String = use_parameters(MODES)) -> void:
	LoadoutFixture.set_loadout([&"default", &"spread", &"gatling"],
			[&"missile_barrage", &"", &"homing_missile"], 2, 2)
	var p := _player(mode)
	assert_eq(_weapon_state(p).get_active_id(), &"gatling", "%s: the active main slot" % mode)
	assert_eq(_rocket_state(p).get_active_id(), &"homing_missile", "%s: the active sub slot" % mode)


# --- E ----------------------------------------------------------------------------------------------------------------


func test_e_steps_through_the_three_mains_and_wraps(mode: String = use_parameters(MODES)) -> void:
	LoadoutFixture.set_loadout([&"default", &"spread", &"gatling"], SUBS)
	var p := _player(mode)
	var log := _main_log(p)
	for want: StringName in [&"spread", &"gatling", &"default"]:
		_press(p, "cycle_weapon")
		assert_eq(_weapon_state(p).get_active_id(), want, "%s: E reaches %s" % [mode, want])
	assert_eq(log, [&"spread", &"gatling", &"default"], "%s: weapon_changed once per press" % mode)


func test_e_skips_an_empty_middle_slot(mode: String = use_parameters(MODES)) -> void:
	LoadoutFixture.set_loadout([&"default", &"", &"gatling"], SUBS)
	var p := _player(mode)
	var log := _main_log(p)
	_press(p, "cycle_weapon")
	_press(p, "cycle_weapon")
	assert_eq(log, [&"gatling", &"default"], "%s: slot 2 is skipped" % mode)


func test_e_with_one_main_emits_nothing(mode: String = use_parameters(MODES)) -> void:
	var p := _player(mode)
	var log := _main_log(p)
	watch_signals(EventBus)
	_press(p, "cycle_weapon")
	assert_eq(_weapon_state(p).get_active_id(), &"default", "%s: unchanged" % mode)
	assert_eq(log, [], "%s: no weapon_changed" % mode)
	assert_signal_not_emitted(EventBus, "player_weapon_changed")


func test_e_never_reaches_an_unequipped_weapon(mode: String = use_parameters(MODES)) -> void:
	assert_eq(UpgradeState.unlocked_ids().size(), 5, "precondition: all five unlocked")
	LoadoutFixture.set_loadout([&"spread", &"mining_laser", &""], SUBS)
	var p := _player(mode)
	var log := _main_log(p)
	for i in 5:
		_press(p, "cycle_weapon")
	assert_eq(log, [&"mining_laser", &"spread", &"mining_laser", &"spread", &"mining_laser"], mode)


# --- Q ----------------------------------------------------------------------------------------------------------------


func test_q_steps_through_the_occupied_subs_and_wraps(mode: String = use_parameters(MODES)) -> void:
	LoadoutFixture.set_loadout([&"default", &"", &""], [&"homing_missile", &"", &"missile_barrage"])
	var p := _player(mode)
	var rs := _rocket_state(p)
	var log := _sub_log(p)
	assert_eq(rs.get_active_id(), &"homing_missile", "%s: precondition" % mode)
	_press(p, "switch_weapon")
	assert_eq(rs.get_active_id(), &"missile_barrage", "%s: slot 2 is skipped" % mode)
	_press(p, "switch_weapon")
	assert_eq(rs.get_active_id(), &"homing_missile", "%s: wraps" % mode)
	assert_eq(log.size(), 2, "%s: weapon_changed once per press" % mode)


func test_q_with_one_sub_emits_nothing(mode: String = use_parameters(MODES)) -> void:
	LoadoutFixture.set_loadout([&"default", &"", &""], [&"", &"homing_missile", &""], 0, 1)
	var p := _player(mode)
	var log := _sub_log(p)
	watch_signals(EventBus)
	_press(p, "switch_weapon")
	assert_eq(_rocket_state(p).get_active_id(), &"homing_missile", "%s: unchanged" % mode)
	assert_eq(log.size(), 0, "%s: no weapon_changed" % mode)
	assert_signal_not_emitted(EventBus, "player_rocket_changed")


func test_an_emptied_sub_slot_is_followed(mode: String = use_parameters(MODES)) -> void:
	LoadoutFixture.set_loadout([&"default", &"", &""], [&"missile_barrage", &"", &""])
	var p := _player(mode)
	var log := _sub_log(p)
	assert_true(LoadoutState.clear(LoadoutState.Kind.SUB, 0))
	assert_eq(_rocket_state(p).get_active_id(), &"", "%s: nothing equipped" % mode)
	assert_eq(log.size(), 1, "%s: announced once" % mode)
	assert_eq(_weapon_state(p).get_active_id(), &"default", "%s: the main weapon is not touched" % mode)


# --- HUD --------------------------------------------------------------------------------------------------------------


func test_the_chip_shows_the_new_weapon_after_e(mode: String = use_parameters(MODES)) -> void:
	LoadoutFixture.set_loadout([&"default", &"gatling", &""], SUBS)
	var p := _player(mode)
	var hud: CanvasLayer = await _hud(mode)
	assert_eq(_chip_text(hud), _mode(&"default").display_name, "%s: precondition" % mode)
	_press(p, "cycle_weapon")
	assert_eq(_chip_text(hud), _mode(&"gatling").display_name, "%s: the new name" % mode)
	assert_same(_chip_icon(hud), _mode(&"gatling").icon, "%s: and icon" % mode)


func test_the_hud_sub_icon_follows_q(mode: String = use_parameters(MODES)) -> void:
	var p := _player(mode)
	var hud: CanvasLayer = await _hud(mode)
	assert_same(_sub_icon(hud), SubWeaponResource.load_id(&"missile_barrage").hud_icon, "%s: precondition" % mode)
	_press(p, "switch_weapon")
	assert_same(_sub_icon(hud), SubWeaponResource.load_id(&"homing_missile").hud_icon, "%s: follows Q" % mode)


func test_with_no_sub_weapon_the_special_key_does_nothing(mode: String = use_parameters(MODES)) -> void:
	LoadoutFixture.set_loadout([&"default", &"", &""], NONE, 0, -1)
	var p := _player(mode)
	var rs := _rocket_state(p)
	var hud: CanvasLayer = await _hud(mode)
	assert_eq(_sub_icon(hud).resource_path, EMPTY_ICON_PATH, "%s: the empty picture" % mode)
	var refusals: Array = []
	p.ability_press_refused.connect(func() -> void: refusals.append(true))
	var log := _sub_log(p)
	var children: int = rs.get_child_count()
	_press(p, "switch_weapon")
	_press(p, "special_weapon")
	p.apply_ability_lock(3.0, null)
	assert_true(p.abilities_locked(), "%s: precondition: jammed" % mode)
	_press(p, "special_weapon")
	assert_eq(rs.get_child_count(), children, "%s: nothing launched" % mode)
	assert_true(rs.cooldown_timer.is_stopped(), "%s: no cooldown" % mode)
	assert_eq(refusals.size(), 0, "%s: no refusal" % mode)
	assert_eq(log.size(), 0, "%s: Q had nothing to announce" % mode)


## Held fire for 30 ticks: [bullets spawned, heat].
func _hold_fire(p: PlayerBase) -> Array:
	var ws := _weapon_state(p)
	var bullets: Array = []
	ws.child_entered_tree.connect(func(n: Node) -> void:
		if n is Bullet:
			bullets.append(n))
	Input.action_press("shoot")
	for i in 30:
		ws._physics_process(D)
	Input.action_release("shoot")
	return [bullets.size(), ws.heat_component.heat]


func test_with_no_main_weapon_nothing_fires(mode: String = use_parameters(MODES)) -> void:
	var control: Array = _hold_fire(_player(mode))
	assert_gt(control[0] as int, 0, "%s: control: a main weapon fires this way" % mode)

	LoadoutFixture.set_loadout(NONE, SUBS, -1, 0)
	var p := _player(mode)
	var hud: CanvasLayer = await _hud(mode)
	assert_eq(_weapon_state(p).get_active_id(), &"", "%s: no weapon" % mode)
	assert_eq(_chip_text(hud), "EMPTY", "%s: the chip says so" % mode)
	assert_not_null(_chip_icon(hud))
	if _chip_icon(hud) != null:
		assert_eq(_chip_icon(hud).resource_path, EMPTY_ICON_PATH, "%s: with the empty picture" % mode)
	_press(p, "cycle_weapon")
	var held: Array = _hold_fire(p)
	assert_eq(held[0], 0, "%s: no bullet" % mode)
	assert_eq(held[1], 0.0, "%s: no heat" % mode)


# --- Lifetime ---------------------------------------------------------------------------------------------------------


func test_freed_ships_leave_no_connection_behind(mode: String = use_parameters(MODES)) -> void:
	LoadoutFixture.set_loadout([&"default", &"spread", &""], SUBS)
	_free_box()
	var before: int = LoadoutState.active_changed.get_connections().size()
	for i in 2:
		_player(mode)
		assert_eq(LoadoutState.active_changed.get_connections().size(), before + 2, "%s: both states listen" % mode)
		_free_box()
	assert_eq(LoadoutState.active_changed.get_connections().size(), before, "%s: and stop when freed" % mode)
	LoadoutState.cycle(LoadoutState.Kind.MAIN)
	LoadoutState.cycle(LoadoutState.Kind.SUB)
	assert_eq(LoadoutState.get_active_id(LoadoutState.Kind.MAIN), &"spread", "%s: the store still cycles" % mode)
