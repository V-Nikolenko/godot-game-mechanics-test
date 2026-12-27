class_name Carrier
extends BaseEnemy

## The Carrier (docs/plans/cmug23oo90029m52wae4clve0/3-plan.md §2.6; Phase 10 t6, task plan docs/plans/cmwafsrb700afqs2yd3qqvvrb/3-plan.md): a capital
## ship that does not chase the player, it controls space. A `CarrierBrain` decides and an `EnemyMover` moves it through `BaseEnemy`'s shared tick.
##
## THE HULL IS ARMOUR. `deflects_hit()` / `is_armored()` answer true always, so every player projectile crossing the 176 x 280 hull overlaps it without
## being consumed and reaches whichever part it meets; `_on_received_damage` refuses every hit (white flash, `armor_deflected`), so bullets, rockets,
## the beam, the nova and a level laser never lower the hull `Health`. THE PARTS are seven `EnemyModule`s under `Modules` with a `ModularHull` beside them:
## two engines aft, two gun batteries amidships, two hangars (locked: open, and hittable, only while their doors are, t8) and the core (locked). Every part's hurtbox lies within
## 100 px of the centre in x (level 1's lane maths, §2.13; pinned by test_carrier.gd).
##
## THE PHASE LADDER (Phase 18 t5, docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.5): `PhaseDriver` counts outer parts lost (engines, guns, hangars) and this root
## applies what a rung means in `_on_phase_entered()`, inside the damage callback, so only flags, plain numbers and deferred calls. It runs the same in the hub, in
## the crossing and on a route (the driver hears damage in all three; only the movement and the emergency launch are the brain's).
##   `screen`        a breakable bubble on each engine and hangar (`part_shield()`), half speed inside the band, the missile bank held.
##   `underway`      2 lost: the bubbles collapse for good, full speed, batteries × 0.85, the side beam armed.
##   `core_exposed`  3 lost: the core opens, batteries × 0.7, the bank and the stern gun armed, the pulse twice as often, PANIC and the emergency launch.
##   `overload`      the core at or below 40 % (t10): `CriticalOverlay`, a burning exhaust, the core light orange, and in Open Space the ram.
## `phase_snapshot()` is what each rung set (IDEAS §25: every rung changes at least two of six aspects). The brain's movement `Phase` is another thing.
##
## THE CORE opens in `core_exposed`: `set_vulnerable(true)` deferred (the third kill lands in a physics flush, so the next physics frame sees an open core), its
## plating art opens and the brain panics on its next tick. Until then a hit on the core pings and does nothing, against bullets, rockets, the beam and the nova
## alike (the part's own lock). THE CORE'S DEATH IS THE CARRIER'S: it sets the hull `Health` to 0, the normal `BaseEnemy` death, and every wreck goes with the hull.
##
## ASSAULT. A crossing, not a budget: the brain holds a constant 90 px/s straight down that an EMP does not stop (`apply_emp` re-commits it when a window
## grows); this root frees the hull once its top edge is below the projectile world rect. That check lives here, not in the brain, because the brain is
## not ticked during an EMP window: the Assault life stays fixed by spawn y and speed. A wave spawn is world-anchored in x (the `TurretGroup` rule).
##
## WEAPONS (t7, §2.7; task plan docs/plans/cmwafsrb900ajqs2yb5jcl5ij/3-plan.md). Each gun part carries a BURST_CANNON with a 150 degree traverse
## centred on its own side, so a dead battery leaves that side safe; `HullMounts/Bow` is a HEAVY_CANNON (70 degrees, forward) and `HullMounts/Dorsal`
## a PURSUIT-only rocket bank (`missile_cooldown`, held until the core opens) and `HullMounts/Stern` a RAPID_PULSE gun (60 degrees, aft; held until
## the core opens, Phase 18 t7; its own generator, `_stern_rng()`), hull systems that fall silent only with the carrier. `AntiApproachRing` (`carrier_pulse_ring.tscn`,
## r 420) is the pulse against hull-huggers; it exempts this hull and its owner group (launched children, t8) and, like every enemy energy weapon,
## never reaches a part. The brain ticks all of them; `died` ends the ring at once.
##
## THE SIDE BEAM (Phase 18 t6, §2.6). `BeamSlot/SideBeam` on each gun part (`carrier_side_beam.tscn`) burns 900 px straight out of that flank from `underway` on;
## the brain owns its clock, the slower turn while it is lit and the attack gate it shares with every mount. Shooting the gun away ends it for good.
##
## THE OVERLOAD (Phase 18 t10, §2.10; task plan docs/plans/cmy1juvq601q0pk2xbat7tq2b/3-plan.md). The exhaust is a `WakeTrail` over the two engines' `WakePoint`s, ticked HERE
## (`_physics_process()`, and `route_tick()` on a route, its exit flight included): a route never ticks the brain. The ram is the brain's, through the shared `RamCycle`; this
## root only builds its `RamLane`. No ram in Assault, on a route or in the crossing.
##
## HANGARS (Phase 10 §2.8; on the shared boss launcher since Phase 18 t2, docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.2). `CarrierHangars` fronts one
## `BossReinforcements` over the `Bay` of each HANGAR part: doors open (yellow light, the part hittable) `door_open_seconds` before each launch. Open Space:
## every `launch_period` under the caps; Assault: once per hangar, 3.0 / 7.0 s after the centre enters the view. A destroyed hangar never launches again; a
## lost gun makes the hangar on its side launch once; PANIC deploys every live one, doors first.
## THE CHILDREN ARE ESCORTS: in `<carrier>Escorts`, in the owner group, announced on `EventBus.boss_escort_spawned`. They die with the carrier, unpaid
## (`is_dying()`), and leave with it when it leaves.
##
## Nose-down art (`sprite_forward_angle` PI/2): the nose is local +y, port (the hull's left) is local +x, the stern local -y.
## Root body layer 0 / mask 0 (the station's rule, t6 D1): it ploughs through, and the player can fly onto the hull; the ARMOR contact (15 and a 220 px/s
## shove) lands on entry.
##
## Spawn with `b.carrier().at(x, y)`. Gated by `tests/integration/test_carrier.gd`, the ladder by `test_carrier_phases.gd`.

