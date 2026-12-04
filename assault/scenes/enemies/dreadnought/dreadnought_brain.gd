## The Dreadnought's brain (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.6; Phase 12 t6 built this shell, task plan
## docs/plans/cmwxe0ee801cpqs2ygkhtpp09/3-plan.md). t7 adds the movement (the hunt on long arcs, jets, listing, crippled), t8 the weapons and the per-part gate's
## own-ordnance separation, t9 the wake (built), t10 the ram, t11 the bays; each fills the hooks below without changing their names.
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
## WEAPONS (t8, plan §2.8; task plan docs/plans/cmwxe0eef01cxqs2y4y9uilmo/3-plan.md): the root builds the eight mounts and calls `wire_mounts()`, which
## binds each to the per-part gate (`attack_gate_for`, five rules) and to the ripple and own-ordnance records. `_tick_weapons()` runs after the movement:
## engaged only, never under EMP, sight on physics frames (the rack and the tube fire past cover), in Assault only from a mount whose OWN pivot is in view,
## and broadsides held under jets or a commanded turn above `broadside_fire_turn_cap`. `crippled` / `critical` cut every live cooldown once each.
##
## Requests only (single-writer gate): this brain never writes the body's velocity or rotation.
class_name DreadnoughtBrain
extends EnemyBrain

## Append-only. IDLE / NOTICING / RETURNING: the Open Space hub idle; ENTER: the Assault entry; HUNT ... HOLD: engaged (t7, t10).
enum Phase { IDLE, NOTICING, RETURNING, ENTER, HUNT, LINE_UP, WIND_UP, CHARGE, RECOVER, HOLD }

## Test seam (rows 1-2 of plan §2.7.4, "a fixed full turn request"): anything but NONE replaces the guidance's desired heading. PORT / STARBOARD: a full turn
## that way; STRAIGHT: hold the world heading captured on the request's first tick. HOLD reads it as the thruster target the same way.
enum TurnRequest { NONE, PORT, STARBOARD, STRAIGHT }

const WAKE_SCENE: PackedScene = preload("res://assault/scenes/hazards/engine_wake/engine_wake.tscn")
const WAKE_POINT := ^"WakePoint"
const ENGINES: Array[StringName] = [&"engine_port", &"engine_starboard"]
const TRACK_HULL := &"hull"
const TRACK_ENGINES := &"engines"
const PHASE_CRITICAL := &"critical"
const PHASE_LISTING := &"listing"
const PHASE_CRIPPLED := &"crippled"
const BROADSIDE_PORT := &"broadside_port"
const BROADSIDE_STARBOARD := &"broadside_starboard"
const MISSILE_RACK := &"missile_rack"
const TORPEDO_TUBE := &"torpedo_tube"
## The four WEAPON parts, in the hull's tick order (module order: bow tube, rack, port side, starboard side).
const WEAPON_PARTS: Array[StringName] = [TORPEDO_TUBE, MISSILE_RACK, BROADSIDE_PORT, BROADSIDE_STARBOARD]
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
## True in `critical` with at least one engine (`_recompute_movement()`): the ram cycle may start.
var _ram_enabled: bool = false
## +1 port, -1 starboard, 0: the side the hull crabs toward (`listing` only).
var _drift_side: int = 0

## WEAPONS (t8, plan §2.8). The brain's own accumulated tick time: the ripple record's clock.
var _clock: float = 0.0
## Every WEAPON part's mounts in tick order (`wire_mounts()`), and each mount's part id.
var _weapon_mounts: Array[TurretMount] = []
var _mount_part: Dictionary = {}
## Broadside part id -> `_clock` at a mount of that side's last TELEGRAPH entry (gate rule 3).
var _last_telegraph: Dictionary = {}
## The Dreadnought's own fan rockets / torpedoes in flight (sets: launched by `round_fired`, erased on `expired`; gate rule 2).
var _own_rockets: Dictionary = {}
var _own_torpedoes: Dictionary = {}
## |the heading's turn this tick| / delta, rad/s (the yaw bias included): broadsides hold above `broadside_fire_turn_cap`.
var _commanded_turn_rate: float = 0.0
## Gate rule 2's turn-taking: the rack or the tube, refused for the other's ordnance, holds the turn while it asks again within `ordnance_turn_grace`.
var _turn_claim: StringName = &""
var _turn_claim_clock: float = -INF
## The product of the cooldown cuts applied so far (1.0, 0.6, 0.75 or 0.45); each cut once (`_crippled_cut`, `_critical_cut`).
var _cooldown_factor: float = 1.0
var _crippled_cut: bool = false
var _critical_cut: bool = false

