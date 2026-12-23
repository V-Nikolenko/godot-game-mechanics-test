## The Sniper's brain (docs/plans/cmufs7ele0015nm2xvag3vrwc/3-plan.md §2.5; the cycle's own plan is
## docs/plans/cmuyk2qq0008loa2xqwco8raj/3-plan.md).
##
## A relocation loop: it never fires from where it fired last, never fires through a rock, and never moves
## while it aims. The player's window is the stationary AIM / LOCK pair; the bright LOCK line (COMMIT) is the
## one moment worth dodging.
##
## Phases (IDEAS §4 vocabulary in brackets):
##   ENTER         [APPROACH]    seeks the first firing point (the nearest legal one) at `relocate_speed`.
##                               There is no fly-in timer: its length is `distance / relocate_speed`.
##   BREAK_CONTACT [REPOSITION]  opens the range after a shot (or a refusal) for at least `break_min`, on the side
##                               of the player's line it is already on; ends at `0.9 * range` or `break_cap`.
##   RELOCATE      [POSITION]    arrives at the next firing point, at a new bearing round the player.
##   SETTLE        [POSITION]    brakes to under `settle_epsilon`, then re-checks line of sight.
##   DECOY         [ATTACK]      only with `decoy_telegraph` (default off): after SETTLE, for `decoy_seconds`, a dim
##                               orange line `decoy_offset_min..max` degrees off the player (side drawn per decoy),
##                               CHARGING, never COMMIT, no round; then AIM. Stationary, still facing the player. A
##                               budget expiry here leaves at once: a fake aim is not a shot to finish.
##   AIM           [ATTACK]      stationary: tracks the full-intercept lock point at <= `aim_track_rate`, dim line,
##                               CHARGING, the barrel unfolds.
##   LOCK          [ATTACK]      stationary and frozen: bright line, COMMIT. Line of sight (to the player and along
##                               the locked line) is re-checked on the tick it would fire; blocked -> no round.
##   FIRE          [ATTACK]      one rail round plus its `RailTrail`; entered and left in the same tick.
##   DISENGAGE     [DISENGAGE]   Assault only: the budget ran out. Release the corridor, curve to the nearest
##                               edge of the world rect at `exit_speed`, free once outside it. Expiry in AIM or
##                               LOCK waits for the shot (or the refusal): at most `aim + lock` late.
##   IDLE          [SEARCH]      Open Space only (t19): a slow ring orbit of `idle_radius` round `patrol_anchor`. It
##                               never aims, locks or fires.
##   NOTICING      [SEARCH]      a beat (`notice_time`): the light blinks once and it faces the player, then ENTER.
##   RETURNING     [REPOSITION]  `arrive` back at `patrol_anchor`, then IDLE. Never interrupts a DECOY, AIM or LOCK
##                               (the player's window, and a shot half shown); it is retried every tick instead.
##
## Hub idle (epic §2.10): `AnchorIdle` runs ahead of the phase dispatch, on the actor-player distance. The radii
## are `SniperConfig.perceive_radius` / `lose_radius`; `lose_radius` is above the range the loop opens
## (`preferred_range + range_jitter + 200`), so BREAK_CONTACT and RELOCATE never read as losing the player.
## Assault has no `AnchorIdle` and starts in combat.
##
## Firing points (`choose_firing_point()`) are picked in the PLAYER FRAME: bearings are measured from the
## player's smoothed velocity, or its facing while it is slow. See that function for the filters and the
## 45-degree rule.
##
## Routes: a route sniper's brain is suspended and never ticked; `SniperRouteActions.rail_shot` shoots on a cue and drives the
## barrel through `step_barrel()` (Phase 15 t13).
##
## Requests only (single-writer gate): the writes on the mover are `max_speed` and `release_constraint()` on
## DISENGAGE. The barrel's `scale` / `position` are a visual pose, not motion; nothing here writes a rotation.
class_name SniperBrain
extends EnemyBrain

## IDLE, NOTICING and RETURNING (the hub, t19) are appended so the earlier values do not move.
enum Phase { ENTER, BREAK_CONTACT, RELOCATE, SETTLE, DECOY, AIM, LOCK, FIRE, DISENGAGE, IDLE, NOTICING, RETURNING }

## Emitted on every transition, with the phase entered.
signal phase_changed(new_phase: int)

## DISENGAGE seeks a point this far beyond the chosen edge (px).
const EXIT_OVERSHOOT := 64.0
## Below this speed the heading is read from the actor's rotation instead of its velocity (px/s).
const HEADING_MIN_SPEED := 1.0
## The seven seed bearings round the player frame (deg).
const SEED_BEARINGS: Array[float] = [60.0, -60.0, 90.0, -90.0, 135.0, -135.0, 180.0]
## Tier A keeps this margin above `min_bearing_change`, because the shot is fired from where the sniper settles,
## not from the exact point: a point picked at 45.1 degrees could be fired from at 44 (deg).
const BEARING_SLACK := 5.0
## A sniper that has not settled after this long breaks contact instead, so the loop cannot stall (s). The Normal default of
## `SniperConfig.settle_cap`, which the brain reads (a difficulty tunes it).
const SETTLE_CAP := 1.5
## Assault BREAK_CONTACT stops moving outward on an axis this far before the corridor's edge (px).
const EDGE_KEEP := 16.0
## The barrel's length while folded, as a share of its unfolded length.
const BARREL_FOLDED := 0.35
## `idle_phase_offset` is drawn from ±this (rad).
const MAX_IDLE_PHASE_OFFSET := 0.35
## Cover candidates (plan cmug23om70001m52wqfwclf3l §2.11): the sideways peek step (px) and how many steps at most; the
## share of `max_los_rays` the peeks may not spend (kept for the plain candidates); and the accepted share of the range.
const COVER_PEEK_STEP := 30.0
const COVER_PEEK_STEPS := 4
const COVER_RESERVED_RAYS := 2
const COVER_RANGE_MIN := 0.65
const COVER_RANGE_MAX := 1.35
## A plain candidate within this of a line-of-sight blocker's radius is inside the blocker (px).
const BODY_MARGIN := 20.0
## Phase 9 t7: a jammer field is the faction's own ground: spot selection never rejects a point for standing in one.
const JAMMER_KIND := &"jammer"
## Cover SETTLE waits for the nose to come within this of the player before it calls the line blocked (rad).
const TURN_DONE := 0.1

