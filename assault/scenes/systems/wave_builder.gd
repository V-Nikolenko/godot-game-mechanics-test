## Wave builder utilities — shared helpers for defining enemy waves.
## Usage: var b = WaveBuilder.new()
##        b.wave(3.0, [ b.fighter().at(0, -150).move(b.straight(120)).delay(0.5) ])
class_name WaveBuilder

# ── SpawnConfig — fluent spawn entry builder ──────────────────────────────────

class SpawnConfig:
	var _scene: String
	var _offset: Vector2                                             = Vector2.ZERO
	var _movement: MovementResource                                  = null
	var _delay: float                                                = 0.0
	var _exit_mode: EnemyPathMover.ExitMode = EnemyPathMover.ExitMode.FREE_ON_SCREEN_EXIT
	var _exit_time: float                                            = 0.0
	var _formation: FormationResource                                = null
	var _props: Dictionary                                           = {}
	var _look_in_moving_direction: bool                              = true
	var _look_angle: float                                           = 0.0
	var _squad_id: StringName                                        = &""
	# Route spawning (Phase 15 t6, plan §2.7). `_route` null = the old path.
	var _route: EnemyRoute                                           = null
	var _anchor: AssaultFrame.RouteSpawnAnchor                       = AssaultFrame.RouteSpawnAnchor.VIEW_AT_SPAWN
	var _cues: Array[RouteCue]                                       = []
	var _name: StringName                                            = &""
	var _mirror: bool                                                = false
	var _train_count: int                                            = 1
	var _train_spacing: float                                        = 0.0

	func _init(scene: String) -> void:
		_scene = scene

	## Spawn position relative to camera centre (px).
	func at(x: float, y: float) -> SpawnConfig:
		_offset = Vector2(x, y)
		return self

	## Movement path to follow.
	func move(m: MovementResource) -> SpawnConfig:
		_movement = m
		return self

	## Seconds after the wave trigger before this ship spawns.
	func delay(d: float) -> SpawnConfig:
		_delay = d
		return self

	## Free the entity after a fixed number of seconds (FREE_ON_DURATION).
	func free_after(seconds: float) -> SpawnConfig:
		_exit_mode = EnemyPathMover.ExitMode.FREE_ON_DURATION
		_exit_time = seconds
		return self

	## Expand this entry into a formation of ships.
	func formation(f: FormationResource) -> SpawnConfig:
		_formation = f
		return self

	## Loose entries in the same b.wave() call that share an id form one squad (§2.4.1). No id
	## means a squad of one. Ignored on an entry that also calls .formation() — a formation is
	## always automatically one squad.
	func squad(id: StringName) -> SpawnConfig:
		_squad_id = id
		return self

	## Shoot straight in the direction of travel (ignores player position).
	func shoot_forward() -> SpawnConfig:
		_props["aim_mode"] = "FORWARD"
		return self

	## Aim each shot at the nearest player.
	func shoot_at_player() -> SpawnConfig:
		_props["aim_mode"] = "PLAYER"
		return self

	## Face the direction of travel (default — provided for symmetry/clarity).
	func look_in_travel_direction() -> SpawnConfig:
		_look_in_moving_direction = true
		return self

	## Lock the ship to a fixed rotation (radians).
	## Sprite convention: 0 = down, PI = up, PI/2 = left, -PI/2 = right.
	func look_at_angle(angle: float) -> SpawnConfig:
		_look_in_moving_direction = false
		_look_angle = angle
		return self

	## Fly a drawn route (view pixels, anchored at the spawn tick unless `anchor` says otherwise). `.at()` and `.move()` are
	## ignored for a route entry.
	func route(r: EnemyRoute, anchor: AssaultFrame.RouteSpawnAnchor = AssaultFrame.RouteSpawnAnchor.VIEW_AT_SPAWN) -> SpawnConfig:
		_route = r
		_anchor = anchor
		return self

	## Adds a cue `time` seconds after spawn to the route (the route resource itself is never written: the entry gets a copy).
	## Call `.route()` first (either order works; the cues are applied when the entry is built).
	func cue(action: StringName, time: float, params: Dictionary = {}) -> SpawnConfig:
		var c := RouteCue.new()
		c.action = action
		c.time = time
		c.params = params.duplicate(true)
		_cues.append(c)
		return self

	## A cue `offset` seconds after the ship arrives at stop `stop` of the route.
	func cue_at_stop(action: StringName, stop: int, offset: float = 0.0, params: Dictionary = {}) -> SpawnConfig:
		var c := RouteCue.new()
		c.action = action
		c.stop = stop
		c.offset = offset
		c.params = params.duplicate(true)
		_cues.append(c)
		return self

	## The spawn's name, unique within the section; `WaveManager.live_spawn(name)` finds it.
	func named(spawn_name: StringName) -> SpawnConfig:
		_name = spawn_name
		return self

	## Also spawn the route's mirror image (named `<name>_m`).
	func mirrored() -> SpawnConfig:
		_mirror = true
		return self

	## `count` ships on the same route, `spacing` seconds apart (members after the first are named `<name>_t<k>`).
	func train(count: int, spacing: float) -> SpawnConfig:
		_train_count = count
		_train_spacing = spacing
		return self

	## Set an arbitrary initial property on the spawned node: entity.set(key, value).
	func prop(key: String, value: Variant) -> SpawnConfig:
		_props[key] = value
		return self

