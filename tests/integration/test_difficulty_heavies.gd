## Difficulty on the Heavy Gunship, the Carrier, the Space Fortress, the Dreadnought and the defense turret (Phase 16 t8; epic plan
## docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md §2.10 / §4.8).
##
## NOT characterization: it pins new code. Every row reads the value the built entity actually uses (its private config, its brain's
## gate, its mounts and pools), and expected numbers are written out by hand, never read from `FACTORS`. The suite runs at Normal (the
## pre-run hook); `after_each` restores it.
extends GutTest

const HARNESS: GDScript = preload("res://tests/helpers/enemy_ai_harness.gd")
const DREADNOUGHT_FIXTURE: GDScript = preload("res://tests/helpers/dreadnought_fixture.gd")
const INEQUALITIES: GDScript = preload("res://tests/helpers/difficulty_inequalities.gd")
const FORTRESS: PackedScene = preload("res://assault/scenes/enemies/space_fortress/space_fortress.tscn")
const GUNSHIP: PackedScene = preload("res://assault/scenes/enemies/heavy_gunship/heavy_gunship.tscn")
const CARRIER: PackedScene = preload("res://assault/scenes/enemies/carrier/carrier.tscn")
const TURRET: PackedScene = preload("res://assault/scenes/enemies/defense_turret/defense_turret.tscn")
const SHIP_SCENE: PackedScene = preload("res://open_space/scenes/entities/player/player_ship.tscn")
const FIGHTER_SCENE: PackedScene = preload("res://assault/scenes/player/player_fighter.tscn")

const DT := 1.0 / 60.0
const EASY := EnemyDifficulty.Level.EASY
const NORMAL := EnemyDifficulty.Level.NORMAL
const HARD := EnemyDifficulty.Level.HARD
const VERY_HARD := EnemyDifficulty.Level.VERY_HARD
const ALL_LEVELS: Array[int] = [EASY, NORMAL, HARD, VERY_HARD]
const SPAWN := Vector2(640.0, 360.0)
const BATTERIES: Array[StringName] = [&"battery_spread", &"battery_pulse", &"battery_artillery", &"battery_missiles", &"battery_sweep"]
## The Dreadnought's hull half width (test_dreadnought_ram.gd HULL_HALF.x).
const DREADNOUGHT_HALF_WIDTH := 104.0
const CHANGE_KEYS := {
	BossPhase.Change.VULNERABLE: &"vulnerable", BossPhase.Change.VISUALS: &"visuals", BossPhase.Change.MOVEMENT: &"movement",
	BossPhase.Change.ATTACKS: &"attacks", BossPhase.Change.ARENA: &"arena", BossPhase.Change.REINFORCEMENTS: &"reinforcements",
}
const RULES: Array[String] = [
	"dreadnought_broadside_cooldown", "dreadnought_ram_lane", "fortress_ring_fits_period", "fortress_spoke_fits_period",
	"heavy_gunship_emergency_boost", "heavy_gunship_break_window", "carrier_side_beam_fits_period", "carrier_side_beam_leave",
	"broadside_wall_leave",
]


func after_each() -> void:
	EnemyDifficulty.set_override(NORMAL)


# --- helpers ---------------------------------------------------------------------------------------------------------------------

func _world() -> RefCounted:
	var h = HARNESS.open_space()
	add_child_autofree(h.root)
	h.player.global_position = Vector2(640.0, 1000.0)
	return h


## A never-ticked enemy of `scene` at `level`, alone in a container.
func _enemy(scene: PackedScene, level: int) -> BaseEnemy:
	var container := Node2D.new()
	add_child_autofree(container)
	var e := scene.instantiate() as BaseEnemy
	e.difficulty_override = level
	container.add_child(e)
	e.set_physics_process(false)
	return e


