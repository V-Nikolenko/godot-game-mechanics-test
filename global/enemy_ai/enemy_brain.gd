## The decision half of an AI-driven enemy (docs/plans/cmufklb100001p92xs1ey2fb1/3-plan.md §2.3).
##
## A brain is a child `Node` of the enemy. It *decides*; its sibling `EnemyMover` *moves*. The owner
## (`BaseEnemy._physics_process`) calls `tick(delta)` once per physics frame and then
## `mover.step(delta)`, so a brain's requests are applied in the same frame they are made.
##
## Rules every concrete brain follows:
## - **Clock:** accumulate `delta` in `tick()`. No `Timer` nodes — GUT's `simulate()` does not fire
##   them, and a brain must be steppable frame by frame in a test.
## - **Randomness:** draw only from `rng`. `rng_seed != 0` makes a run reproducible; 0 randomizes.
## - **Perception:** find and predict the player through `TargetInfo.player(tree)` only — never
##   `get_nodes_in_group("player")`.
## - **Movement:** request it from `mover` (`request_velocity`, the `Steering` wrappers, `boost`,
##   `face_toward`). A brain never writes `actor.velocity` / `actor.rotation` and never calls
##   `move_and_slide()` — `EnemyMover` is the single writer, gated by
##   `tests/integration/test_enemy_mover_single_writer.gd`.
## - **Fire:** through `attack` (an `AttackController` with `driven_by_brain = true` is ticked by
##   the brain via `attack.tick(delta)`; `fire_now()` for telegraphed shots).
## - **EMP:** `on_emp_started()` runs once per EMP window (`BaseEnemy.apply_emp`); `tick()` is skipped for the window.
## - **Suspension:** `on_suspended()` runs once when a rail (`EnemyPathMover`) takes the enemy
##   over via `BaseEnemy.suspend_ai()`; `tick()` is never called again after it.
##
## State vocabulary (IDEAS §4). These are *names*, not an enforced enum: each enemy keeps a 3-5
## state `enum` of its own (or `State` children, for a complex one) and maps onto these words in
## its comments, so designers can compare enemies in one language:
## - SPAWN — entering the fight (off-screen entry, launch from a carrier).
## - SEARCH — no target known; patrol / idle.
## - APPROACH — closing to engagement range.
## - POSITION — taking up an attack position (orbit, stand-off, flank).
## - ATTACK — committing: firing, dashing, ramming.
## - EVADE — dodging an immediate threat.
## - REPOSITION — breaking off to find a new position.
## - DISENGAGE — leaving the fight.
## - PANIC — low-health / leaderless behaviour.
## - DESTROYED — death sequence.
##
## A concrete brain that overrides `_ready()` must call `super._ready()`, which resolves `actor`,
## `mover` and `attack`.
class_name EnemyBrain
extends Node

## 0 = `rng.randomize()` in `_ready()`; any other value seeds `rng` with it, so the same seed gives
## the same decision sequence.
@export var rng_seed: int = 0

## The enemy body this brain drives: the parent, if it is a `CharacterBody2D`. Typed against the
## engine class, not `BaseEnemy`, so nothing in `global/` depends on an Assault class.
var actor: CharacterBody2D
## The first sibling that is an `EnemyMover`, or null.
var mover: EnemyMover
## The first sibling that is an `AttackController`, or null.
var attack: AttackController
var rng := RandomNumberGenerator.new()
## The encounter lifecycle numbers (Phase 13 t2, docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.3). Set by the
## encounter director before the first tick, never by a brain; null everywhere else (Assault, tests, scene-placed
## enemies), and then the brain is exactly what it was before encounters existed.
var tether: EncounterTether = null
## The encounter's message channel (Phase 14 t2, docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.2). Set by the encounter director
## before `add_child()` (and when it adopts a child), never by a brain; null everywhere else (Assault, tests, scene-placed
## enemies), and then every brain is exactly what it was before the channel existed. Setting it puts the read floor at the
## channel's `last_seq`: **a brain handed a channel reads no history** (a reinforcement never reacts to the message that summoned it).
var comms: SquadComms = null:
	set(value):
		comms = value
		_comms_floor = value.last_seq if value != null else 0
		_comms_read.clear()
		_react_at.clear()
## The highest `seq` already posted when `comms` was set.
var _comms_floor: int = 0
## message type -> the last `seq` this brain read.
var _comms_read: Dictionary = {}
## message type -> the channel time of this brain's last reaction to it.
var _react_at: Dictionary = {}


func _ready() -> void:
	if rng_seed != 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	var parent := get_parent()
	actor = parent as CharacterBody2D
	if parent == null:
		return
	for sibling in parent.get_children():
		if mover == null and sibling is EnemyMover:
			mover = sibling
		elif attack == null and sibling is AttackController:
			attack = sibling


