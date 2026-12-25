extends RouteActions
## The Carrier's route actions (Phase 15 t17, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.18; task plan
## docs/plans/cmxw5vw4k003npk2xrkr94z1f/3-plan.md). A route carrier's brain is suspended, and the brain is what ticks its mounts, its
## anti-approach ring and its hangars (`CarrierBrain._tick_weapons()` / `_tick_hangars()`), so this action set ticks all three itself on
## the follower's tick, every tick: the hangars with the schedule off (`CarrierHangars.tick(delta, false)`: on a route a hangar opens only
## on a cue), the ring (its only clock on a route), and every mount with the player as the target and `can_fire` true only for a part with
## a running cue and only while the hull is inside the shake-free view.
##
## - `launch(hangar = &"port", count = 2, route = &"", spacing = 0.5)`: the hangar's doors open (hittable, yellow light) and
##   `door_open_seconds` (0.8 s) later the first of `count` swarm drones (`config.assault_hangar_scene`) comes out of its `Mouth`, the
##   others `spacing` s apart, through `CarrierHangars.cue_launch()`. Each drone flies the `RouteLaunchPath` child of the carrier's spawn
##   named `route` (`launch_route()`; points relative to the launch point), **mirrored about its launch point for the starboard hangar**
##   (`mirrored(0.0)`: port is the hull's local +x, world +x at rotation 0), from the mouth's world position on its own release tick
##   (`RouteFollower.origin_override`). Seeds: `WaveManager.member_seed(carrier seed, k)`, k counting every drone this carrier released
##   (carrier seed = its `Brain.rng_seed`; 0 writes none). A drone whose release tick finds the hull out of view is skipped (the count
##   still advances). **Refused** for an unknown hangar, `count` <= 0, `spacing` < 0, a missing route name, a wrecked hangar, a hangar
##   whose door cycle still runs (the described duration excludes the 2.0 s door hold: a second launch on the same hangar inside it is
##   refused, so space them by hand) or a hull out of view. A launch a lost gun queued never opens on a route and does not make the hangar busy.
##   The drones are the carrier's escorts: they die with it and vanish when it leaves, so their route must end before the carrier's does (lint L15, `children_die_with_ship()`). `spacing` 0.5 s is *(judgement)*, an untested starting value.
## - `battery(side = &"port", bursts = 2)`: the gun_port / gun_starboard BURST_CANNON; `bow_cannon(bursts = 1)`: the bow HEAVY_CANNON
##   (`HullMounts/Bow`). The Heavy Gunship's rule (t15): a cue ends once its mount finished `bursts` bursts (counted on its entering
##   COOLDOWN) or its window ran out (`bursts x (charge + (n - 1) x gap + WINDOW_SLACK) + (bursts - 1) x cooldown`, from the mount scene's
##   exports); the mount's own traverse, range and cone still apply. One cue per part at a time; a wreck refuses.
## - `missiles(bursts = 1)` (Phase 18 t7): one salvo per burst from the dorsal bank, every rocket PURSUIT (`RocketBatteryMount.kind_override`,
##   no draw). The brain's minimum range stays: nothing leaves while the player is within `missile_min_range` of the hull centre.
## - `stern_gun(bursts = 1)`: the RAPID_PULSE gun on the stern (`HullMounts/Stern`, 60 degrees aft). It and `missiles` are **refused until the
##   core is open** (`CarrierBrain.weapon_armed()`): the author places the cue, the player's damage decides whether it happens.
## - `pulse_ring(gap_deg = 0.0)`: one ring from the hull centre (`Carrier.pulse_ring()`), its first gap at `gap_deg` (a cue param, never a
##   random draw). Refused out of view or while a ring is in TELEGRAPH / EXPANDING.
##
## - `side_beam(side = &"port")` (Phase 18 t6): that gun's side beam (`carrier_side_beam.tscn`: 1.2 s warning line, 2.5 s lit, 900 px straight out of the flank)
##   in any phase: the author placed it. It burns where the hull points, so give the route no turn while one is lit. Refused for an unknown side, a wreck, out of
##   view, while a beam runs on either side (never both), or while that side's `battery` cue runs; a `battery` is refused while its side's beam runs. Like the
##   ring, a started beam is not stopped by leaving the view. Losing the gun puts it out at once (the root's and the brain's part listeners run suspended too).
##
## `setup()` clears every mount's `telegraph_gate` (the brain's attack gate): on a route the cue is the gate, the Heavy Gunship's rule.
##
## `cancel()` (route end, an EMP window's start, the carrier leaving the tree) silences every mount, puts the side beams out, ends the ring at once (a telegraph goes
## OFF, an expanding band is cancelled and its fade finished on the spot: the brain's `_kill_ring`) and seals every cue-opened hangar
## (`CarrierHangars.seal_cue_bays()`): no drone comes out after it and no hangar stays open through the exit.
##
## Only the hull `StateLight` is driven
## (CHARGING while a mount, a beam or the ring telegraphs, ARMED while a cued mount tracks, fires or cools, a beam is lit or the ring expands, else OFF); the
## hangar lights are `CarrierHangars`'. **A mirrored carrier copy** (`mirror` on its spawn) gets mirrored launch routes but unchanged cue
## params on an unflipped hull, so its drones would cross the hull: author a second spawn instead (DECISIONS, Phase 15 t17).
## Draws no random numbers; never writes motion. `describe()` is static: `carrier.tscn`'s slot variants and the ring through `get_state()`,
## the mount scenes through `TurretMountScenes.export_of`, the shipped `carrier_config.tres` through `load()`; never instantiated.