## An engaged, hand-ticked fortress with quiet bays. `props` are written on its private config before it enters the tree.
func _fortress(h, level: int, props: Dictionary = {}) -> SpaceFortress:
	var f := FORTRESS.instantiate() as SpaceFortress
	f.difficulty_override = level
	f.config.escort_cap_open_space = 0
	for key in props:
		f.config.set(key, props[key])
	(f.get_node("Brain") as FortressBrain).start_engaged = true
	f.global_position = SPAWN
	h.root.add_child(f)
	f.set_physics_process(false)
	return f


func _fortress_brain(f: SpaceFortress) -> FortressBrain:
	return f.get_node("Brain") as FortressBrain


func _critical_core(f: SpaceFortress) -> void:
	var core := f.part(&"core")
	core.set_vulnerable(true)
	core.hurt_box.received_damage.emit(f.config.core_health - roundi(f.config.critical_core_ratio * f.config.core_health))


## The scripted ladder of the fortress suites: two batteries, both generators, the core down to the critical ratio.
func _ladder_to_critical(f: SpaceFortress) -> void:
	for id in [&"battery_sweep", &"battery_artillery", &"shield_north", &"shield_south"]:
		f.part(id).destroy()
	_critical_core(f)


## How many battery mounts the fortress's gate lets into TELEGRAPH one after another, all asking at once. The mounts' phases are
## written directly (no signal, no round) and put back.
func _admitted_batteries(f: SpaceFortress) -> int:
	var held: Array[TurretMount] = []
	for id in BATTERIES:
		if not _fortress_brain(f).attack_gate():
			break
		var mount: TurretMount = f.modular_hull().mounts_of(id)[0]
		mount._phase = TurretMount.Phase.TELEGRAPH
		held.append(mount)
	for mount in held:
		mount._phase = TurretMount.Phase.SCAN
	return held.size()


## The same for the Dreadnought's four WEAPON parts through each part's own gate. The rack and the tube never commit together
## (gate rule 2), so three is the most this can return.
func _admitted_parts(d: Dreadnought) -> int:
	var held: Array[TurretMount] = []
	for id: StringName in [&"broadside_port", &"broadside_starboard", &"missile_rack", &"torpedo_tube"]:
		if d.brain().attack_gate_for(id):
			var mount: TurretMount = d.modular_hull().mounts_of(id)[0]
			mount._phase = TurretMount.Phase.TELEGRAPH
			held.append(mount)
	for mount in held:
		mount._phase = TurretMount.Phase.SCAN
	return held.size()


func _hurt_radius(scene: PackedScene) -> float:
	var p := scene.instantiate()
	var radius := 0.0
	for node in p.find_children("*", "CollisionShape2D", true, false):
		if node.get_parent() is HurtBox:
			var s := (node as CollisionShape2D).shape
			var k: float = (node as CollisionShape2D).scale.x
			radius = maxf(radius, (s as CircleShape2D).radius * k if s is CircleShape2D else s.get_rect().size.length() * 0.5 * k)
	p.free()
	return radius


func _cruise(scene: PackedScene) -> float:
	var p := scene.instantiate()
	var v: float = p.cruise_speed()
	p.free()
	return v


func _rules() -> Dictionary:
	var rules := {}
	for rule in INEQUALITIES.rules():
		rules[rule["name"]] = rule
	return rules


func _assert_rules_hold(names: Array, entity: Node, level: int) -> void:
	var rules := _rules()
	for rule_name: String in names:
		assert_has(rules, rule_name)
		if rules.has(rule_name):
			assert_eq(INEQUALITIES.evaluate(rules[rule_name], entity), "", "%s at %s" % [rule_name, EnemyDifficulty.NAMES[level]])


func _assert_config(config: Resource, table: Dictionary, level: int) -> void:
	for field: StringName in table:
		assert_almost_eq(float(config.get(field)), float(table[field][level]), 1e-4, "%s at %s" % [field, EnemyDifficulty.NAMES[level]])


# --- the Space Fortress --------------------------------------------------------------------------------------------------------

