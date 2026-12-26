## The Support Ship's brain (docs/plans/cmufs7elw001pnm2xr3b6fteb/3-plan.md §2.11-§2.12; tasks t10 shell, t11 ward and
## follow; build choices in docs/plans/cmv9szqlz002bqs2x0h47xa3x/3-plan.md).
##
## Phases (IDEAS §4 vocabulary in brackets):
##   SEEK_WARD  [SEARCH]     no ward: holds `follow_distance` from the nearest live ally (any `BaseEnemy`, never another
##                           support), or stands still with none. With a view rect (Assault) the hold point is clamped
##                           into the view, and after `no_ward_grace` s without a ward spent inside the view it
##                           DISENGAGEs.
##   FOLLOW     [POSITION]   shadows its ward on a soft anchor behind it (away from the player), jinks, breaks contact
##                           when the player comes inside `evade_radius`, faces the ward. Never pursues the player.
##   DISENGAGE  [DISENGAGE]  Assault only: the budget ran out (or the grace did). Release the corridor, curve away toward
##                           the nearest corridor edge at `exit_speed`, freed once outside the projectile rect (the
##                           Bomber's exit). It has no telegraphed attack, so nothing defers the exit.
##   ESCORT     [SUPPORT]    t13: the ward fell to `escort_hp_ratio` of its health (and its per-ward cooldown has run). Every
##                           tick the brain offers the ward a tow away from the player (`accept_tow`; a ward that is boosting
##                           or in a telegraphed phase refuses, and then the escort only interposes), the ship sits on the
##                           interpose point between ward and player (view-clamped in Assault, no jink, no evasion), and the
##                           ward's ProjectedShield is a 360° bubble. Ends at `escort_release_ratio` of health, a lost ward,
##                           `escort_safe_distance` from the player or `escort_max_seconds`; the ward's cooldown starts then.
##   IDLE       [SEARCH]     Open Space only (t15): a slow ring orbit of `idle_radius` round `patrol_anchor`; no ward, the dish folded.
##                           Phase 14 t13: with `idle_profile` ESCORT it circles the best ward candidate instead (no claim; re-chosen
##                           every `idle_host_period` s), and the ring only while there is none.
##   NOTICING   [SEARCH]     a beat (`notice_time`): it stops and faces the player, then SEEK_WARD.
##   RETURNING  [REPOSITION] `arrive` back at `patrol_anchor`, then IDLE. It has no protected phase, so nothing delays it (an
##                           escort in progress ends and its bubble is undone). Hub idle (epic §2.16): `AnchorIdle` runs ahead of
##                           the phase dispatch on the support-player distance; `lose_radius` is above `escort_safe_distance +
##                           follow_distance + interpose_distance`, so its own cycle never reads as losing the player.
##
## The ward: chosen among candidates (`is_candidate`) by `threat_score`, held at least `min_ward_seconds`, then replaced
## only by a candidate scoring `ward_switch_margin` × as much. Claimed through the meta `CLAIM_META` so two supports never
## share one. Lost (freed, killed, railed, out of `ward_keep_radius`, out of the Assault view band) → dropped and a new one
## picked on the next tick. `_set_ward()` is the only writer of `ward`, the claim and the `tree_exiting` connection.
##
## Rails: `on_suspended()` drops the ward and folds the projector. The ship has no weapon, so there is no rail
## fallback.
##
## Requests only (single-writer gate): the writes on the mover are `arrive`, `request_velocity`, `face_toward`,
## `max_speed` and `release_constraint()` on DISENGAGE.
class_name SupportShipBrain
extends EnemyBrain

enum Phase { SEEK_WARD, FOLLOW, ESCORT, DISENGAGE, IDLE, NOTICING, RETURNING }

## Emitted on every transition, with the phase entered.
signal phase_changed(new_phase: int)
## Emitted on every change of ward, with the new ward; null when the ward was lost or dropped. A loss followed by a
## re-pick emits null, then the new ward.
signal ward_changed(new_ward: Node)
## Emitted for every repair pulse that restored HP: the ward and the HP it gained.
signal repaired(ward: Node, amount: int)

