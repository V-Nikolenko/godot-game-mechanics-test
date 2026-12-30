## Reusable weapon list column. Call [method populate] before querying
## [method get_count] or setting cursor/selection state.
##
## Every row is kept. [constant VISIBLE_ROWS] of them show, a window that follows the cursor; the others are hidden.
## When there are more rows than fit, the header also shows the cursor position (`7/8`).
class_name WeaponFrame
extends Node2D

const _WEAPON_OPTION_SCENE: PackedScene = preload("res://global/ui/player_menu/weapon_option.tscn")
const _ROW_HEIGHT: float = 28.0
## Rows that fit inside the list art (5 × 28 + 27 = 167 px in 172).
const VISIBLE_ROWS: int = 6

## Local-space origin for the first list item relative to this node's position.
## Tune in the Inspector if items don't align with the frame background.
@export var item_origin: Vector2 = Vector2(0.0, -64.5)
## The caption in the list art's header.
@export var title: String = "":
	set(value):
		title = value
		if is_node_ready():
			_title_label.text = value

@onready var _title_label: Label = $Title
@onready var _position_label: Label = $Position

var _options: Array[WeaponOption] = []
## Index of the first visible row.
var _first: int = 0
var _cursor: int = -1


func _ready() -> void:
	_title_label.text = title
	_position_label.text = ""


## Populate the list from parallel arrays of names and icons.
## If [param icons] is shorter than [param display_names], missing icons
## default to null (no texture). Clears any previously created options first.
func populate(display_names: Array[String], icons: Array[Texture2D]) -> void:
	for opt: WeaponOption in _options:
		remove_child(opt)
		opt.queue_free()
	_options.clear()

	for i: int in display_names.size():
		var opt := _WEAPON_OPTION_SCENE.instantiate() as WeaponOption
		assert(opt != null, "weapon_option.tscn root must be a WeaponOption")
		add_child(opt)
		var icon: Texture2D = icons[i] if i < icons.size() else null
		opt.configure(display_names[i], icon)
		_options.append(opt)
	_cursor = mini(_cursor, _options.size() - 1)
	_layout()

## Move the cursor highlight to the item at idx. Pass -1 to clear all.
## The window of visible rows moves just far enough to show it.
func set_cursor(idx: int) -> void:
	_cursor = idx
	for i: int in _options.size():
		_options[i].set_cursor(i == idx)
	_layout()

## Mark the item at idx as selected (pink). Pass -1 to clear all.
func set_selected(idx: int) -> void:
	for i: int in _options.size():
		_options[i].set_selected(i == idx)

## Number of items currently in this frame.
func get_count() -> int:
	return _options.size()


## Moves the window to include the cursor, places the visible rows and hides the rest.
func _layout() -> void:
	var count := _options.size()
	if _cursor >= 0 and _cursor < _first:
		_first = _cursor
	elif _cursor >= _first + VISIBLE_ROWS:
		_first = _cursor - VISIBLE_ROWS + 1
	_first = clampi(_first, 0, maxi(count - VISIBLE_ROWS, 0))
	for i: int in count:
		var shown := i >= _first and i < _first + VISIBLE_ROWS
		_options[i].visible = shown
		_options[i].position = item_origin + Vector2(0.0, (i - _first) * _ROW_HEIGHT)
	var scrolls := count > VISIBLE_ROWS and _cursor >= 0
	_position_label.text = "%d/%d" % [_cursor + 1, count] if scrolls else ""