## Every hit the armoured hull refused, with its damage.
signal armor_deflected(damage: int)
## Once, when the ladder enters `core_exposed` (the third outer part died) and the core opens.
signal core_exposed

@export var config: CarrierConfig = load("res://assault/scenes/enemies/carrier/carrier_config.tres")
## A wave spawn lands at a camera-relative point; this removes the camera's pan from x once in `_ready()` (the `TurretGroup` rule), so `.at(x, y)` lands at
## world x `640 + 2·x`. No effect without an Assault view rect.
@export var world_anchored_x: bool = true
## The core's opened plating, shown on the core `Sprite` from the frame after exposure (t9 draws the real one).
@export var core_open_texture: Texture2D

## A rocket arms this far beyond the hull's half-diagonal (px), so it never hits its own hull.
const ROCKET_CLEARANCE := 4.0
## The escort container outlives a killed carrier by this (s), so its children's explosions are seen.
const ESCORT_LINGER := 1.0
const CORE := &"core"
const BEAM_PATH := ^"BeamSlot/SideBeam"
const BOW_SLOT := &"Bow"
const DORSAL_SLOT := &"Dorsal"
const STERN_SLOT := &"Stern"
## The stern gun's generator is seeded `Brain.rng_seed ^` this.
const STERN_SEED_SALT := 0x57E12
## Each engine part's exhaust marker, on its stern edge.
const WAKE_POINT := ^"WakePoint"
## The outer parts whose wrecks count toward the core's exposure.
const OUTER_ROLES: Array = [EnemyModule.Role.ENGINE, EnemyModule.Role.WEAPON, EnemyModule.Role.HANGAR]
## The parts that carry a bubble until `underway`; the guns and the core never do.
const SHIELDED_ROLES: Array = [EnemyModule.Role.ENGINE, EnemyModule.Role.HANGAR]

