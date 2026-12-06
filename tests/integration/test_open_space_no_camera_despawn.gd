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


## A director with dynamic encounters and the Salvage event enabled, ticked 250 s of game time (100 ticks of 2.5 s) (past the 45 s first dynamic attempt and the
## 200 s Salvage ceiling) with the player 3000 px from the origin (outside the safe radius). Each tick one orphan launched by a ship already
## in the container is announced, which the director adopts whenever that ship belongs to an encounter. Returns the director, the
## container and the number of orphans adopted.
func _run(h: RefCounted, stop_when_adopted: bool = false) -> Dictionary:
	add_child_autofree(h.root)
	var container := Node2D.new()
	container.name = "EnemyContainer"
	h.root.add_child(container)
	var director := EncounterDirector.new()
	director.manual_tick = true
	director.dynamic_enabled = true
	director.dynamic_defs = [EncounterCatalog.hub_dynamic()[0]]  # the cheapest roll: the scout (three small drones)
	h.root.add_child(director)
	director.setup(container, h.root, Vector2(100000.0, 0.0))
	h.player.global_position = Vector2(100000.0 + 3000.0, 0.0)
	var stray_launcher := Node2D.new()
	stray_launcher.set_meta(&"stray", true)
	container.add_child(stray_launcher)
	var adopted := 0
	var emitted := 0
	for i in 100:
		director.tick(2.5)
		# One orphan per tick; its launcher is a spawned ship when there is one (Open Space adopts it), else the stray.
		var launcher: Node = stray_launcher
		for ship: Node in container.get_children():
			if not ship.has_meta(&"stray"):
				launcher = ship
				break
		var orphan := Node2D.new()
		orphan.set_meta(&"stray", true)
		orphan.set_meta(EncounterDirector.LAUNCHED_BY_META, launcher)
		container.add_child(orphan)
		EventBus.enemy_spawned_orphan.emit(orphan)
		emitted += 1
		if director.encounter_of(orphan) != null:
			adopted += 1
		if stop_when_adopted and adopted > 0:
			break
	return {"director": director, "container": container, "adopted": adopted, "emitted": emitted}


func test_the_open_space_control_spawns_and_adopts() -> void:
	var r := _run(HARNESS.open_space(), true)
	assert_gt(r.director.encounters().size(), 0, "the same ticks do spawn in Open Space")
	assert_gt(r.emitted, 0, "orphans were announced")
	assert_gt(r.adopted, 0, "and the same kind of orphan is adopted")


func test_a_director_is_inert_in_assault() -> void:
	var r := _run(HARNESS.assault())
	assert_eq(r.director.encounters().size(), 0, "nothing spawned")
	assert_eq(r.director.owned_count(), 0, "nothing owned")
	assert_eq(r.adopted, 0, "no orphan is adopted")
	assert_gt(r.emitted, 0, "orphans were announced meanwhile")
	for ship: Node in r.container.get_children():
		assert_true(ship.has_meta(&"stray"), "only the test's own nodes are in the container")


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
