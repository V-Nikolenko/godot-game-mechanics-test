## Turret mount variants SPREAD_CANNON and RAPID_PULSE (Phase 11 t3, docs/plans/cmug256so0031m52wbxomst72/3-plan.md §2.3) and the `pellets` fan on
## `BurstCannonMount`. INTENT tests, hand-ticked at 1/60 s like `test_turret_mount_traverse.gd`: a mount is built through the real
## `TurretMountBuilder` under a plain host and fed a `TargetInfo` per tick.
##
## `pellets` 1 is the bit-identity gate: the same 600-tick recording `test_turret_mount_traverse.gd` pins (`TRACE_360`), plus the round directions.
extends GutTest

const DT := 1.0 / 60.0
const OWNER := &"variants_test_owner"
const RANGE := 300.0
## The traverse gate's recording of a default burst cannon (rest 0, seed 7) - shared on purpose: `pellets` 1 must not move it.
const TRACE_360: Array[float] = [1.02339839935303, 1.65171682834625, 2.28003549575806, 2.90835404396057, 3.53667235374451, 4.16499137878418, 4.79330968856812, 5.42162799835205, 6.04994678497314, 6.67826509475708]
const TRACE_360_ROUNDS := 12
const SCATTER_PATH := "res://assault/scenes/projectiles/enemy_bullet/rounds/scatter_round.tscn"
const PULSE_PATH := "res://assault/scenes/projectiles/enemy_bullet/rounds/pulse_round.tscn"


class _Rig:
	extends RefCounted
	var root: Node2D
	var host: Node2D
	var mount: TurretMount
	var rounds: Array = []
	var directions: Array[float] = []
	var times: Array[float] = []
	var clock: float = 0.0


func _rig(variant: int) -> _Rig:
	var r := _Rig.new()
	r.root = Node2D.new()
	add_child_autofree(r.root)
	r.host = Node2D.new()
	r.root.add_child(r.host)
	var slots := Node2D.new()
	r.host.add_child(slots)
	var slot := TurretMountSlot.new()
	slot.variant = variant
	slot.rest_bearing_deg = 0.0
	slots.add_child(slot)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	r.mount = TurretMountBuilder.build(r.host, slot, 0, rng, OWNER)
	r.mount.round_fired.connect(func(p: Node2D) -> void:
		r.rounds.append(p)
		r.directions.append((p as EnemyOrdnance).heading().angle() if p is EnemyOrdnance else (p.rotation - PI / 2.0 if p is EnemyRocket else (p as EnemyBullet).rotation + PI / 2.0))
		r.times.append(r.clock))
	return r


func _target(pos: Vector2) -> TargetInfo:
	var t := TargetInfo.new()
	t.has_target = true
	t.position = pos
	return t


## Ticks the rig at a still target dead ahead until [param n] rounds are out (or 600 ticks).
func _fire_until(r: _Rig, n: int) -> void:
	var t := _target(Vector2(RANGE, 0.0))
	for i in 600:
		r.clock += DT
		r.mount.tick(DT, t, true)
		if r.rounds.size() >= n:
			break


func _orbit(i: int) -> TargetInfo:
	var a := TAU * float(i) / 600.0
	var t := _target(Vector2.from_angle(a) * RANGE)
	t.velocity = Vector2.from_angle(a + PI * 0.5) * RANGE * TAU / 10.0
	return t


func _scene_round_max_distance(round_scene: PackedScene) -> float:
	var b := round_scene.instantiate() as EnemyBullet
	var d := (b.get_node("ProjectileLifetime") as ProjectileLifetime).max_distance
	b.free()
	return d


# ── SPREAD_CANNON ───────────────────────────────────────────────────────────────────────────────────────────────────

func test_a_spread_burst_is_two_volleys_of_five_scatter_rounds_across_forty_degrees() -> void:
	var r := _rig(TurretMount.Variant.SPREAD_CANNON)
	var m := r.mount as BurstCannonMount
	assert_eq(m.pellets, 5)
	assert_eq(m.burst_count, 2)
	_fire_until(r, 10)
	for i in 120:
		r.clock += DT
		r.mount.tick(DT, _target(Vector2(RANGE, 0.0)), true)
	assert_eq(r.rounds.size(), 10, "2 x 5 rounds in the burst and no more inside the cooldown")
	for p in r.rounds:
		assert_eq(p.scene_file_path, SCATTER_PATH, "each pellet is a Scatter round")
		assert_eq((p as EnemyBullet).speed, 260.0, "at the mount's round speed")
	var aim := r.mount.global_rotation
	for volley in 2:
		var angles: Array[float] = []
		for k in 5:
			angles.append(r.directions[volley * 5 + k])
		var lo: float = angles.min()
		var hi: float = angles.max()
		assert_almost_eq(rad_to_deg(hi - lo), 40.0, 0.5, "volley %d spans 40 degrees" % volley)
		assert_almost_eq(rad_to_deg(hi - aim), 20.0, 3.0, "the outer pellets are +20 off the aim")
		assert_almost_eq(rad_to_deg(lo - aim), -20.0, 3.0, "and -20")
		var sorted := angles.duplicate()
		sorted.sort()
		assert_almost_eq(rad_to_deg(sorted[2] - aim), 0.0, 3.0, "the middle pellet is on the aim")
		assert_almost_eq(rad_to_deg(sorted[3] - sorted[2]), 10.0, 0.5, "evenly spaced at 10 degrees")