## THE RAM (t10, plan §2.10). Seconds until the next LINE_UP may start (INF before `critical`; every start condition but the timer is `_ram_may_start()`).
var _ram_ready_in: float = INF
## Seconds in the current LINE_UP / WIND_UP / CHARGE / RECOVER.
var _ram_phase_time: float = 0.0
## The aim point (the player's predicted position, Assault-clamped to the dive cone) and the line the wind-up froze.
var _ram_aim_point: Vector2 = Vector2.ZERO
var _ram_line_frozen: bool = false
var _charge_dir: Vector2 = Vector2.ZERO
var _charge_point: Vector2 = Vector2.ZERO
## The charge's length (px) and where it ends (the world point `freeze position + charge_dir x length`, so a wind-up crawl never lengthens it).
var _charge_length: float = 0.0
var _charge_end: Vector2 = Vector2.ZERO
var _edge_limit: float = INF
var _ram_aborts: int = 0
var _ram_charges: int = 0
var _lane: RamLane

## THE WAKE (t9, plan §2.9). `arena_snapshot()` fields, written in `on_boss_phase()` only: `crippled` turns the wake off, `listing` overburns the live engine.
var _wake_enabled: bool = true
var _wake_radius_factor: float = 1.0
var _wake_life_factor: float = 1.0
## Engine part id -> its `WakePoint`'s world position at the last wake tick, and the distance it has travelled since its last puff (px).
var _wake_last: Dictionary = {}
var _wake_travelled: Dictionary = {}
## This ship's own puffs (spawned, not yet freed): `wake_max_live` counts these only.
var _own_wakes: Array = []  # untyped: a freed puff must stay readable
var _wakes_spawned: int = 0
var _wakes_skipped: int = 0


## Hands the brain its host, its parts and its bays (called by the root in `_ready()`).
func bind(host: Node2D, hull: ModularHull, reinforcements: BossReinforcements) -> void:
	_host = host
	_hull = hull
	_reinforcements = reinforcements
	if host != null and _lane == null:
		_lane = RamLane.new()
		_lane.name = "RamLane"
		host.add_child(_lane)


func tick(delta: float) -> void:
	if not _started:
		_start()
	var before := _heading
	_tick_movement(delta)
	_commanded_turn_rate = absf(before.angle_to(_heading)) / delta if delta > 0.0 else 0.0
	_tick_weapons(delta)
	_tick_wake()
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
		_ram_ready_in = config.ram_first_delay
	elif track == TRACK_ENGINES and phase_id == PHASE_CRIPPLED:
		_crippled_reached = true
	_recompute_movement()
	_recompute_arena()
	_set_attacks(track, phase_id)


## The last phase [param track] (`&"hull"` / `&"engines"`) entered, as this brain heard it (`&""` before the first).
func boss_phase(track: StringName) -> StringName:
	return _boss_phases.get(track, &"")


## How many WEAPON parts may be committed at once: `critical_max_concurrent_attacks` once `critical` OR `crippled` has been entered (either track; a later
## entry on the other track never lowers it), else `max_concurrent_attacks`. Read from the config, so the fixture's quiet 0 closes the gate.
func attack_cap() -> int:
	return config.critical_max_concurrent_attacks if _critical_reached or _crippled_reached else config.max_concurrent_attacks


