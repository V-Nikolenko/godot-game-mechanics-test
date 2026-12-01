## The Dreadnought's brain (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.6; Phase 12 t6 built this shell, task plan
## docs/plans/cmwxe0ee801cpqs2ygkhtpp09/3-plan.md). t7 adds the movement (the hunt on long arcs, jets, listing, crippled), t8 the weapons and the per-part gate's
## own-ordnance separation, t9 the wake, t10 the ram, t11 the bays; each fills the hooks below without changing their names.
##
## What the shell does: ticks the Dreadnought's `BossReinforcements` (held while not engaged), hears BOTH phase tracks through `on_boss_phase(track, phase_id)`
## (`&"hull"`: hunting -> critical; `&"engines"`: twin_engines -> listing -> crippled), keeps the per-part attack gate (`attack_gate_for()`: the cap counts
## committed WEAPON parts, a broadside side once; 2, or 3 once `critical` or `crippled` has been entered), silences every attached mount when an EMP window
## starts (`on_emp_started()`) and when the Dreadnought dies (`silence()`), and refuses tows.
##
## TWO KINDS OF PHASE, NEVER MIXED: the boss phase tracks (two `BossPhaseDriver`s on the root) and this brain's own movement `Phase` below (append-only).
## `phase` is a FIELD, not the `phase()` the epic plan's API lists: GDScript cannot declare both, and the every-phase tow sweep writes `brain.phase = ...`.
##
## MOVEMENT (t7, plan §2.7; task plan docs/plans/cmwxe0eec01ctqs2ydguzy9tj/3-plan.md). The brain keeps one unit `_heading` (authoritative once started:
## the mover measures its face point after `move_and_slide()`, so a heading re-read from the rotation would pick up the sideways drift) and every tick turns it
## toward a desired direction at the PER-SIDE rates (`turn_asym`), adds the yaw bias, then requests `_heading × speed + drift` and faces along `_heading`. The
## velocity always runs along the nose (plus the listing drift): a ship, never an orbit anchor sliding a 450 px hull sideways.
##   Open Space: IDLE / NOTICING fly a slow orbit round `patrol_anchor` (`AnchorIdle` notices the player); HUNT closes on the tangent point of the 700 px loiter
##   circle round the player's predicted position on the ENGAGED SIDE, then orbits it (clockwise engages starboard, counter-clockwise port); side jets when the
##   player sits in the stern arc; RETURNING (weapons cold) when the player has been lost for `lose_seconds` or the hull left its leash, then IDLE at home.
##   `start_engaged` skips the idle and is never leashed.
##   Assault: ENTER straight down to the upper leg, then HUNT is a counter-clockwise stadium loop (legs y 160 / 400, ends of radius (400 - 160) / 2) by pure
##   pursuit. No budget, no exit. KNOWN LIMIT (Ph15): the loop is world-anchored, so a camera panned down after a low player leaves the upper leg above the view.
## ENGINE LOSS IS A PATH PROPERTY (§2.7.2), written in `on_boss_phase()` only (`movement_snapshot()`, the §25 key): `listing` slows it, makes turns toward the
## live side slow and toward the dead side fast, yaws and crabs it toward the dead side, and forces the Open Space orbit toward the dead side; `crippled` stops it
## (HOLD: thrusters slew the engaged broadside, else the bow, onto the player); `critical` speeds it up (or the thrusters, once crippled).
##
## Requests only (single-writer gate): this brain never writes the body's velocity or rotation.
class_name DreadnoughtBrain
extends EnemyBrain

## Append-only. IDLE / NOTICING / RETURNING: the Open Space hub idle; ENTER: the Assault entry; HUNT ... HOLD: engaged (t7, t10).
enum Phase { IDLE, NOTICING, RETURNING, ENTER, HUNT, LINE_UP, WIND_UP, CHARGE, RECOVER, HOLD }

## Test seam (rows 1-2 of plan §2.7.4, "a fixed full turn request"): anything but NONE replaces the guidance's desired heading. PORT / STARBOARD: a full turn
## that way; STRAIGHT: hold the world heading captured on the request's first tick. HOLD reads it as the thruster target the same way.
enum TurnRequest { NONE, PORT, STARBOARD, STRAIGHT }

