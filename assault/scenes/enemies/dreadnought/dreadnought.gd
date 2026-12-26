class_name Dreadnought
extends BaseEnemy

## The Dreadnought (docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.1, §2.6; Phase 12 t6, task plan docs/plans/cmwxe0ee801cpqs2ygkhtpp09/3-plan.md):
## the hunting boss, the fortress's opposite. A 208 x 448 armoured hull of eight breakable parts, any of which the player may attack first. A
## `DreadnoughtBrain` decides and an `EnemyMover` moves it through `BaseEnemy`'s shared tick (t7 builds the movement, t8 the weapons, t9 the wake, t10 the ram,
## t11 the bays, t13 the art).
##
## LOCAL AXES (the Carrier's): the nose is local +y, port local +x, starboard local -x.
##
## THE HULL IS ARMOUR (the fortress / Carrier rule). `deflects_hit()` / `is_armored()` answer true always, so every player projectile crossing the hull overlaps it
## without being consumed and reaches whichever part lies on its path; `_on_received_damage` refuses every hit (white flash, `armor_deflected`). Root body
## layer 0 / mask 0: it blocks nothing, the player's mining laser included.
##
## THE PARTS (`Modules`, coordinated by `ModularHull`), every one vulnerable from the start (no locks: the free destruction order, IDEAS §9): four WEAPON parts
## (torpedo tube at the bow, missile rack behind it, a broadside battery down each side), the shield generator amidships (WEAK_POINT), the CORE (its death is
## the Dreadnought's: it sets the hull `Health` to 0) and two ENGINES at the stern.
##
## THE SHIELD (`ShieldSector`): the generator keeps a bubble on the core and both engines until it dies; the weapons are never shielded.
##
## TWO PHASE TRACKS (plan §2.1; two ordinary `BossPhaseDriver`s, because the order is free): `PhaseDriver` (hull: hunting -> critical at core <= 35 %) and
## `EngineDriver` (engines: twin_engines -> listing at one engine lost -> crippled at both). `_on_phase_entered` forwards each entry to the brain with its track
## and applies the visuals; nothing is applied once dying. `phase_snapshot()` shows the consequences (IDEAS §25 as a gate: phase-driven fields only).
##
## DEATH (the fortress's order): `died`, a harmless corpse, `suspend_ai()`, every mount powered down, the brain silenced, every escort scuttled,
## `death_started` (the `BossDeathSequence`), then `death_duration` later the escort container and the hull are freed.
##
## EMP: every source's window is `emp_factor` of its own (Ph12 owner choice 7). It keeps answering EMP while dying, with `apply_emp` a no-op then.
##
## Never call it a "station". Spawn with `b.dreadnought()`. Gated by `tests/integration/test_dreadnought.gd` and `test_dreadnought_incoming_damage_paths.gd`.

## Every hit the armoured hull refused, with its damage.
signal armor_deflected(damage: int)
## Once, the instant the core dies, after `died`: what `BossDeathSequence` listens to.
signal death_started

@export var config: DreadnoughtConfig = load("res://assault/scenes/enemies/dreadnought/dreadnought_config.tres")
## A wave spawn lands at a camera-relative point; this removes the camera's pan from x once in `_ready()` (the Carrier's rule).
@export var world_anchored_x: bool = true

