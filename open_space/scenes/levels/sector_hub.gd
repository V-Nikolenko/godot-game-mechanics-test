# open_space/scenes/levels/sector_hub.gd
extends Node2D

## Open Space hub. Spawns an idle Swarm Drone squad, a Razor Drone, a fighter pair, a Gatling pair and a Sniper, a Bomber, a Ram Corvette, a Missile Corvette, a Support Ship, a Mine Layer, a Laser Tender,
## a Twin-Laser Drone pair, a Hacker Frigate, a Heavy Gunship, a Carrier and a Space Fortress, each patrolling its own anchor point, and assigns the planet config. The defended derelict site by the
## TacticalSpace is a scene node under `EnemyContainer` (a `TurretGroup` preset), not part of the patrol.
## To change this planet's missions, background, or sprite — edit edelia.tres.
## To use a different config, change the path in _configure_planet().
##
## docs/plans/cmufs7ek60001nm2x6d0bt2et/3-plan.md §2.11: `swarm_anchor_bearing_deg` (90°, below the
## hub) and `razor_anchor_bearing_deg` (270°, above it) sit in the planet-free arcs on the
## `patrol_ring_radius` ring — every mission trigger, pickup and the player's spawn clear each
## group's own idle ring plus its `perceive_radius`, pinned in
## `tests/integration/test_sector_hub_patrol.gd`. `patrol_ring_radius` is 1300, not the plan's
## 1000 — at 1000 the nearest weapon-unlocker pickup is only 285 px clear of the Razor's idle ring,
## short of its 450 px perceive_radius; see docs/ideas/cmufkkgmx0001o02y6bnf52bq/DECISIONS.md, Phase
## 2. Replaces the hub's old ambient drone spawn (Enemy rework phase 2).

const SWARM_DRONE: PackedScene = preload("res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn")
const RAZOR_DRONE: PackedScene = preload("res://assault/scenes/enemies/razor_drone/razor_drone.tscn")
const FIGHTER: PackedScene = preload("res://assault/scenes/enemies/fighter/fighter.tscn")
const GATLING_INTERCEPTOR: PackedScene = preload("res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor.tscn")

const SNIPER: PackedScene = preload("res://assault/scenes/enemies/sniper/sniper.tscn")
const BOMBER: PackedScene = preload("res://assault/scenes/enemies/bomber/bomber.tscn")
const RAM_CORVETTE: PackedScene = preload("res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn")
const MISSILE_CORVETTE: PackedScene = preload("res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn")
const SUPPORT_SHIP: PackedScene = preload("res://assault/scenes/enemies/support_ship/support_ship.tscn")
const MINE_LAYER: PackedScene = preload("res://assault/scenes/enemies/mine_layer/mine_layer.tscn")
const LASER_TENDER: PackedScene = preload("res://assault/scenes/enemies/laser_tender/laser_tender.tscn")
const TWIN_LASER_PAIR_SPAWN: PackedScene = preload("res://assault/scenes/enemies/twin_laser_drone/twin_laser_pair_spawn.tscn")
const HACKER_FRIGATE: PackedScene = preload("res://assault/scenes/enemies/hacker_frigate/hacker_frigate.tscn")
const HEAVY_GUNSHIP: PackedScene = preload("res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn")
const CARRIER: PackedScene = preload("res://assault/scenes/enemies/carrier/carrier.tscn")
const SPACE_FORTRESS: PackedScene = preload("res://assault/scenes/enemies/space_fortress/space_fortress.tscn")
const DREADNOUGHT: PackedScene = preload("res://assault/scenes/enemies/dreadnought/dreadnought.tscn")

## Fighters and Gatlings patrol in pairs, a squad of two each (epic plan §2.10).
const SHOOTER_SQUAD_SIZE := 2

## 0 = every drone's rng seed randomizes; any other value seeds a local RandomNumberGenerator that
## in turn seeds each drone's own brain, so the whole patrol is reproducible.
@export var patrol_seed: int = 0
@export var squad_size: int = 4
@export var patrol_ring_radius: float = 1300.0
@export var swarm_anchor_bearing_deg: float = 90.0
@export var razor_anchor_bearing_deg: float = 270.0

