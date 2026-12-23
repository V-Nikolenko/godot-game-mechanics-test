## The suite guard (Phase 16 t1): the Normal-characterised suite must never run on a developer's
## saved Hard. A GUT pre-run hook, named by res://.gutconfig.json, pins the override to Normal.
extends GutTest

const FakeStore := preload("res://tests/helpers/fake_difficulty_store.gd")


func after_each() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.NORMAL)


func test_the_run_is_pinned_to_normal() -> void:
	assert_eq(EnemyDifficulty.override_level(), EnemyDifficulty.Level.NORMAL,
			"the pre-run hook set the override to Normal")
	assert_eq(EnemyDifficulty.current(), EnemyDifficulty.Level.NORMAL)


func test_gutconfig_names_an_existing_hook() -> void:
	var f := FileAccess.open("res://.gutconfig.json", FileAccess.READ)
	assert_not_null(f, ".gutconfig.json exists")
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	assert_true(parsed is Dictionary, "it parses as an object")
	var hook: String = (parsed as Dictionary).get("pre_run_script", "")
	assert_eq(hook, "res://tests/hooks/pre_run_difficulty.gd")
	assert_true(ResourceLoader.exists(hook), "the hook script exists")
	var script: Script = load(hook)
	assert_not_null(script)
	assert_true(script.can_instantiate(), "the hook compiles")


func test_gutconfig_changes_nothing_but_the_hook() -> void:
	var f := FileAccess.open("res://.gutconfig.json", FileAccess.READ)
	var parsed: Dictionary = JSON.parse_string(f.get_as_text())
	assert_eq(parsed.keys(), ["pre_run_script"], "the guard config sets only the pre-run hook")


func test_without_the_guard_a_saved_hard_would_win() -> void:
	## BOUNDARY: with the override cleared and the store set to Hard, current() is HARD, which
	## is exactly what the hook prevents for the rest of the suite.
	var token := FakeStore.swap_in(&"hard")
	EnemyDifficulty.clear_override()
	var unguarded := EnemyDifficulty.current()
	EnemyDifficulty.set_override(EnemyDifficulty.Level.NORMAL)
	var guarded := EnemyDifficulty.current()
	FakeStore.swap_out(token)
	assert_eq(unguarded, EnemyDifficulty.Level.HARD)
	assert_eq(guarded, EnemyDifficulty.Level.NORMAL, "the override beats the store")
