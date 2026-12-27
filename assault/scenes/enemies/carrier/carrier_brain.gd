## The Carrier's brain (docs/plans/cmug23oo90029m52wae4clve0/3-plan.md §2.6.3; Phase 10 t6, task plan docs/plans/cmwafsrb700afqs2yd3qqvvrb/3-plan.md).
## "A carrier does not chase the player; it controls space" (IDEAS §6.11). HANGARS (t8, §2.8): the brain ticks its `CarrierHangars` after the weapons
## (the schedule runs in Assault from the hull centre's first tick in the view, in Open Space while fighting) and PANIC entry deploys every live one, doors first.
##
## WEAPONS (t7, §2.7; task plan docs/plans/cmwafsrb900ajqs2yb5jcl5ij/3-plan.md). Every tick, after the movement: the side batteries and the bow cannon
## (each limited by its own traverse: a dead battery leaves its side safe), the missile bank (held until the core opens, only beyond `missile_min_range`), the stern
## gun (held until the core opens, Phase 18 t7: it answers a player parked behind) and the anti-approach
## ring this brain owns and ticks (`pulse_trigger_range`, `pulse_cooldown` from each start). In Assault nothing fires with the hull centre outside the
## view. PANIC entry deploys the hangars once more (doors first); the hull light strobes and the core light flashes red. An EMP or a suspension (a route, Phase 15 t17) silences every weapon at once (the ring ends).
##
## THE SIDE BEAM (Phase 18 t6, docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.6; task plan docs/plans/cmy1juvpu01pkpk2xo1qwdpm2/3-plan.md). From `underway`
## on, one `EnemyBeam` per gun part burns out of that part's flank, never both at once, every `side_beam_period` from start to start; a beam that may not start
## waits, due. The hull is its aim: while one warns or is lit `_face_broadside()` lays its LINE on the player, and while it is lit the turn rate is capped
## (`side_beam_turn_cap`) so its tip never outruns them. It ends with its gun, an EMP, a suspension and the ship, its fade finished on the spot.
## THE ANSWER (Phase 20 t8, `side_beam_answer`: Very Hard; Open Space). A player on the other side when a lit beam goes out is remembered (`_watch_crossing()`),
## and that side's beam starts as soon as it may, while they stay there: the clock is not touched, so crossing back changes nothing. An ordinary beam that comes due
## first starts instead. One answer per ordinary beam. Dropped with the beams, during a ram, out of a fight and with its gun.
## THE ATTACK GATE (`attack_gate_for()`, every mount's `telegraph_gate`, bound per part): at most `max_concurrent_attacks` mounts and beams commit at once, and a
## battery never charges under its own side's beam nor takes the slot that beam is waiting for.
##
## THE RAM (Phase 18 t10, §2.10; task plan docs/plans/cmy1juvq601q0pk2xbat7tq2b/3-plan.md). In `overload`, in Open Space, with a live engine. `RamCycle` (`global/boss/ram_cycle.gd`)
## owns the aim, the freeze, the lane, the boost and the contact damage; this brain owns when it starts, the turning, the leash and `phase` (`_on_ram_step()`).
##   DUE      (`_ram_is_due()`): it could really be flown now, its clock at 0. It then waits for one side beam, one bank salvo and one pulse ring at most, because no new one starts
##            while it is due (`_ram_holds()`), and beams and rings stay held to the end of RECOVER, the player's moment at the core.
##   STILL    the hull stands still in every step but the charge (`mover.halt()`): the frozen lane must not slide, and at `braking` 40 a 560 px/s charge would coast 3.9 km.
##   LEASHED  the charge ends on the leash circle (`_leash_limit()`), and the retreat between rams stops short of it: from `overload` on the hull never leaves it.
##
## THE BOSS LADDER (Phase 18 t5, docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.5; `Carrier`'s `PhaseDriver`: `screen` / `underway` / `core_exposed` / `overload`) is not the
## movement `Phase` below. The root calls `on_boss_phase(id)` inside the hit that enters a rung; it only writes numbers and flags (battery factor, pulse factor, the
## bank and the stern gun armed (`weapon_armed()`), the slow screen, the deployment ordered), so it also works on a suspended brain (a route) and inside an EMP window.
##
## Phases (append-only):
##   CRUISE     Open Space hub idle: a slow orbit round `patrol_anchor` (`AnchorIdle`), until the player comes within `perceive_radius`.
##   SCREEN     Open Space, engaged: hold the player in the `screen_range_min .. screen_range_max` band (close only from beyond it, open only from inside
##              it), never more than `leash_radius` from the anchor; a live battery side turned to the player. In the ladder's `screen` rung at
##              `screen_speed_factor` of its speed while the player is inside `screen_range_max`; from beyond the band it closes at full speed.
##   PANIC      the core is exposed. Open Space: back away to the far side of the anchor from the player, on the leash circle (the leash wins). Assault:
##              the crossing, unchanged. Entered on the tick after exposure, from any phase, for good (the RAM_* phases are excursions from it). In `overload` its
##              retreat point lies a stopping distance inside the circle, and with no engine left it stays put.
##   CROSS      Assault: a constant `assault_cross_speed` straight down, nose-down and never rotated, swaying at most `assault_sway_leash` px either side
##              of its spawn x to keep the player in a live battery's arc. The root frees it below the projectile rect.
##   IDLE       Open Space, engaged, no player in the tree: stop (t6 D4).
##   NOTICING / RETURNING  the hub idle's beat before SCREEN and its way home.
##   RAM_LINE_UP / RAM_WIND_UP / RAM_CHARGE / RAM_RECOVER  Open Space, `overload`: the steps of `RamCycle` (THE RAM above). RECOVER turns a side to the player.
##
## HAZARDS (Phase 19 t7, docs/plans/cmug2tp2h00abm52wh93kw10d/3-plan.md §2.7). `_apply_hazard_profile()` is the one writer of the mover's three hazard fields.
## Open Space: the config's resistance and avoidance, but no avoidance within `STATION_KEEP` of a fixed destination (the PANIC retreat point, the anchor when
## RETURNING), so the hull settles there beside a wreck; and in every phase but the ram's `_push_out()` drives it out of a gravity well, which would otherwise
## keep it (it stands still inside its range band, and its half speed loses to the pull). With no engine left it cannot: that is the reward. While the ram is
## armed and an engine lives the hull feels no pull and steers round nothing (no detour may carry it over the leash circle). Assault: resistance 1.0 and
## avoidance 0, so the crossing stays 90 px/s.
##
## MODULE DEATH CHANGES MOVEMENT. With one engine lost the turn rate halves (`one_engine_turn`) and the Open Space speed drops (`one_engine_speed`), and the
## hull LISTS: while it holds a heading it sags toward the dead side at `list_rate` until it is `list_hold_deg` off, then turns back at the scaled rate
## (t6 D3). With both lost: `no_engine_turn` / `no_engine_speed`, no list (the thrust is gone on both sides alike). The mover limits are keyed by the
## MODE, never the phase: in Assault the crossing's limits (`assault_max_speed`, acceleration / braking 0, avoidance 0, resistance 1.0) hold in every phase.
##
## EMP. Open Space keeps the Phase 9 halt. In Assault `on_emp_started()` / `on_emp_refreshed()` commit `mover.boost(DOWN, assault_cross_speed, window)`,
## so the hull keeps descending while the brain (weapons, hangars) is frozen.
##
## Requests only (single-writer gate): `arrive`, `orbit`, `request_velocity`, `face_toward`, `boost`, and limit writes on the mover.
class_name CarrierBrain
extends EnemyBrain

