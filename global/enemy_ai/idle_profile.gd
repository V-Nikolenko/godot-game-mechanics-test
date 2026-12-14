## Idle motion for an Open Space ship that is not yet in a fight: a lopsided patrol loop, a figure-eight, hop-and-hold
## perches, a formation slot behind a leader, or a circle round a host (with dock legs into a carrier's hangars). Pure
## motion through the `EnemyMover`'s request API (`seek`, `arrive`, `orbit`, `formation_slot`, `request_velocity`, and
## `face_toward` while docked or backing out); it writes no `velocity` or `rotation` and never calls `move_and_slide()`
## (`test_enemy_mover_single_writer.gd`).
##
## A brain whose config says `idle_profile != RING` builds one lazily on its first IDLE tick, calls `reset()` where it
## zeroes its IDLE clock and ticks it **only** from its `_tick_idle()` (docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md
## §2.11 / §2.12 / §2.13); leaving IDLE it calls `release_dock()`. `RING` is not a profile: the brain keeps its own
## `mover.orbit(...)` line.
##
## Rules it keeps:
## - Speeds are the family's own: `travel = idle_speed x radius` (px/s, what its ring flies today) and every request is
##   at most `cap_speed`, the speed the brain's ring line passes the mover.
## - Its own `RandomNumberGenerator`, seeded `seed ^ SEED_SALT` (0 = randomize): building or ticking one never moves a
##   brain's `rng`.
## - Curves are followed by a lookahead point (`LOOKAHEAD_RAD` ahead on the curve); the mover's acceleration smooths it.
## - Exactly one primary request per `tick()`.
class_name IdleProfile
extends RefCounted

## Append-only. RING is the brain's own ring line (no profile object).
enum Kind { RING, LOOP, FIGURE_EIGHT, BURSTS, FORMATION, ESCORT }

## Append-only.
enum Burst { PERCH, ENGINE_TEST }

const SEED_SALT := 0x1D1E

## How far ahead on the curve the followed point is, in curve-parameter radians.
const LOOKAHEAD_RAD := 0.35
## The request speed while following a curve or hopping, over the path speed.
const FOLLOW_FACTOR := 1.25
## A surge flies this much faster than the path speed (still capped).
const SURGE_FACTOR := 1.6
const SURGE_SECONDS := 0.4

const LOOP_ASPECT_MIN := 1.4
const LOOP_ASPECT_MAX := 2.0
const LOOP_CENTRE_FRACTION := 0.2
const LOOP_RATE_VARIATION := 0.25

## A hop turns the bearing by this much either way and lands this far out (fractions of the radius).
const HOP_TURN_MIN_DEG := 60.0
const HOP_TURN_MAX_DEG := 150.0
const PERCH_RADIUS_MIN := 0.6
const PERCH_RADIUS_MAX := 1.0
const ARRIVE_DISTANCE := 24.0
## A hop that has not landed after this many times its straight-line time (plus `HOP_SLACK`) gives up and holds.
const HOP_TIMEOUT_FACTOR := 2.0
const HOP_SLACK := 3.0
const SURGE_ARC_RAD := 0.5
const SURGE_RADIUS_FRACTION := 0.95

const PERCH_HOLD_MIN := 2.0
const PERCH_HOLD_MAX := 4.0
const ENGINE_HOLD_MIN := 0.4
const ENGINE_HOLD_MAX := 0.8

## FORMATION: the slot behind the leader, per rank (rank 1 = the first wingmen).
const FORMATION_BACK := 70.0
const FORMATION_SPACING := 90.0
const FORMATION_CATCH_UP := 1.4
## The slot frame turns toward the leader's heading at most this x `idle_speed` (rad/s).
const FORMATION_TURN_FACTOR := 2.0
## A host slower than this keeps the last heading it had.
const HEADING_MIN_SPEED := 20.0

const ESCORT_RADIUS := 220.0

