extends RouteActions
## The Hacker Frigate's route actions (Phase 15 t15, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.16; task plan
## docs/plans/cmxw5vw4e003fpk2xgtokz0q3/3-plan.md). A route Hacker fires its Hijack Pulse only on a cue, the brain's TELEGRAPH / PULSE
## (`hacker_frigate_brain.gd`) replayed on the follower's clock through the root's own seams:
##
## - `hijack_pulse()`: TELEGRAPH `config.pulse_telegraph` s (0.9): the dish light CHARGING, the dish unfolding and the ring of dashes
##   closing in (`set_dish_open()` / `show_charge()`). **Any health decrease during it cancels the pulse** (the brain's rule, on
##   `Health.amount_changed`; a repair does not). Then PULSE `config.pulse_seconds` s (1.6): light COMMIT, the ripples, and on every tick
##   of the window (its first included) a dart pass: one `HackerFrigate.fire_dart()` at each `SeekingOrdnance.eligible` rocket within
##   `hijack_range` (nearest first) that no live dart of this action is after and that is in sight (the physics step only), while this
##   pulse's darts are under `max_claims_per_pulse`. Darts leave only while the hull is inside the shake-free view. At the window's end
##   the Disruptor hook (`pulse_lock_seconds` > 0, the player within `pulse_trigger_range` and in sight): `lock_player_abilities()`.
##   Then the tell folds and the light goes OFF. Damage during PULSE does not cancel it.
##
## No `pulse_trigger_range` check to start and no per-life cap (the cue decides), no cooldown draw: no random numbers. `cancel()`
## (route end, the ship leaving the tree, an EMP window) folds the tell and turns the light OFF; darts already flying finish (the
## brain's EMP rule). Never writes motion. `describe()` is static (the shipped config): duration telegraph + pulse; `ordnance_tail` 0,
## since the `DartPool` has no `persist_after_owner_death` and a dart never outlives the ship.

const HIJACK_PULSE := &"hijack_pulse"
const SHIPPED_CONFIG_PATH := "res://assault/scenes/enemies/hacker_frigate/hacker_frigate_config.tres"

enum Phase { OFF, TELEGRAPH, PULSE }

var _phase: int = Phase.OFF
var _start := 0.0
var _claims := 0
var _darts: Array[HijackPulse] = []
var _last_health := 0
## Every dart this action set launched, `[route time, dart, rocket]` (tests read it).
var fired: Array = []
## TELEGRAPHs cancelled by damage (tests read it).
var damage_cancels := 0


func describe() -> Dictionary:
	var d := super.describe()
	var cfg := load(SHIPPED_CONFIG_PATH) as HackerFrigateConfig
	var duration := cfg.pulse_telegraph + cfg.pulse_seconds if cfg != null else 0.0
	d[HIJACK_PULSE] = entry(duration, false, true, false, 0.0, {})
	return d


func start(action: StringName, params: Dictionary) -> bool:
	if action != HIJACK_PULSE:
		return super.start(action, params)
	var hacker := actor as HackerFrigate
	if _phase != Phase.OFF or hacker == null or _config() == null:
		return false
	_start = follower.route_time()
	_claims = 0
	_phase = Phase.TELEGRAPH
	var h := hacker.health
	if h != null:
		_last_health = h.current_health
		if not h.amount_changed.is_connected(_on_health_changed):
			h.amount_changed.connect(_on_health_changed)
	_set_light(StateLight.State.CHARGING)
	hacker.set_dish_open(0.0)
	hacker.show_charge(0.0)
	return true


func tick(delta: float) -> void:
	super.tick(delta)
	if _phase == Phase.OFF:
		return
	var hacker := actor as HackerFrigate
	if hacker == null or not is_instance_valid(hacker) or not hacker.is_inside_tree():
		return
	var cfg := _config()
	var t := follower.route_time() - _start
	if _phase == Phase.TELEGRAPH:
		if cfg.pulse_telegraph - t > CLOCK_EPSILON:
			var f := clampf(t / cfg.pulse_telegraph, 0.0, 1.0) if cfg.pulse_telegraph > 0.0 else 1.0
			hacker.set_dish_open(f)
			hacker.show_charge(f)
			return
		_phase = Phase.PULSE
		_set_light(StateLight.State.COMMIT)
	var pulse_t := t - cfg.pulse_telegraph
	hacker.set_dish_open(1.0)
	hacker.show_pulse(maxf(pulse_t, 0.0))
	if cfg.pulse_seconds - pulse_t <= CLOCK_EPSILON:
		_end_pulse(cfg)
		return
	_fire_darts(hacker, cfg)


