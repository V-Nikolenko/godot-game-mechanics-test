# open_space/scenes/levels/sector_hub.gd
extends Node2D

## Open Space hub. Spawns an idle Swarm Drone squad, a Razor Drone, a fighter pair, a Gatling pair and a Sniper, a Bomber, a Ram Corvette, a Missile Corvette, a Support Ship, a Mine Layer, a Laser Tender,
## a Twin-Laser Drone pair, a Hacker Frigate, a Heavy Gunship, a Carrier, a Space Fortress and a Dreadnought, each patrolling its own anchor point, and assigns the planet config. Since Phase 13 every group is an `Encounter` owned by the hub's `EncounterDirector` (same ships, anchors and seeds). The defended derelict site by the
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

## The dynamic / respawn / Salvage stream of the encounter director (Phase 13): 0 = randomize. The ambient patrol never draws
## from it, so `patrol_seed` alone reproduces every ambient seed.
@export var encounter_seed: int = 0
## Off = only the ambient patrol (tests, a quiet hub).
@export var dynamic_encounters: bool = true

@onready var enemy_container: Node2D = $EnemyContainer

## Built in `_ready()`, a child of the hub (never of `EnemyContainer`): it owns every patrol through an `Encounter` (Phase 13,
## docs/plans/cmug256tu0045m52w1pbuu54i/3-plan.md §2.8). Members stay flat in `EnemyContainer`.
var director: EncounterDirector

func _ready() -> void:
	director = EncounterDirector.new()
	director.name = "EncounterDirector"
	director.encounter_seed = encounter_seed
	director.dynamic_enabled = dynamic_encounters
	add_child(director)
	director.setup(enemy_container, self)
	_spawn_patrol()

## The 17 ambient groups (16 encounters: the Ram and the Support share one), in the hub's draw order with the same 22
## `patrol_seed` draws, the same anchors and the same squad sharing; the table is `EncounterCatalog.hub_ambient()`.
## Every draw appended by a later phase came after all earlier ones, so no earlier seed ever moved.
func _spawn_patrol() -> void:
	director.spawn_ambient(EncounterCatalog.hub_ambient(self), patrol_seed)