const LAUNCH := &"launch"
const BATTERY := &"battery"
const BOW_CANNON := &"bow_cannon"
const PULSE_RING := &"pulse_ring"
const MISSILES := &"missiles"
const STERN_GUN := &"stern_gun"
const SIDE_BEAM := &"side_beam"
const SCENE_PATH := "res://assault/scenes/enemies/carrier/carrier.tscn"
const CONFIG_PATH := "res://assault/scenes/enemies/carrier/carrier_config.tres"
const RING_PATH := "res://assault/scenes/enemies/carrier/carrier_pulse_ring.tscn"
const SIDE_BEAM_PATH := "res://assault/scenes/enemies/carrier/carrier_side_beam.tscn"
const LAUNCH_SPACING := 0.5
const BATTERY_DEFAULTS := {"side": &"port", "bursts": 2}
const BOW_DEFAULTS := {"bursts": 1}
const MISSILE_DEFAULTS := {"bursts": 1}
const STERN_DEFAULTS := {"bursts": 1}
const RING_DEFAULTS := {"gap_deg": 0.0}
const BEAM_DEFAULTS := {"side": &"port"}
## Clock tolerance of a cue's window per burst (s), not tuning: the Heavy Gunship's (t15).
const WINDOW_SLACK := 0.1
## The cued guns: id -> the slot under `carrier.tscn`'s root.
const BOW := &"bow"
const SLOT_PATHS := {
	&"gun_port": "Modules/GunPort/MountSlots/Slot0",
	&"gun_starboard": "Modules/GunStarboard/MountSlots/Slot0",
	&"bow": "HullMounts/Bow",
	&"dorsal": "HullMounts/Dorsal",
	&"stern": "HullMounts/Stern",
}

## Gun id (`gun_port` / `gun_starboard` / `bow` / `dorsal` / `stern`) -> `{ "end": route time the window closes, "bursts_left": int }` per running cue.
var _active: Dictionary = {}
## `[gun id, EnemyModule or null (a hull system), TurretMount]` per gun: every mount the carrier has.
var _guns: Array = []
var _ring: EnergyRing
## Gun part id -> its side beam.
var _beams: Dictionary = {}
var _hangars: CarrierHangars
## Drones this carrier's actions released (the seed index).
var _released := 0
## Every round a cued mount released, `[route time, part id, projectile]`, and every drone, `[route time, hangar id, drone]` (tests read them).
var fired: Array = []
var launched: Array = []