func test_the_fortress_takes_its_periods_gate_and_pool_at_every_level() -> void:
	var table := {
		&"spoke_period": [10.4, 8.0, 6.4, 6.0],
		&"ring_period": [7.8, 6.0, 4.8, 4.5],
		&"core_ring_period": [2.6, 2.0, 1.6, 1.5],
		&"critical_spoke_period": [7.8, 6.0, 4.8, 4.5],
		&"critical_ring_period": [4.55, 3.5, 3.2, 3.2],  # 2.8 / 2.625 unfloored: the ring is busy for 3.133 s
	}
	var h := _world()
	var normal_pool := 0
	for level in ALL_LEVELS:
		var f := _fortress(h, level)
		var at: StringName = EnemyDifficulty.NAMES[level]
		_assert_config(f.config, table, level)
		assert_lt(f.config.critical_spoke_period, f.config.spoke_period, "critical still speeds the spokes up at %s" % at)
		assert_lt(f.config.critical_ring_period, f.config.ring_period, "critical still speeds the ring up at %s" % at)
		_assert_rules_hold(["fortress_ring_fits_period", "fortress_spoke_fits_period"], f, level)
		assert_eq(_admitted_batteries(f), [1, 2, 3, 3][level], "batteries attacking at once at %s" % at)
		_fortress_brain(f).on_boss_phase(&"critical")
		assert_eq(_admitted_batteries(f), [2, 3, 4, 4][level], "batteries attacking at once in critical at %s" % at)

		var pool := f.core_ring_pool()
		var life := float(EnemyBeamScenes.export_of_scene(SpaceFortress.CORE_RING_ROUND, &"max_distance", 2400.0, ^"ProjectileLifetime")) / f.config.core_ring_speed
		assert_eq(pool.pool_size, EnemyRounds.pool_size_for(f.config.core_ring_count, life, float(table[&"core_ring_period"][level])),
				"the core ring pool is sized from the tuned period at %s" % at)
		if level == NORMAL:
			normal_pool = pool.pool_size
		elif level == VERY_HARD:
			assert_gt(pool.pool_size, normal_pool, "control: the Normal pool would be too small at Very Hard")
		f.free()


## Ticks a critical fortress with only the ring live until it has come due `fires` times. Returns the ticks on which it came due
## and the ticks on which it entered TELEGRAPH. `unfloored` > 0 overwrites `critical_ring_period` after the spawn.
func _ring_cadence(fires: int, unfloored: float) -> Dictionary:
	var h := _world()
	var f := _fortress(h, HARD, {"spoke_period": 1e6, "critical_spoke_period": 1e6, "core_ring_period": 1e6,
			"max_concurrent_attacks": 0, "critical_max_concurrent_attacks": 0})
	if unfloored > 0.0:
		f.config.critical_ring_period = unfloored
	_ladder_to_critical(f)
	var tick := [0]
	var starts: Array[int] = []
	f.pulse_ring().phase_changed.connect(func(p: int) -> void:
		if p == EnergyRing.Phase.TELEGRAPH:
			starts.append(tick[0]))
	var brain := _fortress_brain(f)
	var due: Array[int] = []
	for i in 1200:
		tick[0] = i
		var before := brain.ring_countdown()
		brain.tick(DT)
		if brain.ring_countdown() > before:
			due.append(i)
		if due.size() >= fires:
			break
	f.free()
	return {"due": due, "starts": starts}


func test_the_critical_ring_keeps_its_cadence_at_hard() -> void:
	var run := _ring_cadence(4, 0.0)
	var starts: Array[int] = run["starts"]
	assert_eq(starts.size(), 4, "four rings (%s)" % [starts])
	assert_eq(starts, run["due"], "every countdown fire started a ring: none was refused")
	for i in range(1, starts.size()):
		var gap := starts[i] - starts[i - 1]
		assert_between(gap, roundi(3.2 / DT) - 1, roundi(3.2 / DT) + 1, "gap %d is the floored 3.2 s" % i)
		assert_lte(gap, roundi(3.5 / DT) + 1, "never slower than Normal's 3.5 s")


