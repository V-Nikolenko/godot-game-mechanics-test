## TurretGroup - a coordinator for turrets placed together with overlapping fire (docs/plans/cmug23ona0015m52w4t1m73bc/3-plan.md §2.10.1;
## task plan docs/plans/cmvqw0vnl0183qs2xbphzonu7/3-plan.md; Phase 8 t9). Behaviour: `STRUCTURE.md` beside this file.
##
## **A coordinator, not a parent.** A preset scene authors `TurretGroupSlot` children; `spawn_members()` (deferred from `_ready()`, because a wave may
## spawn the group inside a physics flush) instantiates each slot's member, hands it this group (`set_turret_group`, the slot's `variant` /
## `rest_bearing_deg`) **before** `add_child`, adds it to this group's own parent (the enemy container) and announces it with
## `EventBus.enemy_spawned_orphan`. Members are therefore ordinary enemies: their pools' container is the container, `ScoreTracker` scores them, they
## are in group `enemies` and in every roster gate. They also join `owner_group`, which every beam and ring of the group exempts.
## The group itself is never in `enemies` and never scored (no `died` signal; `counts_toward_wave_clear` and `counts_as_escape` false). It frees
## itself the frame its last member leaves. It does not drift; its members do.
##
## **World-anchored x (Assault).** A wave spawns at a camera-relative point. With `world_anchored_x` (the default) and an Assault arena, `_ready()`
## first removes the camera's horizontal pan from x (the view's centre minus the pinned corridor centre, read through `EnemyWorld`), so a spawn at
## design x lands at world `640 + 2·x` whatever the player did - the rule level 1's `LaserRay` columns follow. y stays camera-relative. A member that
## has `world_anchored_x` (a nested group, a laser fence) is spawned with it off: a slot position is already a world position.
##
## **Power (R8.12).** A member answering `provides_power() == true` (a `PowerSource`) is registered with `add_power_provider()`; any node with
## `provides_power()` and a `died` signal can be. The group is powered while any provider lives, or always if it never had
## one. On the last provider's `died` - in that same call, before its `queue_free()` - every live member gets `set_powered(false)` and
## `power_changed(false)` fires once. It never reverses in this phase (a later provider is ignored). A provider that leaves without dying (drifted
## out of Assault) is only forgotten; it does not darken the group.
##
## **Jammer link (Phase 20 t2; docs/plans/cmug352ue00egm52wcypbbwit/3-plan.md §2.2).** A tower answering `provides_jammer_link()` (a
## `JammingStructure`) is linked with `link_jammer()`: a slot member as it spawns, a tower beside the group through `jammer_path`. While a
## linked tower is lit (`is_link_lit()`) every member with `set_cooldown_factor()` gets the smallest lit `link_cooldown_factor` (two never
## multiply); 1.0 with none, or once the group is dark. Killing a linked tower stuns every member that `answers_emp()`, towers excepted,
## for its `link_shock_seconds` (`apply_emp()`); a tower that leaves without dying (drifted out of Assault) is only forgotten.
##
## **Stagger.** `request_telegraph(member)` (every member turret's mount `telegraph_gate`) grants at most one TELEGRAPH start per `stagger_seconds`
## on the group's own clock, advanced by `tick(delta)` from `_physics_process` (the group is its members' earlier sibling, so it ticks first). A
## refused mount asks again next tick.
##
## **Coverage (R8.11).** `coverage_holes()` lists the points of `coverage_points()` (every 10 degrees at `coverage_radius`, local to the origin) that
## fewer than `coverage_min` mounts reach (`TurretMountScenes.reach_of`). Computed from the slots alone, so it works on an off-tree preset.
class_name TurretGroup
extends Node2D

signal power_changed(powered: bool)
signal member_left(member: Node)
## The linked bonus went on or off (a lit linked jammer appeared, or the last one went dark).
signal jammer_link_changed(active: bool)

