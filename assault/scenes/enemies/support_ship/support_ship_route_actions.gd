extends RouteActions
## The Support Ship's route actions (Phase 15 t15, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.16; task plan
## docs/plans/cmxw5vw4e003fpk2xgtokz0q3/3-plan.md). A route support shields a **named** partner on a cue:
##
## - `ward(target, seconds = 0)`: `target` is the partner's full compiled spawn name (the `WaveManager.live_spawn()` key: `<name>`,
##   `<name>_m`, `<name>_t<k>`; lint L11 checks it); `seconds` 0 = `config.route_ward_seconds`. **Refused** when a ward is already
##   running, the name resolves to no live ship, or the partner is this ship, another Support Ship, not a `BaseEnemy`, without a
##   `hurt_box` or health, or answers `accepts_ward() == false` (the Carrier, the bosses). It does **not** go through the brain's
##   ward selection (`is_candidate()` / `_ward_still_valid()`), which refuses every ship that is not `is_ai_driven()`, i.e. every
##   route ship. A cue with no `target` lints clean (L11 checks only a present param) and is refused here.
##   While it runs and the partner is within `config.beam_range` (the brain's support range): the dish unfolds over
##   `projector_unfold_seconds`, the tether is drawn, and once the dish is fully open the partner carries a sustained `EnemyShield`
##   (`SupportShip.project_shield()`, the root seam the brain shares; arc `assault_shield_arc_deg` with a view rect, else
##   `shield_arc_deg`), turned toward the player every tick. Out of range the dish folds, the tether hides and the shield is not
##   sustained: it lapses on its heartbeat, and a new one is projected once back in range. The action holds its shield as the brain
##   does (dropped on `lapsed`). **It never displaces an absorber**: with the partner's slot already held (a `ShieldGenerator`
##   bubble, its own shield) no shield is made; tether and dish still show. No repair pulse and no escort on a route.
##   It ends when `seconds` have passed, the partner dies or is freed, on `unward` or on `cancel()`: the shield is no longer
##   sustained (it lapses on its heartbeat and frees itself), the tether hides and the dish folds over `projector_fold_seconds`
##   (`cancel()` snaps it folded, since the follower stops ticking the action on route end).
## - `unward()`: ends a running ward; refused when none runs.
##
## Draws no random numbers; never writes motion. `describe()` is static (the shipped config).

const WARD := &"ward"
const UNWARD := &"unward"
const SHIPPED_CONFIG_PATH := "res://assault/scenes/enemies/support_ship/support_ship_config.tres"
const WARD_DEFAULTS := {"target": &"", "seconds": 0.0}

var _running := false
var _end_time := 0.0
var _ward: BaseEnemy = null
var _shield: EnemyShield = null
var _projector_open := 0.0


func describe() -> Dictionary:
	var d := super.describe()
	var cfg := load(SHIPPED_CONFIG_PATH) as SupportShipConfig
	d[WARD] = entry(cfg.route_ward_seconds if cfg != null else 0.0, false, false, false, 0.0, WARD_DEFAULTS.duplicate())
	d[UNWARD] = entry()
	return d


func start(action: StringName, params: Dictionary) -> bool:
	match action:
		WARD:
			return _start_ward(params)
		UNWARD:
			if not _running:
				return false
			_end()
			return true
	return super.start(action, params)


func tick(delta: float) -> void:
	super.tick(delta)
	var ship := actor as SupportShip
	if ship == null or not is_instance_valid(ship) or not ship.is_inside_tree():
		return
	var cfg := ship.config
	if _running:
		if not _ward_alive():
			_end()
		elif _end_time - follower.route_time() <= CLOCK_EPSILON:
			_end()
	var in_range := _running and ship.global_position.distance_to(_ward.global_position) <= cfg.beam_range
	if in_range:
		_projector_open = minf(_projector_open + delta / maxf(cfg.projector_unfold_seconds, 0.001), 1.0)
	else:
		_projector_open = maxf(_projector_open - delta / maxf(cfg.projector_fold_seconds, 0.001), 0.0)
	ship.set_projector_open(_projector_open)
	if not in_range:
		ship.hide_tether()
		return
	ship.show_tether(_ward.global_position, SupportShip.TETHER_COLOR)
	_tick_shield(ship, cfg)


func cancel() -> void:
	super.cancel()
	_end()
	_projector_open = 0.0
	var ship := actor as SupportShip
	if ship != null and is_instance_valid(ship) and ship.is_inside_tree():
		ship.fold_projector()


func busy() -> bool:
	return super.busy() or _running


## The partner of the running ward, or null.
func ward() -> BaseEnemy:
	return _ward if _running else null


## The shield this action is sustaining, or null.
func shield() -> EnemyShield:
	return _shield if _shield != null and is_instance_valid(_shield) else null


func projector_open() -> float:
	return _projector_open


# --- internals --------------------------------------------------------------------------------------------------------------

func _start_ward(params: Dictionary) -> bool:
	var ship := actor as SupportShip
	if _running or ship == null:
		return false
	var wanted := StringName(String(params.get("target", WARD_DEFAULTS["target"])))
	if wanted == &"":
		return false
	var partner := live_spawn(wanted) as BaseEnemy
	if partner == null or partner == ship or partner is SupportShip or partner.hurt_box == null:
		return false
	if partner.health == null or partner.health.current_health <= 0:
		return false
	if partner.has_method(&"accepts_ward") and not partner.call(&"accepts_ward"):
		return false
	var seconds := float(params.get("seconds", WARD_DEFAULTS["seconds"]))
	if seconds <= 0.0:
		seconds = ship.config.route_ward_seconds
	_ward = partner
	_shield = null
	_end_time = follower.route_time() + seconds
	_running = true
	return true


func _ward_alive() -> bool:
	return _ward != null and is_instance_valid(_ward) and _ward.is_inside_tree() and not _ward.is_queued_for_deletion() \
			and _ward.health != null and _ward.health.current_health > 0


## Projects the shield once the dish is fully open (never over another absorber), then sustains it toward the player.
func _tick_shield(ship: SupportShip, cfg: SupportShipConfig) -> void:
	if _shield != null and not is_instance_valid(_shield):
		_shield = null
	if _shield == null:
		if _projector_open < 1.0 or _ward.hurt_box.has_absorber():
			return
		var arc := cfg.assault_shield_arc_deg if EnemyWorld.has_view_rect(ship.get_tree()) else cfg.shield_arc_deg
		_shield = ship.project_shield(_ward, arc)
		if _shield == null:
			return
		_shield.lapsed.connect(_on_shield_lapsed.bind(_shield))
	var target := TargetInfo.player(ship.get_tree())
	_shield.sustain(target.position if target.has_target else _ward.global_position + _shield.facing() * 100.0)


func _on_shield_lapsed(which: EnemyShield) -> void:
	if which == _shield:
		_shield = null


func _end() -> void:
	if not _running:
		return
	_running = false
	_ward = null
	_shield = null
	var ship := actor as SupportShip
	if ship != null and is_instance_valid(ship) and ship.is_inside_tree():
		ship.hide_tether()
