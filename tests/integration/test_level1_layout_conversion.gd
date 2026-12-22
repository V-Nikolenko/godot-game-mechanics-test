extends GutTest
## One-time equivalence check of level 1's layout (Phase 15 t20a; epic plan docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md
## §2.21.1 step 3, task plan docs/plans/cmxw5vw4t003zpk2xbly13hr3/3-plan.md). `level_1_layout.tscn` was written by a one-off
## converter from `Level1Director`'s builder; this file proves the layout carries the old level: the same sections, wave triggers
## (in list order, the order `WaveManager` fires them), delays, scenes, spawn points and formations as a multiset, and the same
## events, plus the opening laser wall as a `LASER_WALL` event. **Lives until t21, which deletes it.** Its zero lint errors are
## gated by the existing sweep `test_layout_lint.gd::test_every_layout_lints_with_zero_errors`, not here.
##
## The tables below were frozen from the old builder by the converter (a row: section, wave trigger, delay, scene path, spawn point
## p in view pixels = (640, 360) + 2 x `.at()`, or route point 0 for a rail, formation signature). Two named exceptions: the L2
## pushes (a spawn point that popped in, moved outward along its edge normal by the shortfall) and the twin-pair conversion (the
## old `twin_laser_pair_spawn.tscn` row becomes two `twin_laser_drone.tscn` spawns at the drones' own points, §2.17). No squad id:
## the layout carries none (DECISIONS Phase 15 t7; only a brain reads it, and a route ship's brain is suspended).
##
## Rows 4, 7 and 8 read the live director and `level_1.tscn` in a form that holds before and after t20b (which makes the director
## compile this layout and removes the scene's `LaserWallWave`), so t20b needs no edit here.

const LAYOUT := "res://assault/scenes/levels/edelia/1/level_1_layout.tscn"
const BUDGET := "res://assault/scenes/levels/edelia/1/level_1_budget.tres"
const LEVEL_SCENE := "res://assault/scenes/levels/edelia/1/level_1.tscn"
const DIRECTOR_SCRIPT: GDScript = preload("res://assault/scenes/levels/edelia/1/level_1_director.gd")
const WALL_SCENE := "res://assault/scenes/hazards/laser_ray/laser_wall.tscn"
const TWIN_PAIR := "res://assault/scenes/enemies/twin_laser_drone/twin_laser_pair_spawn.tscn"
const TWIN_DRONE := "res://assault/scenes/enemies/twin_laser_drone/twin_laser_drone.tscn"
const TENDER := "res://assault/scenes/enemies/laser_tender/laser_tender.tscn"
const CARRIER := "res://assault/scenes/enemies/carrier/carrier.tscn"
const OWN_SCENES := [
	"res://assault/scenes/enemies/jamming_structure/jamming_structure.tscn",
	"res://assault/scenes/enemies/space_fortress/space_fortress.tscn",
	"res://assault/scenes/structures/turret_group/presets/assault_pair.tscn",
]
const VIEW_CENTRE := Vector2(640.0, 360.0)
const DESIGN_SCALE := 2.0  # ArenaCamera.WORLD_SCALE: the one design-unit -> view-pixel conversion of an old `.at()`

## compiled spawn name -> [the old row, the pushed point 0]. Lint L2 (`no_pop_in`): the tender's r 40 hull sat 16 px short of the
## top edge's margin at view (40, -40).
const L2_PUSHES := {
	&"planet_approach/W00_2_0s/LaserTender": [[&"planet_approach", 2.0, 0.0, TENDER, Vector2(40.0, -40.0), ""], Vector2(40.0, -56.0)],
}
## [the old row, [new rows], [their compiled spawn names]]: the twin pair (§2.17) as two drone spawns, midpoint -/+ rig_length / 2.
const CONVERSIONS := [
	[[&"deep_space", 29.0, 0.0, TWIN_PAIR, Vector2(140.0, -80.0), ""],
		[[&"deep_space", 29.0, 0.0, TWIN_DRONE, Vector2(-70.0, -80.0), ""], [&"deep_space", 29.0, 0.0, TWIN_DRONE, Vector2(350.0, -80.0), ""]],
		[&"deep_space/W31_29_0s/TwinLaserDroneA", &"deep_space/W31_29_0s/TwinLaserDroneB"]],
]

