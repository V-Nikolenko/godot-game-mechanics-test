## Intent tests for LoadoutState, the store of the 3 Main + 3 Sub weapon loadout (EPIC_01's LoadoutManager).
##
## Every row runs on a tree-less instance, so `_ready()` never runs and the live autoload is untouched. Such an
## instance uses the real `user://loadout.cfg`, which `SaveSandbox` puts back. Unlocks are read from the live
## `UpgradeState`, so its `_unlocked` is snapshotted and restored.
extends GutTest

const SaveSandbox := preload("res://tests/helpers/save_sandbox.gd")
const LoadoutScript := preload("res://global/autoloads/loadout_state.gd")

const MAIN := LoadoutScript.Kind.MAIN
const SUB := LoadoutScript.Kind.SUB
const PATH := "user://loadout.cfg"

var _sandbox := SaveSandbox.new()
var _saved_unlocked: Dictionary = {}
## Every emission of the instance under test, in order: ["slot", kind, slot, id] / ["active", kind, id].
var _events: Array = []


func before_all() -> void:
	_sandbox.capture()


func after_all() -> void:
	_sandbox.restore()


func before_each() -> void:
	_saved_unlocked = UpgradeState._unlocked.duplicate()
	_unlock([&"default"])
	_sandbox.clear_all()
	_events.clear()


func after_each() -> void:
	UpgradeState._unlocked = _saved_unlocked


# ---------------------------------------------------------------- helpers

func _unlock(ids: Array) -> void:
	var unlocked := {}
	for id: StringName in ids:
		unlocked[id] = true
	UpgradeState._unlocked = unlocked


func _unlock_every_main() -> void:
	_unlock(UpgradeState.ALL_IDS)


## A tree-less store that has not loaded anything: six empty slots.
func _fresh() -> Node:
	var store: Node = autofree(LoadoutScript.new())
	store.slot_changed.connect(
			func(kind: int, slot: int, id: StringName) -> void: _events.append(["slot", kind, slot, id]))
	store.active_changed.connect(
			func(kind: int, id: StringName) -> void: _events.append(["active", kind, id]))
	return store


## A store holding the given slots (assigned one by one), with every main unlocked and the event log cleared.
func _holding(main: Array, sub: Array = [&"", &"", &""]) -> Node:
	_unlock_every_main()
	var store := _fresh()
	for slot in 3:
		store.assign(MAIN, slot, main[slot])
		store.assign(SUB, slot, sub[slot])
	_events.clear()
	return store


func _slots(store: Node, kind: int) -> Array:
	return Array(store.get_slots(kind))


## Writes a `[loadout]` save file; a key that is not in [param values] is not written.
func _write(values: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for key: String in values:
		cfg.set_value("loadout", key, values[key])
	assert_eq(cfg.save(PATH), OK, "sandbox save file written")


## A complete, valid file, with [param changes] applied over it.
func _valid_file(changes: Dictionary = {}) -> Dictionary:
	var values := {
		"version": 1,
		"main_0": "default", "main_1": "spread", "main_2": "gatling",
		"sub_0": "missile_barrage", "sub_1": "homing_missile", "sub_2": "",
		"main_active": 0, "sub_active": 0,
	}
	values.merge(changes, true)
	return values


func _write_text(text: String) -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _loaded() -> Node:
	var store := _fresh()
	store._load()
	return store


func _assert_is_the_first_loadout(store: Node) -> void:
	assert_eq(_slots(store, MAIN), [&"default", &"", &""])
	assert_eq(_slots(store, SUB), [&"missile_barrage", &"homing_missile", &""])
	assert_eq(store.get_active_index(MAIN), 0)
	assert_eq(store.get_active_index(SUB), 0)


func _assert_the_file_holds_the_first_loadout() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(PATH), OK, "the file is readable")
	assert_eq(cfg.get_value("loadout", "version", 0), 1)
	assert_eq(cfg.get_value("loadout", "main_0", "?"), "default")
	assert_eq(cfg.get_value("loadout", "main_1", "?"), "")
	assert_eq(cfg.get_value("loadout", "sub_1", "?"), "homing_missile")
	assert_eq(cfg.get_value("loadout", "main_active", -9), 0)
	assert_eq(cfg.get_value("loadout", "sub_active", -9), 0)


# ---------------------------------------------------------------- slots

