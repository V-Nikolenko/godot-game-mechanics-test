## The registry of fairness inequalities every difficulty must keep (Phase 16, epic plan
## docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md §2.3 "Fairness inequalities").
##
## A field that appears in an existing config inequality (a dodge, fairness or design bound an earlier phase asserted on shipped
## values) is either untagged or gets a DIFFICULTY_FLOORS / DIFFICULTY_CEILINGS entry that keeps the inequality at all four levels.
## Every such kept inequality over a tagged field is registered here, also one that holds unfloored with a wide margin. t3 created
## the registry empty; t4-t8 append their rules; t13 spawns each rule's scene at every level in its mask and fails on any message.
##
## A rule is a Dictionary:
##   name:   String, the rule name its design section fixes (e.g. "ram_post_freeze")
##   scene:  String, the res:// path of the scene t13 builds (an enemy, or the scene that carries the weapon object)
##   levels: int, a difficulty mask (bit = EnemyDifficulty.bit(level); EnemyDifficulty.MASK_ALL = all four). A bound that binds only
##           on Assault route ships (always Normal) is registered with EnemyDifficulty.bit(EnemyDifficulty.Level.NORMAL) only.
##   check:  Callable to a STATIC method of this script (never a lambda) taking the built entity, or the built weapon object, and
##           returning "" when the inequality holds, else a message with the numbers. Inside rules(), a bare static method name is
##           such a Callable: `"check": _check_ram_post_freeze`.
##   reason: String, why the rule exists (the inequality, and the earlier test that states it).
##
## To add one: write `static func _check_<name>(entity: Object) -> String`, then append its Dictionary in rules().
##
## No class_name: test-only, preload it. Pinned by tests/integration/test_difficulty_seam.gd (empty list, evaluate()).
extends RefCounted


