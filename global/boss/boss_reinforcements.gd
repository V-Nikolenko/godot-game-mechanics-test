## BossReinforcements — runs a boss's `ReinforcementBay`s: door cycles, launches, caps, dead bays and surges (IDEAS §10; Phase 11 §2.2,
## docs/plans/cmug256so0031m52wbxomst72/3-plan.md; built in t2). One per boss, built by the host and ticked by its brain on the physics tick;
## it holds no rule of any boss (Phase 12 and Phase 18 reuse it), so what a launch means is authored on the bays.
##
## THE CLOCK: `tick(delta, active)` is the only one (no `Timer`, no `create_timer`). `active` false (the player not engaged, an EMP window, the
## host dying) freezes the PERIODIC clocks, holds queued launches (a launch whose doors were OPENING goes back to the front of its queue) and
## closes open doors. Every door change runs from `tick()`, never from a physics callback, so `set_vulnerable()` is called directly.
##
## THE DOOR CYCLE, per bay, one launch at a time: a queued launch -> OPENING for `door_seconds` (the part's `Light` CHARGING; with `opens_part`
## the part is hittable) -> LAUNCH (the escorts come out; passed through inside the tick) -> OPEN for `open_hold_seconds` (still hittable;
## 0 closes at once) -> CLOSED (the `Light` back to the state it had when the doors started opening, so a generator's SHIELDED returns; with
## `opens_part` the part is locked again). `door_changed` reports open (OPENING) and closed.
##
## TRIGGERS (only while the bay is active: `active_from_phase` empty or reached): PERIODIC queues `count` every `period`, the first at
## `first_delay` from activation; ON_SECTOR_LOSS queues `count` per destroyed part among `watch_ids`; ON_PHASE queues `count` on entering
## `on_phase`. `surge()` queues an emergency launch whatever the trigger or activation. A bay whose own part is destroyed is DEAD: its queue
## is dropped (a launch mid-OPENING never comes out) and it never launches again.
## The exception is ON_OWN_DESTROYED (Phase 12 §2.2): an activated bay of that trigger whose own part is destroyed is BREACHING, not dead: it runs
## one door cycle on the wreck (the `Mouth` stays), launches `count` once, and only then dies. One chance, no retry: a breach the cap or the
## Assault limit refuses is skipped and the bay dies at once. A bay lost before it was activated is dropped like any other. `surge()` on a
## breaching bay returns 0; `tick(dt, false)` holds it like any bay; a host that stops ticking (its death) never launches a queued breach.
##
## CAP: a launch puts out `min(count, live_cap - live_count())`; with no room it is skipped and counted (`skipped()`), whether found at the
## doors opening (they stay shut) or at LAUNCH. A PERIODIC clock keeps running through skips. Assault (`EnemyWorld.arena()` found) launches
## `assault_payload_scene` (else `payload_scene`) and at most `assault_launch_limit` launches per bay (-1 = no limit).
##
## SPAWNING (the `CarrierHangars` rule, synchronous, from the tick): each escort is seeded from the boss rng (`Brain.rng_seed`, non-zero),
## `start_engaged`, given the `SquadController` cached for its payload scene (one per scene for this object's life, created at that scene's
## first launch), spread across the launch direction at the bay's mouth, given collision exceptions both ways with the host, added to
## `EscortContainer.ensure(host)`, put in the boss's owner group, boosted outward and announced with `EventBus.boss_escort_spawned` — never
## `enemy_spawned_orphan`. Nothing writes `counts_toward_wave_clear` / `counts_as_escape` (`BaseEnemy._ready()` copies them from the escort's
## config; the escort scoring path never reads them).
##
## ROUTE ESCORTS (Phase 15 t18, plan §2.19): in Assault a bay with `assault_routes` gives each escort a `RouteFollower` (origin = the mouth, route
## `i mod n`, mirrored for a bay left of the host) instead of `start_engaged` and the outward boost, seeded `hash([boss seed, bay index, launch index,
## escort index])`; the container rule, the owner group and `boss_escort_spawned` are unchanged, and a scuttle kills a route escort like any other.
## An empty `assault_routes` (the default, every Open Space launch, every Dreadnought bay) keeps the `start_engaged` launch bit for bit.
##
## HANGAR OPTIONS (Phase 18 t1, docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.1), all opt-in; with the defaults every line above holds bit for bit:
##   `live_cap`          a bay's own cap beside the total one.
##   `wait_for_room`     a PERIODIC bay whose clock never queues: it opens at `due` or, when full, on the first tick with room after it. Every launch opening (clock,
##                       surge, loss) moves `due` to `period` later. A queued launch does not wait: with no room it is skipped, `due` unmoved.
##   `finish_cycle`      going inactive lets a door cycle under way run out, launch included.
##   `loss_count`        each lost part among `watch_ids` queues one launch, whatever the trigger.
##   `set_tempo()` scales the period and lifts the caps, `pull_forward()` brings one waiting bay's `due` up to its clock.
## A CUE LAUNCH (`cue_launch()`, the hangar cue of a level route) opens the doors now and releases children the caller builds, one by one. It
## runs on an inactive launcher and ignores caps, `due`, the Assault limit, the payload and the rng; only moving doors refuse it. A child gets an
## escort's place (container, collision exceptions, owner group, `boss_escort_spawned`, `launched`), never its orders (seed, squad, boost,
## `start_engaged`, `config_overrides`: the caller's). `seal_cue_bays()` shuts it at once. Cue state never outlives its door cycle.
##
## Tests: tests/integration/test_boss_reinforcements.gd (fixture tests/helpers/fixture_boss_host.tscn), tests/integration/test_boss_escort_routes.gd.
class_name BossReinforcements
extends RefCounted

