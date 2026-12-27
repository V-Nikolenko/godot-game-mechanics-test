## Intent tests for Phase 16 t10a (epic plan docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md §2.12, §4.10): an Assault mission
## plays at the difficulty it started with, and dropping a masked spawn moves no seed.
##
## The fixture `tests/fixtures/layout/difficulty_variant_layout.tscn` holds, in one wave: a Very-Hard-only swarm drone, then an OWN
## fighter (its own brain, so it takes the mission difficulty), then a route fighter (always Normal) with an Easy-only burst cue; and a
## laser-column event that is not on Easy. The compile rows are in `test_layout_compiler.gd`, the replay rows in
## `test_assault_determinism.gd`.
##
## `WaveManager` rows are hand-ticked. The `Level1Director` rows run the real script with its `difficulty_override` and `layout_path`
## seams over the fixture.
##
## Level 1's own variants (t12, §2.15 / §4.13) are at the end: which content each difficulty flies, compared against Normal. No row
## names a variant, so the owner may move them; lint cleanliness at all four is `test_layout_lint.gd`'s sweep.
##
## Phase 20 t13 (plan docs/plans/cmug352ue00egm52wcypbbwit/3-plan.md §2.13) is the exception: its rows name the linked pair that takes the
## lone jamming tower's place on Hard and Very Hard. Its two added cues are flown in `test_level1_patterns.gd`.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const DIRECTOR_SCRIPT: GDScript = preload("res://assault/scenes/levels/edelia/1/level_1_director.gd")
const VARIANT_LAYOUT := "res://tests/fixtures/layout/difficulty_variant_layout.tscn"
const LEVEL_1 := "res://assault/scenes/levels/edelia/1/level_1_layout.tscn"
const TEMPLATES := "res://assault/layout/templates/%s.tres"
## Level 1's difficulty-only spawns -> the route template each is placed from.
const LEVEL_1_ADDED := {"SwarmDroneHard": "drone_dive_top", "FighterHard": "fighter_side_pass_left",
		"RamCorvetteVeryHard": "ram_line_charge_top"}
## Level 1's sections and their wave counts, recorded before the difficulty variants were authored (t12). A new wave or section
## would move the seeds of everything after it.
const LEVEL_1_WAVES: Array = [["deep_space", 32], ["asteroid_belt", 7], ["station_assault", 1], ["planet_approach", 33],
		["cloud_descent", 24]]
const TURRET_GROUP := "res://assault/scenes/structures/turret_group/presets/assault_pair.tscn"
const DT := 1.0 / 64.0
## The one Normal spawn Hard does not keep, and what stands in its place: level 1's 62 s jamming tower comes with two linked turrets on
## Hard and Very Hard, and the pair's slot is that same tower (Phase 20 t13). Not a general exemption.
const LEVEL_1_SWAPPED := {"planet_approach/W19_62_0s/JammingStructure": "planet_approach/W19_62_0s/JammedPair"}
const LONE_TOWER := &"planet_approach/W19_62_0s/JammingStructure"
const LINKED_PAIR := &"planet_approach/W19_62_0s/JammedPair"
## Everything Phase 20 t13 added to the layout, and everything whose mask it narrowed.
const T13_ADDED := ["PlanetApproach/W19_62_0s/JammedPair", "PlanetApproach/W20_65_0s/Carrier/CueVeryHard",
		"CloudDescent/W19_62_0s/HeavyGunship/CueVeryHard"]
const T13_MASKED := ["PlanetApproach/W19_62_0s/JammingStructure", "PlanetApproach/W20_65_0s/Carrier/Cue7"]

var _level_1_cache := {}
var _wm: WaveManager
var _container: Node2D
var _harness: RefCounted
var _spawned: Array[Node] = []


func before_each() -> void:
	_harness = HARNESS.assault()
	add_child_autofree(_harness.root)
	(_harness.root.get_node("ArenaCamera") as ArenaCamera).make_current()
	_harness.player.global_position = Vector2(640.0, 540.0)
	_container = Node2D.new()
	_container.name = "EnemyContainer"
	_harness.root.add_child(_container)
	_wm = WaveManager.new()
	_wm.enemy_container = _container
	_harness.root.add_child(_wm)
	_wm.set_physics_process(false)
	_spawned = []
	_wm.enemy_spawned.connect(func(e: Node, _w: int) -> void: _spawned.append(e))


