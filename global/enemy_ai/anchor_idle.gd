## Generic idle -> combat handover for a brain patrolling a fixed anchor
## (docs/plans/cmufs7ek60001nm2x6d0bt2et/3-plan.md §2.5). A brain owns one, feeds it `delta`,
## its own `global_position` and a `TargetInfo` every tick, and reads back which of IDLE /
## NOTICING / COMBAT / RETURNING it is in. It decides *when* only - the idle/return motion is the
## brain's own request (§2.7.3, §2.8.4), and AnchorIdle never touches velocity or rotation.
##
## Hysteresis is the point of having two radii: COMBAT only drops to RETURNING beyond
## `lose_radius`, so a target drifting back and forth across `perceive_radius` (while staying
## under `lose_radius`) never flips state. `perceive_radius >= lose_radius` would remove that
## margin entirely, so it is rejected at construction.
##
## **The encounter lifecycle is opt-in** (Phase 13 t2, docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.3). An
## `EncounterTether` applied through `apply_tether()` adds a track grace (FAR), a search at the last known
## position (SEARCHING), a re-engage notice (REENGAGE), a leash with an anti-flap return (LEASHED) and a regroup
## slot; `engage_inbound()` makes a freshly spawned member keep coming from beyond `lose_radius`. `update()` still
## returns the four-state `State` (SEARCHING and LEASHED report RETURNING, REENGAGE reports NOTICING), so no brain's
## phase enum changes; `lifecycle()` is the richer view. With no tether applied every extra field is at its "off"
## default and this runs exactly the four transitions above (the differential row of
## tests/unit/test_anchor_idle.gd).
class_name AnchorIdle
extends RefCounted

enum State { IDLE, NOTICING, COMBAT, RETURNING }
## Append-only. VISIBLE = COMBAT with the target inside `perceive_radius`; FAR = COMBAT with it beyond (the
## hysteresis band, or a track grace running); REENGAGE = NOTICING entered from SEARCHING or by damage; REGROUPING
## (Phase 14 t7) = pulling together on a point for a few seconds after the formation broke, reported as RETURNING by `update()`.
enum Lifecycle { IDLE, NOTICING, VISIBLE, FAR, SEARCHING, REENGAGE, RETURNING, LEASHED, REGROUPING }

## An inbound member (`engage_inbound()`) stops being inbound after this long even if the target never came.
const INBOUND_MAX_SECONDS := 20.0
## A `last_known` beyond this share of `leash_radius` is pulled onto that circle, so a search never walks to the leash.
const LAST_KNOWN_LEASH_FRACTION := 0.9
## `notify_damaged()` re-engages a returning member only inside this share of `leash_radius` from the anchor.
const DAMAGE_REENGAGE_LEASH_FRACTION := 0.75
## Regroup ring radius = min(SLOT_SPACING_MAX, SLOT_SPACING_HOME_FRACTION x home_radius): every slot lies inside `home_radius`.
const SLOT_SPACING_MAX := 90.0
const SLOT_SPACING_HOME_FRACTION := 0.6

var anchor: Vector2
var perceive_radius: float
var lose_radius: float
var notice_time: float
## RETURNING reaches IDLE once within this distance of `anchor` - the drone's idle orbit ring, not
## the anchor point itself (Swarm ~170, Razor ~200; see plan §2.5, §2.7.3, §2.8.4 and plan-review
## N16). A brain that idles tighter or looser than the default should pass its own ring radius.
var home_radius: float
## An external reason to keep fighting (e.g. a squad mate still engaged). While true, COMBAT
## never drops to RETURNING regardless of distance. Clearing it re-checks on the next update().
## (The leash overrides it: a member beyond `leash_radius` is LEASHED whatever this says.)
var hold_combat: bool = false

# ── Opt-in lifecycle fields (copied from an EncounterTether by apply_tether(); the defaults are "off") ──

## Actor -> `anchor` distance beyond which the member is LEASHED. 0 = no leash.
var leash_radius: float = 0.0
## Seconds COMBAT keeps pursuing after the target passes `lose_radius`. 0 = none.
var track_grace: float = 0.0
## Seconds spent at `last_known` before going home. 0 = no search.
var search_seconds: float = 0.0
## `notice_time` multiplier for a NOTICING entered from SEARCHING or by damage.
var reengage_notice_factor: float = 1.0
## This member's regroup slot (`Steering.ring_slot`) and the ring radius it lies on.
var slot_index: int = 0
var slot_count: int = 1
var slot_spacing: float = 0.0
## A disc in which the member never tracks or searches.
var no_search_center: Vector2 = Vector2.ZERO
var no_search_radius: float = 0.0
## Written only by `Encounter` (the unit leash), never by a brain. While true IDLE ignores `perceive_radius` and
## `force_notice()`, so a member that is home early waits for its leashed mates instead of cycling IDLE -> NOTICING
## -> LEASHED -> IDLE every few ticks. `notify_damaged()` and `order_return()` already do nothing in IDLE.
var hold_home: bool = false
## Where the target was on the tick COMBAT gave up; the point a SEARCHING member heads for.
var last_known: Vector2 = Vector2.ZERO
## Where a REGROUPING member heads (`regroup()`); written only by `regroup()`.
var regroup_point: Vector2 = Vector2.ZERO