# ── frozen from the old builder (Level1Director._build_sections() and its schedules) ───────────────────────────────────────
## [name, end_condition, duration, enemies_cleared_timeout, transition_in_duration, background_phase path, [wave triggers in list order]]
const OLD_SECTIONS := [
	[&"deep_space", 0, 30.0, 10.0, 0.0, "res://assault/scenes/levels/edelia/1/phases/phase_deep_space.tres", [0.0, 0.5, 1.0, 1.5, 3.5, 2.0, 3.0, 4.0, 5.0, 6.5, 7.5, 8.0, 9.5, 11.0, 12.5, 13.5, 14.0, 15.5, 16.0, 17.0, 18.5, 19.5, 20.0, 21.0, 22.0, 23.0, 24.0, 25.0, 26.0, 27.0, 28.0, 29.0]],
	[&"asteroid_belt", 0, 30.0, 10.0, 0.0, "res://assault/scenes/levels/edelia/1/phases/phase_asteroid_belt.tres", [0.0, 4.0, 8.0, 12.0, 17.0, 22.0, 27.0]],
	[&"station_assault", 2, 0.0, 240.0, 2.0, "res://assault/scenes/levels/edelia/1/phases/phase_station_assault.tres", [0.0]],
	[&"planet_approach", 0, 110.0, 10.0, 110.0, "res://assault/scenes/levels/edelia/1/phases/phase_planet_approach.tres", [2.0, 5.0, 8.0, 11.0, 13.0, 16.0, 20.0, 24.0, 28.0, 32.0, 35.0, 39.0, 42.0, 44.0, 47.0, 50.0, 53.0, 55.0, 58.0, 62.0, 65.0, 68.0, 72.0, 75.0, 78.0, 80.0, 84.0, 88.0, 92.0, 95.0, 98.0, 102.0, 106.0]],
	[&"cloud_descent", 2, 0.0, 10.0, 2.0, "res://assault/scenes/levels/edelia/1/phases/phase_cloud_descent.tres", [0.0, 2.0, 5.0, 9.0, 11.0, 14.0, 18.0, 22.0, 26.0, 28.0, 32.0, 36.0, 38.0, 42.0, 46.0, 50.0, 53.0, 56.0, 59.0, 62.0, 66.0, 68.0, 72.0, 76.0]],
]
## [section, wave trigger, delay, scene path, spawn point p (view px), formation signature], in the old list order
const OLD_ENTRIES := [
	[&"deep_space", 0.0, 0.0, "res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor.tscn", Vector2(240.0, -480.0), ""],
	[&"deep_space", 0.0, 0.4, "res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor.tscn", Vector2(1040.0, -480.0), ""],
	[&"deep_space", 0.5, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(400.0, -640.0), ""],
	[&"deep_space", 0.5, 0.5, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(880.0, -640.0), ""],
	[&"deep_space", 1.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(120.0, -440.0), ""],
	[&"deep_space", 1.0, 0.2, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(1160.0, -440.0), ""],
	[&"deep_space", 1.5, 0.0, "res://assault/scenes/enemies/razor_drone/razor_drone.tscn", Vector2(320.0, -480.0), ""],
	[&"deep_space", 1.5, 0.35, "res://assault/scenes/enemies/razor_drone/razor_drone.tscn", Vector2(960.0, -480.0), ""],
	[&"deep_space", 3.5, 0.0, "res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn", Vector2(960.0, -640.0), ""],
	[&"deep_space", 2.0, 0.5, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(340.0, -440.0), "VFormation(count=5,spread=40.0,row_gap=12.0,stagger_delay=0.1)"],
	[&"deep_space", 2.0, 0.1, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(200.0, -440.0), ""],
	[&"deep_space", 2.0, 0.1, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(1080.0, -440.0), ""],
	[&"deep_space", 3.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(880.0, -440.0), ""],
	[&"deep_space", 3.0, 0.25, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(1000.0, -440.0), ""],
	[&"deep_space", 3.0, 0.5, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(1120.0, -440.0), ""],
	[&"deep_space", 3.0, 0.0, "res://assault/scenes/structures/turret_group/presets/assault_pair.tscn", Vector2(768.0, -80.0), ""],
	[&"deep_space", 4.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(200.0, -440.0), ""],
	[&"deep_space", 4.0, 0.3, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(1080.0, -440.0), ""],
	[&"deep_space", 4.0, 0.4, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), "ClusterFormation(count=3,radius=30.0,random_seed=42,stagger_delay=0.0)"],
	[&"deep_space", 5.0, 0.5, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1160.0, -440.0), "VFormation(count=3,spread=40.0,row_gap=12.0,stagger_delay=0.1)"],
	[&"deep_space", 5.0, 0.4, "res://assault/scenes/allies/ally_fighter/ally_fighter.tscn", Vector2(280.0, 1160.0), ""],
	[&"deep_space", 6.5, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 300.0), ""],
	[&"deep_space", 6.5, 0.3, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 300.0), ""],
	[&"deep_space", 7.5, 0.0, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(640.0, -440.0), ""],
	[&"deep_space", 8.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1380.0, -440.0), "DiagonalFormation(count=5,step_x=30.0,step_y=35.0,stagger_delay=0.15)"],
	[&"deep_space", 8.0, 0.2, "res://assault/scenes/allies/ally_fighter/ally_fighter.tscn", Vector2(640.0, 1160.0), ""],
	[&"deep_space", 8.0, 0.5, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(360.0, -440.0), ""],
	[&"deep_space", 8.0, 0.7, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(920.0, -440.0), ""],
	[&"deep_space", 9.5, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(440.0, -440.0), ""],
	[&"deep_space", 9.5, 0.2, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), ""],
	[&"deep_space", 9.5, 0.4, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(840.0, -440.0), ""],
	[&"deep_space", 11.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(270.0, -440.0), ""],
	[&"deep_space", 11.0, 0.3, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(1010.0, -440.0), ""],
	[&"deep_space", 11.0, 0.5, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), ""],
	[&"deep_space", 11.0, 1.0, "res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn", Vector2(640.0, -440.0), ""],
	[&"deep_space", 12.5, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), "WedgeFormation(count=3,spread=45.0,row_gap=18.0,stagger_delay=0.1)"],
	[&"deep_space", 13.5, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 420.0), ""],
	[&"deep_space", 14.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-100.0, -440.0), "DiagonalFormation(count=5,step_x=-30.0,step_y=35.0,stagger_delay=0.15)"],
	[&"deep_space", 14.0, 0.5, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(1040.0, -440.0), ""],
	[&"deep_space", 14.0, 0.5, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(240.0, -440.0), ""],
	[&"deep_space", 15.5, 0.0, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(640.0, 1160.0), ""],
	[&"deep_space", 16.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), "LineFormation(count=4,spacing=60.0,axis=0,stagger_delay=0.1)"],
	[&"deep_space", 16.0, 0.0, "res://assault/scenes/enemies/mine_layer/mine_layer.tscn", Vector2(-160.0, 40.0), ""],
	[&"deep_space", 17.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), "ClusterFormation(count=4,radius=40.0,random_seed=42,stagger_delay=0.0)"],
	[&"deep_space", 17.0, 0.4, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 420.0), ""],
	[&"deep_space", 18.5, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 360.0), ""],
	[&"deep_space", 18.5, 0.3, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 360.0), ""],
	[&"deep_space", 19.5, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(1080.0, 1160.0), ""],
	[&"deep_space", 20.0, 0.5, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1160.0, -440.0), ""],
	[&"deep_space", 20.0, 0.5, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(120.0, -440.0), ""],
	[&"deep_space", 20.0, 0.3, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), ""],
	[&"deep_space", 21.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(420.0, -440.0), "ClusterFormation(count=3,radius=35.0,random_seed=42,stagger_delay=0.0)"],
	[&"deep_space", 22.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(520.0, -440.0), ""],
	[&"deep_space", 22.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), ""],
	[&"deep_space", 22.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(760.0, -440.0), ""],
	[&"deep_space", 22.0, 0.2, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(700.0, -440.0), ""],
	[&"deep_space", 22.0, 0.35, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(400.0, -440.0), ""],
	[&"deep_space", 22.0, 0.35, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(880.0, -440.0), ""],
	[&"deep_space", 23.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(280.0, -440.0), ""],
	[&"deep_space", 23.0, 0.15, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(1000.0, -440.0), ""],
	[&"deep_space", 24.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(640.0, -440.0), "WedgeFormation(count=5,spread=38.0,row_gap=14.0,stagger_delay=0.1)"],
	[&"deep_space", 24.0, 0.5, "res://assault/scenes/allies/ally_fighter/ally_fighter.tscn", Vector2(520.0, 1160.0), ""],
	[&"deep_space", 24.0, 0.5, "res://assault/scenes/allies/ally_fighter/ally_fighter.tscn", Vector2(760.0, 1160.0), ""],
	[&"deep_space", 25.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 300.0), ""],
	[&"deep_space", 25.0, 0.4, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 300.0), ""],
	[&"deep_space", 26.0, 0.0, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(130.0, -440.0), ""],
	[&"deep_space", 26.0, 0.0, "res://assault/scenes/enemies/support_ship/support_ship.tscn", Vector2(130.0, -560.0), ""],
	[&"deep_space", 26.0, 0.5, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(1150.0, -440.0), ""],
	[&"deep_space", 26.0, 0.3, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), ""],
	[&"deep_space", 27.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(440.0, -440.0), ""],
	[&"deep_space", 27.0, 0.15, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), ""],
	[&"deep_space", 27.0, 0.3, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(840.0, -440.0), ""],
	[&"deep_space", 28.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(240.0, -440.0), ""],
	[&"deep_space", 28.0, 0.1, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(440.0, -440.0), ""],
	[&"deep_space", 28.0, 0.15, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(540.0, -440.0), ""],
	[&"deep_space", 28.0, 0.25, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), ""],
	[&"deep_space", 28.0, 0.3, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(740.0, -440.0), ""],
	[&"deep_space", 28.0, 0.35, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(840.0, -440.0), ""],
	[&"deep_space", 28.0, 0.45, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(1040.0, -440.0), ""],
	[&"deep_space", 29.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(120.0, -440.0), ""],
	[&"deep_space", 29.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(1160.0, -440.0), ""],
	[&"deep_space", 29.0, 0.3, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(640.0, -440.0), ""],
	[&"deep_space", 29.0, 0.0, "res://assault/scenes/enemies/twin_laser_drone/twin_laser_pair_spawn.tscn", Vector2(140.0, -80.0), ""],
	[&"asteroid_belt", 0.0, 0.0, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(250.0, -440.0), ""],
	[&"asteroid_belt", 0.0, 0.5, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(420.0, -440.0), ""],
	[&"asteroid_belt", 0.0, 1.0, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(330.0, -440.0), ""],
	[&"asteroid_belt", 0.0, 0.3, "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn", Vector2(510.0, -440.0), ""],
	[&"asteroid_belt", 4.0, 0.0, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(810.0, -130.0), ""],
	[&"asteroid_belt", 4.0, 0.4, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(1030.0, -440.0), ""],
	[&"asteroid_belt", 4.0, 0.2, "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn", Vector2(920.0, -440.0), ""],
	[&"asteroid_belt", 4.0, 0.8, "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn", Vector2(1090.0, -440.0), ""],
	[&"asteroid_belt", 8.0, 0.0, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(210.0, -440.0), ""],
	[&"asteroid_belt", 8.0, 0.3, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(640.0, -440.0), ""],
	[&"asteroid_belt", 8.0, 0.6, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(1070.0, -440.0), ""],
	[&"asteroid_belt", 8.0, 0.0, "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn", Vector2(420.0, -440.0), ""],
	[&"asteroid_belt", 8.0, 0.5, "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn", Vector2(860.0, -440.0), ""],
	[&"asteroid_belt", 12.0, 0.0, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(290.0, -440.0), ""],
	[&"asteroid_belt", 12.0, 0.4, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(550.0, -440.0), ""],
	[&"asteroid_belt", 12.0, 0.2, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(810.0, -440.0), ""],
	[&"asteroid_belt", 12.0, 0.6, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(1030.0, -440.0), ""],
	[&"asteroid_belt", 12.0, 1.0, "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn", Vector2(420.0, -440.0), ""],
	[&"asteroid_belt", 12.0, 0.7, "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn", Vector2(710.0, -440.0), ""],
	[&"asteroid_belt", 17.0, 0.0, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(210.0, -440.0), ""],
	[&"asteroid_belt", 17.0, 0.3, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(420.0, -440.0), ""],
	[&"asteroid_belt", 17.0, 0.6, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(640.0, -440.0), ""],
	[&"asteroid_belt", 17.0, 0.9, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(860.0, -440.0), ""],
	[&"asteroid_belt", 17.0, 0.3, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(1070.0, -440.0), ""],
	[&"asteroid_belt", 17.0, 0.5, "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn", Vector2(530.0, -440.0), ""],
	[&"asteroid_belt", 17.0, 1.2, "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn", Vector2(750.0, -440.0), ""],
	[&"asteroid_belt", 22.0, 0.0, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(310.0, -440.0), ""],
	[&"asteroid_belt", 22.0, 0.8, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(530.0, -440.0), ""],
	[&"asteroid_belt", 22.0, 0.4, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(750.0, -440.0), ""],
	[&"asteroid_belt", 22.0, 1.2, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(970.0, -440.0), ""],
	[&"asteroid_belt", 22.0, 0.6, "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn", Vector2(210.0, -440.0), ""],
	[&"asteroid_belt", 22.0, 0.2, "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn", Vector2(1070.0, -440.0), ""],
	[&"asteroid_belt", 22.0, 1.0, "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn", Vector2(640.0, -440.0), ""],
	[&"asteroid_belt", 27.0, 0.0, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(250.0, -440.0), ""],
	[&"asteroid_belt", 27.0, 0.5, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(510.0, -440.0), ""],
	[&"asteroid_belt", 27.0, 0.3, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(770.0, -440.0), ""],
	[&"asteroid_belt", 27.0, 0.8, "res://assault/scenes/hazards/big_asteroid/big_asteroid.tscn", Vector2(1030.0, -440.0), ""],
	[&"asteroid_belt", 27.0, 0.0, "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn", Vector2(380.0, -440.0), ""],
	[&"asteroid_belt", 27.0, 0.7, "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn", Vector2(640.0, -440.0), ""],
	[&"asteroid_belt", 27.0, 1.0, "res://assault/scenes/hazards/small_asteroid/small_asteroid.tscn", Vector2(900.0, -440.0), ""],
	[&"station_assault", 0.0, 0.0, "res://assault/scenes/enemies/space_fortress/space_fortress.tscn", Vector2(640.0, -100.0), ""],
	[&"planet_approach", 2.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(280.0, -440.0), ""],
	[&"planet_approach", 2.0, 0.2, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(1000.0, -440.0), ""],
	[&"planet_approach", 2.0, 0.0, "res://assault/scenes/enemies/laser_tender/laser_tender.tscn", Vector2(40.0, -40.0), ""],
	[&"planet_approach", 5.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(120.0, -440.0), "VFormation(count=3,spread=40.0,row_gap=12.0,stagger_delay=0.1)"],
	[&"planet_approach", 5.0, 0.4, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(960.0, -440.0), ""],
	[&"planet_approach", 8.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), "ClusterFormation(count=3,radius=35.0,random_seed=42,stagger_delay=0.0)"],
	[&"planet_approach", 11.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 300.0), ""],
	[&"planet_approach", 13.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(520.0, -440.0), ""],
	[&"planet_approach", 13.0, 0.25, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(760.0, -440.0), ""],
	[&"planet_approach", 13.0, 0.6, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(640.0, -440.0), ""],
	[&"planet_approach", 16.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(1080.0, -440.0), ""],
	[&"planet_approach", 16.0, 0.4, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(480.0, -440.0), ""],
	[&"planet_approach", 16.0, 0.5, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), ""],
	[&"planet_approach", 16.0, 0.6, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(800.0, -440.0), ""],
	[&"planet_approach", 20.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1160.0, -440.0), "VFormation(count=3,spread=40.0,row_gap=12.0,stagger_delay=0.1)"],
	[&"planet_approach", 20.0, 0.5, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 420.0), ""],
	[&"planet_approach", 24.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), "WedgeFormation(count=4,spread=42.0,row_gap=16.0,stagger_delay=0.1)"],
	[&"planet_approach", 28.0, 0.0, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(640.0, -440.0), ""],
	[&"planet_approach", 28.0, 0.0, "res://assault/scenes/enemies/support_ship/support_ship.tscn", Vector2(640.0, -560.0), ""],
	[&"planet_approach", 28.0, 0.4, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(200.0, -440.0), ""],
	[&"planet_approach", 28.0, 0.4, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(1080.0, -440.0), ""],
	[&"planet_approach", 32.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(200.0, -440.0), ""],
	[&"planet_approach", 32.0, 0.3, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(880.0, -440.0), ""],
	[&"planet_approach", 35.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(450.0, -440.0), ""],
	[&"planet_approach", 35.0, 0.3, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(568.0, -440.0), ""],
	[&"planet_approach", 35.0, 0.6, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(688.0, -440.0), ""],
	[&"planet_approach", 35.0, 0.9, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(808.0, -440.0), ""],
	[&"planet_approach", 35.0, 0.4, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(1000.0, -440.0), ""],
	[&"planet_approach", 35.0, 0.7, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(1120.0, -440.0), ""],
	[&"planet_approach", 39.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 460.0), ""],
	[&"planet_approach", 39.0, 0.4, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 460.0), ""],
	[&"planet_approach", 39.0, 1.0, "res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn", Vector2(640.0, -440.0), ""],
	[&"planet_approach", 42.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(920.0, -440.0), "ClusterFormation(count=3,radius=32.0,random_seed=42,stagger_delay=0.0)"],
	[&"planet_approach", 42.0, 0.0, "res://assault/scenes/enemies/hacker_frigate/hacker_frigate.tscn", Vector2(-160.0, 0.0), ""],
	[&"planet_approach", 44.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(350.0, -440.0), ""],
	[&"planet_approach", 44.0, 0.2, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(930.0, -440.0), ""],
	[&"planet_approach", 44.0, 0.6, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), ""],
	[&"planet_approach", 44.0, 0.8, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(480.0, -440.0), ""],
	[&"planet_approach", 44.0, 0.8, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(800.0, -440.0), ""],
	[&"planet_approach", 47.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 300.0), ""],
	[&"planet_approach", 47.0, 0.0, "res://assault/scenes/enemies/mine_layer/mine_layer.tscn", Vector2(1440.0, 40.0), ""],
	[&"planet_approach", 50.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(640.0, -440.0), "VFormation(count=5,spread=40.0,row_gap=12.0,stagger_delay=0.1)"],
	[&"planet_approach", 50.0, 0.3, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(240.0, -440.0), ""],
	[&"planet_approach", 50.0, 0.3, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(1040.0, -440.0), ""],
	[&"planet_approach", 53.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), "WedgeFormation(count=3,spread=38.0,row_gap=14.0,stagger_delay=0.1)"],
	[&"planet_approach", 55.0, 0.0, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(240.0, 1160.0), ""],
	[&"planet_approach", 55.0, 0.3, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(1040.0, 1160.0), ""],
	[&"planet_approach", 58.0, 0.0, "res://assault/scenes/enemies/bomber/bomber.tscn", Vector2(640.0, -440.0), ""],
	[&"planet_approach", 58.0, 0.4, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(496.0, -440.0), ""],
	[&"planet_approach", 58.0, 0.4, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(784.0, -440.0), ""],
	[&"planet_approach", 58.0, 0.6, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 300.0), ""],
	[&"planet_approach", 58.0, 0.6, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 300.0), ""],
	[&"planet_approach", 62.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(340.0, -440.0), ""],
	[&"planet_approach", 62.0, 0.3, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(940.0, -440.0), ""],
	[&"planet_approach", 62.0, 0.0, "res://assault/scenes/enemies/jamming_structure/jamming_structure.tscn", Vector2(480.0, -80.0), ""],
	[&"planet_approach", 65.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(160.0, -440.0), ""],
	[&"planet_approach", 65.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(1120.0, -440.0), ""],
	[&"planet_approach", 65.0, 0.7, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(640.0, -440.0), ""],
	[&"planet_approach", 65.0, 0.0, "res://assault/scenes/enemies/carrier/carrier.tscn", Vector2(750.0, -160.0), ""],
	[&"planet_approach", 68.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(200.0, -440.0), ""],
	[&"planet_approach", 68.0, 0.15, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(420.0, -440.0), ""],
	[&"planet_approach", 68.0, 0.3, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), ""],
	[&"planet_approach", 68.0, 0.45, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(860.0, -440.0), ""],
	[&"planet_approach", 68.0, 0.6, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(1080.0, -440.0), ""],
	[&"planet_approach", 72.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(200.0, -440.0), "DiagonalFormation(count=3,step_x=35.0,step_y=30.0,stagger_delay=0.15)"],
	[&"planet_approach", 72.0, 0.3, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1080.0, -440.0), "DiagonalFormation(count=3,step_x=-35.0,step_y=30.0,stagger_delay=0.15)"],
	[&"planet_approach", 75.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), "ClusterFormation(count=4,radius=50.0,random_seed=42,stagger_delay=0.0)"],
	[&"planet_approach", 75.0, 0.5, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(120.0, -440.0), ""],
	[&"planet_approach", 75.0, 0.5, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(1160.0, -440.0), ""],
	[&"planet_approach", 78.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 480.0), ""],
	[&"planet_approach", 78.0, 0.3, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 480.0), ""],
	[&"planet_approach", 80.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1390.0, -440.0), "DiagonalFormation(count=5,step_x=-30.0,step_y=35.0,stagger_delay=0.15)"],
	[&"planet_approach", 80.0, 0.4, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(80.0, -440.0), "DiagonalFormation(count=3,step_x=30.0,step_y=35.0,stagger_delay=0.15)"],
	[&"planet_approach", 84.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), "WedgeFormation(count=5,spread=40.0,row_gap=14.0,stagger_delay=0.1)"],
	[&"planet_approach", 84.0, 1.0, "res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn", Vector2(640.0, -440.0), ""],
	[&"planet_approach", 88.0, 0.0, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(100.0, -440.0), ""],
	[&"planet_approach", 88.0, 0.4, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(1180.0, -440.0), ""],
	[&"planet_approach", 88.0, 0.8, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(640.0, -440.0), ""],
	[&"planet_approach", 92.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(-360.0, 460.0), ""],
	[&"planet_approach", 92.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(1640.0, 460.0), ""],
	[&"planet_approach", 95.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(830.0, -440.0), ""],
	[&"planet_approach", 95.0, 0.3, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(712.0, -440.0), ""],
	[&"planet_approach", 95.0, 0.6, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(592.0, -440.0), ""],
	[&"planet_approach", 95.0, 0.9, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(472.0, -440.0), ""],
	[&"planet_approach", 95.0, 1.1, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(340.0, -440.0), ""],
	[&"planet_approach", 95.0, 1.1, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(940.0, -440.0), ""],
	[&"planet_approach", 98.0, 0.0, "res://assault/scenes/enemies/bomber/bomber.tscn", Vector2(640.0, -440.0), ""],
	[&"planet_approach", 98.0, 0.4, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(280.0, -440.0), ""],
	[&"planet_approach", 98.0, 0.4, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1000.0, -440.0), ""],
	[&"planet_approach", 102.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(640.0, -440.0), "WedgeFormation(count=5,spread=36.0,row_gap=14.0,stagger_delay=0.1)"],
	[&"planet_approach", 102.0, 0.3, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(120.0, -440.0), ""],
	[&"planet_approach", 102.0, 0.3, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(1160.0, -440.0), ""],
	[&"planet_approach", 106.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(200.0, -440.0), ""],
	[&"planet_approach", 106.0, 0.15, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(420.0, -440.0), ""],
	[&"planet_approach", 106.0, 0.3, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), ""],
	[&"planet_approach", 106.0, 0.45, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(860.0, -440.0), ""],
	[&"planet_approach", 106.0, 0.6, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(1080.0, -440.0), ""],
	[&"cloud_descent", 0.0, 0.0, "res://assault/scenes/allies/ally_fighter/ally_fighter.tscn", Vector2(640.0, 1360.0), ""],
	[&"cloud_descent", 0.0, 0.2, "res://assault/scenes/allies/ally_fighter/ally_fighter.tscn", Vector2(540.0, 1160.0), ""],
	[&"cloud_descent", 0.0, 0.2, "res://assault/scenes/allies/ally_fighter/ally_fighter.tscn", Vector2(740.0, 1160.0), ""],
	[&"cloud_descent", 0.0, 0.4, "res://assault/scenes/allies/ally_fighter/ally_fighter.tscn", Vector2(440.0, 1360.0), ""],
	[&"cloud_descent", 0.0, 0.4, "res://assault/scenes/allies/ally_fighter/ally_fighter.tscn", Vector2(840.0, 1360.0), ""],
	[&"cloud_descent", 2.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(380.0, -440.0), ""],
	[&"cloud_descent", 2.0, 0.3, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(900.0, -440.0), ""],
	[&"cloud_descent", 5.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 400.0), ""],
	[&"cloud_descent", 5.0, 0.3, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 480.0), ""],
	[&"cloud_descent", 5.0, 0.6, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 560.0), ""],
	[&"cloud_descent", 5.0, 0.9, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(-360.0, 660.0), ""],
	[&"cloud_descent", 9.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), "WedgeFormation(count=3,spread=40.0,row_gap=16.0,stagger_delay=0.1)"],
	[&"cloud_descent", 11.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(120.0, 1160.0), ""],
	[&"cloud_descent", 14.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 400.0), ""],
	[&"cloud_descent", 14.0, 0.3, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 480.0), ""],
	[&"cloud_descent", 14.0, 0.6, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 560.0), ""],
	[&"cloud_descent", 14.0, 0.9, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(1640.0, 660.0), ""],
	[&"cloud_descent", 18.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), "ClusterFormation(count=4,radius=38.0,random_seed=42,stagger_delay=0.0)"],
	[&"cloud_descent", 22.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(340.0, 1160.0), ""],
	[&"cloud_descent", 22.0, 0.2, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(490.0, 1160.0), ""],
	[&"cloud_descent", 22.0, 0.4, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, 1160.0), ""],
	[&"cloud_descent", 22.0, 0.6, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(790.0, 1160.0), ""],
	[&"cloud_descent", 22.0, 0.8, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(940.0, 1160.0), ""],
	[&"cloud_descent", 26.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(120.0, -440.0), ""],
	[&"cloud_descent", 26.0, 0.3, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1160.0, -440.0), ""],
	[&"cloud_descent", 28.0, 0.0, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(280.0, 1160.0), ""],
	[&"cloud_descent", 28.0, 0.4, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(1000.0, 1160.0), ""],
	[&"cloud_descent", 32.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(-360.0, 460.0), ""],
	[&"cloud_descent", 32.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(1640.0, 460.0), ""],
	[&"cloud_descent", 32.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(400.0, -440.0), ""],
	[&"cloud_descent", 32.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(880.0, -440.0), ""],
	[&"cloud_descent", 32.0, 0.5, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), ""],
	[&"cloud_descent", 36.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), "WedgeFormation(count=4,spread=44.0,row_gap=16.0,stagger_delay=0.1)"],
	[&"cloud_descent", 38.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 360.0), ""],
	[&"cloud_descent", 38.0, 0.3, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 360.0), ""],
	[&"cloud_descent", 38.0, 0.6, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(640.0, -440.0), ""],
	[&"cloud_descent", 42.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 360.0), ""],
	[&"cloud_descent", 42.0, 0.4, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 480.0), ""],
	[&"cloud_descent", 42.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 360.0), ""],
	[&"cloud_descent", 42.0, 0.4, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 480.0), ""],
	[&"cloud_descent", 42.0, 0.8, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 600.0), ""],
	[&"cloud_descent", 42.0, 0.8, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 600.0), ""],
	[&"cloud_descent", 46.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(440.0, 1160.0), ""],
	[&"cloud_descent", 46.0, 0.2, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, 1160.0), ""],
	[&"cloud_descent", 46.0, 0.4, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(840.0, 1160.0), ""],
	[&"cloud_descent", 50.0, 0.0, "res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn", Vector2(640.0, -440.0), ""],
	[&"cloud_descent", 50.0, 0.8, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(510.0, -440.0), ""],
	[&"cloud_descent", 50.0, 0.8, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(640.0, -440.0), ""],
	[&"cloud_descent", 50.0, 0.8, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(770.0, -440.0), ""],
	[&"cloud_descent", 50.0, 1.5, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(200.0, -440.0), ""],
	[&"cloud_descent", 50.0, 1.5, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(1080.0, -440.0), ""],
	[&"cloud_descent", 53.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(-360.0, 400.0), ""],
	[&"cloud_descent", 53.0, 0.0, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(1640.0, 400.0), ""],
	[&"cloud_descent", 56.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(380.0, 1160.0), ""],
	[&"cloud_descent", 56.0, 0.2, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(510.0, 1160.0), ""],
	[&"cloud_descent", 56.0, 0.4, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, 1160.0), ""],
	[&"cloud_descent", 56.0, 0.6, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(770.0, 1160.0), ""],
	[&"cloud_descent", 56.0, 0.8, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(900.0, 1160.0), ""],
	[&"cloud_descent", 59.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(640.0, -440.0), "WedgeFormation(count=3,spread=40.0,row_gap=14.0,stagger_delay=0.1)"],
	[&"cloud_descent", 62.0, 0.0, "res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn", Vector2(440.0, -440.0), ""],
	[&"cloud_descent", 62.0, 0.8, "res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn", Vector2(840.0, -440.0), ""],
	[&"cloud_descent", 62.0, 1.2, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(190.0, -440.0), ""],
	[&"cloud_descent", 62.0, 1.2, "res://assault/scenes/enemies/sniper/sniper.tscn", Vector2(1090.0, -440.0), ""],
	[&"cloud_descent", 62.0, 0.5, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), ""],
	[&"cloud_descent", 62.0, 0.7, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(340.0, -440.0), ""],
	[&"cloud_descent", 62.0, 0.7, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(940.0, -440.0), ""],
	[&"cloud_descent", 66.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 440.0), ""],
	[&"cloud_descent", 66.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 440.0), ""],
	[&"cloud_descent", 68.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(440.0, 1160.0), ""],
	[&"cloud_descent", 68.0, 0.3, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(840.0, 1160.0), ""],
	[&"cloud_descent", 72.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 440.0), ""],
	[&"cloud_descent", 72.0, 0.0, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 440.0), ""],
	[&"cloud_descent", 72.0, 0.5, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(640.0, -440.0), "VFormation(count=3,spread=40.0,row_gap=12.0,stagger_delay=0.1)"],
	[&"cloud_descent", 72.0, 0.8, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(-360.0, 560.0), ""],
	[&"cloud_descent", 72.0, 0.8, "res://assault/scenes/enemies/fighter/fighter.tscn", Vector2(1640.0, 560.0), ""],
	[&"cloud_descent", 72.0, 1.2, "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn", Vector2(640.0, 1160.0), ""],
	[&"cloud_descent", 76.0, 0.0, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(280.0, -440.0), ""],
	[&"cloud_descent", 76.0, 0.2, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(460.0, -440.0), ""],
	[&"cloud_descent", 76.0, 0.4, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(640.0, -440.0), ""],
	[&"cloud_descent", 76.0, 0.6, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(820.0, -440.0), ""],
	[&"cloud_descent", 76.0, 0.8, "res://assault/scenes/enemies/swarm_drone/swarm_drone.tscn", Vector2(1000.0, -440.0), ""],
]
## { section: [[time, [column x...]]] }: Level1Director.laser_column_schedule()
const OLD_COLUMNS := {
	&"deep_space": [[6.0, [128, 640, 1152]], [14.0, [384, 896]], [22.0, [256, 640, 1024]]],
	&"planet_approach": [[10.0, [200, 600, 1000]], [25.0, [400, 800]], [38.0, [128, 384, 640, 896, 1152]], [55.0, [300, 700, 1100]], [78.0, [150, 550, 950]], [98.0, [450, 850]]],
	&"cloud_descent": [[8.0, [256, 768]], [18.0, [128, 512, 896]], [34.0, [384, 768, 1152]]],
}
## { section: [[time, the drone's old spawn point in view px]] }: (640, 360) + the director's camera offset (-680, 60) / (680, 60)
const OLD_BONUS_DRONES := {
	&"deep_space": [[15.0, Vector2(-40.0, 420.0)]],
	&"planet_approach": [[40.0, Vector2(1320.0, 420.0)], [90.0, Vector2(-40.0, 420.0)]],
	&"cloud_descent": [[25.0, Vector2(1320.0, 420.0)]],
}
## { section: [[time, challenge_name, duration, clean_bonus, partial_bonus]] }
const OLD_CHALLENGES := {
	&"deep_space": [[10.0, "ASTEROID CORRIDOR", 4.0, 500, 150]],
	&"planet_approach": [[70.0, "BULLET WEAVE", 5.0, 700, 200]],
}
## The position of level_1.tscn's LaserWallWave (the node instancing laser_wall.tscn), anchor WORLD.
const WALL_POSITION := Vector2(0.0, -380.0)


