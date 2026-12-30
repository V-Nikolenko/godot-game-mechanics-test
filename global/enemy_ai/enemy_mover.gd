## The movement half of an AI-driven enemy (docs/plans/cmufklb100001p92xs1ey2fb1/3-plan.md §2.4).
##
## A child `Node` of the enemy's `CharacterBody2D`. The brain *requests* movement during its
## `tick()`; the owner (`BaseEnemy._physics_process`) then calls `step(delta)`, which turns the
## request into the actor's velocity and facing. While present, this node is the **single writer**
## of the actor's `velocity` and `rotation` and the only caller of `move_and_slide()` — gated by
## `tests/integration/test_enemy_mover_single_writer.gd`.
##
## Requests are **per step**: `step()` clears them, so a brain that stops requesting slows to a
## stop at `braking`. `request_velocity()` is the one primary request — a second call in the same
## tick replaces the first. `add_nudge()` is an *offered* additive correction on top of it. No
## weighted blending of primitives (rejected: cancellation shows as stalls).
##
## `step()` (docs/plans/cmug23om70001m52wqfwclf3l/3-plan.md §2.2):
## 1. desired = boost velocity while boosting, else primary + nudges, capped at `max_speed`;
## 2. slow: `desired *= 1 - Hazards.penalty_at(pos) * (1 - hazard_resistance)` (boost too; `max_speed`
##    itself is never written);
## 3. avoidance stage (`_avoid()`, plan §2.4): `Steering.context_avoid()` over `Hazards.around()`, minus
##    any line-of-sight blocker the actor has claimed (its own cover) and any hazard whose `exempt_group` the
##    actor is in (its own pair's beam, Phase 8 §2.6); skipped while boosting, so every
##    committed run (`boost()`) flies straight through and can be baited. Also skipped with `avoid_by_heading` on
##    (the Dreadnought, Phase 19 t8): the brain bends its own wanted heading through `steer_clear()` instead;
## 4. accel/braking limits against `own_velocity()` (skipped while boosting);
## 5. drift: `HazardDrift` fed `Hazards.accel_at(pos)`, added to `v` **only when non-zero** (adding a
##    zero vector turns a -0.0 component into +0.0 and flips `angle()` by 2π) — also while boosting;
## 6. `constraint.filter(position, v)` last, so a well never drags an enemy past the corridor's band;
## 7. `actor.velocity = v; actor.move_and_slide()`;
## 8. facing — the one rule: `rotation → heading.angle() - sprite_forward_angle`, where heading is
##    the `face_toward()` direction if requested, else `v - drift` (the ship's own heading; exactly
##    `v` when there is no drift), and `sprite_forward_angle` is read duck-typed from the actor
##    (default `PI / 2`, nose-down) so nothing here is typed against `BaseEnemy`.
##
## Steps 2, 3 and 5 are skipped outright (one compare) when `Hazards.count() == 0` and the drift is
## zero, so with no hazard in play velocity and rotation are bit-identical to a mover without them.
## `own_velocity()` is `actor.velocity` minus the last drift: brains' "am I settled / stopped" gates
## read it, never raw `actor.velocity`, or a ship inside a field would never read as stopped.
##
## Every limit uses "0 = off / instant", so an unconfigured mover is a pass-through.
class_name EnemyMover
extends Node

enum ConstraintMode {
	AUTO, ## Resolve the mode's constraint once in `_ready()` via `EnemyWorld.movement_constraint()`.
	NONE, ## Never resolve one (an injected `constraint` still applies).
}

const DEFAULT_SPRITE_FORWARD_ANGLE := PI / 2.0

## Cap on the non-boost velocity, px/s. 0 = uncapped.
@export var max_speed: float = 0.0
## Cap on the velocity change per second when speeding up, px/s². 0 = instant.
@export var acceleration: float = 0.0
## Cap on the velocity change per second when the desired speed is below the current one, px/s².
## 0 = same as `acceleration`.
@export var braking: float = 0.0
## `lerp_angle` factor per second toward the target facing. 0 = snap to it.
@export var turn_lerp: float = 0.0
## Cap on the rotation change, rad/s (IDEAS §3.1 `turn_rate`). 0 = off.
@export var max_turn_rate: float = 0.0
@export var constraint_mode: ConstraintMode = ConstraintMode.AUTO
## How strongly the avoidance stage steers round hazards, 0..1 (0 = never). Copied from `ShipConfig`.
@export_range(0.0, 1.0) var hazard_avoidance: float = 0.0
## Extra clearance kept from a hazard's edge, px.
@export var hazard_margin: float = 0.0
## Share of a hazard's pull and slow the ship shrugs off, 0..1. 0 = full physics.
@export_range(0.0, 1.0) var hazard_resistance: float = 0.0
## Keeps a drift too weak to build up past `HazardDrift.SNAP_SPEED` (`keeps_small_feed`): for a ship whose resistance is high enough to lose the whole pull to
## the snap (the Carrier, the Space Fortress). False = the snap as it always was.
@export var hazard_fine_drift: bool = false
## Set by a brain that flies along its own heading (the Dreadnought): `step()` no longer bends the velocity, which would slide
## such a hull sideways; the brain asks `steer_clear()` for a direction to turn to. False = the avoidance stage in `step()`.
var avoid_by_heading: bool = false