var _state := State.IDLE
var _notice_elapsed: float = 0.0
var _reengage: bool = false
var _searching: bool = false
var _leashed: bool = false
var _regrouping: bool = false
var _regroup_left: float = 0.0
var _inbound: bool = false
var _inbound_elapsed: float = 0.0
var _far_elapsed: float = 0.0
var _search_elapsed: float = 0.0
var _target_near: bool = false


func _init(p_anchor: Vector2, p_perceive_radius: float, p_lose_radius: float, p_notice_time: float, p_home_radius: float = 8.0) -> void:
	anchor = p_anchor
	perceive_radius = p_perceive_radius
	notice_time = p_notice_time
	home_radius = p_home_radius
	slot_spacing = minf(SLOT_SPACING_MAX, SLOT_SPACING_HOME_FRACTION * p_home_radius)
	if p_perceive_radius >= p_lose_radius:
		push_error("AnchorIdle: perceive_radius (%s) must be < lose_radius (%s); clamping" % [p_perceive_radius, p_lose_radius])
		lose_radius = p_perceive_radius * 1.25
	else:
		lose_radius = p_lose_radius


## Copies the tether's numbers. Called once, by `EnemyBrain.new_anchor_idle()`; the tether is never read again.
## Starting inbound (`EncounterTether.engage_on_spawn`) is a separate call, `engage_inbound()`.
func apply_tether(t: EncounterTether) -> void:
	leash_radius = t.leash_radius
	track_grace = t.track_grace
	search_seconds = t.search_seconds
	reengage_notice_factor = t.reengage_notice_factor
	slot_index = t.slot_index
	slot_count = t.slot_count
	slot_spacing = minf(SLOT_SPACING_MAX, SLOT_SPACING_HOME_FRACTION * home_radius)
	no_search_center = t.no_search_center
	no_search_radius = t.no_search_radius


## IDLE or RETURNING -> NOTICING immediately (a squad mate saw the target). No-op from NOTICING
## or COMBAT, from LEASHED (the way home is not interrupted) and from IDLE while `hold_home`. From SEARCHING it
## enters REENGAGE (a shortened notice), so an engaging squad mate pulls a searching member back in.
func force_notice() -> void:
	if _leashed or _regrouping:
		return
	if _state == State.IDLE:
		if not hold_home:
			_enter_noticing(false)
	elif _state == State.RETURNING:
		_enter_noticing(_searching)


## Any state -> COMBAT: an adopted child that starts engaged (a launched drone, a boss escort).
func force_combat() -> void:
	_state = State.COMBAT
	_notice_elapsed = 0.0
	_clear_side_states()


## IDLE -> NOTICING, inbound: a member spawned beyond `lose_radius` and told to come keeps COMBAT (it does not drop
## on `lose_radius`) until the target first comes within it, or `INBOUND_MAX_SECONDS` pass. The leash still applies.
## No-op from any other state.
func engage_inbound() -> void:
	if _state != State.IDLE:
		return
	_inbound = true
	_inbound_elapsed = 0.0
	_enter_noticing(false)


## The encounter's unit leash: any state except IDLE -> LEASHED. No-op without a leash. `Encounter` calls it only on
## the tick another member *enters* LEASHED (never every tick), so a member that `notify_damaged()` re-engaged stays
## engaged until it crosses the leash again.
func order_return() -> void:
	if leash_radius <= 0.0 or _state == State.IDLE or _leashed:
		return
	_enter_leashed()


## The member (or a mate) was hit. From SEARCHING, RETURNING or LEASHED -> REENGAGE, but only with no leash or with
## the actor inside `DAMAGE_REENGAGE_LEASH_FRACTION` of it: a member being driven home from the edge is not pulled
## back out. Ignored in every other state. Called only by `Encounter`, never by a brain.
func notify_damaged(actor_pos: Vector2) -> void:
	if _state != State.RETURNING or _regrouping:
		return
	if leash_radius > 0.0:
		var limit := DAMAGE_REENGAGE_LEASH_FRACTION * leash_radius
		if actor_pos.distance_squared_to(anchor) > limit * limit:
			return
	_enter_noticing(true)


## NOTICING / VISIBLE / FAR / REENGAGE -> REGROUPING for [param seconds] (Phase 14 t7, plan §2.7): the member pulls together on
## [param point], deaf to `perceive_radius` and to `force_notice()` / `notify_damaged()`, and ends by its own clock into REENGAGE.
## No-op from IDLE, RETURNING, SEARCHING and LEASHED (a member already calm or going home is not pulled back in). The leash applies.
## Called only by `Encounter`, never by a brain.
func regroup(point: Vector2, seconds: float) -> void:
	if _regrouping:
		return
	match lifecycle():
		Lifecycle.NOTICING, Lifecycle.VISIBLE, Lifecycle.FAR, Lifecycle.REENGAGE:
			_state = State.RETURNING
			_regrouping = true
			_regroup_left = seconds
			regroup_point = point
			_reengage = false
			_inbound = false