## DISENGAGE seeks a point this far beyond the chosen edge (px).
const EXIT_OVERSHOOT := 64.0
## Below this speed the heading is read from the actor's rotation instead of its velocity (px/s).
const HEADING_MIN_SPEED := 1.0
## The ship stops closing inside this distance of its SEEK_WARD hold point (px).
const HOLD_TOLERANCE := 12.0
## The ward's meta holding the instance id of the support that claimed it.
const CLAIM_META := &"support_claim"
## The distance to the player (px) at which a candidate's threat is halved.
const THREAT_DISTANCE_SCALE := 600.0
## The soft anchor's spring (1/s): near the anchor the seek speed is `distance × FOLLOW_GAIN`, so the jink and the
## evasion are visible against it; far away it is the full-speed `arrive`. Judgement (t11 plan).
const FOLLOW_GAIN := 2.0
## Inside this fraction of `evade_radius` only the escape steers; between it and `evade_radius` the anchor gives way
## linearly.
const EVADE_FULL_FRACTION := 0.8
## The escape's sideways share (`Steering.break_contact`'s `lateral_weight`; doubled for a closing threat). The default 0.6
## leaves ~154 px/s of radial escape at `evade_speed` 240 against a closing player, slower than a 200 px/s one; 0.3 leaves
## ~206 px/s. t11 plan, review round 2.
const EVADE_LATERAL_WEIGHT := 0.3
## The tether flashes pale green this long after a repair pulse (s).
const REPAIR_FLASH_SECONDS := 0.15
## The shield's radius is the ward's hull radius plus this (px), and the radius used when the hull has no shape.
const SHIELD_RADIUS_MARGIN := 6.0
const DEFAULT_HULL_RADIUS := 34.0
## ESCORT's seek speed toward the interpose point is `distance × ESCORT_GAIN`, capped at `max_speed`: stiffer than FOLLOW's
## spring because the point runs away with the towed ward. Judgement (t13).
const ESCORT_GAIN := 6.0
## The shield arc of a bubble (`EnemyShield.arc_deg` >= 360 covers every direction).
const BUBBLE_ARC_DEG := 360.0
## `idle_phase_offset` is drawn from ±this (rad).
const MAX_IDLE_PHASE_OFFSET := 0.35

## An `ALLY_DAMAGED` message switches the ward directly when its health fraction is at most this (Phase 14 t8).
const DAMAGED_WARD_FRACTION := 0.75
## The clock rule: a hold, cooldown or grace is over at `>= limit - this`.
const CLOCK_EPS := 1e-6

## Set by `support_ship.gd` before the first tick. A fresh default keeps a bare brain steppable.
var config: SupportShipConfig = SupportShipConfig.new()
## Built on the first tick. Null before it. Inactive (never expires) outside Assault.
var budget: EngagementBudget

var phase: Phase = Phase.SEEK_WARD
## Test seam: a spawned support starts already working, skipping the hub idle. Real hub spawns never set it. Assault
## ignores it: `EngagementBudget.active` decides there.
var start_engaged: bool = false
## The hub idle's ring centre. `Vector2.INF` (unset) means "not set": `_start()` then defaults it to the spawn position.
var patrol_anchor: Vector2 = Vector2.INF
## Open Space only (`budget.active == false` and not `start_engaged`); null otherwise. Built once, in `_start()`.
var anchor_idle: AnchorIdle
## This support's offset on the idle ring (rad), drawn from `rng` when the idle starts (never for an engaged one).
var idle_phase_offset: float = 0.0
## The ally being supported, or null. Read it through `has_ward()`; written only by `_set_ward()` (a test may assign it
## directly; `_set_ward(null)` tolerates a ward it never claimed or connected).
var ward: BaseEnemy = null
## The current ward's threat score, refreshed every tick.
var ward_score: float = 0.0
## Seconds since the current ward was selected.
var ward_held_for: float = 0.0
## Non-null selections so far.
var wards_selected: int = 0
## The FOLLOW target this tick (after the Assault clamp); `Vector2.INF` with no ward.
var anchor: Vector2 = Vector2.INF
## ±1, drawn at each selection: which side of the ward line the anchor sits on, and the evasion's side.
var follow_side: float = 1.0
## ±1, the jink's current direction across the ward line; redrawn every `jink_period`.
var jink_sign: float = 1.0
## 0 = folded, 1 = unfolded: the dish. Rises while supporting over `projector_unfold_seconds`, falls over `projector_fold_seconds`.
var projector_open: float = 0.0
## HP restored so far this life, against `repair_budget`.
var repair_spent: int = 0
## The shield this support projects on its current ward, or null. The ward owns it (it is the ward's child); this
## reference only says whether one needs creating. Cleared on a ward change and when the shield lapses.
var shield: EnemyShield = null