## The body this mover drives: the parent, if it is a `CharacterBody2D`; null otherwise (inert).
var actor: CharacterBody2D
## The mode's movement rule. Set before `add_child` to inject one (tests do); an injected
## constraint wins over `AUTO`.
var constraint: MovementConstraint

var _primary: Vector2 = Vector2.ZERO
var _nudge: Vector2 = Vector2.ZERO
var _face_point: Vector2 = Vector2.ZERO
var _has_face_point: bool = false
var _boost_velocity: Vector2 = Vector2.ZERO
var _boost_left: float = 0.0
var _constraint_released: bool = false
var _drift := HazardDrift.new()
var _last_drift: Vector2 = Vector2.ZERO
## The avoidance stage's previous heading (its `prev_dir`): cleared whenever the stage does not run. With `avoid_by_heading` it
## is the memory of the side `steer_clear()` chose, and only that, `halt()` and a boost write it.
var _avoid_prev: Vector2 = Vector2.ZERO
## Set (never cleared) by the idle cost tier's first tick (`EnemyBrain.idle_tier_skip()`, Phase 14 t14): from then on `step()` keeps
## each step's requests for `repeat_last_request()`. False on every ship that is never tiered, which then saves nothing.
var keeps_last_request: bool = false
## The previous step's requests, saved before they were cleared (only while `keeps_last_request`): what `repeat_last_request()` re-applies.
var _last_primary: Vector2 = Vector2.ZERO
var _last_nudge: Vector2 = Vector2.ZERO
var _last_face_point: Vector2 = Vector2.ZERO
var _last_has_face_point: bool = false


func _ready() -> void:
	_drift.keeps_small_feed = hazard_fine_drift
	var parent := get_parent()
	actor = parent as CharacterBody2D
	if parent != null and actor == null:
		push_warning("[EnemyMover] Parent %s is not a CharacterBody2D; the mover stays inert." % parent.name)
	if constraint == null and constraint_mode == ConstraintMode.AUTO:
		constraint = EnemyWorld.movement_constraint(get_tree()) as MovementConstraint


# ── Requests (called by the brain during its tick) ─────────────────────────────────────────────

## The one primary request for this step. A second call in the same tick replaces the first.
func request_velocity(v: Vector2) -> void:
	_primary = v


## An offered, additive correction summed onto the primary request this step.
func add_nudge(v: Vector2) -> void:
	_nudge += v


## Face `point` this step instead of the direction of travel.
func face_toward(point: Vector2) -> void:
	_face_point = point
	_has_face_point = true


## For `duration` seconds, move at `dir.normalized() * speed`, ignoring requests, nudges,
## `max_speed` and the accel/braking limits. The constraint still applies. Replaces any current boost.
func boost(dir: Vector2, speed: float, duration: float) -> void:
	_boost_velocity = dir.normalized() * speed
	_boost_left = duration


## The idle cost tier's skipped tick (Phase 14 t14, docs/plans/cmug256ua004pm52wdvir9jd0/3-plan.md §2.14): re-applies the previous
## step's primary request, nudge and facing request once, as if the brain had made them again (`BaseEnemy._physics_process` calls
## it, then `step()`). Kept only while `keeps_last_request` (else it repeats nothing). A running boost goes on by its own clock;
## after `halt()` there is nothing to repeat.
func repeat_last_request() -> void:
	_primary = _last_primary
	_nudge = _last_nudge
	_face_point = _last_face_point
	_has_face_point = _last_has_face_point


func is_boosting() -> bool:
	return _boost_left > 0.0


## The ship's own velocity: `actor.velocity` minus the drift a hazard added last step. Exactly
## `actor.velocity` (no arithmetic) when there is no drift. Brains' settled / stopped gates read this.
func own_velocity() -> Vector2:
	if actor == null:
		return Vector2.ZERO
	if _last_drift == Vector2.ZERO:
		return actor.velocity
	return actor.velocity - _last_drift


## Drop the mode's movement rule so a later `step()` passes the brain's request through
## unfiltered — the Assault DISENGAGE exit (docs/plans/cmufs7ek60001nm2x6d0bt2et/3-plan.md §2.6):
## the corridor would otherwise fight an outward request all the way to the world-rect edge. A
## field write, not a motion write, so it does not touch the single-writer gate. Idempotent, and
## harmless in Open Space, where there was no constraint to drop.
func release_constraint() -> void:
	constraint = null
	_constraint_released = true


