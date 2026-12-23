## Level 1 plays out identically on every run and at any game speed (Phase 15 t22; epic plan docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md
## §2.23). An intent test over the whole route-ship stack: `WaveManager` seeds, the physics-tick level clock, `RouteFollower` and the
## route actions, the turret group's forwarded seeds, the seeded big-asteroid split, and the shake-free view.
##
## Every row replays real level data (deep_space of `level_1_layout.tscn` through `Level1Director._build_sections()`, or the small
## `tests/fixtures/layout/determinism_boundary_layout.tscn`) in a harness world with a scripted player stub, with the clock scaled so
## one physics tick is 1/60 game s at every speed (time scale and tick rate move together: only the number of idle frames per tick
## changes, which is what a frame-dependent clock would show). Per physics tick one hash is taken of every live enemy (name, position
## rounded to 0.01 px, rotation to 1e-4 rad, and the rotation of each turret mount), every asteroid, and every enemy round's position.
##
## 1. deep_space 0-12 s at 16x equals the same slice at 8x (a figure-of-eight player at about 300 px/s).
## 2. The section-boundary fixture (an ENEMIES_CLEARED section of two route fighters, then a DURATION section of route ships and a big
##    asteroid killed so it splits) at 4x and 16x: the same section start ticks, spawn ticks and hash sequence, fragments included.
## 3. deep_space 0-6 s with `CameraShake` kicked at 1.0 s and 5.0 s equals the unshaken 16x run (every reader uses the shake-free view).
## 4. Source sweeps with comments and strings blanked: no random number in the route / layout code, and every spawner of brained
##    members seeds them (a list; a spawner found and not on it fails). Each sweep has a synthetic failing line.
## 5. Boundary: a changed player track changes the hash (aimed actions really aim), so the equality above is not vacuous.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const REPLAY: GDScript = preload("res://tests/helpers/level1_slice_replay.gd")
const BOUNDARY_LAYOUT := "res://tests/fixtures/layout/determinism_boundary_layout.tscn"
const VARIANT_LAYOUT := "res://tests/fixtures/layout/difficulty_variant_layout.tscn"
const VARIANT_SECONDS := 3.0

const TICK := 1.0 / 60.0
const SLICE_SECONDS := 12.0
const SHAKE_SECONDS := 6.0
## The figure-of-eight: x amplitude 220 px at 1.36 rad/s is a 300 px/s peak.
const EIGHT_CENTRE := Vector2(640.0, 540.0)
const EIGHT_AMPLITUDE := Vector2(220.0, 90.0)
const EIGHT_OMEGA := 1.36

var _saved_scale := 1.0
var _saved_ticks := 60
var _saved_steps := 8
var _scaled := false

## Runs shared by several rows (built once in `before_all()`).
var _base_16: Dictionary
var _base_8: Dictionary
var _shaken: Dictionary
var _boundary_4: Dictionary
var _boundary_16: Dictionary


func before_all() -> void:
	_base_16 = await _run_level({"speedup": 16, "seconds": SLICE_SECONDS, "track": _eight})
	_base_8 = await _run_level({"speedup": 8, "seconds": SLICE_SECONDS, "track": _eight})
	_shaken = await _run_level({"speedup": 16, "seconds": SHAKE_SECONDS, "track": _eight, "shake_at": [1.0, 5.0]})
	_boundary_4 = await _run_boundary(4)
	_boundary_16 = await _run_boundary(16)


func after_each() -> void:
	_restore_clock()


func after_all() -> void:
	_restore_clock()


# ── Clock ────────────────────────────────────────────────────────────────────────────────────────────────────────────

func _scale_clock(speedup: int) -> void:
	_restore_clock()
	_saved_scale = Engine.time_scale
	_saved_ticks = Engine.physics_ticks_per_second
	_saved_steps = Engine.max_physics_steps_per_frame
	_scaled = true
	Engine.physics_ticks_per_second = _saved_ticks * speedup
	Engine.max_physics_steps_per_frame = _saved_steps * speedup
	Engine.time_scale = _saved_scale * speedup