## Append-only.
enum Phase { CRUISE, SCREEN, PANIC, CROSS, IDLE, NOTICING, RETURNING, RAM_LINE_UP, RAM_WIND_UP, RAM_CHARGE, RAM_RECOVER }

## Emitted on every transition, with the phase entered.
signal phase_changed(new_phase: int)

## The ladder's rungs (`BossPhase.phase_id` in carrier.tscn), as `on_boss_phase()` gets them.
const SCREEN_RUNG := &"screen"
const UNDERWAY := &"underway"
const CORE_EXPOSED := &"core_exposed"
const OVERLOAD := &"overload"
const GUN_PORT := &"gun_port"
const GUN_STARBOARD := &"gun_starboard"
## The gate's ids of the hull systems.
const BOW := &"bow"
const DORSAL := &"dorsal"
const STERN := &"stern"
const ENGINE_PORT := &"engine_port"
const ENGINE_STARBOARD := &"engine_starboard"
## How far ahead of the hull the facing point is placed (px): only its direction matters.
const FACE_REACH := 100.0
## The list's correction ends once the heading is this close to the wanted one (rad).
const LIST_SETTLED := 0.01
## Half the side batteries' 150 degree traverse (§2.7): the fallback of `_battery_half_deg()`, which reads a live battery mount (t7). The sway aims a
## margin inside it.
const SWAY_ARC_HALF_DEG := 75.0
const SWAY_ARC_MARGIN_DEG := 10.0
## The sway's proportional gain (1/s): `gain · dt` < 1, so x approaches its target without overshoot.
const SWAY_GAIN := 4.0
## `idle_phase_offset` is drawn from ±this (rad).
const MAX_IDLE_PHASE_OFFSET := 0.35
## PANIC strobe period of the hull and core lights (s): lit for the first half, dark for the second.
const PANIC_STROBE := 0.25
## The project clock rule: a countdown is over at <= this.
const CLOCK_EPS := 1e-6
## Within this of a fixed destination (px) the mover steers round nothing: a hull that avoided there would circle a wreck beside its station for good.
const STATION_KEEP := 250.0
## `RamCycle.Step` -> the movement phase that mirrors it.
const RAM_PHASES := {
	RamCycle.Step.IDLE: Phase.PANIC,
	RamCycle.Step.LINE_UP: Phase.RAM_LINE_UP,
	RamCycle.Step.WIND_UP: Phase.RAM_WIND_UP,
	RamCycle.Step.CHARGE: Phase.RAM_CHARGE,
	RamCycle.Step.RECOVER: Phase.RAM_RECOVER,
}

## Set by `carrier.gd` before the first tick. A fresh default keeps a bare brain steppable.
var config: CarrierConfig = CarrierConfig.new()
var phase: Phase = Phase.CRUISE
## Test seam: an Open Space carrier starts screening, skipping the hub idle. Assault ignores it.
var start_engaged: bool = false
## The leash and idle centre. `Vector2.INF` (unset): `_start()` defaults it to the spawn position.
var patrol_anchor: Vector2 = Vector2.INF
## True in Assault (an arena exists), fixed in `_start()`; read by the root.
var assault: bool = false
## Open Space hub idle only; null otherwise.
var anchor_idle: AnchorIdle
var idle_phase_offset: float = 0.0
## Live ENGINE parts, counted from the hull's `module_destroyed`.
var engines_alive: int = 2

var _hull: ModularHull
var _started: bool = false
var _phase_time: float = 0.0
## Assault: the spawn x the sway is leashed to (after the root's world anchoring).
var _anchor_x: float = 0.0
## The list's correction flag (one engine lost).
var _correcting: bool = false
## Which engine died when exactly one is lost: +1 / -1 rotation sign toward the dead side, 0 otherwise.
var _list_sign: float = 0.0
var _engine_port_dead: bool = false
var _engine_starboard_dead: bool = false
## Weapons (t7), handed over by the root in `bind_weapons()`.
var _bow: TurretMount
var _bank: TurretMount
var _stern: TurretMount
var _ring: EnergyRing
## Seconds until the pulse may start again; counts down every tick from the last `start()`.
var _pulse_left: float = 0.0
var _panic_applied: bool = false
## What the ladder set (`on_boss_phase()`).
var _screen_slow: bool = false
var _battery_factor: float = 1.0
var _pulse_factor: float = 1.0
var _bank_armed: bool = false
var _stern_armed: bool = false
var _deploy_ordered: bool = false
## Side battery mount -> its own `cooldown_seconds` (difficulty included), which the ladder's factors multiply.
var _battery_cooldowns: Dictionary = {}
## Gun part id -> its `EnemyBeam`, port first, handed over by the root in `bind_side_beams()`.
var _beams: Dictionary = {}
## Set by `underway`. The clock runs from then, while fighting; at 0 the beam is due and waits.
var _beam_armed: bool = false
var _beam_left: float = 0.0
## The gun whose due beam only its own battery or the cap held back this tick: that battery may not charge first.
var _beam_waiting: StringName = &""
## The answer: the gun on the side the player crossed to (`&""` = none) ...
var _answer_side: StringName = &""
## ... and whether the last beam was an ordinary one, so that an answer never earns another.
var _answer_earned: bool = false
var _light: StateLight
var _core_light: StateLight
## Each mount's last `can_fire`, for the light.
var _can_fire: Dictionary = {}
## The hangars (t8), handed over by the root in `bind_hangars()`.
var _hangars: CarrierHangars
## The ram, handed over by the root in `bind_ram()`.
var _ram: RamCycle
## Set by `overload`. The clock runs from then, outside a cycle; at 0 the ram waits until it is due.
var _ram_armed: bool = false
var _ram_left: float = 0.0
## This tick's `_ram_is_due()`, for the weapons (ticked after the movement) and the gate.
var _ram_due: bool = false
## This tick's destination is fixed and within `STATION_KEEP`.
var _keeping_station: bool = false
## Assault: true from the hull centre's first tick inside the view (the hangar schedule's clock runs from then).
var _view_entered: bool = false