## Spacing of the coverage points, degrees.
const COVERAGE_STEP_DEG := 10
## The smallest `link_cooldown_factor` any difficulty gives: a member that may be linked sizes its pools for it.
const LINK_POOL_FACTOR := 0.65

## Every point at this distance from the origin must be reached by at least `coverage_min` mounts, px.
@export var coverage_radius: float = 180.0
@export var coverage_min: int = 2
## At most one member TELEGRAPH start per this many seconds across the group.
@export var stagger_seconds: float = 0.3
## Assault: remove the camera's horizontal pan from x in `_ready()` (see the class doc).
@export var world_anchored_x: bool = true
## A jamming tower placed beside the group (not a slot), linked as the group spawns. A path that finds nothing warns.
@export var jammer_path: NodePath
## The group's seed (Phase 15 t5, epic plan §2.6): a `WaveManager` stamps it on a wave spawn; `spawn_members()` forwards
## `WaveManager.member_seed(rng_seed, slot index)` to each member before its `add_child()`, so its brain and mounts draw the
## same numbers on every run. 0 (Open Space, the hub, a hand-placed group) writes no member seed: today's behaviour.
@export var rng_seed: int = 0

## The mission's difficulty (Phase 16 t10a): a `WaveManager` stamps it on a wave spawn; `spawn_members()` forwards it to each
## member before its `add_child()`. -1 = write nothing: each member reads the game's difficulty.
var difficulty_override: int = -1

## Read by `ScoreTracker` for a wave spawn: the group is never in a wave tally and never an escape.
var counts_toward_wave_clear: bool = false
var counts_as_escape: bool = false
var score_value: int = 0
## The set every member joins; the group's beams and rings exempt it.
var owner_group: StringName = &""

var _members: Array[Node2D] = []
var _providers: Array[Node] = []
var _powered: bool = true
var _spawned: bool = false
var _clock: float = 0.0
var _last_grant: float = -INF
var _jammers: Array[Node] = []
var _link_factor: float = 1.0
var _link_active: bool = false
## Whether a slot's scene is a jammer: -1 not looked yet, else 0 / 1.
var _slot_jammer: int = -1


func _init() -> void:
	owner_group = StringName("turret_group_%d" % get_instance_id())


func _ready() -> void:
	var tree := get_tree()
	if world_anchored_x and EnemyWorld.has_view_rect(tree) and EnemyWorld.has_projectile_world_rect(tree):
		global_position.x -= EnemyWorld.view_rect(tree).get_center().x - EnemyWorld.projectile_world_rect(tree).get_center().x
	spawn_members.call_deferred()


func _physics_process(delta: float) -> void:
	tick(delta)


## Advances the stagger clock and the jammer link (hand-tickable).
func tick(delta: float) -> void:
	_clock += delta
	_refresh_link()


## Spawns every slot's member as a sibling (see the class doc). Idempotent; a no-op outside the tree. The deferred call from `_ready()` is the
## production path; a hand-ticked test calls it directly.
func spawn_members() -> void:
	if _spawned or not is_inside_tree() or is_queued_for_deletion():
		return
	var parent := get_parent()
	if parent == null:
		return
	_spawned = true
	if not jammer_path.is_empty():
		var tower := get_node_or_null(jammer_path)
		if tower == null:
			push_warning("TurretGroup %s: jammer_path %s finds nothing; no link" % [name, jammer_path])
		else:
			link_jammer(tower)
	var slot_index := -1
	for child in get_children():
		var slot := child as TurretGroupSlot
		if slot == null or slot.member_scene == null:
			continue
		slot_index += 1
		var member := slot.member_scene.instantiate() as Node2D
		if member == null:
			push_warning("TurretGroup: slot %s's scene has no Node2D root; skipped" % slot.name)
			continue
		var at := slot.global_position
		member.position = (parent as Node2D).to_local(at) if parent is Node2D else at
		if slot.variant >= 0 and "variant" in member:
			member.set("variant", slot.variant)
		if not is_nan(slot.rest_bearing_deg) and "rest_bearing_override" in member:
			member.set("rest_bearing_override", slot.rest_bearing_deg)
		if "world_anchored_x" in member:
			member.set("world_anchored_x", false)
		if member.has_method("set_turret_group"):
			member.call("set_turret_group", self)
		if difficulty_override >= 0 and "difficulty_override" in member:
			member.set("difficulty_override", difficulty_override)
		if rng_seed != 0:
			WaveManager.stamp_seed(member, WaveManager.member_seed(rng_seed, slot_index))
		parent.add_child(member)
		_members.append(member)
		member.tree_exiting.connect(_on_member_exiting.bind(member), CONNECT_ONE_SHOT)
		if member.has_method("provides_power") and member.call("provides_power"):
			add_power_provider(member)
		if member.has_method("provides_jammer_link") and member.call("provides_jammer_link"):
			link_jammer(member)
		EventBus.enemy_spawned_orphan.emit(member)
	if _members.is_empty():
		queue_free()
		return
	_refresh_link(true)