func _restore_clock() -> void:
	if not _scaled:
		return
	_scaled = false
	Engine.time_scale = _saved_scale
	Engine.physics_ticks_per_second = _saved_ticks
	Engine.max_physics_steps_per_frame = _saved_steps


# ── Scripted players ─────────────────────────────────────────────────────────────────────────────────────────────────

func _eight(t: float) -> Vector2:
	return EIGHT_CENTRE + Vector2(EIGHT_AMPLITUDE.x * sin(EIGHT_OMEGA * t), EIGHT_AMPLITUDE.y * sin(2.0 * EIGHT_OMEGA * t))


## Two tracks that stay inside the camera's deadzone (it holds at its rest offset): the enemies' routes are identical under both, so a
## difference in the hash can only come from something that aimed at the player.
func _wiggle_a(t: float) -> Vector2:
	return Vector2(640.0 + 30.0 * sin(2.0 * t), 360.0 + 20.0 * sin(3.0 * t))


func _wiggle_b(t: float) -> Vector2:
	return Vector2(640.0 - 30.0 * sin(2.0 * t), 360.0 - 20.0 * sin(3.0 * t))


# ── The hash of one tick ─────────────────────────────────────────────────────────────────────────────────────────────

static func _cents(v: float) -> int:
	return roundi(v * 100.0)


static func _mrad(v: float) -> int:
	return roundi(v * 10000.0)


## `[hash, parts, enemies]` (an entity is named by its scene file, not its node name: Godot numbers an unnamed node from a counter that runs on across runs): `parts` is the readable row the hash is taken of (kept so a failure can say which entity differs).
static func _tick_row(container: Node) -> Array:
	var parts: Array = []
	var enemies := 0
	for n in container.get_children():
		if n is BaseEnemy or n is AsteroidBase:
			enemies += 1
			var p := (n as Node2D).global_position
			var row: Array = [(n as Node).scene_file_path.get_file(), _cents(p.x), _cents(p.y), _mrad((n as Node2D).rotation)]
			if n is DefenseTurret:
				for m in (n as DefenseTurret).mounts():
					row.append(_mrad(m.rotation))
			parts.append(row)
		elif n is EnemyBullet or n is EnemyRocket:
			var q := (n as Node2D).global_position
			parts.append(["round", _cents(q.x), _cents(q.y)])
	return [hash(parts), parts, enemies]


# ── Runners ──────────────────────────────────────────────────────────────────────────────────────────────────────────