func after_each() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.NORMAL)
	var hud := get_tree().root.get_node_or_null("HUD")
	if hud != null:
		hud.queue_free()


# ── helpers ──────────────────────────────────────────────────────────────────────────────────────────────────────────

func _compile(level: int) -> Array[LevelSection]:
	var layout := (load(VARIANT_LAYOUT) as PackedScene).instantiate() as AssaultLayout
	var out := LayoutCompiler.compile(layout, [], level)
	layout.free()
	return out


## Compiles the fixture at `level`, loads it into the hand-ticked `WaveManager` and ticks its 0 s wave.
func _spawn_wave(level: int) -> void:
	_spawned.clear()
	_wm.load_section(_compile(level)[0].waves)
	_wm.advance(DT)


func _is_route_ship(node: Node) -> bool:
	return node.get_node_or_null(^"RouteFollower") != null


## The OWN fighter: the one spawned ship with no follower.
func _own() -> BaseEnemy:
	for n in _spawned:
		if not _is_route_ship(n):
			return n as BaseEnemy
	return null


## The route fighter (the gunner), told from the Very Hard swarm drone by its scene.
func _gunner() -> BaseEnemy:
	for n in _spawned:
		if _is_route_ship(n) and n.scene_file_path.ends_with("fighter.tscn"):
			return n as BaseEnemy
	return null


func _turret_group_members(difficulty: int) -> Array[Node2D]:
	_wm.difficulty = difficulty
	var group := _wm.spawn_now({"ship": {"scene": load(TURRET_GROUP)}, "offset": Vector2(0.0, -100.0)}) as TurretGroup
	assert_not_null(group, "precondition: the group spawned")
	group.spawn_members()
	return group.members()


# ── Seeds ────────────────────────────────────────────────────────────────────────────────────────────────────────────

func test_a_dropped_spawn_does_not_shift_the_runtime_seed_of_the_ship_after_it() -> void:
	# The fixture's first wave of its first section: wave 0, unfiltered entry 1, slot 0.
	var want := WaveManager.spawn_seed(_wm.level_seed, 0, 0, 1, 0)
	assert_ne(want, WaveManager.spawn_seed(_wm.level_seed, 0, 0, 0, 0), "precondition: the list position would seed it differently")
	var seeds := {}
	for level: int in [EnemyDifficulty.Level.EASY, EnemyDifficulty.Level.NORMAL, EnemyDifficulty.Level.VERY_HARD]:
		var wm := WaveManager.new()
		wm.enemy_container = _container
		_harness.root.add_child(wm)
		wm.set_physics_process(false)
		var got: Array[Node] = []
		wm.enemy_spawned.connect(func(e: Node, _w: int) -> void: got.append(e))
		wm.load_section(_compile(level)[0].waves)
		wm.advance(DT)
		assert_eq(got.size(), 3 if level == EnemyDifficulty.Level.VERY_HARD else 2, "difficulty %d" % level)
		for n in got:
			if not _is_route_ship(n):
				seeds[level] = n.get_node("Brain").get(&"rng_seed")
		wm.queue_free()
	assert_eq(seeds.get(EnemyDifficulty.Level.EASY), want)
	assert_eq(seeds.get(EnemyDifficulty.Level.NORMAL), want)
	assert_eq(seeds.get(EnemyDifficulty.Level.VERY_HARD), want, "with the masked spawn present too")


# ── The stamp ────────────────────────────────────────────────────────────────────────────────────────────────────────