func test_the_two_volleys_of_a_spread_burst_are_a_burst_gap_apart() -> void:
	var r := _rig(TurretMount.Variant.SPREAD_CANNON)
	_fire_until(r, 10)
	assert_eq(r.rounds.size(), 10)
	assert_almost_eq(r.times[5] - r.times[0], 0.45, DT * 1.5)
	assert_almost_eq(r.times[4] - r.times[0], 0.0, 1e-9, "a volley leaves on one tick")


func test_a_spread_mounts_pool_holds_a_whole_burst_and_scales_with_pellets() -> void:
	var r := _rig(TurretMount.Variant.SPREAD_CANNON)
	var spec: Dictionary = r.mount.pool_specs()[0]
	var m := r.mount as BurstCannonMount
	var max_time := float(EnemyBeamScenes.export_of_scene(m.round_scene, &"max_time", 18.0, ^"ProjectileLifetime"))
	var period := m.charge_seconds + (m.burst_count - 1) * m.burst_gap + m.cooldown_seconds
	assert_eq(int(spec["size"]), EnemyRounds.pool_size_for(10, max_time, period), "burst_count x pellets rounds")
	assert_gte(int(spec["size"]), 10)
	m.pellets = 1
	assert_eq(int(m.pool_specs()[0]["size"]), EnemyRounds.pool_size_for(2, max_time, period), "one pellet is the old size")


func test_a_pellet_the_pool_cannot_supply_is_counted_refused_and_the_rest_still_leave() -> void:
	var r := _rig(TurretMount.Variant.SPREAD_CANNON)
	var pool := r.host.get_child(r.host.get_child_count() - 1) as BulletPool
	assert_not_null(pool)
	for i in pool.pool_size - 3:
		pool.acquire(Vector2.ZERO)
	_fire_until(r, 3)
	assert_eq(r.rounds.size(), 3, "only three rounds were left in the pool")
	assert_gt((r.mount as BurstCannonMount).shots_refused, 0)


# ── RAPID_PULSE ─────────────────────────────────────────────────────────────────────────────────────────────────────

func test_a_rapid_burst_is_ten_pulse_rounds_seventy_milliseconds_apart() -> void:
	var r := _rig(TurretMount.Variant.RAPID_PULSE)
	_fire_until(r, 10)
	assert_eq(r.rounds.size(), 10)
	for p in r.rounds:
		assert_eq(p.scene_file_path, PULSE_PATH, "a Pulse round")
		assert_eq((p as EnemyBullet).speed, 340.0)
	for i in range(1, 10):
		assert_almost_eq(r.times[i] - r.times[i - 1], 0.07, DT * 1.01, "round %d" % i)
	for i in 100:
		r.clock += DT
		r.mount.tick(DT, _target(Vector2(RANGE, 0.0)), true)
	assert_eq(r.rounds.size(), 10, "no eleventh inside the cooldown")


# ── pellets = 1 stays bit-identical ─────────────────────────────────────────────────────────────────────────────────

func test_pellets_one_is_the_recorded_trace_and_every_round_leaves_along_the_aim() -> void:
	var r := _rig(TurretMount.Variant.BURST_CANNON)
	assert_eq((r.mount as BurstCannonMount).pellets, 1)
	assert_eq((r.mount as BurstCannonMount).pellet_spread_deg, 0.0)
	var got: Array[float] = []
	var aims: Array[float] = []
	r.mount.round_fired.connect(func(_p: Node2D) -> void: aims.append(r.mount.global_rotation))
	for i in 600:
		r.mount.tick(DT, _orbit(i), true)
		if i % 60 == 59:
			got.append(r.mount.rotation)
	assert_eq(got.size(), TRACE_360.size())
	for i in mini(got.size(), TRACE_360.size()):
		assert_almost_eq(got[i], TRACE_360[i], 1e-9, "sample %d" % i)
	assert_eq(r.rounds.size(), TRACE_360_ROUNDS)
	for i in r.directions.size():
		assert_almost_eq(wrapf(r.directions[i] - aims[i], -PI, PI), 0.0, 1e-6, "round %d leaves exactly along the aim (float32 rotation)" % i)