const TORPEDO_TUBE := &"torpedo_tube"
const MISSILE_RACK := &"missile_rack"
const BROADSIDE_PORT := &"broadside_port"
const BROADSIDE_STARBOARD := &"broadside_starboard"
const SHIELD_GENERATOR := &"shield_generator"
const CORE := &"core"
const ENGINE_PORT := &"engine_port"
const ENGINE_STARBOARD := &"engine_starboard"
## The parts the generator's bubble covers.
const SHIELDED: Array[StringName] = [CORE, ENGINE_PORT, ENGINE_STARBOARD]
## The phase tracks, as forwarded to `DreadnoughtBrain.on_boss_phase()`.
const TRACK_HULL := &"hull"
const TRACK_ENGINES := &"engines"
## Phase ids.
const PHASE_HUNTING := &"hunting"
const PHASE_CRITICAL := &"critical"
const PHASE_TWIN_ENGINES := &"twin_engines"
const PHASE_LISTING := &"listing"
const PHASE_CRIPPLED := &"crippled"
## A rocket arms this far beyond the hull's half-diagonal (px), so it never hits its own hull.
const ROCKET_CLEARANCE := 8.0
## Light modes (the `phase_snapshot()` visuals key).
const LIGHTS_OFF := &"off"
const CORE_LIGHT_BLINK := &"blink"
const EMERGENCY_STROBE := &"strobe"
## The chunks a destroyed part throws off (t13): purely visual `DreadnoughtChunk`s, one per part, none for the core (its death is the boss's).
const CHUNK_SCENE: PackedScene = preload("res://assault/scenes/enemies/dreadnought/dreadnought_chunk.tscn")
const CHUNK_ART := {
	TORPEDO_TUBE: preload("res://assault/assets/sprites/enemies/dreadnought/chunk_weapon.png"),
	MISSILE_RACK: preload("res://assault/assets/sprites/enemies/dreadnought/chunk_weapon.png"),
	BROADSIDE_PORT: preload("res://assault/assets/sprites/enemies/dreadnought/chunk_weapon.png"),
	BROADSIDE_STARBOARD: preload("res://assault/assets/sprites/enemies/dreadnought/chunk_weapon.png"),
	SHIELD_GENERATOR: preload("res://assault/assets/sprites/enemies/dreadnought/chunk_generator.png"),
	ENGINE_PORT: preload("res://assault/assets/sprites/enemies/dreadnought/chunk_engine.png"),
	ENGINE_STARBOARD: preload("res://assault/assets/sprites/enemies/dreadnought/chunk_engine.png"),
}
const CHUNK_SPEED_MIN := 60.0
const CHUNK_SPEED_MAX := 90.0
const CHUNK_SPIN_MAX := 3.0
## Mixed into the brain's seed so the chunks' rng is reproducible without drawing from (and so shifting) the brain's own sequence.
const CHUNK_SEED_SALT := 0x5eed13

## Seconds the wreck stays in the tree after the core's death, copied from `config.death_sequence_duration`. Public: the override point (a test
## shortens it after `_ready()`). 0 frees in the same call, like `BaseEnemy`.
var death_duration: float = 0.0

var _owner_group: StringName = &""
var _assault: bool = false
var _dying: bool = false
var _death_timer: Timer
var _shield: ShieldSector
var _reinforcements: BossReinforcements
## +1 port, -1 starboard, 0 none / both: written on `listing` (and back to 0 on `crippled`).
var _dead_engine_side: int = 0
## Phase-driven visual state (what `_on_phase_entered` set): read by `phase_snapshot()`, never the live sprites or lights.
var _list_smoke_side: int = 0
var _emergency_lights: StringName = LIGHTS_OFF
var _core_light_mode: StringName = LIGHTS_OFF
var _critical_overlay: bool = false
var _blink_left: float = 0.0
var _blink_lit: bool = false
var _strobe_left: float = 0.0
var _chunk_rng := RandomNumberGenerator.new()

@onready var _brain_node: DreadnoughtBrain = $Brain
@onready var _hull: ModularHull = $ModularHull
@onready var _driver: BossPhaseDriver = $PhaseDriver
@onready var _engine_driver: BossPhaseDriver = $EngineDriver
@onready var _list_smoke: Node2D = $ListSmoke
@onready var _emergency_node: CanvasItem = $EmergencyLights
@onready var _critical_node: CanvasItem = $CriticalOverlay


