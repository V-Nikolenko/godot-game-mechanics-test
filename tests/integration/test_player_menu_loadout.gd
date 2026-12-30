## The ship menu and the weapon loadout.
##
## The "interim confirm" rows pin what a confirm does until the slot-picking flow lands: the weapon is equipped (or
## its slot found) and made active, so a newly collected weapon can be flown.
extends GutTest

const MENU_SCENE := preload("res://global/ui/player_menu/player_menu.tscn")
const FIGHTER_SCENE := preload("res://assault/scenes/player/player_fighter.tscn")
const LoadoutFixture := preload("res://tests/helpers/loadout_fixture.gd")
const SaveSandbox := preload("res://tests/helpers/save_sandbox.gd")
const MAIN := LoadoutState.Kind.MAIN
const SUB := LoadoutState.Kind.SUB
const SUBS: Array[StringName] = [&"missile_barrage", &"homing_missile", &""]

var _sandbox := SaveSandbox.new()
var _saved_unlocked: Dictionary = {}


func before_all() -> void:
	_sandbox.capture()
	_saved_unlocked = UpgradeState._unlocked.duplicate()


func after_all() -> void:
	UpgradeState._unlocked = _saved_unlocked
	_sandbox.restore()


func before_each() -> void:
	UpgradeState._unlocked = {&"default": true}


func after_each() -> void:
	get_tree().paused = false
	LoadoutFixture.pin()


func _menu() -> PlayerMenu:
	var menu: PlayerMenu = MENU_SCENE.instantiate()
	add_child_autofree(menu)
	menu.connect_states(null, null)
	return menu


func _unlock_all() -> void:
	for id: StringName in UpgradeState.ALL_IDS:
		UpgradeState._unlocked[id] = true


## Confirms the row of [param id] in its column.
func _confirm(menu: PlayerMenu, kind: int, id: StringName) -> void:
	var rows: Array[StringName] = UpgradeState.unlocked_ids() if kind == MAIN else SubWeaponResource.ALL_IDS
	menu._cursor_col = kind
	menu._cursor_row = rows.find(id)
	assert_gte(menu._cursor_row, 0, "precondition: %s is listed" % id)
	menu._confirm_selection()


## The row the list of [param frame_name] draws as selected, or -1.
func _selected_row(menu: PlayerMenu, frame_name: String) -> int:
	var frame: WeaponFrame = menu.get_node("ShipLayout/" + frame_name)
	for i in frame.get_count():
		if frame._options[i]._is_selected:
			return i
	return -1


# --- Interim confirm --------------------------------------------------------------------------------------------------


func test_a_newly_unlocked_weapon_goes_into_the_first_empty_slot_and_is_flown() -> void:
	var p: PlayerBase = FIGHTER_SCENE.instantiate()
	add_child_autofree(p)
	var ws := p.get_node("AttackStateMachine/WeaponState") as WeaponState
	var menu := _menu()
	UpgradeState.unlock(&"gatling")
	_confirm(menu, MAIN, &"gatling")
	assert_eq(Array(LoadoutState.get_slots(MAIN)), [&"default", &"gatling", &""])
	assert_eq(LoadoutState.get_active_index(MAIN), 1)
	assert_eq(ws.get_active_id(), &"gatling", "the ship flies it")


func test_with_no_empty_slot_only_the_active_one_is_replaced() -> void:
	_unlock_all()
	LoadoutFixture.set_loadout([&"default", &"sniper_shot", &"spread"], SUBS, 1)
	_confirm(_menu(), MAIN, &"gatling")
	assert_eq(Array(LoadoutState.get_slots(MAIN)), [&"default", &"gatling", &"spread"])
	assert_eq(LoadoutState.get_active_id(MAIN), &"gatling")


func test_an_equipped_weapon_only_has_its_slot_made_active() -> void:
	_unlock_all()
	LoadoutFixture.set_loadout([&"default", &"spread", &""], SUBS)
	_confirm(_menu(), MAIN, &"spread")
	assert_eq(Array(LoadoutState.get_slots(MAIN)), [&"default", &"spread", &""])
	assert_eq(LoadoutState.get_active_index(MAIN), 1)