## The boundary: the unfloored Hard period is shorter than the ring is busy, so every other start is refused.
func test_an_unfloored_critical_ring_period_would_fire_less_often() -> void:
	var run := _ring_cadence(3, 2.8)
	var starts: Array[int] = run["starts"]
	var due: Array[int] = run["due"]
	assert_eq(due.size(), 3)
	assert_lt(starts.size(), due.size(), "a start was refused (%s of %s)" % [starts, due])
	assert_gte(starts.size(), 2)
	if starts.size() >= 2:
		assert_gte(starts[1] - starts[0], roundi(5.5 / DT), "the real gap is two periods")


## IDEAS §25 at Very Hard: the ladder validates and every built aspect a phase declares still shows in `phase_snapshot()`.
func test_every_fortress_phase_still_changes_its_aspects_at_very_hard() -> void:
	var f := _fortress(_world(), VERY_HARD)
	var driver := f.phase_driver()
	assert_eq(driver.validate(f.modular_hull()), PackedStringArray())
	var steps: Array[Callable] = [
		func() -> void:
			f.part(&"battery_sweep").destroy()
			f.part(&"battery_artillery").destroy(),
		func() -> void:
			f.part(&"shield_north").destroy()
			f.part(&"shield_south").destroy(),
		_critical_core.bind(f),
	]
	var ids: Array[StringName] = [&"shields_exposed", &"core_exposed", &"critical"]
	for i in steps.size():
		var before := f.phase_snapshot()
		steps[i].call()
		await get_tree().physics_frame  # a part's vulnerability is applied deferred
		await get_tree().process_frame
		assert_eq(driver.current_id(), ids[i])
		var after := f.phase_snapshot()
		var changed: Array = after.keys().filter(func(k: StringName) -> bool: return before[k] != after[k])
		var declared := driver.phase(i + 1).changes
		for bit: int in CHANGE_KEYS:
			if declared & bit != 0:
				assert_has(changed, CHANGE_KEYS[bit], "%s: the declared change shows" % ids[i])
		assert_gte(changed.size(), 2, "%s changes at least two aspects (%s)" % [ids[i], changed])


# --- the Dreadnought -------------------------------------------------------------------------------------------------------------

func test_the_dreadnought_takes_its_timings_gate_and_ram_lane_at_every_level() -> void:
	var table := {
		&"ram_wind_up_seconds": [1.56, 1.2, 1.02, 1.0],  # 0.96 unfloored: the Assault fighter could not clear the lane
		&"ram_track_fraction": [0.4, 0.4, 0.4, 0.4],
		&"broadside_cooldown_seconds": [4.16, 3.2, 2.56, 2.4],
		&"ram_cooldown": [10.4, 8.0, 6.4, 6.0],
		&"jets_cooldown": [10.4, 8.0, 6.4, 6.0],
		&"ram_lead_min": [0.09, 0.15, 0.18, 0.18],
		&"ram_lead_max": [0.36, 0.6, 0.72, 0.72],
		&"hunt_lead": [0.6, 1.0, 1.2, 1.2],
	}
	var need := (DREADNOUGHT_HALF_WIDTH + _hurt_radius(FIGHTER_SCENE)) / _cruise(FIGHTER_SCENE) + 0.25
	assert_almost_eq(need, 0.5764, 1e-3, "sanity: the Assault fighter's need")
	var h := _world()
	for level in ALL_LEVELS:
		EnemyDifficulty.set_override(level)
		var d: Dreadnought = DREADNOUGHT_FIXTURE.spawn(h, {"quiet": false, "props": {"escort_cap_open_space": 0, "escort_cap_assault": 0}})
		var at: StringName = EnemyDifficulty.NAMES[level]
		_assert_config(d.config, table, level)
		assert_gte(d.config.ram_wind_up_seconds * (1.0 - d.config.ram_track_fraction), need, "the frozen lane at %s" % at)
		for id: StringName in [&"broadside_port", &"broadside_starboard"]:
			for mount: TurretMount in d.modular_hull().mounts_of(id):
				assert_almost_eq(mount.cooldown_seconds, float(table[&"broadside_cooldown_seconds"][level]), 1e-4, "%s at %s" % [id, at])
		_assert_rules_hold(["dreadnought_broadside_cooldown", "dreadnought_ram_lane"], d, level)
		assert_eq(d.brain().attack_cap(), [1, 2, 3, 3][level], "cap at %s" % at)
		assert_eq(_admitted_parts(d), [1, 2, 3, 3][level], "parts attacking at once at %s" % at)
		d.brain().on_boss_phase(DreadnoughtBrain.TRACK_HULL, DreadnoughtBrain.PHASE_CRITICAL)
		assert_eq(d.brain().attack_cap(), [2, 3, 4, 4][level], "critical cap at %s" % at)
		assert_eq(_admitted_parts(d), [2, 3, 3, 3][level], "critical parts at once at %s (rack and tube take turns)" % at)
		d.free()