## Seconds the line to the ward has been blocked without a break, over supporting ticks. Above `config.shield_sight_grace`
## no shield is projected or sustained.
var _line_blocked_for: float = 0.0
var _started: bool = false
var _phase_time: float = 0.0
var _exit_point: Vector2 = Vector2.ZERO
var _expiry_seen: bool = false
var _jink_clock: float = 0.0
var _repair_clock: float = 0.0
var _repair_flash_left: float = 0.0
## Seconds without a ward spent inside the Assault view (the grace clock).
var _no_ward_time: float = 0.0
## The exact callable connected to the ward's `tree_exiting`, so the disconnect is guarded and exact.
var _ward_exit_cb: Callable = Callable()
## The accumulated clock the escort cooldowns are read against.
var _clock: float = 0.0
## Ward instance id -> `_clock` value before which that ward is not escorted again.
var _escort_ready_at: Dictionary = {}
## Instance id of the ward being escorted (0 when none): the escort's side effects (the bubble, the cooldown) are undone
## exactly once, by `_end_escort_effects()`.
var _escort_ward_id: int = 0
## True from a damage-switch (`_read_comms()`) until one repair lands on that ward, `config.damaged_ward_hold` passes, or the ward is
## lost or stops being a candidate: `_update_selection()` is skipped meanwhile.
var _damage_hold: bool = false
var _damage_hold_since: float = 0.0
## `_clock` of the last damage-switch (any message type); the cooldown is the channel's `react_cooldown`.
var _damage_switch_at: float = -INF
## Phase 14 t13 (plan §2.12): the ally the IDLE ESCORT circles (`best_candidate()`, never claimed), or null (the ring line), and the
## time left until it is chosen again (0 = on the next IDLE tick).
var _idle_escort_host: BaseEnemy = null
var _idle_host_left: float = 0.0


func tick(delta: float) -> void:
	if not _started:
		_start()
	_phase_time += delta
	_clock += delta
	_read_comms()
	if budget.update(delta) and not _expiry_seen:
		_expiry_seen = true
		if phase != Phase.DISENGAGE:
			enter_phase(Phase.DISENGAGE)
	if phase == Phase.DISENGAGE:
		_tick_disengage(delta)
		_tick_support(delta)
		return

	if anchor_idle != null:
		_tick_anchor_idle(delta)
	if _is_calm():
		match phase:
			Phase.IDLE: _tick_idle(delta)
			Phase.NOTICING: _tick_noticing()
			Phase.RETURNING: _tick_returning()
		_tick_support(delta)
		return

	if ward != null and not _ward_still_valid():
		_set_ward(null)
		if phase == Phase.ESCORT:
			enter_phase(Phase.FOLLOW)  # the ward is lost: the escort is over, the retarget below picks the next one
	if _damage_hold and not _damage_hold_holds():
		_damage_hold = false
	if phase != Phase.ESCORT and not _damage_hold:  # an escort keeps its ward whatever scores higher; so does a damage-switch
		_update_selection()

	if has_ward():
		ward_held_for += delta
		_no_ward_time = 0.0
		if phase != Phase.FOLLOW and phase != Phase.ESCORT:
			enter_phase(Phase.FOLLOW)
		if phase == Phase.FOLLOW and _escort_due():
			enter_phase(Phase.ESCORT)
	else:
		if phase != Phase.SEEK_WARD:
			enter_phase(Phase.SEEK_WARD)
		if budget.active and _inside_view(actor.global_position, config.view_band):
			_no_ward_time += delta
			if _no_ward_time >= config.no_ward_grace:
				enter_phase(Phase.DISENGAGE)
				_tick_disengage(delta)
				_tick_support(delta)
				return

	match phase:
		Phase.SEEK_WARD: _tick_seek_ward()
		Phase.FOLLOW: _tick_follow(delta)
		Phase.ESCORT: _tick_escort()
	_tick_support(delta)


func comms_kind() -> StringName:
	return &"support"


## Test seam and the one place a transition happens: runs `p`'s entry code, then emits.
func enter_phase(p: Phase) -> void:
	if not _started:
		_start()
	if phase == Phase.ESCORT and p != Phase.ESCORT:
		_end_escort_effects()
	phase = p
	_phase_time = 0.0
	if p == Phase.IDLE:
		_idle_host_left = 0.0  # the idle escort host is chosen on IDLE entry (Phase 14 t13)
		reset_idle_profile()
	if p == Phase.DISENGAGE:
		_enter_disengage()
	elif p == Phase.IDLE or p == Phase.NOTICING or p == Phase.RETURNING:
		_set_ward(null)
	elif p == Phase.ESCORT:
		_begin_escort()
	phase_changed.emit(p)


## `BaseEnemy.suspend_ai()`: a rail or a route took the enemy over. Drop the ward and fold the dish; there is no weapon (on a route a
## `ward` cue shields a named partner, `support_ship_route_actions.gd`, Phase 15 t15).
func on_suspended() -> void:
	anchor_idle = null  # a rail owns the motion: no idle
	_set_ward(null)
	projector_open = 0.0
	_repair_flash_left = 0.0
	if actor is SupportShip:
		(actor as SupportShip).fold_projector()