## Each launch that put out at least one escort, with the escorts.
signal launched(bay_id: StringName, escorts: Array)
## A bay's doors started opening ([param open] true) or closed (false).
signal door_changed(bay_id: StringName, open: bool)

## Append-only. LAUNCH is passed through inside one tick.
enum Door { CLOSED, OPENING, OPEN }

## Escorts of one launch are spread this far apart across the launch direction (px; the `CarrierHangars` spacing).
const ESCORT_SPACING := 28.0
## The project clock rule: a limit is reached at >= limit - this.
const CLOCK_EPS := 1e-6
## A PERIODIC bay never re-queues faster than this (s), whatever its `period`.
const MIN_PERIOD := 0.01


## One bay's state.
class BayState extends RefCounted:
	var bay: ReinforcementBay
	var part: EnemyModule
	var light: StateLight
	var door: int = Door.CLOSED
	## Seconds in the current door state.
	var door_time: float = 0.0
	## Escorts asked for by the launch the doors are cycling for.
	var current: int = 0
	## The light's state when the doors started opening.
	var light_before: int = StateLight.State.OFF
	var activated: bool = false
	## PERIODIC: seconds active since activation, and the clock time the next launch is queued.
	var clock: float = 0.0
	var due: float = 0.0
	## Queued launches, each its escort count, served one door cycle at a time.
	var queue: Array[int] = []
	var launches: int = 0
	var skipped: int = 0
	var dead: bool = false
	## ON_OWN_DESTROYED: the part is a wreck and the one launch is still to run (the bay dies when it ends).
	var breaching: bool = false
	## The escorts this bay launched (pruned when read).
	var children: Array[Node2D] = []
	## This door cycle was opened by `cue_launch()`; the fields below mean something only then. `cue_fresh`: opened since the last tick (that tick does
	## not advance the doors); `cue_counted`: a child came out, so the cycle counts in `launches`.
	var cue: bool = false
	var cue_left: int = 0
	var cue_spacing: float = 0.0
	var cue_wait: float = 0.0
	var cue_make: Callable = Callable()
	var cue_fresh: bool = false
	var cue_counted: bool = false


var _host: Node2D
var _driver: BossPhaseDriver
var _rng: RandomNumberGenerator
var _owner_group: StringName
var _live_cap: int
var _boost_speed: float
var _boost_seconds: float
var _bays: Dictionary = {}  # bay_id -> BayState
var _order: Array[BayState] = []
var _squads: Dictionary = {}  # payload scene key -> SquadController
var _period_scale: float = 1.0
var _cap_bonus: int = 0


