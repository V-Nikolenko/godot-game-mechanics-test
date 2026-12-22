## A boss's tail fits its ENEMIES_CLEARED section's net (Phase 15 t20b; epic plan docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.21.3).
## Intent tests.
##
## Lint L8 (b) lets an OWN spawn hold an ENEMIES_CLEARED section only when its root class is on the layout budget's
## `cleared_own_allowlist` (the Space Fortress): a boss has no route end, it ends the section by dying. What outlives its death is its tail:
## the death sequence (`config.death_sequence_duration`) plus a round still in flight from a pool that persists after its owner
## (`BulletPool.persist_after_owner_death`; nothing the boss owns fires once its death starts, so the longest such round's `max_time` is the
## rest of the tail). For every layout under `assault/`, every such boss in an ENEMIES_CLEARED section must have tail < that section's
## `enemies_cleared_timeout`. It replaces `test_engagement_deadline.gd::test_the_space_fortress_tail_fits_the_station_assault_timeout`.
##
## The pools are read off the **built** ship (instanced in an Assault harness), never the scene file: the boss's mount pools are built in its
## `_ready()`, so a scene-only read sees none and the row could never fail (the retired row's non-vacuity rule).
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const FORTRESS := "res://assault/scenes/enemies/space_fortress/space_fortress.tscn"

## scene path -> { "death", "round", "pools" }: one build per boss scene per run.
var _tails: Dictionary = {}


func after_all() -> void:
	_tails = {}


## The tail of `scene`'s boss: `{ "death": s, "round": the longest persisting round's max_time, "pools": persisting pools }`.
func _tail(scene: PackedScene) -> Dictionary:
	var path := scene.resource_path
	if _tails.has(path):
		return _tails[path]
	var h: RefCounted = HARNESS.assault()
	add_child(h.root)
	var ship := scene.instantiate()
	h.root.add_child(ship)
	var death := 0.0
	var cfg: Variant = ship.get(&"config")
	if cfg is Resource and (cfg as Resource).get(&"death_sequence_duration") != null:
		death = float((cfg as Resource).get(&"death_sequence_duration"))
	var round := 0.0
	var pools := 0
	for node in ship.find_children("*", "BulletPool", true, false):
		var pool := node as BulletPool
		if not pool.persist_after_owner_death or pool.bullet_scene == null:
			continue
		pools += 1
		var r := pool.bullet_scene.instantiate()
		var t: Variant = r.get(&"max_time")
		round = maxf(round, float(t) if t != null else 0.0)
		r.free()
	remove_child(h.root)
	h.root.free()
	var out := {"death": death, "round": round, "pools": pools}
	_tails[path] = out
	return out


## One `{ "where", "scene", "tail", "timeout" }` per allowlisted OWN boss in an ENEMIES_CLEARED section of `layout`.
func _bosses(layout: AssaultLayout) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var budget: LayoutBudget = layout.budget if layout.budget != null else LayoutBudget.new()
	for section in layout.sections():
		if section.end_condition != LevelSection.EndCondition.ENEMIES_CLEARED:
			continue
		for wave in section.waves():
			for spawn in wave.spawns():
				if spawn.enemy == null or spawn.motion != SpawnEntryResource.LayoutMotion.OWN:
					continue
				var allowed := false
				for c in LayoutLint.root_classes(spawn.enemy):
					if budget.cleared_own_allowlist.has(c):
						allowed = true
				if not allowed:
					continue  # lint L8 (b) already makes it an error
				var t := _tail(spawn.enemy)
				out.append({"where": str(layout.get_path_to(spawn)), "scene": spawn.enemy.resource_path, "tail": t,
						"timeout": section.enemies_cleared_timeout})
	return out


## The bosses of `layout` whose tail does not fit (empty = it passes).
func _misfits(layout: AssaultLayout) -> Array[String]:
	var out: Array[String] = []
	for b: Dictionary in _bosses(layout):
		var t: Dictionary = b["tail"]
		var tail := float(t["death"]) + float(t["round"])
		if not tail < float(b["timeout"]):
			out.append("%s: death %.2f s + persisting round %.2f s = %.2f s, not under the %.2f s timeout"
					% [b["where"], t["death"], t["round"], tail, b["timeout"]])
	return out


func _find_layouts(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for f in dir.get_files():
		if f.ends_with("_layout.tscn"):
			out.append(dir_path.path_join(f))
	for d in dir.get_directories():
		_find_layouts(dir_path.path_join(d), out)


func test_every_cleared_section_boss_tail_fits_its_timeout() -> void:
	var paths: Array[String] = []
	_find_layouts("res://assault", paths)
	assert_has(paths, "res://assault/scenes/levels/edelia/1/level_1_layout.tscn", "the sweep finds level 1's layout")
	var checked := 0
	for p in paths:
		var layout := (load(p) as PackedScene).instantiate() as AssaultLayout
		if layout == null:
			continue
		for b: Dictionary in _bosses(layout):
			checked += 1
			var t: Dictionary = b["tail"]
			assert_gt(int(t["pools"]), 0, "%s builds a persisting pool (the tail is not vacuous)" % b["where"])
			assert_gt(float(t["death"]), 0.0, "%s has a death sequence" % b["where"])
			gut.p("%s: death %.2f s + persisting round %.2f s = %.2f s of the %.1f s net" % [b["where"], t["death"], t["round"],
					float(t["death"]) + float(t["round"]), b["timeout"]])
		assert_eq(_misfits(layout), [] as Array[String], "%s: every cleared-section boss's tail fits" % p)
		layout.free()
	assert_gte(checked, 1, "at least one boss checked (level 1's fortress in station_assault)")


## A synthetic layout: one ENEMIES_CLEARED section, its timeout `timeout`, holding an OWN Space Fortress.
func _fortress_layout(timeout: float) -> AssaultLayout:
	var layout := AssaultLayout.new()
	var section := LayoutSection.new()
	section.name = "Cleared"
	section.end_condition = LevelSection.EndCondition.ENEMIES_CLEARED
	section.enemies_cleared_timeout = timeout
	layout.add_child(section)
	var wave := LayoutWave.new()
	wave.name = "W0"
	section.add_child(wave)
	var spawn := LayoutSpawn.new()
	spawn.name = "Fortress"
	spawn.enemy = load(FORTRESS) as PackedScene
	spawn.motion = SpawnEntryResource.LayoutMotion.OWN
	var c := Curve2D.new()
	c.add_point(Vector2(640.0, -100.0))
	spawn.curve = c
	wave.add_child(spawn)
	return layout


func test_a_section_one_second_shorter_than_the_fortress_tail_fails() -> void:
	var t := _tail(load(FORTRESS) as PackedScene)
	var tail := float(t["death"]) + float(t["round"])
	assert_gt(tail, 1.0, "precondition: a fortress tail longer than a second")
	var short := _fortress_layout(tail - 1.0)
	assert_eq(_misfits(short).size(), 1, "a timeout 1 s under the tail fails")
	short.free()
	var long := _fortress_layout(tail + 1.0)
	assert_eq(_bosses(long).size(), 1, "control: the fortress is seen")
	assert_eq(_misfits(long), [] as Array[String], "control: a timeout 1 s over the tail passes")
	long.free()