## Plays `sections` (resources the caller owns) in a fresh Assault harness. Options: `speedup`, `seconds`, `track` (Callable(t) ->
## player position), `shake_at` (seconds at which `CameraShake` is kicked), `kill_rocks` (a fixture bullet kills each big asteroid
## once it is below view y 250), `compare` (a hash list: the run stops at the first tick that differs and reports it),
## `difficulty` (the mission difficulty the `WaveManager` stamps; absent = -1, stamps nothing).
## Returns `{ "hashes", "rows", "max_live", "section_starts", "spawn_ticks", "fragments", "first_diff", "ticks" }`.
func _play(sections: Array, opts: Dictionary) -> Dictionary:
	_scale_clock(int(opts["speedup"]))
	var track: Callable = opts["track"]
	var h = HARNESS.assault()
	add_child(h.root)
	(h.root.get_node("ArenaCamera") as ArenaCamera).make_current()
	h.player.global_position = track.call(0.0)
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var wm := WaveManager.new()
	wm.enemy_container = container
	wm.difficulty = int(opts.get("difficulty", -1))
	h.root.add_child(wm)
	var director := LevelDirector.new()
	director.wave_manager = wm
	h.root.add_child(director)
	var state := {"frame": 0}
	var out := {"hashes": [], "rows": [], "max_live": 0, "section_starts": [], "spawn_ticks": [], "fragments": 0,
			"first_diff": -1, "ticks": 0}
	wm.enemy_spawned.connect(func(_e: Node, _w: int) -> void: (out["spawn_ticks"] as Array).append(int(state["frame"])))
	director.section_started.connect(func(i: int, _n: StringName) -> void: (out["section_starts"] as Array).append([int(state["frame"]), i]))
	for s in sections:
		director.add_section(s)
	director.start()

	var total := roundi(float(opts["seconds"]) / TICK)
	var shake_ticks: Array[int] = []
	for s in opts.get("shake_at", []):
		shake_ticks.append(roundi(float(s) / TICK))
	var compare: Array = opts.get("compare", [])
	var killed := {}
	while int(state["frame"]) < total:
		await get_tree().physics_frame
		state["frame"] = int(state["frame"]) + 1
		var frame: int = state["frame"]
		h.player.global_position = track.call(float(frame) * TICK)
		if shake_ticks.has(frame):
			CameraShake.add(1.0)
		if bool(opts.get("kill_rocks", false)):
			for n in container.get_children():
				if n is BigAsteroid and not killed.has(n.get_instance_id()) and (n as Node2D).global_position.y >= 250.0:
					killed[n.get_instance_id()] = true
					(n as BigAsteroid).hurt_box.received_damage.emit(9999)
		var row := _tick_row(container)
		(out["hashes"] as Array).append(row[0])
		(out["rows"] as Array).append(row[1])
		out["max_live"] = maxi(int(out["max_live"]), int(row[2]))
		var small := 0
		for n in container.get_children():
			if n is SmallAsteroid:
				small += 1
		out["fragments"] = maxi(int(out["fragments"]), small)
		if not compare.is_empty() and frame <= compare.size() and int(row[0]) != int(compare[frame - 1]):
			out["first_diff"] = frame
			break
	out["ticks"] = int(state["frame"])
	h.root.queue_free()
	await get_tree().physics_frame
	await get_tree().process_frame
	_restore_clock()
	return out


func _run_level(opts: Dictionary) -> Dictionary:
	var section: LevelSection = REPLAY.section(&"deep_space")
	section.transition_in_duration = 0.0
	return await _play([section], opts)


func _run_boundary(speedup: int) -> Dictionary:
	var layout := (load(BOUNDARY_LAYOUT) as PackedScene).instantiate() as AssaultLayout
	var issues: Array = []
	var sections: Array = LayoutCompiler.compile(layout, issues)
	layout.free()
	return await _play(sections, {"speedup": speedup, "seconds": 6.0, "track": _eight, "kill_rocks": true})


## The difficulty fixture as a mission at `level` plays it: compiled at that difficulty, stamped by the `WaveManager`.
func _run_variant(level: int, compare: Array = []) -> Dictionary:
	var layout := (load(VARIANT_LAYOUT) as PackedScene).instantiate() as AssaultLayout
	var sections: Array = LayoutCompiler.compile(layout, [], level)
	layout.free()
	return await _play(sections, {"speedup": 16, "seconds": VARIANT_SECONDS, "track": _eight, "difficulty": level,
			"compare": compare})


## The first tick at which two runs differ, with the first differing entity of that tick.
func _first_difference(a: Dictionary, b: Dictionary, limit: int) -> String:
	for i in mini(mini((a["hashes"] as Array).size(), (b["hashes"] as Array).size()), limit):
		if (a["hashes"] as Array)[i] != (b["hashes"] as Array)[i]:
			var ra: Array = (a["rows"] as Array)[i]
			var rb: Array = (b["rows"] as Array)[i]
			for j in mini(ra.size(), rb.size()):
				if ra[j] != rb[j]:
					return "tick %d, entity %d: %s vs %s" % [i + 1, j, str(ra[j]), str(rb[j])]
			return "tick %d: %d vs %d entities" % [i + 1, ra.size(), rb.size()]
	return ""


# ── 1. Two clock rates ────────────────────────────────────────────────────────────────────────────────────────────────