func _init(host: Node2D, hull: ModularHull, driver: BossPhaseDriver, rng: RandomNumberGenerator, owner_group: StringName, live_cap: int,
		boost_speed: float, boost_seconds: float) -> void:
	_host = host
	_driver = driver
	_rng = rng if rng != null else RandomNumberGenerator.new()
	_owner_group = owner_group
	_live_cap = live_cap
	_boost_speed = boost_speed
	_boost_seconds = boost_seconds
	for part in _parts(host, hull):
		var bay := part.get_node_or_null(^"Bay") as ReinforcementBay
		if bay == null:
			continue
		var s := BayState.new()
		s.bay = bay
		s.part = part
		s.light = part.get_node_or_null(^"Light") as StateLight
		s.dead = part.is_destroyed()
		s.activated = bay.active_from_phase == &"" or (driver != null and driver.has_reached(bay.active_from_phase))
		s.due = bay.first_delay
		_bays[bay.bay_id] = s
		_order.append(s)
	if hull != null:
		hull.module_destroyed.connect(_on_module_destroyed)
	if driver != null:
		driver.phase_entered.connect(_on_phase_entered)


## One step. [param active]: the bays may run (see the file comment).
func tick(delta: float, active: bool) -> void:
	if not is_instance_valid(_host):
		return
	for s in _order:
		if s.dead:
			continue
		if not active and not _runs_on(s):
			_hold(s)
			continue
		if active and s.activated and s.bay.trigger == ReinforcementBay.Trigger.PERIODIC:
			s.clock += delta
			while not s.bay.wait_for_room and s.clock >= s.due - CLOCK_EPS:
				s.queue.append(s.bay.count_for(_is_assault()))
				s.due += maxf(s.bay.period_for(_is_assault()), MIN_PERIOD)
		if s.cue_fresh:
			s.cue_fresh = false
			continue
		s.door_time += delta
		match s.door:
			Door.CLOSED:
				if not s.queue.is_empty():
					_open(s)
				elif _is_due(s):
					_open_launch(s, s.bay.count_for(_is_assault()))
			Door.OPENING:
				if s.door_time >= s.bay.door_seconds - CLOCK_EPS:
					if s.cue:
						s.door = Door.OPEN
						_cue_release(s)
					else:
						_launch(s)
			Door.OPEN:
				if s.cue_left > 0:
					s.cue_wait -= delta
					if s.cue_wait <= CLOCK_EPS:
						_cue_release(s)
				elif s.door_time >= s.bay.open_hold_seconds - CLOCK_EPS:
					_close(s)


## Queues an emergency launch of [param count] from bay [param bay_id] and returns how many escorts it asked for (a dead or unknown bay, or a
## count of 0: no-op, returns 0).
func surge(bay_id: StringName, count: int) -> int:
	var s: BayState = _bays.get(bay_id)
	if s == null or s.dead or s.breaching or count <= 0:
		return 0
	s.queue.append(count)
	return count


## From now on (Open Space, Assault alike) every `wait_for_room` bay that opens waits [param period_scale] x its period for the next opening, and
## the total cap and every `live_cap` are [param cap_bonus] higher. A `due` already set does not move. 1.0 / 0 is the launcher as authored.
func set_tempo(period_scale: float, cap_bonus: int) -> void:
	_period_scale = period_scale
	_cap_bonus = cap_bonus


## The `wait_for_room` bay that is due first among those that could open (PERIODIC, activated, doors shut, under its Assault limit, with room) becomes due
## now; its doors still telegraph. Returns its id, or `&""` when none qualified. The first in module order wins a tie.
func pull_forward() -> StringName:
	var best: BayState = null
	for s in _order:
		if s.dead or s.door != Door.CLOSED or not _may_wait_open(s):
			continue
		if best == null or s.due < best.due:
			best = s
	if best == null:
		return &""
	best.due = minf(best.due, best.clock)
	return best.bay.bay_id


## Opens the doors of [param bay_id] now and, `door_seconds` later, releases [param count] children [param spacing] s apart (0 = one per tick), then holds
## the doors open for `open_hold_seconds` after the last. Each child is `make_child.call(mouth: Vector2) -> Node2D` (the mouth's global position on
## its release tick), a node not yet in the tree, or null to skip that one. See A CUE LAUNCH in the file comment. The tick this is called on does
## not advance the doors (a route cue fires before the launcher's tick). False, and nothing changes, for an unknown or dead bay, a wrecked part,
## doors that are not CLOSED, or [param count] <= 0; a queued launch does not refuse it and stays queued.
func cue_launch(bay_id: StringName, count: int, spacing: float, make_child: Callable) -> bool:
	var s: BayState = _bays.get(bay_id)
	if s == null or s.dead or s.breaching or s.part.is_destroyed() or s.door != Door.CLOSED or count <= 0:
		return false
	s.cue = true
	s.cue_left = count
	s.cue_spacing = maxf(spacing, 0.0)
	s.cue_make = make_child
	s.cue_fresh = true
	_open_doors(s, Door.OPENING)
	return true