## The fighter pair and the Gatling pair patrol a separate, wider ring (epic plan §2.10): their
## `perceive_radius` (540 / 560) is wider than a drone's, so the 1300 ring leaves too little room.
@export var shooter_ring_radius: float = 1500.0
@export var fighter_anchor_bearing_deg: float = 180.0
@export var gatling_anchor_bearing_deg: float = 0.0

## The Sniper, Bomber and Ram Corvette (epic plan §2.10, phase 4) patrol a third, widest ring: their
## `perceive_radius` is 600-700 px. 315 deg stays free - it is the diagonal closest to the pickup bench.
@export var specialist_ring_radius: float = 1700.0
@export var sniper_anchor_bearing_deg: float = 135.0
@export var bomber_anchor_bearing_deg: float = 45.0
@export var ram_anchor_bearing_deg: float = 225.0

## The Missile Corvette (epic plan §2.17, phase 5) takes the free 315 deg diagonal on a fourth ring: its `perceive_radius`
## is 720 px, and at 1900 the nearest interactable (the ship-boost pickup, 1287 px away) clears its idle ring plus that
## by +417 px. The Support Ship has no anchor of its own: it shares the Ram Corvette's, so the two engage together and
## the support wards the Ram (the Support + Ram combination, §37).
@export var missile_corvette_ring_radius: float = 1900.0
@export var missile_corvette_anchor_bearing_deg: float = 315.0

## The Mine Layer (epic plan §2.15, phase 7) takes a fifth ring: -22.5 deg on 2600 puts its anchor at about (2402, -995),
## north of the Gatling and east of the Missile Corvette, well away from the TacticalSpace (and its Minefield).
@export var mine_layer_ring_radius: float = 2600.0
@export var mine_layer_anchor_bearing_deg: float = -22.5

## The Laser Tender and a standalone Twin-Laser Drone pair (epic plan §2.17, phase 8) share the 2600 ring with the Mine Layer: 112.5 deg puts the
## tender at about (-995, 2402) and -157.5 deg the pair at about (-2402, -995), each > 1000 px from every other anchor. The defended derelict site
## is a scene node under `EnemyContainer` (`hub_defense_site.tscn`), not a draw.
@export var laser_tender_ring_radius: float = 2600.0
@export var laser_tender_anchor_bearing_deg: float = 112.5
@export var twin_pair_ring_radius: float = 2600.0
@export var twin_pair_anchor_bearing_deg: float = -157.5

## The Hacker Frigate (epic plan §2.16, phase 9) takes draw 18 on the same 2600 ring at 67.5 deg, about (995, 2402): -22.5, 112.5 and -157.5 are taken. Its anchor sits
## ~1900 px from the sector jammer (~2045 from the site), beyond `idle_radius` 160 + `preferred_range` 720 + the sector jammer's `field_radius` 640 = 1520. The sector jammer beside
## `HubDefenseSite` and the pulsed jammer are scene nodes under `EnemyContainer`, the EMP zone one under `TacticalSpace`: none of them is a draw.
@export var hacker_ring_radius: float = 2600.0
@export var hacker_anchor_bearing_deg: float = 67.5

## The Heavy Gunship (epic plan §2.14, phase 10) takes draw 19 on the 2600 ring at 157.5 deg, about (-2402, 995); 22.5 deg is unusable (~120 px from `HubDefenseSite` and the sector jammer), -67.5 is the
## pre-approved fallback. The Carrier takes draw 20 on a 3400 ring at -112.5 deg, about (-1301, -3141): its SCREEN / PANIC leash (900 px) is part of its footprint, and 3200-3800 is the pre-approved range.
@export var heavy_gunship_ring_radius: float = 2600.0
@export var heavy_gunship_anchor_bearing_deg: float = 157.5
@export var carrier_ring_radius: float = 3400.0
@export var carrier_anchor_bearing_deg: float = -112.5

## The Space Fortress (epic plan §2.13, phase 11) takes draw 21 on a 4200 ring at -45 deg, about (2970, -2970); its `patrol_anchor` is the centre of its 600 px combat zone. Pre-approved levers:
## ring 3800-4600, bearing -45 +- 22.5 deg. It is the hub's fortress, never called a station: "Fortuna Space Station" is a mission trigger.
@export var fortress_ring_radius: float = 4200.0
@export var fortress_anchor_bearing_deg: float = -45.0

