extends RouteActions
## The Twin-Laser Drone's route actions (Phase 15 t16, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.17; task plan
## docs/plans/cmxw5vw4h003jpk2xb1sj6rxn/3-plan.md). A route pair is two drones on two drawn paths; the cues sit on drone **A**:
##
## - `beam_on(partner = "")`: lights the pair's TWIN beam between the two drones. `partner` is drone B's full compiled spawn name (the
##   `WaveManager.live_spawn()` key: `<name>`, `<name>_m`, `<name>_t<k>`; lint L11 checks it). The first `beam_on` binds
##   `TwinLaserPair.bind(A, B)` (no controller); a later one reuses that rig. A drone a launcher bound (a Laser Tender's launch) cues it
##   with no `partner` and uses the rig it was launched with. **Refused** (the follower never retries): no or a dead partner, the
##   partner is this drone, not a `TwinLaserDrone` or in another rig, this drone is drone B of its rig, the rig is broken (a drone died or
##   left), the beam is already TELEGRAPH / ACTIVE, either drone is outside the shake-free view or EMP-disrupted. Started: the scene's
##   telegraph, then ACTIVE **held** until `beam_off` (`start(-1, 0)`).
## - `beam_off()`: TELEGRAPH -> OFF at once, ACTIVE -> FADE (the scene's `fade_seconds`); refused when the beam is not lit.
##
## **One clock.** The rig's own `tick()` is never called (its `is_intact()` is false for a suspended drone, so it would break the pair):
## this instance's `tick()` calls `TwinLaserPair.tick_beam(delta, A)` every follower tick, which writes the live endpoints and ticks the
## beam (scan, phases, drawing). **Only the instance that lit the beam touches it** (`_rig`, set by a `beam_on` on drone A): drone B's
## actions own nothing, so B's EMP, route end or removal never reach the beam through B's `cancel()`; the rig's own `died` /
## `tree_exiting` hooks cancel it when either drone goes (A's ticks then fade it; A's death frees it with A).
##
## **While lit** (TELEGRAPH / ACTIVE) A's tick cancels the beam (normal FADE) on the first tick either drone's centre is outside
## `EnemyWorld.view_rect()` (the "rounds only in view" rule), and snaps it OFF at once when the partner is EMP-disrupted. `cancel()`
## (A's route end, A leaving the tree, A's EMP window) cancels it and snaps the fade too, since the follower stops ticking actions then.
## Both drones' `StateLight`s follow the beam: CHARGING in TELEGRAPH, ARMED in ACTIVE, OFF otherwise.
##
## Draws no random numbers; never writes motion. `describe()` is static (read from `twin_beam.tscn`).

const BEAM_ON := &"beam_on"
const BEAM_OFF := &"beam_off"
const BEAM_ON_DEFAULTS := {"partner": &""}

## The rig whose beam this instance drives (set only on drone A by `beam_on`); null on drone B and before the first `beam_on`.
var _rig: TwinLaserPair = null
var _light_state: int = -1


func describe() -> Dictionary:
	var d := super.describe()
	var telegraph := float(EnemyBeamScenes.export_of(EnemyBeam.Kind.TWIN, &"telegraph_seconds", 0.8))
	var fade := float(EnemyBeamScenes.export_of(EnemyBeam.Kind.TWIN, &"fade_seconds", 0.15))
	d[BEAM_ON] = entry(telegraph, false, true, false, 0.0, BEAM_ON_DEFAULTS.duplicate())
	d[BEAM_OFF] = entry(fade)
	return d


func start(action: StringName, params: Dictionary) -> bool:
	match action:
		BEAM_ON:
			return _beam_on(params)
		BEAM_OFF:
			if not _lit():
				return _refuse(action, "no lit beam")
			_rig.beam.cancel()
			return true
	return super.start(action, params)


func tick(delta: float) -> void:
	super.tick(delta)
	if _rig == null or not is_instance_valid(_rig.beam) or not _is_live(actor):
		return
	if _lit():
		var partner := _rig.drone_b
		if _is_live(partner) and _emp(partner):
			_snap_off()
		elif not _centre_in_view(actor) or (_is_live(partner) and not _centre_in_view(partner)):
			_rig.beam.cancel()
	if is_instance_valid(_rig.beam):
		_rig.tick_beam(delta, actor)
	_update_lights()


