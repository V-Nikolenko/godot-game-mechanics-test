## The one home of the sprite edge rules (Phase 17 t6): the numbers, how a sprite's outline is measured and how a dark one is
## rimmed. Static only, no `class_name`; `scripts/lib/rim_sprite.gd` (the tool) and `tests/integration/test_sprite_readability.gd`
## (the gate) both `preload` it, so they measure alike.
##
## A sprite is readable against a background when most of its **outline** (solid pixels next to the outside) has a solid pixel
## of WCAG contrast `MIN_CONTRAST` or more within `REACH` px. The rim tool recolours only the outline pixels whose own contrast
## against space is too low, and never touches alpha.
##
## Every function works on a private RGBA8 copy: `Texture2D.get_image()` returns one shared `Image`.
extends RefCounted

## The Open Space hub's background and level 1's cloud deck.
const HUB_SPACE := Color(0.04, 0.04, 0.08)
const CLOUD := Color(0.81, 0.87, 0.94)
const MIN_CONTRAST := 3.0
## Chebyshev distance, px, within which a bright pixel makes an outline pixel readable.
const REACH := 2
const SOLID_ALPHA := 0.5
## The gate's floor: this share of the outline is readable on each background.
const MIN_SHARE := 0.60
const RIM_HULL := Color(0.33, 0.45, 0.62)
const RIM_ORDNANCE := Color(0.80, 0.30, 0.30)


## WCAG contrast ratio of two colours, 1 to 21.
static func contrast(a: Color, b: Color) -> float:
	return _ratio(_luminance(a.r, a.g, a.b), _luminance(b.r, b.g, b.b))


## Solid pixels (alpha >= `SOLID_ALPHA`) 4-adjacent to the outside: the region a 4-connected flood reaches through non-solid
## pixels from a one-pixel margin around the image. An enclosed hole (a part socket) is not outside.
static func outline(img: Image) -> Array[Vector2i]:
	var copy := _rgba(img)
	var w := copy.get_width()
	var h := copy.get_height()
	var bytes := copy.get_data()

	# The padded grid: 0 = not solid and not reached, 1 = solid, 2 = outside.
	var pw := w + 2
	var cells := PackedByteArray()
	cells.resize(pw * (h + 2))
	var min_alpha := ceili(SOLID_ALPHA * 255.0)
	for y in h:
		for x in w:
			if bytes[(y * w + x) * 4 + 3] >= min_alpha:
				cells[(y + 1) * pw + x + 1] = 1

	var stack := PackedInt32Array([0])
	cells[0] = 2
	var size := cells.size()
	var steps: Array[int] = [-1, 1, -pw, pw]
	while not stack.is_empty():
		var p := stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		for step: int in steps:
			var q := p + step
			# A sideways step off a row lands on the margin column of the next one, which is outside too.
			if q >= 0 and q < size and cells[q] == 0:
				cells[q] = 2
				stack.append(q)

	var edge: Array[Vector2i] = []
	for y in h:
		for x in w:
			var p := (y + 1) * pw + x + 1
			if cells[p] == 1 and (cells[p - 1] == 2 or cells[p + 1] == 2 or cells[p - pw] == 2 or cells[p + pw] == 2):
				edge.append(Vector2i(x, y))
	return edge


## Share (0..1) of the outline pixels that have a solid pixel of contrast >= `MIN_CONTRAST` against [param background] within
## [param reach] px (Chebyshev; 0 = the pixel itself). 0 for an image with no outline.
static func readable_share(img: Image, background: Color, reach := REACH) -> float:
	var copy := _rgba(img)
	return share_of(copy, outline(copy), background, reach)


