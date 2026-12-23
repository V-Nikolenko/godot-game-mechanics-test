## Intent tests for SettingsState — the project's first settings autoload.
## Sandboxed (SaveSandbox), tree-less Script.new() instances per the house rule, so
## _ready()/_load() are called explicitly rather than relying on scene-tree timing.
extends GutTest

const SaveSandbox := preload("res://tests/helpers/save_sandbox.gd")
const SettingsStateScript := preload("res://global/autoloads/settings_state.gd")

var _sandbox := SaveSandbox.new()


func before_all() -> void:
	_sandbox.capture()


func after_all() -> void:
	_sandbox.restore()


func _fresh() -> Node:
	return SettingsStateScript.new()


func test_default_scheme_on_empty_disk() -> void:
	_sandbox.clear_all()
	var s := _fresh()
	s._load()
	assert_eq(s.get_open_space_scheme(), &"mouse", "mouse aim is the stated default")
	s.free()


func test_set_scheme_round_trips_through_a_second_instance() -> void:
	_sandbox.clear_all()
	var writer := _fresh()
	writer._load()
	writer.set_open_space_scheme(&"keys")
	writer.free()

	var reader := _fresh()
	reader._load()
	assert_eq(reader.get_open_space_scheme(), &"keys")
	reader.free()


func test_load_falls_back_to_default_on_an_unknown_value() -> void:
	## BOUNDARY. push_warning is expected and not asserted on, matching
	## test_ship_module_state.gd::test_load_does_not_grandfather_an_unknown_equipped_id.
	_sandbox.clear_all()
	var cfg := ConfigFile.new()
	cfg.set_value(SettingsStateScript.SECTION, SettingsStateScript.KEY_OPEN_SPACE_SCHEME, "warp_drive")
	cfg.save(SettingsStateScript.SAVE_PATH)

	var reader := _fresh()
	reader._load()
	assert_eq(reader.get_open_space_scheme(), &"mouse", "an unknown value on disk falls back to default")
	reader.free()


func test_set_scheme_rejects_a_value_not_in_schemes() -> void:
	_sandbox.clear_all()
	var s := _fresh()
	s._load()
	s.set_open_space_scheme(&"keys")
	s.set_open_space_scheme(&"gamepad")   ## push_warning, no state change
	assert_eq(s.get_open_space_scheme(), &"keys", "an invalid scheme is refused")
	s.free()


func test_setting_the_same_scheme_emits_nothing() -> void:
	_sandbox.clear_all()
	var s := _fresh()
	s._load()
	var seen: Array = []
	s.open_space_scheme_changed.connect(func(scheme: StringName) -> void: seen.append(scheme))
	s.set_open_space_scheme(&"mouse")   ## already the default: no redundant save, no re-seed
	assert_eq(seen, [], "setting the current value emits nothing")
	s.free()


func test_scheme_changed_signal_carries_the_new_scheme() -> void:
	_sandbox.clear_all()
	var s := _fresh()
	s._load()
	var seen: Array = []
	s.open_space_scheme_changed.connect(func(scheme: StringName) -> void: seen.append(scheme))
	s.set_open_space_scheme(&"keys")
	assert_eq(seen, [&"keys"])
	s.free()


func test_default_camera_motion_on_empty_disk() -> void:
	_sandbox.clear_all()
	var s := _fresh()
	s._load()
	assert_eq(s.get_camera_motion(), &"full", "full is the stated default")
	s.free()


func test_camera_motion_round_trips_without_clobbering_the_scheme() -> void:
	## BOUNDARY (review N3): _save() must write BOTH keys. This fails on the obvious
	## one-key-at-a-time implementation, which would clobber whichever key was written last.
	_sandbox.clear_all()
	var writer := _fresh()
	writer._load()
	writer.set_open_space_scheme(&"keys")
	writer.set_camera_motion(&"reduced")
	writer.free()

	var reader := _fresh()
	reader._load()
	assert_eq(reader.get_open_space_scheme(), &"keys", "camera_motion must not clobber the scheme")
	assert_eq(reader.get_camera_motion(), &"reduced")
	reader.free()


func test_scheme_round_trips_without_clobbering_camera_motion() -> void:
	## BOUNDARY, the other direction: setting the scheme after camera_motion must also
	## preserve both keys.
	_sandbox.clear_all()
	var writer := _fresh()
	writer._load()
	writer.set_camera_motion(&"off")
	writer.set_open_space_scheme(&"keys")
	writer.free()

	var reader := _fresh()
	reader._load()
	assert_eq(reader.get_camera_motion(), &"off", "the scheme write must not clobber camera_motion")
	assert_eq(reader.get_open_space_scheme(), &"keys")
	reader.free()


func test_camera_motion_load_falls_back_to_default_on_an_unknown_value() -> void:
	## BOUNDARY. push_warning is expected and not asserted on, matching the scheme's own case.
	_sandbox.clear_all()
	var cfg := ConfigFile.new()
	cfg.set_value(SettingsStateScript.SECTION_CAMERA, SettingsStateScript.KEY_CAMERA_MOTION, "turbo")
	cfg.save(SettingsStateScript.SAVE_PATH)

	var reader := _fresh()
	reader._load()
	assert_eq(reader.get_camera_motion(), &"full", "an unknown value on disk falls back to full")
	reader.free()


