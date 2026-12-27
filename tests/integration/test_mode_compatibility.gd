## The both-modes gate (Phase 17 t13; epic plan docs/plans/cmug256vl006dm52w4lr1k3yt/3-plan.md §2.13): **every enemy is proven to
## live, fight and die in both Open Space and Assault**, and a new enemy without that proof fails here.
##
## The table and the specs are `tests/helpers/mode_specs.gd`. Each enemy runs the shared spec (spawn, live, die once) and its
## family spec, with the same parameters in an `open_space()` and an `assault()` harness; no spec branches on the mode. The
## Carrier and the Heavy Gunship (Phase 18 t16), the Space Fortress and both tracks of the Dreadnought (Phase 20 t14) also
## run `phases`: every rung of their ladders, reached by damage.
## Routed families must also have route actions of their own, which is how they fight in a level.
##
## Every check returns messages, so each has a synthetic case that proves it can fail.
extends GutTest

const MODE_SPECS: GDScript = preload("res://tests/helpers/mode_specs.gd")
const PLAIN_ENEMY: PackedScene = preload("res://tests/helpers/fixture_plain_enemy.tscn")
const FIXTURE_PATH := "res://tests/helpers/fixture_plain_enemy.tscn"
const FIGHTER_PATH := "res://assault/scenes/enemies/fighter/fighter.tscn"
const CARRIER_PATH := "res://assault/scenes/enemies/carrier/carrier.tscn"
const GUNSHIP_PATH := "res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn"
const FORTRESS_PATH := "res://assault/scenes/enemies/space_fortress/space_fortress.tscn"
const DREADNOUGHT_PATH := "res://assault/scenes/enemies/dreadnought/dreadnought.tscn"


## Frees itself on its first tick.
class SelfFreeing extends BaseEnemy:
	func _physics_process(_delta: float) -> void:
		queue_free()


## Emits `died` twice.
class TwiceDying extends BaseEnemy:
	func _ready() -> void:
		super._ready()
		add_to_group("enemies")

	func _on_health_changed(current: int) -> void:
		super._on_health_changed(current)
		if current == 0:
			died.emit()


## The plain fixture enemy with its root script swapped for [param script].
func _synthetic(script: GDScript) -> PackedScene:
	var node := PLAIN_ENEMY.instantiate()
	node.set_script(script)
	var scene := PackedScene.new()
	assert_eq(scene.pack(node), OK)
	node.free()
	return scene


func _shared(scene: PackedScene) -> PackedStringArray:
	return await MODE_SPECS.run_in_both(self, func(h): return await MODE_SPECS.shared(h, scene, &"hull"))


# ── The gate ─────────────────────────────────────────────────────────────────────────────────────

func test_every_enemy_scene_has_an_entry_and_no_entry_is_stale() -> void:
	var scenes: PackedStringArray = MODE_SPECS.enemy_scenes()
	assert_gte(scenes.size(), 28, "the sweep must find the whole roster")
	assert_eq("\n".join(MODE_SPECS.table_problems(scenes, MODE_SPECS.SPECS)), "")


func test_every_enemy_lives_fights_and_dies_in_both_worlds(path: String = use_parameters(MODE_SPECS.SPECS.keys())) -> void:
	var problems: PackedStringArray = await MODE_SPECS.run_entry(self, load(path) as PackedScene, MODE_SPECS.SPECS[path])
	assert_eq("\n".join(problems), "", path.get_file())


## Phase 18 (IDEAS §25 / §40): the sweep above runs an entry's `phases` steps, so these two must have them.
func test_both_heavy_ships_owe_a_phases_run() -> void:
	for path: String in [CARRIER_PATH, GUNSHIP_PATH]:
		assert_true((MODE_SPECS.SPECS[path] as Dictionary).has("phases"), path.get_file() + " has a `phases` entry")


## Phase 20 t14: one run per ladder, so the Dreadnought owes one for each of its two drivers.
func test_both_bosses_owe_a_phases_run_for_each_ladder() -> void:
	for row: Array in [[FORTRESS_PATH, [&"phase_driver"]], [DREADNOUGHT_PATH, [&"phase_driver", &"engine_driver"]]]:
		var drivers: Array = MODE_SPECS.phase_runs(MODE_SPECS.SPECS[row[0]]).map(
				func(run: Dictionary) -> StringName: return run.get("driver", &"phase_driver"))
		assert_eq(drivers, row[1], (row[0] as String).get_file() + " has one `phases` run per driver")


func test_every_mover_driven_wave_builder_enemy_has_route_actions() -> void:
	var paths: PackedStringArray = MODE_SPECS.wave_builder_scenes()
	assert_true(paths.has(FIGHTER_PATH), "sanity: the WaveBuilder constants were read")
	assert_eq("\n".join(MODE_SPECS.route_problems(paths, MODE_SPECS.ROUTE_EXEMPT)), "")


