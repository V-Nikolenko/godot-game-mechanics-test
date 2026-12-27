extends RouteActions
## The Heavy Gunship's route actions (Phase 15 t15, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.16; task plan
## docs/plans/cmxw5vw4e003fpk2xgtokz0q3/3-plan.md). A route gunship's brain is suspended, and the brain is what ticks the mounts
## (`HeavyGunshipBrain._tick_weapons()`), so this action set **ticks every mount itself** on the follower's tick: every mount of every
## part, every tick, with the player as the target (so traverse, charge and cooldown keep their clocks and every live mount tracks the
## player), and `can_fire` true only for a part with a running cue and only while the hull is inside the shake-free view. A destroyed
## part's mount is UNPOWERED (`EnemyModule.destroy()`) and only droops. The mounts' `telegraph_gate`s are cleared on setup: on a route
## the cue is the gate (the brain's Missiles gate needs its EMERGENCY window and would never open).
##
## - `battery(side = &"port", bursts = 2)`: the `battery_port` / `battery_starboard` part (`side` `port` or `starboard`, else refused). It fires
##   the weapon the hull's band has armed when it starts (the root's `armed_mount()`: the aimed burst, from `overheat` on the broadside wall) and
##   **keeps that mount to its end**, whatever the band does under it; the next cue takes the new one (Phase 18 t13).
## - `cannon(bursts = 1)`: the nose cannon (Heavy Shell).
## - `rear_missiles(kind = &"DUMB")`: one salvo of the rear pod, `kind` DUMB or PURSUIT (else refused), every rocket that kind
##   (`RocketBatteryMount.kind_override`, no draw from the mount's rng). The brain's rear-arc rule is kept: the pod fires only with the
##   player inside the rear `missile_rear_arc_deg`, never forward across the hull.
##
## Only the cued mount of a part gets `can_fire`. One cue at a time per part (a part already running one, or a wreck, refuses). A cue ends once
## its mount has finished `bursts`
## bursts (counted on its entering COOLDOWN) or its window runs out: `bursts x (charge + (n - 1) x gap + WINDOW_SLACK) + (bursts - 1) x
## cooldown` from the mount's own exports (a wall mount's with its two-wall burst, so an `emergency` entered mid-cue cuts nothing). The mount's own rules still apply (its `fire_range`, traverse and cone): a player it
## cannot line up on in the window gets nothing. **A cue's described duration excludes the mount's trailing cooldown** (battery 2.2 s,
## cannon 3.2 s, pod 5.5 s): a second cue on the same part placed right after the first's described end starts in COOLDOWN and loses a
## burst, so space them by hand. `describe()` gives the battery the wall's duration, the longer of its two weapons.
##
## No heat, no VENT and no EMERGENCY boost on a route (the brain's defensive fight): the vents stay closed and the brain's `HullPhase`
## is not advanced. The root's phase ladder still hears the damage and shows the hull overlays (`heavy_gunship.gd`). Lights follow the brain's mapping: the hull `StateLight` CHARGING while a mount telegraphs, ARMED while a cued mount
## tracks, fires or cools, else OFF; a weapon part's `Light` CHARGING while its mount telegraphs. The cannon's frontal `EnemyShield` is
## faced along the nose every tick. Draws no random numbers; never writes motion. `describe()` is static: durations of the default
## params read from the slot variants of `heavy_gunship.tscn` and those mount scenes, never instantiated.

const BATTERY := &"battery"
const CANNON := &"cannon"
const REAR_MISSILES := &"rear_missiles"
const SCENE_PATH := "res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn"
const BATTERY_DEFAULTS := {"side": &"port", "bursts": 2}
const CANNON_DEFAULTS := {"bursts": 1}
const MISSILE_DEFAULTS := {"kind": &"DUMB"}
## Clock tolerance of a cue's window per burst (s), not tuning: each burst can start a tick late (the mount spends a tick in TRACK after
## its cooldown before the next TELEGRAPH) and its last round can fall a tick after its nominal time; 0.1 s covers both at 30 Hz.
const WINDOW_SLACK := 0.1
## The slot of each part, under `heavy_gunship.tscn`'s root.
const SLOT_PATHS := {
	&"battery_port": "Modules/BatteryPort/MountSlots/Slot0",
	&"battery_starboard": "Modules/BatteryStarboard/MountSlots/Slot0",
	&"cannon": "Modules/Cannon/MountSlots/Slot0",
	&"missiles": "Modules/Missiles/MountSlots/Slot0",
}