## Every registered rule (t4 added the first two, t5 the Ram's four and the Sniper's one, t6 the corvette's, the Mine Layer's and
## the Hacker's, t7 the two rocket rules, t8 the Dreadnought's two, the Fortress's two and the Heavy Gunship's two;
## Phase 18 t6 the Carrier's side beam, t10 its ram; Phase 20 t7 the beam's warning, t9 the Gunship's broadside wall).
static func rules() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({
		"name": "fighter_cover_budget",
		"scene": "res://assault/scenes/enemies/fighter/fighter.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_fighter_cover_budget,
		"reason": "COVER needs the budget to cover the straight trip to the pass and the hold: cover_min_budget >= cover_pass_reserve + cover_hold (test_fighter.gd:1490). cover_hold is a decision field.",
	})
	out.append({
		"name": "gatling_assault_deferral",
		"scene": "res://assault/scenes/enemies/gatling_interceptor/gatling_interceptor.tscn",
		"levels": EnemyDifficulty.bit(EnemyDifficulty.Level.NORMAL),
		"check": _check_gatling_assault_deferral,
		"reason": "Assault deferral bound (test_gatling_interceptor.gd:548): spin_up_seconds + sync_wait_max + stream_rounds_max x stream_interval <= 2.08. NORMAL only: an Assault Gatling in a level is a route ship (always Normal); the only brain-driven Assault Gatlings are escorts of the unplaced Dreadnought, and a longer Easy window only defers the other attackers longer, which is safe (the Ram's ram_assault_deferral reasoning).",
	})
	out.append({
		"name": "ram_worst_case",
		"scene": "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_ram_worst_case,
		"reason": "The designed worst case fits the charge: engage_range + lead_max x 420 + overshoot <= charge_speed x charge_max_time (test_ram_corvette.gd:718). lead_max stays untagged.",
	})
	out.append({
		"name": "ram_post_freeze",
		"scene": "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_ram_post_freeze,
		"reason": "The dodge window after the aim freezes: wind_up_seconds x (1 - windup_track_fraction) >= 0.25 s. wind_up_seconds is a telegraph field, floored at 0.625; windup_track_fraction stays untagged.",
	})
	out.append({
		"name": "ram_hard_brake",
		"scene": "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_ram_hard_brake,
		"reason": "The hard brake takes a full-speed charge down to a crawl inside the line-up: (max(charge_speed, exposed_charge_speed) - 30) / braking <= line_up_cap (test_ram_corvette.gd:721). line_up_cap is a decision field, floored at 0.42.",
	})
	out.append({
		"name": "ram_assault_deferral",
		"scene": "res://assault/scenes/enemies/ram_corvette/ram_corvette.tscn",
		"levels": EnemyDifficulty.bit(EnemyDifficulty.Level.NORMAL),
		"check": _check_ram_assault_deferral,
		"reason": "Assault deferral bound (test_ram_corvette.gd:716): wind_up_seconds + charge_max_time <= 2.1. NORMAL only: an Assault Ram is a route ship (always Normal), and a longer Easy wind-up only defers the other attackers longer, which is safe.",
	})
	out.append({
		"name": "sniper_rail_pool",
		"scene": "res://assault/scenes/enemies/sniper/sniper.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_sniper_rail_pool,
		"reason": "The rail pool covers a round's whole life at the AI cadence: RailPool.pool_size >= EnemyRounds.pool_size_for(1, round life, aim_seconds + lock_seconds) (test_sniper.gd:66). aim_seconds is a telegraph field.",
	})
	out.append({
		"name": "corvette_assault_deferral",
		"scene": "res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn",
		"levels": EnemyDifficulty.bit(EnemyDifficulty.Level.NORMAL),
		"check": _check_corvette_assault_deferral,
		"reason": "Assault deferral bound (test_missile_corvette.gd:765): attack_window() = salvo_telegraph + (max salvo count - 1) x salvo_gap <= 1.14. NORMAL only: an Assault corvette is a route ship (always Normal), and a longer Easy window only defers the other attackers longer, which is safe.",
	})
	out.append({
		"name": "mine_layer_lead_cycle",
		"scene": "res://assault/scenes/enemies/mine_layer/mine_layer.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_mine_layer_lead_cycle,
		"reason": "lose_radius clears the lead form's farthest point against a 220 px/s player, whose lead time is capped by lead_horizon (test_mine_layer.gd:1196), so the layer's own pass never sends it home. lead_horizon is a lead field.",
	})
	out.append({
		"name": "hacker_assault_one_pulse",
		"scene": "res://assault/scenes/enemies/hacker_frigate/hacker_frigate.tscn",
		"levels": EnemyDifficulty.bit(EnemyDifficulty.Level.NORMAL),
		"check": _check_hacker_assault_one_pulse,
		"reason": "The earliest second Assault TELEGRAPH is past the budget: first_pulse_delay + pulse_telegraph + pulse_seconds + pulse_period_min > engage_seconds (test_hijack_pulse.gd:339). NORMAL only: an Assault Hacker is a route ship (always Normal), and assault_pulses_per_life caps a brain-driven one at any level.",
	})
	out.append({
		"name": "pursuit_turn_radius",
		"scene": "res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_pursuit_turn_radius,
		"reason": "A PURSUIT rocket stays dodgeable: cruise_speed / turn_rate >= 250 px (test_enemy_rockets.gd:310). turn_rate is a guidance field, ceilinged at 1.76.",
	})
	out.append({
		"name": "rocket_launcher_speed",
		"scene": "res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_rocket_launcher_speed,
		"reason": "A corvette never catches or out-accelerates its own rocket: cruise_speed >= 1.1 x max_speed and launch_speed > acceleration x boost_seconds (test_enemy_rockets.gd:307-308). Every field is untagged today: a guard.",
	})
	out.append({
		"name": "dreadnought_broadside_cooldown",
		"scene": "res://assault/scenes/enemies/dreadnought/dreadnought.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_dreadnought_broadside_cooldown,
		"reason": "The broadside cooldown is only written upward: broadside_cooldown_seconds >= the built HEAVY_CANNON mounts' cooldown_seconds (test_dreadnought_weapons.gd:491). Both sides are cooldown fields.",
	})
	out.append({
		"name": "dreadnought_ram_lane",
		"scene": "res://assault/scenes/enemies/dreadnought/dreadnought.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_dreadnought_ram_lane,
		"reason": "The frozen ram lane leaves time to step out: ram_wind_up_seconds x (1 - ram_track_fraction) >= (104 + player hurt radius) / cruise + 0.25 for both player ships (test_dreadnought_ram.gd:518). ram_wind_up_seconds is a telegraph field, floored at 1.0; ram_track_fraction stays untagged.",
	})
	out.append({
		"name": "fortress_ring_fits_period",
		"scene": "res://assault/scenes/enemies/space_fortress/space_fortress.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_fortress_ring_fits_period,
		"reason": "The ring refuses start() while it warns or expands and the brain's countdown re-arms anyway: ring_period and critical_ring_period >= telegraph_seconds + max_radius / ring_speed + 1/60. Both are cooldown fields; critical_ring_period is floored at 3.2.",
	})
	out.append({
		"name": "fortress_spoke_fits_period",
		"scene": "res://assault/scenes/enemies/space_fortress/space_fortress.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_fortress_spoke_fits_period,
		"reason": "A spoke refuses start() while it warns or is lit: spoke_period and critical_spoke_period >= telegraph_seconds + commit_seconds + active_seconds + 1/60. Both are cooldown fields.",
	})
	out.append({
		"name": "heavy_gunship_emergency_boost",
		"scene": "res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_heavy_gunship_emergency_boost,
		"reason": "One emergency boost ends before the next is due: emergency_boost_seconds <= emergency_period (test_heavy_gunship.gd:296). emergency_period is a cooldown field.",
	})
	out.append({
		"name": "heavy_gunship_break_window",
		"scene": "res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_heavy_gunship_break_window,
		"reason": "A break-away never defers DISENGAGE past the attack window: break_seconds <= brain.attack_window() (test_heavy_gunship.gd:293). The window is the built cannon mount's, whose charge is a telegraph field.",
	})
	out.append({
		"name": "broadside_wall_leave",
		"scene": "res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_broadside_wall_leave,
		"reason": "The broadside wall can be left while it still warns: charge_seconds >= 0.25 s + (half the wall + the round's half extent + the larger player hurt radius) / the slower player's cruise, about 0.475 s (test_turret_mount_variants.gd _leave_seconds()). charge_seconds is a telegraph field, floored at 0.5.",
	})
	out.append({
		"name": "carrier_side_beam_fits_period",
		"scene": "res://assault/scenes/enemies/carrier/carrier.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_carrier_side_beam_fits_period,
		"reason": "A side beam refuses start() while it warns or is lit: side_beam_period >= side_beam_telegraph + commit_seconds + active_seconds + 1/60 (3.72 s at Normal, 4.08 s at Easy). side_beam_period is a cooldown field, floored at 4.0; side_beam_telegraph a telegraph field.",
	})
	out.append({
		"name": "carrier_side_beam_leave",
		"scene": "res://assault/scenes/enemies/carrier/carrier.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_carrier_side_beam_leave,
		"reason": "The beam's warning leaves time to step off its line: side_beam_telegraph >= 0.25 s + (beam half width + the larger player hurt radius) / the slower player's cruise, about 0.34 s. side_beam_telegraph is a telegraph field, floored at 1.0.",
	})
	out.append({
		"name": "carrier_ram_lane",
		"scene": "res://assault/scenes/enemies/carrier/carrier.tscn",
		"levels": EnemyDifficulty.MASK_ALL,
		"check": _check_carrier_ram_lane,
		"reason": "The frozen ram lane leaves time to step out: ram_wind_up_seconds x (1 - ram_track_fraction) >= (88 + player hurt radius) / cruise + 0.25 for both player ships (test_carrier_ram.gd). ram_wind_up_seconds is a telegraph field, floored at 1.0; ram_track_fraction stays untagged.",
	})
	return out