var _layout: AssaultLayout
var _sections: Array[LevelSection] = []
var _events: Dictionary = {}


func before_all() -> void:
	_layout = (load(LAYOUT) as PackedScene).instantiate() as AssaultLayout
	_sections = LayoutCompiler.compile(_layout)
	_events = LayoutCompiler.events(_layout)


func after_all() -> void:
	if is_instance_valid(_layout):
		_layout.free()
	_sections = []
	_events = {}


# ── row 1: the file the lint sweep finds ──────────────────────────────────────────────────────────────────────────────────

func test_the_layout_is_where_the_lint_sweep_finds_it() -> void:
	assert_true(LAYOUT.begins_with("res://assault/") and LAYOUT.ends_with("_layout.tscn"),
			"test_layout_lint.gd's sweep reads every *_layout.tscn under res://assault")
	assert_not_null(_layout, "level_1_layout.tscn instantiates as an AssaultLayout")
	if _layout == null:
		return
	assert_not_null(_layout.budget, "the layout has a budget")
	if _layout.budget != null:
		assert_eq(_layout.budget.resource_path, BUDGET, "the layout lints against level_1_budget.tres")
	var n := 0
	for s in _sections:
		for w in s.waves:
			for e in w.entries:
				if e.motion == SpawnEntryResource.LayoutMotion.ROUTE:
					n += LayoutCompiler.copies(e, 0.0).size()
	assert_gte(n, 250, "the layout holds level 1's route copies (%d)" % n)