## Every WEAPON mount's `telegraph_gate`, bound per part by `wire_mounts()` (`attack_gate_for.bind(part_id)`; `TurretMount` calls it with no argument, only
## on its TRACK -> TELEGRAPH step). The rules, in order (plan §2.8):
## 1. the ram: nothing in WIND_UP or CHARGE, no fan in LINE_UP (no own rocket into the charging hull's path; t10 drives those phases);
## 2. own-ordnance separation: the rack waits while the tube is committed or an own torpedo flies, the tube while the rack is committed or an own fan
##    rocket flies (a fan rocket's HitBox sees its own torpedo's HurtBox and detonates on it; rows 11-12 of test_dreadnought_weapons.gd). TURN-TAKING
##    (t8): the one refused here holds the turn while it keeps asking (it asks each tick it is ready; the claim survives `ordnance_turn_grace` without
##    an ask, so a moving player's brief aim loss keeps it), and the other is refused meanwhile, so the two alternate.
##    Without it, in `critical` + `crippled` (cooldowns x 0.45) the rack's 3.2 s period is shorter than its rocket's 4 s life and the tube's 4.15 s
##    shorter than the torpedo's 10 s, and whichever fired first would keep the other silent for good;
## 3. ripple: a broadside mount waits `broadside_ripple_gap` after its side's last TELEGRAPH entry (bow -> mid -> stern);
## 4. a part already committed may go on (a broadside side counts once);
## 5. else fewer than `attack_cap()` committed parts.
func attack_gate_for(part_id: StringName) -> bool:
	if phase == Phase.WIND_UP or phase == Phase.CHARGE:
		return false
	if phase == Phase.LINE_UP and part_id == MISSILE_RACK:
		return false
	if part_id == MISSILE_RACK or part_id == TORPEDO_TUBE:
		var other := TORPEDO_TUBE if part_id == MISSILE_RACK else MISSILE_RACK
		var claimed := _turn_claimed_by(other)
		if claimed or _part_committed(other) or (live_own_torpedoes() if part_id == MISSILE_RACK else live_own_rockets()) > 0:
			if not claimed:
				_turn_claim = part_id
				_turn_claim_clock = _clock
			return false
		if _turn_claim == part_id:
			_turn_claim_clock = _clock  # still the claimant until it telegraphs (a later rule may refuse it this tick)
	if _last_telegraph.has(part_id) and _clock - float(_last_telegraph[part_id]) < config.broadside_ripple_gap - CLOCK_EPS:
		return false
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


## True while the side jets burn (Open Space HUNT) and through the ram's LINE_UP (the nose comes on at the jets rate); t8 holds the broadsides then.
func jets_active() -> bool:
	return _jets_left > CLOCK_EPS or phase == Phase.LINE_UP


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
	_cancel_ram_cycle(config.ram_retry_delay)
	_scan_mounts()
	if _reinforcements != null:
		_reinforcements.tick(0.0, false)


## The Dreadnought's death started (after `suspend_ai()`; the root has powered every mount down).
func silence() -> void:
	_cancel_ram_cycle(config.ram_cooldown)
	_scan_mounts()


## A boss is never towed.
func accepts_tow() -> bool:
	return false


## §25 `movement`: phase-driven fields only (written in `on_boss_phase()`), `[speed_factor, turn_factor_port, turn_factor_starboard, yaw_bias,
## translation_enabled, thruster_turn_rate, ram_enabled]`.
func movement_snapshot() -> Array:
	return [_speed_factor, _turn_factor_port, _turn_factor_starboard, _yaw_bias, _translation, _thruster_rate, _ram_enabled]


## §25 `attacks`: phase-driven fields only, `[cooldown_factor, attack cap, broadside_ripple_gap]` (the cuts and the cap move only in `on_boss_phase()`).
func attacks_snapshot() -> Array:
	return [_cooldown_factor, attack_cap(), config.broadside_ripple_gap]


## §25 `arena`: phase-driven fields only, `[wake_enabled, wake_radius_factor, wake_life_factor]` (written in `on_boss_phase()` only).
func arena_snapshot() -> Array:
	return [_wake_enabled, _wake_radius_factor, _wake_life_factor]


## Puffs laid so far, and the spacing slots skipped (no hazard container, or `wake_max_live` of its own puffs alive).
func wakes_spawned() -> int:
	return _wakes_spawned


func wakes_skipped() -> int:
	return _wakes_skipped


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


# ── Weapons (t8, plan §2.8) ──────────────────────────────────────────────────────────────────────