func is_regrouping() -> bool:
	return _regrouping


func is_searching() -> bool:
	return _searching


func is_leashed() -> bool:
	return _leashed


## The richer view of where the member is (see `Lifecycle`); `update()`'s `State` is unchanged.
func lifecycle() -> int:
	if _leashed:
		return Lifecycle.LEASHED
	if _regrouping:
		return Lifecycle.REGROUPING
	if _searching:
		return Lifecycle.SEARCHING
	match _state:
		State.NOTICING:
			return Lifecycle.REENGAGE if _reengage else Lifecycle.NOTICING
		State.COMBAT:
			return Lifecycle.VISIBLE if _target_near else Lifecycle.FAR
		State.RETURNING:
			return Lifecycle.RETURNING
	return Lifecycle.IDLE


## Where a returning member should head: `last_known` while SEARCHING, else its slot on the regroup ring round the
## anchor (the anchor itself with `slot_count` 1, so with no tether it is `anchor`).
func return_point() -> Vector2:
	if _searching:
		return last_known
	return anchor + Steering.ring_slot(slot_index, slot_count, slot_spacing)


## Advances the state by one tick and returns the resulting State (as int - see
## SquadController.claim_side for why this boundary uses int rather than the enum type).
func update(delta: float, actor_pos: Vector2, target: TargetInfo) -> int:
	if _inbound:
		_inbound_elapsed += delta
		if _inbound_elapsed >= INBOUND_MAX_SECONDS or _within(actor_pos, target, lose_radius):
			_inbound = false
	if _leashed:
		# Ends only at home, never on re-entering the leash circle: the anti-flap rule.
		if actor_pos.distance_squared_to(anchor) <= home_radius * home_radius:
			_leashed = false
			_state = State.IDLE
		return _state
	if leash_radius > 0.0 and (_state == State.NOTICING or _state == State.COMBAT or _searching or _regrouping):
		if actor_pos.distance_squared_to(anchor) > leash_radius * leash_radius:
			_enter_leashed()
			return _state
	match _state:
		State.IDLE:
			if not hold_home and _within(actor_pos, target, perceive_radius):
				_enter_noticing(false)
		State.NOTICING:
			_notice_elapsed += delta
			if _notice_elapsed >= (notice_time * reengage_notice_factor if _reengage else notice_time):
				_state = State.COMBAT
				_far_elapsed = 0.0
				_reengage = false
		State.COMBAT:
			_tick_combat(delta, actor_pos, target)
		State.RETURNING:
			if _regrouping:
				_regroup_left -= delta
				if _regroup_left <= 1e-6:
					_regrouping = false
					_enter_noticing(true)
			elif _searching:
				_tick_searching(delta, actor_pos, target)
			elif _within(actor_pos, target, perceive_radius):
				_enter_noticing(false)
			elif actor_pos.distance_squared_to(anchor) <= home_radius * home_radius:
				_state = State.IDLE
	_target_near = _within(actor_pos, target, perceive_radius)
	return _state


func _tick_combat(delta: float, actor_pos: Vector2, target: TargetInfo) -> void:
	if hold_combat or _inbound or _within(actor_pos, target, lose_radius):
		_far_elapsed = 0.0  # re-entering lose_radius cancels a grace that was running
		return
	# The target is beyond lose_radius, or gone. A vanished target leaves nothing to pursue or search for.
	var trackable := target.has_target and not _in_no_search_disc(target.position)
	if trackable and track_grace > 0.0:
		_far_elapsed += delta
		if _far_elapsed < track_grace:
			return
	_far_elapsed = 0.0
	if trackable and search_seconds > 0.0:
		last_known = target.position
		if leash_radius > 0.0:
			last_known = anchor + (last_known - anchor).limit_length(LAST_KNOWN_LEASH_FRACTION * leash_radius)
		_searching = true
		_search_elapsed = 0.0
	_state = State.RETURNING


func _tick_searching(delta: float, actor_pos: Vector2, target: TargetInfo) -> void:
	if _within(actor_pos, target, perceive_radius):
		_enter_noticing(true)
		return
	_search_elapsed += delta  # counted from entry, arrival or not
	if _search_elapsed >= search_seconds:
		_searching = false  # the state stays RETURNING: an ordinary return to the slot


func _enter_noticing(reengage: bool) -> void:
	_state = State.NOTICING
	_notice_elapsed = 0.0
	_reengage = reengage
	_searching = false
	_leashed = false
	_regrouping = false


func _enter_leashed() -> void:
	_state = State.RETURNING
	_leashed = true
	_searching = false
	_regrouping = false
	_reengage = false
	_inbound = false


func _clear_side_states() -> void:
	_far_elapsed = 0.0
	_reengage = false
	_searching = false
	_leashed = false
	_regrouping = false


func _in_no_search_disc(pos: Vector2) -> bool:
	return no_search_radius > 0.0 and pos.distance_squared_to(no_search_center) <= no_search_radius * no_search_radius


func _within(actor_pos: Vector2, target: TargetInfo, radius: float) -> bool:
	return target.has_target and actor_pos.distance_squared_to(target.position) <= radius * radius