# ── row 2: sections ─────────────────────────────────────────────────────────────────────────────────────────────────────────

func test_sections_match_the_old_builder() -> void:
	assert_eq(_sections.size(), OLD_SECTIONS.size(), "section count")
	for i in mini(_sections.size(), OLD_SECTIONS.size()):
		var s := _sections[i]
		var old: Array = OLD_SECTIONS[i]
		assert_eq(s.section_name, old[0], "section %d name" % i)
		assert_eq(int(s.end_condition), int(old[1]), "%s end condition" % old[0])
		assert_almost_eq(s.duration, float(old[2]), 1e-6, "%s duration" % old[0])
		assert_almost_eq(s.enemies_cleared_timeout, float(old[3]), 1e-6, "%s timeout" % old[0])
		assert_almost_eq(s.transition_in_duration, float(old[4]), 1e-6, "%s transition" % old[0])
		var bg := s.background_phase.resource_path if s.background_phase != null else ""
		assert_eq(bg, old[5], "%s background phase" % old[0])
		var triggers: Array = []
		for w in s.waves:
			triggers.append(w.trigger_time)
		assert_eq(triggers, old[6], "%s wave triggers in list order" % old[0])


# ── row 3: entries, as a multiset ───────────────────────────────────────────────────────────────────────────────────────────