func cancel() -> void:
	super.cancel()
	if _rig != null and is_instance_valid(_rig.beam):
		_snap_off()
	_update_lights()


func busy() -> bool:
	return super.busy() or _lit()


## The rig this instance drives (null on drone B and before the first `beam_on`). Read by tests.
func rig() -> TwinLaserPair:
	return _rig


# --- internals ------------------------------------------------------------------------------------------------------------------

func _beam_on(params: Dictionary) -> bool:
	var me := actor as TwinLaserDrone
	if me == null or not _is_live(me):
		return _refuse(BEAM_ON, "not a live twin-laser drone")
	var rig := me.pair()
	var partner_name := StringName(str(params.get("partner", params.get(&"partner", ""))))
	if partner_name != &"":
		var partner := live_spawn(partner_name) as TwinLaserDrone
		if partner == null or partner == me or not _is_live(partner):
			return _refuse(BEAM_ON, "no live twin-laser partner '%s'" % partner_name)
		if rig == null:
			if partner.pair() != null:
				return _refuse(BEAM_ON, "partner '%s' is in another rig" % partner_name)
		elif rig.drone_b != partner:
			return _refuse(BEAM_ON, "bound to another partner")
	if rig != null and (rig.drone_a != me or rig.is_broken()):
		return _refuse(BEAM_ON, "not drone A of an intact rig")
	if rig == null and partner_name == &"":
		return _refuse(BEAM_ON, "no partner and no rig")
	if rig != null and is_instance_valid(rig.beam) and _phase_lit(rig.beam.phase()):
		return _refuse(BEAM_ON, "the beam is already lit")
	var other: Node2D = rig.drone_b if rig != null else live_spawn(partner_name) as Node2D
	if not _centre_in_view(me) or not _centre_in_view(other):
		return _refuse(BEAM_ON, "a drone is out of view")
	if _emp(me) or _emp(other):
		return _refuse(BEAM_ON, "a drone is EMP-disrupted")
	if rig == null:
		rig = TwinLaserPair.bind(me, other)
	if not is_instance_valid(rig.beam):
		return _refuse(BEAM_ON, "the rig has no beam")
	_rig = rig
	rig.beam.start(-1.0, 0.0)
	_update_lights()
	return true


func _lit() -> bool:
	return _rig != null and is_instance_valid(_rig.beam) and _phase_lit(_rig.beam.phase())


static func _phase_lit(p: int) -> bool:
	return p == EnemyBeam.Phase.TELEGRAPH or p == EnemyBeam.Phase.ACTIVE


## Cancels the beam and runs its fade out at once (no one will tick it: the route ended, the drone left, or an EMP ends it now).
func _snap_off() -> void:
	var beam := _rig.beam
	beam.cancel()
	if beam.phase() == EnemyBeam.Phase.FADE:
		beam.tick(beam.fade_seconds)


func _update_lights() -> void:
	var state := StateLight.State.OFF
	if _rig != null and is_instance_valid(_rig.beam):
		match _rig.beam.phase():
			EnemyBeam.Phase.TELEGRAPH:
				state = StateLight.State.CHARGING
			EnemyBeam.Phase.ACTIVE:
				state = StateLight.State.ARMED
	if state == _light_state:
		return
	_light_state = state
	if _rig == null:
		return
	for d: Variant in [_rig.drone_a, _rig.drone_b]:
		if is_instance_valid(d) and (d as Node).has_method(&"state_light"):
			var light: StateLight = d.call(&"state_light")
			if light != null:
				light.set_state(state)


func _centre_in_view(d: Node2D) -> bool:
	return d != null and d.is_inside_tree() and EnemyWorld.view_rect(d.get_tree()).has_point(d.global_position)


static func _emp(d: Variant) -> bool:
	return is_instance_valid(d) and (d as Object).has_method(&"is_emp_disrupted") and bool((d as Object).call(&"is_emp_disrupted"))


static func _is_live(d: Variant) -> bool:
	return is_instance_valid(d) and (d as Node).is_inside_tree() and not (d as Node).is_queued_for_deletion()


func _refuse(action: StringName, why: String) -> bool:
	if OS.is_stdout_verbose():
		print("[TwinLaserDroneRouteActions] %s refused %s: %s" % [actor.name if actor != null else "?", action, why])
	return false
