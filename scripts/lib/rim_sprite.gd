## Give a dark sprite a readable edge, in place.
##
## Called through `scripts/rim-sprite.sh`, never directly (the wrapper is what verifies the result is still a real PNG).
##
##     godot --headless --path . -s res://scripts/lib/rim_sprite.gd -- <png> [--ordnance] [--keep x,y,w,h]... [--dry-run]
##
## The rule is `scripts/lib/sprite_edge.gd::rimmed()`: only outline pixels too dark to be told from space take the rim colour,
## and no pixel's alpha is added, removed or changed, so canvas, silhouette and hurtbox fit stay as they are. A second run
## changes nothing. `--ordnance` uses the warm rim and recolours red pixels too; the default steel rim keeps red accents.
## `--keep` (repeatable) leaves a rectangle of pixels alone. Run it on hulls, bases and ordnance only, never on wreck art,
## module parts, overlays or glows.
extends SceneTree

const EDGE: GDScript = preload("res://scripts/lib/sprite_edge.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var dry_run := false
	var ordnance := false
	var keep: Array[Rect2i] = []
	var paths: Array[String] = []
	var i := 0
	while i < args.size():
		var arg := args[i]
		if arg == "--dry-run":
			dry_run = true
		elif arg == "--ordnance":
			ordnance = true
		elif arg == "--keep":
			i += 1
			var parts := args[i].split(",") if i < args.size() else PackedStringArray()
			if parts.size() != 4 or not Array(parts).all(func(s: String) -> bool: return s.is_valid_int()):
				_die("--keep takes x,y,w,h in whole pixels")
				return
			keep.append(Rect2i(parts[0].to_int(), parts[1].to_int(), parts[2].to_int(), parts[3].to_int()))
		elif arg.begins_with("--"):
			_die("unknown option: %s" % arg)
			return
		else:
			paths.append(arg)
		i += 1
	if paths.size() != 1:
		_die("usage: rim_sprite.gd <png> [--ordnance] [--keep x,y,w,h]... [--dry-run]")
		return
	_run(paths[0], ordnance, keep, dry_run)


func _die(message: String) -> void:
	printerr("rim_sprite: %s" % message)
	quit(1)


func _run(path: String, ordnance: bool, keep: Array[Rect2i], dry_run: bool) -> void:
	var img := Image.load_from_file(path)
	if img == null:
		_die("cannot load %s" % path)
		return
	img.convert(Image.FORMAT_RGBA8)
	if EDGE.has_opaque_corner(img):
		_die("%s has an opaque corner (a painted background or a full card) - strip it first. Nothing written." % path)
		return

	var rim: Color = EDGE.RIM_ORDNANCE if ordnance else EDGE.RIM_HULL
	var out: Image = EDGE.rimmed(img, rim, not ordnance, keep)
	var changed: int = EDGE.recoloured(img, out)
	print("rim_sprite: %s  %dx%d, %s rim" % [path, img.get_width(), img.get_height(), "ordnance" if ordnance else "hull"])
	for row: Array in [["hub space", EDGE.HUB_SPACE], ["clouds", EDGE.CLOUD]]:
		print("  readable outline on %s: %.0f%% -> %.0f%%  (on its own pixels: %.0f%% -> %.0f%%)" % [
			row[0],
			100.0 * EDGE.readable_share(img, row[1]), 100.0 * EDGE.readable_share(out, row[1]),
			100.0 * EDGE.readable_share(img, row[1], 0), 100.0 * EDGE.readable_share(out, row[1], 0),
		])
	print("  recoloured pixels: %d" % changed)

	if dry_run:
		print("  --dry-run: nothing written")
		quit(0)
		return
	if changed == 0:
		print("  nothing to change; file left as it is")
		quit(0)
		return

	var err := out.save_png(path)
	if err != OK:
		_die("save_png(%s) failed with error %d" % [path, err])
		return
	print("  wrote %s" % path)
	quit(0)
