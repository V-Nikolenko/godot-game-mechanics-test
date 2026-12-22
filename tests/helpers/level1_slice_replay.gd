## Level 1's compiled sections for the tests that read them (Enemy rework phase 5, t17; trimmed in Phase 15 t20b).
##
## `section()` and `placed()` read `Level1Director._build_sections()`, which since Phase 15 t20b compiles `level_1_layout.tscn`
## (`LayoutCompiler.compile()`), so they read the drawn level. Callers: `test_level1_fortress_section.gd` and `test_boss_escort_routes.gd`
## (`section(&"station_assault")`) and `test_heavy_gunship.gd` (`section(&"cloud_descent")`, `placed()`). The slice replay this file was
## named after (`run()`, the lit-laser rows, `wall_placement()` of the retired `LaserWallWave` node) went with level 1's AI gates in t20b:
## it replayed the AI, and level 1 is strict.
##
## No `class_name`: test-only. `preload` it.
extends RefCounted

const DIRECTOR_SCRIPT: GDScript = preload("res://assault/scenes/levels/edelia/1/level_1_director.gd")


## A freshly built section (each call builds new resources; nothing shipped is shared or mutated).
static func section(section_name: StringName) -> LevelSection:
	var d: Node = DIRECTOR_SCRIPT.new()
	var out: LevelSection = null
	for s in d._build_sections():
		if (s as LevelSection).section_name == section_name:
			out = s
	d.free()
	return out


## One `{ "section", "trigger", "delay", "offset", "rel" }` per spawn of `scene_path` in level 1, in encounter order.
## `trigger` is the wave's effective trigger (the running max in list order: `WaveManager` triggers strictly in list order); `rel` =
## trigger + delay, the spawn moment in section time.
static func placed(scene_path: String) -> Array[Dictionary]:
	var d: Node = DIRECTOR_SCRIPT.new()
	var out: Array[Dictionary] = []
	for s in d._build_sections():
		var sec: LevelSection = s
		var effective := -INF
		for w in sec.waves:
			var wave: WaveResource = w
			effective = maxf(effective, wave.trigger_time)
			for e in wave.entries:
				var entry: SpawnEntryResource = e
				if entry.ship_scene == null or entry.ship_scene.resource_path != scene_path:
					continue
				out.append({"section": sec.section_name, "trigger": effective, "delay": entry.spawn_delay,
					"offset": entry.base_offset, "rel": effective + entry.spawn_delay})
	d.free()
	return out