## True once `release_constraint()` has run.
func constraint_released() -> bool:
	return _constraint_released


## Stop dead: zero the actor's velocity, clear every request and cancel any boost. Used by
## `BaseEnemy.suspend_ai()`, so the mover stays the only writer of velocity.
func halt() -> void:
	_clear_requests()
	_last_primary = Vector2.ZERO
	_last_nudge = Vector2.ZERO
	_last_has_face_point = false
	_boost_left = 0.0
	_boost_velocity = Vector2.ZERO
	_drift.reset()
	_last_drift = Vector2.ZERO
	_avoid_prev = Vector2.ZERO
	if actor != null:
		actor.velocity = Vector2.ZERO


## The avoidance stage asked for by the brain (`avoid_by_heading`): [param desired] bent round the hazards reachable within
## [param lookahead] seconds of it, or [param desired] itself, bit for bit, when nothing is in the way. Keeps the chosen side
## for the next call. A slow-turning hull passes a longer lookahead than `Steering.CONTEXT_LOOKAHEAD`.
func steer_clear(desired: Vector2, lookahead: float) -> Vector2:
	if actor == null or Hazards.count() == 0:
		_avoid_prev = Vector2.ZERO
		return desired
	return _avoid(desired, lookahead)


# ── Steering wrappers: one-liners over `Steering`, no maths of their own ───────────────────────

func seek(target_pos: Vector2, speed: float) -> void:
	request_velocity(Steering.seek(_pos(), target_pos, speed))


## Slows using the rate the mover actually decelerates at (`braking`, or `acceleration` when that
## is 0), so the slowing radius matches the braking the step applies.
func arrive(target_pos: Vector2, speed: float) -> void:
	request_velocity(Steering.arrive(_pos(), _vel(), target_pos, speed, _decel()))


func orbit(center: Vector2, radius: float, angle: float, max_correct_speed: float) -> void:
	request_velocity(Steering.orbit(_pos(), center, radius, angle, max_correct_speed))


func intercept(target: TargetInfo, speed: float, lookahead: float) -> void:
	request_velocity(Steering.intercept(_pos(), target, speed, lookahead))


func retreat_from(threat_pos: Vector2, speed: float) -> void:
	request_velocity(Steering.retreat_from(_pos(), threat_pos, speed))


func evade(threat_pos: Vector2, threat_vel: Vector2, speed: float, lookahead: float) -> void:
	request_velocity(Steering.evade(_pos(), threat_pos, threat_vel, speed, lookahead))


func break_contact(threat_pos: Vector2, threat_vel: Vector2, side: float, speed: float) -> void:
	request_velocity(Steering.break_contact(_pos(), threat_pos, threat_vel, side, speed))


func strafe(target_pos: Vector2, side: float, speed: float) -> void:
	request_velocity(Steering.strafe(_pos(), target_pos, side, speed))


func hold_position(anchor: Vector2, tolerance: float, speed: float) -> void:
	request_velocity(Steering.hold_position(_pos(), _vel(), anchor, tolerance, speed, _decel()))


func drift(direction: Vector2, speed: float) -> void:
	request_velocity(Steering.drift(direction, speed))


func spiral(center: Vector2, radius: float, angle: float, radius_rate: float, max_correct_speed: float) -> void:
	request_velocity(Steering.spiral(_pos(), center, radius, angle, radius_rate, max_correct_speed))


func formation_slot(anchor: Vector2, heading: Vector2, slot_offset: Vector2, speed: float) -> void:
	request_velocity(Steering.formation_slot(_pos(), _vel(), anchor, heading, slot_offset, speed, _decel()))


func regroup(anchor: Vector2, index: int, count: int, spacing: float, speed: float) -> void:
	request_velocity(Steering.regroup(_pos(), _vel(), anchor, index, count, spacing, speed, _decel()))


func lead_target(target: TargetInfo, speed: float, t_min: float, t_max: float) -> void:
	request_velocity(Steering.lead_target(_pos(), target, speed, t_min, t_max))


# ── The step (called by the owner after the brain's tick) ──────────────────────────────────────

