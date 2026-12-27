## CarrierHangars - the Carrier's two hangars as the ship sees them: a front over the shared `BossReinforcements`, with no launch logic of its own (Phase 18
## t2, docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.2; the hangars' rules are Phase 10 §2.8). One per carrier, built by `Carrier` and ticked by
## `CarrierBrain` on its physics tick (on a route by `CarrierRouteActions`). It writes the config onto each hangar's `Bay` (`ReinforcementBay`), builds the
## launcher, reports the door states and draws the doors. Timing, room, seeds, spawning, the escort container and the announcement are the launcher's.
##
## THE DOOR CYCLE, per live hangar: CLOSED -> OPENING (`door_open_seconds`: doors sliding apart, light yellow, the hangar HITTABLE, owner choice 4)
## -> LAUNCH (the children come out; passed through inside one tick) -> OPEN (`door_hold_seconds`, still hittable) -> CLOSED (sealed again). A scheduled
## OPENING needs `tick(delta, active)` with the clock running (Assault: from the hull centre's first moment in the view; Open Space: while engaged); a cycle
## already under way runs on regardless.
##   Open Space: the port hangar first at `first_launch_delay`, the starboard `starboard_launch_delay` after it, then each every `launch_period` from its
##     previous OPENING, and only with room under the caps (`hangar_live_cap`, `carrier_live_cap`): a full hangar keeps its doors shut until a child is gone.
##   Assault: the same two first times, and ONE launch per hangar per life, whatever asked for it.
##   A LOST GUN makes the hangar on its side launch once more (`Bay.watch_ids`), doors first; with no room, or that hangar a wreck, nothing comes.
##   `set_support(true)` (Open Space, with a squad channel) scales the period by `supported_launch_scale` and raises both caps by
##     `supported_cap_bonus`; `pull_forward()` brings the earliest-due closed hangar's opening up to now (FORMATION_BROKEN).
## A DESTROYED HANGAR NEVER LAUNCHES AGAIN, whatever its doors were doing or it had queued: `door()` stays where it was, its doors hang open and broken.
##
## THE CHILDREN are the carrier's escorts: in `<carrier>Escorts`, in its owner group (its ring passes them), announced on `EventBus.boss_escort_spawned`
## alone, paying kill score only, and gone with the carrier (`Carrier.is_dying()`). They keep their own config and never dock for good: an idle child's dock leg
## (Phase 14 t13) only visits a live hangar's `Mouth` (`nearest_live_hangar()`) and changes no count.
##
## EMERGENCY DEPLOYMENT (`emergency_deploy()`, PANIC entry, once): each live hangar launches once more, after the same door warning.
##
## THE SCREEN (Phase 19 §2.15): a launched child whose brain has `guard(host, seconds)` (a swarm drone) is told to hold the line between the
## carrier and the player for `guard_seconds`, while the host answers `guard_wanted()`. `guard_index()` is its place in that line.
##
## A CUE LAUNCH (`cue_launch()`, `CarrierRouteActions.launch`) is the launcher's: on a route the brain is suspended and the schedule never runs
## (`tick(delta, false)`), so a hangar opens only on a cue. A launch a lost gun queued waits there for ever and never blocks a cue. This file names no
## route or wave class.
class_name CarrierHangars
extends RefCounted

## Append-only. LAUNCH is passed through inside one tick (`door_changed` reports it).
enum Door { CLOSED, OPENING, LAUNCH, OPEN }

## Every door transition, with the hangar's `module_id` and the state entered.
signal door_changed(module_id: StringName, door: int)
## Every launch that put a child out (a cue: once per child), with the hangar's `module_id` and the children.
signal launched(module_id: StringName, children: Array)

const PORT := &"hangar_port"
const STARBOARD := &"hangar_starboard"


## One hangar: its part, its bay, its door art and the door state last reported.
class Hangar extends RefCounted:
	var part: EnemyModule
	var bay: ReinforcementBay
	var doors: CarrierHangarDoors
	var door: int = Door.CLOSED


## True in Assault; written by the brain's `_start()`.
var assault: bool = false

var _host: Node2D
var _config: CarrierConfig
var _launcher: BossReinforcements
var _hangars: Dictionary = {}  # module_id (= bay_id) -> Hangar
## Every child told to guard, in launch order; the freed ones are dropped at the next order.
var _guards: Array = []


