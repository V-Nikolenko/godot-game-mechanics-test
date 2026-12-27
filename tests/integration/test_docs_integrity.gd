## The documentation check.
##
## NOT characterization: every relative link in a living document leads to a file or folder that exists, every `#anchor` into a
## Markdown file names one of its headings, and the enemy template still has the shape `test_enemy_docs.gd` asks of an `ENEMY.md`.
## Living documents are every `.md` in the project except `addons/`, `graphify-out/`, dot folders and the records under `docs/`.
##
## THIS CHECK CANNOT TELL WHETHER A SENTENCE OR A STATUS IS TRUE. It reads only the shape of a page and where its links lead.
## It reads inline links only, and it does not follow external ones.
##
## Every check is a function that returns messages, so each has a made-up case that proves it can fail.
extends GutTest

## Not entered by the sweep. `DirAccess` leaves dot folders out by itself.
const SKIPPED: Array[String] = [
	"res://addons", "res://graphify-out",
	"res://docs/plans", "res://docs/epics-done", "res://docs/ideas", "res://docs/superpowers",
]

const ENEMY_GATE := "res://tests/integration/test_enemy_docs.gd"
const ENEMY_TEMPLATE := "res://docs/standards/templates/enemy.md"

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


# --- tests: the enemy template -------------------------------------------------------------------------------------------------

func test_the_enemy_template_satisfies_the_enemy_gate() -> void:
	var messages := _template_messages(FileAccess.get_file_as_string(ENEMY_TEMPLATE), load(ENEMY_GATE))
	assert_eq(messages.size(), 0, "\n" + "\n".join(messages))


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