## The rocket rules build theirs through `MissileCorvette.fire()`, so it carries the corvette's difficulty; `emit()` hands it back.
static func _check_pursuit_turn_radius(entity: Object) -> String:
	var corvette := entity as MissileCorvette
	if corvette == null:
		return "the entity is not a MissileCorvette"
	var rocket := corvette.fire(EnemyRocket.Kind.PURSUIT, corvette.global_position + Vector2(0.0, 400.0))
	if rocket == null:
		return "the corvette could not fire a PURSUIT rocket"
	var cruise := rocket.cruise_speed
	var turn := rocket.turn_rate
	rocket.expired.emit()
	if turn > 0.0 and cruise / turn >= 250.0 - 1e-3:
		return ""
	return "PURSUIT turn radius %.0f / %.3f is under 250 px" % [cruise, turn]


static func _check_rocket_launcher_speed(entity: Object) -> String:
	var corvette := entity as MissileCorvette
	if corvette == null or corvette.config == null:
		return "the entity is not a configured MissileCorvette"
	var cfg := corvette.config
	for kind: EnemyRocket.Kind in [EnemyRocket.Kind.DUMB, EnemyRocket.Kind.PURSUIT, EnemyRocket.Kind.CLUSTER, EnemyRocket.Kind.WARHEAD]:
		var rocket := corvette.fire(kind, corvette.global_position + Vector2(0.0, 400.0))
		if rocket == null:
			return "the corvette could not fire a kind %d rocket" % kind
		var cruise := rocket.cruise_speed
		var launch := rocket.launch_speed
		var boost := rocket.boost_seconds
		rocket.expired.emit()
		if cruise < 1.1 * cfg.max_speed:
			return "kind %d: cruise_speed %.0f is under 1.1 x max_speed %.0f" % [kind, cruise, cfg.max_speed]
		if launch <= cfg.acceleration * boost:
			return "kind %d: launch_speed %.0f does not clear acceleration %.0f x boost_seconds %.3f" % [kind, launch, cfg.acceleration, boost]
	return ""