func test_the_wave_managers_difficulty_beats_the_live_setting_and_a_route_ship_stays_normal() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.HARD)
	_wm.difficulty = EnemyDifficulty.Level.EASY
	_spawn_wave(EnemyDifficulty.Level.EASY)
	assert_not_null(_own())
	assert_not_null(_gunner())
	if _own() == null or _gunner() == null:
		return
	assert_eq(_own().difficulty_level(), EnemyDifficulty.Level.EASY, "the OWN ship takes the mission's difficulty")
	assert_eq(_gunner().difficulty_level(), EnemyDifficulty.Level.NORMAL, "a route ship is always Normal")


func test_with_no_mission_difficulty_nothing_is_stamped() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.HARD)
	assert_eq(_wm.difficulty, -1, "the default")
	_spawn_wave(EnemyDifficulty.Level.NORMAL)
	assert_not_null(_own())
	if _own() == null:
		return
	assert_eq(_own().difficulty_override, -1)
	assert_eq(_own().difficulty_level(), EnemyDifficulty.Level.HARD, "it reads the live setting, as before")


func test_a_turret_group_gives_its_members_the_mission_difficulty() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.HARD)
	var members := _turret_group_members(EnemyDifficulty.Level.EASY)
	assert_eq(members.size(), 3, "two turrets and a power source")
	for m in members:
		assert_eq((m as BaseEnemy).difficulty_level(), EnemyDifficulty.Level.EASY, String(m.name))


func test_a_turret_group_with_no_mission_difficulty_leaves_its_members_on_the_live_setting() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.HARD)
	var members := _turret_group_members(-1)
	assert_eq(members.size(), 3)
	for m in members:
		assert_eq((m as BaseEnemy).difficulty_override, -1, String(m.name))
		assert_eq((m as BaseEnemy).difficulty_level(), EnemyDifficulty.Level.HARD, String(m.name))


# ── The director ─────────────────────────────────────────────────────────────────────────────────────────────────────

## The real director script over the fixture, outside its `_ready()` until the caller adds it to the tree.
func _director(override: int) -> Node:
	var sections := LevelDirector.new()
	sections.wave_manager = _wm
	_harness.root.add_child(sections)
	var level := Node.new()
	level.set_script(DIRECTOR_SCRIPT)
	level.set(&"director", sections)
	level.set(&"wave_manager", _wm)
	level.set(&"layout_path", VARIANT_LAYOUT)
	level.set(&"difficulty_override", override)
	return level


func test_a_mission_compiles_and_stamps_at_the_directors_difficulty() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.HARD)
	_wm.set_physics_process(true)
	_harness.root.add_child(_director(EnemyDifficulty.Level.EASY))
	for i in 3:
		await get_tree().physics_frame
	assert_eq(_wm.difficulty, EnemyDifficulty.Level.EASY)
	assert_eq(_spawned.size(), 2, "the Very Hard spawn is not in an Easy mission")
	assert_not_null(_own())
	assert_not_null(_gunner())
	if _own() == null or _gunner() == null:
		return
	assert_eq(_own().difficulty_level(), EnemyDifficulty.Level.EASY, "not the live Hard")
	assert_eq(_gunner().difficulty_level(), EnemyDifficulty.Level.NORMAL)
	assert_eq((_gunner().get_node("RouteFollower") as RouteFollower).route.cues.size(), 1, "the Easy-only cue is flown")


func test_a_mission_keeps_the_difficulty_it_started_with() -> void:
	EnemyDifficulty.set_override(EnemyDifficulty.Level.HARD)
	_wm.set_physics_process(true)
	_harness.root.add_child(_director(-1))
	assert_eq(_wm.difficulty, EnemyDifficulty.Level.HARD, "no override: the game's difficulty, read once at load")
	EnemyDifficulty.set_override(EnemyDifficulty.Level.EASY)  # changed in Settings mid-mission
	for i in 3:
		await get_tree().physics_frame
	assert_eq(_wm.difficulty, EnemyDifficulty.Level.HARD)
	assert_not_null(_own())
	if _own() == null:
		return
	assert_eq(_own().difficulty_level(), EnemyDifficulty.Level.HARD)