func test_a_pellet_count_of_zero_is_read_as_one() -> void:
	var r := _rig(TurretMount.Variant.BURST_CANNON)
	(r.mount as BurstCannonMount).pellets = 0
	_fire_until(r, 4)
	assert_eq(r.rounds.size(), 4)


# ── builder, exports, reach ─────────────────────────────────────────────────────────────────────────────────────────

func test_the_builder_builds_both_variants_with_their_pools(variant: int = use_parameters([TurretMount.Variant.SPREAD_CANNON, TurretMount.Variant.RAPID_PULSE])) -> void:
	var r := _rig(variant)
	assert_true(r.mount is BurstCannonMount)
	var pools: Array[BulletPool] = []
	for c in r.host.get_children():
		if c is BulletPool:
			pools.append(c)
	assert_eq(pools.size(), 1, "one pool")
	assert_eq(pools[0].get_parent(), r.host, "a root child of the host")
	assert_eq(pools[0].bullet_scene, (r.mount as BurstCannonMount).round_scene)
	assert_eq(pools[0].pool_size, int(r.mount.pool_specs()[0]["size"]))
	assert_false(pools[0].persist_after_owner_death)
	assert_eq(r.mount.owner_group(), OWNER)


func test_export_of_returns_the_authored_values_not_the_script_defaults() -> void:
	var s := TurretMount.Variant.SPREAD_CANNON
	var p := TurretMount.Variant.RAPID_PULSE
	assert_eq(float(TurretMountScenes.export_of(s, &"round_speed", -1.0)), 260.0)
	assert_eq(float(TurretMountScenes.export_of(s, &"fire_range", -1.0)), 420.0)
	assert_eq(int(TurretMountScenes.export_of(s, &"pellets", -1)), 5)
	assert_eq(float(TurretMountScenes.export_of(s, &"pellet_spread_deg", -1.0)), 40.0)
	assert_eq(int(TurretMountScenes.export_of(s, &"burst_count", -1)), 2)
	assert_eq(float(TurretMountScenes.export_of(s, &"burst_gap", -1.0)), 0.45)
	assert_eq(float(TurretMountScenes.export_of(s, &"charge_seconds", -1.0)), 0.5)
	assert_eq(float(TurretMountScenes.export_of(s, &"cooldown_seconds", -1.0)), 2.8)
	assert_eq(float(TurretMountScenes.export_of(p, &"round_speed", -1.0)), 340.0)
	assert_eq(float(TurretMountScenes.export_of(p, &"fire_range", -1.0)), 760.0)
	assert_eq(int(TurretMountScenes.export_of(p, &"burst_count", -1)), 10)
	assert_eq(float(TurretMountScenes.export_of(p, &"burst_gap", -1.0)), 0.07)
	assert_eq(float(TurretMountScenes.export_of(p, &"charge_seconds", -1.0)), 0.3)
	assert_eq(float(TurretMountScenes.export_of(p, &"cooldown_seconds", -1.0)), 2.6)
	assert_eq(float(TurretMountScenes.export_of(p, &"turn_rate", -1.0)), 2.6)
	assert_eq(int(TurretMountScenes.export_of(p, &"pellets", -1)), 1, "the pulse mount is a single-round gun")
	assert_eq(TurretMountScenes.reach_of(s), 420.0)
	assert_eq(TurretMountScenes.reach_of(p), 760.0)


func test_both_new_scenes_are_standalone_and_author_their_own_round() -> void:
	for v in [TurretMount.Variant.SPREAD_CANNON, TurretMount.Variant.RAPID_PULSE]:
		var scene := TurretMountScenes.scene_for(v)
		assert_eq(scene.get_state().get_node_instance(0), null, "variant %d: the root is not an inherited scene" % v)
		var m := scene.instantiate() as BurstCannonMount
		assert_not_null(m.get_node_or_null("Muzzle"))
		assert_eq((m.get_node("Muzzle") as Marker2D).position, Vector2(28.0, 0.0))
		m.free()
	var spread := TurretMountScenes.scene_for(TurretMount.Variant.SPREAD_CANNON).instantiate() as BurstCannonMount
	var pulse := TurretMountScenes.scene_for(TurretMount.Variant.RAPID_PULSE).instantiate() as BurstCannonMount
	assert_eq(spread.round_scene, EnemyRounds.SCATTER)
	assert_eq(pulse.round_scene, EnemyRounds.PULSE)
	spread.free()
	pulse.free()


