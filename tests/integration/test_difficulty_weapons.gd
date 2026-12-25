## Difficulty on the weapon scenes: enemy rockets and turret mounts (Phase 16 t7; epic plan
## docs/plans/cmug256v6005tm52wh0nd6wxl/3-plan.md §2.9 / §4.7). The Heavy Gunship's Very Hard self-hit run is in
## test_heavy_gunship.gd (its chase helpers are private to it).
##
## NOT characterization: it pins new code. Every row reads the object the launcher or the builder actually made (a rocket after
## `launch()`, a mount and its pools), and expected numbers are written out by hand, never read from `FACTORS`. A mount's shipped
## values are read off a fresh instance of its scene. The suite runs at Normal (the pre-run hook); `after_each` restores it.
extends GutTest

const CORVETTE: PackedScene = preload("res://assault/scenes/enemies/missile_corvette/missile_corvette.tscn")
const TURRET: PackedScene = preload("res://assault/scenes/enemies/defense_turret/defense_turret.tscn")
const CARRIER: PackedScene = preload("res://assault/scenes/enemies/carrier/carrier.tscn")
const INEQUALITIES: GDScript = preload("res://tests/helpers/difficulty_inequalities.gd")

const DT := 1.0 / 60.0
const EASY := EnemyDifficulty.Level.EASY
const NORMAL := EnemyDifficulty.Level.NORMAL
const HARD := EnemyDifficulty.Level.HARD
const VERY_HARD := EnemyDifficulty.Level.VERY_HARD
const ALL_LEVELS: Array[int] = [EASY, NORMAL, HARD, VERY_HARD]
const OWNER := &"difficulty_weapons"
const Variant_ := TurretMount.Variant
## The variants with a `charge_seconds` telegraph, i.e. every mount that is not a beam or a ring.
const GUNS: Array[int] = [Variant_.BURST_CANNON, Variant_.ROCKET_BATTERY, Variant_.HEAVY_CANNON, Variant_.SPREAD_CANNON,
		Variant_.RAPID_PULSE, Variant_.MISSILE_FAN, Variant_.TORPEDO_TUBE,
		Variant_.BROADSIDE_WALL]
const BEAMS_AND_RING: Array[int] = [Variant_.SWEEP_BEAM, Variant_.PULSE_RING, Variant_.LANCE, Variant_.BEAM_CANNON]


## A mount host that answers the duck-typed difficulty question, as every `BaseEnemy` does.
class _Host extends Node2D:
	var level: int = 1

	func difficulty_level() -> int:
		return level


## What makes a ship a route ship to the difficulty seam.
class _FollowerStub extends Node:
	func finish_route(_dir: Vector2, _speed: float) -> void:
		pass


func after_each() -> void:
	EnemyDifficulty.set_override(NORMAL)


# --- helpers ---------------------------------------------------------------------------------------------------------------------

func _container() -> Node2D:
	var c := Node2D.new()
	add_child_autofree(c)
	return c


## A built, never-ticked corvette at `level`.
func _corvette(level: int, route: bool = false) -> MissileCorvette:
	var c := CORVETTE.instantiate() as MissileCorvette
	c.difficulty_override = level
	if route:
		c.add_child(_FollowerStub.new())
	_container().add_child(c)
	c.set_physics_process(false)
	return c


## `fire()`, then the rocket frozen so it neither flies nor expires under the test.
func _fire(c: MissileCorvette, kind: EnemyRocket.Kind) -> EnemyRocket:
	var rocket := c.fire(kind, c.global_position + Vector2(0.0, 400.0))
	assert_not_null(rocket, "a rocket left the pool")
	rocket.set_physics_process(false)
	rocket.get_node("ProjectileLifetime").set_physics_process(false)
	return rocket


## A mount of `variant` under `host`, built as every host builds it.
func _mount(host: Node2D, variant: int) -> TurretMount:
	if not host.is_inside_tree():
		_container().add_child(host)
	var slot := TurretMountSlot.new()
	slot.variant = variant
	slot.rest_bearing_deg = 0.0
	host.add_child(slot)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	return TurretMountBuilder.build(host, slot, host.get_child_count(), rng, OWNER)


func _host(level: int) -> _Host:
	var h := _Host.new()
	h.level = level
	return h


## A fresh, untouched instance of the variant's scene: the shipped values. Freed with the test.
func _shipped(variant: int) -> TurretMount:
	var m := TurretMountScenes.scene_for(variant).instantiate() as TurretMount
	autofree(m)
	return m