func test_the_director_builds_sections_and_events_at_its_difficulty() -> void:
	var want := {
		EnemyDifficulty.Level.EASY: {"entries": 2, "events": 0},
		EnemyDifficulty.Level.NORMAL: {"entries": 2, "events": 1},
		EnemyDifficulty.Level.VERY_HARD: {"entries": 3, "events": 1},
	}
	for level: int in want:
		var d := _director(level)
		var sections: Array = d.call(&"_build_sections")
		var schedules: Dictionary = d.call(&"_build_schedules")
		assert_eq(sections.size(), 1, "difficulty %d" % level)
		assert_eq(sections[0].waves[0].entries.size(), want[level]["entries"], "entries at difficulty %d" % level)
		assert_eq((schedules.get(&"main", []) as Array).size(), want[level]["events"], "events at difficulty %d" % level)
		d.free()


## Level 1 itself: the director's Easy sections are the compiler's Easy sections (section and entry counts).
func test_level_1_at_easy_is_the_compilers_easy_level() -> void:
	var d: Node = DIRECTOR_SCRIPT.new()
	d.set(&"difficulty_override", EnemyDifficulty.Level.EASY)
	var sections: Array = d.call(&"_build_sections")
	d.free()
	var layout := (load("res://assault/scenes/levels/edelia/1/level_1_layout.tscn") as PackedScene).instantiate() as AssaultLayout
	var compiled := LayoutCompiler.compile(layout, [], EnemyDifficulty.Level.EASY)
	layout.free()
	assert_eq(sections.size(), 5)
	assert_eq(sections.size(), compiled.size())
	for i in mini(sections.size(), compiled.size()):
		var got := 0
		for w: WaveResource in (sections[i] as LevelSection).waves:
			got += w.entries.size()
		var expected := 0
		for w: WaveResource in compiled[i].waves:
			expected += w.entries.size()
		assert_eq(got, expected, "section %s" % compiled[i].section_name)


# ── Level 1's variants (t12) ─────────────────────────────────────────────────────────────────────────────────────────

## Level 1 compiled at `level`, once per difficulty for this file (gate time). Read only.
func _level_1(level: int) -> Array[LevelSection]:
	if not _level_1_cache.has(level):
		var layout := (load(LEVEL_1) as PackedScene).instantiate() as AssaultLayout
		_level_1_cache[level] = LayoutCompiler.compile(layout, [], level)
		layout.free()
	return _level_1_cache[level]


## Level 1's route ships at `level`: copy name (with its wave) -> the cue actions it flies, formations, trains and mirrors expanded.
## A second copy under one name (a formation slot) is keyed `<name>#<n>`.
func _level_1_copies(level: int) -> Dictionary:
	var out := {}
	for section: LevelSection in _level_1(level):
		for wave: WaveResource in section.waves:
			for entry: SpawnEntryResource in wave.entries:
				if entry.route == null:
					continue
				for copy: Dictionary in LayoutCompiler.copies(entry, wave.trigger_time):
					var key := String(copy["name"])
					var n := 1
					while out.has(key):
						n += 1
						key = "%s#%d" % [copy["name"], n]
					var cues: Array[String] = []
					for cue: RouteCue in (copy["route"] as EnemyRoute).cues:
						cues.append(String(cue.action))
					out[key] = cues
	return out


func _cue_count(copies: Dictionary) -> int:
	var n := 0
	for key: String in copies:
		n += (copies[key] as Array).size()
	return n


## Asserts every copy of `less` is in `more` with at least as many cues. A copy `more` lacks may stand in it under its `swapped` name.
func _assert_contains(more: Dictionary, less: Dictionary, label: String, swapped: Dictionary = {}) -> void:
	var missing: Array[String] = []
	for key: String in less:
		var at := key if more.has(key) else String(swapped.get(key, key))
		if not more.has(at) or (more[at] as Array).size() < (less[key] as Array).size():
			missing.append(key)
	assert_eq(missing, [] as Array[String], label)