## A mount that stands off further than its round flies never hits: the muzzle sits `Muzzle.x` ahead and the round then travels `max_distance`.
## Every variant that fires `EnemyBullet` rounds is checked; the beams, the lance and the rocket launcher fire something else.
func _bullet_firing_variants() -> Array[int]:
	var out: Array[int] = []
	for v in TurretMount.Variant.values():
		var m := TurretMountScenes.scene_for(v).instantiate()
		if m is BurstCannonMount:
			out.append(v)
		m.free()
	return out


func _reach_fits(fire_range: float, max_distance: float) -> bool:
	return fire_range <= max_distance


func test_every_bullet_firing_variant_reaches_no_further_than_its_round_flies() -> void:
	var variants := _bullet_firing_variants()
	assert_true(variants.has(TurretMount.Variant.SPREAD_CANNON), "sanity: the sweep sees the new mounts")
	assert_true(variants.has(TurretMount.Variant.RAPID_PULSE))
	assert_true(variants.has(TurretMount.Variant.HEAVY_CANNON))
	for v in variants:
		var m := TurretMountScenes.scene_for(v).instantiate() as BurstCannonMount
		var max_distance := _scene_round_max_distance(m.round_scene)
		assert_true(_reach_fits(m.fire_range, max_distance), "%s: fire_range %.0f <= its round's max_distance %.0f" % [TurretMount.Variant.keys()[v], m.fire_range, max_distance])
		m.free()


func test_a_spread_mount_at_520_fails_the_reach_row() -> void:
	var m := TurretMountScenes.scene_for(TurretMount.Variant.SPREAD_CANNON).instantiate() as BurstCannonMount
	assert_false(_reach_fits(520.0, _scene_round_max_distance(m.round_scene)), "520 px outruns a Scatter round's 450")
	m.free()


# ── MISSILE_FAN and RocketBatteryMount.fan_count (Phase 12 t3, docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.3) ───────────────────────────────

func _rocket_pools(r: _Rig) -> Dictionary:
	var out := {}
	for c in r.host.get_children():
		if c is BulletPool:
			out[c.bullet_scene] = c
	return out


func test_a_rocket_battery_launches_one_rocket_per_salvo_step_along_the_barrel() -> void:
	var r := _rig(TurretMount.Variant.ROCKET_BATTERY)
	var m := r.mount as RocketBatteryMount
	assert_eq(m.fan_count, 1)
	assert_eq(m.fan_spread_deg, 0.0)
	_fire_until(r, 2)
	assert_eq(r.rounds.size(), 2, "a salvo of two, one rocket per step")
	var aim := r.mount.global_rotation
	for d in r.directions:
		assert_almost_eq(d, aim, 1e-6, "along the barrel")
	assert_gt(r.times[1] - r.times[0], 0.3, "the two steps are a salvo_gap apart")
	# Bit-identical rng use: the scan setup's two draws, then one pursuit draw per rocket and nothing else.
	var ref := RandomNumberGenerator.new()
	ref.seed = 7
	ref.randf_range(-1.0, 1.0)
	ref.randf()
	for i in 2:
		ref.randf()
	assert_eq(m.rng.state, ref.state, "the scan setup's two draws, then exactly one per rocket")


func test_a_missile_fan_launches_five_dumb_rockets_ten_degrees_apart_on_one_tick() -> void:
	var r := _rig(TurretMount.Variant.MISSILE_FAN)
	var m := r.mount as RocketBatteryMount
	assert_eq(m.fan_count, 5)
	assert_eq(m.salvo_count, 1)
	_fire_until(r, 5)
	assert_eq(r.rounds.size(), 5, "one salvo step is the whole fan")
	assert_almost_eq(r.times[4] - r.times[0], 0.0, 1e-9, "the fan leaves on one tick")
	var aim := r.mount.global_rotation
	var offsets: Array[float] = []
	for d in r.directions:
		offsets.append(rad_to_deg(d - aim))
	offsets.sort()
	for i in 5:
		assert_almost_eq(offsets[i], -20.0 + 10.0 * i, 0.01, "rocket %d" % i)
	for p in r.rounds:
		assert_eq(p.scene_file_path, EnemyRocketScenes.scene_for(EnemyRocket.Kind.DUMB).resource_path, "all DUMB")


func test_a_missile_fan_mount_draws_one_number_per_rocket() -> void:
	var r := _rig(TurretMount.Variant.MISSILE_FAN)
	_fire_until(r, 5)
	var ref := RandomNumberGenerator.new()
	ref.seed = 7
	ref.randf_range(-1.0, 1.0)
	ref.randf()
	for i in 5:
		ref.randf()
	assert_eq(r.mount.rng.state, ref.state)