func _exit_tree() -> void:
	_set_ward(null)


func _start() -> void:
	_started = true
	budget = EngagementBudget.new(config.engage_seconds, get_tree())
	if not patrol_anchor.is_finite():
		patrol_anchor = actor.global_position
	if not budget.active and not start_engaged:
		anchor_idle = new_anchor_idle(patrol_anchor, config.perceive_radius, config.lose_radius, config.notice_time, config.idle_radius)
		idle_phase_offset = rng.randf_range(-MAX_IDLE_PHASE_OFFSET, MAX_IDLE_PHASE_OFFSET)
		enter_phase(Phase.IDLE)


# ── Hub idle (t15; epic §2.16) ────────────────────────────────────────────────────────────────────

## The meta-state that decides whether the support is patrolling, noticing or working, run once a tick ahead of the phase
## dispatch. It has no protected phase: every transition is taken at once.
func _tick_anchor_idle(delta: float) -> void:
	var target := TargetInfo.player(get_tree())
	match anchor_idle.update(delta, actor.global_position, target):
		AnchorIdle.State.IDLE:
			if phase != Phase.IDLE:
				enter_phase(Phase.IDLE)
		AnchorIdle.State.NOTICING:
			if phase != Phase.NOTICING:
				enter_phase(Phase.NOTICING)
		AnchorIdle.State.COMBAT:
			# From NOTICING only: any other phase is already working.
			if phase == Phase.NOTICING:
				enter_phase(Phase.SEEK_WARD)
		AnchorIdle.State.RETURNING:
			if phase != Phase.RETURNING:
				enter_phase(Phase.RETURNING)


func _is_calm() -> bool:
	return phase == Phase.IDLE or phase == Phase.NOTICING or phase == Phase.RETURNING


## Phase 14 t13 (plan §2.12): with `config.idle_profile` ESCORT, circles the best ward candidate at `idle_escort_radius` (chosen on
## IDLE entry and every `idle_host_period` s; no claim is taken, so a working support is never refused a ward), and flies the ring
## line while there is none. RING: the ring line.
func _tick_idle(delta: float) -> void:
	if config.idle_profile == IdleProfile.Kind.ESCORT:
		_idle_host_left -= delta
		if _idle_host_left <= 1e-6:
			_idle_host_left = config.idle_host_period
			_idle_escort_host = best_candidate()
		if is_instance_valid(_idle_escort_host) and not _idle_escort_host.is_queued_for_deletion():
			if idle_profile == null:
				idle_profile = IdleProfile.new(IdleProfile.Kind.ESCORT, patrol_anchor, config.idle_radius, config.idle_speed,
						config.max_speed, rng_seed)
				idle_profile.escort_radius = config.idle_escort_radius
			idle_profile.host = _idle_escort_host
			idle_profile.tick(delta, mover, actor.global_position)
			return
	mover.orbit(patrol_anchor, config.idle_radius, idle_phase_offset + config.idle_speed * _phase_time, config.max_speed)


func _tick_noticing() -> void:
	mover.request_velocity(Vector2.ZERO)
	var target := TargetInfo.player(get_tree())
	if target.has_target:
		mover.face_toward(target.position)


func _tick_returning() -> void:
	return_home(anchor_idle, patrol_anchor, config.max_speed)


# ── Squad reactions (Phase 14 t8) ───────────────────────────────────────────────────────────────

## Drains the inbox once per tick, in every phase. `ALLY_DAMAGED` (health fraction at most `DAMAGED_WARD_FRACTION`) and `RETREAT` switch the
## ward straight to a legal candidate sender, bypassing `min_ward_seconds` and `ward_switch_margin`, and hold it (`damaged_ward_hold`).
## Acted on only in combat and outside ESCORT (SEEK_WARD / FOLLOW); read anywhere else (calm, ESCORT, DISENGAGE) it is consumed and
## dropped, so a message posted earlier never fires at a later phase's entry. One switch per the channel's `react_cooldown`, whichever type.
func _read_comms() -> void:
	if comms == null:
		return
	var damaged := inbox(SquadComms.Type.ALLY_DAMAGED)
	var retreating := inbox(SquadComms.Type.RETREAT)
	if phase != Phase.SEEK_WARD and phase != Phase.FOLLOW:
		return
	if _clock - _damage_switch_at < comms.react_cooldown - CLOCK_EPS:
		return
	for msg: SquadComms.Message in damaged:
		if msg.value <= DAMAGED_WARD_FRACTION + CLOCK_EPS and _switch_to_sender(msg, SquadComms.Type.ALLY_DAMAGED):
			return
	for msg: SquadComms.Message in retreating:
		if _switch_to_sender(msg, SquadComms.Type.RETREAT):
			return