func test_level_1_normal_keeps_its_sections_waves_and_seed_positions() -> void:
	var sections := _level_1(EnemyDifficulty.Level.NORMAL)
	var got: Array = []
	var moved: Array[String] = []
	var checked := 0
	for section in sections:
		got.append([String(section.section_name), section.waves.size()])
		for wave: WaveResource in section.waves:
			for i in wave.entries.size():
				checked += 1
				if wave.entries[i].seed_index != i:
					moved.append(String(wave.entries[i].spawn_name))
	assert_eq(got, LEVEL_1_WAVES, "no new wave or section")
	assert_gt(checked, 250, "non-vacuity")
	assert_eq(moved, [] as Array[String], "a difficulty-only spawn goes last in its wave, so no Normal seed moves")


## Plan §2.15: an added spawn is its family template placed by `LayoutTimelineModel.place()` at its entry point: same
## points, handles (a burst's nose follows the incoming tangent), speed, holds and cue actions.
func test_level_1_added_spawns_are_their_placed_templates() -> void:
	var found := {}
	for section: LevelSection in _level_1(EnemyDifficulty.Level.VERY_HARD):
		for wave: WaveResource in section.waves:
			for entry: SpawnEntryResource in wave.entries:
				var spawn := String(entry.spawn_name).get_file()
				if not LEVEL_1_ADDED.has(spawn):
					continue
				found[spawn] = true
				var template := load(TEMPLATES % LEVEL_1_ADDED[spawn]) as EnemyRoute
				var placed := LayoutTimelineModel.place(template, entry.route.curve.get_point_position(0))
				assert_eq(_route_data(entry.route), _route_data(placed), "%s is %s placed" % [spawn, LEVEL_1_ADDED[spawn]])
	assert_eq(found.size(), LEVEL_1_ADDED.size(), "non-vacuity: every added spawn is compiled at Very Hard")


func _route_data(route: EnemyRoute) -> Dictionary:
	var points: Array = []
	for i in route.curve.point_count:
		points.append([route.curve.get_point_position(i), route.curve.get_point_in(i), route.curve.get_point_out(i)])
	var holds: Array = []
	for stop: RouteStop in route.stops:
		holds.append(stop.hold)
	var cues: Array = []
	for cue: RouteCue in route.cues:
		cues.append([cue.stop, cue.offset, cue.action])
	return {"points": points, "speed": route.speed, "holds": holds, "cues": cues}


func test_level_1_is_lighter_on_easy_and_busier_on_hard_and_very_hard() -> void:
	var easy := _level_1_copies(EnemyDifficulty.Level.EASY)
	var normal := _level_1_copies(EnemyDifficulty.Level.NORMAL)
	var hard := _level_1_copies(EnemyDifficulty.Level.HARD)
	var very_hard := _level_1_copies(EnemyDifficulty.Level.VERY_HARD)
	_assert_contains(normal, easy, "Easy adds nothing")
	_assert_contains(hard, normal, "Hard keeps everything Normal has", LEVEL_1_SWAPPED)
	_assert_contains(very_hard, hard, "Very Hard keeps everything Hard has")
	var silenced := 0
	for key: String in normal:
		if not easy.has(key) or (easy[key] as Array).size() < (normal[key] as Array).size():
			silenced += 1
	assert_gte(silenced, 2, "Easy drops at least two coordinated attacks")
	assert_gt(hard.size() + _cue_count(hard), normal.size() + _cue_count(normal), "Hard adds a spawn or a cue")
	assert_gt(very_hard.size() + _cue_count(very_hard), hard.size() + _cue_count(hard), "Very Hard adds one more")
	gut.p("level 1 ships/cues: easy %d/%d, normal %d/%d, hard %d/%d, very hard %d/%d" % [easy.size(), _cue_count(easy),
			normal.size(), _cue_count(normal), hard.size(), _cue_count(hard), very_hard.size(), _cue_count(very_hard)])


# ── Level 1's linked jamming tower (Phase 20 t13) ────────────────────────────────────────────────────────────────────