## Hands the brain its parts (called by the root in `_ready()`).
func bind_hull(hull: ModularHull) -> void:
	_hull = hull
	_engine_port_dead = _part_dead(ENGINE_PORT)
	_engine_starboard_dead = _part_dead(ENGINE_STARBOARD)
	_recount_engines()
	if not hull.module_destroyed.is_connected(_on_module_destroyed):
		hull.module_destroyed.connect(_on_module_destroyed)


func tick(delta: float) -> void:
	if not _started:
		_start()
	_phase_time += delta
	if not _panicking() and _core_exposed():
		enter_phase(Phase.PANIC)
	var target := TargetInfo.player(get_tree())
	if assault:
		_tick_cross(target)
	else:
		if anchor_idle != null and not _panicking():
			_tick_anchor_idle(delta, target)
		_set_cruise_speed(false)
		_keeping_station = false
		_tick_ram_clock(delta, target)
		match phase:
			Phase.CRUISE: _tick_cruise()
			Phase.NOTICING: _tick_noticing(target)
			Phase.RETURNING: _tick_returning()
			Phase.SCREEN, Phase.IDLE: _tick_screen(delta, target)
			Phase.PANIC: _tick_panic(delta, target)
			Phase.RAM_LINE_UP, Phase.RAM_WIND_UP, Phase.RAM_CHARGE, Phase.RAM_RECOVER: _tick_ram(delta, target)
		_apply_hazard_profile()
		if phase < Phase.RAM_LINE_UP:  # the ram's steps come last
			_push_out()
	_tick_weapons(delta, target)
	_read_comms()
	_tick_hangars(delta, target)


## A rung of the ladder was entered (the root, inside the damage callback): numbers and flags only, so it is safe while suspended or EMP'd. The movement side
## of `core_exposed` (PANIC) and the ordered deployment follow on the next tick.
func on_boss_phase(phase_id: StringName) -> void:
	match phase_id:
		SCREEN_RUNG:
			_screen_slow = true
		UNDERWAY:
			_screen_slow = false
			_set_battery_factor(config.underway_battery_factor)
			_beam_armed = true
			_beam_left = config.side_beam_first_delay
		CORE_EXPOSED:
			_set_battery_factor(config.panic_battery_factor)
			_pulse_factor = config.panic_pulse_factor
			_bank_armed = true
			_stern_armed = true
			_deploy_ordered = true
		OVERLOAD:
			_ram_armed = true
			_ram_left = config.ram_first_delay
			_apply_hazard_profile()


## `phase_snapshot()`'s parts. [param moves]: false where no rung changes the movement (the crossing, a route).
func movement_snapshot(moves: bool) -> Array:
	if not moves:
		return [1.0, Phase.CROSS, false]
	return [config.screen_speed_factor if _screen_slow else 1.0, Phase.PANIC if _deploy_ordered else Phase.SCREEN, _ram_armed]


## [param autonomous]: false on a route, where only a cue lights a beam.
func attacks_snapshot(autonomous: bool) -> Array:
	return [_battery_factor, _bank_armed, _beam_armed and autonomous, _stern_armed]


## False for the bank (`dorsal`) and the stern gun until `core_exposed`, true for every other weapon. Set by the rung even while the brain is
## suspended: a route's `missiles` / `stern_gun` cues ask it.
func weapon_armed(id: StringName) -> bool:
	match id:
		DORSAL:
			return _bank_armed
		STERN:
			return _stern_armed
	return true


func pulse_factor() -> float:
	return _pulse_factor


## True once `core_exposed` ordered the emergency launch (PANIC's first tick carries it out; a suspended brain never does).
func is_deploy_ordered() -> bool:
	return _deploy_ordered


## Of the mounts' own cooldowns, never of the previous rung's.
func _set_battery_factor(factor: float) -> void:
	_battery_factor = factor
	for mount: TurretMount in _battery_cooldowns:
		mount.cooldown_seconds = _battery_cooldowns[mount] * factor


func comms_kind() -> StringName:
	return &"carrier"


## Test seam and the one place a transition happens, the ram's steps aside (`_on_ram_step()`).
func enter_phase(p: Phase) -> void:
	if not _started:
		_start()
	phase = p
	_phase_time = 0.0
	if p == Phase.PANIC:
		anchor_idle = null
		post(SquadComms.Type.RETREAT, actor.global_position)
		_on_panic_entered()
	phase_changed.emit(p)


## Every weapon goes quiet at once (a shown telegraph never lands, the ring ends: the brain is not ticked for the window, so a live ring would hang
## frozen); then Open Space keeps the Phase 9 halt and Assault the crossing for the whole window.
func on_emp_started() -> void:
	cancel_ram()
	_silence_weapons()
	_boost_through_emp()


## `Carrier.apply_emp()`: a later EMP extended the running window.
func on_emp_refreshed() -> void:
	_boost_through_emp()


func on_suspended() -> void:
	anchor_idle = null
	cancel_ram()
	_silence_weapons()


## A capital ship is never towed, in any phase.
func accepts_tow() -> bool:
	return false


## 1 / `one_engine_turn` / `no_engine_turn` with 2 / 1 / 0 engines.
func turn_factor() -> float:
	return [config.no_engine_turn, config.one_engine_turn, 1.0][clampi(engines_alive, 0, 2)]


## 1 / `one_engine_speed` / `no_engine_speed` (Open Space only).
func speed_factor() -> float:
	return [config.no_engine_speed, config.one_engine_speed, 1.0][clampi(engines_alive, 0, 2)]


## 1 / `one_engine_sway` / `no_engine_sway` (Assault).
func sway_factor() -> float:
	return [config.no_engine_sway, config.one_engine_sway, 1.0][clampi(engines_alive, 0, 2)]


## Assault: the sway's leash centre.
func anchor_x() -> float:
	return _anchor_x


## The unit direction the nose should point along with the player along unit [param bearing] (hull -> player): the nearer live battery side turned
## to it (port is the nose turned -90 degrees: it faces `bearing` when the nose is `bearing` turned +90 degrees, the Gunship's mapping); a tie picks
## port; no live battery: the bow to the player.
func desired_nose(bearing: Vector2) -> Vector2:
	var nose := _nose()
	var best := bearing
	var best_err := INF
	if _part_live(GUN_PORT):
		best = bearing.rotated(PI / 2.0)
		best_err = absf(nose.angle_to(best))
	if _part_live(GUN_STARBOARD):
		var starboard := bearing.rotated(-PI / 2.0)
		if absf(nose.angle_to(starboard)) < best_err:
			best = starboard
	return best