## The direct switch: true when the message's sender was a legal, different ward and is now held.
func _switch_to_sender(msg: SquadComms.Message, type: int) -> bool:
	if not is_instance_valid(msg.sender):
		return false
	# A brain's own post names the brain (`EnemyBrain.post()`), the encounter's names the ship.
	var node: Node = msg.sender
	if node is EnemyBrain:
		node = (node as EnemyBrain).actor
	if not is_instance_valid(node):
		return false
	var sender := node as BaseEnemy
	if sender == null or sender == ward or not is_candidate(sender):
		return false
	reacted(type)
	_damage_switch_at = _clock
	_set_ward(sender)
	_damage_hold = config.damaged_ward_hold > 0.0
	_damage_hold_since = _clock
	return true


## The hold is still on: the ward is a candidate and `damaged_ward_hold` has not passed. A repair ends it (`_tick_repair`).
func _damage_hold_holds() -> bool:
	if not has_ward() or not is_candidate(ward):
		return false
	return _clock - _damage_hold_since < config.damaged_ward_hold - CLOCK_EPS


# ── The ward ────────────────────────────────────────────────────────────────────────────────────

func has_ward() -> bool:
	return ward != null and is_instance_valid(ward)


## The §2.12 filter, in its order: a `BaseEnemy`, not this ship, not a support, AI-driven (brain + mover, not on a
## rail), alive, not queued, a combatant (`counts_toward_wave_clear`), worth at least `ward_min_score`, within
## `ward_search_radius`, in Assault inside `view.grow(ward_view_band)`, and not claimed by another live support.
func is_candidate(e: BaseEnemy) -> bool:
	if e == null or not is_instance_valid(e) or e == actor or e is SupportShip:
		return false
	# A hull that answers `accepts_ward() == false` (the Carrier: a shield on an armoured hull would never absorb) is never a ward.
	if e.has_method(&"accepts_ward") and not e.accepts_ward():
		return false
	if not e.is_ai_driven() or e.is_queued_for_deletion() or e.health == null or e.health.current_health <= 0:
		return false
	if not e.counts_toward_wave_clear or e.score_value < config.ward_min_score:
		return false
	if actor.global_position.distance_to(e.global_position) > config.ward_search_radius:
		return false
	if EnemyWorld.has_view_rect(get_tree()) and not _inside_view(e.global_position, config.ward_view_band):
		return false
	return not _claimed_by_another(e)


## `score_value × 1 / (1 + d_player / 600) × (1 + (1 − hp_fraction))`: kind weight, closeness to the player, damage
## taken. `d_player` is 0 with no player.
func threat_score(e: BaseEnemy) -> float:
	var target := TargetInfo.player(get_tree())
	var d_player := target.position.distance_to(e.global_position) if target.has_target else 0.0
	var hp_fraction := 1.0
	if e.health != null and e.health.max_health > 0:
		hp_fraction = float(e.health.current_health) / float(e.health.max_health)
	return float(e.score_value) / (1.0 + d_player / THREAT_DISTANCE_SCALE) * (1.0 + (1.0 - hp_fraction))


## The highest-scoring candidate, or null. Ties keep scan order.
func best_candidate() -> BaseEnemy:
	var best: BaseEnemy = null
	var best_score := -INF
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var e := node as BaseEnemy
		if e == null or not is_candidate(e):
			continue
		var s := threat_score(e)
		if s > best_score:
			best_score = s
			best = e
	return best


## §2.12 `is_supporting()`: a valid ward within `beam_range`; with a view rect, this ship inside `view.grow(view_band)`
## and the ward inside `view.grow(ward_view_band)`.
func is_supporting() -> bool:
	if not has_ward() or ward.is_queued_for_deletion():
		return false
	if actor.global_position.distance_to(ward.global_position) > config.beam_range:
		return false
	if EnemyWorld.has_view_rect(get_tree()):
		if not _inside_view(actor.global_position, config.view_band):
			return false
		if not _inside_view(ward.global_position, config.ward_view_band):
			return false
	return true


## The nearest live ally that is not another support, or null (the SEEK_WARD hold; any `BaseEnemy`, candidate or not).
func nearest_ally() -> BaseEnemy:
	var best: BaseEnemy = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group("enemies"):
		var ally := node as BaseEnemy
		if ally == null or ally == actor or ally is SupportShip or ally.is_queued_for_deletion():
			continue
		var d := actor.global_position.distance_squared_to(ally.global_position)
		if d < best_d:
			best_d = d
			best = ally
	return best