## Shuts every door cycle a cue opened, at once: no child still to come comes. Any other cycle is left alone.
func seal_cue_bays() -> void:
	for s in _order:
		if s.cue and not s.dead:
			_close(s)


## True while a door cycle opened by `cue_launch()` runs on [param bay_id].
func is_cue_cycle(bay_id: StringName) -> bool:
	var s: BayState = _bays.get(bay_id)
	return s != null and s.cue


## Test hook: the doors of a live [param bay_id] stand open for `open_hold_seconds` from now, with no launch and `due` untouched. No-op while a
## launch or a cue is on its way out.
func hold_open(bay_id: StringName) -> void:
	var s: BayState = _bays.get(bay_id)
	if s == null or s.dead or s.breaching or s.cue or s.door == Door.OPENING:
		return
	if s.door == Door.OPEN:
		s.door_time = 0.0
	else:
		_open_doors(s, Door.OPEN)


## The ids of the bays the boss phase ladder has activated (a bay with no `active_from_phase` counts from the start; a dead bay stays listed),
## sorted.
func activated_bay_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for s in _order:
		if s.activated:
			out.append(s.bay.bay_id)
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


## The live escorts: the `BaseEnemy` children of the host's escort container that are not queued for deletion (empty with no container).
func escorts() -> Array:
	var out: Array = []
	var container := EscortContainer.of(_host) if is_instance_valid(_host) else null
	if container == null:
		return out
	for child in container.get_children():
		if child is BaseEnemy and not child.is_queued_for_deletion():
			out.append(child)
	return out


## Kills every live escort (their normal death: explosion, squad bookkeeping). The host calls it when its death starts.
func scuttle_all() -> void:
	for escort: BaseEnemy in escorts():
		if escort.health != null:
			escort.health.set_health(0)


func live_count() -> int:
	return escorts().size()


## Every bay's id, in module order.
func bay_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for s in _order:
		out.append(s.bay.bay_id)
	return out


## The live escorts [param bay_id] launched (valid and not queued for deletion).
func children_of(bay_id: StringName) -> Array[Node2D]:
	var s: BayState = _bays.get(bay_id)
	return _children(s).duplicate() if s != null else [] as Array[Node2D]


## Launches of [param bay_id] that put out at least one escort (a cue's whole door cycle is one).
func launches(bay_id: StringName) -> int:
	var s: BayState = _bays.get(bay_id)
	return s.launches if s != null else 0


## Launches of [param bay_id] that found no room under the cap (or nothing to launch).
func skipped(bay_id: StringName) -> int:
	var s: BayState = _bays.get(bay_id)
	return s.skipped if s != null else 0


## Launches of [param bay_id] waiting for their door cycle (the one whose doors are opening not included).
func pending(bay_id: StringName) -> int:
	var s: BayState = _bays.get(bay_id)
	return s.queue.size() if s != null else 0


## True while [param bay_id]'s doors are OPENING or OPEN.
func door_open(bay_id: StringName) -> bool:
	var s: BayState = _bays.get(bay_id)
	return s != null and s.door != Door.CLOSED


## The door state of [param bay_id] (CLOSED for an unknown id).
func door(bay_id: StringName) -> int:
	var s: BayState = _bays.get(bay_id)
	return s.door if s != null else Door.CLOSED


## How far the doors of [param bay_id] are open: 0..1 through OPENING, 1 while OPEN, 0 while CLOSED.
func door_progress(bay_id: StringName) -> float:
	var s: BayState = _bays.get(bay_id)
	if s == null or s.door == Door.CLOSED:
		return 0.0
	if s.door == Door.OPEN or s.bay.door_seconds <= CLOCK_EPS:
		return 1.0
	return clampf(s.door_time / s.bay.door_seconds, 0.0, 1.0)


## PERIODIC: the seconds [param bay_id] has been active since its activation. Each bay has its own; a dead bay's stands still.
func clock(bay_id: StringName) -> float:
	var s: BayState = _bays.get(bay_id)
	return s.clock if s != null else 0.0


## PERIODIC: the `clock()` time [param bay_id] is next due at.
func due(bay_id: StringName) -> float:
	var s: BayState = _bays.get(bay_id)
	return s.due if s != null else 0.0