# --- the Carrier, the Heavy Gunship, the turret ----------------------------------------------------------------------------------

func test_the_carrier_takes_its_timings_at_every_level() -> void:
	var table := {
		&"pulse_cooldown": [6.5, 5.0, 4.0, 3.75],
		&"missile_cooldown": [9.1, 7.0, 5.6, 5.25],
		&"launch_period": [11.7, 9.0, 7.2, 6.75],
		&"first_launch_delay": [3.9, 3.0, 2.4, 2.25],
		&"door_open_seconds": [1.04, 0.8, 0.68, 0.64],
		&"starboard_launch_delay": [4.0, 4.0, 4.0, 4.0],
		&"hangar_live_cap": [3, 3, 3, 3],
		&"launch_count": [2, 2, 2, 2],
		&"side_beam_period": [11.7, 9.0, 7.2, 6.75],
		&"side_beam_first_delay": [1.0, 1.0, 1.0, 1.0],
		&"side_beam_turn_cap": [0.25, 0.25, 0.25, 0.25],
		&"ram_cooldown": [10.4, 8.0, 6.4, 6.0],
		&"ram_wind_up_seconds": [1.56, 1.2, 1.02, 1.0],
		&"ram_track_fraction": [0.4, 0.4, 0.4, 0.4],
		&"max_concurrent_attacks": [1, 2, 3, 3],
		# Phase 20 t7 (epic plan cmug352ue00egm52wcypbbwit §2.7).
		&"side_beam_telegraph": [1.56, 1.2, 1.02, 1.0],  # 0.96 unfloored
		&"ram_lead_min": [0.09, 0.15, 0.18, 0.18],
		&"ram_lead_max": [0.36, 0.6, 0.72, 0.72],
		&"ram_recover_seconds": [2.6, 2.0, 1.7, 1.6],
		&"guard_seconds": [3.0, 6.0, 7.0, 8.0],
		# Not tuned, on purpose.
		&"side_beam_arc_deg": [20.0, 20.0, 20.0, 20.0],
		&"side_beam_range": [1000.0, 1000.0, 1000.0, 1000.0],
		&"shield_capacity": [90, 90, 90, 90],
		&"overload_ratio": [0.4, 0.4, 0.4, 0.4],
		&"exhaust_max_live": [24, 24, 24, 24],
	}
	for level in ALL_LEVELS:
		var c := _enemy(CARRIER, level) as Carrier
		_assert_config(c.config, table, level)
		# The ram reads its numbers once, when the root builds it: after the tuning.
		var ram: RamCycle.Params = (c.get_node("Brain") as CarrierBrain).ram()._params
		assert_eq([ram.lead_min, ram.lead_max, ram.recover_seconds], [c.config.ram_lead_min, c.config.ram_lead_max, c.config.ram_recover_seconds],
				"the built ram at %s" % EnemyDifficulty.NAMES[level])
		_assert_rules_hold(["carrier_ram_lane", "carrier_side_beam_fits_period", "carrier_side_beam_leave"], c, level)


