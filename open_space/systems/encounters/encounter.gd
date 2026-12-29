## One live encounter: its members, their tethers, and the group rules that make them act as a unit
## (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.7). Membership is a **registry**, never a parent node: every ship lives
## flat in `EnemyContainer` (a `BulletPool` finds its container by its export, then by group `projectile_container`, and only then as the pool's grandparent).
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
	AnchorIdle.Lifecycle.SEARCHING, AnchorIdle.Lifecycle.REENGAGE, AnchorIdle.Lifecycle.REGROUPING,
]
const _CALM_LIFECYCLES := [AnchorIdle.Lifecycle.IDLE, AnchorIdle.Lifecycle.RETURNING, AnchorIdle.Lifecycle.SEARCHING]
const _TRIGGER_FROM := [
	AnchorIdle.Lifecycle.IDLE, AnchorIdle.Lifecycle.RETURNING, AnchorIdle.Lifecycle.SEARCHING, AnchorIdle.Lifecycle.LEASHED,
]
const _TRIGGER_TO := [AnchorIdle.Lifecycle.NOTICING, AnchorIdle.Lifecycle.REENGAGE]
## `last_lifecycle` of a member whose `AnchorIdle` is not built yet: never a trigger, never calm.
const _UNKNOWN := -1

## PLAYER_BOOSTING starts above this multiple of the player's cruise speed and ends after `BOOST_END_HOLD` seconds below cruise.
const BOOST_START_FACTOR := 1.15
const BOOST_END_HOLD := 0.5
## ALLY_DAMAGED: a leading post, then at most one trailing post per member per window (seconds).
const DAMAGE_COALESCE := 0.5
## FORMATION_BROKEN once killed combat members reach this fraction of the combat members added with `adopted = false`.
const BREAK_LOSS_FRACTION := 0.5
## How long the survivors pull together on the centroid when the formation breaks (`AnchorIdle.regroup()`).
const REGROUP_SECONDS := 2.5
const _WINDOW_EPSILON := 1e-6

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
## Sensor state (Phase 14 t3): seconds the player has been below cruise while `comms.player_boosting`; combat members added and killed.
var _boost_below: float = 0.0
var _combat_added: int = 0
## Phase 14 t10: the one reinforcement this encounter may summon. `reinforce_retry` counts down the refusal retry, `broken_at` is `age` at the break.
var reinforced: bool = false
var reinforce_retry: float = 0.0
var broken_at: float = 0.0
var _combat_killed: int = 0
## The signal target of the channel sensors (a member's `Health.amount_changed` and `died`). A separate object on purpose: the Phase 13
## rows count the connections whose target is the encounter itself as its damage wiring, which these are not.
var _tap: _CommsTap = null


## Forwards a member's signals to the encounter's sensors without a strong reference back (no cycle).
class _CommsTap extends RefCounted:
	var _enc: WeakRef

	func _init(enc: Encounter) -> void:
		_enc = weakref(enc)

	func on_health(current_health: int, id: int) -> void:
		var enc := _enc.get_ref() as Encounter
		if enc != null:
			enc._on_member_comms_health(current_health, id)

	func on_died(id: int) -> void:
		var enc := _enc.get_ref() as Encounter
		if enc != null:
			enc._on_member_died(id)