## True from the destruction of an ON_OWN_DESTROYED bay's part until its one launch has run or been refused.
func is_breaching(bay_id: StringName) -> bool:
	var s: BayState = _bays.get(bay_id)
	return s != null and s.breaching


func is_dead(bay_id: StringName) -> bool:
	var s: BayState = _bays.get(bay_id)
	return s != null and s.dead


func _parts(host: Node2D, hull: ModularHull) -> Array[EnemyModule]:
	if hull != null:
		return hull.modules()
	var out: Array[EnemyModule] = []
	var holder := host.get_node_or_null(^"Modules") if host != null else null
	if holder != null:
		for child in holder.get_children():
			if child is EnemyModule:
				out.append(child)
	return out


## How many more escorts bay `s` may have out now: under the total cap, and under its own when it has one.
func _room(s: BayState) -> int:
	var total := _live_cap + _cap_bonus - live_count()
	return total if s.bay.live_cap < 0 else mini(total, s.bay.live_cap + _cap_bonus - _children(s).size())


## `s.children` with the freed ones dropped.
func _children(s: BayState) -> Array[Node2D]:
	for i in range(s.children.size() - 1, -1, -1):
		var child: Variant = s.children[i]
		if not is_instance_valid(child) or (child as Node).is_queued_for_deletion():
			s.children.remove_at(i)
	return s.children


## `active` false: true while the door cycle under way may still run out (a cue's always, any with `finish_cycle`).
func _runs_on(s: BayState) -> bool:
	return s.cue or (s.bay.finish_cycle and s.door != Door.CLOSED)


## A `wait_for_room` bay that could open but for its clock and its doors.
func _may_wait_open(s: BayState) -> bool:
	return s.bay.wait_for_room and s.activated and s.bay.trigger == ReinforcementBay.Trigger.PERIODIC and not _assault_limit_reached(s) and _room(s) > 0


func _is_due(s: BayState) -> bool:
	return s.clock >= s.due - CLOCK_EPS and _may_wait_open(s)


func _is_assault() -> bool:
	return EnemyWorld.arena(_host.get_tree()) != null


func _assault_limit_reached(s: BayState) -> bool:
	return s.bay.assault_launch_limit >= 0 and s.launches >= s.bay.assault_launch_limit and _is_assault()


## CLOSED -> OPENING for the front of the queue, unless the launch is refused first (Assault limit: the queue is dropped; no room: that one
## launch is skipped and the doors stay shut).
func _open(s: BayState) -> void:
	if _assault_limit_reached(s):
		s.queue.clear()
		_end_breach(s)
		return
	var asked: int = s.queue.pop_front()
	if _room(s) <= 0:
		s.skipped += 1
		_end_breach(s)
		return
	_open_launch(s, asked)


## CLOSED -> OPENING for a launch of [param count] (never for a cue or `hold_open()`): it moves a waiting bay's `due`, and with no door time the
## launch comes out at once.
func _open_launch(s: BayState, count: int) -> void:
	s.current = count
	if s.bay.wait_for_room:
		s.due = s.clock + maxf(s.bay.period_for(_is_assault()) * _period_scale, MIN_PERIOD)
	_open_doors(s, Door.OPENING)
	if s.bay.door_seconds <= CLOCK_EPS:
		_launch(s)


## What every opening shares: the door state, the light, the unlocked part, the signal.
func _open_doors(s: BayState, state: int) -> void:
	s.door = state
	s.door_time = 0.0
	if s.light != null:
		s.light_before = s.light.get_state()
		s.light.set_state(StateLight.State.CHARGING)
	if s.bay.opens_part:
		s.part.set_vulnerable(true)
	door_changed.emit(s.bay.bay_id, true)


## LAUNCH then OPEN (then CLOSED at once when `open_hold_seconds` is 0). The count is clamped to the room left now.
func _launch(s: BayState) -> void:
	var n := mini(s.current, _room(s))
	var out: Array = _spawn(s, n) if n > 0 else []
	if out.is_empty():
		s.skipped += 1
	else:
		s.launches += 1
	s.door = Door.OPEN
	s.door_time = 0.0
	if not out.is_empty():
		launched.emit(s.bay.bay_id, out)
	if OS.is_stdout_verbose():
		print("[BossReinforcements] %s launched %d" % [s.bay.bay_id, out.size()])
	if s.bay.open_hold_seconds <= CLOCK_EPS:
		_close(s)


