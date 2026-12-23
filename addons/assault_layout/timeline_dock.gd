@tool
extends VBoxContainer
## The Assault timeline dock (Phase 15 t9, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.10): a section picker, the level clock
## (slider bound to the layout's `preview_time`, play / pause at 0.25x / 1x / 4x), the waves sorted by time (click: select + jump;
## a spin box edits the trigger), "add wave / spawn from template / mirror / stop / cue" buttons, the ships alive now, and the layout
## lint (click: select the node). Widgets only: every rule lives in `LayoutTimelineModel`; every edit is one undo action in the
## edited scene's history (`create_action(..., layout)`). No `class_name`.

const SPEEDS := [0.25, 1.0, 4.0]
const SPEED_LABELS := ["0.25x", "1x", "4x"]
## In `EnemyDifficulty.Level` order: an item's index is its level.
const DIFFICULTY_LABELS := ["Easy", "Normal", "Hard", "Very Hard"]
const SMOKE_TEMPLATE := "res://tests/fixtures/layout/fixture_template.tres"
const SMOKE_ENEMY := "res://tests/helpers/fixture_enemy.tscn"
const COLOR_ERROR := Color(1.0, 0.45, 0.45)
const COLOR_WARNING := Color(1.0, 0.85, 0.4)

## The EditorPlugin that owns this dock (set before it enters the tree); its `_attach` / `_detach` are the undo methods.
var plugin: EditorPlugin

var _layout: AssaultLayout
var _model: LayoutTimelineModel
var _dirty := true
var _playing := false
var _speed := 1.0
var _waves: Array[LayoutWave] = []
var _issues: Array[LintIssue] = []
var _template_paths := PackedStringArray()

var _status: Label
var _section_pick: OptionButton
var _play: Button
var _speed_pick: OptionButton
var _difficulty_pick: OptionButton
var _time_label: Label
var _slider: HSlider
var _wave_list: ItemList
var _trigger: SpinBox
var _template_pick: OptionButton
var _enemy_pick: EditorResourcePicker
var _alive_label: Label
var _lint_list: ItemList
var _lint_label: Label
var _buttons: Array[Control] = []


func _ready() -> void:
	name = "AssaultTimeline"
	_build_ui()
	_refresh()


# --- wiring from the plugin ----------------------------------------------------------------------------------------------------

func set_layout(layout: AssaultLayout) -> void:
	_layout = layout
	_model = LayoutTimelineModel.new(layout) if layout != null else null
	if _model != null and _difficulty_pick != null:
		_model.preview_difficulty = _difficulty_pick.selected
	_playing = false
	mark_dirty()


## Rebuild every view on the next frame (an undo / redo version change, a scene change). Coalesced.
func mark_dirty() -> void:
	_dirty = true


func _process(delta: float) -> void:
	if not is_instance_valid(_layout):
		if _layout != null:
			set_layout(null)
	if _dirty:
		_refresh()
	if _playing and _layout != null and _slider != null:
		var t := minf(_layout.preview_time + delta * _speed, _slider.max_value)
		_set_time(t)
		if t >= _slider.max_value - 1e-6:
			_set_playing(false)


# --- building the widgets --------------------------------------------------------------------------------------------------------