func test_the_sub_column_does_the_same() -> void:
	LoadoutFixture.set_loadout([&"default", &"", &""], [&"missile_barrage", &"", &""])
	_confirm(_menu(), SUB, &"homing_missile")
	assert_eq(Array(LoadoutState.get_slots(SUB)), [&"missile_barrage", &"homing_missile", &""])
	assert_eq(LoadoutState.get_active_id(SUB), &"homing_missile")


# --- The highlight ----------------------------------------------------------------------------------------------------


func test_the_highlighted_rows_follow_the_active_weapons() -> void:
	_unlock_all()
	LoadoutFixture.set_loadout([&"spread", &"gatling", &""], SUBS)
	var menu := _menu()
	var ids := UpgradeState.unlocked_ids()
	assert_eq(_selected_row(menu, "MainWeaponFrame"), ids.find(&"spread"))
	assert_eq(_selected_row(menu, "SubWeaponFrame"), 0)
	LoadoutState.cycle(MAIN)
	LoadoutState.cycle(SUB)
	assert_eq(_selected_row(menu, "MainWeaponFrame"), ids.find(&"gatling"))
	assert_eq(_selected_row(menu, "SubWeaponFrame"), 1)


func test_no_row_is_highlighted_without_a_weapon() -> void:
	var none: Array[StringName] = [&"", &"", &""]
	LoadoutFixture.set_loadout(none, none, -1, -1)
	var menu := _menu()
	assert_eq(_selected_row(menu, "MainWeaponFrame"), -1)
	assert_eq(_selected_row(menu, "SubWeaponFrame"), -1)


# --- The six loadout frames -------------------------------------------------------------------------------------------

const _SLOT_X: Array[float] = [17.0, 69.0, 121.0, 185.0, 237.0, 289.0]
const _SLOT_SIZE := Vector2(48.0, 44.0)
const _EMPTY_PICTURE: Texture2D = preload("res://assault/assets/gui/weaponselector/icon_empty_slot.png")


func _panel(menu: PlayerMenu) -> LoadoutSlotsPanel:
	return menu.get_node("ShipLayout/LoadoutSlotsPanel") as LoadoutSlotsPanel


func _frame_color(slot: LoadoutSlot) -> Color:
	return (slot.get_node("Frame") as CanvasItem).modulate


func _bar_visible(slot: LoadoutSlot) -> bool:
	return (slot.get_node("ActiveMark") as CanvasItem).visible


func _icon_of(slot: LoadoutSlot) -> Texture2D:
	return (slot.get_node("Icon") as Sprite2D).texture


func _rect_of(node: Node2D, size: Vector2) -> Rect2:
	return Rect2(node.position, size)


func test_the_panel_has_three_main_and_three_sub_slots_where_the_plan_puts_them() -> void:
	var panel := _panel(_menu())
	assert_eq(panel.position, Vector2.ZERO)
	var found := 0
	for kind: int in [MAIN, SUB]:
		for slot in 3:
			var node := panel.get_slot_node(kind, slot)
			assert_not_null(node, "kind %d slot %d" % [kind, slot])
			if node == null:
				continue
			found += 1
			assert_eq(node.position, Vector2(_SLOT_X[kind * 3 + slot], 27.0))
			assert_eq(node.name, ("Main%d" if kind == MAIN else "Sub%d") % slot)
	assert_eq(found, 6)
	assert_null(panel.get_slot_node(MAIN, 3), "no fourth slot")
	assert_null(panel.get_slot_node(SUB, -1))


func test_the_six_frames_overlap_nothing_and_end_above_the_lists() -> void:
	var menu := _menu()
	var panel := _panel(menu)
	var rects: Array[Rect2] = []
	for kind: int in [MAIN, SUB]:
		for slot in 3:
			rects.append(_rect_of(panel.get_slot_node(kind, slot), _SLOT_SIZE))
	var caption := panel.get_node("Caption") as Label
	var others: Array[Rect2] = [Rect2(caption.position, caption.size)]
	for frame_name in ["MainWeaponFrame", "SubWeaponFrame"]:
		var frame: Node2D = menu.get_node("ShipLayout/" + frame_name)
		others.append(Rect2(frame.position - Vector2(76.5, 99.0), Vector2(153.0, 198.0)))
	others.append(Rect2(353.0, 0.0, 270.0, 296.0))   ## the module panel's frame
	for i in rects.size():
		assert_lte(rects[i].end.y, 93.0, "frame %d ends above the lists' top" % i)
		for j in range(i + 1, rects.size()):
			assert_false(rects[i].intersects(rects[j]), "frames %d and %d" % [i, j])
		for other: Rect2 in others:
			assert_false(rects[i].intersects(other), "frame %d and %s" % [i, other])