func test_an_explicit_first_launch_delay_survives_a_hard_game() -> void:
	EnemyDifficulty.set_override(HARD)
	var container := Node2D.new()
	add_child_autofree(container)
	var c := CARRIER.instantiate() as Carrier
	c.config.first_launch_delay = 1e6  # test_carrier.gd's quiet-hangar write
	container.add_child(c)
	c.set_physics_process(false)
	assert_eq(c.config.first_launch_delay, 1e6, "written before add_child(): left alone")
	assert_almost_eq(c.config.launch_period, 7.2, 1e-4, "control: the rest was tuned")


func test_the_heavy_gunship_takes_its_timings_at_every_level() -> void:
	var table := {
		&"emergency_period": [6.5, 5.0, 4.0, 3.75],
		&"break_rearm": [3.9, 3.0, 2.4, 2.25],
		&"vent_seconds": [2.86, 2.2, 1.87, 1.76],
		&"emergency_boost_seconds": [0.9, 0.9, 0.9, 0.9],
		&"break_seconds": [0.7, 0.7, 0.7, 0.7],
		# Phase 20 t9 (epic plan cmug352ue00egm52wcypbbwit §2.9).
		&"heat_limit": [3, 4, 4, 4],
	}
	for level in ALL_LEVELS:
		var g := _enemy(GUNSHIP, level) as HeavyGunship
		var at: StringName = EnemyDifficulty.NAMES[level]
		_assert_config(g.config, table, level)
		assert_eq(g.config.boost_takes_cover, [false, true, true, true][level], "boost_takes_cover at %s" % at)
		# Phase 20 t10 (§2.10): only Very Hard vents behind a wreck; the extra second is not tuned.
		assert_eq(g.config.vent_takes_cover, [false, false, false, true][level], "vent_takes_cover at %s" % at)
		assert_eq(g.config.vent_cover_extra, 1.0, "vent_cover_extra at %s" % at)
		for id: StringName in [HeavyGunshipBrain.BATTERY_PORT, HeavyGunshipBrain.BATTERY_STARBOARD]:
			var wall := g.modular_hull().mounts_of(id)[1] as BroadsideWallMount
			assert_almost_eq(wall.charge_seconds, [0.78, 0.6, 0.51, 0.5][level], 1e-5, "%s: the wall's warning at %s" % [id, at])
		_assert_rules_hold(["heavy_gunship_emergency_boost", "heavy_gunship_break_window", "broadside_wall_leave"], g, level)


## Phase 20 t9: the rear pod's rockets follow the difficulty like any other (they pass through their own hull since Phase 18).
func test_the_heavy_gunships_rockets_steer_by_difficulty() -> void:
	for level in ALL_LEVELS:
		var g := _enemy(GUNSHIP, level) as HeavyGunship
		var pod := g.modular_hull().mounts_of(HeavyGunshipBrain.MISSILES)[0] as RocketBatteryMount
		pod.kind_override = EnemyRocket.Kind.PURSUIT
		var rockets: Array[EnemyRocket] = []
		pod.round_fired.connect(func(r: Node2D) -> void:
			var rocket := r as EnemyRocket
			rocket.set_physics_process(false)
			rocket.get_node("ProjectileLifetime").set_physics_process(false)
			rockets.append(rocket))
		pod._launch_one()
		var at: StringName = EnemyDifficulty.NAMES[level]
		assert_eq(rockets.size(), 1, "one rocket left the pod")
		if rockets.size() == 1:
			assert_almost_eq(rockets[0].turn_rate, [1.2, 1.6, 1.76, 1.76][level], 1e-5, "turn_rate at %s" % at)
			assert_almost_eq(rockets[0].lead_max, [0.48, 0.8, 0.96, 0.96][level], 1e-5, "lead_max at %s" % at)