func _build_ui() -> void:
	var top := HBoxContainer.new()
	add_child(top)
	_status = Label.new()
	top.add_child(_status)
	_section_pick = OptionButton.new()
	_section_pick.tooltip_text = "Section the clock and the ghosts apply to (preview_section)"
	_section_pick.item_selected.connect(_on_section_selected)
	top.add_child(_section_pick)
	_play = _button(top, "Play", _on_play_pressed, "Play / pause the section clock")
	_speed_pick = OptionButton.new()
	for label in SPEED_LABELS:
		_speed_pick.add_item(label)
	_speed_pick.select(1)
	_speed_pick.item_selected.connect(func(i: int) -> void: _speed = SPEEDS[i])
	top.add_child(_speed_pick)
	_difficulty_pick = OptionButton.new()
	_difficulty_pick.tooltip_text = "Difficulty previewed: what it lacks is dimmed, not listed alive and not linted"
	for label in DIFFICULTY_LABELS:
		_difficulty_pick.add_item(label)
	_difficulty_pick.select(EnemyDifficulty.Level.NORMAL)
	_difficulty_pick.item_selected.connect(_on_difficulty_selected)
	top.add_child(_difficulty_pick)
	_buttons.append(_difficulty_pick)
	_time_label = Label.new()
	_time_label.custom_minimum_size = Vector2(110.0, 0.0)
	top.add_child(_time_label)
	_button(top, "Refresh", mark_dirty, "Rebuild every list and re-run the lint")

	_slider = HSlider.new()
	_slider.step = 0.05
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.value_changed.connect(_on_slider_changed)
	add_child(_slider)
	_buttons.append(_slider)

	var actions := HBoxContainer.new()
	add_child(actions)
	_button(actions, "Add wave at current time", _on_add_wave, "A new wave whose trigger is the clock's time")
	_template_pick = OptionButton.new()
	_template_pick.tooltip_text = "Route template (EnemyRoute .tres under assault/layout/templates/)"
	actions.add_child(_template_pick)
	_buttons.append(_template_pick)
	_enemy_pick = EditorResourcePicker.new()
	_enemy_pick.base_type = "PackedScene"
	_enemy_pick.custom_minimum_size = Vector2(160.0, 0.0)
	_enemy_pick.tooltip_text = "Enemy scene of the new spawn"
	actions.add_child(_enemy_pick)
	_button(actions, "Add spawn from template", _on_add_spawn,
			"Into the selected wave (else the latest wave at or before the clock, else a new one)")
	_button(actions, "Mirror selected spawn", _on_mirror,
			"A sibling spawn mirrored about x 640 (formation slots are not mirrored: use the spawn's 'mirror' flag for that)")
	_button(actions, "Add stop at nearest point", _on_add_stop,
			"A stop on the selected spawn's interior curve point nearest its ship at the clock's time")
	_button(actions, "Add cue at current time", _on_add_cue, "A cue on the selected spawn at the clock's time")

	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(left)
	var wave_row := HBoxContainer.new()
	left.add_child(wave_row)
	var wl := Label.new()
	wl.text = "Waves  trigger:"
	wave_row.add_child(wl)
	_trigger = SpinBox.new()
	_trigger.step = 0.05
	_trigger.max_value = 3600.0
	_trigger.tooltip_text = "Trigger time (s) of the selected wave; keeps the waves in firing order"
	_trigger.value_changed.connect(_on_trigger_changed)
	wave_row.add_child(_trigger)
	_buttons.append(_trigger)
	_wave_list = ItemList.new()
	_wave_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wave_list.item_selected.connect(_on_wave_selected)
	left.add_child(_wave_list)
	_alive_label = Label.new()
	_alive_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_alive_label)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	_lint_label = Label.new()
	right.add_child(_lint_label)
	_lint_list = ItemList.new()
	_lint_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lint_list.item_selected.connect(_on_issue_selected)
	right.add_child(_lint_list)


func _button(parent: Control, text: String, handler: Callable, tip: String) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.pressed.connect(handler)
	parent.add_child(b)
	_buttons.append(b)
	return b


# --- refresh ---------------------------------------------------------------------------------------------------------------------

func _refresh() -> void:
	_dirty = false
	if _status == null:
		return
	var on := _layout != null and is_instance_valid(_layout)
	for c in _buttons:
		if c is BaseButton:
			(c as BaseButton).disabled = not on
		elif c is Range:
			(c as Range).editable = on
	_section_pick.disabled = not on
	_play.disabled = not on
	_section_pick.clear()
	_wave_list.clear()
	_lint_list.clear()
	_waves.clear()
	_issues.clear()
	_refresh_templates()
	if not on:
		_status.text = "Open an AssaultLayout scene"
		_alive_label.text = ""
		_lint_label.text = ""
		_time_label.text = ""
		return
	_model.invalidate()
	_status.text = _layout.level_name if _layout.level_name != "" else String(_layout.name)
	var sections := _model.sections()
	for s in sections:
		_section_pick.add_item(String(s.resolved_name()))
	var index := clampi(_layout.preview_section, 0, maxi(sections.size() - 1, 0))
	if sections.is_empty():
		_slider.max_value = 0.0
		_alive_label.text = "No sections"
	else:
		_section_pick.select(index)
		var section := sections[index]
		_slider.max_value = maxf(_model.length(section), 0.05)
		for w in _model.waves(section):
			_waves.append(w)
			_wave_list.add_item("%7.2f s   %s   (%d spawns)" % [w.trigger_time, w.name, w.spawns().size()])
	_slider.set_value_no_signal(_layout.preview_time)
	_update_time()
	_refresh_lint()