## The next child of a cue cycle whose doors stand OPEN; the hold restarts from it. The door state is settled before the caller's Callable and the signals
## run, and read again after them: one that wrecks the part or seals the bay wins, and the child it still returned is freed, never announced.
func _cue_release(s: BayState) -> void:
	s.door_time = 0.0
	s.cue_left -= 1
	s.cue_wait = s.cue_spacing
	var mouth := s.bay.mouth_position()
	var child: Node2D = s.cue_make.call(mouth) if s.cue_make.is_valid() else null
	if child != null:
		var container := EscortContainer.ensure(_host) if s.cue and s.door == Door.OPEN else null
		if container == null:
			child.free()
		else:
			child.position = container.to_local(mouth)
			_except_host(child)
			if not s.cue_counted:
				s.cue_counted = true
				s.launches += 1
			container.add_child(child)
			child.add_to_group(_owner_group)
			s.children.append(child)
			EventBus.boss_escort_spawned.emit(child, _host)
			launched.emit(s.bay.bay_id, [child])
			if OS.is_stdout_verbose():
				print("[BossReinforcements] %s released %s on cue (%d to come)" % [s.bay.bay_id, child.name, s.cue_left])
	if s.cue and s.door == Door.OPEN and s.cue_left <= 0 and s.bay.open_hold_seconds <= CLOCK_EPS:
		_close(s)


## The cue is over with its door cycle (closed, sealed, the part lost): nothing of it reaches the bay's next launch.
func _end_cue(s: BayState) -> void:
	s.cue = false
	s.cue_left = 0
	s.cue_make = Callable()
	s.cue_fresh = false
	s.cue_counted = false


func _close(s: BayState) -> void:
	s.door = Door.CLOSED
	s.door_time = 0.0
	_end_cue(s)
	if s.light != null:
		s.light.set_state(s.light_before)
	if s.bay.opens_part:
		s.part.set_vulnerable(false)
	door_changed.emit(s.bay.bay_id, false)
	_end_breach(s)


## `active` false: a launch mid-OPENING goes back to the front of the queue and any open door closes.
func _hold(s: BayState) -> void:
	if s.door == Door.OPENING:
		s.queue.push_front(s.current)
	if s.door != Door.CLOSED:
		_close(s)


func _spawn(s: BayState, n: int) -> Array:
	var scene := s.bay.payload_scene
	if _is_assault() and s.bay.assault_payload_scene != null:
		scene = s.bay.assault_payload_scene
	var out: Array = []
	if scene == null:
		return out
	var container := EscortContainer.ensure(_host)
	if container == null:
		return out
	var mouth := s.bay.mouth_position()
	var outward := s.bay.launch_direction()
	var across := outward.orthogonal()
	var routed := _is_assault() and s.bay.has_assault_routes()
	for i in n:
		var escort := scene.instantiate() as Node2D
		if escort == null:
			continue
		_apply_overrides(escort, s.bay.config_overrides)
		escort.position = container.to_local(mouth + across * (float(i) - float(n - 1) * 0.5) * ESCORT_SPACING)
		var brain := escort.get_node_or_null(^"Brain")
		var route: EnemyRoute = s.bay.route_for(i) if routed else null
		if route != null:
			## A route escort (Phase 15 t18): flown by its own follower from the mouth, its brain suspended, seeded by the forwarding rule and no `_rng`
			## draw; nothing of `start_engaged` or the outward boost applies.
			var follower := RouteFollower.new()
			follower.route = route
			follower.origin_override = mouth
			escort.add_child(follower)
			var seed_value := _escort_seed(s, i)
			if brain != null and &"rng_seed" in brain:
				brain.set(&"rng_seed", seed_value)
			if &"rng_seed" in escort:
				escort.set(&"rng_seed", seed_value)
		elif brain != null:
			if &"rng_seed" in brain:
				brain.set(&"rng_seed", _rng.randi_range(1, 0x7FFFFFFF))
			if &"start_engaged" in brain:
				brain.set(&"start_engaged", true)
		if &"squad" in escort:
			escort.set(&"squad", _squad(scene))
		_except_host(escort)
		out.append(escort)
	for escort: Node2D in out:
		container.add_child(escort)
		escort.add_to_group(_owner_group)
		s.children.append(escort)
		var mover := escort.get_node_or_null(^"EnemyMover") as EnemyMover
		if mover != null and not routed:
			mover.boost(outward, _boost_speed, _boost_seconds)
		EventBus.boss_escort_spawned.emit(escort, _host)
	return out


