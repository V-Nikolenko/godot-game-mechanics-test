# Wreck and derelict-structure art (Phase 6, t9)

Strict top-down, transparent, dead (no lit engines, windows or weapon lights). Scenes using them: t10 / t12.

| File | Size | Reads as | PixelLab object |
|---|---|---|---|
| `wreck_small.png` | 40 | charred drone-sized hull chunk, one wing stub, dull crimson flecks | `b86c6393` (yellow / white glints removed) |
| `wreck_medium.png` | 72 | fighter-class hull, one wing torn off, dark canopy, scorch | `59a5685c` (reds dulled) |
| `wreck_large.png` | 110 | gunship hull snapped in two, tail half pushed 3 px apart, scorched break | `7091a333` (carved and scorched in Godot) |
| `wreck_explosive_glow.png` (+ `wreck_explosive_glow_frames.tres`, `fuse`) | 2 x 48 | overlay: exposed ordnance glow, frame 0 dim ember, frame 1 hot orange | `906d2023` (dim frame derived by darkening) |
| `structure_satellite.png` | 96 | satellite, right panel shattered, antenna boom snapped | `463b743b` (value lifted 1.5x) |
| `structure_cargo_platform.png` | 128 | container deck, grey-blue with faded crimson containers | `d94532d9` (as generated) |
| `structure_station_module.png` | 128 | cross-shaped docking module, two arms ripped off | `6668849c` (orange tears recoloured charcoal, arm tips carved) |

All from `create_map_object`, `view: "high top-down"`. Orange is reserved for the armed / fuse state, so it
appears only in the glow overlay. Drifting debris reuses `environment/debris_1..6.png`.

## Capital wreck pieces (`capital/`, Phase 19 t9)

The broken hulls of the Heavy Gunship, Carrier, Dreadnought and Space Fortress. Canvas = the diameter of the piece's collision
circle, so **the picture is the collision**: the mass fills the circle and nothing reaches past it. Dark, burnt, no lights, no
rim. Gate `tests/integration/test_capital_wreck_sprites.gd`.

No PixelLab: every piece is cut from the ship's own textures in `../enemies/<ship>/` by a throwaway Godot script. A crop of the
hull, the parts below pasted near where they were mounted (pulled inward to fit the circle), lights and embers put out, the
plating greyed and darkened, soot and cracks added, then a jagged outline with three bites and a torn edge. Sockets the hull
leaves empty show a dark girder grid. Pieces are drawn in the ship's frame (nose = +y, port = +x).

| File | Size | Hull crop centre (hull px) | Parts pasted |
|---|---|---|---|
| `heavy_gunship.png` | 100 | (56, 74) | `battery_wreck` x 2 |
| `carrier_bow.png` | 130 | (96, 222) | `gun_wreck` x 2, a bent bow-cannon barrel drawn by the script |
| `carrier_stern.png` | 130 | (96, 72) | `engine` x 2 (burnt), `hangar_wreck` |
| `dreadnought_bow.png` | 120 | (104, 378) | `missile_rack_wreck`, `torpedo_tube` (burnt) |
| `dreadnought_mid.png` | 120 | (134, 232) | `shield_generator_wreck`, port `broadside` (burnt) |
| `dreadnought_stern.png` | 120 | (104, 62) | `engine` x 2 (burnt) |
| `fortress_a.png` | 130 | (272, 112), north-east sector | `battery_missiles_wreck` |
| `fortress_b.png` | 130 | (192, 306), south sector | `generator_wreck` |
| `fortress_c.png` | 130 | (78, 192), west sector | `hangar_wreck` |