## Set by `sniper.gd` before the first tick. A fresh default keeps a bare brain steppable.
var config: SniperConfig = SniperConfig.new()
## Set by `sniper.gd`: the aim line and rail fallback. Null in a bare brain.
var telegraph: SniperTelegraph
## Set by `sniper.gd`: where the round leaves, the pool it comes from, and the barrel's sprite.
var muzzle: Marker2D
var pool: BulletPool
var barrel: Sprite2D
## Built on the first tick. Null before it. Inactive (never expires) outside Assault.
var budget: EngagementBudget

var phase: Phase = Phase.ENTER
## True while the sniper sits on its ENTER / RELOCATE point (latched with hysteresis).
var arrived: bool = false
## The firing point ENTER / RELOCATE is travelling to; `Vector2.INF` when there is none.
var target_point: Vector2 = Vector2.INF

## Shot bookkeeping, read by tests.
var shots_fired: int = 0
## LOS refusals at the end of LOCK, and SETTLE ends that found the line blocked.
var refusals: int = 0
## The player-frame bearing (rad) of the sniper's position on its last shot.
var last_bearing: float = 0.0
var has_last_bearing: bool = false
## AIM's tracked point, and LOCK's frozen point and the muzzle position it was frozen from.
var aim_point: Vector2 = Vector2.ZERO
var lock_point: Vector2 = Vector2.ZERO
var lock_origin: Vector2 = Vector2.ZERO
## The last round fired and its trail (null until the first shot).
var last_round: EnemyBullet
var last_trail: RailTrail
## 0 = folded, 1 = unfolded.
var barrel_open: float = 0.0
## True when the budget expired in AIM or LOCK: DISENGAGE follows the shot (or the refusal).
var disengage_pending: bool = false
## The current decoy's signed bearing offset from the player (rad); 0 until the first decoy.
var decoy_angle: float = 0.0
## The hub idle's ring centre. `Vector2.INF` (unset) means "not set": `_start()` then defaults it to the spawn
## position, so a loose sniper with no owner still patrols somewhere.
var patrol_anchor: Vector2 = Vector2.INF
## Test seam (t19): a spawned sniper starts already fighting, the only behaviour that existed before the hub idle.
## Real spawns (`SectorHub`) never set it. Assault ignores it: `EngagementBudget.active` alone decides
## combat-from-spawn there.
var start_engaged: bool = false
## Open Space only (`budget.active == false` and not `start_engaged`); null otherwise. Built once, in `_start()`.
var anchor_idle: AnchorIdle
## This sniper's offset on the idle ring (rad), drawn from `rng` within ±`MAX_IDLE_PHASE_OFFSET` when the idle
## starts (never for an engaged sniper, so a seeded combat sequence is unchanged).
var idle_phase_offset: float = 0.0

## `choose_firing_point()`'s last working, for tests: one Dictionary per candidate
## (`point`, `bearing`, `delta`, `tier`, `travel`, `score`, `rect_ok`, `cone_ok`, `path_ok`, `los` - null when no ray was
## spent on it), whether the winner came from the fallback tier, and how many rays it cast.
var last_candidates: Array[Dictionary] = []
var last_choice_fallback: bool = false
var last_los_rays: int = 0
## The last choice's wreck (null when it was a plain point), its point, and its score; `Vector2.INF` / 0 when none.
var last_cover: HazardInfo
var last_cover_point: Vector2 = Vector2.INF
var last_choice_score: float = 0.0
## The wreck this sniper has claimed as cover (null = none). Released on BREAK_CONTACT and DISENGAGE.
var claimed_cover: HazardInfo

var _started: bool = false
var _phase_time: float = 0.0
var _budget_seen: bool = false
var _exit_point: Vector2 = Vector2.ZERO
var _target: TargetInfo = TargetInfo.new()
## The player's smoothed velocity, and whether it has been seeded.
var _player_vel: Vector2 = Vector2.ZERO
var _player_vel_seeded: bool = false
var _aim_dir: Vector2 = Vector2.ZERO
var _break_side: float = 1.0
## Seconds since BREAK_CONTACT was entered; unlike `_phase_time`, a retry does not reset it.
var _break_time: float = 0.0
## True once a choice from this BREAK_CONTACT found nothing: retries then wait a whole `break_cap`.
var _break_failed: bool = false
## ENTER / RELOCATE re-pick their point after this long (s); see `_set_target_point()`.
var _travel_cap: float = 4.0
var _barrel_ready: bool = false
var _barrel_base_y: float = 0.0
var _barrel_length: float = 0.0


func tick(delta: float) -> void:
	if not _started:
		_start()
	_phase_time += delta
	_sense(delta)
	_read_comms()
	if budget.update(delta) and not _budget_seen:
		_budget_seen = true
		_request_disengage()
	if anchor_idle != null:
		_tick_anchor_idle(delta)
	match phase:
		Phase.IDLE: _tick_idle(delta)
		Phase.NOTICING: _tick_noticing()
		Phase.RETURNING: _tick_returning()
		Phase.ENTER: _tick_enter()
		Phase.BREAK_CONTACT: _tick_break_contact(delta)
		Phase.RELOCATE: _tick_relocate()
		Phase.SETTLE: _tick_settle()
		Phase.DECOY: _tick_decoy()
		Phase.AIM: _tick_aim(delta)
		Phase.LOCK: _tick_lock()
		Phase.DISENGAGE: _tick_disengage(delta)
		_: pass  # FIRE never lasts past its own tick
	step_barrel(delta, phase == Phase.DECOY or phase == Phase.AIM or phase == Phase.LOCK)


func comms_kind() -> StringName:
	return &"sniper"