## The boss and [param escort] never collide: it comes out of the hull.
func _except_host(escort: Node2D) -> void:
	if escort is PhysicsBody2D and _host is PhysicsBody2D:
		(escort as PhysicsBody2D).add_collision_exception_with(_host)
		(_host as PhysicsBody2D).add_collision_exception_with(escort)


## The seed of escort [param escort_index] of bay `s`'s next launch: `hash([hash([boss seed, bay index]), launch index])` (Phase 15 t18, the
## `WaveManager.member_seed()` rule written out here so this file names no wave class), where the boss seed is the host's `Brain.rng_seed` (stamped by
## `WaveManager.spawn_seed()`), the escort index being the last forwarding step. Never 0.
func _escort_seed(s: BayState, escort_index: int) -> int:
	var brain := _host.get_node_or_null(^"Brain")
	var boss_seed: int = int(brain.get(&"rng_seed")) if brain != null and &"rng_seed" in brain else 0
	var bay_seed := _forward(boss_seed, _order.find(s))
	var launch_seed := _forward(bay_seed, s.launches)
	return _forward(launch_seed, escort_index)


static func _forward(parent_seed: int, member_index: int) -> int:
	var v := hash([parent_seed, member_index]) & 0x7FFFFFFF
	return v if v != 0 else 1


## Writes [param overrides] on the escort's private `config` (`BaseEnemy._init()` already copied it; never the shared `.tres`).
func _apply_overrides(escort: Node, overrides: Dictionary) -> void:
	if overrides.is_empty():
		return
	var cfg: Variant = escort.get(&"config")
	if not cfg is Resource:
		return
	for key in overrides:
		if key in cfg:
			cfg.set(key, overrides[key])


## One board per payload scene for this object's life (the `CarrierHangars._squad(path)` rule).
func _squad(scene: PackedScene) -> SquadController:
	var key: Variant = scene.resource_path if not scene.resource_path.is_empty() else scene
	if not _squads.has(key):
		_squads[key] = SquadController.new()
	return _squads[key]


func _on_module_destroyed(part: EnemyModule) -> void:
	for s in _order:
		if s.dead:
			continue
		if s.part == part:
			if s.activated and s.bay.trigger == ReinforcementBay.Trigger.ON_OWN_DESTROYED:
				_start_breach(s)
			else:
				_kill(s)
		elif s.activated and s.bay.watch_ids.has(part.module_id):
			if s.bay.trigger == ReinforcementBay.Trigger.ON_SECTOR_LOSS:
				s.queue.append(s.bay.count_for(_is_assault()))
			if s.bay.loss_count > 0 and not s.breaching:
				s.queue.append(s.bay.loss_count)


func _on_phase_entered(_index: int, phase_id: StringName) -> void:
	for s in _order:
		if not s.activated and s.bay.active_from_phase == phase_id:
			s.activated = true
			s.clock = 0.0
			s.due = s.bay.first_delay
	for s in _order:
		if not s.dead and s.activated and s.bay.trigger == ReinforcementBay.Trigger.ON_PHASE and s.bay.on_phase == phase_id:
			s.queue.append(s.bay.count_for(_is_assault()))


## The bay's part is a wreck: its queue goes, a launch mid-OPENING never comes out. The part's own `destroy()` already put its light out.
func _kill(s: BayState) -> void:
	s.dead = true
	s.queue.clear()
	_end_cue(s)
	if s.door != Door.CLOSED:
		s.door = Door.CLOSED
		door_changed.emit(s.bay.bay_id, false)


## ON_OWN_DESTROYED: the part is a wreck; whatever was queued or opening is replaced by the one breach launch.
func _start_breach(s: BayState) -> void:
	s.breaching = true
	s.queue.clear()
	_end_cue(s)
	if s.door != Door.CLOSED:
		s.door = Door.CLOSED
		door_changed.emit(s.bay.bay_id, false)
	s.door_time = 0.0
	s.queue.append(s.bay.count_for(_is_assault()))


## A breach is over once its launch is no longer waiting (launched, refused or dropped): the bay dies for good.
func _end_breach(s: BayState) -> void:
	if s.breaching and s.queue.is_empty() and s.door == Door.CLOSED:
		s.breaching = false
		_kill(s)
