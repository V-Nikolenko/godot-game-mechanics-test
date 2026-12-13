## One live encounter: its members, their tethers, and the group rules that make them act as a unit
## (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.7). Membership is a **registry**, never a parent node: every ship lives
## flat in `EnemyContainer` (a `BulletPool` resolves its container as the ship's grandparent).
##
## `tick()` runs after the members' own ticks (the director is the hub's last child, and hand-ticked rows tick members first):
## (1) **unit leash**, edge-triggered: on the tick a member *enters* LEASHED, every other member with a leash is ordered home
## once; while any member is LEASHED, members with a leash are held home (`AnchorIdle.hold_home`) so the group notices
## together; (2) **unit re-engage**: a member that went from calm / LEASHED to NOTICING / REENGAGE pulls every other calm member
## in; (3) status. A member with an all-default tether (a bespoke scene) is never ordered, held or damage-wired.
##
## Single writer: this never writes `velocity` / `rotation` and never moves a ship; it only calls `AnchorIdle` methods and
## writes `hold_home`.
class_name Encounter
extends RefCounted

## Append-only.
enum Status { ACTIVE, CLEARED, CLEANED, ENDED }

## The spawn term of `leash_for_placement()`: the farthest non-bespoke spawn point + this.
const LEASH_SPAWN_MARGIN := 800.0
## The fight term: anchor -> player at spawn + the members' largest `lose_radius` + this (a track-grace overshoot).
const LEASH_FIGHT_MARGIN := 300.0
const DYNAMIC_LEASH_MAX := 4500.0
## A member with no `AnchorIdle` counts as engaged while this near the player last seen by `tick()`.
const ENGAGED_NO_IDLE_RANGE := 1500.0

const _ENGAGED_LIFECYCLES := [
	AnchorIdle.Lifecycle.NOTICING, AnchorIdle.Lifecycle.VISIBLE, AnchorIdle.Lifecycle.FAR,
	AnchorIdle.Lifecycle.SEARCHING, AnchorIdle.Lifecycle.REENGAGE,
]
const _CALM_LIFECYCLES := [AnchorIdle.Lifecycle.IDLE, AnchorIdle.Lifecycle.RETURNING, AnchorIdle.Lifecycle.SEARCHING]
const _TRIGGER_FROM := [
	AnchorIdle.Lifecycle.IDLE, AnchorIdle.Lifecycle.RETURNING, AnchorIdle.Lifecycle.SEARCHING, AnchorIdle.Lifecycle.LEASHED,
]
const _TRIGGER_TO := [AnchorIdle.Lifecycle.NOTICING, AnchorIdle.Lifecycle.REENGAGE]
## `last_lifecycle` of a member whose `AnchorIdle` is not built yet: never a trigger, never calm.
const _UNKNOWN := -1

var definition: EncounterDefinition
var anchor: Vector2
var status: int = Status.ACTIVE
## Set once before any member is added (AMBIENT: the definition's; DYNAMIC / EVENT: `leash_for_placement()`).
var leash_radius: float = 0.0
## The largest `EncounterCatalog.reach_of()` over the definition's scenes (cleanup dwell and respawn, never the leash).
var reach: float = 0.0
## The director's origin: the centre of every member's no-search disc (`EncounterCatalog.tether_for()`).
var no_search_center: Vector2 = Vector2.ZERO

## instance id -> {node, tether, adopted, wired, last_health, last_lifecycle}
var _members: Dictionary = {}
## Instance ids in join order.
var _order: Array[int] = []
## Instance ids LEASHED at the end of the previous tick (the unit leash's edge).
var _leashed_last: Dictionary = {}
var _had_combat: bool = false
## Seconds the cleanup dwell has run (`tick_dwell()`), and seconds this encounter has been CLEARED (the ambient respawn clock).
var dwell: float = 0.0
var cleared_seconds: float = 0.0
## Seconds this encounter has been ticked (an EVENT's `event_life`).
var age: float = 0.0
var _player_seen: bool = false
var _player_pos: Vector2 = Vector2.ZERO
## The squad channel its members share (`EnemyBrain.comms`); null when the director's test-only `comms_enabled` is false.
var comms: SquadComms = null


func _init(def: EncounterDefinition, p_anchor: Vector2, origin: Vector2 = Vector2.ZERO) -> void:
	definition = def
	anchor = p_anchor
	comms = SquadComms.new()
	no_search_center = origin
	if def != null:
		leash_radius = def.leash_radius
		reach = def.reach()