## The live members (spawned, not freed, not queued for deletion), in slot order.
func members() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for member in _members:
		if is_instance_valid(member) and not member.is_queued_for_deletion():
			out.append(member)
	return out


func is_powered() -> bool:
	return _powered


## Registers a power provider: any node with `provides_power()` and a `died` signal. Ignored once the group is dark (no re-power in this phase).
func add_power_provider(node: Node) -> void:
	if node == null or not _powered or _providers.has(node) or not node.has_signal("died"):
		return
	_providers.append(node)
	node.connect("died", _on_provider_died.bind(node), CONNECT_ONE_SHOT)
	node.tree_exiting.connect(_forget_provider.bind(node), CONNECT_ONE_SHOT)


## Links a jamming tower (see the class doc). Ignored for null, a node that is no jammer, one already linked, or a dark group. The tower
## joins `owner_group`, so the group's beams and rings spare it. The bonus reaches the members on the next `tick()`.
func link_jammer(node: Node) -> void:
	if node == null or not _powered or _jammers.has(node) or node.is_queued_for_deletion() or not node.has_method("provides_jammer_link"):
		return
	_jammers.append(node)
	node.call("set_turret_group", self)
	node.connect("died", _on_jammer_died.bind(node), CONNECT_ONE_SHOT)
	node.tree_exiting.connect(_forget_jammer.bind(node), CONNECT_ONE_SHOT)


## A linked tower still stands (lit or not).
func is_jammer_linked() -> bool:
	return not _jammers.is_empty()


## Whether a member may get the bonus: `jammer_path` is set, a tower is linked, or a slot's scene is a jammer. Answers before the first
## member's `add_child()`, which is when pools are sized.
func expects_jammer_link() -> bool:
	if not jammer_path.is_empty() or not _jammers.is_empty():
		return true
	if _slot_jammer < 0:
		_slot_jammer = 0
		for child in get_children():
			var slot := child as TurretGroupSlot
			if slot != null and slot.member_scene != null and _is_jammer_scene(slot.member_scene):
				_slot_jammer = 1
				break
	return _slot_jammer == 1


## The stagger gate (a member mount's `telegraph_gate`): true at most once per `stagger_seconds` across the group.
func request_telegraph(_member: Node) -> bool:
	if _clock - _last_grant + TurretMount.CLOCK_EPS < stagger_seconds:
		return false
	_last_grant = _clock
	return true


## The structures' answer to the player's mining beam: a group is never a wall.
func is_laser_blocking() -> bool:
	return false


## The coverage rule's points: every `COVERAGE_STEP_DEG` degrees at `coverage_radius`, local to the group origin.
func coverage_points() -> PackedVector2Array:
	var out := PackedVector2Array()
	for deg in range(0, 360, COVERAGE_STEP_DEG):
		out.append(Vector2.from_angle(deg_to_rad(deg)) * coverage_radius)
	return out