func _refresh_lint() -> void:
	_issues = _model.lint()
	var errors := 0
	for issue in _issues:
		var i := _lint_list.add_item(str(issue))
		_lint_list.set_item_custom_fg_color(i, COLOR_ERROR if issue.is_error() else COLOR_WARNING)
		if issue.is_error():
			errors += 1
	_lint_label.text = "Lint (%s): %d errors, %d warnings" % [DIFFICULTY_LABELS[_model.preview_difficulty], errors,
			_issues.size() - errors]


func _refresh_templates() -> void:
	var keep := _template_pick.get_item_text(_template_pick.selected) if _template_pick.selected >= 0 else ""
	var paths := LayoutTimelineModel.templates()
	for p in _template_paths:
		if not paths.has(p):
			paths.append(p)
	_template_paths = paths
	_template_pick.clear()
	for p in _template_paths:
		_template_pick.add_item(p.get_file().get_basename())
	if _template_paths.is_empty():
		_template_pick.add_item("(no templates yet)")
		_template_pick.disabled = true
	for i in _template_pick.item_count:
		if _template_pick.get_item_text(i) == keep:
			_template_pick.select(i)


## Adds a template path to the picker (templates outside `assault/layout/templates/`, e.g. the smoke's fixture).
func add_template(path: String) -> void:
	if not _template_paths.has(path):
		_template_paths.append(path)
	_refresh_templates()
	_template_pick.disabled = false
	_template_pick.select(_template_paths.find(path))


func _update_time() -> void:
	if _layout == null:
		return
	var t := _layout.preview_time
	_time_label.text = "%.2f / %.2f s" % [t, _slider.max_value]
	var section := _current_section()
	if section == null:
		_alive_label.text = ""
		return
	var alive := _model.alive_at(section, t)
	var names := PackedStringArray()
	for a: Dictionary in alive:
		names.append(String(a["name"]).get_file())
	_alive_label.text = "Alive at %.2f s: %d   %s" % [t, alive.size(), ", ".join(names)]


# --- clock -----------------------------------------------------------------------------------------------------------------------

func _current_section() -> LayoutSection:
	if _model == null:
		return null
	var sections := _model.sections()
	if sections.is_empty():
		return null
	return sections[clampi(_layout.preview_section, 0, sections.size() - 1)]


func _set_time(t: float) -> void:
	if _layout == null:
		return
	_layout.preview_time = t
	_slider.set_value_no_signal(t)
	_update_time()


func _set_playing(on: bool) -> void:
	_playing = on and _layout != null
	_play.text = "Pause" if _playing else "Play"


func _on_play_pressed() -> void:
	if _layout != null and not _playing and _layout.preview_time >= _slider.max_value - 1e-6:
		_set_time(0.0)
	_set_playing(not _playing)


func _on_slider_changed(v: float) -> void:
	_set_time(v)


## View state, not an edit: no undo action, the scene is not marked modified.
func _on_difficulty_selected(i: int) -> void:
	if _model == null:
		return
	_model.preview_difficulty = i
	mark_dirty()


func _on_section_selected(i: int) -> void:
	if _layout == null:
		return
	_layout.preview_section = i
	mark_dirty()


# --- selection -------------------------------------------------------------------------------------------------------------------

func _select(node: Node) -> void:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return
	var sel := EditorInterface.get_selection()
	sel.clear()
	sel.add_node(node)
	EditorInterface.edit_node(node)


func _selected_nodes() -> Array[Node]:
	return EditorInterface.get_selection().get_selected_nodes()


func _selected_spawn() -> LayoutSpawn:
	for n in _selected_nodes():
		var c := n
		while c != null and not (c is LayoutSpawn) and c != _layout:
			c = c.get_parent()
		if c is LayoutSpawn:
			return c
	return null


func _selected_wave() -> LayoutWave:
	for n in _selected_nodes():
		if n is LayoutWave:
			return n
		if n is LayoutSpawn and n.get_parent() is LayoutWave:
			return n.get_parent()
	var items := _wave_list.get_selected_items()
	if not items.is_empty() and items[0] < _waves.size() and is_instance_valid(_waves[items[0]]):
		return _waves[items[0]]
	return null


func _on_wave_selected(i: int) -> void:
	if i < 0 or i >= _waves.size() or not is_instance_valid(_waves[i]):
		return
	var w := _waves[i]
	_select(w)
	_trigger.set_value_no_signal(w.trigger_time)
	_set_time(w.trigger_time)