func _start() -> void:
	_started = true
	assault = EnemyWorld.arena(get_tree()) != null
	if _hangars != null:
		_hangars.assault = assault
	if not patrol_anchor.is_finite():
		patrol_anchor = actor.global_position
	_apply_limits()
	if assault:
		_anchor_x = actor.global_position.x
		phase = Phase.CROSS
		phase_changed.emit(phase)
		return
	if start_engaged:
		enter_phase(Phase.SCREEN)
		return
	anchor_idle = new_anchor_idle(patrol_anchor, config.perceive_radius, config.lose_radius, config.notice_time, config.idle_radius)
	idle_phase_offset = rng.randf_range(-MAX_IDLE_PHASE_OFFSET, MAX_IDLE_PHASE_OFFSET)
	enter_phase(Phase.CRUISE)


## The mover limits, keyed by the mode: Assault holds the crossing's in every phase; Open Space scales the speed with the engines. The turn rate always
## follows the engines.
func _apply_limits() -> void:
	if mover == null:
		return
	_apply_turn_rate()
	if assault:
		mover.max_speed = config.assault_max_speed
		mover.acceleration = 0.0
		mover.braking = 0.0
	else:
		_set_cruise_speed(false)
	_apply_hazard_profile()


## The one writer of the mover's three hazard fields (header, HAZARDS).
func _apply_hazard_profile() -> void:
	if mover == null:
		return
	var braced := _leash_bound()
	mover.hazard_resistance = 1.0 if assault or braced else config.hazard_resistance
	mover.hazard_avoidance = 0.0 if assault or braced or _keeping_station else config.hazard_avoidance
	mover.hazard_margin = config.hazard_margin


## The overloaded engines drag the hull through every pull and detour, so that it never leaves its leash circle: the ram armed and an engine alive.
func _leash_bound() -> bool:
	return _ram_armed and engines_alive > 0


## A fixed destination this tick: inside `STATION_KEEP` of it, no avoidance.
func _head_for(point: Vector2, speed: float) -> void:
	_keeping_station = actor.global_position.distance_to(point) <= STATION_KEEP
	mover.arrive(point, speed)


## Out of a well at the engines' whole speed (not the `screen` rung's half), in place of the phase's own request; the facing stays. Nothing in a mode or a
## state that feels no pull.
func _push_out() -> void:
	if Hazards.count() == 0 or mover.hazard_resistance >= 1.0:
		return
	var pull := Hazards.accel_at(actor.global_position)
	if pull == Vector2.ZERO:
		return
	_set_cruise_speed(false)
	mover.request_velocity(-pull.normalized() * mover.max_speed)


## The engines' turn rate, `overload_turn_factor` times that while a ram takes aim, held to `side_beam_turn_cap` while a beam is lit (never both).
func _apply_turn_rate() -> void:
	if mover == null:
		return
	var aiming := phase == Phase.RAM_LINE_UP or phase == Phase.RAM_WIND_UP
	var rate := _ram_turn_rate() if aiming else config.max_turn_rate * turn_factor()
	for beam: EnemyBeam in _beams.values():
		if beam.phase() == EnemyBeam.Phase.ACTIVE:
			rate = minf(rate, config.side_beam_turn_cap)
	mover.max_turn_rate = rate


## The Open Space cap, engines counted; [param slow]: the ladder's `screen` rung with the player inside the band.
func _set_cruise_speed(slow: bool) -> void:
	mover.max_speed = config.max_speed * speed_factor() * (config.screen_speed_factor if slow else 1.0)


func _on_module_destroyed(part: EnemyModule) -> void:
	if _beams.has(part.module_id):
		_end_beam(_beams[part.module_id])
		_apply_turn_rate()
	if part.role != EnemyModule.Role.ENGINE:
		return
	if part.module_id == ENGINE_PORT:
		_engine_port_dead = true
	elif part.module_id == ENGINE_STARBOARD:
		_engine_starboard_dead = true
	_recount_engines()
	if engines_alive == 0:
		cancel_ram()
	if _started:
		_apply_limits()


func _recount_engines() -> void:
	engines_alive = (0 if _engine_port_dead else 1) + (0 if _engine_starboard_dead else 1)
	if engines_alive == 1:
		_list_sign = -1.0 if _engine_port_dead else 1.0
	else:
		_list_sign = 0.0
	_correcting = false
	_apply_hazard_profile()


func _core_exposed() -> bool:
	return actor != null and actor.has_method(&"is_core_exposed") and actor.is_core_exposed()


func _part_live(id: StringName) -> bool:
	if _hull == null:
		return false
	var part := _hull.module(id)
	return part != null and not part.is_destroyed()


func _part_dead(id: StringName) -> bool:
	if _hull == null:
		return false
	var part := _hull.module(id)
	return part != null and part.is_destroyed()


func _boost_through_emp() -> void:
	if not _started or not assault or mover == null or actor == null:
		return
	var left: float = actor.emp_seconds_left() if actor.has_method(&"emp_seconds_left") else 0.0
	if left > 0.0:
		mover.boost(Vector2.DOWN, config.assault_cross_speed, left)


# ── Open Space ──────────────────────────────────────────────────────────────────────────────────

func _tick_anchor_idle(delta: float, target: TargetInfo) -> void:
	match anchor_idle.update(delta, actor.global_position, target):
		AnchorIdle.State.IDLE:
			if phase != Phase.CRUISE:
				enter_phase(Phase.CRUISE)
		AnchorIdle.State.NOTICING:
			if phase != Phase.NOTICING:
				enter_phase(Phase.NOTICING)
		AnchorIdle.State.COMBAT:
			if phase != Phase.SCREEN and phase != Phase.IDLE:
				enter_phase(Phase.SCREEN)
		AnchorIdle.State.RETURNING:
			if phase != Phase.RETURNING:
				enter_phase(Phase.RETURNING)


func _tick_cruise() -> void:
	mover.orbit(patrol_anchor, config.idle_radius, idle_phase_offset + config.idle_speed * _phase_time, mover.max_speed)


func _tick_noticing(target: TargetInfo) -> void:
	mover.request_velocity(Vector2.ZERO)
	if target.has_target:
		mover.face_toward(target.position)


func _tick_returning() -> void:
	_head_for(patrol_anchor, mover.max_speed)


func _tick_screen(delta: float, target: TargetInfo) -> void:
	if not target.has_target:
		if phase != Phase.IDLE:
			enter_phase(Phase.IDLE)
		mover.request_velocity(Vector2.ZERO)
		return
	if phase == Phase.IDLE:
		enter_phase(Phase.SCREEN)
	var pos := actor.global_position
	var away := pos - target.position
	var d := away.length()
	var outside_leash := pos.distance_to(patrol_anchor) > config.leash_radius
	_set_cruise_speed(_screen_slow and d <= config.screen_range_max)
	if d < config.screen_range_min or d > config.screen_range_max or outside_leash:
		if d < 1.0:
			away = Vector2.UP
		var mid := (config.screen_range_min + config.screen_range_max) * 0.5
		mover.arrive(_leashed(target.position + away.normalized() * mid), mover.max_speed)
	else:
		mover.request_velocity(Vector2.ZERO)
	_face_broadside(delta, target)