func test_both_kinds_have_three_slots_and_get_slots_is_a_copy() -> void:
	var store := _fresh()
	for kind: int in [MAIN, SUB]:
		var slots: Array[StringName] = store.get_slots(kind)
		assert_eq(slots.size(), 3)
		slots[0] = &"scribble"
		assert_eq(store.get_slot(kind, 0), &"", "writing the copy changes nothing")
		assert_eq(store.get_active_index(kind), -1, "all empty")
		assert_eq(store.get_active_id(kind), &"")


func test_a_slot_outside_the_three_is_refused() -> void:
	var store := _holding([&"default", &"", &""])
	for slot: int in [-1, 3]:
		assert_eq(store.check_assign(MAIN, slot, &"spread"), LoadoutScript.Reject.BAD_SLOT)
		assert_eq(store.check_assign(SUB, slot, &""), LoadoutScript.Reject.BAD_SLOT)
		assert_eq(store.get_slot(MAIN, slot), &"")
		assert_false(store.assign(MAIN, slot, &"spread"))
		assert_false(store.set_active_slot(MAIN, slot))
	assert_eq(store.check_assign(2, 0, &"default"), LoadoutScript.Reject.BAD_SLOT, "no third kind")
	assert_eq(_events, [])


func test_a_weapon_of_the_other_kind_is_refused() -> void:
	var store := _holding([&"default", &"", &""], [&"homing_missile", &"", &""])
	assert_eq(store.check_assign(SUB, 1, &"spread"), LoadoutScript.Reject.WRONG_KIND)
	assert_eq(store.check_assign(MAIN, 1, &"missile_barrage"), LoadoutScript.Reject.WRONG_KIND)
	assert_false(store.assign(SUB, 1, &"spread"))
	assert_false(store.assign(MAIN, 1, &"missile_barrage"))
	assert_eq(store.get_slot(SUB, 1), &"")
	assert_eq(store.get_slot(MAIN, 1), &"")
	assert_eq(_events, [])


func test_an_unknown_id_is_refused() -> void:
	var store := _holding([&"default", &"", &""])
	for kind: int in [MAIN, SUB]:
		assert_eq(store.check_assign(kind, 1, &"harpoon"), LoadoutScript.Reject.UNKNOWN)
		assert_false(store.assign(kind, 1, &"harpoon"))
	assert_eq(_events, [])


func test_a_locked_main_weapon_is_refused() -> void:
	var store := _fresh()
	assert_false(store.is_available(MAIN, &"spread"))
	assert_eq(store.check_assign(MAIN, 0, &"spread"), LoadoutScript.Reject.LOCKED)
	assert_false(store.assign(MAIN, 0, &"spread"))
	assert_eq(store.get_slot(MAIN, 0), &"")
	assert_eq(_events, [])


func test_every_catalogued_sub_weapon_is_available() -> void:
	var store := _fresh()
	for id: StringName in SubWeaponResource.ALL_IDS:
		assert_true(store.is_available(SUB, id))
		assert_false(store.is_available(MAIN, id))


func test_a_duplicate_is_refused_and_nothing_moves() -> void:
	var store := _holding([&"default", &"spread", &""], [&"homing_missile", &"", &""])
	assert_eq(store.check_assign(MAIN, 2, &"spread"), LoadoutScript.Reject.DUPLICATE)
	assert_false(store.assign(MAIN, 0, &"spread"))
	assert_false(store.assign(SUB, 1, &"homing_missile"))
	assert_eq(_slots(store, MAIN), [&"default", &"spread", &""])
	assert_eq(_slots(store, SUB), [&"homing_missile", &"", &""])
	assert_eq(_events, [])


func test_assigning_what_the_slot_already_holds_is_a_silent_success() -> void:
	var store := _holding([&"default", &"spread", &""])
	assert_eq(store.check_assign(MAIN, 1, &"spread"), LoadoutScript.Reject.OK)
	DirAccess.remove_absolute(PATH)
	assert_true(store.assign(MAIN, 1, &"spread"))
	assert_true(store.assign(MAIN, 2, &""), "emptying an empty slot")
	assert_eq(_events, [])
	assert_false(FileAccess.file_exists(PATH), "no change, no save")


func test_the_last_main_weapon_cannot_be_removed() -> void:
	var store := _holding([&"", &"spread", &""])
	assert_eq(store.check_assign(MAIN, 1, &""), LoadoutScript.Reject.LAST_MAIN)
	assert_false(store.clear(MAIN, 1))
	assert_eq(store.get_slot(MAIN, 1), &"spread")
	assert_eq(_events, [])
	assert_eq(store.check_assign(MAIN, 0, &""), LoadoutScript.Reject.OK, "an empty slot may stay empty")

	store.assign(MAIN, 2, &"gatling")
	assert_eq(store.check_assign(MAIN, 1, &""), LoadoutScript.Reject.OK, "with two mains either may go")
	assert_true(store.clear(MAIN, 1))
	assert_eq(store.get_slot(MAIN, 1), &"")