## The Dreadnought (epic plan §2.14, phase 12) takes draw 22 on a 4800 ring at 135 deg, about (-3394, 3394): the far south-west, its own hunting zone. Its reach is `hunt_leash_radius` + `perceive_radius`
## (2500 px); the Heavy Gunship and the Laser Tender anchors are about 2596 px away, outside it. Pre-approved levers, in order: ring 4800-5200, `hunt_leash_radius` 1400 -> 1100, then a bearing of
## 135 +- 10 deg only together with a ring of at least 5200. Once engaged a chase can still drag it into a neighbour's fight (intended; Ph13 / Ph14 own encounters).
@export var dreadnought_ring_radius: float = 4800.0
@export var dreadnought_anchor_bearing_deg: float = 135.0

@onready var enemy_container: Node2D = $EnemyContainer

func _ready() -> void:
	_spawn_patrol()

func _spawn_patrol() -> void:
	var rng := RandomNumberGenerator.new()
	if patrol_seed != 0:
		rng.seed = patrol_seed
	else:
		rng.randomize()
	_spawn_swarm_squad(_anchor(swarm_anchor_bearing_deg), rng)
	_spawn_razor(_anchor(razor_anchor_bearing_deg), rng)
	_spawn_fighter_squad(_shooter_anchor(fighter_anchor_bearing_deg), rng)
	_spawn_gatling_squad(_shooter_anchor(gatling_anchor_bearing_deg), rng)
	# Appended after every existing draw, so the groups above keep their seeds.
	_spawn_sniper(_specialist_anchor(sniper_anchor_bearing_deg), rng)
	_spawn_bomber(_specialist_anchor(bomber_anchor_bearing_deg), rng)
	_spawn_ram_corvette(_specialist_anchor(ram_anchor_bearing_deg), rng)
	# Phase 5, draws 13 and 14: appended after the twelve above, so every existing seed is unchanged.
	_spawn_missile_corvette(_missile_corvette_anchor(), rng)
	_spawn_support_ship(_specialist_anchor(ram_anchor_bearing_deg), rng)
	# Phase 7, draw 15: appended after the fourteen above, so every earlier seed is unchanged.
	_spawn_mine_layer(_mine_layer_anchor(), rng)
	# Phase 8, draws 16 and 17: appended after the fifteen above, so every earlier seed is unchanged.
	_spawn_laser_tender(_ring_anchor(laser_tender_ring_radius, laser_tender_anchor_bearing_deg), rng)
	_spawn_twin_laser_pair(_ring_anchor(twin_pair_ring_radius, twin_pair_anchor_bearing_deg), rng)
	# Phase 9, draw 18: appended after the seventeen above, so every earlier seed is unchanged.
	_spawn_hacker_frigate(_ring_anchor(hacker_ring_radius, hacker_anchor_bearing_deg), rng)
	# Phase 10, draws 19 and 20: appended after the eighteen above, so every earlier seed is unchanged.
	_spawn_heavy_gunship(_ring_anchor(heavy_gunship_ring_radius, heavy_gunship_anchor_bearing_deg), rng)
	_spawn_carrier(_ring_anchor(carrier_ring_radius, carrier_anchor_bearing_deg), rng)
	# Phase 11, draw 21: appended after the twenty above, so every earlier seed is unchanged.
	_spawn_space_fortress(_ring_anchor(fortress_ring_radius, fortress_anchor_bearing_deg), rng)
	# Phase 12, draw 22: appended after the twenty-one above, so every earlier seed is unchanged.
	_spawn_dreadnought(_ring_anchor(dreadnought_ring_radius, dreadnought_anchor_bearing_deg), rng)

func _ring_anchor(radius: float, bearing_deg: float) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(bearing_deg)) * radius

func _anchor(bearing_deg: float) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(bearing_deg)) * patrol_ring_radius

func _shooter_anchor(bearing_deg: float) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(bearing_deg)) * shooter_ring_radius

func _specialist_anchor(bearing_deg: float) -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(bearing_deg)) * specialist_ring_radius

func _missile_corvette_anchor() -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(missile_corvette_anchor_bearing_deg)) * missile_corvette_ring_radius