# ── The gate can fail ────────────────────────────────────────────────────────────────────────────

func test_an_enemy_scene_with_no_entry_fails() -> void:
	var scenes: PackedStringArray = MODE_SPECS.enemy_scenes("res://tests/helpers")
	assert_true(scenes.has(FIXTURE_PATH), "sanity: the sweep finds a BaseEnemy scene")
	assert_string_contains("\n".join(MODE_SPECS.table_problems(scenes, MODE_SPECS.SPECS)), FIXTURE_PATH + ": no entry")


func test_a_stale_entry_fails() -> void:
	var problems: PackedStringArray = MODE_SPECS.table_problems(PackedStringArray(), {"res://gone.tscn": {}})
	assert_string_contains("\n".join(problems), "res://gone.tscn: stale")


func test_an_unreachable_phase_fails_in_both_worlds() -> void:
	var params: Dictionary = (MODE_SPECS.SPECS[FIGHTER_PATH]["params"] as Dictionary).duplicate()
	params["phases"] = [999]
	params["seconds"] = 0.5
	var scene := load(FIGHTER_PATH) as PackedScene
	var problems: PackedStringArray = await MODE_SPECS.run_in_both(self,
			func(h): return MODE_SPECS.engages(h, scene, params))
	assert_eq(problems.size(), 2, "\n".join(problems))
	assert_string_contains("\n".join(problems), "never entered phase")


func test_an_enemy_that_frees_itself_fails_in_both_worlds() -> void:
	var problems := await _shared(_synthetic(SelfFreeing))
	assert_string_contains("\n".join(problems), "[open_space] freed itself")
	assert_string_contains("\n".join(problems), "[assault] freed itself")


func test_an_enemy_that_dies_twice_fails_in_both_worlds() -> void:
	var problems := await _shared(_synthetic(TwiceDying))
	assert_string_contains("\n".join(problems), "[open_space] `died` emitted 2 times")
	assert_string_contains("\n".join(problems), "[assault] `died` emitted 2 times")


func test_a_mover_driven_enemy_without_route_actions_fails() -> void:
	var problems: PackedStringArray = MODE_SPECS.route_problems(PackedStringArray([FIXTURE_PATH]), {})
	assert_string_contains("\n".join(problems), "no route actions")
	assert_string_contains("\n".join(MODE_SPECS.route_problems(PackedStringArray(), {FIXTURE_PATH: "x"})), "stale ROUTE_EXEMPT")


## The Heavy Gunship's `phases` params with [param steps] in place of its own, run in both worlds.
func _gunship_phases(steps: Array) -> String:
	var params: Dictionary = (MODE_SPECS.SPECS[GUNSHIP_PATH]["phases"] as Dictionary).duplicate()
	params["steps"] = steps
	var scene := load(GUNSHIP_PATH) as PackedScene
	var problems: PackedStringArray = await MODE_SPECS.run_in_both(self,
			func(h): return await MODE_SPECS.phases(h, scene, params))
	return "\n".join(problems)


func test_damage_that_reaches_no_rung_fails_in_both_worlds() -> void:
	var problems := await _gunship_phases([{&"hull": 0.99}, {&"hull": 0.3}])
	assert_string_contains(problems, "[open_space] step 1")
	assert_string_contains(problems, "[assault] step 1")
	assert_string_contains(problems, "entered 0 rung(s)")
	assert_string_contains(problems, "0 snapshot key(s) changed")


func test_a_ladder_rung_with_no_step_fails() -> void:
	assert_string_contains(await _gunship_phases([{&"hull": 0.6}]), "1 step(s) for the 2 rungs")


func test_an_unknown_driver_name_fails_in_both_worlds() -> void:
	var params: Dictionary = (MODE_SPECS.SPECS[GUNSHIP_PATH]["phases"] as Dictionary).duplicate()
	params["driver"] = &"no_such_driver"
	var scene := load(GUNSHIP_PATH) as PackedScene
	var problems: PackedStringArray = await MODE_SPECS.run_in_both(self,
			func(h): return await MODE_SPECS.phases(h, scene, params))
	assert_eq(problems.size(), 2, "\n".join(problems))
	assert_string_contains("\n".join(problems), "[open_space] no driver method `no_such_driver`")
	assert_string_contains("\n".join(problems), "[assault] no driver method `no_such_driver`")


func test_a_one_key_change_fails() -> void:
	var before := {&"movement": [1], &"attacks": [1], &"visuals": [false]}
	var one := {&"movement": [1], &"attacks": [2], &"visuals": [false]}
	var two := {&"movement": [1], &"attacks": [2], &"visuals": [true]}
	assert_string_contains(MODE_SPECS.step_problem(before, one), "1 snapshot key(s) changed")
	assert_eq(MODE_SPECS.step_problem(before, two), "")