## The pool `mount`'s spec `spec_name` was built into (pools are root children of the host, named `<spec>_<index>`).
func _pool(host: Node2D, spec_name: StringName) -> BulletPool:
	for child in host.get_children():
		if child is BulletPool and String(child.name).begins_with(String(spec_name) + "_"):
			return child
	return null


# --- rockets ---------------------------------------------------------------------------------------------------------------------

func test_a_launched_pursuit_rocket_turns_and_leads_to_the_corvettes_difficulty() -> void:
	var turn := [1.2, 1.6, 1.76, 1.76]  # 1.6 x 0.75 / 1 / 1.15 / 1.2, the last two at the 1.76 ceiling
	var lead := [0.48, 0.8, 0.96, 0.96]  # 0.8 x 0.6 / 1 / 1.2 / 1.2
	var normal_warning := -1.0
	for level in ALL_LEVELS:
		var rocket := _fire(_corvette(level), EnemyRocket.Kind.PURSUIT)
		var at: StringName = EnemyDifficulty.NAMES[level]
		assert_almost_eq(rocket.turn_rate, turn[level], 1e-5, "turn_rate at %s" % at)
		assert_almost_eq(rocket.lead_max, lead[level], 1e-5, "lead_max at %s" % at)
		assert_gte(rocket.cruise_speed / rocket.turn_rate, 250.0 - 1e-3, "the turn radius stays dodgeable at %s" % at)
		assert_eq(rocket.guidance_seconds, 3.0, "the steering window never moves (%s)" % at)
		if normal_warning < 0.0:
			normal_warning = rocket.warning_time
		assert_eq(rocket.warning_time, normal_warning, "warning_time never moves (%s)" % at)


func test_a_cluster_rocket_is_tuned_below_the_ceiling_and_a_warhead_keeps_its_warning() -> void:
	var c := _corvette(HARD)
	assert_almost_eq(_fire(c, EnemyRocket.Kind.CLUSTER).turn_rate, 0.805, 1e-5, "0.7 x 1.15, the ceiling does not bite")
	var warhead := _fire(c, EnemyRocket.Kind.WARHEAD)
	assert_almost_eq(warhead.turn_rate, 0.69, 1e-5, "0.6 x 1.15")
	assert_eq(warhead.warning_time, 0.4)
	assert_eq(warhead.guidance_seconds, 4.0)
	var dumb := _fire(c, EnemyRocket.Kind.DUMB)
	assert_eq(dumb.turn_rate, 0.0, "a dumb rocket stays dumb")


## The pool hands the same rocket out again: `reset()` restores the scene's numbers, then the launch scales them once.
func test_a_reused_pool_rocket_is_scaled_once_not_compounded() -> void:
	var c := _corvette(HARD)
	var first := _fire(c, EnemyRocket.Kind.CLUSTER)
	first.expired.emit()
	await get_tree().process_frame  # the pool's deferred recycle
	var again := _fire(c, EnemyRocket.Kind.CLUSTER)
	assert_same(again, first, "sanity: the same pooled rocket")
	assert_almost_eq(again.turn_rate, 0.805, 1e-5)
	assert_almost_eq(again.lead_max, 0.96, 1e-5)


func test_a_route_corvettes_rocket_is_unscaled() -> void:
	EnemyDifficulty.set_override(VERY_HARD)
	var c := _corvette(VERY_HARD, true)
	assert_eq(c.difficulty_level(), NORMAL, "sanity: a route ship")
	var rocket := _fire(c, EnemyRocket.Kind.PURSUIT)
	assert_almost_eq(rocket.turn_rate, 1.6, 1e-5)
	assert_almost_eq(rocket.lead_max, 0.8, 1e-5)


## The second launcher: the turret's rocket battery, with its host's level.
func test_a_rocket_batterys_rockets_follow_its_hosts_difficulty() -> void:
	for row: Array in [[EASY, 1.2], [NORMAL, 1.6], [HARD, 1.76]]:
		var m := _mount(_host(row[0]), Variant_.ROCKET_BATTERY) as RocketBatteryMount
		m.kind_override = EnemyRocket.Kind.PURSUIT
		var rockets: Array[EnemyRocket] = []
		m.round_fired.connect(func(r: Node2D) -> void:
			var rocket := r as EnemyRocket
			rocket.set_physics_process(false)
			rocket.get_node("ProjectileLifetime").set_physics_process(false)
			rockets.append(rocket))
		var target := TargetInfo.new()
		target.has_target = true
		target.position = m.global_position + Vector2(300.0, 0.0)
		for i in 600:
			m.tick(DT, target, true)
			if not rockets.is_empty():
				break
		assert_false(rockets.is_empty(), "it launched")
		if not rockets.is_empty():
			assert_almost_eq(rockets[0].turn_rate, row[1], 1e-5, "level %d" % row[0])