const TRACK_HULL := &"hull"
const TRACK_ENGINES := &"engines"
const PHASE_CRITICAL := &"critical"
const PHASE_LISTING := &"listing"
const PHASE_CRIPPLED := &"crippled"
const BROADSIDE_PORT := &"broadside_port"
const BROADSIDE_STARBOARD := &"broadside_starboard"
## How far ahead of the hull the face point sits (px): only its direction matters, and a far point keeps the post-move facing error negligible.
const FACE_REACH := 10000.0
## The project clock rule: a countdown is over at <= this.
const CLOCK_EPS := 1e-6

## Written by the root before `bind()` (the private copy).
var config: DreadnoughtConfig = DreadnoughtConfig.new()
var phase: Phase = Phase.IDLE
## Open Space: skip the hub idle and hunt at once, never leashed (the fixture's default).
var start_engaged: bool = false
## Open Space: the centre of the hunting zone (t14). INF = where it spawned.
var patrol_anchor: Vector2 = Vector2.INF
## True in Assault (an arena exists), resolved by the root.
var assault: bool = false
## Open Space hub idle only (IDLE / NOTICING); null otherwise.
var anchor_idle: AnchorIdle
var turn_request: TurnRequest = TurnRequest.NONE

var _host: Node2D
var _hull: ModularHull
var _reinforcements: BossReinforcements
## Track -> the last phase id it entered (the root forwards every entry while alive).
var _boss_phases: Dictionary = {TRACK_HULL: &"", TRACK_ENGINES: &""}
var _critical_reached: bool = false
var _crippled_reached: bool = false

var _started: bool = false
## The nose, world space, unit (authoritative once started; header).
var _heading: Vector2 = Vector2.DOWN
## The engaged broadside: +1 port, -1 starboard (the `dead_engine_side()` convention). Seeded 50 / 50 in `_start()`.
var _side: int = -1
var _side_switch_left: float = 0.0
## Seconds the player has been beyond `lose_radius` (HUNT, not `start_engaged`).
var _lose_time: float = 0.0
var _jets_trigger_time: float = 0.0
var _jets_left: float = 0.0
var _jets_cooldown_left: float = 0.0
var _straight_heading: Vector2 = Vector2.ZERO
var _last_request: TurnRequest = TurnRequest.NONE
## Assault: the stadium's centre x (the hull's x at `_start()`, after the root's world anchoring).
var _stadium_cx: float = 0.0
## The movement fields (`movement_snapshot()`), written by `_recompute_movement()` from `on_boss_phase()` only.
var _speed_factor: float = 1.0
var _turn_factor_port: float = 1.0
var _turn_factor_starboard: float = 1.0
## Signed rad/s added to the heading angle every tick: negative yaws toward port.
var _yaw_bias: float = 0.0
var _translation: bool = true
var _thruster_rate: float = 0.0
## t10 writes it.
var _ram_enabled: bool = false
## +1 port, -1 starboard, 0: the side the hull crabs toward (`listing` only).
var _drift_side: int = 0


## Hands the brain its host, its parts and its bays (called by the root in `_ready()`).
func bind(host: Node2D, hull: ModularHull, reinforcements: BossReinforcements) -> void:
	_host = host
	_hull = hull
	_reinforcements = reinforcements


func tick(delta: float) -> void:
	if not _started:
		_start()
	_tick_movement(delta)
	if _reinforcements != null:
		_reinforcements.tick(delta, is_engaged())


## HUNT ... HOLD: the weapons (t8), the wake (t9) and the bays (t11) run only then.
func is_engaged() -> bool:
	return phase >= Phase.HUNT


## A phase track entered [param phase_id] (`Dreadnought._on_phase_entered`, never once dying). t7-t11 add their consequences here.
func on_boss_phase(track: StringName, phase_id: StringName) -> void:
	_boss_phases[track] = phase_id
	if track == TRACK_HULL and phase_id == PHASE_CRITICAL:
		_critical_reached = true
	elif track == TRACK_ENGINES and phase_id == PHASE_CRIPPLED:
		_crippled_reached = true
	_recompute_movement()


## The last phase [param track] (`&"hull"` / `&"engines"`) entered, as this brain heard it (`&""` before the first).
func boss_phase(track: StringName) -> StringName:
	return _boss_phases.get(track, &"")


## How many WEAPON parts may be committed at once: `critical_max_concurrent_attacks` once `critical` OR `crippled` has been entered (either track; a later
## entry on the other track never lowers it), else `max_concurrent_attacks`. Read from the config, so the fixture's quiet 0 closes the gate.
func attack_cap() -> int:
	return config.critical_max_concurrent_attacks if _critical_reached or _crippled_reached else config.max_concurrent_attacks