func test_clearing_an_empty_slot_succeeds_silently() -> void:
	var store := _holding([&"default", &"", &""])
	assert_eq(store.check_assign(MAIN, 2, &""), LoadoutScript.Reject.OK)
	assert_true(store.clear(MAIN, 2))
	assert_true(store.clear(SUB, 0))
	assert_eq(_events, [])


func test_the_last_sub_weapon_can_be_removed() -> void:
	var store := _holding([&"default", &"", &""], [&"", &"homing_missile", &""])
	assert_true(store.clear(SUB, 1))
	assert_eq(store.get_active_index(SUB), -1)
	assert_eq(store.get_active_id(SUB), &"")
	assert_eq(_events, [["slot", SUB, 1, &""], ["active", SUB, &""]])


# ---------------------------------------------------------------- the active slot

func test_assigning_into_an_all_empty_kind_makes_that_slot_active() -> void:
	var store := _fresh()
	assert_true(store.assign(SUB, 2, &"homing_missile"))
	assert_eq(store.get_active_index(SUB), 2)
	assert_eq(store.get_active_id(SUB), &"homing_missile")
	assert_eq(_events, [["slot", SUB, 2, &"homing_missile"], ["active", SUB, &"homing_missile"]])


func test_assigning_into_the_active_slot_changes_the_active_weapon() -> void:
	var store := _holding([&"default", &"spread", &""])
	assert_true(store.assign(MAIN, 0, &"gatling"))
	assert_eq(_events, [["slot", MAIN, 0, &"gatling"], ["active", MAIN, &"gatling"]])


func test_assigning_elsewhere_leaves_the_active_weapon_alone() -> void:
	var store := _holding([&"default", &"spread", &""])
	assert_true(store.assign(MAIN, 2, &"gatling"))
	assert_eq(store.get_active_id(MAIN), &"default")
	assert_eq(_events, [["slot", MAIN, 2, &"gatling"]])


func test_clearing_the_active_slot_moves_to_the_next_occupied_one() -> void:
	var store := _holding([&"default", &"spread", &"gatling"])
	store.set_active_slot(MAIN, 2)
	_events.clear()
	assert_true(store.clear(MAIN, 2))
	assert_eq(store.get_active_index(MAIN), 0, "3 wraps to 1")
	assert_eq(_events, [["slot", MAIN, 2, &""], ["active", MAIN, &"default"]])

	_events.clear()
	assert_true(store.clear(MAIN, 0))
	assert_eq(store.get_active_index(MAIN), 1)
	assert_eq(_events, [["slot", MAIN, 0, &""], ["active", MAIN, &"spread"]])


func test_cycle_skips_empty_slots_and_wraps() -> void:
	var store := _holding([&"default", &"", &"gatling"])
	assert_eq(store.cycle(MAIN), &"gatling")
	assert_eq(store.get_active_index(MAIN), 2)
	assert_eq(store.cycle(MAIN), &"default")
	assert_eq(store.cycle(MAIN), &"gatling")
	assert_eq(_events, [["active", MAIN, &"gatling"], ["active", MAIN, &"default"], ["active", MAIN, &"gatling"]])


func test_cycle_goes_from_three_back_to_one() -> void:
	var store := _holding([&"default", &"spread", &"gatling"])
	assert_eq(store.cycle(MAIN), &"spread")
	assert_eq(store.cycle(MAIN), &"gatling")
	assert_eq(store.cycle(MAIN), &"default")


func test_cycle_does_nothing_with_one_weapon_or_none() -> void:
	var store := _holding([&"", &"spread", &""])
	DirAccess.remove_absolute(PATH)
	assert_eq(store.cycle(MAIN), &"spread")
	assert_eq(store.cycle(SUB), &"")
	assert_eq(store.get_active_index(MAIN), 1)
	assert_eq(_events, [])
	assert_false(FileAccess.file_exists(PATH), "nothing changed, nothing saved")


func test_set_active_slot_refuses_an_empty_slot() -> void:
	var store := _holding([&"default", &"spread", &""])
	assert_false(store.set_active_slot(MAIN, 2))
	assert_eq(store.get_active_index(MAIN), 0)
	assert_true(store.set_active_slot(MAIN, 0), "already active")
	assert_eq(_events, [])
	assert_true(store.set_active_slot(MAIN, 1))
	assert_eq(_events, [["active", MAIN, &"spread"]])