func test_entries_match_the_old_builder_as_a_multiset() -> void:
	var compiled := _rows_of(_sections)
	assert_gte(compiled.size(), 280, "compiled entries (%d)" % compiled.size())
	assert_gte(OLD_ENTRIES.size(), 280, "frozen entries (%d)" % OLD_ENTRIES.size())
	_assert_same_multiset(_canon(compiled), _canon(OLD_ENTRIES), "the compiled layout")


func test_a_changed_delay_breaks_the_multiset() -> void:
	var compiled := _rows_of(_sections)
	assert_gt(compiled.size(), 0, "there are compiled entries to mutate")
	if compiled.is_empty():
		return
	var mutated := compiled.duplicate(true)
	var row: Array = mutated[mutated.size() / 2]
	row[2] = float(row[2]) + 0.1
	assert_ne(_canon(mutated), _canon(OLD_ENTRIES), "a delay changed by 0.1 s is caught")
	assert_eq(_canon(compiled), _canon(OLD_ENTRIES), "control: the unmutated rows still match")


# ── row 4: the table is the builder ─────────────────────────────────────────────────────────────────────────────────────────

func test_the_frozen_table_is_the_live_builder() -> void:
	var director: Node = DIRECTOR_SCRIPT.new()
	var live: Array = director.call(&"_build_sections")
	director.free()
	var rows := _rows_of(live)
	assert_gte(rows.size(), 280, "live entries (%d)" % rows.size())
	_assert_same_multiset(_canon(rows), _canon(OLD_ENTRIES), "the live director")