func setup(a: Node2D, f: RouteFollower) -> void:
	super.setup(a, f)
	var carrier := actor as Carrier
	if carrier == null:
		return
	_hangars = carrier.hangars()
	_ring = carrier.pulse_ring()
	var hull := carrier.modular_hull()
	for id: StringName in [CarrierBrain.GUN_PORT, CarrierBrain.GUN_STARBOARD]:
		var part := hull.module(id)
		var mounts := hull.mounts_of(id)
		if part != null and not mounts.is_empty():
			_add_gun(id, part, mounts[0])
	if carrier.bow_mount() != null:
		_add_gun(BOW, null, carrier.bow_mount())
	var bank := carrier.missile_mount() as RocketBatteryMount
	if bank != null:
		bank.kind_override = EnemyRocket.Kind.PURSUIT  # for good: the brain never takes a route ship back
		_add_gun(CarrierBrain.DORSAL, null, bank)
	if carrier.stern_mount() != null:
		_add_gun(CarrierBrain.STERN, null, carrier.stern_mount())
	for id: StringName in [CarrierBrain.GUN_PORT, CarrierBrain.GUN_STARBOARD]:
		_beams[id] = carrier.side_beam(id)


func describe() -> Dictionary:
	var d := super.describe()
	var cfg := load(CONFIG_PATH) as CarrierConfig
	var count := cfg.assault_launch_count if cfg != null else 2
	var door := cfg.door_open_seconds if cfg != null else 0.8
	d[LAUNCH] = entry(door + float(maxi(count - 1, 0)) * LAUNCH_SPACING, false, true, false, 0.0,
			{"hangar": &"port", "count": count, "route": &"", "spacing": LAUNCH_SPACING})
	d[BATTERY] = entry(cue_duration(CarrierBrain.GUN_PORT, 2), false, true, false, 0.0, BATTERY_DEFAULTS.duplicate())
	d[BOW_CANNON] = entry(cue_duration(BOW, 1), false, true, false, 0.0, BOW_DEFAULTS.duplicate())
	d[MISSILES] = entry(cue_duration(CarrierBrain.DORSAL, 1), false, true, false,
			EnemyRocketScenes.max_time_of(EnemyRocket.Kind.PURSUIT), MISSILE_DEFAULTS.duplicate())
	d[STERN_GUN] = entry(cue_duration(CarrierBrain.STERN, 1), false, true, false, 0.0, STERN_DEFAULTS.duplicate())
	d[PULSE_RING] = entry(ring_duration(), false, true, false, 0.0, RING_DEFAULTS.duplicate())
	d[SIDE_BEAM] = entry(beam_duration(), false, true, false, 0.0, BEAM_DEFAULTS.duplicate())
	return d


## Lint L8: a launch's drones outlive the cue by the door telegraph + the spacing of the last + its launch route's total time (the
## starboard mirror has the same total). §2.18's formula without the door time understates it by 0.8 s (DECISIONS, Phase 15 t17).
func cue_tail(action: StringName, params: Dictionary, launch_routes: Dictionary) -> float:
	if action != LAUNCH:
		return super.cue_tail(action, params, launch_routes)
	var route: Variant = launch_routes.get(_param_name(params, &"route"))
	if not route is EnemyRoute:
		return 0.0
	var cfg := load(CONFIG_PATH) as CarrierConfig
	var count := int(params.get("count", cfg.assault_launch_count if cfg != null else 2))
	var spacing := float(params.get("spacing", LAUNCH_SPACING))
	var door := cfg.door_open_seconds if cfg != null else 0.8
	return door + float(maxi(count - 1, 0)) * maxf(spacing, 0.0) + _route_total(route)


