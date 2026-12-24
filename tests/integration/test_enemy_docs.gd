## The enemy design-checklist gate (Phase 17 t14; epic plan docs/plans/cmug256vl006dm52w4lr1k3yt/3-plan.md §2.14).
##
## NOT characterization: every `BaseEnemy` directory under `assault/scenes/enemies/` owes an `ENEMY.md` with a combat verb and the
## 17-row design checklist (IDEAS §43), and no checked `ENEMY.md` may name something that was deleted.
## Since t17 it also checks `docs/enemy-roster.md`: every enemy directory has a row in *Roster at a glance* with the same verb, and
## the *First-pass roster* table names thirteen enemies that exist.
##
## THIS GATE CANNOT TELL WHETHER AN ANSWER IS TRUE. It checks shape, presence and dead names only; that the evidence an answer cites
## says what the answer says is the writer's and reviewer's job.
##
## Every check is a function that returns messages, so each has a synthetic case that proves it can fail.
extends GutTest

const ENEMY_ROOT := "res://assault/scenes/enemies"
const TESTS_ROOT := "res://tests"
const HEADING := "## Design checklist (IDEAS §43)"
const VARIANTS_HEADING := "## Variants"
const VERB_PREFIX := "**Combat verb:**"
const GAPS_PREFIX := "**Known gaps:**"
const ROWS := 17

const ROSTER_DOC := "res://docs/enemy-roster.md"
const GLANCE_HEADING := "## Roster at a glance"
const FIRST_PASS_HEADING := "## First-pass roster (IDEAS §36)"
const FIRST_PASS_ROWS := 13

## A directory with no file of its own -> the directory whose `ENEMY.md` covers it in a *Variants* paragraph.
const VARIANTS: Dictionary = {
	"hacker_disruptor": "hacker_frigate",
	"sector_jammer": "jamming_structure",
	"pulsed_jammer": "jamming_structure",
}

## Names of things that no longer exist. Matched case-insensitively.
const DELETED: Array[String] = [
	"EnemyPathMover", "MovementResource", ".move(", ".free_after(", "shoot_forward", "shoot_at_player", "rail fallback",
]


# --- sweeps ----------------------------------------------------------------------------------------------------------------------

func _enemy_dirs() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(ENEMY_ROOT)
	assert_not_null(dir, "cannot open %s" % ENEMY_ROOT)
	if dir == null:
		return out
	for sub in dir.get_directories():
		var path := "%s/%s/%s.tscn" % [ENEMY_ROOT, sub, sub]
		if not ResourceLoader.exists(path):
			continue
		var root: Node = (load(path) as PackedScene).instantiate()
		if root is BaseEnemy:
			out.append(sub)
		root.free()
	return out