## ESCORT dock legs (§2.13): every 3-5 laps (profile rng) a member flies IN to the host's `dock_point(member)`, holds 2-4 s facing
## the hull, then backs OUT along the mouth's outward direction and rejoins its slot. One member per host at a time
## (`dock_claim(member)` / `dock_release(member)`); nothing is freed.
const DOCK_LAPS_MIN := 3
const DOCK_LAPS_MAX := 5
const DOCK_HOLD_MIN := 2.0
const DOCK_HOLD_MAX := 4.0
const DOCK_BACK_OUT := 120.0
## IN becomes HOLD within this of the mouth (px).
const DOCK_REACH := 12.0
## A leg that has not got in / out after this long gives up and rejoins the ring (s).
const DOCK_IN_TIMEOUT := 15.0
const DOCK_OUT_TIMEOUT := 6.0
## The project clock rule: a limit is reached at >= limit - this.
const CLOCK_EPS := 1e-6

enum Dock { CIRCLE, IN, HOLD, OUT }

enum Leg { HOP, HOLD, SURGE }

var kind: int
var burst: int
var anchor: Vector2
var radius: float
var idle_speed: float
var cap_speed: float

## ESCORT: the node circled. FORMATION: the leader.
var host: Node2D
## ESCORT: the ship that docks (the brain's actor); no dock legs without one.
var member: Node2D
var slot_index := 0
var slot_count := 1
var escort_radius := ESCORT_RADIUS
var hold_min := PERCH_HOLD_MIN
var hold_max := PERCH_HOLD_MAX

var _seed: int
var _rng := RandomNumberGenerator.new()
var _travel: float
var _follow_speed: float
var _surge_speed: float

# LOOP / FIGURE_EIGHT shape (drawn at construction).
var _centre: Vector2
var _axis: float
var _semi_major: float
var _semi_minor: float
var _direction := 1.0
var _theta := 0.0
var _needs_phase := true

# BURSTS
var _leg := Leg.HOP
var _leg_time := 0.0
var _leg_length := 0.0
var _perch: Vector2
var _surge_dir := 1.0
var _needs_hop := true

# FORMATION / ESCORT
var _heading := Vector2.RIGHT
var _angle := 0.0
var _fallback: IdleProfile
var _fallback_angle := 0.0
var _fallback_phased := false
var _dock := Dock.CIRCLE
var _dock_time := 0.0
var _dock_hold := 0.0
## Escort angle flown since the last dock leg (rad), and the laps due before the next (-1 = not drawn yet).
var _lap_angle := 0.0
var _laps_to_dock := -1.0
## OUT's goal in the host's frame (the mouth + 120 px outward at HOLD's end), so it moves with the host.
var _back_out_local := Vector2.ZERO


func _init(p_kind: int, p_anchor: Vector2, p_radius: float, p_idle_speed: float, p_cap_speed: float, p_seed: int, p_burst := Burst.PERCH) -> void:
	kind = p_kind
	burst = p_burst
	anchor = p_anchor
	radius = maxf(p_radius, 1.0)
	idle_speed = p_idle_speed
	cap_speed = p_cap_speed
	_seed = p_seed
	if p_seed == 0:
		_rng.randomize()
	else:
		_rng.seed = p_seed ^ SEED_SALT
	_travel = idle_speed * radius
	_follow_speed = minf(_travel * FOLLOW_FACTOR, cap_speed)
	_surge_speed = minf(_travel * SURGE_FACTOR, cap_speed)
	if burst == Burst.ENGINE_TEST:
		hold_min = ENGINE_HOLD_MIN
		hold_max = ENGINE_HOLD_MAX
	match kind:
		Kind.LOOP:
			_draw_loop()
		Kind.FIGURE_EIGHT:
			_axis = _rng.randf() * TAU
			_semi_major = radius
			_semi_minor = radius * 0.5
			_centre = anchor
			_direction = 1.0 if _rng.randf() < 0.5 else -1.0


## Called where the brain zeroes its IDLE clock: the next tick picks the curve phase nearest the ship (so the ship
## carries on from where it is), a hopper starts with a fresh hop and a dock leg is dropped (its claim released). Shape
## parameters are kept.
func reset() -> void:
	_needs_phase = true
	_needs_hop = true
	_leg = Leg.HOP
	_leg_time = 0.0
	_fallback_phased = false
	if _fallback != null:
		_fallback.reset()
	if _dock != Dock.CIRCLE:
		release_dock()  # an IDLE entry never resumes a dock leg: it rejoins the ring