func _ready() -> void:
	super._ready()
	add_to_group("enemies")
	_owner_group = StringName("dreadnought_%d" % get_instance_id())
	add_to_group(_owner_group)
	if config:
		_apply_config(config)
	var tree := get_tree()
	_assault = EnemyWorld.arena(tree) != null
	if world_anchored_x and EnemyWorld.has_view_rect(tree) and EnemyWorld.has_projectile_world_rect(tree):
		global_position.x -= EnemyWorld.view_rect(tree).get_center().x - EnemyWorld.projectile_world_rect(tree).get_center().x

	# A Timer NODE (freed with the hull), never a SceneTreeTimer awaited across the hull's own free (tests/README.md, the leak trap).
	_death_timer = Timer.new()
	_death_timer.one_shot = true
	_death_timer.timeout.connect(_finish_death)
	add_child(_death_timer)

	_shield = ShieldSector.new(part(SHIELD_GENERATOR), _parts(SHIELDED), _shield_params())

	var cfg := config if config != null else DreadnoughtConfig.new()
	_reinforcements = BossReinforcements.new(self, _hull, _driver, _brain_node.rng, _owner_group,
			cfg.escort_cap_assault if _assault else cfg.escort_cap_open_space, cfg.escort_boost_speed, cfg.escort_boost_seconds)
	_brain_node.config = cfg
	_brain_node.assault = _assault
	_brain_node.bind(self, _hull, _reinforcements)
	## The weapon mounts (t8): pools are root children, so rounds land in the Dreadnought's parent container. `wire_mounts()` binds each WEAPON part's
	## mounts to the brain's per-part gate (the Ph11 zero-argument `telegraph_gate`, bound to the part's id, so a broadside side counts once) and to the
	## ripple and own-ordnance records, all keyed by the same part id.
	_hull.build_mounts(self, _brain_node.rng, _owner_group, Callable(), 0)
	_brain_node.wire_mounts()

	var core := part(CORE)
	if core != null:
		core.destroyed.connect(_on_core_destroyed)
	if _brain_node.rng_seed != 0:
		_chunk_rng.seed = _brain_node.rng_seed ^ CHUNK_SEED_SALT
	else:
		_chunk_rng.randomize()
	# After the core handler: by the time the core's own chunk would be thrown the boss is already dying, so it throws none.
	for p in _hull.modules():
		p.destroyed.connect(_on_part_destroyed)
	_driver.phase_entered.connect(_on_phase_entered.bind(TRACK_HULL))
	_engine_driver.phase_entered.connect(_on_phase_entered.bind(TRACK_ENGINES))
	_driver.own_phase(&"critical").health_ratio = cfg.critical_core_ratio
	_driver.bind(_hull, health)
	_engine_driver.bind(_hull, health)
	set_process(false)


func _apply_config(cfg: DreadnoughtConfig) -> void:
	# The parts wrote their `Health` from their own exports in their `_ready()`, which ran first: the config is written on both (the station rule).
	var hp := {
		TORPEDO_TUBE: cfg.torpedo_tube_health, MISSILE_RACK: cfg.missile_rack_health, BROADSIDE_PORT: cfg.broadside_health,
		BROADSIDE_STARBOARD: cfg.broadside_health, SHIELD_GENERATOR: cfg.shield_generator_health, CORE: cfg.core_health,
		ENGINE_PORT: cfg.engine_health, ENGINE_STARBOARD: cfg.engine_health,
	}
	for p in modular_hull().modules():
		if hp.has(p.module_id):
			_set_part_health(p, hp[p.module_id])
	health.max_health = cfg.core_health
	health.current_health = cfg.core_health
	score_value = cfg.score_value
	death_duration = cfg.death_sequence_duration
	## The scene-authored ContactHitBox never reads the config; pinned for the whole roster by test_enemy_contact_damage.gd.
	if contact_hit_box:
		contact_hit_box.damage = cfg.collision_damage


func _set_part_health(p: EnemyModule, value: int) -> void:
	p.max_health = value
	if p.health != null:
		p.health.max_health = value
		p.health.current_health = value


func _shield_params() -> Dictionary:
	if config == null:
		return {}
	return {
		"capacity": config.shield_capacity,
		"regen_delay": config.shield_regen_delay,
		"regen_seconds": config.shield_regen_seconds,
		"reboot_seconds": config.shield_reboot_seconds,
		"radius_pad": config.shield_pad,
	}


# ── Queries ──────────────────────────────────────────────────────────────────────────────────────

## The parts' coordinator.
func modular_hull() -> ModularHull:
	return _hull if _hull != null else get_node("ModularHull") as ModularHull


## The part with [param id], or null.
func part(id: StringName) -> EnemyModule:
	return modular_hull().module(id)


## The hull track (hunting -> critical); `BossReinforcements` binds this one.
func phase_driver() -> BossPhaseDriver:
	return _driver if _driver != null else get_node("PhaseDriver") as BossPhaseDriver