## Drains the inbox once per tick, in every phase (Phase 14 t5, plan cmug256ua004pm52wdvir9jd0 §2.5). A swarm `BEGIN_ATTACK` read in
## RELOCATE at a legal spot (inside the range band, line of sight clear) stops the sniper there and hands over to SETTLE now, so it
## shoots while the drones commit; SETTLE still brakes to `settle_epsilon` before AIM. Read in any other phase it is consumed and
## dropped, so a message posted earlier and still live never fires at RELOCATE's entry.
func _read_comms() -> void:
	var seen_swarm := false
	for msg: SquadComms.Message in inbox(SquadComms.Type.BEGIN_ATTACK):
		if msg.kind == &"swarm":
			seen_swarm = true
	if not seen_swarm or phase != Phase.RELOCATE or not react_ready(SquadComms.Type.BEGIN_ATTACK):
		return
	if not _at_legal_spot():
		return
	reacted(SquadComms.Type.BEGIN_ATTACK)
	target_point = actor.global_position
	arrived = true
	enter_phase(Phase.SETTLE)


## The current spot passes the firing-point checks: inside the range band round the player (plus the arrival radius the
## sniper stops short by) and a clear line to it.
func _at_legal_spot() -> bool:
	if not _target.has_target:
		return false
	var slack := _range_jitter() + config.arrive_radius
	if absf(actor.global_position.distance_to(_target.position) - _preferred_range()) > slack:
		return false
	return can_see_player()


## Test seam and the one place a transition happens: runs `p`'s entry code, then emits.
func enter_phase(p: Phase) -> void:
	if not _started:
		_start()
	phase = p
	_phase_time = 0.0
	if p == Phase.IDLE:
		reset_idle_profile()
	_set_light(StateLight.State.OFF)
	if telegraph != null:
		telegraph.hide_line()
	match p:
		Phase.BREAK_CONTACT: _enter_break_contact()
		Phase.RELOCATE, Phase.ENTER: arrived = false
		Phase.DECOY: _enter_decoy()
		Phase.AIM: _enter_aim()
		Phase.LOCK: _enter_lock()
		Phase.DISENGAGE: _enter_disengage()
		Phase.NOTICING: _enter_noticing()
	phase_changed.emit(p)


## `BaseEnemy.suspend_ai()`: a route took the enemy over. It shoots only on a `rail_shot` cue (`SniperRouteActions`).
func on_suspended() -> void:
	_release_cover()
	anchor_idle = null  # a route owns the motion: no idle
	_set_light(StateLight.State.OFF)


func _start() -> void:
	_started = true
	budget = EngagementBudget.new(config.engage_seconds, get_tree())
	if not patrol_anchor.is_finite():
		patrol_anchor = actor.global_position
	if not budget.active and not start_engaged:
		anchor_idle = new_anchor_idle(patrol_anchor, config.perceive_radius, config.lose_radius, config.notice_time, config.idle_radius)
		idle_phase_offset = rng.randf_range(-MAX_IDLE_PHASE_OFFSET, MAX_IDLE_PHASE_OFFSET)
		enter_phase(Phase.IDLE)


# ── Hub idle (t19; epic §2.10) ───────────────────────────────────────────────────────────────────

## The meta-state that decides whether the sniper is patrolling, noticing or fighting, run once a tick ahead of the
## phase dispatch. A DECOY, AIM or LOCK is never interrupted: the return is retried every tick until it ends.
func _tick_anchor_idle(delta: float) -> void:
	match anchor_idle.update(delta, actor.global_position, _target):
		AnchorIdle.State.IDLE:
			if phase != Phase.IDLE and not _is_telegraphing():
				enter_phase(Phase.IDLE)
		AnchorIdle.State.NOTICING:
			if phase != Phase.NOTICING and not _is_telegraphing():
				enter_phase(Phase.NOTICING)
		AnchorIdle.State.COMBAT:
			# From NOTICING only: any other phase is already fighting.
			if phase == Phase.NOTICING:
				target_point = Vector2.INF
				enter_phase(Phase.ENTER)
		AnchorIdle.State.RETURNING:
			if phase != Phase.RETURNING and not _is_telegraphing():
				enter_phase(Phase.RETURNING)


## True from the first tick of a decoy to the shot: the stretch the hub idle must not cut short.
func _is_telegraphing() -> bool:
	return phase == Phase.DECOY or phase == Phase.AIM or phase == Phase.LOCK or phase == Phase.FIRE


func _enter_noticing() -> void:
	var light := actor.get_node_or_null("StateLight") as StateLight if actor != null else null
	if light != null:
		light.blink_once()


func _tick_noticing() -> void:
	mover.request_velocity(Vector2.ZERO)
	if _target.has_target:
		mover.face_toward(_target.position)


func _tick_returning() -> void:
	return_home(anchor_idle, patrol_anchor, config.relocate_speed)


func _tick_idle(delta: float) -> void:
	if not tick_idle_profile(delta, config.idle_profile, config.idle_burst_preset, patrol_anchor, config.idle_radius, config.idle_speed, config.relocate_speed):
		mover.orbit(patrol_anchor, config.idle_radius, idle_phase_offset + config.idle_speed * _phase_time, config.relocate_speed)


## The budget ran out: leave now, unless a shot is already being shown (AIM / LOCK), which is finished first.
func _request_disengage() -> void:
	if phase == Phase.DISENGAGE:
		return
	if phase == Phase.AIM or phase == Phase.LOCK:
		disengage_pending = true
		return
	enter_phase(Phase.DISENGAGE)


## Reads the player once per tick and smooths its velocity (time constant `velocity_smoothing`).
func _sense(delta: float) -> void:
	_target = TargetInfo.player(get_tree())
	if not _target.has_target:
		return
	if not _player_vel_seeded:
		_player_vel = _target.velocity
		_player_vel_seeded = true
	elif config.velocity_smoothing > 0.0:
		_player_vel += (_target.velocity - _player_vel) * (1.0 - exp(-delta / config.velocity_smoothing))
	else:
		_player_vel = _target.velocity