## The instance leash of a DYNAMIC / EVENT encounter: min(max(definition leash, farthest non-bespoke spawn point + 800,
## anchor -> player + largest `lose_radius` + 300), 4500). [param def_leash] unchanged when it is 0 or there are no points.
static func leash_for_placement(def_leash: float, p_anchor: Vector2, points: Array[Vector2], player_pos: Vector2,
		max_lose: float) -> float:
	if def_leash <= 0.0 or points.is_empty():
		return def_leash
	var farthest := 0.0
	for p: Vector2 in points:
		farthest = maxf(farthest, p_anchor.distance_to(p))
	var spawn_term := farthest + LEASH_SPAWN_MARGIN
	var fight_term := p_anchor.distance_to(player_pos) + max_lose + LEASH_FIGHT_MARGIN
	return minf(maxf(def_leash, maxf(spawn_term, fight_term)), DYNAMIC_LEASH_MAX)


## Registers [param node] with its tether (already handed to its brain). Wires its `Health` for the group's damage
## re-engage only when the tether has a leash or a search, so a bespoke member is never wired.
func add_member(node: Node2D, tether: EncounterTether, adopted: bool = false) -> void:
	if node == null or _members.has(node.get_instance_id()):
		return
	var id := node.get_instance_id()
	var rec := {"node": node, "tether": tether, "adopted": adopted, "wired": false, "last_health": 0,
			"last_lifecycle": _UNKNOWN}
	_members[id] = rec
	_order.append(id)
	if node.get(&"counts_toward_wave_clear") == true:
		_had_combat = true
	if tether != null and (tether.leash_radius > 0.0 or tether.search_seconds > 0.0):
		var health := _health_of(node)
		if health != null:
			rec.wired = true
			rec.last_health = health.current_health
			health.amount_changed.connect(_on_member_health.bind(id))


func has_member(node: Node) -> bool:
	return node != null and is_instance_valid(node) and _members.has(node.get_instance_id())


func tether_of(node: Node) -> EncounterTether:
	if not has_member(node):
		return null
	return _members[node.get_instance_id()].tether


func is_adopted(node: Node) -> bool:
	return has_member(node) and bool(_members[node.get_instance_id()].adopted)


## Every member still alive (freed and queued-for-deletion ones are pruned), in join order.
func live_members() -> Array[Node2D]:
	var out: Array[Node2D] = []
	var keep: Array[int] = []
	for id: int in _order:
		var node: Variant = _members[id].node
		if is_instance_valid(node) and not (node as Node).is_queued_for_deletion():
			out.append(node)
			keep.append(id)
		else:
			_members.erase(id)
			_leashed_last.erase(id)
	_order = keep
	return out


## Live members whose `counts_toward_wave_clear` is true.
func combat_alive() -> int:
	var n := 0
	for m: Node2D in live_members():
		if m.get(&"counts_toward_wave_clear") == true:
			n += 1
	return n


## Any live member noticing, fighting or searching; a member with no `AnchorIdle` counts while within
## `ENGAGED_NO_IDLE_RANGE` of the player last seen by `tick()` (never before the first tick).
func engaged() -> bool:
	# An EVENT (the Salvage Drone) is a reward, never a fight: it is never engaged.
	if definition != null and definition.kind == EncounterDefinition.Kind.EVENT:
		return false
	for m: Node2D in live_members():
		var idle := _idle_of(m)
		if idle != null:
			if idle.lifecycle() in _ENGAGED_LIFECYCLES:
				return true
		elif _player_seen and m.global_position.distance_to(_player_pos) <= ENGAGED_NO_IDLE_RANGE:
			return true
	return false


## The sum of the live members' `config.threat_cost`.
func threat() -> int:
	var total := 0
	for m: Node2D in live_members():
		var cfg: Variant = m.get(&"config")
		if cfg is ShipConfig:
			total += (cfg as ShipConfig).threat_cost
	return total


func tick(delta: float, player: TargetInfo) -> void:
	if player != null and player.has_target:
		_player_seen = true
		_player_pos = player.position
	var live := live_members()
	_tick_unit_leash(live)
	_tick_unit_reengage(live)
	_tick_status(live)
	age += delta
	if status == Status.CLEARED:
		cleared_seconds += delta
	# Last: a message any member posted this tick is readable from the next one.
	if comms != null:
		comms.flush(delta)