## [param difficulty] (`EnemyDifficulty.Level`) is the director's at creation: it sets the channel's two values and is never read again.
func _init(def: EncounterDefinition, p_anchor: Vector2, origin: Vector2 = Vector2.ZERO,
		difficulty: int = EnemyDifficulty.Level.NORMAL) -> void:
	definition = def
	anchor = p_anchor
	comms = SquadComms.new()
	if difficulty != EnemyDifficulty.Level.NORMAL:
		comms.react_cooldown = EnemyDifficulty.COMMS[&"react_cooldown"][difficulty]
		comms.claim_slots = EnemyDifficulty.COMMS[&"claim_slots"][difficulty]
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
			"last_lifecycle": _UNKNOWN, "comms_health": 0, "post_at": -INF, "post_frac": 1.0, "pending": false,
			"kind": null, "combat": false, "dead": false}
	_members[id] = rec
	_order.append(id)
	if node.get(&"counts_toward_wave_clear") == true:
		_had_combat = true
		if not adopted:
			rec.combat = true
			_combat_added += 1
	if tether != null and (tether.leash_radius > 0.0 or tether.search_seconds > 0.0):
		var health := _health_of(node)
		if health != null:
			rec.wired = true
			rec.last_health = health.current_health
			health.amount_changed.connect(_on_member_health.bind(id))
	if comms != null:
		if _tap == null:
			_tap = _CommsTap.new(self)
		var comms_health := _health_of(node)
		if comms_health != null:
			rec.comms_health = comms_health.current_health
			comms_health.amount_changed.connect(_tap.on_health.bind(id))
		if node.has_signal(&"died"):
			node.connect(&"died", _tap.on_died.bind(id))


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


func tick(delta: float, player: TargetInfo, player_cruise: float = SquadComms.DEFAULT_CRUISE) -> void:
	if player != null and player.has_target:
		_player_seen = true
		_player_pos = player.position
	var live := live_members()
	_tick_unit_leash(live)
	_tick_unit_reengage(live)
	_tick_status(live)
	if comms != null:
		_tick_comms_sensors(delta, live, player, player_cruise)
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


## The squad channel's encounter-side sensors (Phase 14 t3, plan §2.3); runs before `comms.flush()`, only with a channel.
func _tick_comms_sensors(delta: float, live: Array[Node2D], player: TargetInfo, player_cruise: float) -> void:
	_tick_boost(delta, player, player_cruise)
	var support := false
	for m: Node2D in live:
		var rec: Dictionary = _members[m.get_instance_id()]
		if bool(rec.dead):
			continue
		if bool(rec.pending):
			_tick_pending_damage(m, rec)
		if not support and _kind_of(m, rec) in SquadComms.LINCHPIN_KINDS:
			support = true
	comms.support_alive = support


## PLAYER_BOOSTING: the start edge above `BOOST_START_FACTOR` x cruise while `engaged()` (one post; nothing further until an end),
## the end after `BOOST_END_HOLD` seconds below cruise (state only, no message). Velocity-based: no player-ship change.
func _tick_boost(delta: float, player: TargetInfo, player_cruise: float) -> void:
	if player == null or not player.has_target:
		return
	var speed := player.velocity.length()
	if comms.player_boosting:
		if speed < player_cruise:
			_boost_below += delta
			if _boost_below >= BOOST_END_HOLD - _WINDOW_EPSILON:
				comms.player_boosting = false
				comms.boost_ended_at = comms.time
				_boost_below = 0.0
		else:
			_boost_below = 0.0
	elif speed > player_cruise * BOOST_START_FACTOR and engaged():
		var dir := player.velocity / speed
		comms.player_boosting = true
		comms.boost_direction = dir
		comms.boost_started_at = comms.time
		_boost_below = 0.0
		comms.post(SquadComms.Type.PLAYER_BOOSTING, null, &"", player.position, dir, speed)


## A pending member whose window has closed posts its current fraction when that is still below its last post.
func _tick_pending_damage(m: Node2D, rec: Dictionary) -> void:
	if comms.time - float(rec.post_at) < DAMAGE_COALESCE - _WINDOW_EPSILON:
		return
	rec.pending = false
	var frac := _fraction_of(m)
	if frac >= 0.0 and frac < float(rec.post_frac):
		_post_damaged(m, rec, frac)


func _post_damaged(m: Node2D, rec: Dictionary, frac: float) -> void:
	comms.post(SquadComms.Type.ALLY_DAMAGED, m, _kind_of(m, rec), m.global_position, Vector2.ZERO, frac)
	rec.post_at = comms.time
	rec.post_frac = frac