## The engine track (twin_engines -> listing -> crippled).
func engine_driver() -> BossPhaseDriver:
	return _engine_driver if _engine_driver != null else get_node("EngineDriver") as BossPhaseDriver


## The generator's bubble on the core and both engines.
func shield_sector() -> ShieldSector:
	return _shield


func reinforcements() -> BossReinforcements:
	return _reinforcements


func brain() -> DreadnoughtBrain:
	return _brain_node


## The group every Dreadnought weapon, puff and escort shares (its own ordnance and wake never hurt its owner set).
func owner_group() -> StringName:
	return _owner_group


## True in Assault (an arena exists when the Dreadnought readied).
func is_assault() -> bool:
	return _assault


## True from the instant the core dies until the wreck is freed.
func is_dying() -> bool:
	return _dying


## The hull rectangle's size (px), local axes (x across, y nose to stern).
func hull_size() -> Vector2:
	var shape := ($CollisionShape2D as CollisionShape2D).shape as RectangleShape2D
	return shape.size if shape != null else Vector2.ZERO


## How many engines are not wrecks.
func engines_alive() -> int:
	var n := 0
	for id in [ENGINE_PORT, ENGINE_STARBOARD]:
		var p := part(id)
		if p != null and not p.is_destroyed():
			n += 1
	return n


## +1 when the port engine is the dead one, -1 the starboard, 0 with both alive or both dead (written on `listing`, cleared on `crippled`).
func dead_engine_side() -> int:
	return _dead_engine_side


# ── The phase tracks ─────────────────────────────────────────────────────────────────────────────

## Each entry on either track (`bind` appends the track, so it arrives last): the brain's consequences first, then the visuals.
func _on_phase_entered(_index: int, phase_id: StringName, track: StringName) -> void:
	# A part killed during the death sequence may still step a track; a wreck takes no new consequence.
	if _dying:
		return
	match phase_id:
		PHASE_LISTING:
			_dead_engine_side = _engine_side_lost()
			_list_smoke_side = _dead_engine_side
			_show_list_smoke(_list_smoke_side)
		PHASE_CRIPPLED:
			_dead_engine_side = 0
			_emergency_lights = EMERGENCY_STROBE
			_strobe_left = 0.0
			set_process(true)
		PHASE_CRITICAL:
			_core_light_mode = CORE_LIGHT_BLINK
			_critical_overlay = true
			_critical_node.visible = true
			_blink_left = 0.0
			_blink_lit = false
			set_process(true)
	_brain_node.on_boss_phase(track, phase_id)


## +1 when only the port engine is a wreck, -1 when only the starboard one is, else 0.
func _engine_side_lost() -> int:
	var port := part(ENGINE_PORT)
	var starboard := part(ENGINE_STARBOARD)
	var port_dead := port != null and port.is_destroyed()
	var starboard_dead := starboard != null and starboard.is_destroyed()
	if port_dead and not starboard_dead:
		return 1
	if starboard_dead and not port_dead:
		return -1
	return 0


func _show_list_smoke(side: int) -> void:
	var port := _list_smoke.get_node_or_null(^"Port") as CanvasItem
	var starboard := _list_smoke.get_node_or_null(^"Starboard") as CanvasItem
	if port != null:
		port.visible = side > 0
	if starboard != null:
		starboard.visible = side < 0


## The `critical` core blink (VENTING / OFF every `core_blink_period`, orange: an overloading reactor; never over a wreck) and the `crippled` emergency
## strobe (`EmergencyLights.visible` every `emergency_strobe_period`), independently; off once neither runs or dying.
func _process(delta: float) -> void:
	var blinking := _step_blink(delta)
	var strobing := _step_strobe(delta)
	if _dying or not (blinking or strobing):
		set_process(false)


func _step_blink(delta: float) -> bool:
	var core := part(CORE)
	if _dying or _core_light_mode != CORE_LIGHT_BLINK or core == null or core.is_destroyed():
		return false
	var light := core.get_node_or_null(^"Light") as StateLight
	if light == null:
		return false
	_blink_left -= delta
	if _blink_left > 1e-6:
		return true
	_blink_left = maxf(_blink_left + (config.core_blink_period if config != null else 0.25), 0.0)
	_blink_lit = not _blink_lit
	light.set_state(StateLight.State.VENTING if _blink_lit else StateLight.State.OFF)
	return true