var _owner_group: StringName = &""
var _core_exposed: bool = false
var _dying: bool = false
## True in Assault (an arena exists when the carrier readied): the snapshot's context, known before the brain's first tick.
var _assault: bool = false
var _part_shield: ShieldSector
## True from `overload` on: the engines burn their trail.
var _exhaust_burning: bool = false
var _exhaust: WakeTrail
## The idle child holding the dock claim (instance id, 0 = none) and the hangar it claimed (Phase 14 t13, `dock_claim()`).
var _dock_member_id: int = 0
var _dock_bay: StringName = &""

@onready var _carrier_brain: CarrierBrain = $Brain
@onready var _carrier_mover: EnemyMover = $EnemyMover
@onready var _hull: ModularHull = $ModularHull
@onready var _ring: EnergyRing = $AntiApproachRing
@onready var _driver: BossPhaseDriver = $PhaseDriver
@onready var _critical_overlay: Sprite2D = $CriticalOverlay


func _ready() -> void:
	super._ready()
	add_to_group("enemies")
	_owner_group = StringName("carrier_%d" % get_instance_id())
	add_to_group(_owner_group)
	if config:
		_apply_config(config)
	var tree := get_tree()
	_assault = EnemyWorld.arena(tree) != null
	if world_anchored_x and EnemyWorld.has_view_rect(tree) and EnemyWorld.has_projectile_world_rect(tree):
		global_position.x -= EnemyWorld.view_rect(tree).get_center().x - EnemyWorld.projectile_world_rect(tree).get_center().x
	var core := core_module()
	if core != null:
		core.destroyed.connect(_on_core_destroyed)
	_carrier_brain.bind_hull(_hull)
	_build_weapons()
	_build_side_beams()
	_part_shield = ShieldSector.new(null, _shielded_parts(), _shield_params(), true)
	_build_hangars()
	_build_ram()
	_build_exhaust()
	_bind_ladder()
	WreckSparks.attach(_hull.modules())


## `BaseEnemy`'s tick, the exhaust, then the Assault free-below check (here, so an EMP window cannot skip it).
func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_tick_exhaust()
	if is_queued_for_deletion() or not _carrier_brain.assault:
		return
	var tree := get_tree()
	if not EnemyWorld.has_projectile_world_rect(tree):
		return
	if global_position.y - body_size().y * 0.5 > EnemyWorld.projectile_world_rect(tree).end.y:
		if OS.is_stdout_verbose():
			print("[Carrier] %s left the corridor at y %.0f" % [name, global_position.y])
		queue_free()


## Called by a `RouteFollower` every tick of the route and of the flight out after it (this ship's own `_physics_process` is off then).
func route_tick(_delta: float) -> void:
	_tick_exhaust()


## The weapons (t7): the side batteries' module slots through `ModularHull.build_mounts()`, then each `HullMounts` slot through the same builder
## with the running pool index; the missile bank takes this host's cooldown and PURSUIT share; the stern gun draws from its own generator; the ring is
## bound to the owner group and ends with the hull.
func _build_weapons() -> void:
	var rng := _carrier_brain.rng
	var index := _hull.build_mounts(self, rng, _owner_group)
	var bow: TurretMount = null
	var bank: TurretMount = null
	var stern: TurretMount = null
	for slot in get_node("HullMounts").get_children():
		if not slot is TurretMountSlot:
			continue
		var own: RandomNumberGenerator = _stern_rng() if slot.name == STERN_SLOT else rng
		var mount := TurretMountBuilder.build(self, slot as TurretMountSlot, index, own, _owner_group)
		index += 1
		if slot.name == BOW_SLOT:
			bow = mount
		elif slot.name == DORSAL_SLOT:
			bank = mount
		elif slot.name == STERN_SLOT:
			stern = mount
	if bank != null and config != null:
		bank.cooldown_seconds = config.missile_cooldown
		bank.set(&"pursuit_chance", config.missile_pursuit_chance)
	_ring.setup(self, _owner_group)
	died.connect(_carrier_brain.cancel_pulse)
	_carrier_brain.bind_weapons(bow, bank, stern, _ring)