## No ward → take the best candidate. A ward held at least `min_ward_seconds` → switch only to a candidate scoring at
## least `ward_switch_margin` × the ward's own (refreshed) score.
func _update_selection() -> void:
	if not has_ward():
		var first := best_candidate()
		if first != null:
			_set_ward(first)
		return
	ward_score = threat_score(ward)
	if ward_held_for < config.min_ward_seconds:
		return
	var best := best_candidate()
	if best != null and best != ward and threat_score(best) >= config.ward_switch_margin * ward_score:
		_set_ward(best)


## Still a ward this tick: alive, AI-driven (not railed), inside `ward_keep_radius`, and in Assault inside
## `view.grow(ward_view_band)`. The minimum hold does not protect a lost ward.
func _ward_still_valid() -> bool:
	if not has_ward() or ward.is_queued_for_deletion() or not ward.is_inside_tree():
		return false
	if ward.health == null or ward.health.current_health <= 0 or not ward.is_ai_driven():
		return false
	if actor.global_position.distance_to(ward.global_position) > config.ward_keep_radius:
		return false
	if EnemyWorld.has_view_rect(get_tree()) and not _inside_view(ward.global_position, config.ward_view_band):
		return false
	return true


func _claimed_by_another(e: BaseEnemy) -> bool:
	if not e.has_meta(CLAIM_META):
		return false
	var id: int = e.get_meta(CLAIM_META)
	if id == 0 or id == actor.get_instance_id():
		return false
	return instance_from_id(id) != null


## The only writer of `ward`, its claim and its `tree_exiting` connection.
func _set_ward(new_ward: BaseEnemy) -> void:
	var old: BaseEnemy = ward if has_ward() else null
	if old == new_ward and new_ward != null:
		return
	_end_escort_effects()
	_damage_hold = false  # any change of ward ends the hold; `_switch_to_sender()` sets it after this call
	if old != null:
		if _ward_exit_cb.is_valid() and old.tree_exiting.is_connected(_ward_exit_cb):
			old.tree_exiting.disconnect(_ward_exit_cb)
		if actor != null and old.has_meta(CLAIM_META) and old.get_meta(CLAIM_META) == actor.get_instance_id():
			old.remove_meta(CLAIM_META)
	_ward_exit_cb = Callable()
	ward = new_ward
	ward_held_for = 0.0
	ward_score = 0.0
	_repair_clock = 0.0
	_line_blocked_for = 0.0
	shield = null  # the old ward's shield is no longer sustained: it lapses on its own
	if new_ward != null:
		new_ward.set_meta(CLAIM_META, actor.get_instance_id())
		_ward_exit_cb = _on_ward_tree_exiting.bind(new_ward)
		new_ward.tree_exiting.connect(_ward_exit_cb)
		follow_side = -1.0 if rng.randf() < 0.5 else 1.0
		jink_sign = -1.0 if rng.randf() < 0.5 else 1.0
		_jink_clock = 0.0
		wards_selected += 1
		ward_score = threat_score(new_ward)
	else:
		anchor = Vector2.INF
	if old != new_ward:
		ward_changed.emit(new_ward)


func _on_ward_tree_exiting(which: BaseEnemy) -> void:
	if which == ward:
		_set_ward(null)


# ── Motion ──────────────────────────────────────────────────────────────────────────────────────

## Soft anchor behind the ward (away from the player), a spring seek toward it, a sideways jink, and inside
## `evade_radius` a break-contact escape that the anchor gives way to. One request; the mover caps the sum.
func _tick_follow(delta: float) -> void:
	var pos := actor.global_position
	var ward_pos := ward.global_position
	var target := TargetInfo.player(get_tree())
	var away := Vector2.ZERO
	if target.has_target:
		away = (ward_pos - target.position).normalized()
	if away == Vector2.ZERO:
		away = (pos - ward_pos).normalized()
	if away == Vector2.ZERO:
		away = Vector2.UP
	var lateral := away.orthogonal()
	var raw := ward_pos + away * config.follow_distance + lateral * config.follow_lateral * follow_side
	anchor = _clamp_into_view(raw)

	_jink_clock += delta
	if config.jink_period > 0.0 and _jink_clock >= config.jink_period:
		_jink_clock -= config.jink_period
		jink_sign = -1.0 if rng.randf() < 0.5 else 1.0

	var decel := mover.braking if mover.braking > 0.0 else mover.acceleration
	var seek_speed := minf(config.max_speed, pos.distance_to(anchor) * FOLLOW_GAIN)
	var move := Steering.arrive(pos, actor.velocity, anchor, seek_speed, decel)
	move += lateral * jink_sign * config.jink_strength

	if target.has_target:
		var d_player := pos.distance_to(target.position)
		if d_player < config.evade_radius:
			var full := EVADE_FULL_FRACTION * config.evade_radius
			var band := config.evade_radius - full
			var w := clampf((d_player - full) / band, 0.0, 1.0) if band > 0.0 else 0.0
			move *= w
			var to_player := (target.position - pos).normalized()
			var toward := move.dot(to_player)
			if toward > 0.0:
				move -= to_player * toward
			move += Steering.break_contact(pos, target.position, target.velocity, follow_side, config.evade_speed,
					EVADE_LATERAL_WEIGHT)

	mover.request_velocity(move)
	mover.face_toward(ward_pos)