func test_a_filled_slot_shows_its_weapon_and_an_empty_one_the_empty_picture() -> void:
	var panel := _panel(_menu())
	var filled := panel.get_slot_node(MAIN, 0)
	assert_eq(_icon_of(filled), WeaponModeResource.load_id(&"default").icon)
	assert_eq(_frame_color(filled), LoadoutSlotStyle.RESTING)
	var sub := panel.get_slot_node(SUB, 1)
	assert_eq(_icon_of(sub), SubWeaponResource.load_id(&"homing_missile").icon)
	var empty := panel.get_slot_node(MAIN, 1)
	assert_eq(_icon_of(empty), _EMPTY_PICTURE)
	assert_true((empty.get_node("Icon") as CanvasItem).visible)
	assert_eq(_frame_color(empty), LoadoutSlotStyle.EMPTY)
	assert_eq(_frame_color(panel.get_slot_node(SUB, 2)), LoadoutSlotStyle.EMPTY)


func test_only_the_active_slot_of_each_kind_has_the_bar_and_it_follows_cycling() -> void:
	_unlock_all()
	LoadoutFixture.set_loadout([&"default", &"spread", &""], SUBS)
	var panel := _panel(_menu())
	var bars := func() -> Array:
		var out: Array = []
		for kind: int in [MAIN, SUB]:
			for slot in 3:
				out.append(_bar_visible(panel.get_slot_node(kind, slot)))
		return out
	assert_eq(bars.call(), [true, false, false, true, false, false])
	LoadoutState.cycle(MAIN)
	LoadoutState.cycle(SUB)
	assert_eq(bars.call(), [false, true, false, false, true, false], "moved without reopening the menu")


func test_assigning_changes_the_icon_and_clearing_empties_it() -> void:
	_unlock_all()
	var panel := _panel(_menu())
	var slot := panel.get_slot_node(MAIN, 2)
	assert_eq(_icon_of(slot), _EMPTY_PICTURE)
	LoadoutState.assign(MAIN, 2, &"gatling")
	assert_eq(_icon_of(slot), WeaponModeResource.load_id(&"gatling").icon)
	assert_eq(_frame_color(slot), LoadoutSlotStyle.RESTING)
	LoadoutState.clear(MAIN, 2)
	assert_eq(_icon_of(slot), _EMPTY_PICTURE)
	assert_eq(_frame_color(slot), LoadoutSlotStyle.EMPTY)


func test_the_caption_names_the_active_main_weapon() -> void:
	_unlock_all()
	LoadoutFixture.set_loadout([&"default", &"gatling", &""], SUBS)
	var panel := _panel(_menu())
	var caption := panel.get_node("Caption") as Label
	assert_eq(caption.text, "MAIN 1:  Standard")
	LoadoutState.cycle(MAIN)
	assert_eq(caption.text, "MAIN 2:  Gatling")


