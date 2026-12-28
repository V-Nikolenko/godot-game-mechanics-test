## The ship menu and the weapon loadout.
##
## The "interim confirm" rows pin what a confirm does until the slot-picking flow lands: the weapon is equipped (or
## its slot found) and made active, so a newly collected weapon can be flown.
extends GutTest

const MENU_SCENE := preload("res://global/ui/player_menu/player_menu.tscn")
const FIGHTER_SCENE := preload("res://assault/scenes/player/player_fighter.tscn")
const LoadoutFixture := preload("res://tests/helpers/loadout_fixture.gd")
const SaveSandbox := preload("res://tests/helpers/save_sandbox.gd")
const MAIN := LoadoutState.Kind.MAIN
const SUB := LoadoutState.Kind.SUB
const SUBS: Array[StringName] = [&"missile_barrage", &"homing_missile", &""]

var _sandbox := SaveSandbox.new()
var _saved_unlocked: Dictionary = {}


func before_all() -> void:
	_sandbox.capture()
	_saved_unlocked = UpgradeState._unlocked.duplicate()


func after_all() -> void:
	UpgradeState._unlocked = _saved_unlocked
	_sandbox.restore()


func before_each() -> void:
	UpgradeState._unlocked = {&"default": true}


func after_each() -> void:
	get_tree().paused = false
	LoadoutFixture.pin()


func _menu() -> PlayerMenu:
	var menu: PlayerMenu = MENU_SCENE.instantiate()
	add_child_autofree(menu)
	menu.connect_states(null, null)
	return menu


func _unlock_all() -> void:
	for id: StringName in UpgradeState.ALL_IDS:
		UpgradeState._unlocked[id] = true


## Confirms the row of [param id] in its column.
func _confirm(menu: PlayerMenu, kind: int, id: StringName) -> void:
	var rows: Array[StringName] = UpgradeState.unlocked_ids() if kind == MAIN else SubWeaponResource.ALL_IDS
	menu._cursor_col = kind
	menu._cursor_row = rows.find(id)
	assert_gte(menu._cursor_row, 0, "precondition: %s is listed" % id)
	menu._confirm_selection()


## The row the list of [param frame_name] draws as selected, or -1.
func _selected_row(menu: PlayerMenu, frame_name: String) -> int:
	var frame: WeaponFrame = menu.get_node("ShipLayout/" + frame_name)
	for i in frame.get_count():
		if frame._options[i]._is_selected:
			return i
	return -1


# --- Interim confirm --------------------------------------------------------------------------------------------------


func test_a_newly_unlocked_weapon_goes_into_the_first_empty_slot_and_is_flown() -> void:
	var p: PlayerBase = FIGHTER_SCENE.instantiate()
	add_child_autofree(p)
	var ws := p.get_node("AttackStateMachine/WeaponState") as WeaponState
	var menu := _menu()
	UpgradeState.unlock(&"gatling")
	_confirm(menu, MAIN, &"gatling")
	assert_eq(Array(LoadoutState.get_slots(MAIN)), [&"default", &"gatling", &""])
	assert_eq(LoadoutState.get_active_index(MAIN), 1)
	assert_eq(ws.get_active_id(), &"gatling", "the ship flies it")


func test_with_no_empty_slot_only_the_active_one_is_replaced() -> void:
	_unlock_all()
	LoadoutFixture.set_loadout([&"default", &"sniper_shot", &"spread"], SUBS, 1)
	_confirm(_menu(), MAIN, &"gatling")
	assert_eq(Array(LoadoutState.get_slots(MAIN)), [&"default", &"gatling", &"spread"])
	assert_eq(LoadoutState.get_active_id(MAIN), &"gatling")


func test_an_equipped_weapon_only_has_its_slot_made_active() -> void:
	_unlock_all()
	LoadoutFixture.set_loadout([&"default", &"spread", &""], SUBS)
	_confirm(_menu(), MAIN, &"spread")
	assert_eq(Array(LoadoutState.get_slots(MAIN)), [&"default", &"spread", &""])
	assert_eq(LoadoutState.get_active_index(MAIN), 1)


func test_the_sub_column_does_the_same() -> void:
	LoadoutFixture.set_loadout([&"default", &"", &""], [&"missile_barrage", &"", &""])
	_confirm(_menu(), SUB, &"homing_missile")
	assert_eq(Array(LoadoutState.get_slots(SUB)), [&"missile_barrage", &"homing_missile", &""])
	assert_eq(LoadoutState.get_active_id(SUB), &"homing_missile")


# --- The highlight ----------------------------------------------------------------------------------------------------


func test_the_highlighted_rows_follow_the_active_weapons() -> void:
	_unlock_all()
	LoadoutFixture.set_loadout([&"spread", &"gatling", &""], SUBS)
	var menu := _menu()
	var ids := UpgradeState.unlocked_ids()
	assert_eq(_selected_row(menu, "MainWeaponFrame"), ids.find(&"spread"))
	assert_eq(_selected_row(menu, "SubWeaponFrame"), 0)
	LoadoutState.cycle(MAIN)
	LoadoutState.cycle(SUB)
	assert_eq(_selected_row(menu, "MainWeaponFrame"), ids.find(&"gatling"))
	assert_eq(_selected_row(menu, "SubWeaponFrame"), 1)


func test_no_row_is_highlighted_without_a_weapon() -> void:
	var none: Array[StringName] = [&"", &"", &""]
	LoadoutFixture.set_loadout(none, none, -1, -1)
	var menu := _menu()
	assert_eq(_selected_row(menu, "MainWeaponFrame"), -1)
	assert_eq(_selected_row(menu, "SubWeaponFrame"), -1)