## Exactly one primary request on `mover`. `pos` is the ship's position.
func tick(delta: float, mover: EnemyMover, pos: Vector2) -> void:
	match kind:
		Kind.LOOP:
			_tick_loop(delta, mover, pos)
		Kind.FIGURE_EIGHT:
			_tick_eight(delta, mover, pos)
		Kind.BURSTS:
			_tick_bursts(delta, mover, pos)
		Kind.FORMATION:
			_tick_formation(delta, mover, pos)
		Kind.ESCORT:
			_tick_escort(delta, mover, pos)
		_:
			_tick_ring(delta, mover, pos)


# ── LOOP ───────────────────────────────────────────────────────────────────────────────────────────────

func _draw_loop() -> void:
	var offset := _rng.randf() * LOOP_CENTRE_FRACTION * radius
	_centre = anchor + Vector2.RIGHT.rotated(_rng.randf() * TAU) * offset
	_semi_major = radius - offset
	_semi_minor = _semi_major / _rng.randf_range(LOOP_ASPECT_MIN, LOOP_ASPECT_MAX)
	_axis = _rng.randf() * TAU
	_direction = 1.0 if _rng.randf() < 0.5 else -1.0


func _loop_point(theta: float) -> Vector2:
	return _centre + Vector2(_semi_major * cos(theta), _direction * _semi_minor * sin(theta)).rotated(_axis)


func _tick_loop(delta: float, mover: EnemyMover, pos: Vector2) -> void:
	if _needs_phase:
		_needs_phase = false
		var local := (pos - _centre).rotated(-_axis)
		_theta = atan2(local.y / (_direction * _semi_minor), local.x / _semi_major)
	# Quick round the ends of the long axis, slow along the long sides.
	_theta += idle_speed * (1.0 + LOOP_RATE_VARIATION * cos(2.0 * _theta)) * delta
	mover.seek(_loop_point(_theta + LOOKAHEAD_RAD), _follow_speed)


# ── FIGURE_EIGHT ───────────────────────────────────────────────────────────────────────────────────────

func _eight_point(theta: float) -> Vector2:
	return anchor + Vector2(_semi_major * sin(theta), _direction * _semi_minor * sin(2.0 * theta)).rotated(_axis)


func _tick_eight(delta: float, mover: EnemyMover, pos: Vector2) -> void:
	if _needs_phase:
		_needs_phase = false
		var best := INF
		for i in 48:
			var theta := TAU * float(i) / 48.0
			var d := _eight_point(theta).distance_squared_to(pos)
			if d < best:
				best = d
				_theta = theta
	_theta += idle_speed * delta
	mover.seek(_eight_point(_theta + LOOKAHEAD_RAD), _follow_speed)


# ── BURSTS ─────────────────────────────────────────────────────────────────────────────────────────────

func _tick_bursts(delta: float, mover: EnemyMover, pos: Vector2) -> void:
	_leg_time += delta
	if _needs_hop:
		_needs_hop = false
		_enter_hop(pos)
	match _leg:
		Leg.HOP:
			if pos.distance_to(_perch) <= ARRIVE_DISTANCE or _leg_time >= _leg_length:
				_enter_hold()
		Leg.HOLD:
			if _leg_time >= _leg_length:
				if burst == Burst.ENGINE_TEST:
					_enter_surge()
				else:
					_enter_hop(pos)
		Leg.SURGE:
			if _leg_time >= SURGE_SECONDS:
				_enter_hop(pos)
	match _leg:
		Leg.HOP:
			mover.arrive(_perch, _follow_speed)
		Leg.HOLD:
			mover.request_velocity(Vector2.ZERO)
		Leg.SURGE:
			mover.seek(_surge_point(pos), _surge_speed)


func _enter_hop(pos: Vector2) -> void:
	_leg = Leg.HOP
	_leg_time = 0.0
	var bearing := (pos - anchor).angle()
	var turn := deg_to_rad(_rng.randf_range(HOP_TURN_MIN_DEG, HOP_TURN_MAX_DEG))
	if _rng.randf() < 0.5:
		turn = -turn
	_perch = anchor + Vector2.RIGHT.rotated(bearing + turn) * radius * _rng.randf_range(PERCH_RADIUS_MIN, PERCH_RADIUS_MAX)
	_leg_length = HOP_TIMEOUT_FACTOR * pos.distance_to(_perch) / maxf(_follow_speed, 1.0) + HOP_SLACK