## One `{position, reach}` per turret mount the slots would spawn (local to the group origin), read from the member scenes off-tree.
func mount_reaches() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for child in get_children():
		var slot := child as TurretGroupSlot
		if slot == null or slot.member_scene == null:
			continue
		var probe := slot.member_scene.instantiate()
		var mount_slots := probe.get_node_or_null("MountSlots") as Node2D
		if mount_slots != null:
			var index := -1
			for marker in mount_slots.get_children():
				var mount_slot := marker as TurretMountSlot
				if mount_slot == null:
					continue
				index += 1
				var v: int = slot.variant if index == 0 and slot.variant >= 0 else int(mount_slot.variant)
				out.append({
					"position": slot.position + mount_slots.position + mount_slot.position,
					"reach": TurretMountScenes.reach_of(v),
				})
		probe.free()
	return out


## The coverage points that fewer than `coverage_min` mounts reach. Empty = the preset meets the rule.
func coverage_holes() -> PackedVector2Array:
	var reaches := mount_reaches()
	var holes := PackedVector2Array()
	for point in coverage_points():
		var covering := 0
		for r: Dictionary in reaches:
			if float(r["reach"]) >= (r["position"] as Vector2).distance_to(point):
				covering += 1
		if covering < coverage_min:
			holes.append(point)
	return holes


func _on_member_exiting(member: Node2D) -> void:
	_members.erase(member)
	member_left.emit(member)
	if _spawned and _members.is_empty() and is_inside_tree() and not is_queued_for_deletion():
		queue_free()


func _on_provider_died(node: Node) -> void:
	_forget_provider(node)
	if _powered and _providers.is_empty():
		_go_dark()


func _forget_provider(node: Node) -> void:
	_providers.erase(node)


func _go_dark() -> void:
	_powered = false
	for member in members():
		if member.has_method("set_powered"):
			member.call("set_powered", false)
	_refresh_link()
	power_changed.emit(false)


## Writes the active factor to the members when it changes (or on [param force], for members just spawned).
func _refresh_link(force: bool = false) -> void:
	var factor := 1.0
	var lit := false
	if _powered:
		for jammer in _jammers:
			if is_instance_valid(jammer) and jammer.call("is_link_lit"):
				lit = true
				factor = minf(factor, (jammer.get("config") as JammingStructureConfig).link_cooldown_factor)
	if force or factor != _link_factor:
		_link_factor = factor
		for member in members():
			if member.has_method("set_cooldown_factor"):
				member.call("set_cooldown_factor", factor)
	if lit != _link_active:
		_link_active = lit
		jammer_link_changed.emit(lit)


## The shock, then the tower is forgotten. `members()` still holds a dying slot tower here, and a tower `answers_emp()` too.
func _on_jammer_died(node: Node) -> void:
	if _powered:
		var seconds: float = (node.get("config") as JammingStructureConfig).link_shock_seconds
		for member in members():
			if not member.has_method("provides_jammer_link") and member.has_method("answers_emp") and member.call("answers_emp"):
				member.call("apply_emp", seconds, self)
	_forget_jammer(node)


func _forget_jammer(node: Node) -> void:
	if not _jammers.has(node):
		return
	_jammers.erase(node)
	_refresh_link()


## Read from the scene's stored state, never by instancing it: does its root script declare `provides_jammer_link()`?
static func _is_jammer_scene(scene: PackedScene) -> bool:
	var state := scene.get_state()
	for i in state.get_node_property_count(0):
		if state.get_node_property_name(0, i) == &"script":
			var script := state.get_node_property_value(0, i) as Script
			return script != null and script.get_script_method_list().any(
					func(method: Dictionary) -> bool: return method["name"] == "provides_jammer_link")
	var base := state.get_node_instance(0)  # an inherited scene keeps the script in its base
	return base != null and _is_jammer_scene(base)