## The drones are the carrier's escorts (Phase 18): lint L15.
func children_die_with_ship(action: StringName) -> bool:
	return action == LAUNCH


## The variant `carrier.tscn` authors on the slot of [param part_id] (BURST_CANNON when unset).
static func slot_variant(part_id: StringName) -> int:
	var scene := load(SCENE_PATH) as PackedScene
	var wanted: String = SLOT_PATHS.get(part_id, "")
	if scene == null or wanted == "":
		return TurretMount.Variant.BURST_CANNON
	var state := scene.get_state()
	for i in state.get_node_count():
		if String(state.get_node_path(i)).trim_prefix("./") != wanted:
			continue
		for k in state.get_node_property_count(i):
			if state.get_node_property_name(i, k) == &"variant":
				return int(state.get_node_property_value(i, k))
		return TurretMount.Variant.BURST_CANNON
	return TurretMount.Variant.BURST_CANNON


## A cue's window on [param part_id]'s mount with [param bursts] bursts, from the shipped mount scene's exports (static); the bank's cooldown is
## the config's, as the root writes it.
static func cue_duration(part_id: StringName, bursts: int) -> float:
	var v := slot_variant(part_id)
	var rockets := v == TurretMount.Variant.ROCKET_BATTERY
	var count := int(TurretMountScenes.export_of(v, &"salvo_count" if rockets else &"burst_count", 1))
	var gap := float(TurretMountScenes.export_of(v, &"salvo_gap" if rockets else &"burst_gap", 0.0))
	var burst := float(TurretMountScenes.export_of(v, &"charge_seconds", 0.0)) + float(count - 1) * gap
	var cooldown := float(TurretMountScenes.export_of(v, &"cooldown_seconds", 0.0))
	if part_id == CarrierBrain.DORSAL:
		var cfg := load(CONFIG_PATH) as CarrierConfig
		cooldown = cfg.missile_cooldown if cfg != null else cooldown
	return window_of(burst, cooldown, bursts)


## `bursts x (burst + WINDOW_SLACK) + (bursts - 1) x cooldown`.
static func window_of(burst: float, cooldown: float, bursts: int) -> float:
	return float(bursts) * (burst + WINDOW_SLACK) + float(maxi(bursts - 1, 0)) * cooldown


## One ring's life: telegraph + the expansion to `max_radius` + the fade, from `carrier_pulse_ring.tscn` (its base scene's for what it leaves unset).
static func ring_duration() -> float:
	var scene := load(RING_PATH) as PackedScene
	var telegraph := float(EnemyBeamScenes.export_of_scene(scene, &"telegraph_seconds", EnemyBeamScenes.ring_export(&"telegraph_seconds", 0.8)))
	var speed := float(EnemyBeamScenes.export_of_scene(scene, &"ring_speed", EnemyBeamScenes.ring_export(&"ring_speed", 360.0)))
	var radius := float(EnemyBeamScenes.export_of_scene(scene, &"max_radius", EnemyBeamScenes.ring_export(&"max_radius", 280.0)))
	var fade := float(EnemyBeamScenes.export_of_scene(scene, &"fade_seconds", EnemyBeamScenes.ring_export(&"fade_seconds", 0.15)))
	return telegraph + (radius / speed if speed > 0.0 else 0.0) + fade


## One side beam's life: telegraph + lit + fade, from `carrier_side_beam.tscn`.
static func beam_duration() -> float:
	var scene := load(SIDE_BEAM_PATH) as PackedScene
	var total := 0.0
	for key: StringName in [&"telegraph_seconds", &"active_seconds", &"fade_seconds"]:
		total += float(EnemyBeamScenes.export_of_scene(scene, key, EnemyBeamScenes.export_of(EnemyBeam.Kind.BEAM, key, 0.0)))
	return total