## A generator of the stern gun's own: a mount draws twice from what it is set up with, and from the brain's shared one that would move every
## later draw (a drone's seed). Randomised on an unseeded carrier.
func _stern_rng() -> RandomNumberGenerator:
	var own := RandomNumberGenerator.new()
	if _carrier_brain.rng_seed != 0:
		own.seed = _carrier_brain.rng_seed ^ STERN_SEED_SALT
	else:
		own.randomize()
	return own


## The two side beams (Phase 18 t6), one per gun part, handed to the brain that ticks them. They end with the hull; a wrecked gun hides its lens.
func _build_side_beams() -> void:
	var beams := {}
	for id: StringName in [CarrierBrain.GUN_PORT, CarrierBrain.GUN_STARBOARD]:
		var gun := _hull.module(id)
		var beam := gun.get_node(BEAM_PATH) as EnemyBeam
		beam.setup(self, _owner_group)
		beams[id] = beam
		gun.destroyed.connect(_on_gun_destroyed)
	_carrier_brain.bind_side_beams(beams)
	died.connect(cancel_side_beams)


## The hangars: one `CarrierHangars` over the two HANGAR parts, launching into this hull's escort container with its owner group, ticked by the brain.
func _build_hangars() -> void:
	var cfg := config if config != null else CarrierConfig.new()
	_carrier_brain.bind_hangars(CarrierHangars.new(self, _hull, _driver, cfg, _carrier_brain.rng, _owner_group))


## The ram's lane, handed to the brain that flies the ram. It ends with the hull.
func _build_ram() -> void:
	var lane := RamLane.new()
	lane.name = "RamLane"
	add_child(lane)
	_carrier_brain.bind_ram(lane, contact_hit_box, body_size())
	died.connect(_carrier_brain.cancel_ram)


func _build_exhaust() -> void:
	var cfg := config if config != null else CarrierConfig.new()
	var points := {}
	for id: StringName in [CarrierBrain.ENGINE_PORT, CarrierBrain.ENGINE_STARBOARD]:
		points[id] = _wake_point.bind(id)
	_exhaust = WakeTrail.new(self, points, cfg.exhaust_spacing, cfg.exhaust_max_live, _owner_group)
	_exhaust.set_factors(cfg.exhaust_radius_factor, 1.0)


## [param id]'s `WakePoint`, or null once that engine is a wreck.
func _wake_point(id: StringName) -> Node2D:
	var engine := _hull.module(id)
	return engine.get_node_or_null(WAKE_POINT) as Node2D if engine != null and not engine.is_destroyed() else null


func _tick_exhaust() -> void:
	if _exhaust_burning and not _dying and is_inside_tree():
		_exhaust.tick()


## Last in `_ready()`, once everything a rung touches (mounts, bubbles, hangars) is built: `bind()` enters `screen` at once.
func _bind_ladder() -> void:
	var cfg := config if config != null else CarrierConfig.new()
	_driver.own_phase(CarrierBrain.UNDERWAY).count = cfg.underway_count
	_driver.own_phase(CarrierBrain.CORE_EXPOSED).count = cfg.core_exposure_count
	_driver.own_phase(CarrierBrain.OVERLOAD).health_ratio = cfg.overload_ratio
	_driver.phase_entered.connect(_on_phase_entered)
	_driver.bind(_hull, health)


func _shielded_parts() -> Array[EnemyModule]:
	var out: Array[EnemyModule] = []
	for part in _hull.modules():
		if SHIELDED_ROLES.has(part.role):
			out.append(part)
	return out


