class_name LoadoutSlotStyle
extends RefCounted

## The look of a loadout slot in one place: the two textures, the state colours and which colour a frame takes. A colour is
## put on the white `FRAME` (never on the teal module art: teal times pink is darker than teal). `EMPTY_ICON` is also the
## picture of an empty slot outside the menu. Gate `tests/unit/test_loadout_slot_art.gd` measures the contrasts.

const FRAME: Texture2D = preload("res://global/assets/sprites/player_menu_ui/ship_menu_ui/loadout_slot_frame.png")
const EMPTY_ICON: Texture2D = preload("res://assault/assets/gui/weaponselector/icon_empty_slot.png")

## Fill behind the icon.
const PLATE := Color("#001111")
## Frame of a filled slot.
const RESTING := Color("#04927a")
## Frame of an empty slot (with the empty picture).
const EMPTY := Color("#03705d")
## The cursor is on this slot.
const CURSOR := Color("#f2d94c")
## A weapon is being chosen for this slot.
const ASSIGNING := Color("#ff5fae")
## Bar under the weapon now flown.
const ACTIVE_MARK := Color("#a8fff0")


## The colour of a slot's frame: the first true argument wins, otherwise `RESTING`.
static func frame_color(assigning: bool, cursor: bool, empty: bool) -> Color:
	if assigning:
		return ASSIGNING
	if cursor:
		return CURSOR
	return EMPTY if empty else RESTING
