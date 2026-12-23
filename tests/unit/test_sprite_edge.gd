## The measuring and rim rules of `scripts/lib/sprite_edge.gd` (Phase 17 t6), on small drawn images.
##
## NOT characterization: intent. The same library is used by `scripts/rim-sprite.sh`, which rewrites art, and by
## `tests/integration/test_sprite_readability.gd`, so what it may change and what it must leave alone is pinned here.
extends GutTest

const EDGE: GDScript = preload("res://scripts/lib/sprite_edge.gd")

## Navy hull colour: almost as dark as space.
const DARK := Color8(20, 24, 40)
const RED := Color8(150, 30, 40)
const SIZE := 16


# --- builders --------------------------------------------------------------------------------------------------------------------

func _blank(size := SIZE) -> Image:
	return Image.create_empty(size, size, false, Image.FORMAT_RGBA8)


## A square of [param color] with a 2 px transparent margin, so its outline is the square's outer ring.
func _square(color: Color, size := SIZE) -> Image:
	var img := _blank(size)
	img.fill_rect(Rect2i(2, 2, size - 4, size - 4), color)
	return img


func _bytes(img: Image) -> PackedByteArray:
	return img.get_data()


func _alphas(img: Image) -> PackedByteArray:
	var data := img.get_data()
	var out := PackedByteArray()
	for i in range(3, data.size(), 4):
		out.append(data[i])
	return out


# --- contrast --------------------------------------------------------------------------------------------------------------------

func test_contrast_is_the_wcag_ratio() -> void:
	assert_almost_eq(EDGE.contrast(Color.BLACK, Color.WHITE), 21.0, 0.01)
	assert_almost_eq(EDGE.contrast(Color.WHITE, Color.BLACK), 21.0, 0.01, "the order of the two colours does not matter")
	assert_almost_eq(EDGE.contrast(DARK, DARK), 1.0, 0.001)


func test_both_rims_can_be_told_from_both_backgrounds() -> void:
	for rim: Color in [EDGE.RIM_HULL, EDGE.RIM_ORDNANCE]:
		assert_gte(EDGE.contrast(rim, EDGE.HUB_SPACE), EDGE.MIN_CONTRAST, "%s on the hub" % rim)
		assert_gte(EDGE.contrast(rim, EDGE.CLOUD), EDGE.MIN_CONTRAST, "%s on the clouds" % rim)


# --- outline and share -----------------------------------------------------------------------------------------------------------

func test_outline_is_the_solid_ring_next_to_the_outside() -> void:
	# A 12 x 12 square: 4 sides of 12, the corners counted once.
	assert_eq(EDGE.outline(_square(DARK)).size(), 44)


func test_an_enclosed_hole_is_not_outline() -> void:
	var img := _square(DARK)
	img.fill_rect(Rect2i(6, 6, 4, 4), Color(0, 0, 0, 0))
	assert_eq(EDGE.outline(img).size(), 44, "a part socket inside the hull has no outline of its own")


func test_a_hole_open_to_the_edge_is_outline() -> void:
	var img := _square(DARK)
	img.fill_rect(Rect2i(6, 0, 4, 8), Color(0, 0, 0, 0))
	assert_gt(EDGE.outline(img).size(), 44, "a socket open to the outside is part of the silhouette")


func test_a_pixel_on_the_canvas_edge_is_outline() -> void:
	var img := _blank()
	img.fill(DARK)
	assert_eq(EDGE.outline(img).size(), 4 * SIZE - 4)


func test_a_faint_pixel_is_not_solid() -> void:
	var img := _blank()
	img.fill_rect(Rect2i(2, 2, 12, 12), Color(1, 1, 1, 0.4))
	assert_eq(EDGE.outline(img).size(), 0)
	assert_eq(EDGE.readable_share(img, EDGE.HUB_SPACE), 0.0, "an image with nothing solid is not readable")


func test_an_all_dark_disc_cannot_be_seen_on_the_hub() -> void:
	var img := _blank()
	for y in SIZE:
		for x in SIZE:
			if Vector2(x + 0.5, y + 0.5).distance_to(Vector2(SIZE, SIZE) * 0.5) <= 6.0:
				img.set_pixel(x, y, DARK)
	assert_eq(EDGE.readable_share(img, EDGE.HUB_SPACE), 0.0)


func test_an_all_white_disc_cannot_be_seen_on_the_clouds() -> void:
	var img := _blank()
	for y in SIZE:
		for x in SIZE:
			if Vector2(x + 0.5, y + 0.5).distance_to(Vector2(SIZE, SIZE) * 0.5) <= 6.0:
				img.set_pixel(x, y, Color.WHITE)
	assert_eq(EDGE.readable_share(img, EDGE.CLOUD), 0.0)
	assert_eq(EDGE.readable_share(img, EDGE.HUB_SPACE), 1.0)


func test_a_bright_ring_inside_a_dark_outline_counts_within_the_reach() -> void:
	var img := _square(DARK)
	img.fill_rect(Rect2i(3, 3, 10, 10), Color.WHITE)
	img.fill_rect(Rect2i(4, 4, 8, 8), DARK)
	assert_eq(EDGE.readable_share(img, EDGE.HUB_SPACE), 1.0)
	assert_eq(EDGE.readable_share(img, EDGE.HUB_SPACE, 0), 0.0, "reach 0 asks every outline pixel to pass on its own")