## Every brain builds its `AnchorIdle` through this instead of `AnchorIdle.new(...)`: the same arguments, plus the
## `tether` (applied if there is one; inbound if `tether.engage_on_spawn`). It does nothing else, so with no tether the
## result is field-for-field the `AnchorIdle.new(...)` it replaces.
func new_anchor_idle(anchor: Vector2, perceive: float, lose: float, notice: float, home: float) -> AnchorIdle:
	var idle := AnchorIdle.new(anchor, perceive, lose, notice, home)
	if tether != null:
		idle.apply_tether(tether)
		if tether.engage_on_spawn:
			idle.engage_inbound()
	return idle


## The idle motion profile of a brain whose config says `idle_profile != RING` (Phase 14 t12, plan cmug256ua004pm52wdvir9jd0
## §2.12); null while it flies its own ring line. Built lazily by `tick_idle_profile()`; ticked only from a brain's `_tick_idle()`.
var idle_profile: IdleProfile = null


## The IDLE tick of a brain with a profile in its config: builds the profile on the first call (after every draw the brain
## makes at start, from its own `rng_seed`; the brain `rng` is never touched), ticks it and returns true. Returns false for
## `Kind.RING` (the caller flies its own `mover.orbit(...)` line, exactly as before) and with no `mover`. Never call it from
## NOTICING, COMBAT or RETURNING: the profile stops at NOTICING.
func tick_idle_profile(delta: float, kind: int, burst: int, anchor: Vector2, radius: float, idle_speed: float, cap_speed: float) -> bool:
	if kind == IdleProfile.Kind.RING or mover == null or actor == null:
		return false
	if idle_profile == null:
		idle_profile = IdleProfile.new(kind, anchor, radius, idle_speed, cap_speed, rng_seed, burst)
	idle_profile.tick(delta, mover, actor.global_position)
	return true


## The IDLE tick of a squad member (Fighter / Gatling pairs, Phase 14 t13 §2.12): the squad's LEAD, a member alone in its squad
## and a ship with no squad fly [param kind] (LOOP); every other member flies FORMATION on the LEAD, its slot its join order among the
## non-LEAD members. The profile is rebuilt (from `rng_seed`) only when the kind this ship needs changes (a new LEAD). Returns false
## for `Kind.RING` (the caller flies its own ring line).
func tick_idle_squad(delta: float, kind: int, squad: SquadController, anchor: Vector2, radius: float, idle_speed: float,
		cap_speed: float) -> bool:
	if kind == IdleProfile.Kind.RING or mover == null or actor == null:
		return false
	var lead: Node2D = null
	var slot := 0
	if squad != null and squad.member_count() > 1 and squad.role_of(actor) != SquadController.Role.LEAD:
		for m: Node2D in squad.members():
			if m == actor:
				continue
			if squad.role_of(m) == SquadController.Role.LEAD:
				lead = m
			elif squad.member_index(m) < squad.member_index(actor):
				slot += 1
	var want := kind if lead == null else IdleProfile.Kind.FORMATION
	if idle_profile == null or idle_profile.kind != want:
		idle_profile = IdleProfile.new(want, anchor, radius, idle_speed, cap_speed, rng_seed)
	if lead != null:
		idle_profile.host = lead
		idle_profile.slot_index = slot
	idle_profile.tick(delta, mover, actor.global_position)
	return true


## IDLE entry: the profile carries on from where the ship is. No-op without one.
func reset_idle_profile() -> void:
	if idle_profile != null:
		idle_profile.reset()


## Leaving IDLE (NOTICING, COMBAT, RETURNING...): a dock leg in flight ends at once and its claim on the host is released (§2.13).
## No-op without a profile.
func release_idle_dock() -> void:
	if idle_profile != null:
		idle_profile.release_dock()


## The node this brain idles round (Phase 14 t13, plan cmug256ua004pm52wdvir9jd0 §2.13): the carrier that launched it, set by
## `EncounterDirector._adopt()` when the launcher answers duck-typed `dock_point(member)`; null everywhere else (and then every brain
## is what it was). Read by the swarm, fighter and Gatling brains through `follow_idle_host()` and `tick_idle_escort()`.
var idle_host: Node2D = null:
	set(value):
		idle_host = value
		if value != null:
			has_idle_host = true
## True once an `idle_host` was set, and still true after it is gone. A Carrier's children go with it (Phase 18 t2), so no shipped ship outlives its host;
## a child that did would keep circling the host's last position.
var has_idle_host: bool = false


## The top of a hangar child's tick (swarm, fighter, Gatling): while `idle_host` lives, puts [param idle]'s anchor on it and returns
## its position (the caller writes its own `patrol_anchor` from it), so RETURNING goes to the carrier and IDLE circles it. With no
## host, or once it is gone, returns `Vector2.INF` and moves nothing: the child keeps the host's last position.
func follow_idle_host(idle: AnchorIdle) -> Vector2:
	if not has_idle_host or not is_instance_valid(idle_host) or idle_host.is_queued_for_deletion():
		return Vector2.INF
	var at := idle_host.global_position
	if idle != null:
		idle.anchor = at
	return at