func start(action: StringName, params: Dictionary) -> bool:
	match action:
		LAUNCH:
			return _launch(params)
		BATTERY:
			var gun := _gun_on_side(params, BATTERY_DEFAULTS["side"])
			if gun == &"":
				return _refuse(action, "unknown side '%s'" % params.get("side"))
			if _beams[gun].phase() != EnemyBeam.Phase.OFF:
				return _refuse(action, "the beam of %s is running" % gun)
			return _start_gun(gun, int(params.get("bursts", BATTERY_DEFAULTS["bursts"])))
		SIDE_BEAM:
			return _side_beam(_gun_on_side(params, BEAM_DEFAULTS["side"]))
		BOW_CANNON:
			return _start_gun(BOW, int(params.get("bursts", BOW_DEFAULTS["bursts"])))
		MISSILES:
			return _start_core_gun(CarrierBrain.DORSAL, int(params.get("bursts", MISSILE_DEFAULTS["bursts"])))
		STERN_GUN:
			return _start_core_gun(CarrierBrain.STERN, int(params.get("bursts", STERN_DEFAULTS["bursts"])))
		PULSE_RING:
			return _pulse(float(params.get("gap_deg", RING_DEFAULTS["gap_deg"])))
	return super.start(action, params)


func tick(delta: float) -> void:
	super.tick(delta)
	if actor == null or not is_instance_valid(actor) or not actor.is_inside_tree():
		return
	if _hangars != null:
		_hangars.tick(delta, false)
	if _ring != null and is_instance_valid(_ring):
		_ring.tick(delta)
	for beam: EnemyBeam in _beams.values():
		beam.tick(delta)
	var now := follower.route_time()
	for id: StringName in _active.keys():
		if not _gun_live(id) or float(_active[id]["end"]) - now <= CLOCK_EPSILON:
			_active.erase(id)
	var target := TargetInfo.player(actor.get_tree())
	var view_ok := in_view()
	for e: Array in _guns:
		var can_fire: bool = view_ok and _active.has(e[0])
		if can_fire and e[0] == CarrierBrain.DORSAL:
			can_fire = _beyond_missile_range(target)
		(e[2] as TurretMount).tick(delta, target, can_fire)
	_update_light()


func cancel() -> void:
	super.cancel()
	_active.clear()
	for e: Array in _guns:
		if is_instance_valid(e[2]):
			(e[2] as TurretMount).scan(0.0)
	_kill_ring()
	if is_instance_valid(actor) and actor is Carrier:
		(actor as Carrier).cancel_side_beams()
	if _hangars != null:
		_hangars.seal_cue_bays()
	_update_light()


func busy() -> bool:
	return super.busy() or not _active.is_empty()


## True while a cue runs on gun [param id] (`gun_port`, `gun_starboard`, `bow`, `dorsal` or `stern`).
func is_active(id: StringName) -> bool:
	return _active.has(id)


# --- internals --------------------------------------------------------------------------------------------------------------

func _add_gun(id: StringName, part: EnemyModule, mount: TurretMount) -> void:
	_guns.append([id, part, mount])
	mount.telegraph_gate = Callable()
	mount.phase_changed.connect(_on_mount_phase.bind(id))
	mount.round_fired.connect(_on_round_fired.bind(id))


func _gun_entry(id: StringName) -> Array:
	for e: Array in _guns:
		if e[0] == id:
			return e
	return []


## The gun's part lives (a hull system has none: it lives with the carrier).
func _gun_live(id: StringName) -> bool:
	var e := _gun_entry(id)
	if e.is_empty():
		return false
	var part: Variant = e[1]
	return part == null or (is_instance_valid(part) and not (part as EnemyModule).is_destroyed())