## Every WEAPON mount's `telegraph_gate`, bound per part by the root (`attack_gate_for.bind(part_id)`; `TurretMount` calls it with no argument). True when
## [param part_id] is already committed (a broadside side's second and third mount ride on its first) or fewer than `attack_cap()` parts are. t8 adds the
## own-ordnance separation (fan rockets and torpedoes never in flight together).
func attack_gate_for(part_id: StringName) -> bool:
	if _part_committed(part_id):
		return true
	return committed_parts() < attack_cap()


## How many WEAPON parts have a mount in TELEGRAPH or FIRE right now.
func committed_parts() -> int:
	var n := 0
	if _hull == null:
		return n
	for part in _hull.modules():
		if part.role == EnemyModule.Role.WEAPON and _part_committed(part.module_id):
			n += 1
	return n


## True while the side jets burn (Open Space HUNT; t8 holds the broadsides then).
func jets_active() -> bool:
	return _jets_left > CLOCK_EPS


## The nose direction in world space (local +y; the Carrier convention): the brain's own heading once it has ticked, the hull's rotation before.
func heading() -> Vector2:
	if _started:
		return _heading
	return Vector2.DOWN.rotated(actor.rotation) if actor != null else Vector2.DOWN


## The engaged broadside: +1 port, -1 starboard. Open Space: the orbit direction (clockwise engages starboard).
func engaged_side() -> int:
	return _side


## Assault: the stadium's centre x (0 before the first tick).
func stadium_centre_x() -> float:
	return _stadium_cx


## An EMP window started: nothing this brain ticks may hang committed through it (the brain is not ticked for the window).
func on_emp_started() -> void:
	_scan_mounts()
	if _reinforcements != null:
		_reinforcements.tick(0.0, false)


## The Dreadnought's death started (after `suspend_ai()`; the root has powered every mount down).
func silence() -> void:
	_scan_mounts()


## A boss is never towed.
func accepts_tow() -> bool:
	return false


## §25 `movement`: phase-driven fields only (written in `on_boss_phase()`), `[speed_factor, turn_factor_port, turn_factor_starboard, yaw_bias,
## translation_enabled, thruster_turn_rate, ram_enabled]`.
func movement_snapshot() -> Array:
	return [_speed_factor, _turn_factor_port, _turn_factor_starboard, _yaw_bias, _translation, _thruster_rate, _ram_enabled]


## §25 `attacks` (t8 fills it).
func attacks_snapshot() -> Array:
	return []


## §25 `arena` (t9 fills it: the wake).
func arena_snapshot() -> Array:
	return []


func reinforcements() -> BossReinforcements:
	return _reinforcements


func _part_committed(part_id: StringName) -> bool:
	var part := _hull.module(part_id) if _hull != null else null
	if part == null:
		return false
	for mount in part.mounts():
		if not is_instance_valid(mount):
			continue
		var p := mount.phase()
		if p == TurretMount.Phase.TELEGRAPH or p == TurretMount.Phase.FIRE:
			return true
	return false


func _scan_mounts() -> void:
	if _hull == null:
		return
	for part in _hull.modules():
		for mount in part.mounts():
			if is_instance_valid(mount):
				mount.scan(0.0)


# ── Movement (t7, plan §2.7) ─────────────────────────────────────────────────────────────────────

## [param heading] turned toward [param desired] by at most `rate_port · delta` the port way (the angle decreasing) or `rate_starboard · delta` the starboard
## way; a zero [param desired] holds the heading. The asymmetric form of `Steering.turn_toward` (which takes one rate).
static func turn_asym(heading_dir: Vector2, desired: Vector2, rate_port: float, rate_starboard: float, delta: float) -> Vector2:
	if desired == Vector2.ZERO:
		return heading_dir.normalized()
	var diff := heading_dir.angle_to(desired)
	return heading_dir.rotated(clampf(diff, -rate_port * delta, rate_starboard * delta)).normalized()


## The port unit vector of [param heading_dir] (local +x of a hull whose nose is local +y); starboard is its negation.
static func port_of(heading_dir: Vector2) -> Vector2:
	return Vector2(heading_dir.y, -heading_dir.x)