## Called once by the root right after `ModularHull.build_mounts()`: every mount of each WEAPON part gets the per-part gate, reports its TELEGRAPH entries
## (the ripple record) and its launches (the own-ordnance record), all keyed by the same part id; each broadside mount's cooldown is raised to
## `broadside_cooldown_seconds` (only upward: the build-time pools stay sufficient).
func wire_mounts() -> void:
	if _hull == null:
		return
	for id in WEAPON_PARTS:
		for mount in _hull.mounts_of(id):
			mount.telegraph_gate = attack_gate_for.bind(id)
			mount.phase_changed.connect(_on_mount_phase.bind(id))
			mount.round_fired.connect(_on_round_fired.bind(id))
			if _is_broadside(id):
				mount.cooldown_seconds = maxf(mount.cooldown_seconds, config.broadside_cooldown_seconds)
			_weapon_mounts.append(mount)
			_mount_part[mount] = id


## The Dreadnought's own fan rockets in flight (launched, not yet `expired`).
func live_own_rockets() -> int:
	return _live(_own_rockets)


## The Dreadnought's own torpedoes in flight.
func live_own_torpedoes() -> int:
	return _live(_own_torpedoes)


## |the heading's turn in the last tick| / delta, rad/s: what the broadside hold compares with `broadside_fire_turn_cap`.
func commanded_turn_rate() -> float:
	return _commanded_turn_rate


## The product of the cooldown cuts applied so far.
func cooldown_factor() -> float:
	return _cooldown_factor


## The fortress's shape: not engaged or no target -> every mount scans; else each mount ticks with `can_fire` = no EMP, sight (on a physics frame; the rack
## and the tube fire past cover), in Assault its OWN pivot inside the view (the hull is 448 px long: its centre in view says nothing about the bow tube), and
## for a broadside no jets and no turn faster than `broadside_fire_turn_cap` (a telegraph then drops back to TRACK and a burst stops).
func _tick_weapons(delta: float) -> void:
	_clock += delta
	if _weapon_mounts.is_empty() or actor == null:
		return
	var target := TargetInfo.player(get_tree())
	if not (target.has_target and is_engaged()):
		for mount in _weapon_mounts:
			if is_instance_valid(mount):
				mount.scan(delta)
		return
	var sees := true
	if Engine.is_in_physics_frame():
		sees = can_see_player()
	var emp: bool = actor.emp_seconds_left() > 0.0 if actor.has_method(&"emp_seconds_left") else false
	var tree := get_tree()
	var check_view := assault and EnemyWorld.has_view_rect(tree)
	var view := EnemyWorld.view_rect(tree) if check_view else Rect2()
	var hold := jets_active() or _commanded_turn_rate > config.broadside_fire_turn_cap + CLOCK_EPS
	for mount in _weapon_mounts:
		if not is_instance_valid(mount):
			continue
		var ok := not emp and (sees or mount.fires_past_cover())
		if ok and check_view and not view.has_point(mount.global_position):
			ok = false
		if ok and hold and _is_broadside(_mount_part[mount]):
			ok = false
		mount.tick(delta, target, ok)


## `crippled` and `critical` each cut every live mount's cooldown once by their factor (0.45 together; every slot authors that as its `pool_period_factor`).
func _set_attacks(track: StringName, phase_id: StringName) -> void:
	if track == TRACK_ENGINES and phase_id == PHASE_CRIPPLED and not _crippled_cut:
		_crippled_cut = true
		_cut_cooldowns(config.crippled_cooldown_factor)
	elif track == TRACK_HULL and phase_id == PHASE_CRITICAL and not _critical_cut:
		_critical_cut = true
		_cut_cooldowns(config.critical_cooldown_factor)


func _cut_cooldowns(factor: float) -> void:
	_cooldown_factor *= factor
	if _hull == null:
		return
	for id in WEAPON_PARTS:
		var part := _hull.module(id)
		if part == null or part.is_destroyed():
			continue
		for mount in part.mounts():
			if is_instance_valid(mount):
				mount.cooldown_seconds *= factor


func _on_mount_phase(new_phase: int, part_id: StringName) -> void:
	if new_phase != TurretMount.Phase.TELEGRAPH:
		return
	if _is_broadside(part_id):
		_last_telegraph[part_id] = _clock
	elif part_id == _turn_claim:
		_turn_claim = &""  # its turn is taken


## True while [param part_id] holds gate rule 2's turn: it was refused for the other's ordnance and has asked again within `ordnance_turn_grace`
## (a claimant asks only while aimed inside its narrow cone, and a moving player's lead point jumps out of it for a few ticks).
func _turn_claimed_by(part_id: StringName) -> bool:
	return _turn_claim == part_id and _clock - _turn_claim_clock <= config.ordnance_turn_grace + CLOCK_EPS


