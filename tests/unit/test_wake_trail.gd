## INTENT tests for `WakeTrail` (`global/boss/wake_trail.gd`): the exhaust trail of the capital ships, extracted from the Dreadnought's brain in Phase 18 t9
## (docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.9, rows §4.7).
##
## A bare rig: a tree host, a hazard container and two exhaust markers moved by hand. The spacing is 16 px and every move a whole number of quarter steps, so a
## puff falls exactly on its boundary. Puffs attach deferred (`spawn_into`), so a row awaits one frame before it counts the container's children. What the
## Dreadnought does with the trail is `tests/integration/test_dreadnought_wake.gd`'s.
extends GutTest

const SPACING := 16.0
const MAX_LIVE := 40
const OWNER := &"wake_trail_owner"
const PORT := &"port"
const STARBOARD := &"starboard"

var _host: Node2D
var _container: Node2D
## id -> the marker the trail reads, or absent once that engine is a wreck.
var _engines: Dictionary = {}


func before_each() -> void:
	_host = Node2D.new()
	add_child_autofree(_host)
	_container = null
	_engines = {}
	for id in [PORT, STARBOARD]:
		var marker := Node2D.new()
		marker.position = Vector2(-100.0 if id == PORT else 100.0, 0.0)
		_host.add_child(marker)
		_engines[id] = marker


func _add_container() -> void:
	_container = Node2D.new()
	_container.add_to_group(Hazards.CONTAINER_GROUP)
	add_child_autofree(_container)


func _point(id: StringName) -> Node2D:
	return _engines.get(id) as Node2D


func _trail(max_live: int = MAX_LIVE, ids: Array = [PORT, STARBOARD]) -> WakeTrail:
	var points := {}
	for id in ids:
		points[id] = _point.bind(id)
	return WakeTrail.new(_host, points, SPACING, max_live, OWNER)


## [param ticks] ticks, every live engine moving [param px] down before each.
func _drive(trail: WakeTrail, ticks: int, px: float) -> void:
	for i in ticks:
		for marker: Node2D in _engines.values():
			marker.position.y += px
		trail.tick()


## The puffs in the container, as positions, in the order they were laid.
func _puffs() -> Array[EngineWake]:
	var out: Array[EngineWake] = []
	for child in _container.get_children():
		var w := child as EngineWake
		if w != null and not w.is_queued_for_deletion():
			out.append(w)
	return out


func _positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for w in _puffs():
		out.append(w.global_position)
	return out


func test_one_puff_per_spacing_each_point_has_travelled() -> void:
	_add_container()
	var trail := _trail()
	trail.tick()
	_drive(trail, 3, 4.0)
	await get_tree().process_frame
	assert_eq(_puffs().size(), 0, "12 px travelled: short of the spacing")
	_drive(trail, 1, 4.0)
	await get_tree().process_frame
	assert_eq(_positions(), [Vector2(-100.0, 16.0), Vector2(100.0, 16.0)] as Array[Vector2], "exactly one each, where the point is")
	_drive(trail, 8, 4.0)
	await get_tree().process_frame
	assert_eq(_puffs().size(), 6, "48 px: three each")
	assert_eq(trail.spawned(), 6)
	assert_eq(trail.skipped(), 0)
	assert_eq(trail.live(), 6)


func test_the_first_tick_only_takes_the_position() -> void:
	_add_container()
	var trail := _trail()
	trail.tick()
	await get_tree().process_frame
	assert_eq(trail.spawned(), 0, "nothing was travelled before the first tick")


func test_a_long_step_lays_every_slot_and_carries_the_rest() -> void:
	_add_container()
	var trail := _trail(MAX_LIVE, [PORT])
	trail.tick()
	_drive(trail, 1, 40.0)
	assert_eq(trail.spawned(), 2, "40 px is two slots")
	_drive(trail, 1, 8.0)
	assert_eq(trail.spawned(), 3, "the 8 px left over count toward the next")


func test_a_dead_point_lays_nothing_and_is_forgotten() -> void:
	_add_container()
	var trail := _trail()
	trail.tick()
	_drive(trail, 3, 4.0)
	var port: Node2D = _engines[PORT]
	_engines.erase(PORT)
	_drive(trail, 4, 4.0)
	await get_tree().process_frame
	assert_eq(_positions(), [Vector2(100.0, 16.0)] as Array[Vector2], "only the live engine laid")
	# Back, far away: the 12 px it had travelled and the jump are both gone.
	port.position.y = 1000.0
	_engines[PORT] = port
	trail.tick()
	assert_eq(trail.spawned(), 1, "no puff for the jump")
	port.position.y += 12.0
	trail.tick()
	assert_eq(trail.spawned(), 1, "and no leftover distance")


func test_the_live_cap_skips_and_counts_until_a_puff_frees() -> void:
	_add_container()
	var trail := _trail(3, [PORT])
	trail.tick()
	_drive(trail, 5, SPACING)
	assert_eq(trail.spawned(), 3, "a puff waiting for its deferred attach counts")
	assert_eq(trail.skipped(), 2)
	await get_tree().process_frame
	assert_eq(_puffs().size(), 3)
	_puffs()[0].queue_free()
	assert_eq(trail.live(), 2, "a puff queued for deletion no longer counts")
	_drive(trail, 1, SPACING)
	assert_eq(trail.spawned(), 4)
	assert_eq(trail.skipped(), 2)


func test_reset_starts_a_fresh_spacing() -> void:
	_add_container()
	var trail := _trail(MAX_LIVE, [PORT])
	trail.tick()
	_drive(trail, 3, 4.0)
	trail.reset()
	(_engines[PORT] as Node2D).position.y = 500.0
	trail.tick()
	_drive(trail, 3, 4.0)
	assert_eq(trail.spawned(), 0, "neither the 12 px before nor the jump counts")
	_drive(trail, 1, 4.0)
	assert_eq(trail.spawned(), 1)


func test_no_container_means_the_slot_is_skipped_and_counted() -> void:
	var trail := _trail()
	trail.tick()
	_drive(trail, 4, 4.0)
	assert_eq(trail.spawned(), 0)
	assert_eq(trail.skipped(), 2)
	assert_eq(trail.live(), 0)


func test_a_puff_takes_the_owner_group_and_the_factors() -> void:
	_add_container()
	var trail := _trail(MAX_LIVE, [PORT])
	trail.tick()
	_drive(trail, 1, SPACING)
	trail.set_factors(1.5, 2.0)
	_drive(trail, 1, SPACING)
	await get_tree().process_frame
	var puffs := _puffs()
	assert_eq(puffs.size(), 2)
	assert_eq(puffs[0].damage_exempt_group, OWNER)
	assert_eq(puffs[0].hazard_info().exempt_group, OWNER)
	assert_almost_eq(puffs[1].radius, puffs[0].radius * 1.5, 0.001, "radius")
	assert_almost_eq(puffs[1].damage_radius, puffs[0].damage_radius * 1.5, 0.001, "damage radius")
	assert_almost_eq(puffs[1].duration, puffs[0].duration * 2.0, 0.001, "life")