## The far side of the anchor from the player, on the leash circle: the leash wins over the retreat. In `overload` (header): short of the circle, and not at all with no engine.
func _tick_panic(delta: float, target: TargetInfo) -> void:
	if not target.has_target:
		mover.request_velocity(Vector2.ZERO)
		return
	if _ram_armed and engines_alive == 0:
		mover.request_velocity(Vector2.ZERO)
		_face_broadside(delta, target)
		return
	var from_player := patrol_anchor - target.position
	if from_player.length_squared() < 1.0:
		from_player = actor.global_position - patrol_anchor
	if from_player.length_squared() < 1.0:
		from_player = Vector2.UP
	var reach := config.leash_radius
	if _ram_armed:
		reach -= config.max_speed * config.max_speed / (2.0 * config.braking)  # one stopping distance: arriving on the circle itself runs past it
	_head_for(patrol_anchor + from_player.normalized() * reach, mover.max_speed)
	_face_broadside(delta, target)


## PANIC or one of its excursions, the ram's steps.
func _panicking() -> bool:
	return phase == Phase.PANIC or phase >= Phase.RAM_LINE_UP


## [param p] clamped into the leash disc round the anchor.
func _leashed(p: Vector2) -> Vector2:
	return patrol_anchor + (p - patrol_anchor).limit_length(config.leash_radius)


func _face_broadside(delta: float, target: TargetInfo) -> void:
	var to_player := target.position - actor.global_position
	if to_player.length_squared() < 1e-6:
		return
	var gun := _burning_side()
	if gun != &"":
		# The aim wins over the list: a sag of up to `list_hold_deg` would carry the line past the player.
		mover.face_toward(actor.global_position + _beam_nose(gun, to_player) * FACE_REACH)
		return
	_face(delta, desired_nose(to_player.normalized()))


## The nose direction that lays [param gun]'s beam LINE on a player at [param to_player] from the hull centre. The beam lies nose-ward of the centre, so turning
## the side's plain normal at the player would send it past one who stands still.
func _beam_nose(gun: StringName, to_player: Vector2) -> Vector2:
	var slot_y := actor.to_local((_beams[gun] as EnemyBeam).global_position).y
	var lean := asin(clampf(slot_y / to_player.length(), -1.0, 1.0))
	var quarter := PI / 2.0 - lean
	return to_player.normalized().rotated(quarter if gun == GUN_PORT else -quarter)


## The one facing call outside the crossing. With exactly one engine lost the hull lists (header): it sags toward the dead side while within
## `list_hold_deg` of the wanted heading, and turns back at the scaled rate once past it.
func _face(delta: float, desired_dir: Vector2) -> void:
	var pos := actor.global_position
	if _list_sign == 0.0:
		mover.face_toward(pos + desired_dir * FACE_REACH)
		return
	var desired_rot := desired_dir.angle() - EnemyMover.sprite_forward_angle_of(actor)
	var err := absf(angle_difference(actor.rotation, desired_rot))
	if err > deg_to_rad(config.list_hold_deg):
		_correcting = true
	elif err <= LIST_SETTLED:
		_correcting = false
	if _correcting:
		mover.face_toward(pos + desired_dir * FACE_REACH)
		return
	var sag_rot := actor.rotation + _list_sign * config.list_rate * delta
	mover.face_toward(pos + Vector2.RIGHT.rotated(sag_rot + EnemyMover.sprite_forward_angle_of(actor)) * FACE_REACH)


# ── The ram (Phase 18 t10) ──────────────────────────────────────────────────────────────────────

## Hands the brain its ram (the root, in `_ready()`, once the config is applied).
func bind_ram(lane: RamLane, contact_box: HitBox, hull_size: Vector2) -> void:
	var p := RamCycle.Params.new()
	p.line_up_cap = config.ram_line_up_cap
	p.aim_tolerance_deg = config.ram_aim_tolerance_deg
	p.lead_min = config.ram_lead_min
	p.lead_max = config.ram_lead_max
	p.wind_up_seconds = config.ram_wind_up_seconds
	p.track_fraction = config.ram_track_fraction
	p.speed = config.ram_speed
	p.overshoot = config.ram_overshoot
	p.max_time = config.ram_max_time
	p.min_length = config.ram_min_length
	p.damage = config.ram_damage
	p.rest_damage = config.collision_damage
	p.recover_seconds = config.ram_recover_seconds
	_ram = RamCycle.new(p, mover, lane, contact_box, hull_size)
	_ram.step_changed.connect(_on_ram_step)


func ram() -> RamCycle:
	return _ram


## Ends a running cycle in this call: no lane, no boost, the resting contact damage, the hull still. An EMP, a suspension, `died`, the last engine lost.
func cancel_ram() -> void:
	_ram_due = false
	if _ram != null:
		_ram.cancel()


## Open Space only (the crossing never calls it), before the movement: the clock, whether a ram is due, and its start.
func _tick_ram_clock(delta: float, target: TargetInfo) -> void:
	if _ram_armed and phase == Phase.PANIC:
		_ram_left = maxf(_ram_left - delta, 0.0)
	_ram_due = _ram_is_due(target)
	if _ram_due and not _ram_blocked():
		_ram_due = false
		_ram.begin(actor.global_position, _nose())


## A ram that could be flown now: anything less must not hold a weapon back.
func _ram_is_due(target: TargetInfo) -> bool:
	if not _ram_armed or _ram == null or phase != Phase.PANIC or _ram_left > CLOCK_EPS or engines_alive == 0 or not target.has_target:
		return false
	var pos := actor.global_position
	return _leash_limit(pos, pos.direction_to(target.position)) >= config.ram_min_length


## What a due ram waits out: a side beam warning or lit (its tip would be swept at the line-up's turn rate), a bank salvo (its rockets would leave in the wind-up) and a
## pulse ring (a child of the hull, it would ride along the charge out to r 420).
func _ram_blocked() -> bool:
	return _burning_side() != &"" or (_bank != null and _mount_committed(_bank)) or _ring_running()


## No side beam and no ring starts from the moment a ram is due to the end of its RECOVER.
func _ram_holds() -> bool:
	return _ram_due or phase >= Phase.RAM_LINE_UP


## The cycle's tick. It runs without a target too (on its last aim).
func _tick_ram(delta: float, target: TargetInfo) -> void:
	var pos := actor.global_position
	var heading := _ram.tick(delta, pos, _nose(), target, _ram_turn, _leash_limit)
	if phase == Phase.PANIC:
		_tick_panic(delta, target)
		return
	mover.request_velocity(Vector2.ZERO)
	if phase != Phase.RAM_RECOVER:
		mover.face_toward(pos + heading * RamCycle.FACE_REACH)
	elif target.has_target:
		_face_broadside(delta, target)