## The wall slot of each battery part.
const WALL_SLOT_PATHS := {
	&"battery_port": "Modules/BatteryPort/MountSlots/Slot1",
	&"battery_starboard": "Modules/BatteryStarboard/MountSlots/Slot1",
}

## Part id -> `{ "end": route time the window closes, "bursts_left": int, "mount": the cued TurretMount }` for every running cue.
var _active: Dictionary = {}
## `[EnemyModule, StateLight or null, Array[TurretMount]]` per part, in tree order.
var _parts: Array = []
## Every round / rocket a mount released while a cue ran, `[route time, part id, projectile]` (tests read it).
var fired: Array = []


func setup(a: Node2D, f: RouteFollower) -> void:
	super.setup(a, f)
	var hull := _hull()
	if hull == null:
		return
	for part in hull.modules():
		var mounts := part.mounts()
		_parts.append([part, part.get_node_or_null(^"Light") as StateLight, mounts])
		for mount in mounts:
			mount.telegraph_gate = Callable()
			mount.phase_changed.connect(_on_mount_phase.bind(part.module_id, mount))
			mount.round_fired.connect(_on_round_fired.bind(part.module_id))


func describe() -> Dictionary:
	var d := super.describe()
	var battery := maxf(cue_duration(&"battery_port", 2), cue_duration(&"battery_port", 2, true))
	d[BATTERY] = entry(battery, false, true, false, 0.0, BATTERY_DEFAULTS.duplicate())
	d[CANNON] = entry(cue_duration(&"cannon", 1), false, true, false, 0.0, CANNON_DEFAULTS.duplicate())
	d[REAR_MISSILES] = entry(cue_duration(&"missiles", 1), false, true, false, rocket_tail(), MISSILE_DEFAULTS.duplicate())
	return d


## The variant the shipped scene's slot for [param part_id] authors (read through `get_state()`; BURST_CANNON when unset).
static func slot_variant(part_id: StringName, wall := false) -> int:
	var scene := load(SCENE_PATH) as PackedScene
	var wanted: String = (WALL_SLOT_PATHS if wall else SLOT_PATHS).get(part_id, "")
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


## A cue's window on [param part_id]'s mount (its wall mount with [param wall]) with [param bursts] bursts, from the shipped mount scene's exports
## (static).
static func cue_duration(part_id: StringName, bursts: int, wall := false) -> float:
	var v := slot_variant(part_id, wall)
	var charge := float(TurretMountScenes.export_of(v, &"charge_seconds", 0.0))
	var cooldown := float(TurretMountScenes.export_of(v, &"cooldown_seconds", 0.0))
	var burst := charge
	if v == TurretMount.Variant.ROCKET_BATTERY:
		burst += float(int(TurretMountScenes.export_of(v, &"salvo_count", 1)) - 1) * float(TurretMountScenes.export_of(v, &"salvo_gap", 0.0))
	else:
		burst += float(int(TurretMountScenes.export_of(v, &"burst_count", 1)) - 1) * float(TurretMountScenes.export_of(v, &"burst_gap", 0.0))
	return window_of(burst, cooldown, bursts)


## `bursts x (burst + WINDOW_SLACK) + (bursts - 1) x cooldown`.
static func window_of(burst: float, cooldown: float, bursts: int) -> float:
	return float(bursts) * (burst + WINDOW_SLACK) + float(maxi(bursts - 1, 0)) * cooldown