func _enter_hold() -> void:
	_leg = Leg.HOLD
	_leg_time = 0.0
	_leg_length = _rng.randf_range(hold_min, hold_max)


func _enter_surge() -> void:
	_leg = Leg.SURGE
	_leg_time = 0.0
	_surge_dir = 1.0 if _rng.randf() < 0.5 else -1.0


## A point along the ring through the ship, a little further round.
func _surge_point(pos: Vector2) -> Vector2:
	var offset := pos - anchor
	var d := minf(offset.length(), radius * SURGE_RADIUS_FRACTION)
	return anchor + Vector2.RIGHT.rotated(offset.angle() + _surge_dir * SURGE_ARC_RAD) * d


# ── FORMATION ──────────────────────────────────────────────────────────────────────────────────────────

func _host_valid() -> bool:
	return is_instance_valid(host) and not host.is_queued_for_deletion()


func _tick_formation(delta: float, mover: EnemyMover, pos: Vector2) -> void:
	if not _host_valid():
		_tick_fallback(delta, mover, pos, Kind.LOOP)
		return
	var host_velocity := _host_velocity()
	var host_speed := host_velocity.length()
	if host_speed > HEADING_MIN_SPEED:
		# The slot frame turns at most FORMATION_TURN_FACTOR x idle_speed (Phase 14 t13): a LOOP's tight ends would otherwise swing the
		# slot round the leader faster than a wingman can fly.
		var step := FORMATION_TURN_FACTOR * idle_speed * delta
		_heading = _heading.rotated(clampf(_heading.angle_to(host_velocity), -step, step))
	var rank := (slot_index >> 1) + 1
	var side := 1.0 if slot_index % 2 == 0 else -1.0
	var offset := Vector2(-FORMATION_BACK * rank, side * FORMATION_SPACING * rank)
	mover.formation_slot(host.global_position, _heading, offset, minf(_travel * FOLLOW_FACTOR * FORMATION_CATCH_UP + host_speed, cap_speed))


func _host_velocity() -> Vector2:
	var body := host as CharacterBody2D
	return body.velocity if body != null else Vector2.ZERO


# ── ESCORT ─────────────────────────────────────────────────────────────────────────────────────────────

func _tick_escort(delta: float, mover: EnemyMover, pos: Vector2) -> void:
	if not _host_valid():
		_dock = Dock.CIRCLE  # the host's claim went with it
		_tick_fallback(delta, mover, pos, Kind.RING)
		return
	var speed := _escort_speed()
	if _dock != Dock.CIRCLE:
		_tick_dock(delta, mover, pos, speed)
		return
	_angle += idle_speed * delta
	if _docks():
		if _laps_to_dock < 0.0:
			_laps_to_dock = float(_rng.randi_range(DOCK_LAPS_MIN, DOCK_LAPS_MAX))
		_lap_angle += idle_speed * delta
		if _lap_angle >= _laps_to_dock * TAU - CLOCK_EPS and _begin_dock():
			_tick_dock(0.0, mover, pos, speed)
			return
	var slot := Steering.ring_slot(slot_index, slot_count, escort_radius)
	if slot_count <= 1:
		slot = Vector2.RIGHT * escort_radius
	mover.seek(host.global_position + slot.rotated(_angle + LOOKAHEAD_RAD), speed)


func _escort_speed() -> float:
	return minf(maxf(_travel, idle_speed * escort_radius) * FOLLOW_FACTOR + _host_velocity().length(), cap_speed)


# ── ESCORT dock legs (§2.13) ───────────────────────────────────────────────────────────────────────────

## True when the host takes dockers (answers duck-typed `dock_point(member)`) and this profile has a member to dock.
func _docks() -> bool:
	return is_instance_valid(member) and host.has_method(&"dock_point")


## Claims the host's dock for `member` and flies IN. Refused (another member is docked, or no live hangar): one more lap first.
func _begin_dock() -> bool:
	if host.dock_point(member) != Vector2.INF and host.dock_claim(member):
		_dock = Dock.IN
		_dock_time = 0.0
		return true
	_lap_angle -= TAU
	return false