func test_the_cursor_and_assigning_colour_exactly_one_frame_and_minus_one_clears() -> void:
	var panel := _panel(_menu())
	panel.set_cursor(MAIN, 1)
	assert_eq(_frame_color(panel.get_slot_node(MAIN, 1)), LoadoutSlotStyle.CURSOR)
	assert_eq(_frame_color(panel.get_slot_node(MAIN, 0)), LoadoutSlotStyle.RESTING)
	assert_eq(_frame_color(panel.get_slot_node(SUB, 1)), LoadoutSlotStyle.RESTING)
	panel.set_cursor(SUB, 2)
	assert_eq(_frame_color(panel.get_slot_node(MAIN, 1)), LoadoutSlotStyle.EMPTY, "the cursor moved off it")
	assert_eq(_frame_color(panel.get_slot_node(SUB, 2)), LoadoutSlotStyle.CURSOR)
	panel.set_cursor(SUB, -1)
	assert_eq(_frame_color(panel.get_slot_node(SUB, 2)), LoadoutSlotStyle.EMPTY)
	panel.set_assigning(MAIN, 0)
	assert_eq(_frame_color(panel.get_slot_node(MAIN, 0)), LoadoutSlotStyle.ASSIGNING)
	panel.set_cursor(MAIN, 0)
	assert_eq(_frame_color(panel.get_slot_node(MAIN, 0)), LoadoutSlotStyle.ASSIGNING, "assigning wins over the cursor")
	panel.set_assigning(MAIN, -1)
	assert_eq(_frame_color(panel.get_slot_node(MAIN, 0)), LoadoutSlotStyle.CURSOR)


func test_a_preview_changes_the_picture_and_not_the_loadout() -> void:
	_unlock_all()
	var panel := _panel(_menu())
	var slot := panel.get_slot_node(MAIN, 2)
	panel.preview(MAIN, 2, &"gatling")
	assert_eq(_icon_of(slot), WeaponModeResource.load_id(&"gatling").icon)
	assert_eq(_frame_color(slot), LoadoutSlotStyle.RESTING, "it shows a weapon")
	assert_eq(LoadoutState.get_slot(MAIN, 2), &"", "nothing equipped")
	panel.clear_preview()
	assert_eq(_icon_of(slot), _EMPTY_PICTURE)
	assert_eq(_frame_color(slot), LoadoutSlotStyle.EMPTY)
	panel.preview(MAIN, 0, &"")
	assert_eq(_icon_of(panel.get_slot_node(MAIN, 0)), _EMPTY_PICTURE, "an empty preview shows the empty picture")
	assert_eq(LoadoutState.get_slot(MAIN, 0), &"default")


func test_a_refresh_keeps_the_cursor_the_assigning_state_and_the_preview() -> void:
	_unlock_all()
	var panel := _panel(_menu())
	panel.set_cursor(SUB, 0)
	panel.set_assigning(MAIN, 2)
	panel.preview(MAIN, 2, &"spread")
	LoadoutState.assign(MAIN, 1, &"gatling")   ## any change refreshes the panel
	panel.refresh()
	assert_eq(_frame_color(panel.get_slot_node(SUB, 0)), LoadoutSlotStyle.CURSOR)
	assert_eq(_frame_color(panel.get_slot_node(MAIN, 2)), LoadoutSlotStyle.ASSIGNING)
	assert_eq(_icon_of(panel.get_slot_node(MAIN, 2)), WeaponModeResource.load_id(&"spread").icon)
	assert_eq(_icon_of(panel.get_slot_node(MAIN, 1)), WeaponModeResource.load_id(&"gatling").icon)


# --- The module list hides the frames ---------------------------------------------------------------------------------


func _shown(menu: PlayerMenu) -> Array:
	return [_panel(menu).visible, (menu.get_node("ShipLayout/MainWeaponFrame") as Node2D).visible,
			(menu.get_node("ShipLayout/SubWeaponFrame") as Node2D).visible]


func _open_modules(menu: PlayerMenu) -> void:
	menu.visible = true
	menu._cursor_col = 2
	menu._cursor_row = 0
	menu._open_module_list()


func test_opening_the_module_list_hides_the_frames_and_both_lists() -> void:
	var menu := _menu()
	assert_eq(_shown(menu), [true, true, true])
	_open_modules(menu)
	assert_eq(_shown(menu), [false, false, false])


func test_esc_brings_them_back() -> void:
	var menu := _menu()
	_open_modules(menu)
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	menu._input(esc)
	assert_eq(_shown(menu), [true, true, true])


func test_confirming_a_module_brings_them_back() -> void:
	var menu := _menu()
	_open_modules(menu)
	menu._on_module_confirmed(ShipModuleState.get_equipped(ShipModuleState.SLOTS[0]))
	assert_eq(_shown(menu), [true, true, true])


# --- The lists ----------------------------------------------------------------------------------------------------------


