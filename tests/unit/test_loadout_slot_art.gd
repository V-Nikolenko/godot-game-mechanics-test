extends GutTest

## Intent: an empty weapon slot reads as intentional UI, and a selected slot frame is never dimmer than a resting one.
## Contrast is measured against the three menu backgrounds (the worst counts). The two boundary rows are what the game had
## before: a plain dark square as the empty picture, and the module frame's teal multiplied by the lists' pink.

const SpriteEdge := preload("res://scripts/lib/sprite_edge.gd")
const MODULE_FRAME: Texture2D = preload(
		"res://global/assets/sprites/player_menu_ui/ship_menu_ui/menu_ship_modules_item_frame.png")

## The menu background, its scanline stripe and the slot plate.
const BACKGROUNDS: Array[Color] = [Color("#000808"), Color("#011514"), Color("#001111")]
const ICON_SIZE := Vector2i(32, 32)
const FRAME_SIZE := Vector2i(40, 30)


func test_the_plate_is_the_menu_slot_colour() -> void:
	assert_eq(LoadoutSlotStyle.PLATE, Color("#001111"))


func test_state_colours_stand_out_from_the_menu() -> void:
	for color: Color in [LoadoutSlotStyle.RESTING, LoadoutSlotStyle.CURSOR, LoadoutSlotStyle.ASSIGNING,
			LoadoutSlotStyle.ACTIVE_MARK]:
		assert_gte(_worst_contrast(color), 4.5, "#%s" % color.to_html(false))
	assert_gte(_worst_contrast(LoadoutSlotStyle.EMPTY), 3.0, "the empty slot's frame")


func test_a_selected_frame_is_never_the_dimmest() -> void:
	assert_eq(_selected_fault(LoadoutSlotStyle.CURSOR), "", "cursor")
	assert_eq(_selected_fault(LoadoutSlotStyle.ASSIGNING), "", "assigning")


func test_the_three_frame_states_are_different_colours() -> void:
	var colors: Array[Color] = [LoadoutSlotStyle.RESTING, LoadoutSlotStyle.CURSOR, LoadoutSlotStyle.ASSIGNING]
	for i in colors.size():
		for j in range(i + 1, colors.size()):
			var a := Vector3(colors[i].r, colors[i].g, colors[i].b)
			var b := Vector3(colors[j].r, colors[j].g, colors[j].b)
			assert_gte(a.distance_to(b), 0.5, "#%s and #%s" % [colors[i].to_html(false), colors[j].to_html(false)])


func test_frame_color_takes_assigning_then_cursor_then_empty_then_resting() -> void:
	for assigning: bool in [false, true]:
		for cursor: bool in [false, true]:
			for empty: bool in [false, true]:
				var expected := LoadoutSlotStyle.RESTING
				if assigning:
					expected = LoadoutSlotStyle.ASSIGNING
				elif cursor:
					expected = LoadoutSlotStyle.CURSOR
				elif empty:
					expected = LoadoutSlotStyle.EMPTY
				assert_eq(LoadoutSlotStyle.frame_color(assigning, cursor, empty), expected,
						"assigning %s, cursor %s, empty %s" % [assigning, cursor, empty])


func test_the_empty_slot_picture_is_a_drawing_on_the_plate() -> void:
	assert_eq(_icon_fault(LoadoutSlotStyle.EMPTY_ICON.get_image()), "")


func test_the_slot_frame_is_a_white_copy_of_the_module_frame() -> void:
	assert_eq(_frame_fault(LoadoutSlotStyle.FRAME.get_image(), MODULE_FRAME.get_image()), "")


func test_boundary_the_old_plain_dark_square_is_rejected() -> void:
	var old := Image.create_empty(ICON_SIZE.x, ICON_SIZE.y, false, Image.FORMAT_RGBA8)
	old.fill(Color("#0d2030"))
	assert_ne(_icon_fault(old), "")


func test_boundary_the_old_pink_tint_is_rejected() -> void:
	var tinted := Color("#04927a") * Color(2.0, 0.5, 1.2)
	assert_ne(_selected_fault(tinted), "")


func test_boundary_the_teal_module_frame_is_not_a_slot_frame() -> void:
	assert_ne(_frame_fault(MODULE_FRAME.get_image(), MODULE_FRAME.get_image()), "")


## Lowest contrast of [param color] against the menu's backgrounds.
func _worst_contrast(color: Color) -> float:
	var worst := INF
	for background: Color in BACKGROUNDS:
		worst = minf(worst, SpriteEdge.contrast(color, background))
	return worst


## Why [param color] cannot be a selected frame's colour, or "" when it can.
func _selected_fault(color: Color) -> String:
	var own := _worst_contrast(color)
	if own < 4.5:
		return "contrast %.2f is below 4.5" % own
	var resting := _worst_contrast(LoadoutSlotStyle.RESTING)
	if own <= resting:
		return "contrast %.2f is not above the resting frame's %.2f" % [own, resting]
	return ""


## Why [param image] cannot be the empty-slot picture, or "" when it can.
func _icon_fault(image: Image) -> String:
	var img := _rgba(image)
	if img.get_size() != ICON_SIZE:
		return "size %s" % img.get_size()
	var plate := LoadoutSlotStyle.PLATE
	var drawn := 0
	for y in img.get_height():
		for x in img.get_width():
			var pixel := img.get_pixel(x, y)
			if pixel.a8 != 255:
				return "pixel %d,%d is not opaque" % [x, y]
			if pixel.is_equal_approx(plate):
				continue
			drawn += 1
			if SpriteEdge.contrast(pixel, plate) < 3.0:
				return "pixel %d,%d (#%s) is too dim on the plate" % [x, y, pixel.to_html(false)]
	var share := float(drawn) / float(ICON_SIZE.x * ICON_SIZE.y)
	if share < 0.05 or share > 0.40:
		return "%.0f %% of it differs from the plate" % (share * 100.0)
	return ""


## Why [param image] is not a tintable copy of [param reference], or "" when it is.
func _frame_fault(image: Image, reference: Image) -> String:
	var img := _rgba(image)
	var ref := _rgba(reference)
	if img.get_size() != FRAME_SIZE or ref.get_size() != FRAME_SIZE:
		return "size %s against %s" % [img.get_size(), ref.get_size()]
	for y in img.get_height():
		for x in img.get_width():
			var pixel := img.get_pixel(x, y)
			if pixel.a8 != ref.get_pixel(x, y).a8:
				return "alpha differs at %d,%d" % [x, y]
			if pixel.a8 > 0 and (pixel.r8 != 255 or pixel.g8 != 255 or pixel.b8 != 255):
				return "pixel %d,%d (#%s) is not white" % [x, y, pixel.to_html(false)]
	return ""


## A private RGBA8 copy: `Texture2D.get_image()` returns one shared `Image`.
func _rgba(image: Image) -> Image:
	var copy := image.duplicate() as Image
	if copy.is_compressed():
		copy.decompress()
	copy.convert(Image.FORMAT_RGBA8)
	return copy