# ── row 5: motion and anchor ────────────────────────────────────────────────────────────────────────────────────────────────

func test_only_the_fortress_turret_group_and_jammer_are_own_and_only_the_carrier_is_world_anchored() -> void:
	var own: Array = []
	var anchored: Array = []
	for s in _sections:
		for w in s.waves:
			for e in w.entries:
				if e.motion == SpawnEntryResource.LayoutMotion.OWN:
					own.append(e.ship_scene.resource_path)
				if e.anchor != AssaultFrame.RouteSpawnAnchor.VIEW_AT_SPAWN:
					anchored.append([e.ship_scene.resource_path, e.anchor])
	own.sort()
	assert_eq(own, OWN_SCENES, "the OWN entries")
	assert_eq(anchored, [[CARRIER, AssaultFrame.RouteSpawnAnchor.WORLD_X_VIEW_Y]], "the one non-VIEW_AT_SPAWN entry")


# ── row 6: the named exceptions ─────────────────────────────────────────────────────────────────────────────────────────────

func test_each_l2_push_moved_point_0_outward_along_its_edge_normal_only() -> void:
	assert_gte(L2_PUSHES.size(), 1, "at least one push is listed")
	var budget: LayoutBudget = load(BUDGET)
	for name: StringName in L2_PUSHES:
		var old_row: Array = L2_PUSHES[name][0]
		var pushed: Vector2 = L2_PUSHES[name][1]
		var old_p: Vector2 = old_row[4]
		var normal := _normal(LayoutTimelineModel.edge_of(old_p))
		var d := pushed - old_p
		var along := d.dot(normal)
		assert_gt(along, 0.0, "%s moved outward" % name)
		assert_almost_eq((d - normal * along).length(), 0.0, 0.01, "%s moved along its edge normal only" % name)
		var scene := load(String(old_row[3])) as PackedScene
		assert_lte(along, LayoutLint.hull_half_extent(scene, normal) + budget.edge_margin,
				"%s moved by at most its hull extent + the margin" % name)
		var e := _entry(name)
		assert_not_null(e, "%s is in the layout" % name)
		if e != null:
			assert_almost_eq(e.route.curve.get_point_position(0).distance_to(pushed), 0.0, 0.01,
					"%s's point 0 is the pushed point" % name)
			assert_eq(e.ship_scene.resource_path, String(old_row[3]), "%s's scene" % name)