func test_the_slice_ran_long_enough_to_mean_something() -> void:
	assert_gte((_base_16["hashes"] as Array).size(), 600, "the hash list covers at least 600 ticks")
	assert_gte(int(_base_16["max_live"]), 10, "at least 10 enemies were alive at once on some tick")
	var rounds := 0
	for row in _base_16["rows"]:
		for part in row:
			if part[0] == "round":
				rounds += 1
	assert_gt(rounds, 0, "enemy rounds are in the hash")
	assert_gt((_base_16["spawn_ticks"] as Array).size(), 10, "level data spawned ships during the slice")


func test_deep_space_is_identical_at_16x_and_8x() -> void:
	assert_eq((_base_8["hashes"] as Array).size(), (_base_16["hashes"] as Array).size(), "the same number of ticks")
	assert_eq(_base_8["spawn_ticks"], _base_16["spawn_ticks"], "every ship spawned on the same tick")
	assert_eq(_base_8["hashes"] == _base_16["hashes"], true,
			"the per-tick hash is equal; first difference: %s" % _first_difference(_base_16, _base_8, 100000))


# ── 2. The section boundary ───────────────────────────────────────────────────────────────────────────────────────────

func test_the_boundary_fixture_is_non_vacuous() -> void:
	assert_eq((_boundary_16["section_starts"] as Array).size(), 2, "both sections started")
	assert_gt(int((_boundary_16["section_starts"] as Array)[1][0]), 60, "the second section started after the first was cleared")
	assert_gte(int(_boundary_16["fragments"]), 2, "the big asteroid split and its fragments are in the hash")
	assert_gte(int(_boundary_16["max_live"]), 4, "ships of both sections were alive")
	var rounds := 0
	for row in _boundary_16["rows"]:
		for part in row:
			if part[0] == "round":
				rounds += 1
	assert_gt(rounds, 0, "the fighters' aimed bursts are in the hash")


func test_the_boundary_fixture_is_identical_at_4x_and_16x() -> void:
	assert_eq(_boundary_4["section_starts"], _boundary_16["section_starts"], "the second section starts on the same physics tick")
	assert_eq(_boundary_4["spawn_ticks"], _boundary_16["spawn_ticks"], "every ship of both sections spawned on the same tick")
	assert_eq(_boundary_4["fragments"], _boundary_16["fragments"], "the split gave the same number of fragments")
	assert_eq(_boundary_4["hashes"] == _boundary_16["hashes"], true,
			"the hash sequence across the boundary is equal; first difference: %s" % _first_difference(_boundary_16, _boundary_4, 100000))


# ── 3. Camera shake ──────────────────────────────────────────────────────────────────────────────────────────────────

func test_camera_shake_does_not_change_the_slice() -> void:
	var n := roundi(SHAKE_SECONDS / TICK)
	assert_eq((_shaken["hashes"] as Array).size(), n, "the shaken run covers 6 s")
	assert_eq((_shaken["hashes"] as Array) == (_base_16["hashes"] as Array).slice(0, n), true,
			"the shaken hash sequence equals the first 6 s of the unshaken run; first difference: %s" % _first_difference(_base_16, _shaken, n))
	assert_gte(int(_shaken["max_live"]), 4, "ships were alive while the camera shook (non-vacuity)")


# ── 4. Source sweeps ──────────────────────────────────────────────────────────────────────────────────────────────────