func _mine_layer_anchor() -> Vector2:
	return Vector2.RIGHT.rotated(deg_to_rad(mine_layer_anchor_bearing_deg)) * mine_layer_ring_radius

## `patrol_anchor` and the seed are set before `add_child()`, so the brain's `_start()` builds its hub idle around the
## anchor. Its mines are dropped into `EnemyContainer` (the pool's grandparent) and persist there.
func _spawn_mine_layer(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var layer := MINE_LAYER.instantiate() as MineLayer
	layer.global_position = anchor
	var brain := layer.get_node("Brain") as MineLayerBrain
	brain.rng_seed = _next_seed(rng)
	brain.patrol_anchor = anchor
	enemy_container.add_child(layer)

## Draw 16. The tender's pair is built at launch (it docks none at spawn), so it is one ship here.
func _spawn_laser_tender(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var tender := LASER_TENDER.instantiate() as LaserTender
	tender.global_position = anchor
	var brain := tender.get_node("Brain") as LaserTenderBrain
	brain.rng_seed = _next_seed(rng)
	brain.patrol_anchor = anchor
	enemy_container.add_child(tender)

## Draw 17, on the spawner: drone A takes it and drone B it + 1, and both share the spawner's position as `patrol_anchor`. `spawn_pair()` is called
## at once (its own deferred call is then a no-op), so the pair exists on frame 0 like every other patrol; the spawner frees itself.
func _spawn_twin_laser_pair(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var spawner := TWIN_LASER_PAIR_SPAWN.instantiate() as TwinLaserPairSpawn
	spawner.global_position = anchor
	spawner.rng_seed = _next_seed(rng)
	enemy_container.add_child(spawner)
	spawner.spawn_pair()

## Draw 18. `patrol_anchor` and the seed are set before `add_child()`, so the brain's `_start()` builds its hub idle around the anchor.
func _spawn_hacker_frigate(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var hacker := HACKER_FRIGATE.instantiate() as HackerFrigate
	hacker.global_position = anchor
	var brain := hacker.get_node("Brain") as HackerFrigateBrain
	brain.rng_seed = _next_seed(rng)
	brain.patrol_anchor = anchor
	enemy_container.add_child(hacker)

## Draw 19. `patrol_anchor` and the seed are set before `add_child()`, so the brain's `_start()` builds its hub idle around the anchor.
func _spawn_heavy_gunship(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var heavy := HEAVY_GUNSHIP.instantiate() as HeavyGunship
	heavy.global_position = anchor
	var brain := heavy.get_node("Brain") as HeavyGunshipBrain
	brain.rng_seed = _next_seed(rng)
	brain.patrol_anchor = anchor
	enemy_container.add_child(heavy)

## Draw 20. Same wiring; its escorts launch as siblings in `EnemyContainer` once it engages.
func _spawn_carrier(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var carrier := CARRIER.instantiate() as Carrier
	carrier.global_position = anchor
	var brain := carrier.get_node("Brain") as CarrierBrain
	brain.rng_seed = _next_seed(rng)
	brain.patrol_anchor = anchor
	enemy_container.add_child(carrier)

## Draw 21. `patrol_anchor` (the combat zone's centre) and the seed are set before `add_child()`; it idles on `AnchorIdle` (not `start_engaged`). Its escort container is created lazily on the first launch.
func _spawn_space_fortress(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var fortress := SPACE_FORTRESS.instantiate() as SpaceFortress
	fortress.global_position = anchor
	var brain := fortress.get_node("Brain") as FortressBrain
	brain.rng_seed = _next_seed(rng)
	brain.patrol_anchor = anchor
	enemy_container.add_child(fortress)

## Draw 22. `patrol_anchor` and the seed are set before `add_child()`; it idles on `AnchorIdle` (not `start_engaged`). Its escorts land in its own `<name>Escorts` container, created on the first launch.
func _spawn_dreadnought(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var ship := DREADNOUGHT.instantiate() as Dreadnought
	ship.global_position = anchor
	var brain := ship.get_node("Brain") as DreadnoughtBrain
	brain.rng_seed = _next_seed(rng)
	brain.patrol_anchor = anchor
	enemy_container.add_child(ship)

func _spawn_missile_corvette(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var corvette := MISSILE_CORVETTE.instantiate() as MissileCorvette
	corvette.global_position = anchor
	var brain := corvette.get_node("Brain") as MissileCorvetteBrain
	brain.rng_seed = _next_seed(rng)
	brain.patrol_anchor = anchor
	enemy_container.add_child(corvette)

## Shares the Ram Corvette's anchor and its idle/perceive radii, so the Ram's clearance holds for it.
func _spawn_support_ship(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var support := SUPPORT_SHIP.instantiate() as SupportShip
	support.global_position = anchor
	var brain := support.get_node("Brain") as SupportShipBrain
	brain.rng_seed = _next_seed(rng)
	brain.patrol_anchor = anchor
	enemy_container.add_child(support)

## A lone specialist: `patrol_anchor` and the seed are set before `add_child()`, so the brain's `_start()`
## builds its hub idle around that anchor.
func _spawn_sniper(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var sniper := SNIPER.instantiate() as Sniper
	sniper.global_position = anchor
	var brain := sniper.get_node("Brain") as SniperBrain
	brain.rng_seed = _next_seed(rng)
	brain.patrol_anchor = anchor
	enemy_container.add_child(sniper)

func _spawn_bomber(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var bomber := BOMBER.instantiate() as Bomber
	bomber.global_position = anchor
	var brain := bomber.get_node("Brain") as BomberBrain
	brain.rng_seed = _next_seed(rng)
	brain.patrol_anchor = anchor
	enemy_container.add_child(bomber)

func _spawn_ram_corvette(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var ram := RAM_CORVETTE.instantiate() as RamCorvette
	ram.global_position = anchor
	var brain := ram.get_node("Brain") as RamCorvetteBrain
	brain.rng_seed = _next_seed(rng)
	brain.patrol_anchor = anchor
	enemy_container.add_child(ram)

## A fighter pair: one shared `SquadController` and `patrol_anchor`, both set before `add_child()`
## (`Fighter._ready()` joins the squad itself). Drawn from `rng` after the drones, so adding the
## shooters leaves the drones' seeds unchanged.
func _spawn_fighter_squad(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var squad := SquadController.new()
	for i: int in SHOOTER_SQUAD_SIZE:
		var fighter := FIGHTER.instantiate() as Fighter
		fighter.global_position = anchor
		var brain := fighter.get_node("Brain") as FighterBrain
		brain.rng_seed = _next_seed(rng)
		brain.patrol_anchor = anchor
		fighter.squad = squad
		enemy_container.add_child(fighter)

## A Gatling pair, wired like the fighter pair; a squad of two converges its streams.
func _spawn_gatling_squad(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var squad := SquadController.new()
	for i: int in SHOOTER_SQUAD_SIZE:
		var gatling := GATLING_INTERCEPTOR.instantiate() as GatlingInterceptor
		gatling.global_position = anchor
		var brain := gatling.get_node("Brain") as GatlingInterceptorBrain
		brain.rng_seed = _next_seed(rng)
		brain.patrol_anchor = anchor
		gatling.squad = squad
		enemy_container.add_child(gatling)

## One squad, one shared `SquadController` and `patrol_anchor` — `SwarmDrone._ready()` calls
## `squad.join(self)` itself once `squad` is set, so it must be assigned before `add_child()`.
func _spawn_swarm_squad(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var squad := SquadController.new()
	for i: int in squad_size:
		var drone := SWARM_DRONE.instantiate() as SwarmDrone
		drone.global_position = anchor
		var brain := drone.get_node("Brain") as SwarmDroneBrain
		brain.rng_seed = _next_seed(rng)
		brain.patrol_anchor = anchor
		drone.squad = squad
		enemy_container.add_child(drone)

func _spawn_razor(anchor: Vector2, rng: RandomNumberGenerator) -> void:
	var drone := RAZOR_DRONE.instantiate() as RazorDrone
	drone.global_position = anchor
	var brain := drone.get_node("Brain") as RazorDroneBrain
	brain.rng_seed = _next_seed(rng)
	brain.patrol_anchor = anchor
	enemy_container.add_child(drone)

## A nonzero rng_seed: 0 means "randomize" to `EnemyBrain._ready()`, which would silently un-seed
## the one draw in 2^32 that lands on it.
func _next_seed(rng: RandomNumberGenerator) -> int:
	var s := rng.randi()
	return s if s != 0 else 1