## The longest the pod's rockets fly: the larger `max_time` of the DUMB and PURSUIT kinds (the pod's pools persist past the ship).
static func rocket_tail() -> float:
	return maxf(EnemyRocketScenes.max_time_of(EnemyRocket.Kind.DUMB), EnemyRocketScenes.max_time_of(EnemyRocket.Kind.PURSUIT))


## `value` as a fireable pod kind (a name or an int: DUMB or PURSUIT), or -1.
static func kind_of(value: Variant) -> int:
	var k := -1
	if value is int:
		k = value
	elif value is String or value is StringName:
		var named: Variant = EnemyRocket.Kind.get(String(value).to_upper())
		k = int(named) if named != null else -1
	return k if k == EnemyRocket.Kind.DUMB or k == EnemyRocket.Kind.PURSUIT else -1


func start(action: StringName, params: Dictionary) -> bool:
	var part_id := &""
	var bursts := 1
	var kind := -1
	match action:
		BATTERY:
			var side := String(params.get("side", BATTERY_DEFAULTS["side"])).to_lower()
			if side == "port":
				part_id = HeavyGunshipBrain.BATTERY_PORT
			elif side == "starboard":
				part_id = HeavyGunshipBrain.BATTERY_STARBOARD
			else:
				return false
			bursts = int(params.get("bursts", BATTERY_DEFAULTS["bursts"]))
		CANNON:
			part_id = HeavyGunshipBrain.CANNON
			bursts = int(params.get("bursts", CANNON_DEFAULTS["bursts"]))
		REAR_MISSILES:
			part_id = HeavyGunshipBrain.MISSILES
			kind = kind_of(params.get("kind", MISSILE_DEFAULTS["kind"]))
			if kind < 0:
				return false
		_:
			return super.start(action, params)
	var entry_ := _part_entry(part_id)
	if entry_.is_empty() or bursts <= 0 or _active.has(part_id):
		return false
	var part := entry_[0] as EnemyModule
	var mounts: Array[TurretMount] = entry_[2]
	if part.is_destroyed() or mounts.is_empty():
		return false
	var mount := actor.call(&"armed_mount", part) as TurretMount
	var burst := float(mount.get(&"charge_seconds")) if &"charge_seconds" in mount else 0.0
	if &"burst_count" in mount:
		var count := int(mount.get(&"burst_count"))
		if mount is BroadsideWallMount:
			count = maxi(count, int(TurretMountScenes.export_of(TurretMount.Variant.BROADSIDE_WALL, &"burst_count", count)))
		burst += float(count - 1) * float(mount.get(&"burst_gap"))
	elif &"salvo_count" in mount:
		burst += float(int(mount.get(&"salvo_count")) - 1) * float(mount.get(&"salvo_gap"))
	_active[part_id] = {"end": follower.route_time() + window_of(burst, mount.cooldown_seconds, bursts), "bursts_left": bursts, "mount": mount}
	if kind >= 0:
		for m in mounts:
			if &"kind_override" in m:
				m.set(&"kind_override", kind)
	return true


func tick(delta: float) -> void:
	super.tick(delta)
	if actor == null or not is_instance_valid(actor) or not actor.is_inside_tree():
		return
	var now := follower.route_time()
	for part_id: StringName in _active.keys():
		var part := _part_entry(part_id)[0] as EnemyModule
		if part.is_destroyed() or float(_active[part_id]["end"]) - now <= CLOCK_EPSILON:
			_finish(part_id)
	var target := TargetInfo.player(actor.get_tree())
	var view_ok := in_view()
	for e: Array in _parts:
		var part := e[0] as EnemyModule
		# Read before the loop: a cue can finish (and be erased) inside a mount's `tick()`.
		var cued: TurretMount = _active[part.module_id]["mount"] if _active.has(part.module_id) else null
		var can_fire := view_ok and cued != null
		if can_fire and part.module_id == HeavyGunshipBrain.MISSILES:
			can_fire = _player_behind(target)
		for mount: TurretMount in e[2]:
			mount.tick(delta, target, can_fire and mount == cued)
	_face_shield()
	_update_lights()