## The movement fields from the phases heard so far (plan §2.1 / §2.7.2): engine track x `critical` reached. Phase-driven only.
func _recompute_movement() -> void:
	var engines: StringName = _boss_phases.get(TRACK_ENGINES, &"")
	if engines == PHASE_CRIPPLED:
		_translation = false
		_speed_factor = 0.0
		_turn_factor_port = 0.0
		_turn_factor_starboard = 0.0
		_yaw_bias = 0.0
		_drift_side = 0
		_thruster_rate = config.thruster_turn_rate * (config.critical_thruster_factor if _critical_reached else 1.0)
		return
	_translation = true
	_thruster_rate = 0.0
	_speed_factor = config.critical_speed_factor if _critical_reached else 1.0
	_turn_factor_port = 1.0
	_turn_factor_starboard = 1.0
	_yaw_bias = 0.0
	_drift_side = 0
	if engines != PHASE_LISTING:
		return
	_speed_factor *= config.one_engine_speed
	var dead := _dead_engine_side()
	if dead == 0:
		return
	_drift_side = dead
	_yaw_bias = -dead * config.one_engine_yaw_bias
	if dead > 0:
		_turn_factor_starboard = config.one_engine_live_turn
	else:
		_turn_factor_port = config.one_engine_live_turn


## The root's `dead_engine_side()` (+1 port, -1 starboard), duck-typed so a bare brain stays steppable.
func _dead_engine_side() -> int:
	if _host != null and _host.has_method(&"dead_engine_side"):
		return int(_host.call(&"dead_engine_side"))
	return 0


func _start() -> void:
	_started = true
	if actor != null:
		_heading = Vector2.DOWN.rotated(actor.rotation)
		if not patrol_anchor.is_finite():
			patrol_anchor = actor.global_position
		_stadium_cx = actor.global_position.x
	_side = 1 if rng.randf() < 0.5 else -1
	if assault:
		phase = Phase.ENTER if actor != null and actor.global_position.y < config.assault_leg_high_y else Phase.HUNT
	elif start_engaged:
		phase = Phase.HUNT
	else:
		_new_anchor_idle()
		phase = Phase.IDLE


func _new_anchor_idle() -> void:
	anchor_idle = AnchorIdle.new(patrol_anchor, config.perceive_radius, config.lose_radius, config.notice_time, config.idle_radius)


func _tick_movement(delta: float) -> void:
	if actor == null or mover == null:
		return
	var target := TargetInfo.player(get_tree())
	var pos := actor.global_position
	_side_switch_left -= delta
	_jets_left -= delta
	_jets_cooldown_left -= delta
	_update_phase(delta, target, pos)
	if turn_request != _last_request:
		_last_request = turn_request
		_straight_heading = _heading
	if phase == Phase.HOLD:
		var aim := _requested_heading() if turn_request != TurnRequest.NONE else _hold_desired(target, pos)
		_heading = turn_asym(_heading, aim, _thruster_rate, _thruster_rate, delta)
		mover.request_velocity(Vector2.ZERO)
		mover.face_toward(pos + _heading * FACE_REACH)
		return
	_tick_jets(delta, target, pos)
	var speed := 0.0
	var desired := Vector2.ZERO
	match phase:
		Phase.ENTER:
			desired = Vector2.DOWN
			speed = config.assault_enter_speed
		Phase.IDLE, Phase.NOTICING:
			desired = _circle_desired(pos, patrol_anchor, config.idle_radius)
			speed = config.idle_speed * _speed_factor
		Phase.RETURNING:
			desired = patrol_anchor - pos
			speed = config.return_speed * _speed_factor
		_:
			desired = _hunt_desired(target, pos)
			speed = _hunt_speed()
	if turn_request != TurnRequest.NONE:
		desired = _requested_heading()
		speed = _hunt_speed()
	var jets := config.jets_turn_factor if jets_active() else 1.0
	var rate := (config.assault_turn_rate if assault else config.turn_rate) * jets
	_heading = turn_asym(_heading, desired, rate * _turn_factor_port, rate * _turn_factor_starboard, delta)
	if _yaw_bias != 0.0:
		_heading = _heading.rotated(_yaw_bias * delta)
	var v := _heading * speed
	if _drift_side != 0 and speed > 0.0:
		v += port_of(_heading) * float(_drift_side) * config.one_engine_drift
	mover.request_velocity(v)
	mover.face_toward(pos + _heading * FACE_REACH)


## The engaged speed of the mode, scaled by the phase's `speed_factor`.
func _hunt_speed() -> float:
	return (config.assault_cruise_speed if assault else config.cruise_speed) * _speed_factor


