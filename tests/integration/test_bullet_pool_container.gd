## BulletPool's container (Phase 15 t24, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.25): the explicit `container` export, else the nearest
## ancestor in `BulletPool.CONTAINER_GROUP`, else today's `get_parent().get_parent()`. `WaveManager.enemy_container`, the hub's `EnemyContainer` and every
## `EscortContainer` are in the group, so the container a pool resolves is unchanged for every shooter that resolves one today (the differential rows: each
## expected value is the grandparent, which is what the old code returned). Intent tests.
extends GutTest

const BulletFixture := preload("res://tests/helpers/pool_bullet_fixture.gd")
const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const FIXTURE: GDScript = preload("res://tests/helpers/dreadnought_fixture.gd")
const FIGHTER: PackedScene = preload("res://assault/scenes/enemies/fighter/fighter.tscn")
const HUB_SCENE := "res://open_space/scenes/levels/sector_hub.tscn"

var _scene: PackedScene


func before_all() -> void:
	var proto := Node2D.new()
	proto.set_script(BulletFixture)
	_scene = PackedScene.new()
	_scene.pack(proto)
	proto.free()


func _ship_with_pool(parent: Node) -> BulletPool:
	var ship := Node2D.new()
	parent.add_child(ship)
	var pool := BulletPool.new()
	pool.bullet_scene = _scene
	pool.pool_size = 2
	ship.add_child(pool)
	return pool


func _pools_of(ship: Node) -> Array[BulletPool]:
	var out: Array[BulletPool] = []
	for p in ship.find_children("*", "BulletPool", true, false):
		out.append(p as BulletPool)
	return out


# ── The resolution order ─────────────────────────────────────────────────────────────────────────

func test_the_group_constant_is_projectile_container() -> void:
	assert_eq(BulletPool.CONTAINER_GROUP, &"projectile_container")


func test_a_pool_with_no_group_ancestor_falls_back_to_the_grandparent() -> void:
	var plain := Node2D.new()
	add_child_autofree(plain)
	var pool := _ship_with_pool(plain)
	assert_eq(pool.resolved_container(), plain, "no export, no group: pool -> ship -> container, as before")


func test_the_explicit_export_wins_over_the_group_and_the_grandparent() -> void:
	var grouped := Node2D.new()
	grouped.add_to_group(BulletPool.CONTAINER_GROUP)
	add_child_autofree(grouped)
	var chosen := Node2D.new()
	add_child_autofree(chosen)
	var ship := Node2D.new()
	grouped.add_child(ship)
	var pool := BulletPool.new()
	pool.bullet_scene = _scene
	pool.container = chosen
	ship.add_child(pool)
	assert_eq(pool.resolved_container(), chosen)
	assert_eq(pool.acquire(Vector2.ZERO).get_parent(), chosen, "acquire() reparents into the exported container")


func test_the_nearest_group_ancestor_wins() -> void:
	var level := Node2D.new()
	level.add_to_group(BulletPool.CONTAINER_GROUP)
	add_child_autofree(level)
	var inner := Node2D.new()
	inner.add_to_group(BulletPool.CONTAINER_GROUP)
	level.add_child(inner)
	var pool := _ship_with_pool(inner)
	assert_eq(pool.resolved_container(), inner)


func test_a_group_ancestor_deeper_than_the_grandparent_is_still_found() -> void:
	var level := Node2D.new()
	level.add_to_group(BulletPool.CONTAINER_GROUP)
	add_child_autofree(level)
	var mid := Node2D.new()
	level.add_child(mid)
	var ship := Node2D.new()
	mid.add_child(ship)
	var holder := Node2D.new()
	ship.add_child(holder)
	var pool := BulletPool.new()
	pool.bullet_scene = _scene
	holder.add_child(pool)
	assert_eq(pool.resolved_container(), level, "a pool nested below the ship resolves to the group, not to a ship's child")


# ── Differential rows: the container is today's ─────────────────────────────────────────────────

func test_a_level_enemy_resolves_the_wave_managers_enemy_container() -> void:
	var root := Node2D.new()
	add_child_autofree(root)
	var container := Node2D.new()
	root.add_child(container)
	var wm := WaveManager.new()
	root.add_child(wm)
	wm.enemy_container = container
	assert_true(container.is_in_group(BulletPool.CONTAINER_GROUP), "WaveManager.enemy_container joins the group")
	var fighter := FIGHTER.instantiate()
	container.add_child(fighter)
	var pools := _pools_of(fighter)
	assert_gt(pools.size(), 0, "the fighter owns at least one pool")
	for pool in pools:
		assert_eq(pool.resolved_container(), fighter.get_parent(), "today's container: the ship's parent")
		assert_eq(pool.resolved_container(), container)