func _tick_seek_ward() -> void:
	var ally := nearest_ally()
	var pos := actor.global_position
	var hold_point: Vector2
	if ally == null:
		if not EnemyWorld.has_view_rect(get_tree()):
			mover.request_velocity(Vector2.ZERO)
			return
		hold_point = _clamp_into_view(pos)
	else:
		var away := pos - ally.global_position
		var dir := away.normalized() if away.length_squared() > 1e-6 else Vector2.UP
		hold_point = _clamp_into_view(ally.global_position + dir * config.follow_distance)
	if pos.distance_to(hold_point) <= HOLD_TOLERANCE:
		mover.request_velocity(Vector2.ZERO)
	else:
		mover.arrive(hold_point, config.max_speed)


## With a view rect (Assault), `p` clamped component-wise into `view.grow(−view_margin)`; unchanged otherwise.
func _clamp_into_view(p: Vector2) -> Vector2:
	if not EnemyWorld.has_view_rect(get_tree()):
		return p
	var r := EnemyWorld.view_rect(get_tree()).grow(-config.view_margin)
	return Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))


## True when `p` is inside `view.grow(band)`; always true with no view rect.
func _inside_view(p: Vector2, band: float) -> bool:
	if not EnemyWorld.has_view_rect(get_tree()):
		return true
	return EnemyWorld.view_rect(get_tree()).grow(band).has_point(p)


func _enter_disengage() -> void:
	_set_ward(null)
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


## Deliberately strict `<`/`>` against the rect's edges, not `Rect2.has_point()` (half-open). The curve's rate is
## capped by what the mover's acceleration can follow at exit speed.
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


# ── Support: the dish, the repair pulse and the projected shield (t12) ──────────────────────────────

## Every tick: while `is_supporting()` the dish unfolds, the tether is drawn, a pulse repairs the ward every
## `repair_period` and, once the dish is fully open, the ward carries a `ProjectedShield` that this ship sustains.
## A blocked line stops the pulses at once and the shield after `shield_sight_grace` (the dish stays open).
## Anything else folds the dish and stops feeding the shield, which then lapses on its own (it belongs to the ward).
func _tick_support(delta: float) -> void:
	var ship := actor as SupportShip
	var supporting := is_supporting()
	_repair_flash_left = maxf(0.0, _repair_flash_left - delta)
	if supporting:
		projector_open = minf(projector_open + delta / maxf(config.projector_unfold_seconds, 0.001), 1.0)
	else:
		projector_open = maxf(projector_open - delta / maxf(config.projector_fold_seconds, 0.001), 0.0)
		_repair_flash_left = 0.0
	if ship != null:
		ship.set_projector_open(projector_open)
		if not supporting:
			ship.hide_tether()
	if not supporting:
		return

	var line_clear := _line_clear()
	_tick_repair(delta, line_clear)
	_tick_shield(delta, line_clear)
	if ship != null:
		var color := SupportShip.TETHER_COLOR
		if _repair_flash_left > 0.0:
			color = SupportShip.TETHER_REPAIR_COLOR
		elif not line_clear:
			color.a = SupportShip.TETHER_DIM_ALPHA
		ship.show_tether(ward.global_position, color, phase == Phase.ESCORT)


## No blocker (an asteroid or a wreck) between the support and its ward. One ray per supporting tick, on the brain's physics tick.
func _line_clear() -> bool:
	if not actor.is_inside_tree():
		return true
	var exclude: Array[RID] = [actor.get_rid(), ward.get_rid()]
	return LineOfSight.clear(actor.get_world_2d().direct_space_state, actor.global_position, ward.global_position, exclude)


## One pulse per `repair_period` of supporting time: `round(max_health × repair_fraction)` HP (at least 1), never more
## than the budget left. Plates are never repaired: `repair()` heals the hull `Health` only.
func _tick_repair(delta: float, line_clear: bool) -> void:
	_repair_clock += delta
	if _repair_clock < config.repair_period:
		return
	_repair_clock -= config.repair_period
	var left := config.repair_budget - repair_spent
	if left <= 0 or not line_clear or not ward.can_be_repaired():
		return
	var amount := mini(maxi(1, roundi(float(ward.health.max_health) * config.repair_fraction)), left)
	var gained := ward.repair(amount)
	if gained <= 0:
		return
	repair_spent += gained
	_damage_hold = false  # the damage-switched ward got its repair
	_repair_flash_left = REPAIR_FLASH_SECONDS
	repaired.emit(ward, gained)