func test_missile_fan_pools_are_sized_for_salvo_times_fan_at_both_period_factors(factor: float = use_parameters([1.0, 0.45])) -> void:
	var r := Node2D.new()
	add_child_autofree(r)
	var host := Node2D.new()
	r.add_child(host)
	var slots := Node2D.new()
	host.add_child(slots)
	var slot := TurretMountSlot.new()
	slot.variant = TurretMount.Variant.MISSILE_FAN
	slot.pool_period_factor = factor
	slots.add_child(slot)
	var rng := RandomNumberGenerator.new()
	var m := TurretMountBuilder.build(host, slot, 0, rng, OWNER) as RocketBatteryMount
	var period := m.charge_seconds + (m.salvo_count - 1) * m.salvo_gap + m.cooldown_seconds
	var specs := m.pool_specs()
	assert_eq(specs.size(), 2)
	for spec in specs:
		var kind: EnemyRocket.Kind = EnemyRocket.Kind.PURSUIT if spec["name"] == RocketBatteryMount.PURSUIT_POOL else EnemyRocket.Kind.DUMB
		var stand_in := {"salvo_count": 1 * 5, "warhead_salvo_count": 0, "salvo_period_min": period * factor}
		assert_eq(int(spec["size"]), EnemyRocketScenes.pool_size_for(kind, stand_in), "%s at factor %s" % [spec["name"], factor])
		assert_gte(int(spec["size"]), 5, "a whole fan fits")
	var built := 0
	for c in host.get_children():
		if c is BulletPool:
			built += 1
			assert_true((c as BulletPool).persist_after_owner_death)
	assert_eq(built, 2)


func test_a_dry_pool_counts_each_refused_rocket_of_the_fan() -> void:
	var r := _rig(TurretMount.Variant.MISSILE_FAN)
	for pool in _rocket_pools(r).values():
		for i in (pool as BulletPool).pool_size - 2:
			(pool as BulletPool).acquire(Vector2.ZERO)
	_fire_until(r, 2)
	var m := r.mount as RocketBatteryMount
	assert_eq(r.rounds.size(), 2, "two rockets were left in the DUMB pool")
	assert_eq(m.rockets_refused, 3, "each of the other three is counted")


func test_export_of_reads_the_fan_without_instantiating() -> void:
	var v := TurretMount.Variant.MISSILE_FAN
	assert_eq(int(TurretMountScenes.export_of(v, &"fan_count", 1)), 5)
	assert_eq(float(TurretMountScenes.export_of(v, &"fan_spread_deg", 0.0)), 40.0)
	assert_eq(int(TurretMountScenes.export_of(v, &"salvo_count", 2)), 1)
	assert_eq(float(TurretMountScenes.export_of(v, &"pursuit_chance", 1.0)), 0.0)
	assert_eq(float(TurretMountScenes.export_of(v, &"charge_seconds", -1.0)), 0.5)
	assert_eq(float(TurretMountScenes.export_of(v, &"cooldown_seconds", -1.0)), 6.0)
	assert_eq(float(TurretMountScenes.export_of(v, &"fire_range", -1.0)), 900.0)
	assert_eq(int(TurretMountScenes.export_of(TurretMount.Variant.ROCKET_BATTERY, &"fan_count", 1)), 1, "the shipped battery authors no fan")
	assert_eq(TurretMount.Variant.MISSILE_FAN, 9, "appended after RAPID_PULSE")


func test_the_fan_scene_is_standalone_on_the_rocket_battery_script() -> void:
	var scene := TurretMountScenes.scene_for(TurretMount.Variant.MISSILE_FAN)
	assert_eq(scene.get_state().get_node_instance(0), null, "the root is not an inherited scene")
	assert_ne(scene, TurretMountScenes.ROCKET_BATTERY)
	var m := scene.instantiate() as RocketBatteryMount
	assert_not_null(m)
	assert_eq((m.get_node("Muzzle") as Marker2D).position, Vector2(21.0, 0.0))
	m.free()


# ── TORPEDO_TUBE and TorpedoTubeMount (Phase 12 t4, docs/plans/cmug256tc003lm52wbdoxucrr/3-plan.md §2.4) ─────────────────────────────────────────