func _on_round_fired(projectile: Node2D, part_id: StringName) -> void:
	var record: Dictionary
	if part_id == MISSILE_RACK:
		record = _own_rockets
	elif part_id == TORPEDO_TUBE:
		record = _own_torpedoes
	else:
		return
	record[projectile] = true
	var on_end := _on_own_expired.bind(projectile)
	if not projectile.is_connected(&"expired", on_end):
		projectile.connect(&"expired", on_end, CONNECT_ONE_SHOT)


func _on_own_expired(projectile: Node2D) -> void:
	_own_rockets.erase(projectile)
	_own_torpedoes.erase(projectile)


## The size of [param record] after dropping freed instances (a pool freed with the hull takes its rounds with it).
func _live(record: Dictionary) -> int:
	for key in record.keys():
		if not is_instance_valid(key):
			record.erase(key)
	return record.size()


static func _is_broadside(part_id: StringName) -> bool:
	return part_id == BROADSIDE_PORT or part_id == BROADSIDE_STARBOARD


# ── The engine wake (t9, plan §2.9) ──────────────────────────────────────────────────────────────

## The arena fields from the phases heard so far: `crippled` has no wake, `listing` overburns the live engine's.
func _recompute_arena() -> void:
	var engines: StringName = _boss_phases.get(TRACK_ENGINES, &"")
	_wake_enabled = engines != PHASE_CRIPPLED
	var listing := engines == PHASE_LISTING
	_wake_radius_factor = config.listing_wake_radius_factor if listing else 1.0
	_wake_life_factor = config.listing_wake_life_factor if listing else 1.0


## Engaged phases HUNT ... RECOVER only (never IDLE, NOTICING, RETURNING, ENTER or HOLD), each LIVE engine's `WakePoint` accumulates the distance it travels and lays
## one `EngineWake` every `wake_spacing` px. A destroyed engine stops at once; leaving the wake phases drops the tracking, so a later HUNT starts a fresh spacing.
func _tick_wake() -> void:
	if _hull == null or not _wake_enabled or phase < Phase.HUNT or phase == Phase.HOLD:
		_wake_last.clear()
		_wake_travelled.clear()
		return
	for id in ENGINES:
		var part := _hull.module(id)
		var point: Node2D = part.get_node_or_null(WAKE_POINT) as Node2D if part != null else null
		if point == null or part.is_destroyed():
			_wake_last.erase(id)
			_wake_travelled.erase(id)
			continue
		var at := point.global_position
		var travelled: float = float(_wake_travelled.get(id, 0.0))
		if _wake_last.has(id):
			travelled += at.distance_to(_wake_last[id])
		_wake_last[id] = at
		while travelled >= config.wake_spacing:
			travelled -= config.wake_spacing
			_lay_wake(at)
		_wake_travelled[id] = travelled


## One puff at [param at], deferred into the hazard container (`spawn_into`); skipped, and counted, with no container or `wake_max_live` of its own alive.
func _lay_wake(at: Vector2) -> void:
	var container := Hazards.container(get_tree())
	if container == null or _live_wakes() >= config.wake_max_live:
		_wakes_skipped += 1
		return
	var puff := WAKE_SCENE.instantiate() as EngineWake
	puff.set_owner_group(_owner_group())
	puff.set_scale_factors(_wake_radius_factor, _wake_life_factor)
	puff.spawn_into(container, at)
	_own_wakes.append(puff)
	_wakes_spawned += 1


## Own puffs not yet freed (one waiting for its deferred attach counts).
func _live_wakes() -> int:
	var live: Array = []
	for w: Variant in _own_wakes:
		if is_instance_valid(w) and not w.is_queued_for_deletion():
			live.append(w)
	_own_wakes = live
	return live.size()


func _owner_group() -> StringName:
	if _host != null and _host.has_method(&"owner_group"):
		return _host.call(&"owner_group")
	return &""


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
	_ram_enabled = _critical_reached and engines != PHASE_CRIPPLED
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
	anchor_idle = new_anchor_idle(patrol_anchor, config.perceive_radius, config.lose_radius, config.notice_time, config.idle_radius)