func _test_names(root: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(root)
	if dir == null:
		return out
	for sub in dir.get_directories():
		out.append_array(_test_names(root.path_join(sub)))
	for file in dir.get_files():
		if file.ends_with(".gd"):
			out.append(file)
	return out


func _doc_path(name: String) -> String:
	return "%s/%s/ENEMY.md" % [ENEMY_ROOT, name]


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


# --- checks ----------------------------------------------------------------------------------------------------------------------

## The lines under `heading`, up to the next level-2 heading. Empty when the heading is missing.
func _section(text: String, heading: String) -> PackedStringArray:
	var out := PackedStringArray()
	var inside := false
	for line in text.split("\n"):
		if line.begins_with("## "):
			if inside:
				break
			inside = line.strip_edges() == heading
		elif inside:
			out.append(line)
	return out


func _verb_of(text: String) -> String:
	for line in _section(text, HEADING):
		if line.strip_edges() == "":
			continue
		if not line.begins_with(VERB_PREFIX):
			return ""
		return line.trim_prefix(VERB_PREFIX).strip_edges()
	return ""


func _checklist_messages(name: String, text: String) -> Array[String]:
	var out: Array[String] = []
	var lines := _section(text, HEADING)
	if lines.is_empty():
		out.append("%s: no '%s' section" % [name, HEADING])
		return out
	if not _verb_of(text).ends_with("?"):
		out.append("%s: the section must open with '%s <question>?'" % [name, VERB_PREFIX])
	var numbers: Array[int] = []
	var has_gaps := false
	for line in lines:
		if line.begins_with(GAPS_PREFIX):
			has_gaps = true
		if not line.begins_with("|"):
			continue
		var cells := line.strip_edges().trim_prefix("|").trim_suffix("|").split("|")
		if not cells[0].strip_edges().is_valid_int():
			continue
		var number := cells[0].strip_edges().to_int()
		numbers.append(number)
		var answer := "|".join(cells.slice(2)).strip_edges()
		if answer == "" or answer == "…":
			out.append("%s: row %d has no answer" % [name, number])
	if numbers != Array(range(1, ROWS + 1), TYPE_INT, &"", null):
		out.append("%s: the table needs rows 1..%d in order, got %s" % [name, ROWS, numbers])
	if not has_gaps:
		out.append("%s: no '%s' line" % [name, GAPS_PREFIX])
	return out


func _stale_messages(name: String, text: String, test_names: Array[String]) -> Array[String]:
	var out: Array[String] = []
	var lines := text.split("\n")
	var res_path := RegEx.create_from_string("res://[A-Za-z0-9_\\-./]*")
	var test_path := RegEx.create_from_string("(?<![A-Za-z0-9_/.])tests/[A-Za-z0-9_\\-./]*\\.gd")
	var bare_test := RegEx.create_from_string("(?<![A-Za-z0-9_])test_[a-z0-9_]+\\.gd")
	for i in lines.size():
		var line := lines[i]
		var at := "%s/ENEMY.md:%d" % [name, i + 1]
		for word in DELETED:
			if line.containsn(word):
				out.append("%s names the deleted '%s'" % [at, word])
		for found in res_path.search_all(line):
			var path := found.get_string().rstrip(".")
			if not path.contains("...") and not FileAccess.file_exists(path) and not ResourceLoader.exists(path) \
					and not DirAccess.dir_exists_absolute(path):
				out.append("%s: no such path %s" % [at, path])
		for found in test_path.search_all(line):
			if not FileAccess.file_exists("res://" + found.get_string()):
				out.append("%s: no such test file %s" % [at, found.get_string()])
		for found in bare_test.search_all(line):
			if not test_names.has(found.get_string()):
				out.append("%s: no test is called %s" % [at, found.get_string()])
	return out


## Every message for one directory: its own file, or the *Variants* paragraph in its base's file.
func _messages(name: String, test_names: Array[String]) -> Array[String]:
	if VARIANTS.has(name) and not FileAccess.file_exists(_doc_path(name)):
		var base: String = VARIANTS[name]
		var paragraph := "\n".join(_section(_read(_doc_path(base)), VARIANTS_HEADING))
		if not paragraph.contains("`%s`" % name):
			return ["%s: %s/ENEMY.md has no '%s' paragraph naming `%s`" % [name, base, VARIANTS_HEADING, name]]
		return []
	if not FileAccess.file_exists(_doc_path(name)):
		return ["%s: no ENEMY.md" % name]
	var text := _read(_doc_path(name))
	var out := _checklist_messages(name, text)
	out.append_array(_stale_messages(name, text, test_names))
	return out


## `verbs`: directory -> verb.
func _duplicate_verb_messages(verbs: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	for name in verbs:
		var key: String = (verbs[name] as String).to_lower()
		if key == "":
			continue
		if seen.has(key):
			out.append("%s and %s ask the same question: %s" % [seen[key], name, verbs[name]])
		else:
			seen[key] = name
	return out


# --- the roster page -------------------------------------------------------------------------------------------------------------

## The table rows under `heading`, each as its stripped cells. The header and the `|---|` line are dropped.
func _table_rows(text: String, heading: String) -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	var header_seen := false
	for line in _section(text, heading):
		if not line.begins_with("|") or line.begins_with("|---"):
			continue
		if not header_seen:
			header_seen = true
			continue
		var cells := PackedStringArray()
		for cell in line.strip_edges().trim_prefix("|").trim_suffix("|").split("|"):
			cells.append(cell.strip_edges())
		out.append(cells)
	return out


## The first `backticked` word of a cell, or "".
func _backticked(cell: String) -> String:
	var parts := cell.split("`")
	return parts[1] if parts.size() > 2 else ""


## The question a directory asks: its own file's verb; for a variant, the `Its question is "…"` of its *Variants* paragraph,
## else its base's verb.
func _verb_for(name: String) -> String:
	if not VARIANTS.has(name) or FileAccess.file_exists(_doc_path(name)):
		return _verb_of(_read(_doc_path(name)))
	var base_text := _read(_doc_path(VARIANTS[name]))
	var own := RegEx.create_from_string("Its question is \"([^\"]+)\"")
	for paragraph in "\n".join(_section(base_text, VARIANTS_HEADING)).split("\n\n"):
		if paragraph.contains("`%s`" % name):
			var found := own.search(paragraph.replace("\n", " "))
			if found != null:
				return found.get_string(1)
	return _verb_of(base_text)


## `verbs`: directory -> the verb its `ENEMY.md` gives. Column 1 names the directory, column 2 the verb.
func _glance_messages(text: String, verbs: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	for cells in _table_rows(text, GLANCE_HEADING):
		var name := _backticked(cells[0])
		if not verbs.has(name):
			out.append("enemy-roster.md: a row names no enemy directory: %s" % cells[0])
			continue
		if seen.has(name):
			out.append("enemy-roster.md: two rows for %s" % name)
		seen[name] = true
		var verb := cells[1] if cells.size() > 1 else ""
		if verb != verbs[name]:
			out.append("enemy-roster.md: %s asks '%s', its ENEMY.md asks '%s'" % [name, verb, verbs[name]])
	for name in verbs:
		if not seen.has(name):
			out.append("enemy-roster.md: no '%s' row for %s" % [GLANCE_HEADING, name])
	return out


func _first_pass_messages(text: String, dirs: Array) -> Array[String]:
	var out: Array[String] = []
	var named: Dictionary = {}
	for cells in _table_rows(text, FIRST_PASS_HEADING):
		var name := _backticked(cells[1]) if cells.size() > 1 else ""
		if not dirs.has(name):
			out.append("enemy-roster.md: first-pass row '%s' names no enemy directory" % cells[0])
		named[name] = true
	if named.size() != FIRST_PASS_ROWS:
		out.append("enemy-roster.md: the first-pass table needs %d different scenes, got %d" % [FIRST_PASS_ROWS, named.size()])
	return out


# --- tests -----------------------------------------------------------------------------------------------------------------------

func test_every_enemy_states_its_question_and_answers_the_checklist() -> void:
	var test_names := _test_names(TESTS_ROOT)
	var dirs := _enemy_dirs()
	assert_gt(dirs.size(), 20, "the sweep found the roster")
	var messages: Array[String] = []
	var verbs: Dictionary = {}
	for name in dirs:
		messages.append_array(_messages(name, test_names))
		verbs[name] = _verb_of(_read(_doc_path(name)))
	messages.append_array(_duplicate_verb_messages(verbs))
	assert_eq(messages.size(), 0, "\n" + "\n".join(messages))


func test_the_whole_roster_is_on_one_page() -> void:
	var dirs := _enemy_dirs()
	var verbs: Dictionary = {}
	for name in dirs:
		verbs[name] = _verb_for(name)
	var text := _read(ROSTER_DOC)
	var messages := _glance_messages(text, verbs)
	messages.append_array(_first_pass_messages(text, dirs))
	assert_eq(messages.size(), 0, "\n" + "\n".join(messages))


# --- the gate can fail -----------------------------------------------------------------------------------------------------------

func _doc(rows: int, empty_row: int = 0) -> String:
	var out := "# X\n\n%s\n\n%s Can it fail?\n\n| # | Question | Answer |\n|---|---|---|\n" % [HEADING, VERB_PREFIX]
	for i in range(1, rows + 1):
		out += "| %d | q | %s |\n" % [i, "" if i == empty_row else "yes"]
	return out + "\n%s none.\n" % GAPS_PREFIX


func test_a_good_table_passes_and_a_bad_one_fails() -> void:
	assert_eq(_checklist_messages("x", _doc(ROWS)), [] as Array[String])
	assert_eq(_checklist_messages("x", _doc(ROWS - 1)).size(), 1, "a 16-row table")
	assert_eq(_checklist_messages("x", _doc(ROWS, 5)).size(), 1, "an empty answer")
	assert_eq(_checklist_messages("x", _doc(ROWS).replace("fail?", "fail.")).size(), 1, "a verb that is no question")
	assert_eq(_checklist_messages("x", _doc(ROWS).replace(GAPS_PREFIX, "Gaps:")).size(), 1, "no Known gaps line")
	assert_eq(_checklist_messages("x", "# X\n").size(), 1, "no section")


func test_a_duplicate_verb_fails() -> void:
	assert_eq(_duplicate_verb_messages({"a": "Same one?", "b": "same one?"}).size(), 1)
	assert_eq(_duplicate_verb_messages({"a": "One?", "b": "Two?"}).size(), 0)


func test_dead_names_fail() -> void:
	var names: Array[String] = ["test_real.gd"]
	assert_eq(_stale_messages("x", "see test_real.gd and res://project.godot.", names).size(), 0)
	assert_eq(_stale_messages("x", "gate tests/integration/test_missing.gd", names).size(), 2, "path and bare name")
	assert_eq(_stale_messages("x", "see `test_gone.gd`", names).size(), 1, "a bare name of a missing test")
	assert_eq(_stale_messages("x", "res://no/such.tscn", names).size(), 1, "a dead res:// path")
	assert_eq(_stale_messages("x", "the Rail Fallback uses EnemyPathMover", names).size(), 2, "deleted words")


func test_a_variant_needs_its_paragraph() -> void:
	assert_true(_section("## Variants\n\n`a_b` differs.\n## Next\n", VARIANTS_HEADING).has("`a_b` differs."))
	assert_eq(_section("## Other\n`a_b`\n", VARIANTS_HEADING).size(), 0)


func _glance(rows: String) -> String:
	return "%s\n\n| Enemy | Combat verb |\n|---|---|\n%s## Next\n| `b` | B? |\n" % [GLANCE_HEADING, rows]


func test_a_missing_wrong_or_stale_roster_row_fails() -> void:
	var verbs := {"a": "A?", "b": "B?"}
	var good := "| `a` A | A? |\n| `b` B | B? |\n"
	assert_eq(_glance_messages(_glance(good), verbs), [] as Array[String])
	assert_eq(_glance_messages(_glance("| `a` A | A? |\n"), verbs).size(), 1, "no row (a row outside the section does not count)")
	assert_eq(_glance_messages(_glance(good.replace("| B? |", "| C? |")), verbs).size(), 1, "another verb")
	assert_eq(_glance_messages(_glance(good + "| `gone` G | G? |\n"), verbs).size(), 1, "a row for no directory")
	assert_eq(_glance_messages(_glance(good + "| `a` A | A? |\n"), verbs).size(), 1, "two rows")


func test_a_first_pass_row_for_no_scene_fails() -> void:
	var dirs: Array = []
	var rows := ""
	for i in FIRST_PASS_ROWS:
		dirs.append("e%d" % i)
		rows += "| E%d | `e%d` |\n" % [i, i]
	var text := "%s\n\n| §36 entry | Scene |\n|---|---|\n%s" % [FIRST_PASS_HEADING, rows]
	assert_eq(_first_pass_messages(text, dirs), [] as Array[String])
	assert_eq(_first_pass_messages(text.replace("`e3`", "`gone`"), dirs).size(), 1, "a scene that is not there")
	assert_eq(_first_pass_messages(text.replace("| E3 | `e3` |\n", ""), dirs).size(), 1, "a missing entry")


func test_a_variant_asks_its_own_question_when_it_states_one() -> void:
	assert_eq(_verb_for("hacker_disruptor"), "Can you interrupt it before your abilities lock?")
	assert_eq(_verb_for("sector_jammer"), _verb_for("jamming_structure"), "no question of its own: its base's")
