## One loadout frame of the ship menu: a plate, the weapon's picture (or the empty picture), the bar under the weapon
## now flown, the frame tinted with its state colour and the slot number. It only draws what it is told; the panel
## decides what that is. Numbers and colours are in `LoadoutSlotStyle`.
class_name LoadoutSlot
extends Node2D

## The weapon icon is 67×67 and drawn at half size (one texture pixel per screen pixel in the layout's 2× scale).
const _ICON_POSITION := Vector2(7.0, 5.0)
const _ICON_SCALE := Vector2(0.5, 0.5)
## The empty picture is 32×32 and drawn as it is.
const _EMPTY_POSITION := Vector2(8.0, 6.0)

@onready var _icon: Sprite2D = $Icon
@onready var _active_mark: ColorRect = $ActiveMark
@onready var _frame: NinePatchRect = $Frame
@onready var _number: Label = $Number

var _empty: bool = true
var _active: bool = false
var _cursor: bool = false
var _assigning: bool = false


func _ready() -> void:
	show_weapon(null)
	set_state(false, false, false)


## Draws [param icon] (a weapon's menu icon), or the empty picture for null.
func show_weapon(icon: Texture2D) -> void:
	_empty = icon == null
	if _empty:
		_icon.texture = LoadoutSlotStyle.EMPTY_ICON
		_icon.position = _EMPTY_POSITION
		_icon.scale = Vector2.ONE
	else:
		_icon.texture = icon
		_icon.position = _ICON_POSITION
		_icon.scale = _ICON_SCALE
	_update_frame()


## [param active]: the bar shows. [param cursor]: the cursor is here. [param assigning]: a weapon is being chosen for it.
func set_state(active: bool, cursor: bool, assigning: bool) -> void:
	_active = active
	_cursor = cursor
	_assigning = assigning
	_active_mark.visible = active
	_update_frame()


## The number printed in the corner (1 to 3).
func set_number(number: int) -> void:
	_number.text = str(number)


func _update_frame() -> void:
	_frame.modulate = LoadoutSlotStyle.frame_color(_assigning, _cursor, _empty)
