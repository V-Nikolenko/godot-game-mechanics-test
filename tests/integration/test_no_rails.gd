## Gate: the old path mover is gone and nothing names it again (Phase 15 t23, plan §2.24).
##
## Sweeps every `.gd` / `.tscn` / `.tres` outside `addons/`, `docs/` and `.godot/` for the deleted class names, and every `.gd`
## for a call of one of `WaveBuilder`'s deleted builder methods on a builder receiver. Comments and string literals are blanked
## in `.gd` files first (a `;` comment line is dropped in scene / resource files). A bare `.move(` is NOT matched: the player's
## `move_state.move(...)` is a different API. A second sweep keeps `WORLD_SCALE` out of movement code: outside `tests/` it may
## appear in code only in the allowlist below.
##
## This file's own pattern table is excluded from the sweeps (it has to spell the names).
extends GutTest

const SELF := "res://tests/integration/test_no_rails.gd"

const DELETED_NAMES: Array[String] = [
	"EnemyPathMover", "MovementResource", "StraightMovement", "ArcMovement", "SineMovement", "HoldMovement",
	"SequenceMovement", "USweepMovement", "CurveMovement", "PlayerFocusMovement",
]

const BUILDER_CALL := "\\b(b|builder|cfg|spawn|SpawnConfig)\\s*\\)?\\s*\\.\\s*(move|free_after|look_in_travel_direction|look_at_angle|shoot_forward|shoot_at_player)\\s*\\("
const AT_CHAIN := "\\.at\\([^)]*\\)[^\\n]*\\.(move|free_after)\\("

## Files outside `tests/` that may name `WORLD_SCALE` in code, and why.
const WORLD_SCALE_ALLOWED := {
	"res://assault/scenes/systems/arena_camera.gd": "defines it",
	"res://assault/scenes/systems/wave_builder.gd": "design units and formations",
	"res://assault/scenes/systems/wave_manager/wave_manager.gd": "design units and formations",
	"res://assault/layout/layout_compiler.gd": "the base_offset back-conversion",
	"res://global/resources/attack/radial_attack_pattern.gd": "pre-existing, not movement",
	"res://global/boss/boss_death_sequence.gd": "pre-existing, not movement",
}

var _files: Array[String] = []
## Path -> its blanked text: blanking walks every character, and three sweeps read the same files (gate-time rule 2, compute once).
var _code: Dictionary = {}


func before_all() -> void:
	_collect("res://")


func _collect(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		var full := dir_path.path_join(entry)
		if dir.current_is_dir():
			if not (entry.begins_with(".") or entry in ["addons", "docs"]):
				_collect(full)
		elif full != SELF and entry.get_extension() in ["gd", "tscn", "tres"]:
			_files.append(full)
		entry = dir.get_next()
	dir.list_dir_end()


## Blanks `#` comments and string literals of GDScript source (newlines kept). It jumps from one `#` or quote to the next and copies the code
## between in one piece (gate-time rule 4): walking and appending every character was most of this file's time.
static func blank(src: String) -> String:
	var special := RegEx.create_from_string("[#\"']")
	var out := PackedStringArray()
	var i := 0
	var n := src.length()
	while i < n:
		var m := special.search(src, i)
		if m == null:
			out.append(src.substr(i))
			break
		var at := m.get_start()
		out.append(src.substr(i, at - i))
		i = at
		var c := src[i]
		if c == "#":
			i = src.find("\n", i)
			if i < 0:
				break
		else:
			var triple := src.substr(i, 3) == c.repeat(3)
			var q := c.repeat(3) if triple else c
			i += q.length()
			while i < n and src.substr(i, q.length()) != q:
				if src[i] == "\\" and not triple:
					i += 1
				if i < n and src[i] == "\n":
					out.append("\n")
				i += 1
			i += q.length()
			out.append(" ")
	return "".join(out)


static func _code_of(path: String, text: String) -> String:
	if path.ends_with(".gd"):
		return blank(text)
	var lines := PackedStringArray()
	for l in text.split("\n"):
		lines.append("" if l.strip_edges().begins_with(";") else l)
	return "\n".join(lines)


static func builder_hits(code: String) -> Array[String]:
	var hits: Array[String] = []
	for pat in [BUILDER_CALL, AT_CHAIN]:
		var re := RegEx.create_from_string(pat)
		for m in re.search_all(code):
			hits.append(m.get_string())
	return hits


func _read(path: String) -> String:
	if not _code.has(path):
		_code[path] = _code_of(path, FileAccess.get_file_as_string(path))
	return _code[path]


func after_all() -> void:
	_code.clear()


func test_the_sweep_finds_files() -> void:
	assert_gt(_files.size(), 500, "a broken walk must not read as a pass")


func test_no_file_names_a_deleted_movement_class() -> void:
	var offenders: Array[String] = []
	for path in _files:
		var code := _read(path)
		for name_ in DELETED_NAMES:
			if code.contains(name_):
				offenders.append("%s: %s" % [path, name_])
	assert_eq(offenders, [] as Array[String], "the old path mover and its movement types are gone")


func test_no_file_calls_a_deleted_builder_method() -> void:
	var offenders: Array[String] = []
	for path in _files:
		if path.get_extension() != "gd":
			continue
		for hit in builder_hits(_read(path)):
			offenders.append("%s: %s" % [path, hit])
	assert_eq(offenders, [] as Array[String])


func test_the_players_move_state_calls_pass() -> void:
	for path in ["res://tests/integration/test_player_hazards.gd", "res://tests/integration/test_player_boost_disruption.gd"]:
		var code := _read(path)
		assert_true(code.contains("move_state.move("), "%s: sanity, the player's move() is still called" % path)
		assert_eq(builder_hits(code), [] as Array[String], "%s: a different API, never matched" % path)


func test_synthetic_lines_fire() -> void:
	assert_ne(builder_hits("b.fighter().at(0, -400).move(x)"), [] as Array[String])
	assert_ne(builder_hits("cfg.free_after(2.0)"), [] as Array[String])
	assert_ne(builder_hits("var s = b.fighter().at(1, 2).shoot_forward().free_after(1.0)"), [] as Array[String])
	assert_eq(builder_hits("move_state.move(Vector2.RIGHT)"), [] as Array[String])
	assert_eq(builder_hits(blank("# b.fighter().move(x)\nvar s := \"cfg.free_after(2.0)\"")), [] as Array[String], "comments and strings are blanked")
	assert_true(blank("var a := 1 # EnemyPathMover").find("EnemyPathMover") == -1)
	assert_true(blank("var a := \"EnemyPathMover\"").find("EnemyPathMover") == -1)


func test_world_scale_stays_out_of_movement_code() -> void:
	var offenders: Array[String] = []
	var seen := 0
	for path in _files:
		if path.get_extension() != "gd" or path.begins_with("res://tests/"):
			continue
		if _read(path).contains("WORLD_SCALE"):
			seen += 1
			if not WORLD_SCALE_ALLOWED.has(path):
				offenders.append(path)
	assert_eq(offenders, [] as Array[String], "WORLD_SCALE belongs to design units, not movement")
	assert_gt(seen, 3, "sanity: the allowlisted files do use it")