func _tick_movement(delta: float) -> void:
	if actor == null or mover == null:
		return
	var target := TargetInfo.player(get_tree())
	var pos := actor.global_position
	_side_switch_left -= delta
	_jets_left -= delta
	_jets_cooldown_left -= delta
	_ram_ready_in -= delta
	_update_phase(delta, target, pos)
	if turn_request != _last_request:
		_last_request = turn_request
		_straight_heading = _heading
	if phase == Phase.LINE_UP or phase == Phase.WIND_UP or phase == Phase.CHARGE:
		_tick_ram(delta, target, pos)
		return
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
		Phase.RECOVER:
			desired = _hunt_desired(target, pos)
			speed = _hunt_speed() * config.ram_recover_speed_factor
			if assault and desired != Vector2.ZERO:
				# The world rect is binding in Assault: the hull turns back before it moves back, so the swing never carries it past the charge's edge limit.
				speed *= maxf(_heading.dot(desired.normalized()), 0.0)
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
	_request_motion(pos, speed)


## Along the heading at [param speed], plus the listing hull's crab toward its dead side; faces along the heading.
func _request_motion(pos: Vector2, speed: float) -> void:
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
	if phase == Phase.RECOVER:
		_ram_phase_time += delta
		if _ram_phase_time >= config.ram_recover_seconds - CLOCK_EPS:
			phase = Phase.HUNT
			_ram_ready_in = config.ram_cooldown
	elif phase == Phase.HUNT and _ram_may_start(target):
		_begin_line_up(pos)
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
	_cancel_ram_cycle(config.ram_cooldown)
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


# ── The critical ram (t10, plan §2.10) ───────────────────────────────────────────────────────────
# HUNT -> LINE_UP (the nose comes on at the side rates x `jets_turn_factor`) -> WIND_UP (a lane from the bow, the line freezes) -> CHARGE (a `mover.boost` along
# the frozen nose) -> RECOVER (the punish window) -> HUNT. The charge always runs along the NOSE: it never follows an aim the nose is not on.

## Seconds until the next LINE_UP may start (INF before `critical`).
func ram_ready_in() -> float:
	return _ram_ready_in


## LINE_UPs that ran out of `ram_line_up_cap` not aimed and went back to HUNT.
func ram_aborts() -> int:
	return _ram_aborts


## Charges begun (a boost started).
func ram_charges() -> int:
	return _ram_charges


## The frozen charge line (zero before the first freeze): direction, the aim's projection onto it, its length (px) and the Assault edge limit (INF in Open Space).
func charge_dir() -> Vector2:
	return _charge_dir


func charge_point() -> Vector2:
	return _charge_point


func charge_length() -> float:
	return _charge_length


func edge_limit() -> float:
	return _edge_limit


## The aim (the player's predicted position, Assault-clamped to the dive cone) as of the last LINE_UP / WIND_UP tracking tick.
func ram_aim_point() -> Vector2:
	return _ram_aim_point


func ram_line_frozen() -> bool:
	return _ram_line_frozen


func ram_lane() -> RamLane:
	return _lane


func _ram_active() -> bool:
	return phase == Phase.LINE_UP or phase == Phase.WIND_UP or phase == Phase.CHARGE


## Every start condition (§2.10): enabled (critical, an engine alive), its timer, a target, no own fan rocket live and the rack not mid-charge (that
## rocket would fly through LINE_UP into the hull's path).
func _ram_may_start(target: TargetInfo) -> bool:
	return _ram_enabled and _translation and target.has_target and _ram_ready_in <= CLOCK_EPS \
			and live_own_rockets() == 0 and not _part_committed(MISSILE_RACK)


func _begin_line_up(pos: Vector2) -> void:
	phase = Phase.LINE_UP
	_ram_phase_time = 0.0
	_ram_line_frozen = false
	_jets_left = 0.0
	_jets_trigger_time = 0.0
	_ram_aim_point = pos + _heading * 1000.0


## The LINE_UP / WIND_UP turn rates, rad/s: the current side rates x `jets_turn_factor`, the listing yaw bias folded into them (no separate bias turn, so the
## measured rate toward each side is exactly `omega_side x jets_turn_factor`).
func _ram_turn_rates() -> Vector2:
	var rate := config.assault_turn_rate if assault else config.turn_rate
	var port := maxf(rate * _turn_factor_port - _yaw_bias, 0.0)
	var starboard := maxf(rate * _turn_factor_starboard + _yaw_bias, 0.0)
	return Vector2(port, starboard) * config.jets_turn_factor