## The dynamic cleanup dwell (§2.12): runs while the player is farther than `reach + view_floor` from the anchor, the encounter is not
## `engaged()` and every live member is at least `view_floor` from the player; anything else (or no player) resets it to 0. Returns
## true on the tick it reaches [param cleanup_seconds]. Call it after `tick()`, which records the player.
func tick_dwell(delta: float, player: TargetInfo, view_floor: float, cleanup_seconds: float) -> bool:
	if status != Status.ACTIVE or player == null or not player.has_target \
			or player.position.distance_to(anchor) <= reach + view_floor or engaged():
		dwell = 0.0
		return false
	for m: Node2D in live_members():
		if m.global_position.distance_to(player.position) < view_floor:
			dwell = 0.0
			return false
	dwell += delta
	return dwell >= cleanup_seconds


## `queue_free()` every live member (adopted ones too). Persistent mines, wrecks and rounds in flight are left alone.
func cleanup() -> void:
	for m: Node2D in live_members():
		m.queue_free()
	if comms != null:
		comms.clear()
	status = Status.CLEANED


func _tick_unit_leash(live: Array[Node2D]) -> void:
	var entered: Array[Node2D] = []
	for m: Node2D in live:
		var idle := _idle_of(m)
		if idle != null and idle.is_leashed() and not _leashed_last.has(m.get_instance_id()):
			entered.append(m)
	for e: Node2D in entered:
		for m: Node2D in live:
			if m == e or not _has_leash(m):
				continue
			var idle := _idle_of(m)
			if idle != null:
				idle.order_return()
	var now: Dictionary = {}
	for m: Node2D in live:
		var idle := _idle_of(m)
		if idle != null and idle.is_leashed():
			now[m.get_instance_id()] = true
	var any_leashed := not now.is_empty()
	for m: Node2D in live:
		if not _has_leash(m):
			continue
		var idle := _idle_of(m)
		if idle != null:
			idle.hold_home = any_leashed
	_leashed_last = now


func _tick_unit_reengage(live: Array[Node2D]) -> void:
	var triggers: Dictionary = {}
	for m: Node2D in live:
		var idle := _idle_of(m)
		if idle == null:
			continue
		var before: int = _members[m.get_instance_id()].last_lifecycle
		if before in _TRIGGER_FROM and idle.lifecycle() in _TRIGGER_TO:
			triggers[m.get_instance_id()] = true
	if not triggers.is_empty():
		for m: Node2D in live:
			if triggers.has(m.get_instance_id()) or EncounterCatalog.UNIT_NOTICE_EXEMPT_SCENES.has(m.scene_file_path):
				continue
			var idle := _idle_of(m)
			if idle != null and idle.lifecycle() in _CALM_LIFECYCLES:
				idle.force_notice()
	for m: Node2D in live:
		var idle := _idle_of(m)
		_members[m.get_instance_id()].last_lifecycle = idle.lifecycle() if idle != null else _UNKNOWN


func _tick_status(live: Array[Node2D]) -> void:
	if status != Status.ACTIVE:
		return
	if definition != null and definition.kind == EncounterDefinition.Kind.EVENT:
		if live.is_empty():
			status = Status.ENDED
		return
	if _had_combat and combat_alive() == 0:
		status = Status.CLEARED


## A `Health` decrease on one wired member re-engages the whole wired group, each at its own position (each only inside
## its own 0.75 x leash, `AnchorIdle.notify_damaged()`). The idle is resolved now: it is built lazily on the first tick
## and nulled by some bosses, so a null one is skipped.
func _on_member_health(current_health: int, id: int) -> void:
	if not _members.has(id):
		return
	var rec: Dictionary = _members[id]
	var before: int = rec.last_health
	rec.last_health = current_health
	if current_health >= before:
		return
	dwell = 0.0
	for m: Node2D in live_members():
		if not bool(_members[m.get_instance_id()].wired):
			continue
		var idle := _idle_of(m)
		if idle != null:
			idle.notify_damaged(m.global_position)


func _has_leash(m: Node2D) -> bool:
	var t: EncounterTether = _members[m.get_instance_id()].tether
	return t != null and t.leash_radius > 0.0


static func _health_of(node: Node) -> Health:
	var h: Variant = node.get(&"health")
	if h is Health:
		return h
	return node.get_node_or_null("Health") as Health


static func _idle_of(node: Node) -> AnchorIdle:
	var brain := node.get_node_or_null("Brain")
	if brain == null:
		return null
	var v: Variant = brain.get(&"anchor_idle")
	return v as AnchorIdle if v is AnchorIdle else null