func test_a_defense_turret_notices_sooner_on_hard() -> void:
	for level in ALL_LEVELS:
		var turret := _enemy(TURRET, level) as DefenseTurret
		var brain := turret.get_node("Brain") as DefenseTurretBrain
		assert_almost_eq(brain.config.notice_time, [0.42, 0.3, 0.24, 0.21][level], 1e-5, "at %s" % EnemyDifficulty.NAMES[level])


# --- the registry ----------------------------------------------------------------------------------------------------------------

func test_the_heavy_and_boss_inequalities_are_registered_for_all_four_levels() -> void:
	var rules := _rules()
	for rule_name in RULES:
		assert_has(rules, rule_name)
		if rules.has(rule_name):
			assert_eq(rules[rule_name]["levels"], EnemyDifficulty.MASK_ALL, rule_name)


## Each rule, on a built entity broken by one write, returns a message.
func test_the_heavy_and_boss_inequalities_can_fail() -> void:
	var rules := _rules()
	for rule_name in RULES:
		if not rules.has(rule_name):
			fail_test("%s is not registered" % rule_name)
			return
	var h := _world()
	var f := _fortress(h, NORMAL)
	var d: Dreadnought = DREADNOUGHT_FIXTURE.spawn(h, {"bare": false, "pos": Vector2(2000.0, 360.0)})
	var g := _enemy(GUNSHIP, NORMAL) as HeavyGunship
	f.config.critical_ring_period = 2.8
	assert_string_contains(INEQUALITIES.evaluate(rules["fortress_ring_fits_period"], f), "critical_ring_period")
	f.config.critical_spoke_period = 3.0
	assert_string_contains(INEQUALITIES.evaluate(rules["fortress_spoke_fits_period"], f), "critical_spoke_period")
	d.config.broadside_cooldown_seconds = 3.0
	assert_string_contains(INEQUALITIES.evaluate(rules["dreadnought_broadside_cooldown"], d), "cooldown")
	d.config.ram_wind_up_seconds = 0.96
	assert_string_contains(INEQUALITIES.evaluate(rules["dreadnought_ram_lane"], d), "player_fighter.tscn")
	g.config.emergency_period = 0.5
	assert_string_contains(INEQUALITIES.evaluate(rules["heavy_gunship_emergency_boost"], g), "emergency_period")
	g.config.break_seconds = 5.0
	assert_string_contains(INEQUALITIES.evaluate(rules["heavy_gunship_break_window"], g), "attack_window")
	var wall := g.modular_hull().mounts_of(HeavyGunshipBrain.BATTERY_STARBOARD)[1] as BroadsideWallMount
	wall.charge_seconds = 0.47  # (56 px of wall + 4 px of round + the player's 20.1 px) / 360 px/s + 0.25 s = 0.47+ s are needed
	assert_string_contains(INEQUALITIES.evaluate(rules["broadside_wall_leave"], g), "needed to leave the wall")
	wall.charge_seconds = 0.48
	assert_eq(INEQUALITIES.evaluate(rules["broadside_wall_leave"], g), "", "boundary: 0.48 s is enough")
	var c := _enemy(CARRIER, NORMAL) as Carrier
	c.config.side_beam_telegraph = 0.33  # 0.25 s + (12 + 20.1) px / 360 px/s = 0.339 s are needed to step off the line
	assert_string_contains(INEQUALITIES.evaluate(rules["carrier_side_beam_leave"], c), "0.3391 s needed to leave the line")
	c.config.side_beam_telegraph = 0.34
	assert_eq(INEQUALITIES.evaluate(rules["carrier_side_beam_leave"], c), "", "boundary: 0.34 s is enough")
	c.config.side_beam_telegraph = 1.2
	c.config.side_beam_period = 3.0
	assert_string_contains(INEQUALITIES.evaluate(rules["carrier_side_beam_fits_period"], c), "side_beam_period")
	c.config.side_beam_period = 4.0
	c.config.side_beam_telegraph = 1.56  # the rule reads the config's warning, not the scene's 1.2 s
	assert_string_contains(INEQUALITIES.evaluate(rules["carrier_side_beam_fits_period"], c), "busy time")
