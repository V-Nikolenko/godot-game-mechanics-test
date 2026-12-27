extends GutTest
## Gate over the nine capital wreck pieces (Phase 19 t9, plan §2.9). Each piece is one circular `Wreck`, so **the picture is the
## collision**: the canvas is the circle's diameter, the drawn mass fills the circle and nothing reaches outside it. Intent test.

const DIR := "res://assault/assets/sprites/wrecks/capital/"
## name -> canvas, which is the diameter of the piece's collision circle (plan §2.10).
const PIECES := {
	"heavy_gunship": 100,
	"carrier_bow": 130,
	"carrier_stern": 130,
	"dreadnought_bow": 120,
	"dreadnought_mid": 120,
	"dreadnought_stern": 120,
	"fortress_a": 130,
	"fortress_b": 130,
	"fortress_c": 130,
}
const DIRECTIONS := 360
## How far short of the circle's edge the drawn mass may stop in a direction, and how many directions must get that close.
const REACH_SLACK := 8.0
const MIN_REACHING_SHARE := 0.80
## Of the disc `REACH_SLACK` inside the edge, the share that is drawn: a ring or a crescent is not a solid wreck.
const MIN_FILL_SHARE := 0.90
const OPAQUE_LIMIT := 0.90
## Alpha byte from which a pixel counts as drawn mass (half).
const SOLID_ALPHA := 128


func _image(name: String) -> Image:
	var tex := load(DIR + name + ".png") as Texture2D
	assert_not_null(tex, "%s.png loads" % name)
	return tex.get_image() if tex != null else null


## The image's alpha channel, one byte per pixel. A private RGBA8 copy: `get_image()` returns a shared `Image`.
func _alpha(img: Image) -> PackedByteArray:
	var copy: Image = img.duplicate()
	copy.convert(Image.FORMAT_RGBA8)
	var bytes := copy.get_data()
	var alpha := PackedByteArray()
	alpha.resize(bytes.size() / 4)
	for i in alpha.size():
		alpha[i] = bytes[i * 4 + 3]
	return alpha


## Share of the `DIRECTIONS` rays from the centre whose farthest solid pixel is within `REACH_SLACK` of the circle's edge.
func _reaching_share(img: Image) -> float:
	var alpha := _alpha(img)
	var width := img.get_width()
	var centre := Vector2(img.get_size()) * 0.5
	var radius := width * 0.5
	var reaching := 0
	for i in DIRECTIONS:
		var dir := Vector2.from_angle(TAU * i / DIRECTIONS)
		var r := radius - 0.5
		while r >= radius - REACH_SLACK:
			var p := Vector2i((centre + dir * r).floor())
			if alpha[p.y * width + p.x] >= SOLID_ALPHA:
				reaching += 1
				break
			r -= 0.5
	return float(reaching) / float(DIRECTIONS)


## One pass over the pixels: `outside` = drawn pixels (any alpha) whose centre lies outside the circle, `fill` = the solid share
## of the disc `REACH_SLACK` inside its edge, `opaque` = the fully opaque share of the whole canvas.
func _measure(img: Image) -> Dictionary:
	var alpha := _alpha(img)
	var width := img.get_width()
	var centre := Vector2(img.get_size()) * 0.5
	var radius_sq := pow(width * 0.5, 2.0)
	var inner_sq := pow(width * 0.5 - REACH_SLACK, 2.0)
	var outside := 0
	var inner := 0
	var solid := 0
	var opaque := 0
	for i in alpha.size():
		var a := alpha[i]
		var d := Vector2(i % width + 0.5, i / width + 0.5).distance_squared_to(centre)
		if a > 0 and d > radius_sq:
			outside += 1
		if d <= inner_sq:
			inner += 1
			if a >= SOLID_ALPHA:
				solid += 1
		if a == 255:
			opaque += 1
	return {outside = outside, fill = float(solid) / float(inner), opaque = float(opaque) / float(alpha.size())}


func test_the_folder_holds_exactly_the_nine_pieces() -> void:
	var found: Array[String] = []
	for file in DirAccess.get_files_at(DIR):
		if file.ends_with(".png"):
			found.append(file.get_basename())
	found.sort()
	var want: Array = PIECES.keys()
	want.sort()
	assert_eq(found, Array(want, TYPE_STRING, &"", null), "one PNG per piece, no other")


## One loop, not `use_parameters()`: GUT spends a frame on every parameter, which alone cost more than the file's time allowance.
func test_each_piece_fills_its_circle_on_a_transparent_canvas() -> void:
	for name: String in PIECES:
		var img := _image(name)
		if img == null:
			continue
		assert_eq(img.get_size(), Vector2i(PIECES[name], PIECES[name]), "%s canvas is the circle's diameter" % name)
		assert_gte(_reaching_share(img), MIN_REACHING_SHARE, "%s outline reaches the circle's edge" % name)
		var m := _measure(img)
		assert_eq(m.outside, 0, "%s draws nothing outside its circle" % name)
		assert_gte(m.fill, MIN_FILL_SHARE, "%s is solid inside" % name)
		assert_lt(m.opaque, OPAQUE_LIMIT, "%s is not a painted-in card" % name)
		assert_eq(img.get_pixel(0, 0).a, 0.0, "%s corner is transparent" % name)


# -- Controls: each rule can reject -----------------------------------------------------------

## A 100 px canvas holding a disc from `inner` to `outer` px of its centre.
func _synthetic(outer: float, inner: float = 0.0) -> Image:
	var img := Image.create_empty(100, 100, false, Image.FORMAT_RGBA8)
	for y in 100:
		for x in 100:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(50, 50))
			if d <= outer and d >= inner:
				img.set_pixel(x, y, Color.DIM_GRAY)
	return img


func test_the_rules_reject_bad_art() -> void:
	assert_eq(_reaching_share(_synthetic(50.0)), 1.0, "a full disc reaches everywhere")
	assert_lt(_reaching_share(_synthetic(40.0)), MIN_REACHING_SHARE, "a disc 10 px short does not")
	assert_gt(_measure(_synthetic(60.0)).outside, 0, "a mass past the circle is seen")
	assert_lt(_measure(_synthetic(50.0, 30.0)).fill, MIN_FILL_SHARE, "a ring is not a solid piece")
	assert_gt(_measure(_synthetic(80.0)).opaque, OPAQUE_LIMIT, "a card is too opaque")