func test_a_torpedo_tube_telegraphs_for_charge_seconds_then_launches_one_torpedo_along_the_barrel() -> void:
	var r := _rig(TurretMount.Variant.TORPEDO_TUBE)
	var m := r.mount as TorpedoTubeMount
	var telegraph_at := [-1.0]
	m.phase_changed.connect(func(p: int) -> void:
		if p == TurretMount.Phase.TELEGRAPH:
			telegraph_at[0] = r.clock)
	_fire_until(r, 1)
	assert_eq(r.rounds.size(), 1)
	assert_eq(m.charge_seconds, 1.0)
	assert_almost_eq(r.times[0] - telegraph_at[0], m.charge_seconds, DT * 1.5, "the glow lasts charge_seconds")
	assert_almost_eq(r.directions[0], r.mount.global_rotation, 1e-6, "along the barrel")
	assert_true(r.rounds[0] is EnemyOrdnance)
	assert_eq((r.rounds[0] as EnemyOrdnance).scene_file_path, EnemyOrdnanceScenes.ENERGY_TORPEDO.resource_path)


func test_a_torpedo_tube_launches_one_torpedo_per_cycle_a_cooldown_apart() -> void:
	var r := _rig(TurretMount.Variant.TORPEDO_TUBE)
	var m := r.mount as TorpedoTubeMount
	assert_eq(m.cooldown_seconds, 7.0)
	assert_eq(m.launch_speed, 160.0)
	assert_eq(m.fire_range, 1100.0)
	var t := _target(Vector2(RANGE, 0.0))
	for i in 1500:
		r.clock += DT
		m.tick(DT, t, true)
		if r.rounds.size() >= 2:
			break
	assert_eq(r.rounds.size(), 2)
	assert_almost_eq(r.times[1] - r.times[0], m.cooldown_seconds + m.charge_seconds, DT * 3.0, "fire to fire is cooldown + glow")
	assert_true(m.fires_past_cover())
	assert_eq(m.torpedoes_refused, 0)


func test_an_unpowered_torpedo_tube_fires_nothing() -> void:
	var r := _rig(TurretMount.Variant.TORPEDO_TUBE)
	r.mount.power_down()
	var t := _target(Vector2(RANGE, 0.0))
	for i in 1200:
		r.mount.tick(DT, t, true)
	assert_eq(r.rounds.size(), 0)
	assert_eq(r.mount.phase(), TurretMount.Phase.UNPOWERED)


func test_a_torpedo_tube_cut_during_its_glow_never_fires() -> void:
	var r := _rig(TurretMount.Variant.TORPEDO_TUBE)
	var t := _target(Vector2(RANGE, 0.0))
	for i in 600:
		r.mount.tick(DT, t, true)
		if r.mount.phase() == TurretMount.Phase.TELEGRAPH:
			break
	assert_eq(r.mount.phase(), TurretMount.Phase.TELEGRAPH)
	r.mount.power_down()
	for i in 200:
		r.mount.tick(DT, t, true)
	assert_eq(r.rounds.size(), 0)


func test_torpedo_tube_pool_is_one_persistent_torpedo_pool_sized_for_the_torpedo_life(factor: float = use_parameters([1.0, 0.45])) -> void:
	var r := Node2D.new()
	add_child_autofree(r)
	var host := Node2D.new()
	r.add_child(host)
	var slots := Node2D.new()
	host.add_child(slots)
	var slot := TurretMountSlot.new()
	slot.variant = TurretMount.Variant.TORPEDO_TUBE
	slot.pool_period_factor = factor
	slots.add_child(slot)
	var m := TurretMountBuilder.build(host, slot, 0, RandomNumberGenerator.new(), OWNER) as TorpedoTubeMount
	var specs := m.pool_specs()
	assert_eq(specs.size(), 1)
	var max_time := float(EnemyBeamScenes.export_of_scene(EnemyOrdnanceScenes.ENERGY_TORPEDO, &"max_time", 0.0, ^"ProjectileLifetime"))
	assert_eq(max_time, 10.0)
	var period := (m.charge_seconds + m.cooldown_seconds) * factor
	assert_eq(int(specs[0]["size"]), ceili(max_time / period) + 1, "ceil(max_time / period) + 1 at factor %s" % factor)
	if factor == 0.45:
		assert_eq(int(specs[0]["size"]), 4)
	assert_eq(specs[0]["name"], TorpedoTubeMount.TORPEDO_POOL)
	assert_eq(specs[0]["scene"], EnemyOrdnanceScenes.ENERGY_TORPEDO)
	assert_true(specs[0]["persist"])
	var built: Array[BulletPool] = []
	for c in host.get_children():
		if c is BulletPool:
			built.append(c)
	assert_eq(built.size(), 1)
	assert_true(built[0].persist_after_owner_death)
	assert_eq(built[0].name, &"TorpedoPool_0")