## `src` with every comment blanked to spaces, and, unless `keep_strings`, every string's contents too (newlines kept).
static func blank_source(src: String, keep_strings: bool) -> String:
	var out := PackedStringArray()
	var i := 0
	var n := src.length()
	var quote := ""   # the open string's delimiter ("", ", ', """ or ''')
	while i < n:
		var c := src[i]
		if quote == "":
			if c == "#":
				while i < n and src[i] != "\n":
					out.append(" ")
					i += 1
				continue
			if c == "\"" or c == "'":
				if src.substr(i, 3) == c.repeat(3):
					quote = c.repeat(3)
					out.append(quote)
					i += 3
				else:
					quote = c
					out.append(c)
					i += 1
				continue
			out.append(c)
			i += 1
		else:
			if c == "\\" and i + 1 < n:
				out.append(c + src[i + 1] if keep_strings else "  ")
				i += 2
				continue
			if src.substr(i, quote.length()) == quote:
				out.append(quote)
				i += quote.length()
				quote = ""
				continue
			if c == "\n":
				out.append(c)
			else:
				out.append(c if keep_strings else " ")
			i += 1
	return "".join(out)


static func _scripts_under(dir: String, into: PackedStringArray) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		if not sub.begins_with("."):
			_scripts_under(dir.path_join(sub), into)
	for f in d.get_files():
		if f.ends_with(".gd"):
			into.append(dir.path_join(f))


static func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_as_text() if f != null else ""


static func _rng_regex() -> RegEx:
	var re := RegEx.new()
	re.compile("\\b(randf|randi|randomize|rand_from_seed|RandomNumberGenerator)|\\brng\\.")
	return re


## Lines of `src` (comments and strings blanked) that draw or hold a random number.
static func random_lines(src: String) -> Array[int]:
	var out: Array[int] = []
	var re := _rng_regex()
	var lines := blank_source(src, false).split("\n")
	for i in lines.size():
		if re.search(lines[i]) != null:
			out.append(i + 1)
	return out


## Every file the RNG sweep covers: each `*_route_actions.gd` under assault/ and global/, `assault/scenes/systems/routes/*` and
## `assault/layout/*` (recursive).
static func rng_swept_files() -> PackedStringArray:
	var all := PackedStringArray()
	_scripts_under("res://assault", all)
	_scripts_under("res://global", all)
	var out := PackedStringArray()
	for p in all:
		if p.ends_with("_route_actions.gd") or p.begins_with("res://assault/scenes/systems/routes/") or p.begins_with("res://assault/layout/"):
			out.append(p)
	return out


func test_route_and_layout_code_draws_no_random_number() -> void:
	var files := rng_swept_files()
	assert_gte(files.size(), 20, "the sweep finds the route actions, the route code and the layout code")
	var found := 0
	for p in files:
		if _read(p).find("rand") == -1 and _read(p).find("rng") == -1:
			continue
		found += 1
		var lines := random_lines(_read(p))
		assert_eq(lines, [] as Array[int], "%s draws no random number (lines)" % p)
	gut.p("rng sweep: %d files, %d mention rand / rng text (comments and strings)" % [files.size(), found])


func test_the_rng_sweep_rejects_a_synthetic_line_and_ignores_comments_and_strings() -> void:
	assert_eq(random_lines("func f():\n\tvar x := randf()\n"), [2] as Array[int], "randf()")
	assert_eq(random_lines("func f():\n\treturn randi_range(1, 2)\n"), [2] as Array[int], "randi_range")
	assert_eq(random_lines("func f():\n\trandomize()\n"), [2] as Array[int], "randomize")
	assert_eq(random_lines("var r := RandomNumberGenerator.new()\n"), [1] as Array[int], "RandomNumberGenerator")
	assert_eq(random_lines("func f():\n\treturn rng.randf()\n"), [2] as Array[int], "rng.")
	assert_eq(random_lines("# randf() in a comment\nvar s := \"randi()\"\nvar t := 'rng.x'\nvar u := \"\"\"\nrandf()\n\"\"\"\n"), [] as Array[int],
			"comments and strings are blanked")
	assert_eq(random_lines("var s := \"a # b\"\nvar x := randf() # tail\n"), [2] as Array[int], "a # inside a string is not a comment")
	assert_eq(random_lines("var operand := 1\nvar brandish := 2\n"), [] as Array[int], "a word that only contains the letters is fine")