func _tick_dock(delta: float, mover: EnemyMover, pos: Vector2, speed: float) -> void:
	_dock_time += delta
	var mouth: Vector2 = host.dock_point(member)
	match _dock:
		Dock.IN:
			if mouth == Vector2.INF or _dock_time >= DOCK_IN_TIMEOUT:
				release_dock()  # the hangar died under it (a dead mouth is never used), or it could not get in
				_tick_escort(0.0, mover, pos)
				return
			if pos.distance_to(mouth) <= DOCK_REACH:
				_dock = Dock.HOLD
				_dock_time = 0.0
				_dock_hold = _rng.randf_range(DOCK_HOLD_MIN, DOCK_HOLD_MAX)
		Dock.HOLD:
			if mouth == Vector2.INF:
				release_dock()
				_tick_escort(0.0, mover, pos)
				return
			if _dock_time >= _dock_hold - CLOCK_EPS:
				_dock = Dock.OUT
				_dock_time = 0.0
				_back_out_local = host.to_local(mouth + _dock_outward() * DOCK_BACK_OUT)
	match _dock:
		Dock.IN:
			mover.arrive(mouth, speed)
		Dock.HOLD:
			mover.arrive(mouth, speed)  # at the mouth: an ordinary zero request (it keeps station on a moving host)
			mover.face_toward(host.global_position)
		Dock.OUT:
			var out := host.to_global(_back_out_local)
			if pos.distance_to(out) <= ARRIVE_DISTANCE or _dock_time >= DOCK_OUT_TIMEOUT:
				release_dock()
				_tick_escort(0.0, mover, pos)
				return
			mover.arrive(out, speed)
			mover.face_toward(host.global_position)  # it backs out, nose on the hull


## The hangar's outward direction (the host's duck-typed `dock_outward(member)`, else away from the host's centre).
func _dock_outward() -> Vector2:
	if host.has_method(&"dock_outward"):
		var d: Vector2 = host.dock_outward(member)
		if d != Vector2.ZERO:
			return d
	var away: Vector2 = host.dock_point(member) - host.global_position
	return away.normalized() if away.length_squared() > 1e-6 else Vector2.RIGHT


## Leaves any dock leg at once and releases the host's claim; the next dock is 3-5 laps away (the brain calls it on leaving IDLE,
## `reset()` calls it too). Safe when not docking, and when the host is gone.
func release_dock() -> void:
	_lap_angle = 0.0
	_laps_to_dock = -1.0
	if _dock == Dock.CIRCLE:
		return
	_dock = Dock.CIRCLE
	if _host_valid() and is_instance_valid(member) and host.has_method(&"dock_release"):
		host.dock_release(member)


## True while a dock leg (in, hold or back out) is flown.
func is_docking() -> bool:
	return _dock != Dock.CIRCLE


## True while holding at the mouth.
func is_docked() -> bool:
	return _dock == Dock.HOLD


## Test seam: the next ESCORT tick starts a dock leg (if the host grants the claim).
func dock_now() -> void:
	_laps_to_dock = 0.0
	_lap_angle = 0.0


# ── Fallbacks ──────────────────────────────────────────────────────────────────────────────────────────

## The host is gone: a FORMATION member flies its own LOOP, an ESCORT rings its own anchor.
func _tick_fallback(delta: float, mover: EnemyMover, pos: Vector2, as_kind: int) -> void:
	if as_kind == Kind.LOOP:
		if _fallback == null:
			_fallback = IdleProfile.new(Kind.LOOP, anchor, radius, idle_speed, cap_speed, _seed)
		_fallback.tick(delta, mover, pos)
		return
	_tick_ring(delta, mover, pos)


## The brain's own ring line, for a profile that has nothing else to follow.
func _tick_ring(delta: float, mover: EnemyMover, pos: Vector2) -> void:
	if not _fallback_phased:
		_fallback_phased = true
		_fallback_angle = (pos - anchor).angle()
	_fallback_angle += idle_speed * delta
	mover.orbit(anchor, radius, _fallback_angle, cap_speed)