static func _check_corvette_assault_deferral(entity: Object) -> String:
	var brain := (entity as Node).get_node_or_null(^"Brain") as MissileCorvetteBrain
	if brain == null or brain.config == null:
		return "no configured MissileCorvetteBrain on the entity"
	var window := brain.attack_window()
	if window <= 1.14 + 1e-6:
		return ""
	return "attack_window() %.3f s exceeds the 1.14 s deferral bound" % window


static func _check_mine_layer_lead_cycle(entity: Object) -> String:
	var cfg := entity.get(&"config") as MineLayerConfig
	if cfg == null:
		return "no MineLayerConfig on the entity"
	var lead: float = minf(cfg.pass_length * 0.5 / cfg.lay_speed + cfg.mine_arm_delay, cfg.lead_horizon)
	var ahead: float = 220.0 * (cfg.run_in / cfg.lay_speed + lead) + cfg.ahead_distance + cfg.min_pass_separation + MineLayerBrain.SPREAD_EXTRA
	var farthest: float = Vector2(ahead, cfg.pass_length * 0.5 + cfg.run_in).length()
	if cfg.lose_radius > farthest:
		return ""
	return "lose_radius %.1f px does not clear the lead form's farthest point %.1f px" % [cfg.lose_radius, farthest]


static func _check_hacker_assault_one_pulse(entity: Object) -> String:
	var cfg := entity.get(&"config") as HackerFrigateConfig
	if cfg == null:
		return "no HackerFrigateConfig on the entity"
	var second: float = cfg.first_pulse_delay + cfg.pulse_telegraph + cfg.pulse_seconds + cfg.pulse_period_min
	if second > cfg.engage_seconds:
		return ""
	return "a second TELEGRAPH at %.3f s fits engage_seconds %.3f" % [second, cfg.engage_seconds]


static func _check_ram_worst_case(entity: Object) -> String:
	var cfg := entity.get(&"config") as RamCorvetteConfig
	if cfg == null:
		return "no RamCorvetteConfig on the entity"
	var need: float = cfg.engage_range + cfg.lead_max * 420.0 + cfg.overshoot
	var reach: float = cfg.charge_speed * cfg.charge_max_time
	if need <= reach:
		return ""
	return "engage_range %.0f + lead_max %.3f x 420 + overshoot %.0f = %.1f px exceeds charge_speed x charge_max_time = %.1f" % [cfg.engage_range, cfg.lead_max, cfg.overshoot, need, reach]


static func _check_ram_post_freeze(entity: Object) -> String:
	var cfg := entity.get(&"config") as RamCorvetteConfig
	if cfg == null:
		return "no RamCorvetteConfig on the entity"
	var window: float = cfg.wind_up_seconds * (1.0 - cfg.windup_track_fraction)
	if window >= 0.25 - 1e-6:
		return ""
	return "wind_up_seconds %.3f x (1 - windup_track_fraction %.3f) = %.3f s is under 0.25 s" % [cfg.wind_up_seconds, cfg.windup_track_fraction, window]