func test_find_slot() -> void:
	var store := _holding([&"default", &"", &"gatling"], [&"", &"homing_missile", &""])
	assert_eq(store.find_slot(MAIN, &"gatling"), 2)
	assert_eq(store.find_slot(SUB, &"homing_missile"), 1)
	assert_eq(store.find_slot(MAIN, &"spread"), -1, "not equipped")
	assert_eq(store.find_slot(SUB, &"default"), -1)
	assert_eq(store.find_slot(MAIN, &""), -1, "an empty slot is not a weapon")


func test_a_newly_unlocked_weapon_is_not_equipped_by_itself() -> void:
	var store := _loaded()
	_events.clear()
	_unlock([&"default", &"spread"])
	assert_eq(_slots(store, MAIN), [&"default", &"", &""])
	assert_eq(_events, [])


# ---------------------------------------------------------------- saving and loading

func test_six_slots_and_both_active_indices_survive_a_round_trip() -> void:
	var writer := _holding([&"gatling", &"", &"spread"], [&"", &"homing_missile", &"missile_barrage"])
	writer.cycle(MAIN)
	writer.cycle(SUB)

	_events.clear()
	var reader := _loaded()
	assert_eq(_slots(reader, MAIN), [&"gatling", &"", &"spread"])
	assert_eq(_slots(reader, SUB), [&"", &"homing_missile", &"missile_barrage"])
	assert_eq(reader.get_active_index(MAIN), 2)
	assert_eq(reader.get_active_index(SUB), 2)
	assert_eq(_events, [], "loading announces nothing")


func test_set_active_slot_is_saved() -> void:
	var writer := _holding([&"default", &"spread", &"gatling"])
	writer.set_active_slot(MAIN, 2)
	assert_eq(_loaded().get_active_id(MAIN), &"gatling")


func test_no_file_seeds_the_first_loadout_and_saves_it() -> void:
	var store := _loaded()
	_assert_is_the_first_loadout(store)
	_assert_the_file_holds_the_first_loadout()
	assert_eq(_events, [])
	assert_push_warning_count(0, "a fresh profile is not a problem")


func test_the_seed_takes_the_first_three_unlocked_mains_in_catalogue_order() -> void:
	_unlock([&"mining_laser", &"gatling", &"spread", &"default"])
	var store := _loaded()
	assert_eq(_slots(store, MAIN), [&"default", &"spread", &"gatling"])
	assert_eq(store.get_active_index(MAIN), 0)


func test_the_seed_happens_once_per_profile() -> void:
	_loaded()
	_unlock([&"default", &"spread"])
	var again := _loaded()
	_assert_is_the_first_loadout(again)


func test_a_file_cut_off_mid_value_is_seeded_again() -> void:
	_write_text("[loadout]\n\nmain_0=\"def")
	var store := _loaded()
	assert_engine_error_count(1, "the engine reports the broken file")
	assert_push_warning_count(1)
	_assert_is_the_first_loadout(store)
	_assert_the_file_holds_the_first_loadout()


func test_an_empty_file_is_seeded_again() -> void:
	_write_text("")
	var store := _loaded()
	assert_push_warning_count(1)
	_assert_is_the_first_loadout(store)
	_assert_the_file_holds_the_first_loadout()


func test_a_file_without_the_section_is_seeded_again() -> void:
	_write_text("[something_else]\n\nmain_0=\"spread\"\n")
	var store := _loaded()
	assert_push_warning_count(1)
	_assert_is_the_first_loadout(store)
	_assert_the_file_holds_the_first_loadout()


func test_another_version_alone_changes_nothing() -> void:
	_unlock_every_main()
	var without := _valid_file()
	without.erase("version")
	for values: Dictionary in [_valid_file({"version": 99}), _valid_file({"version": "one"}), without]:
		_write(values)
		var store := _loaded()
		assert_eq(_slots(store, MAIN), [&"default", &"spread", &"gatling"])
		assert_eq(_slots(store, SUB), [&"missile_barrage", &"homing_missile", &""])
	assert_push_warning_count(0)


func test_a_missing_key_is_an_empty_slot() -> void:
	_unlock_every_main()
	var values := _valid_file()
	values.erase("main_1")
	_write(values)
	var store := _loaded()
	assert_eq(_slots(store, MAIN), [&"default", &"", &"gatling"])
	assert_eq(_slots(store, SUB), [&"missile_barrage", &"homing_missile", &""])
	assert_push_warning_count(0)