# ── Ship constructors ─────────────────────────────────────────────────────────

func fighter()        -> SpawnConfig: return SpawnConfig.new(FIGHTER)
func drone()          -> SpawnConfig: return SpawnConfig.new(DRONE)
func ram()            -> SpawnConfig: return SpawnConfig.new(RAM)
func sniper()         -> SpawnConfig: return SpawnConfig.new(SNIPER)
func sniper_enemy()   -> SpawnConfig: return SpawnConfig.new(SNIPER_ENEMY)
func gatling_interceptor() -> SpawnConfig: return SpawnConfig.new(GATLING_INTERCEPTOR)
func razor_drone()    -> SpawnConfig: return SpawnConfig.new(RAZOR_DRONE)
## The Heavy Gunship (Phase 10): a modular gun platform with its own brain and mover. Never give it a `.move()` (t11 takes level 1's rails off).
func heavy_gunship()  -> SpawnConfig: return SpawnConfig.new(HEAVY_GUNSHIP)
## The Carrier (Phase 10): an armoured capital ship built from parts. In Assault it crosses the corridor top to bottom at a constant 90 px/s (its life
## is fixed by spawn y and speed; an EMP does not stop it) and its x is world-anchored like a turret group's: `.at(x, y)` lands at world x `640 + 2·x`.
## Never in an ENEMIES_CLEARED section as an AI spawn (since Phase 15 t20b a level's ships are route spawns: lint L8 decides). Never give it a `.move()`.
func carrier()        -> SpawnConfig: return SpawnConfig.new(CARRIER)
func bomber()         -> SpawnConfig: return SpawnConfig.new(BOMBER)
func missile_corvette() -> SpawnConfig: return SpawnConfig.new(MISSILE_CORVETTE)
func support_ship()   -> SpawnConfig: return SpawnConfig.new(SUPPORT_SHIP)
func mine_layer()     -> SpawnConfig: return SpawnConfig.new(MINE_LAYER)
## A Stationary Defense Turret (Phase 8): `.prop("variant", TurretMount.Variant.X)` picks its weapon (applied before `add_child`).
func defense_turret() -> SpawnConfig: return SpawnConfig.new(DEFENSE_TURRET)
## A heavy emplacement (Phase 8, plan §2.9): the turret root with a beam cannon and a burst cannon that aim independently, body r 64, HP 260.
func heavy_emplacement() -> SpawnConfig: return SpawnConfig.new(HEAVY_EMPLACEMENT)
## A turret group preset (Phase 8, plan §2.10): a coordinator that spawns its members (turrets, a power source) as siblings in the container. In
## Assault its x is world-anchored (`TurretGroup.world_anchored_x`): `.at(x, y)` lands at world x `640 + 2·x` whatever the camera's pan.
func turret_group(preset_path: String) -> SpawnConfig: return SpawnConfig.new(preset_path)
## A laser fence (Phase 8, plan §2.11): two destructible posts and a held or cycling laser wall between them. `.prop("mode", LaserFence.Mode.CYCLE)` makes it a
## temporary barrier (`phase_offset`, `off_seconds`, `on_seconds` the same way). In Assault its x is world-anchored like a turret group's: `.at(x, y)` lands
## at world x `640 + 2·x`.
func laser_fence() -> SpawnConfig: return SpawnConfig.new(LASER_FENCE)
## A Twin-Laser Drone pair (Phase 8, plan §2.12): a `TwinLaserPairSpawn` that spawns two drones -/+ `rig_length / 2` along its x, binds them and frees
## itself. `.at(x, y)` is the pair's midpoint, camera-relative like every ship spawn. Never in an ENEMIES_CLEARED section as an AI spawn (since Phase 15 t20b a level's ships are route spawns: lint L8 decides).
func twin_laser_pair() -> SpawnConfig: return SpawnConfig.new(TWIN_LASER_PAIR)
## A Laser Tender (Phase 8, plan §2.13): holds at range (Assault: the upper band of the corridor) and launches its two docked Twin-Laser Drones in a V
## toward the player's escape route, where they line up into a moving laser wall. One launch per Assault life. Never in an ENEMIES_CLEARED section
## (an AI spawn; since Phase 15 t20b a level's ships are route spawns: lint L8 decides).
func laser_tender() -> SpawnConfig: return SpawnConfig.new(LASER_TENDER)
## A Hacker Frigate (Phase 9, plan §2.10): holds medium-long range on a lopsided arc, slides out of the player's nose and off their route, breaks off when
## rushed; stays on screen in Assault for 9 s, then leaves. t9 adds the Hijack Pulse. Never in an ENEMIES_CLEARED section as an AI spawn (since Phase 15 t20b a level's ships are route spawns: lint L8 decides).
func hacker_frigate() -> SpawnConfig: return SpawnConfig.new(HACKER_FRIGATE)
## A jamming tower (Phase 9, plan §2.8): a static structure whose field locks the player's H abilities and K rockets. `variant` is `&"local"`
## (default), `&"pulsed"` (0.8 / 3.0 / 2.5 s on / off) or `&"sector"` (r 640, Open Space only: never in an Assault wave). In Assault its x is
## world-anchored like a turret group's: `.at(x, y)` lands at world x `640 + 2·x`. Never in an ENEMIES_CLEARED section as an AI spawn (since Phase 15 t20b a level's ships are route spawns: lint L8 decides).
func jammer(variant: StringName = &"local") -> SpawnConfig:
	match variant:
		&"local":
			return SpawnConfig.new(JAMMER)
		&"sector":
			return SpawnConfig.new(SECTOR_JAMMER)
		&"pulsed":
			return SpawnConfig.new(PULSED_JAMMER)
	push_error("WaveBuilder.jammer: unknown variant %s, using the local jammer" % variant)
	return SpawnConfig.new(JAMMER)

