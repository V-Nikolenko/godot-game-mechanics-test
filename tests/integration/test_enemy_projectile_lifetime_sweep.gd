## Sweep: every enemy projectile, present and future, expires on its own (Phase 15 t25, plan 2.26).
## Universe = every .tscn under the enemy projectile dirs + every scene a pool export
## (`bullet_scene` / `round_scene`) of an enemy scene instantiates. Scenes are read through
## PackedScene.get_state() (never instantiated), walking inherited base scenes.
## Each must carry a ProjectileLifetime with finite max_time and the world-rect rule on, or be on
## an explicit owner-ticked list, or be a mine with a finite life (or an explicit placed exception).
extends GutTest

const ROOTS: Array[String] = [
	"res://assault/scenes/projectiles/enemy_bullet", "res://assault/scenes/projectiles/enemy_ordnance",
	"res://assault/scenes/projectiles/enemy_rockets", "res://assault/scenes/projectiles/hijack_pulse",
	"res://assault/scenes/projectiles/enemy_beams",
]
const ENEMY_ROOT := "res://assault/scenes"
const POOL_PROPS: Array[StringName] = [&"bullet_scene", &"round_scene"]
## Owner-ticked: the owner calls tick()/step(); nothing free-flies, so no lifetime node is needed.
const OWNER_TICKED := {
	"res://assault/scenes/projectiles/enemy_beams/beam.tscn": "EnemyBeam, ticked and cancelled by its owner",
	"res://assault/scenes/projectiles/enemy_beams/sweep_beam.tscn": "EnemyBeam",
	"res://assault/scenes/projectiles/enemy_beams/lance.tscn": "EnemyBeam",
	"res://assault/scenes/projectiles/enemy_beams/twin_beam.tscn": "EnemyBeam",
	"res://assault/scenes/projectiles/enemy_beams/energy_ring.tscn": "EnergyRing, ticked by its owner (FADE ends it)",
}
## Mines: finite mine_life (or backstop max_time); a placed mine with placed_life 0 never fizzles by design.
const MINES: Array[String] = [
	"res://assault/scenes/projectiles/enemy_ordnance/mine.tscn",
	"res://assault/scenes/projectiles/enemy_ordnance/mines/",
]
const PLACED_FOREVER: Array[String] = []
## Player-owned projectiles are out of the universe.
const PLAYER_OWNED: Array[String] = [
	"res://assault/scenes/projectiles/bullets/", "res://assault/scenes/projectiles/missiles/",
	"res://assault/scenes/projectiles/piercing_beam/",
]

var _universe: Array[String] = []


func before_all() -> void:
	_universe = _collect_universe()
	print("PROJECTILE LIFETIME SWEEP: universe = %d scenes" % _universe.size())


func _scenes_under(dir: String, out: Array[String]) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".tscn"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_scenes_under(dir.path_join(d), out)


func _is_player_owned(p: String) -> bool:
	for pre in PLAYER_OWNED:
		if p.begins_with(pre):
			return true
	return false


func _collect_universe() -> Array[String]:
	var set := {}
	var files: Array[String] = []
	for r in ROOTS:
		_scenes_under(r, files)
	for p in files:
		set[p] = true
	var enemy_files: Array[String] = []
	_scenes_under(ENEMY_ROOT, enemy_files)
	for p in enemy_files:
		if p.begins_with("res://assault/scenes/projectiles/"):
			continue
		var scene := load(p) as PackedScene
		if scene == null:
			continue
		var st := scene.get_state()
		for i in st.get_node_count():
			for j in st.get_node_property_count(i):
				if st.get_node_property_name(i, j) in POOL_PROPS:
					var v = st.get_node_property_value(i, j)
					if v is PackedScene and not _is_player_owned(v.resource_path):
						set[v.resource_path] = true
	var out: Array[String] = []
	for k in set:
		if not _is_player_owned(k):
			out.append(k)
	out.sort()
	return out


## Effective properties of the node called `node_name` in `scene`, base scenes first, own overrides win.
func _node_props(scene: PackedScene, node_name: String) -> Dictionary:
	var props := {}
	var st := scene.get_state()
	var base := st.get_node_instance(0) if st.get_node_count() > 0 else null
	if base != null:
		props = _node_props(base, node_name)
	for i in st.get_node_count():
		if str(st.get_node_name(i)) == node_name or (node_name == "" and i == 0):
			for j in st.get_node_property_count(i):
				props[st.get_node_property_name(i, j)] = st.get_node_property_value(i, j)
	return props