func _step_strobe(delta: float) -> bool:
	if _dying or _emergency_lights != EMERGENCY_STROBE:
		return false
	_strobe_left -= delta
	if _strobe_left > 1e-6:
		return true
	_strobe_left = maxf(_strobe_left + (config.emergency_strobe_period if config != null else 0.2), 0.0)
	_emergency_node.visible = not _emergency_node.visible
	return true


## IDEAS §25 as a gate: six keys, each built ONLY from phase-driven state, never from which parts are alive, so the hit that triggers a phase can never count
## as one of its changes. `movement` / `attacks` / `arena` are the brain's (t7 / t8 / t9); `vulnerable` is always empty (no phase changes vulnerability: no
## locks); `reinforcements` is `[activated bay ids, 0]` (the bays are `ON_OWN_DESTROYED`, no phase gate); `visuals` reads the fields the phase handler set
## (list smoke side, emergency lights mode, core light mode, critical overlay), never a live light: a blinking light alternates.
func phase_snapshot() -> Dictionary:
	return {
		&"movement": _brain_node.movement_snapshot(),
		&"attacks": _brain_node.attacks_snapshot(),
		&"vulnerable": [],
		&"arena": _brain_node.arena_snapshot(),
		&"reinforcements": [_reinforcements.activated_bay_ids() if _reinforcements != null else [] as Array[StringName], 0],
		&"visuals": [_list_smoke_side, _emergency_lights, _core_light_mode, _critical_overlay],
	}


# ── Damage, death and EMP ────────────────────────────────────────────────────────────────────────

## Armour: every hit is refused with a flash; the hull `Health` moves only when the core dies. A dying hull neither flashes nor reports.
func _on_received_damage(damage: int) -> void:
	if _dying:
		return
	armor_deflected.emit(damage)
	hit_flash_player.play("hit")


func _on_core_destroyed(_part: EnemyModule) -> void:
	if health.current_health > 0:
		health.set_health(0)


## The death order (the fortress's), latched once (`Health` re-emits on every later hit): `died` and the kill score at the moment of death, a harmless corpse,
## the AI suspended, every gun silent, every escort scuttled, then `death_started` and the timer that frees the wreck.
func _on_health_changed(current: int) -> void:
	if current > 0:
		super._on_health_changed(current)
		return
	if _dying:
		return
	_dying = true
	if OS.is_stdout_verbose():
		print("[Enemy] %s DESTROYED (death sequence, %.2f s) at position %.0f, %.0f" % [name, death_duration, global_position.x, global_position.y])
	was_killed = true
	died.emit()
	_make_corpse_harmless()
	suspend_ai()
	for p in modular_hull().modules():
		for mount in p.mounts():
			if is_instance_valid(mount):
				mount.power_down()
	_brain_node.silence()
	if _reinforcements != null:
		_reinforcements.scuttle_all()
	set_process(false)
	death_started.emit()
	if death_duration <= 0.0:
		_finish_death()
	else:
		_death_timer.start(death_duration)


## From this instant the wreck cannot damage the player by any physics route (deferred: a kill lands inside a physics flush).
func _make_corpse_harmless() -> void:
	hurt_box.set_deferred(&"monitoring", false)
	if contact_hit_box:
		contact_hit_box.set_deferred(&"collision_layer", 0)


## The end of the sequence: one final blast, the escort container, then the hull (owned here, never by `BossDeathSequence`).
func _finish_death() -> void:
	_explosion_effect.explode()
	var escorts := EscortContainer.of(self)
	if escorts != null:
		escorts.queue_free()
	_maybe_leave_wreck()  # only now: solid pieces would stand under the explosions
	queue_free()


## True while alive (a brain and a mover) and WHILE DYING: an EMP Blast that found it unanswering would process-disable the wreck and freeze its death.
func answers_emp() -> bool:
	return _dying or super.answers_emp()


## Every source's window is scaled by `emp_factor` (Ph12 owner choice 7); a no-op while dying.
func apply_emp(seconds: float, source: Node) -> void:
	if _dying:
		return
	super.apply_emp(seconds * (config.emp_factor if config != null else 1.0), source)


# ── Duck-typed answers ───────────────────────────────────────────────────────────────────────────