func ally()           -> SpawnConfig: return SpawnConfig.new(ALLY)
func big_asteroid()   -> SpawnConfig: return SpawnConfig.new(BIG_ASTEROID)
func small_asteroid() -> SpawnConfig: return SpawnConfig.new(SMALL_ASTEROID)
func bonus_drone()    -> SpawnConfig: return SpawnConfig.new(BONUS_DRONE)
func laser()      -> SpawnConfig: return SpawnConfig.new(LASER_RAY)
## The Level 1 boss (Phase 11 Space Fortress 2.0; never call it a "station"): world-anchored in x like the Carrier. Spawn it with no .delay() and no .move().
func space_fortress() -> SpawnConfig: return SpawnConfig.new(SPACE_FORTRESS)
## The Phase 12 hunting boss (never a "station"): world-anchored in x like the fortress. Not placed in a level yet (Ph15).
func dreadnought() -> SpawnConfig: return SpawnConfig.new(DREADNOUGHT)

# ── Movement helpers ──────────────────────────────────────────────────────────

func straight(speed: float, angle: float = 0.0, duration: float = 0.0) -> StraightMovement:
	var m := StraightMovement.new()
	m.speed = speed
	m.angle = angle
	m.duration = duration
	return m

## The two-point route that reproduces `.at(at_x, at_y).move(straight(speed_units, angle))` (Phase 15 t10): design-unit offset
## and speed, angle from straight down (0 = down, PI/2 = right, -PI/2 = left, PI = up). Point 0 is the view frame's centre plus
## the offset x `WORLD_SCALE`; the speed is x `WORLD_SCALE` px/s; the route face is TRAVEL. The end point is where the line
## leaves the rest-pose projectile rect (x -164...1444, y -444...1164), so a ship that is never shot flies to the edge of the
## world and the follower's end rule frees it there. Pass it to `SpawnConfig.route()`; `.at()` and `.move()` are ignored.
func straight_route(speed_units: float, angle: float = 0.0, at_x: float = 0.0, at_y: float = 0.0) -> EnemyRoute:
	var p0 := Vector2(640.0, 360.0) + Vector2(at_x, at_y) * ArenaCamera.WORLD_SCALE
	var dir := Vector2(sin(angle), cos(angle))
	var r := EnemyRoute.new()
	var c := Curve2D.new()
	c.add_point(p0)
	c.add_point(p0 + dir * _length_to_leave(p0, dir, Rect2(-164.0, -444.0, 1608.0, 1608.0)))
	r.curve = c
	r.speed = speed_units * ArenaCamera.WORLD_SCALE
	r.face = EnemyRoute.RouteFace.TRAVEL
	return r