## The player frame's forward axis: the smoothed velocity while the player moves at `frame_speed` or more, else
## its facing, else UP.
func player_frame() -> Vector2:
	if _player_vel.length() >= config.frame_speed:
		return _player_vel.normalized()
	if _target.has_target and _target.facing != Vector2.ZERO:
		return _target.facing.normalized()
	return Vector2.UP


## The player-frame bearing of `point` (rad, signed).
func bearing_of(point: Vector2) -> float:
	return player_frame().angle_to(point - _target.position)


# ── ENTER and RELOCATE ───────────────────────────────────────────────────────────────────────────

func _tick_enter() -> void:
	if not _target.has_target:
		mover.request_velocity(Vector2.ZERO)
		return
	if not target_point.is_finite():
		var point := choose_firing_point()
		_set_target_point(point if point.is_finite() else nearest_firing_point(_target.position))
	_travel(Phase.SETTLE)


func _tick_relocate() -> void:
	if not _target.has_target or not target_point.is_finite():
		mover.request_velocity(Vector2.ZERO)
		return
	_travel(Phase.SETTLE)


## Sets the point ENTER / RELOCATE travels to, and the time after which it is re-picked: the trip's own length at
## `relocate_speed` plus a second, and never under `relocate_cap` - so a long relocation round the player is not
## cut short on every cycle, and a point the player has left behind is still dropped.
func _set_target_point(point: Vector2) -> void:
	_update_cover_claim(point)
	target_point = point
	_travel_cap = config.relocate_cap
	if point.is_finite() and config.relocate_speed > 0.0:
		_travel_cap = maxf(config.relocate_cap, actor.global_position.distance_to(point) / config.relocate_speed + 1.0)


## Arrives at `target_point`; on arrival hands over to `next`. Past `_travel_cap` it re-picks the point (the
## player has moved on), keeping the last firing bearing.
func _travel(next: Phase) -> void:
	# Arrival latches with hysteresis: `Steering.arrive` at rest has a zero slowing radius, so re-seeking a point
	# the sniper is already on would chatter at full speed round it.
	var dist := (target_point - actor.global_position).length()
	if dist <= config.arrive_radius:
		arrived = true
	elif dist > config.arrive_radius * 2.0:
		arrived = false
	if arrived:
		mover.request_velocity(Vector2.ZERO)
		mover.face_toward(_target.position)
		enter_phase(next)
		arrived = true
		return
	mover.arrive(target_point, config.relocate_speed)
	if _phase_time >= _travel_cap:
		var again := choose_firing_point()
		if again.is_finite() and not _keeps_cover(again):
			_set_target_point(again)
		_phase_time = 0.0


## Claims the wreck behind [param point] when the last choice was a cover candidate there, else drops any claim held:
## the mover's avoidance skips a wreck its own actor has claimed, so the sniper can reach and hold the point.
func _update_cover_claim(point: Vector2) -> void:
	if last_cover != null and point == last_cover_point:
		if claimed_cover != null and claimed_cover != last_cover:
			claimed_cover.release(actor)
		if last_cover.try_claim(actor):
			claimed_cover = last_cover
			return
	_release_cover()


func _release_cover() -> void:
	if claimed_cover != null:
		claimed_cover.release(actor)
		claimed_cover = null


## Cover-only re-pick hysteresis (plan §2.11 e): when the travel cap forces a re-pick, a claimed cover point whose wreck
## still exists and whose line to the player is still clear is kept unless [param again] (just chosen; its score is
## `last_choice_score`) beats the current point's score by more than `cover_hysteresis`. Nothing else is ever kept.
func _keeps_cover(again: Vector2) -> bool:
	if claimed_cover == null or not target_point.is_finite() or again == target_point or not _target.has_target:
		return false
	var wreck := claimed_cover.source
	if not is_instance_valid(wreck) or wreck.is_queued_for_deletion() or not claimed_cover.is_claimed_by(actor):
		return false
	if not actor.is_inside_tree():
		return false
	var exclude: Array[RID] = [actor.get_rid()]
	if not LineOfSight.clear(actor.get_world_2d().direct_space_state, target_point, _target.position, exclude):
		return false
	return last_choice_score <= _score_of(target_point) + config.cover_hysteresis


## The score `choose_firing_point()` would give [param point] now (no tier).
func _score_of(point: Vector2) -> float:
	var delta := absf(angle_difference(last_bearing, bearing_of(point))) if has_last_bearing else 0.0
	var score := config.w_sep * clampf(delta / PI, 0.0, 1.0) \
		- config.w_travel * actor.global_position.distance_to(point) / (2.0 * _preferred_range())
	if Hazards.count() > 0 and _near_blocker(point):
		score += config.w_cover
	return score


## The nearest point on the mode's range ring, on this sniper's side; in Assault inside the corridor's
## `inner_rect()` shrunk by `fire_margin`. ENTER's fallback when `choose_firing_point()` finds nothing legal.
func nearest_firing_point(player_pos: Vector2) -> Vector2:
	var away := actor.global_position - player_pos
	if away.length_squared() < 1.0:
		away = Vector2.UP
	var point := player_pos + away.normalized() * _preferred_range()
	if mover.constraint != null:
		var rect := mover.constraint.inner_rect().grow(-config.fire_margin)
		if rect.size.x > 0.0 and rect.size.y > 0.0:
			point = Vector2(clampf(point.x, rect.position.x, rect.end.x), clampf(point.y, rect.position.y, rect.end.y))
	return point


## The mode's firing distance: the tighter Assault value when the corridor (and so the budget) is on.
func _preferred_range() -> float:
	return config.assault_preferred_range if _assault() else config.preferred_range


func _range_jitter() -> float:
	return config.assault_range_jitter if _assault() else config.range_jitter


func _assault() -> bool:
	return budget != null and budget.active


# ── Firing-point selection ───────────────────────────────────────────────────────────────────────