## The IDLE tick of a hangar child (§2.13): ESCORT round `idle_host` at [param escort_radius] with dock legs, slot
## [param slot_index] of [param slot_count]; once the host is gone, the profile's ring round [param anchor] (the host's last
## position). Returns false for a brain that never had a host (the caller flies its own idle). Built on the first call from
## `rng_seed`, like `tick_idle_profile()`.
func tick_idle_escort(delta: float, anchor: Vector2, escort_radius: float, idle_speed: float, cap_speed: float,
		slot_index: int, slot_count: int) -> bool:
	if not has_idle_host or mover == null or actor == null:
		return false
	if idle_profile == null or idle_profile.kind != IdleProfile.Kind.ESCORT:
		idle_profile = IdleProfile.new(IdleProfile.Kind.ESCORT, anchor, escort_radius, idle_speed, cap_speed, rng_seed)
		idle_profile.escort_radius = escort_radius
		idle_profile.member = actor
	idle_profile.anchor = anchor
	idle_profile.host = idle_host if is_instance_valid(idle_host) else null
	idle_profile.slot_index = slot_index
	idle_profile.slot_count = slot_count
	idle_profile.tick(delta, mover, actor.global_position)
	return true


## The RETURNING request of a plain-shape brain (replaces `mover.arrive(patrol_anchor, speed)`): no idle helper or no
## tether -> `arrive(fallback)`, exactly as before; regrouping (Phase 14 t7: the encounter's formation broke) -> `regroup()` about
## `idle.regroup_point`; searching -> `arrive(idle.last_known)`; a regroup ring of more than one -> `regroup()` to this member's
## slot; else `arrive(idle.anchor)`.
func return_home(idle: AnchorIdle, fallback: Vector2, speed: float) -> void:
	if idle != null and idle.is_regrouping():
		mover.regroup(idle.regroup_point, idle.slot_index, idle.slot_count, idle.slot_spacing, speed)
	elif idle == null or tether == null:
		mover.arrive(fallback, speed)
	elif idle.is_searching():
		mover.arrive(idle.last_known, speed)
	elif idle.slot_count > 1:
		mover.regroup(idle.anchor, idle.slot_index, idle.slot_count, idle.slot_spacing, speed)
	else:
		mover.arrive(idle.anchor, speed)


## Virtual: what this brain tells the channel it is (`SquadComms.Message.kind`): `&"swarm"`, `&"sniper"`... Default `&""`.
func comms_kind() -> StringName:
	return &""


## Posts a fact to the encounter's channel (read by the others on the next tick); no-op without one. [param claims] 2 gives the
## message two claimable side slots.
func post(type: int, position: Vector2, direction: Vector2 = Vector2.ZERO, value: float = 0.0, claims: int = 0) -> void:
	if comms != null:
		comms.post(type, self, comms_kind(), position, direction, value, claims)


## The unread live messages of [param type] this brain did not send, oldest first; each is returned once. `[]` without a channel.
func inbox(type: int) -> Array:
	if comms == null:
		return []
	var out := comms.unread(type, get_instance_id(), maxi(int(_comms_read.get(type, 0)), _comms_floor))
	if not out.is_empty():
		_comms_read[type] = (out.back() as SquadComms.Message).seq
	return out


## True when this brain has not reacted to [param type] within the channel's `react_cooldown` (channel time).
func react_ready(type: int) -> bool:
	if comms == null:
		return false
	return comms.time - float(_react_at.get(type, -INF)) >= comms.react_cooldown - SquadComms.TTL_EPSILON


## Stamps a reaction to [param type] (starts the cooldown) and counts it on the channel.
func reacted(type: int) -> void:
	if comms == null:
		return
	_react_at[type] = comms.time
	comms.note_reaction(type, get_instance_id())


## Virtual: decide this physics frame. Called by the owner before `mover.step(delta)`.
func tick(_delta: float) -> void:
	pass


# ── The idle cost tier (Phase 14 t14, docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.14) ───────────────────────────────────

## A tiered member that is IDLE, not held home and far from the player thinks once in this many ticks; on the ticks between, the
## mover repeats its last request (`EnemyMover.repeat_last_request()`) and still steps.
const IDLE_THINK_TICKS := 6
## The fastest the player is assumed to close on a member, px/s: a tick is skipped only while the player would still be beyond the
## band had it closed at this speed ever since the last think.
const IDLE_CLOSING_SPEED := 1000.0
## The band = max(IDLE_BAND_PERCEIVE_FACTOR x the idle's `perceive_radius`, IDLE_BAND_MIN) px (1400 > the 1200 px view floor).
const IDLE_BAND_PERCEIVE_FACTOR := 1.5
const IDLE_BAND_MIN := 1400.0