## Runs for every AI ship on every tick, so `is_boosting()`, `own_velocity()` (the actor is not null past the first
## test) and `_clear_requests()` are written out in it (Phase 14 t1, tests/README.md rule 4): a change to one of them
## is made here too.
func step(delta: float) -> void:
	if actor == null:
		_clear_requests()
		return

	var boosting := _boost_left > 0.0
	var hazards_live := Hazards.count() > 0 or _drift.velocity != Vector2.ZERO
	var desired: Vector2
	if boosting:
		desired = _boost_velocity
	else:
		desired = _primary + _nudge
		if max_speed > 0.0:
			desired = desired.limit_length(max_speed)
	if hazards_live:
		var factor := 1.0 - Hazards.penalty_at(actor.global_position) * (1.0 - hazard_resistance)
		if factor < 1.0:
			desired *= factor
	if hazards_live and not boosting:
		if not avoid_by_heading:
			desired = _avoid(desired)
	elif boosting or not avoid_by_heading:
		_avoid_prev = Vector2.ZERO  # a committed run, or no hazard left: no stale bias when one reappears

	var v := desired
	if not boosting:
		var current := actor.velocity if _last_drift == Vector2.ZERO else actor.velocity - _last_drift
		var rate := acceleration
		if braking > 0.0 and desired.length() < current.length():
			rate = braking
		if rate > 0.0:
			v = current.move_toward(desired, rate * delta)

	var d := Vector2.ZERO
	if hazards_live:
		d = _drift.step(Hazards.accel_at(actor.global_position), hazard_resistance, delta)
		if d != Vector2.ZERO:
			v += d

	if constraint != null:
		v = constraint.filter(actor.global_position, v)

	actor.velocity = v
	actor.move_and_slide()
	_last_drift = d

	var own_heading := v if d == Vector2.ZERO else v - d
	var heading := (_face_point - actor.global_position) if _has_face_point else own_heading
	if heading.length_squared() > 0.000001:
		var target := heading.angle() - sprite_forward_angle_of(actor)
		var current_rotation := actor.rotation
		var next := target if turn_lerp <= 0.0 else lerp_angle(current_rotation, target, delta * turn_lerp)
		if max_turn_rate > 0.0:
			var cap := max_turn_rate * delta
			next = current_rotation + clampf(angle_difference(current_rotation, next), -cap, cap)
		actor.rotation = next

	if boosting:
		_boost_left -= delta
	if keeps_last_request:  # what `repeat_last_request()` re-applies on an idle-tier skip (Phase 14 t14)
		_last_primary = _primary
		_last_nudge = _nudge
		_last_face_point = _face_point
		_last_has_face_point = _has_face_point
	# _clear_requests(), written out
	_primary = Vector2.ZERO
	_nudge = Vector2.ZERO
	_has_face_point = false


## The avoidance stage (plan §2.4): `Steering.context_avoid()` over every hazard in reach. A line-of-sight
## blocker the actor itself has claimed is dropped — the ship's own cover is its destination, not a danger
## (the body still collides with it); a well is never dropped, claimed or not. A hazard whose `exempt_group` the actor
## is in is dropped too (Phase 8 §2.6: a twin pair never avoids its own beam). Nothing in reach returns
## `desired` itself, so a ship with no hazard near flies exactly as before.
func _avoid(desired: Vector2, lookahead: float = Steering.CONTEXT_LOOKAHEAD) -> Vector2:
	if hazard_avoidance <= 0.0 or desired == Vector2.ZERO:
		_avoid_prev = Vector2.ZERO
		return desired
	var pos := actor.global_position
	var infos := Hazards.around(pos, hazard_margin + desired.length() * lookahead)
	for i in range(infos.size() - 1, -1, -1):
		var info: HazardInfo = infos[i]
		if info.line_of_sight_blocker and info.is_claimed_by(actor):
			infos.remove_at(i)
		elif info.exempt_group != &"" and actor.is_in_group(info.exempt_group):
			infos.remove_at(i)  # e.g. its own pair's beam (Phase 8 §2.6)
	if infos.is_empty():
		_avoid_prev = Vector2.ZERO
		return desired
	var out := Steering.context_avoid(pos, desired, infos, hazard_avoidance, hazard_margin,
			lookahead, _avoid_prev)
	_avoid_prev = out.normalized()
	return out


func _clear_requests() -> void:
	_primary = Vector2.ZERO
	_nudge = Vector2.ZERO
	_has_face_point = false


func _pos() -> Vector2:
	return actor.global_position if actor != null else Vector2.ZERO


func _vel() -> Vector2:
	return own_velocity()


func _decel() -> float:
	return braking if braking > 0.0 else acceleration


## `node`'s `sprite_forward_angle`, read duck-typed; `PI / 2` (nose-down) when it has none. The one
## shared reader for every consumer of the convention (X7) — forward-fire direction
## (`AimedAttackPattern`, `GatlingAttackPattern`), this mover's own facing, and the route follower's.
static func sprite_forward_angle_of(node: Node) -> float:
	if node == null:
		return DEFAULT_SPRITE_FORWARD_ANGLE
	var value: Variant = node.get(&"sprite_forward_angle")
	if value is float or value is int:
		return float(value)
	return DEFAULT_SPRITE_FORWARD_ANGLE