func _shield_params() -> Dictionary:
	var cfg := config if config != null else CarrierConfig.new()
	return {
		"capacity": cfg.shield_capacity,
		"regen_delay": cfg.shield_regen_delay,
		"regen_seconds": cfg.shield_regen_seconds,
		"reboot_seconds": cfg.shield_reboot_seconds,
		"radius_pad": cfg.shield_pad,
	}


func _apply_config(cfg: CarrierConfig) -> void:
	health.max_health = cfg.max_health
	health.current_health = cfg.max_health
	score_value = cfg.score_value
	## The scene-authored ContactHitBox never reads the config; pinned for the whole roster by test_enemy_contact_damage.gd.
	if contact_hit_box:
		contact_hit_box.damage = cfg.collision_damage
	_carrier_mover.max_speed = cfg.max_speed
	_carrier_mover.acceleration = cfg.acceleration
	_carrier_mover.braking = cfg.braking
	_carrier_mover.max_turn_rate = cfg.max_turn_rate
	_carrier_brain.config = cfg


## A second EMP inside a running window only extends it (`BaseEnemy.apply_emp` tells the brain about a window's start alone): the brain re-commits its
## crossing for the longer window, or the boost would run out and stop the hull (acceleration 0 in Assault) for the rest of it.
## A suspended brain (a route-driven carrier, Phase 15 t3) is never told, the base guard's rule.
func apply_emp(seconds: float, source: Node) -> void:
	var before := emp_seconds_left()
	super.apply_emp(seconds, source)
	if not is_ai_suspended() and before > 0.0 and emp_seconds_left() > before:
		_carrier_brain.on_emp_refreshed()


## The parts' coordinator.
func modular_hull() -> ModularHull:
	return _hull if _hull != null else get_node("ModularHull") as ModularHull


## The CORE part.
func core_module() -> EnemyModule:
	return modular_hull().module(CORE)


## The phase ladder (`screen` -> `underway` -> `core_exposed` -> `overload`).
func phase_driver() -> BossPhaseDriver:
	return _driver if _driver != null else get_node("PhaseDriver") as BossPhaseDriver


## The bubbles on the engines and hangars, collapsed for good on `underway`.
func part_shield() -> ShieldSector:
	return _part_shield


## IDEAS §25 as a gate: what the current rung set, never which parts are alive nor a cycle inside a phase (doors, strobes, telegraphs). In the crossing no rung
## changes the movement; on a route (`is_ai_suspended()`) also nothing launches uncued, no cooldown brings the pulse back and nothing drives the core light.
func phase_snapshot() -> Dictionary:
	var routed := is_ai_suspended()
	return {
		&"movement": _carrier_brain.movement_snapshot(not (_assault or routed)),
		&"attacks": _carrier_brain.attacks_snapshot(not routed),
		&"vulnerable": [not _part_shield.is_exposed(), _core_exposed],
		&"arena": [1.0 if routed else _carrier_brain.pulse_factor(), _exhaust_burning],
		&"reinforcements": [not routed and _carrier_brain.is_deploy_ordered()],
		&"visuals": [_plating_path(), &"off" if routed or not _core_exposed else &"venting" if _critical_overlay.visible else &"strobe", _critical_overlay.visible],
	}


func _plating_path() -> String:
	if _core_exposed and core_open_texture != null:
		return core_open_texture.resource_path
	var core := core_module()
	return core.intact_texture.resource_path if core != null and core.intact_texture != null else ""


## True from the moment the third outer part died (the core's lock lifts one physics frame later).
func is_core_exposed() -> bool:
	return _core_exposed


## True from the instant the hull's `Health` reaches 0. `ScoreTracker` asks it: a child that dies with its carrier pays nothing.
func is_dying() -> bool:
	return _dying