func _on_issue_selected(i: int) -> void:
	if i < 0 or i >= _issues.size():
		return
	_select(_model.node_for(_issues[i]))


# --- edits (one undo action each) ------------------------------------------------------------------------------------------------

## Registers an "add" the model already made: redo re-attaches it, undo detaches it; the history keeps the node alive.
func _commit_add(title: String, node: Node) -> void:
	if node == null:
		return
	var ur := plugin.get_undo_redo()
	ur.create_action(title, UndoRedo.MERGE_DISABLE, _layout)
	ur.add_do_method(plugin, &"_attach", node.get_parent(), node, _scene_owner(), node.get_index())
	ur.add_undo_method(plugin, &"_detach", node)
	ur.add_do_reference(node)
	ur.commit_action(false)
	mark_dirty()


func _scene_owner() -> Node:
	return _layout.owner if _layout.owner != null else _layout


func _on_add_wave() -> void:
	var section := _current_section()
	if section == null:
		return
	var w := _model.add_wave(section, _layout.preview_time)
	_commit_add("Add wave at %.2f s" % w.trigger_time, w)
	_select(w)


func _on_add_spawn() -> void:
	var section := _current_section()
	var i := _template_pick.selected
	if section == null or i < 0 or i >= _template_paths.size():
		push_warning("Assault Timeline: pick a route template first")
		return
	var template := load(_template_paths[i]) as EnemyRoute
	var wave := _selected_wave()
	if wave == null or wave.get_parent() != section:
		wave = null
		for w in _model.waves(section):
			if w.trigger_time <= _layout.preview_time + 1e-6:
				wave = w
	if wave == null:
		wave = _model.add_wave(section, _layout.preview_time)
		_commit_add("Add wave at %.2f s" % wave.trigger_time, wave)
	var enemy := _enemy_pick.edited_resource as PackedScene
	var spawn := _model.add_spawn(wave, template, enemy)
	_commit_add("Add spawn %s" % _template_paths[i].get_file(), spawn)
	_select(spawn)


func _on_mirror() -> void:
	var spawn := _selected_spawn()
	if spawn == null:
		push_warning("Assault Timeline: select a spawn to mirror")
		return
	var m := _model.mirror(spawn)
	_commit_add("Mirror %s" % spawn.name, m)
	_select(m)


func _on_add_stop() -> void:
	var spawn := _selected_spawn()
	if spawn == null:
		push_warning("Assault Timeline: select a spawn")
		return
	var point := _model.point_near(spawn, _layout.preview_time)
	var m := _model.add_stop(spawn, point)
	if m == null:
		push_warning("Assault Timeline: no free interior point near the ship (point %d)" % point)
		return
	_commit_add("Add stop on point %d of %s" % [point, spawn.name], m)


func _on_add_cue() -> void:
	var spawn := _selected_spawn()
	if spawn == null:
		push_warning("Assault Timeline: select a spawn")
		return
	var m := _model.add_cue(spawn, _layout.preview_time)
	if m == null:
		push_warning("Assault Timeline: %s is not flying at %.2f s" % [spawn.name, _layout.preview_time])
		return
	_commit_add("Add cue on %s" % spawn.name, m)
	_select(m)


func _on_trigger_changed(t: float) -> void:
	var wave := _selected_wave()
	if wave == null or _layout == null:
		return
	var section := wave.get_parent() as LayoutSection
	if section == null or is_equal_approx(wave.trigger_time, t):
		return
	var old_t := wave.trigger_time
	var old_i := wave.get_index()
	var new_i := _model.sorted_index(section, wave, t)
	var ur := plugin.get_undo_redo()
	ur.create_action("Set %s trigger to %.2f s" % [wave.name, t], UndoRedo.MERGE_DISABLE, _layout)
	ur.add_do_property(wave, &"trigger_time", t)
	ur.add_do_method(section, &"move_child", wave, new_i)
	ur.add_undo_property(wave, &"trigger_time", old_t)
	ur.add_undo_method(section, &"move_child", wave, old_i)
	ur.commit_action()
	_model.invalidate()
	mark_dirty()


# --- smoke (ASSAULT_LAYOUT_SMOKE=1, scripts/check-editor-plugin.sh) ----------------------------------------------------------------

