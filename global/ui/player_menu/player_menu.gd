# global/ui/dialog_system/playermenu/player_menu.gd
## Weapon + ship-module selection menu overlay.
## Tab opens/closes; WASD navigates; Space/F selects.
## Col 0 = main weapons, Col 1 = sub-weapons, Col 2 = ship modules.
## In col 2, Space opens the ModuleList overlay for the hovered slot.
class_name PlayerMenu
extends CanvasLayer

const _MODES_DIR := "res://assault/scenes/player/weapons/modes/"

## Main-weapon icons live on `WeaponModeResource.icon`, in the mode's own `.tres` next to its
## `display_name` — the same field the in-game HUD chip draws (`weapon_chip.gd`). There used to be
## a second id -> icon map here; it was keyed `&"piercing"`, an id that has not existed since the
## mode was renamed `sniper_shot`, and nothing reported it. One map, in the file that owns the id.
##
## Sub-weapons are the same: `SubWeaponResource.ALL_IDS`, each with its name and menu icon in its `.tres`.
## Row `i` of the sub column is `ALL_IDS[i]`.

@onready var _main_frame:    WeaponFrame      = $ShipLayout/MainWeaponFrame
@onready var _sub_frame:     WeaponFrame      = $ShipLayout/SubWeaponFrame
@onready var _modules_panel: ShipModulesPanel = $ShipLayout/ShipModulesPanel
@onready var _module_list:   ModuleList       = $ModuleList

var _was_paused_by_us: bool     = false

## Col 0 = main weapons, 1 = sub weapons, 2 = ship modules.
var _cursor_col: int = 0
var _cursor_row: int = 0

## True while the module detail list is open.
var _module_list_open: bool = false

func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_module_list.confirmed.connect(_on_module_confirmed)
	_module_list.cancelled.connect(_on_module_cancelled)
	## The main-weapon column is built once, by connect_states() during HUD _ready(); _toggle()
	## never repopulates. So without this the player collects a WeaponModeUnlockerPickup in the
	## sector hub and the column is still stale when they open the menu a moment later — and
	## _confirm_selection() (live unlocked_ids()) and _current_max_row() (frame count) disagree.
	## Connecting the signal means every unlock source, present and future, needs no extra wiring.
	UpgradeState.unlocked_changed.connect(_on_upgrade_unlocked)
	LoadoutState.active_changed.connect(_on_active_changed)