## The cycle entered [param step]: `phase` mirrors it, without PANIC's one-time effects, and the hull stops unless it charges. May run inside a damage callback.
func _on_ram_step(step: int) -> void:
	if step != RamCycle.Step.CHARGE:
		mover.halt()
	if step == RamCycle.Step.IDLE:
		_ram_left = config.ram_cooldown if phase == Phase.RAM_RECOVER else config.ram_retry_delay
	phase = RAM_PHASES[step]
	_phase_time = 0.0
	phase_changed.emit(phase)


func _ram_turn_rate() -> float:
	return config.max_turn_rate * turn_factor() * config.overload_turn_factor


func _ram_turn(from: Vector2, to: Vector2, delta: float) -> Vector2:
	return Steering.turn_toward(from, to, _ram_turn_rate(), delta)


## How far the hull centre may go from [param pos] along unit [param dir] before it leaves the leash circle: to the FAR crossing, so a hull outside may come back in.
## 0 when the line never meets the circle ahead.
func _leash_limit(pos: Vector2, dir: Vector2) -> float:
	var out := pos - patrol_anchor
	var along := out.dot(dir)
	var root := along * along - out.length_squared() + config.leash_radius * config.leash_radius
	return maxf(sqrt(root) - along, 0.0) if root > 0.0 else 0.0


## True from the freeze to the end of the charge.
func _ram_locked() -> bool:
	return phase == Phase.RAM_CHARGE or (phase == Phase.RAM_WIND_UP and _ram.line_frozen())


func _nose() -> Vector2:
	return Vector2.DOWN.rotated(actor.rotation)


# ── Assault ─────────────────────────────────────────────────────────────────────────────────────

func _tick_cross(target: TargetInfo) -> void:
	var pos := actor.global_position
	var tx := _sway_target_x(pos, target)
	var cap := config.assault_sway_speed * sway_factor()
	var vx := clampf((tx - pos.x) * SWAY_GAIN, -cap, cap)
	mover.request_velocity(Vector2(vx, config.assault_cross_speed))
	mover.face_toward(pos + Vector2.DOWN * FACE_REACH)


## The x the sway steers to (header): hold while the player is already inside a live battery's arc (a margin inside it), else the x that puts the
## player on the nearer live battery's arc line, else the spawn x; always inside the leash.
func _sway_target_x(pos: Vector2, target: TargetInfo) -> float:
	var tx := _anchor_x
	if target.has_target:
		var half := deg_to_rad(_battery_half_deg() - SWAY_ARC_MARGIN_DEG)
		var to_player := target.position - pos
		var port := _part_live(GUN_PORT)
		var starboard := _part_live(GUN_STARBOARD)
		# At rotation 0 port (local +x) faces world +x, starboard world -x.
		var covered := (port and absf(Vector2.RIGHT.angle_to(to_player)) <= half) \
				or (starboard and absf(Vector2.LEFT.angle_to(to_player)) <= half)
		if covered:
			tx = pos.x
		elif port or starboard:
			var reach := absf(to_player.y) / tan(half)
			var best := INF
			if port:
				var px := target.position.x - reach
				best = px
			if starboard:
				var sx := target.position.x + reach
				if not port or absf(sx - pos.x) < absf(best - pos.x):
					best = sx
			tx = best
	return clampf(tx, _anchor_x - config.assault_sway_leash, _anchor_x + config.assault_sway_leash)


# ── Weapons (t7) ────────────────────────────────────────────────────────────────────────────────

## Hands the brain its hull systems (the root, once every mount is built): the bow cannon, the missile bank, the stern gun and the anti-approach ring. The side
## batteries are read from the hull (`mounts_of`), so a wreck's UNPOWERED mount stays in the list and keeps drooping.
func bind_weapons(bow: TurretMount, bank: TurretMount, stern: TurretMount, ring: EnergyRing) -> void:
	_bow = bow
	_bank = bank
	_stern = stern
	_ring = ring
	for mount in battery_mounts():
		_battery_cooldowns[mount] = mount.cooldown_seconds
	for id: StringName in [GUN_PORT, GUN_STARBOARD]:
		if _hull != null:
			for mount: TurretMount in _hull.mounts_of(id):
				mount.telegraph_gate = attack_gate_for.bind(id)
	if _bow != null:
		_bow.telegraph_gate = attack_gate_for.bind(BOW)
	if _bank != null:
		_bank.telegraph_gate = attack_gate_for.bind(DORSAL)
	if _stern != null:
		_stern.telegraph_gate = attack_gate_for.bind(STERN)
	if actor != null:
		_light = actor.get_node_or_null(^"StateLight") as StateLight
	var core := _hull.module(&"core") if _hull != null else null
	if core != null:
		_core_light = core.get_node_or_null(^"Light") as StateLight


func bow_mount() -> TurretMount:
	return _bow


func missile_mount() -> TurretMount:
	return _bank


func stern_mount() -> TurretMount:
	return _stern


## `died` (the root): the ring ends in the same call.
func cancel_pulse() -> void:
	_kill_ring()


## The two side batteries' mounts, port first.
func battery_mounts() -> Array[TurretMount]:
	var out: Array[TurretMount] = []
	if _hull != null:
		out.append_array(_hull.mounts_of(GUN_PORT))
		out.append_array(_hull.mounts_of(GUN_STARBOARD))
	return out


func _mounts() -> Array[TurretMount]:
	var out := battery_mounts()
	if _bow != null:
		out.append(_bow)
	if _bank != null:
		out.append(_bank)
	if _stern != null:
		out.append(_stern)
	return out


## Every mount is ticked with `can_fire = in view and mount.line_clear()` (the turret rule: never fire from outside the Assault view;
## each gun's own line from its muzzle, on the physics step only, so a hand-ticked row counts it clear). The traverse refuses an off-arc target by itself, so a dead battery's
## side stays safe. The bank and the stern gun also need the open core, the bank the player beyond `missile_min_range`. Outside a fight every mount scans. The ring is ticked first, so a ring
## that ended this tick may start again in the same tick and its telegraph lasts its full length.
func _tick_weapons(delta: float, target: TargetInfo) -> void:
	_pulse_left -= delta
	if _ring != null:
		_ring.tick(delta)
	for beam: EnemyBeam in _beams.values():
		beam.tick(delta)
	_beam_waiting = &""
	var fighting := target.has_target and (assault or phase == Phase.SCREEN or _panicking())
	if fighting:
		_tick_beam_clock(delta, target)
	else:
		_answer_side = &""
	_apply_turn_rate()
	if not fighting:
		for mount in _mounts():
			mount.scan(delta)
	else:
		var tree := get_tree()
		var in_view := not EnemyWorld.has_view_rect(tree) or EnemyWorld.view_rect(tree).has_point(actor.global_position)
		var dist := actor.global_position.distance_to(target.position)
		for mount in battery_mounts():
			_tick_mount(mount, delta, target, in_view and mount.line_clear(target))
		if _bow != null:
			_tick_mount(_bow, delta, target, in_view and _bow.line_clear(target))
		if _bank != null:
			_tick_mount(_bank, delta, target, _bank_armed and in_view and dist > config.missile_min_range and _bank.line_clear(target))
		if _stern != null:
			_tick_mount(_stern, delta, target, _stern_armed and in_view and _stern.line_clear(target))
		if in_view:
			_try_pulse(dist)
	_update_lights()