func cancel() -> void:
	super.cancel()
	for part_id: StringName in _active.keys():
		_finish(part_id)
	for e: Array in _parts:
		for mount: TurretMount in e[2]:
			if is_instance_valid(mount):
				mount.scan(0.0)
	_update_lights()


func busy() -> bool:
	return super.busy() or not _active.is_empty()


## True while a cue runs on [param part_id].
func is_active(part_id: StringName) -> bool:
	return _active.has(part_id)


# --- internals --------------------------------------------------------------------------------------------------------------

func _hull() -> ModularHull:
	if actor == null or not actor.has_method(&"modular_hull"):
		return null
	return actor.call(&"modular_hull") as ModularHull


func _part_entry(part_id: StringName) -> Array:
	for e: Array in _parts:
		if (e[0] as EnemyModule).module_id == part_id:
			return e
	return []


func _finish(part_id: StringName) -> void:
	if not _active.has(part_id):
		return
	_active.erase(part_id)
	var e := _part_entry(part_id)
	if e.is_empty():
		return
	for m: TurretMount in e[2]:
		if is_instance_valid(m) and &"kind_override" in m:
			m.set(&"kind_override", -1)


## A burst ends when its mount enters COOLDOWN (the only way in is the end of a FIRE); the cue ends after its last one. Only the cued mount's
## bursts count.
func _on_mount_phase(p: int, part_id: StringName, mount: TurretMount) -> void:
	if p != TurretMount.Phase.COOLDOWN or not _active.has(part_id) or _active[part_id]["mount"] != mount:
		return
	var left := int(_active[part_id]["bursts_left"]) - 1
	_active[part_id]["bursts_left"] = left
	if left <= 0:
		_finish(part_id)


func _on_round_fired(projectile: Node2D, part_id: StringName) -> void:
	fired.append([follower.route_time() if follower != null else 0.0, part_id, projectile])


## The brain's rear-arc rule (`HeavyGunshipBrain._missiles_open()`): the player off the nose by at least 180 - arc / 2 degrees.
func _player_behind(target: TargetInfo) -> bool:
	if target == null or not target.has_target:
		return false
	var to_player := target.position - actor.global_position
	if to_player.length_squared() < 1e-6:
		return false
	var cfg := actor.get(&"config") as HeavyGunshipConfig
	var arc := cfg.missile_rear_arc_deg if cfg != null else 360.0
	var off_nose := rad_to_deg(absf(_nose().angle_to(to_player)))
	return off_nose >= 180.0 - arc * 0.5 - HeavyGunshipBrain.CLOCK_EPS


func _nose() -> Vector2:
	return Vector2.RIGHT.rotated(actor.rotation + EnemyMover.sprite_forward_angle_of(actor))


func _face_shield() -> void:
	var e := _part_entry(HeavyGunshipBrain.CANNON)
	if e.is_empty():
		return
	var shield := (e[0] as Node).get_node_or_null(^"Shield") as EnemyShield
	if shield != null and not shield.is_queued_for_deletion():
		shield.face(_nose())


func _update_lights() -> void:
	var hull_state: int = StateLight.State.OFF
	for e: Array in _parts:
		var part := e[0] as EnemyModule
		if not is_instance_valid(part) or part.is_destroyed():
			continue
		var part_state: int = StateLight.State.OFF
		for mount: TurretMount in e[2]:
			var p := mount.phase()
			if p == TurretMount.Phase.TELEGRAPH:
				part_state = StateLight.State.CHARGING
				hull_state = StateLight.State.CHARGING
			elif hull_state == StateLight.State.OFF and _active.has(part.module_id) \
					and (p == TurretMount.Phase.TRACK or p == TurretMount.Phase.FIRE or p == TurretMount.Phase.COOLDOWN):
				hull_state = StateLight.State.ARMED
		var light := e[1] as StateLight
		if light != null and part.role != EnemyModule.Role.WEAK_POINT and light.get_state() != part_state:
			light.set_state(part_state)
	var hull_light := _state_light()
	if hull_light != null and hull_light.get_state() != hull_state:
		hull_light.set_state(hull_state)