static func _check_ram_hard_brake(entity: Object) -> String:
	var cfg := entity.get(&"config") as RamCorvetteConfig
	if cfg == null:
		return "no RamCorvetteConfig on the entity"
	var stop: float = (maxf(cfg.charge_speed, cfg.exposed_charge_speed) - 30.0) / cfg.braking
	if stop <= cfg.line_up_cap + 1e-6:
		return ""
	return "braking a charge takes %.3f s, over line_up_cap %.3f" % [stop, cfg.line_up_cap]


static func _check_ram_assault_deferral(entity: Object) -> String:
	var cfg := entity.get(&"config") as RamCorvetteConfig
	if cfg == null:
		return "no RamCorvetteConfig on the entity"
	var span: float = cfg.wind_up_seconds + cfg.charge_max_time
	if span <= 2.1 + 1e-6:
		return ""
	return "wind_up_seconds %.3f + charge_max_time %.3f = %.3f s exceeds the 2.1 s deferral bound" % [cfg.wind_up_seconds, cfg.charge_max_time, span]


static func _check_sniper_rail_pool(entity: Object) -> String:
	var cfg := entity.get(&"config") as SniperConfig
	var pool := (entity as Node).get_node_or_null(^"RailPool") as BulletPool
	if cfg == null or pool == null:
		return "no SniperConfig or RailPool on the entity"
	var round_ := EnemyRounds.RAIL.instantiate()
	var lifetime := round_.get_node("ProjectileLifetime") as ProjectileLifetime
	# A round lives until it has flown `max_distance`, or `max_time` if that is sooner.
	var life: float = minf(lifetime.max_time, lifetime.max_distance / cfg.rail_speed)
	round_.free()
	var need: int = EnemyRounds.pool_size_for(1, life, cfg.aim_seconds + cfg.lock_seconds)
	if pool.pool_size >= need:
		return ""
	return "RailPool holds %d, a %.3f s round every %.3f s needs %d" % [pool.pool_size, life, cfg.aim_seconds + cfg.lock_seconds, need]


static func _check_fighter_cover_budget(entity: Object) -> String:
	var cfg := entity.get(&"config") as FighterConfig
	if cfg == null:
		return "no FighterConfig on the entity"
	var need: float = cfg.cover_pass_reserve + cfg.cover_hold
	if cfg.cover_min_budget >= need:
		return ""
	return "cover_min_budget %.3f < cover_pass_reserve %.3f + cover_hold %.3f = %.3f" % [cfg.cover_min_budget, cfg.cover_pass_reserve, cfg.cover_hold, need]


static func _check_gatling_assault_deferral(entity: Object) -> String:
	var cfg := entity.get(&"config") as GatlingInterceptorConfig
	if cfg == null:
		return "no GatlingInterceptorConfig on the entity"
	var window: float = cfg.spin_up_seconds + cfg.sync_wait_max + cfg.stream_rounds_max * cfg.stream_interval
	if window <= 2.08 + 1e-6:
		return ""
	return "spin_up_seconds %.3f + sync_wait_max %.3f + %d x stream_interval %.3f = %.3f s exceeds the 2.08 s deferral bound" % [cfg.spin_up_seconds, cfg.sync_wait_max, cfg.stream_rounds_max, cfg.stream_interval, window]


static func _check_dreadnought_broadside_cooldown(entity: Object) -> String:
	var ship := entity as Dreadnought
	if ship == null or ship.config == null:
		return "the entity is not a configured Dreadnought"
	var mounts := 0
	for id: StringName in [&"broadside_port", &"broadside_starboard"]:
		for mount: TurretMount in ship.modular_hull().mounts_of(id):
			mounts += 1
			if ship.config.broadside_cooldown_seconds < mount.cooldown_seconds - 1e-6:
				return "broadside_cooldown_seconds %.3f is under the %s mount's cooldown %.3f" % [ship.config.broadside_cooldown_seconds, id, mount.cooldown_seconds]
	return "" if mounts > 0 else "no broadside mount was built"


static func _check_dreadnought_ram_lane(entity: Object) -> String:
	var ship := entity as Dreadnought
	if ship == null or ship.config == null:
		return "the entity is not a configured Dreadnought"
	return _lane_error(ship, ship.config.ram_wind_up_seconds * (1.0 - ship.config.ram_track_fraction))


