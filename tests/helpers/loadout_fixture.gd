## LoadoutFixture — the loadout the suite flies, so no test depends on the one saved on this machine.
##
## The GUT pre-run hook calls `pin()`. A test that needs another loadout calls `set_loadout()` before it spawns
## the ship or the menu, and `pin()` again in `after_each`. Both write the live `LoadoutState`'s fields directly
## (no signal, no file, no unlock check) and point its `save_path` at `TEST_SAVE_PATH`, so a change made during a
## test never reaches the player's `user://loadout.cfg`.
##
##     const LoadoutFixture := preload("res://tests/helpers/loadout_fixture.gd")
extends RefCounted

const TEST_SAVE_PATH := "user://loadout_test.cfg"


## Main [default, -, -], Sub [missile_barrage, homing_missile, -], the first slot of each active.
static func pin() -> void:
	set_loadout([&"default", &"", &""], [&"missile_barrage", &"homing_missile", &""])


## [param main] and [param sub] are the three slots of each kind, `&""` for an empty one.
static func set_loadout(main: Array[StringName], sub: Array[StringName], main_active := 0, sub_active := 0) -> void:
	LoadoutState.save_path = TEST_SAVE_PATH
	LoadoutState._slots = [main.duplicate(), sub.duplicate()]
	LoadoutState._active = [main_active, sub_active]