## The next firing point, or `Vector2.INF` when nothing is legal.
##
## 1. Candidates: the seven `SEED_BEARINGS` round the player frame, each jittered by `seed_jitter`, plus
##    `random_candidates` uniform bearings; each at the mode's range plus or minus its jitter.
## 2. Filters, before any scoring: Assault - inside `inner_rect()` shrunk by `fire_margin`; the path - the straight
##    line there never passes closer to the player than `pass_clearance_ratio * range`; the forward cone -
##    not within `forward_cone` of the player frame while the player moves at `forward_cone_speed` or more.
## 3. Tiers, once there is a last firing bearing: A = at least `min_bearing_change + BEARING_SLACK` from it,
##    B = at least `min_bearing_change`, C = the rest (the documented fallback for a cornered player). With no
##    last bearing everything is C and the score is pure travel, so the first point is the nearest legal one.
## 4. Score within a tier: `w_sep * clamp(delta / 180) - w_travel * travel / (2 * range)`.
## 5. Line of sight from the candidate to the player, in rank order, at most `max_los_rays` rays: the first
##    clear one wins.
##
## With a hazard registered (Phase 6, `docs/plans/cmug23om70001m52wqfwclf3l/3-plan.md` §2.11): candidates inside a non-blocking
## hazard or a wreck's body are filtered out; cover candidates (no rng) behind free wrecks are added; `w_cover` is added to
## the score near a blocker; the winner of a cover candidate is claimed by `_set_target_point()`. No hazard: none of it runs.
func choose_firing_point() -> Vector2:
	last_candidates = []
	last_choice_fallback = false
	last_los_rays = 0
	last_cover = null
	last_cover_point = Vector2.INF
	last_choice_score = 0.0
	if not _target.has_target:
		return Vector2.INF
	var player_pos := _target.position
	var frame := player_frame()
	var range_ := _preferred_range()
	var jitter := _range_jitter()
	var bearings: Array[float] = []
	for seed_deg in SEED_BEARINGS:
		bearings.append(deg_to_rad(seed_deg + rng.randf_range(-config.seed_jitter, config.seed_jitter)))
	for _i in config.random_candidates:
		bearings.append(rng.randf_range(-PI, PI))

	var has_rect := mover.constraint != null
	var rect := mover.constraint.inner_rect().grow(-config.fire_margin) if has_rect else Rect2()
	var cone_on := _player_vel.length() >= config.forward_cone_speed
	var cone := deg_to_rad(config.forward_cone)
	var tier_a := deg_to_rad(config.min_bearing_change + BEARING_SLACK)
	var tier_b := deg_to_rad(config.min_bearing_change)
	var clearance := config.pass_clearance_ratio * range_
	var hazards_live := Hazards.count() > 0
	var survivors: Array[Dictionary] = []
	for b in bearings:
		var bearing := wrapf(b, -PI, PI)
		var point := player_pos + frame.rotated(bearing) * (range_ + rng.randf_range(-jitter, jitter))
		var c := _candidate(point, bearing, range_, has_rect, rect, cone_on, cone, tier_a, tier_b, clearance, hazards_live)
		last_candidates.append(c)
		if _survives(c):
			survivors.append(c)

	var space := actor.get_world_2d().direct_space_state if actor.is_inside_tree() else null
	var exclude: Array[RID] = [actor.get_rid()]
	if hazards_live:
		for c in _cover_candidates(space, exclude, range_, has_rect, rect, cone_on, cone, tier_a, tier_b, clearance):
			last_candidates.append(c)
			if _survives(c):
				survivors.append(c)
	survivors.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		if x["tier"] != y["tier"]:
			return x["tier"] < y["tier"]
		return x["score"] > y["score"])

	for c in survivors:
		var cover: HazardInfo = c["cover"]
		if cover != null:
			# Its line was cast while the candidate was built. A wreck another ship claimed since is skipped.
			if cover.is_claimed() and not cover.is_claimed_by(actor):
				continue
		else:
			if last_los_rays >= config.max_los_rays:
				break
			last_los_rays += 1
			c["los"] = LineOfSight.clear(space, c["point"], player_pos, exclude)
		if c["los"]:
			last_choice_fallback = has_last_bearing and c["tier"] == 2
			if last_choice_fallback and OS.is_stdout_verbose():
				print("SniperBrain: no candidate %.0f deg from the last bearing; fallback to %.0f deg"
					% [config.min_bearing_change, rad_to_deg(c["delta"])])
			last_cover = cover
			last_cover_point = c["point"]
			last_choice_score = c["score"]
			return c["point"]
	return Vector2.INF


## One candidate's working (the dictionary documented on `last_candidates`), plus `hazard_ok` (not inside a
## non-blocking hazard's reach; always true with no hazard live), `cover` (the wreck's info for a cover candidate,
## else null) and the `w_cover` bonus in `score` when a blocker is within `cover_radius`.
func _candidate(point: Vector2, bearing: float, range_: float, has_rect: bool, rect: Rect2, cone_on: bool, cone: float,
		tier_a: float, tier_b: float, clearance: float, hazards_live: bool) -> Dictionary:
	var travel := actor.global_position.distance_to(point)
	var delta := absf(angle_difference(last_bearing, bearing)) if has_last_bearing else 0.0
	var tier := 2
	if has_last_bearing and delta >= tier_a:
		tier = 0
	elif has_last_bearing and delta >= tier_b:
		tier = 1
	var score := config.w_sep * clampf(delta / PI, 0.0, 1.0) - config.w_travel * travel / (2.0 * range_)
	var hazard_ok := true
	if hazards_live:
		if _near_blocker(point):
			score += config.w_cover
		for info: HazardInfo in Hazards.around(point, maxf(config.hazard_margin, BODY_MARGIN)):
			if info.kind == JAMMER_KIND:
				continue  # Phase 9 t7: a jammer field is the faction's own ground (avoid weight 0).
			# A blocker is rejected only for its own body (a plain point inside a wreck is unreachable and unblockable).
			if not info.line_of_sight_blocker or info.contains(point, BODY_MARGIN):
				hazard_ok = false
	return {
		"point": point, "bearing": bearing, "delta": delta, "tier": tier, "travel": travel,
		"score": score,
		"rect_ok": not has_rect or rect.has_point(point),
		"cone_ok": not cone_on or absf(bearing) >= cone,
		"path_ok": _path_clears(actor.global_position, point, _target.position, clearance),
		"hazard_ok": hazard_ok,
		"cover": null,
		"los": null,
	}