## Spawn name -> everything a compile fixes about it: scene, seed position, delay and the route with its cues.
func _describe(sections: Array[LevelSection]) -> Array:
	var out: Array = []
	for section in sections:
		for wave: WaveResource in section.waves:
			for entry: SpawnEntryResource in wave.entries:
				var row: Array = [String(entry.spawn_name), entry.ship_scene.resource_path, entry.seed_index, entry.spawn_delay, entry.motion]
				if entry.route != null:
					row.append(_route_data(entry.route))
					row.append(entry.route.cues.map(func(cue: RouteCue) -> Dictionary: return cue.params))
				out.append(row)
	return out


func test_level_1_normal_is_the_layout_without_the_phase_20_additions() -> void:
	var layout := (load(LEVEL_1) as PackedScene).instantiate() as AssaultLayout
	for path: String in T13_ADDED:
		var node := layout.get_node_or_null(path)
		assert_not_null(node, path)
		if node != null:
			node.get_parent().remove_child(node)
			node.free()
	for path: String in T13_MASKED:
		var node := layout.get_node(path)
		assert_ne(int(node.get(&"difficulty_mask")), EnemyDifficulty.MASK_ALL, "precondition: %s is masked" % path)
		node.set(&"difficulty_mask", EnemyDifficulty.MASK_ALL)
	var without := _describe(LayoutCompiler.compile(layout, [], EnemyDifficulty.Level.NORMAL))
	layout.free()
	var got := _describe(_level_1(EnemyDifficulty.Level.NORMAL))
	assert_eq(got.size(), without.size(), "no spawn more or less")
	var moved: Array[String] = []
	for i in mini(got.size(), without.size()):
		if str(got[i]) != str(without[i]):
			moved.append(String(got[i][0]))
	assert_eq(moved, [] as Array[String], "same entries, cues and seed positions")


## The compiled wave of `spawn` at `level` (the one that holds the tower, whichever of the two it is).
func _tower_wave(level: int) -> WaveResource:
	for section in _level_1(level):
		for wave: WaveResource in section.waves:
			for entry: SpawnEntryResource in wave.entries:
				if entry.spawn_name == LONE_TOWER or entry.spawn_name == LINKED_PAIR:
					return wave
	return null


func test_level_1_has_one_tower_at_every_difficulty_and_two_linked_turrets_on_hard_and_very_hard() -> void:
	var lone_at := Vector2.INF
	for level: int in EnemyDifficulty.Level.values():
		var linked := level >= EnemyDifficulty.Level.HARD
		var wave := _tower_wave(level)
		assert_not_null(wave, "difficulty %d" % level)
		if wave == null:
			continue
		var names: Array[StringName] = []
		var tower: SpawnEntryResource = null
		for entry: SpawnEntryResource in wave.entries:
			if entry.spawn_name == LONE_TOWER or entry.spawn_name == LINKED_PAIR:
				names.append(entry.spawn_name)
				tower = entry
		assert_eq(names, [LINKED_PAIR if linked else LONE_TOWER] as Array[StringName], "difficulty %d" % level)
		var at := tower.route.curve.get_point_position(0)
		if not linked:
			lone_at = at
		else:
			assert_eq(at, lone_at, "the pair stands at the lone tower's point")
			assert_eq(wave.entries[wave.entries.size() - 1].spawn_name, LINKED_PAIR, "last in its wave: no seed moves")

		# The wave flown: what is really alive.
		var container := Node2D.new()
		_harness.root.add_child(container)
		_wm.enemy_container = container
		var at_once := wave.duplicate() as WaveResource
		at_once.trigger_time = 0.0
		_wm.load_section([at_once])
		_wm.advance(DT)
		for child in container.get_children():
			if child is TurretGroup:
				(child as TurretGroup).spawn_members()
		var towers := container.get_children().filter(func(n: Node) -> bool: return n is JammingStructure)
		var turrets := container.get_children().filter(func(n: Node) -> bool: return n is DefenseTurret)
		assert_eq(towers.size(), 1, "difficulty %d: one tower" % level)
		assert_eq(turrets.size(), 2 if linked else 0, "difficulty %d: turrets" % level)
		for child in container.get_children():
			if child is TurretGroup:
				assert_true((child as TurretGroup).is_jammer_linked(), "difficulty %d: the tower helps them" % level)
		_harness.root.remove_child(container)
		container.free()