func _has_node_named(scene: PackedScene, node_name: String) -> bool:
	var st := scene.get_state()
	for i in st.get_node_count():
		if str(st.get_node_name(i)) == node_name:
			return true
	var base := st.get_node_instance(0) if st.get_node_count() > 0 else null
	return base != null and _has_node_named(base, node_name)


func _starts_with_any(p: String, list: Array[String]) -> bool:
	for x in list:
		if p.begins_with(x):
			return true
	return false


## Returns "" when the scene expires on its own, else the reason it does not.
func _verdict(path: String, scene: PackedScene) -> String:
	if OWNER_TICKED.has(path):
		return ""
	if _has_node_named(scene, "ProjectileLifetime"):
		var lt := _node_props(scene, "ProjectileLifetime")
		var mt: float = lt.get("max_time", 0.0)
		var world: bool = lt.get("use_world_rect", true)
		if mt > 0.0 and world:
			return ""
		if _starts_with_any(path, MINES):
			var ml: float = _node_props(scene, "").get("mine_life", 8.0)
			if ml > 0.0 or path in PLACED_FOREVER:
				return ""
		return "ProjectileLifetime max_time=%s use_world_rect=%s" % [mt, world]
	if _starts_with_any(path, MINES):
		var ml2: float = _node_props(scene, "").get("mine_life", 8.0)
		if ml2 > 0.0:
			return ""
	return "no ProjectileLifetime node"


func test_universe_is_non_empty_and_counted() -> void:
	assert_gt(_universe.size(), 25, "universe counted: %d" % _universe.size())
	assert_true("res://assault/scenes/projectiles/enemy_bullet/rounds/pulse_round.tscn" in _universe)
	assert_true("res://assault/scenes/projectiles/hijack_pulse/hijack_pulse.tscn" in _universe)
	assert_true("res://assault/scenes/projectiles/enemy_rockets/dumb_rocket.tscn" in _universe)


func test_every_enemy_projectile_expires_on_its_own() -> void:
	var bad: Array[String] = []
	for p in _universe:
		var scene := load(p) as PackedScene
		assert_not_null(scene, p)
		if scene == null:
			continue
		var why := _verdict(p, scene)
		if why != "":
			bad.append("%s: %s" % [p, why])
	assert_eq(bad, [], "enemy projectiles with no own expiry")


func test_owner_ticked_entries_exist() -> void:
	for p in OWNER_TICKED:
		assert_true(ResourceLoader.exists(p), "listed owner-ticked scene exists: " + p)


func test_inherited_lifetime_is_resolved_through_base_scenes() -> void:
	var s := load("res://assault/scenes/projectiles/enemy_bullet/rounds/pulse_round.tscn") as PackedScene
	var lt := _node_props(s, "ProjectileLifetime")
	assert_eq(lt.get("max_time"), 8.0, "derived override wins")
	assert_eq(_verdict("res://x/pulse_round.tscn", s), "")


func test_a_synthetic_scene_without_a_lifetime_fails() -> void:
	var root := Area2D.new()
	root.name = "Synthetic"
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	assert_ne(_verdict("res://synthetic/enemy_shot.tscn", packed), "", "no lifetime -> fails")


func test_a_synthetic_scene_with_zero_max_time_fails() -> void:
	var root := Area2D.new()
	root.name = "Synthetic"
	var lt := ProjectileLifetime.new()
	lt.name = "ProjectileLifetime"
	root.add_child(lt)
	lt.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	assert_ne(_verdict("res://synthetic/enemy_shot.tscn", packed), "", "max_time 0 -> fails")
	var root2 := Area2D.new()
	var lt2 := ProjectileLifetime.new()
	lt2.name = "ProjectileLifetime"
	lt2.max_time = 3.0
	root2.add_child(lt2)
	lt2.owner = root2
	var p2 := PackedScene.new()
	p2.pack(root2)
	root2.free()
	assert_eq(_verdict("res://synthetic/enemy_shot.tscn", p2), "", "finite max_time passes")