## `readable_share()` with the outline already found, for a caller that measures one image more than once.
static func share_of(img: Image, edge: Array[Vector2i], background: Color, reach := REACH) -> float:
	if edge.is_empty():
		return 0.0
	var copy := _rgba(img)
	var w := copy.get_width()
	var h := copy.get_height()
	var bytes := copy.get_data()
	var linear := _linear_table()
	var back := _luminance(background.r, background.g, background.b)
	var min_alpha := ceili(SOLID_ALPHA * 255.0)
	var readable := 0
	for p: Vector2i in edge:
		var found := false
		for y in range(maxi(p.y - reach, 0), mini(p.y + reach + 1, h)):
			for x in range(maxi(p.x - reach, 0), mini(p.x + reach + 1, w)):
				var i := (y * w + x) * 4
				if bytes[i + 3] < min_alpha:
					continue
				var lum := 0.2126 * linear[bytes[i]] + 0.7152 * linear[bytes[i + 1]] + 0.0722 * linear[bytes[i + 2]]
				if _ratio(lum, back) >= MIN_CONTRAST:
					found = true
					break
			if found:
				break
		if found:
			readable += 1
	return float(readable) / float(edge.size())


## A copy in which each outline pixel whose **own** contrast against `HUB_SPACE` is below `MIN_CONTRAST` takes [param rim]'s
## colour and keeps its alpha. With [param keep_accents] a red pixel is left alone; pixels inside a [param keep] rect are too.
static func rimmed(img: Image, rim: Color, keep_accents: bool, keep: Array[Rect2i] = []) -> Image:
	var copy := _rgba(img)
	var w := copy.get_width()
	var bytes := copy.get_data()
	for p: Vector2i in outline(copy):
		if _inside_any(p, keep):
			continue
		var i := (p.y * w + p.x) * 4
		var own := Color8(bytes[i], bytes[i + 1], bytes[i + 2])
		if contrast(own, HUB_SPACE) >= MIN_CONTRAST:
			continue
		if keep_accents and own.r >= 0.35 and own.r > 1.4 * own.b:
			continue
		bytes[i] = rim.r8
		bytes[i + 1] = rim.g8
		bytes[i + 2] = rim.b8
	return Image.create_from_data(w, copy.get_height(), false, Image.FORMAT_RGBA8, bytes)


## Number of pixels that differ between two images of one size.
static func recoloured(before: Image, after: Image) -> int:
	var a := _rgba(before).get_data()
	var b := _rgba(after).get_data()
	var count := 0
	for i in range(0, a.size(), 4):
		if a[i] != b[i] or a[i + 1] != b[i + 1] or a[i + 2] != b[i + 2] or a[i + 3] != b[i + 3]:
			count += 1
	return count


## True when any of the four corner pixels is solid: a painted background or a full card, which has no outline to rim.
static func has_opaque_corner(img: Image) -> bool:
	var copy := _rgba(img)
	var right := copy.get_width() - 1
	var bottom := copy.get_height() - 1
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(right, 0), Vector2i(0, bottom), Vector2i(right, bottom)]:
		if copy.get_pixelv(corner).a >= SOLID_ALPHA:
			return true
	return false


## The size of what is drawn: the bounding box of every pixel with any alpha.
static func drawn_size(img: Image) -> Vector2i:
	return img.get_used_rect().size


static func _rgba(img: Image) -> Image:
	var copy := img.duplicate() as Image
	if copy.is_compressed():
		copy.decompress()
	copy.convert(Image.FORMAT_RGBA8)
	return copy


static func _inside_any(p: Vector2i, rects: Array[Rect2i]) -> bool:
	for rect: Rect2i in rects:
		if rect.has_point(p):
			return true
	return false


static func _ratio(a: float, b: float) -> float:
	return (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)


## Relative luminance of an sRGB colour.
static func _luminance(r: float, g: float, b: float) -> float:
	return 0.2126 * _linear(r) + 0.7152 * _linear(g) + 0.0722 * _linear(b)


static func _linear(channel: float) -> float:
	return channel / 12.92 if channel <= 0.04045 else pow((channel + 0.055) / 1.055, 2.4)


## `_linear()` of every 8-bit channel value.
static func _linear_table() -> PackedFloat32Array:
	var table := PackedFloat32Array()
	table.resize(256)
	for v in 256:
		table[v] = _linear(v / 255.0)
	return table