func _tick_ram(delta: float, target: TargetInfo, pos: Vector2) -> void:
	_ram_phase_time += delta
	match phase:
		Phase.LINE_UP:
			_tick_line_up(delta, target, pos)
		Phase.WIND_UP:
			_tick_wind_up(delta, target, pos)
		Phase.CHARGE:
			_tick_charge(pos)


func _tick_line_up(delta: float, target: TargetInfo, pos: Vector2) -> void:
	if target.has_target:
		_update_ram_aim(target, pos)
	var rates := _ram_turn_rates()
	_heading = turn_asym(_heading, _ram_aim_point - pos, rates.x, rates.y, delta)
	_request_motion(pos, _hunt_speed() * config.ram_line_up_speed_factor)
	var to_aim := _ram_aim_point - pos
	if to_aim.length_squared() > 1.0 and absf(_heading.angle_to(to_aim)) <= deg_to_rad(config.ram_aim_tolerance_deg):
		_begin_wind_up(pos)
	elif _ram_phase_time >= config.ram_line_up_cap - CLOCK_EPS:
		phase = Phase.HUNT
		_ram_aborts += 1
		_ram_ready_in = config.ram_retry_delay


func _begin_wind_up(pos: Vector2) -> void:
	phase = Phase.WIND_UP
	_ram_phase_time = 0.0
	_ram_line_frozen = false
	_set_engine_lights(StateLight.State.CHARGING)
	_plan_charge(pos, _heading)


func _tick_wind_up(delta: float, target: TargetInfo, pos: Vector2) -> void:
	if not _ram_line_frozen:
		if target.has_target:
			_update_ram_aim(target, pos)
		var rates := _ram_turn_rates()
		_heading = turn_asym(_heading, _ram_aim_point - pos, rates.x, rates.y, delta)
		if _ram_phase_time >= config.ram_wind_up_seconds * config.ram_track_fraction - CLOCK_EPS:
			_freeze_line(pos)
		else:
			_plan_charge(pos, _heading)
	_request_motion(pos, _hunt_speed() * config.ram_wind_up_speed_factor)
	if _ram_phase_time >= config.ram_wind_up_seconds - CLOCK_EPS:
		_begin_charge(pos, delta)


## The line freezes: `charge_dir` is the heading at this tick (Assault: clamped into the dive cone, which moves it by at most `ram_aim_tolerance_deg`; the
## heading snaps onto it, so the nose and the line agree through the rest of the wind-up).
func _freeze_line(pos: Vector2) -> void:
	var dir := _heading
	if assault:
		var limit := deg_to_rad(config.assault_ram_max_from_vertical)
		dir = Vector2.DOWN.rotated(clampf(Vector2.DOWN.angle_to(dir), -limit, limit))
		_heading = dir
	_ram_line_frozen = true
	_plan_charge(pos, dir)


## Fills the charge fields for a charge from [param pos] along [param dir] and shows the lane: `charge_point` = the aim's projection onto the line,
## length = min(distance + overshoot, `ram_speed` x `ram_max_time`, the Assault edge limit).
func _plan_charge(pos: Vector2, dir: Vector2) -> void:
	_charge_dir = dir
	var along := maxf((_ram_aim_point - pos).dot(dir), 0.0)
	_charge_point = pos + dir * along
	_edge_limit = _edge_limit_for(pos, dir) if assault else INF
	var overshoot := config.assault_ram_overshoot if assault else config.ram_overshoot
	_charge_length = minf(minf(along + overshoot, config.ram_speed * config.ram_max_time), _edge_limit)
	_charge_end = pos + dir * _charge_length
	if _lane != null:
		var size := _hull_size()
		_lane.show_lane(size.x, _charge_length, size.y * 0.5)