## The scripts that spawn brained members into an enemy or escort container and **must** seed them: path -> `{ task, ordered }`.
## `ordered`: the function that instantiates and adds the child also names a seed before its `add_child` (a spawner whose children
## carry no brain of their own seeds a private generator instead).
const SEEDED := {
	"res://assault/scenes/structures/turret_group/turret_group.gd": {"task": "t5: member_seed per slot", "ordered": true},
	"res://assault/scenes/hazards/big_asteroid/big_asteroid.gd": {"task": "t10: a seeded split generator", "ordered": false},
	"res://global/boss/boss_reinforcements.gd": {"task": "t18: escort seeds from the boss seed (the bays' launcher)", "ordered": true},
	"res://assault/scenes/enemies/carrier/carrier_hangars.gd": {"task": "t17: hangar children", "ordered": true},
	"res://assault/scenes/enemies/laser_tender/laser_tender.gd": {"task": "t16: the launched pair (`_make_drone()` instantiates, both launch functions seed before their add_child)", "ordered": false},
	"res://assault/scenes/enemies/twin_laser_drone/twin_laser_pair_spawn.gd": {"task": "Phase 8 t14: the hub pair (rng_seed, +1)", "ordered": true},
	"res://assault/scenes/systems/wave_manager/wave_manager.gd": {"task": "t5: the stamper itself", "ordered": true},
}
## Scripts the sweep finds that spawn nothing a brain drives, with the reason.
const EXEMPT := {
	"res://assault/scenes/enemies/dreadnought/dreadnought.gd": "spawns visual-only DreadnoughtChunks (own generator, seeded from the brain seed)",
	"res://assault/scenes/levels/edelia/1/level_1_director.gd": "spawns level lasers, the opening wall and the debrief (no brain); ships go through WaveManager",
}


## True when `src` instantiates a scene and adds it to an enemy / escort container (comments blanked).
static func is_spawner(src: String) -> bool:
	var code := blank_source(src, true)
	if code.find(".instantiate()") == -1 or code.find("add_child") == -1:
		return false
	for marker in ["enemy_container", "EnemyContainer", "EscortContainer", "enemy_spawned"]:
		if code.find(marker) != -1:
			return true
	return false


## The functions of `src` (comments blanked) that instantiate and add a child: true when every one names `seed` before its last `add_child`.
static func spawner_functions_seed(src: String) -> bool:
	var code := blank_source(src, true)
	var starts: Array[int] = []
	var at := 0
	while true:
		var i := code.find("func ", at)
		if i == -1:
			break
		if i == 0 or code[i - 1] == "\n" or code[i - 1] == "\t" or code.substr(maxi(i - 7, 0), 7) == "static ":
			starts.append(i)
		at = i + 5
	var checked := 0
	for k in starts.size():
		var body := code.substr(starts[k], (starts[k + 1] if k + 1 < starts.size() else code.length()) - starts[k])
		if body.find(".instantiate()") == -1 or body.find("add_child") == -1:
			continue
		checked += 1
		var last_add := body.rfind("add_child")
		if body.substr(0, last_add).to_lower().find("seed") == -1:
			return false
	return checked > 0


func test_every_spawner_of_brained_members_seeds_them() -> void:
	var all := PackedStringArray()
	_scripts_under("res://assault", all)
	_scripts_under("res://global", all)
	var found: Array[String] = []
	for p in all:
		var src := _read(p)
		if src.find(".instantiate()") == -1 or src.find("add_child") == -1:
			continue
		if is_spawner(src):
			found.append(p)
	assert_gte(found.size(), SEEDED.size(), "the sweep finds the spawners")
	for p in found:
		assert_true(SEEDED.has(p) or EXEMPT.has(p), "%s spawns into an enemy container: seed it and list it in SEEDED, or exempt it with a reason" % p)
	for p: String in SEEDED:
		assert_true(found.has(p), "%s (%s) is still found by the sweep" % [p, SEEDED[p]["task"]])
		var src := _read(p)
		assert_true(src.find("rng_seed") != -1 or src.find("stamp_seed") != -1, "%s names a seed" % p)
		if bool(SEEDED[p]["ordered"]):
			assert_true(spawner_functions_seed(src), "%s: each spawning function names its seed before its add_child" % p)
	for p: String in EXEMPT:
		assert_true(found.has(p), "%s (exempt: %s) is still found by the sweep, so the exemption is live" % [p, EXEMPT[p]])
	assert_false(SEEDED.has("res://assault/scenes/structures/laser_fence/laser_fence.gd"), "LaserFence instantiates nothing: it is not a spawner")