func _start_gun(id: StringName, bursts: int) -> bool:
	var e := _gun_entry(id)
	if e.is_empty() or bursts <= 0 or _active.has(id) or not _gun_live(id):
		return _refuse(id, "wrecked, busy or no bursts")
	var mount := e[2] as TurretMount
	var burst := float(mount.get(&"charge_seconds")) if &"charge_seconds" in mount else 0.0
	if &"burst_count" in mount:
		burst += float(int(mount.get(&"burst_count")) - 1) * float(mount.get(&"burst_gap"))
	elif &"salvo_count" in mount:
		burst += float(int(mount.get(&"salvo_count")) - 1) * float(mount.get(&"salvo_gap"))
	_active[id] = {"end": follower.route_time() + window_of(burst, mount.cooldown_seconds, bursts), "bursts_left": bursts}
	return true


## A weapon of the open core: refused while its rung has not armed it.
func _start_core_gun(id: StringName, bursts: int) -> bool:
	var brain := actor.get_node_or_null(^"Brain") as CarrierBrain
	if brain == null or not brain.weapon_armed(id):
		return _refuse(id, "the core is plated")
	return _start_gun(id, bursts)


## The brain's minimum range for the bank, which holds on a route too.
func _beyond_missile_range(target: TargetInfo) -> bool:
	var carrier := actor as Carrier
	if carrier == null or carrier.config == null or target == null or not target.has_target:
		return false
	return actor.global_position.distance_to(target.position) > carrier.config.missile_min_range


## A burst ends when its mount enters COOLDOWN; the cue ends after its last one.
func _on_mount_phase(p: int, id: StringName) -> void:
	if p != TurretMount.Phase.COOLDOWN or not _active.has(id):
		return
	var left := int(_active[id]["bursts_left"]) - 1
	_active[id]["bursts_left"] = left
	if left <= 0:
		_active.erase(id)


func _on_round_fired(projectile: Node2D, id: StringName) -> void:
	fired.append([follower.route_time() if follower != null else 0.0, id, projectile])


## `gun_port` / `gun_starboard` for a cue's `side`, `&""` for anything else.
func _gun_on_side(params: Dictionary, default: StringName) -> StringName:
	match String(params.get("side", default)).to_lower():
		"port":
			return CarrierBrain.GUN_PORT
		"starboard":
			return CarrierBrain.GUN_STARBOARD
	return &""


func _side_beam(gun: StringName) -> bool:
	if gun == &"" or not _beams.has(gun) or not _gun_live(gun):
		return _refuse(SIDE_BEAM, "no live gun '%s'" % gun)
	if not in_view():
		return _refuse(SIDE_BEAM, "out of view")
	if _active.has(gun):
		return _refuse(SIDE_BEAM, "the battery of %s is cued" % gun)
	for beam: EnemyBeam in _beams.values():
		if beam.phase() != EnemyBeam.Phase.OFF:
			return _refuse(SIDE_BEAM, "a beam is running")
	(_beams[gun] as EnemyBeam).start()
	return true


func _pulse(gap_deg: float) -> bool:
	if _ring == null or not is_instance_valid(_ring):
		return _refuse(PULSE_RING, "no ring")
	if not in_view():
		return _refuse(PULSE_RING, "out of view")
	var p := _ring.phase()
	if p == EnergyRing.Phase.TELEGRAPH or p == EnergyRing.Phase.EXPANDING:
		return _refuse(PULSE_RING, "a ring is running")
	_ring.start(gap_deg)
	return true


## Ends the ring at once (the brain's `_kill_ring`): a telegraph goes OFF, an expanding band is cancelled into FADE and the fade finished here.
func _kill_ring() -> void:
	if _ring == null or not is_instance_valid(_ring):
		return
	_ring.cancel()
	if _ring.phase() == EnergyRing.Phase.FADE:
		_ring.tick(_ring.fade_seconds)