static func _survives(c: Dictionary) -> bool:
	return c["rect_ok"] and c["cone_ok"] and c["path_ok"] and c["hazard_ok"]


## True when a line-of-sight blocker's centre is within `cover_radius` of [param point].
func _near_blocker(point: Vector2) -> bool:
	for info: HazardInfo in Hazards.around(point, config.cover_radius):
		if info.line_of_sight_blocker and info.position.distance_to(point) <= config.cover_radius:
			return true
	return false


## Cover candidates (plan §2.11 b): for each free (or already ours) line-of-sight blocker within `cover_search_radius`,
## the point on its far side from the player at `radius + cover_gap`, then "peeked" sideways in `COVER_PEEK_STEP`
## steps (alternating sides, at most `COVER_PEEK_STEPS`) until the player can be seen. Each ray counts against
## `max_los_rays`, but the last `COVER_RESERVED_RAYS` are kept for the plain candidates. Draws no rng. A point is kept only
## within [0.65, 1.35] x range of the player and outside every other hazard's `radius + hazard_margin`.
func _cover_candidates(space: PhysicsDirectSpaceState2D, exclude: Array[RID], range_: float, has_rect: bool, rect: Rect2,
		cone_on: bool, cone: float, tier_a: float, tier_b: float, clearance: float) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var player_pos := _target.position
	for info: HazardInfo in Hazards.around(actor.global_position, config.cover_search_radius):
		if not info.line_of_sight_blocker or (info.is_claimed() and not info.is_claimed_by(actor)):
			continue
		var away := info.position - player_pos
		if away.length_squared() < 1.0:
			continue
		var dir := away.normalized()
		var base := info.position + dir * (info.radius + config.cover_gap)
		var side := dir.orthogonal()
		for step in COVER_PEEK_STEPS + 1:
			if last_los_rays >= config.max_los_rays - COVER_RESERVED_RAYS:
				break
			# 0, +1, -1, +2, -2 ... times the step.
			var offset := 0.0 if step == 0 else float((step + 1) >> 1) * COVER_PEEK_STEP * (1.0 if step % 2 == 1 else -1.0)
			var point := base + side * offset
			last_los_rays += 1
			if not LineOfSight.clear(space, point, player_pos, exclude):
				continue
			point = _with_peek_margin(space, exclude, point, side * signf(offset), player_pos)
			var d := point.distance_to(player_pos)
			if d < COVER_RANGE_MIN * range_ or d > COVER_RANGE_MAX * range_ or _inside_other_hazard(point, info):
				break  # a farther peek only moves along the same ring: this wreck offers nothing
			var bearing := wrapf(player_frame().angle_to(point - player_pos), -PI, PI)
			var c := _candidate(point, bearing, range_, has_rect, rect, cone_on, cone, tier_a, tier_b, clearance, true)
			c["cover"] = info
			c["los"] = true
			found.append(c)
			break
	return found


## The sniper turns to face the player after it arrives and its muzzle swings out of its body: a point that only just clears
## the wreck's edge would lose the line mid-turn. One more step along the same side, when a ray can be spared and the
## farther point is still clear; else the point itself.
func _with_peek_margin(space: PhysicsDirectSpaceState2D, exclude: Array[RID], point: Vector2, outward: Vector2, player_pos: Vector2) -> Vector2:
	if outward == Vector2.ZERO or last_los_rays >= config.max_los_rays - COVER_RESERVED_RAYS:
		return point
	var farther := point + outward * COVER_PEEK_STEP
	last_los_rays += 1
	return farther if LineOfSight.clear(space, farther, player_pos, exclude) else point


func _inside_other_hazard(point: Vector2, own: HazardInfo) -> bool:
	for info: HazardInfo in Hazards.around(point, config.hazard_margin):
		if info.kind == JAMMER_KIND:
			continue  # Phase 9 t7: a jammer field is the faction's own ground (avoid weight 0).
		if info != own:
			return true
	return false


## True when the straight path `from`→`to` never comes closer to `player_pos` than `clearance`, or than `from`
## already is (a sniper that starts close in may still leave).
static func _path_clears(from: Vector2, to: Vector2, player_pos: Vector2, clearance: float) -> bool:
	var closest := Geometry2D.get_closest_point_to_segment(player_pos, from, to)
	return closest.distance_to(player_pos) >= minf(clearance, from.distance_to(player_pos)) - 0.001


# ── SETTLE, AIM, LOCK, FIRE ──────────────────────────────────────────────────────────────────────

func _tick_settle() -> void:
	mover.request_velocity(Vector2.ZERO)
	if _target.has_target:
		mover.face_toward(_target.position)
	if mover.own_velocity().length() < config.settle_epsilon:
		if _line_clear():
			enter_phase(Phase.DECOY if config.decoy_telegraph else Phase.AIM)
		elif _still_turning_to_player() and _phase_time < config.settle_cap:
			pass  # cover: the muzzle swings out from behind the wreck as the nose comes round; look again next tick
		else:
			refusals += 1
			enter_phase(Phase.BREAK_CONTACT)
	elif _phase_time >= config.settle_cap:
		enter_phase(Phase.BREAK_CONTACT)


## Cover only (it needs a claimed wreck): true while the nose is still more than `TURN_DONE` off the player. A sniper that
## has stopped beside a wreck reaches that point before it has finished turning, and its muzzle only clears the wreck's
## edge once it faces the player, so a blocked line is not a refusal yet.
func _still_turning_to_player() -> bool:
	if claimed_cover == null or not _target.has_target:
		return false
	var nose := Vector2.RIGHT.rotated(actor.rotation + EnemyMover.sprite_forward_angle_of(actor))
	return absf(nose.angle_to(_target.position - actor.global_position)) > TURN_DONE