## `mount.tick()`, remembering its `can_fire` for the hull light.
func _tick_mount(mount: TurretMount, delta: float, target: TargetInfo, can_fire: bool) -> void:
	_can_fire[mount] = can_fire
	mount.tick(delta, target, can_fire)


## The anti-approach pulse: with the player strictly inside `pulse_trigger_range` of the hull centre, the cooldown run and no ring in TELEGRAPH or
## EXPANDING, one ring from the hull centre, its gaps from the brain's rng. The cooldown counts from this start (halved from `core_exposed` on).
func _try_pulse(dist: float) -> void:
	if _ring == null or _pulse_left > CLOCK_EPS or dist >= config.pulse_trigger_range or _ram_holds() or _ring_running():
		return
	_ring.start(rng.randf_range(0.0, 360.0))
	_pulse_left = config.pulse_cooldown * _pulse_factor


func _ring_running() -> bool:
	return _ring != null and (_ring.phase() == EnergyRing.Phase.TELEGRAPH or _ring.phase() == EnergyRing.Phase.EXPANDING)


## PANIC entry, once: a pulse already recharging takes the new period, the hangars deploy (t8). The rung itself set the batteries (`on_boss_phase()`).
func _on_panic_entered() -> void:
	if _panic_applied:
		return
	_panic_applied = true
	_pulse_left = minf(_pulse_left, config.pulse_cooldown * _pulse_factor)
	_emergency_deploy()


## Emergency deployment (Phase 18 §2.2): every live hangar launches once more after its door warning (`CarrierHangars.emergency_deploy()`). The hangars tick
## last, so on this same tick the doors start to open, and a launch queued by the part whose loss exposed the core is already waiting there.
func _emergency_deploy() -> void:
	if _hangars != null:
		_hangars.emergency_deploy()


## An EMP or a suspension (a route): every mount scans (a telegraph never lands; a FIRE cut here still starts its cooldown), the ring ends, the lights go out.
func _silence_weapons() -> void:
	for mount in _mounts():
		mount.scan(0.0)
	_kill_ring()
	cancel_side_beams()
	_set_light(StateLight.State.OFF)
	if _core_light != null:
		_core_light.set_state(StateLight.State.OFF)


## Ends the ring at once: a telegraph goes OFF, an expanding band is cancelled into FADE and the fade is finished on the spot (nothing ticks it after).
func _kill_ring() -> void:
	if _ring == null or not is_instance_valid(_ring):
		return
	_ring.cancel()
	if _ring.phase() == EnergyRing.Phase.FADE:
		_ring.tick(_ring.fade_seconds)


## The hull light: CHARGING while a mount, a beam or the ring telegraphs, ARMED while a mount fires, or tracks or cools down with its last `can_fire` (not one that is
## blocked or held), a beam is lit or the band expands, else OFF. In PANIC
## it strobes (ARMED / OFF), and a telegraph is never hidden by the strobe. A ram takes aim in CHARGING and is COMMIT (white) from the freeze to the end of the charge, over every
## weapon. The core light flashes red on the same strobe in PANIC, orange in `overload`.
func _update_lights() -> void:
	var charging := false
	var armed := false
	if _ring != null:
		charging = _ring.phase() == EnergyRing.Phase.TELEGRAPH
		armed = _ring.phase() == EnergyRing.Phase.EXPANDING
	for beam: EnemyBeam in _beams.values():
		charging = charging or beam.phase() == EnemyBeam.Phase.TELEGRAPH
		armed = armed or beam.phase() == EnemyBeam.Phase.ACTIVE
	for mount in _mounts():
		match mount.phase():
			TurretMount.Phase.TELEGRAPH:
				charging = true
			TurretMount.Phase.FIRE:
				armed = true
			TurretMount.Phase.TRACK, TurretMount.Phase.COOLDOWN:
				armed = armed or _can_fire.get(mount, false)
	var want: int = StateLight.State.OFF
	var strobe_on := fmod(_phase_time, PANIC_STROBE) < PANIC_STROBE * 0.5
	if _ram_locked():
		want = StateLight.State.COMMIT
	elif charging or phase == Phase.RAM_LINE_UP or phase == Phase.RAM_WIND_UP:
		want = StateLight.State.CHARGING
	elif _panicking():
		want = StateLight.State.ARMED if strobe_on else StateLight.State.OFF
	elif armed:
		want = StateLight.State.ARMED
	_set_light(want)
	if _core_light != null:
		var core_lit: int = StateLight.State.VENTING if _ram_armed else StateLight.State.ARMED
		var core_want: int = core_lit if _panicking() and strobe_on else StateLight.State.OFF
		if _core_light.get_state() != core_want:
			_core_light.set_state(core_want)


func _set_light(state: int) -> void:
	if _light != null and _light.get_state() != state:
		_light.set_state(state)


## Half a live battery's traverse (degrees): the sway's arc. The t6 constant is the fallback with no live battery mount.
func _battery_half_deg() -> float:
	for mount in battery_mounts():
		if mount.phase() != TurretMount.Phase.UNPOWERED:
			return mount.traverse_deg * 0.5
	return SWAY_ARC_HALF_DEG


# ── The side beams and the attack gate (Phase 18 t6) ────────────────────────────────────────────

## Hands the brain the two side beams (the root, after `bind_weapons()`): gun part id -> `EnemyBeam`.
func bind_side_beams(beams: Dictionary) -> void:
	_beams = beams


func side_beam(part_id: StringName) -> EnemyBeam:
	return _beams.get(part_id)


## Both beams out in this call: an EMP, a suspension, `died`, a route's end.
func cancel_side_beams() -> void:
	for beam: EnemyBeam in _beams.values():
		_end_beam(beam)
	_beam_waiting = &""
	_answer_side = &""
	_apply_turn_rate()


## A mount's `telegraph_gate` (asked only when that mount is on target and ready). [param part_id]: `gun_port`, `gun_starboard`, `bow`, `dorsal` or
## `stern`.
func attack_gate_for(part_id: StringName) -> bool:
	# The ram: nothing charges in wind-up and charge, and no salvo of the bank is left to launch by then.
	if phase == Phase.RAM_WIND_UP or phase == Phase.RAM_CHARGE:
		return false
	if part_id == DORSAL and (_ram_due or phase == Phase.RAM_LINE_UP):
		return false
	if _beams.has(part_id) and _beam_committed(_beams[part_id]):
		return false
	if part_id == _beam_waiting:
		return false
	return committed_attacks() < config.max_concurrent_attacks