func test_the_twin_pair_became_two_named_drones_and_a_beam_cue() -> void:
	assert_eq(CONVERSIONS.size(), 1, "one conversion is listed")
	for conv: Array in CONVERSIONS:
		var rows: Array = conv[1]
		var names: Array = conv[2]
		var entries: Array = []
		for k in names.size():
			var e := _entry(names[k])
			assert_not_null(e, "%s is in the layout" % names[k])
			if e == null:
				return
			entries.append(e)
			assert_eq(e.ship_scene.resource_path, String(rows[k][3]), "%s's scene" % names[k])
			assert_almost_eq(e.route.curve.get_point_position(0).distance_to(rows[k][4]), 0.0, 0.01, "%s's point 0" % names[k])
		var a: SpawnEntryResource = entries[0]
		var beam_on: Array = []
		for cue in a.route.cues:
			if cue.action == &"beam_on":
				beam_on.append(cue)
		assert_eq(beam_on.size(), 1, "drone A carries one beam_on cue")
		if beam_on.size() == 1:
			assert_eq(StringName((beam_on[0] as RouteCue).params.get("partner", &"")), StringName(names[1]),
					"beam_on names drone B's full compiled name")


# ── row 7: events ───────────────────────────────────────────────────────────────────────────────────────────────────────────

func test_laser_columns_match_the_old_schedule() -> void:
	var compiled := _event_rows(LayoutEvent.LayoutEventKind.LASER_COLUMNS,
			func(r: Dictionary) -> Array: return [float(r["time"]), _ints(r["columns"])])
	var frozen: Dictionary = {}
	var n := 0
	for sname: StringName in OLD_COLUMNS:
		var rows: Array = []
		for r: Array in OLD_COLUMNS[sname]:
			rows.append([float(r[0]), _ints(r[1])])
			n += 1
		frozen[sname] = rows
	assert_gte(n, 12, "level 1's column rows")
	assert_eq(str(compiled), str(frozen), "the compiled columns equal the frozen schedule")
	var live: Dictionary = {}
	var data: Dictionary = DIRECTOR_SCRIPT.laser_column_schedule()
	for sname: StringName in data:
		var rows: Array = []
		for r: Dictionary in data[sname]:
			rows.append([float(r["time"]), _ints(r["columns"])])
		if not rows.is_empty():
			live[sname] = rows
	assert_eq(str(compiled), str(live), "the compiled columns equal the live Level1Director.laser_column_schedule()")


func test_bonus_drones_and_skill_challenges_match_the_old_schedules() -> void:
	var drones := _event_rows(LayoutEvent.LayoutEventKind.BONUS_DRONE,
			func(r: Dictionary) -> Array: return [float(r["time"]), _snap(r["position"])])
	var challenges := _event_rows(LayoutEvent.LayoutEventKind.SKILL_CHALLENGE, func(r: Dictionary) -> Array:
		var c: SkillChallengeResource = r["challenge"]
		return [float(r["time"]), c.challenge_name, c.duration, c.clean_bonus, c.partial_bonus] if c != null else [float(r["time"])])
	var frozen_drones: Dictionary = {}
	var frozen_challenges: Dictionary = {}
	var n_drones := 0
	var n_challenges := 0
	for sname: StringName in OLD_BONUS_DRONES:
		var rows: Array = []
		for r: Array in OLD_BONUS_DRONES[sname]:
			rows.append([float(r[0]), _snap(r[1])])
			n_drones += 1
		if not rows.is_empty():
			frozen_drones[sname] = rows
	for sname: StringName in OLD_CHALLENGES:
		var rows: Array = []
		for r: Array in OLD_CHALLENGES[sname]:
			rows.append([float(r[0]), r[1], float(r[2]), int(r[3]), int(r[4])])
			n_challenges += 1
		if not rows.is_empty():
			frozen_challenges[sname] = rows
	assert_eq(n_drones, 4, "level 1 schedules four bonus drones")
	assert_eq(n_challenges, 2, "level 1 schedules two skill challenges")
	assert_eq(str(drones), str(frozen_drones), "bonus drones (time, view point)")
	assert_eq(str(challenges), str(frozen_challenges), "skill challenges (time, name, duration, bonuses)")
	# Their times are still the live director's (time only: it holds when t20b makes the schedules read these events).
	var director: Node = DIRECTOR_SCRIPT.new()
	var schedules: Dictionary = director.call(&"_build_schedules")
	var times: Dictionary = {}
	for sname: StringName in schedules:
		for r: Dictionary in schedules[sname]:
			times["%s@%.3f" % [sname, float(r["time"])]] = true
	schedules = {}
	director.free()
	for table: Dictionary in [OLD_BONUS_DRONES, OLD_CHALLENGES]:
		for sname: StringName in table:
			for r: Array in table[sname]:
				assert_true(times.has("%s@%.3f" % [sname, float(r[0])]), "%s %.1f s is a live schedule time" % [sname, float(r[0])])