func test_the_spawner_sweep_rejects_a_synthetic_unseeded_spawner() -> void:
	var bad := "extends Node\nfunc spawn():\n\tvar e := scene.instantiate()\n\tenemy_container.add_child(e)\n"
	assert_true(is_spawner(bad), "an unlisted spawner is found")
	assert_false(spawner_functions_seed(bad), "and its function names no seed")
	var good := "extends Node\nfunc spawn():\n\tvar e := scene.instantiate()\n\tWaveManager.stamp_seed(e, 5)\n\tenemy_container.add_child(e)\n"
	assert_true(spawner_functions_seed(good), "a function that seeds before its add_child passes")
	var late := "extends Node\nfunc spawn():\n\tvar e := scene.instantiate()\n\tenemy_container.add_child(e)\n\tvar seed := 1\n"
	assert_false(spawner_functions_seed(late), "a seed written only after the add_child does not count")
	var commented := "extends Node\nfunc spawn():\n\t# seed it later\n\tvar e := scene.instantiate()\n\tenemy_container.add_child(e)\n"
	assert_false(spawner_functions_seed(commented), "a comment naming a seed does not count")
	assert_false(is_spawner("extends Node\nfunc f():\n\tvar e := scene.instantiate()\n\tadd_child(e)\n"), "a scene added elsewhere is not an enemy spawner")


# ── 5. A changed player track changes the hash ────────────────────────────────────────────────────────────────────────

func test_changing_the_player_track_changes_the_hash() -> void:
	var a: Dictionary = await _run_level({"speedup": 16, "seconds": SHAKE_SECONDS, "track": _wiggle_a})
	var b: Dictionary = await _run_level({"speedup": 16, "seconds": SHAKE_SECONDS, "track": _wiggle_b, "compare": a["hashes"]})
	assert_gte((a["hashes"] as Array).size(), 360, "the reference run covers 6 s")
	assert_gt(int(b["first_diff"]), 0, "the runs differ on some tick (the run stopped there)")
	assert_lt(int(b["ticks"]), (a["hashes"] as Array).size(), "and stopped before the end of the slice")
	gut.p("player-track boundary: first differing tick %d of %d" % [int(b["first_diff"]), (a["hashes"] as Array).size()])


# ── 6. The mission difficulty (Phase 16 t10a) ─────────────────────────────────────────────────────────────────────────

func test_an_easy_mission_is_identical_on_every_run_and_differs_from_a_normal_one() -> void:
	var easy: Dictionary = await _run_variant(EnemyDifficulty.Level.EASY)
	var again: Dictionary = await _run_variant(EnemyDifficulty.Level.EASY)
	var ticks := roundi(VARIANT_SECONDS / TICK)
	assert_eq((easy["hashes"] as Array).size(), ticks, "the reference run covers the slice")
	assert_eq((again["hashes"] as Array) == (easy["hashes"] as Array), true,
			"Easy twice gives equal hashes; first difference: %s" % _first_difference(easy, again, ticks))
	var rounds := 0
	for row in easy["rows"]:
		for part in row:
			if part[0] == "round":
				rounds += 1
	assert_gt(rounds, 0, "enemy rounds are in the hash (non-vacuity)")
	var normal: Dictionary = await _run_variant(EnemyDifficulty.Level.NORMAL, easy["hashes"])
	assert_gt(int(normal["first_diff"]), 0, "the Normal mission differs from the Easy one on some tick")