## ALLY_DAMAGED: a decrease with no post in the last `DAMAGE_COALESCE` seconds posts at once; one inside the window only marks the
## member pending (`_tick_pending_damage()` posts the latest value when the window closes). A repair back to the last post cancels it.
func _on_member_comms_health(current_health: int, id: int) -> void:
	if comms == null or not _members.has(id):
		return
	var rec: Dictionary = _members[id]
	var before: int = rec.comms_health
	rec.comms_health = current_health
	var node: Node2D = rec.node
	if bool(rec.dead) or not is_instance_valid(node):
		return
	if current_health >= before:
		if bool(rec.pending) and _fraction_of(node) >= float(rec.post_frac):
			rec.pending = false
		return
	if current_health <= 0:
		return  # the kill is ALLY_DESTROYED's
	if comms.time - float(rec.post_at) >= DAMAGE_COALESCE - _WINDOW_EPSILON:
		_post_damaged(node, rec, _fraction_of(node))
		rec.pending = false
	else:
		rec.pending = true


## ALLY_DESTROYED from the member's own `died` (a cleanup free or any free without `died` posts nothing); FORMATION_BROKEN once.
func _on_member_died(id: int) -> void:
	if comms == null or not _members.has(id):
		return
	var rec: Dictionary = _members[id]
	if bool(rec.dead):
		return
	rec.dead = true
	var node: Node2D = rec.node
	if not is_instance_valid(node):
		return
	var kind := _kind_of(node, rec)
	comms.post(SquadComms.Type.ALLY_DESTROYED, node, kind, node.global_position)
	if bool(rec.combat):
		_combat_killed += 1
	if comms.formation_broken:
		return
	if kind in SquadComms.LINCHPIN_KINDS \
			or (_combat_added > 0 and float(_combat_killed) >= BREAK_LOSS_FRACTION * _combat_added - 1e-9):
		_break_formation(id)


## Sets the state and posts FORMATION_BROKEN at the centroid of the live combat members (the dying one excluded).
func _break_formation(dying_id: int) -> void:
	var sum := Vector2.ZERO
	var n := 0
	for id: int in _order:
		if id == dying_id or not _members.has(id):
			continue
		var rec: Dictionary = _members[id]
		var node: Variant = rec.node
		if bool(rec.dead) or not is_instance_valid(node) or (node as Node).is_queued_for_deletion() \
				or (node as Node).get(&"counts_toward_wave_clear") != true:
			continue
		sum += (node as Node2D).global_position
		n += 1
	var at: Vector2 = sum / float(n) if n > 0 else (_members[dying_id].node as Node2D).global_position
	comms.formation_broken = true
	broken_at = age
	comms.post(SquadComms.Type.FORMATION_BROKEN, null, &"", at)
	_regroup_survivors(dying_id, at)


## The collapse (Phase 14 t7, plan §2.7): every live member with a leash pulls together on [param at] for `REGROUP_SECONDS`. A bespoke
## member (an all-default tether: no leash) is never ordered; `AnchorIdle.regroup()` itself ignores a calm, searching or leashed one.
func _regroup_survivors(dying_id: int, at: Vector2) -> void:
	for id: int in _order:
		if id == dying_id or not _members.has(id):
			continue
		var rec: Dictionary = _members[id]
		var node: Variant = rec.node
		if bool(rec.dead) or not is_instance_valid(node) or (node as Node).is_queued_for_deletion() or not _has_leash(node as Node2D):
			continue
		var idle := _idle_of(node as Node)
		if idle != null:
			idle.regroup(at, REGROUP_SECONDS)


## The member's `comms_kind()`, resolved from its `Brain` child on first use (&"" while it has none).
func _kind_of(node: Node, rec: Dictionary) -> StringName:
	if rec.kind == null:
		var brain := node.get_node_or_null("Brain") as EnemyBrain
		if brain == null:
			return &""
		rec.kind = brain.comms_kind()
	return rec.kind


## Current / max health of [param node]; -1 when it has no `Health`.
static func _fraction_of(node: Node) -> float:
	var h := _health_of(node)
	if h == null or h.max_health <= 0:
		return -1.0
	return float(h.current_health) / float(h.max_health)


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