## Draws the side and size of this decoy's offset. The sign comes first so the draw order is fixed.
func _enter_decoy() -> void:
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	decoy_angle = side * deg_to_rad(rng.randf_range(config.decoy_offset_min, config.decoy_offset_max))
	_set_light(StateLight.State.CHARGING)
	_show_decoy_line()


## The fake line keeps its offset from the player's current bearing (so it cannot drift onto the player), and the
## sniper keeps facing the player. Ends in AIM.
func _tick_decoy() -> void:
	mover.request_velocity(Vector2.ZERO)
	if _target.has_target:
		mover.face_toward(_target.position)
		_show_decoy_line()
	if _phase_time >= config.decoy_seconds:
		enter_phase(Phase.AIM)


func _show_decoy_line() -> void:
	if telegraph == null or not _target.has_target:
		return
	var from := _muzzle_pos()
	telegraph.show_decoy_line(from + (_target.position - from).rotated(decoy_angle))


func _enter_aim() -> void:
	_aim_dir = Vector2.ZERO
	if _target.has_target:
		_aim_dir = (_target.position - _muzzle_pos()).normalized()
		aim_point = _target.position
	_set_light(StateLight.State.CHARGING)


func _tick_aim(delta: float) -> void:
	mover.request_velocity(Vector2.ZERO)
	if _target.has_target:
		var from := _muzzle_pos()
		var want: Vector2 = _target.intercept(from, config.rail_speed)["point"]
		_aim_dir = Steering.turn_toward(_aim_dir, want - from, config.aim_track_rate, delta)
		aim_point = from + _aim_dir * maxf((want - from).length(), 1.0)
	mover.face_toward(aim_point)
	if telegraph != null:
		telegraph.show_line(aim_point, false)
	if _phase_time >= config.aim_seconds:
		enter_phase(Phase.LOCK)


func _enter_lock() -> void:
	lock_point = aim_point
	lock_origin = _muzzle_pos()
	post(SquadComms.Type.TARGET_MARKED, lock_point, (lock_point - actor.global_position).normalized(), 0.0, 2)
	_set_light(StateLight.State.COMMIT)
	if telegraph != null:
		telegraph.show_line(lock_point, true)


func _tick_lock() -> void:
	mover.request_velocity(Vector2.ZERO)
	mover.face_toward(lock_point)
	if telegraph != null:
		telegraph.show_line(lock_point, true)
	if _phase_time < config.lock_seconds:
		return
	if not _line_clear() or not _line_clear_to(lock_point):
		refusals += 1
		_after_shot()
		return
	_fire()


## One rail round along the locked line, and its trail. A null round (an exhausted pool) is a refusal.
func _fire() -> void:
	enter_phase(Phase.FIRE)
	var from := _muzzle_pos()
	var round_ := pool.acquire(from) as EnemyBullet if pool != null else null
	if round_ != null:
		round_.set_direction(lock_point - from)
		round_.speed = config.rail_speed
		var hit_box := round_.get_node_or_null("HitBox") as HitBox
		if hit_box != null:
			hit_box.damage = config.rail_damage
		last_round = round_
		last_trail = RailTrail.spawn(round_, from, config.trail_fade)
		shots_fired += 1
		if _target.has_target:
			last_bearing = bearing_of(actor.global_position)
			has_last_bearing = true
	else:
		refusals += 1
	_after_shot()


## After a shot or a refusal: DISENGAGE if the budget ran out meanwhile, else BREAK_CONTACT.
func _after_shot() -> void:
	if disengage_pending:
		disengage_pending = false
		enter_phase(Phase.DISENGAGE)
	else:
		enter_phase(Phase.BREAK_CONTACT)


## Line of sight from the muzzle to the player, past this sniper's own body.
func _line_clear() -> bool:
	if not _target.has_target or not actor.is_inside_tree():
		return true
	var exclude: Array[RID] = [actor.get_rid()]
	return _target.line_of_sight(_muzzle_pos(), actor.get_world_2d().direct_space_state, exclude)


## Line of sight from the muzzle along the locked shot line. For a moving player the lock point is ahead of
## them, so LOCK checks both lines: it never fires at a player it cannot see, nor into a rock on the way.
func _line_clear_to(point: Vector2) -> bool:
	if not actor.is_inside_tree():
		return true
	var exclude: Array[RID] = [actor.get_rid()]
	return LineOfSight.clear(actor.get_world_2d().direct_space_state, _muzzle_pos(), point, exclude)


func _muzzle_pos() -> Vector2:
	return muzzle.global_position if muzzle != null else actor.global_position


# ── BREAK_CONTACT ────────────────────────────────────────────────────────────────────────────────

## Fixes the lateral side: the side of the player's line (the player frame through the player) the sniper is
## already on, so the break never cuts across the player's nose. On the line itself, the positive side.
func _enter_break_contact() -> void:
	post(SquadComms.Type.REPOSITION, actor.global_position)
	_release_cover()
	_break_side = 1.0
	_break_time = 0.0
	_break_failed = false
	if not _target.has_target:
		return
	var away := actor.global_position - _target.position
	var frame := player_frame()
	var normal := away - frame * away.dot(frame)
	if away.orthogonal().dot(normal) < 0.0:
		_break_side = -1.0


func _tick_break_contact(delta: float) -> void:
	_break_time += delta
	if not _target.has_target:
		mover.request_velocity(Vector2.ZERO)
		return
	var dist := actor.global_position.distance_to(_target.position)
	var v := Steering.break_contact(actor.global_position, _target.position, _player_vel, _break_side,
		config.break_speed)
	if _break_time >= config.break_min and dist >= _preferred_range() + _range_jitter():
		v = Vector2.ZERO  # past the range band: wait for a point rather than wander off
	elif mover.constraint != null:
		v = _corridor_safe(v)
	mover.request_velocity(v)
	if _break_time < config.break_min:
		return
	if (dist >= _preferred_range() * 0.9 and not _break_failed) or _phase_time >= config.break_cap:
		var point := choose_firing_point()
		if point.is_finite():
			_set_target_point(point)
			enter_phase(Phase.RELOCATE)
		else:
			# Nothing legal: hold, and retry after another `break_cap`. `_break_time` is not reset, so a held
			# sniper does not break again.
			_phase_time = 0.0
			_break_failed = true