## [param driver]: the carrier's phase ladder (no hangar rule reads it: `emergency_deploy()` is the brain's), bound by the root after this is built.
func _init(host: Node2D, hull: ModularHull, driver: BossPhaseDriver, config: CarrierConfig, rng: RandomNumberGenerator, owner_group: StringName) -> void:
	_host = host
	_config = config
	for part in hull.modules():
		var bay := part.get_node_or_null(^"Bay") as ReinforcementBay
		if part.role != EnemyModule.Role.HANGAR or bay == null:
			continue
		var h := Hangar.new()
		h.part = part
		h.bay = bay
		h.doors = part.get_node_or_null(^"Doors") as CarrierHangarDoors
		_configure(bay, config, EnemyWorld.arena(host.get_tree()) != null)
		part.destroyed.connect(_on_hangar_destroyed.bind(h))
		_hangars[bay.bay_id] = h
	# After the bays are written: the launcher reads `first_delay` once, here.
	_launcher = BossReinforcements.new(host, hull, driver, rng, owner_group, config.carrier_live_cap, config.launch_boost_speed, config.launch_boost_seconds)
	# Methods, not lambdas: a lambda holds this object, and the two would keep each other alive.
	_launcher.door_changed.connect(_on_door_changed)
	_launcher.launched.connect(_on_launched)


## The config on one bay. What is not tuning is authored in `carrier.tscn` (trigger, `opens_part`, `wait_for_room`, `finish_cycle`,
## `outward_from_part`, `assault_launch_limit`, `watch_ids`). A lost gun's launch is one normal launch of the hangar.
static func _configure(bay: ReinforcementBay, config: CarrierConfig, in_assault: bool) -> void:
	bay.door_seconds = config.door_open_seconds
	bay.open_hold_seconds = config.door_hold_seconds
	bay.period = config.launch_period
	bay.first_delay = config.first_launch_delay + (0.0 if bay.bay_id == PORT else config.starboard_launch_delay)
	bay.live_cap = config.hangar_live_cap
	bay.count = config.launch_count
	bay.assault_count = config.assault_launch_count
	bay.loss_count = bay.count_for(in_assault)
	bay.payload_scene = _scene(config.hangar_port_scene if bay.bay_id == PORT else config.hangar_starboard_scene)
	bay.assault_payload_scene = _scene(config.assault_hangar_scene)


static func _scene(path: String) -> PackedScene:
	return load(path) as PackedScene if not path.is_empty() else null


## The shared launcher behind this front (its queries, `scuttle_all()`).
func launcher() -> BossReinforcements:
	return _launcher


## One step. [param active]: the schedule's clock runs (Assault: the hull has entered the view; Open Space: engaged).
func tick(delta: float, active: bool) -> void:
	_launcher.tick(delta, active)
	for id: StringName in _hangars:
		var h: Hangar = _hangars[id]
		if h.part.is_destroyed():
			continue
		_sync(h)
		if h.doors != null:
			# Shut doors keep sliding together; a hangar opening again meanwhile takes over where the leaves are.
			h.doors.open_amount = maxf(_launcher.door_progress(id), h.doors.open_amount - delta / maxf(_config.door_open_seconds, 0.01))


## PANIC entry (the brain calls it once, and ticks the hangars after it): each live hangar whose doors are shut or in their hold launches once more, doors first.
## Left alone: a hangar already OPENING and one with a launch queued (the gun beside it was the last part lost: that launch is its emergency launch). In
## Assault the launcher drops the launch of a hangar that has made its one (`assault_launch_limit`). Nothing while the brain is suspended (a route: a phase never adds an action nobody cued).
func emergency_deploy() -> void:
	if _host.has_method(&"is_ai_suspended") and _host.is_ai_suspended():
		return
	for id: StringName in _hangars:
		var h: Hangar = _hangars[id]
		if h.part.is_destroyed() or _launcher.door(id) == BossReinforcements.Door.OPENING or _launcher.pending(id) > 0:
			continue
		_launcher.surge(id, h.bay.count_for(assault))


## The brain's per-tick setter for the support bonus (Open Space; the brain calls it only with a channel). Read when a hangar opens or looks for room.
func set_support(alive: bool) -> void:
	if alive and not assault:
		_launcher.set_tempo(_config.supported_launch_scale, _config.supported_cap_bonus)
	else:
		_launcher.set_tempo(1.0, 0)


## FORMATION_BROKEN (Phase 14 t8): the earliest-due live hangar that is closed and may launch opens now, once per call; its door telegraph still
## runs and the caps still apply. Returns that hangar's `module_id`, or `&""` when none qualified.
func pull_forward() -> StringName:
	return _launcher.pull_forward()


## Test hook: the doors of [param id] open for `door_hold_seconds` (hittable) without a launch and without spending one.
func force_open(id: StringName) -> void:
	_launcher.hold_open(id)
	var h: Hangar = _hangars.get(id)
	if h != null and h.doors != null and h.door == Door.OPEN:
		h.doors.open_amount = 1.0


## `BossReinforcements.cue_launch()`: opens hangar [param id]'s doors now and, `door_open_seconds` later, releases [param count] children
## [param spacing] s apart, each from `make_child.call(mouth: Vector2) -> Node2D` (null skips that one). False (nothing changes) for an unknown or wrecked
## hangar, a door cycle already running, or `count` <= 0.
func cue_launch(id: StringName, count: int, spacing: float, make_child: Callable) -> bool:
	return _launcher.cue_launch(id, count, spacing, make_child)


