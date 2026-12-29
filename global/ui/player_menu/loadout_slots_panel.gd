## The six loadout frames of the ship menu (MAIN 1-3, SUB 1-3), their two headers and the caption line under them.
## It shows `LoadoutState` and follows it (`slot_changed`, `active_changed`) without reopening the menu. The cursor, the
## "assigning" mark and the preview are drawn on request: the menu drives them, the panel keeps them across a refresh.
## Positions are art pixels inside `ShipLayout` (`loadout_slots_panel.tscn`).
class_name LoadoutSlotsPanel
extends Node2D

const _KIND_NAMES: Array[String] = ["MAIN", "SUB"]
const _NONE := -1

@onready var _caption: Label = $Caption
@onready var _slots: Array = [
	[$Main0, $Main1, $Main2],
	[$Sub0, $Sub1, $Sub2],
]

var _cursor_kind: int = _NONE
var _cursor_slot: int = _NONE
var _assigning_kind: int = _NONE
var _assigning_slot: int = _NONE
var _preview_kind: int = _NONE
var _preview_slot: int = _NONE
var _preview_id: StringName = &""
var _caption_override: String = ""
var _has_caption_override: bool = false


func _ready() -> void:
	for kind in _slots.size():
		for slot in LoadoutState.SLOT_COUNT:
			(_slots[kind][slot] as LoadoutSlot).set_number(slot + 1)
	LoadoutState.slot_changed.connect(_on_slot_changed)
	LoadoutState.active_changed.connect(_on_active_changed)
	refresh()


## Redraws all six slots from `LoadoutState`, keeping the cursor, the assigning mark and the preview.
func refresh() -> void:
	for kind in _slots.size():
		var active: int = LoadoutState.get_active_index(kind)
		for slot in LoadoutState.SLOT_COUNT:
			var id: StringName = LoadoutState.get_slot(kind, slot)
			if kind == _preview_kind and slot == _preview_slot:
				id = _preview_id
			var node: LoadoutSlot = _slots[kind][slot]
			node.show_weapon(_icon_of(kind, id))
			node.set_state(slot == active, kind == _cursor_kind and slot == _cursor_slot,
					kind == _assigning_kind and slot == _assigning_slot)
	if not _has_caption_override:
		_caption.text = _default_caption()


## The slot node of [param kind] (`LoadoutState.Kind`) and [param slot] (0-2); null outside that.
func get_slot_node(kind: int, slot: int) -> LoadoutSlot:
	if kind < 0 or kind >= _slots.size() or slot < 0 or slot >= LoadoutState.SLOT_COUNT:
		return null
	return _slots[kind][slot]


## The cursor frame goes on this slot; [param slot] -1 takes it off.
func set_cursor(kind: int, slot: int) -> void:
	_cursor_kind = kind if slot != _NONE else _NONE
	_cursor_slot = slot
	refresh()


## The "a weapon is being chosen for this slot" frame; [param slot] -1 takes it off.
func set_assigning(kind: int, slot: int) -> void:
	_assigning_kind = kind if slot != _NONE else _NONE
	_assigning_slot = slot
	refresh()


## Draws [param id] in the slot without equipping it (`&""` draws it empty).
func preview(kind: int, slot: int, id: StringName) -> void:
	_preview_kind = kind
	_preview_slot = slot
	_preview_id = id
	refresh()


func clear_preview() -> void:
	_preview_kind = _NONE
	_preview_slot = _NONE
	_preview_id = &""
	refresh()


## Sets the caption line (long text is cut with an ellipsis). An empty string goes back to the active main weapon.
func set_caption(text: String) -> void:
	_has_caption_override = text != ""
	_caption.text = text if _has_caption_override else _default_caption()


func _default_caption() -> String:
	var id: StringName = LoadoutState.get_active_id(LoadoutState.Kind.MAIN)
	if id == &"":
		return "No main weapon equipped"
	var mode := WeaponModeResource.load_id(id)
	var weapon_name: String = mode.display_name if mode != null else String(id)
	return "%s %d:  %s" % [_KIND_NAMES[LoadoutState.Kind.MAIN],
			LoadoutState.get_active_index(LoadoutState.Kind.MAIN) + 1, weapon_name]


func _icon_of(kind: int, id: StringName) -> Texture2D:
	if id == &"":
		return null
	if kind == LoadoutState.Kind.MAIN:
		var mode := WeaponModeResource.load_id(id)
		return mode.icon if mode != null else null
	var sub := SubWeaponResource.load_id(id)
	return sub.icon if sub != null else null


func _on_slot_changed(_kind: int, _slot: int, _id: StringName) -> void:
	refresh()


func _on_active_changed(_kind: int, _id: StringName) -> void:
	refresh()