# --- mounts ----------------------------------------------------------------------------------------------------------------------

func test_a_turrets_burst_cannon_follows_the_turrets_difficulty() -> void:
	var shipped := _shipped(Variant_.BURST_CANNON) as BurstCannonMount
	# [level, cooldown factor, charge factor, lead_blend]
	for row: Array in [[EASY, 1.3, 1.3, 0.3], [NORMAL, 1.0, 1.0, 0.6], [HARD, 0.8, 0.85, 0.75], [VERY_HARD, 0.75, 0.8, 0.75]]:
		var turret := TURRET.instantiate() as DefenseTurret
		turret.difficulty_override = row[0]
		_container().add_child(turret)
		turret.set_physics_process(false)
		var mounts := turret.find_children("*", "Node2D", true, false).filter(func(n: Node) -> bool: return n is BurstCannonMount)
		assert_eq(mounts.size(), 1, "sanity: the scene's slot is a burst cannon")
		var m := mounts[0] as BurstCannonMount
		var at: StringName = EnemyDifficulty.NAMES[row[0]]
		assert_almost_eq(m.cooldown_seconds, shipped.cooldown_seconds * row[1], 1e-5, "cooldown at %s" % at)
		assert_almost_eq(m.charge_seconds, shipped.charge_seconds * row[2], 1e-5, "charge at %s" % at)
		assert_almost_eq(m.lead_blend, row[3], 1e-5, "lead_blend at %s" % at)
		assert_eq(m.burst_gap, shipped.burst_gap, "the gap inside a burst never moves")


## Every gun variant takes both the base map and its script's suffixed one.
func test_every_gun_variant_takes_cooldown_charge_and_lead() -> void:
	for variant in GUNS:
		var shipped := _shipped(variant)
		var m := _mount(_host(HARD), variant)
		var label: String = Variant_.keys()[variant]
		assert_almost_eq(m.cooldown_seconds, shipped.cooldown_seconds * 0.8, 1e-5, "%s cooldown" % label)
		assert_almost_eq(float(m.get(&"charge_seconds")), float(shipped.get(&"charge_seconds")) * 0.85, 1e-5, "%s charge" % label)
		assert_almost_eq(m.lead_blend, shipped.lead_blend + 0.15, 1e-5, "%s lead" % label)
		assert_eq(m.turn_rate, shipped.turn_rate, "%s: the turn rate never moves" % label)


func test_beam_and_ring_mounts_keep_their_scene_values() -> void:
	for variant in BEAMS_AND_RING:
		var shipped := _shipped(variant)
		var m := _mount(_host(HARD), variant)
		var label: String = Variant_.keys()[variant]
		assert_eq(m.cooldown_seconds, shipped.cooldown_seconds, "%s cooldown" % label)
		assert_eq(m.lead_blend, shipped.lead_blend, "%s lead_blend" % label)


func test_a_non_enemy_host_builds_at_normal() -> void:
	EnemyDifficulty.set_override(VERY_HARD)
	var shipped := _shipped(Variant_.BURST_CANNON) as BurstCannonMount
	var m := _mount(Node2D.new(), Variant_.BURST_CANNON) as BurstCannonMount
	assert_not_null(m)
	assert_eq(m.cooldown_seconds, shipped.cooldown_seconds)
	assert_eq(m.charge_seconds, shipped.charge_seconds)
	assert_eq(m.lead_blend, shipped.lead_blend)


## The bank's cooldown is the config's (written after the build), so it is scaled once, by the config: never the mount's factor too.
func test_the_carriers_dorsal_bank_is_scaled_once() -> void:
	var carrier := CARRIER.instantiate() as Carrier
	carrier.difficulty_override = HARD
	_container().add_child(carrier)
	carrier.set_physics_process(false)
	assert_almost_eq(carrier.missile_mount().cooldown_seconds, 7.0 * 0.8, 1e-5)
	assert_almost_eq(carrier.missile_mount().get(&"charge_seconds"), 0.5 * 0.85, 1e-5, "the bank's telegraph is the mount's")


