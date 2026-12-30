## The suite guard for the weapon loadout: no test may depend on the loadout last saved on this machine, or write
## over it. The GUT pre-run hook (res://tests/hooks/pre_run_difficulty.gd) pins the live `LoadoutState` to one
## fixed loadout and points its `save_path` at a test-only file.
extends GutTest

const LoadoutFixture := preload("res://tests/helpers/loadout_fixture.gd")
const LoadoutScript := preload("res://global/autoloads/loadout_state.gd")

const BOUNDARY_PATH := "user://loadout_guard_boundary.cfg"


func after_each() -> void:
	LoadoutFixture.pin()


## The player's file, or null when there is none.
func _real_file() -> Variant:
	if not FileAccess.file_exists(LoadoutScript.SAVE_PATH):
		return null
	return FileAccess.get_file_as_bytes(LoadoutScript.SAVE_PATH)


func test_the_run_holds_the_fixed_loadout_on_the_test_file() -> void:
	assert_eq(LoadoutState.save_path, LoadoutFixture.TEST_SAVE_PATH, "the pre-run hook ran")
	assert_eq(Array(LoadoutState.get_slots(LoadoutState.Kind.MAIN)), [&"default", &"", &""])
	assert_eq(Array(LoadoutState.get_slots(LoadoutState.Kind.SUB)), [&"missile_barrage", &"homing_missile", &""])
	assert_eq(LoadoutState.get_active_index(LoadoutState.Kind.MAIN), 0)
	assert_eq(LoadoutState.get_active_index(LoadoutState.Kind.SUB), 0)


func test_a_change_in_a_test_writes_the_test_file_only() -> void:
	DirAccess.remove_absolute(LoadoutFixture.TEST_SAVE_PATH)
	var before: Variant = _real_file()
	assert_true(LoadoutState.assign(LoadoutState.Kind.SUB, 1, &""))
	assert_true(FileAccess.file_exists(LoadoutFixture.TEST_SAVE_PATH), "saved to the test file")
	assert_true(_real_file() == before, "the player's loadout is unchanged, or still absent")


func test_set_loadout_holds_the_given_values() -> void:
	LoadoutFixture.set_loadout([&"", &"spread", &"gatling"], [&"homing_missile", &"", &""], 2, 0)
	assert_eq(Array(LoadoutState.get_slots(LoadoutState.Kind.MAIN)), [&"", &"spread", &"gatling"])
	assert_eq(LoadoutState.get_active_id(LoadoutState.Kind.MAIN), &"gatling")
	assert_eq(LoadoutState.get_active_id(LoadoutState.Kind.SUB), &"homing_missile")
	assert_eq(LoadoutState.save_path, LoadoutFixture.TEST_SAVE_PATH)


func test_without_the_guard_a_saved_loadout_would_win() -> void:
	## BOUNDARY: a store that loads a saved file flies what the file says, which is what the hook protects
	## the suite from.
	var saved_unlocked: Dictionary = UpgradeState._unlocked.duplicate()
	UpgradeState._unlocked = {&"default": true, &"mining_laser": true}
	var cfg := ConfigFile.new()
	cfg.set_value(LoadoutScript.SECTION, "main_0", "default")
	cfg.set_value(LoadoutScript.SECTION, "main_1", "mining_laser")
	cfg.set_value(LoadoutScript.SECTION, "main_active", 1)
	assert_eq(cfg.save(BOUNDARY_PATH), OK)

	var store: Node = autofree(LoadoutScript.new())
	store.save_path = BOUNDARY_PATH
	store._load()
	assert_eq(store.get_active_id(LoadoutScript.Kind.MAIN), &"mining_laser")

	UpgradeState._unlocked = saved_unlocked
	DirAccess.remove_absolute(BOUNDARY_PATH)