static func _check_carrier_ram_lane(entity: Object) -> String:
	var ship := entity as Carrier
	if ship == null or ship.config == null:
		return "the entity is not a configured Carrier"
	return _lane_error(ship, ship.config.ram_wind_up_seconds * (1.0 - ship.config.ram_track_fraction))


## A ram lane as wide as [param ship]'s hull, frozen for [param window] s: both player ships must get from its middle to clear of it, 0.25 s of reaction included.
static func _lane_error(ship: Node, window: float) -> String:
	var hull := (ship.get_node(^"CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
	for path: String in ["res://assault/scenes/player/player_fighter.tscn", "res://open_space/scenes/entities/player/player_ship.tscn"]:
		var player := (load(path) as PackedScene).instantiate()
		var radius := 0.0
		for node in player.find_children("*", "CollisionShape2D", true, false):
			if node.get_parent() is HurtBox:
				var shape := (node as CollisionShape2D).shape
				var k: float = (node as CollisionShape2D).scale.x
				radius = maxf(radius, (shape as CircleShape2D).radius * k if shape is CircleShape2D else shape.get_rect().size.length() * 0.5 * k)
		var cruise: float = player.cruise_speed()
		player.free()
		var need: float = (hull.size.x * 0.5 + radius) / cruise + 0.25
		if radius <= 0.0 or window < need - 1e-6:
			return "%s: %.4f s of frozen lane, %.4f s needed to clear it" % [path.get_file(), window, need]
	return ""


## The beam family's terms (BEAMS.md, `test_enemy_beams.gd`): the larger player hurtbox's circumscribed radius about the body origin and the slower cruise speed.
static func _check_carrier_side_beam_leave(entity: Object) -> String:
	var carrier := entity as Carrier
	if carrier == null or carrier.config == null:
		return "the entity is not a built Carrier"
	var half := 0.0
	for id: StringName in [CarrierBrain.GUN_PORT, CarrierBrain.GUN_STARBOARD]:
		half = maxf(half, carrier.side_beam(id).hit_half_width)
	var terms := _player_terms()
	var radius: float = terms["radius"]
	var need: float = (half + radius) / float(terms["cruise"]) + 0.25
	if radius <= 0.0 or carrier.config.side_beam_telegraph < need - 1e-6:
		return "%.4f s of warning, %.4f s needed to leave the line" % [carrier.config.side_beam_telegraph, need]
	return ""


## Both player ships' worst case: `radius`, the larger hurt radius, and `cruise`, the slower `cruise_speed()`.
static func _player_terms() -> Dictionary:
	var radius := 0.0
	var cruise := INF
	for path: String in ["res://assault/scenes/player/player_fighter.tscn", "res://open_space/scenes/entities/player/player_ship.tscn"]:
		var player := (load(path) as PackedScene).instantiate() as PlayerBase
		var hurt := player.get_node(^"HurtBox") as Node2D
		for cs: CollisionShape2D in hurt.find_children("*", "CollisionShape2D", false, false):
			var at := hurt.transform * cs.transform
			var far := cs.shape.get_rect().end.length()  # player hurt shapes are centred circles
			radius = maxf(radius, at.origin.length() + far * maxf(absf(at.get_scale().x), absf(at.get_scale().y)))
		cruise = minf(cruise, player.cruise_speed())
		player.free()
	return {"radius": radius, "cruise": cruise}


static func _check_broadside_wall_leave(entity: Object) -> String:
	var gunship := entity as HeavyGunship
	if gunship == null or gunship.modular_hull() == null:
		return "the entity is not a built HeavyGunship"
	var terms := _player_terms()
	var walls := 0
	for part in gunship.modular_hull().modules():
		for mount in part.mounts():
			var wall := mount as BroadsideWallMount
			if wall == null:
				continue
			walls += 1
			var round_ := wall.round_scene.instantiate()
			var size := (round_.get_node("HitBox/CollisionShape2D") as CollisionShape2D).shape.get_rect().size
			round_.free()
			var reach: float = float(wall.wall_count - 1) * 0.5 * wall.wall_spacing + maxf(size.x, size.y) * 0.5 + float(terms["radius"])
			var need: float = 0.25 + reach / float(terms["cruise"])
			if float(terms["radius"]) <= 0.0 or wall.charge_seconds < need - 1e-6:
				return "%.4f s of warning, %.4f s needed to leave the wall" % [wall.charge_seconds, need]
	if walls == 0:
		return "no BroadsideWallMount on the entity"
	return ""


static func _check_fortress_ring_fits_period(entity: Object) -> String:
	var fortress := entity as SpaceFortress
	if fortress == null or fortress.config == null or fortress.pulse_ring() == null:
		return "the entity is not a built SpaceFortress"
	var ring := fortress.pulse_ring()
	var busy: float = ring.telegraph_seconds + ring.max_radius / ring.ring_speed + 1.0 / 60.0
	for field: StringName in [&"ring_period", &"critical_ring_period"]:
		if float(fortress.config.get(field)) < busy - 1e-6:
			return "%s %.3f s is under the ring's busy time %.3f s" % [field, fortress.config.get(field), busy]
	return ""


static func _check_fortress_spoke_fits_period(entity: Object) -> String:
	var fortress := entity as SpaceFortress
	if fortress == null or fortress.config == null or fortress.spoke_beams().is_empty():
		return "the entity is not a built SpaceFortress"
	for spoke in fortress.spoke_beams():
		var busy: float = spoke.telegraph_seconds + spoke.commit_seconds + spoke.active_seconds + 1.0 / 60.0
		for field: StringName in [&"spoke_period", &"critical_spoke_period"]:
			if float(fortress.config.get(field)) < busy - 1e-6:
				return "%s %.3f s is under the spoke's busy time %.3f s" % [field, fortress.config.get(field), busy]
	return ""


static func _check_carrier_side_beam_fits_period(entity: Object) -> String:
	var carrier := entity as Carrier
	if carrier == null or carrier.config == null:
		return "the entity is not a built Carrier"
	for id: StringName in [CarrierBrain.GUN_PORT, CarrierBrain.GUN_STARBOARD]:
		var beam := carrier.side_beam(id)
		var busy: float = carrier.config.side_beam_telegraph + beam.commit_seconds + beam.active_seconds + 1.0 / 60.0
		if carrier.config.side_beam_period < busy - 1e-6:
			return "side_beam_period %.3f s is under the busy time %.3f s of the beam on %s" % [carrier.config.side_beam_period, busy, id]
	return ""


static func _check_heavy_gunship_emergency_boost(entity: Object) -> String:
	var cfg := entity.get(&"config") as HeavyGunshipConfig
	if cfg == null:
		return "no HeavyGunshipConfig on the entity"
	if cfg.emergency_boost_seconds <= cfg.emergency_period + 1e-6:
		return ""
	return "emergency_boost_seconds %.3f outlasts emergency_period %.3f" % [cfg.emergency_boost_seconds, cfg.emergency_period]


static func _check_heavy_gunship_break_window(entity: Object) -> String:
	var cfg := entity.get(&"config") as HeavyGunshipConfig
	var brain := (entity as Node).get_node_or_null(^"Brain") as HeavyGunshipBrain
	if cfg == null or brain == null:
		return "no HeavyGunshipConfig or brain on the entity"
	var window := brain.attack_window()
	if cfg.break_seconds <= window + 1e-6:
		return ""
	return "break_seconds %.3f exceeds attack_window() %.3f" % [cfg.break_seconds, window]


## Runs one rule's check on a built entity (or weapon object): "" when the inequality holds, else "<name>: <message>". A malformed
## rule (no valid check, a lambda or bound method instead of a static method, a non-String result, no entity) is a message too, so
## t13 fails on it instead of skipping it.
static func evaluate(rule: Dictionary, entity: Object) -> String:
	var rule_name := str(rule.get("name", "<unnamed rule>"))
	var check: Variant = rule.get("check")
	if not check is Callable or not (check as Callable).is_valid():
		return "%s: no valid check Callable" % rule_name
	var call := check as Callable
	if call.is_custom():
		return "%s: the check is a lambda; it must be a static method of difficulty_inequalities.gd" % rule_name
	if not call.get_object() is Script:
		return "%s: the check is bound to an instance; it must be a static method" % rule_name
	if entity == null:
		return "%s: no built entity to check" % rule_name
	var result: Variant = call.call(entity)
	if not result is String:
		return "%s: the check returned %s, not a String" % [rule_name, type_string(typeof(result))]
	if (result as String).is_empty():
		return ""
	return "%s: %s" % [rule_name, result]