## Every live hangar whose door cycle a cue opened is shut at once, no child still to come comes. The route action's `cancel()` (route end, EMP
## start, the carrier leaving the tree). A schedule cycle is never touched.
func seal_cue_bays() -> void:
	for id: StringName in _hangars:
		var h: Hangar = _hangars[id]
		if _launcher.is_cue_cycle(id) and h.doors != null:
			h.doors.open_amount = 0.0
	_launcher.seal_cue_bays()


## True while a cue-opened door cycle runs on hangar [param id].
func is_cue_cycle(id: StringName) -> bool:
	return _launcher.is_cue_cycle(id)


## The door state of hangar [param id] (CLOSED for an unknown id; a wreck keeps the state it died in).
func door(id: StringName) -> int:
	var h: Hangar = _hangars.get(id)
	return h.door if h != null else Door.CLOSED


## Launches hangar [param id] has made that put a child out (whatever asked for them; a cue's whole door cycle is one).
func launches(id: StringName) -> int:
	return _launcher.launches(id)


## The live children hangar [param id] launched (valid and not queued for deletion).
func children_of(id: StringName) -> Array[Node2D]:
	return _launcher.children_of(id)


## Every live child of this carrier.
func live_count() -> int:
	return _launcher.live_count()


## The schedule clock (s; runs only while active). The hangars' clocks run together; a wreck's stands still, so the furthest one is the schedule's.
func clock() -> float:
	var t := 0.0
	for id: StringName in _hangars:
		t = maxf(t, _launcher.clock(id))
	return t


## Phase 14 t13 (plan §2.13): the live hangar whose `Mouth` is nearest [param from], or `&""` when none lives. A destroyed hangar's mouth is
## never offered (an idle child's dock leg goes only to a live one).
func nearest_live_hangar(from: Vector2) -> StringName:
	var best: StringName = &""
	var best_d := INF
	for id: StringName in _hangars:
		if not is_live(id):
			continue
		var d := from.distance_squared_to(mouth_position(id))
		if d < best_d:
			best_d = d
			best = id
	return best


## True while hangar [param id] lives.
func is_live(id: StringName) -> bool:
	var h: Hangar = _hangars.get(id)
	return h != null and not h.part.is_destroyed()


## The `Mouth` of live hangar [param id] (global), or `Vector2.INF`.
func mouth_position(id: StringName) -> Vector2:
	return (_hangars[id] as Hangar).bay.mouth_position() if is_live(id) else Vector2.INF


## The unit direction out of hangar [param id]'s mouth (hangar centre -> mouth), or `Vector2.ZERO` for an unknown id.
func mouth_outward(id: StringName) -> Vector2:
	var h: Hangar = _hangars.get(id)
	return h.bay.launch_direction() if h != null else Vector2.ZERO


func _on_door_changed(id: StringName, _open: bool) -> void:
	_sync(_hangars.get(id))


## The place of [param child] among the live children that are guarding now, in launch order (0 = the first), or -1 for one never told to.
func guard_index(child: Node) -> int:
	var index := 0
	for guard: Variant in _guards:
		if not is_instance_valid(guard) or (guard as Node).is_queued_for_deletion():
			continue
		if guard == child:
			return index
		if (guard as Node).get_node(^"Brain").call(&"is_guarding"):
			index += 1
	return -1


func _on_launched(id: StringName, children: Array) -> void:
	_sync(_hangars.get(id))
	_order_guard(children)
	launched.emit(id, children)


func _order_guard(children: Array) -> void:
	_guards = _guards.filter(func(g: Variant) -> bool: return is_instance_valid(g))
	if not _host.has_method(&"guard_wanted") or not _host.call(&"guard_wanted"):
		return
	for child: Node in children:
		var brain := child.get_node_or_null(^"Brain")
		if brain != null and brain.has_method(&"guard"):
			brain.call(&"guard", _host, _config.guard_seconds)
			_guards.append(child)


## Reports what the launcher's doors did since the last report. A launch is the step from OPENING to OPEN, also one that put nothing out. A wreck reports
## nothing more.
func _sync(h: Hangar) -> void:
	if h == null or h.part.is_destroyed():
		return
	match _launcher.door(h.bay.bay_id):
		BossReinforcements.Door.CLOSED:
			_report(h, Door.CLOSED)
		BossReinforcements.Door.OPENING:
			_report(h, Door.OPENING)
		BossReinforcements.Door.OPEN:
			if h.door == Door.OPENING:
				_report(h, Door.LAUNCH)
			_report(h, Door.OPEN)


func _report(h: Hangar, state: int) -> void:
	if h.door == state:
		return
	h.door = state
	door_changed.emit(h.bay.bay_id, state)


## The hangar's own destroy already turned its light OFF; the doors hang open, broken.
func _on_hangar_destroyed(_part: EnemyModule, h: Hangar) -> void:
	if h.doors != null:
		h.doors.broken = true
		h.doors.open_amount = 1.0