## Distance along `dir` (unit) from `p0` to where the ray leaves `rect` (at least 1 px, so the curve never has a zero-length leg).
static func _length_to_leave(p0: Vector2, dir: Vector2, rect: Rect2) -> float:
	var best := INF
	if dir.x > 1e-9:
		best = minf(best, (rect.end.x - p0.x) / dir.x)
	elif dir.x < -1e-9:
		best = minf(best, (rect.position.x - p0.x) / dir.x)
	if dir.y > 1e-9:
		best = minf(best, (rect.end.y - p0.y) / dir.y)
	elif dir.y < -1e-9:
		best = minf(best, (rect.position.y - p0.y) / dir.y)
	return maxf(best, 1.0) if best < INF else 1.0


func arc(direction: ArcMovement.ArcDirection = ArcMovement.ArcDirection.LEFT, amplitude: float = 130.0, duration: float = 3.5) -> ArcMovement:
	var m := ArcMovement.new()
	m.direction = direction
	m.amplitude = amplitude
	m.duration = duration
	return m

func sine(base_speed: float, amplitude: float, frequency: float = 2.5) -> SineMovement:
	var m := SineMovement.new()
	m.base_speed = base_speed
	m.amplitude = amplitude
	m.frequency = frequency
	return m

func hold(duration: float) -> HoldMovement:
	var m := HoldMovement.new()
	m.duration = duration
	return m

func sequence(steps: Array) -> SequenceMovement:
	var m := SequenceMovement.new()
	m.steps.assign(steps)
	return m

## U-shaped sweep: dips down and left, then exits straight up.
## Exit speed is derived from the arc tangent — no separate parameter needed.
func u_sweep(sweep_width: float = 400.0, sweep_depth: float = 500.0, curve_duration: float = 3.0) -> USweepMovement:
	var m := USweepMovement.new()
	m.sweep_width    = sweep_width
	m.sweep_depth    = sweep_depth
	m.curve_duration = curve_duration
	return m