func test_a_dry_torpedo_pool_counts_the_refused_torpedo() -> void:
	var r := _rig(TurretMount.Variant.TORPEDO_TUBE)
	var pool: BulletPool = null
	for c in r.host.get_children():
		if c is BulletPool:
			pool = c
	for i in pool.pool_size:
		pool.acquire(Vector2.ZERO)
	var t := _target(Vector2(RANGE, 0.0))
	var tube := r.mount as TorpedoTubeMount
	for i in 600:
		tube.tick(DT, t, true)
		if tube.torpedoes_refused > 0:
			break
	assert_eq(r.rounds.size(), 0)
	assert_eq(tube.torpedoes_refused, 1)


func test_torpedo_tube_exports_read_without_instantiating_and_the_variant_is_appended_after_the_fan() -> void:
	var v := TurretMount.Variant.TORPEDO_TUBE
	assert_eq(v, 10, "appended after MISSILE_FAN")
	assert_eq(TurretMount.Variant.MISSILE_FAN, 9)
	assert_eq(float(TurretMountScenes.export_of(v, &"charge_seconds", -1.0)), 1.0)
	assert_eq(float(TurretMountScenes.export_of(v, &"launch_speed", -1.0)), 160.0)
	assert_eq(float(TurretMountScenes.export_of(v, &"cooldown_seconds", -1.0)), 7.0)
	assert_eq(float(TurretMountScenes.export_of(v, &"fire_range", -1.0)), 1100.0)
	var scene := TurretMountScenes.scene_for(v)
	assert_eq(scene.get_state().get_node_instance(0), null, "standalone, not an inherited scene")
	var m := scene.instantiate() as TorpedoTubeMount
	assert_not_null(m)
	assert_eq(TurretMountScenes.reach_of(v), 1100.0)
	m.free()


# ── BROADSIDE_WALL and BroadsideWallMount (Phase 18 t13, docs/plans/cmug2hsil009dm52w5pl4ohvk/3-plan.md §2.13 / §4.11) ────────────────────────────

const WALL := TurretMount.Variant.BROADSIDE_WALL
const FIGHTER_SCENE: PackedScene = preload("res://assault/scenes/player/player_fighter.tscn")
const SHIP_SCENE: PackedScene = preload("res://open_space/scenes/entities/player/player_ship.tscn")
const GUNSHIP_CONFIG: HeavyGunshipConfig = preload("res://assault/scenes/enemies/heavy_gunship/heavy_gunship_config.tres")  # read only
## The reaction time of the enemy beams' fairness rows (BEAMS.md).
const REACTION := 0.25


func test_a_wall_is_five_parallel_rounds_at_once_28_px_apart_centred_on_the_aim() -> void:
	var r := _rig(WALL)
	var m := r.mount as BroadsideWallMount
	assert_not_null(m, "the variant builds a BroadsideWallMount")
	assert_eq([m.wall_count, m.wall_spacing, m.burst_count, m.burst_gap, m.round_speed], [5, 28.0, 2, 0.35, 300.0])
	assert_eq([m.charge_seconds, m.cooldown_seconds, m.fire_range, m.turn_rate, m.fire_cone_deg], [0.6, 2.6, 700.0, 2.0, 8.0])
	assert_null(m.get_node_or_null(^"Head"), "the battery part's art is the visible gun")
	var spots: Array[Vector2] = []
	var muzzles: Array[Vector2] = []
	r.mount.round_fired.connect(func(p: Node2D) -> void:
		spots.append(p.global_position)
		muzzles.append(r.mount.muzzle_position()))
	_fire_until(r, 5)
	assert_eq(r.rounds.size(), 5, "one wall, on one tick")
	if r.rounds.size() < 5:
		return
	var aim := r.mount.global_rotation
	var along := Vector2.from_angle(aim)
	var across := along.orthogonal()
	var offsets: Array[float] = []
	for i in 5:
		assert_eq(r.rounds[i].scene_file_path, PULSE_PATH, "a Pulse round")
		assert_eq((r.rounds[i] as EnemyBullet).speed, 300.0)
		assert_almost_eq(angle_difference(r.directions[i], aim), 0.0, 1e-4, "round %d flies along the aim" % i)
		assert_almost_eq((spots[i] - muzzles[i]).dot(along), 0.0, 1e-3, "round %d starts on the line across the muzzle" % i)
		offsets.append((spots[i] - muzzles[i]).dot(across))
	offsets.sort()
	for i in 5:
		assert_almost_eq(offsets[i], float(i - 2) * 28.0, 1e-3, "28 px apart, centred on the aim")


func test_the_two_walls_of_a_burst_are_a_burst_gap_apart() -> void:
	var r := _rig(WALL)
	_fire_until(r, 10)
	assert_eq(r.rounds.size(), 10)
	if r.rounds.size() < 10:
		return
	assert_almost_eq(r.times[4] - r.times[0], 0.0, 1e-9, "a wall leaves on one tick")
	assert_almost_eq(r.times[5] - r.times[0], 0.35, DT * 1.5)
	assert_almost_eq(r.times[9] - r.times[5], 0.0, 1e-9)


