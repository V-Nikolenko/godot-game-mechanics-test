## EscortContainer — where a boss's reinforcements live (IDEAS §10; Phase 11 §2.2, docs/plans/cmug256so0031m52wbxomst72/3-plan.md; built in t2).
## A static helper, never instanced.
##
## A boss's escorts are never added straight to the enemy container: they go into ONE `Node2D` sibling of the boss named `<boss name>Escorts`
## (group `&"boss_escorts"`, meta `boss` = the boss), created lazily at the first launch. So `LevelDirector._wait_enemies_cleared()`, which
## counts the enemy container's children, waits on the boss, its bullets and this one container, and the container goes with the boss: it is
## freed on the boss's `tree_exiting` (and the boss's own `_finish_death()` frees it explicitly). Escort pools resolve their container as
## the nearest ancestor in `BulletPool.CONTAINER_GROUP` (this node; Phase 15 t24), so escort bullets and explosion particles live and die here too.
##
## `linger(host, seconds)` (Phase 18 t1) is the opt-in exception for a boss that frees itself on the tick it dies: the container then outlives it by
## that long, so the escorts' explosions are still seen.
##
## Tests: tests/integration/test_boss_reinforcements.gd.
class_name EscortContainer
extends RefCounted

const GROUP := &"boss_escorts"
const BOSS_META := &"boss"
## The `Timer` child `linger()` adds.
const LINGER_NODE := ^"Linger"


## The escort container of [param host], created on first use as a sibling of the host (null when the host has no parent).
static func ensure(host: Node2D) -> Node2D:
	var existing := of(host)
	if existing != null:
		return existing
	if host == null or not is_instance_valid(host):
		return null
	var parent := host.get_parent()
	if parent == null:
		return null
	var container := Node2D.new()
	container.name = "%sEscorts" % host.name
	container.add_to_group(GROUP)
	container.add_to_group(BulletPool.CONTAINER_GROUP)
	container.set_meta(BOSS_META, host)
	parent.add_child(container)
	host.tree_exiting.connect(container.queue_free, CONNECT_ONE_SHOT)
	return container


## The escort container of [param host], or null when it has none (yet).
static func of(host: Node) -> Node2D:
	if host == null or not is_instance_valid(host):
		return null
	var parent := host.get_parent()
	if parent == null:
		return null
	for child in parent.get_children():
		if child is Node2D and child.is_in_group(GROUP) and not child.is_queued_for_deletion() \
				and child.get_meta(BOSS_META, null) == host:
			return child as Node2D
	return null


## Keeps the container of [param host] for [param seconds] after the host leaves the tree, instead of freeing it at that moment. Call it before the
## host goes (after `BossReinforcements.scuttle_all()`: whatever is still alive in the container goes on living for that long). A host with no container,
## or `seconds` <= 0: nothing changes. A second call only changes the time. The clock is a `Timer` node on the physics tick, because no
## owner is left to tick anything.
static func linger(host: Node, seconds: float) -> void:
	var container := of(host)
	if container == null or seconds <= 0.0:
		return
	var timer := container.get_node_or_null(LINGER_NODE) as Timer
	if timer == null:
		timer = Timer.new()
		timer.name = "Linger"
		timer.one_shot = true
		timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
		container.add_child(timer)
		timer.timeout.connect(container.queue_free)
		if host.tree_exiting.is_connected(container.queue_free):
			host.tree_exiting.disconnect(container.queue_free)
		host.tree_exiting.connect(_start_linger.bind(container, timer), CONNECT_ONE_SHOT)
	timer.wait_time = seconds


## The host is gone: the time runs. A container already outside the tree is going with the whole level, so it is freed at once, as without `linger()`.
## Untyped: a container somebody freed before the host arrives here as a freed object.
static func _start_linger(container: Variant, timer: Variant) -> void:
	if not is_instance_valid(container) or not is_instance_valid(timer):
		return
	if timer.is_inside_tree():
		timer.start()
	else:
		container.queue_free()