func curve(path: Curve2D, duration: float, loop: bool = false) -> CurveMovement:
	var m := CurveMovement.new()
	m.path = path
	m.duration = duration
	m.loop = loop
	return m

## Fly straight toward the player's position at spawn time, then continue
## in that direction until the ship exits the screen.
func player_focus(speed: float = 220.0) -> PlayerFocusMovement:
	var m := PlayerFocusMovement.new()
	m.speed = speed
	return m

# ── Formation helpers ─────────────────────────────────────────────────────────

## V shape: lead at front, wings trail behind (open toward the player).
func v_formation(count: int, spread: float = 40.0, row_gap: float = 12.0, stagger: float = 0.1) -> VFormation:
	var f := VFormation.new()
	f.count = count
	f.spread = spread
	f.row_gap = row_gap
	f.stagger_delay = stagger
	return f

## Wedge / ^ shape: wings fan forward past the lead.
func wedge_formation(count: int, spread: float = 40.0, row_gap: float = 12.0, stagger: float = 0.1) -> WedgeFormation:
	var f := WedgeFormation.new()
	f.count = count
	f.spread = spread
	f.row_gap = row_gap
	f.stagger_delay = stagger
	return f

func line_formation(count: int, spacing: float = 30.0, axis: LineFormation.Axis = LineFormation.Axis.HORIZONTAL) -> LineFormation:
	var f := LineFormation.new()
	f.count = count
	f.spacing = spacing
	f.axis = axis
	return f

func diagonal_formation(count: int, step_x: float, step_y: float, stagger: float = 0.15) -> DiagonalFormation:
	var f := DiagonalFormation.new()
	f.count = count
	f.step_x = step_x
	f.step_y = step_y
	f.stagger_delay = stagger
	return f

func cluster_formation(count: int, radius: float = 30.0, seed_override: int = 0) -> ClusterFormation:
	var f := ClusterFormation.new()
	f.count = count
	f.radius = radius
	if seed_override > 0:
		f.random_seed = seed_override
	return f

## W shape: centre slot first, then the outer pair and the trailing pair stagger outward.
func w_formation(count: int = 5, spread: float = 60.0, depth: float = 40.0, stagger: float = 0.1) -> WFormation:
	var f := WFormation.new()
	f.count = count
	f.spread = spread
	f.depth = depth
	f.stagger_delay = stagger
	return f

# ── Wave & level builders ─────────────────────────────────────────────────────

func _config_to_entry(c: SpawnConfig) -> SpawnEntryResource:
	var e := SpawnEntryResource.new()
	e.ship_scene    = load(c._scene) as PackedScene
	e.base_offset   = c._offset
	e.movement      = c._movement
	e.spawn_delay   = c._delay
	e.exit_mode     = c._exit_mode
	e.exit_time     = c._exit_time
	e.look_in_moving_direction = c._look_in_moving_direction
	e.look_angle    = c._look_angle
	e.squad_id      = c._squad_id
	if c._formation:
		e.formation = c._formation
	e.initial_props = c._props
	if c._route != null:
		var r := c._route
		if not c._cues.is_empty():
			r = r.translated(Vector2.ZERO)  # a copy: the shared route resource is never written
			for cu in c._cues:
				r.cues.append(cu)
		e.route = r
		e.motion = SpawnEntryResource.LayoutMotion.ROUTE
		e.anchor = c._anchor
		e.spawn_name = c._name
		e.mirror = c._mirror
		e.train_count = c._train_count
		e.train_spacing = c._train_spacing
	elif not c._cues.is_empty():
		push_error("WaveBuilder: .cue() on an entry with no .route(); the cue is dropped")
	return e