## Where a player homing rocket coming from [param from] steers: the nearest live part's `homing_point()` (every part is vulnerable), else the hull centre.
func homing_point(from: Vector2) -> Vector2:
	var best := global_position
	var best_d := INF
	for p in modular_hull().modules():
		if p.is_destroyed():
			continue
		var at := p.homing_point()
		var d := from.distance_squared_to(at)
		if d < best_d:
			best_d = d
			best = at
	return best


## Duck type for `HullCrusher` (Phase 19 t12): true only while the ram charges.
func is_ramming() -> bool:
	return _brain_node.phase == DreadnoughtBrain.Phase.CHARGE


## Duck type for hazards, mines and EMP (Phase 19 t6): distance from [param at] to the hull, 0 inside.
func hull_gap(at: Vector2) -> float:
	return HullReach.gap(hurt_box, at)


## Duck type for `Hazards.pulse_damage()`: the hull is armour, so a blast touching it is paid by the nearest open part, one per pulse. Null
## beyond [param radius], with no part open, or while dying.
func hazard_hurt_box(at: Vector2, radius: float) -> HurtBox:
	if _dying or hull_gap(at) > radius:
		return null
	var open := HullReach.nearest_open_part(modular_hull(), at)
	return open.hurt_box if open != null else null


## Duck-typed energy question (`EnergyHitScan`, Phase 19 t17): the hurtboxes an enemy beam or ring crossing the hull can damage. None while dying.
func beam_hurt_boxes() -> Array[HurtBox]:
	var none: Array[HurtBox] = []
	return none if _dying else HullReach.open_hurt_boxes(modular_hull())


## The hull is armour: no player projectile is ever consumed by it (it flies on to the parts).
func deflects_hit(_hit_box: HitBox) -> bool:
	return true


func is_armored() -> bool:
	return true


## The player's mining beam passes over the hull and burns the parts it crosses.
func is_laser_blocking() -> bool:
	return false


func can_be_repaired() -> bool:
	return false


## Duck-typed, read by `SupportShipBrain.is_candidate()`: a shield on an armoured hull would never absorb.
func accepts_ward() -> bool:
	return false


## Duck-typed launcher question (its rocket and torpedo mounts, t8): the hull's own velocity (the mover's).
func launch_velocity() -> Vector2:
	return velocity


## Duck-typed launcher question: half the hull diagonal + 8, so a rocket arms only once clear of the whole hull at any bearing.
func rocket_clear_radius() -> float:
	return hull_size().length() * 0.5 + ROCKET_CLEARANCE


func _parts(ids: Array[StringName]) -> Array[EnemyModule]:
	var out: Array[EnemyModule] = []
	for id in ids:
		var p := part(id)
		if p != null:
			out.append(p)
	return out


# ── Wreckage (t13) ───────────────────────────────────────────────────────────────────────────────

## A part became a wreck: an engine's plume goes out with it, and (unless the boss is dying) the part throws off one chunk. Both are visual only.
func _on_part_destroyed(p: EnemyModule) -> void:
	var plume := p.get_node_or_null(^"Plume")
	if plume != null:
		plume.queue_free()
	if _dying or not CHUNK_ART.has(p.module_id):
		return
	var outward := p.global_position - global_position
	if outward.length_squared() < 1.0:
		outward = Vector2.DOWN
	var velocity := outward.normalized() * _chunk_rng.randf_range(CHUNK_SPEED_MIN, CHUNK_SPEED_MAX)
	var spin := _chunk_rng.randf_range(-CHUNK_SPIN_MAX, CHUNK_SPIN_MAX)
	if absf(spin) < 0.5:
		spin = 0.5
	# Deferred, and built there: a part dies inside a physics flush, and a boss freed before the call runs must leave nothing behind.
	_throw_chunk.call_deferred(CHUNK_ART[p.module_id], p.global_position, velocity, spin)


func _throw_chunk(texture: Texture2D, at: Vector2, velocity: Vector2, spin: float) -> void:
	if not is_inside_tree():
		return
	var chunk := CHUNK_SCENE.instantiate() as DreadnoughtChunk
	chunk.texture = texture
	chunk.velocity = velocity
	chunk.spin = spin
	add_child(chunk)
	chunk.global_position = at