## Exercises the model, every dock handler and the undo history on the open layout, then undoes everything. Prints one line
## `ASSAULT_LAYOUT_SMOKE OK ...` (or `ASSAULT_LAYOUT_SMOKE FAIL ...`). Nothing is saved.
func run_smoke() -> void:
	if _layout == null:
		print("ASSAULT_LAYOUT_SMOKE FAIL no AssaultLayout open")
		return
	var root := _layout
	var model := LayoutTimelineModel.new(root)
	var start_nodes := _count(root)
	var sections := model.sections()
	var waves := 0
	var alive := 0
	var cues := 0
	var slots := 0
	for s in sections:
		waves += model.waves(s).size()
		alive += model.alive_at(s, 3.0).size()
		model.length(s)
		for w in s.waves():
			for sp in w.spawns():
				slots += LayoutCompiler.formation_offsets(sp.formation).size()
				for m in sp.cue_markers():
					m.get_property_list()  # runs the action enum (_validate_property)
					cues += m.action_names().size()
	# §2.10: the model's add_spawn() from the fixture template and one lint pass, no undo entry kept.
	var template := load(SMOKE_TEMPLATE) as EnemyRoute
	var enemy := load(SMOKE_ENEMY) as PackedScene
	var first_wave := sections[0].waves()[0] if not sections.is_empty() and not sections[0].waves().is_empty() else null
	var direct := model.add_spawn(first_wave, template, enemy)
	var lint_issues := LayoutLint.check(root).size()
	LayoutTimelineModel.detach(direct)
	if direct != null:
		direct.free()
	# Every dock handler, each one undo action in the scene's history.
	var ur := plugin.get_undo_redo()
	var history := ur.get_history_undo_redo(ur.get_object_history_id(root))
	var before_actions := _undo_depth(history)
	var version := history.get_version() if history != null else 0
	_on_difficulty_selected(EnemyDifficulty.Level.EASY)
	_refresh()
	var preview_ok := root.preview_difficulty == EnemyDifficulty.Level.EASY and _undo_depth(history) == before_actions \
			and (history == null or history.get_version() == version)
	_on_difficulty_selected(EnemyDifficulty.Level.NORMAL)
	_set_time(2.0)
	EditorInterface.get_selection().clear()
	_on_add_wave()  # 1: a wave at 2.0 s
	add_template(SMOKE_TEMPLATE)
	_enemy_pick.edited_resource = enemy
	_on_add_spawn()  # 2: into the selected (new) wave
	_on_mirror()  # 3: the new spawn is selected
	_select(root.get_node_or_null("Opening/W1/Vee"))
	_on_add_stop()  # 4: Vee has a free interior point
	_select(root.get_node_or_null("Opening/W1/Fighter"))
	_set_time(3.0)
	_on_add_cue()  # 5
	_select(root.get_node_or_null("Opening/W1"))
	_on_trigger_changed(7.0)  # 6: past W2 (6.0 s)
	_refresh()
	var actions := _undo_depth(history) - before_actions
	var added := _count(root) - start_nodes
	var undone := 0
	for i in actions:
		if history.undo():
			undone += 1
	var after_undo := _count(root)
	var w1 := root.get_node_or_null("Opening/W1") as LayoutWave
	var order_ok := w1 != null and w1.get_index() == 0 and is_equal_approx(w1.trigger_time, 1.0)
	var redone := 0
	for i in actions:
		if history.redo():
			redone += 1
	var after_redo := _count(root)
	for i in actions:
		history.undo()
	var final_nodes := _count(root)
	_refresh()
	var ok := actions == 6 and undone == 6 and redone == 6 and after_undo == start_nodes and final_nodes == start_nodes \
			and after_redo == start_nodes + added and added > 0 and order_ok and preview_ok \
			and _issues.size() == lint_issues
	print("ASSAULT_LAYOUT_SMOKE %s sections=%d waves=%d alive=%d cue_actions=%d slots=%d lint=%d actions=%d undo=%d redo=%d nodes=%d/%d/%d/%d added=%d order=%s preview=%s" % [
		"OK" if ok else "FAIL", sections.size(), waves, alive, cues, slots, lint_issues, actions, undone, redone, start_nodes,
		after_undo, after_redo - added, final_nodes, added, order_ok, preview_ok])


func _count(n: Node) -> int:
	var c := 1
	for k in n.get_children():
		c += _count(k)
	return c


func _undo_depth(history: UndoRedo) -> int:
	return history.get_history_count() if history != null else 0
