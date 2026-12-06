extends GutTest
## Guard (Phase 13 t13, plan docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.16 / §4.13): Open Space never despawns an enemy by the
## camera, and the director and the tether lifecycle do nothing in Assault.
##
## 1. A source sweep over the enemy, AI, boss, encounter and hub-level directories for every camera / viewport-edge token. The
##    allowlist is exactly `enemy_path_mover.gd` (Assault rails, Ph15's to retire); it may only grow with a DECISIONS.md line.
## 2. Assault inertness: a director spawns and adopts nothing from 100 ticks; a tethered brain builds no AnchorIdle.

const HARNESS := preload("res://tests/helpers/enemy_ai_harness.gd")
const DIRS := [
	"res://assault/scenes/enemies",
	"res://global/enemy_ai",
	"res://global/boss",
	"res://open_space/systems/encounters",
	"res://open_space/scenes/levels",
]
const TOKENS := ["VisibleOnScreenNotifier2D", "screen_exited", "get_visible_rect", "is_on_screen", "get_camera_2d"]
const ALLOWED := ["res://assault/scenes/enemies/enemy_path_mover.gd"]
const DT := 1.0 / 60.0


func _files(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for sub in dir.get_directories():
		out.append_array(_files(dir_path.path_join(sub)))
	for f in dir.get_files():
		if f.ends_with(".gd") or f.ends_with(".tscn"):
			out.append(dir_path.path_join(f))
	return out


## The tokens [param source] contains.
func _hits(source: String) -> Array[String]:
	var out: Array[String] = []
	for t: String in TOKENS:
		if source.contains(t):
			out.append(t)
	return out


func test_no_camera_edge_token_outside_the_allowlist() -> void:
	var scanned := 0
	var offenders: Array[String] = []
	for d: String in DIRS:
		for path in _files(d):
			scanned += 1
			if path in ALLOWED:
				continue
			var hits := _hits(FileAccess.get_file_as_string(path))
			if not hits.is_empty():
				offenders.append("%s: %s" % [path, ", ".join(hits)])
	assert_gt(scanned, 100, "the sweep reads the real tree")
	assert_eq(offenders, [], "no camera-edge despawn token outside enemy_path_mover.gd")


func test_the_sweep_rejects_a_synthetic_camera_read() -> void:
	assert_eq(_hits("var c = get_viewport().get_camera_2d()"), ["get_camera_2d"])
	assert_eq(_hits("func _ready():\n\tpass\n"), [])


func test_the_allowlist_file_still_needs_its_entry() -> void:
	assert_false(_hits(FileAccess.get_file_as_string(ALLOWED[0])).is_empty(), "an unused allowlist entry is dropped")


func test_a_director_is_inert_in_assault() -> void:
	var h = HARNESS.assault()
	add_child_autofree(h.root)
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var director := EncounterDirector.new()
	director.manual_tick = true
	h.root.add_child(director)
	director.setup(container, h.root, Vector2(100000.0, 0.0))
	h.player.global_position = Vector2(100000.0 + 3000.0, 0.0)
	var stray := Node2D.new()
	container.add_child(stray)
	for i in 100:
		director.tick(DT)
		if i == 50:
			EventBus.enemy_spawned_orphan.emit(stray)
	assert_eq(director.encounters().size(), 0, "nothing spawned")
	assert_eq(director.owned_count(), 0, "nothing adopted")
	assert_null(director.encounter_of(stray), "the orphan is not adopted")
	assert_eq(container.get_child_count(), 1, "only the stray is in the container")


func test_a_tethered_brain_builds_no_anchor_idle_in_assault() -> void:
	var h = HARNESS.assault()
	add_child_autofree(h.root)
	var e := (load("res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn") as PackedScene).instantiate() as CharacterBody2D
	var brain := e.get_node("Brain")
	var t := EncounterTether.new()
	t.leash_radius = 2000.0
	t.track_grace = 2.0
	t.search_seconds = 5.0
	brain.set("rng_seed", 1)
	brain.set("patrol_anchor", Vector2(640.0, 200.0))
	brain.set("tether", t)
	e.global_position = Vector2(640.0, 200.0)
	h.root.add_child(e)
	e.set_physics_process(false)
	e.collision_mask = 0
	h.player.global_position = Vector2(640.0, 600.0)
	for i in 20:
		e._physics_process(DT)
	assert_null(brain.get("anchor_idle"), "no AnchorIdle in Assault")