## The test seam's wanted direction (`TurnRequest`).
func _requested_heading() -> Vector2:
	match turn_request:
		TurnRequest.PORT:
			return _heading.rotated(-PI / 2.0)
		TurnRequest.STARBOARD:
			return _heading.rotated(PI / 2.0)
		TurnRequest.STRAIGHT:
			return _straight_heading
	return Vector2.ZERO


## The brain-phase transitions of the tick (plan §2.7.1, §2.7.3; task plan D4).
func _update_phase(delta: float, target: TargetInfo, pos: Vector2) -> void:
	if phase == Phase.ENTER and pos.y >= config.assault_leg_high_y:
		phase = Phase.HUNT
	if not _translation and phase != Phase.ENTER and phase != Phase.HOLD:
		_enter_hold(target, pos)
	if phase == Phase.HOLD or assault:
		return
	match phase:
		Phase.IDLE, Phase.NOTICING:
			if anchor_idle == null:
				_new_anchor_idle()
			match anchor_idle.update(delta, pos, target):
				AnchorIdle.State.IDLE:
					phase = Phase.IDLE
				AnchorIdle.State.NOTICING:
					phase = Phase.NOTICING
				AnchorIdle.State.COMBAT:
					anchor_idle = null
					_lose_time = 0.0
					phase = Phase.HUNT
		Phase.RETURNING:
			if pos.distance_to(patrol_anchor) <= config.idle_radius:
				_new_anchor_idle()
				phase = Phase.IDLE
		Phase.HUNT:
			if start_engaged:
				return
			if target.has_target and pos.distance_to(target.position) <= config.lose_radius:
				_lose_time = 0.0
			else:
				_lose_time += delta
			if _lose_time >= config.lose_seconds - CLOCK_EPS or pos.distance_to(patrol_anchor) > config.hunt_leash_radius:
				_lose_time = 0.0
				_jets_left = 0.0
				phase = Phase.RETURNING


## Both engines gone: HOLD for good (no jets). Assault takes the side facing the player now.
func _enter_hold(target: TargetInfo, pos: Vector2) -> void:
	phase = Phase.HOLD
	_jets_left = 0.0
	_jets_trigger_time = 0.0
	if assault and target.has_target:
		_side = 1 if port_of(_heading).dot(target.position - pos) >= 0.0 else -1


## Open Space HUNT only: the player in the stern arc and within `loiter_radius + close_band` for `jets_trigger` s, cooldown ready -> jets for `jets_seconds`.
func _tick_jets(delta: float, target: TargetInfo, pos: Vector2) -> void:
	if assault or phase != Phase.HUNT or not target.has_target:
		_jets_trigger_time = 0.0
		return
	var to_player := target.position - pos
	var in_arc := to_player.length() <= config.loiter_radius + config.close_band \
			and absf((-_heading).angle_to(to_player)) <= deg_to_rad(config.stern_arc_deg)
	_jets_trigger_time = _jets_trigger_time + delta if in_arc else 0.0
	if _jets_trigger_time >= config.jets_trigger - CLOCK_EPS and _jets_cooldown_left <= CLOCK_EPS:
		_jets_left = config.jets_seconds
		_jets_cooldown_left = config.jets_cooldown


## HUNT's wanted direction: Open Space the loiter circle round the predicted player (the anchor's idle circle with none); Assault the stadium.
func _hunt_desired(target: TargetInfo, pos: Vector2) -> Vector2:
	if assault:
		return _stadium_point(_stadium_project(pos) + config.assault_track_lookahead) - pos
	if not target.has_target:
		return _circle_desired(pos, patrol_anchor, config.idle_radius)
	_update_side()
	return _circle_desired(pos, target.predicted_position(config.hunt_lead), config.loiter_radius)


## Toward [param centre]'s circle of [param radius] on the engaged side: beyond `radius + close_band` the tangent point (a curve, never head-on), inside
## it the tangent in the orbit direction turned toward the centre by the clamped radial correction.
func _circle_desired(pos: Vector2, centre: Vector2, radius: float) -> Vector2:
	var to_centre := centre - pos
	var d := to_centre.length()
	if d < 1.0:
		return _heading
	var dir := to_centre / d
	var e := float(_side)
	if d > radius + config.close_band:
		return dir.rotated(e * asin(clampf(radius / d, -1.0, 1.0)))
	var corr := clampf((d - radius) * config.radial_gain, -config.radial_correction_max, config.radial_correction_max)
	return dir.rotated(e * (PI / 2.0 - corr))