## The two side batteries' mounts, port first (a wreck's mount stays listed, UNPOWERED).
func battery_mounts() -> Array[TurretMount]:
	var out: Array[TurretMount] = []
	out.append_array(modular_hull().mounts_of(CarrierBrain.GUN_PORT))
	out.append_array(modular_hull().mounts_of(CarrierBrain.GUN_STARBOARD))
	return out


## The bow heavy cannon (a hull system: silent only when the carrier dies).
func bow_mount() -> TurretMount:
	return _carrier_brain.bow_mount()


## The dorsal missile bank (a hull system).
func missile_mount() -> TurretMount:
	return _carrier_brain.missile_mount()


## The hangars: doors, launches and dock points; `hangars().launcher()` is the shared launcher behind them.
func hangars() -> CarrierHangars:
	return _carrier_brain.hangars()


## The side beam of gun part [param part_id] (`gun_port` / `gun_starboard`), or null for any other part.
func side_beam(part_id: StringName) -> EnemyBeam:
	return _carrier_brain.side_beam(part_id)


## Puts both side beams out at once, warning or lit, the fade included.
func cancel_side_beams() -> void:
	_carrier_brain.cancel_side_beams()


## The stern gun (a hull system, held until the core opens).
func stern_mount() -> TurretMount:
	return _carrier_brain.stern_mount()


## The ram's cycle, for the tests: its step, line, lane, charges and aborts.
func ram() -> RamCycle:
	return _carrier_brain.ram()


## Duck type for `HullCrusher` (Phase 19 t12): true only while the ram charges (the Assault crossing's boost is not a ram).
func is_ramming() -> bool:
	var cycle := ram()
	return cycle != null and cycle.step() == RamCycle.Step.CHARGE


## The anti-approach pulse ring, owned and ticked by the brain.
func pulse_ring() -> EnergyRing:
	return _ring


## The group every carrier weapon exempts (this hull and its launched children).
func owner_group() -> StringName:
	return _owner_group


## The body rectangle's size (px).
func body_size() -> Vector2:
	var shape := ($CollisionShape2D as CollisionShape2D).shape as RectangleShape2D
	return shape.size if shape != null else Vector2.ZERO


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


## Duck-typed, read by `SupportShipBrain.is_candidate()` (owner choice 7): a shield on an armoured hull would never absorb.
func accepts_ward() -> bool:
	return false


## Duck-typed host question of a guarding drone (Phase 19 §2.15, `SwarmDroneBrain.guard()`): should the launched drones screen this hull from the
## player? Open Space, screening the player, alive, off a route, and only while the missile bank is not armed: from `core_exposed` it fires along the
## same line, and its rockets spare the hull but not its drones.
func guard_wanted() -> bool:
	return not _assault and not _dying and not is_route_driven() and _carrier_brain.phase == CarrierBrain.Phase.SCREEN \
			and not _carrier_brain.weapon_armed(CarrierBrain.DORSAL)


## Duck-typed: the place of [param child] in that screen (`CarrierHangars.guard_index()`).
func guard_index(child: Node) -> int:
	return hangars().guard_index(child)


## Duck-typed idle-host question (Phase 14 t13, plan §2.13; read by `IdleProfile` ESCORT and `EncounterDirector._adopt()`): where an
## idle hangar child [param member] docks - the `Mouth` of the hangar it holds the dock claim on while that hangar lives, else of the
## live hangar nearest it; `Vector2.INF` when no hangar lives. Docking frees nothing and changes no launch count or cap.
func dock_point(member: Node2D) -> Vector2:
	var id := _dock_hangar(member)
	return hangars().mouth_position(id) if id != &"" else Vector2.INF


## The unit direction out of the mouth `dock_point(member)` names (the back-out leg's), or `Vector2.ZERO`.
func dock_outward(member: Node2D) -> Vector2:
	var id := _dock_hangar(member)
	return hangars().mouth_outward(id) if id != &"" else Vector2.ZERO


