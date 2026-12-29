## The documentation check.
##
## NOT characterization: every relative link in a living document leads to a file or folder that exists, every `#anchor` into a
## Markdown file names one of its headings, the enemy template still has the shape `test_enemy_docs.gd` asks of an `ENEMY.md`,
## `docs/game-reference.md` has one well-formed row for every element the code has and for every page in `docs/game/systems/`,
## and the points table of the scoring page agrees with every enemy's `*_config.tres`.
## Living documents are every `.md` in the project except `addons/`, `graphify-out/`, dot folders and the records under `docs/`.
## Skills and rules under `.claude/` have their links checked too, and every rule file its frontmatter, patterns and size.
## `CLAUDE.md`, which every session loads whole, has a size limit of its own.
## An element page under `assault/scenes/` is on the standard shape (status line first, `**Concepts:**`, Design, Stats,
## Implementation in order, no plan path, no Build state, no history in headings or text) from the moment it has a `**Status:**`
## line: the sweep skips a page without one, so the check switches on page by page as each conversion writes its status.
## The nine combat sections of the game reference give each row a page of its own, not `not documented yet` and not a module page.
##
## THIS CHECK CANNOT TELL WHETHER A SENTENCE OR A STATUS IS TRUE. It reads only the shape of a page, its ids and where its links lead.
## It reads inline links only, and it does not follow external ones.
##
## Every check is a function that returns messages, so each has a made-up case that proves it can fail.
extends GutTest

## Not entered by the sweep. `DirAccess` leaves dot folders out by itself.
const SKIPPED: Array[String] = [
	"res://addons", "res://graphify-out",
	"res://docs/plans", "res://docs/epics-done", "res://docs/ideas", "res://docs/superpowers",
]

## The instructions Claude Code loads: dot folders, which the sweep of `res://` does not enter, so each is swept by itself.
const HARNESS: Array[String] = ["res://.claude/skills", "res://.claude/rules"]
const RULES := "res://.claude/rules"
const RULE_LINES := 40
const RULE_CHARACTERS := 4000

const ENTRY := "res://CLAUDE.md"
const ENTRY_LINES := 200
const ENTRY_CHARACTERS := 12000

const ENEMY_GATE := "res://tests/integration/test_enemy_docs.gd"
const ENEMY_TEMPLATE := "res://docs/standards/templates/enemy.md"
const BOSS_TEMPLATE := "res://docs/standards/templates/boss.md"

const REFERENCE := "res://docs/game-reference.md"
const SYSTEMS := "res://docs/game/systems"
const SYSTEMS_SECTION := "Gameplay systems"
const STATUSES: Array[String] = ["Implemented", "Experimental", "Designed, not implemented", "Proposed"]
const NOT_DOCUMENTED := "not documented yet"

const ELEMENTS := "res://assault/scenes"
const TRACK_PAGE := "race/track/RACE_HAZARDS.md"
## The blocks of `RACE_HAZARDS.md` that are not one track piece.
const NOT_A_PIECE: Array[String] = ["The hazard contract", "Tests", "Files"]
const SHAPE: Array[String] = ["Design", "Stats", "Implementation"]
const COMBAT_SECTIONS: Array[String] = [
	"Enemy ships", "Stationary enemies", "Bosses", "Hazards", "Structures", "Enemy weapons", "Allies", "Racers", "Race track pieces",
]

const SCORING := "res://docs/game/systems/scoring.md"
const POINTS_HEADING := "### Base points"
const ENEMIES := "res://assault/scenes/enemies"
## Rows of the points table that are not enemies. Their values are not compared.
const NOT_ENEMIES: Array[String] = ["small_asteroid", "big_asteroid"]
## Sections of the game reference whose rows are not compared with the code. Every one must exist and have a row.
const SECTIONS_WITHOUT_A_ROSTER: Array[String] = [
	"Enemy weapons", "Player characters", "Permanent upgrades", "Lore logs", "Destinations and missions", "Gameplay systems",
]

## Group 1 is the fence, group 2 what follows it. A backtick fence has no backtick after it, or it is inline code.
var _fence := RegEx.create_from_string("^\\s*(`{3,}(?=[^`]*$)|~{3,})(.*)$")
var _heading := RegEx.create_from_string("^ {0,3}#{1,6}[ \\t]+(.*?)(?:[ \\t]+#+)?\\s*$")
var _link_words := RegEx.create_from_string("\\[([^\\]]*)\\]\\([^)]*\\)")
var _not_slug := RegEx.create_from_string("[^\\p{L}\\p{N}_\\- ]")
## A line no code span can reach across: a blank line, a heading, a table row, a list item.
var _block_start := RegEx.create_from_string("^\\s*(?:$|#{1,6}\\s|\\||[-*+]\\s|\\d+[.)]\\s)")
var _code_span := RegEx.create_from_string("(?<!`)(`+)(?!`)[\\s\\S]*?(?<!`)\\1(?!`)")
## The `](target "title")` end of a link, so the link's text may be empty, only code, or wrapped. Group 1 is the target.
var _link_end := RegEx.create_from_string(
		"\\]\\(\\s*(<[^<>\\n]*>|[^()\\s]*(?:\\([^()\\s]*\\)[^()\\s]*)*)(?:\\s+(?:\"[^\"\\n]*\"|'[^'\\n]*'))?\\s*\\)")
var _scheme := RegEx.create_from_string("^[A-Za-z][A-Za-z0-9+.\\-]*:")
var _separator := RegEx.create_from_string("^\\|[\\s:|\\-]+$")
var _code_word := RegEx.create_from_string("`([^`\\s]+)`")
var _one_link := RegEx.create_from_string("^\\[[^\\[\\]]+\\]\\(([^()\\s]+)\\)$")
var _rule_pattern := RegEx.create_from_string("^  - \"([^\"]+)\"$")
var _wildcard := RegEx.create_from_string("[*?\\[{]")
## History in a heading: an idea section, a phase, a task key or a requirement number. `Phase ladder` and `Attack B` are no history.
var _heading_history := RegEx.create_from_string("§|IDEAS|Phase \\d|\\(t\\d|,\\s*t\\d+\\b|\\bR\\d+\\.\\d")
## History in the text: a reference into the plans that real prose does not make.
var _text_history := RegEx.create_from_string("IDEAS §|epic §|plan §|Phase \\d+ t\\d+")


# --- reading Markdown ------------------------------------------------------------------------------------------------------------

func _living_docs(root: String = "res://") -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(root)
	if dir == null:
		fail_test("cannot open %s" % root)
		return out
	for sub in dir.get_directories():
		var path := root.path_join(sub)
		if not SKIPPED.has(path):
			out.append_array(_living_docs(path))
	for file in dir.get_files():
		if file.ends_with(".md"):
			out.append(root.path_join(file))
	return out