func test_a_bad_entry_is_an_empty_slot_and_the_others_stay() -> void:
	_unlock([&"default", &"spread", &"gatling"])
	for bad: Variant in [7, "harpoon", "mining_laser", "homing_missile"]:
		_write(_valid_file({"main_1": bad}))
		var store := _loaded()
		assert_eq(_slots(store, MAIN), [&"default", &"", &"gatling"], "main_1 = %s" % str(bad))
		assert_eq(_slots(store, SUB), [&"missile_barrage", &"homing_missile", &""])
	assert_push_warning_count(4)


func test_a_main_weapon_saved_as_a_sub_is_an_empty_slot() -> void:
	_unlock_every_main()
	_write(_valid_file({"sub_0": "spread"}))
	var store := _loaded()
	assert_eq(_slots(store, SUB), [&"", &"homing_missile", &""])
	assert_eq(store.get_active_index(SUB), 1)
	assert_push_warning_count(1)


func test_a_saved_duplicate_keeps_the_first_only() -> void:
	_unlock_every_main()
	_write(_valid_file({"main_2": "default"}))
	var store := _loaded()
	assert_eq(_slots(store, MAIN), [&"default", &"spread", &""])
	assert_push_warning_count(1)


func test_a_bad_active_index_falls_to_the_first_occupied_slot() -> void:
	_unlock_every_main()
	var without := _valid_file({"main_0": ""})
	without.erase("main_active")
	var files: Array[Dictionary] = [without]
	for bad: Variant in [7, -1, "x", 1.0, 0]:
		files.append(_valid_file({"main_0": "", "main_active": bad}))
	for values: Dictionary in files:
		_write(values)
		var store := _loaded()
		assert_eq(store.get_active_index(MAIN), 1, "main_active = %s" % str(values.get("main_active")))
		assert_eq(store.get_slot(MAIN, 0), &"", "the emptied slot stays empty")


func test_an_active_index_on_a_refused_entry_moves_on() -> void:
	_write(_valid_file({"main_0": "spread", "main_1": "default", "main_2": "", "main_active": 0}))
	var store := _loaded()
	assert_eq(_slots(store, MAIN), [&"", &"default", &""])
	assert_eq(store.get_active_index(MAIN), 1)


func test_three_locked_mains_load_as_three_empty_slots() -> void:
	_write(_valid_file({"main_0": "spread", "main_1": "gatling", "main_2": "sniper_shot", "main_active": 1}))
	var store := _loaded()
	assert_eq(_slots(store, MAIN), [&"", &"", &""])
	assert_eq(store.get_active_index(MAIN), -1)
	assert_eq(store.get_active_id(MAIN), &"")
	assert_eq(store.find_slot(MAIN, &"default"), -1, "nothing is put in their place")
	assert_eq(_slots(store, SUB), [&"missile_barrage", &"homing_missile", &""])


func test_loading_again_replaces_what_the_store_held() -> void:
	var store := _holding([&"default", &"spread", &"gatling"], [&"homing_missile", &"", &""])
	_write({"main_2": "default"})
	store._load()
	assert_eq(_slots(store, MAIN), [&"", &"", &"default"])
	assert_eq(_slots(store, SUB), [&"", &"", &""])
	assert_eq(store.get_active_index(MAIN), 2)
	assert_eq(store.get_active_index(SUB), -1)


func test_loading_an_existing_file_never_changes_it() -> void:
	_unlock_every_main()
	var files: Array[Dictionary] = [
		_valid_file(),
		_valid_file({"version": 99, "main_1": "harpoon", "main_2": "default", "main_active": 7}),
	]
	for values: Dictionary in files:
		_write(values)
		var before := FileAccess.get_file_as_bytes(PATH)
		_loaded()
		assert_eq(FileAccess.get_file_as_bytes(PATH), before)


func test_the_save_path_can_be_pointed_elsewhere() -> void:
	var other := "user://loadout_state_row.cfg"
	var store := _fresh()
	store.save_path = other
	store._load()
	assert_true(FileAccess.file_exists(other))
	assert_false(FileAccess.file_exists(PATH), "the real file is not touched")
	DirAccess.remove_absolute(other)


func test_the_live_store_is_registered_after_upgrade_state() -> void:
	var names: Array = []
	for node: Node in get_tree().root.get_children():
		names.append(String(node.name))
	assert_eq(names.find("LoadoutState"), names.find("UpgradeState") + 1,
			"it validates against UpgradeState in _ready()")