func _launch(params: Dictionary) -> bool:
	var carrier := actor as Carrier
	if carrier == null or not carrier.is_inside_tree() or _hangars == null:
		return _refuse(LAUNCH, "not a live carrier")
	var side := String(params.get("hangar", &"port")).to_lower()
	var id := CarrierHangars.PORT if side == "port" else CarrierHangars.STARBOARD if side == "starboard" else &""
	if id == &"":
		return _refuse(LAUNCH, "unknown hangar '%s'" % side)
	var count := int(params.get("count", carrier.config.assault_launch_count if carrier.config != null else 2))
	var spacing := float(params.get("spacing", LAUNCH_SPACING))
	if count <= 0 or spacing < 0.0:
		return _refuse(LAUNCH, "count %d, spacing %.2f" % [count, spacing])
	var route := launch_route(_param_name(params, &"route"))
	if route == null:
		return _refuse(LAUNCH, "no launch route '%s'" % _param_name(params, &"route"))
	if not in_view():
		return _refuse(LAUNCH, "out of view")
	var path := carrier.config.assault_hangar_scene if carrier.config != null else ""
	var scene := load(path) as PackedScene if path != "" else null
	if scene == null:
		return _refuse(LAUNCH, "no hangar scene")
	var flown := route.mirrored(0.0) if id == CarrierHangars.STARBOARD else route
	if not _hangars.cue_launch(id, count, spacing, _make_drone.bind(scene, flown, id)):
		return _refuse(LAUNCH, "hangar %s wrecked or busy" % id)
	return true


## One drone at [param mouth] (world): the hangar scene with a `RouteFollower` on [param route] from there, seeded; null (skipped) out of
## view. Called by the launcher on the release tick; it adds the drone to the carrier's escort container.
func _make_drone(mouth: Vector2, scene: PackedScene, route: EnemyRoute, id: StringName) -> Node2D:
	if actor == null or not is_instance_valid(actor) or not in_view():
		return null
	var drone := scene.instantiate() as Node2D
	if drone == null:
		return null
	var f := RouteFollower.new()
	f.name = &"RouteFollower"
	f.route = route
	f.origin_override = mouth  # the launch point: the route's (0, 0)
	f.wave_manager = follower.wave_manager if follower != null and is_instance_valid(follower) else null
	drone.add_child(f)
	var brain := actor.get_node_or_null(^"Brain") as EnemyBrain
	var carrier_seed: int = brain.rng_seed if brain != null else 0
	if carrier_seed != 0:
		WaveManager.stamp_seed(drone, WaveManager.member_seed(carrier_seed, _released))
	_released += 1
	launched.append([follower.route_time() if follower != null else 0.0, id, drone])
	return drone


func _update_light() -> void:
	var light := _state_light()
	if light == null:
		return
	var charging := false
	var armed := false
	if _ring != null and is_instance_valid(_ring):
		charging = _ring.phase() == EnergyRing.Phase.TELEGRAPH
		armed = _ring.phase() == EnergyRing.Phase.EXPANDING
	for beam: EnemyBeam in _beams.values():
		charging = charging or beam.phase() == EnemyBeam.Phase.TELEGRAPH
		armed = armed or beam.phase() == EnemyBeam.Phase.ACTIVE
	for e: Array in _guns:
		var mount := e[2] as TurretMount
		if not is_instance_valid(mount):
			continue
		var p := mount.phase()
		if p == TurretMount.Phase.TELEGRAPH:
			charging = true
		elif _active.has(e[0]) and (p == TurretMount.Phase.TRACK or p == TurretMount.Phase.FIRE or p == TurretMount.Phase.COOLDOWN):
			armed = true
	var want: int = StateLight.State.CHARGING if charging else StateLight.State.ARMED if armed else StateLight.State.OFF
	if light.get_state() != want:
		light.set_state(want)


static func _route_total(route: EnemyRoute) -> float:
	if route == null or route.curve == null or route.curve.point_count < 2:
		return 0.0
	return RouteTimeline.new(route).total_time()


static func _param_name(params: Dictionary, key: StringName) -> StringName:
	return StringName(str(params.get(key, params.get(String(key), ""))))


func _refuse(action: StringName, why: String) -> bool:
	if OS.is_stdout_verbose():
		print("[CarrierRouteActions] %s refused %s: %s" % [actor.name if actor != null else "?", action, why])
	return false
