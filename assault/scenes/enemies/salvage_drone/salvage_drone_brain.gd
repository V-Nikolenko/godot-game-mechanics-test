## The Salvage Drone's brain (docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.13; task t10).
##
## Phases (IDEAS §4 vocabulary in brackets), append-only:
##   IDLE    [SEARCH]    drifts on a ring of `idle_radius` round its home at `idle_speed`. FLEE once the player is within
##                       `perceive_radius` or it is hit. Never noticed for `idle_life` s and beyond `idle_warp_distance` of
##                       the player (or with no player) -> GONE, quietly.
##   FLEE    [DISENGAGE] away from the player at `flee_speed` (`burst_speed` while a burst runs), steering back toward home
##                       beyond `roam_radius`. After `escape_after` s of fleeing -> ESCAPE.
##   ESCAPE  [DISENGAGE] the warp telegraph: `StateLight` CHARGING, still fleeing, `escape_telegraph` s, then GONE. A hit
##                       cancels it: back to FLEE with a `burst_seconds` burst, the next ESCAPE `interrupt_reset` s later.
##   GONE    [DESTROYED] the drone warps out (`SalvageDrone.warp_out()`), terminal.
##
## It never attacks, so there is no weapon, no budget and no rail fallback. In Assault it runs the same timers (a dual-mode
## row only: the director never places it there).
##
## Requests only (single-writer gate): `mover.request_velocity`, `face_toward`.
class_name SalvageDroneBrain
extends EnemyBrain

enum Phase { IDLE, FLEE, ESCAPE, GONE }

## Emitted on every transition, with the phase entered.
signal phase_changed(new_phase: int)

## Every clock here is `x -= delta`, over at `x <= CLOCK_EPSILON` (the Phase 9 clock rule).
const CLOCK_EPSILON := 1e-6

## Set by `salvage_drone.gd` before the first tick. A fresh default keeps a bare brain steppable.
var config: SalvageDroneConfig = SalvageDroneConfig.new()
var phase: Phase = Phase.IDLE
## The ring's centre; `Vector2.INF` (unset) defaults to the spawn position on the first tick.
var home: Vector2 = Vector2.INF
## Seconds left before FLEE turns into ESCAPE; `escape_after` on entering FLEE from IDLE.
var escape_in: float = 0.0
var telegraph_left: float = 0.0
var burst_left: float = 0.0
var idle_left: float = 0.0

var _started: bool = false
var _angle: float = 0.0
var _side: float = 1.0
var _light: StateLight


## First tick (or the first `notify_damaged()`): defaults and seeds the draws that need the rng.
func _start() -> void:
	if _started:
		return
	_started = true
	if home == Vector2.INF:
		home = actor.global_position
	_angle = rng.randf_range(0.0, TAU)
	_side = 1.0 if rng.randf() < 0.5 else -1.0
	idle_left = config.idle_life
	_light = actor.get_node_or_null(^"StateLight") as StateLight
	_set_light(StateLight.State.OFF)


func tick(delta: float) -> void:
	if actor == null or mover == null:
		return
	_start()
	var target := TargetInfo.player(actor.get_tree())
	match phase:
		Phase.IDLE:
			_tick_idle(delta, target)
		Phase.FLEE:
			_tick_flee(delta, target)
		Phase.ESCAPE:
			_tick_escape(delta, target)
		Phase.GONE:
			pass


## The hull took a hit and survived (`SalvageDrone` calls this): IDLE notices at once, an escape in progress is cancelled
## into a burst, the next one `interrupt_reset` s away. A FLEE hit changes nothing.
func notify_damaged() -> void:
	if actor == null:
		return
	_start()
	match phase:
		Phase.IDLE:
			_enter_flee(config.escape_after)
		Phase.ESCAPE:
			burst_left = config.burst_seconds
			_enter_flee(config.interrupt_reset)


func on_suspended() -> void:
	_set_light(StateLight.State.OFF)


func _tick_idle(delta: float, target: TargetInfo) -> void:
	var player_distance := actor.global_position.distance_to(target.position) if target.has_target else INF
	if player_distance <= config.perceive_radius:
		_enter_flee(config.escape_after)
		_steer_away(target, config.flee_speed)
		return
	idle_left -= delta
	if idle_left <= CLOCK_EPSILON and player_distance > config.idle_warp_distance:
		_enter(Phase.GONE)
		(actor as SalvageDrone).warp_out()
		return
	# Walk the ring at `idle_speed`: the anchor point advances by `idle_speed / idle_radius` rad/s, and the correction
	# toward it is capped at the same speed, so the drone never exceeds `idle_speed`.
	_angle += config.idle_speed / maxf(config.idle_radius, 1.0) * delta
	mover.orbit(home, config.idle_radius, _angle, config.idle_speed)


func _tick_flee(delta: float, target: TargetInfo) -> void:
	escape_in -= delta
	var speed := config.flee_speed
	if burst_left > 0.0:
		burst_left -= delta
		speed = config.burst_speed
	_steer_away(target, speed)
	if escape_in <= CLOCK_EPSILON:
		telegraph_left = config.escape_telegraph
		_set_light(StateLight.State.CHARGING)
		_enter(Phase.ESCAPE)


func _tick_escape(delta: float, target: TargetInfo) -> void:
	telegraph_left -= delta
	_steer_away(target, config.burst_speed if burst_left > 0.0 else config.flee_speed)
	if burst_left > 0.0:
		burst_left -= delta
	if telegraph_left <= CLOCK_EPSILON:
		_set_light(StateLight.State.OFF)
		_enter(Phase.GONE)
		(actor as SalvageDrone).warp_out()


## Away from the player; back toward `home` beyond `roam_radius` (never toward the bench). No player: it holds.
func _steer_away(target: TargetInfo, speed: float) -> void:
	var pos := actor.global_position
	if pos.distance_to(home) > config.roam_radius:
		mover.seek(home, speed)
	elif target.has_target:
		mover.break_contact(target.position, target.velocity, _side, speed)
	else:
		mover.request_velocity(Vector2.ZERO)


func _enter_flee(escape_countdown: float) -> void:
	escape_in = escape_countdown
	_set_light(StateLight.State.OFF)
	_enter(Phase.FLEE)


func _enter(next: Phase) -> void:
	if phase == next:
		return
	phase = next
	phase_changed.emit(int(next))


func _set_light(state: int) -> void:
	if _light != null:
		_light.set_state(state)