func test_camera_motion_rejects_a_value_not_in_the_list() -> void:
	_sandbox.clear_all()
	var s := _fresh()
	s._load()
	s.set_camera_motion(&"reduced")
	s.set_camera_motion(&"ludicrous")   ## push_warning, no state change
	assert_eq(s.get_camera_motion(), &"reduced", "an invalid value is refused")
	s.free()


func test_setting_the_same_camera_motion_emits_nothing() -> void:
	_sandbox.clear_all()
	var s := _fresh()
	s._load()
	var seen: Array = []
	s.camera_motion_changed.connect(func(value: StringName) -> void: seen.append(value))
	s.set_camera_motion(&"full")   ## already the default: no redundant save, no re-seed
	assert_eq(seen, [], "setting the current value emits nothing")
	s.free()


func test_camera_motion_changed_signal_carries_the_new_value() -> void:
	_sandbox.clear_all()
	var s := _fresh()
	s._load()
	var seen: Array = []
	s.camera_motion_changed.connect(func(value: StringName) -> void: seen.append(value))
	s.set_camera_motion(&"off")
	assert_eq(seen, [&"off"])
	s.free()


# --- difficulty (Phase 16 t1) -------------------------------------------------------------

func test_default_difficulty_on_empty_disk() -> void:
	_sandbox.clear_all()
	var s := _fresh()
	s._load()
	assert_eq(s.get_difficulty(), &"normal", "Normal is the stated default")
	s.free()


func test_difficulty_round_trips_through_a_second_instance() -> void:
	_sandbox.clear_all()
	var writer := _fresh()
	writer._load()
	writer.set_difficulty(&"very_hard")
	writer.free()

	var reader := _fresh()
	reader._load()
	assert_eq(reader.get_difficulty(), &"very_hard")
	reader.free()


func test_difficulty_rejects_an_unknown_value_without_a_signal() -> void:
	## BOUNDARY. push_warning is expected and not asserted on.
	_sandbox.clear_all()
	var s := _fresh()
	s._load()
	s.set_difficulty(&"hard")
	var seen: Array = []
	s.difficulty_changed.connect(func(value: StringName) -> void: seen.append(value))
	s.set_difficulty(&"nightmare")
	assert_eq(s.get_difficulty(), &"hard", "an unknown value is refused")
	assert_eq(seen, [], "a refused value emits nothing")
	s.free()


func test_difficulty_load_falls_back_to_normal_on_an_unknown_stored_value() -> void:
	_sandbox.clear_all()
	var cfg := ConfigFile.new()
	cfg.set_value(SettingsStateScript.SECTION_GAMEPLAY, SettingsStateScript.KEY_DIFFICULTY, "nightmare")
	cfg.save(SettingsStateScript.SAVE_PATH)

	var reader := _fresh()
	reader._load()
	assert_eq(reader.get_difficulty(), &"normal", "an unknown value on disk falls back to Normal")
	reader.free()


func test_setting_the_same_difficulty_emits_nothing() -> void:
	_sandbox.clear_all()
	var s := _fresh()
	s._load()
	var seen: Array = []
	s.difficulty_changed.connect(func(value: StringName) -> void: seen.append(value))
	s.set_difficulty(&"normal")
	assert_eq(seen, [], "setting the current value emits nothing")
	s.free()


func test_difficulty_changed_signal_carries_the_new_value() -> void:
	_sandbox.clear_all()
	var s := _fresh()
	s._load()
	var seen: Array = []
	s.difficulty_changed.connect(func(value: StringName) -> void: seen.append(value))
	s.set_difficulty(&"easy")
	assert_eq(seen, [&"easy"])
	s.free()


func test_difficulty_changed_is_declared_with_one_stringname_argument() -> void:
	var s := _fresh()
	var found := false
	for sig: Dictionary in s.get_signal_list():
		if sig["name"] == &"difficulty_changed":
			found = true
			var args: Array = sig["args"]
			assert_eq(args.size(), 1, "one argument")
			assert_eq(args[0]["type"], TYPE_STRING_NAME, "a StringName")
	assert_true(found, "difficulty_changed is declared")
	s.free()


func test_a_difficulty_save_leaves_the_other_keys_alone() -> void:
	## BOUNDARY: _save() writes every key, so a difficulty write must not clobber them.
	_sandbox.clear_all()
	var writer := _fresh()
	writer._load()
	writer.set_open_space_scheme(&"keys")
	writer.set_camera_motion(&"off")
	writer.set_difficulty(&"hard")
	writer.free()

	var reader := _fresh()
	reader._load()
	assert_eq(reader.get_open_space_scheme(), &"keys")
	assert_eq(reader.get_camera_motion(), &"off")
	assert_eq(reader.get_difficulty(), &"hard")
	reader.free()


func test_scheme_and_motion_saves_keep_the_difficulty() -> void:
	_sandbox.clear_all()
	var writer := _fresh()
	writer._load()
	writer.set_difficulty(&"easy")
	writer.set_open_space_scheme(&"keys")
	writer.set_camera_motion(&"reduced")
	writer.free()

	var reader := _fresh()
	reader._load()
	assert_eq(reader.get_difficulty(), &"easy", "the other saves must not clobber difficulty")
	reader.free()
