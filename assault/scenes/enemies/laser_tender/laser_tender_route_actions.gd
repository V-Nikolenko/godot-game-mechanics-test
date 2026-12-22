extends RouteActions
## The Laser Tender's route actions (Phase 15 t16, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.17; task plan
## docs/plans/cmxw5vw4h003jpk2xb1sj6rxn/3-plan.md). A route tender launches its docked pair onto two drawn launch paths:
##
## - `launch_pair(route_a, route_b, beam_on = 1.0, beam_off = 4.0)`: `route_a` / `route_b` name two `RouteLaunchPath` children of the
##   tender's spawn (`launch_route()`; points relative to the launch point; lint L4 checks the names). Drone A (`CradleL`) flies
##   `route_a`, drone B (`CradleR`) `route_b`, each from its own cradle's world position at launch (`RouteFollower.origin_override`),
##   through `LaserTender.launch_route_pair()` with the two `RouteFollower`s built here (the `launch_pair()` seam: synchronous, seeds forwarded as
##   `WaveManager.member_seed(tender seed, 0 / 1)`, the pair bound with the tender as controller, so the beam never hurts it). A's
##   route is a private copy of `route_a` with two cues appended, `beam_on` and `beam_off` seconds after launch (a negative value
##   omits that cue); A's `TwinLaserDroneRouteActions` then lights and drops the beam with no `partner` param, on the rig it was
##   launched with. **Refused** when a name resolves to no route, the tender is outside the shake-free view, a cradle is empty (one
##   launch per docked pair; nothing rearms on a route, so a second cue is refused) or the tender is EMP-disrupted.
##   `beam_on` / `beam_off` defaults 1.0 / 4.0 s are *(judgement)*, untested starting values.
##
## **Lint L8 tail** (`cue_tail()`): the longer of the two named launch routes' total time; a static `describe()` cannot know the
## spawn's routes. It leaves out the drones' exit overrun past their route ends (DECISIONS, Phase 15 t16).
##
## Draws no random numbers; never writes motion (it places nothing itself: the drones' followers do).

const LAUNCH_PAIR := &"launch_pair"
const LAUNCH_DEFAULTS := {"route_a": &"", "route_b": &"", "beam_on": 1.0, "beam_off": 4.0}
const DRONE_BEAM_ON := &"beam_on"
const DRONE_BEAM_OFF := &"beam_off"


func describe() -> Dictionary:
	var d := super.describe()
	d[LAUNCH_PAIR] = entry(0.0, false, true, false, 0.0, LAUNCH_DEFAULTS.duplicate())
	return d


func cue_tail(action: StringName, params: Dictionary, launch_routes: Dictionary) -> float:
	if action != LAUNCH_PAIR:
		return super.cue_tail(action, params, launch_routes)
	var tail := 0.0
	for key: StringName in [&"route_a", &"route_b"]:
		var route: Variant = launch_routes.get(_param_name(params, key))
		if route is EnemyRoute:
			tail = maxf(tail, route_total(route))
	return tail


## The route's total time; 0 for a route with no curve or fewer than two points.
static func route_total(route: EnemyRoute) -> float:
	if route == null or route.curve == null or route.curve.point_count < 2:
		return 0.0
	return RouteTimeline.new(route).total_time()


func start(action: StringName, params: Dictionary) -> bool:
	if action == LAUNCH_PAIR:
		return _launch(params)
	return super.start(action, params)


# --- internals ------------------------------------------------------------------------------------------------------------------

func _launch(params: Dictionary) -> bool:
	var tender := actor as LaserTender
	if tender == null or not tender.is_inside_tree():
		return _refuse("not a live laser tender")
	var route_a := launch_route(_param_name(params, &"route_a"))
	var route_b := launch_route(_param_name(params, &"route_b"))
	if route_a == null or route_b == null:
		return _refuse("a launch route is missing")
	if not in_view():
		return _refuse("out of view")
	if tender.docked_count() < 2:
		return _refuse("the cradles are empty")
	if tender.is_emp_disrupted():
		return _refuse("EMP-disrupted")
	var a_route := route_a.translated(Vector2.ZERO)  # a private copy: the shared launch route is never written
	var beam_on := float(params.get("beam_on", params.get(&"beam_on", LAUNCH_DEFAULTS["beam_on"])))
	var beam_off := float(params.get("beam_off", params.get(&"beam_off", LAUNCH_DEFAULTS["beam_off"])))
	if beam_on >= 0.0:
		a_route.cues.append(_cue(beam_on, DRONE_BEAM_ON))
	if beam_off >= 0.0:
		a_route.cues.append(_cue(beam_off, DRONE_BEAM_OFF))
	var routes: Array[EnemyRoute] = [a_route, route_b]
	var cradles := tender.cradles()
	var followers: Array[Node] = []
	for i in 2:
		var f := RouteFollower.new()
		f.name = &"RouteFollower"
		f.route = routes[i]
		f.origin_override = cradles[i].global_position  # the launch point: the route's (0, 0)
		f.wave_manager = follower.wave_manager if follower != null and is_instance_valid(follower) else null
		followers.append(f)
	var seeds := PackedInt64Array()
	var tender_seed: int = tender.brain().rng_seed if tender.brain() != null else 0
	if tender_seed != 0:
		seeds = PackedInt64Array([WaveManager.member_seed(tender_seed, 0), WaveManager.member_seed(tender_seed, 1)])
	var rig := tender.launch_route_pair(followers, seeds)
	if rig == null:
		for f in followers:
			f.free()
		return _refuse("the tender could not launch")
	return true


static func _cue(time: float, action: StringName) -> RouteCue:
	var c := RouteCue.new()
	c.time = time
	c.action = action
	return c


static func _param_name(params: Dictionary, key: StringName) -> StringName:
	return StringName(str(params.get(key, params.get(String(key), ""))))


func _refuse(why: String) -> bool:
	if OS.is_stdout_verbose():
		print("[LaserTenderRouteActions] %s refused launch_pair: %s" % [actor.name if actor != null else "?", why])
	return false