## Creates the ProjectedShield once the dish is open, then feeds it the player's position every tick. A line blocked for
## more than `shield_sight_grace` does neither: the shield misses its heartbeat and lapses, and a clear line projects a new one.
func _tick_shield(delta: float, line_clear: bool) -> void:
	if shield != null and not is_instance_valid(shield):
		shield = null
	_line_blocked_for = 0.0 if line_clear else _line_blocked_for + delta
	if _line_blocked_for > config.shield_sight_grace + CLOCK_EPS:
		return
	if shield == null:
		if projector_open < 1.0:
			return
		shield = _make_shield()
		if shield == null:
			return
	shield.arc_deg = _shield_arc()
	var target := TargetInfo.player(get_tree())
	shield.sustain(target.position if target.has_target else ward.global_position + shield.facing() * 100.0)


## An `EnemyShield` in sustain mode on the ward's hurtbox, or null when another absorber holds the slot (the projection
## is skipped and the shield freed). Built by the root's `SupportShip.project_shield()` (the seam a route `ward` cue shares, Phase 15
## t15); the root's config is this brain's.
func _make_shield() -> EnemyShield:
	var ship := actor as SupportShip
	if ship == null:
		return null
	var s := ship.project_shield(ward, _shield_arc())
	if s == null:
		return null
	s.lapsed.connect(_on_shield_lapsed.bind(s))
	return s


func _on_shield_lapsed(which: EnemyShield) -> void:
	if which == shield:
		shield = null


# ── Emergency escort (t13) ──────────────────────────────────────────────────────────────────────

## The arc the projected shield has right now: a bubble during an escort, else the mode's arc.
func _shield_arc() -> float:
	if phase == Phase.ESCORT:
		return BUBBLE_ARC_DEG
	return _normal_arc()


func _normal_arc() -> float:
	return config.assault_shield_arc_deg if EnemyWorld.has_view_rect(get_tree()) else config.shield_arc_deg


## FOLLOW's trigger: the ward is at or below `escort_hp_ratio` of its health and its cooldown has run.
func _escort_due() -> bool:
	if ward.health == null or ward.health.max_health <= 0:
		return false
	if float(ward.health.current_health) / float(ward.health.max_health) > config.escort_hp_ratio:
		return false
	return _clock >= float(_escort_ready_at.get(ward.get_instance_id(), 0.0))


func _begin_escort() -> void:
	_escort_ward_id = ward.get_instance_id() if has_ward() else 0
	if shield != null and is_instance_valid(shield):
		shield.arc_deg = BUBBLE_ARC_DEG


## Undoes the escort's effects once: starts the ward's cooldown and gives its shield the mode's arc back.
func _end_escort_effects() -> void:
	if _escort_ward_id == 0:
		return
	_escort_ready_at[_escort_ward_id] = _clock + config.escort_cooldown
	_escort_ward_id = 0
	if shield != null and is_instance_valid(shield):
		shield.arc_deg = _normal_arc()


## One ESCORT tick: end rules, then the tow offered to the ward (refused while it is boosting or committed to a
## telegraphed attack, in which case the ship only interposes), then the move to the interpose point.
func _tick_escort() -> void:
	var target := TargetInfo.player(get_tree())
	var ward_pos := ward.global_position
	var healthy := ward.health != null and ward.health.max_health > 0 \
			and float(ward.health.current_health) / float(ward.health.max_health) >= config.escort_release_ratio
	var safe := target.has_target and ward_pos.distance_to(target.position) >= config.escort_safe_distance
	if healthy or safe or _phase_time >= config.escort_max_seconds:
		enter_phase(Phase.FOLLOW)
		_tick_follow(0.0)
		return
	if not target.has_target:
		mover.request_velocity(Vector2.ZERO)
		mover.face_toward(ward_pos)
		return

	var away := (ward_pos - target.position).normalized()
	if away == Vector2.ZERO:
		away = (actor.global_position - ward_pos).normalized()
	if away == Vector2.ZERO:
		away = Vector2.UP
	ward.accept_tow(away * config.escort_tow_ratio * ward.ai_mover_max_speed())

	anchor = _clamp_into_view(ward_pos - away * config.interpose_distance)
	var to_anchor := anchor - actor.global_position
	var speed := minf(config.max_speed, to_anchor.length() * ESCORT_GAIN)
	mover.request_velocity(to_anchor.normalized() * speed)
	mover.face_toward(ward_pos)
