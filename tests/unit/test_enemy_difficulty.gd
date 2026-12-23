## Intent tests for EnemyDifficulty's value half (Phase 16 t1): the level enum, the Engine-meta
## override, the store lookup, the helpers and the FACTORS table shape.
extends GutTest

const FakeStore := preload("res://tests/helpers/fake_difficulty_store.gd")


func after_each() -> void:
	## The suite guard's state: every row restores Normal.
	EnemyDifficulty.set_override(EnemyDifficulty.Level.NORMAL)


func test_levels_are_append_only_and_named() -> void:
	assert_eq(EnemyDifficulty.Level.EASY, 0)
	assert_eq(EnemyDifficulty.Level.NORMAL, 1)
	assert_eq(EnemyDifficulty.Level.HARD, 2)
	assert_eq(EnemyDifficulty.Level.VERY_HARD, 3)
	assert_eq(EnemyDifficulty.NAMES, [&"easy", &"normal", &"hard", &"very_hard"] as Array[StringName])
	assert_eq(EnemyDifficulty.MASK_ALL, 15)


func test_current_follows_the_override() -> void:
	for level in [EnemyDifficulty.Level.EASY, EnemyDifficulty.Level.HARD, EnemyDifficulty.Level.VERY_HARD]:
		EnemyDifficulty.set_override(level)
		assert_eq(EnemyDifficulty.current(), level)


func test_override_is_held_in_engine_metadata() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.HARD)
	assert_true(Engine.has_meta(EnemyDifficulty.OVERRIDE_META), "the override is Engine metadata")
	assert_eq(Engine.get_meta(EnemyDifficulty.OVERRIDE_META), EnemyDifficulty.Level.HARD)
	assert_eq(EnemyDifficulty.override_level(), EnemyDifficulty.Level.HARD)


func test_clear_override_removes_the_meta() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.HARD)
	EnemyDifficulty.clear_override()
	assert_false(Engine.has_meta(EnemyDifficulty.OVERRIDE_META))
	assert_eq(EnemyDifficulty.override_level(), -1, "-1 means none")
	EnemyDifficulty.clear_override()   ## clearing twice is harmless
	assert_eq(EnemyDifficulty.override_level(), -1)


func test_cleared_override_reads_the_store() -> void:
	## BOUNDARY: with the override cleared and the store answering hard, current() is HARD.
	var token := FakeStore.swap_in(&"hard")
	EnemyDifficulty.clear_override()
	var got := EnemyDifficulty.current()
	FakeStore.swap_out(token)
	assert_eq(got, EnemyDifficulty.Level.HARD, "no override: the store decides")


func test_override_beats_the_store() -> void:
	var token := FakeStore.swap_in(&"hard")
	EnemyDifficulty.set_override(EnemyDifficulty.Level.EASY)
	var got := EnemyDifficulty.current()
	FakeStore.swap_out(token)
	assert_eq(got, EnemyDifficulty.Level.EASY)


func test_no_store_reachable_is_normal() -> void:
	var token := FakeStore.swap_in(&"")
	EnemyDifficulty.clear_override()
	var got := EnemyDifficulty.current()
	FakeStore.swap_out(token)
	assert_eq(got, EnemyDifficulty.Level.NORMAL, "no store reachable answers Normal")


func test_level_of() -> void:
	assert_eq(EnemyDifficulty.level_of(&"easy"), EnemyDifficulty.Level.EASY)
	assert_eq(EnemyDifficulty.level_of(&"very_hard"), EnemyDifficulty.Level.VERY_HARD)
	assert_eq(EnemyDifficulty.level_of(&"bogus"), EnemyDifficulty.Level.NORMAL, "unknown is Normal")


func test_bit() -> void:
	assert_eq(EnemyDifficulty.bit(EnemyDifficulty.Level.EASY), 1)
	assert_eq(EnemyDifficulty.bit(EnemyDifficulty.Level.NORMAL), 2)
	assert_eq(EnemyDifficulty.bit(EnemyDifficulty.Level.HARD), 4)
	assert_eq(EnemyDifficulty.bit(EnemyDifficulty.Level.VERY_HARD), 8)
	var all := 0
	for l in range(4):
		all |= EnemyDifficulty.bit(l)
	assert_eq(all, EnemyDifficulty.MASK_ALL)


func test_factors_table_shape() -> void:
	var cats: Array[StringName] = [&"decision", &"telegraph", &"cooldown", &"coordination",
			&"lead", &"spread", &"guidance"]
	for c in cats:
		assert_true(EnemyDifficulty.FACTORS.has(c), "category %s" % c)
		var row: Array = EnemyDifficulty.FACTORS[c]
		assert_eq(row.size(), 4, "%s has four entries" % c)
		assert_eq(row[EnemyDifficulty.Level.NORMAL], 1.0, "%s is 1.0 at Normal" % c)
	assert_eq(EnemyDifficulty.FACTORS[&"decision"], [1.4, 1.0, 0.8, 0.7])
	assert_eq(EnemyDifficulty.FACTORS[&"telegraph"], [1.3, 1.0, 0.85, 0.8])
	assert_eq(EnemyDifficulty.FACTORS[&"cooldown"], [1.3, 1.0, 0.8, 0.75])
	assert_eq(EnemyDifficulty.FACTORS[&"coordination"], [1.5, 1.0, 0.8, 0.8])
	assert_eq(EnemyDifficulty.FACTORS[&"lead"], [0.6, 1.0, 1.2, 1.2])
	assert_eq(EnemyDifficulty.FACTORS[&"spread"], [1.3, 1.0, 0.8, 0.8])
	assert_eq(EnemyDifficulty.FACTORS[&"guidance"], [0.75, 1.0, 1.15, 1.2])