func cancel() -> void:
	super.cancel()
	_end()


func busy() -> bool:
	return super.busy() or _phase != Phase.OFF


## 0 off, 1 telegraph, 2 pulse.
func phase() -> int:
	return _phase


## The darts this action launched that are still flying.
func live_darts() -> Array[HijackPulse]:
	_prune_darts()
	return _darts.duplicate()


# --- internals --------------------------------------------------------------------------------------------------------------

func _config() -> HackerFrigateConfig:
	return actor.get(&"config") as HackerFrigateConfig if actor != null else null


## The brain's `_fire_darts()`, released only in view.
func _fire_darts(hacker: HackerFrigate, cfg: HackerFrigateConfig) -> void:
	_prune_darts()
	if _claims >= cfg.max_claims_per_pulse or not in_view():
		return
	var at := hacker.global_position
	var space: PhysicsDirectSpaceState2D = null
	if Engine.is_in_physics_frame():
		space = hacker.get_world_2d().direct_space_state
	var exclude: Array[RID] = [hacker.get_rid()]
	for rocket in SeekingOrdnance.eligible(hacker.get_tree(), at, cfg.hijack_range):
		if _claims >= cfg.max_claims_per_pulse:
			break
		if _is_darted(rocket):
			continue
		if space != null and not LineOfSight.clear(space, at, rocket.global_position, exclude):
			continue
		var dart := hacker.fire_dart(rocket)
		if dart == null:
			break
		_darts.append(dart)
		_claims += 1
		fired.append([follower.route_time(), dart, rocket])


## The window ends: the Disruptor hook (the brain's `_end_pulse()`), then the tell folds.
func _end_pulse(cfg: HackerFrigateConfig) -> void:
	var hacker := actor as HackerFrigate
	var target := TargetInfo.player(hacker.get_tree())
	if cfg.pulse_lock_seconds > 0.0 and target.has_target \
			and hacker.global_position.distance_to(target.position) <= cfg.pulse_trigger_range and _sees_player(hacker, target):
		hacker.lock_player_abilities(cfg.pulse_lock_seconds)
	_end()


func _sees_player(hacker: HackerFrigate, target: TargetInfo) -> bool:
	if not Engine.is_in_physics_frame():
		return true
	var exclude: Array[RID] = [hacker.get_rid()]
	return target.line_of_sight(hacker.global_position, hacker.get_world_2d().direct_space_state, exclude)


func _end() -> void:
	if _phase == Phase.OFF:
		return
	_phase = Phase.OFF
	var hacker := actor as HackerFrigate
	if hacker == null or not is_instance_valid(hacker):
		return
	var h := hacker.health
	if h != null and is_instance_valid(h) and h.amount_changed.is_connected(_on_health_changed):
		h.amount_changed.disconnect(_on_health_changed)
	_set_light(StateLight.State.OFF)
	hacker.set_dish_open(0.0)
	hacker.clear_tell()


func _on_health_changed(current: int) -> void:
	var dropped := current < _last_health
	_last_health = current
	if dropped and _phase == Phase.TELEGRAPH:
		damage_cancels += 1
		_end()


func _is_darted(rocket: Node2D) -> bool:
	for dart in _darts:
		if dart.rocket() == rocket:
			return true
	return false


func _prune_darts() -> void:
	var alive: Array[HijackPulse] = []
	for dart in _darts:
		if is_instance_valid(dart) and dart.is_flying():
			alive.append(dart)
	_darts = alive


func _set_light(state: int) -> void:
	var hacker := actor as HackerFrigate
	var light := hacker.state_light() if hacker != null else null
	if light != null and light.get_state() != state:
		light.set_state(state)