func _begin_charge(pos: Vector2, delta: float) -> void:
	phase = Phase.CHARGE
	_ram_phase_time = 0.0
	_ram_charges += 1
	var remaining := maxf((_charge_end - pos).dot(_charge_dir), 0.0)
	# Whole ticks only: the mover runs a boost while its clock is still positive, so a plain remaining / speed would carry the bow up to one tick (9 px) past the
	# edge limit. n ticks = floor(remaining / (speed x delta)), held for (n - 0.5) ticks.
	var ticks := floorf(remaining / (config.ram_speed * delta)) if delta > 0.0 else 0.0
	mover.boost(_charge_dir, config.ram_speed, maxf(ticks - 0.5, 0.0) * delta)
	_set_engine_lights(StateLight.State.COMMIT)
	_set_contact_damage(config.ram_damage)


func _tick_charge(pos: Vector2) -> void:
	_heading = _charge_dir
	mover.face_toward(pos + _charge_dir * FACE_REACH)
	if mover.is_boosting():
		return
	phase = Phase.RECOVER
	_ram_phase_time = 0.0
	_set_contact_damage(config.collision_damage)
	_set_engine_lights(StateLight.State.OFF)
	if _lane != null:
		_lane.hide_lane()


func _update_ram_aim(target: TargetInfo, pos: Vector2) -> void:
	var lead := Steering.clamped_lead_time(pos.distance_to(target.position), config.ram_speed, config.ram_lead_min, config.ram_lead_max)
	var aim := target.predicted_position(lead)
	if assault:
		var to := aim - pos
		var limit := deg_to_rad(config.assault_ram_max_from_vertical)
		aim = pos + Vector2.DOWN.rotated(clampf(Vector2.DOWN.angle_to(to), -limit, limit)) * to.length()
	_ram_aim_point = aim


## How far along [param dir] the hull centre can go from [param pos] before the hull would pass the `projectile_world_rect()` shrunk by `assault_ram_edge_margin`.
## The test is against the hull's BOUNDING CIRCLE (its half-diagonal), not the corners of the rectangle oriented on [param dir]: the hull turns in place in RECOVER
## (the corners swing out to the half-diagonal, 23 px past a straight-down hull's 224), and the plan's 16 px margin alone would let that swing out of the rect.
## The corner test of plan §2.10 is the special case, so the bow still stops at least the margin inside. INF without a rect.
func _edge_limit_for(pos: Vector2, dir: Vector2) -> float:
	var tree := get_tree()
	if not EnemyWorld.has_projectile_world_rect(tree):
		return INF
	var rect := EnemyWorld.projectile_world_rect(tree).grow(-config.assault_ram_edge_margin)
	var reach := _hull_size().length() * 0.5
	var best := INF
	if dir.x > CLOCK_EPS:
		best = minf(best, (rect.end.x - reach - pos.x) / dir.x)
	elif dir.x < -CLOCK_EPS:
		best = minf(best, (rect.position.x + reach - pos.x) / dir.x)
	if dir.y > CLOCK_EPS:
		best = minf(best, (rect.end.y - reach - pos.y) / dir.y)
	elif dir.y < -CLOCK_EPS:
		best = minf(best, (rect.position.y + reach - pos.y) / dir.y)
	return maxf(best, 0.0)


func _hull_size() -> Vector2:
	if _host != null and _host.has_method(&"hull_size"):
		return _host.call(&"hull_size")
	return Vector2(208.0, 448.0)


## Ends whatever the cycle left running: the boost, the lane, the engine lights and the 35-damage contact box. An EMP, the death, the loss of both engines
## (HOLD) and a hand-off back to HUNT all come through here; [param cooldown] is the timer a cycle cancelled mid-way waits out.
func _cancel_ram_cycle(cooldown: float) -> void:
	if phase == Phase.CHARGE and mover != null and mover.is_boosting():
		mover.boost(Vector2.DOWN, 0.0, 0.0)
	_set_contact_damage(config.collision_damage)
	if _lane != null:
		_lane.hide_lane()
	if _ram_active() or phase == Phase.RECOVER:
		_set_engine_lights(StateLight.State.OFF)
		phase = Phase.HUNT
		_ram_ready_in = cooldown


func _set_contact_damage(value: int) -> void:
	var box := actor.get(&"contact_hit_box") as HitBox if actor != null else null
	if box != null:
		box.damage = value


func _set_engine_lights(state: int) -> void:
	if _hull == null:
		return
	for id in ENGINES:
		var part := _hull.module(id)
		if part == null or part.is_destroyed():
			continue
		var light := part.get_node_or_null(^"Light") as StateLight
		if light != null:
			light.set_state(state)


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