## Assault: the corridor pushes an enemy that leaves its visible rect back in, possibly toward the player. So
## an outward request on an axis stops while the sniper could still brake before that edge; if what is left
## points toward the player it is turned round (it slides along the wall the other way); in a corner it stops.
## A turned-round slide may cross the player's line: the corridor wins over the side rule there, because the
## alternative is being pushed back in toward the player.
## The braking distance is taken at `break_speed` (the most the rescaled request can be) and at half the
## mover's rate: `EnemyMover.step` steps the whole velocity vector, so one axis slows by only its share of it.
func _corridor_safe(v: Vector2) -> Vector2:
	var rect := mover.constraint.inner_rect()
	var pos := actor.global_position
	var axis_rate := maxf(mover.acceleration * 0.5, 1.0)
	var blocked_low := [false, false]
	var blocked_high := [false, false]
	for axis in 2:
		var speed := maxf(config.break_speed, absf(actor.velocity[axis]))
		var stop := speed * speed / (2.0 * axis_rate) + EDGE_KEEP
		blocked_low[axis] = pos[axis] - rect.position[axis] <= stop
		blocked_high[axis] = rect.end[axis] - pos[axis] <= stop
	var away := pos - _target.position
	var out := _drop_blocked(v, blocked_low, blocked_high)
	if out.dot(away) < 0.0:
		out = _drop_blocked(-out, blocked_low, blocked_high)
	if out.length_squared() < 0.000001 or out.dot(away) < 0.0:
		return Vector2.ZERO
	return out.normalized() * config.break_speed


static func _drop_blocked(v: Vector2, blocked_low: Array, blocked_high: Array) -> Vector2:
	var out := v
	for axis in 2:
		if (out[axis] < 0.0 and blocked_low[axis]) or (out[axis] > 0.0 and blocked_high[axis]):
			out[axis] = 0.0
	return out


# ── The barrel (`sniper_barrel.png`, scaled along its length) ─────────────────────────────────────────

## Unfolds while `unfolding` (the brain's DECOY / AIM / LOCK, or a route shot's aim and lock), folds otherwise. The base (the end
## nearest the hull) stays put.
func step_barrel(delta: float, unfolding: bool) -> void:
	if barrel == null:
		return
	if not _barrel_ready:
		_barrel_ready = true
		_barrel_length = barrel.texture.get_height() if barrel.texture != null else 0.0
		_barrel_base_y = barrel.position.y + _barrel_length * 0.5
	if unfolding:
		barrel_open = minf(barrel_open + delta / maxf(config.barrel_unfold_seconds, 0.001), 1.0)
	else:
		barrel_open = maxf(barrel_open - delta / maxf(config.barrel_fold_seconds, 0.001), 0.0)
	var eased := 1.0 - (1.0 - barrel_open) * (1.0 - barrel_open)
	var length_share := lerpf(BARREL_FOLDED, 1.0, eased)
	barrel.scale.y = length_share
	barrel.position.y = _barrel_base_y - _barrel_length * length_share * 0.5


# ── DISENGAGE (the Fighter's exit) ───────────────────────────────────────────────────────────────

func _enter_disengage() -> void:
	_release_cover()
	disengage_pending = false
	mover.release_constraint()
	mover.max_speed = config.exit_speed
	var rect := EnemyWorld.projectile_world_rect(get_tree())
	var pos := actor.global_position
	var to_left := pos.x - rect.position.x
	var to_right := rect.end.x - pos.x
	var to_top := pos.y - rect.position.y
	var to_bottom := rect.end.y - pos.y
	var nearest := minf(minf(to_left, to_right), minf(to_top, to_bottom))
	if nearest == to_left:
		_exit_point = Vector2(rect.position.x - EXIT_OVERSHOOT, pos.y)
	elif nearest == to_right:
		_exit_point = Vector2(rect.end.x + EXIT_OVERSHOOT, pos.y)
	elif nearest == to_top:
		_exit_point = Vector2(pos.x, rect.position.y - EXIT_OVERSHOOT)
	else:
		_exit_point = Vector2(pos.x, rect.end.y + EXIT_OVERSHOOT)


## Deliberately strict `<`/`>` against the rect's edges, not `Rect2.has_point()` (half-open). The curve's
## rate is capped by what the mover's acceleration can follow at exit speed.
func _tick_disengage(delta: float) -> void:
	var rect := EnemyWorld.projectile_world_rect(get_tree())
	var pos := actor.global_position
	if pos.x < rect.position.x or pos.x > rect.end.x or pos.y < rect.position.y or pos.y > rect.end.y:
		actor.queue_free()
		return
	var rate := config.max_turn_rate
	if config.exit_speed > 0.0:
		rate = minf(rate, config.acceleration / config.exit_speed)
	var dir := Steering.turn_toward(_heading(), _exit_point - pos, rate, delta)
	mover.request_velocity(dir * config.exit_speed)


## The direction of travel, or the nose's direction while (nearly) at rest.
func _heading() -> Vector2:
	if actor.velocity.length() > HEADING_MIN_SPEED:
		return actor.velocity.normalized()
	return Vector2.RIGHT.rotated(actor.rotation + EnemyMover.sprite_forward_angle_of(actor))


func _set_light(state: int) -> void:
	var light := actor.get_node_or_null("StateLight") as StateLight if actor != null else null
	if light != null:
		light.set_state(state)


## A committed or telegraphed phase is never moved by an ally (`BaseEnemy.accept_tow`).
func accepts_tow() -> bool:
	match phase:
		Phase.DECOY, Phase.AIM, Phase.LOCK, Phase.FIRE:
			return false
	return true