func test_a_bright_pixel_beyond_the_reach_does_not_count() -> void:
	var img := _square(DARK)
	img.fill_rect(Rect2i(5, 5, 6, 6), Color.WHITE)  # 3 px inside the outline
	assert_eq(EDGE.readable_share(img, EDGE.HUB_SPACE), 0.0)


func test_measuring_does_not_change_the_image() -> void:
	var img := _square(DARK)
	img.convert(Image.FORMAT_LA8)
	var before := _bytes(img)
	EDGE.readable_share(img, EDGE.HUB_SPACE)
	EDGE.outline(img)
	assert_eq(img.get_format(), Image.FORMAT_LA8, "a shared texture image must not be converted in place")
	assert_eq(_bytes(img), before)


# --- rim -------------------------------------------------------------------------------------------------------------------------

func test_the_rim_recolours_the_outline_and_nothing_else() -> void:
	var img := _square(DARK)
	img.set_pixel(2, 5, Color(DARK, 0.7))
	var out: Image = EDGE.rimmed(img, EDGE.RIM_HULL, true)

	assert_eq(EDGE.readable_share(out, EDGE.HUB_SPACE), 1.0)
	assert_eq(EDGE.readable_share(out, EDGE.CLOUD), 1.0)
	assert_eq(_alphas(out), _alphas(img), "alpha is never added, removed or changed")
	var ring: Array[Vector2i] = EDGE.outline(img)
	var interior_changed := 0
	var outside_changed := 0
	for y in SIZE:
		for x in SIZE:
			if ring.has(Vector2i(x, y)) or out.get_pixel(x, y) == img.get_pixel(x, y):
				continue
			if img.get_pixel(x, y).a > 0.0:
				interior_changed += 1
			else:
				outside_changed += 1
	assert_eq(interior_changed, 0, "no interior pixel changes")
	assert_eq(outside_changed, 0, "no transparent pixel changes")
	assert_eq(EDGE.recoloured(img, out), ring.size())


func test_the_rim_leaves_an_outline_pixel_that_already_reads() -> void:
	var img := _square(DARK)
	img.set_pixel(2, 2, Color.WHITE)
	var out: Image = EDGE.rimmed(img, EDGE.RIM_HULL, true)
	assert_eq(out.get_pixel(2, 2), Color.WHITE)


func test_the_rim_is_idempotent() -> void:
	for rim: Color in [EDGE.RIM_HULL, EDGE.RIM_ORDNANCE]:
		var once: Image = EDGE.rimmed(_square(DARK), rim, false)
		var twice: Image = EDGE.rimmed(once, rim, false)
		assert_eq(_bytes(twice), _bytes(once), "%s: a second run changes nothing" % rim)
		assert_eq(EDGE.recoloured(once, twice), 0)


func test_the_rim_does_not_write_into_the_source() -> void:
	var img := _square(DARK)
	var before := _bytes(img)
	EDGE.rimmed(img, EDGE.RIM_HULL, true)
	assert_eq(_bytes(img), before)


func test_red_accents_are_kept_on_a_hull_and_not_on_ordnance() -> void:
	var img := _square(DARK)
	img.set_pixel(2, 7, RED)
	assert_lt(EDGE.contrast(RED, EDGE.HUB_SPACE), EDGE.MIN_CONTRAST, "precondition: this red fails the contrast rule")
	assert_eq(EDGE.rimmed(img, EDGE.RIM_HULL, true).get_pixel(2, 7), img.get_pixel(2, 7))
	assert_ne(EDGE.rimmed(img, EDGE.RIM_ORDNANCE, false).get_pixel(2, 7), img.get_pixel(2, 7))


func test_keep_rects_are_left_alone() -> void:
	var img := _square(DARK)
	var keep: Array[Rect2i] = [Rect2i(2, 2, 3, 1), Rect2i(13, 13, 1, 1)]
	var out: Image = EDGE.rimmed(img, EDGE.RIM_HULL, true, keep)
	for p: Vector2i in [Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(13, 13)]:
		assert_eq(out.get_pixelv(p), img.get_pixelv(p), "%s is inside a keep rect" % p)
	assert_ne(out.get_pixel(5, 2), img.get_pixel(5, 2), "the pixel past the rect is recoloured")


# --- corners and size ------------------------------------------------------------------------------------------------------------

func test_an_image_with_an_opaque_corner_is_recognised() -> void:
	assert_false(EDGE.has_opaque_corner(_square(DARK)))
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(SIZE - 1, 0), Vector2i(0, SIZE - 1), Vector2i(SIZE - 1, SIZE - 1)]:
		var img := _square(DARK)
		img.set_pixelv(corner, DARK)
		assert_true(EDGE.has_opaque_corner(img), "opaque pixel at %s" % corner)


func test_drawn_size_is_the_used_rect() -> void:
	var img := _blank()
	img.fill_rect(Rect2i(3, 1, 5, 9), DARK)
	assert_eq(EDGE.drawn_size(img), Vector2i(5, 9))