## Mounts and side beams warning or firing right now. The pulse ring is arena control and does not count.
func committed_attacks() -> int:
	var n := 0
	for mount in _mounts():
		if _mount_committed(mount):
			n += 1
	for beam: EnemyBeam in _beams.values():
		if _beam_committed(beam):
			n += 1
	return n


func _mount_committed(mount: TurretMount) -> bool:
	return mount.phase() == TurretMount.Phase.TELEGRAPH or mount.phase() == TurretMount.Phase.FIRE


func _beam_committed(beam: EnemyBeam) -> bool:
	return beam.phase() == EnemyBeam.Phase.TELEGRAPH or beam.phase() == EnemyBeam.Phase.ACTIVE


## The gun whose beam warns or is lit, or `&""`.
func _burning_side() -> StringName:
	for id: StringName in _beams:
		if _beam_committed(_beams[id]):
			return id
	return &""


## The beam clock, stepped before the mounts so that a due beam goes ahead of its own battery. A start sets the next one `side_beam_period` later, an answer's
## start too. Until the clock is due, only an answer may start.
func _tick_beam_clock(delta: float, target: TargetInfo) -> void:
	if not _beam_armed:
		return
	_beam_left = maxf(_beam_left - delta, 0.0)
	if _ram_holds():
		_answer_side = &""
		return
	_watch_crossing(target)
	var due := _beam_left <= CLOCK_EPS
	var gun := _beam_side(target) if due else _answer_side
	if gun == &"" or not _beam_bears(gun, target):
		return
	var held := committed_attacks() >= config.max_concurrent_attacks
	for mount: TurretMount in _hull.mounts_of(gun):
		held = held or _mount_committed(mount)
	if held:
		_beam_waiting = gun
		return
	(_beams[gun] as EnemyBeam).start(config.side_beam_telegraph)
	_beam_left = config.side_beam_period
	_answer_side = &""
	_answer_earned = due


## Where the player is when a lit beam goes out is what counts, so it is read afresh on every lit tick; between beams a remembered side only lapses, when the
## player leaves it or its gun dies. Never in Assault (the crossing has one short window), and it never touches `_beam_left`.
func _watch_crossing(target: TargetInfo) -> void:
	if not config.side_beam_answer or assault or not _answer_earned:
		return
	var side := _player_side(target)
	var lit: StringName = &""
	for id: StringName in _beams:
		if (_beams[id] as EnemyBeam).phase() == EnemyBeam.Phase.ACTIVE:
			lit = id
	if lit != &"":
		_answer_side = side if side != lit else &""
	elif side != _answer_side:
		_answer_side = &""
	if _answer_side != &"" and not _part_live(_answer_side):
		_answer_side = &""


## The gun on the player's side of the hull, live or not.
func _player_side(target: TargetInfo) -> StringName:
	return GUN_PORT if actor.to_local(target.position).x >= 0.0 else GUN_STARBOARD


## The live gun on the player's side of the hull, else the other one, else `&""`.
func _beam_side(target: TargetInfo) -> StringName:
	var near := _player_side(target)
	var far := GUN_STARBOARD if near == GUN_PORT else GUN_PORT
	for id: StringName in [near, far]:
		if _beams.has(id) and _part_live(id):
			return id
	return &""


## Whether [param gun]'s beam could burn now, its battery and the cap aside: no beam running on either side, and the player in its arc and range (Open Space)
## or the crossing hull in view and high enough that the bar goes out above the floor line (Assault).
func _beam_bears(gun: StringName, target: TargetInfo) -> bool:
	for beam: EnemyBeam in _beams.values():
		if beam.phase() != EnemyBeam.Phase.OFF:
			return false
	if not assault:
		var to_player := target.position - actor.global_position
		var normal := (Vector2.RIGHT if gun == GUN_PORT else Vector2.LEFT).rotated(actor.rotation)
		return to_player.length() <= config.side_beam_range and absf(normal.angle_to(to_player)) <= deg_to_rad(config.side_beam_arc_deg)
	var tree := get_tree()
	if not EnemyWorld.has_view_rect(tree):
		return false
	var view := EnemyWorld.view_rect(tree)
	var beam := _beams[gun] as EnemyBeam
	var out_y := beam.global_position.y + config.assault_cross_speed * (config.side_beam_telegraph + beam.active_seconds)
	return view.has_point(actor.global_position) and out_y <= view.end.y - config.assault_side_beam_floor + CLOCK_EPS


## Out in this call: a warning goes OFF, a lit beam's fade is finished here (nothing may tick it after).
func _end_beam(beam: EnemyBeam) -> void:
	beam.cancel()
	if beam.phase() == EnemyBeam.Phase.FADE:
		beam.tick(beam.fade_seconds)


# ── Hangars (t8) ────────────────────────────────────────────────────────────────────────────────

## Hands the brain its hangars (the root, in `_ready()`).
func bind_hangars(hangars: CarrierHangars) -> void:
	_hangars = hangars
	if _started:
		_hangars.assault = assault


func hangars() -> CarrierHangars:
	return _hangars


## Phase 14 t8, once per tick (only with a channel, so the hangars stay today's without one): the channel's `support_alive` is handed to the
## hangars (a shorter period and bigger caps while the support lives), and the inbox is drained in every phase. A `FORMATION_BROKEN` read in
## SCREEN or PANIC pulls the earliest-due hangar forward once; read anywhere else it is dropped, so it never fires when SCREEN begins. A carrier
## handed its channel after the break reads no history (the `comms` setter's floor).
func _read_comms() -> void:
	if comms == null or _hangars == null:
		return
	_hangars.set_support(comms.support_alive)
	var broken := inbox(SquadComms.Type.FORMATION_BROKEN)
	if broken.is_empty() or assault or (phase != Phase.SCREEN and not _panicking()):
		return
	if _hangars.pull_forward() != &"":
		reacted(SquadComms.Type.FORMATION_BROKEN)


## The hangar schedule runs in Assault from the hull centre's first tick inside the view (latched), in Open Space while it fights (SCREEN or PANIC
## with a player). A door cycle already under way runs on either way (`CarrierHangars.tick`).
func _tick_hangars(delta: float, target: TargetInfo) -> void:
	if _hangars == null:
		return
	var active := false
	if assault:
		if not _view_entered:
			var tree := get_tree()
			_view_entered = EnemyWorld.has_view_rect(tree) and EnemyWorld.view_rect(tree).has_point(actor.global_position)
		active = _view_entered
	else:
		active = target.has_target and (phase == Phase.SCREEN or _panicking())
	_hangars.tick(delta, active)