## The engaged side (plan §2.7.1): `listing` forces the dead engine's side; otherwise prefer the side whose broadside lives (both or neither: keep), at
## most one switch per `side_switch_min`.
func _update_side() -> void:
	if _drift_side != 0:
		_side = _drift_side
		return
	var port_live := _broadside_live(1)
	var starboard_live := _broadside_live(-1)
	var want := _side
	if port_live and not starboard_live:
		want = 1
	elif starboard_live and not port_live:
		want = -1
	if want != _side and _side_switch_left <= CLOCK_EPS:
		_side = want
		_side_switch_left = config.side_switch_min


func _broadside_live(side: int) -> bool:
	if _hull == null:
		return false
	var part := _hull.module(BROADSIDE_PORT if side > 0 else BROADSIDE_STARBOARD)
	return part != null and not part.is_destroyed()


## HOLD's thruster target: the engaged broadside abeam to the player, else the bow; no player: hold.
func _hold_desired(target: TargetInfo, pos: Vector2) -> Vector2:
	if not target.has_target:
		return Vector2.ZERO
	var to_player := target.position - pos
	if to_player.length_squared() < 1.0:
		return Vector2.ZERO
	_update_side()
	var dir := to_player.normalized()
	return dir.rotated(_side * PI / 2.0) if _broadside_live(_side) else dir


# ── The Assault stadium (plan §2.7.3) ────────────────────────────────────────────────────────────
# Arc length s from the upper leg's right end, counter-clockwise on screen: the upper leg leftwards, the left end, the lower leg rightwards, the right end.

func _stadium_radius() -> float:
	return (config.assault_leg_low_y - config.assault_leg_high_y) * 0.5


func _stadium_length() -> float:
	return 4.0 * config.assault_sweep_half_width + TAU * _stadium_radius()


## The stadium point at arc length [param s] (wrapped).
func _stadium_point(s: float) -> Vector2:
	var hw := config.assault_sweep_half_width
	var r := _stadium_radius()
	var cy := (config.assault_leg_high_y + config.assault_leg_low_y) * 0.5
	var leg := 2.0 * hw
	var arc := PI * r
	s = fposmod(s, _stadium_length())
	if s < leg:
		return Vector2(_stadium_cx + hw - s, config.assault_leg_high_y)
	s -= leg
	if s < arc:
		return Vector2(_stadium_cx - hw, cy) + Vector2.from_angle(-PI / 2.0 - s / r) * r
	s -= arc
	if s < leg:
		return Vector2(_stadium_cx - hw + s, config.assault_leg_low_y)
	s -= leg
	return Vector2(_stadium_cx + hw, cy) + Vector2.from_angle(PI / 2.0 - s / r) * r


## The arc length of the stadium point nearest [param p].
func _stadium_project(p: Vector2) -> float:
	var hw := config.assault_sweep_half_width
	var r := _stadium_radius()
	var cy := (config.assault_leg_high_y + config.assault_leg_low_y) * 0.5
	var leg := 2.0 * hw
	var arc := PI * r
	var x := clampf(p.x, _stadium_cx - hw, _stadium_cx + hw)
	var best := p.distance_squared_to(Vector2(x, config.assault_leg_high_y))
	var best_s := _stadium_cx + hw - x
	var d := p.distance_squared_to(Vector2(x, config.assault_leg_low_y))
	if d < best:
		best = d
		best_s = leg + arc + x - (_stadium_cx - hw)
	if p.x < _stadium_cx - hw:
		# The left end: angles from -PI/2 (top) down through -PI to -3PI/2 (bottom).
		var a := fposmod(Vector2(p.x - (_stadium_cx - hw), p.y - cy).angle() + PI / 2.0, TAU) - TAU  # in (-TAU, 0]
		d = (absf(p.distance_to(Vector2(_stadium_cx - hw, cy)) - r)) ** 2
		if d < best and a >= -PI:
			best = d
			best_s = leg - a * r
	elif p.x > _stadium_cx + hw:
		# The right end: angles from PI/2 (bottom) down through 0 to -PI/2 (top).
		var b := fposmod(Vector2(p.x - (_stadium_cx + hw), p.y - cy).angle() - PI / 2.0, TAU) - TAU  # in (-TAU, 0]
		d = (absf(p.distance_to(Vector2(_stadium_cx + hw, cy)) - r)) ** 2
		if d < best and b >= -PI:
			best = d
			best_s = 2.0 * leg + arc - b * r
	return best_s