## Rounds are hand-ticked so they expire on their own lifetime and go back to the pool.
func test_a_walls_pool_never_refuses_a_round_over_60_s() -> void:
	var r := _rig(WALL)
	var m := r.mount as BroadsideWallMount
	var max_time := float(EnemyBeamScenes.export_of_scene(m.round_scene, &"max_time", 18.0, ^"ProjectileLifetime"))
	var period := m.charge_seconds + (m.burst_count - 1) * m.burst_gap + m.cooldown_seconds
	assert_eq(int(m.pool_specs()[0]["size"]), EnemyRounds.pool_size_for(m.burst_count * m.wall_count, max_time, period), "wall_count rounds per shot")
	var live: Array = []
	var fired := [0]
	r.mount.round_fired.connect(func(p: Node2D) -> void:
		fired[0] += 1
		p.set_physics_process(false)
		(p.get_node("ProjectileLifetime") as Node).set_physics_process(false)
		live.append(p))
	var t := _target(Vector2(RANGE, 0.0))
	for i in int(60.0 / DT):
		r.mount.tick(DT, t, true)
		var expired := false
		for k in range(live.size() - 1, -1, -1):
			var p := live[k] as EnemyBullet
			var life := p.get_node("ProjectileLifetime") as ProjectileLifetime
			p._physics_process(DT)
			var done := [false]
			var on_expired := func() -> void: done[0] = true
			p.expired.connect(on_expired)
			life._physics_process(DT)
			p.expired.disconnect(on_expired)
			if done[0]:
				live.remove_at(k)
				expired = true
		if expired:
			await get_tree().process_frame  # the pool's deferred recycle
	assert_eq(m.shots_refused, 0, "the pool never ran dry")
	assert_gte(fired[0], 150, "control: it kept firing walls (%d rounds)" % fired[0])


## Seconds from the warning until a player at the wall's centre is clear of its outermost round: react, then fly half the wall, the round's
## half extent and the ship's radius at the slower player's cruise speed.
func _leave_seconds(count: int, spacing: float) -> float:
	var terms := _player_terms()
	var round_ := (load(PULSE_PATH) as PackedScene).instantiate()
	var shape := (round_.get_node("HitBox/CollisionShape2D") as CollisionShape2D).shape
	var round_half: float = maxf(shape.get_rect().size.x, shape.get_rect().size.y) * 0.5
	round_.free()
	return REACTION + (float(count - 1) * 0.5 * spacing + round_half + float(terms["r_p"])) / float(terms["v_c"])


## The larger player hurtbox's circumscribed radius and the slower `cruise_speed()` (as `test_enemy_beams.gd` reads them).
func _player_terms() -> Dictionary:
	var r_p := 0.0
	var v_c := INF
	for scene: PackedScene in [FIGHTER_SCENE, SHIP_SCENE]:
		var p := scene.instantiate() as PlayerBase
		v_c = minf(v_c, p.cruise_speed())
		var hurt := p.get_node("HurtBox") as Node2D
		for child in hurt.get_children():
			var cs := child as CollisionShape2D
			if cs == null or cs.disabled or cs.shape == null:
				continue
			var xf := hurt.transform * cs.transform
			var rect := cs.shape.get_rect()
			var far := 0.0
			for corner: Vector2 in [rect.position, rect.position + Vector2(rect.size.x, 0.0), rect.position + Vector2(0.0, rect.size.y), rect.end]:
				far = maxf(far, corner.length())
			r_p = maxf(r_p, xf.origin.length() + far * maxf(absf(xf.get_scale().x), absf(xf.get_scale().y)))
		p.free()
	return {"r_p": r_p, "v_c": v_c}


## The plan's bound is warning + flight at the closest held range; the gate asks for the warning alone, which is the stricter of the two.
func test_the_slower_player_can_leave_a_wall_while_it_is_still_warning() -> void:
	var m := TurretMountScenes.scene_for(WALL).instantiate() as BroadsideWallMount
	var leave := _leave_seconds(m.wall_count, m.wall_spacing)
	var flight := GUNSHIP_CONFIG.assault_preferred_range / m.round_speed
	assert_lte(leave, m.charge_seconds, "%.2f s to leave, %.2f s of warning" % [leave, m.charge_seconds])
	assert_lte(leave, m.charge_seconds + flight)
	assert_gt(_leave_seconds(m.wall_count, 80.0), m.charge_seconds, "a synthetic 80 px spacing fails the rule")
	m.free()