## Test counters, kept by `idle_tier_skip()`, so only for a brain with a `tether` (the owner never asks a brain without one, which
## thinks every tick): brain ticks run and brain ticks skipped by the tier.
var thinks: int = 0
var skipped: int = 0
## The delta the owner passes to `tick()` on a think: the frame's own plus every one skipped since the last think. Written by
## `idle_tier_skip()` whenever it returns false.
var think_delta: float = 0.0
## True once the first tiered tick has told the mover to keep its last requests (`EnemyMover.keeps_last_request`).
var _tier_armed: bool = false
var _skip_run: int = 0
var _skipped_delta: float = 0.0
## The player distance measured at the last think of a calm IDLE tick; -1 = none, so the next tick thinks.
var _think_distance: float = -1.0


## Asked by `BaseEnemy._physics_process` before every `tick()` of a brain with a `tether` (the EMP and rail branches never reach it;
## a brain without one is ticked with `delta` and never asked). True = skip this think: the owner then calls
## `mover.repeat_last_request()` and `mover.step(delta)`, and the skipped `delta` is added to the next think's `think_delta`. It skips
## only when **all** hold: `tether.idle_tier`; the duck-typed `anchor_idle` is IDLE and not `hold_home`; the player distance measured at
## the last think, minus `IDLE_CLOSING_SPEED` x the seconds since, is beyond the band; and fewer than `IDLE_THINK_TICKS - 1` ticks in a
## row were skipped. With no tether or the tier off it never skips and `think_delta` is `delta` itself, so the brain runs exactly as
## before.
func idle_tier_skip(delta: float) -> bool:
	if tether == null or not tether.idle_tier:
		thinks += 1
		think_delta = delta
		return false
	if not _tier_armed:
		_tier_armed = true
		if mover != null:
			mover.keeps_last_request = true  # this tick always thinks (nothing measured yet), so its requests are kept for a skip
	if _idle_tier_may_skip(delta):
		skipped += 1
		_skip_run += 1
		_skipped_delta += delta
		return true
	thinks += 1
	think_delta = delta + _skipped_delta
	_skipped_delta = 0.0
	_skip_run = 0
	return false


## The tier's test for a tethered brain. A calm IDLE tick that thinks measures the player distance for the ticks after it; any
## other state forgets it, so the first calm tick after one always thinks.
func _idle_tier_may_skip(delta: float) -> bool:
	var idle := get(&"anchor_idle") as AnchorIdle
	if idle == null or actor == null or idle.hold_home or idle.lifecycle() != AnchorIdle.Lifecycle.IDLE:
		_think_distance = -1.0
		return false
	if _think_distance >= 0.0 and _skip_run < IDLE_THINK_TICKS - 1:
		var band := maxf(IDLE_BAND_PERCEIVE_FACTOR * idle.perceive_radius, IDLE_BAND_MIN)
		if _think_distance - IDLE_CLOSING_SPEED * (_skipped_delta + delta) > band:
			return true
	var p := TargetInfo.player_position(actor.get_tree())
	_think_distance = INF if p == Vector2.INF else actor.global_position.distance_to(p)
	return false


## Virtual: the enemy's AI was suspended (a rail took it over). Called once.
func on_suspended() -> void:
	pass


## Virtual: an EMP window started on this enemy (`BaseEnemy.apply_emp`, Phase 9 §2.6). Called once per start (never on a
## refresh), after `mover.halt()`; `tick()` is then not called until the window ends, and resumes from the state it was
## in. A brain that owns something time-critical a skipped tick would freeze (a lit beam, a shown launch telegraph) ends
## it here. Default: nothing.
func on_emp_started() -> void:
	pass


## Virtual: may an ally move this enemy right now (`BaseEnemy.accept_tow`)? Default true. A brain
## answers false in every committed or telegraphed phase: each promises the player that the warning
## they saw is the attack they get, and a tow would move the shot off the line it showed.
func accepts_tow() -> bool:
	return true


## True when the player exists and no line-of-sight blocker (an asteroid, a wreck) stands between this enemy's body
## and it (`TargetInfo.line_of_sight`, so a fighter body or a `DebrisFragment` never blocks). False with no player or
## outside the tree. Physics-step only, like `LineOfSight`: the brain tick is the physics step, so a brain may call it
## directly. Plan cmug23om70001m52wqfwclf3l §2.11.
func can_see_player() -> bool:
	if actor == null or not actor.is_inside_tree():
		return false
	var exclude: Array[RID] = [actor.get_rid()]
	return TargetInfo.player(actor.get_tree()).line_of_sight(actor.global_position, actor.get_world_2d().direct_space_state, exclude)