## The menu reads and writes `LoadoutState` only, which the two states follow, so it keeps neither of them.
func connect_states(_weapon: WeaponState, _rocket: RocketState) -> void:
	_populate_lists()
	_refresh_selection()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_player_menu"):
		if _module_list_open:
			_close_module_list()
		else:
			_toggle()
		get_viewport().set_input_as_handled()
		return

	if not visible:
		return

	## Esc while module list is open → close list, return to modules panel.
	if _module_list_open:
		if event.is_action_pressed("ui_cancel"):
			_close_module_list()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("menu_up"):
			_module_list.navigate(-1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("menu_down"):
			_module_list.navigate(1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("menu_confirm"):
			_module_list.confirm()
			get_viewport().set_input_as_handled()
		return  ## All other input blocked while list open.

	if event.is_action_pressed("menu_up"):
		_cursor_row = clampi(_cursor_row - 1, 0, maxi(_current_max_row(), 0))
		_refresh_cursor()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("menu_down"):
		_cursor_row = clampi(_cursor_row + 1, 0, maxi(_current_max_row(), 0))
		_refresh_cursor()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("menu_left"):
		_cursor_col = maxi(0, _cursor_col - 1)
		_cursor_row = clampi(_cursor_row, 0, maxi(_current_max_row(), 0))
		_refresh_cursor()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("menu_right"):
		_cursor_col = mini(2, _cursor_col + 1)
		_cursor_row = clampi(_cursor_row, 0, maxi(_current_max_row(), 0))
		_refresh_cursor()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("menu_confirm"):
		_confirm_selection()
		get_viewport().set_input_as_handled()

func _toggle() -> void:
	if not visible:
		## Block while another system (dialog or other) has already paused the game.
		if get_tree().paused:
			return
		## Block if a dialog sequence is running (even non-pausing ones).
		if DialogPlayer.is_active:
			return
		visible = true
		get_tree().paused = true
		_was_paused_by_us = true
		_modules_panel.refresh_equipped()
		_init_cursor()
		_refresh_cursor()
		_refresh_selection()
	else:
		visible = false
		if _was_paused_by_us:
			get_tree().paused = false
			_was_paused_by_us = false

func _init_cursor() -> void:
	var ids := UpgradeState.unlocked_ids()
	if ids.is_empty():
		_cursor_col = 0
		_cursor_row = 0
		return
	_cursor_col = 0
	_cursor_row = maxi(ids.find(LoadoutState.get_active_id(LoadoutState.Kind.MAIN)), 0)

## Max selectable row index for the current column.
func _current_max_row() -> int:
	match _cursor_col:
		0: return maxi(_main_frame.get_count() - 1, 0)
		1: return maxi(_sub_frame.get_count() - 1, 0)
		2: return maxi(_modules_panel.get_slot_count() - 1, 0)
		_: return 0

func _refresh_cursor() -> void:
	_main_frame.set_cursor(_cursor_row if _cursor_col == 0 else -1)
	_sub_frame.set_cursor(_cursor_row if _cursor_col == 1 else -1)
	_modules_panel.set_cursor(_cursor_row if _cursor_col == 2 else -1)

func _confirm_selection() -> void:
	match _cursor_col:
		0:
			var ids := UpgradeState.unlocked_ids()
			if _cursor_row < ids.size():
				_equip_and_activate(LoadoutState.Kind.MAIN, ids[_cursor_row])
		1:
			if _cursor_row < SubWeaponResource.ALL_IDS.size():
				_equip_and_activate(LoadoutState.Kind.SUB, SubWeaponResource.ALL_IDS[_cursor_row])
		2:
			_open_module_list()

func _open_module_list() -> void:
	var slot: StringName = ShipModuleState.SLOTS[_cursor_row]
	var current_id: StringName = ShipModuleState.get_equipped(slot)
	## Hide weapon frames while module list is showing.
	_main_frame.visible = false
	_sub_frame.visible = false
	_module_list.open(slot, current_id)
	_module_list_open = true

func _close_module_list() -> void:
	_module_list.close()
	_main_frame.visible = true
	_sub_frame.visible = true
	_module_list_open = false

func _on_module_confirmed(module_id: StringName) -> void:
	var slot: StringName = ShipModuleState.SLOTS[_cursor_row]
	ShipModuleState.equip(slot, module_id)
	_modules_panel.refresh_equipped()
	_close_module_list()

func _on_module_cancelled() -> void:
	_close_module_list()

func _on_upgrade_unlocked(_id: StringName) -> void:
	_populate_lists()
	## The column just grew; clamp defensively and re-render both cursor and selection, since
	## _populate_lists() rebuilds the sub-weapon frame too and would otherwise drop its highlight.
	_cursor_row = mini(_cursor_row, _current_max_row())
	_refresh_cursor()
	_refresh_selection()

func _populate_lists() -> void:
	var ids := UpgradeState.unlocked_ids()
	var main_names: Array[String] = []
	var main_icons: Array[Texture2D] = []
	for id: StringName in ids:
		var mode := _load_mode(id)
		main_names.append(mode.display_name if mode != null else String(id))
		main_icons.append(mode.icon if mode != null else null)
	_main_frame.populate(main_names, main_icons)
	var sub_names: Array[String] = []
	var sub_icons: Array[Texture2D] = []
	for id: StringName in SubWeaponResource.ALL_IDS:
		var sub := SubWeaponResource.load_id(id)
		sub_names.append(sub.display_name if sub != null else String(id))
		sub_icons.append(sub.icon if sub != null else null)
	_sub_frame.populate(sub_names, sub_icons)

func _load_mode(id: StringName) -> WeaponModeResource:
	var path := _MODES_DIR + String(id) + ".tres"
	if ResourceLoader.exists(path):
		return load(path) as WeaponModeResource
	return null

func _refresh_selection() -> void:
	var main_id: StringName = LoadoutState.get_active_id(LoadoutState.Kind.MAIN)
	_main_frame.set_selected(UpgradeState.unlocked_ids().find(main_id))
	var sub_id: StringName = LoadoutState.get_active_id(LoadoutState.Kind.SUB)
	_sub_frame.set_selected(SubWeaponResource.ALL_IDS.find(sub_id))

func _on_active_changed(_kind: int, _id: StringName) -> void:
	_refresh_selection()

## Confirming a row flies that weapon: its slot becomes the active one. A weapon in no slot yet goes into the first
## empty slot of its kind, or replaces the active one when there is none.
func _equip_and_activate(kind: int, id: StringName) -> void:
	var slot: int = LoadoutState.find_slot(kind, id)
	if slot == -1:
		slot = LoadoutState.get_slots(kind).find(&"")
		if slot == -1:
			slot = LoadoutState.get_active_index(kind)
		if not LoadoutState.assign(kind, slot, id):
			return
	LoadoutState.set_active_slot(kind, slot)