func wave(trigger_time: float, entries: Array) -> WaveResource:
	var w := WaveResource.new()
	w.trigger_time = trigger_time
	var resolved: Array[SpawnEntryResource] = []
	for entry in entries:
		if entry is SpawnConfig:
			resolved.append(_config_to_entry(entry))
		else:
			resolved.append(entry as SpawnEntryResource)
	w.entries.assign(resolved)
	return w

func level(name: String, waves: Array) -> LevelResource:
	var l := LevelResource.new()
	l.level_name = name
	l.waves.assign(waves)
	return l

# ── Scene path constants ──────────────────────────────────────────────────────

const FIGHTER        := "res://assault/scenes/enemies/fighter/fighter.tscn"
const DRONE          := "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn"
const RAM            := "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn"
const SNIPER         := "res://assault/scenes/enemies/sniper/sniper.tscn"
const SNIPER_ENEMY   := SNIPER  ## Alias kept so existing b.sniper_enemy() calls still compile.
const GATLING_INTERCEPTOR := "res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor.tscn"
const RAZOR_DRONE    := "res://assault/scenes/enemies/razor_drone/razor_drone.tscn"
const HEAVY_GUNSHIP  := "res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn"
const CARRIER        := "res://assault/scenes/enemies/carrier/carrier.tscn"
const BOMBER         := "res://assault/scenes/enemies/bomber/bomber.tscn"
const MISSILE_CORVETTE := "res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn"
const SUPPORT_SHIP   := "res://assault/scenes/enemies/support_ship/support_ship.tscn"
const MINE_LAYER     := "res://assault/scenes/enemies/mine_layer/mine_layer.tscn"
const DEFENSE_TURRET := "res://assault/scenes/enemies/defense_turret/defense_turret.tscn"
const HEAVY_EMPLACEMENT := "res://assault/scenes/enemies/heavy_emplacement/heavy_emplacement.tscn"
const TURRET_GROUP_ASSAULT_PAIR := "res://assault/scenes/structures/turret_group/presets/assault_pair.tscn"
const LASER_FENCE    := "res://assault/scenes/structures/laser_fence/laser_fence.tscn"
const TWIN_LASER_PAIR := "res://assault/scenes/enemies/twin_laser_drone/twin_laser_pair_spawn.tscn"
const LASER_TENDER   := "res://assault/scenes/enemies/laser_tender/laser_tender.tscn"
const JAMMER         := "res://assault/scenes/enemies/jamming_structure/jamming_structure.tscn"
const SECTOR_JAMMER  := "res://assault/scenes/enemies/sector_jammer/sector_jammer.tscn"
const PULSED_JAMMER  := "res://assault/scenes/enemies/pulsed_jammer/pulsed_jammer.tscn"
const HACKER_FRIGATE := "res://assault/scenes/enemies/hacker_frigate/hacker_frigate.tscn"
const ALLY           := "res://assault/scenes/allies/ally_fighter/ally_fighter.tscn"
const BIG_ASTEROID   := "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn"
const SMALL_ASTEROID := "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn"
const BONUS_DRONE    := "res://assault/scenes/enemies/bonus_drone/bonus_drone.tscn"
const LASER_RAY   := "res://assault/scenes/hazards/laser_ray/laser_ray.tscn"
const SPACE_FORTRESS := "res://assault/scenes/enemies/space_fortress/space_fortress.tscn"
const DREADNOUGHT := "res://assault/scenes/enemies/dreadnought/dreadnought.tscn"

# ── Direction constants ───────────────────────────────────────────────────────

const LEFT  := ArcMovement.ArcDirection.LEFT
const RIGHT := ArcMovement.ArcDirection.RIGHT

## Kept for compatibility with any code referencing ARC_LEFT / ARC_RIGHT.
const ARC_LEFT  := ArcMovement.ArcDirection.LEFT
const ARC_RIGHT := ArcMovement.ArcDirection.RIGHT

const EXIT_SCREEN := EnemyPathMover.ExitMode.FREE_ON_SCREEN_EXIT