## The pools are sized from the tuned period (§2.3 "pools"): the existing size rule, recomputed with the built mount's numbers. The
## control is the Normal-sized pool, which is too small for the Very Hard burst cannon and rocket battery.
func test_very_hard_mount_pools_are_sized_for_the_tuned_period() -> void:
	var burst_needs := {}
	var burst_has := {}
	for level: int in [NORMAL, VERY_HARD]:
		var burst_host := _host(level)
		var b := _mount(burst_host, Variant_.BURST_CANNON) as BurstCannonMount
		var period := b.charge_seconds + (b.burst_count - 1) * b.burst_gap + b.cooldown_seconds
		var max_time := float(EnemyBeamScenes.export_of_scene(b.round_scene, &"max_time", 18.0, ^"ProjectileLifetime"))
		burst_needs[level] = EnemyRounds.pool_size_for(b.burst_count * b.pellets, max_time, period)
		burst_has[level] = _pool(burst_host, BurstCannonMount.POOL_NAME).pool_size

		var rocket_host := _host(level)
		var r := _mount(rocket_host, Variant_.ROCKET_BATTERY) as RocketBatteryMount
		var salvo_period := r.charge_seconds + (r.salvo_count - 1) * r.salvo_gap + r.cooldown_seconds
		var stand_in := {"salvo_count": r.salvo_count, "warhead_salvo_count": 0, "salvo_period_min": salvo_period}
		for spec: Array in [[RocketBatteryMount.DUMB_POOL, EnemyRocket.Kind.DUMB], [RocketBatteryMount.PURSUIT_POOL, EnemyRocket.Kind.PURSUIT]]:
			assert_gte(_pool(rocket_host, spec[0]).pool_size, EnemyRocketScenes.pool_size_for(spec[1], stand_in), "%s at %d" % [spec[0], level])

		var tube_host := _host(level)
		var t := _mount(tube_host, Variant_.TORPEDO_TUBE) as TorpedoTubeMount
		var torpedo_time := float(EnemyBeamScenes.export_of_scene(EnemyOrdnanceScenes.ENERGY_TORPEDO, &"max_time", 10.0, ^"ProjectileLifetime"))
		assert_gte(_pool(tube_host, TorpedoTubeMount.TORPEDO_POOL).pool_size,
				ceili(torpedo_time / (t.charge_seconds + t.cooldown_seconds)) + 1, "torpedoes at %d" % level)
	assert_gte(burst_has[NORMAL], burst_needs[NORMAL], "the burst pool at Normal")
	assert_gte(burst_has[VERY_HARD], burst_needs[VERY_HARD], "the burst pool at Very Hard")
	assert_lt(burst_has[NORMAL], burst_needs[VERY_HARD], "control: the Normal pool would run dry at Very Hard")


# --- the registry ----------------------------------------------------------------------------------------------------------------

func test_the_rocket_inequalities_are_registered_and_hold_at_every_level() -> void:
	var rules := {}
	for rule in INEQUALITIES.rules():
		rules[rule["name"]] = rule
	for rule_name: String in ["pursuit_turn_radius", "rocket_launcher_speed"]:
		assert_has(rules, rule_name)
		if not rules.has(rule_name):
			continue
		assert_eq(rules[rule_name]["levels"], EnemyDifficulty.MASK_ALL, rule_name)
		assert_eq(rules[rule_name]["scene"], CORVETTE.resource_path, rule_name)
		for level in ALL_LEVELS:
			assert_eq(INEQUALITIES.evaluate(rules[rule_name], _corvette(level)), "", "%s at %s" % [rule_name, EnemyDifficulty.NAMES[level]])


func test_the_rocket_inequalities_can_fail() -> void:
	var rules := {}
	for rule in INEQUALITIES.rules():
		rules[rule["name"]] = rule
	if not rules.has("pursuit_turn_radius") or not rules.has("rocket_launcher_speed"):
		fail_test("the rules are not registered")
		return
	var fast := _corvette(NORMAL)
	fast.config.max_speed = 500.0
	assert_string_contains(INEQUALITIES.evaluate(rules["rocket_launcher_speed"], fast), "max_speed")
	var tight := _corvette(NORMAL)
	for rocket in tight.get_node("PursuitPool").get_children():
		(rocket.get(&"_authored") as Dictionary)[&"turn_rate"] = 2.0  # 440 / 2.0 = 220 px
	assert_string_contains(INEQUALITIES.evaluate(rules["pursuit_turn_radius"], tight), "radius")