func _names(count: int) -> Array[String]:
	var out: Array[String] = []
	for i in count:
		out.append("Row %d" % i)
	return out


func _visible_rows(frame: WeaponFrame) -> Array[int]:
	var out: Array[int] = []
	for i in frame.get_count():
		if frame._options[i].visible:
			out.append(i)
	return out


## The list's inner area in the frame's own coordinates: from 19 px below its top to 7 px above its bottom.
func _inner_area() -> Rect2:
	return Rect2(-76.5, -99.0 + 19.0, 153.0, 198.0 - 19.0 - 7.0)


func _row_rect(opt: WeaponOption) -> Rect2:
	var bg := opt.get_node("SelectionBG") as Sprite2D
	var size := bg.texture.get_size()
	return Rect2(opt.position + bg.position - size / 2.0, size)


func test_the_lists_sit_at_the_planned_place_and_say_what_they_are() -> void:
	var menu := _menu()
	var main: WeaponFrame = menu.get_node("ShipLayout/MainWeaponFrame")
	var sub: WeaponFrame = menu.get_node("ShipLayout/SubWeaponFrame")
	assert_eq(main.position, Vector2(93.0, 192.0))
	assert_eq(sub.position, Vector2(261.0, 192.0))
	assert_eq((main.get_node("Title") as Label).text, "MAIN WEAPONS")
	assert_eq((sub.get_node("Title") as Label).text, "SUB WEAPONS")
	var back := main.get_node("FrameBackground") as NinePatchRect
	assert_eq(back.size, Vector2(153.0, 198.0))
	assert_eq(back.position, Vector2(-76.5, -99.0))


func test_six_rows_fit_inside_a_list() -> void:
	_unlock_all()
	var menu := _menu()
	var frame: WeaponFrame = menu.get_node("ShipLayout/MainWeaponFrame")
	frame.populate(_names(6), [] as Array[Texture2D])
	assert_eq(frame.get_count(), 6)
	assert_eq(_visible_rows(frame).size(), 6)
	for i in 6:
		var rect := _row_rect(frame._options[i])
		assert_true(_inner_area().encloses(rect), "row %d at %s inside %s" % [i, rect, _inner_area()])


func test_with_eight_rows_the_cursor_row_is_always_visible() -> void:
	var menu := _menu()
	var frame: WeaponFrame = menu.get_node("ShipLayout/MainWeaponFrame")
	frame.populate(_names(8), [] as Array[Texture2D])
	assert_eq(frame.get_count(), 8, "the old cut-off at eight is gone")
	frame.set_cursor(7)
	assert_eq(_visible_rows(frame).size(), 6)
	assert_true(frame._options[7].visible)
	assert_true(_inner_area().encloses(_row_rect(frame._options[7])))
	assert_false(frame._options[0].visible)
	assert_eq((frame.get_node("Position") as Label).text, "8/8")
	frame.set_cursor(0)
	assert_eq(_visible_rows(frame), [0, 1, 2, 3, 4, 5])
	assert_eq((frame.get_node("Position") as Label).text, "1/8")
	for row in range(0, 8):
		frame.set_cursor(row)
		assert_true(frame._options[row].visible, "row %d" % row)
		assert_true(_inner_area().encloses(_row_rect(frame._options[row])), "row %d inside" % row)


func test_nine_rows_are_all_kept_and_a_short_list_shows_no_position() -> void:
	var menu := _menu()
	var frame: WeaponFrame = menu.get_node("ShipLayout/MainWeaponFrame")
	frame.populate(_names(9), [] as Array[Texture2D])
	assert_eq(frame.get_count(), 9)
	frame.populate(_names(2), [] as Array[Texture2D])
	frame.set_cursor(1)
	assert_eq((frame.get_node("Position") as Label).text, "")


func test_the_main_list_still_lists_every_unlocked_main() -> void:
	_unlock_all()
	var menu := _menu()
	menu._populate_lists()
	var frame: WeaponFrame = menu.get_node("ShipLayout/MainWeaponFrame")
	assert_eq(frame.get_count(), UpgradeState.unlocked_ids().size())
	assert_eq(frame.get_count(), UpgradeState.ALL_IDS.size())