## The lines of `text` with fenced blocks blanked, so line numbers stay. A fence closes only on the same character, at least as
## long, with nothing after it.
func _prose_lines(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var open := ""
	for line in text.split("\n"):
		var found := _fence.search(line)
		if open == "":
			if found != null:
				open = found.get_string(1)
			out.append(line if found == null else "")
		else:
			if found != null and found.get_string(1).begins_with(open) and found.get_string(2).strip_edges() == "":
				open = ""
			out.append("")
	return out


## The heading anchors of `text`, as GitHub makes them.
func _slugs(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	for line in _prose_lines(text):
		var found := _heading.search(line)
		if found == null:
			continue
		var words := _link_words.sub(found.get_string(1), "$1", true)
		var slug := _not_slug.sub(words.to_lower(), "", true).replace(" ", "-")
		var unique := slug
		var repeat := 0
		while out.has(unique):
			repeat += 1
			unique = "%s-%d" % [slug, repeat]
		out.append(unique)
	return out


## Every inline link outside fences and inline code, as `[line number, target]`.
func _links(text: String) -> Array[Array]:
	var out: Array[Array] = []
	var lines := _prose_lines(text)
	var start := 0
	for i in range(1, lines.size() + 1):
		if i < lines.size() and _block_start.search(lines[i]) == null:
			continue
		var block := "\n".join(lines.slice(start, i))
		if block.contains("]("):
			var code := _code_span.search_all(block)
			for found in _link_end.search_all(block):
				var at := found.get_start()
				var in_code := code.any(func(span: RegExMatch) -> bool: return at >= span.get_start() and at < span.get_end())
				if not in_code:
					var target := found.get_string(1).trim_prefix("<").trim_suffix(">")
					out.append([start + block.substr(0, at).count("\n") + 1, target])
		start = i
	return out


# --- checks ----------------------------------------------------------------------------------------------------------------------

## `text` is the content of `path`. External links (`scheme:`) are not followed.
func _link_messages(path: String, text: String) -> Array[String]:
	var out: Array[String] = []
	for link in _links(text):
		var target: String = link[1]
		if _scheme.search(target) != null:
			continue
		var at := "%s:%d" % [path.trim_prefix("res://"), link[0]]
		var hash_at := target.find("#")
		var file := (target if hash_at < 0 else target.left(hash_at)).uri_decode()
		var anchor := "" if hash_at < 0 else target.substr(hash_at + 1).uri_decode()
		var dest := path if file == "" else path.get_base_dir().path_join(file).simplify_path()
		var outside := dest.begins_with("res://..")
		if outside or not (dest == path or FileAccess.file_exists(dest) or DirAccess.dir_exists_absolute(dest)):
			out.append("%s: no such file %s" % [at, file])
		elif anchor != "" and dest.ends_with(".md"):
			var content := text if dest == path else FileAccess.get_file_as_string(dest)
			if not _slugs(content).has(anchor):
				out.append("%s: no heading #%s in %s" % [at, anchor, dest.get_file()])
	return out


## `gate`: the script of `test_enemy_docs.gd`, so a changed heading, prefix or row count there fails the template here.
func _template_messages(text: String, gate: GDScript) -> Array[String]:
	var out: Array[String] = []
	var inside := false
	var has_heading := false
	var has_verb := false
	var has_gaps := false
	var numbers: Array[int] = []
	for line in text.split("\n"):
		if line.begins_with("## "):
			inside = line.strip_edges() == gate.HEADING
			has_heading = has_heading or inside
		elif inside:
			has_verb = has_verb or line.begins_with(gate.VERB_PREFIX)
			has_gaps = has_gaps or line.begins_with(gate.GAPS_PREFIX)
			var first_cell := line.get_slice("|", 1).strip_edges()
			if line.begins_with("|") and first_cell.is_valid_int():
				numbers.append(first_cell.to_int())
	if not has_heading:
		out.append("enemy template: no '%s' section" % gate.HEADING)
	if not has_verb:
		out.append("enemy template: no '%s' line" % gate.VERB_PREFIX)
	if not has_gaps:
		out.append("enemy template: no '%s' line" % gate.GAPS_PREFIX)
	if numbers != Array(range(1, gate.ROWS + 1), TYPE_INT, &"", null):
		out.append("enemy template: the table needs rows 1..%d in order, got %s" % [gate.ROWS, numbers])
	return out


# --- rule files ------------------------------------------------------------------------------------------------------------------

## `text` is the content of the rule file `path`. A rule with broken frontmatter loads in every session, and a pattern that leads
## nowhere never loads; Claude Code reports neither.
func _rule_messages(path: String, text: String) -> Array[String]:
	var out: Array[String] = []
	var at := path.trim_prefix("res://")
	var whole := text.replace("\r\n", "\n")
	var lines := whole.trim_suffix("\n").split("\n")
	if lines.size() > RULE_LINES:
		out.append("%s: %d lines, the limit is %d - a rule reminds and links, move the text to its home" % [at, lines.size(), RULE_LINES])
	if whole.length() > RULE_CHARACTERS:
		out.append("%s: %d characters, the limit is %d - move the text to its home" % [at, whole.length(), RULE_CHARACTERS])
	for i in lines.size():
		lines[i] = lines[i].strip_edges(false, true)
	var end := lines.find("---", 1)
	if lines[0] != "---" or end < 0:
		out.append("%s: needs frontmatter between two '---' lines, from the first line" % at)
		return out
	if end < 3 or lines[1] != "paths:":
		out.append("%s: the frontmatter is 'paths:' and one or more patterns" % at)
		return out
	for line in lines.slice(2, end):
		var found := _rule_pattern.search(line)
		if found == null:
			out.append("%s: not a pattern line (two spaces, a dash, the pattern in double quotes): '%s'" % [at, line])
		elif not _leads_somewhere(found.get_string(1)):
			out.append("%s: the pattern '%s' names a folder or file that does not exist" % [at, found.get_string(1)])
	return out


## Whether the part of `pattern` without wildcards exists: its folder, or the whole file when it has none.
func _leads_somewhere(pattern: String) -> bool:
	var wildcard := _wildcard.search(pattern)
	if wildcard == null:
		return FileAccess.file_exists("res://" + pattern)
	var folder := pattern.left(wildcard.get_start())
	folder = folder.left(maxi(folder.rfind("/"), 0))
	return folder == "" or DirAccess.dir_exists_absolute("res://" + folder)


# --- the entry page ----------------------------------------------------------------------------------------------------------------

## `text` is the content of `CLAUDE.md`. One message for each limit it breaks. A line break at the end is not a line.
func _entry_messages(text: String) -> Array[String]:
	var out: Array[String] = []
	var whole := text.replace("\r\n", "\n")
	var sizes := [["lines", whole.trim_suffix("\n").split("\n").size(), ENTRY_LINES], ["characters", whole.length(), ENTRY_CHARACTERS]]
	for size in sizes:
		if size[1] > size[2]:
			out.append("%s: %d %s, the limit is %d - move the new text to its home (docs/standards/documentation.md, section 1)"
					% [ENTRY.trim_prefix("res://"), size[1], size[0], size[2]])
	return out


# --- the game reference ----------------------------------------------------------------------------------------------------------

## The table rows under each `## ` heading of `text`, as `{heading: [{"line": int, "cells": PackedStringArray}]}`. A table's
## header and separator are left out. A cell is split at `|`, not at `\|`. Rows above the first `## ` are under "".
func _tables(text: String) -> Dictionary:
	var out := {}
	var heading := ""
	var lines := _prose_lines(text)
	for i in lines.size():
		var line := lines[i].strip_edges()
		if line.begins_with("## "):
			heading = line.substr(3).strip_edges()
		if not line.begins_with("|") or _separator.search(line) != null:
			continue
		if i + 1 < lines.size() and _separator.search(lines[i + 1].strip_edges()) != null:
			continue
		var cells := line.replace("\\|", "\u0001").trim_prefix("|").trim_suffix("|").split("|")
		for c in cells.size():
			cells[c] = cells[c].replace("\u0001", "\\|").strip_edges()
		if not out.has(heading):
			out[heading] = []
		out[heading].append({"line": i + 1, "cells": cells})
	return out


func _folders(path: String) -> PackedStringArray:
	return DirAccess.get_directories_at(path)


func _scenes(path: String) -> PackedStringArray:
	var out := PackedStringArray()
	for file in DirAccess.get_files_at(path):
		if file.ends_with(".tscn"):
			out.append(file.get_basename())
	return out


## The sections checked against the code, and the ids the code has for each.
func _rosters() -> Array[Dictionary]:
	return [
		_roster("enemy", ["Enemy ships", "Stationary enemies", "Bosses"], _folders("res://assault/scenes/enemies"), 21),
		_roster("hazard", ["Hazards"], _folders("res://assault/scenes/hazards"), 8),
		_roster("structure", ["Structures"], _folders("res://assault/scenes/structures"), 2),
		_roster("ally", ["Allies"], _folders("res://assault/scenes/allies"), 1),
		_roster("racer", ["Racers"], _folders("res://assault/scenes/race/racers"), 4),
		_roster("race track piece", ["Race track pieces"], _scenes("res://assault/scenes/race/track"), 5),
		_roster("main weapon", ["Main weapons"], PackedStringArray(UpgradeState.ALL_IDS), 5),
		_roster("sub-weapon", ["Sub-weapons"], PackedStringArray(SubWeaponResource.ALL_IDS), 2),
		_roster("ship module", ["Ship modules"], _module_ids(), 15),
		_roster("pickup", ["Pickups"], _scenes("res://global/pickups/scenes"), 10),
		_roster("interactable", ["Interactables"], _scenes("res://global/interactables/scenes"), 1),
	]


## Every module of every slot. `&""` is the empty slot, not a module.
func _module_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for slot in ShipModuleState.SLOT_MODULES:
		for id: StringName in ShipModuleState.SLOT_MODULES[slot]:
			if id != &"":
				out.append(id)
	return out


func _roster(what: String, sections: Array[String], ids: PackedStringArray, at_least: int) -> Dictionary:
	return {"what": what, "sections": sections, "ids": ids, "at_least": at_least}


## `text` is the game reference. `read` returns the content of a `res://` path a row links to.
func _reference_messages(text: String, rosters: Array[Dictionary], without_roster: Array[String],
		read: Callable = FileAccess.get_file_as_string) -> Array[String]:
	var out: Array[String] = []
	var page := REFERENCE.trim_prefix("res://")
	var tables := _tables(text)
	var listed: Array[String] = without_roster.duplicate()
	for roster in rosters:
		listed.append_array(roster["sections"])
	for heading in tables:
		if not listed.has(heading):
			out.append("%s: the table under '## %s' is in no list of sections - add it to test_docs_integrity.gd" % [page, heading])
		for row in tables[heading]:
			out.append_array(_row_messages("%s:%d" % [page, row["line"]], row["cells"], read))
	for heading in listed:
		if not tables.has(heading):
			out.append("%s: no '## %s' section with a row" % [page, heading])
	for roster in rosters:
		out.append_array(_roster_messages(page, tables, roster))
	return out


func _roster_messages(page: String, tables: Dictionary, roster: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var what: String = roster["what"]
	var ids: PackedStringArray = roster["ids"]
	var seen := {}
	for heading: String in roster["sections"]:
		for row in tables.get(heading, []):
			var at := "%s:%d" % [page, row["line"]]
			var found := _code_word.search(row["cells"][0])
			if found == null:
				out.append("%s: the name cell needs the %s's id in backticks" % [at, what])
				continue
			var id := found.get_string(1)
			if not ids.has(id):
				out.append("%s: the code has no %s '%s' under '## %s' - remove or move the row" % [at, what, id, heading])
			elif seen.has(id):
				out.append("%s: a second row for the %s '%s'" % [at, what, id])
			seen[id] = true
	var where := " or ".join(PackedStringArray((roster["sections"] as Array).map(func(s: String) -> String: return "'## %s'" % s)))
	for id in ids:
		if not seen.has(id):
			out.append("%s: no row for the %s '%s' under %s - add one (docs/standards/documentation.md)" % [page, what, id, where])
	return out


## The shape of one row: four cells, a status, a document, and the same status as the document's own status line (a link with `#`
## is compared too; a page without a status line is skipped, so the check switches on page by page).
func _row_messages(at: String, cells: PackedStringArray, read: Callable) -> Array[String]:
	var out: Array[String] = []
	if cells.size() != 4:
		out.append("%s: a row has four cells (name, what it is, status, document), got %d" % [at, cells.size()])
		return out
	var label := _status_label(cells[2])
	if label == "":
		out.append("%s: status '%s' is not one of %s, alone or followed by ' — ' and a note" % [at, cells[2], " / ".join(STATUSES)])
	if cells[3] == NOT_DOCUMENTED:
		return out
	var link := _one_link.search(cells[3])
	if link == null:
		out.append("%s: the document cell is one Markdown link or '%s', got '%s'" % [at, NOT_DOCUMENTED, cells[3]])
		return out
	var target := link.get_string(1)
	if label == "" or _scheme.search(target) != null:
		return out
	var file := target.get_slice("#", 0)  # the page part decides, with or without a heading
	var content: String = read.call(REFERENCE.get_base_dir().path_join(file).simplify_path()) if file.ends_with(".md") else ""
	for line in _prose_lines(content):
		if line.begins_with("**Status:**"):
			var theirs := line.trim_prefix("**Status:**").get_slice(" — ", 0).strip_edges()
			if theirs != label:
				out.append("%s: status '%s' differs from '%s' in %s" % [at, label, theirs, target])
			break
	return out


## The label a status cell starts with, or "" when the cell is not well formed.
func _status_label(cell: String) -> String:
	for label in STATUSES:
		if cell == label or (cell.begins_with(label + " — ") and cell.length() > label.length() + 3):
			return label
	return ""


# --- the element pages ----------------------------------------------------------------------------------------------------------

## Whether `text` has a `**Status:**` line anywhere: only such a page is on the shape check yet.
func _has_status_line(text: String) -> bool:
	for line in _prose_lines(text):
		if line.begins_with("**Status:**"):
			return true
	return false


## The shape check of the sweep: a page without a status line is skipped.
func _element_sweep_messages(path: String, text: String) -> Array[String]:
	return _element_doc_messages(path, text) if _has_status_line(text) else ([] as Array[String])


## One message per fault of an element page: status line first, `**Concepts:**`, Design, Stats and Implementation in order (per
## track piece in `RACE_HAZARDS.md`), no plan path or Build state, no history in headings or text.
func _element_doc_messages(path: String, text: String) -> Array[String]:
	var out: Array[String] = []
	var at := path.trim_prefix("res://")
	var lines := _prose_lines(text)
	var h1 := -1
	var h2: Array[String] = []  # the `## ` headings in order
	var concepts := false
	var past_first_h2 := false
	for i in lines.size():
		var line := lines[i].strip_edges(false, true)
		if h1 < 0 and line.begins_with("# "):
			h1 = i
		if line.begins_with("## "):
			past_first_h2 = true
			h2.append(line.substr(3).strip_edges())
		if not past_first_h2 and line.begins_with("**Concepts:**"):
			concepts = true
		if line.begins_with("#") and _heading.search(line) != null and _heading_history.search(line) != null:
			out.append("%s:%d: history in a heading: '%s'" % [at, i + 1, line])
	var first := ""
	for i in range(maxi(h1, -1) + 1, lines.size()):
		if lines[i].strip_edges() != "":
			first = lines[i].strip_edges()
			break
	if not first.begins_with("**Status:** "):
		out.append("%s: the first line after the title is '**Status:** <label>', got '%s'" % [at, first.left(60)])
	elif not STATUSES.has(first.trim_prefix("**Status:** ").get_slice(" — ", 0).strip_edges()):
		out.append("%s: status '%s' is not one of %s" % [at, first.trim_prefix("**Status:** "), " / ".join(STATUSES)])
	if not concepts:
		out.append("%s: no '**Concepts:**' line before the first '## ' heading" % at)
	if path.ends_with(TRACK_PAGE):
		out.append_array(_track_piece_messages(at, lines))
	else:
		var seen := -1
		for name in SHAPE:
			var found := h2.find(name)
			if found < 0:
				out.append("%s: no '## %s' section" % [at, name])
			elif found < seen:
				out.append("%s: '## %s' stands before the section it follows (Design, Stats, Implementation in that order)" % [at, name])
			else:
				seen = found
	for what in ["docs/plans/", "docs/epics-done/", "docs/ideas/", "Build state"]:
		if text.contains(what):
			out.append("%s: names '%s' - a page tells nothing of plans or build history" % [at, what])
	for i in lines.size():
		var history := _text_history.search(lines[i]) if not lines[i].begins_with("#") else null  # a heading is reported above
		if history != null:
			out.append("%s:%d: history in the text: '%s'" % [at, i + 1, history.get_string()])
	return out


## `RACE_HAZARDS.md`: every `## ` block but `NOT_A_PIECE` holds `### Design`, `### Stats`, `### Implementation` in that order.
func _track_piece_messages(at: String, lines: PackedStringArray) -> Array[String]:
	var out: Array[String] = []
	var block := ""
	var parts: Array[String] = []
	lines = lines.duplicate()
	lines.append("## ")  # closes the last block
	for line in lines:
		if not line.begins_with("## "):
			if line.begins_with("### "):
				parts.append(line.substr(4).strip_edges())
			continue
		if block != "" and not NOT_A_PIECE.has(block):
			var seen := -1
			for name in SHAPE:
				var found := parts.find(name)
				if found < 0:
					out.append("%s: the block '## %s' has no '### %s'" % [at, block, name])
				elif found < seen:
					out.append("%s: in '## %s' the '### %s' stands before the part it follows" % [at, block, name])
				else:
					seen = found
		block = line.substr(3).strip_edges()
		parts = []
	return out


## One message for each row of the nine combat sections that has no page of its own to link.
func _combat_row_messages(text: String) -> Array[String]:
	var out: Array[String] = []
	var page := REFERENCE.trim_prefix("res://")
	var tables := _tables(text)
	for heading in COMBAT_SECTIONS:
		for row in tables.get(heading, []):
			var cells: PackedStringArray = row["cells"]
			var last := cells[cells.size() - 1]
			var at := "%s:%d" % [page, row["line"]]
			var link := _one_link.search(last)
			if last == NOT_DOCUMENTED:
				out.append("%s: a row under '## %s' says '%s' - write the page" % [at, heading, NOT_DOCUMENTED])
			elif link != null and link.get_string(1).contains("architecture/"):
				out.append("%s: a row under '## %s' links a module page, not a page of its own: %s" % [at, heading, link.get_string(1)])
	return out


# --- the system pages ------------------------------------------------------------------------------------------------------------

## `text` is the game reference, `pages` the file names of the pages in `SYSTEMS`. Each page has one row in the systems section
## that links to the page itself: `_row_messages()` compares the two statuses. Rows that lead elsewhere are free.
func _system_page_messages(text: String, pages: PackedStringArray) -> Array[String]:
	var out: Array[String] = []
	var index := REFERENCE.trim_prefix("res://")
	var seen := {}
	for row in _tables(text).get(SYSTEMS_SECTION, []):
		var cells: PackedStringArray = row["cells"]
		var link := _one_link.search(cells[cells.size() - 1])
		if link == null:
			continue
		var target := link.get_string(1)
		var dest := REFERENCE.get_base_dir().path_join(target.get_slice("#", 0)).simplify_path()
		var file := dest.get_file()
		if dest.get_base_dir() != SYSTEMS or not pages.has(file):
			continue
		var at := "%s:%d" % [index, row["line"]]
		if target.contains("#"):
			out.append("%s: a row links to the system page '%s' itself, without '#%s'" % [at, file, target.get_slice("#", 1)])
		if seen.has(file):
			out.append("%s: a second row for the system page '%s'" % [at, file])
		seen[file] = true
	for file in pages:
		if not seen.has(file):
			out.append("%s: no row for the system page '%s' under '## %s' - add one (docs/standards/documentation.md, section 10)"
					% [index, file, SYSTEMS_SECTION])
	return out


# --- the points table ------------------------------------------------------------------------------------------------------------

## The `score_value` of every enemy folder's config, by id.
func _score_values() -> Dictionary:
	var out := {}
	for id in _folders(ENEMIES):
		var config := load("%s/%s/%s_config.tres" % [ENEMIES, id, id]) as ShipConfig
		if config == null:
			fail_test("no %s_config.tres in the enemy folder '%s'" % [id, id])
			continue
		out[id] = config.score_value
	return out


## The first table under the points heading of `text`, as `_tables()` rows with their line numbers in `text`.
func _points_rows(text: String) -> Array:
	var lines := _prose_lines(text)
	var start := lines.find(POINTS_HEADING)
	if start < 0:
		return []
	var end := start + 1
	while end < lines.size() and not lines[end].begins_with("#"):
		end += 1
	var rows: Array = _tables("\n".join(lines.slice(start + 1, end))).get("", [])
	for row in rows:
		row["line"] += start + 1
	return rows


## `text` is the scoring page, `values` the `score_value` of each enemy id. An enemy worth zero may be left out.
func _points_messages(text: String, values: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var page := SCORING.trim_prefix("res://")
	var rows := _points_rows(text)
	if rows.is_empty():
		out.append("%s: no table under '%s'" % [page, POINTS_HEADING])
		return out
	var seen := {}
	for row in rows:
		var at := "%s:%d" % [page, row["line"]]
		var cells: PackedStringArray = row["cells"]
		var found := _code_word.search(cells[0])
		if found == null or cells.size() < 2:
			out.append("%s: a points row is the target with its id in backticks, then its points" % at)
			continue
		var id := found.get_string(1)
		if seen.has(id):
			out.append("%s: a second points row for '%s'" % [at, id])
		seen[id] = true
		if NOT_ENEMIES.has(id):
			continue
		if not values.has(id):
			out.append("%s: there is no enemy '%s' - fix the id or remove the row" % [at, id])
		elif cells[1] != str(values[id]):
			out.append("%s: '%s' is worth %d in %s_config.tres, the row says '%s'" % [at, id, values[id], id, cells[1]])
	for id in values:
		if values[id] > 0 and not seen.has(id):
			out.append("%s: no points row for the enemy '%s', worth %d" % [page, id, values[id]])
	return out


# --- tests: links ----------------------------------------------------------------------------------------------------------------

const PAGE := "res://docs/x.md"


func test_every_link_in_a_living_document_works() -> void:
	var docs := _living_docs()
	assert_gt(docs.size(), 60, "the sweep found the documents")
	var seen := 0
	var messages: Array[String] = []
	for path in docs:
		var text := FileAccess.get_file_as_string(path)
		seen += _links(text).size()
		messages.append_array(_link_messages(path, text))
	assert_gt(seen, 200, "the sweep found the links")
	assert_eq(messages.size(), 0, "\n" + "\n".join(messages))


func test_a_dead_link_fails() -> void:
	assert_eq(_link_messages(PAGE, "# X\n\nsee [a](../gone.md)\n"), ["docs/x.md:3: no such file ../gone.md"] as Array[String])
	assert_eq(_link_messages(PAGE, "[a](README.md#no-such-heading)"),
			["docs/x.md:1: no heading #no-such-heading in README.md"] as Array[String])
	assert_eq(_link_messages(PAGE, "# Here\n[a](#here) [b](#gone)"), ["docs/x.md:2: no heading #gone in x.md"] as Array[String])


func test_a_dead_link_with_only_code_as_its_text_fails() -> void:
	assert_eq(_link_messages(PAGE, "[`gone.md`](gone.md)"), ["docs/x.md:1: no such file gone.md"] as Array[String])


func test_links_that_must_not_fail() -> void:
	var fine := "\n".join([
		"[a](https://example.com/gone.md) and [b](mailto:someone@example.com)",
		"a folder [c](standards) and an image ![d](../icon.svg)",
		"a title [e](README.md \"The map\")",
		"in code `[f](gone.md)` and `` a ` [g](gone.md) ``",
		"code that wraps `over",
		"[h](gone.md) two lines`",
		"```", "[i](gone.md)", "```",
		"````markdown", "```", "[j](gone.md)", "```", "[k](gone.md)", "````",
	])
	assert_eq(_link_messages(PAGE, fine), [] as Array[String])
	assert_eq(_link_messages(PAGE, "```gdscript\nx\n```\n[l](gone.md)"), ["docs/x.md:4: no such file gone.md"] as Array[String],
			"a link after a closed fence is still found")


func test_heading_anchors() -> void:
	assert_eq(_slugs("### 3.2 Player entity — `OpenSpacePlayerShip`"),
			PackedStringArray(["32-player-entity--openspaceplayership"]))
	assert_eq(_slugs("### 4.6 EMPBlastModule — electromagnetic pulse"),
			PackedStringArray(["46-empblastmodule--electromagnetic-pulse"]))
	assert_eq(_slugs("## Enemy energy weapons (Phase 8)"), PackedStringArray(["enemy-energy-weapons-phase-8"]))
	assert_eq(_slugs("## Same\n## Same"), PackedStringArray(["same", "same-1"]))
	assert_eq(_slugs("## A [link](x.md) ##"), PackedStringArray(["a-link"]))
	assert_eq(_slugs("```bash\n# a comment\n```"), PackedStringArray())


func test_records_are_not_checked() -> void:
	var docs := _living_docs()
	assert_true(FileAccess.file_exists("res://docs/plans/README.md"), "the record this case looks for")
	assert_does_not_have(docs, "res://docs/plans/README.md")
	assert_has(docs, "res://CLAUDE.md")
	assert_has(docs, "res://docs/architecture/PROJECT.md")


# --- tests: skills and rules -----------------------------------------------------------------------------------------------------

const RULE := "res://.claude/rules/x.md"


## A rule file with `frontmatter` between the two `---` lines and `body` after it.
func _made_up_rule(frontmatter: Array, body: Array = ["# X"]) -> String:
	return "\n".join(["---"] + frontmatter + ["---", ""] + body) + "\n"


func test_every_link_in_a_skill_or_a_rule_works() -> void:
	var docs: Array[String] = []
	for root in HARNESS:
		docs.append_array(_living_docs(root))
	assert_gte(docs.filter(func(path: String) -> bool: return path.ends_with("/SKILL.md")).size(), 4, "the sweep found the skills")
	assert_gte(docs.filter(func(path: String) -> bool: return path.begins_with(RULES)).size(), 7, "the sweep found the rules")
	var seen := 0
	var messages: Array[String] = []
	for path in docs:
		var text := FileAccess.get_file_as_string(path)
		seen += _links(text).size()
		messages.append_array(_link_messages(path, text))
	assert_gt(seen, 40, "the sweep found the links")
	assert_eq(messages.size(), 0, "\n" + "\n".join(messages))


func test_a_dead_link_in_a_rule_fails() -> void:
	assert_eq(_link_messages(RULE, "[a](../../docs/gone.md)"),
			[".claude/rules/x.md:1: no such file ../../docs/gone.md"] as Array[String])
	assert_eq(_link_messages(RULE, "[a](../../docs/README.md)"), [] as Array[String])


func test_every_rule_is_well_formed() -> void:
	var rules := _living_docs(RULES)
	assert_gte(rules.size(), 7, "found the rules")
	var messages: Array[String] = []
	for path in rules:
		messages.append_array(_rule_messages(path, FileAccess.get_file_as_string(path)))
	assert_eq(messages.size(), 0, "\n" + "\n".join(messages))


func test_a_rule_that_would_load_always_or_never_fails() -> void:
	var cases := {
		"no frontmatter": "# X\n",
		"frontmatter not closed": "---\npaths:\n  - \"tests/**\"\n# X\n",
		"no paths": _made_up_rule([]),
		"paths without a pattern": _made_up_rule(["paths:"]),
		"a pattern without quotes": _made_up_rule(["paths:", "  - tests/**"]),
		"an extra key": _made_up_rule(["paths:", "  - \"tests/**\"", "description: x"]),
		"a folder that does not exist": _made_up_rule(["paths:", "  - \"asault/**/*.gd\""]),
		"a file that does not exist": _made_up_rule(["paths:", "  - \"tests/gone.md\""]),
	}
	for what in cases:
		assert_eq(_rule_messages(RULE, cases[what]).size(), 1, what)


func test_rules_that_must_not_fail() -> void:
	var cases := {
		"any folder": _made_up_rule(["paths:", "  - \"**/*.tscn\""]),
		"two patterns": _made_up_rule(["paths:", "  - \"assault/scenes/enemies/**\"", "  - \"global/{boss,enemy_ai}/**\""]),
		"an existing file": _made_up_rule(["paths:", "  - \"tests/README.md\""]),
		"Windows line ends": _made_up_rule(["paths:", "  - \"tests/**\""]).replace("\n", "\r\n"),
	}
	for what in cases:
		assert_eq(_rule_messages(RULE, cases[what]), [] as Array[String], what)


func test_a_rule_over_a_limit_fails() -> void:
	var head := _made_up_rule(["paths:", "  - \"tests/**\""], [])
	var lines := head + "x\n".repeat(RULE_LINES - head.count("\n"))
	assert_eq(lines.count("\n"), RULE_LINES, "the made-up file has exactly the limit")
	assert_eq(_rule_messages(RULE, lines), [] as Array[String], "%d lines" % RULE_LINES)
	assert_eq(_rule_messages(RULE, lines + "x\n").size(), 1, "one line too many")
	assert_eq(_rule_messages(RULE, lines + "x").size(), 1, "one line too many, with no line break at the end")
	var long := head + "x".repeat(RULE_CHARACTERS - head.length())
	assert_eq(long.length(), RULE_CHARACTERS, "the made-up file has exactly the limit")
	assert_eq(_rule_messages(RULE, long), [] as Array[String], "%d characters" % RULE_CHARACTERS)
	assert_eq(_rule_messages(RULE, long + "x").size(), 1, "one character too many")


# --- tests: the enemy template -------------------------------------------------------------------------------------------------

func test_the_entry_page_is_within_its_limits() -> void:
	var text := FileAccess.get_file_as_string(ENTRY)
	assert_ne(text, "", "read CLAUDE.md")
	assert_eq("\n".join(PackedStringArray(_entry_messages(text))), "", "CLAUDE.md within its limits")


func test_a_larger_entry_page_fails() -> void:
	var long_lines := "x\n".repeat(ENTRY_LINES + 1)
	var long_text := "x".repeat(ENTRY_CHARACTERS + 1)
	var cases := {
		"one line too many": [long_lines, 1],
		"one character too many": [long_text, 1],
		"both": [long_lines + long_text, 2],
	}
	for what in cases:
		var messages := _entry_messages(cases[what][0])
		assert_eq(messages.size(), cases[what][1], what)
		for message in messages:
			assert_string_contains(message, "documentation.md")


func test_an_entry_page_at_its_limits_passes() -> void:
	var lines := "x\n".repeat(ENTRY_LINES)
	var characters := "x".repeat(ENTRY_CHARACTERS)
	var cases := {
		"the line limit": lines,
		"the line limit, no final line break": lines.trim_suffix("\n"),
		"the line limit, Windows line ends": lines.replace("\n", "\r\n"),
		"the character limit": characters,
		"the character limit, with a final line break": characters.substr(1) + "\n",
	}
	for what in cases:
		assert_eq(_entry_messages(cases[what]), [] as Array[String], what)


func test_the_enemy_template_satisfies_the_enemy_gate() -> void:
	var messages := _template_messages(FileAccess.get_file_as_string(ENEMY_TEMPLATE), load(ENEMY_GATE))
	assert_eq(messages.size(), 0, "\n" + "\n".join(messages))


func test_the_boss_template_satisfies_the_enemy_gate() -> void:
	var messages := _template_messages(FileAccess.get_file_as_string(BOSS_TEMPLATE), load(ENEMY_GATE))
	assert_eq(messages.size(), 0, "\n" + "\n".join(messages))


func test_a_boss_template_without_the_checklist_fails() -> void:
	var gate: GDScript = load(ENEMY_GATE)
	var text := FileAccess.get_file_as_string(BOSS_TEMPLATE)
	assert_gt(_template_messages(text.replace(gate.HEADING, "## Checklist"), gate).size(), 0, "no checklist section")
	assert_gt(_template_messages(text.replace(gate.GAPS_PREFIX, "Gaps:"), gate).size(), 0, "no known gaps")


func test_a_template_the_enemy_gate_would_reject_fails() -> void:
	var gate: GDScript = load(ENEMY_GATE)
	var good := "%s\n\n%s <question>?\n\n| # | Question |\n|---|---|\n" % [gate.HEADING, gate.VERB_PREFIX]
	for i in range(1, gate.ROWS + 1):
		good += "| %d | q |\n" % i
	good += "\n%s <gaps>.\n" % gate.GAPS_PREFIX
	assert_eq(_template_messages(good, gate), [] as Array[String])
	assert_eq(_template_messages(good.replace("| 9 | q |\n", ""), gate).size(), 1, "row 9 is missing")
	assert_eq(_template_messages(good.replace(gate.VERB_PREFIX, "Verb:"), gate).size(), 1, "no combat verb")
	assert_eq(_template_messages(good.replace(gate.GAPS_PREFIX, "Gaps:"), gate).size(), 1, "no known gaps")
	assert_eq(_template_messages(good.replace(gate.HEADING, "## Checklist"), gate).size(), 4, "no section: nothing is found")


# --- tests: the game reference -------------------------------------------------------------------------------------------------

const GOOD_ROWS := {
	"Hazards": ["| A (`a`) | A rock. | Implemented | not documented yet |", "| B (`b`) | A rock. | Proposed | [B](b.md) |"],
	"Structures": ["| C (`c`) | A post. | Implemented — placed nowhere | [C](c.md#part) |"],
	"Enemy weapons": ["| Bolts | A shot. | Implemented | not documented yet |"],
}


## A made-up reference page: `rows` by heading, each under its own table.
func _made_up_page(rows: Dictionary) -> String:
	var out := "# Game reference\n\nIntroduction.\n"
	for heading in rows:
		out += "\n## %s\n\n| Name | What it is | Status | Document |\n|---|---|---|---|\n%s\n" % [heading, "\n".join(rows[heading])]
	return out


## The messages for the good page with the rows of `changes` in place of its own. Documents have no status line unless `documents`
## (`res://` path to content) says so.
func _made_up_messages(changes: Dictionary = {}, documents: Dictionary = {}) -> Array[String]:
	var rows := GOOD_ROWS.duplicate()
	rows.merge(changes, true)
	var rosters: Array[Dictionary] = [
		_roster("hazard", ["Hazards"], PackedStringArray(["a", "b"]), 2),
		_roster("structure", ["Structures"], PackedStringArray(["c"]), 1),
	]
	var read := func(path: String) -> String: return documents.get(path, "")
	return _reference_messages(_made_up_page(rows), rosters, ["Enemy weapons"], read)


## One row for hazard `a` with these status and document cells, beside the good row for `b`.
func _a_row(status: String, document: String) -> Dictionary:
	return {"Hazards": ["| A (`a`) | A rock. | %s | %s |" % [status, document], GOOD_ROWS["Hazards"][1]]}


func test_the_game_reference_lists_everything_the_code_has() -> void:
	var rosters := _rosters()
	for roster in rosters:
		assert_gte((roster["ids"] as PackedStringArray).size(), roster["at_least"] as int, "found the %ss" % roster["what"])
	var messages := _reference_messages(FileAccess.get_file_as_string(REFERENCE), rosters, SECTIONS_WITHOUT_A_ROSTER)
	assert_eq(messages.size(), 0, "\n" + "\n".join(messages))


func test_a_missing_unknown_or_double_row_fails() -> void:
	assert_eq(_made_up_messages(), [] as Array[String])
	var a: String = GOOD_ROWS["Hazards"][0]
	var b: String = GOOD_ROWS["Hazards"][1]
	var c: String = GOOD_ROWS["Structures"][0]
	assert_eq(_made_up_messages({"Hazards": [a]}).size(), 1, "b is missing")
	assert_eq(_made_up_messages({"Hazards": [a, b, a.replace("`a`", "`z`")]}).size(), 1, "z is unknown")
	assert_eq(_made_up_messages({"Hazards": [a, b, b]}).size(), 1, "b is there twice")
	assert_eq(_made_up_messages({"Hazards": [a, b, a.replace("(`a`)", "")]}).size(), 1, "a row with no id")
	var moved := _made_up_messages({"Hazards": [a], "Structures": [c, b]})
	assert_eq(moved.size(), 2, "under the wrong heading: missing there and unknown where it stands\n" + "\n".join(moved))


func test_a_bad_status_fails() -> void:
	for status in ["implemented", "Done", "", "Implemented - x", "Implemented —"]:
		assert_eq(_made_up_messages(_a_row(status, NOT_DOCUMENTED)).size(), 1, "status '%s'" % status)
	for status in ["Implemented", "Implemented — placed nowhere", "Experimental", "Designed, not implemented", "Proposed"]:
		assert_eq(_made_up_messages(_a_row(status, NOT_DOCUMENTED)), [] as Array[String], "status '%s'" % status)


func test_a_bad_document_cell_fails() -> void:
	for cell in ["docs/a.md", "", "[a](a.md) [b](b.md)", "see [a](a.md)", "Not documented yet"]:
		assert_eq(_made_up_messages(_a_row("Implemented", cell)).size(), 1, "document '%s'" % cell)


func test_a_row_needs_four_cells() -> void:
	var b: String = GOOD_ROWS["Hazards"][1]
	assert_eq(_made_up_messages({"Hazards": ["| A (`a`) | A rock. | Implemented |", b]}).size(), 1, "three cells")
	assert_eq(_made_up_messages({"Hazards": ["| A (`a`) | A rock. | x | Implemented | not documented yet |", b]}).size(), 1,
			"five cells")
	assert_eq(_made_up_messages({"Hazards": ["| A (`a`) | A \\| rock. | Implemented | not documented yet |", b]}), [] as Array[String],
			"an escaped pipe does not split a cell")


func test_an_unknown_section_fails() -> void:
	assert_eq(_made_up_messages({"Toys": GOOD_ROWS["Enemy weapons"]}).size(), 1, "a table under a heading on no list")
	assert_eq(_made_up_messages({"Enemy weapons": []}).size(), 1, "a listed section with no row")


func test_a_status_that_differs_from_its_document_fails() -> void:
	var row := _a_row("Implemented", "[A](a.md)")
	var page := "res://docs/a.md"
	assert_eq(_made_up_messages(row, {page: "# A\n\n**Status:** Experimental\n"}).size(), 1, "another label")
	assert_eq(_made_up_messages(row, {page: "# A\n\n**Status:** Implemented — placed nowhere\n"}), [] as Array[String],
			"the same label with another note")
	assert_eq(_made_up_messages(row, {page: "# A\n\nNo status line.\n"}), [] as Array[String])
	assert_eq(_made_up_messages(_a_row("Implemented", "[A](a.md#part)"), {page: "**Status:** Proposed\n"}).size(), 1,
			"a link to a heading is compared too")


func test_a_row_with_a_heading_link_compares_its_status() -> void:
	var page := "res://docs/a.md"
	var messages := _made_up_messages(_a_row("Implemented", "[A](a.md#y)"), {page: "# A\n\n**Status:** Proposed\n"})
	assert_eq(messages.size(), 1, "another label behind a heading link")
	assert_string_contains(messages[0], "differs")
	assert_eq(_made_up_messages(_a_row("Implemented — placed nowhere", "[A](a.md#y)"), {page: "# A\n\n**Status:** Implemented\n"}),
			[] as Array[String], "the same label with another note")
	assert_eq(_made_up_messages(_a_row("Implemented", "[A](a.md#y)"), {page: "# A\n\nNo status line.\n"}), [] as Array[String],
			"a page without a status line is skipped")


# --- tests: the element pages --------------------------------------------------------------------------------------------------

## A page on the shape; `swap` replaces parts of it, `extra` is added at the end.
func _a_page(swap: Dictionary = {}, extra: String = "") -> String:
	var text := "\n".join([
		"# A — the thing", "", "**Status:** Implemented", "", "It is a thing. Shoot it.", "", "**Concepts:** [x](x.md)", "",
		"## Design", "", "It moves.", "", "## Stats", "", "| Property | Value | Setting |", "", "## Implementation", "", "`a.gd`", "",
	])
	for key in swap:
		text = text.replace(key, swap[key])
	return text + extra


func _a_track_page(blocks: Array[String]) -> String:
	var out := "# Track — pieces\n\n**Status:** Implemented — the race cannot be opened from the hub\n\nPieces.\n\n**Concepts:** [x](x.md)\n"
	out += "\n## The hazard contract\n\nA rule.\n"
	for block in blocks:
		out += block
	return out + "\n## Tests\n\nT.\n\n## Files\n\nF.\n"


func _piece(name: String, parts: Array[String]) -> String:
	var out := "\n## %s\n" % name
	for part in parts:
		out += "\n### %s\n\nx\n" % part
	return out


func test_every_element_document_is_on_the_shape() -> void:
	var docs := _living_docs(ELEMENTS)
	assert_gte(docs.size(), 49, "the sweep found the element documents")
	var checked := 0
	var messages: Array[String] = []
	for path in docs:
		var text := FileAccess.get_file_as_string(path)
		checked += 1 if _has_status_line(text) else 0
		messages.append_array(_element_sweep_messages(path, text))
	assert_gte(checked, 3, "pages with a status line are on the check")
	assert_eq(messages.size(), 0, "\n" + "\n".join(messages))


func test_an_element_document_off_the_shape_fails() -> void:
	var path := "res://assault/scenes/x/ENEMY.md"
	assert_eq(_element_doc_messages(path, _a_page()), [] as Array[String], "the good page")
	var cases := {
		"no status line first": _a_page({"**Status:** Implemented\n\n": ""}, "\n**Status:** Implemented\n"),
		"a bad label": _a_page({"**Status:** Implemented": "**Status:** Done"}),
		"no concepts": _a_page({"**Concepts:** [x](x.md)": "Links."}),
		"stats before design": _a_page({"## Design": "## Stats X", "## Stats\n": "## Design\n", "## Stats X": "## Stats"}),
		"no implementation": _a_page({"## Implementation": "## Code"}),
		"a plan path": _a_page({}, "\nSee docs/plans/abc/3-plan.md.\n"),
		"Build state": _a_page({}, "\n## Notes\n\nBuild state: done.\n"),
		"a task key in a heading": _a_page({}, "\n## Squad (t9, epic §2.5)\n"),
		"a phase in a heading": _a_page({}, "\n## Encounter lifecycle (Phase 13)\n"),
		"a requirement in a heading": _a_page({}, "\n### Assault (R8.18)\n"),
		"an idea in a heading": _a_page({"## Design": "## Design checklist (IDEAS §" + "43)\n\n## Design"}),
		"IDEAS in the text": _a_page({}, "\nsee IDEAS §" + "36\n"),
		"epic in the text": _a_page({}, "\nas the epic §2.5 says\n"),
		"plan in the text": _a_page({}, "\nplan §6.1\n"),
		"a phase task in the text": _a_page({}, "\nadded in Phase 15 t10\n"),
	}
	var keys := {
		"no status line first": "first line", "a bad label": "is not one of", "no concepts": "Concepts",
		"stats before design": "stands before", "no implementation": "no '## Implementation'", "a plan path": "docs/plans/",
		"Build state": "Build state", "a task key in a heading": "heading", "a phase in a heading": "heading",
		"a requirement in a heading": "heading", "an idea in a heading": "heading", "IDEAS in the text": "history in the text",
		"epic in the text": "history in the text", "plan in the text": "history in the text", "a phase task in the text": "history in the text",
	}
	for name in cases:
		var messages := _element_doc_messages(path, cases[name])
		assert_eq(messages.size(), 1, "%s gives one message: %s" % [name, messages])
		if messages.size() == 1:
			assert_string_contains(messages[0], keys[name], name)
	var track := "res://assault/scenes/race/track/RACE_HAZARDS.md"
	var whole: Array[String] = ["Design", "Stats", "Implementation"]
	var no_stats: Array[String] = ["Design", "Implementation"]
	var messages := _element_doc_messages(track, _a_track_page([_piece("Wall", whole), _piece("Finish line", no_stats)]))
	assert_eq(messages.size(), 1, "a piece block without Stats: %s" % [messages])
	assert_string_contains("\n".join(messages), "Finish line")


func test_element_documents_that_must_not_fail() -> void:
	var path := "res://assault/scenes/x/ENEMY.md"
	var between := _a_page({"## Stats": "## Design checklist\n\nx\n\n## Variants\n\ny\n\n## Stats"})
	assert_eq(_element_doc_messages(path, between), [] as Array[String], "other sections between Design and Stats")
	var text := _a_page({}, "\n## Phase ladder\n\n### Two phase tracks\n\n### Attack B\n\nthe phase ladder; phase 2 of the fight.\n")
	assert_eq(_element_doc_messages(path, text), [] as Array[String], "words that look like history and are not")
	assert_eq(_element_doc_messages(path, _a_page({"**Status:** Implemented": "**Status:** Implemented — placed nowhere"})),
			[] as Array[String], "a status with a note")
	var whole: Array[String] = ["Design", "Stats", "Implementation"]
	var track := "res://assault/scenes/race/track/RACE_HAZARDS.md"
	assert_eq(_element_doc_messages(track, _a_track_page([_piece("Wall", whole), _piece("Dash panel", whole)])), [] as Array[String],
			"two complete pieces and the three blocks that are no piece")


func test_a_page_without_a_status_line_is_not_checked_yet() -> void:
	var old := "# A\n\nSee docs/plans/x/3-plan.md.\n\n## Squad (t9, epic §2.5)\n\nBuild state: IDEAS §" + "43\n"
	assert_false(_has_status_line(old))
	assert_eq(_element_sweep_messages("res://assault/scenes/x/ENEMY.md", old), [] as Array[String], "skipped until it has a status line")
	assert_gt(_element_sweep_messages("res://assault/scenes/x/ENEMY.md", old + "\n**Status:** Implemented\n").size(), 0,
			"checked as soon as it has one")


func test_a_combat_row_without_a_page_fails() -> void:
	var page := _made_up_page({
		"Hazards": ["| A (`a`) | A rock. | Implemented | not documented yet |"],
		"Main weapons": ["| Gun | A shot. | Implemented | not documented yet |"],
		"Enemy weapons": ["| Bolts | A shot. | Implemented | [Bolts](../architecture/modules/assault.md#x) |"],
		"Racers": ["| R (`r`) | A racer. | Implemented | [R](../assault/scenes/race/racers/x/RACER.md) |"],
	})
	var messages := _combat_row_messages(page)
	assert_eq(messages.size(), 2, "\n".join(messages))
	assert_string_contains("\n".join(messages), "under '## Hazards'")
	assert_string_contains("\n".join(messages), "under '## Enemy weapons'")


# --- tests: the system pages ---------------------------------------------------------------------------------------------------

func test_every_system_page_has_its_row() -> void:
	var pages := PackedStringArray()
	for file in DirAccess.get_files_at(SYSTEMS):
		if file.ends_with(".md"):
			pages.append(file)
	assert_gt(pages.size(), 0, "found the system pages")
	var messages := _system_page_messages(FileAccess.get_file_as_string(REFERENCE), pages)
	assert_eq(messages.size(), 0, "\n" + "\n".join(messages))


## A row of the made-up index with `document` in its document cell.
func _system_row(document: String) -> String:
	return "| X | A rule. | Implemented | %s |" % document


func test_a_system_page_without_exactly_one_row_fails() -> void:
	var pages := PackedStringArray(["x.md"])
	var row := _system_row("[x](game/systems/x.md)")
	var other := _system_row("[y](architecture/y.md)")
	var none: Array[String] = [
		"docs/game-reference.md: no row for the system page 'x.md' under '## Gameplay systems' - add one (docs/standards/documentation.md, section 10)"]
	assert_eq(_system_page_messages(_made_up_page({"Gameplay systems": [other]}), pages), none, "no row")
	assert_eq(_system_page_messages(_made_up_page({"Gameplay systems": [row, row]}), pages),
			["docs/game-reference.md:10: a second row for the system page 'x.md'"] as Array[String], "two rows")
	assert_eq(_system_page_messages(_made_up_page({"Gameplay systems": [_system_row("[x](game/systems/x.md#y)")]}), pages),
			["docs/game-reference.md:9: a row links to the system page 'x.md' itself, without '#y'"] as Array[String],
			"the only row has an anchor")
	assert_eq(_system_page_messages(_made_up_page({"Gameplay systems": [other], "Hazards": [row]}), pages), none,
			"the only row stands under another section")


func test_system_rows_that_must_not_fail() -> void:
	var pages := PackedStringArray(["x.md"])
	var row := _system_row("[x](game/systems/x.md)")
	assert_eq(_system_page_messages(_made_up_page({"Gameplay systems": [row]}), pages), [] as Array[String], "one good row")
	var module := _system_row("[y](architecture/modules/y.md#part)")
	assert_eq(_system_page_messages(_made_up_page({"Gameplay systems": [row, module]}), pages), [] as Array[String],
			"a row into a module document with an anchor")


# --- tests: the points table ---------------------------------------------------------------------------------------------------

func test_the_scoring_table_matches_the_configs() -> void:
	var values := _score_values()
	var worth := values.values().filter(func(v: int) -> bool: return v > 0)
	assert_gt(worth.size(), 20, "found the enemies worth points")
	var messages := _points_messages(FileAccess.get_file_as_string(SCORING), values)
	assert_eq(messages.size(), 0, "\n" + "\n".join(messages))


func test_a_wrong_or_missing_points_row_fails() -> void:
	var values := {"a": 10, "b": 20, "z": 0}
	var page := func(rows: Array) -> String:
		return "## Stats\n\n### Base points\n\n| Target | Points |\n|---|---:|\n%s\n\n### Other\n\n| X | 1 |\n" % "\n".join(rows)
	var a := "| A (`a`) | 10 |"
	var b := "| B (`b`) | 20 |"
	var rock := "| Rock (`big_asteroid`) | 15 |"
	assert_eq(_points_messages(page.call([a, b, rock]), values), [] as Array[String], "z is worth nothing and may be absent")
	assert_eq(_points_messages(page.call([a, b, "| Z (`z`) | 0 |"]), values), [] as Array[String], "or present")
	assert_eq(_points_messages(page.call([a, "| B (`b`) | 25 |"]), values),
			["docs/game/systems/scoring.md:8: 'b' is worth 20 in b_config.tres, the row says '25'"] as Array[String])
	assert_eq(_points_messages(page.call([a]), values).size(), 1, "b is missing")
	assert_eq(_points_messages(page.call([a, b, "| C (`c`) | 5 |"]), values).size(), 1, "c is unknown")
	assert_eq(_points_messages(page.call([a, b, b]), values).size(), 1, "b is there twice")
	assert_eq(_points_messages(page.call([a, b, "| C | 5 |"]), values).size(), 1, "a row with no id")
	assert_eq(_points_messages("## Stats\n", values).size(), 1, "no table")