func test_the_enemy_container_set_before_the_wave_manager_is_in_the_tree_still_joins() -> void:
	var container := Node2D.new()
	add_child_autofree(container)
	var wm := WaveManager.new()
	wm.enemy_container = container
	assert_true(container.is_in_group(BulletPool.CONTAINER_GROUP))
	wm.free()


func test_the_hubs_enemy_container_is_authored_in_the_group_and_a_hub_enemy_resolves_it() -> void:
	var state := (load(HUB_SCENE) as PackedScene).get_state()
	var found := false
	for i in state.get_node_count():
		if str(state.get_node_path(i)) == "EnemyContainer" or state.get_node_name(i) == &"EnemyContainer":
			found = true
			assert_true(BulletPool.CONTAINER_GROUP in state.get_node_groups(i), "sector_hub.tscn's EnemyContainer is in %s" % BulletPool.CONTAINER_GROUP)
	assert_true(found, "the hub has an EnemyContainer")
	var hub := Node2D.new()
	add_child_autofree(hub)
	var container := Node2D.new()
	container.add_to_group(BulletPool.CONTAINER_GROUP)
	hub.add_child(container)
	var fighter := FIGHTER.instantiate()
	container.add_child(fighter)
	for pool in _pools_of(fighter):
		assert_eq(pool.resolved_container(), container)


func test_a_fortress_style_escort_resolves_its_boss_escorts_node() -> void:
	var level := Node2D.new()
	level.add_to_group(BulletPool.CONTAINER_GROUP)
	add_child_autofree(level)
	var boss := Node2D.new()
	boss.name = "Boss"
	level.add_child(boss)
	var escorts := EscortContainer.ensure(boss)
	assert_true(escorts.is_in_group(BulletPool.CONTAINER_GROUP), "ensure() puts the escort container in the group")
	assert_eq(escorts.get_parent(), level)
	var escort := FIGHTER.instantiate()
	escorts.add_child(escort)
	var pools := _pools_of(escort)
	assert_gt(pools.size(), 0)
	for pool in pools:
		assert_eq(pool.resolved_container(), escorts, "nearest ancestor wins: the boss's escort node, not the level container")


func test_a_carrier_hangar_orphan_resolves_the_container_it_shares_with_the_carrier() -> void:
	var container := Node2D.new()
	container.add_to_group(BulletPool.CONTAINER_GROUP)
	add_child_autofree(container)
	var carrier := Node2D.new()
	container.add_child(carrier)
	var orphan := FIGHTER.instantiate()
	container.add_child(orphan)
	for pool in _pools_of(orphan):
		assert_eq(pool.resolved_container(), orphan.get_parent())
		assert_eq(pool.resolved_container(), container, "an orphan is a sibling of its launcher, in the enemy container")


func test_a_dreadnought_bay_escort_resolves_the_escort_container() -> void:
	var h = HARNESS.assault()
	add_child_autofree(h.root)
	h.player.global_position = Vector2(640.0, 560.0)
	var d: Dreadnought = FIXTURE.spawn(h, {"quiet": false, "props": {
		"escort_cap_open_space": 6, "escort_cap_assault": 4, "max_concurrent_attacks": 0, "critical_max_concurrent_attacks": 0, "ram_first_delay": 1e6}})
	FIXTURE.hand_tick(d, 1.0 / 60.0)
	FIXTURE.kill_part(d, &"torpedo_tube")
	var waited := 0.0
	while d.reinforcements().live_count() == 0 and waited < 3.0:
		d.reinforcements().tick(1.0 / 60.0, true)
		waited += 1.0 / 60.0
	var escorts := d.reinforcements().escorts()
	assert_gt(escorts.size(), 0, "precondition: the bay launched")
	var box := EscortContainer.of(d)
	assert_true(box.is_in_group(BulletPool.CONTAINER_GROUP))
	var checked := 0
	for escort in escorts:
		for pool in _pools_of(escort):
			checked += 1
			assert_eq(pool.resolved_container(), escort.get_parent(), "today's container")
			assert_eq(pool.resolved_container(), box)
	assert_gt(checked, 0, "at least one escort pool was checked")
	d.queue_free()


# ── A boss's death still frees its escorts' rounds ──────────────────────────────────────────────

func test_a_bosss_death_still_frees_its_escorts_in_flight_rounds() -> void:
	var level := Node2D.new()
	level.add_to_group(BulletPool.CONTAINER_GROUP)
	add_child_autofree(level)
	var boss := Node2D.new()
	level.add_child(boss)
	var escorts := EscortContainer.ensure(boss)
	var pool := _ship_with_pool(escorts)
	var round: Node = pool.acquire(Vector2.ZERO)
	assert_eq(round.get_parent(), escorts, "the round flies in the escort node")
	level.remove_child(boss)
	boss.free()
	await wait_frames(2)
	assert_false(is_instance_valid(round), "the round went with the escort container")
	assert_false(is_instance_valid(escorts) and escorts.is_inside_tree(), "and so did the container")