## One idle child docked at a time: true when [param member] now holds the claim (it is free, held by a freed or queued member, or
## already [param member]'s) and a hangar lives; false otherwise.
func dock_claim(member: Node2D) -> bool:
	var holder := docked_member()
	if holder != null and holder != member:
		return false
	var id := hangars().nearest_live_hangar(member.global_position)
	if id == &"":
		return false
	_dock_member_id = member.get_instance_id()
	_dock_bay = id
	return true


## Releases [param member]'s claim (no-op for any other node).
func dock_release(member: Node2D) -> void:
	if member != null and _dock_member_id == member.get_instance_id():
		_dock_member_id = 0
		_dock_bay = &""


## The member holding the dock claim, or null (a freed or queued holder counts as none).
func docked_member() -> Node2D:
	if _dock_member_id == 0:
		return null
	var holder := instance_from_id(_dock_member_id) as Node2D
	if holder == null or holder.is_queued_for_deletion():
		_dock_member_id = 0
		_dock_bay = &""
		return null
	return holder


func _dock_hangar(member: Node2D) -> StringName:
	if member != null and _dock_member_id == member.get_instance_id() and hangars().is_live(_dock_bay):
		return _dock_bay
	return hangars().nearest_live_hangar(member.global_position) if member != null else &""


## Duck-typed launcher question (a rocket mount, t7): the hull's own velocity.
func launch_velocity() -> Vector2:
	return velocity


## Duck-typed launcher question: the hull's half-diagonal + 4, so a rocket arms only once clear of the whole rectangle.
func rocket_clear_radius() -> float:
	return body_size().length() * 0.5 + ROCKET_CLEARANCE


## Duck-typed launcher question: its rockets pass through it. The armoured hull deflects them already; its parts would not.
func rockets_pass_through() -> bool:
	return true


## Where a player homing rocket coming from [param from] steers: the nearest live vulnerable part's `homing_point()` (its centre), else the hull centre.
func homing_point(from: Vector2) -> Vector2:
	var best := global_position
	var best_d := INF
	for part in modular_hull().modules():
		if part.is_destroyed() or not part.is_vulnerable():
			continue
		var p := part.homing_point()
		var d := from.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = p
	return best


## Armour: every hit is refused with a flash; the hull `Health` moves only when the core dies.
func _on_received_damage(damage: int) -> void:
	armor_deflected.emit(damage)
	hit_flash_player.play("hit")


## A rung of the ladder, called from inside the hit that caused it. A wreck takes no new consequence.
func _on_phase_entered(_index: int, phase_id: StringName) -> void:
	if _dying:
		return
	_carrier_brain.on_boss_phase(phase_id)
	match phase_id:
		CarrierBrain.UNDERWAY:
			_part_shield.collapse()
		CarrierBrain.CORE_EXPOSED:
			_expose_core()
		CarrierBrain.OVERLOAD:
			_exhaust_burning = true
			_critical_overlay.visible = true


func _expose_core() -> void:
	_core_exposed = true
	var core := core_module()
	if core != null:
		core.call_deferred(&"set_vulnerable", true)
	_open_core_plating.call_deferred()
	core_exposed.emit()


func _open_core_plating() -> void:
	var core := core_module()
	if core == null or core.is_destroyed() or core.sprite == null or core_open_texture == null:
		return
	core.sprite.texture = core_open_texture


## `BaseEnemy`'s death, after the children's: they die with their carrier, in every context (hub, corridor, route).
func _on_health_changed(current: int) -> void:
	if current == 0 and not _dying:
		_dying = true  # before the scuttle: the children's `died` asks for it
		hangars().launcher().scuttle_all()
		EscortContainer.linger(self, ESCORT_LINGER)
	super._on_health_changed(current)


## No lens glints on a wreck (the brain puts its beam out, `_on_module_destroyed()`).
func _on_gun_destroyed(gun: EnemyModule) -> void:
	(gun.get_node(BEAM_PATH).get_parent() as Node2D).visible = false


func _on_core_destroyed(_part: EnemyModule) -> void:
	if health.current_health > 0:
		health.set_health(0)