func test_one_laser_wall_event_opens_deep_space() -> void:
	var walls: Array = []
	for sname: StringName in _events:
		for r: Dictionary in _events[sname]:
			if int(r["kind"]) == LayoutEvent.LayoutEventKind.LASER_WALL:
				walls.append([sname, r])
	assert_eq(walls.size(), 1, "exactly one LASER_WALL event")
	if walls.size() != 1:
		return
	var r: Dictionary = walls[0][1]
	assert_eq(walls[0][0], &"deep_space", "the wall is in deep_space")
	assert_almost_eq(float(r["time"]), 0.0, 1e-6, "at section time 0.0")
	assert_not_null(r["scene"], "the event names its scene")
	if r["scene"] != null:
		assert_eq((r["scene"] as PackedScene).resource_path, WALL_SCENE, "the wall scene")
	assert_almost_eq((r["position"] as Vector2).distance_to(WALL_POSITION), 0.0, 0.01, "at the wall's level_1.tscn position")


# ── row 8: the wall's source ────────────────────────────────────────────────────────────────────────────────────────────────

## Keyed on the scene a node instances, never its name. Before t20b `level_1.tscn` still places the wall: its position is the
## event's. After t20b removed that node the layout's event is the one wall.
func test_the_wall_event_sits_where_level_1_places_the_wall() -> void:
	var st := (load(LEVEL_SCENE) as PackedScene).get_state()
	var positions: Array = []
	for i in st.get_node_count():
		var inst := st.get_node_instance(i)
		if inst == null or inst.resource_path != WALL_SCENE:
			continue
		var pos := Vector2.ZERO
		for k in st.get_node_property_count(i):
			if st.get_node_property_name(i, k) == &"position":
				pos = st.get_node_property_value(i, k)
		positions.append(pos)
	assert_lte(positions.size(), 1, "level_1.tscn places at most one laser wall")
	if positions.size() == 1:
		assert_almost_eq((positions[0] as Vector2).distance_to(WALL_POSITION), 0.0, 0.01,
				"the wall node of level_1.tscn is at the event's position")
	else:
		var n := 0
		for sname: StringName in _events:
			for r: Dictionary in _events[sname]:
				if int(r["kind"]) == LayoutEvent.LayoutEventKind.LASER_WALL:
					n += 1
		assert_eq(n, 1, "with no wall node in level_1.tscn the layout's LASER_WALL event is the one wall")


# ── helpers ─────────────────────────────────────────────────────────────────────────────────────────────────────────────────

## One row per entry of `sections`: [section, trigger, delay, scene path, p, formation signature]; p = route point 0 when the entry
## has a route, else (640, 360) + 2 x `base_offset` (an old templated `.at()` line).
func _rows_of(sections: Array) -> Array:
	var out: Array = []
	for s: LevelSection in sections:
		for w: WaveResource in s.waves:
			for e: SpawnEntryResource in w.entries:
				var p := VIEW_CENTRE + e.base_offset * DESIGN_SCALE
				if e.route != null and e.route.curve != null and e.route.curve.point_count > 0:
					p = e.route.curve.get_point_position(0)
				var path := e.ship_scene.resource_path if e.ship_scene != null else ""
				out.append([s.section_name, w.trigger_time, e.spawn_delay, path, p, _formation_signature(e.formation)])
	return out


## The rows with every CONVERSIONS / L2_PUSHES old row replaced by its new row(s), as sorted keys.
func _canon(rows: Array) -> Array:
	var swap: Dictionary = {}
	for conv: Array in CONVERSIONS:
		swap[_key(conv[0])] = conv[1]
	for name: StringName in L2_PUSHES:
		var old_row: Array = L2_PUSHES[name][0]
		var new_row: Array = old_row.duplicate()
		new_row[4] = L2_PUSHES[name][1]
		swap[_key(old_row)] = [new_row]
	var out: Array = []
	for row: Array in rows:
		var k := _key(row)
		if swap.has(k):
			for r: Array in swap[k]:
				out.append(_key(r))
		else:
			out.append(k)
	out.sort()
	return out


func _key(row: Array) -> String:
	var p: Vector2 = _snap(row[4])
	return "%s|%.3f|%.3f|%s|%.2f,%.2f|%s" % [row[0], float(row[1]), float(row[2]), row[3], p.x, p.y, row[5]]


## `p` rounded to 0.01 px, with no negative zero.
func _snap(p: Vector2) -> Vector2:
	var q := p.snapped(Vector2(0.01, 0.01))
	return Vector2(0.0 if absf(q.x) < 0.005 else q.x, 0.0 if absf(q.y) < 0.005 else q.y)


func _assert_same_multiset(got: Array, want: Array, what: String) -> void:
	if got == want:
		assert_eq(got.size(), want.size(), "%s: %d entries match the frozen table" % [what, got.size()])
		return
	var left: Dictionary = {}
	for k: String in want:
		left[k] = int(left.get(k, 0)) + 1
	var extra: Array = []
	for k: String in got:
		if int(left.get(k, 0)) > 0:
			left[k] = int(left[k]) - 1
		else:
			extra.append(k)
	var missing: Array = []
	for k: String in left:
		for i in int(left[k]):
			missing.append(k)
	fail_test("%s: %d entries not in the frozen table (first: %s); %d frozen entries missing (first: %s)" % [what, extra.size(),
			extra[0] if not extra.is_empty() else "-", missing.size(), missing[0] if not missing.is_empty() else "-"])


## Class name + every stored script property in declaration order, e.g. "VFormation(count=5,spread=40.0,…)"; "" for none (the
## converter wrote the table with the same string).
func _formation_signature(f: FormationResource) -> String:
	if f == null:
		return ""
	var parts := PackedStringArray()
	for prop: Dictionary in f.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(prop["usage"]) & PROPERTY_USAGE_STORAGE:
			parts.append("%s=%s" % [prop["name"], str(f.get(prop["name"]))])
	return "%s(%s)" % [(f.get_script() as Script).get_global_name(), ",".join(parts)]


## The compiled entry named `name` (its `spawn_name`), or null.
func _entry(name: StringName) -> SpawnEntryResource:
	for s in _sections:
		for w in s.waves:
			for e in w.entries:
				if e.spawn_name == name:
					return e
	return null


## `{ section: [row(event) for every compiled event of `kind`] }`, sections with none left out.
func _event_rows(kind: int, row: Callable) -> Dictionary:
	var out: Dictionary = {}
	for sname: StringName in _events:
		var rows: Array = []
		for r: Dictionary in _events[sname]:
			if int(r["kind"]) == kind:
				rows.append(row.call(r))
		if not rows.is_empty():
			out[sname] = rows
	return out


func _ints(a: Array) -> Array:
	var out: Array = []
	for x in a:
		out.append(int(x))
	return out


func _normal(edge: StringName) -> Vector2:
	match edge:
		&"left":
			return Vector2.LEFT
		&"right":
			return Vector2.RIGHT
		&"bottom":
			return Vector2.DOWN
	return Vector2.UP
